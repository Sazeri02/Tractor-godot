class_name TractorView
extends Node3D
## Draws the tractor for whatever PullSim it is shown. It holds no game state, so a
## ghost can be a second TractorView showing a second PullSim (call set_ghost() on it).
##
## The node sits on the ground under the rear axle. Forward is -z.

const REAR_RADIUS := 0.86
const FRONT_RADIUS := 0.566
const WHEELBASE := 2.26
const WHEEL_X := 0.94
const RIM := Color("d9cba6")
const FRONT_WHEEL_X := 0.955
## Where the chain hooks on, measured from the rear axle.
const HITCH := Vector3(0, -0.3, 0.75)
## How far the wheels sink into fully dug dirt.
const SINK := 0.16

var number := 17
## Turn off before adding to the scene to show the tractor empty, as in the garage.
var with_driver := true
## Which lane it drives in, in metres right of the middle.
var lane := 0.0
## Where in the dug dirt the wheels run, for a tractor that can steer.
var steered := 0.0
## Turn off before adding to the scene for a tractor that can tip right over.
var with_bars := true
## Set before adding to the scene to paint this one tractor differently from the player's.
var other_paint := Color.TRANSPARENT
## Set before adding to the scene to draw the see-through ghost of an earlier try.
var ghost := false

var _body := Node3D.new()
var _rear_wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _dirt: Array[CPUParticles3D] = []
var _smoke: CPUParticles3D
var _numbers: Array[Label3D] = []
var _dust: CPUParticles3D
var _slams: Array[CPUParticles3D] = []
var _last_hits := Vector2.ZERO
var _clock := 0.0


func _ready() -> void:
	# The body tips about the rear axle.
	_body.position.y = REAR_RADIUS
	add_child(_body)
	Art.place(_body, "TractorBody")
	if with_driver:
		Art.place(_body, "Driver")
	for side: float in [-1.0, 1.0]:
		var end := "L" if side < 0.0 else "R"
		_rear_wheels.append(Art.place(_body, "RearWheel" + end, Vector3(side * WHEEL_X, 0, 0)))
		_front_wheels.append(Art.place(_body, "FrontWheel" + end,
				Vector3(side * FRONT_WHEEL_X, FRONT_RADIUS - REAR_RADIUS, -WHEELBASE)))
		_numbers.append(Art.label(_body, str(number), Vector3(side * 0.39, 0.66, -1.85), side * PI / 2.0, 0.26))
		_dirt.append(_build_dirt_spray(side))
	if with_bars:
		_build_bars()
	_build_smoke()
	_build_dust()
	# Behind for the wheelie bars, in front for the nose.
	for z: float in [1.0, -WHEELBASE]:
		_slams.append(_build_slam(z))
	# Cream rims. Each tyre gets its own paint, so each can squash on its own.
	for wheel: MeshInstance3D in _rear_wheels + _front_wheels:
		for i in wheel.mesh.get_surface_count():
			var from := wheel.mesh.surface_get_material(i) as ShaderMaterial
			if from and from.shader == Art.SKIN:
				var own: ShaderMaterial = from.duplicate()
				own.set_shader_parameter("paint", RIM)
				wheel.set_surface_override_material(i, own)
	# Cream number plates, and iron weights hung on the nose.
	var plate := Shapes.paint(Color("e9dcbb"), 0.7)
	var iron := Shapes.paint(Color("55565c"), 0.5)
	for side: float in [-1.0, 1.0]:
		Shapes.box(_body, Vector3(0.02, 0.34, 0.42), Vector3(side * 0.375, 0.66, -1.85), plate)
		Shapes.box(_body, Vector3(0.2, 0.36, 0.22), Vector3(side * 0.12, -0.02, -2.98), iron)
	if ghost:
		set_ghost()
	elif other_paint.a > 0.0:
		_repaint()


## Extra shake on top of the engine's own, for EngineDanger.
var extra_shake := Vector3.ZERO
var _wheel_scale := 1.0
var _lift := 0.0
var _slumped := false


func wheels() -> Array[Node3D]:
	return _rear_wheels + _front_wheels


## Bigger or smaller rear tyres. The body rides up to suit them.
func set_wheel_size(size: float) -> void:
	_wheel_scale = size
	_lift = REAR_RADIUS * (size - 1.0)
	for wheel in _rear_wheels:
		wheel.scale = Vector3.ONE * size


## A wrecked tractor sits on its belly, leaning.
func slump() -> void:
	_slumped = true
	_smoke.emitting = false
	_dust.emitting = false
	for spray in _dirt:
		spray.emitting = false


## Repaints the number plates.
func set_number(value: int) -> void:
	number = value
	for plate in _numbers:
		plate.text = str(value)


## The wheelie bars. Their ends touch the ground just as the simulation says they hit.
func _build_bars() -> void:
	var paint := Shapes.paint(Color("e8b21c"))
	var rubber := Shapes.paint(Color("28252a"), 1.0)
	for side: float in [-1.0, 1.0]:
		var bar := Shapes.box(_body, Vector3(0.09, 0.09, 1.3), Vector3(side * 0.48, -0.16, 0.92), paint)
		bar.rotation.x = 0.06
		Shapes.wheel(_body, 0.12, 0.12, Vector3(side * 0.48, -0.2, 1.52), rubber)


func _repaint() -> void:
	var swaps := {Art.material("red"): other_paint, Art.material("red_dark"): other_paint.darkened(0.3)}
	for material: ShaderMaterial in swaps.keys():
		var painted: ShaderMaterial = material.duplicate()
		painted.set_shader_parameter("color", swaps[material])
		swaps[material] = painted
	for node: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		# The rims stay cream.
		if node in _rear_wheels or node in _front_wheels:
			continue
		for i in node.mesh.get_surface_count():
			var from := node.mesh.surface_get_material(i) as ShaderMaterial
			var paint: Material = swaps.get(from)
			if from and from.shader == Art.SKIN:
				paint = from.duplicate()
				(paint as ShaderMaterial).set_shader_parameter("paint", other_paint)
			if paint:
				node.set_surface_override_material(i, paint)


## Turns this tractor into the see-through blue ghost of an earlier try.
func set_ghost() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.2, 0.9, 0.88, 0.45)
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
	_dust.visible = false
	for slam in _slams:
		slam.visible = false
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


## Where to bolt on parts that tip with the tractor. The middle is the rear axle.
func body() -> Node3D:
	return _body


func show_sim(sim: PullSim) -> void:
	if _slumped:
		_body.position = Vector3(0, REAR_RADIUS * 0.55, 0)
		_body.rotation = Vector3(-0.05, 0.0, 0.14)
		return
	var dug := sim.track.dug_at(sim.tractor_x, steered - WHEEL_X) \
			+ sim.track.dug_at(sim.tractor_x, steered + WHEEL_X)
	var ground := sim.track.height_at(sim.tractor_x)
	var sinks := [_of(sim, "sink_left", -1.0), _of(sim, "sink_right", -1.0)]
	# A tractor that digs goes down as a whole, and leans to the deeper side.
	var down: float = (sinks[0] + sinks[1]) / 2.0 if sinks[0] >= 0.0 else SINK * dug / 2.0
	position = Vector3(lane, ground - down, -sim.tractor_x)
	# With the nose down the front wheels follow the ground.
	var front := sim.track.height_at(sim.tractor_x + WHEELBASE) - ground
	var tilt := sim.pitch + atan2(front, WHEELBASE) * (1.0 - clampf(sim.nose() * 4.0, 0.0, 1.0))
	_body.rotation.x = tilt
	# The engine shakes the whole machine, most when it is labouring.
	_clock += 1.0 / 60.0
	var lugging := clampf((1800.0 - sim.engine_rpm()) / 1000.0, 0.0, 1.0) * sim.throttle
	var shudder := 0.004 + 0.008 * sim.throttle + 0.014 * lugging
	_body.position = Vector3(sin(_clock * 67.0) * shudder * 0.6, REAR_RADIUS + _lift - sim.squat + sin(_clock * 89.0) * shudder, 0.0) + extra_shake
	var load_now := _of(sim, "engine_load", sim.throttle)
	# Positive lean lifts the right side.
	_body.rotation.z = _of(sim, "lean", 0.0)
	for i in _rear_wheels.size():
		var wheel := _rear_wheels[i] as MeshInstance3D
		wheel.rotation.x = -sim.wheel_angle
		# The tires squash instead of sinking into the ground.
		wheel.position.y = sim.squat
		var pressed := clampf(0.25 + load_now * 0.6 + sim.squat * 3.0, 0.0, 1.0)
		for surface in wheel.mesh.get_surface_count():
			var rubber := wheel.get_surface_override_material(surface) as ShaderMaterial
			if rubber:
				rubber.set_shader_parameter("squash", pressed)
				rubber.set_shader_parameter("floor_y", position.y)
	for wheel in _front_wheels:
		wheel.rotation.x = -sim.tractor_x / FRONT_RADIUS

	var slip_speed := sim.wheel_speed * REAR_RADIUS - sim.tractor_v
	var spraying := slip_speed > 0.5 and sim.phase == PullSim.Phase.PULLING
	for spray in _dirt:
		spray.emitting = spraying
		spray.initial_velocity_min = 1.0 + slip_speed * 0.5
		spray.initial_velocity_max = 2.0 + slip_speed * 1.1
		spray.scale_amount_max = 0.9 + clampf(slip_speed * 0.15, 0.0, 0.7)
	var hits := Vector2(Feel.number(sim, "bar_hit"), Feel.number(sim, "nose_hit"))
	for i in 2:
		if hits[i] > _last_hits[i] + 0.15:
			_slams[i].scale_amount_max = 1.0 + hits[i] * 1.6
			_slams[i].initial_velocity_max = 2.0 + hits[i] * 4.0
			_slams[i].restart()
	_last_hits = hits
	_dust.emitting = sim.phase == PullSim.Phase.PULLING and (spraying or sim.tractor_v > 0.6)
	_dust.scale_amount_max = 1.0 + clampf(slip_speed * 0.3, 0.0, 1.5)
	_smoke.emitting = sim.phase != PullSim.Phase.DONE
	_smoke.initial_velocity_min = 0.6 + sim.throttle * 2.0
	_smoke.initial_velocity_max = 0.9 + sim.throttle * 2.6
	# Black and thick when the engine is dragged down.
	var black := _of(sim, "smoke", clampf(lugging * 1.6, 0.0, 1.0))
	_smoke.color = Color(1, 1, 1, 0.7).lerp(Color(0.13, 0.12, 0.11, 1.0), black)
	_smoke.scale_amount_max = 1.0 + black * 2.2


## A value only some sims have.
static func _of(sim: PullSim, name: String, otherwise: float) -> float:
	var value: Variant = sim.get(name)
	return float(value) if value != null else otherwise


func _build_dirt_spray(side: float) -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	spray.mesh = Art.mesh("Clod")
	spray.position = Vector3(side * WHEEL_X, 0.14, 0.55)
	spray.amount = 220
	spray.lifetime = 1.1
	spray.local_coords = false
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(0.24, 0.06, 0.2)
	spray.direction = Vector3(0, 0.75, 1)
	spray.spread = 26.0
	spray.gravity = Vector3(0, -9.8, 0)
	spray.particle_flag_rotate_y = true
	spray.angle_min = -180.0
	spray.angle_max = 180.0
	spray.scale_amount_min = 0.3
	spray.scale_amount_max = 1.5
	spray.emitting = false
	add_child(spray)
	return spray


## A soft round puff that faces the camera, so smoke and dust do not look like balls.
func _puff(size: float, lit: bool) -> QuadMesh:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = soft
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	if not lit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


## A one-off ring of dust, bigger than the trail so it reads from behind.
func _build_slam(z: float) -> CPUParticles3D:
	var slam := CPUParticles3D.new()
	slam.mesh = _puff(0.9, false)
	slam.position = Vector3(0, 0.15, z)
	slam.emitting = false
	slam.one_shot = true
	slam.explosiveness = 0.95
	slam.amount = 28
	slam.lifetime = 0.8
	slam.local_coords = false
	slam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	slam.emission_box_extents = Vector3(1.1, 0.05, 0.2)
	slam.direction = Vector3.UP
	slam.spread = 80.0
	slam.gravity = Vector3(0, -2.0, 0)
	slam.initial_velocity_min = 1.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.82, 0.56, 0.38, 0.75))
	fade.set_color(1, Color(0.85, 0.62, 0.45, 0.0))
	slam.color_ramp = fade
	slam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slam)
	return slam


## A low cloud of clay dust thrown up behind the rear wheels.
func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.mesh = _puff(0.8, false)
	_dust.position = Vector3(0, 0.25, 0.7)
	_dust.amount = 36
	_dust.lifetime = 1.6
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(1.0, 0.1, 0.3)
	_dust.direction = Vector3(0, 0.5, 1)
	_dust.spread = 35.0
	_dust.gravity = Vector3(0, 0.3, 0)
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.4
	_dust.scale_amount_min = 0.6
	var growth := Curve.new()
	growth.max_value = 3.0
	growth.add_point(Vector2(0, 0.6))
	growth.add_point(Vector2(1, 2.6))
	_dust.scale_amount_curve = growth
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.42, 0.27, 0.42))
	fade.set_color(1, Color(0.8, 0.55, 0.38, 0.0))
	_dust.color_ramp = fade
	_dust.emitting = false
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)


## Round grey puffs from the stack.
func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.mesh = _puff(0.34, true)
	_smoke.position = Vector3(0.38, 1.7, -1.62)
	_smoke.amount = 60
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
	fade.set_color(0, Color(0.3, 0.29, 0.29, 0.7))
	fade.set_color(1, Color(0.6, 0.58, 0.56, 0.0))
	_smoke.color_ramp = fade
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(_smoke)
