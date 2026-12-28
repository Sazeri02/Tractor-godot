# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling simulator in Godot 4.8. Start with an old farm tractor. Customize it, upgrade the engine, set tire pressure and weight distribution, then pull weighted sleds from county fairs up to national championships. Skill is throttle control, wheelspin, traction and changing dirt.

## The game now: one run you can lose
On 2026-12-28 players called the three trial versions "very boring", with "nothing at stake", and stopped after two minutes. So everything is now one run.

- **Eight pulls of 15 to 25 seconds, each against a tougher rival, the champion last.** Get past the rival's mark or the run is over. That is what is at stake, on every pull.
- **Past the mark, greed.** Every foot pays more than the one before while the engine gets hotter. Let go and stop to keep the money. Blow the engine and that pull's money is gone, and the damage stays for the next pull.
- **The rival is beside you.** A hit on its back wheel hurts it. Wrecking it brings the mark closer. Each rival has one trick of its own that changes how the pull is driven: loose bolts, mud, stealing money bags, ramming, flames, smoke, blocking, and the champion with several.
- **One wild part of three before each pull.** Parts stack and change the driving, not only the numbers. This is where minute 5 gets different from minute 1. Money buys repairs and better parts.
- **Losing opens something new** for the next run, and the next run starts in a second.
- **Keys:** gas and steer. Nothing else during a pull. Everything bad is heat, and there is one big number on screen at a time.

Before adding anything, ask what the player could lose or win by it. No green zones, streak counters or charged boosts.

How it is built: `RunState` holds the run and `RunSim` one pull, both without graphics. `RivalSim` drives the rival and `RivalHabit` its trick. `Parts` and `RunRivals` are the tables to tune. `run_game.gd` draws it all. More about parts, rivals and money is in [RUN.md](RUN.md).

`tests/test_pull.gd` and `tests/test_run.gd` check the rules. `tests/run_bots.gd` plays whole runs in different ways. Things to keep true: full gas alone must almost never win and should lose around pull 3 or 4, and no single way of playing should win more than about 40% of runs.

## Set aside: the balancing game
This and the sections about the fair, garage and retakes describe the older game, which still starts from `scenes/game.tscn`.

Thomas found the earlier versions unplayable, then boring, then "not fun for more than 5 seconds" (2026-12-28). They were several small systems beside each other: timing bars, streaks, boosts, steering. All of that is gone. There is now one thing to do, and it never stops.

- **One control: gas.** Holding it lifts the nose, letting go drops it.
- **Higher is better, until it is not.** The higher the nose, the more weight sits on the rear tires and the harder they pull. At 22 degrees the wheelie bars slam into the dirt: speed is lost, and the nose falls whatever the player does. With the nose down the wheels only spin.
- **The edge keeps moving.** Pale ridges kick the nose up, dark holes drop it, soft dark dirt lets it sag, and the weight box on the sled slips forward in notches that jerk the chain. All of it can be seen coming except the notches. Something happens about every second.
- **A rival pulls in the next lane**, on the same ground, with a stock tractor, driven by `HumanDriver`. The player is ahead or behind the whole way.
- **The three pulls ask for different things:** hard dirt, deep mud (big holes, a lazier nose), and a heavier sled at dusk that jerks harder. They are the `[pull_1]` to `[pull_3]` sections of `tuning.cfg`.

Before adding anything, ask whether it makes the balancing better. If it is a second thing to do beside it, leave it out. The player should read the state from the tractor, the dirt and the sound, not from a meter. Hints show in the first pull only.

### The last ten feet
The last ten feet are the final stretch before the sled stops the tractor, wherever that happens. Time slows a little and the player decides how close to the edge to ride for the last few feet. `PullSim.last_ten` is true during that moment and `PullSim.tension` runs from 0 to 1 as it closes. Sound, camera and crowd peak on those two values.

After a pull, the next press of the gas starts another. T rewinds and is ready in under a second.

## Stack
- Godot 4.8 stable, Compatibility renderer. Thomas plays in the web browser, and Godot's browser builds only support that renderer.
- The pull runs on our own physics in `scripts/pull_sim.gd`, not on Jolt. Rewind and the ghost need a run that repeats exactly, and Jolt does not promise that. Jolt stays switched on for loose props later.
- Blender 5.3.1 (headless) for cleaning Sketchfab models. Runs from the command line only.
- Art direction (Thomas, 2026-12-28): clean stylized low-poly, worn paint, warm light, chunky dirt, matching Thomas's four pictures. All models are built by `tools/art/build_art.py` into `assets/models/art.glb`; colours and wear are set by material name in `scripts/art.gd`. No downloaded models are in the game. Rebuild with `blender -b --python tools/art/build_art.py`.
- In the older game `game.gd` shows the garage (`GarageView` plus `GarageMenu`), then one `main.tscn` for a county fair of three pulls, then `FairResults`. The garage choices are saved in `GarageSetup` and reach the physics through `Tuning.override`.
- The third pull is the final, at dusk. The best of the three decides the placing against five rivals, one of them beside you in each pull **(guess)**. A counted pull cannot be restarted, and a retake never counts.
- Any downloaded asset needs a license that allows commercial use and a public repo, with its credit in `assets/sketchfab_credits/`. The Sketchfab API key stays out of the repo, scripts and commits.

## Folder layout
- `scenes/`: `.tscn` scenes. `run.tscn` is the entry point, `game.tscn` the older game.
- `scripts/`: GDScript. `run/` is the pull and the run on screen, `career/` the parts, rivals and shop, `fx/` everything that bangs.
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
- Camera: low at the side for driving, because the nose is the whole game. C switches to the behind, front and high views. A replay camera later **(guess)**.
- Sled resistance: rises with distance traveled **(guess)**.
- Ghost: only the previous attempt, not a best-of list **(guess)**.

## How the pull is built
- `PullSim` is the whole run as plain numbers, with no graphics. It moves only through `step(controls)`, 120 times a second, and uses no randomness.
- `power` follows the gas quickly and moves the nose. `push` follows it slowly and drives the wheels. So a tap or a lift moves the nose long before it changes the speed.
- `Track` holds the ridges, holes, soft patches and digging, all made from a seed.
- `DriverControls` is what the driver is doing on one tick, packed into one number for recording. `PerfectDriver` returns the same thing. `HumanDriver` is a `PerfectDriver` that reacts late and misjudges a little, always in the same way.
- The rival's distances in `fair.gd` are what its driver really reaches. After a tuning change the tests print the new numbers to copy there.
- Slow motion only changes how often `main.gd` steps the simulation, so it never affects a recording.
- After a run ends, a fresh press of the gas starts the next one, so a player never needs a second key.
- `RunRecording` stores the driver's inputs. Feeding them to a new `PullSim` repeats the run exactly. `get_state()` and `set_state()` jump to any moment. Step 2 builds on these.
- `RunHistory` adds a snapshot every quarter second. `MistakeFinder` lets `PerfectDriver` finish the run from several snapshots. The biggest drop in the distance still possible is the biggest mistake.
- A retake restores the snapshot just before that mistake, waits for the gas, and carries on beside a ghost: a second `PullSim` replaying the original inputs. Retakes are practice and never count as a best **(guess)**. The retry zone runs from the retake's start to where the ghost stopped **(guess)**.
- Front ballast and tire pressure are in `[setup]` in `tuning.cfg`, and bought upgrades are multipliers in `[upgrades]`. The garage sets them with `Tuning.override`.
- `TractorView`, `SledView` and `TrackView` only draw the `PullSim` they are given. A ghost can be a second pair of views on a second `PullSim`.
- Any change to `PullSim` or `tuning.cfg` changes how old recordings play back, so saved recordings will need a version number.

## Balance targets
`tests/bots.gd` drives the track with robot drivers. After any tuning change, aim for roughly these averages, with no upgrades:

| Driver | Distance |
|---|---|
| Taps in a blind rhythm | 70 ft |
| Holds the gas and nothing else | 150 ft |
| Timid: keeps the nose low | 150 ft |
| Beginner: slow to react | 230 ft |
| Decent | 245 ft |
| Good | 270 ft |
| Near-perfect | 290 ft |

Watch the first two. An earlier tuning let a blind rhythm go as far as a good driver, which means the balancing did not matter. A slam has to cost more than the height before it gained.

## Commands
- Checks: `godot --headless --path . -s tests/test_sim.gd`
- Robot drivers: `godot --headless --path . -s tests/bots.gd` (add `-- --log` for second-by-second numbers)
- Watch the robot drive the real game, also in the browser: start it with `-- --autopilot`.
- Browser build: `tools/build_web.sh`, which writes `build/web/`. The playable page is a private Claude artifact holding those files. Update that artifact and do not make a new one. That page refuses `.pck` files, so the build stores the game data as text in `game-data.json`.
