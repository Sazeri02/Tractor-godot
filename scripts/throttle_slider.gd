class_name ThrottleSlider
extends Control
## The big throttle on the right. Hold it at any height with a finger or the mouse.

## 0 to 1 while held, -1 when let go.
signal dragged(value: float)

const TOP := 74.0
const BOTTOM := 18.0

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
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 34), "%d%%" % roundi(value * 100.0), HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, HudStyle.INK)
	draw_string(font, Vector2(0, 58), "Throttle", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, HudStyle.INK)
	var travel := size.y - TOP - BOTTOM
	var filled := travel * value
	draw_rect(Rect2(size.x / 2 - 28, TOP, 56, travel), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(size.x / 2 - 28, TOP + travel - filled, 56, filled), HudStyle.ACCENT)
	draw_rect(Rect2(size.x / 2 - 36, TOP + travel - filled - 7, 72, 14), HudStyle.INK)
