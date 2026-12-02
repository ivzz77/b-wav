# Lobby Service

Service for creating multiplayer lobbies. Aacts as a signaling server for establishing a WebRTC connection (see [godot docs](https://docs.godotengine.org/en/stable/tutorials/networking/webrtc.html#id1) for why this is required).

The lobby service is not a game server. Clients will connect directly with the WebRTC protocal to communicate in-match. The lobby service itself uses WebSocket, which allows the game to connect while running in a web browser.

## Protocol

The protocol is JSON based, and uses messages in the form:

```json
{
  "type": "number",
  "data": {}
}
```

With `type` being the message type and `data` being the message specific data.

A message of type `CREATE` or `JOIN` must be sent immediately after connection.

For relayed messages (i.e. for `OFFER`, `ANSWER`, and `CANDIDATE`), the client will set the `id` field as the destination peer, which the server will replace with the id of the sending peer when the message is relayed.

(see [Godot demo project](https://github.com/godotengine/godot-demo-projects/tree/master/networking/webrtc_signaling#protocol) for example of WebRTC signaling)

### CREATE (0)
Sent by client to request a new lobby is created. The `name` must not be empty. A
`password` can be specified or left empty for a public room.
```json
{
    "type": 0,
    "data": {
        "name": "<lobby-name>",
        "password": "<password>"
    }
}
```

### JOIN (1)
Sent by client to request joining a lobby of specific name. If the lobby with `name`
has a password associated, then `password` must match. If the `name` is left blank,
join a quickplay lobby instead. Quickplay lobbies are created automatically.
```json
{
    "type": 1,
    "data": {
        "name": "<lobby-name>",
        "password": "<password>"
    }
}
```

### CONNECT_SUCCESS (2)
Sent by server if a client has successfully joined a lobby. The `id` is the client's
new id, which lasts until the client leaves a lobby.
```json
{
    "type": 2,
    "data": {
        "name": "<lobby-name>",
        "id": <user-id>
    }
}
```

### CONNECT_FAILURE (3)
Sent by server if a client failed to join a lobby.
```json
{
    "type": 3,
    "data": {
        "name": "<lobby-name>",
        "reason": "<fail-reason>"
    }
}
```

### PEER_CONNECT (4), PEER_DISCONNECT (5)
Sent by server to notify joining or leaving peers in the same lobby (the `id` field will contain the ID of the other peer).
```json
{
    "type": 4 | 5,
    "data": {
        "id": <other-user-id>
    }
}
```

### OFFER (6)
Sent by the client when creating a WebRTC offer then relayed back by the server to the destination peer.
```json
{
    "type": 6,
    "data": {
        "id": <other-user-id>,
        "offer": "<offer-string>"
    }
}
```

Sent by the client when creating a WebRTC answer then relayed back by the server to the destination peer.

### ANSWER (7)
```json
{
    "type": 7,
    "data": {
        "id": <other-user-id>,
        "answer": "<answer-string>"
    }
}
```

### CANDIDATE (8)
Sent by the client when generating new WebRTC candidates then relayed back by the server to the destination peer.

```json
{
    "type": 8,
    "data": {
        "id": <other-user-id>,
        "mid": "<mid-string>",
        "index": <index>,
        "sdp": "<sdp-string>"
    }
}
```

### SEAL (9)
Sent by client to seal the lobby (only the client that created it is allowed to seal a lobby), and then back by the server to notify success. When a lobby is sealed, joins are prevented and the lobby will be destroyed soon. Seal only disconnects from the signaling
server, not the game itself.

The `data` field is left empty.