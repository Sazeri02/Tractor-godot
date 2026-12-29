class_name TrackView
extends Node3D
## Draws the dirt strip, the distance signs and the county fair around it, and sets
## the light for day or dusk.

const WIDTH := 17.6
const WALL_X := -9.0
## The stretch of scenery, from behind the start to past the finish.
## How wide a ridge or a hole is, and the middle of each lane.
const BUMP_WIDTH := 4.3
const LANES: Array[float] = [0.0, -4.9]
const NEAR_Z := 30.0
## How far the scenery reaches past the start. Set it before adding to the scene.
@export var far_z := -150.0
## The last distance sign, in feet.
@export var last_sign := 300

var _material := ShaderMaterial.new()
## Dirt quality and digging, one dot per cell of the Track.
var _cells := PackedByteArray()
var _dirt_texture: ImageTexture
## Where the tractor drove, one dot per row: how far across, and whether it has passed.
var _trail := PackedByteArray()
var _trail_texture: ImageTexture
var _last_row := 0
var _rows := 500
var _dusk_only: Array[Node3D] = []
var _clouds := Node3D.new()
## What the tyres have left behind.
var ruts: Ruts
var _bumps := Node3D.new()
# A fixed seed keeps the scenery the same every time. It never touches the physics.
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4
	_material.shader = preload("res://shaders/dirt.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(WIDTH + 12.0, NEAR_Z - far_z + 20.0)
	# Many small pieces, because a graphics card places the middle of a huge one less exactly.
	plane.subdivide_width = 5
	plane.subdivide_depth = int((NEAR_Z - far_z) / 4.0)
	var strip := MeshInstance3D.new()
	strip.mesh = plane
	strip.material_override = _material
	# The dirt runs wider on the camera's side, where there is no wall.
	strip.position = Vector3(6.0, 0, (NEAR_Z + far_z) / 2.0)
	add_child(strip)

	_build_grass(Rect2(strip.position.x - plane.size.x / 2.0, strip.position.z - plane.size.y / 2.0,
			plane.size.x, plane.size.y))

	_build_wall_and_signs()
	_build_bleachers()
	_build_farm()
	_build_sky_things()
	_build_loose_dirt()
	set_dusk(false)


## Grass all around the dirt, but not under it. Two large surfaces that close together can
## swap places on some graphics cards, and then the track turns green.
func _build_grass(dirt: Rect2) -> void:
	var paint := Shapes.paint(Color("66793a"), 1.0)
	var land := Rect2(-250, -360, 500, 600)
	# It reaches a little under the edge, so no gap can show.
	var hole := dirt.grow(-0.3)
	for piece: Rect2 in [
			Rect2(land.position.x, land.position.y, hole.position.x - land.position.x, land.size.y),
			Rect2(hole.end.x, land.position.y, land.end.x - hole.end.x, land.size.y),
			Rect2(hole.position.x, land.position.y, hole.size.x, hole.position.y - land.position.y),
			Rect2(hole.position.x, hole.end.y, hole.size.x, land.end.y - hole.end.y)]:
		var grass := PlaneMesh.new()
		grass.size = piece.size
		var field := MeshInstance3D.new()
		field.mesh = grass
		field.material_override = paint
		field.position = Vector3(piece.get_center().x, -0.03, piece.get_center().y)
		add_child(field)


## Call once when a run starts, and after every jump to another moment.
func use_track(track: Track) -> void:
	if not ruts:
		ruts = Ruts.new(_material)
		add_child(ruts)
	ruts.clear()
	_heights_from = track
	_rows = track.rows
	_last_row = 0
	_cells.resize(_rows * Track.COLUMNS * 2)
	for i in track.quality.size():
		# Soft dirt is dark and wet, firm dirt is pale.
		_cells[i * 2] = int((0.5 - track.quality[i] * 0.5) * 255.0)
		_cells[i * 2 + 1] = int(track.dug[i] * 255.0)
	_trail.resize(_rows * 2)
	_dirt_texture = ImageTexture.create_from_image(_dirt_image())
	_trail_texture = ImageTexture.create_from_image(_trail_image())
	_build_bumps(track)
	_material.set_shader_parameter("data", _dirt_texture)
	_material.set_shader_parameter("trail", _trail_texture)
	_material.set_shader_parameter("data_start", Track.START)
	_material.set_shader_parameter("data_length", track.length)
	_material.set_shader_parameter("data_left", Track.LEFT)
	_material.set_shader_parameter("data_width", Track.COLUMNS * Track.COLUMN_WIDTH)
	_material.set_shader_parameter("sled_start", -SledView.FRONT_OFFSET - SledView.LENGTH)


## The same ridges and holes in both lanes, so the player can see each one coming.
func _build_bumps(track: Track) -> void:
	if _bumps.get_parent() == null:
		add_child(_bumps)
	if _bumps.get_meta("shown", []) == track.bumps:
		return
	_bumps.set_meta("shown", track.bumps)
	for old in _bumps.get_children():
		old.queue_free()
	for bump in track.bumps:
		# One shape per bump, shared by both lanes.
		var mesh := _bump_mesh(bump)
		for lane: float in LANES:
			var node := MeshInstance3D.new()
			node.mesh = mesh
			node.position = Vector3(lane, 0.0, -bump.x)
			node.material_override = _material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_bumps.add_child(node)


## A ridge of clods, or a wet hole with dirt thrown up round it, in the track's own dirt.
## Vertex colours lighten crests and darken feet and mud, so they read from far off.
func _bump_mesh(bump: Vector3) -> ArrayMesh:
	const ACROSS := 40
	const ALONG := 12
	var rng := RandomNumberGenerator.new()
	rng.seed = int(bump.x * 100.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat faces, like broken clay.
	tool.set_smooth_group(-1)
	var hole := bump.y <= 0.0
	var points: Array[Vector3] = []
	var shades: Array[Color] = []
	for j in ALONG + 1:
		for i in ACROSS + 1:
			var u := i * 2.0 / ACROSS - 1.0
			var v := j * 2.0 / ALONG - 1.0
			var inner := i > 0 and i < ACROSS and j > 0 and j < ALONG
			var x := u * BUMP_WIDTH / 2.0 + (rng.randf_range(-0.04, 0.04) if inner else 0.0)
			var z := v * bump.z * 1.25 + (rng.randf_range(-0.06, 0.06) if inner else 0.0)
			var y := 0.0
			var shade := 1.0
			if hole:
				var far := Vector2(u, v).length() + rng.randf_range(-0.08, 0.08)
				var rim := maxf(0.0, 1.0 - absf(far - 0.82) / 0.2)
				y = rim * rng.randf_range(0.05, 0.13) + 0.012
				shade = lerpf(0.3, 1.0, smoothstep(0.55, 0.8, far)) + rim * 0.25
			else:
				var rise := 0.5 + 0.5 * cos(PI * clampf(v * 1.25, -1.0, 1.0))
				var ends := 1.0 - smoothstep(0.8, 1.0, absf(u))
				y = bump.y * rise * ends * rng.randf_range(0.75, 1.3) + 0.008 * rise
				# +v is the side facing the tractor as it comes.
				shade = 0.85 + 0.45 * rise
				if v > 0.3:
					shade *= 0.62
			if not inner:
				y = 0.0
				shade = 1.0
			points.append(Vector3(x, y, z))
			shades.append(Color(shade, shade, shade))
	for j in ALONG:
		for i in ACROSS:
			var a := j * (ACROSS + 1) + i
			for k: int in [a, a + 1, a + ACROSS + 2, a, a + ACROSS + 2, a + ACROSS + 1]:
				tool.set_color(shades[k])
				tool.add_vertex(points[k])
	tool.generate_normals()
	return tool.commit()


## The pull the rival already made, in their own lane.
func show_rival_ruts(lane: float, feet: float) -> void:
	ruts.lay_past(lane, feet / PullSim.FEET, _heights_from)


var _heights_from: Track


## Only the rows the tractor has touched since the last frame can have changed.
func show_sim(sim: PullSim) -> void:
	if sim.phase == PullSim.Phase.PULLING:
		var left: Variant = sim.get("sink_left")
		var right: Variant = sim.get("sink_right")
		# Without sinking of its own, a sim still leaves marks as deep as it has dug.
		var across: Variant = sim.get("lane")
		var lane: float = across if across != null else 0.0
		var dug := sim.track.dug_at(sim.tractor_x, lane)
		ruts.lay(sim.tractor_x, lane, float(left) if left != null else dug * 0.16,
				float(right) if right != null else dug * 0.16, sim.track.height_at(sim.tractor_x))
	var row := sim.track.row_at(sim.tractor_x)
	for r in range(maxi(mini(_last_row, row) - 1, 0), row + 2):
		for i in range(r * Track.COLUMNS, (r + 1) * Track.COLUMNS):
			_cells[i * 2 + 1] = int(sim.track.dug[i] * 255.0)
	var across := 127
	# Everything ahead is marked as not driven on yet, which also cleans up after a rewind.
	for r in range(mini(_last_row, row), _rows):
		_trail[r * 2] = across
		_trail[r * 2 + 1] = 255 if r <= row else 0
	_last_row = row
	_dirt_texture.update(_dirt_image())
	_trail_texture.update(_trail_image())
	_material.set_shader_parameter("sled_front", sim.sled_x - SledView.FRONT_OFFSET)


func _dirt_image() -> Image:
	return Image.create_from_data(Track.COLUMNS, _rows, false, Image.FORMAT_RG8, _cells)


func _trail_image() -> Image:
	return Image.create_from_data(1, _rows, false, Image.FORMAT_RG8, _trail)


## Switches sky, sun and floodlights between the afternoon pull and the evening final.
func set_dusk(dusk: bool) -> void:
	var world := get_parent().get_node("WorldEnvironment") as WorldEnvironment
	var environment := world.environment
	var sky := environment.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color("333e78") if dusk else Color("5b9be0")
	sky.sky_horizon_color = Color("b98a9e") if dusk else Color("bfdcf2")
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("2b2a33") if dusk else Color("6d7a48")
	sky.sky_curve = 0.09
	environment.ambient_light_color = Color("9a9ee0") if dusk else Color("c3d2ee")
	environment.ambient_light_energy = 0.8 if dusk else 0.45
	environment.fog_light_color = sky.sky_horizon_color
	var sun := get_parent().get_node("Sun") as DirectionalLight3D
	sun.rotation_degrees = Vector3(-24, 62, 0) if dusk else Vector3(-44, 55, 0)
	sun.light_color = Color("ffc9a0") if dusk else Color("ffe3b8")
	sun.light_energy = 0.5 if dusk else 0.78
	_material.set_shader_parameter("lamps", 1.0 if dusk else 0.0)
	for node in _dusk_only:
		node.visible = dusk
	var lamp := Art.material("lamp_white")
	lamp.set_shader_parameter("color", Color("332a1c") if dusk else Color("fff3cf"))
	lamp.set_shader_parameter("glow", Color("ffd27a") if dusk else Color.BLACK)
	var cloud := Art.material("cloud")
	cloud.set_shader_parameter("color", Color.BLACK)
	cloud.set_shader_parameter("glow", Color("6a6396") if dusk else Color("f2f6fc"))


func _spot(at: Vector3, turn := 0.0, size := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at)


func _build_wall_and_signs() -> void:
	var walls: Array[Transform3D] = []
	var z := NEAR_Z
	while z > far_z:
		walls.append(_spot(Vector3(WALL_X, 0, z)))
		z -= 3.0
	Art.scatter(self, "Wall", walls, true)

	var chalk := Shapes.paint(Color(0.93, 0.92, 0.88), 1.0)
	for feet in range(0, last_sign + 1, 50):
		var line := -feet / PullSim.FEET + SledView.FRONT_OFFSET
		if feet == 0 or (feet == 300 and last_sign == 300):
			Shapes.box(self, Vector3(WIDTH, 0.01, 0.22), Vector3(0, 0.006, line), chalk)
		var at := Vector3(WALL_X + 0.35, 0, line)
		Art.place(self, "Sign", at)
		Art.label(self, "START" if feet == 0 else str(feet), at + Vector3(0.042, 1.74, 0), PI / 2.0,
				0.27 if feet == 0 else 0.46)
	if last_sign == 300:
		Art.place(self, "Flag", Vector3(WALL_X + 0.5, 0, -300.0 / PullSim.FEET + SledView.FRONT_OFFSET - 0.9))


func _build_bleachers() -> void:
	var people: Array[Array] = [[], [], [], [], [], []]
	var stands: Array[Transform3D] = []
	# [x, z, turn]. The far side faces the camera; a few more stand behind it.
	var spots: Array[Vector3] = []
	var stand := 9.0
	while stand > far_z + 50.0:
		spots.append(Vector3(-13.0, stand, 0.0))
		stand -= 21.0
	stand = -20.0
	while stand > far_z + 50.0:
		spots.append(Vector3(20.0, stand, PI))
		stand -= 35.0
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
	while z > far_z:
		var block: Array[Transform3D] = []
		for i in 10:
			for column in 3:
				block.append(_spot(Vector3(-20.0 - column * 2.0, 0, z - i * 2.0),
						(_rng.randi() % 4) * PI / 2.0, _rng.randf_range(0.9, 1.1)))
		Art.scatter(self, "Corn", block)
		z -= 20.0
	for spot: Vector3 in [Vector3(-66, 0, -12), Vector3(-70, 0, -78), Vector3(-62, 0, -150)]:
		Art.place(self, "Barn", spot, 0.25, 1.0, false)
	for spot: Vector3 in [Vector3(-32, 0, -26), Vector3(-36, 0, 8), Vector3(-33, 0, -66), Vector3(-37, 0, -100)]:
		Art.place(self, "Tent", spot, 0.0, 1.0, false)
	var trees: Array[Transform3D] = []
	for spot: Vector2 in [Vector2(-38, 18), Vector2(-44, -2), Vector2(-40, -34), Vector2(-46, -48),
			Vector2(-39, -58), Vector2(-44, -86), Vector2(-41, -108), Vector2(-48, -122), Vector2(27, -36),
			Vector2(30, -74), Vector2(-9, far_z + 24.0), Vector2(10, far_z + 15.0), Vector2(16, 22)]:
		trees.append(_spot(Vector3(spot.x, 0, spot.y), _rng.randf() * TAU, _rng.randf_range(0.85, 1.25)))
	Art.scatter(self, "Tree", trees)
	var lines: Array[Transform3D] = []
	for i in int((60.0 - far_z) / 40.0) + 2:
		lines.append(_spot(Vector3(-105 - (i % 2) * 6, 0, 60 - i * 40), 0.0, 1.3))
		lines.append(_spot(Vector3(70 + (i % 2) * 6, 0, 60 - i * 40), PI, 1.3))
	for i in 7:
		lines.append(_spot(Vector3(-120 + i * 36, 0, far_z - 55.0 - (i % 2) * 8), PI / 2.0, 1.4))
	Art.scatter(self, "Treeline", lines)
	for z2 in range(8, int(far_z) + 50, -24):
		_dusk_only.append(Art.place(self, "Lights", Vector3(-10.6, 0, z2), 0.0, 0.56, false))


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
	while z > far_z:
		var block: Array[Transform3D] = []
		for i in 90:
			var at := Vector3(_rng.randf_range(WALL_X + 0.3, WIDTH / 2.0 + 4.0), 0.012, z - _rng.randf() * 20.0)
			block.append(_spot(at, _rng.randf() * TAU, _rng.randf_range(0.25, 0.7)))
		Art.scatter(self, "Clod", block)
		z -= 20.0
