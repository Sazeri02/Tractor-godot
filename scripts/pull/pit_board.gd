class_name PitBoard
extends CanvasLayer
## The board beside the track, before and after a pull: the mark to beat, the money, the
## engine, and three things to decide. Arrow keys choose, Space goes.

signal chosen
signal repaired

const DIRT: Array[String] = ["DRY AND DUSTY", "GOOD CLAY", "WATERED THIS MORNING"]
const ROWS := [
	["GEAR", "gear", ["2ND", "3RD", "4TH"],
			["Slow and sure. Little momentum.", "Quick, but the tires let go sooner.", "Carries the most speed. Bogs when it gets heavy."]],
	["TIRES", "pressure", ["8 PSI", "12 PSI", "17 PSI"],
			["Bites in wet clay. Slides on dry.", "Fair on any dirt.", "Bites in dry clay. Slides on wet."]],
	["WEIGHTS", "weight", ["REAR", "MIDDLE", "FRONT"],
			["The nose comes up early. Hard to steer.", "The nose floats late in the pull.", "The nose stays down and steers. Rolls heavier."]],
]

var _season: Season
var _row := 0
var _box := VBoxContainer.new()
var _title := HudStyle.label(38)
var _lines := HudStyle.label(22)
var _choices := VBoxContainer.new()
var _buttons: Array[Array] = []
var _about := HudStyle.label(20)
var _repair := HudStyle.button("")
var _go := HudStyle.button("")
var _can_go := false


func _ready() -> void:
	var side := MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "right", "top", "bottom"]:
		side.add_theme_constant_override("margin_" + edge, 18)
	add_child(side)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HudStyle.panel())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size.x = 430
	side.add_child(panel)
	_box.add_theme_constant_override("separation", 10)
	panel.add_child(_box)
	for label: Label in [_title, _lines, _about]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override("font_color", HudStyle.ACCENT)
	_about.custom_minimum_size.y = 56
	_box.add_child(_title)
	_box.add_child(_lines)
	_box.add_child(_choices)
	for i in ROWS.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		var name := HudStyle.label(20, ROWS[i][0])
		name.custom_minimum_size.x = 112
		line.add_child(name)
		var made: Array[Button] = []
		for j in 3:
			var button := HudStyle.button(ROWS[i][2][j])
			button.add_theme_font_size_override("font_size", 19)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(_pick.bind(i, j))
			line.add_child(button)
			made.append(button)
		_buttons.append(made)
		_choices.add_child(line)
	_choices.add_child(_about)
	_box.add_child(_repair)
	_box.add_child(_go)
	_repair.add_theme_font_size_override("font_size", 20)
	_repair.pressed.connect(_fix)
	_go.pressed.connect(func() -> void: chosen.emit())


## Before a pull. `walt` is his distance in feet.
func show_choices(season: Season, walt: float, damp: float) -> void:
	_season = season
	_title.text = "BEAT %s" % PullHud.feet_and_inches(walt)
	_lines.text = "%s\nEntry $%d.  Win $%d.  You have $%d.%s" % [DIRT[clampi(roundi(damp * 1.4) + 1, 0, 2)], season.fee(), season.purse(),
			season.cash, "" if season.pulls == 0 else "\nYou won %d.  %d makes you county champion." % [season.wins, Season.WINS_NEEDED]]
	_choices.show()
	_go.text = "TO THE LINE  (SPACE)"
	_refresh()
	_appear()


## After a pull, or when the money is gone.
func show_result(title: String, lines: String, next: String) -> void:
	_title.text = title
	_lines.text = lines
	_choices.hide()
	_repair.hide()
	_go.text = next
	_appear()


func _appear() -> void:
	show()
	# The gas is still down when a pull ends, so a key only counts once it has been up.
	_can_go = not Input.is_key_pressed(KEY_SPACE)


func _refresh() -> void:
	for i in ROWS.size():
		var now: int = _season.get(ROWS[i][1])
		for j in 3:
			var button: Button = _buttons[i][j]
			button.modulate = Color.WHITE if j == now else Color(0.5, 0.5, 0.55)
	_about.text = ROWS[_row][3][_season.get(ROWS[_row][1])]
	var cost := _season.repair_cost()
	_repair.visible = cost >= 20
	_repair.text = "ENGINE %d%% WORN.  REPAIR $%d  (R)" % [roundi(_season.engine * 100.0), cost]


func _pick(row: int, choice: int) -> void:
	_row = row
	_season.set(ROWS[row][1], clampi(choice, 0, 2))
	_refresh()
	chosen_changed.emit()


signal chosen_changed


func _fix() -> void:
	_season.repair()
	repaired.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key.echo:
		return
	if key.physical_keycode == KEY_SPACE and not key.pressed:
		_can_go = true
	if not key.pressed:
		return
	var choosing := _choices.visible
	match key.physical_keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			if _can_go or key.physical_keycode != KEY_SPACE:
				_can_go = false
				chosen.emit()
		KEY_UP, KEY_W:
			if choosing:
				_pick((_row + 2) % 3, _season.get(ROWS[(_row + 2) % 3][1]))
		KEY_DOWN, KEY_S:
			if choosing:
				_pick((_row + 1) % 3, _season.get(ROWS[(_row + 1) % 3][1]))
		KEY_LEFT, KEY_A:
			if choosing:
				_pick(_row, _season.get(ROWS[_row][1]) - 1)
		KEY_RIGHT, KEY_D:
			if choosing:
				_pick(_row, _season.get(ROWS[_row][1]) + 1)
		KEY_R:
			if choosing:
				_fix()
