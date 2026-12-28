class_name RetakePanel
extends CanvasLayer
## The retake's own display: the offer after a run, the retry-zone slider, the gap to the
## ghost, and the result of a retake.

signal retake_pressed
signal new_pull_pressed
## The player moved the starting point, in feet.
signal start_dragged(feet: float)

var _offer := PanelContainer.new()
var _offer_text := HudStyle.label(20)
var _offer_button := HudStyle.button("Rewind and retake  (T)")
var _title := HudStyle.label(26, "Retake practice")
var _gap := HudStyle.label(34)
var _zone := PanelContainer.new()
var _zone_from := HudStyle.label(20)
var _zone_to := HudStyle.label(20)
var _zone_note := HudStyle.label(20)
var _slider := HSlider.new()
var _result := PanelContainer.new()
var _result_title := HudStyle.label(40)
var _result_text := HudStyle.label(22)


func _ready() -> void:
	_build()
	hide_all()


func hide_all() -> void:
	for node: Control in [_offer, _title, _gap, _zone, _result]:
		node.hide()


## After a normal run. Shows that the search is running until show_offer is called.
func show_searching() -> void:
	_offer_text.text = "Looking for your biggest mistake..."
	_offer_button.hide()
	_offer.show()


func show_offer(start_feet: float, possible_feet: float, found: bool) -> void:
	if found:
		_offer_text.text = "Biggest mistake near %d ft. %d ft was still possible." \
				% [start_feet, possible_feet]
	else:
		_offer_text.text = "No big mistakes. Want to try the last stretch again?"
	_offer_button.show()
	_offer.show()


## The run is frozen at the starting point. The handle can be dragged to pick another.
func show_ready(first_feet: float, start_feet: float, ghost_feet: float) -> void:
	hide_all()
	_title.show()
	_zone.show()
	_slider.editable = true
	_slider.min_value = first_feet
	_slider.max_value = maxf(ghost_feet, first_feet + 1.0)
	_slider.set_value_no_signal(start_feet)
	_zone_from.text = "%d ft" % first_feet
	_zone_to.text = "%d ft" % ghost_feet
	_zone_note.text = "Drag to pick a start"


## While pulling. The zone runs from the start of the retake to where the ghost stopped.
func show_progress(start_feet: float, feet: float, ghost_feet: float, gap_feet: float) -> void:
	_slider.editable = false
	_slider.min_value = start_feet
	_slider.max_value = maxf(ghost_feet, start_feet + 1.0)
	_slider.set_value_no_signal(feet)
	_zone_from.text = "%d ft" % start_feet
	_zone_to.text = "%d ft" % ghost_feet
	_zone_note.text = "Retry zone"
	_gap.text = "%+.1f ft" % gap_feet
	_gap.add_theme_color_override("font_color", HudStyle.GHOST if gap_feet >= 0.0 else HudStyle.BAD.lightened(0.3))
	_gap.show()


func show_result(feet: float, ghost_feet: float) -> void:
	var gap := feet - ghost_feet
	_zone.hide()
	_gap.hide()
	if gap > 0.05:
		_result_title.text = "You beat your ghost!"
		_result_text.text = "%.1f ft, which is %.1f ft further than last time." % [feet, gap]
	elif gap > -0.05:
		_result_title.text = "Dead heat"
		_result_text.text = "%.1f ft, the same as last time." % feet
	else:
		_result_title.text = "The ghost wins"
		_result_text.text = "%.1f ft, which is %.1f ft short of last time." % [feet, -gap]
	_result.show()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for node: Label in [_title, _gap]:
		node.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
		node.add_theme_constant_override("outline_size", 12)

	root.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_title.position = Vector2(20, 14)
	_title.add_theme_color_override("font_color", HudStyle.ACCENT)
	root.add_child(_gap)
	_gap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_gap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gap.offset_top = 150

	_offer.add_theme_stylebox_override("panel", HudStyle.panel(Color(0.1, 0.07, 0.05, 0.88)))
	_place_bottom(root, _offer, -16)
	var offer_list := VBoxContainer.new()
	_offer.add_child(offer_list)
	_offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	offer_list.add_child(_offer_text)
	offer_list.add_child(_offer_button)
	_offer_button.pressed.connect(func() -> void: retake_pressed.emit())

	# Sits above the wheelspin meter and the prompt.
	var strip := HudStyle.panel()
	strip.content_margin_top = 4
	strip.content_margin_bottom = 4
	_zone.add_theme_stylebox_override("panel", strip)
	_place_bottom(root, _zone, -160)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_zone.add_child(row)
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.custom_minimum_size.y = 36
	_slider.step = 0.1
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(func(feet: float) -> void: start_dragged.emit(feet))
	for node: Control in [_zone_note, _zone_from, _slider, _zone_to]:
		row.add_child(node)

	_result.add_theme_stylebox_override("panel", HudStyle.panel(Color(0.1, 0.07, 0.05, 0.88)))
	root.add_child(_result)
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size.x = 480
	var result_list := VBoxContainer.new()
	result_list.add_theme_constant_override("separation", 10)
	_result.add_child(result_list)
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var again := HudStyle.button("Retake again  (Space)")
	again.pressed.connect(func() -> void: retake_pressed.emit())
	var fresh := HudStyle.button("New pull from the start  (R)")
	fresh.pressed.connect(func() -> void: new_pull_pressed.emit())
	for node: Control in [_result_title, _result_text, again, fresh]:
		result_list.add_child(node)


func _place_bottom(root: Control, panel: PanelContainer, bottom: float) -> void:
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_bottom = bottom
