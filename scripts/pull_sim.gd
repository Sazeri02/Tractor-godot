class_name PullSim
extends RefCounted
## The physics of one pull, with no graphics and no Godot nodes.
##
## The whole game is one balancing act. Gas lifts the nose and letting go drops it. The
## higher the nose, the more weight sits on the rear tires and the harder they pull. Too
## high and the wheelie bars slam into the dirt, which costs speed. Too low and the wheels
## spin. Ridges, holes, soft patches and the lurching sled keep moving the nose.
##
## It moves forward only through step(), always by the same slice of time, and uses no
## randomness. The same inputs therefore always give the same run, and get_state() /
## set_state() can jump to any moment. Rewind and the ghost build on those two facts.
##
## x runs along the track in metres, forces are in newtons, and pitch is in radians.
##
## Every pull builds to its last ten feet: the stretch before the sled stops the tractor,
## wherever that is. last_ten says when that has begun, and tension how close the end is.

enum Phase { READY, PULLING, DONE }
enum Ending { NONE, FULL_PULL, SPUN_OUT, BOGGED_DOWN }

const TICKS_PER_SECOND := 120
const SUBSTEPS := 2
const DT := 1.0 / (TICKS_PER_SECOND * SUBSTEPS)
const G := 9.81
const RPM := 60.0 / TAU
const FEET := 3.28084
const KG_PER_LB := 0.4536
const WHEELBASE := 2.4
const WHEEL_RADIUS := 0.8
## Half the distance between the rear wheels.
const WHEEL_X := 0.85
const NORMAL_PRESSURE := 12.0
const NORMAL_BALLAST := 200.0
const CHAIN_STIFFNESS := 420000.0
const CHAIN_DAMPING := 26000.0
const STOPPED_SPEED := 0.05
const STOPPED_SECONDS := 0.6
const TEN_FEET := 10.0 / FEET
## The last ten feet end again if the tractor pulls this far clear, in metres.
const PULLED_CLEAR := 8.0
## The last ten feet can only begin after the sled has moved this far, in metres.
const ROLLING_START := 12.0
## How long bar_hit, nose_hit, chain_snap and lurch take to fade, in seconds.
const FADE := 0.4
## The start pad is packed hard, so every pull gets away briskly.
const PAD_GRIP := 1.8
const PAD_LENGTH := 7.0
## The bars can touch the dirt this gently without it counting as a slam.
const SCRAPE := 0.2

# Everything that changes during a run. STATE lists what get_state() saves.
const STATE: PackedStringArray = [
	"tick", "phase", "ending", "tractor_x", "tractor_v", "sled_x", "sled_v", "engine_speed",
	"wheel_speed", "wheel_angle", "throttle", "power", "push", "pitch", "pitch_v", "slip", "chain_force",
	"stopped_for", "slowing", "last_ten", "tension", "bar_hit", "nose_hit", "chain_snap", "lurch",
	"scrub", "box_steps", "slams", "drops", "engine_load", "squat", "squat_v", "sled_dive", "sled_dive_v",
]
var tick := 0
var phase := Phase.READY
var ending := Ending.NONE
var tractor_x := 0.0
var tractor_v := 0.0
var sled_x := 0.0
var sled_v := 0.0
var engine_speed := 0.0
var wheel_speed := 0.0
var wheel_angle := 0.0
var throttle := 0.0
## What the engine really gives, 0 to 1. It follows the throttle a moment later.
var power := 0.0
## The same, but smoothed by the weight of everything that spins. This drives the wheels, so
## a quick tap or lift of the gas moves the nose long before it changes the speed.
var push := 0.0
## How far the nose is up, in radians. 0 is with the front wheels on the ground.
var pitch := 0.0
var pitch_v := 0.0
## How much the rear wheels spin, 0 to 1.
var slip := 0.0
var chain_force := 0.0
var stopped_for := 0.0
## How quickly the sled is slowing down, in metres per second each second, smoothed.
var slowing := 0.0
var last_ten := false
## 0 to 1 during the last ten feet. 1 is the very end.
var tension := 0.0
## These jump toward 1 and fade: the wheelie bars or the front wheels hitting the ground,
## the chain banging tight, and the weight box on the sled slipping forward a notch.
var bar_hit := 0.0
var nose_hit := 0.0
var chain_snap := 0.0
var lurch := 0.0
## Jumps up when the bars dig in and fades. The tires have lost their weight until then.
var scrub := 0.0
## Notches the weight box has moved.
var box_steps := 0
## How often the bars have slammed and the nose has come all the way down.
var slams := 0
var drops := 0
## How hard the engine is working, 0 to 1.
var engine_load := 0.0
## How far the rear tires are squashed and the sled's front is pushed down, in metres.
## Both bounce like springs. Only the picture uses them.
var squat := 0.0
var squat_v := 0.0
var sled_dive := 0.0
var sled_dive_v := 0.0

var track: Track
## The highest the nose can go before the bars hit.
var max_pitch: float

# Copies of the tuning numbers, read once because step() runs very often.
var _mass: float
var _lift: float
var _fall: float
var _fall_less: float
var _damping: float
var _lag: float
var _carry: float
var _bump_kick: float
var _hole_kick: float
var _lurch_kick: float
var _bar_cost: float
var _bounce: float
var _bar_drag: float
var _dig_time: float
var _low_grip: float
var _high_grip: float
var _best_nose: float
var _patch: float
var _pressure: float
var _rolling: float
var _force: float
var _watts: float
var _top_speed: float
var _dig_rate: float
var _dug_loss: float
var _sled_mass: float
var _skid_start: float
var _skid_end: float
var _load_curve: float
var _skid_mu: float
var _box_travel: float
var _notch: float
var _slack: float
var _full_pull: float
var _idle: float
var _max_speed: float
var _quality := 0.0
var _dug := 0.0


func _init(tuning: Tuning) -> void:
	var ballast := tuning.num("setup", "front_ballast_lb")
	var extra := ballast / NORMAL_BALLAST - 1.0
	_mass = tuning.num("tractor", "mass_kg") + ballast * KG_PER_LB
	max_pitch = deg_to_rad(tuning.num("nose", "bars_hit_at_degrees"))
	# Weight on the nose makes it lazier and lowers it, but takes some load off the rear tires.
	_lift = tuning.num("nose", "gas_lifts") * (1.0 - 0.1 * extra)
	_fall = tuning.num("nose", "weight_drops")
	_fall_less = tuning.num("nose", "lighter_when_high")
	_damping = tuning.num("nose", "damping")
	_lag = tuning.num("engine", "response_seconds")
	_carry = tuning.num("engine", "carry_seconds")
	_bump_kick = tuning.num("nose", "ridge_kick") * (1.0 - 0.15 * extra)
	_hole_kick = tuning.num("nose", "hole_kick") * (1.0 - 0.15 * extra)
	_lurch_kick = tuning.num("nose", "lurch_kick") * (1.0 - 0.15 * extra)
	_bar_cost = tuning.num("nose", "slam_costs") / tuning.num("upgrades", "wheelie_bars")
	_bounce = tuning.num("nose", "slam_bounce")
	_dig_time = tuning.num("nose", "slam_seconds") / tuning.num("upgrades", "wheelie_bars")
	_bar_drag = tuning.num("nose", "bar_drag") / tuning.num("upgrades", "wheelie_bars")
	var grip := tuning.num("tires", "grip") * tuning.num("upgrades", "tire_grip") * (1.0 - 0.04 * extra)
	_low_grip = grip * tuning.num("tires", "grip_with_nose_down")
	_high_grip = grip
	_best_nose = tuning.num("nose", "best_height")
	_patch = tuning.num("dirt", "patch_strength")
	_pressure = tuning.num("setup", "tire_pressure_psi")
	# Soft tires roll harder.
	_rolling = tuning.num("tires", "rolling_resistance") * sqrt(NORMAL_PRESSURE / _pressure)
	var engine := tuning.num("upgrades", "engine_power")
	_force = tuning.num("engine", "pull_newtons") * engine
	_watts = tuning.num("engine", "power_kw") * 1000.0 * engine
	_top_speed = tuning.num("engine", "top_speed_mps")
	_idle = tuning.num("engine", "idle_rpm") / RPM
	_max_speed = tuning.num("engine", "max_rpm") / RPM
	_dig_rate = tuning.num("dirt", "dig_rate")
	_dug_loss = tuning.num("dirt", "dug_grip_loss")
	_sled_mass = tuning.num("sled", "mass_kg")
	_box_travel = tuning.num("sled", "box_travel_m")
	_notch = tuning.num("sled", "notch_m")
	_skid_start = tuning.num("sled", "skid_load_start")
	_skid_end = tuning.num("sled", "skid_load_end")
	_load_curve = tuning.num("sled", "load_curve")
	_skid_mu = tuning.num("sled", "skid_friction")
	_slack = tuning.num("sled", "chain_slack_m")
	_full_pull = tuning.num("contest", "full_pull_feet") / FEET
	track = Track.new(tuning)
	engine_speed = _idle


## Advances the run by one tick.
func step(controls: DriverControls) -> void:
	var dt := 1.0 / TICKS_PER_SECOND
	throttle = controls.throttle
	if phase == Phase.READY and throttle > 0.0:
		phase = Phase.PULLING
	elif phase == Phase.DONE:
		throttle = 0.0
	bar_hit = maxf(bar_hit - dt / FADE, 0.0)
	nose_hit = maxf(nose_hit - dt / FADE, 0.0)
	chain_snap = maxf(chain_snap - dt / FADE, 0.0)
	lurch = maxf(lurch - dt / FADE, 0.0)
	scrub = maxf(scrub - dt / _dig_time, 0.0)
	_quality = (track.quality_at(tractor_x, -WHEEL_X) + track.quality_at(tractor_x, WHEEL_X)) / 2.0
	_dug = (track.dug_at(tractor_x, -WHEEL_X) + track.dug_at(tractor_x, WHEEL_X)) / 2.0
	var old_sled_v := sled_v
	for i in SUBSTEPS:
		_substep()
	_move_box()
	if phase == Phase.PULLING and slip > 0.15:
		var amount := _dig_rate * slip * dt
		track.dig(tractor_x, -WHEEL_X, amount)
		track.dig(tractor_x, WHEEL_X, amount)
	_run_engine(dt)
	_bounce_springs((old_sled_v - sled_v) / dt, dt)
	tick += 1
	slowing = lerpf(slowing, (old_sled_v - sled_v) / dt, dt / 0.35)
	if phase == Phase.PULLING:
		_watch_last_ten(dt)
		_check_ending()


func _substep() -> void:
	power = lerpf(power, throttle, DT / _lag)
	push = lerpf(push, power, DT / _carry)

	# --- What the engine asks for and what the tires can hold ---
	var gas := 1.0 - (1.0 - push) * (1.0 - push)
	var speed_left := clampf((_top_speed - tractor_v) / 1.5, 0.0, 1.0)
	var wanted := gas * minf(_force, _watts / maxf(tractor_v, 1.0)) * speed_left
	var share := pow(clampf(pitch / (max_pitch * _best_nose), 0.0, 1.0), 1.4)
	var hold := _mass * G * lerpf(_low_grip, _high_grip, share) * (1.0 + _patch * _quality) \
			* (1.0 - _dug_loss * _dug) * _pressure_grip(_quality) * (1.0 - 0.8 * scrub) \
			* lerpf(PAD_GRIP, 1.0, clampf(tractor_x / PAD_LENGTH, 0.0, 1.0))
	var over := maxf(wanted / hold - 1.0, 0.0)
	slip = lerpf(slip, minf(over * 0.6, 1.0), DT / 0.08)
	var drive := minf(wanted, hold) * (1.0 - 0.3 * slip)

	# --- Nose ---
	# Mostly the engine twisting against the axle, partly the tires biting.
	# Dug-in bars take the twist instead, so the nose falls whatever the gas does.
	var lift := _lift * (0.6 * power + 0.4 * drive / (_mass * G * _high_grip)) * (1.0 - 0.75 * scrub)
	var height := clampf(pitch / max_pitch, 0.0, 1.0)
	var fall := _fall * (1.0 - _fall_less * height)
	pitch_v += (lift - fall + kick_at(tractor_x) * tractor_v - _damping * pitch_v) * DT
	pitch += pitch_v * DT
	if pitch <= 0.0:
		if pitch_v < -0.25:
			nose_hit = clampf(-pitch_v / 1.1, 0.2, 1.0)
			drops += 1
		pitch = 0.0
		pitch_v = maxf(pitch_v * -0.15, 0.0)
	elif pitch >= max_pitch:
		pitch = max_pitch
		if pitch_v > 0.0:
			var hit := clampf(pitch_v / 0.9, 0.0, 1.0)
			if hit > SCRAPE:
				bar_hit = hit
				slams += 1
				tractor_v *= 1.0 - _bar_cost * (0.4 + 0.6 * hit)
				scrub = 1.0
				pitch_v = -_bounce * (0.4 + 0.6 * hit)
			else:
				# A light touch is forgiven, but resting on the bars soon digs them in.
				scrub = minf(scrub + 5.0 * DT, 1.0)
				pitch_v = 0.0

	# --- Chain ---
	var stretch := tractor_x - sled_x - _slack
	var was := chain_force
	chain_force = 0.0
	if stretch > 0.0:
		chain_force = maxf(stretch * CHAIN_STIFFNESS + (tractor_v - sled_v) * CHAIN_DAMPING, 0.0)
		if was == 0.0 and tractor_v - sled_v > 0.15:
			chain_snap = clampf((tractor_v - sled_v) / 1.2, 0.15, 1.0)

	# --- Tractor and sled ---
	var drag := _mass * G * (_rolling + 0.05 * maxf(-_quality, 0.0))
	# Bars plough through the dirt.
	drag += _mass * _bar_drag * scrub
	if phase == Phase.DONE:
		drag += _mass * 2.5
	tractor_v = _with_friction(tractor_v, drive - chain_force, drag, _mass)
	tractor_x += tractor_v * DT
	sled_v = _with_friction(sled_v, chain_force, sled_resistance(), _sled_mass)
	sled_x += sled_v * DT
	# The sled cannot roll into the tractor.
	if sled_x > tractor_x:
		sled_x = tractor_x
		sled_v = minf(sled_v, tractor_v)


## How hard the ground kicks the nose here, for each metre per second of speed. Climbing a
## ridge kicks it up and dropping into a hole kicks it down. The far side only kicks back a
## little.
func kick_at(x: float) -> float:
	var slope := track.slope_at(x)
	if slope == 0.0:
		return 0.0
	var in_hole := track.height_at(x) < 0.0
	return slope * (_hole_kick if in_hole else _bump_kick) * (0.35 if (slope < 0.0) != in_hole else 1.0)


## Friction only ever slows things down. It never pushes them backwards.
func _with_friction(v: float, push: float, friction: float, mass: float) -> float:
	return move_toward(v + push / mass * DT, 0.0, friction / mass * DT)


## The weight box climbs the sled in notches, and each one jerks the chain.
func _move_box() -> void:
	var steps := int(minf(sled_x, _box_travel) / _notch)
	if steps > box_steps:
		box_steps = steps
		lurch = 1.0
		pitch_v += _lurch_kick * (0.4 + 0.6 * box_progress())
		sled_v *= 0.97


## Engine and wheel speed. Nothing pulls on these: they are for the ear and the eye.
func _run_engine(dt: float) -> void:
	wheel_speed = tractor_v / WHEEL_RADIUS + slip * 7.0
	wheel_angle = fmod(wheel_angle + wheel_speed * dt, TAU)
	var by_road := wheel_speed * WHEEL_RADIUS / _top_speed * _max_speed * 0.85
	var wanted := maxf(by_road, _idle + power * (_max_speed - _idle) * 0.35)
	engine_speed = lerpf(engine_speed, minf(wanted, _max_speed) if phase != Phase.DONE else _idle, dt / 0.12)
	engine_load = power * (0.5 + 0.5 * box_progress())


func _bounce_springs(braking: float, dt: float) -> void:
	var press := 0.02 + 0.05 * clampf(pitch / max_pitch, 0.0, 1.0) + 0.05 * power
	squat_v += ((press - squat) * 160.0 - squat_v * 7.0 - bar_hit * 4.0) * dt
	squat += squat_v * dt
	var dive := 0.09 * skid_share() + clampf(braking, -4.0, 6.0) * 0.008
	sled_dive_v += ((dive - sled_dive) * 140.0 - sled_dive_v * 6.0 + lurch * 1.5 - chain_snap * 2.0) * dt
	sled_dive += sled_dive_v * dt


## Works out where the sled would stop the tractor if it kept slowing down like this.
func _watch_last_ten(dt: float) -> void:
	var to_line := _full_pull - sled_x
	var stops_in := sled_v * sled_v / (2.0 * maxf(slowing, 0.05))
	var left := minf(to_line, stops_in)
	if last_ten:
		last_ten = left < PULLED_CLEAR
	elif sled_x > ROLLING_START:
		last_ten = to_line < TEN_FEET or (stops_in < TEN_FEET and sled_v < 3.5)
	var wanted := lerpf(1.0, 0.25, clampf(left / TEN_FEET, 0.0, 1.0)) if last_ten else 0.0
	tension = move_toward(tension, wanted, 2.5 * dt)


## Soft tires suit soft dirt and harder ones suit firm dirt. The further the pressure is
## from what this spot wants, the less grip there is.
func _pressure_grip(quality: float) -> float:
	var ideal := lerpf(8.0, 14.0, quality * 0.5 + 0.5)
	var miss := log(_pressure / ideal)
	return 1.0 - 0.12 * miss * miss


## How high the nose is, from 0 on the ground to 1 with the bars about to hit.
func nose() -> float:
	return pitch / max_pitch


## Force needed to keep the sled sliding at its current position.
func sled_resistance() -> float:
	return _sled_mass * G * (skid_share() * _skid_mu + 0.015)


## 0 when the weight box is at the back of the sled, 1 when it is fully forward.
func box_progress() -> float:
	return clampf(sled_x / _box_travel, 0.0, 1.0)


## Where to draw the weight box. It slips into each notch instead of jumping.
func box_shown() -> float:
	return clampf((box_steps - lurch * lurch) * _notch / _box_travel, 0.0, 1.0)


func skid_share() -> float:
	return lerpf(_skid_start, _skid_end, pow(box_progress(), _load_curve))


func distance_feet() -> float:
	return minf(sled_x, _full_pull) * FEET


func engine_rpm() -> float:
	return engine_speed * RPM


func _check_ending() -> void:
	if sled_x >= _full_pull:
		_finish(Ending.FULL_PULL)
		return
	# The run cannot end before the sled has really moved, so a hesitant start costs nothing.
	if sled_x < 0.5:
		return
	stopped_for = stopped_for + 1.0 / TICKS_PER_SECOND if sled_v < STOPPED_SPEED else 0.0
	if stopped_for >= STOPPED_SECONDS:
		_finish(Ending.SPUN_OUT if slip > 0.3 else Ending.BOGGED_DOWN)


func _finish(how: Ending) -> void:
	ending = how
	phase = Phase.DONE


## Everything needed to return to this exact moment.
func get_state() -> Dictionary:
	var state := {"dug": track.dug.duplicate()}
	for key in STATE:
		state[key] = get(key)
	return state


func set_state(state: Dictionary) -> void:
	track.dug = (state["dug"] as PackedFloat32Array).duplicate()
	for key in STATE:
		set(key, state[key])
