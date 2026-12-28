class_name RunEndScreen
extends CanvasLayer
## The run is over, won or lost: what it opened, a choice of tractor, and straight back in.

## Start the next run. Enter, or the button.
signal again

var _profile: RunProfile
var _armed := false


func show_end(profile: RunProfile, run: RunState, won: bool, opened: String) -> void:
	_profile = profile
	for child in get_children():
		child.queue_free()
	show()
	var root := CenterContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.08, 0.75)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(root)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.custom_minimum_size.x = 560
	root.add_child(list)
	var beaten := RunRivals.ALL.size() if won else run.round_index
	list.add_child(PickScreen._line("CHAMPION!" if won else "%s BEAT YOU" % run.rival().name, 40,
			HudStyle.ACCENT if won else HudStyle.BAD.lightened(0.3)))
	list.add_child(PickScreen._line("Rivals beaten: %d     Best: %d     Run %d" % [beaten, profile.best, profile.runs], 20, HudStyle.INK))
	if opened != "":
		list.add_child(PickScreen._line(Parts.unlock_name(opened), 28, HudStyle.TEAL))
	if profile.tractors().size() > 1:
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		for id in profile.tractors():
			var button := HudStyle.button(Parts.TRACTORS[id].name)
			button.add_theme_font_size_override("font_size", 18)
			button.toggle_mode = true
			button.button_pressed = id == profile.tractor
			button.modulate.a = 1.0 if id == profile.tractor else 0.55
			button.pressed.connect(func() -> void:
				_profile.tractor = id
				_profile.save()
				for other: Button in row.get_children():
					other.modulate.a = 1.0 if other == button else 0.55
					other.button_pressed = other == button)
			row.add_child(button)
		list.add_child(row)
	var button := HudStyle.button("RUN AGAIN  (ENTER)")
	button.pressed.connect(_go)
	list.add_child(button)
	# Keys are often still being hammered as this appears.
	_armed = false
	get_tree().create_timer(0.6).timeout.connect(func() -> void: _armed = true)


func _go() -> void:
	if visible:
		hide()
		again.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and _armed and key and key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_go()
