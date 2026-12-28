class_name TimingMeter
extends Control
## The big bar for everything that is about letting go at the right moment: the launch and
## the boost. It fills while the key is held, and the green part is where to let go.

const TALL := 30.0

## 0 to 1 along the bar.
var value := 0.0
var green_from := 0.0
var green_to := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## All three are in the meter's own units, where full is the right end.
func show_value(now: float, from: float, to: float, full: float) -> void:
	value = clampf(now / full, 0.0, 1.0)
	green_from = from / full
	green_to = to / full
	queue_redraw()


func _draw() -> void:
	var bar := Rect2(8, (size.y - TALL) / 2.0, size.x - 16, TALL)
	draw_rect(bar.grow(8), HudStyle.DARK)
	draw_rect(_part(bar, 0.0, 1.0), Color(1, 1, 1, 0.12))
	draw_rect(_part(bar, green_to, 1.0), Color(HudStyle.BAD, 0.6))
	var inside := value >= green_from and value <= green_to
	draw_rect(_part(bar, 0.0, value), HudStyle.ACCENT if value <= green_to else HudStyle.BAD)
	draw_rect(_part(bar, green_from, green_to), HudStyle.GOOD.lightened(0.45) if inside else HudStyle.GOOD)
	var x := bar.position.x + bar.size.x * value
	draw_rect(Rect2(x - 5, bar.position.y - 12, 10, bar.size.y + 24), HudStyle.INK)


func _part(bar: Rect2, from: float, to: float) -> Rect2:
	return Rect2(bar.position.x + bar.size.x * from, bar.position.y, bar.size.x * maxf(to - from, 0.0), bar.size.y)
