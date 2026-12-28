class_name RpmDial
extends Control
## The round engine-speed gauge: 0 to 4 thousand, red at the top end.

const MAX_RPM := 4000.0
const FROM := PI * 0.8
const SWEEP := PI * 1.4

var rpm := 0.0:
	set(value):
		rpm = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var middle := size / 2.0
	var radius := minf(size.x, size.y) / 2.0
	var font := HudStyle.font()
	draw_circle(middle, radius, HudStyle.DARK, true, -1.0, true)
	draw_arc(middle, radius * 0.9, FROM, FROM + SWEEP, 48, HudStyle.INK, 3.0, true)
	draw_arc(middle, radius * 0.85, FROM + SWEEP * 0.82, FROM + SWEEP, 12, HudStyle.BAD, 9.0, true)
	for i in 21:
		var out := Vector2.from_angle(FROM + SWEEP * i / 20.0)
		var long := i % 5 == 0
		draw_line(middle + out * radius * (0.76 if long else 0.82), middle + out * radius * 0.9, HudStyle.INK,
				3.0 if long else 1.5, true)
	for i in 5:
		var at := middle + Vector2.from_angle(FROM + 0.12 + (SWEEP - 0.24) * i / 4.0) * radius * 0.58
		draw_string(font, at + Vector2(-12, 8), str(i), HORIZONTAL_ALIGNMENT_CENTER, 24, 22, HudStyle.INK)
	var needle := Vector2.from_angle(FROM + SWEEP * clampf(rpm / MAX_RPM, 0.0, 1.0))
	var across := needle.orthogonal() * 5.0
	draw_colored_polygon(PackedVector2Array([middle + across, middle + needle * radius * 0.74, middle - across]),
			Color(1.0, 0.55, 0.08))
	draw_circle(middle, 7.0, Color(1.0, 0.55, 0.08), true, -1.0, true)
	var shown := roundi(rpm / 10.0) * 10
	var text := "%d,%03d" % [shown / 1000, shown % 1000] if shown >= 1000 else str(shown)
	draw_string(font, Vector2(0, middle.y + radius * 0.62), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 27, HudStyle.INK)
	draw_string(font, Vector2(0, middle.y + radius * 0.8), "RPM", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, HudStyle.INK)
