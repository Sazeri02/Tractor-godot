class_name Parts
extends RefCounted
## All the wild parts there are. all() makes fresh ones for a new run.


static func all() -> Array[Part]:
	return [BlownV8.new(), Jets.new(), Plow.new(), StrawBurner.new(), WaterTank.new(), BoomStarter.new(), HotMoney.new()]


class BlownV8:
	extends Part

	func _init() -> void:
		id = "v8"
		title = "BLOWN V8"
		gives = "Pulls 45% harder."
		costs = "Gas lifts the nose. Lift it over cars, but do not tip."
		look = "v8"

	func fit(sim: RunSim) -> void:
		sim.pull *= 1.45
		sim.top += 2.0
		sim.lift = maxf(sim.lift + 0.9, 4.3)


class Jets:
	extends Part

	## Seconds of gas without letting go.
	var held := 0.0

	func _init() -> void:
		id = "jets"
		title = "JET ENGINES"
		gives = "Hold the gas 2 seconds and the jets light."
		costs = "Burning jets heat the engine fast."
		look = "jets"

	func fit(sim: RunSim) -> void:
		held = 0.0
		sim.top += 5.0

	func step(sim: RunSim, dt: float) -> void:
		if sim.throttle < 0.5:
			held = 0.0
			return
		var was := held
		held += dt
		if held > 2.0:
			if was <= 2.0:
				sim.tell("jets", {"words": "JETS!"})
			sim.boost = maxf(sim.boost, sim.pull * 0.9)
			sim.add_heat(4.0 * dt)


class Plow:
	extends Part

	func _init() -> void:
		id = "plow"
		title = "SPIKED PLOW"
		gives = "Ram twice as hard. Bales no longer slow you."
		costs = "Heavy: steers slower."
		look = "plow"

	func fit(sim: RunSim) -> void:
		sim.ram *= 2.0
		sim.bale_loss = 0.0
		sim.car_loss *= 0.6
		sim.steer_speed *= 0.8


class StrawBurner:
	extends Part

	func _init() -> void:
		id = "straw"
		title = "STRAW BURNER"
		gives = "Smashed bales cool the engine and push you on."
		costs = "Water cools half as much."
		look = "burner"

	func fit(sim: RunSim) -> void:
		sim.water_cools *= 0.5

	func happened(sim: RunSim, what: String, _event: Dictionary) -> void:
		if what == "bales":
			sim.add_heat(-20.0)
			sim.boost += 5.0


class WaterTank:
	extends Part

	func _init() -> void:
		id = "tank"
		title = "BIG RADIATOR"
		gives = "Cools twice as fast when you let off."
		costs = "10% less pull."
		look = "tank"

	func fit(sim: RunSim) -> void:
		sim.cooling *= 2.0
		sim.pull *= 0.9


class BoomStarter:
	extends Part

	var used := false

	func _init() -> void:
		id = "boom"
		title = "BOOM STARTER"
		gives = "The first blow-up each pull throws you forward instead."
		costs = "The engine runs 15% hotter."
		look = "boom"

	func fit(sim: RunSim) -> void:
		used = false
		sim.heating *= 1.15

	func saves(sim: RunSim) -> bool:
		if used:
			return false
		used = true
		sim.heat = 45.0
		sim.boost += 26.0
		sim.tell("boom_start", {"words": "KABOOM! STILL GOING"})
		return true


class HotMoney:
	extends Part

	func _init() -> void:
		id = "hot"
		title = "HOT MONEY"
		gives = "All money counts three times while the engine bangs."
		costs = "Half pay when it is cold."
		look = "gold"

	func step(sim: RunSim, _dt: float) -> void:
		var times := 3.0 if sim.knocking() else (0.5 if sim.heat < 50.0 else 1.0)
		sim.foot_pay = times
		sim.bag_pay = times
