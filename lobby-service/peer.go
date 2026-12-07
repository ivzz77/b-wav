package lobbyservice

import (
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"log/slog"
	"sync"

	"github.com/coder/websocket"
	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

const (
	CHALLENGE_RANDOM_SIZE     = 32
	USERNAME_MAX_LENGTH       = 30
	MAX_GENERATED_NAME_NUMBER = 999
	// accepted RSA modulus sizes; the upper bound stops clients making signature checks expensive
	RSA_MIN_BITS = 2048
	RSA_MAX_BITS = 4096
)

// keyID identifies a client by the SHA-256 of its DER-encoded public key. RSA keys vary in length, so the
// hash gives a fixed-size map key.
type keyID = [sha256.Size]byte

type peer struct {
	conn   *websocket.Conn
	server *lobbyServer
	state  peerState
	addr   string // remote address, for logging

	publicKey []byte         // DER SubjectPublicKeyInfo, as sent by the client and forwarded to other peers
	rsaKey    *rsa.PublicKey // parsed publicKey
	keyID     keyID          // set only once the peer is registered in server.connectedPeers
	name      string

	lobby *lobby
}

func newPeer(conn *websocket.Conn, server *lobbyServer, addr string) *peer {
	return &peer{
		conn:   conn,
		server: server,
		state:  &peerUnauthenticated{},
		addr:   addr,
	}
}

func (peer *peer) Name() string {
	return peer.name
}

// read errors caused by an invalid message, as opposed to the connection itself failing
var errInvalidMessage = errors.New("invalid message")

func (peer *peer) Read(ctx context.Context) (protocol.ClientMessage, error) {
	msgType, data, err := peer.conn.Read(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to read message: %w", err)
	}
	// json messages only
	if msgType != websocket.MessageText {
		return nil, fmt.Errorf("%w: unexpected websocket message type: %v", errInvalidMessage, msgType)
	}

	msg, err := protocol.Decode(data)
	if err != nil {
		return nil, fmt.Errorf("%w: failed to decode: %w", errInvalidMessage, err)
	}

	slog.Debug("recv", "peer", peer, "type", msg.Type())
	return msg, nil
}

func (p *peer) Send(ctx context.Context, msg protocol.ServerMessage) error {
	data, err := protocol.Encode(msg)
	if err != nil {
		return fmt.Errorf("failed to encode %v: %w", msg.Type(), err)
	}
	if err := p.conn.Write(ctx, websocket.MessageText, data); err != nil {
		return fmt.Errorf("failed to send %v: %w", msg.Type(), err)
	}
	slog.Debug("send", "peer", p, "type", msg.Type())
	return nil
}

func (p *peer) IsUnauthenticated() bool {
	_, ok := p.state.(*peerUnauthenticated)
	return ok
}

func (peer *peer) InLobby() bool {
	return peer.lobby != nil
}

// implements slog.LogValuer for logging with slog
func (p *peer) LogValue() slog.Value {
	attrs := []slog.Attr{slog.String("address", p.addr)}
	if p.name != "" {
		attrs = append(attrs, slog.String("name", p.name))
	}
	if p.keyID != (keyID{}) {
		// shorten to reasonable length
		attrs = append(attrs, slog.String("key", hex.EncodeToString(p.keyID[:8])))
	}
	return slog.GroupValue(attrs...)
}

// type-safe wrapper around sync.Map, keyed by public key
type peerMap struct {
	peers sync.Map
}

func (m *peerMap) Delete(key keyID) {
	m.peers.Delete(key)
}

func (m *peerMap) LoadOrStore(key keyID, p *peer) (actual *peer, loaded bool) {
	v, loaded := m.peers.LoadOrStore(key, p)
	return v.(*peer), loaded
}

type peerState interface {
	Process(ctx context.Context, peer *peer, msg protocol.ClientMessage) error
}

type peerUnauthenticated struct {
	challenge []byte
}

type peerNoLobby struct {
}

type peerInLobby struct {
}

func (s *peerUnauthenticated) Process(ctx context.Context, p *peer, msg protocol.ClientMessage) error {
	switch m := msg.(type) {
	case protocol.AuthRequest:
		if len(s.challenge) != 0 {
			return errors.New("duplicate AUTH_REQUEST")
		}
		return s.handleAuthRequest(ctx, p, m)

	case protocol.AuthResponse:
		if len(s.challenge) == 0 {
			return errors.New("AUTH_RESPONSE received before AUTH_REQUEST")
		}
		return s.handleAuthResponse(ctx, p, m)

	default:
		return fmt.Errorf("unexpected %v while unauthenticated", msg.Type())
	}
}

func (s *peerUnauthenticated) handleAuthRequest(ctx context.Context, p *peer, msg protocol.AuthRequest) error {
	rsaKey, err := parseRSAPublicKey(*msg.PublicKey)
	if err != nil {
		failureResponse := protocol.AuthFailure{Reason: "invalid public key"}
		return errors.Join(err, p.Send(ctx, failureResponse))
	}

	// Silently trim the username. Client should enforce this but if it doesn't then whatever.
	if len(msg.Username) > USERNAME_MAX_LENGTH {
		msg.Username = msg.Username[:USERNAME_MAX_LENGTH]
	}

	// accept message fields
	p.publicKey = *msg.PublicKey
	p.rsaKey = rsaKey
	p.name = msg.Username

	// issue a challenge
	origin := []byte(p.server.origin)
	challenge := make([]byte, CHALLENGE_RANDOM_SIZE, CHALLENGE_RANDOM_SIZE+len(origin))
	rand.Read(challenge)
	s.challenge = append(challenge, origin...)

	return p.Send(ctx, protocol.AuthChallenge{Nonce: s.challenge})
}

// will add peer to server's connectedPeers map if it doesnt return an error, make sure to defer a removal
func (s *peerUnauthenticated) handleAuthResponse(ctx context.Context, p *peer, msg protocol.AuthResponse) error {
	// RSASSA-PKCS1-v1_5 over SHA-256 of the nonce, which is what Godot's Crypto.sign produces
	digest := sha256.Sum256(s.challenge)
	if rsa.VerifyPKCS1v15(p.rsaKey, crypto.SHA256, digest[:], *msg.Signature) != nil {
		failureResponse := protocol.AuthFailure{Reason: "invalid signature"}
		return errors.Join(errors.New("invalid signature"), p.Send(ctx, failureResponse))
	}

	// register peer as connected, checking for an existing connection in one
	// atomic step
	key := sha256.Sum256(p.publicKey)
	if _, alreadyConnected := p.server.connectedPeers.LoadOrStore(key, p); alreadyConnected {
		// usually two copies of the game sharing one saved key (e.g. two windows of the same browser profile)
		slog.Info("auth rejected: key already connected", "peer", p, "key", hex.EncodeToString(key[:8]))
		failureResponse := protocol.AuthFailure{Reason: "already connected"}
		return errors.Join(errors.New("already connected"), p.Send(ctx, failureResponse))
	}
	// only set once registered, so a peer that fails auth can never remove another peer's entry
	p.keyID = key

	if p.name == "" {
		p.name = generateName(p.publicKey)
	}
	if err := p.Send(ctx, protocol.AuthSuccess{Username: p.name}); err != nil {
		p.server.connectedPeers.Delete(key)
		p.keyID = keyID{}
		return err
	}

	p.state = &peerNoLobby{}
	slog.Info("authenticated", "peer", p)
	return nil
}

// parseRSAPublicKey parses a DER SubjectPublicKeyInfo (the body of a "BEGIN PUBLIC KEY" PEM, which is what
// Godot's CryptoKey.save_to_string(true) gives) and checks that it's an RSA key of an accepted size.
func parseRSAPublicKey(der []byte) (*rsa.PublicKey, error) {
	parsed, err := x509.ParsePKIXPublicKey(der)
	if err != nil {
		return nil, fmt.Errorf("invalid public key: %w", err)
	}
	rsaKey, ok := parsed.(*rsa.PublicKey)
	if !ok {
		return nil, fmt.Errorf("invalid public key: not RSA (%T)", parsed)
	}
	if bits := rsaKey.N.BitLen(); bits < RSA_MIN_BITS || bits > RSA_MAX_BITS {
		return nil, fmt.Errorf("invalid public key: %d-bit RSA, want %d to %d", bits, RSA_MIN_BITS, RSA_MAX_BITS)
	}
	return rsaKey, nil
}

// generateName returns a default username which is always the same for a given
// public key. Different keys may share a name.
func generateName(publicKey []byte) string {
	hash := sha256.Sum256(publicKey)
	num := binary.BigEndian.Uint64(hash[:8])%MAX_GENERATED_NAME_NUMBER + 1
	return fmt.Sprintf("player-%03d", num)
}

func (s *peerNoLobby) Process(ctx context.Context, p *peer, msg protocol.ClientMessage) error {
	var err error
	switch m := msg.(type) {
	case protocol.Create:
		err = s.handleCreate(ctx, p, m)
	case protocol.Join:
		err = s.handleJoin(ctx, p, m)
	case protocol.Leave:
		// do nothing to make this idempotent
		// there should really be feedback to the client somehow but that's currently
		// not in the spec and not a priority to add right now
		return nil
	case protocol.SealRequest:
		// should match sealRejection's first check
		err = sendWithTimeout(ctx, p, protocol.SealFailure{Code: protocol.NotInLobby, Reason: "not in a lobby"})
	default:
		return fmt.Errorf("unexpected %v while not in a lobby", msg.Type())
	}

	// if a connectFailure happened, keep the connection open
	connFailure, found := errors.AsType[*connectFailure](err)
	if found {
		connFailure.log(p)
		return nil
	}
	return err
}

func (s *peerNoLobby) handleCreate(ctx context.Context, p *peer, msg protocol.Create) error {
	// create the lobby object which we will use if successful
	lobby, lobErr := newLobby(p.server, *msg.Name, msg.Password)
	if lobErr != nil {
		return rejectConnect(ctx, p, *msg.Name, lobErr.code, lobErr.message)
	}

	// publish the lobby and join atomically
	if err := lobby.Open(ctx, p); err != nil {
		return err
	}

	p.state = &peerInLobby{}
	return nil
}

func (s *peerNoLobby) handleJoin(ctx context.Context, p *peer, msg protocol.Join) error {
	if msg.Name == "" {
		return s.handleQuickJoin(ctx, p)
	}

	// joining a lobby with a password should have its own rate limit, implement this eventually
	lob, ok := p.server.lobbies.Load(msg.Name)
	if !ok {
		return rejectConnect(ctx, p, msg.Name, protocol.LobbyNotFound, "lobby not found")
	}

	if err := lob.Join(ctx, p, msg.Password); err != nil {
		return fmt.Errorf("failed to join lobby: %w", err)
	}

	p.state = &peerInLobby{}
	return nil
}

// joins a quick-play lobby. password is ignored since quick-play lobbies never have one
func (s *peerNoLobby) handleQuickJoin(ctx context.Context, p *peer) error {
	// lobby is returned locked and was checked to have room, so the join can't be rejected for being full or sealed
	lob := p.server.FindQuickLobby()
	err := lob.joinLocked(ctx, p)
	if err != nil && len(lob.id_map) == 0 {
		// p's connection failed on an empty lobby (probably one just made for it). remove it, like lobby.Open does
		lob.sealLocked(protocol.Seal{Code: protocol.SealServerError, Reason: "failed to join quick-play lobby"})
	}
	lob.mu.Unlock()

	if err != nil {
		// %v rather than %w, since this is a send error and never a connectFailure, so the connection is closed
		return fmt.Errorf("failed to join quick-play lobby: %v", err)
	}

	p.state = &peerInLobby{}
	return nil
}

func (s *peerInLobby) Process(ctx context.Context, p *peer, msg protocol.ClientMessage) error {
	var err error
	switch m := msg.(type) {
	case protocol.Leave:
		err = s.handleLeave(p)
	case protocol.RelayMessage: // Offer, Answer, Candidate
		err = s.handleRelay(ctx, p, m)
	case protocol.SealRequest:
		err = s.handleSealRequest(ctx, p)
	case protocol.Create:
		err = rejectConnect(ctx, p, *m.Name, protocol.AlreadyInLobby, "already in a lobby")
	case protocol.Join:
		err = rejectConnect(ctx, p, m.Name, protocol.AlreadyInLobby, "already in a lobby")
	default:
		return fmt.Errorf("unexpected %v while in a lobby", msg.Type())
	}

	// if a connectFailure happened, keep the connection open
	connFailure, found := errors.AsType[*connectFailure](err)
	if found {
		connFailure.log(p)
		return nil
	}
	return err
}

func (s *peerInLobby) handleLeave(p *peer) error {
	// idempotent, fine if p was already kicked
	p.lobby.Leave(p)

	// reset fields here and not in lobby.Leave since p owns them and should be the only one to change them,
	// but p.lobby.Leave on p can be used by other peers
	p.lobby = nil
	p.state = &peerNoLobby{}
	return nil
}

func (s *peerInLobby) handleRelay(ctx context.Context, p *peer, msg protocol.RelayMessage) error {
	return p.lobby.Relay(ctx, p, msg)
}

func (s *peerInLobby) handleSealRequest(ctx context.Context, p *peer) error {
	return p.lobby.SealRequest(ctx, p)
}
