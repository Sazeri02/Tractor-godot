class_name TrackThings
extends Node3D
## Draws what stands on the track in a run, and throws it about when it is hit.

const STRAW := Color("d9b04a")
const EDGE := 6.1

## Pieces in the air: {node, speed, spin}.
var _flying: Array[Dictionary] = []
var _placed := Node3D.new()
## The rival's mark: a banner across the track.
var _mark := Node3D.new()
var _mark_words := Label3D.new()
var _cloth: StandardMaterial3D
## Things the rival threw, on their way: {node, from, to, left}.
var _coming: Array[Dictionary] = []


func _ready() -> void:
	add_child(_placed)
	_build_mark()
	# Bales down both sides show how wide the track is.
	var spots: Array[Transform3D] = []
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _bale_mesh()
	var x := -4.0
	while x < 285.0:
		for side: float in [-1.0, 1.0]:
			spots.append(Transform3D(Basis(Vector3.UP, PI / 2.0 + randf_range(-0.06, 0.06)), Vector3(side * EDGE, 0.3, -x)))
		x += 1.75
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var row := MultiMeshInstance3D.new()
	row.multimesh = many
	row.material_override = _straw()
	add_child(row)


func use(sim: RunSim) -> void:
	_flying.clear()
	_coming.clear()
	for old in _placed.get_children():
		old.queue_free()
	for item in sim.items:
		_build(item)
	show_mark(sim)


## Puts the banner where the mark is now, green once it is passed.
func show_mark(sim: RunSim) -> void:
	_mark.position.z = -sim.mark_x() - 1.0
	_mark_words.text = "SAFE" if sim.past_mark else "%d FT" % roundi(sim.mark)
	_cloth.albedo_color = Color("2f9a3f") if sim.past_mark else Color("c4271c")


## Something the rival threw: it flies in from the rival and lands on its spot.
func add_thrown(item: Dictionary, from: Vector3) -> void:
	_build(item)
	_coming.append({"node": item.node, "from": from + Vector3(0, 1.2, 0), "to": item.node.position, "left": 0.55})
	item.node.position = from


func _build(item: Dictionary) -> void:
	var node := Node3D.new()
	node.position = Vector3(item.lane, 0, -item.x)
	_placed.add_child(node)
	item.node = node
	match item.kind:
		"bales":
			for spot: Vector3 in [Vector3(-0.66, 0.3, 0), Vector3(0.66, 0.3, 0), Vector3(0, 0.88, 0)]:
				_bale(node, spot)
		"car":
			_car(node, item.x)
		"cash", "jackpot":
			_sack(node, item.kind == "jackpot")
		"water":
			Shapes.post(node, 0.45, 1.1, Vector3(0, 0.55, 0), Shapes.paint(Color("1f7fd6"), 0.5))
			for y: float in [0.3, 0.8]:
				Shapes.post(node, 0.48, 0.07, Vector3(0, y, 0), Art.material("metal"))
			_sign(node, "WATER", Color("8fd4ff"), 1.75, 0.0034)
		"mud":
			_mud(node)
		"bolts":
			_junk(node)


## Reacts to one hit. Speed is how fast the tractor was going.
func hit(event: Dictionary, speed: float, fx: Fx) -> void:
	var item: Dictionary = event.item
	var node: Node3D = item.node
	var at := node.position + Vector3(0, 0.8, 0)
	match event.what:
		"crush":
			node.scale = Vector3(1.15, 0.3, 1.1)
			fx.crush(at)
		"crash":
			_fling(node, Vector3(randf_range(-4, 4), 3.5, -speed - 5.0))
			fx.ram(at, 0.7)
		"bales":
			for bale: Node3D in node.get_children():
				_fling(bale, Vector3(randf_range(-4, 4), randf_range(3, 7), -speed * randf_range(0.7, 1.3) - 2.0))
			Puffs.burst(self, at, 0.3, 40, 6.0, 0.9, Puffs.ramp([Color(STRAW, 0.95), Color(STRAW, 0.8), Color(STRAW, 0.0)]))
		"bolts":
			for piece: Node3D in node.get_children():
				_fling(piece, Vector3(randf_range(-5, 5), randf_range(3, 7), -speed))
		"cash":
			node.hide()
			Puffs.burst(self, at, 0.25, 20, 6.0, 0.8, Puffs.ramp([Color("9dff7a"), Color("6fcf5a"), Color(0.4, 0.8, 0.35, 0)]))
		"stolen":
			_fling(node, Vector3(randf_range(-2, 2), 6.0, -speed - 3.0))
		"water":
			node.hide()
			Puffs.burst(self, at, 0.5, 40, 6.0, 0.8, Puffs.ramp([Color(0.8, 0.93, 1.0, 0.9), Color(0.7, 0.88, 1.0, 0.7), Color(0.7, 0.9, 1.0, 0)]), 6.0)
		"mud":
			Puffs.burst(self, node.position + Vector3(0, 0.3, 0), 0.35, 34, 6.0, 0.8, Puffs.ramp([Color("3a2116"), Color("3a2116"), Color(0.23, 0.13, 0.09, 0)]), 9.0)


func _fling(node: Node3D, speed: Vector3) -> void:
	_flying.append({"node": node, "speed": speed, "spin": Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))})


## Keeps every piece where the sim says it is, for bags that a magnet pulls in.
func follow(sim: RunSim) -> void:
	if sim.stats.magnet <= 0.0:
		return
	for item in sim.items:
		if not item.gone and item.kind in ["cash", "jackpot"]:
			(item.node as Node3D).position.x = item.lane


func _process(delta: float) -> void:
	for piece in _flying:
		if not is_instance_valid(piece.node):
			continue
		var node: Node3D = piece.node
		piece.speed.y -= 11.0 * delta
		node.position += piece.speed * delta
		node.rotation += piece.spin * delta
		if node.global_position.y < 0.25 and piece.speed.y < 0.0:
			node.global_position.y = 0.25
			piece.speed *= Vector3(0.6, -0.35, 0.6)
			piece.spin *= 0.5
	_flying = _flying.filter(func(p: Dictionary) -> bool: return is_instance_valid(p.node) and p.speed.length() > 0.4)
	for thing in _coming:
		if not is_instance_valid(thing.node):
			continue
		thing.left -= delta
		var t := clampf(1.0 - thing.left / 0.55, 0.0, 1.0)
		(thing.node as Node3D).position = (thing.from as Vector3).lerp(thing.to, t) + Vector3(0, sin(t * PI) * 2.6, 0)
	_coming = _coming.filter(func(p: Dictionary) -> bool: return p.left > 0.0)


func _build_mark() -> void:
	add_child(_mark)
	_cloth = Shapes.paint(Color("c4271c"), 0.9)
	for side: float in [-1.0, 1.0]:
		Shapes.post(_mark, 0.11, 5.4, Vector3(side * 5.5, 2.7, 0), Art.material("metal"))
	Shapes.box(_mark, Vector3(11.0, 1.15, 0.08), Vector3(0, 4.75, 0), _cloth)
	Shapes.box(_mark, Vector3(11.0, 0.02, 0.35), Vector3(0, 0.012, 0), Shapes.paint(Color("fff6e2"), 1.0))
	_mark_words.font = HudStyle.font()
	_mark_words.font_size = 150
	_mark_words.pixel_size = 0.0068
	_mark_words.outline_size = 24
	_mark_words.outline_modulate = Color(0.1, 0.04, 0.03)
	_mark_words.position = Vector3(0, 4.75, 0.07)
	_mark.add_child(_mark_words)


## A heap of bolts, a gear and a bent pipe.
func _junk(parent: Node3D) -> void:
	var rust := Shapes.paint(Color("8a4a24"), 0.9)
	Shapes.wheel(parent, 0.42, 0.16, Vector3(0, 0.3, 0), rust).rotation = Vector3(0.4, 0.5, 1.2)
	Shapes.box(parent, Vector3(0.9, 0.22, 0.3), Vector3(0.2, 0.25, 0.3), Art.material("iron")).rotation.y = 0.7
	Shapes.post(parent, 0.09, 1.1, Vector3(-0.3, 0.4, 0.1), Art.material("steel")).rotation.z = 1.0


static var _bales: BoxMesh
static var _straw_paint: StandardMaterial3D


static func _bale_mesh() -> BoxMesh:
	if not _bales:
		_bales = BoxMesh.new()
		_bales.size = Vector3(1.25, 0.58, 0.7)
	return _bales


static func _straw() -> StandardMaterial3D:
	if not _straw_paint:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.05
		var texture := NoiseTexture2D.new()
		texture.width = 128
		texture.height = 32
		texture.noise = noise
		texture.color_ramp = Gradient.new()
		texture.color_ramp.colors = PackedColorArray([Color("8f6a22"), Color("f0cd6a")])
		_straw_paint = Shapes.paint(Color.WHITE, 1.0)
		_straw_paint.albedo_texture = texture
		_straw_paint.uv1_scale = Vector3(3, 6, 1)
	return _straw_paint


func _bale(parent: Node3D, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _bale_mesh()
	node.material_override = _straw()
	node.position = at
	node.rotation.y = randf_range(-0.1, 0.1)
	parent.add_child(node)


func _car(parent: Node3D, x: float) -> void:
	var colors: Array[String] = ["shirt_blue", "shirt_orange", "tent_white", "shirt_green", "sheet"]
	var paint := Art.material(colors[int(x) % colors.size()])
	var glass := Art.material("visor")
	Shapes.box(parent, Vector3(1.75, 0.55, 3.6), Vector3(0, 0.62, 0), paint)
	Shapes.box(parent, Vector3(1.5, 0.5, 1.8), Vector3(0, 1.12, -0.15), glass)
	Shapes.box(parent, Vector3(1.52, 0.1, 1.5), Vector3(0, 1.4, -0.15), paint)
	Shapes.box(parent, Vector3(1.8, 0.14, 0.16), Vector3(0, 0.42, 1.82), Art.material("metal"))
	for side: float in [-0.62, 0.62]:
		Shapes.box(parent, Vector3(0.3, 0.16, 0.06), Vector3(side, 0.7, 1.81), Art.material("lamp_red"))
		for z: float in [-1.15, 1.15]:
			Shapes.wheel(parent, 0.34, 0.22, Vector3(side * 1.36, 0.34, z), Art.material("rubber"))


func _sack(parent: Node3D, big: bool) -> void:
	var size := 1.5 if big else 1.0
	var cloth := Shapes.paint(Color("e8b21c") if big else Color("3f9a43"), 0.9)
	var sack := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 0.95
	ball.radial_segments = 10
	ball.rings = 6
	sack.mesh = ball
	sack.material_override = cloth
	sack.position.y = 0.45 * size
	sack.scale = Vector3.ONE * size
	parent.add_child(sack)
	Shapes.post(parent, 0.16 * size, 0.3 * size, Vector3(0, 1.0 * size, 0), cloth)
	_sign(parent, "$$$" if big else "$", Color("ffe27a") if big else Color("b9ff9a"), 1.55 * size + 0.35, 0.007)


func _sign(parent: Node3D, words: String, color: Color, y: float, size: float) -> void:
	var sign_text := Label3D.new()
	sign_text.text = words
	sign_text.font = HudStyle.font()
	sign_text.font_size = 110
	sign_text.pixel_size = size
	sign_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_text.modulate = color
	sign_text.outline_modulate = Color(0.08, 0.05, 0.03)
	sign_text.outline_size = 30
	sign_text.position.y = y
	parent.add_child(sign_text)


func _mud(parent: Node3D) -> void:
	var puddle := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 14
	puddle.mesh = disc
	puddle.scale = Vector3(1.7, 1.0, 2.3)
	puddle.position.y = 0.02
	puddle.material_override = Shapes.paint(Color("3d2114"), 0.7)
	parent.add_child(puddle)
	for i in 10:
		var around := TAU * i / 10.0
		var clod := Art.place(parent, "Clod", Vector3(cos(around) * 1.75, 0.05, sin(around) * 2.35), around, randf_range(2.0, 3.2))
		clod.material_override = Shapes.paint(Color("4a2a1b"), 0.9)
