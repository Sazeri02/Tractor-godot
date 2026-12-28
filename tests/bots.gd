extends SceneTree
## Drives full pulls with simple robot drivers and prints how far each one got.
## Run: godot --headless --path . -s tests/bots.gd
var log_it := false

func _init() -> void:
	log_it = "--log" in OS.get_cmdline_user_args()
	for bot in ["floor", "timid", "beginner", "learner", "good", "expert"]:
		_report(bot)
	quit()


## Every driver but the expert has one button, like the player: gas held or not.
## They let go when wheelspin looks high, as many ticks late as their reactions are slow.
static func drive(bot: String, tuning: Tuning, verbose := false) -> PullSim:
	var sim := PullSim.new(tuning)
	var open_rate := 1.0 / tuning.num("controls", "gas_open_seconds") / PullSim.TICKS_PER_SECOND
	var close_rate := 1.0 / tuning.num("controls", "gas_close_seconds") / PullSim.TICKS_PER_SECOND
	var lever := 0.0
	var seen: Array[float] = []
	while sim.phase != PullSim.Phase.DONE and sim.tick < 120 * 90:
		seen.append(sim.slip)
		var gas := true
		match bot:
			"timid": gas = sim.tick % 60 < 25
			"beginner": gas = seen[maxi(seen.size() - 60, 0)] < 0.45
			"learner": gas = seen[maxi(seen.size() - 42, 0)] < 0.33
			"good": gas = seen[maxi(seen.size() - 28, 0)] < 0.26
		if bot == "expert":
			lever = clampf(lever + clampf((0.19 - sim.slip) * 0.2, -close_rate, open_rate), 0.0, 1.0)
		else:
			lever = clampf(lever + (open_rate if gas else -close_rate), 0.0, 1.0)
		sim.step(RunRecording.quantize(lever), true)
		if verbose and sim.tick % 120 == 0:
			print("  %4ds %6.1fft v%4.1f rpm%5d gas%.2f slip%5.2f chain%6d res%6d pitch%5.1f dirt%5.2f" % [
				sim.tick / 120, sim.distance_feet(), sim.sled_v, sim.engine_rpm(), lever, sim.slip,
				sim.chain_force, sim.sled_resistance(), rad_to_deg(sim.pitch), sim.track.quality_at(sim.tractor_x)])
	return sim


func _report(bot: String) -> void:
	var sim := drive(bot, Tuning.new(), log_it)
	print("%-10s %6.1f ft  %5.1fs  %s" % [bot, sim.distance_feet(), sim.tick / 120.0, PullSim.Ending.keys()[sim.ending]])
