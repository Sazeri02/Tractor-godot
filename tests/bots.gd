extends SceneTree
## Drives full pulls with simple robot drivers and prints how far each one got.
## Run: godot --headless --path . -s tests/bots.gd
var log_it := false

func _init() -> void:
	log_it = "--log" in OS.get_cmdline_user_args()
	for bot in ["mash", "half", "lever 0.7", "lever 0.8", "lever 0.9", "novice", "human", "expert"]:
		_report(bot)
	quit()


static func drive(bot: String, tuning: Tuning, verbose := false) -> PullSim:
	var sim := PullSim.new(tuning)
	var t := 0.0
	var lever := 0.0
	var seen: Array[float] = []
	while sim.phase != PullSim.Phase.DONE and sim.tick < 120 * 90:
		seen.append(sim.slip)
		var want := 1.0
		match bot.get_slice(" ", 0):
			"half": want = 0.5
			"lever": want = float(bot.get_slice(" ", 1))
			"novice":  # Reacts late and only to big wheelspin.
				var s := seen[maxi(seen.size() - 60, 0)]
				want = 0.35 if s > 0.5 else 1.0
			"human":  # Sees wheelspin 0.25 s late, eases off and on.
				var s := seen[maxi(seen.size() - 30, 0)]
				want = lever + clampf((0.22 - s) * 3.0, -1.0, 0.5)
			"expert":
				want = lever + clampf((0.17 - sim.slip) * 6.0, -1.0, 1.0)
		if sim.phase == PullSim.Phase.READY:
			want = 0.5
		lever = move_toward(lever, clampf(want, 0.3, 1), 1.0 / 120 / (1.1 if want > lever else 0.5))
		lever = RunRecording.quantize(lever) if bot == "mash" else lever
		t += 1.0 / 120
		sim.step(lever, t > 1.2)
		if verbose and sim.tick % 120 == 0:
			print("  %5.1fs %6.1fft v%4.1f rpm%5d thr%.2f slip%5.2f chain%6d res%6d front%6d pitch%5.1f dug%.2f q%5.2f" % [t, sim.distance_feet(), sim.sled_v, sim.engine_rpm(), lever, sim.slip, sim.chain_force, sim.sled_resistance(), sim.front_load, rad_to_deg(sim.pitch), sim.track.dug_at(sim.tractor_x), sim.track.quality_at(sim.tractor_x)])
	return sim


func _report(bot: String) -> void:
	var sim := drive(bot, Tuning.new(), log_it)
	print("%-10s %6.1f ft  %5.1fs  %s" % [bot, sim.distance_feet(), sim.tick / 120.0, PullSim.Ending.keys()[sim.ending]])
