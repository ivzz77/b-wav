class_name World

## Handles the entire game's simulation.
## The simulation ONLY has characters, spawners, and bullets. These
## are stepepd at a fixed rate and are able to be rwound.
##
## It is a static class, there is only one world, so call [method reset] before
## every match.
## 
## Everything changing is a [RollbackEntity], so rollback is one loop.
## Also, there are two clocks.
## [method get_tick] is the networking clock and goes forward beyond hitstop
## [method get_game_tick] is the current ingame time clock and stops at hitstop
## 
## For local play, use [method set_input] on both players, and [method simulate] once per tick.
## Please note that [NetworkWorld] does the same (hopefully atleast, lmao.)
## magical

const MAX_ROLLBACK = 64
const HISTORY = MAX_ROLLBACK + 1
const NEVER = 0x7fffffff
const TPS = 60
const HITSTOP_TICKS = 30
