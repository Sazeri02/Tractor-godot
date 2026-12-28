class_name Hud
extends CanvasLayer
## Everything on screen: distance, gauges, throttle lever, launch button and result.

signal launch_pressed
signal restart_pressed
signal lever_dragged(value: float)

const ENDINGS := {
	PullSim.Ending.FULL_PULL: ["Full pull!", "You dragged it all 300 feet."],
	PullSim.Ending.SPUN_OUT: ["Spun out", "The tires dug in and lost their grip. Ease off as soon as the wheelspin needle leaves the green."],
	PullSim.Ending.STALLED: ["Engine died", "The load dragged the engine down. Keep more throttle on, and more speed, as the sled gets heavy."],
	PullSim.Ending.LIFTED: ["Stopped", "The tractor ran out of pull. Give it more throttle before the sled slows you down."],
}

var _distance := HudStyle.label(72)
var _best := HudStyle.label(20)
var _progress := ProgressBar.new()
var _engine: Gauge
var _spin: Gauge
var _speed := HudStyle.label(20)
var _lever := ThrottleLever.new()
var _launch := HudStyle.button("Let out the clutch  (Space)")
var _hint := HudStyle.label(20)
var _result := PanelContainer.new()
var _result_title := HudStyle.label(44)
var _result_distance := HudStyle.label(30)
var _result_advice := HudStyle.label(20)
var _max_rpm: float
var _full_pull: float


func setup(tuning: Tuning) -> void:
	_max_rpm = tuning.num("engine", "max_rpm") * 1.08
	_full_pull = tuning.num("contest", "full_pull_feet")
	var stall := tuning.num("engine", "stall_rpm")
	var limit := tuning.num("engine", "max_rpm")
	var best_slip := tuning.num("tires", "best_wheelspin")
	_engine = Gauge.new("Engine", [
		[0.0, (stall + 350.0) / _max_rpm, HudStyle.BAD],
		[(limit - 60.0) / _max_rpm, 1.0, HudStyle.BAD],
	] as Array[Array])
	_spin = Gauge.new("Wheelspin", [
		[best_slip * 0.5, best_slip * 1.45, HudStyle.GOOD],
		[best_slip * 2.2, 1.0, HudStyle.BAD],
	] as Array[Array])
	_build()


func show_sim(sim: PullSim, best_feet: float) -> void:
	_distance.text = "%d ft" % floori(snappedf(sim.distance_feet(), 0.1))
	_progress.value = sim.distance_feet()
	_best.text = "Best: %.1f ft" % best_feet if best_feet > 0.0 else "Full pull: %d ft" % int(_full_pull)
	_engine.update_reading(sim.engine_rpm() / _max_rpm, "%d rpm" % (roundi(sim.engine_rpm() / 10.0) * 10))
	var spin := clampf(sim.slip, 0.0, 1.0) if sim.phase == PullSim.Phase.PULLING else 0.0
	_spin.update_reading(spin, "%d%%" % roundi(spin * 100.0))
	_speed.text = "%.1f mph" % (sim.tractor_v * 2.23694)
	if sim.pitch > 0.03:
		_speed.text += "     Nose up!"
	_lever.value = sim.throttle if sim.phase != PullSim.Phase.DONE else 0.0
	_launch.visible = sim.phase == PullSim.Phase.READY
	_hint.visible = sim.phase == PullSim.Phase.READY
	if sim.phase == PullSim.Phase.DONE and not _result.visible:
		var words: Array = ENDINGS[sim.ending]
		_result_title.text = words[0]
		_result_distance.text = "%.1f ft" % sim.distance_feet()
		_result_advice.text = words[1]
		_result.show()
	elif sim.phase != PullSim.Phase.DONE:
		_result.hide()


func lever_held() -> bool:
	return _lever.held


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := _stack(root, Control.PRESET_CENTER_TOP, Vector2(-220, 12), Vector2(440, 0))
	_distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_distance.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	_distance.add_theme_constant_override("outline_size", 14)
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_best.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	_best.add_theme_constant_override("outline_size", 8)
	_progress.max_value = _full_pull
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 12
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudStyle.ACCENT
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.07, 0.05, 0.72)
	_progress.add_theme_stylebox_override("fill", fill)
	_progress.add_theme_stylebox_override("background", back)
	top.add_theme_constant_override("separation", 0)
	for node: Control in [_distance, _progress, _best]:
		top.add_child(node)

	var gauges := PanelContainer.new()
	gauges.add_theme_stylebox_override("panel", HudStyle.panel())
	gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(gauges)
	gauges.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	gauges.grow_vertical = Control.GROW_DIRECTION_BEGIN
	gauges.offset_left = 20
	gauges.offset_bottom = -20
	var gauge_list := VBoxContainer.new()
	gauges.add_child(gauge_list)
	for node: Control in [_spin, _engine, _speed]:
		gauge_list.add_child(node)

	root.add_child(_lever)
	_lever.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_lever.offset_left = -116
	_lever.offset_right = -20
	_lever.offset_top = -340
	_lever.offset_bottom = -52
	_lever.dragged.connect(func(value: float) -> void: lever_dragged.emit(value))
	var caption := HudStyle.label(18, "Throttle")
	root.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	caption.offset_left = -116
	caption.offset_right = -20
	caption.offset_top = -46
	caption.offset_bottom = -20
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	caption.add_theme_constant_override("outline_size", 8)

	var start := _stack(root, Control.PRESET_CENTER_BOTTOM, Vector2(-230, -170), Vector2(460, 0))
	_hint.text = "Hold W for throttle, S to ease off.\nDark dirt grips. Pale dirt slips."
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	_hint.add_theme_constant_override("outline_size", 8)
	start.add_child(_hint)
	start.add_child(_launch)
	_launch.pressed.connect(func() -> void: launch_pressed.emit())

	_result.add_theme_stylebox_override("panel", HudStyle.panel(Color(0.1, 0.07, 0.05, 0.88)))
	root.add_child(_result)
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size.x = 460
	_result.hide()
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 10)
	_result.add_child(words)
	_result_distance.add_theme_color_override("font_color", HudStyle.ACCENT)
	_result_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var again := HudStyle.button("Pull again  (R)")
	again.pressed.connect(func() -> void: restart_pressed.emit())
	for node: Control in [_result_title, _result_distance, _result_advice, again]:
		words.add_child(node)


func _stack(root: Control, preset: Control.LayoutPreset, offset: Vector2, size: Vector2) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	box.set_anchors_and_offsets_preset(preset)
	box.offset_left = offset.x
	box.offset_right = offset.x + size.x
	box.offset_top = offset.y
	return box
