class_name Flagman
extends Node3D
## The man who ends the pull. He faces -z; turn the node to face him where you like.
## show_flag("none", "green" or "red"): the arm lifts with the flag and waves it.

var _arm: MeshInstance3D
var _cloth := MeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _wanted := 0.0
var _lift := 0.0
var _clock := 0.0


func _ready() -> void:
	Art.place(self, "FlagmanBody")
	_arm = Art.place(self, "FlagArm", Vector3(0.22, 1.36, 0))
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(0.52, 0.38)
	cloth.subdivide_width = 6
	cloth.orientation = PlaneMesh.FACE_Z
	_cloth.mesh = cloth
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.roughness = 0.9
	_cloth.material_override = _paint
	# At the free end of the stick.
	_cloth.position = Vector3(0.36, -0.95, -0.05)
	_arm.add_child(_cloth)
	show_flag("none")


func show_flag(which: String) -> void:
	_cloth.visible = which != "none"
	_paint.albedo_color = Color("2f9e44") if which == "green" else Color("d0261b")
	_wanted = 0.0 if which == "none" else 1.0


func _process(delta: float) -> void:
	_clock += delta
	_lift = move_toward(_lift, _wanted, delta * 3.5)
	var wave := sin(_clock * 9.0) * 0.22 * _lift
	_arm.rotation.z = lerpf(0.0, 2.75, ease(_lift, -2.0)) + wave
	_cloth.rotation.y = sin(_clock * 14.0) * 0.18
