class_name InputManager

static func get_keyboard_input():
	var direction = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D): direction.x += 1
	if Input.is_physical_key_pressed(KEY_A): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_S): direction.y += 1
	if Input.is_physical_key_pressed(KEY_W): direction.y -= 1
	var actions = 0
	if Input.is_physical_key_pressed(KEY_SHIFT): actions |= Character.Action.FOCUSING
	if Input.is_physical_key_pressed(KEY_SPACE): actions |= Character.Action.ATTACKING
	return [direction.normalized(), actions]
