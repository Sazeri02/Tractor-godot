class_name RunRecording
extends RefCounted
## What the driver did on every tick of a run. Feeding it back into a fresh PullSim
## repeats the run exactly, so this small log is all that a replay or ghost needs.

var _inputs := PackedInt32Array()


func add(controls: DriverControls) -> void:
	_inputs.append(controls.pack())


func size() -> int:
	return _inputs.size()


func controls_at(tick: int) -> DriverControls:
	return DriverControls.unpack(_inputs[tick])
