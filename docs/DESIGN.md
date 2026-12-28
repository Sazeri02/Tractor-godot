# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling simulator in Godot 4.8. Start with an old farm tractor. Customize it, upgrade the engine, set tire pressure and weight distribution, then pull weighted sleds from county fairs up to national championships. Skill is throttle control, wheelspin, traction and changing dirt.

## The core: every pull builds to its last ten feet
The last ten feet are the final stretch before the sled stops the tractor, wherever that happens: at 180 feet for a beginner, at 295 for an expert. Everything else in a pull exists to arrive there in good shape. Time slows, the engine screams, the front wheels are up, and the player chooses: ease off and take a safe distance, or boost with a hot engine for a few more feet and risk blowing it.

- `PullSim.last_ten` is true during that moment and `PullSim.tension` runs from 0 to 1 as it closes. Sound, camera, crowd and screen all peak on those two values. It begins when the sled, slowing at its present rate, would stop within ten feet, or when the 300 foot line is that close. It ends if the player pulls clear.
- Overheating earlier in the pull costs power for a few seconds. Overheating here blows the engine (`Ending.BLOWN`): the run ends, the distance counts, and the garage charges a repair.
- Before adding a feature, ask what it does for the last ten feet.

## The moments of a pull
Something good or scary should happen every few seconds, and each one feeds the finish. The controls stay at gas, steer and boost.

1. **Launch.** Hold the gas to rev and let go in the green. A perfect launch throws the tractor forward and gives two boosts instead of one. Holding on forever launches by itself, badly, so nobody gets stuck.
2. **Streak.** Staying on the winding line of dark, damp dirt builds a streak and fills the next boost, faster and faster. Drifting onto the pale dirt breaks it.
3. **Boost.** Each press spends one boost, and up to three can be in hand. The bar fills while Space is held: let go in the green for a big shove and a cooler engine, too soon for little, too late for a hot one. It is the same bar as the launch, so learning one teaches the other. Boosting lifts the front wheels, and there is no steering until they come down.
4. **Rivals.** Every rival's best distance is a line across the track, and so is your own.
5. **The last ten feet.** Boosts in hand are what buy the last feet. A player who arrives with none gets one, so everybody has the choice.

After a pull, the next press of the gas starts another. T rewinds and is ready in under a second.

## Stack
- Godot 4.8 stable, Compatibility renderer. Thomas plays in the web browser, and Godot's browser builds only support that renderer.
- The pull runs on our own physics in `scripts/pull_sim.gd`, not on Jolt. Rewind and the ghost need a run that repeats exactly, and Jolt does not promise that. Jolt stays switched on for loose props later.
- Blender 5.3.1 (headless) for cleaning Sketchfab models. Runs from the command line only.
- Art direction (Thomas, 2026-12-28): clean stylized low-poly, worn paint, warm light, chunky dirt, matching Thomas's four pictures. All models are built by `tools/art/build_art.py` into `assets/models/art.glb`; colours and wear are set by material name in `scripts/art.gd`. No downloaded models are in the game. Rebuild with `blender -b --python tools/art/build_art.py`.
- `scenes/game.tscn` is the entry point. `game.gd` shows the garage (`GarageView` plus `GarageMenu`), then one `main.tscn` for a county fair of three pulls, then `FairResults`. The garage choices are saved in `GarageSetup` and reach the physics through `Tuning.override`.
- The third pull is the final, at dusk. The best of the three decides the placing against five made-up rivals **(guess)**. A counted pull cannot be restarted, and a retake never counts.
- Any downloaded asset needs a license that allows commercial use and a public repo, with its credit in `assets/sketchfab_credits/`. The Sketchfab API key stays out of the repo, scripts and commits.

## Folder layout
- `scenes/`: `.tscn` scenes. `game.tscn` is the entry point.
- `scripts/`: GDScript.
- `settings/tuning.cfg`: every tuning number (grip, sled weight, engine torque), each with a note. Tune here, not in code.
- `shaders/`: the dirt.
- `tests/`: automatic checks and robot drivers.
- `tools/`, `web/`: the browser build and its loading page.
- `assets/models`, `assets/textures`, `assets/audio`: imported art and sound.
- `docs/`: design notes.

## Build order
1. **Playable pull (grey box).** Throttle, wheelspin, dirt grip, a sled that gets heavier as it moves. Plain shapes only.
2. **Rewind and ghost.** Record each attempt's state so a replay and a ghost of the previous attempt use the same data. Planned early because replays depend on it.
3. **Tires, weights and upgrades.** Tire pressure, weight distribution, engine upgrades.
4. **Real models, dirt effects, engine sound, cinematic cameras.**
5. **Career mode.** County fairs through nationals, saving progress.

## Open questions (guess until Thomas confirms)
- Target platform: the web browser for playtesting (Thomas wants nothing installed on their computer, 2026-12-28). A desktop release later **(guess)**.
- Camera: behind the tractor for driving, because the line has to be read ahead. C switches to the side, front and high views. A replay camera later **(guess)**.
- Sled resistance: rises with distance traveled **(guess)**.
- The nose lifts under boost and lands on wheelie bars. The price is no steering while it is up **(guess)**.
- Ghost: only the previous attempt, not a best-of list **(guess)**.

## How the pull is built
- `PullSim` is the whole run as plain numbers, with no graphics. It moves only through `step(controls)`, 120 times a second, and uses no randomness.
- Thomas found the first controls (sticky lever and clutch key) unplayable, and the one-button version boring (2026-12-28). Now: up or W for gas, left and right to steer, Space to boost. Space alone is plain gas. The clutch works itself and the engine cannot stall.
- `Track` is a grid of dirt quality and digging. The good line is made from a seed, and each pull of the fair has its own (`TRACK_SEEDS` in `main.gd`).
- `DriverControls` is what the driver is doing on one tick, packed into one number for recording. `PerfectDriver` returns the same thing.
- Slow motion only changes how often `main.gd` steps the simulation, so it never affects a recording.
- After a run ends, a fresh press of the gas starts the next one, so a player never needs a second key.
- `RunRecording` stores the driver's inputs. Feeding them to a new `PullSim` repeats the run exactly. `get_state()` and `set_state()` jump to any moment. Step 2 builds on these.
- `RunHistory` adds a snapshot every quarter second. `MistakeFinder` lets `PerfectDriver` finish the run from several snapshots. The biggest drop in the distance still possible is the biggest mistake.
- A retake restores the snapshot just before that mistake, waits for the gas, and carries on beside a ghost: a second `PullSim` replaying the original inputs. Retakes are practice and never count as a best **(guess)**. The retry zone runs from the retake's start to where the ghost stopped **(guess)**.
- Front ballast and tire pressure are in `[setup]` in `tuning.cfg`, and bought upgrades are multipliers in `[upgrades]`. The garage sets them with `Tuning.override`.
- `TractorView`, `SledView` and `TrackView` only draw the `PullSim` they are given. A ghost can be a second pair of views on a second `PullSim`.
- Any change to `PullSim` or `tuning.cfg` changes how old recordings play back, so saved recordings will need a version number.

## Balance targets
`tests/bots.gd` drives the track with robot drivers. After any tuning change, aim for roughly these averages over the three tracks of the fair, with no upgrades:

| Driver | Distance |
|---|---|
| Holds the gas and nothing else (or every key) | 170 ft |
| Good launch, steers, never boosts | 180 ft |
| Beginner: slow, and lets go of the boost at the wrong time | 240 ft |
| Decent: some perfect boosts | 270 ft |
| Good: mostly perfect boosts | 285 ft |
| Near-perfect | 295 ft |

A full pull takes about 15 seconds. The last few feet to 300 need a very good run or an upgrade.

## Commands
- Checks: `godot --headless --path . -s tests/test_sim.gd`
- Robot drivers: `godot --headless --path . -s tests/bots.gd` (add `-- --log` for second-by-second numbers)
- Watch the robot drive the real game, also in the browser: start it with `-- --autopilot`.
- Browser build: `tools/build_web.sh`, which writes `build/web/`. The playable page is a private Claude artifact holding those files. Update that artifact and do not make a new one. That page refuses `.pck` files, so the build stores the game data as text in `game-data.json`.
