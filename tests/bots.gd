extends SceneTree
## Drives full pulls with simple robot drivers and prints how far each one got.
## Run: godot --headless --path . -s tests/bots.gd

## From doing nothing clever to driving about as well as possible.
const BOTS: Array[String] = ["floor", "masher", "steers", "beginner", "decent", "good", "expert"]


func _init() -> void:
	var verbose := "--log" in OS.get_cmdline_user_args()
	for bot in BOTS:
		_report(bot, verbose)
	quit()


## floor: holds the gas and nothing else. masher: also holds the boost all the way.
## steers: a plain launch, follows the dark dirt, and never boosts.
## beginner, decent, good: launch, steer, ease off when the wheels spin and boost, each with
## quicker reactions and better timing. expert: the PerfectDriver.
static func drive(bot: String, tuning: Tuning, verbose := false) -> PullSim:
	var sim := PullSim.new(tuning)
	var open_rate := 1.0 / tuning.num("controls", "gas_open_seconds") / PullSim.TICKS_PER_SECOND
	var close_rate := 1.0 / tuning.num("controls", "gas_close_seconds") / PullSim.TICKS_PER_SECOND
	var perfect := PerfectDriver.new(tuning)
	# How many ticks late each driver reacts.
	var late: int = {"steers": 48, "beginner": 48, "decent": 34, "good": 24}.get(bot, 0)
	# When each one lets go on the start line.
	var lets_go: float = {"steers": 0.6, "beginner": 0.6, "decent": 1.05, "good": 0.9}.get(bot, 9.0)
	# The heat at which each one lets go of a boost, one after the other.
	var releases: Array = {"beginner": [0.4, 0.97, 0.75, 0.6, 1.1], "decent": [0.6, 0.8, 0.95, 0.75],
			"good": [0.75, 0.85, 0.8, 0.94]}.get(bot, [9.0])
	var lever := 0.0
	var spins: Array[float] = []
	var turns: Array[float] = []
	while sim.phase != PullSim.Phase.DONE and sim.tick < 120 * 60:
		var controls: DriverControls
		if bot == "expert":
			controls = perfect.next_controls(sim)
		else:
			# People press a key fully or not at all.
			spins.append(sim.slip)
			var turn := perfect.next_steer(sim)
			turns.append(signf(turn) if absf(turn) > 0.35 else 0.0)
			var seen := maxi(spins.size() - 1 - late, 0)
			var gas := true
			var steer := turns[seen]
			var boost := false
			match bot:
				"floor": steer = 0.0
				"masher":
					steer = 0.0
					boost = true
				"beginner": gas = spins[seen] < 0.5
				"decent": gas = spins[seen] < 0.4
				"good": gas = spins[seen] < 0.32
			if bot in ["beginner", "decent", "good"]:
				if sim.boosting:
					boost = sim.heat < releases[sim.release_count % releases.size()]
				else:
					boost = perfect.wants_boost(sim)
			if sim.phase == PullSim.Phase.READY:
				gas = sim.rev < lets_go
			lever = clampf(lever + (open_rate if gas else -close_rate), 0.0, 1.0)
			controls = DriverControls.make(lever, steer, boost, gas)
		sim.step(controls)
		if verbose and sim.tick % 60 == 0:
			print("  %4.1fs %6.1fft v%4.1f rpm%5d gas%.2f slip%5.2f res%6d pitch%5.1f lane%5.1f line%5.1f dirt%5.2f heat%.2f boosts%d streak%d perfect%d%s%s %.2f" % [
				sim.tick / 120.0, sim.distance_feet(), sim.sled_v, sim.engine_rpm(), sim.throttle, sim.slip,
				sim.sled_resistance(), rad_to_deg(sim.pitch), sim.lane, sim.track.line_at(sim.tractor_x),
				sim.track.quality_at(sim.tractor_x, sim.lane), sim.heat, sim.boosts, sim.streak, sim.perfects,
				" BOOST" if sim.boosting else "", " LAST" if sim.last_ten else "", sim.tension])
	return sim


func _report(bot: String, verbose: bool) -> void:
	var sim := drive(bot, Tuning.new(), verbose)
	print("%-10s %6.1f ft  %5.1fs  %-12s %d boosts, %d perfect" % [bot, sim.distance_feet(), sim.tick / 120.0,
			PullSim.Ending.keys()[sim.ending], sim.release_count, sim.perfects])
