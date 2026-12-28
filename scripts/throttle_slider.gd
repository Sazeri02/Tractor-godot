class_name ThrottleSlider
extends Control
## The big throttle on the right. Hold it at any height with a finger or the mouse.

## 0 to 1 while held, -1 when let go.
signal dragged(value: float)

const TOP := 84.0
const BOTTOM := 20.0

var value := 0.0:
	set(new_value):
		value = new_value
		queue_redraw()
var _held := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
		dragged.emit(_value_at(event.position.y) if _held else -1.0)
	elif event is InputEventMouseMotion and _held:
		dragged.emit(_value_at(event.position.y))


func _value_at(y: float) -> float:
	return clampf(1.0 - (y - TOP) / (size.y - TOP - BOTTOM), 0.0, 1.0)


func _draw() -> void:
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	var font := HudStyle.font()
	draw_string(font, Vector2(0, 44), "%d%%" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, HudStyle.INK)
	draw_string(font, Vector2(0, 66), "THROTTLE", HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, HudStyle.INK)
	var travel := size.y - TOP - BOTTOM
	var filled := travel * value
	var wide := 64.0
	draw_style_box(_bar(Color(1, 1, 1, 0.14)), Rect2((size.x - wide) / 2.0, TOP, wide, travel))
	if filled > 2.0:
		draw_style_box(_bar(HudStyle.ACCENT), Rect2((size.x - wide) / 2.0, TOP + travel - filled, wide, filled))
	draw_style_box(_bar(HudStyle.INK), Rect2((size.x - 84.0) / 2.0, TOP + travel - filled - 8.0, 84.0, 16.0))


func _bar(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(8)
	return box
