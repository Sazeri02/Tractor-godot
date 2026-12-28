class_name ChaseCamera
extends Camera3D
## Follows the tractor. C switches between the three views.

## Each view: where the camera sits and where it looks, both measured from the rear axle.
const VIEWS: Array[Array] = [
	[Vector3(4.6, 3.3, 6.2), Vector3(-0.4, 0.7, -4.5)],
	[Vector3(6.6, 1.7, 0.6), Vector3(0, 0.9, 0.3)],
	[Vector3(0.0, 2.45, -0.2), Vector3(0, 0.7, -9.0)],
]

var view := 0


func next_view() -> void:
	view = (view + 1) % VIEWS.size()


func show_sim(sim: PullSim, delta: float) -> void:
	var axle := Vector3(0, 0, -sim.tractor_x)
	var shake := Vector3.ZERO
	if sim.phase == PullSim.Phase.PULLING:
		var time := sim.tick / float(PullSim.TICKS_PER_SECOND)
		var strength := 0.012 * sim.throttle + 0.02 * clampf(sim.slip, 0.0, 1.0)
		shake = Vector3(sin(time * 71.0), sin(time * 93.0), 0.0) * strength
	var wanted := axle + (VIEWS[view][0] as Vector3) + shake
	# Snap along the track, glide when the view changes.
	position.z = wanted.z if delta <= 0.0 else lerpf(position.z, wanted.z, 1.0 - exp(-12.0 * delta))
	var side := Vector2(wanted.x, wanted.y)
	var now := side if delta <= 0.0 else Vector2(position.x, position.y).lerp(side, 1.0 - exp(-8.0 * delta))
	position.x = now.x
	position.y = now.y
	look_at(axle + (VIEWS[view][1] as Vector3))
