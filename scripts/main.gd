extends Node3D
## Runs one pull: reads the driver, steps the physics and updates the picture.

## After a run ends, a fresh press of the gas starts the next one, but not before this.
const RESTART_PAUSE := 0.8

var _tuning := Tuning.new()
var _sim: PullSim
var _recording: RunRecording
var _driver := DriverInput.new()
var _best_feet := 0.0
var _done_for := 0.0
var _gas_let_go := false

@onready var _tractor: TractorView = $Tractor
@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $Hud


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	add_child(ScreenFit.new())
	_driver.setup(_tuning)
	add_child(_driver)
	_driver.restart_pressed.connect(restart)
	_driver.camera_pressed.connect(_camera.next_view)
	_hud.setup(_tuning)
	_hud.restart_pressed.connect(restart)
	_hud.throttle_dragged.connect(_driver.hold_slider)
	restart()


func restart() -> void:
	_sim = PullSim.new(_tuning)
	_recording = RunRecording.new()
	_driver.reset()
	_done_for = 0.0
	_gas_let_go = false
	_track.use_track(_sim.track)
	_show(0.0)


func _notification(what: int) -> void:
	# If the player clicks outside the game, the keys stop working. Pause instead of
	# letting the run die.
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pause(_sim.phase == PullSim.Phase.PULLING)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_pause(false)


func _pause(paused: bool) -> void:
	get_tree().paused = paused
	_hud.show_paused(paused)


func _physics_process(delta: float) -> void:
	_driver.update(delta)
	if _sim.phase == PullSim.Phase.DONE:
		# Let the tractor roll to a stop. This is only for show, so it is not recorded.
		_sim.step(0.0, false)
		_wait_for_next_run(delta)
		return
	var throttle := RunRecording.quantize(_driver.throttle)
	# The first press of the gas starts the pull. The clutch looks after itself.
	var launch := throttle > 0.0
	_recording.add(throttle, launch)
	_sim.step(throttle, launch)
	if _sim.phase == PullSim.Phase.DONE:
		_best_feet = maxf(_best_feet, _sim.distance_feet())


func _wait_for_next_run(delta: float) -> void:
	_done_for += delta
	if not _driver.gas_held():
		_gas_let_go = true
	elif _gas_let_go:
		if _done_for > RESTART_PAUSE:
			restart()
		else:
			_gas_let_go = false


func _process(delta: float) -> void:
	_show(delta)


func _show(delta: float) -> void:
	_tractor.show_sim(_sim)
	_sled.show_sim(_sim)
	_track.show_sim(_sim)
	_camera.show_sim(_sim, delta)
	_hud.show_sim(_sim, _best_feet, delta)
