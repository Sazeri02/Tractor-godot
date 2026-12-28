class_name RivalMarkers
extends Node3D
## A line and a sign on the track where each rival stopped, and where your best pull did.

const SIGN_X := -5.0
const AHEAD := Color(0.99, 0.76, 0.1)
const PASSED := Color(0.25, 0.91, 0.87)

var _marks: Array[Dictionary] = []


## marks is a list of [name, feet].
func place(marks: Array) -> void:
	for child in get_children():
		child.queue_free()
	_marks.clear()
	for mark: Array in marks:
		var z: float = -mark[1] / PullSim.FEET + SledView.FRONT_OFFSET
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		Shapes.box(self, Vector3(9.0, 0.012, 0.16), Vector3(0, 0.012, z), paint)
		Shapes.post(self, 0.05, 1.7, Vector3(SIGN_X, 0.85, z), paint)
		var label := Label3D.new()
		label.text = "%s\n%.0f FT" % [mark[0], mark[1]]
		label.font = HudStyle.font()
		label.font_size = 64
		label.pixel_size = 0.0075
		label.outline_size = 22
		label.outline_modulate = Color(0.09, 0.06, 0.05)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(SIGN_X, 2.3, z)
		add_child(label)
		_marks.append({"feet": mark[1], "paint": paint, "label": label})


func show_distance(feet: float) -> void:
	for mark in _marks:
		var color := PASSED if feet >= mark.feet else AHEAD
		mark.paint.albedo_color = color
		mark.label.modulate = color
