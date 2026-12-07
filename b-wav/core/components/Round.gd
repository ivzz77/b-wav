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

## [param _number] is -1 for the game over screen
func _init(_number: int = 1) -> void:
	rollback_fields = [ "winner" ]
	number = _number
	duration = GAMEOVER_DURATION if number < 0 else COUNTDOWN_DURATION

func create(parent: Node2D) -> void:
	countdown = own(parent, (GAMEOVER_PREFAB if number < 0 else COUNTDOWN_PREFAB).instantiate())

func render(t: int) -> void:
	if not is_instance_valid(countdown): return
	countdown.visible = is_alive()
	countdown.timer = (spawned_at + duration * World.TPS - t) / float(World.TPS)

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

## Never once the game's over
func fighting() -> bool:
	return number >= 0 and winner == -1 and World.game_tick - spawned_at >= duration * World.TPS

## Game ticks until the fight starts, 0 once it has started
func countdown_left() -> int:
	return maxi(duration * World.TPS - (World.game_tick - spawned_at), 0)

func is_over() -> bool:
	return number < 0

func tick(_t: int) -> void:
	if winner != -1: return

	# track a list here incase if both trade LOL
	for character in World.query(Character):
		if character.get_health() != 0: continue
		
		character.respawn()
		World.despawn(self)
		if character.stocks > 0:
			World.spawn(Round.new(number + 1))
		else:
			World.despawn(character)
			World.spawn(Round.new(-1))
