class_name PickScreen
extends CanvasLayer
## Between pulls, on one screen: take one of three parts and go. Money can also go on a
## repair, three new cards or the gold part. Keys 1, 2, 3 pick; R repairs, N deals new
## cards, G buys the gold part.

## A part was taken: start the pull.
signal picked

var _run: RunState
var _root := Control.new()


func show_run(run: RunState) -> void:
	_run = run
	if not _root.is_inside_tree():
		_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_root)
		_root.resized.connect(_build)
	show()
	_build()


func _choose(index: int) -> void:
	if not visible or (index >= _run.offer.size() and not _run.offer.is_empty()):
		return
	_run.take(index)
	hide()
	picked.emit()


func _spend(action: Callable) -> void:
	action.call()
	_build.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or not key or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			_choose(key.physical_keycode - KEY_1)
		KEY_R:
			_spend(_run.repair)
		KEY_N:
			_spend(_run.reroll)
		KEY_G:
			_spend(_run.buy_gold)
		_:
			return
	get_viewport().set_input_as_handled()


## Laid out again after every change. Cards sit side by side, or stacked on a tall screen.
func _build() -> void:
	for child in _root.get_children():
		child.queue_free()
	var tall := _root.size.x < _root.size.y
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.08, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.custom_minimum_size.x = 620 if tall else 940
	centre.add_child(list)

	var rival := _run.rival()
	list.add_child(_line("PULL %d OF %d" % [_run.round_index + 1, RunRivals.ALL.size()], 20, HudStyle.TEAL))
	list.add_child(_line("BEAT %s: %d FT" % [rival.name, rival.mark], 38, HudStyle.ACCENT))
	list.add_child(_line(rival.warns, 20, HudStyle.INK))
	var status := "$%d" % _run.cash
	if _run.damage > 0:
		status += "     ENGINE DAMAGE %d / %d" % [_run.damage, RunState.MAX_DAMAGE]
	list.add_child(_line(status, 24, HudStyle.BAD.lightened(0.3) if _run.damage > 0 else HudStyle.INK))

	var cards := BoxContainer.new()
	cards.vertical = tall
	cards.add_theme_constant_override("separation", 14)
	list.add_child(cards)
	for i in _run.offer.size():
		var part: Dictionary = Parts.ALL[_run.offer[i]]
		var mate := Parts.works_with(_run.offer[i], _run.parts)
		var card := _card("", HudStyle.TEAL if mate != "" else HudStyle.INK)
		card.custom_minimum_size = Vector2(0, 130 if tall else 210)
		_fill(card, "%d.  %s" % [i + 1, part.name], part, mate)
		card.pressed.connect(_choose.bind(i))
		cards.add_child(card)
	if _run.offer.is_empty():
		var go := HudStyle.button("PULL  >")
		go.pressed.connect(_choose.bind(0))
		cards.add_child(go)
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var shop := BoxContainer.new()
	shop.vertical = tall
	shop.add_theme_constant_override("separation", 10)
	list.add_child(shop)
	_add_buy(shop, "REPAIR (R)  $%d" % _run.repair_price(), _run.can_repair(), _run.repair)
	_add_buy(shop, "NEW CARDS (N)  $%d" % RunState.REROLL_PRICE, _run.can_reroll(), _run.reroll)
	if _run.gold != "":
		var part: Dictionary = Parts.ALL[_run.gold]
		_add_buy(shop, "%s (G)  $%d\n%s. %s" % [part.name, RunState.GOLD_PRICE, part.good.trim_suffix("."),
				part.bad], _run.can_buy_gold(), _run.buy_gold)

	if not _run.parts.is_empty():
		var names: PackedStringArray = []
		for id in _run.parts:
			names.append(Parts.ALL[id].name)
		var owned := _line("ON YOUR TRACTOR: " + ",  ".join(names), 16, HudStyle.INK)
		owned.modulate.a = 0.75
		list.add_child(owned)


func _add_buy(row: BoxContainer, words: String, enabled: bool, action: Callable) -> void:
	var button := _card(words, HudStyle.ACCENT)
	button.add_theme_font_size_override("font_size", 17)
	button.custom_minimum_size.y = 58
	button.disabled = not enabled
	button.pressed.connect(_spend.bind(action))
	row.add_child(button)


## The card's words: name, what is good in green, what it costs you in red.
static func _fill(card: Button, title: String, part: Dictionary, mate: String) -> void:
	var words := VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(_line(title, 21, HudStyle.INK))
	words.add_child(_line(part.good, 18, HudStyle.GOOD.lightened(0.3)))
	words.add_child(_line(part.bad, 18, HudStyle.BAD.lightened(0.3)))
	if mate != "":
		words.add_child(_line("WORKS WITH " + mate, 15, HudStyle.TEAL))
	card.add_child(words)


static func _line(text: String, size: int, color: Color) -> Label:
	var label := HudStyle.label(size, text)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func _card(text: String, ink: Color) -> Button:
	var button := HudStyle.button(text)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 21)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := HudStyle.panel(Color(0.27, 0.28, 0.34) if state == "hover" else HudStyle.DARK)
		box.set_border_width_all(2)
		box.border_color = Color(ink, 0.2 if state == "disabled" else 0.7)
		button.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.58))
	return button
