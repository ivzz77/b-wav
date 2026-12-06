class_name Event

## Custom signal. Similar to how I'd do custom
## Luau signals (same premise.)
## magical

var _connections: Dictionary[Callable, bool] = {}

## Clears all of the connections of this signal
func cleanup() -> void:
	_connections.clear()

## Listens to the signal, and uses callback [param fn]. Returns
## a function to destroy the connection.
func listen(fn: Callable) -> Callable:
	_connections[fn] = true
	return func() -> void: _connections.erase(fn)

## Fires all signals in here.
func fire(args: Array[Variant]) -> void:
	for fn in _connections: fn.callv(args)
