package lobbyservice

import (
	"context"
	"crypto/ed25519"
	"errors"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/coder/websocket"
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
	PING_TIMEOUT = 10 * time.Second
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
		log.Printf("Failed to accept websocket connection: %v", err)
		return
	}
	defer conn.CloseNow() // force close if we fail to do so later

	peer := newPeer(conn, server)
	// see https://go.dev/blog/context
	// not r.Context(), which is unreliable once the connection is hijacked
	ctx, cancel := context.WithCancel(context.Background()) // no deadline
	defer cancel()

	if err := server.authenticate(ctx, peer); err != nil {
		log.Printf("Authentication failed: %v", err)
		conn.Close(websocket.StatusPolicyViolation, "authentication failed")
		return
	}
	// remove peer from connectedPeers when leaving
	defer server.connectedPeers.Delete([ed25519.PublicKeySize]byte(peer.publicKey))

	go keepAlive(ctx, conn)

	for {
		msg, err := peer.Read(ctx)
		if err != nil {
			log.Printf("Connection ended: %v", err)
			break
		}

		// TODO: process msg
		_ = msg
	}

	conn.Close(websocket.StatusNormalClosure, "")
}

// authenticate processes messages until the peer leaves the unauthenticated
// state, failing if that takes longer than AUTH_TIMEOUT.
func (server *lobbyServer) authenticate(ctx context.Context, p *peer) error {
	// deadline only for this loop
	authCtx, cancel := context.WithTimeout(ctx, AUTH_TIMEOUT)
	defer cancel()

	for p.IsUnauthenticated() {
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
