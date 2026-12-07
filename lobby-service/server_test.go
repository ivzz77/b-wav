package lobbyservice

// End-to-end tests driving a real lobby server over WebSocket. See helpers_test.go for the harness.

import (
	"bytes"
	"strconv"
	"testing"
	"time"

	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

func TestAuthenticate(t *testing.T) {
	t.Parallel()
	c := dial(t, newTestServer(t))

	res := authenticate(c, "alice")

	// nonce is 32 random bytes followed by the server origin
	nonce := res.Challenge.Nonce
	checkEqual(t, "nonce length", len(nonce), CHALLENGE_RANDOM_SIZE+len(testOrigin))
	checkEqual(t, "nonce ends with origin", bytes.HasSuffix(nonce, []byte(testOrigin)), true)
	checkEqual(t, "username", res.Success.Username, "alice")
}

// TestCreateJoinSignalSeal follows the README's connection flow from start to finish.
func TestCreateJoinSignalSeal(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a, b := dial(t, srv), dial(t, srv)
	authenticate(a, "alice")
	authenticate(b, "bob")

	// A creates the lobby and is alone in it
	a.send(protocol.Create{Name: new("room"), Password: "pw"})
	aConn := expect[protocol.ConnectSuccess](a)
	checkEqual(t, "A: lobby name", aConn.Name, "room")
	checkEqual(t, "A: peers", len(aConn.Peers), 0)

	// B joins and sees A
	b.send(protocol.Join{Name: "room", Password: "pw"})
	bConn := expect[protocol.ConnectSuccess](b)
	joinedAt := time.Now()
	checkEqual(t, "B: lobby name", bConn.Name, "room")
	checkEqual(t, "B: peers", bConn.Peers, []protocol.Peer{{ID: aConn.ID, Username: "alice", PublicKey: a.pub}})
	if bConn.ID <= aConn.ID {
		t.Errorf("B's id %d should be larger than A's id %d", bConn.ID, aConn.ID)
	}

	// A is told about B
	peerConnect := expect[protocol.PeerConnect](a)
	checkEqual(t, "A: PEER_CONNECT", peerConnect, protocol.PeerConnect{ID: bConn.ID, Username: "bob", PublicKey: b.pub})

	// WebRTC signaling (signal checks the relay itself). A offers since it has the smaller id.
	a.id, b.id = aConn.ID, bConn.ID
	signal(a, b, 3)

	// A is the host and seals the lobby, and both are told the game is starting
	waitForSealWindow(joinedAt)
	a.send(protocol.SealRequest{})
	checkEqual(t, "A: SEAL code", expect[protocol.Seal](a).Code, protocol.SealGameStarting)
	checkEqual(t, "B: SEAL code", expect[protocol.Seal](b).Code, protocol.SealGameStarting)

	// a sealed lobby is removed from the server, so the name is free again
	checkEqual(t, "lobby exists after seal", lobbyExists(srv, "room"), false)
}

// TestHostLeavesThenSeal checks that when the host leaves, the next peer becomes host. A newcomer fills the
// freed slot and connects to the new host, and the new host can seal.
func TestHostLeavesThenSeal(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a, b, c := dial(t, srv), dial(t, srv), dial(t, srv)
	authenticate(a, "alice")
	authenticate(b, "bob")
	authenticate(c, "charlie")

	// A creates, B joins
	a.send(protocol.Create{Name: new("room"), Password: "pw"})
	aConn := expect[protocol.ConnectSuccess](a)
	checkEqual(t, "A: peers", len(aConn.Peers), 0)

	b.send(protocol.Join{Name: "room", Password: "pw"})
	bConn := expect[protocol.ConnectSuccess](b)
	checkEqual(t, "B: peers", bConn.Peers, []protocol.Peer{{ID: aConn.ID, Username: "alice", PublicKey: a.pub}})
	checkEqual(t, "A: PEER_CONNECT", expect[protocol.PeerConnect](a),
		protocol.PeerConnect{ID: bConn.ID, Username: "bob", PublicKey: b.pub})

	a.id, b.id = aConn.ID, bConn.ID
	signal(a, b, 3)

	// A (the host) leaves; B is told
	a.send(protocol.Leave{})
	checkEqual(t, "B: PEER_DISCONNECT", expect[protocol.PeerDisconnect](b), protocol.PeerDisconnect{ID: aConn.ID})

	// C joins the slot A freed, and sees only B
	c.send(protocol.Join{Name: "room", Password: "pw"})
	cConn := expect[protocol.ConnectSuccess](c)
	joinedAt := time.Now()
	checkEqual(t, "C: peers", cConn.Peers, []protocol.Peer{{ID: bConn.ID, Username: "bob", PublicKey: b.pub}})
	if cConn.ID <= bConn.ID {
		t.Errorf("C's id %d should be larger than B's id %d", cConn.ID, bConn.ID)
	}
	checkEqual(t, "B: PEER_CONNECT", expect[protocol.PeerConnect](b),
		protocol.PeerConnect{ID: cConn.ID, Username: "charlie", PublicKey: c.pub})

	// B now has the smallest id, so B offers
	c.id = cConn.ID
	signal(b, c, 3)

	// B is the host now and seals, and both remaining peers are told the game is starting
	waitForSealWindow(joinedAt)
	b.send(protocol.SealRequest{})
	checkEqual(t, "B: SEAL code", expect[protocol.Seal](b).Code, protocol.SealGameStarting)
	checkEqual(t, "C: SEAL code", expect[protocol.Seal](c).Code, protocol.SealGameStarting)

	// A left before C joined, so A heard nothing: no PEER_CONNECT for C, no relays, no SEAL
	expectNothing(a)

	// a sealed lobby is removed from the server, so the name is free again
	checkEqual(t, "lobby exists after seal", lobbyExists(srv, "room"), false)
}

// TestJoinPassword checks that a password-protected lobby rejects wrong passwords and accepts the right one.
func TestJoinPassword(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a, b, c := dial(t, srv), dial(t, srv), dial(t, srv)
	authenticate(a, "alice")
	authenticate(b, "bob")
	authenticate(c, "charlie")

	// A hosts a lobby with a password
	a.send(protocol.Create{Name: new("room"), Password: "secret"})
	aConn := expect[protocol.ConnectSuccess](a)

	// B tries wrong passwords: none, wrong case, and the right one with something extra. Each is rejected,
	// and B's connection stays open for the next try.
	for _, password := range []string{"", "Secret", "secret!"} {
		b.send(protocol.Join{Name: "room", Password: password})
		failure := expect[protocol.ConnectFailure](b)
		checkEqual(t, "B: CONNECT_FAILURE code with password "+strconv.Quote(password), failure.Code, protocol.IncorrectPassword)
		checkEqual(t, "B: CONNECT_FAILURE name with password "+strconv.Quote(password), failure.Name, "room")
	}

	// A was never told about B
	expectNothing(a)

	// C has the password and joins, seeing only A
	c.send(protocol.Join{Name: "room", Password: "secret"})
	cConn := expect[protocol.ConnectSuccess](c)
	checkEqual(t, "C: peers", cConn.Peers, []protocol.Peer{{ID: aConn.ID, Username: "alice", PublicKey: a.pub}})

	// A is told about C
	checkEqual(t, "A: PEER_CONNECT", expect[protocol.PeerConnect](a),
		protocol.PeerConnect{ID: cConn.ID, Username: "charlie", PublicKey: c.pub})
}

// TestQuickPlay checks that empty-name joins fill an existing quick-play lobby before a new one is made, and that a
// sealed quick-play lobby is removed from the server.
func TestQuickPlay(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a, b, c := dial(t, srv), dial(t, srv), dial(t, srv)
	authenticate(a, "alice")
	authenticate(b, "bob")
	authenticate(c, "charlie")

	// A gets a new, unnamed lobby
	a.send(protocol.Join{Name: ""})
	aConn := expect[protocol.ConnectSuccess](a)
	checkEqual(t, "A: lobby name", aConn.Name, "")
	checkEqual(t, "A: peers", len(aConn.Peers), 0)
	checkEqual(t, "quick lobbies after A", quickLobbyCount(srv), 1)

	// B is put in A's lobby, since it doesn't have enough players to start
	b.send(protocol.Join{Name: ""})
	bConn := expect[protocol.ConnectSuccess](b)
	joinedAt := time.Now()
	checkEqual(t, "B: lobby name", bConn.Name, "")
	checkEqual(t, "B: peers", bConn.Peers, []protocol.Peer{{ID: aConn.ID, Username: "alice", PublicKey: a.pub}})
	checkEqual(t, "A: PEER_CONNECT", expect[protocol.PeerConnect](a),
		protocol.PeerConnect{ID: bConn.ID, Username: "bob", PublicKey: b.pub})
	checkEqual(t, "quick lobbies after B", quickLobbyCount(srv), 1)

	// A's lobby has enough players now, so C gets a new one
	c.send(protocol.Join{Name: ""})
	cConn := expect[protocol.ConnectSuccess](c)
	checkEqual(t, "C: peers", len(cConn.Peers), 0)
	checkEqual(t, "quick lobbies after C", quickLobbyCount(srv), 2)
	expectNothing(a)

	// quick-play lobbies are regular lobbies otherwise: signaling and sealing work
	a.id, b.id = aConn.ID, bConn.ID
	signal(a, b, 2)
	waitForSealWindow(joinedAt)
	a.send(protocol.SealRequest{})
	checkEqual(t, "A: SEAL code", expect[protocol.Seal](a).Code, protocol.SealGameStarting)
	checkEqual(t, "B: SEAL code", expect[protocol.Seal](b).Code, protocol.SealGameStarting)
	checkEqual(t, "quick lobbies after seal", quickLobbyCount(srv), 1)

	// a quick-play lobby is never reachable by name
	checkEqual(t, "named lobby \"\" exists", lobbyExists(srv, ""), false)
}

// TestQuickPlayEmptyLobbyRemoved checks that a quick-play lobby is removed once its last peer leaves.
func TestQuickPlayEmptyLobbyRemoved(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a := dial(t, srv)
	authenticate(a, "alice")

	a.send(protocol.Join{Name: ""})
	first := expect[protocol.ConnectSuccess](a)
	checkEqual(t, "quick lobbies after join", quickLobbyCount(srv), 1)

	a.send(protocol.Leave{})
	// LEAVE has no reply, so wait for the server to process it
	deadline := time.Now().Add(time.Second)
	for quickLobbyCount(srv) != 0 && time.Now().Before(deadline) {
		time.Sleep(10 * time.Millisecond)
	}
	checkEqual(t, "quick lobbies after leave", quickLobbyCount(srv), 0)

	// joining again makes a fresh lobby (ids restart, since it's a new lobby)
	a.send(protocol.Join{Name: ""})
	second := expect[protocol.ConnectSuccess](a)
	checkEqual(t, "A: peers in new lobby", len(second.Peers), 0)
	checkEqual(t, "A: id in new lobby", second.ID, first.ID)
	checkEqual(t, "quick lobbies after rejoin", quickLobbyCount(srv), 1)
}

// TestCreateEmptyName checks that CREATE can't make an unnamed lobby, which would look like a quick-play lobby.
func TestCreateEmptyName(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a := dial(t, srv)
	authenticate(a, "alice")

	a.send(protocol.Create{Name: new(""), Password: ""})
	failure := expect[protocol.ConnectFailure](a)
	checkEqual(t, "A: CONNECT_FAILURE code", failure.Code, protocol.InvalidName)
	checkEqual(t, "quick lobbies", quickLobbyCount(srv), 0)

	// the connection stays usable
	a.send(protocol.Create{Name: new("room")})
	checkEqual(t, "A: lobby name", expect[protocol.ConnectSuccess](a).Name, "room")
}
