extends SceneTree
## Checks the promises that the rest of the game relies on.
## Run: godot --headless --path . -s tests/test_sim.gd

const Bots := preload("res://tests/bots.gd")

var _failures := 0


func _init() -> void:
	_replay_matches()
	_rewind_matches()
	_retake_works()
	_nose_matters()
	_ground_kicks()
	_always_busy()
	_skill_matters()
	_garage_matters()
	_rivals_match()
	print("All checks passed." if _failures == 0 else "%d checks FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _pull(pull: int) -> Tuning:
	return Fair.rival_tuning(pull)


## A made-up but busy way to drive.
func _busy(tick: int) -> DriverControls:
	return DriverControls.make(0.55 + 0.45 * sin(tick * 0.06))


func _replay_matches() -> void:
	var live := PullSim.new(_pull(1))
	var recording := RunRecording.new()
	while live.phase != PullSim.Phase.DONE:
		var controls := _busy(live.tick)
		recording.add(controls)
		live.step(controls)
	var replay := PullSim.new(_pull(1))
	for tick in recording.size():
		replay.step(recording.controls_at(tick))
	_check(live.distance_feet() > 50.0, "the test driver got moving (%.1f ft)" % live.distance_feet())
	_check(replay.get_state() == live.get_state(), "replaying the recorded inputs gives exactly the same run")


func _rewind_matches() -> void:
	var sim := PullSim.new(_pull(3))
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
	var tuning := _pull(1)
	var sim := PullSim.new(tuning)
	var driver := PerfectDriver.new(tuning)
	var history := RunHistory.new()
	while sim.phase != PullSim.Phase.DONE:
		var controls := driver.press(sim, true)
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


## The rule of the game: higher pulls harder, too high costs speed, too low spins.
func _nose_matters() -> void:
	var sim := PullSim.new(_pull(1))
	var driver := PerfectDriver.new(_pull(1))
	while sim.sled_x < 68.0:
		sim.step(driver.next_controls(sim))
	var moment := sim.get_state()
	var speeds := {}
	for nose: float in [0.0, 0.5, 0.95]:
		sim.set_state(moment)
		for i in PullSim.TICKS_PER_SECOND:
			sim.pitch = nose * sim.max_pitch
			sim.pitch_v = 0.0
			sim.step(DriverControls.make(0.7))
		speeds[nose] = snappedf(sim.tractor_v, 0.01)
	print("      speed after a second at each height: ", speeds)
	_check(speeds[0.95] > speeds[0.5] + 0.3 and speeds[0.5] > speeds[0.0] + 0.3, "the higher the nose, the harder it pulls")
	sim.set_state(moment)
	for i in 2 * PullSim.TICKS_PER_SECOND:
		sim.step(driver.press(sim, true))
	_check(sim.slams > moment["slams"] and sim.tractor_v < speeds[0.5], "holding the gas slams the bars and costs speed (%.2f m/s)" % sim.tractor_v)
	sim.set_state(moment)
	for i in 2 * PullSim.TICKS_PER_SECOND:
		sim.step(driver.press(sim, false))
	_check(sim.pitch == 0.0 and sim.tractor_v < speeds[0.0], "letting go drops the nose and the speed")


func _ground_kicks() -> void:
	var sim := PullSim.new(_pull(1))
	var kinds := {}
	for bump in sim.track.bumps:
		var up := bump.y > 0.0
		var kick := sim.kick_at(bump.x - bump.z * 0.5)
		if (kick > 0.0) != up:
			kinds["wrong"] = true
		kinds[up] = true
	_check(kinds.has(true) and kinds.has(false) and not kinds.has("wrong"), "ridges kick the nose up and holes kick it down")


## Nobody should ever sit and wait: the longest time without touching the gas stays short.
func _always_busy() -> void:
	for pull in [1, 2, 3]:
		var sim := PullSim.new(_pull(pull))
		var driver := HumanDriver.new(_pull(pull), 0.24, 0.68, 0.06, 0.8)
		var presses := 0
		var longest := 0
		var since := 0
		var was := false
		while sim.phase != PullSim.Phase.DONE:
			var before := sim.throttle
			var controls := driver.next_controls(sim)
			var down := controls.throttle > before or controls.throttle >= 1.0
			since += 1
			if down != was:
				presses += 1
				longest = maxi(longest, since)
				since = 0
			was = down
			sim.step(controls)
		var seconds := sim.tick / 120.0
		print("      pull %d: gas pressed or let go %.1f times a second, longest pause %.1f s" % [pull, presses / seconds, longest / 120.0])
		_check(presses / seconds > 1.0 and longest < 300, "pull %d keeps the player busy" % pull)


func _skill_matters() -> void:
	# The average over the three pulls of the fair, each on three different tracks.
	var feet := {}
	for bot: String in Bots.BOTS:
		feet[bot] = snappedf(_average(bot, "", "", 0.0), 0.1)
	print("      ", feet)
	_check(feet["floor"] < 190.0, "just holding the gas does not get far")
	_check(feet["beginner"] > feet["timid"] + 10.0, "daring more beats keeping the nose low")
	_check(feet["beginner"] > feet["floor"] + 40.0, "balancing goes much further than holding the gas")
	_check(feet["decent"] > feet["beginner"] + 10.0, "better balance goes further")
	_check(feet["good"] > feet["decent"] + 5.0, "quicker reactions pay")
	_check(feet["expert"] > feet["good"] and feet["expert"] > 285.0, "a full pull is within reach without upgrades")


func _garage_matters() -> void:
	# The lines are so uneven that it takes many tracks to see a small difference.
	var stock := _average("good", "", "", 0.0, 24)
	for upgrade: String in ["engine_power", "tire_grip", "wheelie_bars"]:
		var feet := _average("good", "upgrades", upgrade, 1.15, 24)
		_check(feet > stock, "%s helps (%.0f ft to %.0f ft)" % [upgrade, stock, feet])
	var sims: Array[PullSim] = []
	for psi: float in [8.0, 18.0]:
		var tuning := _pull(1)
		tuning.override("setup", "tire_pressure_psi", psi)
		sims.append(PullSim.new(tuning))
	_check(sims[0]._pressure_grip(-0.8) > sims[1]._pressure_grip(-0.8) and sims[0]._pressure_grip(0.8) < sims[1]._pressure_grip(0.8),
			"soft tires suit mud and firm tires suit hard dirt")
	var rises := {}
	for ballast: float in [0.0, 400.0]:
		var tuning := _pull(1)
		tuning.override("setup", "front_ballast_lb", ballast)
		var sim := PullSim.new(tuning)
		while sim.nose() < 0.5:
			sim.step(DriverControls.make(1.0))
		rises[ballast] = sim.tick
	_check(rises[400.0] > rises[0.0], "front ballast makes the nose rise more slowly")


## The distance on the score card is the one the rival beside the player really pulls.
func _rivals_match() -> void:
	for pull in range(1, 4):
		var sim := Fair.rival_sim(pull)
		var driver := Fair.rival_driver(pull)
		while sim.phase != PullSim.Phase.DONE:
			sim.step(driver.next_controls(sim))
		var name := Fair.BESIDE[pull - 1]
		_check(absf(sim.distance_feet() - Fair.RIVALS[name][pull - 1]) < 0.06,
				"%s pulls %.1f ft beside you in pull %d, as on the score card" % [name, sim.distance_feet(), pull])


## Longer than a full pull, so that good runs do not all end at the line.
func _average(bot: String, section: String, key: String, value: float, tracks := 3) -> float:
	var total := 0.0
	for pull in range(1, 4):
		for other in tracks:
			var tuning := _pull(pull)
			tuning.override("contest", "full_pull_feet", 380.0)
			tuning.override("dirt", "track_seed", tuning.num("dirt", "track_seed") + other * 100.0)
			if section != "":
				tuning.override(section, key, value)
			total += Bots.drive(bot, tuning).distance_feet() / (3.0 * tracks)
	return total
