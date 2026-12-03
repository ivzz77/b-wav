package lobbyservice

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"

	"github.com/coder/websocket"
	"github.com/coder/websocket/wsjson"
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
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	peer := newPeer(conn)

	// TODO: make msg data (first return) an interface type and call a method on it to handle the message,
	// which will be implemented by each message type
	_, err = peer.readMsg(ctx)
	if err != nil {
		log.Printf("Failed to read message: %v", err)
		return
	}

	conn.Close(websocket.StatusNormalClosure, "")
}

func (peer *peer) readMsg(ctx context.Context) (any, error) {
	var val *incomingMessage
	err := wsjson.Read(ctx, peer.conn, &val)
	if err != nil {
		return nil, err
	}

	if val == nil || val.Type == nil {
		return nil, errors.New("received message with a missing type")
	}

	var data any
	switch *val.Type {
	case CREATE:
		data = &createData{}
	case JOIN:
		data = &joinData{}
	case CONNECT_SUCCESS:
		data = &connectSuccessData{}
	case CONNECT_FAILURE:
		data = &connectFailureData{}
	case PEER_CONNECT, PEER_DISCONNECT:
		data = &peerData{}
	case OFFER:
		data = &offerData{}
	case ANSWER:
		data = &answerData{}
	case CANDIDATE:
		data = &candidateData{}
	case SEAL:
		data = &sealData{}
	default:
		return nil, fmt.Errorf("received message with unknown type: %v", *val.Type)
	}

	return decodeMessageData(val.Data, data)
}

func decodeMessageData(raw json.RawMessage, target any) (any, error) {
	if err := json.Unmarshal(raw, target); err != nil {
		return nil, fmt.Errorf("failed to unmarshal %T: %w", target, err)
	}
	return target, nil
}
