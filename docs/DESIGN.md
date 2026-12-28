# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling simulator in Godot 4.8. Start with an old farm tractor. Customize it, upgrade the engine, set tire pressure and weight distribution, then pull weighted sleds from county fairs up to national championships. Skill is throttle control, wheelspin, traction and changing dirt.

## Stack
- Godot 4.8 stable, Forward Plus renderer, Jolt Physics (set in `project.godot`).
- Blender 5.3.1 (headless) for cleaning Sketchfab models. Runs from the command line only.
- Sketchfab assets only. Keep each model's license and credit in `assets/sketchfab_credits/`.
- The Sketchfab API key stays out of the repo, scripts and commits.

## Folder layout
- `scenes/`: `.tscn` scenes. `main.tscn` is the entry point.
- `scripts/`: GDScript.
- `settings/`: tuning values (grip, sled weight, engine torque). Tune here, not in code.
- `assets/models`, `assets/textures`, `assets/audio`: imported art and sound.
- `docs/`: design notes.

## Build order
1. **Playable pull (grey box).** Throttle, wheelspin, dirt grip, a sled that gets heavier as it moves. Plain shapes only.
2. **Rewind and ghost.** Record each attempt's state so a replay and a ghost of the previous attempt use the same data. Planned early because replays depend on it.
3. **Tires, weights and upgrades.** Tire pressure, weight distribution, engine upgrades.
4. **Real models, dirt effects, engine sound, cinematic cameras.**
5. **Career mode.** County fairs through nationals, saving progress.

## Open questions (guess until Thomas confirms)
- Target platform: desktop first **(guess)**.
- Camera: third person behind the tractor for gameplay, plus a replay camera **(guess)**.
- Sled resistance: rises with distance traveled **(guess)**.
- Ghost: only the previous attempt, not a best-of list **(guess)**.
