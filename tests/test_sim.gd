extends SceneTree
## Checks the promises that the rest of the game relies on.
## Run: godot --headless --path . -s tests/test_sim.gd

const Bots := preload("res://tests/bots.gd")
const Main := preload("res://scripts/main.gd")

var _failures := 0


func _init() -> void:
	_replay_matches()
	_rewind_matches()
	_retake_works()
	_setup_matters()
	_driving_matters()
	_timing_matters()
	_steering_works()
	_last_ten_feet_matter()
	_upgrades_matter()
	print("All checks passed." if _failures == 0 else "%d checks FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


## A made-up but busy way to drive.
func _busy(tick: int) -> DriverControls:
	return DriverControls.make(0.75 + 0.25 * sin(tick * 0.013), 0.7 * sin(tick * 0.02), tick % 400 < 130, tick > 60 and tick < 160 or tick > 300)


## Launches in the green and then holds the gas.
func _gas(sim: PullSim, steer := 0.0) -> DriverControls:
	return DriverControls.make(1.0, steer, false, sim.phase != PullSim.Phase.READY or sim.rev < 0.9)


func _replay_matches() -> void:
	var live := PullSim.new(Tuning.new())
	var recording := RunRecording.new()
	while live.phase != PullSim.Phase.DONE:
		var controls := _busy(live.tick)
		recording.add(controls)
		live.step(controls)
	var replay := PullSim.new(Tuning.new())
	for tick in recording.size():
		replay.step(recording.controls_at(tick))
	_check(live.release_count > 1 and live.distance_feet() > 50.0, "the test driver got moving (%.1f ft)" % live.distance_feet())
	_check(replay.get_state() == live.get_state(), "replaying the recorded inputs gives exactly the same run")


func _rewind_matches() -> void:
	var sim := PullSim.new(Tuning.new())
	for i in 900:
		sim.step(_busy(sim.tick))
	var saved := sim.get_state()
	for i in 600:
		sim.step(_busy(sim.tick))
	var first := sim.get_state()
	sim.set_state(saved)
	for i in 600:
		sim.step(_busy(sim.tick))
	_check(sim.get_state() == first, "going back to a saved moment and driving the same way gives the same result")


## Floors it, then checks that the ghost and the mistake finder can be trusted.
func _retake_works() -> void:
	var tuning := Tuning.new()
	var sim := PullSim.new(tuning)
	var history := RunHistory.new()
	while sim.phase != PullSim.Phase.DONE:
		var controls := _gas(sim)
		history.add(sim, controls)
		sim.step(controls)
	var ghost := PullSim.new(tuning)
	ghost.set_state(history.snapshot(history.count() / 2))
	while ghost.phase != PullSim.Phase.DONE:
		history.replay_step(ghost)
	_check(ghost.get_state() == sim.get_state(), "a ghost started halfway ends exactly like the original")
	var finder := MistakeFinder.new(history, tuning, sim.distance_feet())
	while not finder.done:
		finder.work(100000)
	_check(finder.found and finder.possible_feet > sim.distance_feet() + 20.0,
			"flooring it is seen as a mistake (from %.0f ft, %.0f ft was possible, got %.0f ft)" % [
			history.feet_at(finder.snapshot_index), finder.possible_feet, sim.distance_feet()])


func _setup_matters() -> void:
	_check(_ticks_nose_up(400.0) < _ticks_nose_up(0.0), "front ballast keeps the front wheels down")
	var feet := {}
	for psi: float in [6.0, 12.0]:
		var tuning := _long_track()
		tuning.override("setup", "tire_pressure_psi", psi)
		feet[psi] = snappedf(Bots.drive("decent", tuning).distance_feet(), 0.1)
	print("      ", feet)
	_check(feet[6.0] < feet[12.0], "tires that are too soft cost distance")
	var firm := Tuning.new()
	firm.override("setup", "tire_pressure_psi", 18.0)
	var sims := [PullSim.new(Tuning.new()), PullSim.new(firm)]
	_check(sims[1]._pressure_grip(-1.0) < sims[0]._pressure_grip(-1.0) and sims[1]._pressure_grip(1.0) > sims[0]._pressure_grip(1.0) - 0.02,
			"firm tires slip on pale dirt but hold on dark dirt")


func _ticks_nose_up(ballast: float) -> int:
	var tuning := Tuning.new()
	tuning.override("setup", "front_ballast_lb", ballast)
	var perfect := PerfectDriver.new(tuning)
	var sim := PullSim.new(tuning)
	var ticks := 0
	while sim.phase != PullSim.Phase.DONE:
		sim.step(perfect.next_controls(sim))
		if sim.pitch > 0.06:
			ticks += 1
	return ticks


func _driving_matters() -> void:
	# The average over the three tracks of the fair.
	var feet := {}
	for bot: String in Bots.BOTS:
		var total := 0.0
		for track_seed in Main.TRACK_SEEDS:
			var tuning := Tuning.new()
			tuning.override("dirt", "track_seed", track_seed)
			total += Bots.drive(bot, tuning).distance_feet()
		feet[bot] = snappedf(total / Main.TRACK_SEEDS.size(), 0.1)
	print("      ", feet)
	_check(feet["floor"] > 140.0, "just holding the gas still gives a real run")
	_check(feet["beginner"] > feet["steers"] + 30.0, "boosting goes much further")
	_check(feet["decent"] > feet["beginner"] + 10.0, "better timing goes further")
	_check(feet["good"] >= feet["decent"], "quicker reactions pay")
	_check(feet["masher"] < feet["steers"] + 10.0, "holding every key all the way does not pay")
	_check(feet["expert"] > 288.0, "a full pull is nearly within reach without upgrades")


## The launch and the boost are graded by when the player lets go.
func _timing_matters() -> void:
	var feet := {}
	for lets_go: float in [0.3, 0.9, 9.0]:
		var sim := PullSim.new(Tuning.new())
		while sim.launched_for < 3.0:
			sim.step(DriverControls.make(1.0, 0.0, false, sim.phase != PullSim.Phase.READY or sim.rev < lets_go))
		feet[sim.launch_grade] = snappedf(sim.distance_feet(), 0.1)
	print("      three seconds after letting go: ", feet)
	_check(feet.has(PullSim.Grade.EARLY) and feet.has(PullSim.Grade.PERFECT) and feet.has(PullSim.Grade.LATE),
			"letting go early, in the green or never is graded as such")
	_check(feet[PullSim.Grade.PERFECT] > feet[PullSim.Grade.EARLY] + 8.0
			and feet[PullSim.Grade.PERFECT] > feet[PullSim.Grade.LATE] + 8.0, "a perfect launch is clearly better")

	var perfect := PerfectDriver.new(Tuning.new())
	var sim := PullSim.new(Tuning.new())
	while sim.sled_x < 15.0:
		var controls := perfect.next_controls(sim)
		controls.boost = false
		sim.step(controls)
	_check(sim.boosts > 1 and sim.streak > 0, "staying on the dark dirt earns boosts (%d in hand)" % sim.boosts)
	var moment := sim.get_state()
	var speeds := {}
	for lets_go: float in [0.4, 0.8, 9.0]:
		sim.set_state(moment)
		var started := false
		for i in 3 * PullSim.TICKS_PER_SECOND:
			started = started or sim.boosting
			sim.step(DriverControls.make(1.0, perfect.next_steer(sim), sim.release_count == 0 and sim.heat < lets_go))
		speeds[sim.release_grade] = snappedf(sim.distance_feet(), 0.1)
	print("      three seconds after pressing boost: ", speeds)
	_check(speeds[PullSim.Grade.PERFECT] > speeds[PullSim.Grade.EARLY] and speeds[PullSim.Grade.PERFECT] > speeds[PullSim.Grade.LATE],
			"letting go of the boost in the green goes furthest")


func _steering_works() -> void:
	var sim := PullSim.new(Tuning.new())
	while sim.launched_for < 3.0:
		sim.step(_gas(sim))
	var rolling := sim.get_state()
	for i in PullSim.TICKS_PER_SECOND:
		sim.step(_gas(sim, 1.0))
	var grounded := sim.lane
	sim.set_state(rolling)
	for i in PullSim.TICKS_PER_SECOND:
		sim.pitch = 0.2
		sim.step(_gas(sim, 1.0))
	_check(grounded > 0.5, "holding right moves the tractor right (%.1f m in a second)" % grounded)
	_check(sim.lane < grounded * 0.4, "it can hardly steer with the front wheels in the air (%.1f m)" % sim.lane)


## The same good run up to the last ten feet, finished in three ways.
func _last_ten_feet_matter() -> void:
	var tuning := Tuning.new()
	tuning.override("contest", "full_pull_feet", 400.0)
	var perfect := PerfectDriver.new(tuning)
	var sim := PullSim.new(tuning)
	while not sim.last_ten and sim.phase != PullSim.Phase.DONE:
		sim.step(perfect.next_controls(sim))
	sim.boosting = false
	sim.boost_held = false
	sim.heat = 0.2
	var moment := sim.get_state()
	_check(moment["last_ten"] and moment["boosts"] > 0, "a good run reaches its last ten feet with a boost in hand")
	var feet := {}
	var endings := {}
	for way: String in ["safe", "brave", "reckless"]:
		sim.set_state(moment)
		while sim.phase != PullSim.Phase.DONE:
			var controls := perfect.next_controls(sim)
			if way == "safe":
				controls.boost = false
			elif way == "reckless":
				controls.boost = true
			sim.step(controls)
		feet[way] = snappedf(sim.distance_feet(), 0.1)
		endings[way] = sim.ending
	print("      from %.1f ft: " % (moment["sled_x"] * PullSim.FEET), feet)
	_check(feet["brave"] > feet["safe"] + 2.0, "boosting through the last ten feet gains distance")
	_check(endings["reckless"] == PullSim.Ending.BLOWN, "never letting go there blows the engine")
	_check(endings["brave"] != PullSim.Ending.BLOWN, "letting go in time does not")


func _upgrades_matter() -> void:
	var stock := _three_tracks("", 1.0)
	for upgrade: String in ["engine_power", "tire_grip", "cooling"]:
		var feet := _three_tracks(upgrade, 1.15)
		_check(feet > stock, "%s helps (%.0f ft to %.0f ft)" % [upgrade, stock, feet])


## How far a good driver gets on average with one upgrade.
func _three_tracks(upgrade: String, amount: float) -> float:
	var total := 0.0
	for track_seed in Main.TRACK_SEEDS:
		var tuning := _long_track()
		tuning.override("dirt", "track_seed", track_seed)
		if upgrade != "":
			tuning.override("upgrades", upgrade, amount)
		total += Bots.drive("good", tuning).distance_feet()
	return total / Main.TRACK_SEEDS.size()


## Longer than a full pull, so that good runs do not all end at the line.
func _long_track() -> Tuning:
	var tuning := Tuning.new()
	tuning.override("contest", "full_pull_feet", 380.0)
	return tuning
