class_name RealPull
extends PullSim
## One real pull: a farm tractor with a locked clutch, a weight-transfer sled and clay that
## holds until it tears. All forces are real ones, so the driving follows from them:
##
## - The tires grip best while they slip a little. Ask for more and they break loose, rev up,
##   throw dirt and dig themselves down. Easing off lets them bite again.
## - The pull on the drawbar lifts the nose and puts its weight on the rear tires. A floating
##   nose pulls hardest, but steers badly. Too high and the wheelie bars take the weight.
## - The engine is tied to the wheels. As the sled gets heavy it lugs down, and below its best
##   speed it fades and dies. The torque amplifier (one pull of a lever) trades speed for pull.
## - Damp, dark clay holds better than pale dust, and what others dug up holds worst.
##
## It keeps PullSim's names, so the same views and sounds can show it.

enum Stop { NONE, FULL_PULL, SLED_WON, STALLED, OUT_OF_BOUNDS }

const FINE_STEPS := 4
const FINE_DT := 1.0 / (TICKS_PER_SECOND * FINE_STEPS)
## The white lines, in metres from the middle.
const HALF_TRACK := 4.4
## Speed at 2200 rpm in each gear, in metres each second.
const GEAR_SPEEDS: Array[float] = [6.4, 7.7, 8.7]
const RATED := 2200.0 / RPM
## Share of the engine's best torque at each speed: [rpm, share]. A turbo diesel: strong while
## it is kept spinning, weak once it is dragged down.
const TORQUE: Array[Vector2] = [Vector2(0, 0.4), Vector2(500, 0.5), Vector2(900, 0.72), Vector2(1200, 0.87),
		Vector2(1500, 0.96), Vector2(1800, 1.0), Vector2(2300, 0.97), Vector2(2700, 0.85), Vector2(3000, 0.0), Vector2(9000, 0.0)]
const BEST_TORQUE := 2500.0
const ENGINE_INERTIA := 3.6
const CLUTCH_HOLDS := 2000.0
## Metres into the pull that the clutch may still slip.
const CLUTCH_UNTIL := 15.0
const STALL_RPM := 520.0
## The lever makes the gear this much shorter.
const AMPLIFIER := 0.68
const TRACTOR_KG := 4900.0
const HITCH_HEIGHT := 0.62
const HITCH_BACK := 0.75
## Distance from the rear axle to the middle of the weight, for each place to hang it.
const WEIGHT_AT: Array[float] = [0.54, 0.6, 0.66]
const WEIGHT_HEIGHT := 0.85
const TURNING_INERTIA := 9500.0
const BARS_AT := deg_to_rad(13.0)
const BARS_BACK := 1.5
const WHEELS_KG := 700.0
const SLED_KG := 13500.0
const SLED_WHEELS := 0.02
const PAN_START := 0.3
const PAN_END := 1.05
const PAN_CURVE := 1.2
## How much the washboard dirt shakes the weight on and off the tires.
const ROUGH := 0.17
const GRIP := 0.95
const GRIP_VARIES := 0.32

## -1 is left, 1 is right. Set before each step().
var steer := 0.0
## Set for one step() to pull the lever.
var pull_lever := false
var lever_used := false
var lane := 0.0
var sled_lane := 0.0
var yaw := 0.0
var yaw_v := 0.0
## How far each rear tire has dug itself down, in metres.
var sink_left := 0.0
var sink_right := 0.0
## Tilt of the whole tractor when one side is deeper, in radians. Positive lifts the right side.
var lean := 0.0
## 0 is a clear stack, 1 is thick black smoke.
var smoke := 0.0
## Weight on the front wheels, in newtons.
var front_load := 0.0
## Share of its power a worn engine has lost, and what this pull has added to the wear.
var worn := 0.0
var wear := 0.0
var stop := Stop.NONE
## What just happened: "lever", "bite", "loose", "bars", "red_flag". The view empties it.
var events: Array[String] = []

var setup: PullSetup
var damp := 0.0
## The sled crew loads less on slick dirt and more on good dirt. 1 is normal.
var sled_weight := 1.0

var _gear_speed: float
var _weight_at: float
var _locked := false
var _clutch := 0.0
var _was_loose := false
var _drive := 0.0
var _roll_drag: float
var _press_best: float
var _gas := 0.0


func _init(tuning: Tuning, how: PullSetup, on: Track, dampness := 0.0) -> void:
	super(tuning)
	setup = how
	track = on
	damp = dampness
	sled_weight = 1.0 + 0.13 * damp
	max_pitch = BARS_AT
	_gear_speed = GEAR_SPEEDS[setup.gear]
	_weight_at = WEIGHT_AT[setup.weight]
	front_load = TRACTOR_KG * G * _weight_at / WHEELBASE
	# Soft tires roll harder. Damp clay wants soft ones, baked clay firm ones.
	_roll_drag = [0.055, 0.045, 0.038][setup.pressure]
	var miss := (setup.pressure - 1) - (-damp)
	_press_best = 1.0 - 0.035 * miss * miss
	engine_speed = 750.0 / RPM


func step(controls: DriverControls) -> void:
	var dt := 1.0 / TICKS_PER_SECOND
	throttle = controls.throttle if phase != Phase.DONE else 0.0
	if phase == Phase.READY and throttle > 0.0:
		phase = Phase.PULLING
	bar_hit = maxf(bar_hit - dt / FADE, 0.0)
	nose_hit = maxf(nose_hit - dt / FADE, 0.0)
	chain_snap = maxf(chain_snap - dt / FADE, 0.0)
	if pull_lever and not lever_used and phase == Phase.PULLING and _locked:
		lever_used = true
		_gear_speed *= AMPLIFIER
		# The engine jumps up to the new gear. Its weight gives the wheels a shove.
		engine_speed = minf(engine_speed / AMPLIFIER, 2900.0 / RPM)
		wheel_speed = engine_speed / _ratio()
		events.append("lever")
	pull_lever = false
	var old_sled_v := sled_v
	for i in FINE_STEPS:
		_fine_step()
	_steer(dt)
	_dig(dt)
	_work_engine(dt)
	_bounce_springs((old_sled_v - sled_v) / dt, dt)
	wheel_angle = fmod(wheel_angle + wheel_speed * dt, TAU)
	slowing = lerpf(slowing, (old_sled_v - sled_v) / dt, dt / 0.35)
	tick += 1
	if phase == Phase.PULLING:
		_judge(dt)


# --- Forces ---

## Engine turns for each turn of the rear wheels.
func _ratio() -> float:
	return RATED * WHEEL_RADIUS / _gear_speed


func _torque(speed: float) -> float:
	var rpm := maxf(speed * RPM, 0.0)
	for i in range(1, TORQUE.size()):
		if rpm <= TORQUE[i].x:
			var from := TORQUE[i - 1]
			return lerpf(from.y, TORQUE[i].y, (rpm - from.x) / (TORQUE[i].x - from.x)) * BEST_TORQUE * (1.0 - worn)
	return 0.0


## Grip against slip: it climbs fast, peaks at about 15 percent and falls away.
static func bite(slipping: float) -> float:
	var s := absf(slipping) / 0.16
	var grip := s * (2.0 - s) if s < 1.0 else 0.44 + 0.56 / (1.0 + (s - 1.0) * (s - 1.0) * 1.3)
	return grip * signf(slipping)


## What the clay under one tire can hold, as a share of the weight on it.
func ground_grip(side: float) -> float:
	var across := lane + side * WHEEL_X
	var tacky := track.quality_at(tractor_x, across)
	return (GRIP + GRIP_VARIES * tacky) * (1.0 - 0.2 * track.dug_at(tractor_x + 0.3, across)) * _press_best \
			* lerpf(1.75, 1.0, clampf((tractor_x - 4.0) / 14.0, 0.0, 1.0))


func _fine_step() -> void:
	var dt := FINE_DT
	# A foot on a pedal, not a switch.
	_gas = move_toward(_gas, throttle, dt / (0.45 if throttle > _gas else 0.35))
	power = _gas
	var ratio := _ratio()

	# --- Engine and clutch ---
	var tied := wheel_speed * ratio
	var spinning_mass := WHEELS_KG * WHEEL_RADIUS * WHEEL_RADIUS
	var twist := 0.0
	var burning := _gas * _torque(engine_speed) - (1.0 - _gas) * 320.0 * clampf(engine_speed / RATED, 0.0, 1.0)
	if not _locked:
		# Letting the clutch out at the line. The engine is dragged down until the wheels keep up.
		_clutch = minf(_clutch + dt / 1.1, 1.0) if _gas > 0.05 else 0.0
		twist = _clutch * _clutch * CLUTCH_HOLDS
		var idling := maxf(750.0 / RPM - engine_speed, 0.0) * 200.0
		var revving := maxf(engine_speed - 1900.0 / RPM, 0.0) * 40.0 if _clutch < 0.6 else 0.0
		engine_speed = maxf(engine_speed + (burning + idling - revving - twist) / ENGINE_INERTIA * dt, 0.0)
		if tied >= minf(engine_speed, 1250.0 / RPM) and _clutch > 0.1:
			_locked = true
	elif sled_x < CLUTCH_UNTIL and tied < 900.0 / RPM:
		# Nobody stalls on the line: the driver's foot is still on the clutch.
		_locked = false
		_clutch = 0.75
	if _locked:
		engine_speed = tied
		twist = burning if phase != Phase.DONE else 0.0
		spinning_mass += ENGINE_INERTIA * ratio * ratio

	# --- Weight on each axle ---
	var weight := TRACTOR_KG * G
	var hitch := maxf(HITCH_HEIGHT - HITCH_BACK * sin(pitch), 0.1)
	var push_moment := (_drive - chain_force) * WEIGHT_HEIGHT
	var up := chain_force * hitch + push_moment - weight * _weight_at * cos(pitch)
	var bars := 0.0
	if pitch <= 0.0 and up <= 0.0:
		front_load = -up / WHEELBASE
		if pitch_v < -0.12:
			nose_hit = clampf(-pitch_v / 0.8, 0.15, 1.0)
		pitch = 0.0
		pitch_v = 0.0
	else:
		front_load = 0.0
		pitch_v += (up / TURNING_INERTIA - 1.6 * pitch_v) * dt
		pitch = maxf(pitch + pitch_v * dt, 0.0)
		if pitch >= BARS_AT:
			if pitch_v > 0.12 and bar_hit < 0.2:
				bar_hit = clampf(pitch_v / 0.6, 0.3, 1.0)
				events.append("bars")
			pitch = BARS_AT
			pitch_v = minf(pitch_v, 0.0)
			bars = maxf(up, 0.0) / BARS_BACK * 2.2 + 7000.0
	var on_rear := maxf(weight - front_load - bars, 0.0) * (1.0 + ROUGH * track.rough_at(tractor_x))

	# --- Tires on clay ---
	var rim := wheel_speed * WHEEL_RADIUS
	var slipping := clampf((rim - tractor_v) / maxf(absf(rim), 2.2), -1.0, 1.0)
	var held := bite(slipping)
	var left := held * ground_grip(-1.0) * on_rear / 2.0
	var right := held * ground_grip(1.0) * on_rear / 2.0
	_drive = left + right
	slip = lerpf(slip, clampf(slipping, 0.0, 1.0), dt / 0.05)
	wheel_speed = maxf(wheel_speed + (twist * ratio - _drive * WHEEL_RADIUS) / spinning_mass * dt, 0.0)
	# The side that holds better pushes the tractor towards the other.
	yaw_v += (left - right) * WHEEL_X / 14000.0 * dt

	# --- Chain ---
	var stretch := tractor_x - sled_x - _slack
	var was := chain_force
	chain_force = 0.0
	if stretch > 0.0:
		chain_force = maxf(stretch * CHAIN_STIFFNESS + (tractor_v - sled_v) * CHAIN_DAMPING, 0.0)
		if was == 0.0 and tractor_v - sled_v > 0.15:
			chain_snap = clampf((tractor_v - sled_v) / 1.2, 0.15, 1.0)

	# --- Tractor and sled ---
	var drag := on_rear * (_roll_drag + 1.1 * (sink_left + sink_right) / 2.0) + bars * 0.7 + front_load * 0.13
	# Turning with little weight in front means dragging one brake.
	drag += absf(steer) * 2200.0 * (1.0 - _front_hold())
	if phase == Phase.DONE:
		drag += TRACTOR_KG * 2.5
	tractor_v = _roll(tractor_v, _drive - chain_force, drag, TRACTOR_KG)
	tractor_x += tractor_v * dt
	sled_v = _roll(sled_v, chain_force, sled_resistance(), SLED_KG * sled_weight)
	sled_x += sled_v * dt
	if sled_x > tractor_x:
		sled_x = tractor_x
		sled_v = minf(sled_v, tractor_v)


func _roll(v: float, force: float, friction: float, mass: float) -> float:
	return move_toward(v + force / mass * FINE_DT, 0.0, friction / mass * FINE_DT)


# --- Driving ---

## How well the front wheels steer, 0 to 1.
func _front_hold() -> float:
	return clampf(front_load / 7000.0, 0.0, 1.0)


func _steer(dt: float) -> void:
	# With the nose up only the brakes are left to steer with.
	var turn := steer * 0.21 * lerpf(0.3, 1.0, _front_hold()) * tractor_v / WHEELBASE
	# The chain pulls the back of the tractor into line with the sled.
	var chain_angle := atan2(lane - sled_lane, 4.0)
	turn -= (yaw - chain_angle) * chain_force / 60000.0
	yaw_v = lerpf(yaw_v, turn, dt / 0.35)
	yaw = clampf(yaw + yaw_v * dt, -0.6, 0.6)
	lane += tractor_v * sin(yaw) * dt
	sled_lane = lerpf(sled_lane, lane, clampf(sled_v * dt / 5.0, 0.0, 1.0))


## Spinning tires dig. Rolling on to fresh ground lifts them out again.
func _dig(dt: float) -> void:
	var tearing := maxf(wheel_speed * WHEEL_RADIUS - tractor_v, 0.0)
	var working := phase == Phase.PULLING and slip > 0.17
	for side: float in [-1.0, 1.0]:
		var across := lane + side * WHEEL_X
		var softness := 1.0 - 0.35 * track.quality_at(tractor_x, across)
		var deep := sink_left if side < 0.0 else sink_right
		if working:
			deep += 0.09 * tearing * softness * dt
			track.dig(tractor_x, across, minf(slip, 1.0) * 1.5 * dt)
		var rest := 0.012 * softness + 0.05 * track.dug_at(tractor_x, across)
		deep = lerpf(deep, rest, clampf(tractor_v * dt / 1.4, 0.0, 1.0))
		deep = clampf(deep, 0.0, 0.24)
		if side < 0.0:
			sink_left = deep
		else:
			sink_right = deep
	lean = lerpf(lean, atan2(sink_left - sink_right, WHEEL_X * 2.0), dt / 0.1)


func _work_engine(dt: float) -> void:
	var rpm := engine_rpm()
	# Fuel it cannot burn: full gas with the engine dragged down.
	var lugging := clampf((1500.0 - rpm) / 800.0, 0.0, 1.0) * throttle if _locked else 0.4 * throttle
	engine_load = lerpf(engine_load, throttle * clampf(_drive / 38000.0 + 0.25, 0.0, 1.0), dt / 0.1)
	smoke = lerpf(smoke, maxf(lugging, throttle * 0.25 * engine_load), dt / 0.2)
	if phase == Phase.PULLING:
		var racing := clampf((rpm - 2500.0) / 300.0, 0.0, 1.0) * clampf(slip * 2.0 - 0.3, 0.0, 1.0)
		wear += (lugging * lugging * 0.016 + racing * 0.012) * throttle * dt
		if bar_hit > 0.95:
			wear += 0.05 * dt
	var loose := slip > 0.3 and tractor_v > 0.3
	if loose != _was_loose:
		_was_loose = loose
		events.append("loose" if loose else "bite")


func sled_resistance() -> float:
	return SLED_KG * sled_weight * G * (skid_share() * _skid_friction() + SLED_WHEELS)


func _skid_friction() -> float:
	return 0.43


func box_progress() -> float:
	return clampf(sled_x * FEET / 285.0, 0.0, 1.0)


func box_shown() -> float:
	return box_progress()


func skid_share() -> float:
	return lerpf(PAN_START, PAN_END, pow(box_progress(), PAN_CURVE))


# --- The flagman ---

func _judge(dt: float) -> void:
	if sled_x * FEET >= 300.0:
		_red_flag(Stop.FULL_PULL, Ending.FULL_PULL)
	elif absf(lane) > HALF_TRACK - WHEEL_X:
		_red_flag(Stop.OUT_OF_BOUNDS, Ending.SPUN_OUT)
	elif _locked and engine_rpm() < STALL_RPM:
		_red_flag(Stop.STALLED, Ending.BOGGED_DOWN)
	elif sled_x > 1.0:
		stopped_for = stopped_for + dt if sled_v < 0.12 else 0.0
		# Near the line there is time to get going again.
		if stopped_for > (2.5 if sled_x < CLUTCH_UNTIL else 0.7):
			_red_flag(Stop.SLED_WON, Ending.SPUN_OUT if slip > 0.3 else Ending.BOGGED_DOWN)


func _red_flag(why: Stop, how: Ending) -> void:
	stop = why
	_final = minf(sled_x * FEET, 300.0)
	events.append("red_flag")
	_finish(how)


var _final := 0.0


func distance_feet() -> float:
	return _final if phase == Phase.DONE else sled_x * FEET
