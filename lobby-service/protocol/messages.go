// Package protocol encodes and decodes the JSON messages exchanged between the
// lobby service and its clients.
//
// This file contains the structured data defined in ../README.md. It should always
// be kept in sync with the README.md file, and the README.md file should be
// considered the source of truth for the data structures.
//
// The package performs no I/O: [Decode] turns raw JSON received from a client into a
// typed [ClientMessage], and [Encode] turns a typed [ServerMessage] into raw JSON
// ready to be sent.
package protocol

import (
	"encoding/json/jsontext"
	"encoding/json/v2"
	"errors"
	"fmt"
)

var (
	// ErrMissingField is returned by Decode when a required field is absent or null.
	ErrMissingField = errors.New("missing required field")
	// ErrUnknownType is returned by Decode when the message type is unknown or is
	// not one a client may send.
	ErrUnknownType = errors.New("unknown message type")
)

// Type identifies the kind of a message, sent as the "type" field of every message.
type Type int

const (
	TypeAuthRequest    Type = 0
	TypeAuthChallenge  Type = 1
	TypeAuthResponse   Type = 2
	TypeAuthSuccess    Type = 3
	TypeAuthFailure    Type = 4
	TypeCreate         Type = 5
	TypeJoin           Type = 6
	TypeLeave          Type = 7
	TypeConnectSuccess Type = 8
	TypeConnectFailure Type = 9
	TypePeerConnect    Type = 10
	TypePeerDisconnect Type = 11
	TypeOffer          Type = 12
	TypeAnswer         Type = 13
	TypeCandidate      Type = 14
	TypeSealRequest    Type = 15
	TypeSeal           Type = 16
	TypeSealFailure    Type = 17
)

var typeNames = [...]string{
	TypeAuthRequest:    "AUTH_REQUEST",
	TypeAuthChallenge:  "AUTH_CHALLENGE",
	TypeAuthResponse:   "AUTH_RESPONSE",
	TypeAuthSuccess:    "AUTH_SUCCESS",
	TypeAuthFailure:    "AUTH_FAILURE",
	TypeCreate:         "CREATE",
	TypeJoin:           "JOIN",
	TypeLeave:          "LEAVE",
	TypeConnectSuccess: "CONNECT_SUCCESS",
	TypeConnectFailure: "CONNECT_FAILURE",
	TypePeerConnect:    "PEER_CONNECT",
	TypePeerDisconnect: "PEER_DISCONNECT",
	TypeOffer:          "OFFER",
	TypeAnswer:         "ANSWER",
	TypeCandidate:      "CANDIDATE",
	TypeSealRequest:    "SEAL_REQUEST",
	TypeSeal:           "SEAL",
	TypeSealFailure:    "SEAL_FAILURE",
}

// String returns the protocol name of t, such as "JOIN".
func (t Type) String() string {
	if t >= 0 && int(t) < len(typeNames) {
		return typeNames[t]
	}
	return fmt.Sprintf("Type(%d)", int(t))
}

// ConnectFailureCode is the reason a CREATE or JOIN failed.
type ConnectFailureCode int

const (
	InvalidName       ConnectFailureCode = 1
	LobbyExists       ConnectFailureCode = 2
	LobbyNotFound     ConnectFailureCode = 3
	IncorrectPassword ConnectFailureCode = 4
	LobbyFull         ConnectFailureCode = 5
	LobbySealed       ConnectFailureCode = 6
	AlreadyInLobby    ConnectFailureCode = 7
	TooManyLobbies    ConnectFailureCode = 8
)

// SealCode is the reason a lobby was sealed.
type SealCode int

const (
	SealGameStarting   SealCode = 0
	SealServerShutdown SealCode = 1
	SealLobbyTimeout   SealCode = 2
	SealServerError    SealCode = 3
)

// SealFailureCode is the reason a SEAL_REQUEST was rejected.
type SealFailureCode int

const (
	NotInLobby    SealFailureCode = 1
	NotHost       SealFailureCode = 2
	RecentJoin    SealFailureCode = 3
	AlreadySealed SealFailureCode = 4
)

// Message is implemented by every message struct in this package.
type Message interface {
	// Type returns the message's type, sent as its "type" field.
	Type() Type
}

// ClientMessage is a message a client sends to the server. Decode returns one;
// use a type switch to find out which.
//
// Required fields are pointers, so a field missing from the JSON can be told
// apart from one set to its zero value. Decode guarantees they are non-nil.
type ClientMessage interface {
	Message
	// validate reports every required field that is nil.
	validate() error
}

// ServerMessage is a message the server sends to a client. Encode accepts one.
type ServerMessage interface {
	Message
	serverMessage()
}

// Client → server messages.

// AuthRequest is sent by a client immediately after connecting.
type AuthRequest struct {
	PublicKey *[]byte `json:"public_key"` // RSA (2048-4096 bit) public key, DER SubjectPublicKeyInfo; required
	Username  string  `json:"username"`   // optional; empty means auto-generate
}

// AuthResponse carries the client's signature of the AuthChallenge nonce.
type AuthResponse struct {
	Signature *[]byte `json:"signature"` // required
}

// Create requests a new lobby.
type Create struct {
	Name     *string `json:"name"`     // required (may still be empty; see InvalidName)
	Password string  `json:"password"` // optional
}

// Join requests joining a lobby. An empty Name joins a quick-play lobby.
type Join struct {
	Name     string `json:"name"`     // optional
	Password string `json:"password"` // optional
}

// Leave requests leaving the current lobby.
type Leave struct{}

// SealRequest is sent by the host to seal its lobby.
type SealRequest struct{}

// Relayed messages (client → server → client). When received, ID is the
// destination peer; when sent, ID is the source peer. All fields are required,
// both when decoding and when encoding.

// Offer is a WebRTC offer.
type Offer struct {
	ID    *int    `json:"id"`
	Offer *string `json:"offer"`
}

// Answer is a WebRTC answer.
type Answer struct {
	ID     *int    `json:"id"`
	Answer *string `json:"answer"`
}

// Candidate is a WebRTC ICE candidate.
type Candidate struct {
	ID    *int    `json:"id"`
	Mid   *string `json:"mid"`
	Index *int    `json:"index"`
	SDP   *string `json:"sdp"`
}

// Server → client messages.

// AuthChallenge carries a random nonce for the client to sign.
type AuthChallenge struct {
	Nonce []byte `json:"nonce"`
}

// AuthSuccess reports successful authentication.
type AuthSuccess struct {
	Username string `json:"username"`
}

// AuthFailure reports failed authentication.
type AuthFailure struct {
	Reason string `json:"reason"`
}

// Peer describes another client in a lobby.
type Peer struct {
	ID        int    `json:"id"`
	Username  string `json:"username"`
	PublicKey []byte `json:"public_key"`
}

// ConnectSuccess reports that the client joined (or created) a lobby.
type ConnectSuccess struct {
	Name  string `json:"name"`
	ID    int    `json:"id"`
	Peers []Peer `json:"peers"` // nil is encoded as []
}

// ConnectFailure reports that a CREATE or JOIN failed.
type ConnectFailure struct {
	Name   string             `json:"name"`
	Code   ConnectFailureCode `json:"code"`
	Reason string             `json:"reason"`
}

// PeerConnect announces a new client in the lobby.
type PeerConnect struct {
	ID        int    `json:"id"`
	Username  string `json:"username"`
	PublicKey []byte `json:"public_key"`
}

// PeerDisconnect announces that a client left the lobby.
type PeerDisconnect struct {
	ID int `json:"id"`
}

// Seal announces that the lobby is sealed.
type Seal struct {
	Code   SealCode `json:"code"`
	Reason string   `json:"reason"`
}

// SealFailure reports that a SEAL_REQUEST was rejected.
type SealFailure struct {
	Code   SealFailureCode `json:"code"`
	Reason string          `json:"reason"`
}

func (AuthRequest) Type() Type    { return TypeAuthRequest }
func (AuthChallenge) Type() Type  { return TypeAuthChallenge }
func (AuthResponse) Type() Type   { return TypeAuthResponse }
func (AuthSuccess) Type() Type    { return TypeAuthSuccess }
func (AuthFailure) Type() Type    { return TypeAuthFailure }
func (Create) Type() Type         { return TypeCreate }
func (Join) Type() Type           { return TypeJoin }
func (Leave) Type() Type          { return TypeLeave }
func (ConnectSuccess) Type() Type { return TypeConnectSuccess }
func (ConnectFailure) Type() Type { return TypeConnectFailure }
func (PeerConnect) Type() Type    { return TypePeerConnect }
func (PeerDisconnect) Type() Type { return TypePeerDisconnect }
func (Offer) Type() Type          { return TypeOffer }
func (Answer) Type() Type         { return TypeAnswer }
func (Candidate) Type() Type      { return TypeCandidate }
func (SealRequest) Type() Type    { return TypeSealRequest }
func (Seal) Type() Type           { return TypeSeal }
func (SealFailure) Type() Type    { return TypeSealFailure }

func (m AuthRequest) validate() error  { return required(m.PublicKey, "public_key") }
func (m AuthResponse) validate() error { return required(m.Signature, "signature") }
func (m Create) validate() error       { return required(m.Name, "name") }
func (Join) validate() error           { return nil }
func (Leave) validate() error          { return nil }
func (SealRequest) validate() error    { return nil }

func (m Offer) validate() error {
	return errors.Join(required(m.ID, "id"), required(m.Offer, "offer"))
}

func (m Answer) validate() error {
	return errors.Join(required(m.ID, "id"), required(m.Answer, "answer"))
}

func (m Candidate) validate() error {
	return errors.Join(
		required(m.ID, "id"),
		required(m.Mid, "mid"),
		required(m.Index, "index"),
		required(m.SDP, "sdp"),
	)
}

// RelayMessage is a message the server forwards from one client to another (Offer, Answer, Candidate). It is both a
// ClientMessage and a ServerMessage, and is only valid once Decode has checked its required fields.
type RelayMessage interface {
	ClientMessage
	ServerMessage
	// Destination returns the id of the peer the client addressed the message to.
	Destination() int
	// WithSource returns a copy of the message with its id replaced by the sending peer's id, ready to send to the
	// destination. The original message is not modified.
	WithSource(id int) RelayMessage
}

func (m Offer) Destination() int     { return *m.ID }
func (m Answer) Destination() int    { return *m.ID }
func (m Candidate) Destination() int { return *m.ID }

// value receivers, so m is already a copy
func (m Offer) WithSource(id int) RelayMessage     { m.ID = &id; return m }
func (m Answer) WithSource(id int) RelayMessage    { m.ID = &id; return m }
func (m Candidate) WithSource(id int) RelayMessage { m.ID = &id; return m }

// required returns an error wrapping ErrMissingField if p is nil.
func required[T any](p *T, name string) error {
	if p == nil {
		return fmt.Errorf("%w: %q", ErrMissingField, name)
	}
	return nil
}

func (AuthChallenge) serverMessage()  {}
func (AuthSuccess) serverMessage()    {}
func (AuthFailure) serverMessage()    {}
func (ConnectSuccess) serverMessage() {}
func (ConnectFailure) serverMessage() {}
func (PeerConnect) serverMessage()    {}
func (PeerDisconnect) serverMessage() {}
func (Offer) serverMessage()          {}
func (Answer) serverMessage()         {}
func (Candidate) serverMessage()      {}
func (Seal) serverMessage()           {}
func (SealFailure) serverMessage()    {}

// Decode parses a raw JSON message received from a client.
//
// It returns an error wrapping ErrMissingField if "type" or a required data field
// is absent or null, ErrUnknownType if the type is unknown or server-only, or the
// underlying JSON error if the input is malformed. Optional fields that are absent
// are left as their zero value. A missing "data" is treated as an empty object.
func Decode(b []byte) (ClientMessage, error) {
	var env struct {
		Type *Type          `json:"type"`
		Data jsontext.Value `json:"data"`
	}
	if err := json.Unmarshal(b, &env); err != nil {
		return nil, fmt.Errorf("protocol: decode: %w", err)
	}
	if env.Type == nil {
		return nil, fmt.Errorf("protocol: decode: %w: %q", ErrMissingField, "type")
	}
	t := *env.Type
	data := []byte(env.Data)
	if len(data) == 0 {
		data = []byte("{}")
	}

	var (
		msg ClientMessage
		err error
	)
	switch t {
	case TypeAuthRequest:
		msg, err = decodeData[AuthRequest](data)
	case TypeAuthResponse:
		msg, err = decodeData[AuthResponse](data)
	case TypeCreate:
		msg, err = decodeData[Create](data)
	case TypeJoin:
		msg, err = decodeData[Join](data)
	case TypeLeave:
		msg, err = decodeData[Leave](data)
	case TypeOffer:
		msg, err = decodeData[Offer](data)
	case TypeAnswer:
		msg, err = decodeData[Answer](data)
	case TypeCandidate:
		msg, err = decodeData[Candidate](data)
	case TypeSealRequest:
		msg, err = decodeData[SealRequest](data)
	default:
		return nil, fmt.Errorf("protocol: decode: %w: %d (%v)", ErrUnknownType, int(t), t)
	}
	if err != nil {
		return nil, fmt.Errorf("protocol: decode %v: %w", t, err)
	}
	return msg, nil
}

// decodeData unmarshals data into a message M and checks its required fields.
func decodeData[M ClientMessage](data []byte) (ClientMessage, error) {
	var m M
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, err
	}
	if err := m.validate(); err != nil {
		return nil, err
	}
	return m, nil
}

// Encode serializes m into a raw JSON message ready to be sent to a client.
//
// For relayed messages (Offer, Answer, Candidate), every field must be non-nil;
// otherwise Encode returns an error wrapping ErrMissingField.
func Encode(m ServerMessage) ([]byte, error) {
	if m == nil {
		return nil, errors.New("protocol: encode: nil message")
	}
	if c, ok := m.(ClientMessage); ok {
		if err := c.validate(); err != nil {
			return nil, fmt.Errorf("protocol: encode %v: %w", m.Type(), err)
		}
	}
	b, err := json.Marshal(struct {
		Type Type          `json:"type"`
		Data ServerMessage `json:"data"`
	}{m.Type(), m})
	if err != nil {
		return nil, fmt.Errorf("protocol: encode %v: %w", m.Type(), err)
	}
	return b, nil
}
