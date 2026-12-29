class_name MarkStake
extends Node3D
## A stake with a numbered flag, standing where the rival got to. Call set_mark(feet) and
## place the node beside the track at that distance.

var _number: Label3D


func _ready() -> void:
	var wood := Shapes.paint(Color("7a5232"), 0.9)
	var cloth := Shapes.paint(Color("f1e7cb"), 0.9)
	Shapes.post(self, 0.045, 1.9, Vector3(0, 0.95, 0), wood)
	Shapes.box(self, Vector3(0.04, 0.55, 0.9), Vector3(0, 1.62, -0.48), cloth)
	Shapes.box(self, Vector3(0.05, 0.08, 0.9), Vector3(0, 1.93, -0.48), Shapes.paint(Color("c4271c"), 0.8))
	_number = Art.label(self, "", Vector3(0.03, 1.6, -0.48), PI / 2.0, 0.34)


func set_mark(feet: float) -> void:
	_number.text = "%d" % roundi(feet)
