class_name FairResults
extends CanvasLayer
## The end of the county fair: your three pulls and where your best one placed.

signal garage_pressed
signal again_pressed

func show_fair(chosen: GarageSetup, feet: Array[float], repairs: int) -> void:
	var best: float = feet.max()
	var rows := Fair.standings(chosen.name, best, feet.size())
	var place := Fair.place_of(best, feet.size())

	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.08, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HudStyle.panel())
	panel.custom_minimum_size.x = 500
	centre.add_child(panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	panel.add_child(list)

	var title := HudStyle.label(40, "County champion!" if place == 1 else "%s place" % Fair.place_name(place))
	title.add_theme_color_override("font_color", HudStyle.ACCENT)
	list.add_child(title)
	var pulls: PackedStringArray = []
	for i in feet.size():
		pulls.append("Pull %d: %.1f ft" % [i + 1, feet[i]])
	list.add_child(HudStyle.label(18, "    ".join(pulls)))
	var money := "PRIZE  +$%d" % Fair.PRIZES[place - 1]
	if repairs > 0:
		money += "    REPAIRS  -$%d" % repairs
	money += "    YOU HAVE  $%d" % chosen.money
	var paid := HudStyle.label(22, money)
	paid.add_theme_color_override("font_color", HudStyle.ACCENT)
	list.add_child(paid)
	list.add_child(HSeparator.new())
	for i in rows.size():
		var row := HBoxContainer.new()
		var who := HudStyle.label(22, "%d.  %s" % [i + 1, rows[i][0]])
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var far := HudStyle.label(22, "%.1f ft" % rows[i][1])
		if rows[i][2]:
			for node: Label in [who, far]:
				node.add_theme_color_override("font_color", HudStyle.TEAL)
		row.add_child(who)
		row.add_child(far)
		list.add_child(row)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	var garage := HudStyle.button("BACK TO GARAGE")
	var again := HudStyle.button("ENTER AGAIN  >")
	garage.pressed.connect(func() -> void: garage_pressed.emit())
	again.pressed.connect(func() -> void: again_pressed.emit())
	for button: Button in [garage, again]:
		button.focus_mode = Control.FOCUS_ALL
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	list.add_child(buttons)
	# Not focused yet: the gas key is often still being tapped as this appears.
	get_tree().create_timer(1.0).timeout.connect(garage.grab_focus)
