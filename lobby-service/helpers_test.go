package lobbyservice

// Test harness: launches a lobby server per test and provides a minimal WebSocket client that speaks the
// protocol from the client's side. Helpers perform protocol steps and return what they received; checking
// those values is left to the tests (signal is the one exception, see its comment).

import (
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"fmt"
	"net/http/httptest"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/coder/websocket"
	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

const (
	// origin the test server is created with, and which every nonce must end with
	testOrigin = "ws://lobby.test"
	// upper bound on how long a single client may take for its whole test
	testClientTimeout = 10 * time.Second
	// how long expectNothing waits for a message that shouldn't arrive
	quietPeriod = 200 * time.Millisecond
)

// testServer is a lobby server running for a single test.
type testServer struct {
	url    string       // ws:// URL clients dial
	server *lobbyServer // the server itself, for inspecting its state
}

// newTestServer starts a fresh lobby server for this test only. The server is closed automatically when the
// test ends.
func newTestServer(t *testing.T) *testServer {
	t.Helper()
	server := NewLobbyServer(testOrigin)
	srv := httptest.NewServer(server)
	t.Cleanup(srv.Close)
	return &testServer{url: "ws" + strings.TrimPrefix(srv.URL, "http"), server: server}
}

// lobbyExists reports whether a lobby with this name is in the server's lobby map, i.e. whether it can
// still be found and joined.
func lobbyExists(s *testServer, name string) bool {
	_, ok := s.server.lobbies.Load(name)
	return ok
}

// quickLobbyCount returns how many quick-play lobbies the server currently lists.
func quickLobbyCount(s *testServer) int {
	s.server.quickMu.Lock()
	defer s.server.quickMu.Unlock()
	return len(s.server.quickLobbies)
}

// testClient is one simulated game client connected to the lobby server.
type testClient struct {
	t    *testing.T
	ctx  context.Context
	conn *websocket.Conn

	pub  []byte // DER SubjectPublicKeyInfo, as sent in AUTH_REQUEST
	priv *rsa.PrivateKey

	username string // set by authenticate
	id       int    // set by the test from CONNECT_SUCCESS; used by signal

	// every message (or the final read error) from the connection, filled by a background reader. Reads go
	// through this channel rather than conn.Read, because coder/websocket closes the connection when a Read's
	// context expires, and expectNothing needs to time out without killing the client.
	inbox chan received
}

type received struct {
	msgType websocket.MessageType
	data    []byte
	err     error
}

// dial connects a new client with a freshly generated key pair. The connection is closed normally when the
// test ends.
func dial(t *testing.T, s *testServer) *testClient {
	t.Helper()
	url := s.url
	ctx, cancel := context.WithTimeout(t.Context(), testClientTimeout)

	priv, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		cancel()
		t.Fatalf("generate key: %v", err)
	}
	pub, err := x509.MarshalPKIXPublicKey(&priv.PublicKey)
	if err != nil {
		cancel()
		t.Fatalf("marshal public key: %v", err)
	}

	conn, _, err := websocket.Dial(ctx, url, nil)
	if err != nil {
		cancel()
		t.Fatalf("dial %s: %v", url, err)
	}

	c := &testClient{t: t, ctx: ctx, conn: conn, pub: pub, priv: priv, inbox: make(chan received)}
	go c.readLoop()

	t.Cleanup(func() {
		conn.Close(websocket.StatusNormalClosure, "test finished")
		cancel() // also stops readLoop if it's waiting to hand off a message
	})
	return c
}

// readLoop moves messages from the connection to c.inbox until the connection ends. Runs in its own
// goroutine, so it never calls t.Fatal; errors are passed along for the test goroutine to report.
func (c *testClient) readLoop() {
	for {
		msgType, data, err := c.conn.Read(c.ctx)
		select {
		case c.inbox <- received{msgType, data, err}:
		case <-c.ctx.Done():
			return
		}
		if err != nil {
			return
		}
	}
}

// name used in failure messages
func (c *testClient) String() string {
	if c.username != "" {
		return c.username
	}
	return "unauthenticated client"
}

// send encodes msg as {"type": ..., "data": ...} and writes it. This is the reverse of protocol.Decode.
func (c *testClient) send(msg protocol.Message) {
	c.t.Helper()
	data, err := json.Marshal(struct {
		Type protocol.Type    `json:"type"`
		Data protocol.Message `json:"data"`
	}{msg.Type(), msg})
	if err != nil {
		c.t.Fatalf("%v: encode %v: %v", c, msg.Type(), err)
	}
	if err := c.conn.Write(c.ctx, websocket.MessageText, data); err != nil {
		c.t.Fatalf("%v: send %v: %v", c, msg.Type(), err)
	}
}

// readRaw reads the next message and splits it into its type and undecoded data.
func (c *testClient) readRaw() (protocol.Type, jsontext.Value) {
	c.t.Helper()
	select {
	case r := <-c.inbox:
		return c.decodeEnvelope(r)
	case <-c.ctx.Done():
		c.t.Fatalf("%v: timed out waiting for a message: %v", c, c.ctx.Err())
		panic("unreachable")
	}
}

// expectNothing fails the test if c receives any message within quietPeriod. The connection stays usable.
// Fatal rather than Errorf: the stray message has been consumed, so later expects would be out of step.
func expectNothing(c *testClient) {
	c.t.Helper()
	select {
	case r := <-c.inbox:
		gotType, data := c.decodeEnvelope(r)
		c.t.Fatalf("%v: expected no message, got %v: %s", c, gotType, data)
	case <-time.After(quietPeriod):
	}
}

// decodeEnvelope checks a received message is a readable text message and splits it into type and data.
func (c *testClient) decodeEnvelope(r received) (protocol.Type, jsontext.Value) {
	c.t.Helper()
	if r.err != nil {
		c.t.Fatalf("%v: read: %v", c, r.err)
	}
	if r.msgType != websocket.MessageText {
		c.t.Fatalf("%v: expected a text message, got %v", c, r.msgType)
	}
	var env struct {
		Type protocol.Type  `json:"type"`
		Data jsontext.Value `json:"data"`
	}
	if err := json.Unmarshal(r.data, &env); err != nil {
		c.t.Fatalf("%v: decode envelope %s: %v", c, r.data, err)
	}
	return env.Type, env.Data
}

// expect reads the next message, fails the test if it is not of type M, and returns it decoded. This is the
// reverse of protocol.Encode. (A function rather than a method, since methods can't have type parameters.)
func expect[M protocol.Message](c *testClient) M {
	c.t.Helper()
	var want M
	gotType, data := c.readRaw()
	if gotType != want.Type() {
		c.t.Fatalf("%v: expected %v, got %v: %s", c, want.Type(), gotType, data)
	}
	var msg M
	if err := json.Unmarshal(data, &msg); err != nil {
		c.t.Fatalf("%v: decode %v %s: %v", c, gotType, data, err)
	}
	return msg
}

// checkEqual reports a test error if got and want are not deeply equal.
func checkEqual(t *testing.T, what string, got, want any) {
	t.Helper()
	if !reflect.DeepEqual(got, want) {
		t.Errorf("%s: got %#v, want %#v", what, got, want)
	}
}

type authResult struct {
	Challenge protocol.AuthChallenge
	Success   protocol.AuthSuccess
}

// authenticate runs the authentication flow: AUTH_REQUEST, then AUTH_CHALLENGE, then AUTH_RESPONSE (the
// whole nonce signed), then AUTH_SUCCESS. It only fails if a message has the wrong type; the values received
// are returned for the test to check.
func authenticate(c *testClient, username string) authResult {
	c.t.Helper()
	c.send(protocol.AuthRequest{PublicKey: new([]byte(c.pub)), Username: username})
	challenge := expect[protocol.AuthChallenge](c)

	c.send(protocol.AuthResponse{Signature: new(signNonce(c.t, c.priv, challenge.Nonce))})
	success := expect[protocol.AuthSuccess](c)

	c.username = success.Username
	return authResult{Challenge: challenge, Success: success}
}

// signal simulates WebRTC signaling between two clients in the same lobby and checks that the server relays
// every message correctly: delivered to the addressed peer, id rewritten to the sender's id, payload
// unchanged. Both clients' ids must be set. This is the one helper that checks values, since signaling is
// always the same and has no effect on lobby behavior.
//
// Sequence: OFFER (offerer to answerer), ANSWER (answerer to offerer), then each side sends `candidates`
// CANDIDATEs to the other.
func signal(offerer, answerer *testClient, candidates int) {
	t := offerer.t
	t.Helper()

	// payloads name their sender, so a misrouted message can't pass by accident
	offer := "offer from " + offerer.username
	offerer.send(protocol.Offer{ID: new(answerer.id), Offer: new(offer)})
	gotOffer := expect[protocol.Offer](answerer)
	checkEqual(t, fmt.Sprintf("%v: OFFER id", answerer), *gotOffer.ID, offerer.id)
	checkEqual(t, fmt.Sprintf("%v: OFFER payload", answerer), *gotOffer.Offer, offer)

	answer := "answer from " + answerer.username
	answerer.send(protocol.Answer{ID: new(offerer.id), Answer: new(answer)})
	gotAnswer := expect[protocol.Answer](offerer)
	checkEqual(t, fmt.Sprintf("%v: ANSWER id", offerer), *gotAnswer.ID, answerer.id)
	checkEqual(t, fmt.Sprintf("%v: ANSWER payload", offerer), *gotAnswer.Answer, answer)

	// like the README's "par" block: both sides send their candidates, then both read the other's
	sendCandidates(offerer, answerer, candidates)
	sendCandidates(answerer, offerer, candidates)
	expectCandidates(answerer, offerer, candidates)
	expectCandidates(offerer, answerer, candidates)
}

// testCandidate returns the i-th candidate `from` sends to the peer with id `to`.
func testCandidate(from *testClient, to, i int) protocol.Candidate {
	return protocol.Candidate{
		ID:    new(to),
		Mid:   new(fmt.Sprintf("mid-%d from %s", i, from.username)),
		Index: new(i),
		SDP:   new(fmt.Sprintf("sdp-%d from %s", i, from.username)),
	}
}

func sendCandidates(from, to *testClient, n int) {
	from.t.Helper()
	for i := range n {
		from.send(testCandidate(from, to.id, i))
	}
}

// expectCandidates reads n candidates on `to` and checks each one came from `from`, unchanged.
func expectCandidates(to, from *testClient, n int) {
	t := to.t
	t.Helper()
	for i := range n {
		got := expect[protocol.Candidate](to)
		// what `from` sent, with the id rewritten to the sender
		want := testCandidate(from, from.id, i)
		what := fmt.Sprintf("%v: candidate %d from %v", to, i, from)
		checkEqual(t, what+": id", *got.ID, *want.ID)
		checkEqual(t, what+": mid", *got.Mid, *want.Mid)
		checkEqual(t, what+": index", *got.Index, *want.Index)
		checkEqual(t, what+": sdp", *got.SDP, *want.SDP)
	}
}

// waitForSealWindow sleeps until a seal request is allowed again after a join at joinedAt. The server rejects
// seals for SEAL_AFTER_JOIN_TIME after a join. It records the join time slightly after sending
// CONNECT_SUCCESS, so a small margin is added.
func waitForSealWindow(joinedAt time.Time) {
	time.Sleep(time.Until(joinedAt.Add(SEAL_AFTER_JOIN_TIME + 100*time.Millisecond)))
}

// signNonce signs the way a Godot client does: RSASSA-PKCS1-v1_5 over the SHA-256 of the decoded nonce.
func signNonce(t *testing.T, priv *rsa.PrivateKey, nonce []byte) []byte {
	t.Helper()
	digest := sha256.Sum256(nonce)
	sig, err := rsa.SignPKCS1v15(rand.Reader, priv, crypto.SHA256, digest[:])
	if err != nil {
		t.Fatalf("sign nonce: %v", err)
	}
	return sig
}
