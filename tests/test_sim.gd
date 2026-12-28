extends SceneTree
## Checks the promises that the rest of the game relies on.
## Run: godot --headless --path . -s tests/test_sim.gd

const Bots := preload("res://tests/bots.gd")

var _failures := 0


func _init() -> void:
	_replay_matches()
	_rewind_matches()
	_driving_matters()
	print("All checks passed." if _failures == 0 else "%d checks FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


## A made-up but busy way to drive.
func _lever(tick: int) -> float:
	return RunRecording.quantize(0.65 + 0.35 * sin(tick * 0.013))


func _replay_matches() -> void:
	var live := PullSim.new(Tuning.new())
	var recording := RunRecording.new()
	while live.phase != PullSim.Phase.DONE:
		var throttle := _lever(live.tick)
		var launch := live.tick > 100
		recording.add(throttle, launch)
		live.step(throttle, launch)
	var replay := PullSim.new(Tuning.new())
	for tick in recording.size():
		replay.step(recording.throttle_at(tick), recording.launch_at(tick))
	_check(live.sled_x > 5.0, "the test driver got moving (%.1f ft)" % live.distance_feet())
	_check(replay.get_state() == live.get_state(), "replaying the recorded inputs gives exactly the same run")


func _rewind_matches() -> void:
	var sim := PullSim.new(Tuning.new())
	for i in 1200:
		sim.step(_lever(sim.tick), sim.tick > 100)
	var saved := sim.get_state()
	for i in 600:
		sim.step(_lever(sim.tick), true)
	var first := sim.get_state()
	sim.set_state(saved)
	for i in 600:
		sim.step(_lever(sim.tick), true)
	_check(sim.get_state() == first, "going back to a saved moment and driving the same way gives the same result")


func _driving_matters() -> void:
	var tuning := Tuning.new()
	var feet := {}
	for bot: String in ["mash", "half", "human", "expert"]:
		feet[bot] = Bots.drive(bot, tuning).distance_feet()
	print("      ", feet)
	_check(feet["mash"] < feet["human"] - 40.0, "flooring it is much worse than managing wheelspin")
	_check(feet["half"] < feet["human"] - 40.0, "timid driving is much worse too")
	_check(feet["expert"] > 290.0, "a full pull is within reach")
