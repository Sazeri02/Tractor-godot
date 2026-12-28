class_name FairResults
extends CanvasLayer
## The end of the county fair: your three pulls and where your best one placed.

signal garage_pressed
signal again_pressed

## The other entrants and their best pulls, in feet. A full pull beats all of them.
const RIVALS := {
	"BIG BERTHA": 291.4,
	"GREEN MACHINE": 276.8,
	"OLD SMOKEY": 254.1,
	"BLUE MULE": 231.6,
	"RUSTY NAIL": 205.3,
}


## Names and distances, furthest first. On a tie the player goes ahead.
static func standings(player: String, best: float) -> Array[Array]:
	var rows: Array[Array] = [[player, best, true]]
	for rival: String in RIVALS:
		rows.append([rival, RIVALS[rival], false])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1] > b[1] or (a[1] == b[1] and a[2]))
	return rows


static func place_name(place: int) -> String:
	return "%d%s" % [place, ["st", "nd", "rd"][place - 1] if place <= 3 else "th"]


func show_fair(chosen: GarageSetup, feet: Array[float]) -> void:
	var best: float = feet.max()
	var rows := standings(chosen.name, best)
	var place := 1
	while not rows[place - 1][2]:
		place += 1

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

	var title := HudStyle.label(40, "County champion!" if place == 1 else "%s place" % place_name(place))
	title.add_theme_color_override("font_color", HudStyle.ACCENT)
	list.add_child(title)
	var pulls: PackedStringArray = []
	for i in feet.size():
		pulls.append("Pull %d: %.1f ft" % [i + 1, feet[i]])
	list.add_child(HudStyle.label(18, "    ".join(pulls)))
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
