class_name ChaseCamera
extends Camera3D
## Follows the tractor. C switches between the three views.

## Each view: where the camera sits and where it looks, both measured from the rear axle.
## Side on, front quarter, and over the sled.
const VIEWS: Array[Array] = [
	[Vector3(13.6, 2.8, 0.4), Vector3(0, 1.58, 0.4)],
	[Vector3(12.0, 5.6, -3.6), Vector3(-2.6, 1.0, 1.4)],
	[Vector3(8.8, 5.1, 15.2), Vector3(-1.4, 1.7, 1.4)],
]
## How wide each view looks, in degrees. Width is held, so phones see the whole rig.
const WIDTHS: Array[float] = [63.0, 60.0, 56.0]

var view := 0


func _ready() -> void:
	keep_aspect = Camera3D.KEEP_WIDTH


func next_view() -> void:
	view = (view + 1) % VIEWS.size()


func show_sim(sim: PullSim, delta: float) -> void:
	var axle := Vector3(0, 0, -sim.tractor_x)
	var shake := Vector3.ZERO
	if sim.phase == PullSim.Phase.PULLING:
		var time := sim.tick / float(PullSim.TICKS_PER_SECOND)
		var strength := 0.012 * sim.throttle + 0.02 * clampf(sim.slip, 0.0, 1.0)
		shake = Vector3(sin(time * 71.0), sin(time * 93.0), 0.0) * strength
	fov = WIDTHS[view] if delta <= 0.0 else lerpf(fov, WIDTHS[view], 1.0 - exp(-8.0 * delta))
	var wanted := axle + (VIEWS[view][0] as Vector3) + shake
	# Snap along the track, glide when the view changes.
	position.z = wanted.z if delta <= 0.0 else lerpf(position.z, wanted.z, 1.0 - exp(-12.0 * delta))
	var side := Vector2(wanted.x, wanted.y)
	var now := side if delta <= 0.0 else Vector2(position.x, position.y).lerp(side, 1.0 - exp(-8.0 * delta))
	position.x = now.x
	position.y = now.y
	look_at(axle + (VIEWS[view][1] as Vector3))
