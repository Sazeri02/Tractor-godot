class_name MonsterSim
extends ArcadeSim
## Version 1. Five pulls, and after each one a much bigger engine goes on. More power lifts
## the nose faster, drags the tractor sideways and, held too long, throws it over backwards.
##
## Nose down it steers. Nose up it crushes cars. That is the choice all the way along.

const ENGINES: Array[Dictionary] = [
	{"name": "OLD FARM MOTOR", "horses": "40 HP", "pull": 3.3, "top": 9.5, "lift": 2.1, "wild": 0.0},
	{"name": "BLOWN V8", "horses": "900 HP", "pull": 6.4, "top": 9.0, "lift": 3.9, "wild": 0.7},
	{"name": "TWIN V8", "horses": "2,500 HP", "pull": 10.8, "top": 12.0, "lift": 5.0, "wild": 1.3},
	{"name": "FOUR V8s", "horses": "6,000 HP", "pull": 17.0, "top": 15.5, "lift": 6.3, "wild": 2.0},
	{"name": "TWO JET ENGINES", "horses": "12,000 HP", "pull": 32.0, "top": 21.0, "lift": 7.6, "wild": 2.8},
]
## Weight pulling the nose down. It fades to nothing at the tipping point.
const FALL := 3.6
const TIPPING := 0.95
const CRUSH_NOSE := 0.16
const CAR_BONUS := 25
## Where the wall of bales closes the track, in feet.
const WALL_FEET := 300.0

var level := 0
var bonus := 0
var flipped := false

var _engine: Dictionary
var _gust := 0.0
var _next_gust := 1.2
var _gust_left := 0.0


func _init(tuning: Tuning, number: int, engine: int) -> void:
	super(tuning, number)
	level = engine
	_engine = ENGINES[engine]
	pull = _engine.pull
	top = _engine.top
	_top_speed = top
	max_pitch = 0.7
	_place_items()


## Nearly nothing at first, then a wall. A slow crawl to a stop is no fun.
func sled_drag() -> float:
	return 0.4 + 16.0 * pow(tractor_x / 91.0, 2.2)


func score() -> int:
	return roundi(distance_feet()) + bonus


func _place_items() -> void:
	# Faster engines need more room to react.
	var x := 12.0
	var last := 0.0
	while x < WALL_FEET / FEET - 4.0:
		var car := rng.randf() < 0.55
		var across := clampf(rng.randf_range(-3.4, 3.4), -3.4, 3.4)
		if absf(across - last) < 1.0:
			across = clampf(last + 2.4 * (1.0 if last < 0.0 else -1.0), -3.4, 3.4)
		add_item("car" if car else "bales", x, across, 0.95 if car else 1.3)
		last = across
		x += rng.randf_range(0.8, 1.2) * (5.5 + top * 0.62)
	add_item("wall", WALL_FEET / FEET, 0.0, 99.0)


func _rules(dt: float) -> void:
	_next_gust -= dt
	_gust_left -= dt
	if _next_gust <= 0.0:
		_gust = (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.6, 1.0)
		_gust_left = rng.randf_range(0.5, 0.9)
		_next_gust = rng.randf_range(1.0, 1.8)
	if flipped or tractor_x > 114.0:
		end(Ending.SPUN_OUT if flipped else Ending.FULL_PULL)


func _wander() -> float:
	if phase != Phase.PULLING or _gust_left <= 0.0:
		return 0.0
	return _gust * _engine.wild * power


func _bite() -> float:
	return 1.0 - 0.7 * clampf(pitch / 0.45, 0.0, 1.0)


func _grip() -> float:
	return 0.78 + 0.22 * clampf(pitch / 0.3, 0.0, 1.0)


func _tip(dt: float) -> void:
	if flipped:
		# Over it goes, and it lands on its back against the sled.
		pitch_v = minf(pitch_v + 9.0 * dt, 5.0)
		pitch += pitch_v * dt
		if pitch >= 2.05:
			if pitch_v > 0.6:
				nose_hit = 1.0
				tell("landed")
			pitch = 2.05
			pitch_v = 0.0
		return
	var holding := FALL * clampf(cos(pitch * PI / 2.0 / TIPPING), 0.0, 1.0)
	var lift: float = _engine.lift * (0.75 * power + 0.25 * push) if phase == Phase.PULLING else 0.0
	pitch_v += (lift - holding - 2.2 * pitch_v) * dt
	pitch += pitch_v * dt
	if pitch <= 0.0:
		if pitch_v < -0.5:
			nose_hit = clampf(-pitch_v / 1.6, 0.2, 1.0)
		pitch = 0.0
		pitch_v = 0.0
	elif pitch > TIPPING and phase == Phase.PULLING:
		flipped = true
		pitch_v = maxf(pitch_v, 1.4)
		tell("flip")


func _touch(item: Dictionary) -> void:
	var small := 1.0 - level / 4.0
	match item.kind:
		"car":
			if pitch > CRUSH_NOSE:
				bonus += CAR_BONUS
				pitch_v -= 0.5
				lurch = 1.0
				tell("crush", {"item": item, "words": "CRUNCH! +%d ft" % CAR_BONUS})
			else:
				tractor_v *= lerpf(0.72, 0.4, small)
				shove = 4.0 * (1.0 if lane > item.lane else -1.0)
				nose_hit = 1.0
				tell("crash", {"item": item, "words": "NOSE WAS DOWN"})
		"bales":
			tractor_v *= lerpf(0.9, 0.6, small)
			pitch_v += lerpf(0.9, 0.3, small)
			tell("bales", {"item": item})
		"wall":
			tractor_v *= 0.85
			tell("wall", {"item": item, "words": "THROUGH THE WALL!"})
