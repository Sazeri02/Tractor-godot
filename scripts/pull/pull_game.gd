extends Node3D
## The game: one pull at the county fair, against Walt's mark. Choose how to set up the
## tractor, pull, see by how many inches it was decided, and pay for what you broke.
##
## Start with "-- --autopilot=0.8" and a hired hand of that skill plays, for testing.

enum Mode { WAIT, BOARD, PULL, MEASURE, RESULT }

## Where the camera rides, and what it looks at, measured from the rear axle.
const RIDES := Vector3(6.0, 2.45, 4.9)
const RIDES_CLOSE := Vector3(5.3, 1.6, 3.6)
const LOOKS := Vector3(0.35, 0.75, -4.0)
const PARKED := Vector3(4.6, 1.5, -5.6)
const PARKED_LOOKS := Vector3(-1.5, 1.0, 0.2)
## Seconds the measuring has the screen.
const MEASURE_SECONDS := 2.6
const STAKE_X := -4.75
const SPINNING := "TIRES SPINNING. LET OFF A MOMENT, THEN BACK ON."

var tuning := Tuning.new()
var season := Season.new()

var _mode := Mode.WAIT
var _walt: Walt
var _sim: RealPull
var _hud := PullHud.new()
var _board := PitBoard.new()
var _sound := Sound.new()
var _tractor := TractorView.new()
var _walts_tractor := TractorView.new()
var _stake := MarkStake.new()
var _chalk := MeshInstance3D.new()
var _starter := Flagman.new()
var _judges: Array[Flagman] = []
var _hand: HiredHand
var _hand_wait := 0.0

var _gas_let_go := false
var _lever := false
var _pressing := false
var _press_from := Vector2.ZERO
var _pointer := Vector2.ZERO
var _after := 0.0
var _result: Array[String] = []
var _spun := 0.0
var _kick := 0.0
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO

@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	var skill := -1.0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--autopilot"):
			skill = float(argument.get_slice("=", 1)) if "=" in argument else 0.8
	if skill >= 0.0:
		_hand = HiredHand.make(skill)
	add_child(ScreenFit.new())
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_walts_tractor.number = Walt.NUMBER
	_walts_tractor.other_paint = Color("35506b")
	for node: Node in [_tractor, _walts_tractor, _stake, _chalk, _starter, _hud, _board, _sound]:
		add_child(node)
	# Turned so the number reads from behind and from the side.
	_stake.rotation.y = -0.8
	var line := PlaneMesh.new()
	line.size = Vector2(9.0, 0.2)
	_chalk.mesh = line
	_chalk.material_override = Shapes.paint(Color("e9e3d2"), 1.0)
	for side: float in [-1.0, 1.0]:
		# The edge lines. Cross one and the pull does not count.
		var edge := MeshInstance3D.new()
		var strip := PlaneMesh.new()
		strip.size = Vector2(0.12, 98.0)
		strip.subdivide_depth = 24
		edge.mesh = strip
		edge.material_override = _chalk.material_override
		edge.position = Vector3(side * RealPull.HALF_TRACK, 0.05, -46.7)
		add_child(edge)
	_starter.position = Vector3(-3.7, 0, -5.5)
	_starter.rotation.y = PI + 0.5
	for i in 2:
		_judges.append(Flagman.new())
		add_child(_judges[i])
		_judges[i].rotation.y = PI + 0.4
	_board.chosen.connect(_go)
	_board.repaired.connect(_show_board)
	_board.hide()
	season.load_saved()
	if season.broke() or season.champion():
		season.start_over()
	_next_event()
	# Behind the loading screen, so the first picture is the fair.
	while not _walt.ready:
		_walt.work()


# --- One event ---

## New dirt, and Walt pulls on it first.
func _next_event() -> void:
	_walt = Walt.new(tuning, season)


## Everything on the line, ready to go.
func _set_up() -> void:
	var dirt := _walt.track.copy()
	_sim = RealPull.new(tuning, season.setup(), dirt, _walt.damp)
	_sim.worn = season.power_lost()
	_track.use_track(dirt)
	_track.ruts.lay_path(_walt.path)
	var mark := -_walt.feet / PullSim.FEET + SledView.FRONT_OFFSET
	_stake.position = Vector3(STAKE_X, 0, mark)
	_stake.set_mark(_walt.feet)
	_chalk.position = Vector3(0, 0.07, mark)
	# Walt has pulled and parked. He watches from the side.
	var parked := RealPull.new(tuning, season.setup(), dirt, 0.0)
	parked.tractor_x = -14.0
	_walts_tractor.lane = -5.5
	_walts_tractor.show_sim(parked)
	_judges[0].position = Vector3(STAKE_X - 0.3, 0, mark - 3.2)
	_judges[1].position = Vector3(4.9, 0, -300.0 / PullSim.FEET - 1.0)
	for judge in _judges:
		judge.show_flag("none")
	_starter.show_flag("none")
	_hud.walt = _walt.feet
	_after = 0.0
	_gas_let_go = false
	_lever = false
	_spun = 0.0
	_kick = 0.0


func _show_board() -> void:
	_mode = Mode.BOARD
	_hud.hide()
	_board.show_choices(season, _walt.feet, _walt.damp)


## The board's button, or Space.
func _go() -> void:
	match _mode:
		Mode.BOARD:
			season.enter()
			_set_up()
			_board.hide()
			_hud.show()
			_mode = Mode.PULL
			_starter.show_flag("green")
			_sound.play("horn", 0.5)
		Mode.RESULT:
			if season.broke() or season.champion():
				season.start_over()
				_next_event()
			_board.hide()
			_mode = Mode.WAIT


## The red flag is out: measure, pay, and write down what it cost.
func _finish() -> void:
	_mode = Mode.MEASURE
	_after = 0.0
	for judge in _judges:
		judge.show_flag("red")
	var feet := _sim.distance_feet()
	var was := season.engine
	var prize := season.finish(0.0 if _sim.stop == RealPull.Stop.OUT_OF_BOUNDS else feet, _walt.feet, _sim.wear)
	var gap := feet - _walt.feet
	var title := "%s %s" % [PullHud.feet_and_inches(gap), "PAST WALT" if prize > 0 else "SHORT OF WALT"]
	var why := ""
	match _sim.stop:
		RealPull.Stop.FULL_PULL:
			title = "FULL PULL"
			why = "All 300 feet."
		RealPull.Stop.SLED_WON:
			why = "The tires dug themselves in." if _sim.slip > 0.3 else "The sled got too heavy."
		RealPull.Stop.STALLED:
			why = "The engine died under the load."
		RealPull.Stop.OUT_OF_BOUNDS:
			title = "OVER THE LINE"
			why = "Outside the white line, a pull doesn't count."
	var lines := "%s. %s\n" % [PullHud.feet_and_inches(feet).to_lower(), why]
	lines += "You won $%d." % prize if prize > 0 else "No prize money."
	lines += "  You have $%d.\nEngine wear: %d%%, up from %d%%." % [season.cash, roundi(season.engine * 100.0), roundi(was * 100.0)]
	var next := "NEXT PULL  (SPACE)"
	if season.champion():
		title = "COUNTY CHAMPION"
		lines += "\nWalt shakes your hand."
		next = "START A NEW SEASON  (SPACE)"
	elif season.broke():
		lines += "\nThe next entry is $%d. You can't pay it, so the season is over." % season.fee()
		next = "START AGAIN  (SPACE)"
	_result = [title, lines, next]
	_sound.play("cheer" if prize > 0 else "groan", 0.9)
	if not season.broke() and not season.champion():
		_next_event()


# --- Keys ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pressing = true
		_press_from = event.position
		_pointer = event.position
	elif event is InputEventMouseMotion:
		_pointer = event.position
	elif event is InputEventScreenTouch and event.pressed and event.index == 1:
		_lever = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_lever = true
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_SHIFT, KEY_DOWN, KEY_S]:
		_lever = true
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		_lever = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing = false


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pressing = false
		_hud.paused = _mode == Mode.PULL and _sim.phase == PullSim.Phase.PULLING and _hand == null
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_hud.paused = false


func _key(key: Key) -> bool:
	return Input.is_physical_key_pressed(key) or Input.is_key_pressed(key)


func _gas() -> bool:
	return _pressing or _key(KEY_SPACE) or _key(KEY_UP) or _key(KEY_W) or Input.is_joy_button_pressed(0, JOY_BUTTON_A) \
			or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3


func _steer() -> float:
	var way := float(_key(KEY_RIGHT) or _key(KEY_D)) - float(_key(KEY_LEFT) or _key(KEY_A))
	if way == 0.0:
		way = Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		way = 0.0 if absf(way) < 0.2 else way
	if way == 0.0 and _pressing:
		# On a phone: hold anywhere, then slide sideways.
		way = clampf((_pointer.x - _press_from.x) / 70.0, -1.0, 1.0)
	return way


func _physics_process(_delta: float) -> void:
	if _hud.paused or _mode not in [Mode.PULL, Mode.MEASURE, Mode.RESULT]:
		return
	var gas := _gas()
	if not gas:
		_gas_let_go = true
	var controls := DriverControls.make(1.0 if gas and _gas_let_go else 0.0)
	_sim.steer = _steer()
	_sim.pull_lever = _lever
	_lever = false
	if _hand:
		controls = _hand.drive(_sim)
	_sim.step(controls)
	if _sim.phase == PullSim.Phase.DONE and _mode == Mode.PULL:
		_finish()


# --- Picture and sound ---

func _process(delta: float) -> void:
	if not _walt.ready:
		_walt.work()
	if _mode == Mode.WAIT and _walt.ready:
		_set_up()
		_show_board()
		_eye = Vector3.ZERO
	if _mode == Mode.MEASURE:
		_after += delta
		if _after > MEASURE_SECONDS:
			_mode = Mode.RESULT
			_hud.hide()
			_board.show_result(_result[0], _result[1], _result[2])
	if _sim:
		_show(delta)
	if _hand and _mode in [Mode.BOARD, Mode.RESULT]:
		_hand_wait += delta
		if _hand_wait > 2.0:
			_hand_wait = 0.0
			_go()


func _show(delta: float) -> void:
	for event in _sim.events:
		match event:
			"loose":
				_kick = maxf(_kick, 0.35)
			"bars":
				_kick = maxf(_kick, 0.7)
			"lever":
				_kick = maxf(_kick, 0.5)
				_sound.play("clank0", 0.9, 0.8)
	_sim.events.clear()
	var running := _sim.phase == PullSim.Phase.PULLING
	var left := _walt.feet - _sim.distance_feet() if _mode == Mode.PULL else 99.0
	_sim.last_ten = running and absf(left) < 10.0
	_tractor.lane = _sim.lane
	_tractor.steered = _sim.lane
	_tractor.show_sim(_sim)
	_tractor.rotation.y = -_sim.yaw
	_sled.lane = _sim.sled_lane
	_sled.tractor_aside = _sim.lane - _sim.sled_lane
	_sled.rotation.y = -clampf((_sim.lane - _sim.sled_lane) / 7.0, -0.4, 0.4)
	_sled.show_sim(_sim)
	_track.show_sim(_sim)
	_sound.show_sim(_sim, delta)
	if running and _sim.distance_feet() > 20.0:
		_starter.show_flag("none")
	_hud.feet = _sim.distance_feet()
	_hud.rpm = _sim.engine_rpm()
	_hud.lever = _sim.lever_used
	_hud.hint = _hint(delta)
	_move_camera(delta, left)


## Only the first two pulls explain anything.
func _hint(delta: float) -> String:
	if _mode != Mode.PULL:
		return ""
	var touch := DisplayServer.is_touchscreen_available()
	if _sim.phase == PullSim.Phase.READY:
		return "HOLD FOR GAS. SLIDE TO STEER." if touch else "HOLD SPACE FOR GAS. LEFT AND RIGHT STEER."
	if season.pulls >= 2:
		return ""
	_spun = _spun + delta if _sim.slip > 0.3 else maxf(_spun - delta * 0.7, 0.0)
	if absf(_sim.lane) > 2.5 and _sim.lane * _sim.yaw > 0.0:
		return "STAY INSIDE THE WHITE LINES."
	if _spun > 0.25 and _sim.slip > 0.2:
		return SPINNING
	if not _sim.lever_used and _sim.tractor_x > 15.0 and _sim.engine_rpm() < 1500.0:
		return "ENGINE BOGGING. %s FOR THE LOW LEVER." % ("TAP WITH A SECOND FINGER" if touch else "SHIFT")
	return ""


func _move_camera(delta: float, left: float) -> void:
	var axle := Vector3(_sim.lane * 0.7, 0, -_sim.tractor_x)
	var eye := axle + RIDES
	var look := axle + LOOKS
	var speed := 9.0
	if _mode in [Mode.BOARD, Mode.WAIT]:
		eye = axle + PARKED
		look = axle + PARKED_LOOKS
	elif _mode == Mode.PULL:
		# Closer to the ground as it gets close.
		var near := smoothstep(14.0, 3.0, absf(left)) if _sim.phase == PullSim.Phase.PULLING else 0.0
		eye = axle + RIDES.lerp(RIDES_CLOSE, near)
	else:
		# Beside the sled, where the tape is.
		var front := -_sim.sled_x + SledView.FRONT_OFFSET
		var mark := _stake.position.z
		var between := clampf((front + mark) / 2.0, front - 5.0, front + 5.0)
		var away := clampf(absf(front - mark), 2.0, 9.0)
		eye = Vector3(5.0 + away * 0.35, 1.5 + away * 0.12, between + 3.0)
		look = Vector3(-1.5, 0.7, between)
		speed = 2.6
		if _mode == Mode.RESULT and get_viewport().get_visible_rect().size.aspect() > 1.0:
			# Out from behind the board.
			eye.z -= 2.6
			look.z -= 2.6
	var snap := delta <= 0.0 or _eye == Vector3.ZERO
	# Riding along must not lag behind, so only the offset is smoothed.
	var ease_in := 1.0 if snap else 1.0 - exp(-speed * delta)
	if _mode == Mode.PULL and not snap:
		var moved := _sim.tractor_v * delta
		_eye.z -= moved
		_aim.z -= moved
		ease_in = 1.0 - exp(-4.0 * delta)
	_eye = _eye.lerp(eye, ease_in)
	_aim = _aim.lerp(look, ease_in)
	_kick = maxf(_kick - delta * 1.8, 0.0)
	var clock := Time.get_ticks_msec() / 1000.0
	var tremble := 0.006 * _sim.power + 0.02 * clampf(_sim.slip * 2.0 - 0.4, 0.0, 1.0) * _sim.power + 0.05 * _kick
	if _mode != Mode.PULL:
		tremble = 0.0
	var shake := Vector3(sin(clock * 47.0), sin(clock * 61.0), 0) * tremble
	_camera.position = _eye + shake
	_camera.look_at(_aim + shake * 0.4)
	var tall := get_viewport().get_visible_rect().size.aspect() < 1.0
	_camera.fov = 52.0 if tall else 74.0
