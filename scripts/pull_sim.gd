class_name PullSim
extends RefCounted
## The physics of one pull, with no graphics and no Godot nodes.
##
## It moves forward only through step(), always by the same slice of time, and uses no
## randomness. The same inputs therefore always give the same run, and get_state() /
## set_state() can jump to any moment. Rewind and the ghost build on those two facts.
##
## x runs along the track and lane runs across it, right of the middle, in metres. The
## pull itself is worked out along x, and steering only moves the tractor across. Forces
## are in newtons.
##
## Every pull builds to its last ten feet: the stretch before the sled stops the tractor,
## wherever that is. last_ten says when that has begun, and tension how close the end is.

enum Phase { READY, PULLING, DONE }
## How well a launch or the end of a boost was timed.
enum Grade { NONE, EARLY, GOOD, PERFECT, LATE }
enum Ending { NONE, FULL_PULL, SPUN_OUT, BOGGED_DOWN, BLOWN }

const TICKS_PER_SECOND := 120
const SUBSTEPS := 4
const DT := 1.0 / (TICKS_PER_SECOND * SUBSTEPS)
const G := 9.81
const RPM := 60.0 / TAU
const FEET := 3.28084
const KG_PER_LB := 0.4536
const BALLAST_AHEAD := 0.7
## The wheelie bars touch the ground this far behind the rear axle.
const BARS_BEHIND := 1.5
const NORMAL_PRESSURE := 12.0
const WHEEL_INERTIA := 220.0
const CHAIN_STIFFNESS := 420000.0
const CHAIN_DAMPING := 26000.0
## The chain runs downhill to the sled by this much for each metre back.
const CHAIN_SLOPE := 0.2
const FRONT_TIRE_STIFFNESS := 260000.0
const FRONT_TIRE_DAMPING := 14000.0
const STOPPED_SPEED := 0.04
const STOPPED_SECONDS := 0.6
## Below this speed wheelspin is measured gently, or every start would count as a burnout.
const CRAWL_SPEED := 2.2
## Half the distance between the rear wheels.
const WHEEL_X := 0.85
## The tractor cannot leave the prepared dirt.
const MAX_LANE := 3.1
const MAX_YAW := 0.36
## The driver turns the wheel from straight to full in about a sixth of a second.
const STEER_SPEED := 6.0
## An overheated engine must cool to this before it gives full power again.
const COOL_ENOUGH := 0.4
const OVERHEATED_POWER := 0.6
const SPOOL_UP := 8.0
const TEN_FEET := 10.0 / FEET
## The last ten feet end again if the tractor pulls this far clear, in metres.
const PULLED_CLEAR := 8.0
## The last ten feet can only begin after the sled has moved this far, in metres.
const ROLLING_START := 12.0
const IMPACT_FADE := 0.4
## While the gas is held on the start line, rev climbs from 0. Letting go in the green is
## a perfect launch. At the limit the clutch drops by itself, so nobody gets stuck.
const GREEN_FROM := 0.78
const GREEN_TO := 1.0
const GOOD_FROM := 0.5
const GOOD_TO := 1.1
const REV_LIMIT := 1.25
## Less than this is a slip of the finger, not a launch.
const REV_TAP := 0.1
## The throttle stays open this long after the launch, so the player can press the gas again.
const LAUNCH_HOLD := 0.7
## Letting go of a boost while the heat is in this range is perfect.
const SWEET_FROM := 0.7
const SWEET_TO := 0.92
const MAX_BOOSTS := 3
const MAX_STREAK := 5
## Dirt this good keeps a streak alive. A short slip is forgiven.
const STREAK_QUALITY := 0.15
const SLIP_ALLOWED := 0.3
const SHOVE_FADE := 0.5
## The launch pushes this much harder and longer than a boost, to jerk the sled loose.
const LAUNCH_PUSH := 2.0
## The packed dirt of the start pad is hard to dig up.
const PAD_DIGGING := 0.15

# Everything that changes during a run. STATE lists what get_state() saves.
const STATE: PackedStringArray = [
	"tick", "phase", "ending", "tractor_x", "tractor_v", "sled_x", "sled_v",
	"engine_speed", "wheel_speed", "wheel_angle", "clutch", "pitch", "pitch_v",
	"stopped_for", "slip", "chain_force", "front_load", "rear_load",
	"throttle", "steer", "lane", "yaw", "sled_lane", "boosting", "heat", "overheated", "blown",
	"slowing", "last_ten", "tension", "bar_hit", "nose_hit", "engine_load",
	"rev", "launch_grade", "launched_for", "boost_held", "boosts", "boosts_earned", "clean_for", "off_for",
	"streak", "streak_fill", "streak_breaks", "release_count", "release_grade", "perfects", "shove", "last_chance",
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
var clutch := 0.0
var pitch := 0.0
var pitch_v := 0.0
var stopped_for := 0.0
var slip := 0.0
var chain_force := 0.0
var front_load := 0.0
var rear_load := 0.0
var throttle := 0.0
## How far the front wheels are turned, -1 (left) to 1 (right).
var steer := 0.0
var lane := 0.0
## Which way the tractor points, in radians. Positive is to the right.
var yaw := 0.0
var sled_lane := 0.0
var boosting := false
## 0 is cool. At 1 the engine overheats, or blows up in the last ten feet.
var heat := 0.0
var overheated := false
## The engine is wrecked and the tractor is rolling to a stop.
var blown := false
## How quickly the sled is slowing down, in metres per second each second, smoothed.
var slowing := 0.0
var last_ten := false
## 0 to 1 during the last ten feet. 1 is the very end.
var tension := 0.0
## These jump toward 1 when the wheelie bars or the front wheels hit the ground, then fade.
var bar_hit := 0.0
var nose_hit := 0.0
## How hard the engine is working, 0 to 1.
var engine_load := 0.0

## Engine speed on the start line, see GREEN_FROM.
var rev := 0.0
var launch_grade := Grade.NONE
var launched_for := 0.0
var boost_held := false
## Boosts in hand. Each press of the boost spends one.
var boosts := 0
## Counters like this one only go up during a run.
var boosts_earned := 0
## Seconds on and off the good dirt.
var clean_for := 0.0
var off_for := 0.0
## 0 to MAX_STREAK. The higher it is, the faster the next boost fills up.
var streak := 0
## 0 to 1 toward the next boost.
var streak_fill := 0.0
var streak_breaks := 0
## How many boosts have ended, how the last one was timed, and how many were perfect.
var release_count := 0
var release_grade := Grade.NONE
var perfects := 0
## A burst of extra push after a perfect launch or boost. It jumps to 1 and fades.
var shove := 0.0
## The last ten feet hand out one boost to a player who has none, once per run.
var last_chance := false

var track: Track

# Worked out once per tick from the dirt under the two rear wheels.
var _quality := 0.0
var _dug := 0.0
var _dig_amount := 0.0

# Copies of the tuning numbers, read once because step() runs very often.
var _mass: float
var _cg_a: float
var _cg_h: float
var _wheelbase: float
var _hitch_h: float
var _hitch_b: float
var _max_pitch: float
var _pitch_inertia: float
var _idle: float
var _peak_speed: float
var _peak_torque: float
var _max_speed: float
var _clutch_slip_from: float
var _clutch_slip_to: float
var _ratio: float
var _efficiency: float
var _engine_inertia: float
var _clutch_cap: float
var _clutch_time: float
var _radius: float
var _grip: float
var _best_slip: float
var _spin_grip: float
var _rolling: float
var _pressure: float
var _patch: float
var _boost_power: float
var _boost_lift: float
var _heat_rate: float
var _strain: float
var _shove_force: float
var _fill_rate: float
var _fill_bonus: float
var _streak_step: float
var _rev_seconds: float
var _cool_rate: float
var _dig_rate: float
var _dug_loss: float
var _dug_drag: float
var _loose_drag: float
var _sled_mass: float
var _box_travel: float
var _skid_start: float
var _skid_end: float
var _load_curve: float
var _skid_mu: float
var _slack: float
var _full_pull: float


func _init(tuning: Tuning) -> void:
	var bare_mass := tuning.num("tractor", "mass_kg")
	var ballast := tuning.num("setup", "front_ballast_lb") * KG_PER_LB
	_mass = bare_mass + ballast
	_cg_h = tuning.num("tractor", "weight_height_m")
	_wheelbase = tuning.num("tractor", "wheelbase_m")
	# The ballast hangs in front of the front axle, so it holds the nose down.
	_cg_a = (bare_mass * tuning.num("tractor", "weight_ahead_of_rear_axle_m")
			+ ballast * (_wheelbase + BALLAST_AHEAD)) / _mass
	_hitch_h = tuning.num("tractor", "hitch_height_m")
	_hitch_b = tuning.num("tractor", "hitch_behind_axle_m")
	_max_pitch = deg_to_rad(tuning.num("tractor", "max_nose_lift_degrees"))
	_idle = tuning.num("engine", "idle_rpm") / RPM
	_peak_speed = tuning.num("engine", "peak_torque_rpm") / RPM
	_peak_torque = tuning.num("engine", "peak_torque_nm") * tuning.num("upgrades", "engine_power")
	_max_speed = tuning.num("engine", "max_rpm") / RPM
	_clutch_slip_from = tuning.num("engine", "auto_clutch_open_rpm") / RPM
	_clutch_slip_to = tuning.num("engine", "auto_clutch_closed_rpm") / RPM
	_ratio = tuning.num("engine", "gear_ratio")
	_efficiency = tuning.num("engine", "drivetrain_efficiency")
	_engine_inertia = tuning.num("engine", "flywheel_inertia")
	_clutch_cap = tuning.num("engine", "clutch_torque_nm")
	_clutch_time = tuning.num("engine", "clutch_engage_seconds")
	_boost_power = tuning.num("boost", "power")
	_boost_lift = tuning.num("boost", "nose_lift_m")
	_heat_rate = 1.0 / (tuning.num("boost", "seconds_to_overheat") * tuning.num("upgrades", "cooling"))
	_strain = tuning.num("boost", "last_ten_heat")
	_cool_rate = tuning.num("upgrades", "cooling") / tuning.num("boost", "seconds_to_cool")
	_shove_force = tuning.num("boost", "shove_newtons")
	_fill_rate = 1.0 / tuning.num("boost", "seconds_to_earn")
	_fill_bonus = tuning.num("boost", "streak_bonus")
	_streak_step = tuning.num("boost", "seconds_per_streak_level")
	_rev_seconds = tuning.num("controls", "rev_seconds")
	_radius = tuning.num("tires", "rear_radius_m")
	_grip = tuning.num("tires", "peak_grip") * tuning.num("upgrades", "tire_grip")
	_best_slip = tuning.num("tires", "best_wheelspin")
	_spin_grip = tuning.num("tires", "spinning_grip")
	_pressure = tuning.num("setup", "tire_pressure_psi")
	# Soft tires roll harder.
	_rolling = tuning.num("tires", "rolling_resistance") * sqrt(NORMAL_PRESSURE / _pressure)
	_patch = tuning.num("dirt", "patch_strength")
	_dig_rate = tuning.num("dirt", "dig_rate")
	_dug_loss = tuning.num("dirt", "dug_grip_loss")
	_dug_drag = tuning.num("dirt", "dug_drag")
	_loose_drag = tuning.num("dirt", "loose_drag")
	_sled_mass = tuning.num("sled", "mass_kg")
	_box_travel = tuning.num("sled", "box_travel_m")
	_skid_start = tuning.num("sled", "skid_load_start")
	_skid_end = tuning.num("sled", "skid_load_end")
	_load_curve = tuning.num("sled", "load_curve")
	_skid_mu = tuning.num("sled", "skid_friction")
	_slack = tuning.num("sled", "chain_slack_m")
	_full_pull = tuning.num("contest", "full_pull_feet") / FEET

	# About the rear axle, treating the body as a block roughly as long as the wheelbase.
	_pitch_inertia = _mass * (_cg_a * _cg_a + _cg_h * _cg_h * 0.3 + _wheelbase * _wheelbase * 0.16)
	track = Track.new(tuning)
	engine_speed = _idle
	front_load = _mass * G * _cg_a / _wheelbase
	rear_load = _mass * G - front_load
	pitch = -front_load / (FRONT_TIRE_STIFFNESS * _wheelbase)


## Advances the run by one tick.
func step(controls: DriverControls) -> void:
	var dt := 1.0 / TICKS_PER_SECOND
	throttle = controls.throttle
	shove = maxf(shove - dt / (SHOVE_FADE * _push_now()), 0.0)
	if phase == Phase.READY:
		_rev_up(controls.gas, dt)
	elif phase == Phase.PULLING:
		launched_for += dt
		if launched_for < LAUNCH_HOLD:
			throttle = 1.0
	_turn(controls.steer, dt)
	_run_boost(controls.boost, dt)
	_quality = (track.quality_at(tractor_x, lane - WHEEL_X) + track.quality_at(tractor_x, lane + WHEEL_X)) / 2.0
	_dug = (track.dug_at(tractor_x, lane - WHEEL_X) + track.dug_at(tractor_x, lane + WHEEL_X)) / 2.0
	_dig_amount = 0.0
	if phase == Phase.PULLING:
		_keep_streak(dt)
	bar_hit = maxf(bar_hit - dt / IMPACT_FADE, 0.0)
	nose_hit = maxf(nose_hit - dt / IMPACT_FADE, 0.0)
	var old_sled_v := sled_v
	for i in SUBSTEPS:
		_substep()
	if _dig_amount > 0.0:
		track.dig(tractor_x, lane - WHEEL_X, _dig_amount)
		track.dig(tractor_x, lane + WHEEL_X, _dig_amount)
	tick += 1
	slowing = lerpf(slowing, (old_sled_v - sled_v) / dt, dt / 0.25)
	if phase == Phase.PULLING:
		_watch_last_ten(dt)
		_check_ending()


## Steering needs the front wheels on the ground. With the nose in the air the pull of the
## sled swings the tractor straight again.
func _turn(wanted: float, dt: float) -> void:
	steer = move_toward(steer, wanted, STEER_SPEED * dt)
	var bite := clampf(front_load / (_mass * G * 0.08), 0.0, 1.0)
	yaw = lerpf(yaw, steer * bite * MAX_YAW, minf(tractor_v * 0.8, 5.0) * dt)
	var moved := clampf(lane + yaw * tractor_v * dt, -MAX_LANE, MAX_LANE)
	if absf(moved) == MAX_LANE:
		yaw *= 0.9
	lane = moved
	# The sled swings in behind the tractor, like a trailer.
	sled_lane = lerpf(sled_lane, lane, clampf(sled_v * dt / 3.0, 0.0, 1.0))


## The start line: hold the gas to rev, let go to drop the clutch.
func _rev_up(gas: bool, dt: float) -> void:
	if gas:
		rev = minf(rev + dt / _rev_seconds, REV_LIMIT)
		engine_speed = lerpf(_idle, _max_speed, rev / REV_LIMIT)
	elif rev < REV_TAP:
		rev = 0.0
	if rev == 0.0 or (gas and rev < REV_LIMIT):
		return
	phase = Phase.PULLING
	boosts = 1
	if rev >= GREEN_FROM and rev <= GREEN_TO:
		launch_grade = Grade.PERFECT
		boosts = 2
		shove = 1.0
	elif rev >= GOOD_FROM and rev <= GOOD_TO:
		launch_grade = Grade.GOOD
		shove = 0.8
	else:
		launch_grade = Grade.EARLY if rev < GOOD_FROM else Grade.LATE
		shove = 0.6


func _push_now() -> float:
	return LAUNCH_PUSH if launched_for < 1.0 else 1.0


## A boost is one press. Heat climbs quickly while it is held: let go in the sweet spot for
## a shove, or hold on too long and the engine overheats, or blows in the last ten feet.
func _run_boost(held: bool, dt: float) -> void:
	var pressed := held and not boost_held
	boost_held = held
	if boosting:
		heat = minf(heat + _heat_rate * (_strain if last_ten else 1.0) * dt, 1.0)
		if heat >= 1.0:
			_end_boost(Grade.LATE)
			_break_streak()
			if last_ten:
				blown = true
			else:
				overheated = true
		elif phase == Phase.DONE:
			boosting = false
		elif not held:
			if heat < SWEET_FROM:
				_end_boost(Grade.EARLY)
			elif heat > SWEET_TO:
				_end_boost(Grade.LATE)
			else:
				_end_boost(Grade.PERFECT)
				perfects += 1
				shove = 1.0
				# The engine breathes out, and the streak climbs a level.
				heat *= 0.35
				clean_for += _streak_step
	else:
		heat = maxf(heat - _cool_rate * dt, 0.0)
		if heat < COOL_ENOUGH:
			overheated = false
		if pressed and boosts > 0 and phase == Phase.PULLING and not overheated and not blown:
			boosts -= 1
			boosting = true


func _end_boost(grade: Grade) -> void:
	boosting = false
	release_grade = grade
	release_count += 1


## Staying on the dark dirt earns boosts, faster and faster.
func _keep_streak(dt: float) -> void:
	if tractor_v < 1.0:
		return
	if _quality > STREAK_QUALITY:
		off_for = 0.0
		clean_for += dt
	else:
		off_for += dt
		if off_for > SLIP_ALLOWED:
			_break_streak()
	streak = mini(int(clean_for / _streak_step), MAX_STREAK)
	if off_for == 0.0:
		streak_fill = minf(streak_fill + _fill_rate * (1.0 + _fill_bonus * streak) * dt, 1.0)
	if streak_fill >= 1.0 and boosts < MAX_BOOSTS:
		streak_fill = 0.0
		boosts += 1
		boosts_earned += 1


func _break_streak() -> void:
	if streak > 0:
		streak_breaks += 1
	streak = 0
	clean_for = 0.0
	streak_fill = 0.0


## Works out where the sled would stop the tractor if it kept slowing down like this.
func _watch_last_ten(dt: float) -> void:
	var to_line := _full_pull - sled_x
	var stops_in := sled_v * sled_v / (2.0 * maxf(slowing, 0.05))
	var left := minf(to_line, stops_in)
	if last_ten:
		last_ten = left < PULLED_CLEAR
	elif sled_x > ROLLING_START:
		last_ten = to_line < TEN_FEET or (stops_in < TEN_FEET and sled_v < 4.0)
		if last_ten and boosts == 0 and not last_chance:
			boosts = 1
			last_chance = true
	var wanted := lerpf(1.0, 0.25, clampf(left / TEN_FEET, 0.0, 1.0)) if last_ten else 0.0
	tension = move_toward(tension, wanted, 2.5 * dt)


func _substep() -> void:
	# --- Engine ---
	if phase == Phase.DONE or blown:
		throttle = 0.0
		clutch = 0.0
	elif phase == Phase.READY:
		clutch = 0.0
	elif phase == Phase.PULLING:
		clutch = minf(clutch + DT / _clutch_time, 1.0)
	var engine_torque := _engine_torque()

	# --- Weight on the tires ---
	# The nose rests on springy front tires. Pitch is measured about the rear axle.
	var nose_drop := -pitch * _wheelbase
	front_load = 0.0
	if nose_drop > 0.0:
		if pitch_v < -0.15:
			nose_hit = maxf(nose_hit, clampf(-pitch_v / 0.9, 0.0, 1.0))
		front_load = maxf(nose_drop * FRONT_TIRE_STIFFNESS - pitch_v * _wheelbase * FRONT_TIRE_DAMPING, 0.0)
	var hitch_height := maxf(_hitch_h - _hitch_b * sin(pitch), 0.05)
	# The chain slopes down to the sled, so it also pulls the back of the tractor down.
	var chain_down := chain_force * CHAIN_SLOPE
	var bar_load := 0.0
	if pitch > _max_pitch:
		if pitch_v > 0.15:
			bar_hit = maxf(bar_hit, clampf(pitch_v / 0.9, 0.0, 1.0))
		bar_load = maxf((pitch - _max_pitch) * 900000.0 + pitch_v * 60000.0, 0.0)
	rear_load = maxf(_mass * G + chain_down - front_load - bar_load, 0.0)

	# --- Tire on dirt ---
	var tread_speed := wheel_speed * _radius
	var slip_speed := tread_speed - tractor_v
	var reference := maxf(maxf(absf(tread_speed), absf(tractor_v)), CRAWL_SPEED)
	slip = slip_speed / reference
	var max_force := rear_load * (_grip + _patch * _quality) * (1.0 - _dug_loss * _dug) \
			* _pressure_grip(_quality)
	var drive := max_force * _grip_curve(slip)
	# How quickly the force grows with wheel speed. Used to keep the fast-reacting wheel stable.
	var stiffness := 2.0 * max_force / (_best_slip * reference) if absf(slip) < _best_slip else 0.0
	if slip_speed > 0.0 and phase != Phase.READY:
		_dig_amount += _dig_rate * lerpf(PAD_DIGGING, 1.0, clampf(sled_x / SPOOL_UP, 0.0, 1.0)) * slip_speed * (rear_load / (_mass * G)) * DT

	# --- Clutch, engine and wheels ---
	var wheel_inertia := WHEEL_INERTIA + DT * stiffness * _radius * _radius
	var difference := engine_speed - wheel_speed * _ratio
	var lock_torque := (difference / DT + engine_torque / _engine_inertia
			+ _ratio * drive * _radius / wheel_inertia) \
			/ (1.0 / _engine_inertia + _ratio * _ratio * _efficiency / wheel_inertia)
	# The driver slips the clutch by themselves at low revs, so the engine never stalls.
	var cap := _clutch_cap * clutch * smoothstep(_clutch_slip_from, _clutch_slip_to, engine_speed)
	var clutch_torque := clampf(lock_torque, -cap, cap)
	engine_speed = maxf(engine_speed + (engine_torque - clutch_torque) / _engine_inertia * DT, 0.0)
	wheel_speed += (clutch_torque * _ratio * _efficiency - drive * _radius) / wheel_inertia * DT
	if phase == Phase.DONE:
		wheel_speed = move_toward(wheel_speed, tractor_v / _radius, 20.0 * DT)
	wheel_angle = fmod(wheel_angle + wheel_speed * DT, TAU)

	# --- Chain ---
	var stretch := tractor_x - sled_x - _slack
	chain_force = 0.0
	if stretch > 0.0:
		chain_force = maxf(stretch * CHAIN_STIFFNESS + (tractor_v - sled_v) * CHAIN_DAMPING, 0.0)

	# --- Tractor ---
	var drag := _mass * G * (_rolling + _loose_drag * maxf(-_quality, 0.0)) + rear_load * _dug_drag * _dug
	if phase == Phase.DONE:
		drag += _mass * 2.5
	var old_v := tractor_v
	tractor_v = _with_friction(tractor_v, drive + _shove_force * _push_now() * shove - chain_force, drag, _mass)
	var acceleration := (tractor_v - old_v) / DT
	tractor_x += tractor_v * DT

	# --- Nose lift ---
	# The dirt pushes at ground level and the axle is one radius up, so torques are taken
	# about the tire's contact point.
	var arm := _cg_a * cos(pitch) - _cg_h * sin(pitch)
	var lift_arm := hitch_height + (_boost_lift if boosting else 0.0)
	var torque := chain_force * lift_arm + chain_down * _hitch_b + _mass * acceleration * _cg_h \
			- _mass * G * arm + front_load * _wheelbase - bar_load * BARS_BEHIND
	pitch_v += torque / _pitch_inertia * DT
	pitch_v *= 1.0 - 0.6 * DT
	pitch += pitch_v * DT

	# --- Sled ---
	sled_v = _with_friction(sled_v, chain_force, sled_resistance(), _sled_mass)
	sled_x += sled_v * DT


## Friction only ever slows things down. It never pushes them backwards.
func _with_friction(v: float, push: float, friction: float, mass: float) -> float:
	var free := v + push / mass * DT
	return move_toward(free, 0.0, friction / mass * DT)


func _engine_torque() -> float:
	# A simple hump: strongest at the peak speed, weaker on both sides.
	var away := (engine_speed - _peak_speed) / _peak_speed
	var full := _peak_torque * maxf(1.0 - (0.75 if away < 0.0 else 0.45) * away * away, 0.1)
	# How far the engine is being dragged down below its happy speed.
	var lugging := 1.0 - smoothstep(0.6, 1.3, engine_speed / _peak_speed)
	engine_load = clampf(throttle * (0.55 + 0.35 * lugging) + (0.2 if boosting else 0.0), 0.0, 1.0)
	if boosting:
		# Boost grows over the first metres, or every boosted start would dig a hole.
		full *= lerpf(1.0, _boost_power, clampf(sled_x / SPOOL_UP, 0.0, 1.0))
	elif overheated:
		full *= OVERHEATED_POWER
	if engine_speed > _max_speed:
		full = 0.0
	var friction := 25.0 + 0.32 * engine_speed
	# The governor keeps the engine idling when the lever is closed.
	if blown:
		return -friction * 3.0
	var fuel := maxf(throttle, clampf((_idle - engine_speed) * 0.05 + 0.08, 0.0, 0.5))
	return full * fuel - friction * (1.0 - fuel)


## Share of the available grip for an amount of wheelspin: rises to 1, then falls away.
func _grip_curve(s: float) -> float:
	var a := absf(s)
	var share: float
	if a < _best_slip:
		var t := a / _best_slip
		share = t * (2.0 - t)
	else:
		share = lerpf(1.0, _spin_grip, smoothstep(_best_slip, 0.75, a))
	return share * signf(s)


## Soft tires suit dry, loose dirt and harder ones suit damp, firm dirt. The further the
## pressure is from what this spot wants, the less grip there is.
func _pressure_grip(quality: float) -> float:
	var ideal := lerpf(8.0, 14.0, quality * 0.5 + 0.5)
	var miss := log(_pressure / ideal)
	return 1.0 - 0.12 * miss * miss


## 1 while the tires hold, falling to 0 as they spin freely. For the grip bar.
func grip_left() -> float:
	return 1.0 - smoothstep(_best_slip * 0.9, 0.7, slip)


## Force needed to keep the sled sliding at its current position.
func sled_resistance() -> float:
	return _sled_mass * G * (skid_share() * _skid_mu + 0.015)


## 0 when the weight box is at the back of the sled, 1 when it is fully forward.
func box_progress() -> float:
	return clampf(sled_x / _box_travel, 0.0, 1.0)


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
	if blown and sled_v < STOPPED_SPEED:
		_finish(Ending.BLOWN)
	elif stopped_for >= STOPPED_SECONDS:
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
