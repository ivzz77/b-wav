package lobbyservice

import (
	"context"
	"crypto/subtle"
	"fmt"
	"log/slog"
	"maps"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

const (
	LOBBY_NAME_MAX_LENGTH     = 40
	LOBBY_PASSWORD_MAX_LENGTH = 50
	LOBBY_MAX_PEERS           = 2
	LOBBY_MIN_PEERS_TO_START  = 2
	LOBBY_SEND_TIMEOUT        = 5 * time.Second
	SEAL_AFTER_JOIN_TIME      = 2 * time.Second // seal requests are rejected for this long after a join

	LOBBY_ID_OFFSET = 10000 // see README.md for limits, any sane number should be fine
)

type lobby struct {
	server   *lobbyServer
	name     string
	password string

	sealed bool

	next_id int
	id_map  map[int]*peer
	hostId  int // smallest id in id_map, 0 when the lobby is empty
	mu      sync.Mutex

	lastJoinTime time.Time // time of the most recent successful join

	cached_peers []CachedPeer
	cache_mu     sync.RWMutex
}

type lobbyCreateError struct {
	code    protocol.ConnectFailureCode
	message string
}

func (e *lobbyCreateError) Error() string {
	return e.message
}

// connectFailure is returned when a CREATE/JOIN was rejected and the client was already sent a CONNECT_FAILURE. The
// connection is still healthy, so this error should not close it.
type connectFailure struct {
	msg protocol.ConnectFailure
}

func (e *connectFailure) Error() string {
	return fmt.Sprintf("connect to %q failed: %s", e.msg.Name, e.msg.Reason)
}

func (e *connectFailure) log(p *peer) {
	slog.Info("connect rejected", "peer", p, "lobby", e.msg.Name, "code", e.msg.Code, "reason", e.msg.Reason)
}

// rejectConnect sends a CONNECT_FAILURE to p. Returns a connectFailure error if the client received the message, or a send error if
// it didn't (connection died). Never returns both, useful to check if the connection should be killed or not
func rejectConnect(ctx context.Context, p *peer, name string, code protocol.ConnectFailureCode, reason string) error {
	failure := protocol.ConnectFailure{Name: name, Code: code, Reason: reason}
	if err := sendWithTimeout(ctx, p, failure); err != nil {
		return err
	}
	return &connectFailure{msg: failure}
}

func newLobby(server *lobbyServer, name, password string) (*lobby, *lobbyCreateError) {
	//name and password validitiy check, currently not in spec
	if len(name) == 0 || len(name) > LOBBY_NAME_MAX_LENGTH {
		return nil, &lobbyCreateError{
			code:    protocol.InvalidName,
			message: "invalid lobby name",
		}
	}
	if len(password) > LOBBY_PASSWORD_MAX_LENGTH {
		return nil, &lobbyCreateError{
			code:    protocol.InvalidName, // OOPS no special code for invalid password
			message: "invalid lobby password",
		}
	}
	return &lobby{
		server:   server,
		name:     name,
		password: password,
		next_id:  LOBBY_ID_OFFSET,
		id_map:   make(map[int]*peer),
	}, nil
}

// creates an unnamed quick-play lobby. Skips newLobby's validation, which rejects empty names so that
// CREATE can never make a lobby that looks like a quick-play one.
func newQuickLobby(server *lobbyServer) *lobby {
	return &lobby{
		server:  server,
		name:    "",
		next_id: LOBBY_ID_OFFSET,
		id_map:  make(map[int]*peer),
	}
}

func (l *lobby) IsQuickPlay() bool {
	return l.name == ""
}

func (l *lobby) Name() string {
	return l.name
}

// implements slog.LogValuer, so logs can pass the lobby itself. Only reads fields that never change, so it is safe
// without the lock. Quick-play lobbies have no name, so they're told apart by address
func (l *lobby) LogValue() slog.Value {
	if l.IsQuickPlay() {
		return slog.StringValue(fmt.Sprintf("quick-play@%p", l))
	}
	return slog.StringValue(l.name)
}

type CachedPeer struct {
	Username  string
	PublicKey []byte
}

// Returns a snapshot of peers currently in the lobby. Returned cache is sorted by ID/join order. Read only
func (l *lobby) Peers() []CachedPeer {
	l.cache_mu.RLock()
	defer l.cache_mu.RUnlock()
	return l.cached_peers
}

// get the sorted list of peers in the lobby right now. hold the lock before calling
func (l *lobby) sortedPeers() []*peer {
	peers := make([]*peer, 0, len(l.id_map))
	for _, id := range slices.Sorted(maps.Keys(l.id_map)) {
		peers = append(peers, l.id_map[id])
	}
	return peers
}

// update the peers cache. should be called after join/leave which is already holding the lock (so peers
// themselves dont change during the update).
func (l *lobby) updateCachedPeers() {
	sortedPeers := l.sortedPeers()
	new_cache := make([]CachedPeer, 0, len(sortedPeers))
	for _, p := range sortedPeers {
		new_cache = append(new_cache, CachedPeer{Username: p.name, PublicKey: p.publicKey})
	}
	// update atomically
	l.cache_mu.Lock()
	defer l.cache_mu.Unlock()
	l.cached_peers = new_cache
}

// private means "password protected"
func (l *lobby) Private() bool {
	return len(l.password) > 0
}

func (l *lobby) Join(ctx context.Context, p *peer, password string) error {
	// password is currently static, don't need to lock yet
	if l.Private() && !l.passwordMatches(password) {
		return rejectConnect(ctx, p, l.Name(), protocol.IncorrectPassword, "invalid password")
	}

	return l.JoinNoPassword(ctx, p)
}

// verify password in constant time, so response timing doesn't reveal how much of a guess was right.
// apparently this is a real attack that can happen, might as well fix it instead of leaving it
func (l *lobby) passwordMatches(password string) bool {
	if len(password) > LOBBY_PASSWORD_MAX_LENGTH {
		return false
	}
	var want, got [LOBBY_PASSWORD_MAX_LENGTH]byte
	copy(want[:], l.password)
	copy(got[:], password)

	sameLength := subtle.ConstantTimeEq(int32(len(l.password)), int32(len(password)))
	return subtle.ConstantTimeCompare(want[:], got[:])&sameLength == 1
}

// publish a new lobby to the server's lobby map and join as the first peer and host. Atomic operation
func (l *lobby) Open(ctx context.Context, p *peer) error {
	l.mu.Lock()
	defer l.mu.Unlock()

	if _, loaded := l.server.lobbies.LoadOrStore(l.Name(), l); loaded {
		return rejectConnect(ctx, p, l.Name(), protocol.LobbyExists, "lobby already exists")
	}

	if err := l.joinLocked(ctx, p); err != nil {
		// can't be full or sealed since nobody else could reach it, so p's connection failed. remove the empty lobby
		l.sealLocked(protocol.Seal{Code: protocol.SealServerError, Reason: "failed to join newly created lobby"})
		// %v rather than %w, so this is never mistaken for a connectFailure and the connection is closed
		return fmt.Errorf("failed to join newly created lobby: %v", err)
	}
	slog.Info("lobby created", "lobby", l, "private", l.Private(), "host", p)
	return nil
}

// join without a password check
func (l *lobby) JoinNoPassword(ctx context.Context, p *peer) error {
	// following data is dynamic, so lock
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.joinLocked(ctx, p)
}

// join for a caller already holding the lobby lock (also skips password check)
func (l *lobby) joinLocked(ctx context.Context, p *peer) error {
	if len(l.id_map) >= LOBBY_MAX_PEERS {
		return rejectConnect(ctx, p, l.Name(), protocol.LobbyFull, "lobby is full")
	}
	if l.sealed {
		return rejectConnect(ctx, p, l.Name(), protocol.LobbySealed, "lobby is sealed")
	}

	// assign an id to this peer
	peer_id := l.next_id
	l.next_id++

	// create a snapshot of peers already in the lobby, sorted by id
	snapshot := make([]protocol.Peer, 0, len(l.id_map))
	for _, other_peer_id := range slices.Sorted(maps.Keys(l.id_map)) {
		other_peer := l.id_map[other_peer_id]
		snapshot = append(snapshot, protocol.Peer{
			ID:        other_peer_id,
			Username:  other_peer.name,
			PublicKey: other_peer.publicKey,
		})
	}

	// send to the new peer first, so a failed join can be cancelled easily
	if err := sendWithTimeout(ctx, p, protocol.ConnectSuccess{Name: l.Name(), ID: peer_id, Peers: snapshot}); err != nil {
		return err
	}

	// join for real
	l.id_map[peer_id] = p
	p.lobby = l
	// ids only increase, so a new peer is only the host when the lobby was empty
	if l.hostId == 0 {
		l.hostId = peer_id
	}
	l.lastJoinTime = time.Now()

	l.updateCachedPeers()
	slog.Info("peer joined", "lobby", l, "id", peer_id, "peer", p, "host_id", l.hostId, "peers", len(l.id_map))

	// notify existing peers concurrently. the join has already happened, so don't let the new peer's context
	// cancel these writes, since cancelling a websocket write closes the other peer's connection
	notifyCtx := context.WithoutCancel(ctx)
	notification := protocol.PeerConnect{ID: peer_id, Username: p.Name(), PublicKey: p.publicKey}

	var wg sync.WaitGroup
	for other_peer_id, other_peer := range l.id_map {
		if other_peer_id == peer_id {
			continue
		}
		wg.Go(func() {
			if err := sendWithTimeout(notifyCtx, other_peer, notification); err != nil {
				l.kick(other_peer)
			}
		})
	}
	// wait before unlocking so that later lobby messages can't be sent before these
	wg.Wait()

	return nil
}

// Removes a peer from the lobby and notifies remaining peers. Idempotent, does nothing if not in lobby.
// Only modifies state owned by the lobby, not any peer state. Do not call while holding the lobby lock
func (l *lobby) Leave(p *peer) {
	l.mu.Lock()
	defer l.mu.Unlock()

	peer_id, ok := l.idOf(p)
	if !ok {
		return // not in this lobby
	}

	delete(l.id_map, peer_id)
	l.updateCachedPeers()
	slog.Info("peer left", "lobby", l, "id", peer_id, "peer", p, "peers", len(l.id_map))

	// last one out removes the lobby. sealing (rather than only removing it) to make sure essential sealing
	// logic is always ran. Prevents a peer that already loaded this lobby and is waiting on the lock from joining
	if len(l.id_map) == 0 {
		l.hostId = 0
		l.sealLocked(protocol.Seal{Code: protocol.SealServerError, Reason: "all peers left"})
		return
	}

	// host left, so the next smallest id takes over
	if peer_id == l.hostId {
		l.hostId = slices.Min(slices.Collect(maps.Keys(l.id_map)))
		slog.Info("host changed", "lobby", l, "host_id", l.hostId)
	}

	// notify remaining peers concurrently. nothing cancels a leave, so there's no parent context is required
	notifyCtx := context.Background()
	notification := protocol.PeerDisconnect{ID: peer_id}

	var wg sync.WaitGroup
	for _, other_peer := range l.id_map {
		wg.Go(func() {
			if err := sendWithTimeout(notifyCtx, other_peer, notification); err != nil {
				l.kick(other_peer)
			}
		})
	}
	// wait before unlocking so that later lobby messages can't be sent before these
	wg.Wait()
}

// remove an unresponsive peer from the lobby. Kills connection immediately to not mess with things
func (l *lobby) kick(p *peer) {
	slog.Warn("kicking unresponsive peer", "peer", p, "lobby", l)
	p.conn.CloseNow()
	// separate goroutine since the caller may hold the lobby lock
	go l.Leave(p)
}

// returns p's id in this lobby. hold lobby lock before calling
// O(n) where n = "# of peers", but peers are probably small
func (l *lobby) idOf(p *peer) (int, bool) {
	for id, other_peer := range l.id_map {
		if other_peer == p {
			return id, true
		}
	}
	return 0, false
}

// forwards msg from p to the peer it is addressed to, rewriting its id to p's id. Messages addressed to a peer
// that isn't in the lobby (one that just left) are silently dropped.
// Only returns an error if p itself is no longer in the lobby.
func (l *lobby) Relay(ctx context.Context, p *peer, msg protocol.RelayMessage) error {
	l.mu.Lock()
	defer l.mu.Unlock()

	src_id, ok := l.idOf(p)
	if !ok {
		return fmt.Errorf("relay %v: sender is not in lobby %q", msg.Type(), l.Name())
	}
	// once sealed, the WebRTC mesh is final. either all clients are already connected (the host should have
	// waited for this peer to connect, and SEAL_AFTER_JOIN_TIME gives it time to hear about this client) or
	// the server is killing this lobby
	dest_id := msg.Destination()
	if l.sealed {
		slog.Debug("relay dropped", "type", msg.Type(), "lobby", l, "from", src_id, "to", dest_id, "reason", "lobby sealed")
		return nil
	}

	dest, ok := l.id_map[dest_id]
	if !ok {
		slog.Debug("relay dropped", "type", msg.Type(), "lobby", l, "from", src_id, "to", dest_id, "reason", "unknown destination")
		return nil
	}
	if dest == p {
		slog.Debug("relay dropped", "type", msg.Type(), "lobby", l, "from", src_id, "to", dest_id, "reason", "addressed to self")
		return nil
	}

	if err := sendWithTimeout(context.WithoutCancel(ctx), dest, msg.WithSource(src_id)); err != nil {
		l.kick(dest)
		return nil
	}
	slog.Debug("relay", append([]any{"type", msg.Type(), "lobby", l, "from", src_id, "to", dest_id}, relayDetails(msg)...)...)
	return nil
}

// relayDetails returns extra log attributes for a relayed WebRTC message. Candidates log the candidate line itself
// (its type, host/srflx/relay, and address), offers and answers how many candidates they carry inline. Debug only:
// candidates contain IP addresses
func relayDetails(msg protocol.RelayMessage) []any {
	switch m := msg.(type) {
	case protocol.Candidate:
		return []any{"mid", *m.Mid, "index", *m.Index, "candidate", *m.SDP}
	case protocol.Offer:
		return sdpDetails(*m.Offer)
	case protocol.Answer:
		return sdpDetails(*m.Answer)
	}
	return nil
}

func sdpDetails(sdp string) []any {
	return []any{"sdp_bytes", len(sdp), "sdp_candidates", strings.Count(sdp, "a=candidate")}
}

// SealRequest handles a SEAL_REQUEST from p. If p is allowed to seal, the lobby is sealed with GAME_STARTING.
// Otherwise only p is sent SEAL_FAILURE, and the connection stays open. Only returns an error if sending
// to p failed.
func (l *lobby) SealRequest(ctx context.Context, p *peer) error {
	// hold the lock across the checks and the seal, so nothing (e.g. a join) can change the lobby in between
	l.mu.Lock()
	defer l.mu.Unlock()

	if rejection := l.sealRejection(p); rejection != nil {
		slog.Info("seal rejected", "lobby", l, "peer", p, "code", rejection.Code, "reason", rejection.Reason)
		return sendWithTimeout(ctx, p, *rejection)
	}

	l.sealLocked(protocol.Seal{Code: protocol.SealGameStarting, Reason: "game starting"})
	return nil
}

// sealRejection returns why p may not seal the lobby right now, or nil if it may. Hold lobby lock before calling
func (l *lobby) sealRejection(p *peer) *protocol.SealFailure {
	if _, ok := l.idOf(p); !ok {
		// state machine should prevent this
		slog.Warn("peer tried to seal a lobby it isn't in (shouldn't be possible)", "peer", p, "lobby", l)
		return &protocol.SealFailure{Code: protocol.NotInLobby, Reason: "not in a lobby"}
	}
	if l.sealed {
		return &protocol.SealFailure{Code: protocol.AlreadySealed, Reason: "lobby is already sealed"}
	}
	if l.id_map[l.hostId] != p {
		return &protocol.SealFailure{Code: protocol.NotHost, Reason: "only the host can seal the lobby"}
	}
	if time.Since(l.lastJoinTime) < SEAL_AFTER_JOIN_TIME {
		return &protocol.SealFailure{Code: protocol.RecentJoin, Reason: "a peer joined too recently"}
	}
	return nil
}

// Seals the lobby for any reason. Use from the server. Will remove the lobby from the lobbyMap.
//
// Call externally only (this locks the lobby lock)
func (l *lobby) Seal(msg protocol.Seal) {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.sealLocked(msg)
}

// sealLocked is Seal for a caller already holding the lobby lock
func (l *lobby) sealLocked(msg protocol.Seal) {
	if l.sealed {
		return
	}
	l.sealed = true
	slog.Info("lobby sealed", "lobby", l, "code", msg.Code, "reason", msg.Reason, "peers", len(l.id_map))

	// remove from the server now, so the name is free for a new lobby even while peers are still disconnecting.
	if l.IsQuickPlay() {
		// locking quickMu while holding l.mu is safe since FindQuickLobby only ever TryLocks lobbies
		l.server.removeQuickLobby(l)
	} else {
		// CompareAndDelete, so a newer lobby with the same name is never removed
		l.server.lobbies.CompareAndDelete(l.Name(), l)
	}

	// notify every peer. nothing cancels a seal, so there's no parent context
	notifyCtx := context.Background()

	var wg sync.WaitGroup
	for _, other_peer := range l.id_map {
		wg.Go(func() {
			if err := sendWithTimeout(notifyCtx, other_peer, msg); err != nil {
				l.kick(other_peer)
			}
		})
	}
	// wait before unlocking so that later lobby messages can't be sent before these
	wg.Wait()
}

// sends a message, giving up after LOBBY_SEND_TIMEOUT. giving up will close the connection to this peer
func sendWithTimeout(ctx context.Context, p *peer, msg protocol.ServerMessage) error {
	ctx, cancel := context.WithTimeout(ctx, LOBBY_SEND_TIMEOUT)
	defer cancel()
	return p.Send(ctx, msg)
}

// type-safe wrapper around sync.Map (which is itself thread safe)
type lobbyMap struct {
	lobbies sync.Map
}

// wrapper methods for all the methods, I probably wont use all of them, but I already wasted my time writing them,
// so they're here now
func (m *lobbyMap) Clear() {
	m.lobbies.Clear()
}

func (m *lobbyMap) CompareAndDelete(key string, old *lobby) (deleted bool) {
	return m.lobbies.CompareAndDelete(key, old)
}

func (m *lobbyMap) CompareAndSwap(key string, old, new *lobby) (swapped bool) {
	return m.lobbies.CompareAndSwap(key, old, new)
}

func (m *lobbyMap) Delete(key string) {
	m.lobbies.Delete(key)
}

func (m *lobbyMap) Load(key string) (l *lobby, ok bool) {
	v, ok := m.lobbies.Load(key)
	l, _ = v.(*lobby) // v is nil if the key was absent
	return l, ok
}

func (m *lobbyMap) LoadAndDelete(key string) (l *lobby, loaded bool) {
	v, ok := m.lobbies.LoadAndDelete(key)
	l, _ = v.(*lobby) // v is nil if the key was absent
	return l, ok
}

func (m *lobbyMap) LoadOrStore(key string, l *lobby) (actual *lobby, loaded bool) {
	v, loaded := m.lobbies.LoadOrStore(key, l)
	return v.(*lobby), loaded
}

func (m *lobbyMap) Range(f func(key string, l *lobby) bool) {
	m.lobbies.Range(func(key, value any) bool {
		return f(key.(string), value.(*lobby))
	})
}

func (m *lobbyMap) Store(key string, l *lobby) {
	m.lobbies.Store(key, l)
}

func (m *lobbyMap) Swap(key string, l *lobby) (old *lobby, loaded bool) {
	v, loaded := m.lobbies.Swap(key, l)
	old, _ = v.(*lobby) // v is nil if the key was absent
	return old, loaded
}
