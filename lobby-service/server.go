package lobbyservice

import (
	"context"
	"fmt"
	"log"
	"net/http"

	"github.com/ivzz77/b-wav/lobby-service/protocol"

	"github.com/coder/websocket"
)

type peer struct {
	conn  *websocket.Conn
	id    int
	lobby *lobby
}

func newPeer(conn *websocket.Conn) *peer {
	return &peer{
		conn: conn,
		id:   0, // uninitalized, 0 is invalid
	}
}

type lobbyServer struct {
	lobbies lobbyMap
}

func (server *lobbyServer) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	conn, err := websocket.Accept(w, r, nil)
	if err != nil {
		log.Printf("Failed to accept websocket connection: %v", err)
		return
	}
	defer conn.CloseNow() // force close if we fail to do so later

	// see https://go.dev/blog/context
	// ctx, cancel := context.WithCancel(context.Background())
	// defer cancel()

	// TODO: add a peerState struct to hold the state of the peer
	// follow the state design pattern
	// three states: unauthenticated, noLobby, inLobby
	// each state has a process func which handles the messages for that state,
	// and rejects messages that are not valid for that state
	// a rejection ends the connection

	// peer := newPeer(conn)

	conn.Close(websocket.StatusNormalClosure, "")
}

func (peer *peer) readMsg(ctx context.Context) (protocol.ClientMessage, error) {
	msgType, data, error := peer.conn.Read(ctx)
	if error != nil {
		return nil, fmt.Errorf("failed to read message: %w", error)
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
