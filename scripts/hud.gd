class_name Hud
extends CanvasLayer
## Everything on screen: distance, what to do right now, the wheelspin meter and the result.

signal restart_pressed
## 0 to 1 while the on-screen throttle is held, -1 when it is let go.
signal throttle_dragged(value: float)

const ENDINGS := {
	PullSim.Ending.FULL_PULL: ["Full pull!", "You dragged it all 300 feet."],
	PullSim.Ending.SPUN_OUT: ["Spun out", "The wheels spun and dug a hole. Let go of the gas when the meter turns red, then press again."],
	PullSim.Ending.BOGGED_DOWN: ["Stopped", "The sled got too heavy. Keep your speed up, and only let go when the wheels spin."],
}
## Wheelspin must stay high this long before the warning shows, so it does not flicker.
const WARN_AFTER := 0.12

## During a retake, RetakePanel shows the result instead.
var practice := false
## The retake is frozen and waiting for the gas.
var waiting := false

var _distance := HudStyle.label(72)
var _best := HudStyle.label(20)
var _progress := ProgressBar.new()
var _prompt := HudStyle.label(34)
var _spin := SpinMeter.new()
var _throttle := ThrottleSlider.new()
var _result := PanelContainer.new()
var _result_title := HudStyle.label(44)
var _result_distance := HudStyle.label(30)
var _result_advice := HudStyle.label(22)
var _pause := HudStyle.label(40, "Paused\nClick to carry on")
var _full_pull: float
var _best_slip: float
var _spinning_for := 0.0


func setup(tuning: Tuning) -> void:
	_full_pull = tuning.num("contest", "full_pull_feet")
	_best_slip = tuning.num("tires", "best_wheelspin")
	_spin.best_slip = _best_slip
	_build()


func show_sim(sim: PullSim, best_feet: float, delta: float) -> void:
	_distance.text = "%d ft" % floori(snappedf(sim.distance_feet(), 0.1))
	_progress.value = sim.distance_feet()
	_best.text = "Best: %.1f ft" % best_feet if best_feet > 0.0 else "Goal: %d ft" % int(_full_pull)
	var pulling := sim.phase == PullSim.Phase.PULLING
	_spin.visible = sim.phase != PullSim.Phase.DONE
	_spin.show_values(sim.slip if pulling else 0.0, sim.tractor_v * 2.23694)
	_throttle.visible = _spin.visible
	_throttle.value = sim.throttle
	_spinning_for = _spinning_for + delta if pulling and sim.slip > _best_slip * 2.0 else 0.0
	_show_prompt(sim)
	if practice:
		_result.hide()
	elif sim.phase == PullSim.Phase.DONE and not _result.visible:
		var words: Array = ENDINGS[sim.ending]
		_result_title.text = words[0]
		_result_distance.text = "%.1f ft" % sim.distance_feet()
		_result_advice.text = words[1]
		_result.show()
	elif sim.phase != PullSim.Phase.DONE:
		_result.hide()


func show_paused(paused: bool) -> void:
	_pause.visible = paused


func _show_prompt(sim: PullSim) -> void:
	var words := ""
	var color := HudStyle.INK
	if waiting:
		words = "Hold SPACE or the throttle to carry on"
		color = HudStyle.ACCENT
	elif sim.phase == PullSim.Phase.READY:
		words = "Hold SPACE or the throttle to pull"
		color = HudStyle.ACCENT
	elif sim.phase == PullSim.Phase.PULLING:
		if _spinning_for > WARN_AFTER:
			words = "Wheels spinning! Let go"
			color = HudStyle.BAD.lightened(0.25)
		elif sim.throttle < 0.35 and sim.slip < _best_slip:
			words = "Hold the gas!"
			color = HudStyle.ACCENT
		elif sim.sled_x < 6.0:
			words = "Keep holding"
	_prompt.text = words
	_prompt.add_theme_color_override("font_color", color)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := _stack(root, Control.PRESET_CENTER_TOP, 640)
	top.offset_top = 10
	top.add_theme_constant_override("separation", 2)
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
	for node: Control in [_distance, _progress, _best]:
		top.add_child(node)

	var bottom := _stack(root, Control.PRESET_CENTER_BOTTOM, 640)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -16
	bottom.add_theme_constant_override("separation", 8)
	bottom.add_child(_prompt)
	bottom.add_child(_spin)
	for node: Label in [_distance, _best, _prompt, _pause]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		node.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
		node.add_theme_constant_override("outline_size", 12)

	root.add_child(_throttle)
	_throttle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_throttle.offset_left = -124
	_throttle.offset_right = -16
	_throttle.offset_top = -110
	_throttle.offset_bottom = 190
	_throttle.dragged.connect(func(value: float) -> void: throttle_dragged.emit(value))

	_result.add_theme_stylebox_override("panel", HudStyle.panel(Color(0.1, 0.07, 0.05, 0.88)))
	root.add_child(_result)
	# Near the top, because the offer of a retake sits below it.
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.offset_top = 134
	_result.custom_minimum_size.x = 480
	_result.hide()
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 10)
	_result.add_child(words)
	_result_distance.add_theme_color_override("font_color", HudStyle.ACCENT)
	_result_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var again := HudStyle.button("Pull again  (Space)")
	again.pressed.connect(func() -> void: restart_pressed.emit())
	for node: Control in [_result_title, _result_distance, _result_advice, again]:
		words.add_child(node)

	root.add_child(_pause)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_pause.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause.hide()


func _stack(root: Control, preset: Control.LayoutPreset, width: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	box.set_anchors_and_offsets_preset(preset)
	box.offset_left = -width / 2.0
	box.offset_right = width / 2.0
	return box
