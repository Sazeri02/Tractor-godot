class_name GarageView
extends Node3D
## The workshop with the tractor on show. Drag to walk around it.
##
## To use it: instantiate scenes/garage.tscn. It brings its own camera and light, so it
## replaces the track scene rather than sitting on top of it. GarageMenu calls set_paint(),
## set_number(), set_tall() and turn_by().

## How far round the tractor the view can swing, in radians, so it stays inside.
const SWING := Vector2(-0.55, 0.7)
const RADIUS := 7.4

## The tractor stands with its nose toward the camera's right.
var _angle := 0.0
var _tractor: TractorView
var _tall := false
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Art.place(self, "Garage", Vector3.ZERO, 0.0, 1.0, true)
	_build_outdoors()
	set_number(17)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = 66.0
	turn_by(0.0)


func set_paint(color: Color) -> void:
	Art.set_paint(color)


func set_number(number: int) -> void:
	if not _tractor:
		_build_tractor(number)
	_tractor.set_number(number)


## On a tall screen the menu covers the bottom, so the tractor moves up and to the middle.
func set_tall(tall: bool) -> void:
	_tall = tall
	_camera.fov = 66.0
	_camera.v_offset = -2.0 if tall else 0.0
	turn_by(0.0)


func _build_tractor(number: int) -> void:
	_tractor = TractorView.new()
	_tractor.with_driver = false
	_tractor.number = number
	# Centred on the floor, nose toward the front right.
	_tractor.basis = Basis(Vector3.UP, -2.28)
	_tractor.position = _tractor.basis * Vector3(0, 0, 1.2)
	add_child(_tractor)
	for particles: CPUParticles3D in _tractor.find_children("*", "CPUParticles3D", true, false):
		particles.emitting = false
		particles.visible = false


func turn_by(radians: float) -> void:
	_angle = clampf(_angle + radians, SWING.x, SWING.y)
	# Aim a little right of the tractor, which leaves room for a menu panel there.
	var right := Vector3(cos(_angle), 0, -sin(_angle))
	var target := Vector3(0, 1.15, 0) + right * (0.0 if _tall else 1.2)
	_camera.position = target + Vector3(sin(_angle) * RADIUS, 0.95, cos(_angle) * RADIUS)
	_camera.look_at(target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		turn_by(-event.relative.x * 0.006)


## What shows through the open side: corn, a barn, a tree and the far treeline.
func _build_outdoors() -> void:
	var ground := Shapes.box(self, Vector3(60, 0.04, 90), Vector3(-38.5, -0.08, -20), Shapes.paint(Color("66793a"), 1.0))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Shapes.box(self, Vector3(9, 0.05, 30), Vector3(-13, -0.06, -6), Shapes.paint(Color("b9a58c"), 1.0))
	var corn: Array[Transform3D] = []
	for i in 22:
		for column in 4:
			corn.append(Transform3D(Basis(Vector3.UP, ((i + column) % 4) * PI / 2.0),
					Vector3(-19.0 - column * 2.0, 0, 6.0 - i * 2.0)))
	Art.scatter(self, "Corn", corn)
	Art.place(self, "Barn", Vector3(-38, 0, -20), 0.3, 1.0, false)
	Art.place(self, "Tree", Vector3(-32, 0, -9), 0.0, 1.0, false)
	for z: float in [-55.0, -15.0, 25.0]:
		Art.place(self, "Treeline", Vector3(-65, 0, z), 0.0, 1.2, false)
