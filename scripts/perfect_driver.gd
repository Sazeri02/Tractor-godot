class_name PerfectDriver
extends RefCounted
## A robot that keeps the nose right at the edge. It shows how far a run could still have
## gone from any moment. It keeps no memory of its own, so it can take over at any time.
##
## Given a slower reaction and a lower target, it also drives like a person. The rival in
## the next lane is one of those.

## How many seconds of track ahead it takes into account.
const SEES := 0.45

## Where it holds the nose, from 0 on the ground to 1 with the bars about to hit.
var target := 0.66
## How many seconds ahead it judges where the nose is going.
var look_ahead := 0.24

## How well it reads the ground ahead, from 0 not at all to 1 perfectly.
var reads := 1.0

var _open: float
var _close: float


func _init(tuning: Tuning) -> void:
	_open = 1.0 / (tuning.num("controls", "gas_open_seconds") * PullSim.TICKS_PER_SECOND)
	_close = 1.0 / (tuning.num("controls", "gas_close_seconds") * PullSim.TICKS_PER_SECOND)


## Where the nose will be in a moment, counting the ridge or hole right ahead.
func expected_nose(sim: PullSim) -> float:
	var kick := 0.0
	var reach := sim.tractor_v * SEES
	for i in 6:
		kick += sim.kick_at(sim.tractor_x + reach * (i + 0.5) / 6.0) * reach / 6.0
	return (sim.pitch + (sim.pitch_v + kick * reads) * look_ahead) / sim.max_pitch


func wants_gas(sim: PullSim) -> bool:
	return expected_nose(sim) < target


func next_controls(sim: PullSim) -> DriverControls:
	return press(sim, wants_gas(sim))


## A key is either down or up, and the throttle follows it.
func press(sim: PullSim, gas: bool) -> DriverControls:
	return DriverControls.make(clampf(sim.throttle + (_open if gas else -_close), 0.0, 1.0))
