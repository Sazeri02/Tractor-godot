class_name EngineKit
extends Node3D
## The engines bolted onto the tractor's nose, one set for each step up, with their flames.
## Add it to TractorView.body().

var _flames: Array[CPUParticles3D] = []
var _glow: OmniLight3D
var _jets := false


## Engine set 0 is the plain farm tractor and adds nothing.
func setup(level: int) -> void:
	match level:
		1:
			_block(Vector3(0, 0.98, -1.35), 1.0)
		2:
			_block(Vector3(0, 0.98, -0.95), 1.0)
			_block(Vector3(0, 0.98, -1.85), 1.0)
		3:
			for x: float in [-0.42, 0.42]:
				for z: float in [-0.95, -1.95]:
					_block(Vector3(x, 1.02, z), 1.1)
		4:
			_jets = true
			for x: float in [-0.5, 0.5]:
				_jet(Vector3(x, 1.15, -1.2))
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff8a2a")
	_glow.omni_range = 7.0
	_glow.light_energy = 0.0
	_glow.position = Vector3(0, 1.7, -1.2)
	add_child(_glow)


func show_power(power: float, running: bool) -> void:
	for flame in _flames:
		flame.emitting = running and power > (0.05 if _jets else 0.35)
		flame.initial_velocity_max = (3.0 + 9.0 * power) if _jets else (2.0 + 3.0 * power)
	if _glow and not _flames.is_empty():
		_glow.light_energy = lerpf(_glow.light_energy, power * (2.2 if running else 0.0) * randf_range(0.6, 1.2), 0.4)


## A V8 with a blower and scoop on top and four upright pipes on each side.
func _block(at: Vector3, size: float) -> void:
	var part := Node3D.new()
	part.position = at
	part.scale = Vector3.ONE * size
	add_child(part)
	Shapes.box(part, Vector3(0.42, 0.34, 0.72), Vector3.ZERO, Art.material("iron"))
	Shapes.box(part, Vector3(0.3, 0.2, 0.6), Vector3(0, 0.26, 0), Art.material("metal"))
	Shapes.box(part, Vector3(0.36, 0.2, 0.34), Vector3(0, 0.45, 0.04), Art.material("red"))
	Shapes.box(part, Vector3(0.28, 0.1, 0.04), Vector3(0, 0.46, -0.14), Art.material("black"))
	Shapes.wheel(part, 0.13, 0.05, Vector3(0, 0.2, -0.38), Art.material("rubber")).rotation = Vector3(PI / 2.0, 0, 0)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var pipe := Shapes.post(part, 0.045, 0.62, Vector3(side * 0.34, 0.2, -0.27 + i * 0.18), Art.material("metal"))
			pipe.rotation.z = -side * 0.35
		_flames.append(_flame(part, Vector3(side * 0.46, 0.52, 0), Vector3(side * 0.4, 1, 0.25), 0.26, Vector3(0.03, 0.02, 0.28)))


func _jet(at: Vector3) -> void:
	var part := Node3D.new()
	part.position = at
	add_child(part)
	for piece: Array in [[0.36, 1.5, 0.0, "metal"], [0.42, 0.3, -0.8, "steel_dark"], [0.33, 0.04, -0.96, "black"],
			[0.3, 0.45, 0.95, "iron"], [0.39, 0.12, -0.2, "red"], [0.39, 0.12, 0.45, "red"]]:
		var tube := Shapes.post(part, piece[0], piece[1], Vector3(0, 0, piece[2]), Art.material(piece[3]))
		(tube.mesh as CylinderMesh).radial_segments = 24
		tube.rotation.x = PI / 2.0
	_flames.append(_flame(part, Vector3(0, 0, 1.2), Vector3(0, 0.12, 1), 0.62, Vector3(0.1, 0.1, 0.05)))


func _flame(parent: Node3D, at: Vector3, way: Vector3, size: float, spread: Vector3) -> CPUParticles3D:
	var flame := CPUParticles3D.new()
	flame.mesh = Burst.puff(size)
	flame.position = at
	flame.amount = 34
	flame.lifetime = 0.28
	flame.local_coords = true
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flame.emission_box_extents = spread
	flame.direction = way
	flame.spread = 9.0
	flame.gravity = Vector3.ZERO
	flame.initial_velocity_min = 1.5
	flame.initial_velocity_max = 4.0
	flame.color_ramp = Burst.fire()
	flame.emitting = false
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flame)
	return flame
