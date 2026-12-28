extends Node3D
## Runs one pull: reads the driver's controls, steps the physics and updates the picture.

var _tuning := Tuning.new()
var _sim: PullSim
var _recording: RunRecording
var _lever := 0.0
var _launch_requested := false
var _best_feet := 0.0
var _open_rate: float
var _close_rate: float

@onready var _tractor: TractorView = $Tractor
@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $Hud


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	_open_rate = 1.0 / _tuning.num("controls", "throttle_open_seconds")
	_close_rate = 1.0 / _tuning.num("controls", "throttle_close_seconds")
	_add_actions()
	_hud.setup(_tuning)
	_hud.launch_pressed.connect(func() -> void: _launch_requested = true)
	_hud.restart_pressed.connect(restart)
	_hud.lever_dragged.connect(func(value: float) -> void: _lever = value)
	restart()


func restart() -> void:
	_sim = PullSim.new(_tuning)
	_recording = RunRecording.new()
	_lever = 0.0
	_launch_requested = false
	_track.use_track(_sim.track)
	_show(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		restart()
	elif event.is_action_pressed("launch"):
		_launch_requested = true
	elif event.is_action_pressed("camera"):
		_camera.next_view()


func _physics_process(delta: float) -> void:
	_move_lever(delta)
	if _sim.phase != PullSim.Phase.DONE:
		var throttle := RunRecording.quantize(_lever)
		_recording.add(throttle, _launch_requested)
		_sim.step(throttle, _launch_requested)
		_best_feet = maxf(_best_feet, _sim.distance_feet()) if _sim.phase == PullSim.Phase.DONE else _best_feet
	else:
		# Let the tractor roll to a stop. This is only for show, so it is not recorded.
		_sim.step(0.0, false)


func _process(delta: float) -> void:
	_show(delta)


func _show(delta: float) -> void:
	_tractor.show_sim(_sim)
	_sled.show_sim(_sim)
	_track.show_sim(_sim)
	_camera.show_sim(_sim, delta)
	_hud.show_sim(_sim, _best_feet)


## The lever stays where the driver leaves it, like the hand throttle on an old tractor.
func _move_lever(delta: float) -> void:
	var trigger := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if trigger > 0.05:
		_lever = trigger
	elif not _hud.lever_held():
		if Input.is_action_pressed("throttle_up"):
			_lever += _open_rate * delta
		if Input.is_action_pressed("throttle_down"):
			_lever -= _close_rate * delta
	_lever = clampf(_lever, 0.0, 1.0)


func _add_actions() -> void:
	var keys := {
		"throttle_up": [KEY_W, KEY_UP],
		"throttle_down": [KEY_S, KEY_DOWN],
		"launch": [KEY_SPACE],
		"restart": [KEY_R],
		"camera": [KEY_C],
	}
	var pads := {"launch": JOY_BUTTON_A, "restart": JOY_BUTTON_START, "camera": JOY_BUTTON_Y}
	for action: String in keys:
		InputMap.add_action(action)
		for key: Key in keys[action]:
			# Physical keys, so W and S sit in the same place on every keyboard layout.
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		if pads.has(action):
			var press := InputEventJoypadButton.new()
			press.button_index = pads[action]
			InputMap.action_add_event(action, press)
