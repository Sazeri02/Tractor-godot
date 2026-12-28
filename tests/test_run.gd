extends SceneTree
## Checks the run's data and money rules.
## Run: godot --headless --path . -s tests/test_run.gd

var _failures := 0


func _init() -> void:
	var known := true
	for part: Dictionary in Parts.ALL.values() + Parts.TRACTORS.values():
		for key: String in part.get("x", {}).keys() + part.get("add", {}).keys():
			known = known and Parts.DEFAULTS.has(key)
	_check(known, "every part and tractor changes only known numbers")
	var listed := true
	for id: String in Parts.STARTING + Parts.UNLOCKS:
		listed = listed and (Parts.ALL.has(id) or Parts.TRACTORS.has(id.trim_prefix("tractor:")))
	_check(listed, "every starting and unlockable thing exists")
	_check(RunRivals.ALL.size() == 8, "eight rivals")

	var profile := RunProfile.new()
	var run := profile.new_run(5)
	_check(run.offer.size() == 3 and run.gold != "", "three cards and a gold part are dealt")
	run.take(0)
	_check(run.parts.size() == 1 and run.offer.is_empty(), "taking a card bolts on one part")
	_check(run.finish_pull(200.0, 900, false) == RunState.Result.NEXT and run.cash == 900, "beating the mark banks the money")
	var strong: float = run.stats().pull
	_check(run.finish_pull(200.0, 500, true) == RunState.Result.NEXT and run.cash == 900 and run.damage == 1,
			"a blown engine earns nothing and damages")
	_check(run.stats().pull < strong, "damage weakens the next pull")
	run.repair()
	_check(run.damage == 0 and run.cash == 300, "a repair costs money")
	_check(not run.can_buy_gold(), "the repair money cannot also buy the gold part")
	_check(run.finish_pull(10.0, 0, false) == RunState.Result.LOST, "missing the mark ends the run")
	for i in Parts.UNLOCKS.size():
		profile.unlocked = i
		_check_quiet(profile.pool().size() >= 3)
	profile.unlocked = Parts.UNLOCKS.size()
	_check(profile.tractors().size() == Parts.TRACTORS.size() and profile.pool().size() == Parts.ALL.size(),
			"enough runs open everything")
	print("All checks passed." if _failures == 0 else "%d checks FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures += 1


func _check_quiet(ok: bool) -> void:
	if not ok:
		_failures += 1
