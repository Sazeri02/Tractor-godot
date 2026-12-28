class_name GripBar
extends Control
## How much of the tyres' grip is left. It shrinks and turns red as the wheels spin.

var value := 1.0:
	set(new_value):
		value = clampf(new_value, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	draw_string(HudStyle.font(), Vector2(14, 26), "GRIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, HudStyle.INK)
	var bar := Rect2(14, 36, size.x - 28, 20)
	draw_rect(bar, Color(1, 1, 1, 0.14))
	bar.size.x *= value
	draw_rect(bar, HudStyle.TEAL if value > 0.35 else HudStyle.BAD)
