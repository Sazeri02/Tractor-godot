class_name Hud
extends CanvasLayer
## Everything on screen: distance, what to do right now, the wheelspin meter and the result.

signal restart_pressed
## Chosen on the pause screen.
signal garage_pressed
## 0 to 1 while the on-screen throttle is held, -1 when it is let go.
signal throttle_dragged(value: float)
## The on-screen steering buttons, for touch screens: -1 left, 1 right, 0 let go.
signal steer_held(value: float)
signal boost_held(held: bool)

const ENDINGS := {
	PullSim.Ending.FULL_PULL: ["Full pull!", "You dragged it all 300 feet."],
	PullSim.Ending.SPUN_OUT: ["Spun out", "The wheels dug a hole. Stay on the dark dirt, and ease off when the grip bar drops."],
	PullSim.Ending.BOGGED_DOWN: ["Stopped", "The sled won. Stay on the dark dirt to earn boosts, and save some for the last ten feet."],
	PullSim.Ending.BLOWN: ["Engine blown!", "The distance counts. Let go of the boost while the bar is green."],
}
## Wheelspin must stay high this long before the warning shows, so it does not flicker.
const WARN_AFTER := 0.12
## Metres from the good line, and nose lift in radians, that are worth a word.
const OFF_LINE := 1.1
const WHEELS_UP := 0.08
## How long the player is told to press the gas again after the launch.
const LAUNCH_WORDS := 1.2
## Everyone spins off the start line, so the first seconds are not worth a warning.
const SPIN_ALLOWED := 2.5

## During a retake, RetakePanel shows the result instead.
var practice := false
## The retake is frozen and waiting for the gas.
var waiting := false

var _distance := HudStyle.label(62)
var _event := HudStyle.label(24)
var _best := HudStyle.label(24)
var _progress := ProgressBar.new()
var _percent := HudStyle.label(18)
var _prompt := HudStyle.label(34)
var _dial := RpmDial.new()
var _grip := GripBar.new()
var _heat := HeatBar.new()
var _boosts := BoostCounter.new()
var _timing := TimingMeter.new()
var _last_ten := LastTenBanner.new()
## Buttons for thumbs, shown only on touch screens.
var _thumbs: Array[HoldButton] = []
var _touch := false
## The player has found the boost in this session, so stop explaining it.
var _boosted := false
var _throttle := ThrottleSlider.new()
var _result := PanelContainer.new()
var _juice := Juice.new()
var _result_title := HudStyle.label(44)
var _result_distance := HudStyle.label(30)
var _result_advice := HudStyle.label(22)
var _pause := HudStyle.label(40, "Paused\nClick to carry on")
var _garage := HudStyle.button("BACK TO GARAGE")
var _again := HudStyle.button("NEXT PULL  >")
var _event_name := "COUNTY FAIR"
var _pull_name := "PULL 1 / 3"
var _standing := HudStyle.label(21)
var _full_pull: float
var _best_slip: float
var _spinning_for := 0.0


func setup(tuning: Tuning) -> void:
	# The display keeps running while the game is paused, so it can be resumed.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_full_pull = tuning.num("contest", "full_pull_feet")
	_best_slip = tuning.num("tires", "best_wheelspin")
	_touch = DisplayServer.is_touchscreen_available()
	_build()


func set_event(event_name: String, pull_name: String) -> void:
	_event_name = event_name
	_pull_name = pull_name


## Your place in the contest, under the event sign.
func set_standing(words: String) -> void:
	_standing.text = words


func set_next_words(words: String) -> void:
	_again.text = words


func show_sim(sim: PullSim, delta: float) -> void:
	_juice.show_sim(sim, get_parent(), delta)
	# The result box waits until the finishing distance has had its moment.
	_result.modulate.a = 0.0 if _juice.slamming() else 1.0
	_distance.text = "%.1f ft" % sim.distance_feet()
	_progress.value = sim.distance_feet()
	_percent.text = "%d%%" % floori(clampf(sim.distance_feet() / _full_pull, 0.0, 1.0) * 100.0)
	_event.text = "RETAKE" if practice else _event_name
	_standing.visible = not practice
	_best.text = "PRACTICE" if practice else _pull_name
	var pulling := sim.phase == PullSim.Phase.PULLING
	var running := sim.phase != PullSim.Phase.DONE
	_dial.visible = running
	_grip.visible = running
	_throttle.visible = running
	_heat.visible = running
	_boosts.visible = running
	_boosts.show_boosts(sim.boosts, sim.streak_fill)
	_show_timing(sim)
	for thumb in _thumbs:
		thumb.visible = running
	_heat.value = sim.heat
	_heat.overheated = sim.overheated
	_last_ten.show_moment(pulling and sim.last_ten and not waiting, sim.tension, delta / Engine.time_scale)
	_dial.rpm = sim.engine_rpm()
	_grip.value = sim.grip_left() if pulling else 1.0
	_throttle.value = sim.throttle
	_spinning_for = _spinning_for + delta if pulling and sim.slip > _best_slip * 2.0 \
			and sim.launched_for > SPIN_ALLOWED else 0.0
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


## The same bar for both kinds of timing, so learning one teaches the other.
func _show_timing(sim: PullSim) -> void:
	var launching := sim.phase == PullSim.Phase.READY and not waiting
	_timing.visible = launching or (sim.boosting and not waiting and sim.phase == PullSim.Phase.PULLING)
	if launching:
		_timing.show_value(sim.rev, PullSim.GREEN_FROM, PullSim.GREEN_TO, PullSim.REV_LIMIT)
	elif sim.boosting:
		_timing.show_value(sim.heat, PullSim.SWEET_FROM, PullSim.SWEET_TO, 1.0)


func show_paused(paused: bool) -> void:
	_pause.visible = paused
	_garage.visible = paused


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	show_paused(paused)


## One thing to do at a time, the most urgent first.
func _show_prompt(sim: PullSim) -> void:
	var words := ""
	var color := HudStyle.ACCENT
	var gas_words := "Hold the throttle" if _touch else "Hold UP or W for gas"
	var rev_words := "Hold the throttle to rev" if _touch else "Hold UP or W to rev"
	var boost_words := "BOOST" if _touch else "SPACE"
	var bad := HudStyle.BAD.lightened(0.25)
	if waiting:
		words = gas_words
	elif sim.phase == PullSim.Phase.READY:
		words = "Let go in the green!" if sim.rev > 0.0 else rev_words
	elif sim.phase == PullSim.Phase.PULLING:
		_boosted = _boosted or sim.boosting
		var off_line := sim.track.line_at(sim.tractor_x + sim.tractor_v * 0.2) - sim.lane
		if sim.blown:
			words = "ENGINE BLOWN!"
			color = bad
		elif sim.last_ten:
			if sim.boosting:
				words = "Let go in the green!" if sim.heat <= PullSim.SWEET_TO else "LET GO! It's going to blow!"
				color = HudStyle.ACCENT if sim.heat <= PullSim.SWEET_TO else bad
			elif sim.overheated:
				words = "Too hot to boost! Hang on"
				color = bad
			elif sim.boosts > 0:
				words = "%s now! Risk it for a few more feet" % boost_words
			else:
				words = "Hang on!"
		elif sim.overheated:
			words = "Overheated! Half power until it cools"
			color = bad
		elif sim.boosting:
			words = "Let go in the green!" if sim.heat <= PullSim.SWEET_TO else "Too hot! Let go!"
			color = HudStyle.ACCENT if sim.heat <= PullSim.SWEET_TO else bad
		elif sim.launched_for < LAUNCH_WORDS:
			words = "Now hold the gas!"
		elif _spinning_for > WARN_AFTER:
			words = "Wheels spinning! Ease off the gas"
			color = bad
		elif sim.throttle < 0.35 and sim.slip < _best_slip:
			words = "Hold the gas!"
		elif sim.pitch > WHEELS_UP and absf(off_line) > OFF_LINE:
			words = "Front wheels up: no steering!"
			color = HudStyle.INK
		elif absf(off_line) > OFF_LINE:
			words = "Steer to the dark dirt  >>" if off_line > 0.0 else "<<  Steer to the dark dirt"
		elif not _boosted and sim.boosts > 0:
			words = "Hold %s to boost, let go in the green" % boost_words
	_prompt.text = words
	_prompt.add_theme_color_override("font_color", color)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(_last_ten)

	# Event sign, top left.
	var sign_box := _sign(root, Vector2(14, 12))
	var flag := Flag.new()
	var words_left := VBoxContainer.new()
	words_left.add_theme_constant_override("separation", -4)
	_event.add_theme_color_override("font_color", HudStyle.ACCENT)
	words_left.add_child(_event)
	words_left.add_child(_best)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(flag)
	row.add_child(words_left)
	sign_box.add_child(row)

	_standing.position = Vector2(20, 146)
	_standing.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.95))
	_standing.add_theme_constant_override("outline_size", 8)
	root.add_child(_standing)

	# Distance and progress, top middle.
	var top := _stack(root, Control.PRESET_CENTER_TOP, 520)
	top.offset_top = 8
	top.add_theme_constant_override("separation", 6)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", HudStyle.slant(HudStyle.DARK, -0.22))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.custom_minimum_size.x = 320
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_distance)
	top.add_child(plate)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.max_value = _full_pull
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 30
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudStyle.ACCENT
	fill.set_corner_radius_all(6)
	var back := StyleBoxFlat.new()
	back.bg_color = HudStyle.DARK
	back.set_corner_radius_all(8)
	back.set_expand_margin_all(4)
	_progress.add_theme_stylebox_override("fill", fill)
	_progress.add_theme_stylebox_override("background", back)
	_progress.add_child(_percent)
	_percent.set_anchors_preset(Control.PRESET_FULL_RECT)
	_percent.add_theme_color_override("font_outline_color", Color(0.1, 0.09, 0.08))
	_percent.add_theme_constant_override("outline_size", 5)
	line.add_child(_progress)
	var goal := PanelContainer.new()
	goal.add_theme_stylebox_override("panel", HudStyle.slant())
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goal_row := HBoxContainer.new()
	var goal_flag := Flag.new()
	goal_flag.custom_minimum_size = Vector2(26, 26)
	goal_row.add_child(goal_flag)
	goal_row.add_child(HudStyle.label(20, "%d ft" % int(_full_pull)))
	goal.add_child(goal_row)
	line.add_child(goal)
	top.add_child(line)

	root.add_child(_dial)
	_dial.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_dial.offset_left = 12
	_dial.offset_right = 182
	_dial.offset_top = -182
	_dial.offset_bottom = -12
	root.add_child(_grip)
	_grip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_grip.offset_left = 196
	_grip.offset_right = 396
	_grip.offset_top = -78
	_grip.offset_bottom = -12

	root.add_child(_heat)
	_heat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_heat.offset_left = 196
	_heat.offset_right = 396
	_heat.offset_top = -152
	_heat.offset_bottom = -86
	root.add_child(_boosts)
	_boosts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_boosts.offset_left = 196
	_boosts.offset_right = 396
	_boosts.offset_top = -230
	_boosts.offset_bottom = -160
	root.add_child(_timing)
	_timing.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_timing.offset_left = -140
	_timing.offset_right = 300
	_timing.offset_top = -196
	_timing.offset_bottom = -138
	if _touch:
		_build_thumbs(root)

	var bottom := _stack(root, Control.PRESET_CENTER_BOTTOM, 520)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_left += 60
	bottom.offset_right += 60
	bottom.offset_bottom = -92
	bottom.add_child(_prompt)
	for node: Label in [_distance, _best, _prompt, _pause, _percent]:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for node: Label in [_prompt, _pause]:
		node.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
		node.add_theme_constant_override("outline_size", 12)

	root.add_child(_throttle)
	_throttle.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_throttle.offset_left = -132
	_throttle.offset_right = -14
	_throttle.offset_top = -322
	_throttle.offset_bottom = -12
	_throttle.dragged.connect(func(value: float) -> void: throttle_dragged.emit(value))

	_result.add_theme_stylebox_override("panel", HudStyle.panel())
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
	_again.pressed.connect(func() -> void: restart_pressed.emit())
	for node: Control in [_result_title, _result_distance, _result_advice, _again]:
		words.add_child(node)

	var pause_button := PauseButton.new()
	root.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -76
	pause_button.offset_right = -14
	pause_button.offset_top = 14
	pause_button.offset_bottom = 76
	pause_button.pressed.connect(func() -> void: _set_paused(true))

	var speaker := SpeakerButton.new()
	root.add_child(speaker)
	speaker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	speaker.offset_left = -148
	speaker.offset_right = -86
	speaker.offset_top = 14
	speaker.offset_bottom = 76

	_pause.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_set_paused(false))
	root.add_child(_juice)
	root.add_child(_pause)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color(0.05, 0.05, 0.08, 0.6)
	_pause.add_theme_stylebox_override("normal", shade)
	_pause.hide()

	root.add_child(_garage)
	_garage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_garage.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_garage.offset_top = 80
	_garage.offset_bottom = 140
	_garage.pressed.connect(func() -> void:
		_set_paused(false)
		garage_pressed.emit())
	_garage.hide()


func _build_thumbs(root: Control) -> void:
	var left := HoldButton.new("<")
	var right := HoldButton.new(">")
	var boost := HoldButton.new("BOOST", HudStyle.ACCENT)
	left.held.connect(func(down: bool) -> void: steer_held.emit(-1.0 if down else 0.0))
	right.held.connect(func(down: bool) -> void: steer_held.emit(1.0 if down else 0.0))
	boost.held.connect(func(down: bool) -> void: boost_held.emit(down))
	for i in 2:
		var turn: HoldButton = [left, right][i]
		root.add_child(turn)
		turn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		turn.offset_left = 14 + i * 142
		turn.offset_right = turn.offset_left + 130
		turn.offset_top = -374
		turn.offset_bottom = -244
	root.add_child(boost)
	boost.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	boost.offset_left = -290
	boost.offset_right = -146
	boost.offset_top = -160
	boost.offset_bottom = -14
	_thumbs = [left, right, boost]


func _sign(root: Control, at: Vector2) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", HudStyle.slant())
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = at
	root.add_child(box)
	return box


func _stack(root: Control, preset: Control.LayoutPreset, width: float) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	box.set_anchors_and_offsets_preset(preset)
	box.offset_left = -width / 2.0
	box.offset_right = width / 2.0
	return box


## A small chequered flag.
class Flag:
	extends Control

	func _init() -> void:
		custom_minimum_size = Vector2(46, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var fit := custom_minimum_size.x / 46.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(fit, fit))
		draw_line(Vector2(4, 4), Vector2(0, 44), HudStyle.INK, 3.0, true)
		for i in 4:
			for j in 3:
				var corner := Vector2(8 + i * 8 - j * 1.5, 5 + j * 8 + i * 1.2)
				draw_rect(Rect2(corner, Vector2(8, 8)), HudStyle.INK if (i + j) % 2 == 0 else Color(0.3, 0.3, 0.32))


## The round pause button, top right.
class PauseButton:
	extends BaseButton

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		draw_circle(size / 2.0, size.x / 2.0, HudStyle.DARK, true, -1.0, true)
		for x: float in [-11.0, 4.0]:
			draw_rect(Rect2(size.x / 2.0 + x, size.y / 2.0 - 13.0, 7.0, 26.0), HudStyle.INK)


## Mutes and unmutes. Crossed out while the sound is off.
class SpeakerButton:
	extends BaseButton

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		pressed.connect(func() -> void: Sound.set_muted(not Sound.muted))

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var middle := size / 2.0
		draw_circle(middle, size.x / 2.0, HudStyle.DARK, true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([middle + Vector2(-16, -7), middle + Vector2(-8, -7),
				middle + Vector2(2, -15), middle + Vector2(2, 15), middle + Vector2(-8, 7),
				middle + Vector2(-16, 7)]), HudStyle.INK)
		if Sound.muted:
			draw_line(middle + Vector2(7, -8), middle + Vector2(19, 8), HudStyle.BAD, 4.0, true)
			draw_line(middle + Vector2(19, -8), middle + Vector2(7, 8), HudStyle.BAD, 4.0, true)
		else:
			for radius: float in [8.0, 15.0]:
				draw_arc(middle + Vector2(3, 0), radius, -0.8, 0.8, 10, HudStyle.INK, 3.0, true)
