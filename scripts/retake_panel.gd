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
var _offer_button := HudStyle.button("REWIND AND RETAKE  (T)")
var _gap_tag := PanelContainer.new()
var _gap := HudStyle.label(28)
var _zone := PanelContainer.new()
var _zone_from := HudStyle.label(20)
var _zone_to := HudStyle.label(20)
var _zone_note := HudStyle.label(20)
var _slider := HSlider.new()
var _result := PanelContainer.new()
var _result_title := HudStyle.label(40)
var _result_text := HudStyle.label(22)
var _fresh := HudStyle.button("NEXT PULL  >")


func _ready() -> void:
	_build()
	hide_all()


func set_next_words(words: String) -> void:
	_fresh.text = words


func hide_all() -> void:
	for node: Control in [_offer, _gap_tag, _zone, _result]:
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
	_zone.show()
	_slider.editable = true
	_slider.min_value = first_feet
	_slider.max_value = maxf(ghost_feet, first_feet + 1.0)
	_slider.set_value_no_signal(start_feet)
	_zone_from.text = "%d ft" % first_feet
	_zone_to.text = "%d ft" % ghost_feet
	_zone_note.text = "PICK START"


## While pulling. The zone runs from the start of the retake to where the ghost stopped.
func show_progress(start_feet: float, feet: float, ghost_feet: float, gap_feet: float) -> void:
	_slider.editable = false
	_slider.min_value = start_feet
	_slider.max_value = maxf(ghost_feet, start_feet + 1.0)
	_slider.set_value_no_signal(feet)
	_zone_from.text = "%d ft" % start_feet
	_zone_to.text = "%d ft" % ghost_feet
	_zone_note.text = "RETRY ZONE"
	_gap.text = "%+.1f ft" % gap_feet
	_gap_tag.self_modulate = HudStyle.TEAL if gap_feet >= 0.0 else HudStyle.BAD.lightened(0.25)
	_gap_tag.show()


func show_result(feet: float, ghost_feet: float) -> void:
	var gap := feet - ghost_feet
	_zone.hide()
	_gap_tag.hide()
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
	# Under the distance, like a tag. The box is white so that it can be tinted.
	_gap_tag.add_theme_stylebox_override("panel", HudStyle.slant(Color.WHITE))
	_gap.add_theme_color_override("font_color", Color(0.08, 0.1, 0.12))
	_gap_tag.add_child(_gap)
	_gap_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gap_tag)
	_gap_tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_gap_tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_gap_tag.offset_top = 142

	_offer.add_theme_stylebox_override("panel", HudStyle.panel())
	_place_bottom(root, _offer, -16)
	var offer_list := VBoxContainer.new()
	_offer.add_child(offer_list)
	_offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offer_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	offer_list.add_child(_offer_text)
	offer_list.add_child(_offer_button)
	_offer_button.pressed.connect(func() -> void: retake_pressed.emit())

	var strip := HudStyle.panel()
	strip.content_margin_top = 4
	strip.content_margin_bottom = 4
	_zone.add_theme_stylebox_override("panel", strip)
	root.add_child(_zone)
	_zone.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_zone.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.resized.connect(_place_zone.bind(root))
	_place_zone(root)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_zone.add_child(row)
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.custom_minimum_size.y = 36
	_slider.step = 0.1
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(func(feet: float) -> void: start_dragged.emit(feet))
	_style_slider()
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override("separation", -4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zone_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_slider)
	middle.add_child(_zone_note)
	var rewind := HudStyle.label(26, "<<")
	for node: Control in [rewind, _zone_from, middle, _zone_to]:
		row.add_child(node)

	_result.add_theme_stylebox_override("panel", HudStyle.panel())
	root.add_child(_result)
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size.x = 480
	var result_list := VBoxContainer.new()
	result_list.add_theme_constant_override("separation", 10)
	_result.add_child(result_list)
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var again := HudStyle.button("RETAKE AGAIN  >")
	again.pressed.connect(func() -> void: retake_pressed.emit())
	_fresh.pressed.connect(func() -> void: new_pull_pressed.emit())
	for node: Control in [_result_title, _result_text, again, _fresh]:
		result_list.add_child(node)


## A thin gold line with a round cream handle.
func _style_slider() -> void:
	var line := StyleBoxFlat.new()
	line.bg_color = HudStyle.ACCENT
	line.set_corner_radius_all(3)
	line.content_margin_top = 3
	line.content_margin_bottom = 3
	for part: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		_slider.add_theme_stylebox_override(part, line)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.85, 1.0])
	fade.colors = PackedColorArray([HudStyle.INK, HudStyle.INK, Color(HudStyle.INK, 0.0)])
	var knob := GradientTexture2D.new()
	knob.gradient = fade
	knob.width = 26
	knob.height = 26
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	for part: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_slider.add_theme_icon_override(part, knob)


func _place_bottom(root: Control, panel: PanelContainer, bottom: float) -> void:
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_bottom = bottom


## Between the grip bar and the throttle, or above the dial when the screen is narrow.
func _place_zone(root: Control) -> void:
	var narrow := root.size.x < 900.0
	_zone.offset_left = 12 if narrow else 410
	_zone.offset_right = -146
	_zone.offset_bottom = -196 if narrow else -12
