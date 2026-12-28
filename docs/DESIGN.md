# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling simulator in Godot 4.8. Start with an old farm tractor. Customize it, upgrade the engine, set tire pressure and weight distribution, then pull weighted sleds from county fairs up to national championships. Skill is throttle control, wheelspin, traction and changing dirt.

## Now: three trial versions of the pull
On 2026-12-28 Thomas kept the tractor-pulling idea but called the balancing pull "way too boring". Instead of a sixth guess, the game now opens on three rough versions of the same pull, to choose a direction from. The chosen one gets the full build; the other two and this section then go away. The balancing game below is untouched and still starts from `scenes/game.tscn`.

All three share the same keys (gas and steer), the same track with bales down both sides, and `ArcadeSim`, a simple arcade motion that keeps `PullSim`'s names so the same tractor, sled and sounds show it.

1. **Monster power** (`MonsterSim`). Five pulls, a bigger engine after each, whatever happened: farm motor, V8, twin V8, four V8s, two jets. Gas lifts the nose; past the tipping point the tractor goes over backwards. Nose down steers around things, nose up crushes cars for a bonus. Champion's total: 1,100 ft.
2. **Side by side** (`FightSim`). A race to 300 ft. A hit on the other's back wheel spins it, so whoever is just behind has the better weapon. The rival swings away before it charges, which is the warning. The pale packed strip pulls harder, changes sides and only fits one. Three rivals, each harder.
3. **Risk it all** (`RiskSim`). Pay per foot keeps growing and so does engine heat. Money bags are worth a share of the pot and make the sled heavier; water, on the other side, cools. Let go until the sled stops to keep the money. The engine blows somewhere near 100, never at the same point, and bangs a little before. 300 ft doubles the pot. Three pulls against $15,000.

`tests/test_versions.gd` checks the rules and `tests/version_bots.gd` prints how far each way of playing gets. Things to keep true: full gas alone must fail in all three, and the lead in version 2 should change about three or four times a race.

## The core of the full game so far: one balancing act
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
- `scenes/game.tscn` is the entry point. `game.gd` shows the garage (`GarageView` plus `GarageMenu`), then one `main.tscn` for a county fair of three pulls, then `FairResults`. The garage choices are saved in `GarageSetup` and reach the physics through `Tuning.override`.
- The third pull is the final, at dusk. The best of the three decides the placing against five rivals, one of them beside you in each pull **(guess)**. A counted pull cannot be restarted, and a retake never counts.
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
