class_name Puffs
extends RefCounted
## Soft round particles for smoke, dust and fire.

static var _meshes := {}


static func quad(size: float, glow := false) -> QuadMesh:
	var key := "%.2f%s" % [size, glow]
	if not _meshes.has(key):
		var soft := Gradient.new()
		soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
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
		if glow:
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var mesh := QuadMesh.new()
		mesh.size = Vector2(size, size)
		mesh.material = material
		_meshes[key] = mesh
	return _meshes[key]


static func ramp(colors: Array[Color]) -> Gradient:
	var made := Gradient.new()
	made.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	made.colors = PackedColorArray(colors)
	return made


static func fire() -> Gradient:
	return ramp([Color(1, 0.93, 0.55, 0.95), Color(1, 0.5, 0.08, 0.85), Color(0.35, 0.07, 0.03, 0.0)])


## A stream that keeps coming while `emitting` is set.
static func stream(parent: Node3D, at: Vector3, size: float, amount: int, seconds: float, colors: Gradient,
		way := Vector3.UP, speed := 2.0, glow := false) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.mesh = quad(size, glow)
	particles.position = at
	particles.amount = amount
	particles.lifetime = seconds
	particles.direction = way
	particles.spread = 12.0
	particles.gravity = Vector3(0, 0.6, 0)
	particles.initial_velocity_min = speed * 0.6
	particles.initial_velocity_max = speed
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.3
	particles.color_ramp = colors
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	return particles


## One burst that cleans itself away.
static func burst(parent: Node3D, at: Vector3, size: float, amount: int, speed: float, seconds: float,
		colors: Gradient, falls := 3.0, glow := false) -> void:
	var cloud := stream(parent, at, size, amount, seconds, colors, Vector3.UP, speed, glow)
	cloud.one_shot = true
	cloud.explosiveness = 0.95
	cloud.spread = 80.0
	cloud.gravity = Vector3(0, -falls, 0)
	cloud.initial_velocity_min = speed * 0.25
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.5
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)
