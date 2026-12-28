class_name RiskSim
extends ArcadeSim
## Version 3. The prize grows faster with every foot, and so does the heat. Money bags land
## on the sled and make it heavier. Water cools the engine. Let go of the gas until the sled
## stops and the money is yours. Blow the engine and it is all gone.

const FULL_FEET := 300.0

var pot := 0.0
## 0 is cold. The bar on screen ends at 100, but the engine picks its own moment near it.
var heat := 15.0
var limit := 100.0
## How long before that it starts banging, in points of heat. It is never the same twice.
var warning := 16.0
var bags := 0
var blown := false
var banked := false
## Counts down between bangs.
var _next_bang := 0.0


func _init(tuning: Tuning, number: int) -> void:
	super(tuning, number)
	pull = 8.6
	top = 8.0
	_top_speed = top
	limit = rng.randf_range(88.0, 108.0)
	warning = rng.randf_range(7.0, 24.0)
	_place_items()


func sled_drag() -> float:
	return 1.5 + 4.6 * pow(tractor_x / 91.0, 1.3) + 0.28 * bags


func knocking() -> bool:
	return heat > limit - warning


func _place_items() -> void:
	var x := 14.0
	var step_number := 0
	while x < FULL_FEET / FEET - 3.0:
		# Money and water are never on the same side.
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var rich := step_number % 3 == 2
		add_item("jackpot" if rich else "cash", x, side * rng.randf_range(2.0, 3.6), 0.55)
		if step_number % 2 == 1 or rich:
			add_item("water", x + rng.randf_range(-1.0, 1.0), -side * rng.randf_range(2.0, 3.6), 0.5)
		if rng.randf() < 0.75:
			add_item("bales", x + rng.randf_range(4.0, 5.5), rng.randf_range(-2.6, 2.6), 1.3)
		step_number += 1
		x += rng.randf_range(9.5, 12.0)


func _rules(dt: float) -> void:
	var feet := distance_feet()
	pot += tractor_v * FEET * dt * (1.0 + feet * 0.12)
	# Heat climbs with load, and most of all when the engine is dragged down slow.
	var work := 5.2 + 5.6 * box_progress() + 0.8 * bags
	var straining := 1.0 + 1.3 * clampf(1.0 - tractor_v / 5.0, 0.0, 1.0)
	heat = maxf(heat + (work * straining * power - 13.0 * (1.0 - power)) * dt, 0.0)
	if knocking():
		_next_bang -= dt
		if _next_bang <= 0.0:
			_next_bang = lerpf(0.16, 0.5, clampf((limit - heat) / 24.0, 0.0, 1.0))
			tell("bang")
	if heat >= limit:
		blown = true
		tell("blown")
		end(Ending.SPUN_OUT)
	elif feet >= FULL_FEET:
		pot *= 2.0
		tell("double", {"words": "FULL PULL! MONEY DOUBLED"})
		end(Ending.FULL_PULL)


func _touch(item: Dictionary) -> void:
	match item.kind:
		"cash", "jackpot":
			var worth := maxf(100.0, pot * (0.6 if item.kind == "jackpot" else 0.2))
			pot += worth
			bags += 2 if item.kind == "jackpot" else 1
			lurch = 1.0
			tell("cash", {"item": item, "words": "+$%d" % worth})
		"water":
			heat = maxf(heat - 24.0, 0.0)
			tell("water", {"item": item, "words": "COOLED"})
		"bales":
			tractor_v *= 0.62
			heat += 6.0
			tell("bales", {"item": item})


func _ended() -> void:
	banked = not blown
	if banked:
		# The crowd likes a driver who gets out with the money.
		ending = Ending.FULL_PULL
		tell("banked")
	else:
		pot = 0.0
