# bullets over soundwaves
pvp danmaku game inspired by maiden &amp; spell with music based elements

## Summary
Bullets over Soundwaves is a PVP danmaku game inspired by [Maiden &amp; Spell](https://www.minodevgames.com/home) with music based elements and fast paced gameplay.
Our unique mechanic, the music based attack system, inspired by ... //TODO: elly

## Project Resources
* [Web Demo, hosted by Colin :)](https://bwav.lightbeam.fun/)
* [Trailer](https://www.youtube.com/watch?v=iBdCtYW-vrg)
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
* //TODO: something?

## External assets
* Public domain: https://github.com/FluffyStuff/riichi-mahjong-tiles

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

---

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
    * I have extensively refactored my code to accommodate new and modified systems. For instance, in the case of Kat, I categorized her attacks into "standard" and "special" data types, enabling the rollback system to process them separately. Furthermore, I implemented the interaction logic between Kat’s laser and Suzu’s shield within the character skill system. When the laser strikes Suzu’s shield, it identifies the point on the shield closest to the laser’s path, calculates the intersection with the shield’s rectangular boundary, and instructs the rendering system to truncate the laser at that point—thereby facilitating a dynamic interaction between the laser and shield systems.
* Assistance; none.

### Claim 3 [Evaluation and Iteration], Developed
* Evidence: [kat laser fade out after hitting](https://github.com/ivzz77/b-wav/commit/013d74e8a4d445a92a6da22017dcd036b4fadf98)
* Contribution: Force the laser to terminate upon hitting its target, reducing the frustration players feel when struck by the laser multiple times in succession.
* Explanation and Evaluation; In the initial design, the lasers were limited only by duration. This meant that after hitting a player, a laser could continue to persist, effectively restricting the player’s movement area for an extended period at no cost to the opponent. I felt this was unfair to a player who had already lost a life. In my view, once a player is hit, the match should essentially undergo a "soft reset," returning both players to a fair states to resume the fight. Consequently, I decided that lasers should disappear upon hitting a player, thereby reducing player frustration.

* Assistance; None.

---