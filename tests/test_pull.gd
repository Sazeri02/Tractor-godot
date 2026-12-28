extends SceneTree
## Checks the rules of one pull in a run.
## Run: godot --headless --path . -s tests/test_pull.gd

var tuning := Tuning.new()
var _failures := 0


func _init() -> void:
	var sim := _pull({}, 0)
	sim.pot = 500.0
	sim.end(PullSim.Ending.BOGGED_DOWN)
	_check(sim.outcome == RunSim.Outcome.SHORT and sim.pot == 0.0, "stopping before the mark loses the money")

	sim = _pull({}, 0)
	while sim.phase != PullSim.Phase.DONE:
		sim.step(DriverControls.make(0.0 if sim.past_mark else Robot.decide(sim).x))
	_check(sim.outcome == RunSim.Outcome.KEPT and sim.pot > 0.0, "letting go past the mark keeps the money")

	sim = _pull({}, 0)
	sim.heat = 200.0
	_go(sim, 0.1)
	_check(sim.outcome == RunSim.Outcome.BLOWN and sim.pot == 0.0, "too much heat blows the engine")
	sim = _pull({"second_wind": 1.0}, 0)
	sim.heat = 200.0
	_go(sim, 0.1)
	_check(sim.outcome == RunSim.Outcome.NONE and sim.saved == 1 and sim.boost > 10.0, "duct tape turns one blow-up into a push")

	sim = _pull({}, 0)
	_go(sim, 2.0)
	sim.hurt_rival(99.0)
	_check(sim.rival.wrecked and sim.mark < 100.0, "wrecking the rival early brings the mark closer (%d ft)" % sim.mark)

	for bars: float in [0.0, 1.0]:
		sim = _pull({"lift": 2.2, "wheelie_bars": bars}, 0)
		sim.items.clear()
		_go(sim, 5.0)
		_check((sim.outcome == RunSim.Outcome.TIPPED) == (bars == 0.0), "a wild nose %s" % ("is held by wheelie bars" if bars else "tips over on full gas"))

	var tricks := {1: "mud", 2: "stolen", 5: "smoke"}
	for round_index: int in tricks:
		sim = _pull({"heat_limit": 900.0}, round_index)
		var seen := {}
		while sim.phase != PullSim.Phase.DONE and sim.tick < 2400:
			sim.step(DriverControls.make(1.0))
			for event in sim.events:
				seen[event.what if event.what != "thrown" else event.new_item.kind] = true
			sim.events.clear()
		_check(seen.has(tricks[round_index]), "%s does what the card warns of" % RunRivals.ALL[round_index].name)
	print("All checks passed." if _failures == 0 else "%d checks FAILED." % _failures)
	quit(mini(_failures, 1))


func _pull(changes: Dictionary, round_index: int) -> RunSim:
	var stats := Parts.DEFAULTS.duplicate()
	stats.merge(changes, true)
	return RunSim.new(tuning, 5, RunRivals.ALL[round_index], stats)


func _go(sim: RunSim, seconds: float) -> void:
	for i in int(seconds * 120.0):
		sim.step(DriverControls.make(1.0))


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1
