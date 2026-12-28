class_name RunHud
extends CanvasLayer
## Everything on screen during a pull. One big number says what matters now: how far to the
## mark, then the money at stake. Under it the engine heat, and one line of words at a time.

var big := ""
var small := ""
var big_color := HudStyle.INK
## Makes the big number throb, 0 to 1.
var beat := 0.0
## Which pull and against whom, in the corner.
var corner: Array[String] = []
## What to do now, for new players.
var hint := ""
## 0 to 1 and a little over. `damaged` is how much of the bar is gone.
var heat := 0.0
var damaged := 0.0
var danger := false
## Where the rival is on screen, and its health from 0 to 1. Below 0 hides it.
var rival_at := Vector2.ZERO
var rival_health := -1.0
var warning := false
var paused := false

var _sheet := Control.new()
var _pop := ""
var _pop_age := 9.0
var _pop_color := HudStyle.INK
var _clock := 0.0
var _title := ""
var _title_line := ""
var _title_color := HudStyle.ACCENT
var _title_age := 0.0


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)


## A word or two that jumps up in the middle and fades.
func say(words: String, color := HudStyle.INK) -> void:
	if words != "":
		_pop = words
		_pop_color = color
		_pop_age = 0.0


## The big words when a pull is over. "" takes them away.
func title(words: String, line := "", color := HudStyle.ACCENT) -> void:
	_title = words
	_title_line = line
	_title_color = color
	_title_age = 0.0


func clear() -> void:
	_pop_age = 9.0
	title("")


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_clock += real
	_pop_age += real
	_title_age += real
	_sheet.queue_redraw()


func _words(text: String, y: float, tall: int, color: Color) -> void:
	if text == "":
		return
	var font := HudStyle.font()
	# Long lines shrink to fit a phone.
	var across := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	if across > _sheet.size.x - 30.0:
		tall = int(tall * (_sheet.size.x - 30.0) / across)
	var at := Vector2(0, y)
	_sheet.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, _sheet.size.x, tall, 14, Color(0.08, 0.04, 0.02, color.a * 0.95))
	_sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, _sheet.size.x, tall, color)


func _draw_sheet() -> void:
	var area := _sheet.size
	var tall := area.x < area.y
	if danger:
		# The edges glow red while the engine is about to go.
		var glow := 0.35 + 0.25 * sin(_clock * 18.0)
		for i in 5:
			_sheet.draw_rect(Rect2(Vector2.ONE * i * 8.0, area - Vector2.ONE * i * 16.0), Color(HudStyle.BAD, glow * (1.0 - i * 0.18)), false, 9.0)
	var swell := 1.0 + beat * 0.12 * maxf(sin(_clock * 11.0), 0.0)
	var top := 130.0 if tall else 74.0
	_words(big, top, int(66 * swell), big_color)
	_words(small, top + 32, 24, HudStyle.INK)
	for i in corner.size():
		var font := HudStyle.font()
		var at := Vector2(18, 34 + i * 24)
		_sheet.draw_string_outline(font, at, corner[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 8, Color(0.08, 0.04, 0.02))
		_sheet.draw_string(font, at, corner[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, HudStyle.TEAL if i == 0 else HudStyle.INK)
	_draw_heat(area)
	if rival_health >= 0.0:
		_draw_rival()
	if _pop_age < 1.1 and _title == "":
		var grow := 1.0 + 0.7 * exp(-14.0 * _pop_age)
		_words(_pop, area.y * 0.33, int(52 * grow), Color(_pop_color, clampf((1.1 - _pop_age) * 4.0, 0.0, 1.0)))
	if _title != "":
		var shown := clampf(_title_age * 6.0, 0.0, 1.0)
		_sheet.draw_rect(Rect2(0, area.y * 0.36, area.x, area.y * 0.27), Color(0.07, 0.05, 0.05, 0.72 * shown))
		_words(_title, area.y * 0.5, int(72 + 70 * (1.0 - shown)), Color(_title_color, shown))
		_words(_title_line, area.y * 0.585, 28, Color(HudStyle.INK, shown))
	elif hint != "":
		_words(hint, area.y - 88.0, 28, Color(HudStyle.TEAL, 0.7 + 0.3 * sin(_clock * 6.0)))
	if paused:
		_sheet.draw_rect(Rect2(Vector2.ZERO, area), Color(0, 0, 0, 0.6))
		_words("PAUSED. CLICK TO GO ON", area.y * 0.5, 44, HudStyle.INK)


func _draw_heat(area: Vector2) -> void:
	var wide := minf(area.x - 60.0, 560.0)
	var box := Rect2((area.x - wide) / 2.0, area.y - 58.0, wide, 34.0)
	if danger:
		box.position += Vector2(randf_range(-3, 3), randf_range(-3, 3))
	_sheet.draw_rect(box.grow(4), Color(0.08, 0.05, 0.04, 0.9))
	# Nobody knows exactly where in the red it blows.
	_sheet.draw_rect(Rect2(box.position.x + wide * 0.82, box.position.y, wide * 0.18, box.size.y), Color(0.45, 0.08, 0.05))
	var color := HudStyle.GOOD.lerp(HudStyle.ACCENT, clampf(heat * 2.0, 0.0, 1.0)).lerp(HudStyle.BAD, clampf(heat * 2.5 - 1.3, 0.0, 1.0))
	_sheet.draw_rect(Rect2(box.position, Vector2(wide * clampf(heat, 0.0, 1.0), box.size.y)), color)
	_words("ENGINE HEAT" + ("   DAMAGED" if damaged > 0.0 else ""), box.position.y + 26, 22, HudStyle.INK)


func _draw_rival() -> void:
	var wide := 92.0
	var at := rival_at - Vector2(wide / 2.0, 0)
	_sheet.draw_rect(Rect2(at - Vector2(3, 3), Vector2(wide + 6, 16)), Color(0.08, 0.05, 0.04, 0.85))
	_sheet.draw_rect(Rect2(at, Vector2(wide * clampf(rival_health, 0.0, 1.0), 10)), HudStyle.BAD)
	if warning:
		var big_mark := 84 + int(14 * sin(_clock * 30.0))
		_sheet.draw_string_outline(HudStyle.font(), at + Vector2(30, -14), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, big_mark, 22, Color.WHITE)
		_sheet.draw_string(HudStyle.font(), at + Vector2(30, -14), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, big_mark, HudStyle.BAD)
