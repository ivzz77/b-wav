class_name NetworkWorld

## Two-peer rollback netcode ontop of [World] (which is static, so this drives it:
## it feeds [member World.input_source] and calls simulate / rollback for you)
##
## Every tick, peer sends its inputs (direction + actions) per tick
## that the other side hasn't acknowledged yet, so lost packet don't matter.
## Remote player is predicted by repeating last confirmed input, and if it differs, the world is rolled back
## just before the violated tick and we resimulate
##
## Transport is WebRTC so it works on web exports, through [method host],
## [method join] and [method accept] (send the codes from [signal signal_ready]
## however you like). Or give it any [PacketPeer] with [method use_transport] !!
##
## Packets are [code][tick][ack][message][message]...[/code], every message is
## [code][id: u8][size: u16][payload][/code] so we can read (or skip) them one by one.
##
## usage: [method World.reset], add the characters, make one of these, then per physics tick:
## [codeblock]
## net.set_local_input(direction, actions)
## net.update()
## [/codeblock]
##
## mostly the same from the Rollback branch LOL
## magical

## Give this code to the other player (host: offer, joiner: answer)
static var signal_ready = Event.new()

## Data channel is open
static var connected = Event.new()

## First packet from our peer arrived, ticks start
static var session_started = Event.new()

## Emitted after a rollback for every character that moved, [param delta]
## is old minus new position. Visual smoothing only, so don't use this as actual position info!!
static var corrected = Event.new()

enum Msg { INPUTS, HASH }

const MAX_PREDICTION = 12
const MAX_INPUTS_PER_PACKET = 64

static var transport: PacketPeer
static var local_id = 0
static var remote_id = 1

## Ticks between pressing a key and it applying, each tick of delay
## removes a tick of rollback
static var input_delay = 2

static var ice_servers = [ { "urls": [ "stun:stun.l.google.com:19302" ] } ]

## Reported tick information currently...
static var remote_confirmed = 0
static var remote_tick = 0
static var started = false

## Stats for debugging
static var rollbacks = 0
static var resimulated_ticks = 0
static var stalls = 0
static var hash_checks = 0
static var desyncs = 0

## Fake network conditions (mostly for testing lol)
static var debug_loss = 0.0
static var debug_latency_frames = 0
static var debug_jitter_frames = 0

static var _local: Dictionary[int, Vector3i] = {}
static var _remote: Dictionary[int, Vector3i] = {}
static var _predicted: Dictionary[int, Vector3i] = {}
static var _hashes: Dictionary[int, int] = {}
static var _remote_hashes: Dictionary[int, int] = {}
static var _handlers: Dictionary[int, Callable] = {}

static var _acked = 0
static var _latest_local = 0
static var _pending = World.NEVER
static var _remote_advantage = 0
static var _frame = 0
static var _outgoing = []
static var _rng = RandomNumberGenerator.new()

static var _rtc: WebRTCPeerConnection
static var _channel: WebRTCDataChannel
static var _signal_desc = []
static var _signal_candidates = []
static var _signal_sent = false
static var _signal_since = 0

static func reset() -> void:
	for event in [ signal_ready, connected, session_started, corrected ]: event.clear()

	if _channel != null: _channel.close()
	if _rtc != null: _rtc.close()
	transport = null
	_rtc = null
	_channel = null
	_signal_desc = []
	_signal_candidates = []
	_signal_sent = false
	_signal_since = 0

	local_id = 0
	remote_id = 1
	remote_confirmed = 0
	remote_tick = 0
	started = false
	rollbacks = 0
	resimulated_ticks = 0
	stalls = 0
	hash_checks = 0
	desyncs = 0

	_local.clear()
	_remote.clear()
	_predicted.clear()
	_hashes.clear()
	_remote_hashes.clear()
	_handlers.clear()
	_acked = 0
	_latest_local = 0
	_pending = World.NEVER
	_remote_advantage = 0
	_frame = 0
	_outgoing = []

static func setup() -> void:
	reset()
	World.post_tick.listen(func(): _hashes[World.tick] = World.state_hash())
	World.input_source = input
	_handlers[Msg.INPUTS] = _read_inputs
	_handlers[Msg.HASH] = _read_hash

## Use any PacketPeer as the transport (like PacketPeerUDP on desktop)
static func use_transport(peer: PacketPeer) -> void:
	transport = peer
	connected.fire([])

## The player creates the offer!
## Send the code from [signal signal_ready]
## to the other player, then [method accept] their answer.
static func host() -> Error:
	set_player(0)
	var err = _setup_rtc()
	if err != OK: return err
	return _rtc.create_offer()

## We're the recipient who takes the host's code.
## Send our code from [signal signal_ready] back to the host.
static func join(code: String) -> Error:
	set_player(1)
	var err = _setup_rtc()
	if err != OK: return err
	return _apply_code(code)

## Host takes the joiner's answer code
static func accept(code: String) -> Error:
	return _apply_code(code)

## Which player we are (0 hosts)
static func set_player(id: int) -> void:
	local_id = id
	remote_id = 1 - id
	World.local_id = id

static func is_connected_to_peer() -> bool:
	return transport != null

static func _setup_rtc() -> Error:
	_rtc = WebRTCPeerConnection.new()
	var err = _rtc.initialize({ "iceServers": ice_servers })
	if err != OK:
		push_error("webrtc unavailable cuz of (%s)" % [error_string(err)])
		return err

	# it's basically UDP lol
	_channel = _rtc.create_data_channel("game", { "negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0 })
	if _channel == null:
		push_error("webrtc unavailable, desktop needs the webrtc-native extension")
		_rtc = null
		return ERR_UNAVAILABLE

	_rtc.session_description_created.connect(func(type: String, sdp: String):
		_rtc.set_local_description(type, sdp)
		_signal_desc = [ type, sdp ]
		_signal_since = Time.get_ticks_msec())

	# tcp candidates
	_rtc.ice_candidate_created.connect(func(media: String, index: int, candidate: String):
		if not candidate.to_lower().contains(" tcp "): _signal_candidates.append([ media, index, candidate ]))
	return OK

# The stuff we will tell eachother to use
static func _apply_code(code: String) -> Error:
	var raw = Marshalls.base64_to_raw(code.strip_edges()).decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE)
	var data = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY or not data.has("type"):
		push_error("netcode: that code isn't valid")
		return ERR_INVALID_DATA

	var err = _rtc.set_remote_description(data["type"], data["sdp"])
	for cand in data.get("candidates", []):
		_rtc.add_ice_candidate(cand[0], int(cand[1]), cand[2])
	return err

static func _poll_rtc() -> void:
	if _rtc == null: return
	_rtc.poll()

	if not _signal_sent and not _signal_desc.is_empty():
		var gathered = _rtc.get_gathering_state() == WebRTCPeerConnection.GATHERING_STATE_COMPLETE
		if gathered or Time.get_ticks_msec() - _signal_since > 2000:
			# hope it goes through lol
			_signal_sent = true
			var payload = { "type": _signal_desc[0], "sdp": _signal_desc[1], "candidates": _signal_candidates }
			var raw = JSON.stringify(payload).to_utf8_buffer()
			signal_ready.fire([ Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)) ])

	if transport == null and _channel != null and _channel.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
		transport = _channel
		connected.fire([])

## Records this frame's local input, [param direction] is clamped into a unit
## vector and [param actions] is a mask of [enum Character.Action]
static func set_local_input(direction: Vector2, actions: int) -> void:
	if not started: return
	var t = World.tick + 1 + input_delay

	# Once a tick's input exists it could be on wire, so final
	if _local.has(t): return
	var d = direction.limit_length(1.0)
	_local[t] = Vector3i(roundi(d.x * World.QUANT), roundi(d.y * World.QUANT), actions & 0xFF)
	_latest_local = maxi(_latest_local, t)

## Input of [param player] for the step into tick [param t]: confirmed if we
## have it, otherwise a guess (their last confirmed input)
static func input(player: int, t: int) -> Vector3i:
	if player == local_id: return _local.get(t, World.NONE)
	elif _remote.has(t): return _remote[t]

	var guess: Vector3i = _remote.get(remote_confirmed, World.NONE)
	_predicted[t] = guess
	return guess

## Keep timers in step and simulate hte tick and send. Checks what the peer's
## state hash was and compared it to ours.
static func update() -> void:
	_frame += 1
	_poll_rtc()
	if transport == null: return
	_recieve()

	if started:
		# There's some pending state, let's see what happened
		if _pending != World.NEVER: _resimulate()
		_check_hashes()

		# Too far ahead of them, or drifting ahead? then wait a tick
		var ahead = World.tick - remote_confirmed >= MAX_PREDICTION
		var drifting = (World.tick - remote_tick) - _remote_advantage >= 2 and _frame % 3 == 0
		if ahead or drifting: stalls += 1
		else: World.simulate()

	_send()
	_prune_inputs()

## Try rollbacking if we can
static func _resimulate() -> void:
	var target = World.tick
	var from = _pending - 1
	_pending = World.NEVER
	if from >= target: return

	# Where everyone was before we fixed history
	var before = []
	for character in World.characters: before.append(character.get_position())

	if not World.rollback(from):
		desyncs += 1
		push_error("desync")
		return

	resimulated_ticks += target - World.tick
	while World.tick < target: World.simulate()
	rollbacks += 1

	for character in World.characters:
		var delta = before[character.player] - character.get_position()
		if delta != Vector2.ZERO: corrected.fire([ character.player, delta ])

static func _final_tick() -> int:
	return mini(World.tick, remote_confirmed)

## Cleanup the hashes dictionary once we're done with it
static func _check_hashes() -> void:
	var final = _final_tick()
	for t in _remote_hashes.keys():
		if t > final: continue
		if _hashes.has(t):
			hash_checks += 1
			if _hashes[t] != _remote_hashes[t]:
				desyncs += 1
				push_warning("net: desync at tick %d" % [t])
		_remote_hashes.erase(t)

## Try cleaning up the rollback buffers per second
static func _prune_inputs() -> void:
	if _frame % 60 != 0: return
	var limit = World.tick - World.MAX_ROLLBACK - 8

	# Cleanup crap in the prediction arrays before the tick limit
	for d in [ _local, _remote, _predicted, _hashes, _remote_hashes ]:
		for t in d.keys():
			if t < limit: d.erase(t)

# what we actually send to our peer
static func _send() -> void:
	var buf = StreamPeerBuffer.new()
	buf.put_32(World.tick)
	buf.put_32(remote_confirmed)

	# every input they haven't acked yet. encode direction signed, actions as unsigned
	var first = _acked + 1
	var count = clampi(_latest_local - first + 1, 0, MAX_INPUTS_PER_PACKET)
	var inputs = StreamPeerBuffer.new()
	inputs.put_32(first)
	inputs.put_u8(count)
	for i in range(count):
		var v: Vector3i = _local.get(first + i, World.NONE)
		inputs.put_8(v.x)
		inputs.put_8(v.y)
		inputs.put_u8(v.z)
	_write(buf, Msg.INPUTS, inputs)

	# our hash, once the tick it's for can't change anymore
	var final = _final_tick()
	if started and _pending == World.NEVER and _hashes.has(final):
		var check = StreamPeerBuffer.new()
		check.put_32(final)
		check.put_u32(_hashes[final])
		_write(buf, Msg.HASH, check)

	# emulate net loss
	if debug_loss > 0.0 and _rng.randf() < debug_loss: return
	var delay = debug_latency_frames + _rng.randi_range(0, debug_jitter_frames)
	_outgoing.append([ _frame + delay, buf.data_array ])

	# make sure the stuff we're queueing up remains relevant >_>
	var keep = []
	for p in _outgoing:
		if p[0] <= _frame: transport.put_packet(p[1])
		else: keep.append(p)
	_outgoing = keep

static func _write(buf: StreamPeerBuffer, id: int, message: StreamPeerBuffer) -> void:
	buf.put_u8(id)
	buf.put_u16(message.get_size())
	buf.put_data(message.data_array)

## Tries recieving network data from our peer
static func _recieve() -> void:
	while transport.get_available_packet_count() > 0:
		var buf = StreamPeerBuffer.new()
		buf.data_array = transport.get_packet()

		# Alright, so they sent jack
		if buf.get_size() < 8: continue
		if not started:
			# alright we joined!!
			started = true
			session_started.fire([])

		# they see us at about their_ack - input_delay
		var their_tick = buf.get_32()
		var their_ack = buf.get_32()
		remote_tick = maxi(remote_tick, their_tick)
		_acked = maxi(_acked, their_ack)
		_remote_advantage = their_tick - (their_ack - input_delay)

		# read every message, skipping anything we don't know (or misread)
		while buf.get_size() - buf.get_position() >= 3:
			var id = buf.get_u8()
			var size = buf.get_u16()
			var end = buf.get_position() + size
			if _handlers.has(id): _handlers[id].call(buf)
			buf.seek(end)

static func _read_inputs(buf: StreamPeerBuffer) -> void:
	var first = buf.get_32()
	var count = buf.get_u8()
	for i in range(count):
		var t = first + i
		var v = Vector3i(buf.get_8(), buf.get_8(), buf.get_u8())

		# Take recent one pls
		if t != remote_confirmed + 1: continue
		remote_confirmed = t
		_remote[t] = v

		# Do we have data on this tick?
		if not _predicted.has(t): continue
		elif _predicted[t] != v: _pending = mini(_pending, t)
		_predicted.erase(t)

static func _read_hash(buf: StreamPeerBuffer) -> void:
	var t = buf.get_32()
	_remote_hashes[t] = buf.get_u32()
