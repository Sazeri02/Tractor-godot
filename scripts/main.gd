extends Node3D
## Runs the game: reads the driver, steps the physics and updates the picture.
##
## A normal pull is mode PULL. After it, the player can retake it: the run rewinds to
## just before the biggest mistake (REWIND), waits there (READY), and carries on beside a
## ghost that repeats the original attempt (RETAKE).

enum Mode { PULL, REWIND, READY, RETAKE }

## After a run ends, a fresh press of the gas starts the next one, but not before this.
const RESTART_PAUSE := 0.8
const REWIND_SECONDS := 1.3
## The ghost drives in its own lane, so the two tractors never overlap.
const GHOST_LANE := -5.0
## From the front corner the ghost shows beside the tractor. From the side it hides behind it.
const RETAKE_VIEW := 1
const SEARCH_MICROSECONDS := 7000

var _mode := Mode.PULL
var _tuning := Tuning.new()
var _sim: PullSim
var _history: RunHistory
var _driver := DriverInput.new()
var _best_feet := 0.0
var _done_for := 0.0
var _gas_let_go := false

var _finder: MistakeFinder
## The attempt that the ghost repeats, and how far it got.
var _ghost_history: RunHistory
var _ghost_feet := 0.0
var _ghost_sim: PullSim
var _ghost := TractorView.new()
var _start_index := 0
var _rewind_from := 0.0
var _rewind_clock := 0.0
var _panel := RetakePanel.new()
var _sound := Sound.new()
var _view_before := 0

@onready var _tractor: TractorView = $Tractor
@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $Hud


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	add_child(ScreenFit.new())
	add_child(_sound)
	_driver.setup(_tuning)
	add_child(_driver)
	_driver.restart_pressed.connect(restart)
	_driver.retake_pressed.connect(_on_retake_pressed)
	_driver.camera_pressed.connect(_camera.next_view)
	_ghost.ghost = true
	_ghost.position.x = GHOST_LANE
	add_child(_ghost)
	_hud.setup(_tuning)
	_hud.restart_pressed.connect(restart)
	_hud.throttle_dragged.connect(_driver.hold_slider)
	add_child(_panel)
	_panel.retake_pressed.connect(_on_retake_pressed)
	_panel.new_pull_pressed.connect(restart)
	_panel.start_dragged.connect(_move_start)
	restart()


## Starts a normal pull from the start line.
func restart() -> void:
	if _mode != Mode.PULL:
		_camera.view = _view_before
	_mode = Mode.PULL
	_sim = PullSim.new(_tuning)
	_history = RunHistory.new()
	_finder = null
	_ghost.hide()
	_panel.hide_all()
	_hud.practice = false
	_begin_run()


func _begin_run() -> void:
	_driver.throttle = _sim.throttle
	_done_for = 0.0
	_gas_let_go = false
	_tractor.process_mode = Node.PROCESS_MODE_INHERIT
	_track.use_track(_sim.track)
	_show(0.0)


func _notification(what: int) -> void:
	# If the player clicks outside the game, the keys stop working. Pause instead of
	# letting the run die.
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pause(_sim.phase == PullSim.Phase.PULLING and _mode in [Mode.PULL, Mode.RETAKE])
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_pause(false)


func _pause(paused: bool) -> void:
	get_tree().paused = paused
	_hud.show_paused(paused)


func _physics_process(delta: float) -> void:
	# While choosing a starting point, a press that misses the slider must not start the run.
	_driver.screen_is_gas = _mode in [Mode.PULL, Mode.RETAKE]
	match _mode:
		Mode.PULL, Mode.RETAKE:
			_driver.update(delta)
			_drive(delta)
		Mode.READY:
			# Frozen until a fresh press of the gas.
			if not _driver.gas_held():
				_gas_let_go = true
			elif _gas_let_go:
				_start_retake()


func _drive(delta: float) -> void:
	if _mode == Mode.RETAKE:
		_ghost_history.replay_step(_ghost_sim)
	if _sim.phase == PullSim.Phase.DONE:
		# Let the tractor roll to a stop. This is only for show, so it is not recorded.
		_sim.step(0.0, false)
		_wait_for_next_run(delta)
		return
	var throttle := RunRecording.quantize(_driver.throttle)
	# The first press of the gas starts the pull. The clutch looks after itself.
	var launch := throttle > 0.0
	if _mode == Mode.PULL:
		_history.add(_sim, throttle, launch)
	_sim.step(throttle, launch)
	if _sim.phase == PullSim.Phase.DONE:
		_finish_run()


func _finish_run() -> void:
	if _mode == Mode.RETAKE:
		_panel.show_result(_sim.distance_feet(), _ghost_feet)
		return
	# A retake is practice, so only full pulls count as a best.
	_best_feet = maxf(_best_feet, _sim.distance_feet())
	_finder = MistakeFinder.new(_history, _tuning, _sim.distance_feet())
	_panel.show_searching()


func _wait_for_next_run(delta: float) -> void:
	_done_for += delta
	if not _driver.gas_held():
		_gas_let_go = true
	elif _gas_let_go:
		if _done_for > RESTART_PAUSE:
			if _mode == Mode.RETAKE:
				_on_retake_pressed()
			else:
				restart()
		else:
			_gas_let_go = false


func _process(delta: float) -> void:
	if _finder and not _finder.done:
		_finder.work(SEARCH_MICROSECONDS)
		if _finder.done:
			_panel.show_offer(_history.feet_at(_finder.snapshot_index), _finder.possible_feet, _finder.found)
	if _mode == Mode.REWIND:
		_rewind(delta)
	_show(delta)


# --- Retake ---

func _on_retake_pressed() -> void:
	if _sim.phase != PullSim.Phase.DONE or _mode == Mode.REWIND:
		return
	if _mode == Mode.PULL:
		if not _finder.done:
			return
		_ghost_history = _history
		_ghost_feet = _sim.distance_feet()
		_start_index = _finder.snapshot_index
		_view_before = _camera.view
		_camera.view = RETAKE_VIEW
	_mode = Mode.REWIND
	_hud.practice = true
	_ghost.hide()
	_panel.hide_all()
	_tractor.process_mode = Node.PROCESS_MODE_DISABLED
	_rewind_from = float(_ghost_history.count() - 1)
	_rewind_clock = 0.0


## Runs the snapshots backwards, quickly at first and slower at the end.
func _rewind(delta: float) -> void:
	_rewind_clock += delta
	var t := minf(_rewind_clock / REWIND_SECONDS, 1.0)
	_sim.set_state(_ghost_history.snapshot(roundi(lerpf(_rewind_from, _start_index, ease(t, 0.4)))))
	_track.use_track(_sim.track)
	if t >= 1.0:
		_mode = Mode.READY
		_gas_let_go = false
		_show_ready()


func _show_ready() -> void:
	_panel.show_ready(0.0, _ghost_history.feet_at(_start_index), _ghost_feet)


func _move_start(feet: float) -> void:
	if _mode != Mode.READY:
		return
	_start_index = _ghost_history.index_at_feet(feet)
	_sim.set_state(_ghost_history.snapshot(_start_index))
	_track.use_track(_sim.track)


func _start_retake() -> void:
	_mode = Mode.RETAKE
	_ghost_sim = PullSim.new(_tuning)
	_ghost_sim.set_state(_ghost_history.snapshot(_start_index))
	_ghost.show()
	_begin_run()


func _show(delta: float) -> void:
	_tractor.show_sim(_sim)
	_sled.show_sim(_sim)
	_track.show_sim(_sim)
	_camera.show_sim(_sim, delta)
	_sound.show_sim(_sim, delta)
	_hud.waiting = _mode in [Mode.REWIND, Mode.READY]
	_hud.show_sim(_sim, _best_feet, delta)
	if _mode == Mode.RETAKE:
		_ghost.show_sim(_ghost_sim)
		if _sim.phase != PullSim.Phase.DONE:
			var feet := _sim.distance_feet()
			_panel.show_progress(_ghost_history.feet_at(_start_index), feet, _ghost_feet,
					feet - _ghost_sim.distance_feet())
