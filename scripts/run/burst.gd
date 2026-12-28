class_name Burst
extends RefCounted
## One-off clouds of dust, fire, straw or sparks.

static var _puffs := {}


## A soft round spot that faces the camera.
static func puff(size: float) -> QuadMesh:
	if not _puffs.has(size):
		var soft := Gradient.new()
		soft.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = soft
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var quad := QuadMesh.new()
		quad.size = Vector2(size, size)
		quad.material = material
		_puffs[size] = quad
	return _puffs[size]


static func fire() -> Gradient:
	return _ramp([Color(1, 0.95, 0.6, 0.95), Color(1, 0.55, 0.1, 0.8), Color(0.45, 0.1, 0.05, 0.0)])


static func _ramp(colors: Array[Color]) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray(colors)
	return ramp


## Throws up a cloud and cleans it away afterwards.
static func throw(parent: Node3D, at: Vector3, color: Color, count: int, size: float, speed: float, seconds := 0.9,
		falls := 4.0, behind := false) -> void:
	var cloud := CPUParticles3D.new()
	cloud.mesh = puff(size)
	cloud.position = at
	cloud.one_shot = true
	cloud.sorting_offset = -6.0 if behind else 0.0
	cloud.explosiveness = 0.95
	cloud.amount = count
	cloud.lifetime = seconds
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.6
	cloud.direction = Vector3.UP
	cloud.spread = 75.0
	cloud.gravity = Vector3(0, -falls, 0)
	cloud.initial_velocity_min = speed * 0.3
	cloud.initial_velocity_max = speed
	cloud.scale_amount_min = 0.5
	cloud.scale_amount_max = 1.4
	cloud.color_ramp = fire() if color == Color.ORANGE_RED \
			else _ramp([color, Color(color, color.a * 0.8), Color(color, 0.0)])
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cloud)
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)
