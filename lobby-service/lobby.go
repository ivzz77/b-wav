package lobbyservice

import (
	"context"
	"errors"
	"maps"
	"slices"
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

	LOBBY_ID_OFFSET = 10000 // see README.md for limits, any sane number should be fine
)

type lobby struct {
	name     string
	password string

	sealed bool

	next_id int
	id_map  map[int]*peer
	mu      sync.Mutex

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

func newLobby(name, password string) (*lobby, *lobbyCreateError) {
	// checks to make sure name and password are valid. Pass the right error code if not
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
		name:     name,
		password: password,
		next_id:  LOBBY_ID_OFFSET,
		id_map:   make(map[int]*peer),
	}, nil
}

func (l *lobby) Name() string {
	return l.name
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
	if l.Private() && l.password != password {
		failureResponse := protocol.ConnectFailure{Name: l.Name(), Reason: "invalid password", Code: protocol.IncorrectPassword}
		return errors.Join(errors.New("invalid password"), p.Send(ctx, failureResponse))
	}

	return l.JoinNoPassword(ctx, p)
}

// join without a password check
func (l *lobby) JoinNoPassword(ctx context.Context, p *peer) error {
	// following data is dynamic, so lock
	l.mu.Lock()
	defer l.mu.Unlock()

	if len(l.id_map) >= LOBBY_MAX_PEERS {
		failureResponse := protocol.ConnectFailure{Name: l.Name(), Reason: "lobby is full", Code: protocol.LobbyFull}
		return errors.Join(errors.New("lobby is full"), p.Send(ctx, failureResponse))
	}
	if l.sealed {
		failureResponse := protocol.ConnectFailure{Name: l.Name(), Reason: "lobby is sealed", Code: protocol.LobbySealed}
		return errors.Join(errors.New("lobby is sealed"), p.Send(ctx, failureResponse))
	}

	// assign an id to this peer
	peer_id := l.next_id
	l.next_id++

	// create a snapshot of peers already in the lobby
	old_peers := l.sortedPeers()

	snapshot := make([]protocol.Peer, 0, len(l.id_map))
	for _, other_peer := range old_peers {
		snapshot = append(snapshot, protocol.Peer{
			ID:        other_peer.id,
			Username:  other_peer.name,
			PublicKey: other_peer.publicKey,
		})
	}

	// send to the new peer first, so nobody else hears about a join that failed
	if err := sendWithTimeout(ctx, p, protocol.ConnectSuccess{Name: l.Name(), ID: peer_id, Peers: snapshot}); err != nil {
		return err
	}

	// join for real
	l.id_map[peer_id] = p
	p.id = peer_id
	p.lobby = l

	l.updateCachedPeers()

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
				// separate goroutine since lobby lock is held until this method returns
				go l.Leave(other_peer)
			}
		})
	}
	// wait before unlocking so that later lobby messages can't be sent before these
	wg.Wait()

	return nil
}

// Leave removes a peer from the lobby
func (l *lobby) Leave(p *peer) {
	// TODO: implement
}

// sends a message, giving up after LOBBY_SEND_TIMEOUT. giving up closes the peer's connection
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
