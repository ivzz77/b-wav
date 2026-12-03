class_name NetworkWorld
extends World

## Two-peer rollback netcode ontop of [World]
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
## We also batch inputs and such :d
## Usage per physics tick:
## [codeblock]
## world.set_local_input(direction, actions)
## world.update()
## [/codeblock]
## Velocities are applied for us, listen to [signal player_actions] for
## anything else (like spawning attacks).
## magical

## Give this code to the other player (host: offer, joiner: answer)
signal signal_ready(code: String)

## Data channel is open
signal connected()

## First packet from our peer arrived, ticks start
signal session_started()

## Emitted for every player every step (also during resimulation)
signal player_actions(player: int, actions: int, previous: int)

## Emitted after a rollback for every character that moved, [param delta]
## is old minus new position. Visual smoothing only, so don't use this as actual position info!!
signal corrected(id: int, delta: Vector2i)

const MAX_PREDICTION = 12
const MAX_INPUTS_PER_PACKET = 64
const MSG_INPUTS = 0x0
const QUANT = 127

const NONE = Vector3i.ZERO

var transport: PacketPeer

## Ticks between pressing a key and it applying, each tick of delay
## removes a tick of rollback
var input_delay = 0

var ice_servers = [ { "urls": [ "stun:stun.l.google.com:19302" ] } ]

## Reported tick information currently...
var remote_confirmed: int = 0
var remote_tick: int = 0
var started = false

## Stats for debugging
var rollbacks = 0
var resimulated_ticks = 0
var stalls = 0
var hash_checks = 0
var desyncs = 0

## Fake network conditions (mostly for testing lol)
var debug_loss = 0.0
var debug_latency_frames = 0
var debug_jitter_frames = 0

var _local: Dictionary[int, Vector3i] = {}
var _remote: Dictionary[int, Vector3i] = {}
var _predicted: Dictionary[int, Vector3i] = {}
var _hashes: Dictionary[int, int] = {}
var _remote_hashes: Dictionary[int, int] = {}

var _acked: int = 0
var _latest_local: int = 0
var _pending: int = NEVER
var _remote_advantage: int = 0
var _frame: int = 0
var _outgoing: Array = []
var _rng = RandomNumberGenerator.new()

var _rtc: WebRTCPeerConnection
var _channel: WebRTCDataChannel
var _signal_desc = []
var _signal_candidates = []
var _signal_sent = false
var _signal_since = 0

var _pos = PackedInt32Array()
var _rot = PackedFloat32Array()
var _type = PackedInt32Array()
var _age = PackedInt32Array()

func _init() -> void:
	before_character_tick.connect(_apply_inputs)
	post_tick.connect(_on_post_tick)

## Use any PacketPeer as the transport (like PacketPeerUDP on desktop)
func use_transport(peer: PacketPeer) -> void:
	transport = peer
	connected.emit()

## The player creates the offer!
## Send the code from [signal signal_ready]
## to the other player, then [method accept] their answer.
func host() -> Error:
	local_id = 0
	remote_id = 1
	var err = _setup_rtc()
	if err != OK: return err
	return _rtc.create_offer()

## We're the recipient who takes the host's code.
## Send our code from [signal signal_ready] back to the host.
func join(code: String) -> Error:
	local_id = 1
	remote_id = 0
	var err = _setup_rtc()
	if err != OK: return err
	return _apply_code(code)

## Host takes the joiner's answer code
func accept(code: String) -> Error:
	return _apply_code(code)

func is_connected_to_peer() -> bool:
	return transport != null

func _setup_rtc() -> Error:
	_rtc = WebRTCPeerConnection.new()
	var err = _rtc.initialize({ "iceServers": ice_servers })
	if err != OK:
		push_error("webrtc unavailable cuz of (%s)" % [error_string(err)])
		return err

	# it's basically UDP lol
	_channel = _rtc.create_data_channel("game", { "negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0 })
	_rtc.session_description_created.connect(_on_description)
	_rtc.ice_candidate_created.connect(_on_candidate)
	return OK

# Mostly just for bookkeeping on what this connection does
func _on_description(type: String, sdp: String) -> void:
	_rtc.set_local_description(type, sdp)
	_signal_desc = [ type, sdp ]
	_signal_since = Time.get_ticks_msec()

# So, some candidate joined... TCP ones basically never help a game, so skip them
# to keep the code short
func _on_candidate(media: String, index: int, candidate: String) -> void:
	if candidate.to_lower().contains(" tcp "): return
	_signal_candidates.append([ media, index, candidate ])

# The stuff we will tell eachother to use
func _apply_code(code: String) -> Error:
	var raw = Marshalls.base64_to_raw(code.strip_edges()).decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE)
	var data = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY or not data.has("type"):
		push_error("netcode: that code isn't valid")
		return ERR_INVALID_DATA

	var err = _rtc.set_remote_description(data["type"], data["sdp"])
	for cand in data.get("candidates", []):
		_rtc.add_ice_candidate(cand[0], int(cand[1]), cand[2])

	return err

# we keep on sending join requests to whatever until they say yes
func _poll_rtc() -> void:
	if _rtc == null: return
	_rtc.poll()

	if not _signal_sent and not _signal_desc.is_empty():
		var gathered = _rtc.get_gathering_state() == WebRTCPeerConnection.GATHERING_STATE_COMPLETE
		if gathered or Time.get_ticks_msec() - _signal_since > 2000:
			# hope it goes through lol
			_signal_sent = true
			var payload = { "type": _signal_desc[0], "sdp": _signal_desc[1], "candidates": _signal_candidates }

			# SDP is super repetitive, so deflating roughly halves the code
			var raw = JSON.stringify(payload).to_utf8_buffer()
			signal_ready.emit(Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)))

	if transport == null and _channel != null and _channel.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
		transport = _channel
		connected.emit()

## Records this frame's local input, [param direction] is clamped into a unit
## vector and [param actions] is a mask of [enum Action]
func set_local_input(direction: Vector2, actions: int) -> void:
	if not started: return
	var t = get_tick() + 1 + input_delay

	# Once a tick's input exists it could be on wire, so final
	if _local.has(t): return
	var d = direction.limit_length(1.0)
	_local[t] = Vector3i(roundi(d.x * QUANT), roundi(d.y * QUANT), actions & 0xFF)
	_latest_local = maxi(_latest_local, t)

## Input of [param player] for the step into tick [param t] lol
func input(id: int, t: int) -> Vector3i:
	if id == local_id: return _local.get(t, NONE)
	elif _remote.has(t): return _remote[t]

	var guess: Vector3i = _remote.get(remote_confirmed, NONE)
	_predicted[t] = guess
	return guess

# Applies everyone's inputs, which is in the same order on both peers
func _apply_inputs() -> void:
	# Nobody moves or attacks during hitstop, their inputs just wait it out
	if is_frozen(): return

	var t = get_tick() + 1
	for id in [ mini(local_id, remote_id), maxi(local_id, remote_id) ]:
		if not _characters.has(id): continue
		var now = input(id, t)
		player_actions.emit(id, now.z, input(id, t - 1).z)
		set_character_velocity(id, get_character_velocity_of(id, now))

## Keep timers in step and simulate hte tick and send. Checks what the peer's
## state hash was and compared it to ours, we do not need to rollback
## if they are the same.
func update() -> void:
	_frame += 1
	_poll_rtc()
	if transport == null: return
	_recieve()

	if started:
		# There's some pending state, let's see what happened
		if _pending != NEVER: _resimulate()
		_check_hashes()

		# See if we need to resimulate the world
		var ahead = get_tick() - remote_confirmed >= MAX_PREDICTION
		var advantage = get_tick() - remote_tick
		var drifting = (advantage - _remote_advantage) >= 2 and _frame % 3 == 0
		if not ahead and not drifting: simulate()
		else: stalls += 1

	_send()
	_prune_inputs()

## Try rollbacking if we can
func _resimulate() -> void:
	var target = get_tick()
	var from = _pending - 1
	_pending = NEVER
	if from >= target: return

	# Where everyone was before we fixed history
	var before = {}
	for id in _characters: before[id] = get_character_position(id)

	if not rollback(from):
		desyncs += 1
		push_error("desync")
		return

	var delta = target - get_tick()
	while get_tick() < target:
		simulate()
	rollbacks += 1
	resimulated_ticks += delta

	for id in before:
		var d = before[id] - get_character_position(id)
		if d != Vector2i.ZERO: corrected.emit(id, d)

func _on_post_tick():
	_hashes[get_tick()] = state_hash()

## Hash of current world that everyone must agree on
func state_hash() -> int:
	query_bullets(_pos, _rot, _type, _age, 0x2)
	var a = mini(local_id, remote_id)
	var b = maxi(local_id, remote_id)
	var skills_a := get_skill_state(a)
	var skills_b := get_skill_state(b)
	return hash([
		_pos, _rot, _type, _age,
		get_character_position(a), get_character_position(b),
		get_character_state(a), get_character_state(b),
		skills_a.hash_fields() if skills_a != null else [],
		skills_b.hash_fields() if skills_b != null else [],
		get_game_tick(), get_hitstop_left(), get_hitstop_mask() # fun fax: Damn adding hitstop humbled me hella
	])

func _final_tick() -> int:
	return mini(get_tick(), remote_confirmed)

# what we actually send to our peer
func _send() -> void:
	var buf = StreamPeerBuffer.new()
	buf.put_u8(MSG_INPUTS)
	buf.put_32(get_tick())
	buf.put_32(remote_confirmed)

	# Current hash of the world that we check against
	var final = _final_tick()
	var ready = started and _pending == NEVER and _hashes.has(final)
	buf.put_u32(_hashes[final] if ready else 0)

	var first = _acked + 1
	var count = clampi(_latest_local - first + 1, 0, MAX_INPUTS_PER_PACKET)
	buf.put_32(first)
	buf.put_u8(count)

	# encode direction signed, actions as unsigned. hoping u dont get like hella actions
	# in here lol
	for i in range(count):
		var v: Vector3i = _local.get(first + i, NONE)
		buf.put_8(v.x)
		buf.put_8(v.y)
		buf.put_u8(v.z)

	# emulate net loss
	if debug_loss > 0.0 and _rng.randf() < debug_loss:
		return
	else:
		var delay = debug_latency_frames + _rng.randi_range(0, debug_jitter_frames)
		_outgoing.append([ _frame + delay, buf.data_array ])

	# make sure the stuff we're queueing up remains relevant >_>
	var keep = []
	for p in _outgoing:
		if p[0] <= _frame: transport.put_packet(p[1])
		else: keep.append(p)

	_outgoing = keep

# what our peer gave us
func _recieve() -> void:
	while transport.get_available_packet_count() > 0:
		var buf = StreamPeerBuffer.new()
		buf.data_array = transport.get_packet()

		# Alright, so they sent jack
		if buf.get_size() < 1 or buf.get_u8() != MSG_INPUTS: continue
		if not started:
			# alright we joined!!
			started = true
			session_started.emit()

		var their_tick = buf.get_32()
		var their_ack = buf.get_32()
		var hash_value = buf.get_u32()

		# they see us at about their_ack - input_delay
		remote_tick = maxi(remote_tick, their_tick)
		_acked = maxi(_acked, their_ack)
		_remote_advantage = their_tick - (their_ack - input_delay)

		# also check the current tick and hash for comparison
		if hash_value != 0: _remote_hashes[mini(their_tick, their_ack)] = hash_value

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

## Cleanup the hashes dictionary once we're done with it
func _check_hashes() -> void:
	var final = _final_tick()
	for t in _remote_hashes.keys():
		if t > final: continue
		if _hashes.has(t):
			hash_checks += 1
			if _hashes[t] != _remote_hashes[t]:
				desyncs += 1
				push_warning("desync at tick %d" % [t])
		_remote_hashes.erase(t)

## Try cleaning up the rollback buffers per second
func _prune_inputs() -> void:
	if _frame % 60 != 0: return
	var limit = get_tick() - MAX_ROLLBACK - 8

	# Cleanup crap in the prediction arrays before the tick limit
	for d in [ _local, _remote, _predicted, _hashes, _remote_hashes ]:
		for t in d.keys():
			if t < limit: d.erase(t)
