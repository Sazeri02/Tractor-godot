class_name Art
extends RefCounted
## The models from assets/models/art.glb (built by tools/art/build_art.py) and their colours.

const SCENE := "res://assets/models/art.glb"
const PAINT := preload("res://shaders/paint.gdshader")
## Textured models reworked from Sketchfab (tools/art/import_models.py).
const TRACTOR := "res://assets/models/tractor.glb"
## The driver, crowd and flagman (tools/art/build_people.py).
const PEOPLE := "res://assets/models/people.glb"
const SKIN := preload("res://shaders/skin.gdshader")

## Material name -> [colour, wear 0..1, extras]. Names are set in build_art.py.
const LOOKS := {
	"red": ["c4271c", 0.25, {"roughness": 0.55, "chip_color": "5a1c12"}],
	"red_dark": ["8a1c15", 0.3],
	"cream": ["ecdfbf", 0.25, {"chip_color": "8a7a58"}],
	"plate": ["f1e7cb", 0.2, {"chip_color": "9a8a66"}],
	"yellow": ["d69c14", 0.55, {"chip_color": "6b3d1c", "roughness": 0.65}],
	"black": ["1d1c1f", 0.0],
	"rubber": ["28252a", 0.0, {"roughness": 0.95, "mottle": 0.14}],
	"iron": ["3a3a40", 0.3],
	"steel": ["6c6a6c", 0.6, {"chip_color": "5d3a26", "roughness": 0.6}],
	"steel_dark": ["46474f", 0.2],
	"metal": ["9a9ca2", 0.2, {"roughness": 0.45, "metallic": 0.35}],
	"chain": ["4d4a4c", 0.3, {"roughness": 0.5, "metallic": 0.3}],
	"suit": ["14505c", 0.0],
	"glove": ["b9b4ac", 0.0],
	"helmet": ["efe8d6", 0.0, {"roughness": 0.4}],
	"visor": ["15171c", 0.0, {"roughness": 0.15}],
	"lamp_red": ["d5261b", 0.0, {"glow": "3a0704"}],
	"lamp_amber": ["ef9a1a", 0.0],
	"lamp_white": ["fff3cf", 0.0],
	"clod": ["7c3a22", 0.0, {"mottle": 0.3, "roughness": 1.0}],
	"wall": ["d9d5ca", 0.5, {"chip_color": "9d968a", "mottle": 0.1}],
	"wood": ["7a5232", 0.3],
	"trunk": ["6a4429", 0.2],
	"bench": ["9a9ca4", 0.1],
	"bench_dark": ["5c5e68", 0.1],
	"concrete": ["8f877f", 0.3, {"chip_color": "7a726a", "mottle": 0.12, "roughness": 0.9}],
	"paint_line": ["d9a826", 0.6, {"chip_color": "8f877f"}],
	"sheet": ["a9a7a6", 0.1],
	"sheet_rib": ["bdbbb9", 0.1],
	"sheet_dark": ["6c6a6c", 0.1],
	"frame": ["7c2f27", 0.2],
	"lamp_glow": ["fff6dd", 0.0, {"glow": "fff0c8"}],
	"toolbox": ["4c5a4a", 0.3],
	"toolchest": ["b3291f", 0.15],
	"jeans": ["33486b", 0.0],
	"skin": ["c98f68", 0.0],
	"shirt_blue": ["2b6cb0", 0.0],
	"shirt_orange": ["e98a1e", 0.0],
	"shirt_red": ["b9302a", 0.0],
	"shirt_green": ["3d8440", 0.0],
	"shirt_grey": ["8d8578", 0.0],
	"shirt_yellow": ["e3b81f", 0.0],
	"cap_blue": ["23508c", 0.0],
	"cap_red": ["a02a22", 0.0],
	"cap_green": ["2f6434", 0.0],
	"hat_straw": ["dcb45c", 0.0],
	"barn_red": ["9d2b25", 0.2],
	"roof": ["7f828c", 0.2],
	"trim": ["ece7da", 0.1],
	"tent_red": ["c4332c", 0.0],
	"tent_white": ["f0e9da", 0.0],
	"leaf": ["5c8c33", 0.0, {"mottle": 0.18}],
	"leaf_dark": ["4a752b", 0.0, {"mottle": 0.18}],
	"leaf_light": ["6f9d3a", 0.0, {"mottle": 0.18}],
	"far_leaf": ["4f7444", 0.0, {"mottle": 0.2}],
	"corn_stalk": ["7f9433", 0.0],
	"corn_leaf": ["95a83a", 0.0, {"mottle": 0.2}],
	"corn_tassel": ["dcc160", 0.0],
	"cloud": ["ffffff", 0.0, {"mottle": 0.0, "roughness": 1.0}],
}

static var _meshes := {}
static var _materials := {}
static var _skins := {}


static func material(name: String) -> ShaderMaterial:
	if not _materials.has(name):
		var look: Array = LOOKS.get(name, ["ff00ff", 0.0])
		var made := ShaderMaterial.new()
		made.shader = PAINT
		made.set_shader_parameter("color", Color(look[0]))
		made.set_shader_parameter("wear", look[1])
		if look.size() > 2:
			for key: String in look[2]:
				var value: Variant = look[2][key]
				made.set_shader_parameter(key, Color(value) if value is String else value)
		_materials[name] = made
	return _materials[name]


## Repaints the tractor, everywhere it is shown.
static func set_paint(color: Color) -> void:
	material("red").set_shader_parameter("color", color)
	material("red_dark").set_shader_parameter("color", color.darkened(0.3))
	_load()
	for skin: ShaderMaterial in _skins.values():
		skin.set_shader_parameter("paint", color)


static func mesh(name: String) -> Mesh:
	_load()
	return _meshes[name]


static func _load() -> void:
	if not _meshes.is_empty():
		return
	for path: String in [SCENE, PEOPLE, TRACTOR]:
		var root: Node = (load(path) as PackedScene).instantiate()
		for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var found: Mesh = node.mesh
			for i in found.get_surface_count():
				var from := found.surface_get_material(i)
				found.surface_set_material(i, _skin(from) if path == TRACTOR else material(from.resource_name))
			_meshes[String(node.name)] = found
		root.free()


static func _skin(from: BaseMaterial3D) -> ShaderMaterial:
	if not _skins.has(from.resource_name):
		var made := ShaderMaterial.new()
		made.shader = SKIN
		made.set_shader_parameter("map", from.albedo_texture)
		_skins[from.resource_name] = made
	return _skins[from.resource_name]


static func place(parent: Node3D, name: String, at := Vector3.ZERO, turn := 0.0, size := 1.0,
		shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(name)
	node.position = at
	node.rotation.y = turn
	node.scale = Vector3.ONE * size
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Many copies of one model, drawn in one go.
static func scatter(parent: Node3D, name: String, transforms: Array[Transform3D], shadow := false) -> void:
	if transforms.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh(name)
	many.instance_count = transforms.size()
	for i in transforms.size():
		many.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func label(parent: Node3D, text: String, at: Vector3, turn: float, height: float) -> Label3D:
	var node := Label3D.new()
	node.font = ThemeDB.fallback_font
	node.text = text
	node.font_size = 160
	node.pixel_size = height / 115.0
	node.modulate = Color("221c18")
	node.outline_modulate = Color("221c18")
	node.outline_size = 8
	node.position = at
	node.rotation.y = turn
	parent.add_child(node)
	return node
