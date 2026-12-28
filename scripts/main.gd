extends Node3D
## Runs a pull: reads the driver, steps the physics and updates the picture.
##
## game.gd puts it in the tree for one county fair. It sets tuning and tractor_number
## first, then calls start_pull() for each of the pulls.
##
## A normal pull is mode PULL. After it, the player can retake it: the run rewinds to
## just before the biggest mistake (REWIND), waits there (READY), and carries on beside a
## ghost that repeats the original attempt (RETAKE).

enum Mode { PULL, REWIND, READY, RETAKE }

## A pull that counts has ended.
signal pull_finished(feet: float)
## The player is done looking at this pull and wants to move on.
signal next_requested
signal garage_requested

## After a run ends, a fresh press of the gas starts the next one, but not before this.
const RESTART_PAUSE := 0.5
const REWIND_SECONDS := 0.7
## Every pull of the fair has its own winding line of good dirt.
const TRACK_SEEDS: Array[int] = [8, 31, 35]
## Time runs this fast in the last ten feet, so there is time to choose.
const SLOW_MOTION := 0.45
const SLOW_DOWN_SECONDS := 0.25
## Everything almost stops for an instant when something is timed perfectly.
const HIT_STOP := 0.12
const HIT_STOP_SECONDS := 0.07
const MY_BEST := "YOUR BEST"
const SEARCH_MICROSECONDS := 7000

## Holds the setup chosen in the garage.
var tuning := Tuning.new()
var tractor_number := 17

## Markers passed in this pull, the last one's name, and the place this pull is good for.
var rivals_passed := 0
var rival_name := ""
var place := 0
## This pull went further than any before it.
var new_best := false

## [name, feet] of every marker on the track, nearest first.
var _marks: Array = []
var _my_best := 0.0
var _markers := RivalMarkers.new()

var _mode := Mode.PULL
## This pull's distance is on the score card, so it cannot be driven again.
var _counted := false
var _sim: PullSim
var _history: RunHistory
var _driver := DriverInput.new()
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
## Part of a tick left over while time runs slowly.
var _tick_part := 0.0
## Real seconds left of a hit stop, and how many perfect moments have had theirs.
var _hit_stop := 0.0
var _perfects_seen := 0
## The player asked for a retake before the mistake was found.
var _wants_retake := false
## Drives instead of the player when the game is started with "-- --autopilot", for testing.
var _robot: PerfectDriver

@onready var _tractor: TractorView = $Tractor
@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: ChaseCamera = $Camera
@onready var _hud: Hud = $Hud


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	add_child(_sound)
	_driver.setup(tuning)
	if "--autopilot" in OS.get_cmdline_user_args():
		_robot = PerfectDriver.new(tuning)
	add_child(_driver)
	_driver.restart_pressed.connect(restart)
	_driver.retake_pressed.connect(_on_retake_pressed)
	_driver.camera_pressed.connect(_camera.next_view)
	_tractor.set_number(tractor_number)
	_ghost.number = tractor_number
	_ghost.ghost = true
	add_child(_ghost)
	add_child(_markers)
	_hud.setup(tuning)
	_hud.restart_pressed.connect(restart)
	_hud.garage_pressed.connect(func() -> void: garage_requested.emit())
	_hud.throttle_dragged.connect(_driver.hold_slider)
	_hud.steer_held.connect(_driver.hold_steer)
	_hud.boost_held.connect(_driver.hold_boost)
	add_child(_panel)
	_panel.retake_pressed.connect(_on_retake_pressed)
	_panel.new_pull_pressed.connect(restart)
	_panel.start_dragged.connect(_move_start)
	start_pull(1, 3)


## Puts a marker where each rival stopped. rivals is a list of [name, feet].
func set_rivals(rivals: Array, my_best: float) -> void:
	_my_best = my_best
	_marks = rivals.duplicate()
	if my_best > 0.0:
		_marks.append([MY_BEST, my_best])
	_marks.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])


## Moves on once this pull has counted. Until then there is no starting over.
func restart() -> void:
	if _counted:
		next_requested.emit()


## Starts a pull from the start line. The last one is the final, at dusk.
func start_pull(pull: int, pulls: int) -> void:
	var final := pull == pulls
	_counted = false
	_hud.set_event("COUNTY FINAL" if final else "COUNTY FAIR", "PULL %d / %d" % [pull, pulls])
	var next_words := "SEE RESULTS  >" if final else "NEXT PULL  >"
	_hud.set_next_words(next_words)
	_panel.set_next_words(next_words)
	_track.set_dusk(final)
	_markers.place(_marks)
	new_best = false
	_wants_retake = false
	_mode = Mode.PULL
	tuning.override("dirt", "track_seed", TRACK_SEEDS[(pull - 1) % TRACK_SEEDS.size()])
	_sim = PullSim.new(tuning)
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
	_count_rivals()
	_perfects_seen = _perfect_moments()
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


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	# Godot keeps the same number of ticks per second in slow motion, so skip some here.
	_tick_part += Engine.time_scale
	if _tick_part < 1.0:
		return
	_tick_part -= 1.0
	var delta := 1.0 / PullSim.TICKS_PER_SECOND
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
	if _sim.phase == PullSim.Phase.READY and _sim.rev == 0.0:
		if not _driver.gas_held():
			_gas_let_go = true
		if not _robot and (not _gas_let_go or not _driver.gas_held()):
			# Idling on the start line. The recording begins with the first press.
			_sim.step(DriverControls.new())
			_sim.tick = 0
			return
	if _mode == Mode.RETAKE:
		_ghost_history.replay_step(_ghost_sim)
	if _sim.phase == PullSim.Phase.DONE:
		# Let the tractor roll to a stop. This is only for show, so it is not recorded.
		_sim.step(DriverControls.new())
		_wait_for_next_run(delta)
		return
	var controls := _robot.next_controls(_sim) if _robot else _driver.controls()
	if _mode == Mode.PULL:
		_history.add(_sim, controls)
	_sim.step(controls)
	_count_rivals()
	if _sim.phase == PullSim.Phase.DONE:
		_finish_run()


func _finish_run() -> void:
	if _mode == Mode.RETAKE:
		_panel.show_result(_sim.distance_feet(), _ghost_feet)
		return
	# A retake is practice, so only full pulls count as a best.
	_counted = true
	new_best = _sim.distance_feet() > _my_best
	_my_best = maxf(_my_best, _sim.distance_feet())
	pull_finished.emit(_sim.distance_feet())
	_finder = MistakeFinder.new(_history, tuning, _sim.distance_feet())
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


## Slows time down for the last ten feet and speeds it up again afterwards.
func _pace_time(delta: float) -> void:
	var driving := _sim.phase == PullSim.Phase.PULLING and _mode in [Mode.PULL, Mode.RETAKE]
	var wanted := SLOW_MOTION if driving and _sim.last_ten else 1.0
	# delta is already slowed down, so turn it back into real seconds.
	var real := delta / Engine.time_scale
	if _perfect_moments() > _perfects_seen and driving:
		_hit_stop = HIT_STOP_SECONDS
	_perfects_seen = _perfect_moments()
	if _hit_stop > 0.0:
		_hit_stop -= real
		Engine.time_scale = HIT_STOP if _hit_stop > 0.0 else wanted
		return
	Engine.time_scale = move_toward(Engine.time_scale, wanted, (1.0 - SLOW_MOTION) * real / SLOW_DOWN_SECONDS)


func _process(delta: float) -> void:
	_pace_time(delta)
	if _finder and not _finder.done:
		_finder.work(SEARCH_MICROSECONDS)
		if _finder.done:
			_panel.show_offer(_history.feet_at(_finder.snapshot_index), _finder.possible_feet, _finder.found)
			if _wants_retake:
				_on_retake_pressed()
	if _mode == Mode.REWIND:
		_rewind(delta)
	_show(delta)


## How far this pull has got, and how it ended. For the contest.
func distance_feet() -> float:
	return _sim.distance_feet()


func ending_name() -> String:
	return PullSim.Ending.keys()[_sim.ending]


func set_standing(words: String) -> void:
	_hud.set_standing(words)


func _perfect_moments() -> int:
	return _sim.perfects + (1 if _sim.launch_grade == PullSim.Grade.PERFECT else 0)


## Notices when the sled goes past a marker.
func _count_rivals() -> void:
	var feet := _sim.distance_feet()
	var passed := 0
	place = 1
	for mark: Array in _marks:
		if feet >= mark[1]:
			passed += 1
			rival_name = mark[0]
		elif mark[0] != MY_BEST:
			place += 1
	rivals_passed = passed


## Takes the pull's own display off the screen, under the results.
func hide_display() -> void:
	_hud.hide()
	_panel.hide()


# --- Retake ---

func _on_retake_pressed() -> void:
	if _sim.phase != PullSim.Phase.DONE or _mode == Mode.REWIND:
		return
	if _mode == Mode.PULL:
		if not _finder.done:
			_wants_retake = true
			return
		_ghost_history = _history
		_ghost_feet = _sim.distance_feet()
		_start_index = _finder.snapshot_index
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
	_ghost_sim = PullSim.new(tuning)
	_ghost_sim.set_state(_ghost_history.snapshot(_start_index))
	_ghost.show()
	_begin_run()
	_gas_let_go = true


func _show(delta: float) -> void:
	_tractor.show_sim(_sim)
	_sled.show_sim(_sim)
	_track.show_sim(_sim)
	_markers.show_distance(_sim.distance_feet())
	_camera.show_sim(_sim, delta)
	_sound.show_sim(_sim, delta)
	_hud.waiting = _mode in [Mode.REWIND, Mode.READY]
	_hud.show_sim(_sim, delta)
	if _mode == Mode.RETAKE:
		_ghost.show_sim(_ghost_sim)
		if _sim.phase != PullSim.Phase.DONE:
			var feet := _sim.distance_feet()
			_panel.show_progress(_ghost_history.feet_at(_start_index), feet, _ghost_feet,
					feet - _ghost_sim.distance_feet())
