class_name Rollbackable

## Anything whose state has to rewind on rollback, such as characters and spawners.
## The ONLY rule here is that every value that changes during the simulation
## lives in a property whose name is listed in [member rollback_fields].
## World saves those after every step and puts them back on rollback, 
## so [method tick] has to make the same calls and the same math every time.
## Arrays and packed arrays are copied, normal values (by ref) are just stored.
##
## Please note that it's a bit slower than rollback branch because we dynamically
## set members for this class. Should be fine for the ease of how fast it is to implement
## stuff on here.
##
## magical

## Ticks this entity was spawned and despawned
var despawned_at = World.NEVER
var spawned_at = 0

## Fields we have to rollback
var rollback_fields: PackedStringArray = []

var _history = []

## Advances one step. [param t] is the game tick we're stepping from
func tick(_t: int) -> void: pass

## Are we alive?
func is_alive() -> bool: return despawned_at == World.NEVER

## Called when destroyed
func destroyed() -> void: pass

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
