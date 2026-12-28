class_name HumanDriver
extends RefCounted
## Drives the way a person does: it sees the nose a moment late and does not judge it
## perfectly. Its mistakes always come out the same, so its runs repeat exactly.

var _perfect: PerfectDriver
## What it has seen but not reacted to yet.
var _seen: Array[float] = []
var _late: int
var _target: float
var _wobble: float


## late is its reaction time in seconds, target is how high it dares to hold the nose, and
## wobble is how far off it judges that. reads is how well it reads the ground ahead.
func _init(tuning: Tuning, late: float, target: float, wobble: float, reads: float) -> void:
	_perfect = PerfectDriver.new(tuning)
	# People learn to act early to make up for reacting late, but only partly.
	_perfect.look_ahead = 0.2 + late * 0.6
	_perfect.reads = reads
	_late = int(late * PullSim.TICKS_PER_SECOND)
	_target = target
	_wobble = wobble


func next_controls(sim: PullSim) -> DriverControls:
	_seen.append(_perfect.expected_nose(sim))
	var nose := _seen[0]
	if _seen.size() > _late:
		_seen.pop_front()
	var time := sim.tick / float(PullSim.TICKS_PER_SECOND)
	var aim := _target + _wobble * (sin(time * 1.9) + 0.6 * sin(time * 4.3 + 1.0))
	return _perfect.press(sim, nose < aim)
