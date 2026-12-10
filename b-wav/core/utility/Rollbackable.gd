class_name Rollbackable

## Anything whose state has to rewind on rollback, such as characters and spawners.
## The ONLY rule here is that every value that changes during the simulation
## lives in a property whose name is listed in [member rollback_fields].
## World saves those after every step and puts them back on rollback,
## so [method tick] has to make the same calls and the same math every time.
## Arrays and packed arrays are copied, normal values (by ref) are just stored.
##
## magical

## Ticks this entity was spawned and despawned
var despawned_at = World.NEVER
var spawned_at = 0

## Fields we have to rollback
var rollback_fields: PackedStringArray = []

var _history = []
var _nodes: Array[Node] = []
var _created = false

## Advances one step. [param t] is the game tick we're stepping from
func tick(_t: int) -> void: pass

## Are we alive?
func is_alive() -> bool: return despawned_at == World.NEVER

## Called when destroyed
func destroyed() -> void:
	for node in _nodes:
		if is_instance_valid(node): node.queue_free()
	_nodes.clear()

## Make your nodes here, it's called once right before the first [method render].
## Hand them to [method own] and they get freed for you
func create(_parent: Node2D) -> void: pass

## Update your nodes for game tick [param t], called every frame for everything in the World
## (even stuff that's despawned but could still come back, so check [method is_alive])
func render(_t: int) -> void: pass

## Puts [param node] under [param parent] and frees it once we're destroyed
func own(parent: Node2D, node: Node) -> Node:
	parent.add_child(node)
	_nodes.append(node)
	return node

## What the renderer calls every frame, makes our nodes the first time
func draw(parent: Node2D, t: int) -> void:
	if not _created:
		_created = true
		create(parent)
	render(t)

## Remember our state for game tick [param t]
func remember(t: int) -> void:
	if _history.is_empty(): _history.resize(World.HISTORY)
	var snapshot = []
	for field in rollback_fields: snapshot.append(_copy(get(field)))
	_history[t % World.HISTORY] = snapshot

## Put our state back to how it was on game tick [param t]
func restore(t: int) -> void:
	var snapshot = _history[t % World.HISTORY]
	for i in range(rollback_fields.size()): set(rollback_fields[i], _copy(snapshot[i]))

func state() -> Array:
	var out = []
	for field in rollback_fields: out.append(get(field))
	return out

static func _copy(value: Variant) -> Variant:
	return value.duplicate() if typeof(value) >= TYPE_ARRAY else value
