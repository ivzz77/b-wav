# Back-end Structural Overview

## Rationale

The goal of this system is to abstract away all the complicated bits of multiplayer, so whether the game is online or not should not change any other code.

Benefits:
- Game logic can be written once, and only once, for all methods of play.
The game logic script does not have to be aware of where its events are coming from.
The same code that runs for local multiplayer can run on a networked client, or even the server itself.
- External systems have access to a simple unchanging API.
- Components are easy to collaborate on since they keep implementations isolated
- The scope of the project is more flexible since decoupled components are easier to change.

## Component Overview

```mermaid
block
    columns 3
    in(("Input")) vfx(("VFX")) sfx(("SFX"))

    block:g:3
        columns 3
        comm["Communication Layer"]:3

        a1<["Input"]>(down)
        a2<["Events"]>(up)
        a3<["Motion"]>(up)

        logic("Game Logic"):2
        interp("Interpolator")

        a4<["Collision"]>(y)
        a5<["Network"]>(y)
        space

        phys["Physics Engine"]
        sync["Synchronizer"]

        logic --> interp
    end

    in --> comm
    comm --> vfx
    comm --> sfx
```

### Communication Layer

This provides the API which all other external systems, such as input, VFX, SFX, UI, and everything else will interact with.
The API of this object will never change, no matter how the internal structure is configured.
This abstracts away the internal implementation from the external systems, so they do not have to be concerned with where the game state is coming from or how it's produced. This is a version of the [facade design pattern](https://en.wikipedia.org/wiki/Facade_pattern).

### Game Logic

This unit is the main controller of the game.
Given inputs from other components, like player input, collision events, player data from over the network, it will make actions which change the state of the game.

The benefits of this architecture show the most in this component.
In other games, such as ones where multiplayer was retrofit in, game logic code has to be designed twice, once for local play and once for online.
This makes it significantly more complicated, easier to create bugs, and harder to change.
Instead, the communication layer will wire the game logic unit to the other components, so that it is not concerned with where the events are coming from, or where the events its generating are actually going to.
An event such as "player 2 moved" may come from the client's machine or a server over the internet, but the game logic will function in the same way.

The script for the game logic unit is designed to change often.
As we tweak parameters or change how the gameplay works, this script will contain all those changes.
Because of the explanation above, only one game logic script has to exist, which should work seamlessly on local play, online play, and even a game server.

## Physics Engine

This is responsible for reporting collisions between players and projectiles, and for calculating projectile movement each tick.

## Interpolator

The game's back-end will operate on a fixed tickrate. 
However, systems such as VFX should display at whatever the current framerate is, which could be higher than the tickrate.
The interpolator simply takes continuous output data from the game logic unit, and interpolates it to be smooth on different refresh rates.
This also abstracts the tickrate itself from the display logic, meaning that the tickrate can easily change if necessary for performance reasons.

## Synchronizer

This unit is responsible for keeping the client synced with a game server during networked multiplayer.
It will receive data from over the network, and process it in such a way that makes it "current."
This is where the networking dark magic comes in.
The benefit of having this a separate component is that multiple netcode implementations are possible without changing any other system.

On local play, this component is unnecessary and can be left out.