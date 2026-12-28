class_name Feel
extends RefCounted
## Reads the values the sound and picture react to, with a fallback for any a PullSim
## does not have.


static func number(sim: PullSim, name: String, otherwise := 0.0) -> float:
	var value: Variant = sim.get(name)
	return float(value) if value != null else otherwise


static func flag(sim: PullSim, name: String) -> bool:
	return sim.get(name) == true


## Did the engine go bang?
static func blown(sim: PullSim) -> bool:
	var endings: Dictionary = (sim.get_script() as Script).get_script_constant_map()["Ending"]
	return endings.has("BLOWN") and sim.ending == endings["BLOWN"]
