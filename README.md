# Last Ten Feet

A 3D tractor-pulling game made in Godot 4.8. Drag the sled as far as you can. 300 feet is a full pull.

| Control | What it does |
|---|---|
| Hold Space, W or Up | Gas. Let go when the wheels spin, then hold again. |
| Hold the throttle on screen | Gas at exactly that amount, with a mouse or finger |
| R or Enter | Start again |
| T | After a run: rewind to your biggest mistake and race your ghost |
| C | Change the camera |

- The plan and how the code fits together: [docs/DESIGN.md](docs/DESIGN.md)
- Numbers you can change, each explained: [settings/tuning.cfg](settings/tuning.cfg)

## Sound
Every sound is synthesised by `tools/art/build_audio.py`, so none needs a license or credit.
