## rollback
* rollback netcode :3

## changes
* main differences: assets/sprites/... put your sprites images here
* assets/sounds/... put your sounds here
* assets/font/... put your fonts here
* assets/shaders/... put your shaders here

## interacting with the rollback system.
* to access characters and such, World.characters[id], and it gets the stuff from the Character
* however, be really careful! do not actually write anything (i just did it this way so you can view the members + functions of character cleanly w/o adding boilerplate in World)

## bullet system
* we run at 60 ticks per second!
* velocity is in pixels per tick, not per second! (we do it this way so we dont need *dt)
    * best practice is to use World.TPS for unit conversions
* we have a notion of fixed point units! so, 256 represents 1 pixel (the pixel movement is velocity >> 8)
* bullets that are 64 pixels away from the arena free themselves automatically.
* bullets can't hit anyone for the first 12 ticks after they spawn (SPAWN_GRACE).

## implementing ontop of the bullet system
* if you want to add a bullet kind, add it to `Spawner.Kind` and give it a `RADIUS`
* give it to a sprite pool with renderer.add_bullet_pool(kind, sprite)

## simulation vs rendering
* simulation code occurs in tick, pattern, and act. It can read anything in World and write only to its own fields.
It can't touch nodes, sounds, Input, Time, randf(), or anything that isn't the same on both machines
* rendering code can read anything but must never write to the world
* sounds and particles belong on the rendering, side triggered from state such as last_attack or hitstop getters. They can't be triggered from act()
because it reruns during rollback

## implementing ontop of the rollback system
* say that you want to create a border or something
```gd
class_name Border
extends Rollbackable # this can now be properly rolled back

var size: Vector2i = Vector2i(1920, 1080)

func _init() -> void:
    # You have to assign rollback_fields when assigned.
    # This is important so the rollback system can actually save your member!
    rollback_fields = [ "size" ]

func tick(t: int) -> void:
    # Now, you can do whatever to size, the fields will be saved AFTER ticking.
    size = Vector2i(sinf(t / 60.0) * 500 + 1000, 1080)

# Note how the only time you ever needed to consider rollback is just for assigning rollback_fields
# The rest you don't have to, size will always abide rollback

# Also, to use this, make sure to call
# World.spawn(Border.new()); otherwise tick is never called.
```

* say that you want to make a character attack
```gd
class MyCoolAttack extends Spawner:
    func _init(by: Character, facing: float) -> void:
        super(by, facing)

        # When creating this attack, say we want to make it aimed towards the player.
        # So, you can set the angle field (this rotates ALL of the bullets). In this case
        # we'll set the angle to 0 (it is initialized to 0 alr, but its because we have homing lol)
        angle = 0

        # Say you want to make a circle of hearts or whatever and make it push outwards,
        # you can follow it this way
        for i in range(10):
            spawn_polar(i * 36.0, 13.0, Kind.HEART, 20.0)


    func pattern(age: int) -> void:
        # Maybe instead you would like it to target the opposing player(lol)
        if age == 0: print("i was just spawned!")

        var target = World.characters[1 - player].get_position()
        for i in range(count()):
            var direction = target - get_position(i)
            set_velocity(i, direction.normalized() * 13)
```
* say you want to add a character attack or something
```gd
# woah
func act(t: int) -> void:
    if (actions & Action.ATTACK) != 0 and is_ready(0):
        set_cooldown(0, 24)

        # Just do whatever!
        for i in range(8): World.spawn(Claw.new(self, aim()))
        CharacterRenderer.play(player, "attack")
        last_attack = t

    if (actions & Action.SPECIAL) != 0 and is_ready(1):
        set_cooldown(1, 240)
        World.spawn(Hearts.new(self, aim()))
        CharacterRenderer.play(player, "attack")
        last_attack = t
```

## what to not do
* say that you want to create a border or something
```gd
class_name Border
extends Rollbackable # this can now be properly rolled back

var size: Vector2i = Vector2i(1920, 1080)

func _init() -> void:
    # You have to assign rollback_fields when assigned.
    # This is important so the rollback system can actually save your member!
    rollback_fields = [ "size" ]

func tick(t: int) -> void:
    # Bad! You're depending on how long the program has been running for, so use t instead for this case.
    # This is because clients have a different answer for this, so do NOT make the state depend on
    # functions that have a different answer across machines!
    # If you are depending on another entity, refer to them using World.entities[id]
    size = Vector2i(sinf(Time.get_ticks_msec()) * 500 + 1000, 1080)
```
* say that you want to make a character attack
```gd
class MyCoolAttack extends Spawner:
    func _init(by: Character, facing: float) -> void:
        super(by, facing)

        # When creating this attack, say we want to make it aimed towards the player.
        # So, you can set the angle field (this rotates ALL of the bullets). In this case
        # we'll set the angle to 0 (it is initialized to 0 alr, but its because we have homing lol)
        angle = 0

        # Say you want to make a circle of hearts or whatever and make it push outwards,
        # you can follow it this way
        for i in range(10):
            spawn_polar(i * 36.0, 13.0, Kind.HEART, 20.0)


    func pattern(age: int) -> void:
        # Maybe instead you would like it to target the opposing player(lol)
        if age == 0: print("i was just spawned!")

        var target = World.characters[1 - player].get_position()
        for i in range(count()):
            var direction = target - get_position(i)

            # Never use a randomizer here! Try using noise that respects
            # the age of the pattern, or the current game_tick.
            set_velocity(i, direction.normalized() * 13 * randf())
```
* say you want to add a character attack or something
```gd
# woah
func act(t: int) -> void:
    # Never depend on the Input.XXX library here, the result of this would be vastly different
    # on your peer, who probably didn't press the action for "Hi".
    if (actions & Action.ATTACK) != 0 and is_ready(0) and Input.is_action_just_pressed("Hi"):
        set_cooldown(0, 24)

        # Just do whatever!
        for i in range(8): World.spawn(Claw.new(self, aim()))
        CharacterRenderer.play(player, "attack")
        last_attack = t
```