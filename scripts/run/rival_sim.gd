class_name RivalSim
extends ArcadeSim
## The rival in one pull. It keeps close to the player, rams when it can, and stops at its
## own mark unless it is wrecked first.
##
## What makes one rival different from the next is a RivalHabit, named in RunRivals.

enum Plan { DRIVE, WIND_UP, CHARGE }

const WIND_UP := 0.5
const CHARGE := 0.6

var player: RunSim
var health := 4.0
var full_health := 4.0
var plan := Plan.DRIVE
## Reached its mark, or wrecked. It takes no more part.
var out := false
var wrecked := false
var stunned := 0.0
var habit: RivalHabit
## 1 is an ordinary tractor.
var size := 1.0
## Seconds between attacks, and how well it steers, 0 to 1.
var wait := 2.5
var aim := 0.7
## Feet, and how fast it likes to go when nobody is near.
var own_mark := 100.0
var cruise := 6.0

var _plan_left := 0.0
var _next_attack := 2.2
var _charge_to := 0.0


func _init(tuning: Tuning, number: int, pull_data: Dictionary, against: RunSim) -> void:
	super(tuning, number)
	player = against
	pull = 6.0
	top = 12.0
	_top_speed = top
	lane = -2.3
	sled_lane = lane
	own_mark = pull_data.mark
	cruise = pull_data.get("cruise", 6.0)
	wait = pull_data.get("wait", 2.5)
	aim = pull_data.get("aim", 0.7)
	full_health = pull_data.get("health", 4.0)
	health = full_health
	size = pull_data.get("size", 1.0)
	habit = RivalHabit.make(pull_data.get("trick", ""))
	for item in player.items:
		add_item(item.kind, item.x, item.lane, item.half)


## One tick. The player's side calls it.
func drive(dt: float) -> void:
	if phase == Phase.PULLING:
		_think(dt)
	step(DriverControls.make(1.0))


func wreck() -> void:
	wrecked = true
	out = true
	end(Ending.SPUN_OUT)


func landed_hit() -> void:
	plan = Plan.DRIVE


func _rules(dt: float) -> void:
	stopped_for = 0.0
	stunned = maxf(stunned - dt, 0.0)
	if distance_feet() >= own_mark - 0.5:
		out = true
		player.tell("rival_done", {})
		end(Ending.BOGGED_DOWN)


## It drives by speed instead of by pull, so it stays a match for any tractor the player builds.
func _drive(dt: float) -> void:
	if phase == Phase.READY:
		return
	var wanted := 0.0
	if phase == Phase.PULLING:
		wanted = lerpf(cruise, player.tractor_v, 0.6) if player.phase == Phase.PULLING else cruise
		wanted += clampf((player.lead() + habit.likes_lead()) * 0.5, -1.8, 4.0)
		# The sled wins in the end, right at the mark.
		wanted = minf(wanted, 1.0 + (own_mark / FEET + SLACK - tractor_x) * 0.9)
		if stunned > 0.0:
			wanted *= 0.35
	tractor_v = move_toward(tractor_v, maxf(wanted, 0.0), (5.0 if wanted > tractor_v else 7.0) * dt)
	tractor_x += tractor_v * dt
	slip = 0.4 if phase == Phase.PULLING else 0.0


func _touch(item: Dictionary) -> void:
	if habit.touches(self, item):
		return
	match item.kind:
		"mud", "bales", "car":
			tractor_v *= 0.6
			player.tell("rival_bump", {"kind": item.kind})


func _think(dt: float) -> void:
	_plan_left -= dt
	_next_attack -= dt
	habit.step(self, dt)
	var side := signf(player.lane - lane)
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
				tractor_v *= 0.75
				shove = _charge_to * 2.0
				plan = Plan.DRIVE
				player.tell("missed", {"words": "THEY MISSED!"})
			return
	if near() and _next_attack <= 0.0 and player.phase == Phase.PULLING:
		_next_attack = wait * rng.randf_range(0.8, 1.3)
		plan = Plan.WIND_UP
		_plan_left = WIND_UP
		player.tell("warning")
		return
	steer = clampf((_wanted_lane() - lane) * 0.9, -aim, aim)


func near() -> bool:
	return absf(player.lead()) < 3.0 and absf(player.lane - lane) < 5.5


func _wanted_lane() -> float:
	var wanted := habit.wants_lane(self, lane)
	for item in items:
		if not item.gone and item.kind in ["bales", "mud", "car"] and item.x > tractor_x \
				and item.x < tractor_x + 11.0 and absf(item.lane - wanted) < 2.5:
			wanted = item.lane + (2.7 if item.lane < 0.0 else -2.7)
	return wanted
