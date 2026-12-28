class_name RivalLook
extends Node3D
## Makes each rival recognisable at a glance, by shape as much as colour. Call
## RivalLook.dress(tractor, trick) once the tractor is in the tree, with the "trick" from
## RunRivals. For "fire" call show_flames() every frame.

var _tractor: TractorView
var _kit: PartKit
var _cannons: Array[CPUParticles3D] = []
var _embers: CPUParticles3D


static func dress(tractor: TractorView, trick: String) -> RivalLook:
	var look := RivalLook.new()
	look._tractor = tractor
	tractor.body().add_child(look)
	look._kit = PartKit.new()
	look._kit.attach(tractor)
	var method := "_" + trick
	if look.has_method(method):
		look.call(method)
	return look


## Big flames out of the back, about 14 m long, when `on`. Harmless embers otherwise.
func show_flames(dt: float, on: bool) -> void:
	for flame in _cannons:
		flame.emitting = on
	if _embers:
		_embers.emitting = not on
	_kit.show_power(0.8, 1.0 if on else 0.0, dt)


## A junk pile heaped on the back, ready to shed.
func _bolts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var colors := ["8a4a24", "5c6068", "3f6fa8", "b9b2a0", "6b3a22"]
	for i in 26:
		var at := Vector3(rng.randf_range(-0.75, 0.75), rng.randf_range(0.9, 1.5) + (1.1 if i < 6 else 0.0) * rng.randf(),
				rng.randf_range(0.35, 1.3))
		var paint := _kit._paint(colors[i % colors.size()], 0.8, 0.3)
		if i % 3 == 0:
			var tyre := Shapes.wheel(self, rng.randf_range(0.2, 0.36), 0.16, at, _kit._paint("1c1c20", 0.95))
			tyre.rotation = Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0)
		else:
			var scrap := Shapes.box(self, Vector3(rng.randf_range(0.15, 0.7), rng.randf_range(0.08, 0.4),
					rng.randf_range(0.15, 0.6)), at, paint)
			scrap.rotation = Vector3(rng.randf(), rng.randf() * 3.0, rng.randf())
	_kit._box(Vector3(1.6, 0.1, 1.2), Vector3(0, 0.75, 0.85), _kit._iron())


## Two open tanks brimming with mud, and a slinger arm.
func _mud() -> void:
	var steel := _kit._paint("7a7f88", 0.5, 0.4)
	var mud := _kit._paint("3d2212", 0.25)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.72, 1.25, 0.75)
		_kit._tube(at + Vector3(0, -0.45, 0), at + Vector3(0, 0.45, 0), 0.46, steel)
		var top := Shapes.post(self, 0.42, 0.1, at + Vector3(0, 0.49, 0), mud)
		top.name = "Mud"
		for i in 4:
			_kit._box(Vector3(0.14, 0.35 + 0.1 * (i % 2), 0.1), at + Vector3(side * 0.44, 0.22, -0.3 + i * 0.2), mud)
	_kit._tube(Vector3(0, 0.9, 0.8), Vector3(0, 2.4, 1.5), 0.08, _kit._iron())
	_kit._tube(Vector3(0, 2.4, 1.5), Vector3(0, 2.55, 1.75), 0.3, mud)


## A crane arm with a gold-toothed claw reaching out ahead, and sacks of loot.
func _thief() -> void:
	var yellow := _kit._paint("ffd12e", 0.45, 0.3)
	_kit._tube(Vector3(0, 1.0, 0.45), Vector3(0, 3.2, -0.2), 0.11, yellow)
	_kit._tube(Vector3(0, 3.2, -0.2), Vector3(0, 2.7, -3.1), 0.09, yellow)
	_kit._tube(Vector3(0, 2.7, -3.1), Vector3(0, 2.2, -3.1), 0.03, _kit._iron())
	for i in 4:
		var turn := TAU * i / 4.0
		var out := Vector3(cos(turn), 0, sin(turn))
		var from := Vector3(0, 2.2, -3.1)
		_kit._tube(from, from + out * 0.45 + Vector3(0, -0.3, 0), 0.06, _kit._chrome())
		_kit._tube(from + out * 0.45 + Vector3(0, -0.3, 0), from + out * 0.2 + Vector3(0, -0.7, 0), 0.045, _kit._chrome())
	for spot: Vector3 in [Vector3(-0.5, 1.0, 0.85), Vector3(0.45, 1.05, 0.95), Vector3(0, 1.45, 0.9)]:
		var sack := SphereMesh.new()
		sack.radius = 0.36
		sack.height = 0.66
		var node := MeshInstance3D.new()
		node.mesh = sack
		node.position = spot
		node.material_override = _kit._paint("b08a4a", 0.95)
		add_child(node)
		_kit._box(Vector3(0.14, 0.18, 0.14), spot + Vector3(0, 0.36, 0), _kit._paint("3a8a3a", 0.8))


## A steel beak low across the nose and side spikes on the wheels.
func _ram() -> void:
	var z := PartKit.NOSE_Z
	for side: float in [-1.0, 1.0]:
		var plate := _kit._box(Vector3(1.5, 0.65, 0.14), Vector3(side * 0.55, -0.05, z - 0.65), _kit._paint("23262c", 0.4, 0.6))
		plate.rotation.y = -side * 0.68
		_kit._tube(Vector3(side * 0.5, 0.0, z + 0.4), Vector3(side * 0.55, -0.05, z - 0.6), 0.1, _kit._iron())
	var tip := _kit._cone(self, 0.24, 1.2, Vector3(0, -0.05, z - 1.65), _kit._chrome())
	tip.rotation.x = -PI / 2.0
	_kit._part_hubs(2)


## Flame cannons out of the back.
func _fire() -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 0.55, 1.35, 0.8)
		_kit._tube(at + Vector3(0, 0, -0.9), at + Vector3(0, 0, 0.35), 0.19, _kit._chrome())
		_kit._tube(at + Vector3(0, 0, 0.35), at + Vector3(0, 0.05, 0.8), 0.28, _kit._paint("1a1a1e", 0.5, 0.5))
		var flame := Puffs.stream(self, at + Vector3(0, 0.05, 0.9), 1.3, 90, 0.75, Puffs.fire(), Vector3(0, -0.02, 1), 19.0)
		flame.local_coords = true
		flame.gravity = Vector3.ZERO
		flame.spread = 6.0
		_cannons.append(flame)
	_embers = Puffs.stream(self, Vector3(0, 1.4, 1.7), 0.22, 14, 0.4, Puffs.fire(), Vector3(0, 0.3, 1), 3.0)
	_kit._box(Vector3(0.9, 0.55, 0.3), Vector3(0, 0.95, 0.35), _kit._paint("e8571b", 0.4, 0.2))


## Two chimneys taller than anything on the track, always belching.
func _smoke() -> void:
	for side: float in [-1.0, 1.0]:
		var from := Vector3(side * 0.55, 0.7, -0.85)
		var to := from + Vector3(side * 0.12, 2.9, 0)
		_kit._tube(from, to, 0.19, _kit._paint("232326", 0.6, 0.4))
		_kit._tube(to, to + Vector3(0, 0.32, 0), 0.3, _kit._paint("101012", 0.6, 0.4))
		var smoke := Puffs.stream(self, to + Vector3(0, 0.45, 0), 0.9, 40, 2.0,
				Puffs.ramp([Color(0.08, 0.07, 0.07, 0.85), Color(0.15, 0.14, 0.14, 0.6), Color(0.3, 0.3, 0.3, 0.0)]),
				Vector3.UP, 2.2)
		smoke.local_coords = false
		smoke.emitting = true


## Long, wide and black like a hearse, with silver rails and lamps.
func _block() -> void:
	var black := _kit._paint("0e0e12", 0.2, 0.3)
	var silver := _kit._chrome()
	_kit._box(Vector3(3.1, 1.25, 1.5), Vector3(0, 1.3, 1.15), black)
	_kit._box(Vector3(2.7, 0.3, 1.3), Vector3(0, 2.07, 1.15), black)
	for side: float in [-1.0, 1.0]:
		_kit._box(Vector3(0.06, 0.08, 1.54), Vector3(side * 1.57, 1.75, 1.15), silver)
		_kit._box(Vector3(0.06, 0.55, 0.9), Vector3(side * 1.56, 1.35, 1.15), _kit._paint("3a2350", 0.2, 0.3))
		_kit._box(Vector3(0.22, 0.3, 0.08), Vector3(side * 1.3, 1.2, 1.93), _kit._paint("ff2a18", 0.3, 0.0, "c01808"))
		_kit._tube(Vector3(side * 1.45, 2.22, 0.45), Vector3(side * 1.45, 2.65, 0.45), 0.09,
				_kit._paint("e8d9ff", 0.3, 0.0, "8a5ad8"))
	_kit._box(Vector3(3.2, 0.16, 0.16), Vector3(0, 0.62, 1.95), silver)
	_kit._box(Vector3(0.1, 0.5, 0.04), Vector3(0, 1.45, 1.92), silver)
	_kit._box(Vector3(0.34, 0.1, 0.04), Vector3(0, 1.55, 1.92), silver)


## Big Bertha: half as big again, with everything on.
func _champion() -> void:
	_tractor.scale = Vector3.ONE * 1.5
	_kit.show_parts(["blower", "duals", "pipes", "gold_rake", "hubs"])
	# A gold crown on the roof.
	var gold := _kit._paint("ffc928", 0.25, 0.7, "4a3200")
	_kit._tube(Vector3(0, 1.64, -0.3), Vector3(0, 1.84, -0.3), 0.46, gold)
	for i in 6:
		var turn := TAU * i / 6.0
		_kit._cone(self, 0.13, 0.42, Vector3(cos(turn) * 0.37, 2.03, -0.3 + sin(turn) * 0.37), gold)
