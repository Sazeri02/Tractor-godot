class_name FightSim
extends ArcadeSim
## Version 2. A race to the line against a rival who can be hit, and who hits back.
##
## A hit on the other tractor's back wheel throws it off, so whoever is just behind has the
## better weapon. The packed strip pulls harder, changes sides, and only fits one.

const FINISH_FEET := 300.0
const RIVALS: Array[Dictionary] = [
	{"name": "RUSTY NAIL", "pull": 0.93, "wait": 2.6, "aim": 0.6, "color": Color("9a6a3a")},
	{"name": "GREEN MACHINE", "pull": 0.99, "wait": 1.9, "aim": 0.8, "color": Color("3f8a3c")},
	{"name": "BIG BERTHA", "pull": 1.09, "wait": 1.2, "aim": 1.0, "color": Color("5a3d8f")},
]
const STRIP_HALF := 1.5
const STRIP_BONUS := 1.22
const TOUCH_WIDTH := 2.35
const SLED_WIDTH := 2.7
const TOUCH_LENGTH := 3.4
const WIND_UP := 0.5
const CHARGE := 0.6

enum Plan { DRIVE, WIND_UP, CHARGE }

var other: FightSim
var is_rival := false
var won := false
var plan := Plan.DRIVE
var hits := 0
## Seconds left until the wheels bite again after being spun.
var stunned := 0.0
## Each stretch of packed dirt: {from, to, lane}.
var strips: Array[Dictionary] = []

var _rival := {}
var _strength := 1.0
var _plan_left := 0.0
var _next_attack := 2.4
var _touch_wait := 0.0
var _charge_to := 0.0


## Makes the player's side. The rival is in `other`.
func _init(tuning: Tuning, number: int, rival: int, driven_by_rival := false) -> void:
	super(tuning, number)
	pull = 8.4
	top = 6.9
	_top_speed = top
	is_rival = driven_by_rival
	_rival = RIVALS[rival]
	lane = -2.3 if is_rival else 2.3
	sled_lane = lane
	_place_items()
	if is_rival:
		_strength = _rival.pull
	else:
		other = FightSim.new(tuning, number, rival, true)
		other.other = self


## The two hold each other, so let go when the run is over.
func release() -> void:
	if other:
		other.other = null
		other = null


func sled_drag() -> float:
	return 1.2 + 4.2 * pow(tractor_x / 91.0, 1.4)


## How far ahead of the other this one is, in metres.
func lead() -> float:
	return tractor_x - other.tractor_x


func strip_at(x: float) -> Dictionary:
	for strip in strips:
		if x >= strip.from and x < strip.to:
			return strip
	return {}


func on_strip() -> bool:
	var strip := strip_at(tractor_x)
	return not strip.is_empty() and absf(lane - strip.lane) < STRIP_HALF


func _place_items() -> void:
	var x := 9.0
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var middle := false
	while x < FINISH_FEET / FEET:
		var length := rng.randf_range(12.0, 16.0)
		var across := 0.0 if middle else side * 2.8
		strips.append({"from": x, "to": x + length - 1.5, "lane": across})
		if not middle:
			side = -side
		middle = rng.randf() < 0.35 and not middle
		# Mud beside the strip, to dodge or to shove someone into.
		if x > 12.0:
			add_item("mud", x + length * rng.randf_range(0.3, 0.7), -signf(across) * rng.randf_range(1.6, 3.2)
					if across != 0.0 else (3.2 if rng.randf() < 0.5 else -3.2), 1.0)
		x += length


func _grip() -> float:
	var grip := _strength * (STRIP_BONUS if on_strip() else 1.0)
	if stunned > 0.0:
		grip *= 0.35
	# The one behind drives in packed tracks, so nobody gets away for good.
	if other:
		grip *= 1.0 + 0.4 * clampf(-lead() / 8.0, -0.8, 1.0)
	return grip


## Steps both tractors. Call it on the player's side only.
func step(controls: DriverControls) -> void:
	if not is_rival and other:
		other._think(1.0 / TICKS_PER_SECOND)
		var gas := DriverControls.make(1.0 if phase != Phase.READY or controls.throttle > 0.0 else 0.0)
		other.step(gas)
	super(controls)
	if not is_rival and other and phase == Phase.PULLING:
		_collide(1.0 / TICKS_PER_SECOND)
		_part_sleds()
		if maxf(distance_feet(), other.distance_feet()) >= FINISH_FEET:
			won = distance_feet() >= other.distance_feet()
			other.end(Ending.FULL_PULL)
			tell("won" if won else "lost")
			end(Ending.FULL_PULL if won else Ending.BOGGED_DOWN)


## A stalled tractor in a fight just keeps grinding, so nobody drops out.
func _rules(dt: float) -> void:
	stopped_for = 0.0
	stunned = maxf(stunned - dt, 0.0)


func _touch(item: Dictionary) -> void:
	if item.kind == "mud":
		tractor_v *= 0.55
		tell("mud", {"item": item, "words": "" if is_rival else "MUD!"})


# --- Hits ---

func _collide(dt: float) -> void:
	_touch_wait = maxf(_touch_wait - dt, 0.0)
	var aside := lane - other.lane
	var ahead := lead()
	if absf(aside) >= TOUCH_WIDTH:
		return
	var side := 1.0 if aside >= 0.0 else -1.0
	if absf(ahead) > TOUCH_LENGTH:
		_rub_sled(side)
		return
	# Never inside each other.
	var overlap := (TOUCH_WIDTH - absf(aside)) / 2.0
	lane = clampf(lane + side * overlap, -HALF_FIELD, HALF_FIELD)
	other.lane = clampf(other.lane - side * overlap, -HALF_FIELD, HALF_FIELD)
	if _touch_wait > 0.0:
		return
	# Speed toward each other. Whoever brings more of it did the hitting.
	var mine := -(lane_v + shove) * side
	var theirs := (other.lane_v + other.shove) * side
	if mine + theirs < 1.5:
		return
	_touch_wait = 0.8
	var i_hit := mine >= theirs
	var hitter: FightSim = self if i_hit else other
	var victim: FightSim = other if i_hit else self
	var away := -side if i_hit else side
	var behind := victim.tractor_x - hitter.tractor_x
	var force := clampf((mine + theirs) / 6.0, 0.4, 1.3)
	# From behind, the front wheel catches the other's back wheel.
	var hooked := behind > 0.3
	victim.tractor_v *= 1.0 - (0.55 if hooked else 0.18) * force
	victim.shove = away * (8.0 if hooked else 5.5) * force
	victim.yaw += away * (0.6 if hooked else 0.2)
	hitter.tractor_v *= 0.98 if hooked else 0.92
	hitter.shove = -away * 2.0
	if hooked:
		victim.stunned = 0.7 * force
	hitter.hits += 1
	hitter.plan = Plan.DRIVE
	victim.plan = Plan.DRIVE
	nose_hit = 0.6
	tell("hit", {"mine": i_hit, "hooked": hooked, "side": -side,
			"words": ("SPUN THEM!" if i_hit else "THEY SPUN YOU!") if hooked else ""})


## The sleds slide along each other too.
func _part_sleds() -> void:
	var gap := sled_lane - other.sled_lane
	if absf(gap) < SLED_WIDTH and absf(lead()) < SledView.LENGTH:
		var apart := (SLED_WIDTH - absf(gap)) / 2.0 * (1.0 if lane >= other.lane else -1.0)
		sled_lane += apart
		other.sled_lane -= apart


## Driving into the side of the other's sled just bounces off.
func _rub_sled(side: float) -> void:
	var back: FightSim = self if lead() < 0.0 else other
	if absf(lead()) > 2.3 + SledView.LENGTH + 2.0 or _touch_wait > 0.0:
		return
	var front := back.other
	var gap := back.lane - front.sled_lane
	if absf(gap) < 2.1:
		back.shove = 4.5 * (1.0 if gap >= 0.0 else -1.0)
		back.tractor_v *= 0.93
		_touch_wait = 0.3
		tell("rub", {"mine": back == self})


# --- The rival's driver ---

func _think(dt: float) -> void:
	if phase != Phase.PULLING:
		steer = 0.0
		return
	_plan_left -= dt
	_next_attack -= dt
	var side := signf(other.lane - lane)
	var near := absf(lead()) < 3.0 and absf(other.lane - lane) < 5.5
	match plan:
		Plan.WIND_UP:
			# It swings away first. That is the warning.
			steer = -side * 0.55
			if _plan_left <= 0.0:
				plan = Plan.CHARGE
				_plan_left = CHARGE
				_charge_to = side
			return
		Plan.CHARGE:
			steer = _charge_to * 1.25
			if _plan_left <= 0.0:
				# A miss carries it wide and costs speed.
				tractor_v *= 0.8
				shove = _charge_to * 2.0
				plan = Plan.DRIVE
				other.tell("missed", {"words": "THEY MISSED!"})
			return
	if near and _next_attack <= 0.0:
		_next_attack = _rival.wait * rng.randf_range(0.8, 1.3)
		plan = Plan.WIND_UP
		_plan_left = WIND_UP
		other.tell("warning")
		return
	steer = clampf((_wanted_lane() - lane) * 0.9, -_rival.aim, _rival.aim)


func _wanted_lane() -> float:
	var strip := strip_at(tractor_x + 5.0)
	var wanted: float = strip.lane if not strip.is_empty() else lane
	for item in items:
		if not item.gone and item.x > tractor_x and item.x < tractor_x + 11.0 and absf(item.lane - wanted) < 2.4:
			wanted = item.lane + (2.6 if item.lane < 0.0 else -2.6)
	return wanted
