class_name RunRecording
extends RefCounted
## What the driver did on every tick of a run. Feeding it back into a fresh PullSim
## repeats the run exactly, so this small log is all that a replay or ghost needs.

const LAUNCH_BIT := 0x100

var _inputs := PackedInt32Array()


## The lever is stored in 255 steps. The live run must use the same steps to match.
static func quantize(throttle: float) -> float:
	return roundf(clampf(throttle, 0.0, 1.0) * 255.0) / 255.0


func add(throttle: float, launch: bool) -> void:
	_inputs.append(int(roundf(throttle * 255.0)) | (LAUNCH_BIT if launch else 0))


func size() -> int:
	return _inputs.size()


func throttle_at(tick: int) -> float:
	return (_inputs[tick] & 0xFF) / 255.0


func launch_at(tick: int) -> bool:
	return (_inputs[tick] & LAUNCH_BIT) != 0
