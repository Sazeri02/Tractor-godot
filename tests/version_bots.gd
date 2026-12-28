extends SceneTree
## Drives the three trial versions with simple robots, to see how far each way of playing
## gets. Run: godot --headless --path . -s tests/version_bots.gd

const RUNS := 24
const LIMIT := 120 * 60

var tuning := Tuning.new()


func _init() -> void:
	for how: String in ["gas only", "tap", "careless", "decent", "good"]:
		var line := "monster  %-9s" % how
		for level in 5:
			var feet := 0.0
			var flips := 0
			var crushed := 0
			var seconds := 0.0
			for n in RUNS:
				var sim := MonsterSim.new(tuning, n, level)
				_play(sim, func() -> float: return _monster(sim, how))
				feet += sim.distance_feet()
				flips += int(sim.flipped)
				crushed += sim.bonus / MonsterSim.CAR_BONUS
				seconds += sim.tick / 120.0
			line += " | %3d ft %3d%% flip %.1f cars %4.1fs" % [feet / RUNS, flips * 100 / RUNS, float(crushed) / RUNS, seconds / RUNS]
		print(line)
	for how: String in ["gas only", "steer", "bank 60", "bank 80", "listen", "coast"]:
		var total := 0.0
		var blown := 0
		var feet := 0.0
		var seconds := 0.0
		for n in RUNS * 2:
			var sim := RiskSim.new(tuning, n)
			_play(sim, func() -> float: return _risk(sim, how))
			total += sim.pot
			blown += int(sim.blown)
			feet += sim.distance_feet()
			seconds += sim.tick / 120.0
		print("risk     %-9s $%5d a pull, %3d%% blown, %3d ft, %4.1fs" % [how, total / RUNS / 2, blown * 50 / RUNS, feet / RUNS / 2, seconds / RUNS / 2])
	for how: String in ["gas only", "strip", "fighter"]:
		var line := "fight    %-9s" % how
		for rival in 3:
			var wins := 0
			var changes := 0
			var seconds := 0.0
			var hits := Vector2.ZERO
			for n in RUNS:
				var sim := FightSim.new(tuning, n, rival)
				var score := [0, 1.0]
				_play(sim, func() -> float:
					var now := signf(sim.lead())
					if absf(sim.lead()) > 0.5 and now != score[1]:
						score[0] += 1
						score[1] = now
					return _fight(sim, how))
				wins += int(sim.won)
				changes += score[0]
				hits += Vector2(sim.hits, sim.other.hits)
				seconds += sim.tick / 120.0
				sim.release()
			line += " | %s %3d%% won, %.1f lead changes, hits %.1f/%.1f, %4.1fs" % [FightSim.RIVALS[rival].name, wins * 100 / RUNS,
					float(changes) / RUNS, hits.x / RUNS, hits.y / RUNS, seconds / RUNS]
		print(line)
	quit()


func _play(sim: ArcadeSim, driver: Callable) -> void:
	# A person sees what happens a fifth of a second late.
	var late: Array[Vector2] = []
	for i in 24:
		late.append(Vector2(1, 0))
	while sim.phase != PullSim.Phase.DONE and sim.tick < LIMIT:
		var gas: float = driver.call()
		late.append(Vector2(gas, sim.get_meta("steer", 0.0)))
		var now: Vector2 = late.pop_front()
		sim.steer = now.y
		sim.step(DriverControls.make(now.x))
		sim.events.clear()


func _toward(sim: ArcadeSim, across: float) -> void:
	var off := across - sim.lane - sim.lane_v * 0.25
	sim.set_meta("steer", 0.0 if absf(off) < 0.35 else signf(off))


func _next(sim: ArcadeSim, kinds: Array) -> Dictionary:
	for item in sim.items:
		if not item.gone and item.x > sim.tractor_x + 1.5 and item.kind in kinds:
			return item
	return {}


func _monster(sim: MonsterSim, how: String) -> float:
	if how == "gas only":
		return 1.0
	if how == "tap":
		return 1.0 if sim.tick % 60 < 38 else 0.0
	var next := _next(sim, ["car", "bales"])
	var target := {"careless": 0.5, "decent": 0.32, "good": 0.28}[how] as float
	_toward(sim, sim.lane)
	if not next.is_empty() and how != "careless":
		var clear: float = next.half + ArcadeSim.HALF_WIDTH + 0.3
		var away: float = next.x - sim.tractor_x
		var crush: bool = how == "good" and next.kind == "car" and sim.level >= 1
		if crush:
			_toward(sim, next.lane)
		elif absf(next.lane - sim.lane) < clear and away < 16.0:
			_toward(sim, next.lane + clear * (1.0 if next.lane < 0.0 else -1.0))
			target *= 0.5
	return 1.0 if sim.pitch + sim.pitch_v * 0.3 < target else 0.0


func _risk(sim: RiskSim, how: String) -> float:
	if how == "gas only":
		return 1.0
	var good := _next(sim, ["cash", "jackpot"])
	if sim.heat > 45.0:
		var water := _next(sim, ["water"])
		if not water.is_empty() and water.x - sim.tractor_x < 16.0:
			good = water
	var aim: float = good.lane if not good.is_empty() else sim.lane
	var bales := _next(sim, ["bales"])
	if not bales.is_empty() and bales.x - sim.tractor_x < 9.0 and (good.is_empty() or bales.x < good.x) and absf(bales.lane - aim) < 2.6:
		aim = bales.lane + (2.7 if bales.lane < 0.0 else -2.7)
	_toward(sim, aim)
	match how:
		"bank 60":
			if sim.heat > 60.0:
				sim.set_meta("out", true)
		"bank 80":
			if sim.heat > 80.0:
				sim.set_meta("out", true)
		"listen":
			if sim.knocking():
				sim.set_meta("out", true)
		"coast":
			if sim.heat > 78.0:
				return 1.0 if sim.tick % 50 < 25 else 0.0
	return 0.0 if sim.has_meta("out") else 1.0


func _fight(sim: FightSim, how: String) -> float:
	if how == "gas only":
		return 1.0
	var strip := sim.strip_at(sim.tractor_x + 4.0)
	var aim: float = strip.lane if not strip.is_empty() else sim.lane
	if how == "fighter" and sim.lead() < 0.0 and sim.lead() > -3.2:
		aim = sim.other.lane
	else:
		var mud := _next(sim, ["mud"])
		if not mud.is_empty() and mud.x - sim.tractor_x < 11.0 and absf(mud.lane - aim) < 2.3:
			aim = mud.lane + (2.6 if mud.lane < 0.0 else -2.6)
	_toward(sim, aim)
	return 1.0
