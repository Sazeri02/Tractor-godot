class_name BoostCounter
extends Control
## The boosts in hand. The next one fills up while the tractor stays on the dark dirt.

var boosts := 0
## 0 to 1 toward the next boost.
var fill := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_boosts(count: int, next: float) -> void:
	boosts = count
	fill = next
	queue_redraw()


func _draw() -> void:
	draw_style_box(HudStyle.panel(), Rect2(Vector2.ZERO, size))
	draw_string(HudStyle.font(), Vector2(14, 26), "BOOSTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, HudStyle.INK)
	var gap := 6.0
	var wide := (size.x - 28.0 - gap * (PullSim.MAX_BOOSTS - 1)) / PullSim.MAX_BOOSTS
	for i in PullSim.MAX_BOOSTS:
		var box := Rect2(14.0 + i * (wide + gap), 36, wide, 24)
		draw_rect(box, Color(1, 1, 1, 0.14))
		if i < boosts:
			draw_rect(box, HudStyle.ACCENT)
		elif i == boosts:
			box.size.x *= fill
			draw_rect(box, HudStyle.TEAL)
