class_name PullHud
extends CanvasLayer
## What is on screen during a pull: the distance with Walt's mark on its bar, and the engine
## speed. Everything else has to be read from the tractor, the dirt and the sound.

const BAR := Vector2(440.0, 18.0)

var feet := 0.0
var walt := 0.0
var rpm := 0.0
## True once the lever has been pulled.
var lever := false
## One line for new drivers. "" shows nothing.
var hint := ""
var paused := false

var _sheet := Control.new()
var _dial := RpmDial.new()
var _hint_shown := ""
var _hint_age := 0.0


## 236.4 becomes 236 ft 5 in. Pulls are won by inches.
static func feet_and_inches(distance: float) -> String:
	var inches := roundi(absf(distance) * 12.0)
	if inches < 12:
		return "%d IN" % inches
	return "%d FT %d IN" % [inches / 12, inches % 12]


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet)
	_dial.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_dial.offset_left = 18
	_dial.offset_right = 188
	_dial.offset_top = -188
	_dial.offset_bottom = -18
	_sheet.add_child(_dial)


func _process(delta: float) -> void:
	_dial.rpm = rpm
	if hint != _hint_shown:
		_hint_shown = hint
		_hint_age = 0.0
	_hint_age += delta
	_sheet.queue_redraw()


func _draw_sheet() -> void:
	var middle := _sheet.size.x / 2.0
	var font := HudStyle.font()
	_plate(Rect2(middle - 160, 10, 320, 62))
	_line(font, feet_and_inches(feet), Vector2(middle, 56), 44, HudStyle.INK)
	var bar := Rect2(middle - BAR.x / 2.0, 80, BAR.x, BAR.y)
	_plate(bar.grow(4))
	_sheet.draw_rect(Rect2(bar.position, Vector2(BAR.x * clampf(feet / 300.0, 0.0, 1.0), BAR.y)), HudStyle.ACCENT)
	if walt > 0.0:
		var at := bar.position.x + BAR.x * walt / 300.0
		_sheet.draw_line(Vector2(at, bar.position.y - 7), Vector2(at, bar.end.y + 7), HudStyle.TEAL, 4.0)
		_line(font, "WALT", Vector2(at, bar.end.y + 28), 18, HudStyle.TEAL)
	if lever:
		_line(font, "T/A", Vector2(103, _sheet.size.y - 200), 22, HudStyle.ACCENT)
	if hint != "":
		# On a tall phone the dial is in the way.
		var low := 240.0 if _sheet.size.x < _sheet.size.y else 44.0
		_line(font, hint, Vector2(middle, _sheet.size.y - low), 26, Color(HudStyle.INK, minf(_hint_age * 5.0, 1.0)))
	if paused:
		_sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color(0, 0, 0, 0.55))
		_line(font, "PAUSED. CLICK TO GO ON.", _sheet.size / 2.0, 40, HudStyle.INK)


## A dark sign with leaning ends.
func _plate(area: Rect2) -> void:
	var lean := area.size.y * 0.22
	_sheet.draw_colored_polygon(PackedVector2Array([area.position + Vector2(lean, 0), Vector2(area.end.x + lean, area.position.y),
			area.end - Vector2(lean, 0), Vector2(area.position.x - lean, area.end.y)]), HudStyle.DARK)


func _line(font: Font, text: String, at: Vector2, tall: int, color: Color) -> void:
	var from := at - Vector2(500, 0)
	_sheet.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 1000, tall, 10, Color(0.08, 0.06, 0.05, color.a * 0.9))
	_sheet.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_CENTER, 1000, tall, color)
