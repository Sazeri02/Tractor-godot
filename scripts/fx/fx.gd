class_name Fx
extends Node3D
## The big moments: rams, crushes, blow-ups, wrecks and wins, with their sounds. It holds no
## game state. Add one to the pull scene, call these, and add shake() to the camera.
##
## hit_pause() briefly stops time and then puts back whatever Engine.time_scale was before.

## How strong the camera shake is now, 0 and up.
var jolt := 0.0

var debris := Debris.new()
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _streams := {}
var _pause_left := 0.0
var _speed_before := 1.0
var _flash := ColorRect.new()
var _clock := 0.0
var _later: Array[Dictionary] = []
var _metal: StandardMaterial3D
var _paint: StandardMaterial3D
var _gold: StandardMaterial3D
var _bits := {}


func _ready() -> void:
	add_child(debris)
	for i in 12:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	layer.add_child(_flash)
	_metal = Shapes.paint(Color("5a5a62"), 0.5)
	_paint = Shapes.paint(Color("c4271c"), 0.6)
	_gold = Shapes.paint(Color("ffc928"), 0.35)
	_gold.emission_enabled = true
	_gold.emission = Color("7a5200")


## Add this to the camera's position, and half of it to where it looks.
func shake() -> Vector3:
	return Vector3(sin(_clock * 71.0), sin(_clock * 93.0), sin(_clock * 53.0) * 0.4) * jolt * 0.35


func kick(amount: float) -> void:
	jolt = maxf(jolt, amount)


func hit_pause(seconds: float) -> void:
	if _pause_left <= 0.0:
		_speed_before = Engine.time_scale
	_pause_left = maxf(_pause_left, seconds)
	Engine.time_scale = 0.05


func flash(color: Color, strength := 0.6) -> void:
	_flash.color = Color(color, strength)


func sound(name: String, volume := 1.0, pitch := 1.0) -> void:
	if Sound.muted:
		return
	if not _streams.has(name):
		_streams[name] = load(Sound.FOLDER + name + ".wav")
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[name]
	player.volume_db = linear_to_db(volume)
	player.pitch_scale = pitch
	player.play()


func clear() -> void:
	debris.clear()
	_later.clear()
	jolt = 0.0
	_flash.color.a = 0.0
	if _pause_left > 0.0:
		Engine.time_scale = _speed_before
		_pause_left = 0.0


## Metal on metal. `power` is 0 to 1.
func ram(at: Vector3, power := 1.0) -> void:
	hit_pause(0.05 + 0.09 * power)
	kick(0.3 + 0.5 * power)
	sound("crash", 0.6 + 0.4 * power, randf_range(0.85, 1.1))
	sound("thud", 1.0, 0.6)
	Puffs.burst(self, at, 0.16, int(20 + 30 * power), 9.0, 0.5,
			Puffs.ramp([Color(1, 0.95, 0.7), Color(1, 0.6, 0.15), Color(1, 0.3, 0.0, 0.0)]), 14.0, true)
	Puffs.burst(self, at - Vector3(0, 0.5, 0), 1.3, 14, 3.0, 0.8, _dust())
	debris.spray(_bit("chunk"), _metal, at, int(3 + 8 * power), 6.0)
	debris.spray(Art.mesh("Clod"), null, Vector3(at.x, 0.3, at.z), int(14 * power), 5.0, 1.2)


## A junk car or a stack of something going under the wheels.
func crush(at: Vector3, color := Color("3f6fa8")) -> void:
	hit_pause(0.07)
	kick(0.45)
	sound("crash", 0.8, 0.65)
	sound("scrap", 0.7)
	var paint := Shapes.paint(color, 0.6)
	debris.spray(_bit("panel"), paint, at, 9, 6.0, 1.0, 3.0)
	debris.spray(_bit("chunk"), _metal, at, 8, 7.0)
	Puffs.burst(self, at, 1.4, 18, 4.0, 0.8, _dust())


## The engine lets go: fireball, black smoke, parts everywhere. Call once, at the engine.
func blow_up(at: Vector3) -> void:
	hit_pause(0.22)
	kick(1.2)
	flash(Color(1.0, 0.92, 0.75), 0.9)
	sound("boom", 1.0)
	sound("scrap", 0.9, 0.9)
	Puffs.burst(self, at, 1.7, 46, 8.0, 0.75, Puffs.fire(), -1.0)
	Puffs.burst(self, at, 0.9, 30, 12.0, 0.5, Puffs.fire(), 0.0, true)
	Puffs.burst(self, at, 0.15, 60, 14.0, 1.1,
			Puffs.ramp([Color(1, 0.9, 0.5), Color(1, 0.55, 0.1), Color(1, 0.3, 0.0, 0.0)]), 13.0, true)
	debris.spray(_bit("chunk"), _metal, at, 22, 11.0, 1.3, 4.0)
	debris.spray(_bit("panel"), _paint, at, 8, 10.0, 1.0, 4.0)
	debris.spray(_bit("pipe"), _metal, at, 8, 12.0, 1.0, 4.0)
	after(0.18, func() -> void:
		kick(0.6)
		sound("thud", 1.0, 0.5)
		Puffs.burst(self, at + Vector3(0, 0.6, 0), 1.2, 22, 6.0, 0.6, Puffs.fire(), -1.0))
	_column(at, 3.0)


## The run is over: the tractor's wheels come off and it slumps. Call with the tractor drawn.
func wreck(tractor: TractorView, rear_color := Color("c4271c")) -> void:
	var at := tractor.position + Vector3(0, 1.4, -1.2)
	_paint.albedo_color = rear_color
	blow_up(at)
	for piece in tractor.wheels():
		if not piece.visible:
			continue
		piece.reparent(debris)
		var side := signf(piece.position.x - tractor.position.x)
		debris.toss(piece, Vector3(side * randf_range(3, 7), randf_range(5, 10), randf_range(-4, 3)), 6.0, 14.0, 0.55)
	tractor.slump()


## Thick black smoke across the track, to be half seen through, for `seconds`.
func smoke_screen(at: Vector3, width := 8.0, seconds := 3.0) -> void:
	var smoke := Puffs.stream(self, at + Vector3(0, 0.9, 0), 2.1, int(width * 7.0), 1.6,
			Puffs.ramp([Color(0.07, 0.06, 0.06, 0.62), Color(0.12, 0.11, 0.11, 0.5), Color(0.25, 0.25, 0.25, 0.0)]),
			Vector3.UP, 1.0)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.emission_box_extents = Vector3(width / 2.0, 0.7, 0.9)
	smoke.spread = 40.0
	# Already there when it first shows.
	smoke.preprocess = 0.6
	smoke.emitting = true
	sound("groan", 0.25, 0.7)
	after(seconds, func() -> void: smoke.emitting = false)
	after(seconds + 1.8, smoke.queue_free)


## Lobs a model in an arc to its spot, where it lands with a thump. The node may already be
## in the scene or not; it stays at `to` afterwards. Positions are in the world.
func thrown(node: Node3D, from: Vector3, to: Vector3, seconds := 0.8) -> void:
	if not node.is_inside_tree():
		add_child(node)
	var rest := node.rotation
	node.global_position = from
	var tween := node.create_tween()
	tween.tween_method(func(t: float) -> void:
			node.global_position = from.lerp(to, t) + Vector3.UP * sin(PI * t) * 3.5
			node.rotation = rest + Vector3(TAU * t, 0, TAU * t * 0.5), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
			node.rotation = rest
			kick(0.12)
			sound("thud", 0.8, randf_range(0.8, 1.1))
			Puffs.burst(self, to + Vector3(0, 0.2, 0), 1.1, 12, 2.5, 0.6, _dust()))


## Water hitting a hot engine.
func steam(at: Vector3) -> void:
	sound("spin", 0.5, 2.0)
	Puffs.burst(self, at, 0.9, 26, 4.0, 0.9,
			Puffs.ramp([Color(1, 1, 1, 0.9), Color(0.92, 0.95, 1.0, 0.6), Color(1, 1, 1, 0.0)]), -2.0)
	after(0.45, func() -> void: _players_stop("spin"))


## The jets light: a bang of blue and orange fire.
func jets_lit(at: Vector3) -> void:
	kick(0.6)
	flash(Color("9fd4ff"), 0.35)
	sound("boom", 0.6, 1.6)
	sound("roar", 0.4)
	Puffs.burst(self, at, 0.8, 30, 9.0, 0.4,
			Puffs.ramp([Color(0.85, 0.95, 1.0), Color(0.3, 0.6, 1.0, 0.8), Color(1.0, 0.4, 0.1, 0.0)]), 0.0, true)
	Puffs.burst(self, at, 1.2, 16, 5.0, 0.5, Puffs.fire(), 0.0)


func _players_stop(name: String) -> void:
	for player in _players:
		if player.stream == _streams.get(name):
			player.stop()


## Money kept. Bigger sums throw more coins.
func bank(at: Vector3, amount: int) -> void:
	var big := clampf(amount / 4000.0, 0.15, 1.0)
	kick(0.1 + 0.2 * big)
	sound("cash", 1.0)
	sound("coins", 0.9, 1.1)
	if big > 0.5:
		sound("cheer", 0.6 * big)
		flash(Color("ffd84d"), 0.25)
	debris.spray(_bit("coin"), _gold, at, int(12 + 50 * big), 5.0 + 3.0 * big, 1.0, 1.8, 12.0, 0.45)


## The rival is beaten on this pull.
func beat_rival(at: Vector3) -> void:
	hit_pause(0.12)
	kick(0.35)
	sound("horn", 0.9, 1.1)
	sound("roar", 0.8)
	confetti(at, 70)


## The whole run is won: fireworks, confetti, the crowd on its feet.
func win(at: Vector3) -> void:
	sound("roar", 1.0)
	sound("cheer", 1.0)
	sound("horn", 1.0, 1.2)
	flash(Color("ffd84d"), 0.45)
	confetti(at, 130)
	for i in 9:
		after(0.25 * i, _firework.bind(at + Vector3(randf_range(-9, 5), randf_range(3, 7), randf_range(-12, 4))))


func confetti(at: Vector3, count: int) -> void:
	for color: Color in [Color("ff4436"), Color("ffd12e"), Color("3fc4ff"), Color("5ee06a")]:
		var paper := Shapes.paint(color, 0.8)
		paper.cull_mode = BaseMaterial3D.CULL_DISABLED
		debris.spray(_bit("paper"), paper, at + Vector3(0, 2.5, 0), count / 4, 6.0, 1.0, 3.0, 3.5, 0.0)


## Runs something a moment from now, in game time.
func after(seconds: float, what: Callable) -> void:
	_later.append({"left": seconds, "what": what})


func _firework(at: Vector3) -> void:
	var color := Color.from_hsv(randf(), 0.75, 1.0)
	Puffs.burst(self, at, 0.3, 50, 7.0, 0.9, Puffs.ramp([Color.WHITE, color, Color(color, 0.0)]), 4.0, true)
	sound("thud", 0.5, randf_range(1.5, 2.2))


func _column(at: Vector3, seconds: float) -> void:
	var smoke := Puffs.stream(self, at, 1.5, 26, 2.4,
			Puffs.ramp([Color(0.1, 0.08, 0.07, 0.8), Color(0.16, 0.14, 0.13, 0.55), Color(0.3, 0.3, 0.3, 0.0)]),
			Vector3.UP, 2.6)
	smoke.emitting = true
	after(seconds, func() -> void: smoke.emitting = false)
	after(seconds + 2.6, smoke.queue_free)


func _dust() -> Gradient:
	return Puffs.ramp([Color(0.75, 0.48, 0.3, 0.75), Color(0.78, 0.55, 0.38, 0.45), Color(0.8, 0.6, 0.45, 0.0)])


func _bit(kind: String) -> Mesh:
	if not _bits.has(kind):
		match kind:
			"chunk":
				var box := BoxMesh.new()
				box.size = Vector3(0.18, 0.13, 0.22)
				_bits[kind] = box
			"panel":
				var panel := BoxMesh.new()
				panel.size = Vector3(0.55, 0.05, 0.4)
				_bits[kind] = panel
			"pipe":
				var pipe := CylinderMesh.new()
				pipe.top_radius = 0.06
				pipe.bottom_radius = 0.06
				pipe.height = 0.6
				pipe.radial_segments = 8
				_bits[kind] = pipe
			"coin":
				var coin := CylinderMesh.new()
				coin.top_radius = 0.12
				coin.bottom_radius = 0.12
				coin.height = 0.035
				coin.radial_segments = 12
				_bits[kind] = coin
			"paper":
				var paper := QuadMesh.new()
				paper.size = Vector2(0.14, 0.09)
				_bits[kind] = paper
	return _bits[kind]


func _process(delta: float) -> void:
	# Real seconds, whatever the game's own speed.
	var real := delta / maxf(Engine.time_scale, 0.01)
	_clock += real
	jolt *= exp(-5.5 * real)
	_flash.color.a = move_toward(_flash.color.a, 0.0, real * 2.2)
	if _pause_left > 0.0:
		_pause_left -= real
		if _pause_left <= 0.0:
			Engine.time_scale = _speed_before
	var waiting: Array[Dictionary] = []
	var due: Array[Callable] = []
	for job in _later:
		job.left -= delta
		if job.left <= 0.0:
			due.append(job.what)
		else:
			waiting.append(job)
	_later = waiting
	for what in due:
		what.call()


func _exit_tree() -> void:
	if _pause_left > 0.0:
		Engine.time_scale = _speed_before
