class_name PerfectDriver
extends RefCounted
## A robot that follows the good dirt, holds the wheels at their best wheelspin and saves
## its boost for when it counts. It shows how far a run could still have gone from any
## moment. It keeps no memory of its own, so it can take over at any time.

## How many seconds ahead it looks along the line.
const LOOK_AHEAD := 0.55
## It stops boosting this close to overheating.
const HOTTEST := 0.93
## It boosts only if the line stays within this many metres for this many seconds.
const BOOST_AHEAD := 1.0
const STRAIGHT_ENOUGH := 0.9

var _target: float
var _open: float
var _close: float


func _init(tuning: Tuning) -> void:
	_target = tuning.num("tires", "best_wheelspin") + 0.01
	_open = 1.0 / (tuning.num("controls", "gas_open_seconds") * PullSim.TICKS_PER_SECOND)
	_close = 1.0 / (tuning.num("controls", "gas_close_seconds") * PullSim.TICKS_PER_SECOND)


func next_controls(sim: PullSim) -> DriverControls:
	return DriverControls.make(next_throttle(sim), next_steer(sim), wants_boost(sim))


func next_throttle(sim: PullSim) -> float:
	var change := clampf((_target - sim.slip) * 0.2, -_close, _open)
	return clampf(sim.throttle + change, 0.0, 1.0)


func next_steer(sim: PullSim) -> float:
	var ahead := maxf(sim.tractor_v * LOOK_AHEAD, 1.0)
	var off := sim.track.line_at(sim.tractor_x + ahead) - sim.lane
	return clampf((off / ahead - sim.yaw * 0.3) / PullSim.MAX_YAW * 1.4, -1.0, 1.0)


## Boosting lifts the front wheels, so it waits until the line is nearly straight. It keeps
## the engine half cool until the last ten feet, and then uses everything.
func wants_boost(sim: PullSim) -> bool:
	if sim.slip > _target * 1.3:
		return false
	if sim.last_ten:
		return sim.heat < HOTTEST
	if not sim.boosting and sim.heat > 0.25:
		return false
	var ahead := sim.track.line_at(sim.tractor_x + sim.tractor_v * BOOST_AHEAD)
	return sim.heat < 0.6 and absf(ahead - sim.lane) < STRAIGHT_ENOUGH
