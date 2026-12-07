class_name Network

## Gets our peer and us connected, and then the rest gets handled
## in network world.
## Online goes through the lobby service (lobby-service/README.md)
## Call [method poll] every physics tick, before [method NetworkWorld.update].
## magical

enum Msg {
	AUTH_REQUEST, AUTH_CHALLENGE, AUTH_RESPONSE, AUTH_SUCCESS, AUTH_FAILURE, CREATE, JOIN, LEAVE, CONNECT_SUCCESS,
	CONNECT_FAILURE, PEER_CONNECT, PEER_DISCONNECT, OFFER, ANSWER, CANDIDATE, SEAL_REQUEST, SEAL, SEAL_FAILURE,
}

const CONNECT_TIMEOUT = 20.0
const RECENT_JOIN = 3

static var lobby_url = "" # left empty so GameLogic fills in its default, unless the menu set one
static var username = "" # empty lets the server pick one
static var ice_servers = [ { "urls": [ "stun:stun.l.google.com:19302" ] } ]

static var status = ""
static var failed = Event.new()

static var _socket: WebSocketPeer
static var _rtc: WebRTCPeerConnection
static var _channel: WebRTCDataChannel
static var _join = []
static var _logged_in = false
static var _peer_id = 0
static var _since = 0
static var _key: CryptoKey
static var _crypto = Crypto.new()

## who we are to the lobby. without this we're a fresh random key every launch
static func set_identity(key: CryptoKey, name: String) -> void:
	_key = key
	username = name

static func quick_play() -> void: _connect(Msg.JOIN, "", "")
static func create(name: String, password: String = "") -> void: _connect(Msg.CREATE, name, password)
static func join(name: String, password: String = "") -> void: _connect(Msg.JOIN, name, password)

## for lan, we're player 0 on port + player at other port at [param address]
static func lan(player: int, address: String, port: int) -> void:
	stop()
	var udp = PacketPeerUDP.new()
	udp.bind(port + player)
	udp.set_dest_address(address, port + 1 - player)
	NetworkWorld.set_player(player)
	NetworkWorld.use_transport(udp)
	status = "waiting for the other player..."

## drop everything!
static func stop() -> void:
	if _socket != null: _socket.close()
	_socket = null
	_close_rtc()
	status = ""

## call every physics tick
static func poll() -> void:
	if _socket != null:
		_socket.poll()
		if not _logged_in and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			# SERVERP LZ
			_logged_in = true
			var public_key = "".join(Array(_key.save_to_string(true).split("\n")).filter(func(line): return not line.begins_with("-----")))
			_send(Msg.AUTH_REQUEST, { "public_key": public_key, "username": username })
		while _socket != null and _socket.get_available_packet_count() > 0:
			_receive(JSON.parse_string(_socket.get_packet().get_string_from_utf8()))
	if _rtc == null: return
	_rtc.poll()
	if NetworkWorld.transport == _channel: return

	if _channel.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
		# we're through!! the host tells the server it can forget about us
		status = ""
		NetworkWorld.use_transport(_channel)
		if NetworkWorld.local_id == 0: _send(Msg.SEAL_REQUEST)

	# lol probably firewall
	elif _rtc.get_connection_state() == WebRTCPeerConnection.STATE_FAILED or Time.get_ticks_msec() - _since > CONNECT_TIMEOUT * 1000:
		_fail("couldn't get a connection through to them (a TURN server might fix this)")

static func _connect(type: Msg, name: String, password: String) -> void:
	stop()
	if _key == null: _key = _crypto.generate_rsa(2048)
	_join = [ type, { "name": name, "password": password } ]
	_socket = WebSocketPeer.new()
	_socket.connect_to_url(lobby_url)
	_logged_in = false
	status = "connecting to the lobby..."

static func _receive(message: Dictionary) -> void:
	var data = message.get("data", {})
	match int(message["type"]):
		Msg.AUTH_CHALLENGE:
			# only sign challenges made for the server we're talking to
			var nonce = Marshalls.base64_to_raw(data["nonce"])
			var url = lobby_url.to_lower().split("/")
			if nonce.slice(32).get_string_from_utf8() != url[0] + "//" + url[2].split(":")[0]: return
			var hashing = HashingContext.new()
			hashing.start(HashingContext.HASH_SHA256)
			hashing.update(nonce)
			_send(Msg.AUTH_RESPONSE, { "signature": Marshalls.raw_to_base64(_crypto.sign(HashingContext.HASH_SHA256, hashing.finish(), _key)) })
		Msg.AUTH_SUCCESS:
			status = "finding a lobby..."
			_send(_join[0], _join[1])
		Msg.AUTH_FAILURE, Msg.CONNECT_FAILURE:
			_fail(data["reason"])
		Msg.CONNECT_SUCCESS:
			# somebody's here already? then they'll send us an offer
			status = "waiting for an opponent..." if data["peers"].is_empty() else "connecting..."
			if not data["peers"].is_empty(): _peer_id = int(data["peers"][0]["id"])
		Msg.PEER_CONNECT:
			# they joined after us, so we're player 0 and we offer
			if _rtc == null and _start_rtc(0, int(data["id"])): _rtc.create_offer()
		Msg.PEER_DISCONNECT:
			if int(data["id"]) != _peer_id: return
			_close_rtc()
			status = "they left, waiting for an opponent..."
		Msg.OFFER:
			if _rtc == null and _start_rtc(1, int(data["id"])): _rtc.set_remote_description("offer", data["offer"])
		Msg.ANSWER:
			if _rtc != null: _rtc.set_remote_description("answer", data["answer"])
		Msg.CANDIDATE:
			if _rtc != null: _rtc.add_ice_candidate(data["mid"], int(data["index"]), data["sdp"])
		Msg.SEAL_FAILURE:
			if int(data["code"]) == RECENT_JOIN: (Engine.get_main_loop() as SceneTree).create_timer(0.5).timeout.connect(_send.bind(Msg.SEAL_REQUEST))
		Msg.SEAL:
			# we're done with the server, it's all WebRTC from here
			_socket.close()
			_socket = null

static func _start_rtc(player: int, peer_id: int) -> bool:
	_peer_id = peer_id
	status = "connecting..."
	NetworkWorld.set_player(player)
	_rtc = WebRTCPeerConnection.new()
	_rtc.initialize({ "iceServers": ice_servers })

	# it's basically UDP lol, same channel NetworkWorld always used
	_channel = _rtc.create_data_channel("game", { "negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0 })
	if _channel == null:
		_fail("WebRTC isn't available here (desktop builds need the webrtc-native extension)")
		return false
	_rtc.session_description_created.connect(_on_description)
	_rtc.ice_candidate_created.connect(_on_candidate)
	_since = Time.get_ticks_msec()
	return true

# type is "offer" or "answer", which is also what the message calls it
static func _on_description(type: String, sdp: String) -> void:
	_rtc.set_local_description(type, sdp)
	_send(Msg.OFFER if type == "offer" else Msg.ANSWER, { "id": _peer_id, type: sdp })

static func _on_candidate(mid: String, index: int, sdp: String) -> void:
	_send(Msg.CANDIDATE, { "id": _peer_id, "mid": mid, "index": index, "sdp": sdp })

static func _send(type: Msg, data: Dictionary = {}) -> void:
	if _socket != null: _socket.send_text(JSON.stringify({ "type": type, "data": data }))

static func _close_rtc() -> void:
	if _rtc != null: _rtc.close()
	_rtc = null
	_channel = null
	_peer_id = 0

static func _fail(reason: String) -> void:
	stop()
	status = reason
	failed.fire([ reason ])
