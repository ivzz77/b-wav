extends ColorRect

## Nathalia's battle UI into per label :D

@export var player_id: int
@export var heart_icons: Array[Sprite2D] = []
@export var stock_icons: Array[Sprite2D] = []
@export var player_color: Color

var _current_player: Character

func update_health_marker() -> void:
	var stocks = _current_player.stocks
	var hp = _current_player.get_health()
	hp *= sign(stocks)
	
	for i in range(heart_icons.size()):
		heart_icons[i].visible = i < hp

	for i in range(stock_icons.size()):
		stock_icons[i].visible = i < stocks

func _process(delta: float) -> void:
	##TODO nathalia; hurt sprite!
	_current_player = World.player(player_id)

func _make_duplicate_mat(obj) -> Material:
	var duplicate = obj.material.duplicate() as Material
	obj.material = duplicate
	return duplicate

func _ready() -> void:
	_make_duplicate_mat($Icon).set_shader_parameter("outline_color", player_color * 0.5)
	_make_duplicate_mat($selection2).set_shader_parameter("tint_color", player_color)
	_make_duplicate_mat(self).set_shader_parameter("outline_color", player_color)
	
	for heart in heart_icons: heart.modulate = player_color
	for stock in stock_icons: stock.modulate = player_color
	
	if player_color == Character.REMOTE_TINT: $Icon.modulate = player_color
	Signals.health_changed.connect(update_health_marker)
