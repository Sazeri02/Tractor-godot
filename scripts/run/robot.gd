class_name Robot
extends RefCounted
## A simple driver for tests: tests/run_bots.gd, and the game started with "-- --autopilot".
## The answer is (gas, steer).


static func decide(sim: RunSim, how := "good") -> Vector2:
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
		var bad: bool = item.kind in ["bales", "car", "mud", "bolts"]
		if item.kind == "bales" and sim.stats.plough + sim.stats.bale_cooling > 0.0:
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
	if sim.stats.wheelie_bars <= 0.0 and sim.lift > RunSim.FALL and sim.pitch + sim.pitch_v * 0.3 > (0.5 if how == "careless" else 0.3):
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
	return Vector2(0.0 if sim.get_meta("out", false) else gas, way)
