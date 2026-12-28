class_name Juice
extends Control
## The hits: a callout, a sound, a camera kick and a flash for each thing done well or
## badly, and the big moment at the finish.
##
## It reads these by name, and stays quiet about any that are missing. On PullSim:
## launch_grade, release_grade, release_count, streak (level 0 to 5), streak_breaks and
## boosts_earned. On the pull (main.gd): rivals_passed, rival_name, place and new_best.

## The same numbers as PullSim.Grade.
const EARLY := 1
const GOOD := 2
const PERFECT := 3
const LATE := 4
## How long the finishing distance has the screen to itself.
const SLAM_SECONDS := 1.7

var _launch := 0
var _releases := 0
var _streak := 0
var _breaks := 0
var _earned := 0
var _rivals := 0
var _tick := 0
var _phase := PullSim.Phase.READY
var _has_best := false

var _words := ""
var _words_color := Color.WHITE
var _words_age := 9.0
var _words_size := 56
var _last_ten := false
var _flash := 0.0
var _flash_color := Color.WHITE
var _slam_age := -1.0
var _slam_feet := 0.0
var _slam_title := ""
var _slam_color := Color.WHITE
var _confetti: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## True while the finish owns the screen, so the result box should wait.
func slamming() -> bool:
	return _slam_age >= 0.0 and _slam_age < SLAM_SECONDS


func show_sim(sim: PullSim, pull: Node, delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	# A new run, or a rewind: take the values as they are, without cheering them.
	if delta <= 0.0 or sim.tick < _tick:
		_remember(sim)
		_rivals = int(_of(pull, "rivals_passed", 0))
		_streak = int(Feel.number(sim, "streak"))
		_words = ""
		_slam_age = -1.0
		_confetti.clear()
		if sim.phase == PullSim.Phase.READY:
			var saved := GarageSetup.new()
			saved.load_saved()
			_has_best = saved.best_feet > 0.0
		queue_redraw()
		return
	_tick = sim.tick
	_last_ten = sim.last_ten

	var launch := int(Feel.number(sim, "launch_grade"))
	if launch != _launch and launch > 0:
		_graded(launch, {PERFECT: "PERFECT LAUNCH!", GOOD: "GOOD LAUNCH", EARLY: "TOO SOFT", LATE: "TOO HOT"})
	_launch = launch
	var releases := int(Feel.number(sim, "release_count"))
	if releases > _releases:
		_graded(int(Feel.number(sim, "release_grade")),
				{PERFECT: "PERFECT BOOST!", GOOD: "NICE BOOST", EARLY: "TOO EARLY", LATE: "TOO LATE"})
		_sound("whoosh", 0.9)
	_releases = releases
	_show_streak(int(Feel.number(sim, "streak")), int(Feel.number(sim, "streak_breaks")),
			sim.phase == PullSim.Phase.PULLING)
	var earned := int(Feel.number(sim, "boosts_earned"))
	if earned > _earned:
		_say("BOOST READY", HudStyle.TEAL, 46)
		_sound("perfect", 0.6, 1.33)
		_hit(0.04, HudStyle.TEAL, 0.35)
	_earned = earned
	var rivals := int(_of(pull, "rivals_passed", 0))
	if rivals > _rivals:
		var who := str(_of(pull, "rival_name", "THEM")).to_upper()
		var place := int(_of(pull, "place", 0))
		_say("YOU LEAD!" if place == 1 else "PAST %s!" % who, HudStyle.ACCENT, 58)
		_sound("cheer", 0.85, 1.08)
		_sound("ding", 0.9, 1.5)
		_hit(0.07, HudStyle.ACCENT, 0.25)
	_rivals = rivals

	if sim.phase == PullSim.Phase.DONE and _phase != PullSim.Phase.DONE:
		_finish(sim, _of(pull, "new_best", false) == true)
	_phase = sim.phase
	_animate(real)


func _remember(sim: PullSim) -> void:
	_tick = sim.tick
	_phase = sim.phase
	_launch = int(Feel.number(sim, "launch_grade"))
	_breaks = int(Feel.number(sim, "streak_breaks"))
	_earned = int(Feel.number(sim, "boosts_earned"))
	_releases = int(Feel.number(sim, "release_count"))


func _of(pull: Node, name: String, otherwise: Variant) -> Variant:
	var value: Variant = pull.get(name) if pull else null
	return value if value != null else otherwise


func _graded(grade: int, words: Dictionary) -> void:
	if grade == PERFECT:
		_say(words[PERFECT], HudStyle.ACCENT, 68)
		_sound("perfect", 1.0)
		_hit(0.16, Color(1.0, 0.85, 0.35), 0.55)
	elif grade == GOOD:
		_say(words[GOOD], HudStyle.TEAL, 48)
		_sound("ding", 0.8)
		_hit(0.05, HudStyle.TEAL, 0.2)
	elif grade == EARLY or grade == LATE:
		_say(words[grade], HudStyle.BAD.lightened(0.2), 48)
		_sound("miss", 0.8)
		_hit(0.0, HudStyle.BAD, 0.4)


## Each step along the good dirt rings a note higher than the last.
func _show_streak(streak: int, breaks: int, pulling: bool) -> void:
	if pulling and streak > _streak:
		var step := [0, 0, 4, 7, 12, 16]
		_sound("ding", 0.5 + streak * 0.08, pow(2.0, step[mini(streak, 5)] / 12.0))
		_hit(0.02 + streak * 0.012, HudStyle.TEAL, 0.1 + streak * 0.07)
	elif pulling and breaks > _breaks:
		_say("LOST THE LINE", HudStyle.BAD.lightened(0.2), 38)
		_sound("miss", 0.6, 0.8)
		_hit(0.0, HudStyle.BAD, 0.3)
	_streak = streak
	_breaks = breaks


func _finish(sim: PullSim, best: bool) -> void:
	_words = ""
	_slam_age = 0.0
	_slam_feet = sim.distance_feet()
	# The very first pull ever is not worth a fanfare.
	best = best and _has_best
	var full := sim.ending == PullSim.Ending.FULL_PULL
	if Feel.blown(sim):
		_slam_title = "BLOWN ENGINE!"
		_slam_color = HudStyle.BAD.lightened(0.15)
		_hit(0.0, HudStyle.BAD, 0.8)
	elif full:
		_slam_title = "FULL PULL!"
		_slam_color = HudStyle.ACCENT
		_sound("fanfare", 0.9)
		_throw_confetti(160)
	elif best:
		_slam_title = "NEW BEST!"
		_slam_color = HudStyle.TEAL
		_sound("fanfare", 0.7, 1.12)
		_sound("cheer", 0.9)
		_throw_confetti(80)
	else:
		_slam_title = ""
		_slam_color = HudStyle.INK
	_has_best = true


func _animate(real: float) -> void:
	_words_age += real
	_flash = move_toward(_flash, 0.0, real * 2.2)
	if _slam_age >= 0.0:
		var was := _slam_age
		_slam_age += real
		# The number lands.
		if was < 0.18 and _slam_age >= 0.18:
			_sound("slam", 1.0)
			_hit(0.3, _slam_color, 0.5)
	for piece in _confetti:
		piece.at += piece.speed * real
		piece.speed.y += 260.0 * real
		piece.speed.x *= 1.0 - real * 0.8
		piece.turn += piece.spin * real
	_confetti = _confetti.filter(func(p: Dictionary) -> bool: return p.at.y < size.y + 20.0)
	queue_redraw()


func _say(words: String, color: Color, tall: int) -> void:
	_words = words
	_words_color = color
	_words_size = tall
	_words_age = 0.0


func _hit(jolt: float, color: Color, flash: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if jolt > 0.0 and camera is ChaseCamera:
		(camera as ChaseCamera).kick(jolt)
	_flash = maxf(_flash, flash)
	_flash_color = color


func _sound(name: String, volume := 1.0, pitch := 1.0) -> void:
	if Sound.current:
		Sound.current.play(name, volume, pitch)


func _throw_confetti(count: int) -> void:
	var colors := [HudStyle.ACCENT, HudStyle.TEAL, HudStyle.BAD, HudStyle.INK]
	for i in count:
		var left := i % 2 == 0
		_confetti.append({
			"at": Vector2(0.0 if left else size.x, size.y * 0.75),
			"speed": Vector2(randf_range(120.0, 700.0) * (1.0 if left else -1.0), randf_range(-620.0, -220.0)),
			"turn": randf() * TAU, "spin": randf_range(-9.0, 9.0), "color": colors[i % 4]})


func _draw() -> void:
	var font := HudStyle.font()
	# A glow round the edges, in the colour of whatever just happened.
	if _flash > 0.01:
		for i in 6:
			var inset := i * 9.0
			draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0),
					Color(_flash_color, _flash * (0.5 - i * 0.075)), false, 10.0)
	if _streak >= 1 and _slam_age < 0.0:
		var tall := 20 + mini(_streak, 5) * 3
		# Just above the boosts, because this is what fills them.
		var at := Vector2(200, size.y - 242)
		var words := "ON THE LINE  x%d" % _streak
		draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 12, Color(0.08, 0.04, 0.02, 0.95))
		draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, HudStyle.TEAL)
	if _words != "" and _words_age < 1.0:
		var pop := 1.0 + 0.5 * exp(-14.0 * _words_age)
		var fade := clampf((1.0 - _words_age) / 0.25, 0.0, 1.0)
		# The last ten feet have their own big words, so these move out of the way.
		_text(font, _words, size.y * (0.53 if _last_ten else 0.31), int(_words_size * pop * 0.8), Color(_words_color, fade))
	for piece in _confetti:
		draw_set_transform(piece.at, piece.turn)
		draw_rect(Rect2(-6, -3, 12, 6), piece.color)
	draw_set_transform(Vector2.ZERO)
	if slamming():
		var drop := 1.0 + 2.2 * pow(clampf(1.0 - _slam_age / 0.18, 0.0, 1.0), 2.0)
		var fade := clampf((SLAM_SECONDS - _slam_age) / 0.25, 0.0, 1.0)
		draw_rect(Rect2(0, size.y * 0.28, size.x, size.y * 0.4), Color(0.06, 0.05, 0.08, 0.55 * fade))
		_text(font, "%.1f ft" % _slam_feet, size.y * 0.5, int(130.0 * drop), Color(HudStyle.INK, fade))
		if _slam_title != "" and _slam_age > 0.35:
			var pop := 1.0 + 0.6 * exp(-12.0 * (_slam_age - 0.35))
			_text(font, _slam_title, size.y * 0.635, int(56.0 * pop), Color(_slam_color, fade))


func _text(font: Font, words: String, y: float, tall: int, color: Color) -> void:
	var at := Vector2(0, y)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, size.x, tall, 16,
			Color(0.08, 0.04, 0.02, color.a * 0.95))
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_CENTER, size.x, tall, color)
