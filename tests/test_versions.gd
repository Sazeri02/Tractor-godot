extends SceneTree
## Checks the rules of the three trial versions.
## Run: godot --headless --path . -s tests/test_versions.gd

var _failed := 0


func _init() -> void:
	var tuning := Tuning.new()
	var flips: Array[bool] = []
	var feet: Array[float] = []
	for level in 5:
		var sim := MonsterSim.new(tuning, 3, level)
		_run(sim, func() -> float: return 1.0)
		flips.append(sim.flipped)
		sim = MonsterSim.new(tuning, 3, level)
		_run(sim, func() -> float: return 1.0 if sim.pitch + sim.pitch_v * 0.3 < 0.3 else 0.0)
		feet.append(sim.distance_feet())
	_check(flips == ([false, true, true, true, true] as Array[bool]), "full gas is safe on the farm motor and tips every bigger engine over")
	for level in range(1, 5):
		_check(feet[level] > feet[level - 1], "engine %d pulls farther than the one before (%d ft after %d ft)" % [level + 1, feet[level], feet[level - 1]])

	var greedy := RiskSim.new(tuning, 5)
	_run(greedy, func() -> float: return 1.0)
	_check(greedy.blown and greedy.pot == 0.0, "holding on blows the engine and loses the money")
	var careful := RiskSim.new(tuning, 5)
	_run(careful, func() -> float:
		if careful.heat > 60.0:
			careful.set_meta("out", true)
		return 0.0 if careful.has_meta("out") else 1.0)
	_check(careful.banked and careful.pot > 500.0, "letting go in time keeps the money ($%d)" % careful.pot)

	var race := FightSim.new(tuning, 5, 0)
	_run(race, func() -> float: return 1.0)
	_check(maxf(race.distance_feet(), race.other.distance_feet()) >= FightSim.FINISH_FEET, "a race ends at the line")
	_check(race.other.hits > 0, "the rival hits a driver who does not dodge")
	race.release()
	for front: bool in [true, false]:
		race = FightSim.new(tuning, 5, 0)
		race.tractor_x = 20.0 if front else 18.5
		race.other.tractor_x = 18.5 if front else 20.0
		race.tractor_v = 5.0
		race.other.tractor_v = 5.0
		race.lane = 1.0
		race.other.lane = -1.0
		race.lane_v = -5.0
		race._collide(0.01)
		_check((race.other.tractor_v < 3.0) == not front, "a hit from %s" % ("the front only bumps" if front else "behind spins them"))
		race.release()
	print("All checks passed." if _failed == 0 else "%d checks failed." % _failed)
	quit(_failed)


func _run(sim: ArcadeSim, gas: Callable) -> void:
	while sim.phase != PullSim.Phase.DONE and sim.tick < 9000:
		sim.step(DriverControls.make(gas.call()))


func _check(right: bool, words: String) -> void:
	print(("ok    " if right else "FAIL  ") + words)
	_failed += int(not right)
