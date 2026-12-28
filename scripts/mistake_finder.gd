class_name MistakeFinder
extends RefCounted
## Finds the moment that cost a run the most distance.
##
## From several points in the run it lets a perfect driver finish the pull. The distance
## still possible drops after a mistake, and the biggest drop marks the biggest mistake.
## The work is spread over many frames, so the game stays smooth.

const SNAPSHOTS_BETWEEN := 10
## Start the retake this many snapshots before the mistake, to give the player time.
const LEAD_IN := 7
## A retake starts with the nose lower than this, from 0 to 1.
const ROOM := 0.45
const SMALLEST_DROP_FEET := 3.0

var done := false
## Where a retake should start.
var snapshot_index := 0
## Whether the run had a mistake worth pointing out, and how far it could have gone.
var found := false
var possible_feet := 0.0

var _history: RunHistory
var _sim: PullSim
var _driver: PerfectDriver
var _points: Array[int] = []
var _possible: Array[float] = []
var _final_feet: float


func _init(history: RunHistory, tuning: Tuning, final_feet: float) -> void:
	_history = history
	_driver = PerfectDriver.new(tuning)
	_sim = PullSim.new(tuning)
	for i in range(0, history.count(), SNAPSHOTS_BETWEEN):
		_points.append(i)
	_sim.set_state(history.snapshot(0))
	_final_feet = final_feet


## Works for about this many microseconds. Call every frame until done.
func work(budget: int) -> void:
	var stop := Time.get_ticks_usec() + budget
	while not done and Time.get_ticks_usec() < stop:
		for i in 10:
			if _sim.phase == PullSim.Phase.DONE:
				break
			_sim.step(_driver.next_controls(_sim))
		if _sim.phase == PullSim.Phase.DONE:
			_possible.append(_sim.distance_feet())
			if _possible.size() == _points.size():
				_finish()
			else:
				_sim.set_state(_history.snapshot(_points[_possible.size()]))


func _finish() -> void:
	done = true
	_possible.append(_final_feet)
	var worst := 0.0
	for i in _points.size():
		var drop := _possible[i] - _possible[i + 1]
		if drop > worst:
			worst = drop
			snapshot_index = _points[i]
			possible_feet = _possible[i]
	found = worst >= SMALLEST_DROP_FEET
	if not found:
		snapshot_index = _history.count() * 2 / 3
	snapshot_index = maxi(snapshot_index - LEAD_IN, 0)
	# A retake starts with a press of the gas, so begin where the nose has room to rise.
	for back in LEAD_IN:
		if snapshot_index == 0 or _history.snapshot(snapshot_index)["pitch"] < _sim.max_pitch * ROOM:
			break
		snapshot_index -= 1
