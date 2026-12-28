# Last Ten Feet

A 3D tractor-pulling game made in Godot 4.8. Drag the sled as far as you can. 300 feet is a full pull.

| Control | What it does |
|---|---|
| Hold Up or W | Gas. Ease off when the wheels spin. |
| Left and Right, or A and D | Steer. Stay on the dark dirt, where the tires bite. |
| Hold Space as well | Boost. It heats the engine and lifts the front wheels. |
| Hold the throttle on screen | Gas at exactly that amount, with a mouse or finger. Touch screens also get steering and boost buttons. |
| R or Enter | Next pull |
| T | After a run: rewind to your biggest mistake and race your ghost |
| C | Change the camera |

- The plan and how the code fits together: [docs/DESIGN.md](docs/DESIGN.md)
- Numbers you can change, each explained: [settings/tuning.cfg](settings/tuning.cfg)

## Sound
Every sound is synthesised by `tools/art/build_audio.py`, so none needs a license or credit.
