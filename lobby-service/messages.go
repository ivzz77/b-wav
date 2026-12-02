package lobbyservice

// This file contains the structured data defined in the README.md in this subdirectory.
// This file should always be kept in sync with the README.md file, and the README.md file
// should be considered the source of truth for the data structures.

import "encoding/json"

type incomingMessage struct {
	Type *MessageType    `json:"type"`
	Data json.RawMessage `json:"data"`
}

type MessageType int

const (
	CREATE          MessageType = 0
	JOIN            MessageType = 1
	CONNECT_SUCCESS MessageType = 2
	CONNECT_FAILURE MessageType = 3
	PEER_CONNECT    MessageType = 4
	PEER_DISCONNECT MessageType = 5
	OFFER           MessageType = 6
	ANSWER          MessageType = 7
	CANDIDATE       MessageType = 8
	SEAL            MessageType = 9
)

type createData struct {
	Name     string `json:"name"`
	Password string `json:"password"`
}

type joinData struct {
	Name     string `json:"name"`
	Password string `json:"password"`
}

type connectSuccessData struct {
	Name string `json:"name"`
	ID   int    `json:"id"`
}

type connectFailureData struct {
	Name   string `json:"name"`
	Reason string `json:"reason"`
}

type peerData struct {
	ID int `json:"id"`
}

type offerData struct {
	ID    int    `json:"id"`
	Offer string `json:"offer"`
}

type answerData struct {
	ID     int    `json:"id"`
	Answer string `json:"answer"`
}

type candidateData struct {
	ID    int    `json:"id"`
	Mid   string `json:"mid"`
	Index int    `json:"index"`
	SDP   string `json:"sdp"`
}

type sealData struct{}
