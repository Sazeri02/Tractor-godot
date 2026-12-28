class_name TrackView
extends Node3D
## Draws the dirt strip, the distance signs and the county fair around it, and sets
## the light for day or dusk.

const WIDTH := 10.4
const WALL_X := -5.4
## The stretch of scenery, from behind the start to past the finish.
const NEAR_Z := 30.0
const FAR_Z := -150.0

var _material := ShaderMaterial.new()
var _image: Image
var _texture: ImageTexture
var _dusk_only: Array[Node3D] = []
var _clouds := Node3D.new()
# A fixed seed keeps the scenery the same every time. It never touches the physics.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4
	_material.shader = preload("res://shaders/dirt.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(WIDTH + 12.0, NEAR_Z - FAR_Z + 20.0)
	var strip := MeshInstance3D.new()
	strip.mesh = plane
	strip.material_override = _material
	# The dirt runs wider on the camera's side, where there is no wall.
	strip.position = Vector3(6.0, 0, (NEAR_Z + FAR_Z) / 2.0)
	add_child(strip)

	var grass := PlaneMesh.new()
	grass.size = Vector2(500, 600)
	var field := MeshInstance3D.new()
	field.mesh = grass
	field.material_override = Shapes.paint(Color("71853a"), 1.0)
	field.position = Vector3(0, -0.03, -60)
	add_child(field)

	_build_wall_and_signs()
	_build_bleachers()
	_build_farm()
	_build_sky_things()
	_build_loose_dirt()
	set_dusk(false)


## Call once when a run starts.
func use_track(track: Track) -> void:
	_image = Image.create_empty(track.quality.size(), 1, false, Image.FORMAT_RG8)
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("data", _texture)
	_material.set_shader_parameter("data_start", Track.START)
	_material.set_shader_parameter("data_length", Track.LENGTH)
	_material.set_shader_parameter("sled_start", -SledView.FRONT_OFFSET - SledView.LENGTH)


func show_sim(sim: PullSim) -> void:
	var bytes := PackedByteArray()
	var count := sim.track.quality.size()
	bytes.resize(count * 2)
	for i in count:
		bytes[i * 2] = int((sim.track.quality[i] * 0.5 + 0.5) * 255.0)
		bytes[i * 2 + 1] = int(sim.track.dug[i] * 255.0)
	_image.set_data(count, 1, false, Image.FORMAT_RG8, bytes)
	_texture.update(_image)
	_material.set_shader_parameter("sled_front", sim.sled_x - SledView.FRONT_OFFSET)


## Switches sky, sun and floodlights between the afternoon pull and the evening final.
func set_dusk(dusk: bool) -> void:
	var world := get_parent().get_node("WorldEnvironment") as WorldEnvironment
	var environment := world.environment
	var sky := environment.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color("2c3566") if dusk else Color("5b9be0")
	sky.sky_horizon_color = Color("d08a86") if dusk else Color("bfdcf2")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("2b2a33") if dusk else Color("6d7a48")
	sky.sky_curve = 0.09
	environment.ambient_light_color = Color("7b78b4") if dusk else Color("c3d2ee")
	environment.ambient_light_energy = 0.75 if dusk else 0.62
	environment.fog_light_color = sky.sky_horizon_color
	var sun := get_parent().get_node("Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-24, 62, 0) if dusk else Vector3(-44, 55, 0)
	sun.light_color = Color("ffab5e") if dusk else Color("fff0d6")
	sun.light_energy = 0.85 if dusk else 1.05
	for node in _dusk_only:
		node.visible = dusk
	Art.material("lamp_white").set_shader_parameter("glow", Color("ffdf9a") if dusk else Color.BLACK)
	var cloud := Art.material("cloud")
	cloud.set_shader_parameter("color", Color.BLACK)
	cloud.set_shader_parameter("glow", Color("6a6396") if dusk else Color("f2f6fc"))


func _spot(at: Vector3, turn := 0.0, size := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)


func _build_wall_and_signs() -> void:
	var walls: Array[Transform3D] = []
	var z := NEAR_Z
	while z > FAR_Z:
		walls.append(_spot(Vector3(WALL_X, 0, z)))
		z -= 3.0
	Art.scatter(self, "Wall", walls, true)

	var chalk := Shapes.paint(Color(0.93, 0.92, 0.88), 1.0)
	for feet in range(0, 301, 50):
		var line := -feet / PullSim.FEET + SledView.FRONT_OFFSET
		if feet in [0, 300]:
			Shapes.box(self, Vector3(WIDTH, 0.01, 0.22), Vector3(0, 0.006, line), chalk)
		var at := Vector3(WALL_X + 0.35, 0, line)
		Art.place(self, "Sign", at)
		Art.label(self, "START" if feet == 0 else str(feet), at + Vector3(0.042, 1.74, 0), PI / 2.0,
				0.34 if feet == 0 else 0.46)
	Art.place(self, "Flag", Vector3(WALL_X + 0.5, 0, -300.0 / PullSim.FEET + SledView.FRONT_OFFSET - 0.9))


func _build_bleachers() -> void:
	var people: Array[Array] = [[], [], [], [], [], []]
	var stands: Array[Transform3D] = []
	# [x, z, turn]. The far side faces the camera; a few more stand behind it.
	var spots: Array[Vector3] = []
	for z: float in [9.0, -9.0, -30.0, -51.0, -72.0, -93.0]:
		spots.append(Vector3(-9.0, z, 0.0))
	for z: float in [-20.0, -55.0, -90.0]:
		spots.append(Vector3(19.0, z, PI))
	for spot in spots:
		var place := _spot(Vector3(spot.x, 0, spot.y), spot.z)
		stands.append(place)
		for row in 6:
			for seat in 11:
				if _rng.randf() < 0.17:
					var at := Vector3(-row * 0.55, 0.42 + row * 0.33, -3.1 + seat * 0.62)
					people[_rng.randi() % 6].append(place * _spot(at, _rng.randf_range(-0.2, 0.2)))
	Art.scatter(self, "Bleacher", stands, true)
	for i in people.size():
		var seated: Array[Transform3D] = []
		seated.assign(people[i])
		Art.scatter(self, "Person%d" % i, seated)


func _build_farm() -> void:
	# Corn in blocks, so the parts off screen are skipped.
	var z := NEAR_Z
	while z > FAR_Z:
		var block: Array[Transform3D] = []
		for i in 10:
			for column in 3:
				block.append(_spot(Vector3(-15.0 - column * 2.0, 0, z - i * 2.0),
						(_rng.randi() % 4) * PI / 2.0, _rng.randf_range(0.9, 1.1)))
		Art.scatter(self, "Corn", block)
		z -= 20.0
	for spot: Vector3 in [Vector3(-36, 0, -9), Vector3(-40, 0, -68), Vector3(-34, 0, -128)]:
		Art.place(self, "Barn", spot, 0.25, 1.0, false)
	for spot: Vector3 in [Vector3(-12.5, 0, -19.5), Vector3(-25, 0, 5), Vector3(-13, 0, -62), Vector3(-25, 0, -88)]:
		Art.place(self, "Tent", spot, 0.0, 1.0, false)
	var trees: Array[Transform3D] = []
	for spot: Vector2 in [Vector2(-24, 14), Vector2(-27, -1), Vector2(-24, -27), Vector2(-30, -42),
			Vector2(-24, -52), Vector2(-28, -80), Vector2(-25, -104), Vector2(-33, -116), Vector2(27, -36),
			Vector2(30, -74), Vector2(-9, -126), Vector2(10, -135), Vector2(16, 22)]:
		trees.append(_spot(Vector3(spot.x, 0, spot.y), _rng.randf() * TAU, _rng.randf_range(0.85, 1.25)))
	Art.scatter(self, "Tree", trees)
	var lines: Array[Transform3D] = []
	for i in 7:
		lines.append(_spot(Vector3(-78 - (i % 2) * 6, 0, 60 - i * 40), 0.0, 1.3))
		lines.append(_spot(Vector3(70 + (i % 2) * 6, 0, 60 - i * 40), PI, 1.3))
		lines.append(_spot(Vector3(-100 + i * 36, 0, -205 - (i % 2) * 8), PI / 2.0, 1.4))
	Art.scatter(self, "Treeline", lines)
	for z2: float in [14.0, -22.0, -58.0, -94.0]:
		_dusk_only.append(Art.place(self, "Lights", Vector3(-12.2, 0, z2 - 5.0), 0.0, 1.0, false))


func _build_sky_things() -> void:
	add_child(_clouds)
	for i in 34:
		var around := TAU * i / 34.0 + _rng.randf() * 0.1
		var at := Vector3(cos(around) * 230.0, _rng.randf_range(16.0, 62.0), sin(around) * 230.0 - 45.0)
		var cloud := Art.place(_clouds, "Cloud", at, -around, _rng.randf_range(1.4, 2.8), false)
		cloud.scale.y *= 0.6


## Loose clods lying on the clay.
func _build_loose_dirt() -> void:
	var z := NEAR_Z
	while z > FAR_Z:
		var block: Array[Transform3D] = []
		for i in 90:
			var at := Vector3(_rng.randf_range(WALL_X + 0.3, WIDTH / 2.0 + 4.0), 0.012, z - _rng.randf() * 20.0)
			block.append(_spot(at, _rng.randf() * TAU, _rng.randf_range(0.25, 0.7)))
		Art.scatter(self, "Clod", block)
		z -= 20.0
