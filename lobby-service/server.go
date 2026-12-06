package lobbyservice

import (
	"context"
	"crypto/ed25519"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/coder/websocket"
	"golang.org/x/time/rate"
)

const (
	// origin of the server stored in ENV
	// include scheme, exclude path and port, e.g. "wss://example.com", otherwise client will (should) reject the challenge
	ENV_LOBBY_ORIGIN = "LOBBY_ORIGIN"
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
}

func NewLobbyServer() (*lobbyServer, error) {
	origin := strings.ToLower(os.Getenv(ENV_LOBBY_ORIGIN))
	if origin == "" {
		return nil, errors.New(ENV_LOBBY_ORIGIN + " is not set")
	}
	return &lobbyServer{
		origin: origin,
	}, nil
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
	defer server.connectedPeers.Delete([ed25519.PublicKeySize]byte(peer.publicKey))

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

	conn.Close(closeStatus, closeReason)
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
