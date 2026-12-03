class_name BulletData

const BULLET_RADIUS = { Kind.CIRCLE: 50.0, Kind.HEART: 40.0, Kind.SMALL: 20.0, Kind.WIDE: 32.0 }

enum Pattern { SPIRAL, HEARTS, PYRAMID, CIRCLE_CIRCLE, ZIGZAG, CLAW }
enum Kind { CIRCLE, HEART, SMALL, WIDE }

static var _sprite_registry: Dictionary[int, Sprite2D] = {}

## Registers a Sprite2D into the registry 
static func register_sprite(kind: int, sprite: Sprite2D) -> void:
	_sprite_registry[kind] = sprite

## Gets the sprite associated for this attack [param kind]
static func get_sprite(kind: int) -> Sprite2D:
	return _sprite_registry[kind]
