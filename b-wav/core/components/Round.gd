class_name Round
extends Rollbackable

## Created for pne round of the match. Do this after characters are added.
##
## Once someone is out of health (after their hitstop), they lose a stock and
## this round makes the next one, which puts everyone back where they started
## and clears every bullet. Out of stocks means the other player wins.
##
## magical

const COUNTDOWN_DURATION = 3
const GAMEOVER_DURATION = 10

var COUNTDOWN_PREFAB = preload("res://assets/objects/countdown.tscn")
var GAMEOVER_PREFAB = preload("res://assets/objects/gameover.tscn")

## [member winner] when both players ran out of stocks on the same hit
var countdown: Variant
var duration = 3
var number = 1
var winner = -1

func _init(_number: int = 1) -> void:
	var tree = Engine.get_main_loop() as SceneTree
	if _number < 0:
		duration = GAMEOVER_DURATION
		countdown = GAMEOVER_PREFAB.instantiate() as GameoverEffect
	else:
		duration = COUNTDOWN_DURATION
		countdown = COUNTDOWN_PREFAB.instantiate() as RoundCountdownLabel

	countdown.timer = float(duration)
	tree.current_scene.add_child(countdown)
	
	rollback_fields = [ "winner" ]
	number = _number

func destroyed() -> void:
	if countdown != null: countdown.queue_free()

## raaahhh hack rn >_>
static func current() -> Round:
	for i in range(World.entities.size() - 1, -1, -1):
		var entity = World.entities[i]
		if entity is Round and entity.is_alive(): return entity
	return null

## Can characters attack and get hit right now? (true when there's no round
## at all, so tests without one still work)
static func is_fighting() -> bool:
	var round = current()
	return round == null or round.fighting()

func fighting() -> bool:
	return winner == -1 and World.game_tick - spawned_at >= duration * World.TPS

## Game ticks until the fight starts, 0 once it has started
func countdown_left() -> int:
	return maxi(duration * World.TPS - (World.game_tick - spawned_at), 0)

func is_over() -> bool:
	return winner != -1

func tick(_t: int) -> void:
	if winner != -1: return
	if countdown != null: countdown.timer = (spawned_at + duration * World.TPS - World.game_tick) / float(World.TPS)

	# track a list here incase if both trade LOL
	for character in World.characters:
		if character.get_health() != 0: continue
		
		character.respawn()
		World.despawn(self)
		if character.stocks > 0:
			World.spawn(Round.new(number + 1))
		else:
			World.despawn(character)
			World.spawn(Round.new(-1))
