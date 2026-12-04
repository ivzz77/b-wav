package lobbyservice

import (
	"errors"
	"sync"
)

const LOBBY_MAX_PEERS = 2

type lobby struct {
	name     string
	password string
	peers    []*peer
	sealed   bool
	mu       sync.Mutex
}

func (l *lobby) Name() string {
	return l.name
}

// private means "password protected"
func (l *lobby) Private() bool {
	return len(l.password) > 0
}

func (l *lobby) Join(peer *peer, password string) error {
	// password is currently static, don't need to lock yet
	if l.Private() && l.password != password {
		return errors.New("incorrect password")
	}

	// following data is dynamic, so lock
	l.mu.Lock()
	defer l.mu.Unlock()

	if len(l.peers) >= LOBBY_MAX_PEERS {
		return errors.New("lobby is full")
	}
	if l.sealed {
		return errors.New("joining is disabled")
	}

	l.peers = append(l.peers, peer)
	// TODO: send a message to all peers that a new peer has joined
	return nil
}

// type-safe wrapper around sync.Map (which is itself thread safe)
type lobbyMap struct {
	lobbies sync.Map
}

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
