class_name TractorView
extends Node3D
## Draws the tractor for whatever PullSim it is shown. It holds no game state, so a
## ghost can be a second TractorView showing a second PullSim (call set_ghost() on it).
##
## The node sits on the ground under the rear axle. Forward is -z.

const REAR_RADIUS := 0.8
const FRONT_RADIUS := 0.38
const WHEELBASE := 2.4
const WHEEL_X := 0.85
const FRONT_WHEEL_X := 0.68
## Where the chain hooks on, measured from the rear axle.
const HITCH := Vector3(0, -0.22, 0.86)
## How far the wheels sink into fully dug dirt.
const SINK := 0.16

var number := 17
## Turn off before adding to the scene to show the tractor empty, as in the garage.
var with_driver := true
## Set before adding to the scene to draw the see-through ghost of an earlier try.
var ghost := false

var _body := Node3D.new()
var _rear_wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _dirt: Array[CPUParticles3D] = []
var _smoke: CPUParticles3D
var _numbers: Array[Label3D] = []


func _ready() -> void:
	# The body tips about the rear axle.
	_body.position.y = REAR_RADIUS
	add_child(_body)
	Art.place(_body, "TractorBody")
	if with_driver:
		Art.place(_body, "Driver")
	for side: float in [-1.0, 1.0]:
		_rear_wheels.append(Art.place(_body, "RearWheel", Vector3(side * WHEEL_X, 0, 0)))
		_front_wheels.append(Art.place(_body, "FrontWheel",
				Vector3(side * FRONT_WHEEL_X, FRONT_RADIUS - REAR_RADIUS, -WHEELBASE)))
		_numbers.append(Art.label(_body, str(number), Vector3(side * 0.392, 0.72, -1.62), side * PI / 2.0, 0.3))
		_dirt.append(_build_dirt_spray(side))
	_build_smoke()
	if ghost:
		set_ghost()


## Repaints the number plates.
func set_number(value: int) -> void:
	number = value
	for plate in _numbers:
		plate.text = str(value)


## Where the chain hooks on, in the world.
func hitch_point(pitch: float) -> Vector3:
	return position + Vector3(0, REAR_RADIUS, 0) + HITCH.rotated(Vector3.RIGHT, maxf(pitch, -0.03))


## Turns this tractor into the see-through blue ghost of an earlier try.
func set_ghost() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.95, 0.9, 0.32)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for node: GeometryInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		node.material_override = glass
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for label: Label3D in _body.find_children("*", "Label3D", true, false):
		label.modulate = Color(0.05, 0.4, 0.4, 0.6)
		label.outline_size = 0
	for spray in _dirt:
		spray.visible = false
	_smoke.visible = false
	var tag := Label3D.new()
	tag.text = "GHOST"
	tag.font_size = 96
	tag.pixel_size = 0.004
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(0.45, 1.0, 0.95)
	tag.outline_modulate = Color(0.04, 0.09, 0.11)
	tag.outline_size = 28
	tag.position = Vector3(0, 2.0, -0.4)
	_body.add_child(tag)


func show_sim(sim: PullSim) -> void:
	position.z = -sim.tractor_x
	position.y = -SINK * sim.track.dug_at(sim.tractor_x)
	_body.rotation.x = maxf(sim.pitch, -0.03)
	for wheel in _rear_wheels:
		wheel.rotation.x = -sim.wheel_angle
	for wheel in _front_wheels:
		wheel.rotation.x = -sim.tractor_x / FRONT_RADIUS

	var slip_speed := sim.wheel_speed * REAR_RADIUS - sim.tractor_v
	var spraying := slip_speed > 0.5 and sim.phase == PullSim.Phase.PULLING
	for spray in _dirt:
		spray.emitting = spraying
		spray.initial_velocity_min = 1.0 + slip_speed * 0.5
		spray.initial_velocity_max = 2.0 + slip_speed * 1.1
	_smoke.emitting = sim.phase != PullSim.Phase.DONE
	_smoke.initial_velocity_min = 0.6 + sim.throttle * 2.0
	_smoke.initial_velocity_max = 0.9 + sim.throttle * 2.6


func _build_dirt_spray(side: float) -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	spray.mesh = Art.mesh("Clod")
	spray.position = Vector3(side * WHEEL_X, 0.14, 0.55)
	spray.amount = 110
	spray.lifetime = 0.9
	spray.local_coords = false
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.24, 0.06, 0.2)
	spray.direction = Vector3(0, 0.75, 1)
	spray.spread = 26.0
	spray.gravity = Vector3(0, -9.8, 0)
	spray.particle_flag_rotate_y = true
	spray.angle_min = -180.0
	spray.angle_max = 180.0
	spray.scale_amount_min = 0.4
	spray.scale_amount_max = 1.5
	spray.emitting = false
	add_child(spray)
	return spray


## Round grey puffs from the stack.
func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 1.0
	var puff := SphereMesh.new()
	puff.radius = 0.1
	puff.height = 0.2
	puff.radial_segments = 7
	puff.rings = 4
	puff.material = material
	_smoke.mesh = puff
	_smoke.position = Vector3(0.12, 2.08, -1.42)
	_smoke.amount = 14
	_smoke.lifetime = 1.3
	_smoke.local_coords = false
	_smoke.direction = Vector3.UP
	_smoke.spread = 8.0
	_smoke.gravity = Vector3(0, 0.5, 1.1)
	var growth := Curve.new()
	growth.max_value = 3.0
	growth.add_point(Vector2(0, 0.8))
	growth.add_point(Vector2(1, 2.4))
	_smoke.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.set_color(0, Color(0.36, 0.37, 0.4, 0.95))
	fade.set_color(1, Color(0.66, 0.68, 0.72, 0.0))
	_smoke.color_ramp = fade
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(_smoke)
