package lobbyservice

import (
	"context"
	"crypto/ed25519"
	"crypto/rand"
	"crypto/sha256"
	"encoding/binary"
	"errors"
	"fmt"
	"sync"

	"github.com/coder/websocket"
	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

const (
	CHALLENGE_RANDOM_SIZE     = 32
	USERNAME_MAX_LENGTH       = 30
	MAX_GENERATED_NAME_NUMBER = 999
)

type peer struct {
	conn   *websocket.Conn
	server *lobbyServer
	state  peerState

	publicKey ed25519.PublicKey
	name      string

	lobby *lobby
	id    int
}

func newPeer(conn *websocket.Conn, server *lobbyServer) *peer {
	return &peer{
		conn:   conn,
		server: server,
		state:  &peerUnauthenticated{},
		id:     0, // uninitalized, 0 is invalid
	}
}

func (peer *peer) Read(ctx context.Context) (protocol.ClientMessage, error) {
	msgType, data, err := peer.conn.Read(ctx)
	if err != nil {
		return nil, fmt.Errorf("failed to read message: %w", err)
	}
	// json messages only
	if msgType != websocket.MessageText {
		return nil, fmt.Errorf("unexpected message type: %v", msgType)
	}

	msg, err := protocol.Decode(data)
	if err != nil {
		return nil, fmt.Errorf("failed to decode message: %w", err)
	}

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
	return nil
}

func (p *peer) IsUnauthenticated() bool {
	_, ok := p.state.(*peerUnauthenticated)
	return ok
}

func (peer *peer) InLobby() bool {
	return peer.lobby != nil
}

// type-safe wrapper around sync.Map, keyed by public key
type peerMap struct {
	peers sync.Map
}

func (m *peerMap) Delete(key [ed25519.PublicKeySize]byte) {
	m.peers.Delete(key)
}

func (m *peerMap) LoadOrStore(key [ed25519.PublicKeySize]byte, p *peer) (actual *peer, loaded bool) {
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
	if len(*msg.PublicKey) != ed25519.PublicKeySize {
		failureResponse := protocol.AuthFailure{Reason: "invalid public key size"}
		return errors.Join(errors.New("invalid public key size"), p.Send(ctx, failureResponse))
	}

	// Silently trim the username. Client should enforce this but if it doesn't then whatever.
	if len(msg.Username) > USERNAME_MAX_LENGTH {
		msg.Username = msg.Username[:USERNAME_MAX_LENGTH]
	}

	// accept message fields
	p.publicKey = ed25519.PublicKey(*msg.PublicKey)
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
	if !ed25519.Verify(p.publicKey, s.challenge, *msg.Signature) {
		failureResponse := protocol.AuthFailure{Reason: "invalid signature"}
		return errors.Join(errors.New("invalid signature"), p.Send(ctx, failureResponse))
	}

	// register peer as connected, checking for an existing connection in one
	// atomic step
	key := [ed25519.PublicKeySize]byte(p.publicKey)
	if _, alreadyConnected := p.server.connectedPeers.LoadOrStore(key, p); alreadyConnected {
		failureResponse := protocol.AuthFailure{Reason: "already connected"}
		return errors.Join(errors.New("already connected"), p.Send(ctx, failureResponse))
	}

	if p.name == "" {
		p.name = generateName(p.publicKey)
	}
	if err := p.Send(ctx, protocol.AuthSuccess{Username: p.name}); err != nil {
		p.server.connectedPeers.Delete(key)
		return err
	}

	p.state = &peerNoLobby{}
	return nil
}

func (s *peerNoLobby) Process(ctx context.Context, p *peer, msg protocol.ClientMessage) error {
	return nil
}

// generateName returns a default username which is always the same for a given
// public key. Different keys may share a name.
func generateName(publicKey ed25519.PublicKey) string {
	hash := sha256.Sum256(publicKey)
	num := binary.BigEndian.Uint64(hash[:8])%MAX_GENERATED_NAME_NUMBER + 1
	return fmt.Sprintf("player-%03d", num)
}
