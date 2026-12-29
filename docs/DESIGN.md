# Last Ten Feet: design doc

Read this before changing code. It is the shared brief for every thread. Items marked **(guess)** are our assumptions, not decisions from Thomas.

## Pitch
A realistic 3D tractor-pulling game in Godot 4.8. An old farm tractor, a sled that gets heavier until it stops you, and a county fair where pulls are won by inches.

## The game now: one real pull
On 2026-12-28 Thomas chose "One realistic, finished pull" over the wild eight-rival run. One tractor, one daytime track and one rival. Nothing gets added until this pull is good. The eight-rival run, the garage, the retakes and the balancing game are in git at `14f6617`.

- **The driving is the fun.** Tires pull hardest when they slip a little. Ask for more and they break loose, throw dirt and dig themselves in, so the gas has to be feathered. The pull lifts the nose, which gives the rear tires more weight but takes away the steering. A heavy sled drags the engine down until it dies.
- **Read it from the tractor, the dirt and the sound, not from meters.** Dark clay grips, pale dust slips. The ruts Walt left grip worst. The box creeping forward on the sled is the weight coming on.
- **One lever, once.** The torque amplifier (Shift) trades speed for pull. Too early wastes the run-up, too late and the engine is dead.
- **Three choices before each pull:** gear, tire pressure and where the weights hang. Each is better on some dirt and worse on other dirt. The dirt changes with the weather between events.
- **Walt pulls first**, on the same dirt with the same physics. He leaves his ruts and a stake with a chalk line at his mark. He is worth pulling against because he is matched to how far the player usually gets, and he improves a little with each win.
- **Money is what is at stake.** Each event has an entry fee and a prize. The one engine wears when it is lugged or overrevved, a worn engine is weaker, and repairs cost money. No money for the entry ends the season. Five wins make you county champion.
- **Cross a white edge line and the pull does not count**, as at a real fair.

No jets, ramming, cartoon effects, coins or pop-ups. Before adding anything, ask whether it makes the pull itself better.

## How it is built
- `RealPull` is one pull as plain numbers, with no graphics. It moves only through `step(controls)`, 120 times a second. The forces are real ones: engine torque curve, clutch, tire slip, weight transfer, chain, skid friction. It extends `PullSim` so the views and sounds can show it.
- `Track.clay()` makes the dirt from a seed and a dampness from -1 to 1. `Track.copy()` lets the player drive on what Walt left.
- `HiredHand` drives with the same keys a person has, a moment late. It is Walt, and it is the robot in the tests.
- `Walt` runs his pull a little each frame, up to five times on the same dirt, and keeps the one that makes the best contest.
- `Season` holds money, engine wear and wins, and saves them.
- `pull_game.gd` draws it all and reads the keys. `PitBoard` is the board before and after a pull, `PullHud` the distance and engine speed.
- `TractorView`, `SledView` and `TrackView` only draw the sim they are given.

## Tuning
The numbers are constants at the top of `real_pull.gd` and `season.gd`. After any change run `tests/run_seasons.gd` with different drivers. On 2026-12-29 it gave roughly this, in 3rd gear with middle weights:

| Driver | Distance | Season |
|---|---|---|
| Holds the gas, never steers | 128 ft | always broke |
| Holds the gas and steers | 149 ft | always broke |
| First try (skill 0.1) | 211 ft | broke |
| Learning (0.4) | 224 ft | champion 3 times in 4 |
| Good (0.7) | 245 ft | champion 3 times in 4 |
| Best (1.0) | 266 ft | champion |

Keep holding the gas a clear loser, and keep some fight in every part of the pull. An earlier tuning had five seconds in the middle with nothing to do.

## Stack
- Godot 4.8 stable, Compatibility renderer. Thomas plays in the web browser, and Godot's browser builds only support that renderer.
- The pull runs on our own physics in `scripts/pull/real_pull.gd`, not on Jolt, so that it is the same on every computer and robots can play it thousands of times.
- Blender 5.3.1 (headless) for cleaning Sketchfab models. Runs from the command line only.
- Art direction (Thomas, 2026-12-28): clean stylized low-poly, worn paint, warm light, chunky dirt, matching Thomas's four pictures. All models are built by `tools/art/build_art.py` into `assets/models/art.glb`; colours and wear are set by material name in `scripts/art.gd`. No downloaded models are in the game. Rebuild with `blender -b --python tools/art/build_art.py`.
- Any downloaded asset needs a license that allows commercial use and a public repo, with its credit in `assets/sketchfab_credits/`. The Sketchfab API key stays out of the repo, scripts and commits.

## Folder layout
- `scenes/pull.tscn`: the game.
- `scripts/pull/`: the pull, Walt, the season and the screens. The other files in `scripts/` draw the tractor, sled and track and play the sounds.
- `settings/tuning.cfg`: numbers the older `PullSim` base still reads.
- `tests/`: checks and the season robot.
- `tools/`, `web/`: the browser build and its loading page.
- `assets/`: models, textures and sound.

## Commands
- Checks: `godot --headless --path . -s tests/test_real_pull.gd`
- Whole seasons: `godot --headless --path . -s tests/run_seasons.gd -- 0.5 "" 6` (skill, habit, seasons)
- Watch a hired hand drive the real game, also in the browser: start it with `-- --autopilot=0.8`.
- Browser build: `tools/build_web.sh`, which writes `build/web/`. The playable page is a private Claude artifact holding those files. Update that artifact and do not make a new one. That page refuses `.pck` files, so the build stores the game data as text in `game-data.json`.
