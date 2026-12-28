class_name ThrottleLever
extends Control
## The big throttle lever on the right of the screen. It can be dragged with a mouse or finger.

signal dragged(value: float)

var value := 0.0:
	set(new_value):
		value = new_value
		queue_redraw()
var held := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		if held:
			dragged.emit(_value_at(event.position.y))
	elif event is InputEventMouseMotion and held:
		dragged.emit(_value_at(event.position.y))


func _value_at(y: float) -> float:
	return clampf(1.0 - (y - 24.0) / (size.y - 48.0), 0.0, 1.0)


func _draw() -> void:
	var middle := size.x / 2.0
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	var top := 24.0
	var travel := size.y - 48.0
	draw_rect(Rect2(middle - 5, top, 10, travel), Color(1, 1, 1, 0.18))
	var y := top + travel * (1.0 - value)
	draw_rect(Rect2(middle - 5, y, 10, top + travel - y), HudStyle.ACCENT)
	for i in 5:
		var mark := top + travel * i / 4.0
		draw_rect(Rect2(middle + 14, mark - 1, 10, 2), Color(1, 1, 1, 0.4))
	draw_rect(Rect2(middle - 32, y - 13, 64, 26), Color(0.95, 0.93, 0.88))
	draw_rect(Rect2(middle - 32, y - 2, 64, 4), Color(0.25, 0.2, 0.18))
