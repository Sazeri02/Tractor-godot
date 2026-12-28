class_name VersionsHud
extends CanvasLayer
## Everything on screen in the trial versions: the three tabs, one big number, one bar, and
## one line of words at a time.

signal version_picked(number: int)

const NAMES: Array[String] = ["MONSTER POWER", "SIDE BY SIDE", "RISK IT ALL"]

var big := ""
var small := ""
var big_color := HudStyle.INK
## The words before the start: a title, what to do, and the keys.
var intro: Array[String] = []
## The words after the end: a title, one line, and what comes next.
var result: Array[String] = []
var result_color := HudStyle.ACCENT
## 0 to 1. Below 0 hides the bar.
var heat := -1.0
var danger := false
## How far each tractor is toward the line, 0 to 1. Below 0 hides the race.
var race := Vector2(-1, -1)
var rival_color := Color.WHITE
var paused := false

var _sheet := Control.new()
var _tabs: Array[Button] = []
var _pop := ""
var _pop_age := 9.0
var _pop_color := HudStyle.INK
var _flash := 0.0
var _flash_color := Color.WHITE
var _clock := 0.0
var _result_age := 0.0


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	for i in 3:
		var tab := HudStyle.button("%d  %s" % [i + 1, NAMES[i]])
		tab.pressed.connect(func() -> void: version_picked.emit(i + 1))
		add_child(tab)
		_tabs.append(tab)


func pick(number: int) -> void:
	for i in 3:
		_tabs[i].modulate = Color.WHITE if i == number - 1 else Color(0.62, 0.6, 0.58, 0.9)


func say(words: String, color := HudStyle.INK) -> void:
	if words != "":
		_pop = words
		_pop_color = color
		_pop_age = 0.0


func flash(color: Color, amount: float) -> void:
	_flash_color = color
	_flash = maxf(_flash, amount)


func clear() -> void:
	_pop_age = 9.0
	_flash = 0.0
	result = []


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_clock += real
	_pop_age += real
	_flash = move_toward(_flash, 0.0, real * 2.5)
	_result_age = _result_age + real if not result.is_empty() else 0.0
	var wide := _sheet.size.x
	var each := minf((wide - 40.0) / 3.0, 230.0)
	for i in 3:
		_tabs[i].add_theme_font_size_override("font_size", 17 if each > 200.0 else 14)
		_tabs[i].size = Vector2(each - 8.0, 34)
		_tabs[i].position = Vector2(wide / 2.0 + (i - 1.5) * each + 4.0, 8)
	_sheet.queue_redraw()


func _words(text: String, y: float, tall: int, color: Color) -> void:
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
	if _flash > 0.01:
		_sheet.draw_rect(Rect2(Vector2.ZERO, area), Color(_flash_color, _flash * 0.6))
	_words(big, 110, 56, big_color)
	_words(small, 140, 22, HudStyle.INK)
	if heat >= 0.0:
		_draw_heat(area)
	if race.x >= 0.0:
		_draw_race(area)
	if _pop_age < 1.1:
		var grow := 1.0 + 0.7 * exp(-14.0 * _pop_age)
		_words(_pop, area.y * 0.36, int(52 * grow), Color(_pop_color, clampf((1.1 - _pop_age) * 4.0, 0.0, 1.0)))
	if not intro.is_empty():
		_sheet.draw_rect(Rect2(0, area.y * 0.5, area.x, area.y * 0.42), Color(0.07, 0.05, 0.05, 0.72))
		_words(intro[0], area.y * 0.6, 46, HudStyle.ACCENT)
		_words(intro[1], area.y * 0.68, 27, HudStyle.INK)
		_words(intro[2], area.y * 0.75, 27, HudStyle.INK)
		var blink := 0.65 + 0.35 * sin(_clock * 5.0)
		_words(intro[3], area.y * 0.86, 28, Color(HudStyle.TEAL, blink))
	elif not result.is_empty():
		var shown := clampf(_result_age * 6.0, 0.0, 1.0)
		_sheet.draw_rect(Rect2(0, area.y * 0.4, area.x, area.y * 0.42), Color(0.07, 0.05, 0.05, 0.75 * shown))
		_words(result[0], area.y * 0.54, int(66 + 60 * (1.0 - shown)), Color(result_color, shown))
		_words(result[1], area.y * 0.64, 28, Color(HudStyle.INK, shown))
		if _result_age > 0.4:
			_words(result[2], area.y * 0.755, 32, Color(HudStyle.TEAL, 0.65 + 0.35 * sin(_clock * 5.0)))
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
	_sheet.draw_rect(Rect2(box.position.x + wide * 0.8, box.position.y, wide * 0.2, box.size.y), Color(0.45, 0.08, 0.05))
	var color := HudStyle.GOOD.lerp(HudStyle.ACCENT, clampf(heat * 2.0, 0.0, 1.0)).lerp(HudStyle.BAD, clampf(heat * 2.5 - 1.3, 0.0, 1.0))
	_sheet.draw_rect(Rect2(box.position, Vector2(wide * clampf(heat, 0.0, 1.0), box.size.y)), color)
	_words("ENGINE HEAT", box.position.y + 26, 22, HudStyle.INK)


func _draw_race(area: Vector2) -> void:
	var wide := minf(area.x - 80.0, 640.0)
	var left := (area.x - wide) / 2.0
	var y := area.y - 40.0
	_sheet.draw_rect(Rect2(left - 6, y - 6, wide + 12, 20), Color(0.08, 0.05, 0.04, 0.85))
	_sheet.draw_rect(Rect2(left + wide - 4, y - 14, 8, 36), HudStyle.INK)
	# The gap is drawn larger than it is, or the two dots would sit on top of each other.
	var apart := clampf((race.x - race.y) * 4.0, -0.14, 0.14)
	var middle := (race.x + race.y) / 2.0
	for side: Array in [[middle - apart / 2.0, rival_color, ""], [middle + apart / 2.0, HudStyle.BAD, "YOU"]]:
		var at := Vector2(left + wide * clampf(side[0], 0.0, 1.0), y + 4)
		_sheet.draw_circle(at, 15, Color(0.05, 0.03, 0.03))
		_sheet.draw_circle(at, 12, side[1])
		_sheet.draw_string_outline(HudStyle.font(), at + Vector2(-40, -18), side[2], HORIZONTAL_ALIGNMENT_CENTER, 80, 18, 8, Color(0.08, 0.04, 0.02))
		_sheet.draw_string(HudStyle.font(), at + Vector2(-40, -18), side[2], HORIZONTAL_ALIGNMENT_CENTER, 80, 18, HudStyle.INK)
