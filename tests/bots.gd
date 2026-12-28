extends SceneTree
## Drives full pulls with simple robot drivers and prints how far each one got.
## Run: godot --headless --path . -s tests/bots.gd


## From doing nothing clever to driving about as well as possible.
const BOTS: Array[String] = ["floor", "tapper", "timid", "beginner", "decent", "good", "expert"]


func _init() -> void:
	var verbose := "--log" in OS.get_cmdline_user_args()
	for bot in BOTS:
		_report(bot, verbose)
	quit()


## floor holds the gas. tapper presses in a steady rhythm and never looks. timid keeps the
## nose low. beginner, decent and good react faster and dare more. expert is PerfectDriver.
static func drive(bot: String, tuning: Tuning, verbose := false) -> PullSim:
	var sim := PullSim.new(tuning)
	var perfect := PerfectDriver.new(tuning)
	var person: HumanDriver
	match bot:
		"timid": person = HumanDriver.new(tuning, 0.3, 0.25, 0.06, 0.3)
		"beginner": person = HumanDriver.new(tuning, 0.36, 0.45, 0.14, 0.0)
		"decent": person = HumanDriver.new(tuning, 0.28, 0.55, 0.1, 0.5)
		"good": person = HumanDriver.new(tuning, 0.22, 0.6, 0.06, 0.9)
	while sim.phase != PullSim.Phase.DONE and sim.tick < 120 * 60:
		var controls: DriverControls
		match bot:
			"floor": controls = perfect.press(sim, true)
			"tapper": controls = perfect.press(sim, sim.tick % 84 < 48)
			"expert": controls = perfect.next_controls(sim)
			_: controls = person.next_controls(sim)
		sim.step(controls)
		if verbose and sim.tick % 30 == 0:
			print("  %5.2fs %6.1fft v%4.1f nose%5.2f gas%.0f slip%.2f slams%d drops%d%s" % [
				sim.tick / 120.0, sim.distance_feet(), sim.sled_v, sim.nose(), sim.throttle, sim.slip,
				sim.slams, sim.drops, " LAST" if sim.last_ten else ""])
	return sim


func _report(bot: String, verbose: bool) -> void:
	for pull in range(1, 4):
		var tuning := Tuning.new()
		tuning.use_pull(pull)
		var sim := drive(bot, tuning, verbose)
		print("%-10s pull %d %6.1f ft  %5.1fs  %-12s %2d slams, %2d drops" % [bot, pull, sim.distance_feet(),
				sim.tick / 120.0, PullSim.Ending.keys()[sim.ending], sim.slams, sim.drops])
