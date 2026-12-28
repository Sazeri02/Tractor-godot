# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling simulator in Godot 4.8. Start with an old farm tractor. Customize it, upgrade the engine, set tire pressure and weight distribution, then pull weighted sleds from county fairs up to national championships. Skill is throttle control, wheelspin, traction and changing dirt.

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
- Camera: third person behind the tractor for gameplay, plus a replay camera **(guess)**.
- Sled resistance: rises with distance traveled **(guess)**.
- No steering: the tractor runs straight, so the game is all throttle **(guess)**.
- The nose lifts under a hard pull and lands on wheelie bars, with no penalty beyond lost grip **(guess)**.
- Ghost: only the previous attempt, not a best-of list **(guess)**.

## How the pull is built
- `PullSim` is the whole run as plain numbers, with no graphics. It moves only through `step(throttle, launch)`, 120 times a second, and uses no randomness.
- Driving is one button: hold for gas, let go to ease off. Thomas found the first version, with a sticky lever and a clutch key, unplayable (2026-12-28). The clutch works itself and the engine cannot stall. Keep it to one button.
- After a run ends, a fresh press of the gas starts the next one, so a player never needs a second key.
- `RunRecording` stores the driver's inputs. Feeding them to a new `PullSim` repeats the run exactly. `get_state()` and `set_state()` jump to any moment. Step 2 builds on these.
- `RunHistory` adds a snapshot every quarter second. `MistakeFinder` lets `PerfectDriver` finish the run from several snapshots. The biggest drop in the distance still possible is the biggest mistake.
- A retake restores the snapshot just before that mistake, waits for the gas, and carries on beside a ghost: a second `PullSim` replaying the original inputs. Retakes are practice and never count as a best **(guess)**. The retry zone runs from the retake's start to where the ghost stopped **(guess)**.
- Front ballast and tire pressure are in `[setup]` in `tuning.cfg`. The garage menu will set them with `Tuning.override`.
- `TractorView`, `SledView` and `TrackView` only draw the `PullSim` they are given. A ghost can be a second pair of views on a second `PullSim`.
- Any change to `PullSim` or `tuning.cfg` changes how old recordings play back, so saved recordings will need a version number.

## Balance targets
`tests/bots.gd` drives the track with robot drivers. After any tuning change, aim for roughly:

| Driver | Distance |
|---|---|
| Holds the gas all the way | 150 to 230 ft |
| Lets go late when the wheels spin | 210 to 250 ft |
| Lets go fairly quickly | 250 to 280 ft |
| Lets go quickly | 270 to 295 ft |
| Near-perfect throttle | 300 ft |

## Commands
- Checks: `godot --headless --path . -s tests/test_sim.gd`
- Robot drivers: `godot --headless --path . -s tests/bots.gd` (add `-- --log` for second-by-second numbers)
- Browser build: `tools/build_web.sh`, which writes `build/web/`. The playable page is a private Claude artifact holding those files. Update that artifact and do not make a new one. That page refuses `.pck` files, so the build stores the game data as text in `game-data.json`.
