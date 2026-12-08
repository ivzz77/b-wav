package lobbyservice

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"slices"
	"sync"
	"time"

	"github.com/coder/websocket"
	"golang.org/x/time/rate"
)

const (
	// time a client has to complete authentication
	AUTH_TIMEOUT = 30 * time.Second
	// time between keepalive pings
	PING_INTERVAL = 30 * time.Second
	// time a client has to answer a ping
	PING_TIMEOUT = 15 * time.Second

	// see golang.org/x/time/rate or the coder/websocket echo sample
	RATE_LIMIT_INTERVAL = time.Millisecond * 100
	RATE_BURST_LIMIT    = 10
)

type lobbyServer struct {
	origin         string
	lobbies        lobbyMap
	connectedPeers peerMap

	// quick-play lobbies have no name, so they live here instead of in lobbies.
	// Lock order: quickMu may only TryLock a lobby's lock, while a lobby's lock may be held while locking quickMu.
	quickLobbies []*lobby
	quickMu      sync.Mutex
}

func NewLobbyServer(origin string) *lobbyServer {
	return &lobbyServer{
		origin: origin,
	}
}

func (server *lobbyServer) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{
		InsecureSkipVerify: true, // TODO: use OriginPatterns instead
	})
	if err != nil {
		slog.Warn("failed to accept websocket connection", "addr", r.RemoteAddr, "err", err)
		return
	}
	defer conn.CloseNow() // force close if we fail to do so later
	slog.Debug("connection accepted", "addr", r.RemoteAddr)

	// see coder/websocket sample code
	limiter := rate.NewLimiter(rate.Every(RATE_LIMIT_INTERVAL), RATE_BURST_LIMIT)

	peer := newPeer(conn, server, r.RemoteAddr)
	// see https://go.dev/blog/context
	// not r.Context(), which is unreliable once the connection is hijacked
	ctx, cancel := context.WithCancel(context.Background()) // no deadline
	defer cancel()

	if err := server.authenticate(ctx, peer, limiter); err != nil {
		slog.Info("authentication failed", "peer", peer, "err", err)
		conn.Close(websocket.StatusPolicyViolation, "authentication failed")
		return
	}
	// remove peer from connectedPeers when leaving
	defer server.connectedPeers.Delete(peer.keyID)

	go keepAlive(ctx, conn)

	// sent to the client when closing, defaults to normal but set to a violation if an error happens
	closeStatus, closeReason := websocket.StatusNormalClosure, ""

	for {
		// rate limit
		if err := limiter.Wait(ctx); err != nil {
			slog.Warn("rate limit failed?", "peer", peer, "err", err)
			break
		}

		// read
		msg, err := peer.Read(ctx)
		if err != nil {
			status := websocket.CloseStatus(err)
			switch {
			case errors.Is(err, errInvalidMessage):
				slog.Warn("closing connection after invalid message", "peer", peer, "err", err)
				closeStatus = websocket.StatusPolicyViolation
				closeReason = "invalid message"
			case status == websocket.StatusNormalClosure || status == websocket.StatusGoingAway:
				slog.Info("peer disconnected", "peer", peer)
			default:
				slog.Warn("connection ended", "peer", peer, "err", err)
			}
			break
		}

		// response
		err = peer.state.Process(ctx, peer, msg)
		if err != nil {
			slog.Warn("closing connection after failed message", "peer", peer, "msg_type", msg.Type(), "err", err)
			closeStatus = websocket.StatusPolicyViolation
			closeReason = "failed to process " + msg.Type().String()
			break
		}
	}

	// cleanup if peer was in a lobby, treat it as if sending a leave message
	if peer.InLobby() {
		peer.lobby.Leave(peer)
	}

	slog.Debug("connection closed", "peer", peer, "status", closeStatus, "reason", closeReason)
	conn.Close(closeStatus, closeReason)
}

// Returns a quick-play lobby with room to start a game, creating one if none exists. The returned
// lobby's lock is HELD, so a join can happen before anyone else fills it; the caller must unlock it (use joinLocked)
//
// Locked lobbies are assumed to be full (or being sealed) and are skipped. This uses TryLock instead of Lock
// since sealLocked holds a lobby lock while locking quickMu, so blocking here could deadlock.
//
// Playes joining in very quick succession may not find each other
func (server *lobbyServer) FindQuickLobby() *lobby {
	server.quickMu.Lock()
	defer server.quickMu.Unlock()

	for _, l := range server.quickLobbies {
		if !l.mu.TryLock() {
			continue
		}
		if !l.sealed && len(l.id_map) < LOBBY_MIN_PEERS_TO_START {
			return l
		}
		l.mu.Unlock()
	}

	l := newQuickLobby(server)
	l.mu.Lock() // uncontended, nobody else can see it yet
	server.quickLobbies = append(server.quickLobbies, l)
	slog.Info("quick-play lobby created", "lobby", l, "open_quick_lobbies", len(server.quickLobbies))
	return l
}

// removeQuickLobby removes l from the quick-play list. Does nothing if l isn't in it. Safe to call while holding l's lock
func (server *lobbyServer) removeQuickLobby(l *lobby) {
	server.quickMu.Lock()
	defer server.quickMu.Unlock()
	server.quickLobbies = slices.DeleteFunc(server.quickLobbies, func(other *lobby) bool { return other == l })
}

// authenticate processes messages until the peer leaves the unauthenticated
// state, failing if that takes longer than AUTH_TIMEOUT.
func (server *lobbyServer) authenticate(ctx context.Context, p *peer, limiter *rate.Limiter) error {
	// deadline only for this loop
	authCtx, cancel := context.WithTimeout(ctx, AUTH_TIMEOUT)
	defer cancel()

	for p.IsUnauthenticated() {
		if err := limiter.Wait(authCtx); err != nil {
			return err
		}
		msg, err := p.Read(authCtx)
		if err != nil {
			return err
		}
		if err := p.state.Process(authCtx, p, msg); err != nil {
			return err
		}
	}
	return nil
}

func keepAlive(ctx context.Context, conn *websocket.Conn) {
	ticker := time.NewTicker(PING_INTERVAL)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			pingCtx, cancel := context.WithTimeout(ctx, PING_TIMEOUT)
			err := conn.Ping(pingCtx)
			cancel()
			if err != nil {
				conn.CloseNow()
				return
			}
		}
	}
}
