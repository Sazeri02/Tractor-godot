class_name GarageMenu
extends CanvasLayer
## The garage's buttons and sliders. Everything works with a mouse, a finger or the keyboard.

signal track_pressed

## How fast the view turns while a turn button or key is held, in radians a second.
const TURN_SPEED := 1.2

var _setup: GarageSetup
var _garage: GarageView
var _root := Control.new()
var _panel := PanelContainer.new()
var _name := HudStyle.label(36)
var _name_edit := LineEdit.new()
var _number := HudStyle.label(30)
var _psi := HudStyle.label(21)
var _ballast := HudStyle.label(21)
var _swatches: Array[Button] = []
var _turn_row := HBoxContainer.new()
var _turn_left := _small_button("<")
var _turn_right := _small_button(">")
var _track_button := HudStyle.button("TO THE TRACK   >")
var _money := HudStyle.label(22)
var _setup_page := VBoxContainer.new()
var _shop_page := VBoxContainer.new()
var _tabs: Array[Button] = []
## For each upgrade: the label showing its level, and its buy button.
var _levels: Array[Label] = []
var _buys: Array[Button] = []


func setup(chosen: GarageSetup, garage: GarageView) -> void:
	_setup = chosen
	_garage = garage
	_build()
	_garage.set_paint(GarageSetup.PAINTS[_setup.paint])
	_garage.set_number(_setup.number)
	_refresh()
	_root.resized.connect(_fit)
	_fit()
	_track_button.grab_focus()


func _process(delta: float) -> void:
	var turn := 0.0
	if _turn_left.button_pressed:
		turn -= 1.0
	if _turn_right.button_pressed:
		turn += 1.0
	if not _name_edit.visible:
		turn += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	if turn != 0.0:
		_garage.turn_by(turn * TURN_SPEED * delta)


func _refresh() -> void:
	_name.text = _setup.name
	_number.text = str(_setup.number)
	_psi.text = "%d PSI" % roundi(_setup.psi)
	_ballast.text = "%d LB" % roundi(_setup.ballast)
	for i in _swatches.size():
		_swatches[i].set_meta("chosen", i == _setup.paint)
		_swatches[i].queue_redraw()
	_money.text = "$%d" % _setup.money
	for i in _buys.size():
		var key: String = GarageSetup.UPGRADES[i][0]
		var cost := _setup.price(key)
		_levels[i].text = "LEVEL %d / %d" % [_setup.get(key), GarageSetup.MAX_LEVEL]
		_buys[i].text = "$%d" % cost if cost > 0 else "MAXED"
		_buys[i].disabled = cost == 0 or cost > _setup.money


func _choose_paint(index: int) -> void:
	_setup.paint = index
	_garage.set_paint(GarageSetup.PAINTS[index])
	_refresh()
	_setup.save()


func _change_number(by: int) -> void:
	_setup.number = wrapi(_setup.number + by, 1, 100)
	_garage.set_number(_setup.number)
	_refresh()
	_setup.save()


func _show_page(shop: bool) -> void:
	_setup_page.visible = not shop
	_shop_page.visible = shop
	for i in _tabs.size():
		_tabs[i].modulate = Color.WHITE if (i == 1) == shop else Color(1, 1, 1, 0.55)
	# The panel changes height once the hidden page has left the layout.
	_fit.call_deferred()


func _buy(key: String) -> void:
	if _setup.buy(key):
		_refresh()
		_setup.save()


func _edit_name() -> void:
	if _name_edit.visible:
		_keep_name()
		return
	_name.hide()
	_name_edit.text = _setup.name
	_name_edit.show()
	_name_edit.grab_focus()
	_name_edit.edit()
	_name_edit.select_all()


func _keep_name() -> void:
	if not _name_edit.visible:
		return
	var typed := _name_edit.text.strip_edges().to_upper()
	if typed != "":
		_setup.name = typed
	_name_edit.hide()
	_name.show()
	_refresh()
	_setup.save()


## The menu sits on the right of a wide screen and along the bottom of a tall one.
func _fit() -> void:
	var tall := _root.size.x < _root.size.y
	var height := _panel.get_combined_minimum_size().y
	if tall:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_panel.offset_left = 12
		_panel.offset_right = -12
		_panel.offset_top = -height - 12
		_panel.offset_bottom = -12
		_turn_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_turn_row.offset_bottom = -height - 24
	else:
		_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		_panel.offset_left = -372
		_panel.offset_right = -12
		_panel.offset_top = -height / 2.0
		_panel.offset_bottom = height / 2.0
		_turn_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_turn_row.offset_left = -200 - _turn_row.size.x / 2.0
		_turn_row.offset_right = -200 + _turn_row.size.x / 2.0
		_turn_row.offset_bottom = -18
	_garage.set_tall(tall)


func _build() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var title := PanelContainer.new()
	title.add_theme_stylebox_override("panel", HudStyle.slant())
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = Vector2(20, 14)
	title.add_child(HudStyle.label(34, "GARAGE"))
	_root.add_child(title)

	_turn_row.add_theme_constant_override("separation", 18)
	_turn_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_turn_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hint := HudStyle.label(20, "DRAG TO ROTATE")
	hint.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.06, 0.9))
	hint.add_theme_constant_override("outline_size", 8)
	for node: Control in [_turn_left, hint, _turn_right]:
		_turn_row.add_child(node)
	_root.add_child(_turn_row)

	_panel.add_theme_stylebox_override("panel", HudStyle.panel())
	_root.add_child(_panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	_panel.add_child(list)

	var stock := HudStyle.label(20, "STOCK CLASS")
	stock.add_theme_color_override("font_color", HudStyle.ACCENT)
	stock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money.add_theme_color_override("font_color", HudStyle.TEAL)
	var top_row := HBoxContainer.new()
	top_row.add_child(stock)
	top_row.add_child(_money)
	list.add_child(top_row)
	var name_row := HBoxContainer.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.clip_text = true
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.max_length = GarageSetup.NAME_LENGTH
	_name_edit.add_theme_font_override("font", HudStyle.font())
	_name_edit.add_theme_font_size_override("font_size", 26)
	_name_edit.text_submitted.connect(func(_text: String) -> void:
		_keep_name()
		_track_button.grab_focus())
	_name_edit.focus_exited.connect(_keep_name)
	_name_edit.hide()
	var pencil := _small_button("")
	pencil.focus_mode = Control.FOCUS_ALL
	pencil.draw.connect(_draw_pencil.bind(pencil))
	pencil.pressed.connect(_edit_name)
	for node: Control in [_name, _name_edit, pencil]:
		name_row.add_child(node)
	list.add_child(name_row)
	var tabs := HBoxContainer.new()
	for i in 2:
		var tab := _small_button(["SETUP", "UPGRADES"][i])
		tab.focus_mode = Control.FOCUS_ALL
		tab.add_theme_font_size_override("font_size", 20)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_show_page.bind(i == 1))
		_tabs.append(tab)
		tabs.add_child(tab)
	list.add_child(tabs)
	for page: VBoxContainer in [_setup_page, _shop_page]:
		page.add_theme_constant_override("separation", 6)
		list.add_child(page)
	_build_shop()

	_setup_page.add_child(HudStyle.label(21, "PAINT"))
	var paints := HBoxContainer.new()
	paints.add_theme_constant_override("separation", 10)
	for i in GarageSetup.PAINTS.size():
		var swatch := _swatch(GarageSetup.PAINTS[i])
		swatch.pressed.connect(_choose_paint.bind(i))
		swatch.draw.connect(_draw_check.bind(swatch, GarageSetup.PAINTS[i]))
		_swatches.append(swatch)
		paints.add_child(swatch)
	_setup_page.add_child(paints)

	var number_row := HBoxContainer.new()
	number_row.add_theme_constant_override("separation", 10)
	var number_words := HudStyle.label(21, "NUMBER")
	number_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_row.add_child(number_words)
	_number.custom_minimum_size.x = 70
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var less := _small_button("-")
	var more := _small_button("+")
	less.pressed.connect(_change_number.bind(-1))
	more.pressed.connect(_change_number.bind(1))
	for node: Button in [less, more]:
		node.focus_mode = Control.FOCUS_ALL
	for node: Control in [less, _number, more]:
		number_row.add_child(node)
	_setup_page.add_child(number_row)
	_setup_page.add_child(HSeparator.new())

	_add_slider(_setup_page, "TIRE PRESSURE", _psi, Vector3(6, 24, 1), _setup.psi,
			"Soft suits pale dry dirt. Firm suits dark damp dirt.",
			func(value: float) -> void: _setup.psi = value)
	_add_slider(_setup_page, "FRONT BALLAST", _ballast, Vector3(0, 400, 25), _setup.ballast,
			"More keeps the nose down. Less puts more weight on the rear.",
			func(value: float) -> void: _setup.ballast = value)

	_track_button.focus_mode = Control.FOCUS_ALL
	_track_button.custom_minimum_size.y = 58
	_track_button.pressed.connect(func() -> void:
		_keep_name()
		track_pressed.emit())
	list.add_child(_track_button)
	_show_page(false)


func _build_shop() -> void:
	for upgrade in GarageSetup.UPGRADES:
		var row := HBoxContainer.new()
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", -2)
		words.add_child(HudStyle.label(22, upgrade[1]))
		var note := HudStyle.label(13, upgrade[2])
		note.modulate.a = 0.7
		words.add_child(note)
		var level := HudStyle.label(14)
		level.add_theme_color_override("font_color", HudStyle.ACCENT)
		words.add_child(level)
		var buy := _small_button("")
		buy.focus_mode = Control.FOCUS_ALL
		buy.custom_minimum_size = Vector2(100, 52)
		buy.add_theme_stylebox_override("disabled", HudStyle.panel(Color(0.16, 0.17, 0.2)))
		buy.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.62))
		buy.pressed.connect(_buy.bind(upgrade[0]))
		row.add_child(words)
		row.add_child(buy)
		_shop_page.add_child(row)
		_shop_page.add_child(HSeparator.new())
		_levels.append(level)
		_buys.append(buy)
	var tip := HudStyle.label(13, "Place higher at the fair to win more money.")
	tip.modulate.a = 0.7
	_shop_page.add_child(tip)


## The range is (lowest, highest, step).
func _add_slider(list: VBoxContainer, words: String, shown: Label, limits: Vector3, value: float,
		note: String, changed: Callable) -> void:
	var row := HBoxContainer.new()
	var title := HudStyle.label(21, words)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(shown)
	list.add_child(row)
	var slider := HSlider.new()
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = limits.z
	slider.value = value
	slider.custom_minimum_size.y = 32
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(0.42, 0.42, 0.45)
	bar.set_corner_radius_all(5)
	bar.content_margin_top = 5
	bar.content_margin_bottom = 5
	var filled := bar.duplicate() as StyleBoxFlat
	filled.bg_color = HudStyle.ACCENT
	slider.add_theme_stylebox_override("slider", bar)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	for state: String in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(state, _knob())
	slider.value_changed.connect(func(new_value: float) -> void:
		changed.call(new_value)
		_refresh()
		_setup.save())
	list.add_child(slider)
	var help := HudStyle.label(13, note)
	help.modulate.a = 0.7
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Without a width, a wrapping label asks for one word per line.
	help.custom_minimum_size.x = 320
	list.add_child(help)


static func _knob() -> Texture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.9, 1.0])
	gradient.colors = PackedColorArray([HudStyle.INK, HudStyle.INK, Color(HudStyle.INK, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 30
	texture.height = 30
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


static func _small_button(text: String) -> Button:
	var node := HudStyle.button(text)
	node.custom_minimum_size = Vector2(52, 44)
	for state: String in ["normal", "hover", "pressed"]:
		var box := HudStyle.panel(Color(0.2, 0.21, 0.25) if state == "normal" else Color(0.32, 0.33, 0.38))
		box.set_content_margin_all(2)
		box.set_border_width_all(2)
		box.border_color = Color(0.55, 0.55, 0.58)
		node.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, HudStyle.INK)
	return node


static func _swatch(color: Color) -> Button:
	var node := HudStyle.button("")
	node.focus_mode = Control.FOCUS_ALL
	node.custom_minimum_size = Vector2(56, 52)
	for state: String in ["normal", "hover", "pressed"]:
		var box := HudStyle.panel(color.lightened(0.15) if state == "hover" else color)
		box.set_content_margin_all(0)
		node.add_theme_stylebox_override(state, box)
	return node


## A tick on the chosen paint. Drawn, because the browser's font has no tick.
static func _draw_check(button: Button, color: Color) -> void:
	if not button.get_meta("chosen", false):
		return
	var ink := Color(0.13, 0.08, 0.04) if color.get_luminance() > 0.6 else HudStyle.INK
	var middle := button.size / 2.0
	button.draw_polyline(PackedVector2Array([middle + Vector2(-12, 1), middle + Vector2(-3, 10),
			middle + Vector2(13, -9)]), ink, 6.0, true)


static func _draw_pencil(button: Button) -> void:
	var middle := button.size / 2.0
	button.draw_line(middle + Vector2(-7, 7), middle + Vector2(8, -8), HudStyle.INK, 7.0, true)
	button.draw_colored_polygon(PackedVector2Array([middle + Vector2(-13, 13),
			middle + Vector2(-10, 5), middle + Vector2(-5, 10)]), HudStyle.INK)
