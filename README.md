# bullets over soundwaves
pvp danmaku game inspired by maiden &amp; spell with music based elements
magical's rewrite of the month old vfx branch...

## rollback
* combination of what was originally in the [vfx branch](https://github.com/ivzz77/b-wav/tree/vfx) and our current architecture in [merge test](https://github.com/ivzz77/b-wav/tree/merge-test)
* physics engine implementation is in [World]
* uses the [webrtc extension](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) to work in godot, and assumes that you have the [windows export template](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_windows.html) to build the game

*30% packet loss, 50ms latency*

https://github.com/user-attachments/assets/edc721a9-a3bc-4009-b4e4-5aac792c9cff

## networking
* only packet so far being sent is for movement and bullets.
* our implementation is based off of [GGPO](https://www.ggpo.net/), which basically does:
    * client side prediction on the local player
    * resimulate the world given the opponent's inputs once we recieve them, and we speculate that they maintain the same inputs
    while waiting for the next batch

* formatting goes like
```cpp
struct movement_packet {
    uint8_t msg_input; // this is some sentinel
    uint32_t tick; // current tick of this player
    uint32_t confirmed; // which tick we currently agree upon
    uint32_t hash; // the current hash of the world, if these are different then we must resimulate the world!
    uint32_t first; // first tick that we will change, which is after the last tick our peer sent us
    uint32_t count; // how many inputs we would like to provide

    input_packet inputs[];
};

struct input_packet {
    int8_t input_x;
    int8_t input_y;
    uint8_t buttons; // buttons and stuff pressed, like focusing or attack
};
```
* for rollbacking specifically, if the amount of packets we agree upon goes beyond the prediction error, we stop simulation for a bit until both players catch up with eachother.
    * in the case that it does desync, it's just marked as an internal bug from determinism, so yeah. might need to make it like reserialize the
    world's state if desync occurs (which im banking that my stuff is currently deterministic.)

## changes
* added more functionality to the physics engine abstract class
    * so, added spawn_attack (optimized collection of bullets, best for already predetermined paths)
    * i also added create_timer, a timer object that has a callback function. helps alot w/ timing based logic
    * spawn_bullet (general path, bullets whose state depends on the previous physics state)
    * query_bullets (used to get bullet positions in bulk)
    * there is now a delineation between network ticks and ingame ticks (this is to support hitstop on hit, cuz damn that feels awesome)
* also didn't really have any use for getting positions of individual bullets (because of the bulk operation), so that's omitted from the physics engine

## findings
* interpolator logic doesnt really matter now since player rollback does that interpolation for you lol
* added a bit more to the physics engine abstract class
    * added spawn_attack (optimized collection of bullets)
    * added query

## todos
* reuse the capsule vs capsule tests for swept collision, currently only doing discrete checks in the testing suite.

https://github.com/user-attachments/assets/57448dd7-1bf4-4a2a-adda-fbdd340cb2ed

