# Last Ten Feet

A 3D tractor-pulling game made in Godot 4.8. Drag the sled as far as you can. 300 feet is a full pull.

| Control | What it does |
|---|---|
| Hold Up or W | On the start line: rev, and let go in the green to launch. After that: gas. |
| Left and Right, or A and D | Steer. Stay on the dark dirt, where the tires bite. |
| Hold Space as well | Boost, once you have earned one on the dark dirt. Let go in the green. |
| Hold the throttle on screen | Gas at exactly that amount, with a mouse or finger. Touch screens also get steering and boost buttons. |
| R or Enter | Next pull |
| T | After a run: rewind to your biggest mistake and race your ghost |
| C | Change the camera |

- The plan and how the code fits together: [docs/DESIGN.md](docs/DESIGN.md)
- Numbers you can change, each explained: [settings/tuning.cfg](settings/tuning.cfg)

## Sound
Sounds are real CC0 recordings cut by `tools/art/build_audio.py`; see `assets/audio/CREDITS.md`.
