class_name RunHistory
extends RefCounted
## One finished or running attempt: every input, plus a snapshot every quarter second.
## Any snapshot can be driven on from, and the inputs after it replay the original run.

const TICKS_PER_SNAPSHOT := 30

var recording := RunRecording.new()
var _snapshots: Array[Dictionary] = []


## Call before each step of the simulation.
func add(sim: PullSim, throttle: float, launch: bool) -> void:
	if recording.size() % TICKS_PER_SNAPSHOT == 0:
		_snapshots.append(sim.get_state())
	recording.add(throttle, launch)


func count() -> int:
	return _snapshots.size()


func snapshot(index: int) -> Dictionary:
	return _snapshots[clampi(index, 0, _snapshots.size() - 1)]


func feet_at(index: int) -> float:
	return snapshot(index)["sled_x"] * PullSim.FEET


## The last snapshot taken at or before this distance.
func index_at_feet(feet: float) -> int:
	for i in range(_snapshots.size() - 1, -1, -1):
		if feet_at(i) <= feet:
			return i
	return 0


## Steps a simulation that is replaying this attempt. Does nothing once the inputs run out.
func replay_step(sim: PullSim) -> void:
	if sim.tick < recording.size():
		sim.step(recording.throttle_at(sim.tick), recording.launch_at(sim.tick))
