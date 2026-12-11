# Notice

This is a copy of the actual lobby service README.md which should live
[here](https://github.com/ivzz77/b-wav/blob/main/lobby-service/README.md).
Should be updated at time of project submission, but may not be updated forever
(and when this project gets forked, this link could break).

# Lobby Service

Service for creating multiplayer lobbies. Acts as a signaling server for establishing a WebRTC connection (see [godot docs](https://docs.godotengine.org/en/stable/tutorials/networking/webrtc.html#id1) for why this is required).

The lobby service is not a game server. Clients will connect directly with the WebRTC protocol to communicate in-match. The lobby service itself uses WebSocket, which allows the game to connect while running in a web browser.

## Connection Flow

```mermaid
sequenceDiagram
    actor A as Client A
    participant S as Server
    actor B as Client B

    A->>S: AUTH_REQUEST {public_key, username}
    S-->>A: AUTH_CHALLENGE {nonce}
    A->>S: AUTH_RESPONSE {signature}
    S-->>A: AUTH_SUCCESS {username}

    Note over B: B performs same process

    Note over A,B: Lobby setup
    A->>S: CREATE {name, password}
    S-->>A: CONNECT_SUCCESS {name, id: A, peers: []}
    B->>S: JOIN {name, password}
    S-->>B: CONNECT_SUCCESS {name, id: B, peers: [A]}
    S-->>A: PEER_CONNECT {id: B, username, public_key}

    Note over A,B: WebRTC signaling (relayed by server)
    A->>S: OFFER {id: B, offer}
    S-->>B: OFFER {id: A, offer}
    B->>S: ANSWER {id: A, answer}
    S-->>A: ANSWER {id: B, answer}
    par until ICE gathering completes
        A->>S: CANDIDATE {id: B, mid, index, sdp}
        S-->>B: CANDIDATE {id: A, mid, index, sdp}
        B->>S: CANDIDATE {id: A, mid, index, sdp}
        S-->>A: CANDIDATE {id: B, mid, index, sdp}
    end

    A<<->>B: WebRTC connection established

    Note over A,B: Sealing (game about to start)
    A->>S: SEAL_REQUEST
    S-->>A: SEAL {code: 0, reason}
    S-->>B: SEAL {code: 0, reason}
```

### Authentication

Each client has an RSA (2048 to 4096 bit) public/private key pair used for identification. On connect, the client
sends their public key along with a username they wish to use. Usernames are not required
to be unique.

The server sends back a challenge,
which the client must sign using the private key. The client replies with the signature. The server
then validates against the public key, and if successful, returns a success message containing the
username which is being used. If no username was provided initially, this will be an auto-generated
one.

If authentication fails, the server returns a failure message and closes the connection.
Authentication may fail if the validation fails or if the same client tries to connect
twice (as identified by their public key).

### Lobby connection and WebRTC mesh formation

Clients can create a lobby with a name and optional password. If a lobby already exists with the same
name, this fails. Otherwise, a lobby is created and the client who created it automatically joins.
Other clients can join using the same lobby name and password. Joining may fail if the
password is wrong (for lobbies with a password) or the lobby is full.

On lobby connection, the server sends the joining client an assigned id number and the usernames, public keys, and id numbers
of all clients already in the lobby. The server sends the id number, username, and public key of that new user to all
clients already in the lobby.

For WebRTC formation, clients will send offers to each client of a larger ID. Clients are guaranteed to have a smaller ID
than all clients which joined later. After WebRTC is formed, all future communication between peers happen over WebRTC and
do not pass through the signaling server.

### Sealing

The client with the smallest ID is considered the "host" at any given time. Once it determines the game is ready to start, it sends a message to seal the lobby.
If the seal is successful, the server replies back to all clients indicating the lobby
is about to be sealed. If the server has
to disconnect the lobby for any other reason, it will message all clients with seal as well.

Sealing is prevented for a short time when a new client joins the lobby to prevent race
conditions. If a seal request is rejected, the server replies with a failure message to the requesting client only.


### Quick-Play Lobbies

The client may also send a join message with no lobby name. The server then autogenerates a special "quick-play" lobby to send the user. If a quick-play lobby already exists with
not enough players to start, it instead adds this player to that lobby. Quick-play lobbies
have no name so they can only be joined through this method. These
lobbies act as regular lobbies in all other ways.

## Logging

The server logs to stdout. By default it logs lobby lifecycle events: authentication, lobby creation, joins and
leaves, host changes, seals and rejected requests.

For a per-message trace, set the `LOBBY_DEBUG` environment variable to any value. Every message received and sent is
then logged, along with every relayed `OFFER` / `ANSWER` / `CANDIDATE` (or why it was dropped). This is useful when
a WebRTC connection fails to form. Candidate lines contain IP addresses, so only use this for local debugging.

```powershell
$env:LOBBY_DEBUG = "1"; go run ./cmd/run-server :8765 ws://localhost
```

## Protocol

The protocol is JSON based, and uses messages in the form:

```json
{
  "type": 0,
  "data": {}
}
```

With `type` being the message type and `data` being the message specific data.

Binary values (public keys, nonces, and signatures) are encoded as base64 strings. Numeric values shown below (other than `type`) are only examples.

The first message sent after connecting must be `AUTH_REQUEST`. A `CREATE` or `JOIN` message may only be sent
after receiving `AUTH_SUCCESS`.

For relayed messages (i.e. for `OFFER`, `ANSWER`, and `CANDIDATE`), the client will set `data.id` to the id of the
destination peer, which the server will replace with the id of the sending peer when the message is relayed.

(see [Godot demo project](https://github.com/godotengine/godot-demo-projects/tree/master/networking/webrtc_signaling#protocol) for example of WebRTC signaling)

| Type | Name              | Direction                        |
|------|-------------------|----------------------------------|
| 0    | `AUTH_REQUEST`    | client → server                  |
| 1    | `AUTH_CHALLENGE`  | server → client                  |
| 2    | `AUTH_RESPONSE`   | client → server                  |
| 3    | `AUTH_SUCCESS`    | server → client                  |
| 4    | `AUTH_FAILURE`    | server → client                  |
| 5    | `CREATE`          | client → server                  |
| 6    | `JOIN`            | client → server                  |
| 7    | `LEAVE`           | client → server                  |
| 8    | `CONNECT_SUCCESS` | server → client                  |
| 9    | `CONNECT_FAILURE` | server → client                  |
| 10   | `PEER_CONNECT`    | server → client                  |
| 11   | `PEER_DISCONNECT` | server → client                  |
| 12   | `OFFER`           | client → server → client         |
| 13   | `ANSWER`          | client → server → client         |
| 14   | `CANDIDATE`       | client → server → client         |
| 15   | `SEAL_REQUEST`    | client → server                  |
| 16   | `SEAL`            | server → client                  |
| 17   | `SEAL_FAILURE`    | server → client                  |

### AUTH_REQUEST (0)
Sent by the client immediately after connecting. `public_key` is the client's RSA public key (2048 to 4096 bits),
DER-encoded as a SubjectPublicKeyInfo: the base64 body of a `-----BEGIN PUBLIC KEY-----` PEM. `username`
may be left empty to have the server auto-generate one.
```json
{
    "type": 0,
    "data": {
        "public_key": "<base64-public-key>",
        "username": "<username>"
    }
}
```

### AUTH_CHALLENGE (1)
Sent by the server in response to `AUTH_REQUEST`, containing a random `nonce` for the client to sign. The nonce should be decoded first
before being signed.

The decoded nonce is 32 random bytes followed by the server's origin: all lowercase, with scheme, without port or path
(e.g. `wss://example.com`). The client must check that the origin matches the server it's trying to connect to, then sign the entire decoded nonce.
```json
{
    "type": 1,
    "data": {
        "nonce": "<base64-nonce>"
    }
}
```

### AUTH_RESPONSE (2)
Sent by the client in response to `AUTH_CHALLENGE`, containing the nonce signed with its RSA private key:
an RSASSA-PKCS1-v1_5 signature of the SHA-256 hash of the decoded nonce.

In Godot 4 this is what `Crypto.sign` produces. Note that it takes the hash, not the nonce itself:
```gdscript
var crypto := Crypto.new()
var key := crypto.generate_rsa(2048)  # generate once and save to user:// to keep the same identity

# public_key for AUTH_REQUEST: the PEM with its header and footer lines removed
var pem := key.save_to_string(true)
var public_key := "".join(pem.split("
").filter(func(l): return l != "" and not l.begins_with("-----")))

# signature for AUTH_RESPONSE
var nonce := Marshalls.base64_to_raw(nonce_b64)
var hc := HashingContext.new()
hc.start(HashingContext.HASH_SHA256)
hc.update(nonce)
var signature := Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA256, hc.finish(), key))
```
```json
{
    "type": 2,
    "data": {
        "signature": "<base64-signature>"
    }
}
```

### AUTH_SUCCESS (3)
Sent by the server once the signature is validated against the public key. `username` is the username the
client will use, which is auto-generated if none was provided in `AUTH_REQUEST`.
```json
{
    "type": 3,
    "data": {
        "username": "<username>"
    }
}
```

### AUTH_FAILURE (4)
Sent by the server if authentication fails (e.g. the signature does not match the public key).
```json
{
    "type": 4,
    "data": {
        "reason": "<fail-reason>"
    }
}
```

### CREATE (5)
Sent by client to request a new lobby is created. The `name` must not be empty, and must not match an existing
lobby. A `password` can be specified or left empty for a public room. On success, the client automatically joins
the lobby.
```json
{
    "type": 5,
    "data": {
        "name": "<lobby-name>",
        "password": "<password>"
    }
}
```

### JOIN (6)
Sent by client to request joining a lobby of specific name. If the lobby with `name`
has a password associated, then `password` must match. If the `name` is left blank,
join a quick-play lobby instead. Quick-play lobbies are created automatically.
```json
{
    "type": 6,
    "data": {
        "name": "<lobby-name>",
        "password": "<password>"
    }
}
```

### LEAVE (7)
Sent by client to leave the lobby it is currently in. The server sends `PEER_DISCONNECT` to every other client in
the lobby. Once it has left, the client may send `CREATE` or `JOIN` again without reconnecting. If the client was
the host, the client with the next smallest id becomes the host. Closing the WebSocket connection has the same
effect as sending `LEAVE`.

The `data` field is left empty.
```json
{
    "type": 7,
    "data": {}
}
```

### CONNECT_SUCCESS (8)
Sent by server if a client has successfully joined (or created) a lobby. `name` is the lobby's name
(empty for quick-play lobbies). `id` is the client's assigned id, which is unique
to the specific lobby. Ids are always between 2 and $2^{31}-1$. Id 1 is not assigned since Godot treats it as the server.
Client ids are ordered, clients which joined earlier have smaller ids.
Field `peers` lists every client already in the lobby.
```json
{
    "type": 8,
    "data": {
        "name": "<lobby-name>",
        "id": 2,
        "peers": [
            {
                "id": 2,
                "username": "<other-username>",
                "public_key": "<base64-public-key>"
            }
        ]
    }
}
```

### CONNECT_FAILURE (9)
Sent by server if a client failed to create or join a lobby. `code` identifies the error, and `reason` is a
human-readable description of it.
```json
{
    "type": 9,
    "data": {
        "name": "<lobby-name>",
        "code": 3,
        "reason": "<fail-reason>"
    }
}
```

| Code | Error                  | Description                                                      |
|------|------------------------|------------------------------------------------------------------|
| 1    | `INVALID_NAME`         | `CREATE` was sent with an empty or invalid lobby name.           |
| 2    | `LOBBY_EXISTS`         | `CREATE` was sent with the name of a lobby that already exists.  |
| 3    | `LOBBY_NOT_FOUND`      | `JOIN` was sent with the name of a lobby that does not exist.    |
| 4    | `INCORRECT_PASSWORD`   | The password does not match the lobby's password.                |
| 5    | `LOBBY_FULL`           | The lobby has reached its maximum number of clients.             |
| 6    | `LOBBY_SEALED`         | The lobby has been sealed and no longer accepts clients.         |
| 7    | `ALREADY_IN_LOBBY`     | The client is already in a lobby and must send `LEAVE` first.    |
| 8    | `TOO_MANY_LOBBIES`     | The server has reached its maximum number of open lobbies.       |

### PEER_CONNECT (10)
Sent by server to every client already in a lobby when a new client joins it. The
receiving client should always follow with a WebRTC offer.
```json
{
    "type": 10,
    "data": {
        "id": 2,
        "username": "<other-username>",
        "public_key": "<base64-public-key>"
    }
}
```

### PEER_DISCONNECT (11)
Sent by server to every client in a lobby when another client leaves it.
```json
{
    "type": 11,
    "data": {
        "id": 2
    }
}
```

### OFFER (12)
Sent by the client when creating a WebRTC offer then relayed by the server to the destination peer. A client
sends an offer to each peer with a larger id than its own.
```json
{
    "type": 12,
    "data": {
        "id": 2,
        "offer": "<offer-string>"
    }
}
```

### ANSWER (13)
Sent by the client when creating a WebRTC answer then relayed by the server to the destination peer.
```json
{
    "type": 13,
    "data": {
        "id": 2,
        "answer": "<answer-string>"
    }
}
```

### CANDIDATE (14)
Sent by the client when generating new WebRTC candidates then relayed by the server to the destination peer.
Candidates may be sent at any time after the offer or answer has been sent.

```json
{
    "type": 14,
    "data": {
        "id": 2,
        "mid": "<mid-string>",
        "index": 0,
        "sdp": "<sdp-string>"
    }
}
```

### SEAL_REQUEST (15)
Sent by the host (the client with the smallest id in the lobby) to request that the lobby is sealed. If the seal
is successful, the server sends `SEAL` to every client in the lobby. Otherwise, the server sends `SEAL_FAILURE`
to the requesting client only, and the lobby stays open.

The `data` field is left empty.
```json
{
    "type": 15,
    "data": {}
}
```

### SEAL (16)
Sent by the server to every client in the lobby when the lobby is sealed. When a lobby is sealed, joins are
prevented and the lobby will be destroyed soon. `code` identifies why the lobby was sealed, and `reason` is a
human-readable description of it. Code `0` is a regular seal requested by the host because the game is about to
begin. Any other code means the server closed the lobby for another reason.

On receiving `SEAL`, clients should close their WebSocket connection. If `code` is `0`, clients should keep their
WebRTC connections open; otherwise, they should close them as well.
```json
{
    "type": 16,
    "data": {
        "code": 0,
        "reason": "<seal-reason>"
    }
}
```

| Code | Reason             | Description                                                       |
|------|--------------------|-------------------------------------------------------------------|
| 0    | `GAME_STARTING`    | The host requested the seal because the game is about to begin.  |
| 1    | `SERVER_SHUTDOWN`  | The server is shutting down.                                      |
| 2    | `LOBBY_TIMEOUT`    | The lobby was open for too long without being sealed.             |
| 3    | `SERVER_ERROR`     | The server encountered an internal error.                         |

### SEAL_FAILURE (17)
Sent by the server to a client whose `SEAL_REQUEST` was rejected. `code` identifies the error, and `reason` is a
human-readable description of it. The client may send `SEAL_REQUEST` again later.
```json
{
    "type": 17,
    "data": {
        "code": 2,
        "reason": "<fail-reason>"
    }
}
```

| Code | Error              | Description                                                         |
|------|--------------------|---------------------------------------------------------------------|
| 1    | `NOT_IN_LOBBY`     | The client is not in a lobby.                                       |
| 2    | `NOT_HOST`         | The client is not the host (the client with the smallest id).       |
| 3    | `RECENT_JOIN`      | A client joined the lobby too recently; sealing is briefly blocked. |
| 4    | `ALREADY_SEALED`   | The lobby has already been sealed.                                  |

## Client Implementation Notes

These are the client's responsibility and are not part of the lobby service protocol:

- **When to seal:** the host should only send `SEAL_REQUEST` once every peer pair in the mesh is connected, since any
  WebRTC negotiation still in progress will fail once the lobby is sealed.
- **STUN/TURN:** clients must configure ICE servers (STUN, and TURN for restrictive NATs) when creating their
  `WebRTCPeerConnection`s, or connections will fail across most networks.
