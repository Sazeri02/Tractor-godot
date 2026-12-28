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


## floor: holds the gas and nothing else. masher: also holds boost all the way.
## steers: holds the gas and follows the dark dirt, slowly.
## beginner, decent, good: steer, ease off when the wheels spin and boost, each with
## quicker reactions and a better feel for the heat. expert: the PerfectDriver.
static func drive(bot: String, tuning: Tuning, verbose := false) -> PullSim:
	var sim := PullSim.new(tuning)
	var open_rate := 1.0 / tuning.num("controls", "gas_open_seconds") / PullSim.TICKS_PER_SECOND
	var close_rate := 1.0 / tuning.num("controls", "gas_close_seconds") / PullSim.TICKS_PER_SECOND
	var perfect := PerfectDriver.new(tuning)
	# How many ticks late each driver reacts.
	var late: int = {"steers": 48, "beginner": 48, "decent": 34, "good": 24}.get(bot, 0)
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
				"beginner":
					gas = spins[seen] < 0.5
					boost = sim.heat < (0.9 if sim.boosting else 0.1)
				"decent":
					gas = spins[seen] < 0.4
					boost = sim.heat < (0.8 if sim.boosting else 0.15) if not sim.last_ten else sim.heat < 0.85
				"good":
					gas = spins[seen] < 0.32
					boost = perfect.wants_boost(sim)
			lever = clampf(lever + (open_rate if gas else -close_rate), 0.0, 1.0)
			controls = DriverControls.make(lever, steer, boost)
		sim.step(controls)
		if verbose and sim.tick % 60 == 0:
			print("  %4.1fs %6.1fft v%4.1f rpm%5d gas%.2f slip%5.2f chain%6d res%6d pitch%5.1f lane%5.1f line%5.1f dirt%5.2f heat%.2f%s%s %.2f" % [
				sim.tick / 120.0, sim.distance_feet(), sim.sled_v, sim.engine_rpm(), sim.throttle, sim.slip,
				sim.chain_force, sim.sled_resistance(), rad_to_deg(sim.pitch), sim.lane, sim.track.line_at(sim.tractor_x),
				sim.track.quality_at(sim.tractor_x, sim.lane), sim.heat, " BOOST" if sim.boosting else "",
				" LAST" if sim.last_ten else "", sim.tension])
	return sim


func _report(bot: String, verbose: bool) -> void:
	var sim := drive(bot, Tuning.new(), verbose)
	print("%-10s %6.1f ft  %5.1fs  %s" % [bot, sim.distance_feet(), sim.tick / 120.0, PullSim.Ending.keys()[sim.ending]])
