class_name Sound
extends Node
## Everything you hear. It only reads the PullSim it is shown, like the views do.
## M, or the speaker button, mutes; the choice is remembered.

const FOLDER := "res://assets/audio/"
const SETTINGS := "user://sound.cfg"
## The engine loops were made at this speed.
const ENGINE_RPM := 1500.0

static var muted := false
## The one in the running pull, for the display to ring its hits on.
static var current: Sound

var _loops := {}
var _shots: Array[AudioStreamPlayer] = []
var _next_shot := 0
var _clock := 0.0
var _last_pitch := 0.0
var _last_chain := 0.0
var _last_phase := PullSim.Phase.READY
var _last_feet := 0.0
var _next_rattle := 0.0
var _next_beat := 0.0
var _was_last_ten := false
var _was_blown := false
var _in_green := false
var _last_hit := 0.0


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	var saved := ConfigFile.new()
	if saved.load(SETTINGS) == OK:
		muted = saved.get_value("sound", "muted", false)
	AudioServer.set_bus_mute(0, muted)
	for name: String in ["engine_idle", "engine_load", "boost", "spin", "sled", "crowd", "stamp"]:
		var player := AudioStreamPlayer.new()
		var stream := (load(FOLDER + name + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		player.stream = stream
		player.volume_db = -80.0
		add_child(player)
		_loops[name] = player
	for i in 14:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_shots.append(player)


static func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, muted)
	var saved := ConfigFile.new()
	saved.set_value("sound", "muted", muted)
	saved.save(SETTINGS)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_M:
		set_muted(not muted)


func play(name: String, volume := 1.0, pitch := 1.0) -> void:
	var player := _shots[_next_shot]
	_next_shot = (_next_shot + 1) % _shots.size()
	player.stream = load(FOLDER + name + ".wav")
	player.volume_db = linear_to_db(volume)
	player.pitch_scale = pitch
	player.play()


func show_sim(sim: PullSim, delta: float) -> void:
	if delta <= 0.0:
		_last_phase = sim.phase
		_last_feet = sim.distance_feet()
		return
	# Sound runs on the clock on the wall, even when the game is in slow motion.
	delta /= maxf(Engine.time_scale, 0.05)
	_clock += delta
	var pulling := sim.phase == PullSim.Phase.PULLING
	var rpm := sim.engine_rpm()
	var rev := Feel.number(sim, "rev") if sim.phase == PullSim.Phase.READY else 0.0
	if rev > 0.02:
		rpm = 700.0 + rev * 1700.0
		var constants := (sim.get_script() as Script).get_script_constant_map()
		var green := rev >= float(constants.get("GREEN_FROM", 2.0)) and rev <= float(constants.get("GREEN_TO", 2.0))
		if green and not _in_green:
			play("ding", 0.6, 1.5)
		_in_green = green
	var feet := sim.distance_feet()
	var near := clampf(feet / 300.0, 0.0, 1.0)
	var last_ten: bool = pulling and Feel.flag(sim, "last_ten")
	var tension := Feel.number(sim, "tension") if last_ten else 0.0

	# Load: how hard the engine is working. It takes over from the idle as it rises.
	var lugging := clampf((1700.0 - rpm) / 900.0, 0.0, 1.0) * sim.throttle
	var load_amount := Feel.number(sim, "engine_load",
			clampf(sim.throttle * (0.55 + 0.45 * near) + lugging * 0.6, 0.0, 1.0))
	# A struggling engine shudders.
	var shudder := 1.0 + lugging * 0.05 * sin(_clock * 43.0)
	var pitch := clampf(rpm / ENGINE_RPM, 0.35, 2.2) * shudder
	load_amount = maxf(load_amount, rev * 0.8)
	_loop("engine_idle", 0.55 * (1.0 - load_amount * 0.75), pitch, delta)
	_loop("engine_load", 0.75 * load_amount, pitch, delta)

	var spin := clampf((sim.slip - 0.2) * 2.2, 0.0, 1.0) if pulling else 0.0
	_loop("spin", spin * 0.8, 0.8 + clampf(sim.wheel_speed / 20.0, 0.0, 0.7), delta)
	var drag := clampf(sim.sled_v / 5.0, 0.0, 1.0) if sim.sled_v > 0.05 else 0.0
	_loop("sled", drag * (0.45 + 0.55 * near), 0.7 + drag * 0.5, delta)
	_loop("boost", 0.5 if Feel.flag(sim, "boosting") else 0.0, pitch, delta)
	# The crowd builds with the distance, then comes to its feet in the last ten.
	var excitement := near * near if pulling else 0.0
	if last_ten:
		excitement = 0.8 + 0.2 * tension
	_loop("crowd", 0.09 + excitement * 0.91, 1.0 + excitement * 0.22, delta * (1.0 if last_ten else 0.4))
	_loop("stamp", 0.35 + 0.55 * tension if last_ten else 0.0, 1.0 + tension * 0.35, delta)

	if last_ten and not _was_last_ten:
		play("riser", 0.8)
		_next_beat = 0.0
	elif _was_last_ten and pulling and not last_ten:
		play("cheer", 0.9, 1.1)
	_was_last_ten = last_ten
	_next_beat -= delta
	if last_ten and _next_beat <= 0.0:
		play("heart", 0.7 + 0.3 * tension, 1.0 + tension * 0.15)
		_next_beat = lerpf(0.85, 0.4, tension)

	var gone := Feel.flag(sim, "blown")
	if gone and not _was_blown:
		play("thud", 1.0, 0.55)
		play("clank0", 1.0, 0.5)
	_was_blown = gone
	_chain(sim, pulling, delta)
	_impacts(sim)

	if sim.phase != _last_phase:
		if sim.phase == PullSim.Phase.PULLING:
			play("horn", 0.6)
		elif sim.phase == PullSim.Phase.DONE:
			if sim.ending == PullSim.Ending.FULL_PULL:
				play("cheer", 1.0)
				play("horn", 0.8, 1.12)
			elif Feel.blown(sim):
				play("groan", 0.9)
			elif feet > 220.0:
				play("cheer", 0.6, 0.94)
			else:
				play("groan", 0.7)
		_last_phase = sim.phase
	# Shouts on the way, coming thicker near the end.
	for mark: float in [100.0, 200.0, 250.0, 275.0, 290.0]:
		if pulling and _last_feet < mark and feet >= mark:
			play("cheer", 0.2 + 0.6 * mark / 300.0, randf_range(0.95, 1.12))
	_last_feet = feet


## The wheelie bars or the front wheels slamming down.
func _impacts(sim: PullSim) -> void:
	var hit := maxf(Feel.number(sim, "bar_hit"), Feel.number(sim, "nose_hit"))
	if hit > _last_hit + 0.15:
		play("thud", clampf(hit, 0.3, 1.0), randf_range(0.9, 1.1))
	_last_hit = hit
	if _last_pitch > 0.07 and sim.pitch <= 0.015:
		if hit <= 0.0:
			play("thud", clampf(_last_pitch * 4.0, 0.3, 1.0), randf_range(0.9, 1.1))
		_last_pitch = 0.0
	_last_pitch = maxf(_last_pitch, sim.pitch) if sim.pitch > 0.015 else 0.0


## Links snapping tight, and rattling while the sled is on the move.
func _chain(sim: PullSim, pulling: bool, delta: float) -> void:
	var taut := sim.chain_force > 0.0
	if pulling and taut and _last_chain <= 0.0:
		play("clank%d" % (randi() % 3), 0.8, randf_range(0.8, 1.0))
	_last_chain = sim.chain_force
	_next_rattle -= delta
	if pulling and taut and sim.sled_v > 0.3 and _next_rattle <= 0.0:
		play("clank%d" % (randi() % 3), randf_range(0.08, 0.22), randf_range(1.0, 1.4))
		_next_rattle = randf_range(0.18, 0.6)


## Eases a looping sound toward a volume, and stops it when silent.
func _loop(name: String, volume: float, pitch: float, delta: float) -> void:
	var player: AudioStreamPlayer = _loops[name]
	var now := db_to_linear(player.volume_db) if player.playing else 0.0
	now = lerpf(now, volume, 1.0 - exp(-10.0 * delta))
	if now < 0.005 and volume <= 0.0:
		player.stop()
		return
	player.volume_db = linear_to_db(maxf(now, 0.001))
	player.pitch_scale = pitch
	if not player.playing:
		player.play()
