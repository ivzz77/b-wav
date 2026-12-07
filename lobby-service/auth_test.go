package lobbyservice

// Tests for the RSA authentication rules: which public keys are accepted and how signatures are checked.

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"testing"

	"github.com/ivzz77/b-wav/lobby-service/protocol"
)

func marshalKey(t *testing.T, pub any) []byte {
	t.Helper()
	der, err := x509.MarshalPKIXPublicKey(pub)
	if err != nil {
		t.Fatalf("marshal public key: %v", err)
	}
	return der
}

// Keys that aren't RSA, or are RSA but outside the accepted size range, are rejected at AUTH_REQUEST.
func TestAuthRejectsBadKeys(t *testing.T) {
	t.Parallel()

	ecKey, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	smallRSA, err := rsa.GenerateKey(rand.Reader, 1024)
	if err != nil {
		t.Fatal(err)
	}

	cases := []struct {
		name string
		key  []byte
	}{
		{"not DER", []byte("not a key")},
		{"ECDSA key", marshalKey(t, &ecKey.PublicKey)},
		{"1024-bit RSA", marshalKey(t, &smallRSA.PublicKey)},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			c := dial(t, newTestServer(t))
			c.send(protocol.AuthRequest{PublicKey: new(tc.key), Username: "mallory"})
			failure := expect[protocol.AuthFailure](c)
			checkEqual(t, "reason", failure.Reason, "invalid public key")
		})
	}
}

// A signature made with a different private key than the one announced is rejected.
func TestAuthRejectsWrongSignature(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	a := dial(t, srv)
	other := dial(t, srv) // only used for its private key

	a.send(protocol.AuthRequest{PublicKey: new(a.pub), Username: "alice"})
	challenge := expect[protocol.AuthChallenge](a)
	a.send(protocol.AuthResponse{Signature: new(signNonce(t, other.priv, challenge.Nonce))})
	failure := expect[protocol.AuthFailure](a)
	checkEqual(t, "reason", failure.Reason, "invalid signature")
}

// A client that announces someone else's key and then fails the signature must not, by disconnecting,
// unregister the real owner: a third login with that key is still "already connected".
func TestFailedImpostorKeepsOwnerRegistered(t *testing.T) {
	t.Parallel()
	srv := newTestServer(t)
	owner := dial(t, srv)
	authenticate(owner, "alice")

	impostor := dial(t, srv)
	impostor.send(protocol.AuthRequest{PublicKey: new(owner.pub), Username: "mallory"})
	challenge := expect[protocol.AuthChallenge](impostor)
	impostor.send(protocol.AuthResponse{Signature: new(signNonce(t, impostor.priv, challenge.Nonce))})
	expect[protocol.AuthFailure](impostor)

	// owner's own key, from a second connection with the right signature
	second := dial(t, srv)
	second.priv = owner.priv
	second.pub = owner.pub
	second.send(protocol.AuthRequest{PublicKey: new(second.pub), Username: "alice2"})
	challenge = expect[protocol.AuthChallenge](second)
	second.send(protocol.AuthResponse{Signature: new(signNonce(t, second.priv, challenge.Nonce))})
	failure := expect[protocol.AuthFailure](second)
	checkEqual(t, "reason", failure.Reason, "already connected")
}
