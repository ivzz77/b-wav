package protocol

import (
	"errors"
	"reflect"
	"testing"
)

func TestDecode(t *testing.T) {
	tests := []struct {
		name string
		in   string
		want ClientMessage
	}{
		{
			name: "auth request",
			in:   `{"type":0,"data":{"public_key":"AQID","username":"alice"}}`,
			want: AuthRequest{PublicKey: new([]byte{1, 2, 3}), Username: "alice"},
		},
		{
			name: "auth request without username",
			in:   `{"type":0,"data":{"public_key":"AQID"}}`,
			want: AuthRequest{PublicKey: new([]byte{1, 2, 3})},
		},
		{
			name: "auth response",
			in:   `{"type":2,"data":{"signature":"BAUG"}}`,
			want: AuthResponse{Signature: new([]byte{4, 5, 6})},
		},
		{
			name: "create",
			in:   `{"type":5,"data":{"name":"room","password":"pw"}}`,
			want: Create{Name: new("room"), Password: "pw"},
		},
		{
			name: "create without password",
			in:   `{"type":5,"data":{"name":"room"}}`,
			want: Create{Name: new("room")},
		},
		{
			name: "join",
			in:   `{"type":6,"data":{"name":"room","password":"pw"}}`,
			want: Join{Name: "room", Password: "pw"},
		},
		{
			name: "join without data",
			in:   `{"type":6}`,
			want: Join{},
		},
		{
			name: "leave",
			in:   `{"type":7,"data":{}}`,
			want: Leave{},
		},
		{
			name: "offer",
			in:   `{"type":12,"data":{"id":3,"offer":"o"}}`,
			want: Offer{ID: new(3), Offer: new("o")},
		},
		{
			name: "answer",
			in:   `{"type":13,"data":{"id":2,"answer":"a"}}`,
			want: Answer{ID: new(2), Answer: new("a")},
		},
		{
			name: "candidate",
			in:   `{"type":14,"data":{"id":2,"mid":"m","index":0,"sdp":"s"}}`,
			want: Candidate{ID: new(2), Mid: new("m"), Index: new(0), SDP: new("s")},
		},
		{
			name: "seal request without data",
			in:   `{"type":15}`,
			want: SealRequest{},
		},
		{
			name: "unknown members ignored",
			in:   `{"type":12,"extra":1,"data":{"id":3,"offer":"o","extra":true}}`,
			want: Offer{ID: new(3), Offer: new("o")},
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := Decode([]byte(tt.in))
			if err != nil {
				t.Fatalf("Decode(%s) error: %v", tt.in, err)
			}
			if !reflect.DeepEqual(got, tt.want) {
				t.Errorf("Decode(%s) = %#v, want %#v", tt.in, got, tt.want)
			}
		})
	}
}

func TestDecodeErrors(t *testing.T) {
	tests := []struct {
		name    string
		in      string
		wantErr error // nil means any error
	}{
		{"missing type", `{"data":{}}`, ErrMissingField},
		{"null type", `{"type":null}`, ErrMissingField},
		{"missing public key", `{"type":0,"data":{"username":"a"}}`, ErrMissingField},
		{"missing signature", `{"type":2}`, ErrMissingField},
		{"create missing name", `{"type":5,"data":{"password":"pw"}}`, ErrMissingField},
		{"candidate missing index", `{"type":14,"data":{"id":2,"mid":"m","sdp":"s"}}`, ErrMissingField},
		{"offer null id", `{"type":12,"data":{"id":null,"offer":"o"}}`, ErrMissingField},
		{"answer without data", `{"type":13}`, ErrMissingField},
		{"unknown type", `{"type":99,"data":{}}`, ErrUnknownType},
		{"server-only type", `{"type":1,"data":{"nonce":"AQID"}}`, ErrUnknownType},
		{"invalid base64", `{"type":0,"data":{"public_key":"!!not base64!!"}}`, nil},
		{"wrong field type", `{"type":12,"data":{"id":"3","offer":"o"}}`, nil},
		{"wrong type type", `{"type":"6"}`, nil},
		{"duplicate key", `{"type":6,"type":7}`, nil},
		{"malformed json", `{"type":6`, nil},
		{"non-object data", `{"type":6,"data":5}`, nil},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := Decode([]byte(tt.in))
			if err == nil {
				t.Fatalf("Decode(%s) = %#v, want error", tt.in, got)
			}
			if tt.wantErr != nil && !errors.Is(err, tt.wantErr) {
				t.Errorf("Decode(%s) error = %v, want %v", tt.in, err, tt.wantErr)
			}
		})
	}
}

func TestEncode(t *testing.T) {
	tests := []struct {
		name string
		in   ServerMessage
		want string
	}{
		{
			name: "auth challenge",
			in:   AuthChallenge{Nonce: []byte{1, 2, 3}},
			want: `{"type":1,"data":{"nonce":"AQID"}}`,
		},
		{
			name: "auth success",
			in:   AuthSuccess{Username: "alice"},
			want: `{"type":3,"data":{"username":"alice"}}`,
		},
		{
			name: "auth failure",
			in:   AuthFailure{Reason: "bad"},
			want: `{"type":4,"data":{"reason":"bad"}}`,
		},
		{
			name: "connect success with nil peers",
			in:   ConnectSuccess{Name: "room", ID: 2},
			want: `{"type":8,"data":{"name":"room","id":2,"peers":[]}}`,
		},
		{
			name: "connect success with empty peers",
			in:   ConnectSuccess{Name: "room", ID: 2, Peers: []Peer{}},
			want: `{"type":8,"data":{"name":"room","id":2,"peers":[]}}`,
		},
		{
			name: "connect success with peers",
			in: ConnectSuccess{Name: "room", ID: 3, Peers: []Peer{
				{ID: 2, Username: "bob", PublicKey: []byte{1, 2, 3}},
			}},
			want: `{"type":8,"data":{"name":"room","id":3,"peers":[{"id":2,"username":"bob","public_key":"AQID"}]}}`,
		},
		{
			name: "connect failure",
			in:   ConnectFailure{Name: "room", Code: LobbyFull, Reason: "full"},
			want: `{"type":9,"data":{"name":"room","code":5,"reason":"full"}}`,
		},
		{
			name: "peer connect",
			in:   PeerConnect{ID: 3, Username: "carol", PublicKey: []byte{4, 5, 6}},
			want: `{"type":10,"data":{"id":3,"username":"carol","public_key":"BAUG"}}`,
		},
		{
			name: "peer disconnect",
			in:   PeerDisconnect{ID: 3},
			want: `{"type":11,"data":{"id":3}}`,
		},
		{
			name: "offer",
			in:   Offer{ID: new(2), Offer: new("o")},
			want: `{"type":12,"data":{"id":2,"offer":"o"}}`,
		},
		{
			name: "answer",
			in:   Answer{ID: new(2), Answer: new("a")},
			want: `{"type":13,"data":{"id":2,"answer":"a"}}`,
		},
		{
			name: "candidate",
			in:   Candidate{ID: new(2), Mid: new("m"), Index: new(1), SDP: new("s")},
			want: `{"type":14,"data":{"id":2,"mid":"m","index":1,"sdp":"s"}}`,
		},
		{
			name: "seal zero value",
			in:   Seal{},
			want: `{"type":16,"data":{"code":0,"reason":""}}`,
		},
		{
			name: "seal failure",
			in:   SealFailure{Code: NotHost, Reason: "not host"},
			want: `{"type":17,"data":{"code":2,"reason":"not host"}}`,
		},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := Encode(tt.in)
			if err != nil {
				t.Fatalf("Encode(%#v) error: %v", tt.in, err)
			}
			if string(got) != tt.want {
				t.Errorf("Encode(%#v) = %s, want %s", tt.in, got, tt.want)
			}
		})
	}
}

func TestEncodeNil(t *testing.T) {
	if _, err := Encode(nil); err == nil {
		t.Error("Encode(nil) succeeded, want error")
	}
}

func TestEncodeMissingField(t *testing.T) {
	for _, m := range []ServerMessage{
		Offer{Offer: new("o")},
		Answer{ID: new(2)},
		Candidate{ID: new(2), Mid: new("m"), SDP: new("s")},
	} {
		if _, err := Encode(m); !errors.Is(err, ErrMissingField) {
			t.Errorf("Encode(%#v) error = %v, want %v", m, err, ErrMissingField)
		}
	}
}

// Relayed messages must survive a decode → encode round trip unchanged.
func TestRelayRoundTrip(t *testing.T) {
	for _, in := range []string{
		`{"type":12,"data":{"id":2,"offer":"o"}}`,
		`{"type":13,"data":{"id":2,"answer":"a"}}`,
		`{"type":14,"data":{"id":2,"mid":"m","index":0,"sdp":"s"}}`,
	} {
		msg, err := Decode([]byte(in))
		if err != nil {
			t.Fatalf("Decode(%s) error: %v", in, err)
		}
		out, err := Encode(msg.(ServerMessage))
		if err != nil {
			t.Fatalf("Encode(%#v) error: %v", msg, err)
		}
		if string(out) != in {
			t.Errorf("round trip of %s = %s", in, out)
		}
	}
}

func TestTypeString(t *testing.T) {
	if got := TypeJoin.String(); got != "JOIN" {
		t.Errorf("TypeJoin.String() = %q, want %q", got, "JOIN")
	}
	if got := Type(99).String(); got != "Type(99)" {
		t.Errorf("Type(99).String() = %q, want %q", got, "Type(99)")
	}
}
