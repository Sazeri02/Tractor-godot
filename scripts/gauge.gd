class_name Gauge
extends Control
## A labelled bar with coloured zones and a needle.

var title := ""
var reading := ""
## 0 to 1 along the bar.
var needle := 0.0
## Each zone: [from, to, colour], with from and to between 0 and 1.
var zones: Array[Array] = []


func _init(gauge_title: String, gauge_zones: Array[Array]) -> void:
	title = gauge_title
	zones = gauge_zones
	custom_minimum_size = Vector2(300, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_reading(where: float, text: String) -> void:
	needle = clampf(where, 0.0, 1.0)
	reading = text
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(HudStyle.INK, 0.8))
	draw_string(font, Vector2(0, 18), reading, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 18, HudStyle.INK)
	draw_rect(Rect2(0, 28, size.x, 16), Color(1, 1, 1, 0.16))
	for zone in zones:
		draw_rect(Rect2(size.x * zone[0], 28, size.x * (zone[1] - zone[0]), 16), zone[2])
	draw_rect(Rect2(size.x * needle - 3, 23, 6, 26), HudStyle.INK)
