class_name PerfectDriver
extends RefCounted
## A robot that holds the wheels at their best wheelspin. It shows how far a run could
## still have gone from any moment.

var _target: float
var _open: float
var _close: float


func _init(tuning: Tuning) -> void:
	_target = tuning.num("tires", "best_wheelspin") + 0.01
	_open = 1.0 / (tuning.num("controls", "gas_open_seconds") * PullSim.TICKS_PER_SECOND)
	_close = 1.0 / (tuning.num("controls", "gas_close_seconds") * PullSim.TICKS_PER_SECOND)


func next_throttle(sim: PullSim) -> float:
	var change := clampf((_target - sim.slip) * 0.2, -_close, _open)
	return clampf(sim.throttle + change, 0.0, 1.0)
