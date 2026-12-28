extends SceneTree
## Plays whole runs with simple robots and prints how far each way of playing gets.
## Run: godot --headless --path . -s tests/run_bots.gd
## Add "-- parts" to see what each part does to a pull on its own.

const RUNS := 40
const LIMIT := 120 * 90
## Which way a robot likes to build, best first.
const TASTE: Array[String] = ["jet", "gold_block", "junk_turbo", "nitrous", "blower", "iron_block", "duct_tape", "grease",
		"ether", "radiator", "plow", "water", "duals", "hubs"]

var tuning := Tuning.new()
var _taste: Array = TASTE


func _init() -> void:
	if "builds" in OS.get_cmdline_user_args():
		_try_builds()
		quit()
		return
	if "parts" in OS.get_cmdline_user_args():
		_try_parts()
		quit()
		return
	for how: String in ["gas only", "tap", "careless", "careful", "good", "greedy", "rammer"]:
		var ended := []
		ended.resize(9)
		ended.fill(0)
		var earned := 0
		var seconds := 0.0
		var pulls := 0
		var blown := 0
		for n in RUNS:
			var run := RunState.new("rooster", RunProfile.new().pool(), n + 1)
			var going := RunState.Result.NEXT
			_shop(run)
			while going == RunState.Result.NEXT:
				var sim := RunSim.new(tuning, n * 31 + run.round_index, run.rival(), run.stats())
				play(sim, how)
				seconds += sim.tick / 120.0
				pulls += 1
				blown += int(sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED])
				going = run.finish_pull(sim.past_mark, roundi(sim.pot), sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED])
				sim.release()
				if going == RunState.Result.NEXT:
					_shop(run)
			ended[8 if going == RunState.Result.WON else run.round_index] += 1
			earned += run.earned
		print("%-9s lost at pull 1-8: %s, won %d%%, $%d a run, %.0f s a pull, %d%% blown" % [how, ended.slice(0, 8),
				ended[8] * 100 / RUNS, earned / RUNS, seconds / pulls, blown * 100 / pulls])
	quit()


func _shop(run: RunState) -> void:
	run.repair()
	run.buy_gold()
	if run.cash > 2500:
		run.reroll()
	var best := 0
	for i in run.offer.size():
		if _rank(run.offer[i]) < _rank(run.offer[best]):
			best = i
	run.take(best)


func _rank(id: String) -> int:
	var at := _taste.find(id)
	return at if at >= 0 else 50


## Whole runs by the good robot, taking one part whenever it can and then its usual taste.
func _try_builds() -> void:
	var usual := TASTE.duplicate()
	var only := OS.get_cmdline_user_args()
	for id: String in [""] + Parts.ALL.keys():
		if only.size() > 1 and not only.has(id):
			continue
		_taste = [id]
		_taste.append_array(usual)
		# What a new player can draw, plus the part being tried.
		var pool := RunProfile.new().pool()
		if id != "" and not pool.has(id):
			pool.append(id)
		var won := 0
		for n in RUNS:
			var run := RunState.new("rooster", pool, n + 1)
			var going := RunState.Result.NEXT
			while going == RunState.Result.NEXT:
				_shop(run)
				var sim := RunSim.new(tuning, n * 31 + run.round_index, run.rival(), run.stats())
				play(sim, "good")
				var lost := sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED]
				going = run.finish_pull(sim.past_mark, roundi(sim.pot), lost, sim.distance_feet())
				sim.release()
			won += int(going == RunState.Result.WON)
		print("%-14s wins %d%%" % [id if id else "(no favorite)", won * 100 / RUNS])


## The same three pulls with nothing on, then with one part each.
func _try_parts() -> void:
	for id: String in [""] + Parts.ALL.keys():
		var feet := 0.0
		var pot := 0.0
		var blown := 0
		var seconds := 0.0
		var stats := Parts.DEFAULTS.duplicate()
		if id != "":
			Parts.apply(stats, Parts.ALL[id])
		for n in 30:
			var sim := RunSim.new(tuning, n, RunRivals.ALL[n % 3], stats)
			play(sim, "good")
			feet += sim.distance_feet() / 30.0
			pot += sim.pot / 30.0
			blown += int(sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED])
			seconds += sim.tick / 120.0 / 30.0
			sim.release()
		print("%-14s %4d ft  $%5d  %2d of 30 lost the engine  %4.1f s" % [id if id else "(nothing)", feet, pot, blown, seconds])


## Drives one pull to the end. A person sees what happens a fifth of a second late.
func play(sim: RunSim, how: String) -> void:
	var late: Array[Vector2] = []
	for i in 24:
		late.append(Vector2(1, 0))
	sim.set_meta("out", false)
	while sim.phase != PullSim.Phase.DONE and sim.tick < LIMIT:
		late.append(Robot.decide(sim, how))
		var now: Vector2 = late.pop_front()
		sim.steer = now.y
		sim.step(DriverControls.make(now.x))
		sim.events.clear()
