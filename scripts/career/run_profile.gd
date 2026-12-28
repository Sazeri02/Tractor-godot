class_name RunProfile
extends RefCounted
## What lasts between runs. Saved on the player's own device; in the browser that is the
## browser's storage.

const PATH := "user://career.cfg"

var runs := 0
var wins := 0
## Most rivals beaten in one run.
var best := 0
## Most money earned in one run, and whether the last one set it.
var best_earned := 0
var new_best := false
var unlocked := 0
var tractor := "rooster"


func pool() -> Array[String]:
	var result := Parts.STARTING.duplicate()
	for id in Parts.UNLOCKS.slice(0, unlocked):
		if not id.begins_with("tractor:"):
			result.append(id)
	return result


func tractors() -> Array[String]:
	var result: Array[String] = ["rooster"]
	for id in Parts.UNLOCKS.slice(0, unlocked):
		if id.begins_with("tractor:"):
			result.append(id.trim_prefix("tractor:"))
	return result


func new_run(run_seed := 0) -> RunState:
	return RunState.new(tractor, pool(), run_seed if run_seed != 0 else randi())


## Records a finished run and returns what it opened, or "" when everything is open.
func record(beaten: int, won: bool, earned := 0) -> String:
	new_best = earned > best_earned
	best_earned = maxi(best_earned, earned)
	runs += 1
	wins += 1 if won else 0
	best = maxi(best, beaten)
	var opened := ""
	if unlocked < Parts.UNLOCKS.size():
		opened = Parts.UNLOCKS[unlocked]
		unlocked += 1
	save()
	return opened


func save(path := PATH) -> void:
	var file := ConfigFile.new()
	for key: String in ["runs", "wins", "best", "best_earned", "unlocked", "tractor"]:
		file.set_value("career", key, get(key))
	file.save(path)


func load_saved(path := PATH) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	runs = file.get_value("career", "runs", 0)
	wins = file.get_value("career", "wins", 0)
	best = file.get_value("career", "best", 0)
	best_earned = file.get_value("career", "best_earned", 0)
	unlocked = clampi(file.get_value("career", "unlocked", 0), 0, Parts.UNLOCKS.size())
	tractor = str(file.get_value("career", "tractor", "rooster"))
	if not tractors().has(tractor):
		tractor = "rooster"
