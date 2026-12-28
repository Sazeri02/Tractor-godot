class_name PartKit
extends Node3D
## The wild parts, bolted on where they can be seen. Call attach() once on a TractorView, then
## show_parts() with the ids from Parts.ALL, repeats included: stacked parts grow.
## show_power() each frame lights the flames and spins the fans.

## The tractor's sides, hood top and nose, measured from the rear axle.
const HOOD := 1.05
const NOSE_Z := -2.85

var _tractor: TractorView
var _flames: Array[CPUParticles3D] = []
var _spinning: Array[Node3D] = []
## Pieces that live on the wheels or outside this node, to be removed with the rest.
var _outside: Array[Node] = []
var _paints := {}
var _clock := 0.0


func attach(tractor: TractorView) -> void:
	_tractor = tractor
	tractor.body().add_child(self)


func show_parts(ids: Array) -> void:
	_clear()
	var counts := {}
	for id: String in ids:
		counts[id] = counts.get(id, 0) + 1
	for id: String in counts:
		var method := "_part_" + id
		if has_method(method):
			call(method, counts[id])


func show_power(power: float, heat: float, delta: float) -> void:
	_clock += delta
	for flame in _flames:
		flame.emitting = power > 0.3 or heat > 0.85
		flame.initial_velocity_max = 2.0 + 6.0 * power
	for fan in _spinning:
		fan.rotate_object_local(Vector3.UP, delta * (4.0 + 30.0 * power))


func _clear() -> void:
	for node in get_children() + _outside:
		if is_instance_valid(node):
			node.queue_free()
	_outside.clear()
	_flames.clear()
	_spinning.clear()
	_tractor.set_wheel_size(1.0)
	for wheel in _tractor.wheels():
		wheel.visible = true


func _paint(hex: String, roughness := 0.55, metal := 0.0, glow := "") -> StandardMaterial3D:
	var key := hex + str(roughness) + str(metal) + glow
	if not _paints.has(key):
		var made := Shapes.paint(Color(hex), roughness)
		made.metallic = metal
		if glow != "":
			made.emission_enabled = true
			made.emission = Color(glow)
		_paints[key] = made
	return _paints[key]


func _chrome() -> Material:
	return _paint("c9ccd4", 0.3, 0.6)


func _iron() -> Material:
	return _paint("33333a", 0.55, 0.4)


func _box(size: Vector3, at: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	return Shapes.box(parent if parent else self, size, at, material)


## A tube from one point to another.
func _tube(from: Vector3, to: Vector3, radius: float, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var tube := Shapes.post(parent if parent else self, radius, from.distance_to(to), (from + to) / 2.0, material)
	var way := (to - from).normalized()
	if absf(way.y) < 0.999:
		tube.basis = Basis(Quaternion(Vector3.UP, way))
	return tube


func _cone(parent: Node3D, radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var cone := Shapes.post(parent, radius, height, at, material)
	(cone.mesh as CylinderMesh).top_radius = 0.0
	return cone


func _flame(at: Vector3, way: Vector3, size: float) -> void:
	var flame := Puffs.stream(self, at, size, 30, 0.26, Puffs.fire(), way, 4.0)
	flame.local_coords = true
	flame.gravity = Vector3.ZERO
	flame.spread = 8.0
	_flames.append(flame)


func _grow(count: int) -> float:
	return 1.0 + 0.3 * (count - 1)


## A blower standing out of the hood, with a red scoop.
func _part_blower(count: int) -> void:
	var s := _grow(count)
	var z := -1.55
	_box(Vector3(0.45, 0.28, 0.55) * s, Vector3(0, HOOD + 0.12 * s, z), _chrome())
	for i in 5:
		_box(Vector3(0.49, 0.03, 0.04) * s, Vector3(0, HOOD + 0.12 * s, z - 0.2 * s + i * 0.1 * s), _iron())
	_box(Vector3(0.5, 0.26, 0.42) * s, Vector3(0, HOOD + 0.4 * s, z), _paint("e02a1c", 0.35))
	_box(Vector3(0.4, 0.17, 0.04) * s, Vector3(0, HOOD + 0.4 * s, z - 0.22 * s), _paint("111114"))
	var belt := Shapes.wheel(self, 0.17 * s, 0.08, Vector3(0, HOOD + 0.12 * s, z - 0.32 * s), _iron())
	belt.rotation = Vector3(PI / 2.0, 0, 0)


func _part_nitrous(count: int) -> void:
	for i in mini(count * 2, 6):
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2
		var at := Vector3(side * (0.62 + row * 0.04), 0.5 + row * 0.3, 0.45)
		_tube(at, at + Vector3(0, 0.05, -0.75), 0.14, _paint("1f6fe0", 0.3, 0.3))
		_tube(at + Vector3(0, 0.05, -0.75), at + Vector3(0, 0.06, -0.87), 0.05, _chrome())
		_tube(at + Vector3(0, 0.05, -0.87), Vector3(side * 0.3, HOOD, -1.3), 0.022, _paint("e8e8ee", 0.4))


func _part_jet(count: int) -> void:
	for i in mini(count, 3):
		var at: Vector3 = [Vector3(0, 1.75, 0.35), Vector3(-0.85, 1.3, 0.35), Vector3(0.85, 1.3, 0.35)][i]
		_tube(at + Vector3(0, 0, -0.75), at + Vector3(0, 0, 0.7), 0.33, _chrome())
		_tube(at + Vector3(0, 0, -0.95), at + Vector3(0, 0, -0.75), 0.38, _paint("e02a1c", 0.4))
		_tube(at + Vector3(0, 0, -0.96), at + Vector3(0, 0, -0.93), 0.26, _paint("0c0c10"))
		_tube(at + Vector3(0, 0, 0.7), at + Vector3(0, 0, 0.95), 0.25, _iron())
		_tube(at + Vector3(0, -0.3, 0), Vector3(at.x * 0.5, 0.7, at.z), 0.07, _iron())
		_flame(at + Vector3(0, 0, 1.05), Vector3(0, 0.05, 1), 0.55)


## Four fat chrome stacks each side of the hood.
func _part_pipes(count: int) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var from := Vector3(side * 0.36, 0.75, -1.15 - i * 0.24)
			var to := from + Vector3(side * 0.36, 0.55 + 0.2 * (count - 1), 0.12)
			_tube(from, to, 0.065, _chrome())
			_tube(to, to + Vector3(side * 0.02, 0.05, 0), 0.075, _iron())
			_flame(to + Vector3(0, 0.08, 0), Vector3(side * 0.3, 1, 0.25), 0.22)


## A rusty snail bolted to the side.
func _part_junk_turbo(count: int) -> void:
	for i in mini(count, 2):
		var side := 1.0 if i == 0 else -1.0
		var at := Vector3(side * 0.62, 0.85, -1.75)
		var shell := Shapes.wheel(self, 0.3 * _grow(count), 0.22, at, _paint("8a4a24", 0.8, 0.3))
		Shapes.wheel(self, 0.13, 0.25, at, _paint("141418"))
		shell.name = "Turbo"
		_tube(at + Vector3(0, 0.25, 0), at + Vector3(side * 0.05, 0.85, 0.2), 0.11, _paint("6e3c20", 0.8, 0.3))
		_tube(at + Vector3(side * 0.05, 0.85, 0.2), at + Vector3(side * 0.05, 1.0, 0.45), 0.14, _paint("6e3c20", 0.8, 0.3))
		_flame(at + Vector3(side * 0.05, 1.05, 0.55), Vector3(0, 0.6, 1), 0.28)


func _part_iron_block(count: int) -> void:
	var s := _grow(count)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.2, 0.42, 0.95) * s, Vector3(side * 0.46, 0.55, -1.55), _paint("2c2d33", 0.6, 0.5))
		for i in 5:
			_box(Vector3(0.24 * s, 0.035, 0.95 * s), Vector3(side * 0.46, 0.41 + i * 0.075, -1.55), _iron())


func _part_gold_block(count: int) -> void:
	var s := _grow(count)
	var gold := _paint("ffc928", 0.25, 0.7, "4a3200")
	_box(Vector3(0.4, 0.22, 0.75) * s, Vector3(0, HOOD + 0.08, -2.15), gold)
	for i in 3:
		for side: float in [-1.0, 1.0]:
			_tube(Vector3(side * 0.12, HOOD + 0.15, -1.9 - i * 0.22), Vector3(side * 0.34, HOOD + 0.38, -1.9 - i * 0.22), 0.05, gold)


func _part_nose_weights(count: int) -> void:
	for i in mini(3 + count * 2, 9):
		var x := -0.4 + 0.2 * (i % 5)
		var y := 0.0 if i < 5 else 0.34
		_box(Vector3(0.17, 0.32, 0.3), Vector3(x + (0.1 if i >= 5 else 0.0), y, NOSE_Z - 0.1), _paint("d8a312", 0.6, 0.3))
	_box(Vector3(1.05, 0.08, 0.35), Vector3(0, -0.18, NOSE_Z - 0.02), _iron())


func _part_plow(_count: int) -> void:
	var red := _paint("e2541b", 0.5, 0.2)
	for side: float in [-1.0, 1.0]:
		var blade := _box(Vector3(1.35, 0.8, 0.09), Vector3(side * 0.62, -0.12, NOSE_Z - 0.45), red)
		blade.rotation = Vector3(-0.18, -side * 0.38, 0)
		_box(Vector3(1.35, 0.1, 0.13), Vector3(0, -0.45, 0), _chrome(), blade)
		_tube(Vector3(side * 0.35, -0.1, NOSE_Z + 0.2), Vector3(side * 0.55, -0.15, NOSE_Z - 0.45), 0.07, _iron())


## A wrecking bar across the nose, with gold teeth.
func _part_gold_rake(_count: int) -> void:
	var gold := _paint("ffc928", 0.25, 0.7, "4a3200")
	_tube(Vector3(-1.45, 0.05, NOSE_Z - 0.4), Vector3(1.45, 0.05, NOSE_Z - 0.4), 0.12, gold)
	for i in 9:
		var x := -1.35 + i * 0.3375
		var tooth := _cone(self, 0.09, 0.5, Vector3(x, 0.05, NOSE_Z - 0.72), gold)
		tooth.rotation.x = -PI / 2.0
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.35, 0.0, NOSE_Z + 0.4), Vector3(side * 0.55, 0.05, NOSE_Z - 0.4), 0.08, _iron())


func _part_hubs(count: int) -> void:
	for wheel in _tractor.wheels():
		var rear := absf(wheel.position.z) < 0.5
		var side := signf(wheel.position.x)
		var reach := (0.45 if rear else 0.3) + 0.12 * (count - 1)
		var hub := Node3D.new()
		hub.position.x = side * (0.3 if rear else 0.17)
		wheel.add_child(hub)
		_outside.append(hub)
		var cone := _cone(hub, 0.13, reach, Vector3(side * reach / 2.0, 0, 0), _chrome())
		cone.rotation.z = -side * PI / 2.0
		for i in 6:
			var turn := TAU * i / 6.0
			var out := Vector3(0, cos(turn), sin(turn)) * (0.34 if rear else 0.2)
			var spike := _cone(hub, 0.06, reach * 0.6, out + Vector3(side * reach * 0.3, 0, 0), _chrome())
			spike.rotation.z = -side * PI / 2.0


## A second pair of rear tyres outside the first, all of them bigger.
func _part_duals(count: int) -> void:
	_tractor.set_wheel_size(1.12 + 0.1 * (count - 1))
	var wheels := _tractor.wheels()
	for i in 2:
		var wheel := wheels[i] as MeshInstance3D
		var side := signf(wheel.position.x)
		var extra := MeshInstance3D.new()
		extra.mesh = wheel.mesh
		extra.position = Vector3(side * 0.62, 0, 0)
		wheel.add_child(extra)
		_outside.append(extra)


func _part_skinnies(_count: int) -> void:
	var wheels := _tractor.wheels()
	for i in [2, 3]:
		var front: Node3D = wheels[i]
		front.visible = false
		var thin := Node3D.new()
		thin.position = front.position
		add_child(thin)
		Shapes.wheel(thin, 0.56, 0.09, Vector3.ZERO, _paint("17171a", 0.9))
		Shapes.wheel(thin, 0.4, 0.11, Vector3.ZERO, _chrome())
		Shapes.wheel(thin, 0.1, 0.14, Vector3.ZERO, _iron())


## Gold bars sticking out behind the rear axle, on little wheels.
func _part_bars(count: int) -> void:
	for side: float in [-1.0, 1.0]:
		var end := Vector3(side * 0.62, -0.28, 1.7 + 0.2 * (count - 1))
		_tube(Vector3(side * 0.45, 0.0, 0.3), end, 0.065, _paint("e8b21c", 0.45, 0.3))
		_tube(Vector3(side * 0.45, 0.55, 0.3), end, 0.045, _paint("e8b21c", 0.45, 0.3))
		Shapes.wheel(self, 0.15, 0.12, end, _paint("17171a", 0.9))


func _part_water(count: int) -> void:
	var tank := _paint("2aa7d8", 0.25, 0.2)
	_tube(Vector3(-0.55, 1.55, 0.75), Vector3(0.55, 1.55, 0.75), 0.27 * _grow(count), tank)
	for side: float in [-1.0, 1.0]:
		_tube(Vector3(side * 0.45, 1.55, 0.75), Vector3(side * 0.45, 0.7, 0.55), 0.04, _iron())
		_tube(Vector3(side * 0.3, 1.55, 0.6), Vector3(side * 0.34, HOOD + 0.12, -1.6), 0.028, tank)


func _part_radiator(count: int) -> void:
	var s := _grow(count)
	for side: float in [-1.0, 1.0]:
		var basket := _box(Vector3(0.08, 0.4, 0.8), Vector3(side * 0.62 * s, -0.2, NOSE_Z - 0.1), _chrome())
		basket.rotation.y = side * 0.25
	_box(Vector3(1.3 * s, 0.07, 0.8), Vector3(0, -0.42, NOSE_Z - 0.1), _iron())
	var fan := Node3D.new()
	fan.position = Vector3(0, 0.45, NOSE_Z - 0.08)
	fan.rotation.x = PI / 2.0
	add_child(fan)
	for i in 4:
		_box(Vector3(0.13, 0.02, 0.36), Vector3.ZERO, _chrome(), fan).rotation.y = PI / 4.0 * i
	_spinning.append(fan)


func _part_ether(count: int) -> void:
	for i in mini(count, 3):
		var at := Vector3(-0.42 - i * 0.14, HOOD - 0.05, -2.3)
		_tube(at, at + Vector3(0, 0.45, 0), 0.075, _paint("e8e23a", 0.3, 0.2))
		_tube(at + Vector3(0, 0.45, 0), at + Vector3(0, 0.55, 0), 0.03, _paint("d22a1c"))


func _part_redline_cam(_count: int) -> void:
	var at := Vector3(0.42, HOOD + 0.55, -0.95)
	_tube(Vector3(0.36, HOOD - 0.2, -0.95), at, 0.03, _iron())
	_box(Vector3(0.2, 0.17, 0.26), at, _paint("17171a", 0.4))
	_tube(at + Vector3(0, 0, -0.13), at + Vector3(0, 0, -0.22), 0.06, _chrome())
	_box(Vector3(0.06, 0.06, 0.02), at + Vector3(0.05, 0.05, 0.14), _paint("ff2015", 0.4, 0.0, "ff2015"))


func _part_duct_tape(count: int) -> void:
	var tape := _paint("a9adb3", 0.35, 0.4)
	for i in mini(2 + count, 6):
		var strip := _box(Vector3(0.82, 0.55, 0.12), Vector3(0, 0.78, -1.05 - i * 0.3), tape)
		strip.rotation = Vector3(0, 0, (i % 3 - 1) * 0.1)


## A big red and silver horseshoe held out over the nose, humming.
func _part_magnet(count: int) -> void:
	var s := _grow(count)
	var red := _paint("e0241a", 0.35, 0.3)
	var at := Vector3(0, 1.65, NOSE_Z - 0.1)
	var last := Vector3.ZERO
	for i in 9:
		var turn := PI * i / 8.0
		var here := at + Vector3(cos(turn) * 0.55, 0, sin(turn) * 0.55) * s
		if i > 0:
			_tube(last, here, 0.15 * s, red)
		last = here
	for side: float in [-1.0, 1.0]:
		var end := at + Vector3(side * 0.55 * s, 0, 0)
		_tube(end, end + Vector3(0, 0, -0.45 * s), 0.15 * s, red)
		_tube(end + Vector3(0, 0, -0.45 * s), end + Vector3(0, 0, -0.75 * s), 0.16 * s, _chrome())
	_tube(Vector3(0, 0.9, NOSE_Z + 0.35), at + Vector3(0, 0, 0.55 * s), 0.08, _iron())


func _part_grease(_count: int) -> void:
	var at := Vector3(-0.7, 0.55, 0.55)
	_tube(at, at + Vector3(0, 0.55, 0), 0.22, _paint("2f8f46", 0.4, 0.2))
	_tube(at + Vector3(0, 0.55, 0), at + Vector3(0, 0.62, 0), 0.23, _paint("e8e23a", 0.4))


func _part_decals(count: int) -> void:
	var colors := ["ffd12e", "3fc4ff", "5ee06a", "ffffff"]
	for side: float in [-1.0, 1.0]:
		for i in mini(2 + count, 4):
			_box(Vector3(0.015, 0.16, 0.24), Vector3(side * 0.4, 0.86 - (i % 2) * 0.2, -1.2 - i * 0.3), _paint(colors[i]))
