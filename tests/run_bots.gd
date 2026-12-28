extends SceneTree
## Plays whole runs with simple robots and prints how far each way of playing gets.
## Run: godot --headless --path . -s tests/run_bots.gd
## Add "-- parts" to see what each part does to a pull on its own.

const RUNS := 40
const LIMIT := 120 * 90
## Which way a robot likes to build, best first.
const TASTE: Array[String] = ["v8", "jets", "boom", "plow", "straw", "tank", "hot"]

var tuning := Tuning.new()


func _init() -> void:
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
			var run := RunState.new(n)
			while not run.over:
				var sim := run.new_sim(tuning)
				play(sim, how)
				seconds += sim.tick / 120.0
				pulls += 1
				blown += int(sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED])
				run.settle(sim)
				sim.release()
				if not run.over:
					_shop(run)
			ended[8 if run.won else run.pull] += 1
			earned += run.earned
		print("%-9s lost at pull 1-8: %s, won %d%%, $%d a run, %.0f s a pull, %d%% blown" % [how, ended.slice(0, 8),
				ended[8] * 100 / RUNS, earned / RUNS, seconds / pulls, blown * 100 / pulls])
	quit()


func _shop(run: RunState) -> void:
	if run.damage > 0:
		run.repair()
	for i in 2:
		if run.offers.is_empty():
			return
		run.offers.sort_custom(func(a: Part, b: Part) -> bool: return _rank(a) < _rank(b))
		if i == 0:
			run.take(run.offers[0])
		else:
			run.buy(run.offers[0])


func _rank(part: Part) -> int:
	var at := TASTE.find(part.id)
	return at if at >= 0 else 50


## The same three pulls with nothing on, then with one part each.
func _try_parts() -> void:
	var shelf: Array[Part] = [Part.new()]
	shelf.append_array(Parts.all())
	for part in shelf:
		var feet := 0.0
		var pot := 0.0
		var blown := 0
		var seconds := 0.0
		for n in 30:
			var fitted: Array[Part] = [part]
			var data := Rivals.LADDER[n % 3].duplicate()
			var sim := RunSim.new(tuning, n, data, fitted, 0)
			play(sim, "good")
			feet += sim.distance_feet() / 30.0
			pot += sim.pot / 30.0
			blown += int(sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED])
			seconds += sim.tick / 120.0 / 30.0
			sim.release()
		print("%-14s %4d ft  $%5d  %2d of 30 lost the engine  %4.1f s" % [part.title if part.title else "(nothing)", feet, pot, blown, seconds])


## Drives one pull to the end. A person sees what happens a fifth of a second late.
func play(sim: RunSim, how: String) -> void:
	var late: Array[Vector2] = []
	for i in 24:
		late.append(Vector2(1, 0))
	sim.set_meta("out", false)
	while sim.phase != PullSim.Phase.DONE and sim.tick < LIMIT:
		late.append(_decide(sim, how))
		var now: Vector2 = late.pop_front()
		sim.steer = now.y
		sim.step(DriverControls.make(now.x))
		sim.events.clear()


func _decide(sim: RunSim, how: String) -> Vector2:
	if how == "gas only":
		return Vector2(1, 0)
	if how == "tap":
		return Vector2(1.0 if sim.tick % 100 < 65 else 0.0, 0)
	var aim := sim.lane
	var best := 99.0
	for item in sim.items:
		var away: float = item.x - sim.tractor_x
		if item.gone or away < 2.0 or away > 18.0:
			continue
		var bad: bool = item.kind in ["bales", "car", "mud"]
		if item.kind == "bales" and sim.bale_loss == 0.0:
			bad = false
		var want: bool = item.kind in ["cash", "jackpot"] or (item.kind == "water" and sim.heat > 40.0)
		if want and sim.heat > 60.0 and item.kind != "water":
			want = false
		if bad and away < 10.0 and absf(item.lane - sim.lane) < item.half + 1.6 and how != "careless":
			aim = item.lane + (item.half + 1.7) * (1.0 if item.lane < 0.0 else -1.0)
			break
		if want and away < best and how != "careless":
			best = away
			aim = item.lane
	var foe := sim.rival
	if how == "rammer" and not foe.out and absf(sim.lead()) < 3.2:
		aim = foe.lane if sim.lead() < 0.5 else sim.lane
	elif how != "careless" and foe.plan != RivalSim.Plan.DRIVE and absf(sim.lead()) < 3.0:
		aim = sim.lane + 3.0 * signf(sim.lane - foe.lane)
	var off := aim - sim.lane - sim.lane_v * 0.25
	var way := 0.0 if absf(off) < 0.35 else signf(off)
	var gas := 1.0
	if sim.lift > RunSim.FALL and sim.pitch + sim.pitch_v * 0.3 > (0.5 if how == "careless" else 0.3):
		gas = 0.0
	match how:
		"careless":
			pass
		"greedy":
			if sim.knocking() and not sim.past_mark:
				gas = 0.0 if sim.tractor_v > 3.0 else gas
		_:
			# Coast for a moment when it gets hot before the mark, and get out after it.
			var hot := 62.0 if how == "careful" else 78.0
			if sim.past_mark and (sim.knocking() or sim.heat > hot + 8.0):
				sim.set_meta("out", true)
			elif not sim.past_mark and sim.heat > hot and sim.tractor_v > sim.top * 0.35:
				gas = 0.0
	return Vector2(0.0 if sim.get_meta("out") else gas, way)
