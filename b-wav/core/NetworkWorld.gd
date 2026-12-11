class_name NetworkWorld

## Two-peer rollback netcode ontop of [World] (which is static, so this drives it).
## magical

enum Msg { INPUTS, HASH }

const MAX_PREDICTION = 12
const MAX_INPUTS_PER_PACKET = 64
const SIZE = 128

static var _peer_event = Event.new()

static var transport: PacketPeer
static var local_id = 0
static var remote_id = 1

static var input_delay = 2
static var started = false
static var desyncs = 0

## everything about the current match
class State:
	var inputs = [ PackedInt32Array(), PackedInt32Array() ] # per player ring, packed (x, y, actions)
	var hashes = PackedInt64Array() # ring of our state hashes
	var latest = [ 0, 0 ] # per player, the latest tick we know their input for
	var their_hash = [ 0, 0 ] # (tick, hash)
	var remote_tick = 0
	var remote_advantage = 0
	var acked = 0
	var frame = 0
	var outgoing = []

	func _init() -> void:
		for ring in [ inputs[0], inputs[1], hashes ]: ring.resize(SIZE)

static var _state = State.new()

static func reset() -> void:
	_state = State.new()
	transport = null
	started = false
	desyncs = 0

## drops every peer event listener
static func disconnect_all() -> void:
	_peer_event.clear()

## which player we are (0 hosts)
static func set_player(id: int) -> void:
	local_id = id
	remote_id = 1 - id
	World.local_id = id

static func use_transport(peer: PacketPeer) -> void: transport = peer

## Roblox style!! [param listener] is [code]func(kind: int, buffer: StreamPeerBuffer)[/code], returns a disconnect function
static func on_peer_event(listener: Callable) -> Callable: return _peer_event.listen(listener)

## sends [param buffer] as [param kind] (2 to 255) with the next packet
static func fire_peer(kind: int, buffer: StreamPeerBuffer) -> void: _state.outgoing.append([ kind, buffer ])

## writes [param input] into [param player]'s ring for tick [param t]
static func set_input(player: int, t: int, input: Vector3i) -> void:
	_state.inputs[player][t % SIZE] = (input.x & 0xFF) | (input.y & 0xFF) << 8 | input.z << 16
	_state.latest[player] = maxi(_state.latest[player], t)

## local player input lands [member input_delay] ticks from now
static func set_local_input(input: Vector3i) -> void:
	# Once a tick's input exists it could be on wire, so final
	var t = World.tick + 1 + input_delay
	if started and t > _state.latest[local_id]: set_input(local_id, t, input)

# [param player]'s packed input for tick [param t], or their latest one if we don't know it yet
static func _packed(player: int, t: int) -> int:
	return _state.inputs[player][mini(t, _state.latest[player]) % SIZE]

static func confirmed_tick() -> int:
	return mini(World.tick, _state.latest[remote_id])

## Reads what they sent, checks hashes, steps (unless we're too far ahead) and sends
static func update() -> void:
	_state.frame += 1
	if transport == null: return
	while transport.get_available_packet_count() > 0: _recieve(transport.get_packet())

	if started:
		# their hash vs ours, once that tick can't change anymore
		var checked = _state.their_hash[0]
		if checked > 0 and checked <= mini(World.tick, _state.latest[remote_id]):
			if _state.hashes[checked % SIZE] != _state.their_hash[1]: desyncs += 1
			_state.their_hash[0] = 0

		# Too far ahead of them, or drifting ahead? then wait a tick
		var ahead = World.tick - _state.latest[remote_id] >= MAX_PREDICTION
		var drifting = World.tick - _state.remote_tick - _state.remote_advantage >= 2 and _state.frame % 3 == 0
		if not ahead and not drifting: _step()
	_send()

static func _step() -> void:
	for player in range(2):
		# unpack, the bytes are signed
		var p = _packed(player, World.tick + 1)
		World.set_input(player, Vector3i(((p & 0xFF) ^ 0x80) - 0x80, (((p >> 8) & 0xFF) ^ 0x80) - 0x80, p >> 16))
	World.simulate()
	_state.hashes[World.tick % SIZE] = World.state_hash()

## Rolls back to [param from] and resimulates back to now
static func _resimulate(from: int) -> void:
	# Where everyone was before we fixed history, so their sprites can ease over
	var target = World.tick
	var characters = World.query(Character)
	var before = characters.map(func(character): return character.get_position())
	World.rollback(from)
	while World.tick < target: _step()
	for i in characters.size(): characters[i].smooth(before[i] - characters[i].get_position())

# what we actually send to our peer
static func _send() -> void:
	var buf = StreamPeerBuffer.new()
	buf.put_32(World.tick)
	buf.put_32(_state.latest[remote_id])

	# every input they haven't acked yet (packed like the ring), the size says how many
	var first = _state.acked + 1
	var inputs = StreamPeerBuffer.new()
	inputs.put_32(first)
	for t in range(first, mini(_state.latest[local_id], first + MAX_INPUTS_PER_PACKET - 1) + 1): inputs.put_u32(_packed(local_id, t))
	_write(buf, Msg.INPUTS, inputs)

	# our hash, once the tick it's for can't change anymore
	var final = mini(World.tick, _state.latest[remote_id])
	var check = StreamPeerBuffer.new()
	check.put_32(final)
	check.put_u32(_state.hashes[final % SIZE])
	_write(buf, Msg.HASH, check)

	for message in _state.outgoing: _write(buf, message[0], message[1])
	_state.outgoing.clear()
	transport.put_packet(buf.data_array)

static func _write(buf: StreamPeerBuffer, id: int, message: StreamPeerBuffer) -> void:
	buf.put_u8(id)
	buf.put_u16(message.get_size())
	buf.put_data(message.data_array)

## Reads one packet from our peer
static func _recieve(packet: PackedByteArray) -> void:
	var buf = StreamPeerBuffer.new()
	buf.data_array = packet

	# alright we joined!! they see us at about their_ack - input_delay
	started = true
	var their_tick = buf.get_32()
	var their_ack = buf.get_32()
	_state.remote_tick = maxi(_state.remote_tick, their_tick)
	_state.acked = maxi(_state.acked, their_ack)
	_state.remote_advantage = their_tick - (their_ack - input_delay)

	# read every message, skipping anything we don't know (or misread)
	var wrong = World.NEVER
	while buf.get_size() - buf.get_position() >= 3:
		var id = buf.get_u8()
		var size = buf.get_u16()
		var end = buf.get_position() + size
		if id == Msg.HASH: _state.their_hash = [ buf.get_32(), buf.get_u32() ]
		elif id != Msg.INPUTS:
			var payload = StreamPeerBuffer.new()
			payload.data_array = packet.slice(buf.get_position(), end)
			_peer_event.fire([ id, payload ])
		else:
			var t = buf.get_32()
			while buf.get_position() < end:
				var packed = buf.get_u32()

				# Take recent one pls, and was our guess (their last input) right?
				if t == _state.latest[remote_id] + 1:
					if t <= World.tick and packed != _packed(remote_id, t - 1): wrong = mini(wrong, t)
					_state.inputs[remote_id][t % SIZE] = packed
					_state.latest[remote_id] = t
				t += 1
		buf.seek(end)

	if wrong != World.NEVER: _resimulate(wrong - 1)
