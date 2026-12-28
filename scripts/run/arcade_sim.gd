class_name ArcadeSim
extends PullSim
## The shared driving of the player and the rival: hold the gas and steer around a wide
## track while the sled gets heavier. RunSim and RivalSim add their rules in _rules() and
## _touch(). It keeps the names PullSim uses, so the same tractor, sled and sounds show it.

## How far to each side the tractor can drive, in metres from the middle.
const HALF_FIELD := 4.4
## The front bumper, ahead of the rear axle.
const REACH := 2.9
const HALF_WIDTH := 1.15
const SLACK := 0.35
const STALL_SPEED := 0.7
const STALL_SECONDS := 0.35

## -1 is left, 1 is right. Set it before each step().
var steer := 0.0
var lane := 0.0
var lane_v := 0.0
## Sideways speed from being hit. It fades quickly.
var shove := 0.0
var yaw := 0.0
var sled_lane := 0.0
## How fast it moves sideways at full steering, in metres each second.
var steer_speed := 6.5
## How hard the engine pulls and how fast it can go.
var pull := 3.0
var top := 6.0
## Things on the track: {kind, x, lane, half (width), gone}.
var items: Array[Dictionary] = []
## What just happened, for the sounds and effects: {what, ...}. The view empties it.
var events: Array[Dictionary] = []
var crashed := false
var rng := RandomNumberGenerator.new()

var _edge_wait := 0.0
var _final_feet := 0.0


func _init(tuning: Tuning, number := 1) -> void:
	super(tuning)
	rng.seed = number * 7919
	track = Track.new(tuning, true)


func step(controls: DriverControls) -> void:
	var dt := 1.0 / TICKS_PER_SECOND
	throttle = controls.throttle if phase != Phase.DONE else 0.0
	if phase == Phase.READY and throttle > 0.0:
		phase = Phase.PULLING
		tell("go")
	bar_hit = maxf(bar_hit - dt / FADE, 0.0)
	nose_hit = maxf(nose_hit - dt / FADE, 0.0)
	chain_snap = maxf(chain_snap - dt / FADE, 0.0)
	lurch = maxf(lurch - dt / FADE, 0.0)
	_edge_wait = maxf(_edge_wait - dt, 0.0)
	power = lerpf(power, throttle, dt / 0.1)
	push = lerpf(push, power, dt / 0.3)
	if phase == Phase.PULLING:
		_rules(dt)
		_check_items()
	_drive(dt)
	_slide(dt)
	_tip(dt)
	_follow_with_sled(dt)
	_run_engine(dt)
	_bounce_springs(0.0, dt)
	if phase == Phase.PULLING:
		if slip > 0.1:
			for side: float in [-WHEEL_X, WHEEL_X]:
				track.dig(tractor_x, clampf(lane + side, -3.9, 3.9), 0.5 * slip * dt)
		stopped_for = stopped_for + dt if tractor_v < STALL_SPEED and tractor_x > 1.0 else 0.0
		if stopped_for > STALL_SECONDS:
			end(Ending.BOGGED_DOWN)
	tick += 1


func tell(what: String, more := {}) -> void:
	more["what"] = what
	events.append(more)


func end(how: Ending) -> void:
	if phase != Phase.DONE:
		_final_feet = sled_x * FEET
		_finish(how)
		_ended()


func distance_feet() -> float:
	# Rolling to a stop after the end does not count.
	return _final_feet if phase == Phase.DONE else sled_x * FEET


func box_shown() -> float:
	return box_progress()


## How hard the sled holds back here, as a loss of speed each second.
func sled_drag() -> float:
	return 1.0 + 9.0 * pow(tractor_x / 91.0, 1.5)


# --- What each driver changes ---

func _rules(_dt: float) -> void:
	pass


func _touch(_item: Dictionary) -> void:
	pass


func _ended() -> void:
	pass


func _grip() -> float:
	return 1.0


## How well it steers now, 0 to 1.
func _bite() -> float:
	return 1.0


## Sideways speed the driver did not ask for.
func _wander() -> float:
	return 0.0


## The nose. Here it only shows how hard the tractor is working.
func _tip(dt: float) -> void:
	var wanted := 0.03 + 0.15 * power * clampf(1.2 - tractor_v / top, 0.2, 1.0)
	if phase != Phase.PULLING:
		wanted = 0.0
	pitch_v += ((wanted - pitch) * 60.0 - pitch_v * 7.0) * dt
	pitch = maxf(pitch + pitch_v * dt, 0.0)


# --- Shared motion ---

func _drive(dt: float) -> void:
	if phase == Phase.READY:
		return
	var gain := pull * push * _grip() * clampf((top - tractor_v) / (top * 0.3), 0.0, 1.0)
	var drag := sled_drag() + (6.0 if phase == Phase.DONE else 0.0)
	tractor_v = move_toward(tractor_v + gain * dt, 0.0, drag * dt)
	tractor_x += tractor_v * dt
	slip = clampf(power * (1.15 - tractor_v / top) * minf(pull / 8.0, 1.0), 0.0, 1.0) if phase == Phase.PULLING else 0.0


func _slide(dt: float) -> void:
	var wanted := steer * steer_speed * _bite() * clampf(tractor_v / 3.0, 0.0, 1.0)
	if phase == Phase.DONE:
		wanted = 0.0
	lane_v = lerpf(lane_v, wanted, dt / 0.12)
	shove *= exp(-4.5 * dt)
	var aside := lane_v + shove + _wander()
	lane += aside * dt
	if absf(lane) > HALF_FIELD:
		var side := signf(lane)
		lane = side * HALF_FIELD
		if aside * side > 0.8 and _edge_wait <= 0.0:
			_edge_wait = 0.5
			tractor_v *= 0.8
			shove = -side * 3.0
			tell("edge", {"side": side})
	yaw = lerpf(yaw, clampf(atan2(lane_v * 0.7 + shove, maxf(tractor_v, 4.0)), -0.7, 0.7), dt / 0.09)


func _follow_with_sled(dt: float) -> void:
	var was := chain_force
	var taut := tractor_x - sled_x >= SLACK
	chain_force = 1.0 if taut else 0.0
	if taut:
		if was == 0.0 and tractor_v > 0.2:
			chain_snap = 1.0
		sled_x = tractor_x - SLACK
		sled_v = tractor_v
	sled_lane = lerpf(sled_lane, lane, clampf(sled_v * dt / 4.0, 0.0, 1.0))


func _check_items() -> void:
	var front := tractor_x + REACH
	for item in items:
		if item.gone or item.x > front or item.x < tractor_x - 0.6:
			continue
		if absf(item.lane - lane) < item.half + HALF_WIDTH:
			item.gone = true
			_touch(item)


func add_item(kind: String, x: float, across: float, half: float) -> void:
	items.append({"kind": kind, "x": x, "lane": across, "half": half, "gone": false})
