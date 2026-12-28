class_name HeatBar
extends Control
## How hot the engine is. It fills while boosting, and flashes when it is too much.

const HOT := PullSim.SWEET_TO

var value := 0.0:
	set(new_value):
		value = clampf(new_value, 0.0, 1.0)
		queue_redraw()
var overheated := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	var flash := (overheated or value > HOT) and Time.get_ticks_msec() % 260 < 130
	draw_string(HudStyle.font(), Vector2(14, 26), "OVERHEATED" if overheated else "ENGINE HEAT",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 22, HudStyle.BAD.lightened(0.3) if overheated else HudStyle.INK)
	var bar := Rect2(14, 36, size.x - 28, 20)
	draw_rect(bar, Color(1, 1, 1, 0.14))
	# The danger zone at the right end.
	draw_rect(Rect2(bar.position.x + bar.size.x * HOT, bar.position.y, bar.size.x * (1.0 - HOT), bar.size.y),
			Color(HudStyle.BAD, 0.35))
	bar.size.x *= value
	var color := HudStyle.ACCENT.lerp(HudStyle.BAD, smoothstep(0.4, 0.8, value))
	draw_rect(bar, HudStyle.INK if flash else color)
