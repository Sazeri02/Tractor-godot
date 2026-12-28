class_name ChaseCamera
extends Camera3D
## Follows the tractor. C switches between the views.

## Each view: where the camera sits and where it looks, both measured from the rear axle.
## Behind the tractor for driving, side on, front quarter, and over the sled.
const VIEWS: Array[Array] = [
	[Vector3(1.5, 5.6, 9.6), Vector3(0.1, 0.6, -5.0)],
	[Vector3(13.6, 2.8, 0.4), Vector3(0, 1.58, 0.4)],
	[Vector3(12.0, 5.6, -3.6), Vector3(-2.6, 1.0, 1.4)],
	[Vector3(8.8, 5.1, 15.2), Vector3(-1.4, 1.7, 1.4)],
]
## How wide each view looks, in degrees. Width is held, so phones see the whole rig.
const WIDTHS: Array[float] = [62.0, 63.0, 60.0, 56.0]

const SIDE_FOLLOW := 0.6

var view := 0

var _follow := Vector3.ZERO
var _jolt := 0.0
var _last_chain := 0.0
var _last_pitch := 0.0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH


## A punch from something that just happened. About 0.05 is a tap, 0.3 a slam.
func kick(amount: float) -> void:
	_jolt = maxf(_jolt, amount)


func next_view() -> void:
	view = (view + 1) % VIEWS.size()


func show_sim(sim: PullSim, delta: float) -> void:
	# Moving across only part of the way shows the player how far they have steered.
	var axle := Vector3(sim.lane * SIDE_FOLLOW, 0, -sim.tractor_x)
	var pulling := sim.phase == PullSim.Phase.PULLING
	var time := sim.tick / float(PullSim.TICKS_PER_SECOND)
	# Jolts: the chain snapping tight, and the nose slamming down.
	if delta <= 0.0:
		_jolt = 0.0
	else:
		if pulling and sim.chain_force > 0.0 and _last_chain <= 0.0:
			_jolt = maxf(_jolt, 0.09)
		if _last_pitch > 0.07 and sim.pitch <= 0.015:
			_jolt = maxf(_jolt, minf(_last_pitch * 0.9, 0.22))
		_jolt *= exp(-6.0 * delta)
	_last_chain = sim.chain_force
	_last_pitch = maxf(_last_pitch, sim.pitch) if sim.pitch > 0.015 else 0.0

	var near := clampf(sim.distance_feet() / 300.0, 0.0, 1.0)
	var strength := 0.0
	if pulling:
		strength = 0.014 * sim.throttle + 0.035 * clampf(sim.slip, 0.0, 1.0) + 0.022 * near * sim.throttle
	# The last ten feet: the view closes in and everything trembles.
	var tension := 0.0
	if pulling and Feel.flag(sim, "last_ten"):
		tension = Feel.number(sim, "tension")
		strength += 0.012 + 0.03 * tension
	_jolt = maxf(_jolt, maxf(Feel.number(sim, "bar_hit"), Feel.number(sim, "nose_hit")) * 0.2)
	var shake := Vector3(sin(time * 71.0), sin(time * 93.0) + sin(time * 37.0) * 0.5, sin(time * 53.0) * 0.5) * strength
	shake.y -= _jolt * cos(time * 40.0)

	# Speed opens the view out; the last stretch closes it in.
	var wide: float = WIDTHS[view]
	if pulling:
		wide += clampf(sim.tractor_v, 0.0, 10.0) * 0.9 - near * near * 5.0
		if Feel.flag(sim, "last_ten"):
			wide -= 8.0 + 8.0 * tension
	fov = WIDTHS[view] if delta <= 0.0 else lerpf(fov, wide, 1.0 - exp(-3.0 * delta))
	var wanted := axle + (VIEWS[view][0] as Vector3)
	# Snap along the track, glide when the view changes. The camera trails a little,
	# so the rig surges ahead of it.
	_follow.z = wanted.z if delta <= 0.0 else lerpf(_follow.z, wanted.z, 1.0 - exp(-7.0 * delta))
	var side := Vector2(wanted.x, wanted.y)
	var now := side if delta <= 0.0 else Vector2(_follow.x, _follow.y).lerp(side, 1.0 - exp(-8.0 * delta))
	_follow.x = now.x
	_follow.y = now.y
	position = _follow + shake
	# The view snaps in with each hit.
	position += (axle - position).normalized() * _jolt * 2.5
	look_at(axle + (VIEWS[view][1] as Vector3) + shake * 0.4)
