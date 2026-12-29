extends SceneTree
## The rules the real pull must keep. Run with:
## godot --headless --path . -s tests/test_real_pull.gd

const TRACKS := 6

var _failed := 0
var _tuning := Tuning.new()


func _init() -> void:
	_test_driving_matters()
	_test_setup_matters()
	_test_lever()
	_test_edge_line()
	_test_season()
	_test_walt()
	print("All checks passed" if _failed == 0 else "%d checks failed" % _failed)
	quit(mini(_failed, 1))


func _check(good: bool, words: String) -> void:
	if not good:
		_failed += 1
		print("FAILED: ", words)


func _pull(skill: float, habit: String, how: PullSetup, number: int, damp: float) -> RealPull:
	var sim := RealPull.new(_tuning, how, Track.clay(_tuning, number, damp), damp)
	var hand := HiredHand.make(skill, number, habit)
	while sim.phase != PullSim.Phase.DONE and sim.tick < 7200:
		sim.step(hand.drive(sim))
	_check(sim.phase == PullSim.Phase.DONE, "a pull always ends")
	return sim


func _average(skill: float, habit: String, how: PullSetup, damp := 0.0) -> float:
	var total := 0.0
	for i in TRACKS:
		total += _pull(skill, habit, how, i * 7 + 3, damp).distance_feet()
	return total / TRACKS


func _test_driving_matters() -> void:
	var how := PullSetup.make(1, 1, 1)
	var held := _average(0.5, "gas", how)
	var learner := _average(0.1, "", how)
	var good := _average(0.9, "", how)
	_check(held < learner - 30.0, "holding the gas loses to a learner who lifts (%d, %d)" % [held, learner])
	_check(learner < good - 20.0, "a good driver goes further than a learner (%d, %d)" % [learner, good])


func _test_setup_matters() -> void:
	var soft := PullSetup.make(1, 0, 1)
	var firm := PullSetup.make(1, 2, 1)
	_check(_average(0.7, "", soft, 1.0) > _average(0.7, "", firm, 1.0), "soft tires win on wet clay")
	_check(_average(0.7, "", soft, -1.0) < _average(0.7, "", firm, -1.0), "firm tires win on dry clay")


func _test_lever() -> void:
	var sim := RealPull.new(_tuning, PullSetup.make(1, 1, 1), Track.clay(_tuning, 3, 0.0), 0.0)
	for i in 400:
		sim.step(DriverControls.make(1.0))
	var before := sim.engine_rpm()
	sim.pull_lever = true
	sim.step(DriverControls.make(1.0))
	_check(sim.lever_used and sim.engine_rpm() > before, "the lever lifts the engine speed")


func _test_edge_line() -> void:
	var sim := RealPull.new(_tuning, PullSetup.make(0, 1, 2), Track.clay(_tuning, 3, 0.0), 0.0)
	sim.steer = 1.0
	while sim.phase != PullSim.Phase.DONE and sim.tick < 7200:
		sim.step(DriverControls.make(0.6))
	_check(sim.stop == RealPull.Stop.OUT_OF_BOUNDS, "steering off the track ends the pull")


func _test_season() -> void:
	var season := Season.new()
	season.saving = false
	season.enter()
	_check(season.cash == Season.START_CASH - Season.FEES[0], "entering costs money")
	season.finish(200.0, 210.0, 0.1)
	_check(season.wins == 0 and season.engine > 0.25, "losing pays nothing and wears the engine")
	var worn := season.engine
	season.repair()
	_check(season.engine < worn and season.cash >= season.fee(), "a repair leaves the next entry fee")
	season.finish(210.1, 210.0, 0.0)
	_check(season.wins == 1, "an inch is enough to win")
	season.finish(0.0, 210.0, 0.0)
	_check(season.wins == 1 and season.usual > 150.0, "a pull over the line does not count")
	season.cash = 10
	_check(season.broke(), "no money for the entry ends the season")


func _test_walt() -> void:
	var season := Season.new()
	season.saving = false
	var walt := Walt.new(_tuning, season)
	while not walt.ready:
		walt.work()
	_check(absf(walt.feet - season.usual) < 45.0, "Walt pulls about as far as the player does (%d)" % walt.feet)
	_check(walt.track.dug_at(20.0, walt.path[60].y + PullSim.WHEEL_X) >= 0.0 and walt.path.size() > 100, "Walt leaves ruts")
