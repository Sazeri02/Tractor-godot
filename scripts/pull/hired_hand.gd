class_name HiredHand
extends RefCounted
## A driver for the rival and for tests. It sees what a person sees, a moment late, and only
## has the same keys: gas on or off, steer, and the lever.

## 0 is a first try, 1 is the best at the fair.
var skill := 0.8
## "gas" never lets go, "gas steer" does steer, "straight" never steers, "lazy" never pulls the lever.
var habit := ""

var _rng := RandomNumberGenerator.new()
var _gas := true
var _next_look := 0.0
var _seen: Array[float] = []
var _aim := 0.0
var _last := 0.0


static func make(how_good: float, number := 1, how := "") -> HiredHand:
	var made := HiredHand.new()
	made.skill = how_good
	made.habit = how
	made._rng.seed = number
	return made


func drive(sim: RealPull) -> DriverControls:
	var late := int(lerpf(0.34, 0.12, skill) * PullSim.TICKS_PER_SECOND)
	_seen.append(sim.slip)
	if _seen.size() > late:
		_seen.pop_front()
	var slip := _seen[0]
	var going := (slip - _last) * PullSim.TICKS_PER_SECOND
	_last = slip
	if not habit.begins_with("gas"):
		# How far down the pedal should be: flat out while the tires bite, less as they start to
		# go or the nose climbs. Then tap the gas to stay near it.
		var foot := 1.0 - maxf(slip - lerpf(0.22, 0.13, skill), 0.0) * lerpf(5.0, 3.0, skill) - maxf(going, 0.0) * 0.4 * skill
		foot -= maxf(rad_to_deg(sim.pitch + sim.pitch_v * 0.35 * skill) - 10.5, 0.0) * 0.2
		_gas = sim.power < maxf(foot, 0.1) and slip < lerpf(0.45, 0.28, skill)
	if habit != "lazy" and not sim.lever_used and sim.tractor_x > 12.0 \
			and sim.engine_rpm() < lerpf(950.0, 1500.0, skill) and slip < 0.3:
		sim.pull_lever = true
	sim.steer = 0.0
	if habit not in ["straight", "gas"]:
		_next_look -= 1.0 / PullSim.TICKS_PER_SECOND
		if _next_look <= 0.0:
			_next_look = lerpf(1.2, 0.35, skill)
			_aim = _best_line(sim)
		var off := _aim - sim.lane - sim.yaw * 7.0
		sim.steer = 0.0 if absf(off) < 0.25 else signf(off)
	return DriverControls.make(1.0 if _gas or habit.begins_with("gas") else 0.0)


## Which way the dark clay lies, a little ahead.
func _best_line(sim: RealPull) -> float:
	var best := 0.0
	var most := -INF
	for step in 9:
		var across := -2.8 + step * 0.7
		var worth := -absf(across - sim.lane) * 0.5 + _rng.randfn(0.0, 1.2 * (1.0 - skill))
		for ahead: float in [4.0, 7.0, 10.0, 13.0]:
			for side: float in [-PullSim.WHEEL_X, PullSim.WHEEL_X]:
				worth += sim.track.quality_at(sim.tractor_x + ahead, across + side) \
						- sim.track.dug_at(sim.tractor_x + ahead, across + side)
		if worth > most:
			most = worth
			best = across
	return best
