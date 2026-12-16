# bullets over soundwaves
pvp danmaku game inspired by maiden &amp; spell with music based elements

## Summary
A PVP danmaku game inspired by [Maiden & Spell](https://www.minodevgames.com/home) with music based elements. It also has rollback netcode :3

A bullet hell between two equals where both must dodge, attack, and use their moves to survive and corner the other. Players must act and abide by the rhythm and character of the background music to make the most of their abilities and gain the advantage

With music itself being dynamic, so too shall the battlefield.

(Note: Music-based elements currently not implemented)

## Project Resources
* [Web Demo, hosted by Colin :)](https://bwav.lightbeam.fun/)
* [Itch.io page](https://generalbuckets17.itch.io/bullets-over-soundwaves)
* [Trailer](https://youtu.be/iBdCtYW-vrg)
* [Press Kit](https://ivzz77.github.io/b-wav/)
* [Proposal](https://docs.google.com/document/d/1QlwWF9vEB5iqUAO7bLyL4LsDn5sUs6P6E8zsMSWogK8/edit?tab=t.0#heading=h.i3tv2mxf7h7z)

## Gameplay Explanation
* In b/wav, the game should be played by predicting your opponents attacks and strategically positioning yourself in order to survive. Unlike other fighting games, positioning and readability are fought for! Learning how to efficiently dodge attacks, open yourself up for more attacks, the song, and how to read your surroundings is greatly encouraged in order to play effectively.
* Controls: WASD, Space: focus, Left-Shift: mobility, J: primary attack, K: secondary attack, L: tertiary attack, Semicolon: special attack
* For KAT, you can use the brush mobility item to move around in a circle and create a Catseye! In order to use is, hold semicolon (releasing stops the laser beam), and you can do this up to 2 times. You can also steer the beam's direction through using the brush, moving up and down to change the direction of the attack.

## External Code, Ideas, and Structure
### External code
* [Muhammad Ahmad's raymarcher](https://www.shadertoy.com/view/3f2Sz3) on shadertoy. Licensed with Unlicense. [Code](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/shaders/fractal.gdshader)
* [AGX tonemapper](https://www.shadertoy.com/view/cd3XWr) on shadertoy. No license provided. [Code](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/shaders/fractal.gdshader)
* [Marching Ants](https://godotshaders.com/shader/animated-selection-rectangle-marching-ants/). Licensed with CC0. [Code](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/shaders/border.gdshader)

### External ideas
* [GGPO](https://www.ggpo.net/) networking as the foundational idea for networking. No code was directly used from this project.
* [NodeTunnel](https://github.com/curtjs/nodetunnel/tree/main/addons/nodetunnel) as a way to understand Godot's networking architecture.

## External structure
* None; we made our own structure for this game

# Team Member Contributions
## Brentt (magicoal-nerb)
### Main Role (Movement and Interaction systems, later extended to Networking)
* Creation of the character movement, bullet, and networking engine in the game. My main challenge throughout this project was creating rollback netcode that was
"invisible" to other programmers. This caused many revisions of these systems to happen within the game, as seen in [rollback](https://github.com/ivzz77/b-wav/tree/rollback), vfx (merged and deleted), and [main](https://github.com/ivzz77/b-wav/tree/main).

* Despite already knowing netcode in the past, these three revisions of the same systems, taught me alot regarding P2P (peer-to-peer) networking and game architecture under this system. One of the major contending points was early in the game's development, regarding the interval and discrete tick-based system. The interval system had significant merits; being really accurate down to the microsecond, and the game being broken down into a series of events, decoupling the overall game state (which I think is still a novel technique that requires more exploration in gamedev.) However, the main issues regarding the interval system was the non-deterministic collision resolution (collisions needed to do a root-finder in order to work continuously,) which caused us to reconsider the design of these intricate systems (because, I didn't want to then R&D time that would have been otherwise spent on making a game.)

* My second iteration of these systems was my first attempt ever at GGPO styled netcode, which requires two invariants; the world must be rollbackable, the world must be deterministic. It was originally designed around Beam's abstract class interface of the Backend and Communication layers of the game, since he originally was going to do the networking stack of the game. However, as development continued, I pushed my role to also include networking. Now implementing the main [physics_engine](https://github.com/ivzz77/b-wav/blob/rollback/b-wav/core/backend/physics_engine.gd) of the game, I realized that this model was still not flexible enough to make rollback feel "invisible," and the rollback branch still felt like overcomplicating the problem. As such, I rewrote the engine a third time!!

* The final iteration of these systems were a compromise between Elly's design of the character logic system, the registry patterns (exhibited in both of Elly and my branches of the project), where we decided to decouple the way bullets and attacks were represented in the game. Rather than keeping them separate (we did this originally because we can then optimize steppable bullet trajectories on rollback(Elly), and attacks use the really fast rollback optimizations(mine)), we compromised on a Spawner (which combines both designs into one class that can be extended.) Another key insight with this new design comes with making properties being able to be rollbacked rather than as a special case (I originally had a specialized solver for player positions, bullets, and timers, which significantly added more bloat in the game.) As such, this resulted in the creation of [Rollbackable](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/utility/Rollbackable.gd), which significantly simplified the networking process through a ring buffer (although, not as efficient as past implementations due to dynamically getting members of a class.)

* For the movement and interaction systems; all iterations have a velocity snapping movement. This is designed on purpose because we emphasize precision and responsiveness on the game, as including some inertia based movement made the game feel much more unfair to play in.

### Sub-Role (Technical Artist)
* Created the player sprites, bullet art, the hit VFX, UI shaders, and shader effects in the game, helping contribute to the juice that the final game has.

* Unlike the architecture rewrites I had for my main role, the sprites we created were kept throughout the game's development.

* For the shader effects specifically, I wanted to challenge myself and learn Raymarching (as it was one of the many techniques I have not yet encountered in my Graphics Programming journey.) Specifically, I modeled the [Menger Sponge](https://en.wikipedia.org/wiki/Menger_sponge) fractal and derived the SDF (signed distance function) of it for use in my raymarcher.
    * I went through this journey of making a Raymarcher because of one of our inspiration tracks for the game's background music [XNOR XNOR XNOR](https://www.youtube.com/watch?v=3qnrewFcnQs), which throughout my listen, made me think about fractals, akin to how they were presented in [Aleph-0](https://www.youtube.com/watch?v=6WsM9ExX7Bg) song.
    * I am also planning to hopefully incorporate this technique to explore raytraced global illumination solutions for my own personal game engine, which uses my own Vulkan wrapper [ggpu](https://github.com/magicoal-nerb/ggpu), which supports raytracing acceleration structures and modern Vulkan 1.4, which is beyond the scope of this class (or any of the Graphics Courses at Davis.)

* I also built custom UI shaders, including the ones for the player frames, persona 5-inspired inverted frame masking, the text wobble, smooth ability cooldown gauges (rather than just using Control UI nodes,) which gave us much higher graphical and animation fidelity with GPU driven animation + transitions. :)

### Contributions outside of roles
* Created [NetworkWorld](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/NetworkWorld.gd), which extended outside of my originally assigned roles (in M&IS).
* Created the [utility AI](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/game/CPU.gd), which helped me balance attacks (since the AI is actually pretty good,) and is really fun to fight against. I created the AI to mimic what a player would do, by making it stick to the keyboard keys for directional movement, occasionally pause, and have resistance against moving in the opposite direction. The design is close to what I usually make for my utility AI systems, so this was no exception. The AI also has dodging mechanisms and strafing to make it feel more human-like :)

### Joint contributions
* Helped construct and polish the user interfaces that Nathalia and Jimmy designed, pairing their layouts with custom UI shaders (such as the liquid cooldown capsules and stylized frames) to add extra visual flair to the final UI. :)
* Throughout the game's development, I always joint contributed with Elly, and Colin in order to follow their specifications and design for the game. Both were insanely influential on how the final game's architecture is designed, and allowed us to create a game that we are comfortable programming in and going over the ludicrous task of making a networked game. The architecture here was a joint effort by Elly and Colin specifically, so I thank them a lot for that aswell.

### Claim 1 [Code Standards and Review], Mastery
* Evidence: [Kat.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/character/kat/Kat.gd), [GameLogic.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/game/GameLogic.gd), [Match Handler PR](https://github.com/ivzz77/b-wav/commit/889d95c91cf9e0d959c8fa3d1feb38b63f5589b8), [World](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/World.gd#L68), [Network World](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/NetworkWorld.gd), [Rollbackable](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/utility/Rollbackable.gd), [Network](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/game/Network.gd)

* Contribution: I helped establish the repository's GDScript conventions, created core classes such as World.gd, NetworkWorld.gd, GameLogic.gd, Network.gd, and ported Kaze's Kat.gd onto the Rollbackable API, and reviewed Colin's match-handler networking code.

* Explanations and Evaluation;
    * Code Standards and Readability; all scripts follow Godot's native style conventions, using _ prefixes for private members, and ## doc comments with [param] tags (as seen in the attached files,) so teammates can read API directly in Godot's built-in documentation. To keep files readable, I enforced strict LOC limits and made specific, consolidated logic rather than over-fragmenting data structures across files, an earlier approach that cluttered the workspace and slowed down peer reviews in past projects.
    * Code Review: When porting Kaze's Kat.gd to the Rollbackable API, I preserved their original structure and comments so their gameplay logic remains intact and easy for them to maintain. I also reviewed Colin's match handler code and caught that Godot lacked native support for their initial challenge-response method, so I guided them to switch from Ed25519 to RSA. I did this because Godot 4's Crypto class does not natively support this challenge, whereas `Crypto.generate_rsa(2048) + Crypto.sign(HashingContext.HASH_SHA256, ...)` did. Thus, I kept it aligned to what Godot expects (see: Network)
    * Architectural Analysis; I analyzed how my past designs (in the rollback branch) tend to create special case lists (like a separate characters array alongside general entities,) which created unnecessary state tracking bugs for me to debug. Initially, this was meant as a slight optimization to use faster rollbacking algorithms per object, but the amount of bugs I faced implementing it was way too infuriating (since state was fragmented.) However, my new design unifies everything under World.query(Class) and merging rendering directly into each distinct entity class eliminated the duplicate state and made rollback smaller and way harder to break.
* Assistance; None.

### Claim 2 [Versioning and Team Development], Mastery
* Evidence: Commit History on [main](https://github.com/ivzz77/b-wav/commits/main), [rollback](https://github.com/ivzz77/b-wav/commits/rollback), [issue tracking](https://github.com/ivzz77/b-wav/issues?q=is%3Aissue+state%3Aclosed), [rollback branch demo](https://github.com/ivzz77/b-wav/blob/rollback/README.md)
* Contribution: I isolate feature work onto dedicated branches (rollback, vfx) before merging into main, enforcing scoped commit prefixes across my commits, actively tracking and closing Elly's milestone tasks on Github Issues, and shared screen-recorded demos to coordinate integration with the team (on discord and also on branch READMEs.)
* Explanation and Evaluation;
    * Scoped commit prefixes and branching; Early in development, unprefixed commits and overlapping changes made it difficult to distinguish subsystem changes and made it harder to regression test. After a close call on vfx where unclear history nearly caused me to lose uncommitted work, I standardized on isolating major systems onto feature branches (rollback, vfx, which are now all merged/cleaned up,) and prefixing every commit by scope. For example, I would have prefixes like (rollback:, vfx:, ui:, playtest:, character-skills:, tutorial:) as visible in our main commit log. Evaluating this against generic commit messages or working directly on main, scoped prefixes made main stable and makes tracking and reverting subsystem regressions fast for everyone.
    * Milestone Tracking and Team Coordination; to make sure our team is aligned across features, I actively used the repository's Github Issues page to track, verify, and close out the milestone tasks Elly set up, which was much more reliable than using discord because it gives everyone a clean record of what was completed and remaining. I posted screen recordings, video calls, and such, to document my progress and verify the behavior (some on call) before my team pulled the updates.
* Assistance; none.

### Claim 3 [Interaction Loops], Mastery
* Evidence: [CPU.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/game/CPU.gd), [Hitstop](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/World.gd#L121). [Spawn Grace](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/components/Spawner.gd#L20)
* Contribution: When implementing the bullet system, I had to implement a bullet spawn grace-period, telegraph logic, and the hitstop/screenshake feedback, and the entire Utility AI in CPU.gd
* Explanation and Evaluation; Given that we have a very fast paced bullet hell, the combat breaks down if player HCI violates human reaction limits, which is roughly ~200ms.
    * For the telegraph -> reaction -> feedback cycle, we had a problem of unfair instant hits. To prevent this, I implemented a bullet spawn-in delay so spawn positions act as visual telegraphs, giving players time to read the patterns and macro dodge or find negative space. When a hit lands, hitstop and camera shake briefly happen in order to confirm the hit for both players. The hitstop also gives the players some breathing room to anticipate and dodge their dense patterns. Comparing our current build against earlier testing branches without spawn-in delays or hitstop further reinforced that removing the hitstop cues made unavoidable damage in combat legibility.
        * Note that I also tried telegraphing attacks through reticles or warning lines before spawning, but this increased visual clutter and made it kind of unnecessary, since bullet spawn positions already communicate trajectory. Adding more clutter to a game where players must fight for screen real-estate made this reticle approach unfair.
    * Loop Tuning w/ Utility AI. Through writing CPU.gd, I was able to test and evaluate Kat's attack-response loop. By modelling perception through a LOOKAHEAD, evaluating risks (_risk, _dodge), and human-like latency (hold_timings) exposed timing flaws in Kat's kit, specifically with the telegraph of her beam startup and basic attacks being too dense. After our initial playtest at the festival and outside playtesters, I sparred against the Utility AI and helped diagnose the dense bullet patterns. I found that many people were "mashing and praying," because the bullets were violating this human reaction limit. After [reducing the overall bullet density](https://github.com/ivzz77/b-wav/commit/99bcc51aff5b19b3da970ee29f2b35df3e269137) and increasing the hitbox delay, I found that later playtesters found the combat much more enjoyable and fun to dodge in.
* Assistance; None.

---

## Additional Engineering Context (only for reference, these are not submitted claims.)
*Note; my claims for the final project are listed above. I'm including these as extra notes to provide more context on our rollback netcode architecture, utility AI, and testing pipeline in case if it helps reviewing the repository! Hope it's cool to comb through with the extra context!*

### [AI Systems] (This isn't even a claim. I just wanted to talk about this briefly.)
* For the AI system (which is in play/cpu), I evaluate a "locally optimal" decision that the AI can take through the use of utility AI (we estimate this through a heuristic, the cost of a specific action.) I provide a cost of specific actions, such as attacking (basic attacks are always used when cooldown is used), movement (9 different options, I evaluate the likelihood the AI would get hit by the opponent's bullets by holding in that direction,) and committing to hard-coded interactions (like creating the laser beam, and steering the beam.)
    * The main challenge I faced with earlier iterations of the AI was that its movement did not feel human at all; it looked weird gliding around the player and did not feel like an actual opponent. As such, I either had the option to: quantize the movement directions when evaluating cost, or just only allow the AI to move in one of the 8 directions. Ultimately, I did a mix of both. I did the quantization for dodging (this just moves the AI perpendicular to where the predicted bullet velocity is.)
* For dodging, there is a significantly more rigorous way of solving this problem (you have a bunch of half spaces, the dual space is just concatenating all of the perpendicular vectors and finding a Lambda_{i} >= 0 s.t. C(x_i) >= 0,) and you can get an exact solve. Mine is very approximate; I sum all orthogonal directions to avoid trhe target within some LOOKAHEAD time, which is a weighted average btwn TOI and proximity. However, this is fine because approximate the solution over time with more timesteps (we have 60 per.) Doing this is okay; the AI kinda oscillates a little bit, but given the real time constraints, this was a pretty good solution.
* I also do one last pass where I give a time for the AI to hold their input (they commit to one direction for a minimum amount of time) to give a better illusion of a player controlling it, which I think is very convincing now :)
    * Remember, all of this under 250LOC!

### [Evaluation and Iteration] (I already have this mastery. You can see it if you want to.)
* So imagine this for creating a game that feels good but also has to be networked; Everything from your opponent is in the past. Everything must be able to be resimulated exactly. Everything that depends on the game state must depend on something that can be easily rolled back, reversed, or stepped. This problem space made an otherwise easy kind of genre to implement insanely difficult to work under networking, especially since it MUST be fair amongst both players, and that there is no real tolerance for error under this setup. This was especially harder given our goal of doing peer-to-peer GGPO styled netcode, which would automatically client disconnect if a desync occurs!
    * Throw away the intuition you had for networking a multiplayer FPS game, or some game with server authority. In those types of games, there is tolerance of error (it's okay if the player positions are not exact or some physics objects don't replicate properly.) None of those apply in this case, because bullet replication is very critical for the main gameplay loop, and player positions must be exact in order for aimed shots to work properly. Now, you have to also make the players' world states match up with eachother rather than the server attempting to agree with you, which is a completely different ask (this is very important because otherwise, the game will desync and GGPO styled netcode games either just disconnect you with a desync error, or just have a completely different match on both screens)
    * We canned the traditional model because we have a very low error tolerance for a game as precise as this, hence, we tried experimenting with a really precise model (the event system, which I will show briefly, and then the tick system, which is the design we ultimately settled on.)
* As overviewed from my main role, I had to iterate through this game's vital movement, physics, and networking systems three times in order to finally land on the current implementation in main. The first iteration, the VFX branch, uses a probably novel event based system of handling networking. This worked at the microsecond level and was insanely precise (like, geometry dash click between frames styled precision.) However, this posed the first challenge against our GGPO model, physics responses are not deterministic, because we were doing continuous collision rather than discrete intervals to manually check.
* Since the physics response was not able to be expressed deterministically (although, I would love to revisit this some time and devise and algorithm that does and maybe publish this technique,) I was not willing to go through R&D to figure out this event system. The second iteration, the rollback branch, uses a more traditional tick based approach towards game updates. This works at 60TPS, and works like a traditional GGPO styled networking system. The main issue, was that it did not match the mental model of Elly or Colin had about the game, and it did not feel very friendly to build upon, especially since this was my first time doing this sort of rollback netcode.
* Thus, the implementation in main was created, where I made a friendlier rollbacking system that worked similarly to my previous design on rollback, but was cleaner and easier to interface with. As a joint effort with Elly and Beam's implementation, I then constructed Rollbackable; a class that objects can extend for rolling back members of a class (leveraging Godot's DSL features), which was significantly more intuitive than implementing a basically abstract ring buffer system to slightly compress data and resimulation time.
* I also helped out with balancing the game through using the [Utility AI](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/game/CPU.gd) I made to debug how attacks worked out on multiplayer. I made the AI pretty good at the game, and it allowed me to gain better insight on what needed to be nerfed or buffed in order to make the game pretty balanced.
   * The AI system I made was dual purpose; it was to demonstrate something for the game festival, but it was incredibly helpful in learning how to balance the game, as Kat's laser was insanely powerful (it had very little starting lag, which I later corrected after sparring against the bot.) With that nerf, it was insanely fun to fight against the AI and inflict the same on the AI, which is nice to have :) )


### [Debugging and Testing] (I already have this mastery. You can see it if you want to.)
* With a game that has rollback netcode, we have a new category of errors (coming from undeterministic state, desynchronization, packet loss), which makes it very very important to properly test the networking portion of the game in order to smoothly function.
* Throughout the development process, I created numerous test suites on rollback, vfx, and main, in order to properly test the networking system ingame. Otherwise, it would have been really hard to properly debug the issues I originally had such as kick desync, bullet position misalignment, packet loss due to programmer error, and such. Furthermore, I expanded my test suite to include proper networking parameters, like jitter, packet loss, and latency, which all attempt to mimick a live game over the wire so I did not push breaking changes that would destroy online play. This helped significantly because this helped smooth out my process porting local play into UDP + WebRTC, and it helped significantly make me quickly push out my code because of this clean test driven development system I created for myself. In doing so, I helped speed up my debugging process (for example, desync crashes I can send multiple hashes simultaneously to debug what was desynced,) and helped me better pinpoint otherwise almost untraceable bugs (as figuring out if your state was undeterministic or your code can cause floating point desync is not a very fun experience.)

## Nathalia Magdaleno (NatMag22)
### Main Role (UI)
* Built off of Jimmy's initial bones for the Main Menu and primarily worked on CreditsMenu, PlayMenu, along with the beginnings of the CharacterSelectMenu
* Created the Main Menu Manager, which was responsible for handling most Menu transitions
* Created the prototype of the Battle UI, focusing primarily on functionality

### Sub-Role (Audio)
* Assisted in splitting up the audio buses for the Master, Music, and SFX volume
* Created the sound effect for clicking buttons ([Simple Click 4.wav](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/sounds/Simple%20Click%204.wav))
* Created some first iterations of sound effects for being hit, [Classic Hit](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/sounds/B-Wav%20-%20Classic%20Hit%201.wav) and [Heavy Hit](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/sounds/B-Wav%20-%20Heavy%20Hit.wav)
* Created other sound effects such as [Clock Slow Down](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/sounds/B-Wav%20-%20Clock%20Slow%20Down.wav) and [Clock Speed Up](https://github.com/ivzz77/b-wav/blob/main/b-wav/assets/sounds/B-Wav%20-%20Clock%20Speed%20Up.wav), that were originally intended for the focus mode, but were not used in the final project.
* These sound effects were created by recording at home and using Audacity to combine and edit them, with the exception of the Clock Sound Effects. They were modified on Audacity with the original sound effect coming from [craigsmith](https://freesound.org/people/craigsmith/sounds/482772/?).

### Contributions outside of roles
* Created some assets use during play testing for the Ability Cooldowns, namely the [Outline and Fill](https://github.com/ivzz77/b-wav/blob/main/README-pictures/abilityCooldownDesignPics/natPlaceholderAbilityUi.png) of them
* Drew up a [logo](https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/b-wav_-_Logo_1.webp) for the game, of which the visual soundwave portion of it made it into the final logo.
* Found five people to play test and provide feed back for our project.
* Frequent member of team meetings to provide ideas and suggestions over how things could be implemented for other members and the game loop.

### Joint contributions
* Worked a lot with Jimmy over brainstorming the Battle HUD and how navigating through Menus should work. We especially spent a lot of time thinking of how to handle the rhythm UI, even if the system for it didn't get implemented in time, but also did similar design processes for the other menus.
* Jimmy and I both worked on how to make the Volume Sliders both change the volume but also change specific volume.
* I collaborated with Colin over the local logic of how the Menus should handle a player picking a multiplayer logic, and provided some mock-up functions for him to implement to assist with that logic.
* Worked closely with Brent as he designed the visual design for the UI, providing a few mockups for ideas and some feedback or suggestions on how best to convey information to the player. Combination of my and his implementation behind the logic of the Battle UI.
* Attempted to merge the menu managers that Brentt and I both did, unfortunately git stash did not retain them when attempting to do a git pull and it could not be completed in time.

### Claim 1 Interaction Design, Mastery
* Evidence: Design Ideas through [paper](https://github.com/ivzz77/b-wav/tree/main/README-pictures/paperUiDoodles), [paint](https://github.com/ivzz77/b-wav/tree/main/README-pictures/paintUiDoodles), implementation across time shown in the [godotUIMockups](https://github.com/ivzz77/b-wav/tree/main/README-pictures/godotUiMockups) folder.
* Contribution: I worked with Jimmy and Brentt to both design and implement the UI used across the project. This was done with feedback from the rest of the team, and communication over what was expected to happen before, during, and after matches.
* Explanations and Evaluation
	*  Focus on clarity over anything flashy with the UI, especially with initially implementing it. While having flashy graphics and the like is great, it doesn't mean much when it is unable to clearly portray the information it is meant to. The whole point of UI is that it makes puts part of the game's information in a visual or legible format, so other options that messed with visual clarity weren't ones that we felt were a good starting point. This can be seen in earlier iterations of the game, such as in [this commit](https://github.com/ivzz77/b-wav/commit/cad8882b2a2b164bc2010b359ad8f4598faeb31f) or [this commit](https://github.com/ivzz77/b-wav/commit/0c59d9e6bee97bdba7ea1ce453a07158528cc714).
	* I also played out with placements of where exactly in the Menu Tree that the Tutorial button should be places. Initially in an older commit I had it so that the local game modes were on the left side of the UI, with the multiplayer modes on the right, which can be seen [here](https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natPlayMenuMockup.png). However, it then occurred to me that a Tutorial was not quite on the same level in terms of other games modes, and then modified the UI in so that it there would be some visual separation from the other game modes, along with having the three "main" modes all grouped up together instead, seen in [this commit](https://github.com/ivzz77/b-wav/commit/0c59d9e6bee97bdba7ea1ce453a07158528cc714). But then once again, while there was separation between the Tutorial and the other game modes, the question then became if it should still be under the Play Menu or instead have it's own dedicated button on the Main Menu. That would make it easier for new players to find it and get oriented with the game, along with not claiming it is the same as the other games modes. So when Brentt and I worked on another iteration of the Main Menu, while parallel programming, I brought up this idea to him, and he implemented the transition from the Main Menu to the Tutorial via a button on the Main Menu seen in the final submission.
	* While the rhythm session wasn't able to be implemented on time, since it was one of the core parts of the initial plan, Jimmy and I spent a lot of time brainstorming what the UI could have looked like.
	* ![UI Development Sketch 1](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/natBattleUI.png)
	* ![UI Development Sketch 2](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/natBattleUI.png)
	* ![UI Development Sketch 3](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/jointUiDesignDoc.jpg)
	* One of the possibilities I was heavily considering was the one where the auto-aim line would also serve as the indicator for what time a player should attack for a buffed attack with the notes approaching in from both sides. It wouldn't be as cluttered as other options, and would be in the same area as the player was at all times, dealing with the issue of player attention that happened with indicators in static areas. However, a concern I had with it was in cases where the opponent would move around a lot and become likely to mess with a player's timing. Jimmy had brainstormed some possible UI of his own, one of which was the whole screen having the backdrop of incoming notes approaching the border of the screen. While we both agreed it couldn't be used due to how busy it could make the screen, we did like the idea of how it handled notes approaching, and combine that idea with my auto aim as the indicator idea, to instead have the circle around the player serve as an indicator. We felt like this both would deal with the main concern of players having to split their attention between different UIs, and also dealt with the drawback of the auto aim as the indicator. Our brainstorm for it can be seen [here](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ecs179_ui_design_brainstorm_20261108.png)
* Assistance: None

### Claim 2 Evaluation and Iteration, Mastery
* Evidence: State of the UI shown via [development images](https://github.com/ivzz77/b-wav/tree/main/README-pictures/godotUiMockups)
* Contribution: Worked with Jimmy and Brentt to brainstorm, mock up, implement, and modify menus throughout development.
* Explanation and Evaluation: 
	* Since the start of development, there were a lot of different ideas given by the team of what the game should be like, some of which contrasted or conflicted with each other. I did try to account for that by initially focusing on having the bare essentials necessary in terms of how the UI functions, since I didn't want to have all these fancy assets and stuff in while working and have them changed or deleted part way through, destroying the time that could have been spent elsewhere. I focused on establishing the logic behind the UI, which in my mind, should not be as susceptible to changing when it comes to changing assets. For the main menus, this was transitioning between them, and for the Battle UI, depicting the needed information to players. This was the current health, stocks, and ability cooldowns for the bare minimum. Which can be seen in the [prototype](https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natJimbattleMenuMockup2.png).
	* Some assets were initially drawn for the Ability Cooldown Bars, as at the time they used the TextureProgressBar node and could not be seen to play test their logic otherwise. While the standard ProgessBar would have used the same logic as TextureProgressBar, the art direction back then leaned more into the angular side compared to the smoother side, so I figured it would not be a bad idea to make the assets and test it out at the same time. These original assets were done with a parallelogram for cohesion with the rest of the game at that planned state. When the art direction and change to the main menu was done, Brentt and I would do voice chats to discuss the look of the current UI and how to transfer over its prototype logic into it. For this, we found out that the current function being used for the ability cooldown didn't actually give the correct values on the timing, informing us that it was something that need to be modified. The change over to having the Health switched over to being represented by heart assets instead of via text did result in having to rewrite the logic behind the Health indicator, but since it was now similar to the logic behind the Stocks indicator, it could be combined into both and also reduce the amount of signals, since a stock change always happened at the same time as a health change.
	* We also had to change the stocks, as in the prototype it made clear sense to us, but would not be for someone going in blind. We considered having the character icon serve as stock images, similar to Super Smash Bros. but that relied on familiarity with the franchise, and we wanted to have the character icon show up on the Battle UI bigger to the side, and didn't want to have the so much character icons close together. So we settled with cards, which functionally had the same purpose as the prototype but we felt as if there is no universal symbol for stocks, and could as least claim the cards could serve as a pun for "card stock". This is seen in the [Final UI](https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/brenttBattleUiFinal.png).
* Assistance: None

### Claim 3 Interaction Loops, Mastery
- Evidence: [Main_Menu_Manager.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/main_menu_manager.gd),[Menu_Base.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/menu_base.gd)
- Contribution: Extended the Control class to create a Menu class, with the intent of easily handling a change in music along with nodes being toggled visible or invisible, created the original Menu Manager to handle transitioning between menus.
- Explanations and Evaluation:
	- In regards to how the players would navigate through the menu screens, Jimmy and I also spent a fair amount of time brainstorming possible engines behind it. One of our first ideas was to have all the menus initiated in a single tree, with a camera traveling between the menus to serve as an easy way to include some visual interest while transitioning.
	- ![First Menu Iteration Image](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/natMenuNavigation1.jpg)
	- However, this idea did have some draw backs, for one it did require all the menus to be active at once, which wasn't the most efficient. But it also limited how many menus could be traveled to from another menu, with 4 directions to go in, 8 if we wanted to include diagonal directions. This number would then practically have to be decreased by 1 to account for the fact that most menus would have a back button to travel back from the menu they just came from.
	- Jimmy and I then found out the Control Nodes in Godot already handled a lot of UI elements and thought about how to implement those. Namely, how they could toggle things visible and invisible, taking with it the button's ability to be triggered. At first, we considered having menus travel directly between each other, with each menu itself signaling to the other that it would transition over to it, and each menu having to deal with the prospect of toggling themselves on and off. However, that for one felt like it could messy and confusing fast with code if any of us happened to misremember the scheme for how the menus should transition, and also meant we would practically have to write the logic for a single transition twice, which would be even more time consuming in the cases of debugging and having to do simple edits like changing which menu transitioned to which one.
	- So then, taking some inspiration from Nick Mueller's presentation over his team's project Unbleached, I made the [Menu Manager](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/main_menu_manager.gd), which was initially responsible for handling transitions between menus. It was modified later on by Colin to directly start matches, but that was due to a change in architecture that made it so the game node was not initially created when the game was. But regardless, it was designed with the simple task of telling a Menu to go invisible when it was transitioned out of, and visible when it was transitioned to, using signals from the menus. Since there was the idea of each menu or so having it's own soundtrack, the [Menu](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/menu_base.gd) class was created so that toggling it on or off would also be able to switch the music at the same time. This streamlined the process of transitions menus and was used for a majority of its development, before the current iteration of the Main Menu being incompatible with it due to a miscommunication. I did attempt to merge the logic of both menu managers, and thus both menu trees, but was unable to complete it in time.
- Assistance: Took inspiration from Nick Mueller's presentation in class done on November 6th, 2026, in regards to Managers and Controllers, such as his team's CharacterActionManager.

### Claim 4 Engine Usage, Developed
- Evidence: [PlayMenu.tscn](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scenes/play_menu.tscn), [PlayMenu.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/play_menu.gd), [CreditsMenu.tscn](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scenes/credits_menu.tscn), [BattleMenu.tscn](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scenes/battle_menu.tscn), [Character Select Menu.tscn](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scenes/character_select_menu.tscn), [Character Select Menu.gd](https://github.com/ivzz77/b-wav/blob/main/b-wav/core/frontend/scripts/character_select_menu.gd)
- Contributions: Implemented the first implementations of the Play Menu, Credits Menu, Battle HUD, worked on the mockup for a Character Select Menu, and worked on top of Jimmy's Main Menu.
- Explanations and Evaluation:
	- For a majority of my workflow, I used Godot's Control Nodes to mockup, block out, and implement the UI and Menus used throughout the project. While Jimmy and I had originally questioned over how we were supposed to go about implementing UI, such as with assets and each of them having their own position, Jimmy found out and told me about the Control Nodes, along with finding and sharing some videos of how they worked. We believed that they would be very convenient to work with, since they had built in functionality to deal with positioning, signals for when buttons were hovered, pressed, or toggled, and additionally, make sure buttons could not be pressed when they were invisible. This workflow made us both have to use scripts in order to handle these signals, but also use the 2D view much more than we had previously to make sure all the nodes were in the right location. In fact, for the original implementation of the Credits Menu, they only script involved was for the back button, with the moving through the credits handled by the ScrollContainer. And although we did have our concerns over how to add juice to it, we also found out about Godot Themes that would allow us to override their basic appearance without having to do it per individual node. My first attempts to use them can be seen in the Battle Menu and Settings Menu.
- Assistance: Used videos from [Karto](https://www.youtube.com/watch?v=5Hog6a0EYa0), [Lukky](https://www.youtube.com/watch?v=sPfoZy-cW-E), and [KobeDev](https://youtu.be/5ek3e423sHw?) to get familiar with Godot's Control Nodes, which are made to be used for UI.

## Longjie Zhong (kazelink166)
### Main Role (Bullet Pattern/Character Skill designer -- Level and World Designer in bullet game)
* Designed and implemented character skill and bullet patterns based on Elly’s initial concept drafts . Throughout this project, I thoroughly reviewed and finalized the details of each character's abilities, refining and enhancing them to better align with their unique traits(Cro’s wind wall and Suzu’s card throw).

* My code is mostly built on the bullet system and character class framework implemented by Brentt and Elly, using bullet spawner to develop various character basic attacks such as Kat’s cat claw (a sequence of nine fires that accelerate in succession to mimic a cat’s swipe) and Cro’s left/right wing attack(allows the player to control the trajectory of nine projectiles via mouse movement). I also implemented specialized systems for unique character abilities when needed, such as Kat’s "cat’s eye" and laser class, Cro’s wind wall (a bullet-blocking mechanic), and Suzu’s empowered card mechanics. I also need to refactor and adjust my code to accommodate the evolution of the game’s architecture since we transitioned from an initial interval-based system to the current tick-based rollback system. This required shifting bullet generation from equation-based logic to calculations centered on specific angles and positions, while also do some small changes to bullet system and the rollback system as needed.


### Sub-Role (Technical Artist)
* In the trailer, I introduce the core gameplay mechanics and input to our gamer, then alongside a visual spectacle featuring hundreds of bullets filling the screen. My goal is to create a striking contrast between the "easy" tutorial and the bullet hell scene(bullet-filled sequences that follow). After that I showcase the spectacular, unique bullet patterns and special abilities of different characters, while providing a brief glimpse into the flow of combat. I hope this sparks both the players' competitive spirit and their overall interest in the game.

* Our press kit serves primarily to provide a general overview of the game and share our core vision with players. I have included several screenshots that highlight key moments, as well as the beginning and end of the game. Additionally, I have outlined the primary roles and responsibilities within our team.


### Contributions outside of roles
* Adding and Adjust UI signals, link UI across different scenes
* Fix bugs

### Joint contributions
* Implemented CharacterSkillState system within the 2nd-generation rollback system to handle the rollback of special skills.

### Claim 1 [Versioning and Team Development], Developed
* Evidence: [character-skills: merge cro impl](https://github.com/ivzz77/b-wav/commit/f8b0f30bfbaf56770e1a1b45b380cfc577845d69), [presskit initialization](https://github.com/ivzz77/b-wav/commit/04fe9ecded7196078f1048669e3ea5dd5a00cd9e), Merge main into character-skills [1](https://github.com/ivzz77/b-wav/commit/c76db57b61decf5b904fdb1e16b31b1d9152c0c8) [2](https://github.com/ivzz77/b-wav/commit/04fe9ecded7196078f1048669e3ea5dd5a00cd9e)

* Contribution: Created `character-skills` and `presskit` branches on GitHub

* Explanations and Evaluation;
    * I keeping my developing branch synchronized with the progress of our main branch through pull and asynchronous merge operations. I then pushed these to a `merge-test` branch to conduct integration testing, thereby preventing any potential issues from the monolithic codebase from affecting the `main` branch. Additionally, I promptly rolled back versions whenever errors were discovered.
* Assistance; None.

### Claim 2 [System Interrelations], Mastery
* Evidence:
    * [Suzu sheild and blocked beam](https://github.com/ivzz77/b-wav/commit/fd28e1a607e1f75135e85ece202185fd8a279436)
    * kat 2nd [rewrite to extend SimpleAbility](https://github.com/ivzz77/b-wav/commit/287b5201a4ab5d20d3e9894275622d3845f23480)
    * kat 3rd [rewrite to support 2nd-gen rollback system](https://github.com/ivzz77/b-wav/commit/233e4f8aeedc4364fba4ecf917460618cb65e419)
    * Cro [rewrite to support newest rollback system](https://github.com/ivzz77/b-wav/commit/1a44075bb24bbc24f3024c89316cf7196ab3fcb6)
    * [adjust ability to prepare support power level system 1 ](https://github.com/ivzz77/b-wav/commit/c883544ce7afe85a9442ea1893c8c9c0419bbc0b) , [2](https://github.com/ivzz77/b-wav/commit/12a503df15b5f420bbad262a85ac1c8468f828a3)
* Contribution: I have rewritten the character implementation to ensure compatibility with the 2nd and 3rd generation rollback systems, the skill system, and the movement system, while also adjusting the interfaces for the rhythm system.
* Explanation and Evaluation;
    * I have extensively refactored my code to accommodate new and modified systems. For instance, in the case of Kat, I categorized her attacks into "standard" and "special" data types, enabling the rollback system to process them separately. Furthermore, I implemented the interaction logic between Kat’s laser and Suzu’s shield within the character skill system. When the laser strikes Suzu’s shield, it identifies the point on the shield closest to the laser’s path, calculates the intersection with the shield’s rectangular boundary, and instructs the rendering system to truncate the laser at that point—thereby facilitating a dynamic interaction between the laser and shield systems. Suzu's skill cooldown calculations have also been rewritten to match the new cooldown UI.
* Assistance; none.

### Claim 3 [Evaluation and Iteration], Developed
* Evidence: [kat laser fade out after hitting](https://github.com/ivzz77/b-wav/commit/013d74e8a4d445a92a6da22017dcd036b4fadf98)
* Contribution: Force the laser to terminate upon hitting its target, reducing the frustration players feel when struck by the laser multiple times in succession.
* Explanation and Evaluation; In the initial design, the lasers were limited only by duration. This meant that after hitting a player, a laser could continue to persist, effectively restricting the player’s movement area for an extended period at no cost to the opponent. I felt this was unfair to a player who had already lost a life. In my view, once a player is hit, the match should essentially undergo a "soft reset," returning both players to a fair states to resume the fight. Consequently, I decided that lasers should disappear upon hitting a player, thereby reducing player frustration.

* Assistance; None.





### Claim 4 [Debugging and Testing], Developed
* Evidence: [bug fix](https://github.com/ivzz77/b-wav/commit/9984c8a78c91015a8f5bb9535d68befb63070032)
* Contribution: Fixed issues with the Godot editor displaying incorrectly and displaying blurry graph.
* During development we discovered the game would not enter full-screen mode properly in the Godot Embedded Editor, but when we exported to the web version it ran normally(switch between full-screen and windowed modes). After investigating, I found that the Godot Embedded Editor does not behave exactly the same way as a standard window. Any attempt to call functions of the `DisplayServer` class in the unsupported Godot Embedded Editor which will cause it fail. Our current solution is to specifically check whether the game is running in the Godot Embedded Editor; if so, we force the resolution to remain unchanged. This allows us to resume using the Godot Embedded Editor to debug the game. Additionally, one of our teammates find that the game’s visuals became unusually blurry after a merge. After performing a binary search through the commit history, we discovered that hiDPI had been disabled in one of the commits and have identified the actual cause of issue.

* Assistance; None.



---


## Elly (ivzz77)

### main role: game logic
all the systems of the game that make it function as a playable thing; in practice, this amounted to the base architecture of the entity, rendering, physics, & input processing system which then got rewritten by nerb(Brentt) in the 3rd rewrite



### contributions outside of roles
ultimately, i ended up doing a lot of project management (elaboration to follow)


### joint contributions
a lot a lot of discussions with other members about how certain systems should be, what approaches we should use to do things, etc. \

for example, discussing the note playback ui system (which is not implemented yet 🥀) with Jimby and Nathalia, designing the character kits which were implemented by kazelink, etc.\

the core game system was heavily discussed with Brentt. we talked about various ideas for representing bullets, motion, etc & whether they were feasible, flexible enough for our purposes, workable in conjunction with networking, etc. \
the base abstract interface of the game system was designed by Colin, and i reworked it to better suit our actual needs.



### claim 1: the base architecture
this one encompasses quite a lot. the vast majority of the work i did exists on on the [`merge-test`](https://github.com/ivzz77/b-wav/tree/merge-test) branch, which held the 2nd iteration of our game system before it was rewritten by Brentt. all the following explanations will be referring to things in here.
this branch was kind of messy, but i kept people's work in their own directories from their own branches at that point. \
my work encompasses:
everything in
`character/`\
`core/` except for `core/backend,components,shaders,tests,utility` (those were merged in from Brentt's 3rd rewrite)\
`input/`\
`lib/`\
`render/`\
and some stuff in `main` scene & script


#### engine usage - MASTERED
the common theme of the work i did is "workarounds to the godot engine". \
godot ships with a scene and node system, which they kind of package all their out of the box functionality into. however, that does not suit our purposes. 

\
the game runs on a fixed 100 ticks/second, with `physics_jiggle_fix=0.0`, to hopefully sync game state with the music as much as possible.

the physics engine is integer based and does not use any `deltatime` (we are NOT using godot's default 2D engine), because apparently according to Brentt, different machines can have different results on float operations. since we want a networked pvp game, we absolutely do not want desyncs. Thus, position, velocity, duration, ratios, etc, are all integers. 

for this, i've also defined a few helper data types `intdir` & `intprop` for integer representations of direction & proportion.

\
then, there's the rendering. godot usually provides convenient rendering with their `canvasItem` types (extended by things like `node2D`, `sprite2D`, etc). however, that is quite wasteful when you need to draw potentially thousands of sprites. each node incurs a processing cost even if they don't do anything.

thus, i used a hybrid rendering approach. \
for things which do not need to be dynamically created, and for which a fixed number exist (character sprites), i create `sprite2D`s and add them to the scenetree. \
for dynamically drawn sprites (bullets), i use instanced rendering with godot's `multimesh2D`, pulling data from a `bulletPool`.\
    i say this but i didn't actually fully finish implementing the `multimesh2D` rendering before it got rewritten(3rd rewrite)... the new implementation by Brentt also uses `multimesh2D`, but isn't fully pooled (though that didn't really impact performance)\
* used https://www.youtube.com/watch?v=DwMoEdAhtYQ as reference for how to use multimesh

\
the game logic system (which was later merged with physics into just one `World` class) has some helper classes defined to translate inputs(`InputLayer`) to some method of controlling characters(`CharacterController`). it abstracts away these things to make use of godot's quite good `InputMap` system while not having to hardcode these things directly in the game logic script itself.\
    these were rewritten(3rd rewrite) & returned to being hardcoded again... i was in the process of rewriting that but didn't finish it

\
another series of annoying problem with using godot involve the loading of resources/values. \
godot doesn't have true singletons, so i made an autoloaded `singletons.gd` script to initialize and assign to `static var`s (godot also doesn't have true `const` initializers)\
furthermore, in an attempt to use godot's `@export` system to set exact(magic) values for various things, i wound up needing to make use of `packedScene` loading.\
    it was convenient being able to package all the relevant resources and values associated with a character (like bullet sprites & their offsets) into 1 scene, but the way it actually had to be implemented was somewhat convoluted and not obvious at all.


\
with all said, i've made use of godot's strengths as much as was convenient to me, and made my own thing whenever i needed. such is what masterful use of a game engine should be, i think.



### design patterns - MASTERED
mentioned earlier but, using singleton `PhysicsEngine`, `GameLogic`, `CommunicationsLayer`... because we really only need one. \
i organized things so that the unique singleton `CommunicationsLayer` gets the name `C` for easy access of global state. every other such singleton can access its contents. for these purposes we really don't need to pile on abstractions and adhere to object orientedness... as much as we were pushing around the idea of interchangeable physics or game logics, we really did not need to think that far ahead to simply get something *functional*.
* as much as colin meant for people to completely independently work on each individual component, i reject that kind of thinking; the main important interface to get right is that of the networking, but otherwise, it's far more convenient and *sensible* to have shared global state between such components, considering that a `PhysicsEngine` is nothing without a `CommunicationsLayer` (which i've treated as a "game world") in which `Entitiy`s exist. artificially introducing separations and requiring using signals to communicate between local components only makes things harder to reason about.


\
speaking of abstraction, i did add abstraction where necessary. game logic controlling a `Character` entity is a `CharacterController`, which can be `PlayerController` or some (unimplemented) CPU controller. the inputs fed to a `PlayerController` comes from a specific `InputLayer` which binds specific named `InputEvents` (such as player 1 events) from godot to one unified input format for the game logic to use.


\
i also made a `BulletTextureRegistry` for use with the renderer. the renderer needs to know which sprite to draw(+relevant metadata too). the alternative would have been hardcoded checking logic in the renderer and stored an enum in the `Bullet` entity class (something similar to what Brentt did in the 1st iteration of the game, & then later kind of reintroduced in 3rd iteration), or otherwise to pass references to specific `BulletTexture` objects. in that case, there would still ideally need to be some place holding all the `BulletTextures`

with the `BulletTextureRegistry`, i associate each texture with an integer (index into the list), and the specific integer doesn't really matter. every new texture added is assigned a new int. in each character scene, (found in `character/` dir), i initialize pseudo`const`s by pulling from the registry. doing it this way, character scenes can be added without worry, in any order. the renderer would then simply use the integer texture field of a bullet entity to get the `BulletTexture` from the `BulletTextureRegistry`.

this ultimately results in something like an `enum`, but much better (godot doesn't even really have global enums)



### debugging & testing - DEVELOPED
in making the core architecture, i didn't exactly make unit tests or anything. to fix bugs, i just ran the game to see if anything crashed or didn't behave as expected (a game is easy to judge by eye). a few well placed print statements helped identify the issue (especially with the problem of `@export` values).

nevertheless, i think this constitutes significant debugging work. after all, when what i need is a complete system that works together, there are problems that unit tests can't cover.



### game systems - DEVELOPED
in the end, i didn't manage to make actual gameplay (only managed to implement basic player character movement). however, i'd built up enough of a foundation that it was clear what needed to be implemented, and it was separated enough that people could more or less independently work on different parts. part of this is gradually building up the understanding of what kinds of data the underlying `Entity` (sub)types would need, eventually settling on a fixed ish format.





### claim 2: project management

#### versioning and team development - MASTERED
despite not exactly outwardly claiming to be a project manager or leader or whatever, i was always doing such in the absence of anyone else's leadership. i guess that's kind of how it is. from thinking up the idea to recruiting members, and then communicating my game idea, discussing systems with people, clarifying ideas about how some things should be,...  i would say what i've done is practical, and to great effect. i wouldn't say i've *personally* been responsible in doing tangible work to my standards, but as far as teamwork goes, i would say i've done my best.

i'd proactively created a discord server for communication, created new channels whenever another topic became relevant, & actively participated in each of them to help people with problems, make design decisions, etc. i also created a separate design document very early on to put ideas/decisions down concretely for people to read. in the early weeks, i'd stay after class to discuss inspirations for the visual design of the game with ui team & Brentt(also the vfx guy), showcase gameplay of maiden & spell & explain how our game will be similar/different, ask if people have any questions about my ideas/need anything from me, & answer questions, etc. i continued to do this on discord as needed.
* (i could send a discord invite link if you need)

near 3 weeks in, we kind of didn't really have anything playable. Brentt had his 1st iteration in the (now deleted) `vfx` branch, which was a prototype & not very extensible (1st iteration). Colin made his interfaces, and with still vague ideas of whose responsibility it is to make each individual part, i took it upon myself to actually implement the interfaces & build the groundwork for all 3 parts of physics, game logic, and rendering (the 2nd iteration). when i had settled on something functional & more or less fixed, i walked the ui team through the code & explained exactly how to grab the data they need, how the execution flow goes, etc.\
i frequently took opportunities to discuss with and explain to Brentt (who also ended up doing architecture work), and notified Colin when i needed more from the interfaces, & then made those changes myself.

i was the one to merge the implementation based off of Colin's interface branch (which moved folders around & diverged from `main`)
* see [`66d9c5f`](https://github.com/ivzz77/b-wav/commit/66d9c5fc324db89118ea123c4f6b27824fd27167), 
and then merged that with `rollback` branch (in which Brentt nuked everything & then rewrote from scratch causing lots of merge conflicts)
* see [`7b9ef61`](https://github.com/ivzz77/b-wav/commit/7b9ef611b369abaf4dbb5c3e80d79ebda5451060)
all into `merge-test` to. yknow. merge things. to sort out redundant & outdated code, & finally make a unified architecture for the game containing all of the others' work.

i actively asked questions about how others implemented their things to better understand & merge them, and actively communicated how i implemented mine & how to work around my code.\
well... idk what else to say


i guess also on the subject of git, i'd become somewhat proficient at git-fu.... merging, stashing, picking changes from past commits, fixing/reverting, etc... 
enough to help out other team members with some of their problems too...\
i didn't rebase until near the very end because the sporadic way our members worked & diverged from one unified organization meant that doing so and losing the merge information was kind of scary...\
    i did do so near the end, after `merge-test` got more or less abandoned by the others so i could work uninhibited by my own hand then
* see [`47c76cb`](https://github.com/ivzz77/b-wav/commit/47c76cbb8cfc554268f2b71b13973d49aeb98318) (accidental commit to `main` -> revert [`129f182`](https://github.com/ivzz77/b-wav/commit/129f182dd6b4adeb8189f71ed9ef3b46d6349fc0) & rebase on `music-system`)
* see [`b522e99`](https://github.com/ivzz77/b-wav/commit/b522e9969d2f77fffc9a7e0f774d958add25310d) (cherry pick from old version of `music-system` based off of `merge-test` to new renamed `music-system` based off of `main`)



#### code standards and review - DEVELOPED
i believe the best standards are those that are followed. with that said, maybe i'm being hypocritical... i used Colin's interfaces as a guide, but didn't completely interface or use them (transmitting information between components was never really made clear to me, so i just used my own `Entity` data type). However, knowing this statement, i did what i could to explain to others exactly what *i* had done, and how it differed from the expected interface. In practice, i think it was a lot more effective than simply looking at the interface's comments.

Other than that, i'd made my own organization standard for utility type things and tried to get people to adopt it. `lib/` was to be a sort of `include` directory for static functions, values, etc. within is `lib/singletons.gd` and `lib/consts.gd`, which i'd meant to be the only 2 scripts to be autoloaded so that people would not need to modify the `project.godot` file to add more./
in practice, that didn't really happen...



### claim 3: game design
relevant evidence in [initial plan doc](https://docs.google.com/document/d/1QlwWF9vEB5iqUAO7bLyL4LsDn5sUs6P6E8zsMSWogK8/edit?usp=sharing)

#### system interrelations - DEVELOPED
#### game design reasoning - DEVELOPED
#### design context - MASTERED
#### evaluation & iteration - DEVELOPED
#### interaction design - DEVELOPED
#### interaction loops - DEVELOPED
all of these competencies to be explained by the following text....

knowing the genre of the game, a music based pvp danmaku game...\
that was the idea, and i'd given it much thought.

being a pvp game, the gameplay would naturally be chaotic, and players would be demonstrating the utmost of their skills. being a symmetric clash of equally powerful abilities. this was tried and tested by Maiden & Spell(m&s), our biggest inspiration. Our forbears demonstrate that such a pvp game cannot be at the scale of traditional bullet hells (in terms of attack patterns & dodging). m&s having **well defined** and **constrained** character kits reduces the variability of such gameplay, going from the conventional "try to survive" gameplay of bullet hells to "corner your opponent", more applicable for a fighting game.

* as an aside, there are other kinds of pvp bullet hells such as touhou Project's Phantasmagoria of Dim. Dream (or the game it was inspired from) featuring a split screen and more or less random waves of bullets that get progressively more intense (a "survive longer" kind of gameplay), or Senko no Ronde/Genso Rondo Bullet Ballet as a more traditional fighting game with healthbars & chip damage. m&s is quite different from these, and is one that i'm more fond of.

/
our game is heavily based on m&s, but differs in having the rhythm system (or,..... it does in our plans and it would if i actually managed to finish it). simply, attack in time with the music to make them stronger. however, this kind of mechanic also has a history, one which i intend(ed) to break away from./
games like [NOISZ](https://store.steampowered.com/app/681530/NOISZ/), [super ledgehop: double laser](https://store.steampowered.com/app/787070/Super_Ledgehop_Double_Laser/), [BPM: bullets per minute](https://store.steampowered.com/app/1286350/BPM_BULLETS_PER_MINUTE/), etc, all have a music system in the form of "click accurate to a metronome to boost your attack", with some nuance involving combo & other kinds of actions. This has been done enough; i would instead design the gameplay around matching the rhythm of a music (much like an actual rhythm game). After all, fighting games being a dynamic, chaotic expression of skill, clicking every `x` miliseconds doesn't really feel right.

in this way, players can respect an individual chart of a song of a rhythm game simultaneously as a unique battlefield in a fighting game. the swelling and swaying of the music itself as evolving battlefield conditions (like [weather](https://en.touhouwiki.net/wiki/Scarlet_Weather_Rhapsody/Gameplay/Weather) in [Scarlet Weather Rhapsody](https://en.touhouwiki.net/wiki/Scarlet_Weather_Rhapsody#Gameplay)), with the element of sightreading and memorization of rhythm games.
* to this end, i'd made a chart of one song we'd planned to use, see [`5f49832`](https://github.com/ivzz77/b-wav/commit/5f498324980f5ca19a56a11af3a8b3bc8c02694c)


the whole "boosted attacks" thing needs balancing, however. In m&s, attacks are all the same in that they kill you instantly if you touch them (lose 1 life). To make an attack stronger is not so straightforward in this 0/1 system... the most direct is to make an attack more dense. This adds more bullets on screen for the opponent to potentially die on. Making bullets larger similarly adds more area of death. Making bullets faster is double edged in that the bullets will be more difficult to react to, but will leave the screen (& thus stop becoming a hazard) faster. Instead, i created a "bullet power system", where bullets will vary in size & speed (& visuals) depending on their "power", but more importantly, "health" will be slightly more nuanced. I still wanted the crisp feeling of a 1 hit kill, but now it can only happen if the bullet has sufficient "power". If not, a bullet will build up to/cause a stun, which allows for further opportunity to capitalize. This keeps the bullets feeling quantized and easy to comprehend, while allowing for different *feelings* of strength.
* see [`power_bullet_type.gd`](https://github.com/ivzz77/b-wav/blob/merge-test/b-wav/backend/power_bullet_type.gd), [`kat_logic.gd`](https://github.com/ivzz77/b-wav/blob/merge-test/b-wav/character/kat/kat_logic.gd), and the claw sprites in `assets/` for places where i've implemented this system/philosophy
* the sprites progressively get more saturated in color & larger in flare(my term for the visual area around the actual hitbox where it's actually safe); associating bullet power with color is good for *readability* i think. readability is a big part of shmup design, and it very applicable here.


A strong beat in the music will power up your bullets more, and said bullet will cause a more devastating effect, but getting hit by a weaker bullet is still bad (but a less decisive loss).
* this reflects situations i've seen when playing Maiden & Spell for inspiration where Frost will dive in to stun her opponent for a "guaranteed" hit, but instead the opponent has already set up a bullet to hit her during her vulnerable immobile recovery time. Getting hit by a weaker bullet still leaves room for retaliation.

speaking of Maiden & Spell, i'd played it as a valuable source of knowledge on what works for this kind of game. a very key feature from it was the movement speed debuff when attacking; one must weigh offense and defense when choosing to attack, because attacking at the wrong time can mean not having enough speed to dodge. \
I'd meant for hitting on beat to further reward you with a weaker debuff (& shorter attack cooldown), as a separate way of making a player *feel* more locked in when hitting notes accurately.

\
All of this is making hitting on beat feel pretty strong (game balance wise as opposed to *somatically* powerful), which raises the question of whether this is much different from the metronome styled games after all (where the best course of action is generally to continue tapping the same beat). \
there's room to fiddle with the parameters, but knowing these are options at all is surely a good start. One should consider the "chart" of the music a player needs to hit in order to fully take advantage. since it's much more complex than just making a consistent pulse like a heartbeat, it costs significantly more *attention*.

thus, we get to the important topic of *attention*. Jimby raised concerns early on about how Maiden & Spell was already quite fast paced & chaotic, and that adding the "necessity" to hit the notes of a rhythm game as well is too much. We went back and forth a lot on deciding which way to visually display the notes of the chart is best.
* ultimately, i reckoned having a fixed bar of notes with a moving playhead (much like sheet music) in conjunction with a shrinking/expanding circle (like osu!) around the player is ideal.
However, *attention* is actually a very important, near *game mechanic* of bullet hells (in my insightful opinion 💡).\
Bullet patterns are more or less dodgeable not just because of the smaller gaps between bullets, but because of how much *attention* they demand from you; how accurately you can predict your own position and that of the bullets. Bullets with curved paths, acceleration, strange hitboxes/sprites, unpredictible startups, etc all cost attention, and that makes such bullets harder to dodge. Yet, they are also something that can be dealt with; a player grows in skill and becomes better at dodging these and others. One could say a better player is one with more *attention*, and a more *efficient use of attention* (along with better mechanical skill). \
Having said this, this is actually especially important for such a game as ours. When the rhythm system is so powerful, and yet expensive in attention, between two equally capable *characters*, the more skillful player would more likely overcome the other through paying respect to the rhythm better. Such gameplay which pushes players to the limits of their *attention* capacity... which also feature swings in the flow of gameplay through swings in *attention*, when e.g. one person focused on dodging cannot focus on reading rhythm, but might use a mobility move off cooldown to buy more time for themself to turn things around.
* hypothetically, i guess. such to justify the design decisions i've put down


And then, speaking of attention, we don't simply want to make things cost more attention than they need to. Things like ui elements, background, etc, i've had some influence on the people in charge of those, to make those less distracting.

\
Then, to go a little more in detail about my decision on the kits of characters; we limit them to 4ish abilities: 1st attack, 2nd, mobility, kinetic. Mobility would provide quite generous amounts of invincibility frames; this is probably needed because our game compared to m&s has more bullet density (even if they are less "powerful"). The kinetic attack is my idea of an attack that really makes you feel the music (i had it bound to movement of the mouse originally; in this way you are physically moving a lot more than you would a key press; i think it would be quite satisfying to do this in sync with the music). then, the other 2 attacks, vaguely corresponding to tap notes & hold notes in rhythm games, and aimed/wide attacks in Maiden & Spell.
* i was quite fond of the simplicity of the character kits in m&s which still combine for a lot of complexity. 4 abilities is just the right amount, i feel.
* it's a shame that i didn't get around to putting my hand in balancing the character kit in the final version according to my experience with m&s.


anyway, yeah....\
a lot of history and reasoning behind decisions around game feel, visual communication, player understanding, etc.


ultimately, i did not put in enough work to realize these designs and iterate upon them to see how well they really work. however, let it be known that at least thought and architectural work went into this....!!......








---


## Colin Rodriguez (L1ghtBeam)
### Main Role: Technical Producer

As the technical producer, I did two main tasks with this project:
- Conducted research on how to make this game online-multiplayer, deciding on core
technologies like WebRTC, and the GGPO-style rollback netcode.
- I created the inital back-end design document to coordinate group action (link
below in my competency claim which mentions it). My design document was designed
to be compatable with my research, and make it as easy as possible for all team
members to write code for this game without knowledge of all the intricacies of
networking.
- I hosted the game project on a domain that I own https://bwav.lightbeam.fun
(might not be there forever, but was there during project showcase).

For the hosting of the game during the showcase, I used a server that I built
some time ago and hosted the game on there. The server is set up with a wired
connection in my home, and runs an nginx reverse proxy to allow access to
multiple websites I have running off of it. I cloned the repository to it and
make a basic script which would check for changes in the main branch and
automatically push those to the server, so the website always stays up to date.

Unfortunately, the hosting of the website itself is not specified in this repository.
I only learned about Docker and continuous integration and deployment pipelines
at the end of a class I'm taking concurrently with this one (Software
Engineering), so I did not know how to write it with best practices beforehand.
If I were to do it again, I'd package the game website in a docker container
with the lobby service. On it's own, the lobby service should be easy to run, it
uses all of Go's conventions for writing a module and a command line
program, so anyone with an up-to-date Go installation should be able to easily
run it with all dependencies.

### Sub-Role: Analytics and Instrumentation

My subrole was analyitics and instrumentation. Initially I had larger plans
for this role. If we were to get online working sooner, I would have built a
service for collection telemetry. However, we were so close to the deadline
that we didn't end up with this soluation.

Instead, we observed players during the game showcase, and conducted some
individual playtests to gather some data. One case in which things changed was
on the local bot opponent which you can fight. During the showcase, we had only
the initial version of this opponent, which was way too hard for anyone to ever
be able to beat. That version of it got nerfed, but it's still very challenging.

For other analytics, the lobby service has logging built in, at different
levels. With logging at the INFO level, you can see lobby get created and
joined, users join quick play, and the reason for lobby's getting destroyed
(either the game starting normally, a player leaving, or some error).
We didn't have enough players to make collecting this data worth it
(the playtests and the showcase is the only time it's really being played, which
be observe manually), but if you wished, you can
easily pipe the logging output and collect data about how many matches are being
played online, and how many times match formation is successful.

### Claim 1: Debugging and Testing, Mastery
#### Evidence
- [`19d3a5a`](https://github.com/ivzz77/b-wav/commit/19d3a5a4b77e4c151952e1779b521e1ee010bc95) protocol subpackage
- [`ac75dfc`](https://github.com/ivzz77/b-wav/commit/ac75dfc361aaab0b39f9a91623d4d6d54259250f) lobby tests
- [`45a10e8`](https://github.com/ivzz77/b-wav/commit/45a10e89bbd672b36a823dd4849be98c34fae58e) quick play with tests
- [`7756f99`](https://github.com/ivzz77/b-wav/commit/7756f999945820e6eeabd244f99bed9bcd374eb4) debug logging


#### Explanation

Being an online networked game, a lot more can (and did) go wrong.
I created the entire [lobby service](https://github.com/ivzz77/b-wav/blob/main/lobby-service/README.md), which matches players
together online (which I will continue to talk about later).
Since this has a lot of inherent complexity, beyond a regular
game project, writing an extensive set of tests was required.

There are two forms of tests which identify possible issues
in the lobby service at two critical points which errors could
occur. The first is through the protocol and communication with
the client. I did not want malformed messages to crash the lobby
service or cause some undefined behavior which would be hard to
catch. Thus, that justified creating a large amount of tests
and error checking to catch those early. The `protocol`
subpackage of the lobby service deals with all encoding and
decoding of json messages, using golang's `json.Marshal` and
`Unmarshal`, but adding a lot more verification to ensure fields
were all as expected (the lobby service is written in go/golang).

The second tests were end-to-end tests. I created a simulated client
inside of Go's tests, which would send all the messages a real
client would, from beginning to end. This covers the entire flow
to ensure that players would always be able to get into matches,
since if there was an error anywhere, the entire network of the
game would fail to work. It tests many more edge-cases too, such
as lobby's being full, hosts leaving for some reason before the
game could start, quick-play lobby handling, lobby cleanup,
and authentication checks. Finding these issues early helped us
to not have to deal with them later.

Additionally, I added logging to almost every step inside the
lobby service. Although tests are great, it doesn't prevent
every issue, including some of the ones we actually had. On the
day of the game showcase, we were having issues with our game not
connection over school wifi. Logging helped identify the source of
the issue, and we fixed it by switching the laptop over to a
phone hotspot. Apparently, the issue was the school's wifi blocking
some of the network steps in WebRTC, which is what our game uses.
With this debugging, we were able to successfully show our game at
the showcase with its multiplayer functionality.

#### Assistance

Some testing code used AI assistance to help write them. The files
`helpers_test.go` and `protocol/messages_test.go` use some AI
generation with guidance, since I was not an expert on Go's
testing framework (I had used Go in a previous class, but we were
not expected to create tests ourselves). The main tester
`server_test.go` is my design. I wanted top level tests to
show every step of the connection process, and also show
what message responses they expected at every step. Thus, the
tests are designed the way that they are to accomplish this, and you
can easily follow an entire test just by reading the top-level
test in `server_test.go`

### Claim 2: System Interrelations, Mastery
#### Evidence
- [docs/Back‐end-Structural-Overview.md](https://github.com/ivzz77/b-wav/wiki/Back%E2%80%90end-Structural-Overview) Back-end Structural Overview Document
- [`270557d`](https://github.com/ivzz77/b-wav/commit/270557d28b5897efed737c606bfe85316e337631) CommunicationLayer ABC
- [`dd0beb0`](https://github.com/ivzz77/b-wav/commit/dd0beb06d076b589ab15b29b9e7e1f4bb2dbf8b8) GameLogic ABC
- [`81f8905`](https://github.com/ivzz77/b-wav/commit/81f890586e94714c70f88f12d3eaf2698f3cb3f2) PhysicsEngine ABC
- [`053b462`](https://github.com/ivzz77/b-wav/commit/053b4627758976a5e4043503ce94bfd28e7fd1e6) Interpolator ABC
- [`b329a69`](https://github.com/ivzz77/b-wav/commit/b329a69da4ba3e387553822e3d8a98ab973c3b4e) backend refactor

Some of this evidence is reused for multiple claims, focus on the
document itself for this claim, as it discusses the specifics
with component interrelations.

#### Explanation
This project was relatively ambitions given that it was to be an
online-multiplayer focused game. Online multiplayer games come with
many challenges. There were several concerns, such as:
- many teammates didn't have experience working with online
multiplayer games
- we wanted the ability to fall back to a local-multiplayer only
game if time was too limiting
- since this is essentially a fighting game, we wanted a responsive
rollback style netcode, and rollback netcodes are notoriously hard
to get right

To create a solution to address these problems, I wrote the [backend
structural overview](https://github.com/ivzz77/b-wav/wiki/Back%E2%80%90end-Structural-Overview) as a proposal to all the solutions above. This architecture solves all of our issues above:
- enforces a separation of concerns, components did not have to
know about the entire state of the system
- all components (except few specialized ones) are written independent of if they are being used over a network or not. If we had to switch to a non-networked version of the game, all the components already made would still work, without change.
- components are decoupled from a specific network implementation,
meaning incorporating rollback netcode wouldn't have to rewrite
entire systems. Only the component responsible for implemented
rollback needs to deal with the problems that comes from
implementing it.


I then wrote the interface contracts between physics engine, game
logic, interpolator, and communication layer. More details on this
will be in a following competency claim. Components have a focus
on using Godot's signals, which use the observer design pattern.
Components don't care what other components are listening to the
events they give out, implementing the decoupling that I talked
about earlier.

### Claim 3: Versioning and Team Development, Mastered

#### Evidence
- [docs/Back‐end-Structural-Overview.md](https://github.com/ivzz77/b-wav/wiki/Back%E2%80%90end-Structural-Overview) Back-end Structural Overview Document
- Teammate code initially built from interfaces (in evidence of the above claim):
    - [PhysicsIMPL](https://github.com/ivzz77/b-wav/blob/47b74e50cbbaa3c4d5b4e91e9a141e0deb63f4e1/b-wav/core/physics_IMPL.gd#L1-L2)
    - [LocalPVPLogic](https://github.com/ivzz77/b-wav/blob/47b74e50cbbaa3c4d5b4e91e9a141e0deb63f4e1/b-wav/core/local_pvp_logic_IMPL.gd#L1-L2)
    - [interpolator_IMPL](https://github.com/ivzz77/b-wav/blob/47b74e50cbbaa3c4d5b4e91e9a141e0deb63f4e1/b-wav/render/interpolator_IMPL.gd#L1)
- Branches used in the project ([current branches](https://github.com/ivzz77/b-wav/branches) here, more used during development).

The back-end design document, discussed above, was our main source of planning
during the beginning stages. I made the plan early and brought it up in one
of our several team meetings after class, in which everyone approved it. The
back-end design document guided everyone in how their code would be integrated
into the final project, making team development more smooth with some clear
goals.

To work off each others code, we made use of many branches to build
different features concurrently. Our plan initially was to not to push to main
right away unless a feature was considered done.

Additionally, branches would branch off from other branches to extend the
design and work together before a feature was done. Of the interfaces I
designed, teammates pulled those in and implemented them, guiding their
design.

We did have some bumps along the way. We were a little to hesitant to
merge commits into main, meaning we accumulated a messy commit graph
which had to be "untangled" to merge back into main. Additionally, near the
end as we got more time pressured, more and more commits went straight into
main, since we were a lot quicker to accept changes.

### Claim 4 Design Context, Mastered
#### Evidence
- [`1e48593`](https://github.com/ivzz77/b-wav/commit/1e4859345bba9d7537c77a0248904c35241661b1) lobby connection flow and protocol
- [`61124bd`](https://github.com/ivzz77/b-wav/commit/61124bd57da88b1331a956355f0a788c6802b5aa) main menu connections to online
- [`3d4904b`](https://github.com/ivzz77/b-wav/commit/3d4904b22c7775a950db3b4e6d96ba387385d693) hosted lobby server

This project required a lot of planning to reach the goals that we had.
We wanted a multiplayer game with low latency and responsive controls.
However, since the game had to be built for web, that placed some strong
constraints on us. Web builds do not have support for usual UDP connections,
which is what pretty much all games run on. Thus, we had to do research on
our options.

After a lot of research, I planned the network architecture for our group.
The game would use WebRTC protocol, which is a newer protocol designed by
Google for use in web browsers. The only other alternative was WebSocket
(which is somewhat used as described later), which is much simpler but
wouldn't be low latency enough for our type of game. Thus, we opted for
WebRTC, using it as intended for P2P connections.

WebRTC is pretty complex. One issue from using it is it required use of a
signaling/matchmaking server to connect the P2P players together. Even though
we weren't using game servers, we needed a server anyway. Instead of using
a library, I decided to custom make a server for our needs. I built the
server using golang, since it was designed for webservers and I learned
it in a recent class I took. The code for it is entirely contained in
the subdirectory [`lobby-service/`](https://github.com/ivzz77/b-wav/tree/main/lobby-service). It follows the conventions for a golang library, so other
games in the future could easily import it as a library in their own code.

Next, I had to design a specification such that the client could talk to the
server and get into the game. The specifications document can be found
[here, in the README.md of `lobby-service/`](https://github.com/ivzz77/b-wav/blob/main/lobby-service/README.md).
It details everything someone would need to know to integrate the lobby
service into their code. The lobby service itself connects to the client
using WebSockets, since it's the best way to relay the WebRTC connection
messages between clients to get them connected.

Finally, I made a small reusable Godot object called `PlatformGate`, which
shows/hides menu controls per platform. Since our WebRTC/WebSocket is only
supposed to be used by the game built for web, this object modified the
menu to show only what worked on the web build.

#### Assistance

The lobby server took a lot of inspiration from
[Godot's WebRTC signaling example project](https://github.com/godotengine/godot-demo-projects/tree/master/networking/webrtc_signaling).
Specifically, the lobby service is like the Node.js server at `server_node/`
in this repository (but written in a different language).

I used some AI assistance in the development of the specification docs.
The flow is entirely written by me, but for some of the routine work in the
protocol section, I had some writing help to match the json format to the
flow specifications.

Additionally, when writing the lobby service, I had AI review my code to
look for bugs, which it would find quite a lot of. Writing a web server with
concurrent users, locks, and race-conditions is very hard, even with the
experience I got from my Programming Languages class, where I learned how
to write concurrent Go programs.

### Claim 5: Interaction Design, Developed
#### Evidence
[`61124bd`](https://github.com/ivzz77/b-wav/commit/61124bd57da88b1331a956355f0a788c6802b5aa) main menu lobby connections

#### Reasoning

To get our game working for showcase day, I had to integrate the connections
into the main menu. Before this, the main menu only had mock menus for
connecting to the server.

I replaced the existing mock menus with real methods to connect to the
lobby server, integrating with already existing code to connect over WebRTC.
I made sure that searching was clear, so players weren't in the dark about
what was going on. Failure results in the user being notified, instead of
just sitting on the waiting lobby forever.

### Claim 6: Code Standards and Review, Mastery
#### Evidence
- [docs/Back‐end-Structural-Overview.md](https://github.com/ivzz77/b-wav/wiki/Back%E2%80%90end-Structural-Overview) Back-end Structural Overview Document
- [`270557d`](https://github.com/ivzz77/b-wav/commit/270557d28b5897efed737c606bfe85316e337631) CommunicationLayer ABC
- [`dd0beb0`](https://github.com/ivzz77/b-wav/commit/dd0beb06d076b589ab15b29b9e7e1f4bb2dbf8b8) GameLogic ABC
- [`81f8905`](https://github.com/ivzz77/b-wav/commit/81f890586e94714c70f88f12d3eaf2698f3cb3f2) PhysicsEngine ABC
- [`053b462`](https://github.com/ivzz77/b-wav/commit/053b4627758976a5e4043503ce94bfd28e7fd1e6) Interpolator ABC
- [`0df5e47`](https://github.com/ivzz77/b-wav/commit/0df5e47c5cd806d5d4c1c235abfcac4148675b72) PhysicsEngine proxy
- [`b329a69`](https://github.com/ivzz77/b-wav/commit/b329a69da4ba3e387553822e3d8a98ab973c3b4e) backend refactor

Same evidence as a prior claim, this one focuses on the ABCs themselves.

#### Explanation
When writing all of my abstract base classes, I included heavy amounts of
documentation. Each abstract class includes official Godot docstrings,
follow best practices of documentation, and refer to other classes in the
Godot object hierarchy. These documentations can be viewed inside Godot
itself alongside all the regular objects which are built-in.

Additionally, signals and properties are very clear on what they do, and
how they should be used. Guarantees are included in the code, so
implementations could rely on specific behaviors. Warnings are included
for calls which may be unsafe.

Private code uses plain `#` to be left out of the documentation. Code uses
a strict form of public/private notation with leading `_`, such that
external code would be less likely to break anything.

Finally, proxy classes are used to help enforce separation of ability. A
class might be passed a proxy object instead of a real object, so code
which is doing something it's not supposed to would be caught early and
easily, with a clear message on what is going wrong. As with the abstract
classes, these classes are clearly documented on what they do, and follow
the same code standards.

## Jimmu Hsu (Jimbyyy)

### Main Role (UI)

**Frontend**: main_menu_mockup.tscn (includes main menu, settings menu(video, sound, and keybinding options)) 
- Added main menu ui skeleton
- Added game settings menu ui skeleton
- Added keybinding menu ui skeleton

**Backend**: settings.gd, rebindable_button.gd, SaveManager.gd, SettingsDataContainer.gd, SettingsSignalBus.gd 
- Added save system for loading data
	- Used for saving settings
	- Used for saving user IDs for multiplayer
- Attempted to add rebind functionality for keys
	- Unfinished: couldn't find a satisfactory way of implementing in time
	- WIP: made use of the save system to load and save custom keybindings
[Link cofeeCrow playlist and godot control nodes here]

**Design**: paintDoodles, collaborative peer design
- Worked with Nathalia to brainstorm UI design for rhythm indicator
    - Went through multiple drafts and discussion considerations
    - Ideas based on player attention pool, rhythm sensibilities, screen noise, and readibility
    - Not enough time to implement since no rhythm system was added to game
    - [ecs179_ui_design_brainstorm_20261108](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ecs179_ui_design_brainstorm_20261108.png)

- Worked with Nathalia to brainstorm UI flow for main menu
    - Most of it was scrapped as we ran out of time
    - [ui_tree_diagram](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ui_tree_diagram.png)
    - [MainMenuJuiceDiagram](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/MainMenuJuiceDiagram.png)

- Helped brainstorm some battle UI design elements such as ability recharging and health representation
    - Initial mockup done by me and Nathalia
    - Implmentation and polish was later done entired by Brentt and Nathalia
    - [ecs179_ui_design_brainstorm_20261108](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ecs179_ui_design_brainstorm_20261108.png)

| Joint UI Design Draft (feat. Nathalia, Jimmy) |
| :------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/jointUiDesignDoc.jpg" alt="ability_ui_v0" width="80%">  |

| Ability Character Select Initial Brainstorm (feat. Nathalia, Jimmy) |
| :------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/natCharacterSelect.png" alt="ability_ui_v0" width="80%">  |

| Ability UI Initial Brainstorm (feat. Nathalia, Jimmy) |
| :------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/natAbilityCooldown.png" alt="ability_ui_v0" width="80%">  |
| Iteration 0 |

| Ability UI Iterations (feat. Nathalia, Jimmy, Brentt)|   |   |
| :------------: |:------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/abilityCooldownDesignPics/natPlaceholderAbilityUi.png" alt="ability_ui_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/abilityCooldownDesignPics/brenttNatAbilityUiSketch.png" alt="ability_ui_v2" width="120%">  | <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/abilityCooldownDesignPics/brenttAbilityUiTest2.png" alt="ability_ui_v3" width="100%"> |
| Iteration 1 | Iteration 2 | Iteration 3 | 

| Battle UI Iterations (feat. Nathalia, Jimmy, Brentt) |   |   |
| :------------: |:------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/BattleMenuStub.png" alt="battle_ui_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natJimbattleMenuMockup.png" alt="battle_ui_v2" width="120%">  | <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/brenttBattleUiFinal.png" alt="battle_ui_v3" width="100%"> |
| Iteration 1 | Iteration 2 | Iteration 3 | 

| Settings Menu Merge Conflicts (feat. Nathalia, Jimmy, Brentt) |   |
| :------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/jimSettingsMenu.png" alt="battle_ui_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natBuggyUiMenuMerge.png" alt="battle_ui_v2" width="120%">  |
| Iteration 1 | Iteration 2 |

| Play Menu Iterations (feat. Nathalia, Jimmy, Brentt) |   |
| :------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natPlayMenuMockup.png" alt="battle_ui_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/brenttFinalPlayMenu.png" alt="battle_ui_v2" width="120%">  |
| Iteration 1 | Iteration 2 |

| Main Menu Iterations (feat. Nathalia, Jimmy, Brentt) |   |
| :------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/jimMainMenuMockup.png" alt="battle_ui_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/brenttFinalMainMenu.png" alt="battle_ui_v2" width="120%">  |
| Iteration 1 | Iteration 2 |


### Subrole (Audio and Accessibility Engineering)

DAW - REAPER:
- Over the course of the project, slowly learned how to use DAW software to arrange music and sound for the game:
	- Progress can be tracked in folder [179 Exports](https://drive.google.com/drive/u/1/folders/1IzlBjFzmG07r2n05N-eDTIl7yfZaNti7)
	- Learned how to chart midi and connect virtual instruments (testMix.mp3, testBass.mp3)
	- Learned how to read midi chart to parse basic rhythmns on the piano roll (sleepy.mp3)
		- Also learned how to manually apply extraneous effects like fadeout and echo
	- Applied lessons learned from sleepy to create ambient, liminal-esq main menu theme featuring some more advanced rhythms and effects (ambi2.mp3)
	- Did some further experiments following lessons learned from ambi2 to apply heavier syncopation into battle music (royalCastanettes.mp3, castaBas.mp3)
		- Learned sample importation, clipping and mixing when trying to experiment with the use realistic drum sample imports from virtualdrumming.com (castaBasD.mp3)
		- Ultimitely song unused due to being too short / not enough time to extend
	- Finally applied previous learned sampling lessons to create and mix punchy hit SFX for game juice (hitSfx2.wav / hit_snd.wav)

Music:
- Arranged main menu music theme
	- Given prompt by team members
	- Added polyrhythmic echo effect
	- Added reverb effects

SFX:
- Mixed the hit sound used in-game
	- Done by combining multiple layers of bass, middle, and treble percussive sounds
	- Also overlayed with further virtual effects like reverb to emphasize hit-sound
- Brainstormed UI juice elements with Brentt and Nathalia for features such as hit sfx, button sfx, and UI animations.

Implementation of music and SFX into game systems was thanks to the work of Brentt and Kazelink

### Contributions outside of roles

- Frequent member of team meetings to provide ideas and suggestions over how things could be implemented for other members and the game loop and for art assets.
- Assemblage of team's assets and presskit into creation of itch.io game page with help from Longjie to get the web export working.

### Joint contributions

- Worked a lot with Nathalia over brainstorming the Battle HUD and how navigating through Menus should work. We especially spent a lot of time thinking of how to handle the rhythm UI, even if the system for it didn't get implemented in time. We also both worked on how to make the Volume Sliders both change the volume but also change specific volume.
- Also spent a decent chunk of time brainstorming with Brentt and Nathalia about how to juice up our barebones menu mockups, most of which involved doodling or proving input on their doodles and creations to iteratively scope in our game's visual identity. Elly had some input on the style of the game logo as well with the wavelet designs.
- I also communicated with Colin over how the menu flow and logic worked to try and coordinate an implementation of lobby connection and a potential server browser withn our existing UI menu frameworks.

### Claim 1: Engine Usage, Developed

- **Relevent commits**:
    - [Commit bff546a: Adding backend functionality to game settings](https://github.com/ivzz77/b-wav/commit/bff546a90e6966bf658c5f3058e3b343ff741d25)
    - [Commit 6905d40: Implementing a save system for configs](https://github.com/ivzz77/b-wav/commit/6905d40252db6188cd310c060ef7562e4e8a952f)
    - [Commit 06af1e2: Key rebinding attempt; does not currently work](https://github.com/ivzz77/b-wav/commit/06af1e2eee8e89918aa91e23acf87f8a404671b6)
    - [Commit 82d30de: Colin's Merge branch of web-menu with main](https://github.com/ivzz77/b-wav/commit/82d30de8880986930bba4618af7283f8cc5897df)
    - [Commit 13605b7 - Nathalia's index fix for volume sliders](https://github.com/ivzz77/b-wav/commit/13605b779e122bb8c4f9ebaad8b9088387723306)

- **Main contributions**: Save system, audiobusses, window, and resolution settings

- The game settings menu mockup and some skeleton functions in the backend were initially created by me using what I learned from tutorials on Godot's control nodes and editing some basic settings involving Godot's `AudioServer` and `DisplayServer` classes, which allowed me to edit separate audio busses and adjust the games resolution and window mode. Nathalia later helped contribute during a peer programming session where we learned how to properly connect functions to signals from our control nodes. We also fixed some bugs regarding converting our volume slider values into dB values for the `set_bus_volume_db()` functions we implemented. Nathalia also later fixed a bug with the indexing on our audio busses.
- Sources:
    - [Godot Control Node (UI) Masterclass](https://www.youtube.com/watch?v=5Hog6a0EYa0) - Used to famliarize the UI team with Godot's various control nodes.
    - [Godot 4 Settings Menu Tutorial](https://www.youtube.com/watch?v=lDMInA-Bb2k) - Used to implement the basic framework for a game settings menu.

- Later on, I also implemented a save system that made use of Godot's `signal`, `FileAcess`, and `JSON` libraries to parse and save user configurations for persistency across sessions. The implemntaion follows closely with [CoffeeCrow's](https://www.youtube.com/playlist?list=PLhBqFleCVBkXQiE8Nm4Co_1iJJ4L7UIzr) tutorial series on YouTube, with some minor adaptations to fit withn our existing systems for our project. The `SettingsSignalBus.gd` proved to be quite useful in this aspect as hooking up our existing systems to make use of the new save system was as simple as connecting up signals and the implementing the local getter and setter functions with our settings dictionary. The main driver for this system was the need for us to save user settings so that configs didn't need to be reset every single time the game was restarted. This was especially important as I wanted to integrate remappable keybinds for accesibility and QoL reasons, which I expanded on below. This system was later expanded upon by Colin (Beam) to include persistent userID and serverURL, and indenity_key information for web / lobby connections between players.
    - Sources:
        - [How To Create An Accessibility Options Menu In Godot!](https://www.youtube.com/watch?v=9H_fN4OxyIE) - Used to create SettingsSignalBus.gd which creates all the signals that different game components can use to access get and set functions.
        - [How To Create Save Data For Settings In Godot 4](https://www.youtube.com/watch?v=pR3LF04Gq6g) - Used to create SettingsDataContainer.gd, SaveManager.gd. Implented many of the data setter functions for the SettingsDataContainer which uses a storage dictionary to load and store data while the game is running.
        - [ How To Load Settings Data In Godot 4 ](https://www.youtube.com/watch?v=ikj71xno2R4) - Implements file loading and parsing withn SaveManager.gd, as well as the relevent signal connections to for other scripts to communitcate with it. Also implements Godot resource files for creating default values on getter functions.

- An attempt was also made by me to integrate a rebindable key system as seen in the commented out code in the `SettingsDataContainer.gd`, but I couldn't get a satisfactory implementation for the actual rebinding logic done in time before the deadline. Most of the tutorials I saw online made use of a combined scenes and hard-coding input varibles for connecting to Godot's input map which I didn't like, and I wanted to take bits and pieces from the tutorials I saw to create my own rebinding system. Ideally though, I was hoping that by enabling user access to Godot's `InputMap` class, we could not only have the ability to customize keyboard controls for any individual's comfort, we could also have controller and mobile support using the InputMap's built-in functionality paired with Elly's work on the `InputLayer.gd` and `CharacterController.gd` abstractions for the `InputMap`. As she put it the `InputLayer` would "bind specific named `InputEvents` (such as player 1 events) from godot to one unified input format for the game logic to use."
    - [How To Create And Rebind Controls In Godot!](https://www.youtube.com/watch?v=vNQBFn0faws)
    - [Easy Input Settings Menu | Let's Godot](https://www.youtube.com/watch?v=ZDPM45cHHlI)

### Claim 2: Debugging and Testing, Developed

- **Relevent commits**:
    - [Commit bff546a: Adding backend functionality to game settings](https://github.com/ivzz77/b-wav/commit/bff546a90e6966bf658c5f3058e3b343ff741d25)
    - [Commit 6905d40: Implementing a save system for configs](https://github.com/ivzz77/b-wav/commit/6905d40252db6188cd310c060ef7562e4e8a952f)

- **Main contributions**: Rudimentary testing via debug print statements at various points of function and signal execution for the save system.

- At various points of development, basic rudimentary testing and debugging was done on the functions of the settings menu via some basic print statements at function calls and exits which verfied that functions were called and fully executed properly, as well as emitting signals properly. Function outputs were also printed out for manual verification for various aspects of the save system such as when saving and loading infomration to and from the settings menu via the `SaveManager` and `SettingsDataContainer`.

A basic example in the `SaveManager`:
```gdscript
func on_settings_save(data: Dictionary) -> void:
    print("Attempting to save settings")
    var save_settings_data_file = FileAccess.open(SETTINGS_SAVE_PATH, FileAccess.WRITE)
    var json_data_string = JSON.stringify(data)
    save_settings_data_file.store_line(json_data_string)
    print("File saved to " + SETTINGS_SAVE_PATH)
```

- The systems built for the settings menu weren't too complicated and features were often able to be visually or auditorilly debugged such as with the volume sliders, or the game window and resolution settings so robust testing suites were not required to be made, as one could simply see if settings were saved and properly loaded in the settings menu or console. We did have a funny bug initally in our volume sliders where the sliders went from +0dB to +100dB which completely blew out any speakers on our devices which was fixed by using Godot's `linear_to_db()` function. If the save system were to be dramatically exapanded upon with many more options and values, then more detailed, automated testing and logging would've been implemented to check function outputs and internal save states on a per component level, such as for keybinds configurations, user game configurations, story save states, networking saved states, and whatever other data gets pushing into the system so that one wouldn't have to read and compared a wall of values.

### Claim 3: Versioning and Team Development, Developed

- **Relevent commits**:
    - [Commit bff546a: Example commit message when peer programming](https://github.com/ivzz77/b-wav/commit/bff546a90e6966bf658c5f3058e3b343ff741d25)
    - [Commit 6905d40: Example commit message for implementing a new feature](https://github.com/ivzz77/b-wav/commit/6905d40252db6188cd310c060ef7562e4e8a952f)
    - [Commit 6e00b6e: Nathalia's lost menu merge](https://github.com/ivzz77/b-wav/commit/6e00b6e121b98adb4a007cd2f4f669d27133419d)

- **Main contributions**: Basic usage of git branches and commit messages to keep changes loosely organized and isolated from rest of team. (Non-existent ui branch and main [commit history](https://github.com/ivzz77/b-wav/commits/main?author=Jimbyyy))

- Pretty earlier on me and Nathalia split off onto our own UI branch in the Github repository to isolate ourselves from the rapid changes from the rest of the team's various feature iterations. To make sure reintegration back into the main codebase was simple, we isolated our working directory into a separate [frontend](https://github.com/ivzz77/b-wav/tree/main/b-wav/core/frontend) directory which made merging our branch back into main relatively simple. 

- For our commit messages, we kept it simple and just labeled what feature was added as well as any additional peer contributors using a `(ft. XXXX)` suffix in our commits for peer review sessions, which was manageable because our iteration / implementation rate was slower than the rest of the team's due to a lot of our work being design and brainstorming, and our scripts were relatively simple compared to say the rollbacking or networking components in our codebase. Early on we also communicated with the team that our UI components would be communicating with the rest of the codebase primarily through signals for non-UI back-end functions such as reading player health or showing lobbies in a server browser, as shown somewhat loosely in our doodles for our [menu flow](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ui_tree_diagram.png). This made team development very simple for us since many of our systems were could be completely isolated from the rest of the codebase which made merges pretty trivial for our work at least.

- One flaw in our system was a lack of formal documentation however. While we communicated the functions of our menues to the team via in-person conversations after class or messages and psuedocode on discord such as Nathalia's [battle UI mockup](https://github.com/ivzz77/b-wav/blob/main/README-pictures/godotUiMockups/natBattleUiPsuedoCode.txt), we didn't actually create any formal documentation for our systems which did lead to some integration hiccups when other team members came to modify our systems. One example was when Brentt came in to help overhaul our UI elements for game juice, he also created some of his own custom menu transition scripts initially which did not integrate cleanly into our exisitng `MenuManager` system. Under our time crunch, we couldn't manage to fix the integration issue and so the final game actually has no way of accessing the options menu (oops!). In future, we would spend some more time making clean, formal documentation explaining our systems similar to how Colin created his wonderful [docs](https://github.com/ivzz77/b-wav/tree/main/docs) for his networking systems so that other members don't accidentally break systems on accident.

### Claim 4: Interaction Design and Design Context, Mastery

- **Relevant Artefacts**:
    - [Jimmy's UI Brainstorm Doodle Doc](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/ecs179_ui_design_brainstorm_20261108.png)
    - [Nathalia's Mockup UI Doodle](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paintUiDoodles/bwav_rhythm_UI_Mockup.webp)
    - [Joint UI Design Doodle](https://github.com/ivzz77/b-wav/blob/main/README-pictures/paperUiDoodles/jointUiDesignDoc.jpg)

- **Main Contribution**: Rhythm Indicator Design

- **Context**: 
    - Early on in our project meetings, there was a large point of contension between the UI team and our primary game designer on how to approach the task of creating the UI to communicate the rhythm elements of our game to the players. While the implementation of the music system, and thus the rhythm UI, never made it to the final release of the project, I feel like the amount of design time, iteration, and discussion spent on refining our final UI choices deserves a mastery as this was something me, Nathalia, Elly, and Colin, spent significant time debating.

- **The Main Problem**: 
    - When it was decided early on that the rhythmic aspect of the game would use charted beat maps instead of just relying on a metronome, the issue of the player's **attention economy** quickly became a primary concern to me and Nathalia and was the primary constraint that we kept in mind during our various iterations of the rhythm UI. The main worry was that given the **hectic** nature of the game, players would ignore the rhythm aspect if it was too inconvenient to check. Given that we wanted rhythm to be a major component of our game, that would be very bad. As Nathalia later put in a post:

    > “But for what we're doing, it's a PVP Danmaku game with rhythm elements so players have to be thinking about their own position, their opponent's position, the bullets currently on field, the abilities that they are able to use moment to moment, on top of the rhythm [...] I wouldn't want it to veer into too irritating to check when a charted note is coming in to the point where people just ignore the rhythm aspect entirely” (Nathalia)

- **Solutions:**
    - So, we did what any designer might do and started throwing ideas at the metaphorical wall to see what stuck. Our first iterations were focused on player convenience, with Nathalia's **rhythm circle** focusing on centering the music on the player character, where we suspected players would look at the most, and my **screen-border** approach focusing on making the music visible from anywhere on the screen to enable periperhal viewing. Both of these had some major flaws however:
        - The **rhythm circle**, while compact, had some serious issues on **note density**. Given the small circumference of the circle, charts with many notes grouped in quick succesion had a real risk of filling the circle circumference with so many notes as to make reading **infeasible**. While we could have made the circle larger, it would have made the distance the eye travels further, adding to the **reaction cost** of reading the music.
        - Another issue with the **rhythm circle** was figuring out where the notes should **originate** from. Given that our players switch sides on the game field with their opponents, we were worried about potential advantages players could gain from being on one side of the game field or another if we had our note origin be fixed at either the left or right of the circle. Given we were making a PVP fighting game, we wanted the game field to be as fair as possible to both players for competetivenesses sake.

    - This brings us to my idea: the **screen-border-approach**, where soundwaves originate from the center of the screen to its borders to signal charted notes. 
        - While this fixed the issue of eye travel and UI asymmetry, it had a major flaw: **screen noise**. With the screen area already being loaded with tens to hundreds of projectiles from players, adding additional soundwaves to the background felt like it would **overwhelm** the players' visual fields, not to mention the difficulty in **distinguising** and **reading** the waves from projectiles.

    - After some brainstorming, we realized that we combine the best of our approaches in a psuedo **approach circle** around the player, similar to Osu! or Octavia's metronome ability in Warframe. We would have a wide circle around the player that could have waves (representing charted notes) expand radially outword to the circle border.

    - This combined apporach solved our two issues; with a **approach circle**, we get the **omni-directionality** of the screen-wave-based approach and the localized, **small size** of the rhytmn circle that was centered on the player character, where we suspected their eyes would be the most often. That way, even under heavy projectile fire, players would still be able to look *somewhere* around the circles perimeter to locate our charted notes while still being able to track their character's position without the entire screen being populated by waves.

    - When we proposed our ideas to the team our game designer, Elly still had concerns about readibility of notes regarding the the ability to read extra dense charting and the look-ahead range for future notes. As she put it:

    > "Hmhm yeah, its why I figured the concentric circle thing is easier for beginners, but the skill ceiling with it is way less bc there's less to see at one time & it demands more attention in the long run [...] when the rhythm becomes more complex than just quarter notes , then you have to know the rhythm to activate ur ..... the kinesthetic procedure to prepare for the upcoming rhythm to hit on time rather than a bit late as u try to react to the shrinking circles like. being completely rhythm agnostic u need at least 100ms to react (humans limit type thing) but knowing the pattern u can keep time for much faster rhythms” (Elly)

    - Elly's solution was a horizontal **approach bar**, similar to a piano roll. This approach has been used in games such as "A Dance of Fire and Ice", "Sound Voltex", and "Taiko no Tatsujin". While it had the benefit of offering excellent readability, note density, and note look-ahead, the issue was that it would've had to been a large, fixed UI element located somewhere on the screen, like the top or sides of the game field in order to maximize these benefits.  

    - The problem is that with **player attention** being such a valuable commodity in our game, me and Nathalia felt like it would be too far from the main action of the game to read in detail. All the games that have implemented approach bars in the past are usually dedicated rhythm games where players can devote their enitre attention span on reading and interpreting the rhythms of a song; however, our game involved a *lot* more moving parts such as startegy, positioning, dodging, and ability management. Players can only really spare a glance during the heat of combat, which we felt like greatly diminished the benefits of the **approach bar**.
    
    - Elly had made brought up some valid criticisms of our approach circle design though, and as we continued to discuss and debate as a team over player attention, muscle memory, and sight reading we ulitmitely settled on having **both a bar and the circle on at once**. 
        - The **circle** lets players get immediate rhythmic info without too much attention cost, while the **bar** has a much higher attention cost at the benefit of potentially better readabilty and look-ahead of charted notes. By compromising and allowing both approaches we'd both give playtesters interesting choices to make during gameplay and have a way to test both systems at once. Had we managed to actually implement these system on time, we would've further tested the robustness of our UI design and iterated upon the feedback and experience from play testers.

### Claim X: Competency Area

- **Design Patterns: Developed (Maybe?)**
	- Applied observer design pattern when creating the save system for user configs

## Additional Design Context (only for reference, these are not submitted claims.)

### Logo Design Iteration

| Logo Brainstorming Drafts |   |   |
| :------------: |:------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/natLogoSketch1.png" alt="logo_draft1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/natLogoSketch2.png" alt="logo_draft2" width="120%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/ellyLogoSketch3.png" alt="logo_draft2" width="120%">  |

| Logo Iterations |   |   |
| :------------: |:------------: |:------------: |
|  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/b-wav_-_Logo_1.webp" alt="logo_v1" width="80%">  |  <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/b-wav_-_Logo_2.webp" alt="logo_v2" width="120%">  | <img src="https://github.com/ivzz77/b-wav/blob/main/README-pictures/gameLogoDesignPics/b-wav_-_Logo_3.webp" alt="logo_v3" width="100%"> |
| Iteration 1 | Iteration 2 | Iteration 3 | 

