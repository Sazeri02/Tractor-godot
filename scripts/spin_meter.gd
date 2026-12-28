class_name SpinMeter
extends Control
## The one meter that matters: how much the wheels are spinning.

var best_slip := 0.18

var _slip := 0.0
var _mph := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 78)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_values(slip: float, mph: float) -> void:
	_slip = clampf(slip, 0.0, 1.0)
	_mph = mph
	queue_redraw()


## Spreads out the useful low end of the scale. The green zone ends up in the middle.
func _place(slip: float) -> float:
	return sqrt(clampf(slip, 0.0, 1.0))


func _draw() -> void:
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	var left := 20.0
	var width := size.x - 40.0
	var green_from := _place(best_slip * 0.45)
	var green_to := _place(best_slip * 1.6)
	draw_string(font, Vector2(left, 26), "Wheelspin", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, HudStyle.INK)
	draw_string(font, Vector2(left, 26), "%.1f mph" % _mph, HORIZONTAL_ALIGNMENT_RIGHT, width, 20, HudStyle.INK)
	draw_rect(Rect2(left, 36, width, 28), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(left + width * green_from, 36, width * (green_to - green_from), 28), HudStyle.GOOD)
	draw_rect(Rect2(left + width * green_to, 36, width * (1.0 - green_to), 28), HudStyle.BAD)
	draw_rect(Rect2(left + width * _place(_slip) - 5, 30, 10, 40), HudStyle.INK)
