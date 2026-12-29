extends SceneTree
## Plays whole seasons with hired hands of one skill and prints how they end. For tuning:
## godot --headless --path . -s tests/run_seasons.gd -- 0.5 "" 6
##   (skill, habit, seasons)


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	var skill := float(words[0])
	var habit := words[1]
	var tuning := Tuning.new()
	var ends := {"champion": 0, "broke": 0, "still going": 0}
	var gaps: Array[float] = []
	var won := 0
	var pulls := 0
	var fulls := 0
	var feet := 0.0
	for number in int(words[2]):
		var season := Season.new()
		season.saving = false
		season.number = number + 1
		while not season.champion() and not season.broke() and season.pulls < 16:
			var walt := Walt.new(tuning, season)
			while not walt.ready:
				walt.work()
			season.repair()
			season.enter()
			season.pressure = clampi(roundi(1.0 - walt.damp * 1.2), 0, 2)
			var sim := RealPull.new(tuning, season.setup(), walt.track.copy(), walt.damp)
			sim.worn = season.power_lost()
			var hand := HiredHand.make(skill, number * 100 + season.pulls, habit)
			while sim.phase != PullSim.Phase.DONE and sim.tick < 7200:
				sim.step(hand.drive(sim))
			gaps.append(absf(sim.distance_feet() - walt.feet))
			fulls += int(sim.distance_feet() >= 300.0)
			feet += sim.distance_feet()
			won += int(season.finish(0.0 if sim.stop == RealPull.Stop.OUT_OF_BOUNDS else sim.distance_feet(), walt.feet, sim.wear) > 0)
			pulls += 1
		ends["champion" if season.champion() else ("broke" if season.broke() else "still going")] += 1
	gaps.sort()
	print("skill %.1f %-9s  %s  won %d of %d pulls, middle gap %.0f ft, closest %.1f ft, average %.0f ft, %d full pulls" % [skill, habit, ends, won,
			pulls, gaps[gaps.size() / 2], gaps[0], feet / pulls, fulls])
	quit()
