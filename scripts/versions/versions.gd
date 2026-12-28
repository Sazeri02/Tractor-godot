extends Node3D
## Three rough, short versions of the pull to compare. Keys 1, 2 and 3 switch at any time,
## R starts again, and a press of the gas after the end goes straight to the next pull.
##
## Start with "-- --autopilot" and a simple robot drives, for testing.

const CHAMPION_FEET := 1100
const CHAMPION_MONEY := 15000
const RISK_PULLS := 3
const RESTART_PAUSE := 0.55
const SAVE := "user://versions.cfg"
const CAMERA_AT := Vector3(4.6, 4.5, 8.0)
const CAMERA_LOOKS := Vector3(-0.7, 0.9, -6.0)

var tuning := Tuning.new()
var version := 1

var _sim: ArcadeSim
var _tries := 0
var _things := TrackThings.new()
var _tractor: TractorView
var _rival: TractorView
var _rival_sled: SledView
var _engines: EngineKit
var _warning: Label3D
var _hud := VersionsHud.new()
var _sound := Sound.new()
var _growl := AudioStreamPlayer.new()
var _whine := AudioStreamPlayer.new()
var _bests := ConfigFile.new()

# Version 1: which engine, and feet so far. Version 2: which rival. Version 3: which pull,
# and money so far.
var _level := 0
var _feet := 0
var _foe := 0
var _pull := 0
var _money := 0

var _gas_let_go := false
var _press_from := Vector2.ZERO
var _pressing := false
var _pointer := Vector2.ZERO
var _done_for := 0.0
var _tick_part := 0.0
var _slow_left := 0.0
var _jolt := 0.0
var _follow := Vector3.ZERO
var _robot := false

@onready var _sled: SledView = $Sled
@onready var _track: TrackView = $Track
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	Engine.physics_ticks_per_second = PullSim.TICKS_PER_SECOND
	add_child(ScreenFit.new())
	_robot = "--autopilot" in OS.get_cmdline_user_args()
	_bests.load(SAVE)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(_things)
	add_child(_hud)
	_hud.version_picked.connect(pick)
	add_child(_sound)
	for layer: Array in [[_growl, "engine_load"], [_whine, "spin"]]:
		var stream := (load(Sound.FOLDER + layer[1] + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		layer[0].stream = stream
		layer[0].volume_db = -80.0
		add_child(layer[0])
		layer[0].play()
	pick(1)


func pick(number: int) -> void:
	version = number
	_hud.pick(number)
	_level = 0
	_feet = 0
	_foe = 0
	_pull = 0
	_money = 0
	_start()


func _start() -> void:
	_tries += 1
	if _sim is FightSim:
		(_sim as FightSim).release()
	var seed_number := _tries if _robot else randi() % 100000
	match version:
		1:
			_sim = MonsterSim.new(tuning, seed_number, _level)
		2:
			_sim = FightSim.new(tuning, seed_number, _foe)
		3:
			_sim = RiskSim.new(tuning, seed_number)
	_done_for = 0.0
	_gas_let_go = false
	_slow_left = 0.0
	Engine.time_scale = 1.0
	_jolt = 0.0
	_build_tractors()
	_things.use(_sim)
	_track.use_track(_sim.track)
	_hud.clear()
	_hud.intro = _intro()
	_show(0.0)


func _intro() -> Array[String]:
	const KEYS := "HOLD SPACE = GAS     LEFT / RIGHT = STEER"
	match version:
		1:
			return ["%s  %s" % [MonsterSim.ENGINES[_level].name, MonsterSim.ENGINES[_level].horses],
					"Every pull, a bigger engine. Gas lifts the nose. Too much tips you over.",
					"Nose down to steer. Nose up to CRUSH the cars.", KEYS]
		2:
			return ["RACE %s TO THE LINE" % FightSim.RIVALS[_foe].name,
					"Ram their back wheel to spin them. Dodge when you see the ! over them.",
					"The pale strip pulls harder. Take it from them.", KEYS]
	return ["PULL %d OF %d.  BEAT $%s" % [_pull + 1, RISK_PULLS, _commas(CHAMPION_MONEY)],
			"Every foot pays more, and heats the engine more. If it blows, you lose it all.",
			"LET GO of the gas and stop to keep the money. Water cools the engine.", KEYS]


func _build_tractors() -> void:
	for old: Node in [_tractor, _rival, _rival_sled]:
		if old:
			old.queue_free()
	_rival = null
	_rival_sled = null
	_tractor = TractorView.new()
	_tractor.with_bars = version != 1
	add_child(_tractor)
	_engines = EngineKit.new()
	_tractor.body().add_child(_engines)
	_engines.setup(_level if version == 1 else (1 if version == 3 else 0))
	if version == 2:
		_rival = TractorView.new()
		_rival.other_paint = FightSim.RIVALS[_foe].color
		_rival.number = 31 + _foe
		add_child(_rival)
		_rival_sled = SledView.new()
		add_child(_rival_sled)
		_warning = Label3D.new()
		_warning.text = "!"
		_warning.font = HudStyle.font()
		_warning.font_size = 200
		_warning.pixel_size = 0.011
		_warning.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_warning.no_depth_test = true
		_warning.modulate = HudStyle.BAD
		_warning.outline_modulate = Color.WHITE
		_warning.outline_size = 40
		_warning.position = Vector3(0, 3.2, -0.5)
		_rival.add_child(_warning)


# --- Keys ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_pressing = true
		_press_from = event.position
		_pointer = event.position
	elif event is InputEventMouseMotion:
		_pointer = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_KP_1:
				pick(1)
			KEY_2, KEY_KP_2:
				pick(2)
			KEY_3, KEY_KP_3:
				pick(3)
			KEY_R:
				# In version 3 a fresh start costs the money already kept.
				if version == 3:
					pick(3)
				elif _sim.phase == PullSim.Phase.DONE:
					_go_on()
				else:
					_start()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_pressing = false


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pressing = false
		_hud.paused = _sim.phase == PullSim.Phase.PULLING and not _robot
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_hud.paused = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _sim is FightSim:
		(_sim as FightSim).release()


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
	_tick_part += Engine.time_scale
	if _tick_part < 1.0:
		return
	_tick_part -= 1.0
	var gas := _gas()
	if not gas:
		_gas_let_go = true
	if _robot:
		_drive_robot()
		return
	if _sim.phase == PullSim.Phase.DONE:
		_done_for += 1.0 / PullSim.TICKS_PER_SECOND
		if _done_for > RESTART_PAUSE + 0.3 and gas and _gas_let_go:
			_go_on()
			return
		if gas and _done_for < RESTART_PAUSE:
			# Still holding on from the pull itself.
			_gas_let_go = false
	_sim.steer = _steer()
	_sim.step(DriverControls.make(1.0 if gas and _gas_let_go else 0.0))
	if _sim.phase == PullSim.Phase.DONE and _done_for == 0.0:
		_gas_let_go = false


## What happens when the player presses on after the end.
func _go_on() -> void:
	match version:
		1:
			if _level == MonsterSim.ENGINES.size() - 1:
				_level = 0
				_feet = 0
			else:
				_level += 1
		2:
			if (_sim as FightSim).won:
				_foe = (_foe + 1) % FightSim.RIVALS.size()
		3:
			_pull += 1
			if _pull == RISK_PULLS:
				_pull = 0
				_money = 0
	_start()
	# The press that asked for the next pull is also its gas.
	_gas_let_go = true
	_hud.say(_intro()[0], HudStyle.ACCENT)


func _finish() -> void:
	_hud.result_color = HudStyle.ACCENT
	match version:
		1:
			_finish_monster(_sim as MonsterSim)
		2:
			var fight := _sim as FightSim
			var foe: String = FightSim.RIVALS[_foe].name
			var gap := absf(fight.distance_feet() - fight.other.distance_feet())
			if fight.won:
				_hud.result = ["YOU WIN BY %.1f FT!" % gap, "%s is beaten." % foe,
						"SPACE: PLAY AGAIN" if _foe == 2 else "SPACE: RACE %s" % FightSim.RIVALS[_foe + 1].name]
			else:
				_hud.result_color = HudStyle.BAD
				_hud.result = ["LOST BY %.1f FT" % gap, "%s crossed the line first." % foe, "SPACE: REMATCH"]
		3:
			_finish_risk(_sim as RiskSim)


func _finish_monster(sim: MonsterSim) -> void:
	_feet += sim.score()
	var line := "%d ft" % roundi(sim.distance_feet()) + (" + %d for crushed cars" % sim.bonus if sim.bonus else "")
	line += ".   TOTAL %s ft" % _commas(_feet)
	var title := "TIPPED OVER!" if sim.flipped else "%d FT" % sim.score()
	if sim.flipped:
		_hud.result_color = HudStyle.BAD
	if _level < MonsterSim.ENGINES.size() - 1:
		var next := MonsterSim.ENGINES[_level + 1]
		_hud.result = [title, line, "SPACE: BOLT ON THE %s, %s" % [next.name, next.horses]]
		return
	var best := _best("feet", _feet)
	var beat := _feet >= CHAMPION_FEET
	_hud.result_color = HudStyle.ACCENT if beat else HudStyle.BAD
	_hud.result = ["%s FT. %s" % [_commas(_feet), "YOU BEAT THE CHAMPION!" if beat else "CHAMPION: %s" % _commas(CHAMPION_FEET)],
			"%d ft with the jets. Your best total is %s ft." % [sim.score(), _commas(best)], "SPACE: START AGAIN ON THE FARM MOTOR"]
	if beat:
		_sound.play("cheer")


func _finish_risk(sim: RiskSim) -> void:
	_money += roundi(sim.pot)
	var title := "KEPT $%s" % _commas(roundi(sim.pot))
	if sim.blown:
		title = "ENGINE BLOWN. $0"
		_hud.result_color = HudStyle.BAD
	if _pull < RISK_PULLS - 1:
		_hud.result = [title, "You have $%s. The champion has $%s." % [_commas(_money), _commas(CHAMPION_MONEY)], "SPACE: PULL %d OF %d" % [_pull + 2, RISK_PULLS]]
		return
	var best := _best("money", _money)
	var beat := _money >= CHAMPION_MONEY
	_hud.result_color = HudStyle.ACCENT if beat else HudStyle.BAD
	_hud.result = ["$%s. %s" % [_commas(_money), "YOU BEAT THE CHAMPION!" if beat else "NOT ENOUGH"],
			"%s The champion has $%s. Your best is $%s." % [title.capitalize() + "." if sim.blown else "", _commas(CHAMPION_MONEY), _commas(best)],
			"SPACE: TRY AGAIN"]


func _best(name: String, now: int) -> int:
	var best := maxi(now, int(_bests.get_value("best", name, 0)))
	_bests.set_value("best", name, best)
	_bests.save(SAVE)
	return best


static func _commas(number: int) -> String:
	var text := str(number)
	return text if number < 1000 else text.substr(0, text.length() - 3) + "," + text.right(3)


# --- Picture and sound ---

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	if _slow_left > 0.0:
		_slow_left -= real
		Engine.time_scale = 0.3 if _slow_left > 0.0 else 1.0
	_show(delta)


func _show(delta: float) -> void:
	for event in _sim.events:
		_react(event)
	_sim.events.clear()
	_place(_tractor, _sled, _sim)
	if version == 2:
		var fight := _sim as FightSim
		if fight.other:
			_place(_rival, _rival_sled, fight.other)
			_warning.visible = fight.other.plan == FightSim.Plan.WIND_UP
	_track.show_sim(_sim)
	_engines.show_power(_sim.power, _sim.phase == PullSim.Phase.PULLING)
	_sound.show_sim(_sim, delta)
	_show_words()
	_layer_engines(delta)
	_move_camera(delta)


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
	if _sim.phase != PullSim.Phase.READY:
		_hud.intro = []
	_hud.heat = -1.0
	_hud.race = Vector2(-1, -1)
	_hud.big_color = HudStyle.INK
	match version:
		1:
			var sim := _sim as MonsterSim
			_hud.big = "%d ft" % roundi(sim.distance_feet()) + ("  +%d" % sim.bonus if sim.bonus else "")
			_hud.small = "%s    ENGINE %d OF 5    TOTAL %s ft" % [MonsterSim.ENGINES[_level].name, _level + 1, _commas(_feet)]
			# About to go over: the number itself turns red.
			_hud.big_color = HudStyle.INK.lerp(HudStyle.BAD, clampf((sim.pitch - 0.45) / 0.3, 0.0, 1.0))
		2:
			var fight := _sim as FightSim
			if fight.other:
				var lead := fight.distance_feet() - fight.other.distance_feet()
				_hud.big = "EVEN" if absf(lead) < 0.5 else "%+.1f ft" % lead
				_hud.big_color = HudStyle.GOOD if lead > 0.5 else (HudStyle.BAD if lead < -0.5 else HudStyle.INK)
				_hud.small = ("WITH" if absf(lead) < 0.5 else ("AHEAD OF" if lead > 0.0 else "BEHIND")) + " " + str(FightSim.RIVALS[_foe].name)
				_hud.race = Vector2(fight.distance_feet(), fight.other.distance_feet()) / FightSim.FINISH_FEET
				_hud.rival_color = FightSim.RIVALS[_foe].color.lightened(0.15)
		3:
			var risk := _sim as RiskSim
			_hud.big = "$%s" % _commas(roundi(risk.pot))
			_hud.big_color = HudStyle.ACCENT if not risk.knocking() else HudStyle.BAD
			_hud.small = "KEPT SO FAR $%s    CHAMPION $%s    PULL %d OF %d" % [_commas(_money), _commas(CHAMPION_MONEY), _pull + 1, RISK_PULLS]
			_hud.heat = risk.heat / 100.0
			_hud.danger = risk.knocking() and risk.phase == PullSim.Phase.PULLING
	if _sim.phase == PullSim.Phase.DONE and _hud.result.is_empty() and _done_for > RESTART_PAUSE:
		_finish()


## Everything that hits, bangs or cheers.
func _react(event: Dictionary) -> void:
	var here := _tractor.position
	if event.has("item"):
		_things.hit(event, _sim.tractor_v)
	var color := HudStyle.INK
	match event.what:
		"crush":
			_kick(0.35)
			color = HudStyle.ACCENT
			_sound.play("thud", 1.0, 0.7)
			_sound.play("clank0", 1.0, 0.6)
			_sound.play("cheer", 0.6)
		"crash":
			_kick(0.5)
			color = HudStyle.BAD
			_sound.play("thud", 1.0, 0.9)
			_sound.play("clank1", 1.0, 0.7)
			_sound.play("groan", 0.4)
		"bales", "edge":
			_kick(0.2)
			_sound.play("thud", 0.8, 1.2)
			if event.what == "edge":
				Burst.throw(_things, here + Vector3(event.side * 1.4, 0.6, -1), Color(TrackThings.STRAW, 0.9), 26, 0.3, 5.0)
		"wall":
			_kick(0.6)
			_slow(0.5)
			color = HudStyle.ACCENT
			_sound.play("thud", 1.0, 0.6)
			_sound.play("cheer", 1.0, 1.1)
		"flip":
			_slow(0.6)
			color = HudStyle.BAD
			event.words = "TOO MUCH GAS!"
			_sound.play("shout", 1.0)
		"landed":
			_kick(0.6)
			_sound.play("thud", 1.0, 0.6)
			Burst.throw(_things, here + Vector3(0, 0.4, 1), Color(0.72, 0.5, 0.36, 0.8), 40, 1.3, 5.0, 1.2, 1.0)
		"cash":
			color = Color("9dff7a")
			_sound.play("clank2", 0.8, 2.0)
			_sound.play("cheer", 0.35, 1.2)
		"water":
			color = Color("8fd4ff")
			_sound.play("sled", 0.7, 1.8)
		"bang":
			_kick(0.12)
			_hud.flash(HudStyle.BAD, 0.25)
			_sound.play("thud", 1.0, randf_range(1.5, 1.9))
			Burst.throw(_things, _front(0.7), Color.ORANGE_RED, 14, 0.7, 4.0, 0.35, -2.0)
		"blown":
			_blow_up()
		"double":
			_hud.flash(HudStyle.ACCENT, 0.7)
			color = HudStyle.ACCENT
		"banked":
			_sound.play("clank2", 1.0, 1.6)
		"warning":
			_sound.play("horn", 0.7, 1.3)
		"missed":
			color = HudStyle.GOOD
			_sound.play("cheer", 0.6)
		"mud":
			color = HudStyle.BAD
			_sound.play("thud", 0.9, 0.6)
		"rub":
			_sound.play("clank1", 0.6, 1.1)
		"hit":
			_kick(0.55 if event.hooked else 0.3)
			color = HudStyle.GOOD if event.mine else HudStyle.BAD
			_sound.play("thud", 1.0, 0.8)
			_sound.play("clank0", 1.0, randf_range(0.7, 0.9))
			if event.hooked:
				_sound.play("cheer", 0.7)
			var middle := (_tractor.position + _rival.position) / 2.0 + Vector3(0, 0.8, 0)
			Burst.throw(_things, middle, Color("ffd27a"), 34, 0.13, 8.0, 0.6, 12.0)
			Burst.throw(_things, middle - Vector3(0, 0.6, 0), Color(0.72, 0.5, 0.36, 0.7), 20, 1.0, 3.0)
	_hud.say(event.get("words", ""), color)


func _front(up: float) -> Vector3:
	return _tractor.position + Vector3(0, TractorView.REAR_RADIUS + up, -1.4)


func _blow_up() -> void:
	_kick(1.0)
	_slow(0.8)
	_hud.flash(Color.WHITE, 1.0)
	_hud.say("BOOM!", HudStyle.BAD)
	for pitch: float in [0.35, 0.6, 1.0]:
		_sound.play("thud", 1.0, pitch)
	_sound.play("clank0", 1.0, 0.5)
	_sound.play("groan", 0.9)
	var at := _front(0.9)
	Burst.throw(_things, at, Color.ORANGE_RED, 70, 1.5, 9.0, 0.8, -1.0)
	Burst.throw(_things, at + Vector3(0, 0.8, 0), Color(0.12, 0.1, 0.1, 0.5), 30, 1.6, 3.5, 2.6, -3.0, true)
	Burst.throw(_things, at, Color("ffd27a"), 40, 0.14, 13.0, 1.0, 12.0)
	# The engine leaves the tractor, a piece at a time.
	for part: Node3D in _engines.get_children():
		if part is OmniLight3D:
			continue
		for piece in part.get_children():
			if piece is MeshInstance3D:
				(piece as Node3D).reparent(_things)
				_things.toss(piece, Vector3(randf_range(-6, 6), randf_range(6, 13), randf_range(-9, 2)))


func _kick(amount: float) -> void:
	_jolt = maxf(_jolt, amount)


func _slow(seconds: float) -> void:
	_slow_left = seconds
	Engine.time_scale = 0.3


## Bigger engines add a growl underneath and, for the jets, a scream on top.
func _layer_engines(delta: float) -> void:
	var size := _level / 4.0 if version == 1 else 0.3
	var running := _sim.phase == PullSim.Phase.PULLING
	var pitch := clampf(_sim.engine_rpm() / Sound.ENGINE_RPM, 0.4, 2.2)
	var jets := version == 1 and _level == 4
	_blend(_growl, size * (0.25 + 0.75 * _sim.power) if running else 0.0, pitch * lerpf(0.75, 0.5, size), delta)
	_blend(_whine, (0.2 + 0.6 * _sim.power) if jets and running else 0.0, 1.4 + pitch * 0.5, delta)


func _blend(player: AudioStreamPlayer, volume: float, pitch: float, delta: float) -> void:
	var now := lerpf(db_to_linear(player.volume_db), volume, 1.0 - exp(-9.0 * delta))
	player.volume_db = linear_to_db(maxf(now, 0.0001))
	player.pitch_scale = pitch


func _move_camera(delta: float) -> void:
	var axle := Vector3(_sim.lane * 0.55, 0, -_sim.tractor_x)
	if version == 2 and (_sim as FightSim).other:
		# Keep both tractors in view.
		var other := (_sim as FightSim).other
		axle.x = (_sim.lane + other.lane) * 0.3
		axle.z = -lerpf(_sim.tractor_x, clampf(other.tractor_x, _sim.tractor_x - 5.0, _sim.tractor_x + 5.0), 0.3)
	_follow = axle if delta <= 0.0 else _follow.lerp(axle, 1.0 - exp(-9.0 * delta))
	_follow.z = axle.z if delta <= 0.0 else _follow.z
	_jolt *= exp(-5.5 * delta)
	var time := Time.get_ticks_msec() / 1000.0
	var strength := 0.012 * _sim.power + _jolt * 0.35
	if version == 1 and _sim.phase == PullSim.Phase.PULLING:
		strength += 0.02 * _level * _sim.power
	var shake := Vector3(sin(time * 71.0), sin(time * 93.0), sin(time * 53.0) * 0.4) * strength
	var speed := _sim.tractor_v
	var back := 1.0 + (0.12 if version == 2 else 0.0)
	_camera.position = _follow + CAMERA_AT * back + shake
	_camera.look_at(_follow + CAMERA_LOOKS + shake * 0.5)
	var tall := get_viewport().get_visible_rect().size.aspect() < 1.0
	var wide := (50.0 if tall else 72.0) + minf(speed, 20.0) * 1.0
	_camera.fov = wide if delta <= 0.0 else lerpf(_camera.fov, wide, 1.0 - exp(-4.0 * delta))


# --- The robot, for testing ---

func _drive_robot() -> void:
	if _sim.phase == PullSim.Phase.DONE:
		_done_for += 1.0 / PullSim.TICKS_PER_SECOND
		_sim.step(DriverControls.new())
		if _done_for > 2.2:
			var last := version
			_go_on()
			# Move on to the next version after a full round.
			if _tries % 5 == 0:
				pick(last % 3 + 1)
		return
	var gas := 1.0
	var aim := 0.0
	for item in _sim.items:
		if item.gone or item.x < _sim.tractor_x + 2.0:
			continue
		aim = item.lane
		if item.kind in ["bales", "mud"]:
			aim += 2.7 if item.lane < 0.0 else -2.7
		break
	if version == 1:
		gas = 1.0 if _sim.pitch + _sim.pitch_v * 0.3 < 0.32 else 0.0
	elif version == 2:
		var fight := _sim as FightSim
		var strip := fight.strip_at(_sim.tractor_x + 4.0)
		aim = fight.other.lane if fight.lead() < 0.0 and fight.lead() > -3.0 else float(strip.get("lane", aim))
	elif (_sim as RiskSim).knocking() and _tries % 2 == 0:
		_robot_out = true
	if _sim.phase == PullSim.Phase.READY:
		_robot_out = false
	var off := aim - _sim.lane - _sim.lane_v * 0.2
	_sim.steer = 0.0 if absf(off) < 0.35 else signf(off)
	_sim.step(DriverControls.make(0.0 if _robot_out else gas))


var _robot_out := false
