class_name Ruts
extends Node3D
## The marks a pull leaves in the clay and that stay there: two churned tyre ruts with dirt
## heaped up beside them and loose clods, and the smooth smear of the sled between them.

const STEP := 0.3
const PIECE := 24
## Across one rut: metres from its middle, height as a share of the heap, and shade.
const SHAPE: Array[Vector3] = [Vector3(-0.56, 0.0, 1.0), Vector3(-0.43, 1.0, 1.08), Vector3(-0.3, 0.12, 0.5),
		Vector3(0.0, 0.08, 0.42), Vector3(0.3, 0.12, 0.5), Vector3(0.43, 1.0, 1.08), Vector3(0.56, 0.0, 1.0)]

var _material: Material
var _rng := RandomNumberGenerator.new()
## Rows of points not yet built into a piece, for each side (-1 and 1).
var _rows := {-1: [], 1: []}
var _open := {-1: null, 1: null}
var _last_x := -1000.0
var _count := 0


func _init(material: Material = null) -> void:
	_material = material


func clear() -> void:
	for child in get_children():
		child.queue_free()
	_rows = {-1: [], 1: []}
	_open = {-1: null, 1: null}
	_last_x = -1000.0
	_count = 0
	_rng.seed = 11


## Marks the ground where the rear tyres are: `x` metres down the track, `sink` how far each
## tyre is down (0 to 0.2 m).
func lay(x: float, lane: float, sink_left: float, sink_right: float, ground := 0.0) -> void:
	if x < _last_x + STEP:
		return
	_last_x = x
	_count += 1
	for side: int in [-1, 1]:
		var sink := sink_left if side < 0 else sink_right
		var heap := 0.035 + sink * 0.55
		var tread := 0.82 if _count % 2 == 0 else 1.12
		var row: Array = []
		for i in SHAPE.size():
			var p := SHAPE[i]
			var tall := p.y * heap * _rng.randf_range(0.55, 1.35)
			var shade := p.z * (tread if i in [2, 3, 4] else _rng.randf_range(0.9, 1.1))
			row.append([Vector3(lane + side * TractorView.WHEEL_X + p.x + _rng.randf_range(-0.025, 0.025),
					ground + 0.006 + tall, -x), Color(shade, shade, shade)])
		(_rows[side] as Array).append(row)
		_build(side)
		if _rng.randf() < 0.45 + sink * 2.0:
			_clod(Vector3(lane + side * (TractorView.WHEEL_X + _rng.randf_range(0.42, 0.85)), ground + 0.03,
					-x + _rng.randf_range(-0.2, 0.2)), 0.5 + sink * 5.0)


## A whole pull that happened before this one, `length` metres of it in the given lane.
func lay_past(lane: float, length: float, track: Track = null) -> void:
	var x := 0.0
	var keep := _last_x
	_last_x = -1000.0
	while x < length:
		# Deeper toward the end, where the sled had it digging.
		var sink := 0.03 + 0.14 * pow(x / length, 2.0)
		lay(x, lane, sink, sink, track.height_at(x) if track else 0.0)
		x += STEP
	_rows = {-1: [], 1: []}
	_open = {-1: null, 1: null}
	_last_x = keep


## The same, along the path it really took: [distance, lane, sink on the left, on the right].
func lay_path(points: Array[Vector4]) -> void:
	var keep := _last_x
	_last_x = -1000.0
	for at in points:
		lay(at.x, at.y, at.z, at.w, 0.0)
	_rows = {-1: [], 1: []}
	_open = {-1: null, 1: null}
	_last_x = keep


func _build(side: int) -> void:
	var rows: Array = _rows[side]
	if rows.size() < 2:
		return
	if _open[side] == null:
		var node := MeshInstance3D.new()
		node.material_override = _material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_open[side] = node
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for j in rows.size() - 1:
		for i in SHAPE.size() - 1:
			for k: Array in [rows[j][i], rows[j + 1][i + 1], rows[j][i + 1], rows[j][i], rows[j + 1][i], rows[j + 1][i + 1]]:
				tool.set_color(k[1])
				tool.add_vertex(k[0])
	tool.generate_normals()
	(_open[side] as MeshInstance3D).mesh = tool.commit()
	if rows.size() > PIECE:
		# This piece is done. The next one starts where it ends.
		_rows[side] = [rows[-1]]
		_open[side] = null


func _clod(at: Vector3, size: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Art.mesh("Clod")
	node.position = at
	node.scale = Vector3.ONE * size * _rng.randf_range(0.5, 1.3)
	node.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
