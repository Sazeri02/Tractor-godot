extends Node3D
## The game: a run of eight pulls, each against a tougher rival, with a part to pick between
## them. Miss a rival's mark and the run is over. RunState holds the run, RunSim one pull;
## this drives them, draws them and reads the keys.
##
## Start with "-- --autopilot" and a simple robot plays, for testing.

enum Mode { PICK, PULL, AFTER, END }

const RIVAL_FAR := 40.0
const CAMERA_AT := Vector3(4.6, 4.5, 8.0)
const CAMERA_LOOKS := Vector3(-0.7, 0.9, -6.0)
## Seconds the end of a pull has the screen, and how soon a press may skip it.
const AFTER_SECONDS := 2.6
const AFTER_SKIP := 0.9
## How fast time runs in the last ten feet before the mark.
const LAST_TEN_SPEED := 0.5

var tuning := Tuning.new()
var profile := RunProfile.new()
var run: RunState

var _mode := Mode.PULL
var _sim: RunSim
var _tractor: TractorView
var _rival: TractorView
var _rival_sled: SledView
var _kit: PartKit
var _danger: EngineDanger
var _look: RivalLook
var _music := Music.new()
var _things := TrackThings.new()
var _fx := Fx.new()
var _hud := RunHud.new()
var _pick := PickScreen.new()
var _end := RunEndScreen.new()
var _sound := Sound.new()
var _growl := AudioStreamPlayer.new()

var _result := RunState.Result.NEXT
var _wreck_pending := false
var _gas_let_go := false
var _pressing := false
var _press_from := Vector2.ZERO
var _pointer := Vector2.ZERO
var _after := 0.0
var _tick_part := 0.0
var _slow_left := 0.0
var _follow := Vector3.ZERO
var _looks := CAMERA_LOOKS
var _dusk := false
var _robot := ""
var _robot_wait := 0.0

@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--autopilot"):
			_robot = argument.get_slice("=", 1) if "=" in argument else "good"
	add_child(ScreenFit.new())
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(_things)
	add_child(_fx)
	add_child(_hud)
	add_child(_sound)
	add_child(_music)
	var stream := (load(Sound.FOLDER + "engine_load.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	_growl.stream = stream
	_growl.volume_db = -80.0
	add_child(_growl)
	_growl.play()
	_pick.layer = 3
	_end.layer = 3
	add_child(_pick)
	add_child(_end)
	_pick.hide()
	_end.hide()
	_pick.picked.connect(_start_pull)
	_end.again.connect(_new_run)
	profile.load_saved()
	_new_run()


func _new_run() -> void:
	run = profile.new_run()
	if profile.runs == 0:
		# The first run ever starts with a pull. Cards mean more once you have driven.
		run.take(run.offer.size())
		_start_pull()
	else:
		_show_pick()


func _show_pick() -> void:
	_new_pull()
	_mode = Mode.PICK
	_hud.hide()
	_pick.show_run(run)


func _start_pull() -> void:
	_new_pull()
	_mode = Mode.PULL
	_hud.show()


## Sets up the next pull, ready on the line.
func _new_pull() -> void:
	if _sim:
		_sim.release()
	var data := run.rival()
	_sim = RunSim.new(tuning, randi() % 1000000, data, run.stats())
	_after = 0.0
	_wreck_pending = false
	_gas_let_go = false
	_slow_left = 0.0
	Engine.time_scale = 1.0
	_fx.clear()
	_hud.clear()
	_hud.corner = ["PULL %d OF %d" % [run.round_index + 1, RunRivals.ALL.size()], "VS " + str(data.name), "BANK $%s" % commas(run.cash)]
	_build_tractors(data)
	_things.use(_sim)
	_track.use_track(_sim.track)
	if _dusk != data.get("dusk", false):
		_dusk = not _dusk
		_track.set_dusk(_dusk)
	_show(0.0)


func _build_tractors(data: Dictionary) -> void:
	for old: Node in [_tractor, _rival, _rival_sled]:
		if old:
			old.queue_free()
	Art.set_paint(Color(Parts.TRACTORS[run.tractor].color))
	_tractor = TractorView.new()
	_tractor.with_bars = false
	add_child(_tractor)
	_kit = PartKit.new()
	_kit.attach(_tractor)
	_kit.show_parts(run.parts)
	_danger = EngineDanger.new()
	_tractor.body().add_child(_danger)
	_rival = TractorView.new()
	_rival.with_bars = false
	_rival.other_paint = Color(data.color)
	_rival.number = data.number
	add_child(_rival)
	_look = RivalLook.dress(_rival, data.trick)
	_rival_sled = SledView.new()
	add_child(_rival_sled)


# --- Keys ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pressing = true
		_press_from = event.position
		_pointer = event.position
	elif event is InputEventMouseMotion:
		_pointer = event.position


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing = false


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pressing = false
		_hud.paused = _mode == Mode.PULL and _sim.phase == PullSim.Phase.PULLING and _robot == ""
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_hud.paused = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _sim:
		_sim.release()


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


# --- One pull ---

func _physics_process(_delta: float) -> void:
	if _hud.paused:
		return
	# Godot keeps the same number of ticks per second in slow motion, so skip some here.
	_tick_part += Engine.time_scale
	if _tick_part < 1.0:
		return
	_tick_part -= 1.0
	var gas := _gas()
	if not gas:
		_gas_let_go = true
	if _mode == Mode.PICK or _mode == Mode.END:
		_sim.rival.step(DriverControls.new())
		return
	var wanted := Vector2(1.0 if gas and _gas_let_go else 0.0, _steer())
	if _robot != "":
		wanted = Robot.decide(_sim, _robot)
	_sim.steer = wanted.y
	_sim.step(DriverControls.make(wanted.x))
	if _sim.phase == PullSim.Phase.DONE and _mode == Mode.PULL:
		_finish()


## The pull is over: count it, and say what it cost or paid.
func _finish() -> void:
	_mode = Mode.AFTER
	_after = 0.0
	_gas_let_go = false
	run.used_second_winds(_sim.saved)
	var gone := _sim.outcome in [RunSim.Outcome.BLOWN, RunSim.Outcome.TIPPED]
	var mark := _sim.mark
	_result = run.finish_pull(_sim.past_mark, roundi(_sim.pot), gone, _sim.distance_feet())
	var how := "ENGINE BLOWN" if _sim.outcome == RunSim.Outcome.BLOWN else "TIPPED OVER"
	match _result:
		RunState.Result.LOST:
			var short := mark - _sim.distance_feet()
			_hud.title(("%.1f FT SHORT" if short < 10.0 else "%.0f FT SHORT") % maxf(short, 0.1), (how + ". " if gone else "THE SLED WON. ") + "The run is over.", HudStyle.BAD)
			_wreck_pending = true
		RunState.Result.WON:
			_hud.title("CHAMPION!", "Big Bertha is beaten. $%s earned." % commas(run.earned))
			_fx.win(_front(1.0))
		_:
			if gone:
				_hud.title(how, "$%s GONE. The damage stays until you repair it." % commas(roundi(_sim.lost_pot)), HudStyle.BAD)
			else:
				_hud.title("KEPT $%s" % commas(roundi(_sim.pot)), "%d ft. %d ft past the mark." % [_sim.distance_feet(), _sim.distance_feet() - mark])


## On to the cards, or to the end of the run.
func _go_on() -> void:
	if _result == RunState.Result.NEXT:
		_show_pick()
		return
	_mode = Mode.END
	_hud.hide()
	var won := _result == RunState.Result.WON
	var opened := profile.record(RunRivals.ALL.size() if won else run.round_index, won, run.earned)
	_end.show_end(profile, run, won, opened)


static func commas(number: int) -> String:
	var text := str(number)
	var done := ""
	while text.length() > 3:
		done = "," + text.right(3) + done
		text = text.left(-3)
	return text + done


# --- Picture and sound ---

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	# Fx holds time still for a moment after a hit. Leave it alone until then.
	if Engine.time_scale > 0.1:
		_slow_left -= real
		Engine.time_scale = 0.35 if _slow_left > 0.0 else (LAST_TEN_SPEED if _sim.last_ten else 1.0)
	if _mode == Mode.AFTER and not _hud.paused:
		_after += real
		if _wreck_pending and _after > 0.25:
			_wreck_pending = false
			_fx.wreck(_tractor, Color(Parts.TRACTORS[run.tractor].color))
		var skip := _after > AFTER_SKIP and _gas() and _gas_let_go
		if skip or _after > AFTER_SECONDS + (1.5 if _result == RunState.Result.WON else 0.0):
			_go_on()
	_show(delta)
	if _robot != "":
		_play_menus(real)


func _show(delta: float) -> void:
	for event in _sim.events:
		_react(event)
	_sim.events.clear()
	var foe := _sim.rival
	_place(_tractor, _sled, _sim)
	_place(_rival, _rival_sled, foe)
	_things.follow(_sim)
	_track.show_sim(_sim)
	var running := _sim.phase == PullSim.Phase.PULLING
	_kit.show_power(_sim.power if running else 0.0, _sim.heat_share(), delta)
	_tractor.extra_shake = _danger.show_level(_sim.heat_share(), running, delta)
	_look.show_flames(delta, foe.habit is RivalHabit.Fire and (foe.habit as RivalHabit.Fire).cooking)
	_sound.show_sim(_sim, delta)
	_music.set_tension(0.0 if not running else clampf(_sim.heat_share() * 0.6 + (0.4 if _sim.past_mark else 0.0), 0.0, 1.0))
	_show_words()
	_growl_along(delta)
	_move_camera(delta)
	var over := _rival.position + Vector3(0, 3.1, 0)
	_hud.rival_health = foe.health / foe.full_health if not foe.out and running and not _camera.is_position_behind(over) \
			and absf(_sim.lead()) < RIVAL_FAR else -1.0
	_hud.rival_at = _camera.unproject_position(over)
	_hud.warning = foe.plan == RivalSim.Plan.WIND_UP and running


func _place(tractor: TractorView, sled: SledView, sim: ArcadeSim) -> void:
	tractor.lane = sim.lane
	tractor.steered = sim.lane
	tractor.show_sim(sim)
	tractor.rotation.y = -sim.yaw
	sled.lane = sim.sled_lane
	sled.tractor_aside = sim.lane - sim.sled_lane
	sled.rotation.y = -clampf((sim.lane - sim.sled_lane) / 7.0, -0.4, 0.4)
	sled.show_sim(sim)


func _show_words() -> void:
	_hud.heat = _sim.heat_share()
	_hud.damaged = float(run.damage)
	_hud.danger = _sim.knocking() and _sim.phase == PullSim.Phase.PULLING
	_hud.beat = 1.0 if _hud.danger else 0.0
	_hud.hint = ""
	var teaching := profile.runs == 0 and run.round_index == 0
	if _sim.past_mark:
		_hud.big = "$%s" % commas(roundi(_sim.pot))
		_hud.big_color = HudStyle.BAD if _hud.danger else HudStyle.ACCENT
		_hud.small = "MONEY x%.1f" % _sim.pay()
		if run.round_index < 2:
			_hud.hint = "HOLD ON FOR MORE MONEY. LET GO BEFORE IT BLOWS."
	else:
		var left := _sim.mark - _sim.distance_feet()
		_hud.big = "%d FT TO GO" % ceili(maxf(left, 0.0))
		_hud.big_color = HudStyle.BAD if _sim.last_ten else HudStyle.INK
		if _sim.last_ten:
			_hud.beat = 1.0
		_hud.small = "BEAT %s'S MARK OR THE RUN IS OVER" % run.rival().name if _sim.phase == PullSim.Phase.READY or teaching \
				else "$%s" % commas(roundi(_sim.pot))
		if _sim.phase == PullSim.Phase.READY:
			_hud.hint = "HOLD SPACE = GAS     LEFT / RIGHT = STEER"
		elif teaching:
			_hud.hint = "GRAB MONEY AND WATER. RAM THE RIVAL'S BACK WHEEL." if _sim.distance_feet() < 60.0 else "GET PAST THE RED BANNER"


## Everything that hits, bangs or cheers. The words come from the sim.
func _react(event: Dictionary) -> void:
	if event.has("item"):
		_things.hit(event, _sim.tractor_v, _fx)
	var color := HudStyle.INK
	match event.what:
		"mark":
			color = HudStyle.GOOD.lightened(0.2)
			_things.show_mark(_sim)
			_fx.beat_rival(_tractor.position + Vector3(0, 1, -2))
		"crush":
			color = HudStyle.ACCENT
			_fx.sound("cheer", 0.6)
		"crash", "bolts", "mud":
			color = HudStyle.BAD
			_fx.kick(0.4)
			_fx.sound("thud", 1.0, 0.8)
		"bales":
			_fx.kick(0.3)
			_fx.sound("thud", 0.9, 1.1)
		"edge":
			_fx.kick(0.25)
			_fx.sound("thud", 0.8, 1.2)
		"flip":
			color = HudStyle.BAD
			_slow(0.6)
			_fx.sound("shout")
		"landed":
			_fx.ram(_tractor.position + Vector3(0, 0.6, 1.0), 1.0)
		"cash":
			color = Color("9dff7a")
			_fx.sound("coins", 0.8, 1.2)
		"stolen":
			color = HudStyle.BAD
			_fx.sound("coins", 0.6, 0.7)
		"water", "steam":
			color = Color("8fd4ff")
			_fx.steam(_front(0.6))
		"blown":
			color = HudStyle.BAD
			_fx.blow_up(_front(0.6))
			_slow(0.5)
		"saved", "jets":
			color = HudStyle.ACCENT
			if event.what == "saved":
				_fx.blow_up(_front(0.4))
			else:
				_fx.jets_lit(_tractor.position + Vector3(0, 1.8, 1.4))
		"kept":
			_fx.bank(_tractor.position + Vector3(0, 1.4, -1.0), roundi(_sim.pot))
		"warning":
			_fx.sound("horn", 0.7, 1.3)
		"missed":
			color = HudStyle.GOOD
			_fx.sound("cheer", 0.6)
		"rub":
			_fx.sound("clank1", 0.6)
		"thrown":
			_things.add_thrown(event.new_item, _rival.position, _fx)
			_fx.sound("clank0", 0.7, 0.8)
		"smoke":
			_fx.smoke_screen(Vector3(0, 0, -event.x), 9.0)
		"hit":
			color = HudStyle.GOOD if event.mine else HudStyle.BAD
			_fx.ram((_tractor.position + _rival.position) / 2.0 + Vector3(0, 0.9, 0), 1.0 if event.hooked else 0.5)
			if event.hooked:
				_fx.sound("cheer" if event.mine else "groan", 0.6)
		"wreck":
			color = HudStyle.ACCENT
			_things.show_mark(_sim)
			_fx.wreck(_rival, Color(run.rival().color))
			_fx.sound("roar", 1.0)
			_slow(0.4)
	_hud.say(event.get("words", ""), color)


## Just above the engine.
func _front(up: float) -> Vector3:
	return _tractor.position + Vector3(0, TractorView.REAR_RADIUS + up, -1.4)


func _slow(seconds: float) -> void:
	_slow_left = seconds


## Stronger tractors growl deeper and louder.
func _growl_along(delta: float) -> void:
	var size := clampf((_sim.stats.pull - 1.0) / 2.0, 0.15, 1.0)
	var running := _sim.phase == PullSim.Phase.PULLING
	var volume := size * (0.25 + 0.75 * _sim.power) if running else 0.0
	_growl.volume_db = linear_to_db(maxf(lerpf(db_to_linear(_growl.volume_db), volume, 1.0 - exp(-9.0 * delta)), 0.0001))
	_growl.pitch_scale = clampf(_sim.engine_rpm() / Sound.ENGINE_RPM, 0.4, 2.2) * lerpf(0.75, 0.5, size)


func _move_camera(delta: float) -> void:
	var foe := _sim.rival
	var axle := Vector3(_sim.lane * 0.55, 0, -_sim.tractor_x)
	if absf(_sim.lead()) < 8.0:
		# Keep both tractors in view.
		axle.x = (_sim.lane + foe.lane) * 0.3
	var lost := _mode == Mode.AFTER and _result == RunState.Result.LOST
	if lost:
		axle = _tractor.position
	_follow.x = axle.x if delta <= 0.0 else lerpf(_follow.x, axle.x, 1.0 - exp(-6.0 * delta))
	_follow.z = axle.z if not lost else lerpf(_follow.z, axle.z, 1.0 - exp(-6.0 * delta))
	var clock := Time.get_ticks_msec() / 1000.0
	var tremble := 0.012 * _sim.power * minf(_sim.stats.pull, 3.0) + (0.03 if _hud.danger else 0.0)
	var shake := _fx.shake() + Vector3(sin(clock * 71.0), sin(clock * 93.0), 0) * tremble
	_camera.position = _follow + CAMERA_AT * 1.08 + shake
	# When the run is lost, turn to look at the wreck.
	_looks = CAMERA_LOOKS if delta <= 0.0 else _looks.lerp(Vector3(0, 1.4, -2.0) if lost else CAMERA_LOOKS, 1.0 - exp(-4.0 * delta))
	_camera.look_at(_follow + _looks + shake * 0.5)
	var tall := get_viewport().get_visible_rect().size.aspect() < 1.0
	var wide := (50.0 if tall else 72.0) + minf(_sim.tractor_v, 22.0) + minf(_sim.boost, 14.0) * 0.6 - 14.0 * _sim.tension
	if lost:
		wide -= 6.0
	_camera.fov = wide if delta <= 0.0 else lerpf(_camera.fov, wide, 1.0 - exp(-4.0 * delta))


# --- The robot, for testing ---

## Picks a card and starts again, a moment after each screen appears.
func _play_menus(real: float) -> void:
	_robot_wait = _robot_wait + real if _mode in [Mode.PICK, Mode.END] else 0.0
	if _robot_wait < 1.5:
		return
	_robot_wait = 0.0
	if _mode == Mode.PICK:
		_pick._choose(randi() % maxi(run.offer.size(), 1))
	else:
		_end._go()
