class_name RunEndScreen
extends CanvasLayer
## The run is over, won or lost: what it opened, a choice of tractor, and straight back in.

## Start the next run. Enter, Space once it has been let go, or the button.
signal again

var _profile: RunProfile
var _armed := false
## Space is the gas, so it only counts after it has been up.
var _space_free := false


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
	if run.short_by > 0.0:
		list.add_child(PickScreen._line("%d FT SHORT" % ceili(run.short_by), 34, HudStyle.INK))
	list.add_child(PickScreen._line("Earned $%d%s" % [run.earned, "   NEW BEST!" if profile.new_best else
			"   (best $%d)" % profile.best_earned], 22, HudStyle.ACCENT))
	list.add_child(PickScreen._line("Rivals beaten: %d     Best: %d     Run %d" % [beaten, profile.best, profile.runs], 20, HudStyle.INK))
	if opened != "":
		list.add_child(PickScreen._line(Parts.unlock_name(opened), 28, HudStyle.TEAL))
	if profile.unlocked < Parts.UNLOCKS.size():
		list.add_child(PickScreen._line("Next run opens " + Parts.unlock_name(Parts.UNLOCKS[profile.unlocked]).to_lower(),
				17, HudStyle.INK))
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
	var button := HudStyle.button("RUN AGAIN  (SPACE)")
	button.pressed.connect(_go)
	list.add_child(button)
	# Keys are often still being hammered as this appears.
	_armed = false
	_space_free = not Input.is_physical_key_pressed(KEY_SPACE)
	get_tree().create_timer(0.6).timeout.connect(func() -> void: _armed = true)


func _go() -> void:
	if visible:
		hide()
		again.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or not key:
		return
	if key.physical_keycode == KEY_SPACE and not key.pressed:
		_space_free = true
		return
	var go := key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] or (key.physical_keycode == KEY_SPACE and _space_free)
	if _armed and key.pressed and not key.echo and go:
		get_viewport().set_input_as_handled()
		_go()
