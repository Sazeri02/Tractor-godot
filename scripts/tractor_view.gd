class_name TractorView
extends Node3D
## Draws the tractor for whatever PullSim it is shown. It holds no game state, so a
## ghost can be a second TractorView showing a second PullSim.
##
## The node sits on the ground under the rear axle. Forward is -z.

const REAR_RADIUS := 0.8
const FRONT_RADIUS := 0.38
const WHEELBASE := 2.4
const WHEEL_X := 0.85
## How far the wheels sink into fully dug dirt.
const SINK := 0.16

## Set before adding to the scene: a see-through tractor with no dirt or smoke.
var ghost := false

var _body := Node3D.new()
var _rear_wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _dirt: Array[CPUParticles3D] = []
var _smoke: CPUParticles3D
var _smoke_material: StandardMaterial3D


func _ready() -> void:
	# The body tips about the rear axle.
	_body.position.y = REAR_RADIUS
	add_child(_body)
	_build_body()
	for side: float in [-1.0, 1.0]:
		_rear_wheels.append(_build_rear_wheel(side))
		_front_wheels.append(_build_front_wheel(side))
		_dirt.append(_build_dirt_spray(side))
	_build_smoke()
	if ghost:
		_make_ghost()


func show_sim(sim: PullSim) -> void:
	position.z = -sim.tractor_x
	position.y = -SINK * sim.track.dug_at(sim.tractor_x)
	_body.rotation.x = maxf(sim.pitch, -0.03)
	for wheel in _rear_wheels:
		wheel.rotation.x = -sim.wheel_angle
	for wheel in _front_wheels:
		wheel.rotation.x = -sim.tractor_x / FRONT_RADIUS

	if ghost:
		return
	var slip_speed := sim.wheel_speed * REAR_RADIUS - sim.tractor_v
	var spraying := slip_speed > 0.5 and sim.phase == PullSim.Phase.PULLING
	for spray in _dirt:
		spray.emitting = spraying
		spray.initial_velocity_min = 1.0 + slip_speed * 0.8
		spray.initial_velocity_max = 2.0 + slip_speed * 1.6
	# Black smoke when the throttle is open and the engine is being dragged down.
	var strain := sim.throttle * clampf(1.6 - sim.engine_rpm() / 1700.0, 0.0, 1.0)
	_smoke.initial_velocity_min = 1.0 + sim.throttle * 3.0
	_smoke.initial_velocity_max = 1.5 + sim.throttle * 4.0
	_smoke_material.albedo_color = Color(0.1, 0.1, 0.1, 0.08 + 0.2 * sim.throttle + 0.5 * strain)


func _make_ghost() -> void:
	var teal := Shapes.paint(Color(0.28, 0.91, 0.85, 0.32))
	teal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	teal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for node: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		node.material_override = teal
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node: CPUParticles3D in find_children("*", "CPUParticles3D", true, false):
		node.emitting = false
		node.hide()
	var tag := Label3D.new()
	tag.text = "GHOST"
	tag.modulate = HudStyle.GHOST
	tag.font_size = 72
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y = 2.9
	add_child(tag)


func _build_body() -> void:
	var red := Shapes.paint(Color(0.66, 0.13, 0.09), 0.45)
	var iron := Shapes.paint(Color(0.17, 0.17, 0.18))
	var seat := Shapes.paint(Color(0.12, 0.1, 0.09))
	var shirt := Shapes.paint(Color(0.22, 0.36, 0.55))
	var skin := Shapes.paint(Color(0.8, 0.6, 0.47))
	Shapes.box(_body, Vector3(0.5, 0.42, 2.5), Vector3(0, -0.02, -1.05), iron)
	Shapes.box(_body, Vector3(0.62, 0.6, 1.55), Vector3(0, 0.42, -1.75), red)
	Shapes.box(_body, Vector3(0.56, 0.5, 0.06), Vector3(0, 0.4, -2.55), iron)
	Shapes.box(_body, Vector3(0.7, 0.18, 0.5), Vector3(0, 0.62, -0.8), red)
	Shapes.wheel(_body, 0.14, 1.45, Vector3.ZERO, iron)
	for side: float in [-1.0, 1.0]:
		var fender := Shapes.box(_body, Vector3(0.42, 0.05, 1.0), Vector3(side * WHEEL_X, 0.92, 0.0), red)
		fender.rotation.x = 0.12
		# Wheelie bars.
		Shapes.box(_body, Vector3(0.07, 0.07, 1.35), Vector3(side * 0.32, -0.42, 0.62), iron)
	Shapes.post(_body, 0.05, 0.9, Vector3(0.12, 1.1, -1.6), iron)
	Shapes.wheel(_body, 0.06, 1.1, Vector3(0, -0.42, -WHEELBASE), iron)
	# Drawbar.
	Shapes.box(_body, Vector3(0.14, 0.08, 0.9), Vector3(0, 0.52 - REAR_RADIUS, 0.35), iron)
	# Driver.
	Shapes.box(_body, Vector3(0.5, 0.08, 0.45), Vector3(0, 0.62, 0.1), seat)
	Shapes.box(_body, Vector3(0.44, 0.6, 0.28), Vector3(0, 0.96, 0.12), shirt)
	Shapes.box(_body, Vector3(0.4, 0.16, 0.6), Vector3(0, 0.7, -0.2), iron)
	Shapes.box(_body, Vector3(0.24, 0.26, 0.24), Vector3(0, 1.42, 0.1), skin)
	Shapes.box(_body, Vector3(0.28, 0.08, 0.36), Vector3(0, 1.57, 0.05), red)
	Shapes.post(_body, 0.03, 0.55, Vector3(0, 0.95, -0.55), iron).rotation.x = -0.6


func _build_rear_wheel(side: float) -> Node3D:
	var hub := Node3D.new()
	hub.position = Vector3(side * WHEEL_X, 0, 0)
	_body.add_child(hub)
	var rubber := Shapes.paint(Color(0.07, 0.07, 0.07), 0.95)
	var rim := Shapes.paint(Color(0.82, 0.78, 0.66))
	Shapes.wheel(hub, REAR_RADIUS - 0.05, 0.44, Vector3.ZERO, rubber)
	Shapes.wheel(hub, 0.42, 0.46, Vector3.ZERO, rim)
	# Tread bars and wheel bolts make the spinning easy to see.
	for i in 18:
		var angle := TAU * i / 18.0
		var bar := Shapes.box(hub, Vector3(0.44, 0.09, 0.07),
				Vector3(0, cos(angle), sin(angle)) * (REAR_RADIUS - 0.04), rubber)
		bar.rotation = Vector3(angle, 0, 0)
		if i % 3 == 0:
			var bolt := Shapes.box(hub, Vector3(0.5, 0.1, 0.1),
					Vector3(0, cos(angle), sin(angle)) * 0.26, rubber)
			bolt.rotation.x = angle
	return hub


func _build_front_wheel(side: float) -> Node3D:
	var hub := Node3D.new()
	hub.position = Vector3(side * 0.55, FRONT_RADIUS - REAR_RADIUS, -WHEELBASE)
	_body.add_child(hub)
	Shapes.wheel(hub, FRONT_RADIUS, 0.18, Vector3.ZERO, Shapes.paint(Color(0.07, 0.07, 0.07), 0.95))
	Shapes.wheel(hub, 0.2, 0.2, Vector3.ZERO, Shapes.paint(Color(0.82, 0.78, 0.66)))
	return hub


func _build_dirt_spray(side: float) -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	var clod := BoxMesh.new()
	clod.size = Vector3(0.09, 0.07, 0.08)
	clod.material = Shapes.paint(Color(0.24, 0.15, 0.09), 1.0)
	spray.mesh = clod
	spray.position = Vector3(side * WHEEL_X, 0.12, 0.35)
	spray.amount = 70
	spray.lifetime = 1.0
	spray.local_coords = false
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.2, 0.04, 0.1)
	spray.direction = Vector3(0, 0.9, 1)
	spray.spread = 18.0
	spray.gravity = Vector3(0, -9.8, 0)
	spray.angular_velocity_max = 500.0
	spray.scale_amount_min = 0.4
	spray.scale_amount_max = 1.5
	spray.emitting = false
	add_child(spray)
	return spray


func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke_material = Shapes.paint(Color(0.1, 0.1, 0.1, 0.2), 1.0)
	_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var puff := SphereMesh.new()
	puff.radius = 0.09
	puff.height = 0.18
	puff.radial_segments = 8
	puff.rings = 4
	puff.material = _smoke_material
	_smoke.mesh = puff
	_smoke.position = Vector3(0.12, 1.6, -1.6)
	_smoke.amount = 40
	_smoke.lifetime = 1.1
	_smoke.local_coords = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 6.0
	_smoke.gravity = Vector3(0.4, 0.6, 0.8)
	var growth := Curve.new()
	growth.max_value = 4.0
	growth.add_point(Vector2(0, 0.7))
	growth.add_point(Vector2(0.7, 3.2))
	growth.add_point(Vector2(1, 0))
	_smoke.scale_amount_curve = growth
	_body.add_child(_smoke)
