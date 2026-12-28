class_name TrackView
extends Node3D
## Draws the dirt strip, the distance lines and a simple county fair around it.

const WIDTH := 9.0

var _material := ShaderMaterial.new()
var _image: Image
var _texture: ImageTexture


func _ready() -> void:
	_material.shader = preload("res://shaders/dirt.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(WIDTH, 150)
	var strip := MeshInstance3D.new()
	strip.mesh = plane
	strip.material_override = _material
	strip.position = Vector3(0, 0, -55)
	add_child(strip)

	var grass := PlaneMesh.new()
	grass.size = Vector2(400, 500)
	var field := MeshInstance3D.new()
	field.mesh = grass
	field.material_override = Shapes.paint(Color(0.33, 0.42, 0.2), 1.0)
	field.position = Vector3(0, -0.04, -55)
	add_child(field)
	_build_lines()
	_build_fair()


## Call once when a run starts.
func use_track(track: Track) -> void:
	_image = Image.create_empty(track.quality.size(), 1, false, Image.FORMAT_RG8)
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("data", _texture)
	_material.set_shader_parameter("data_start", Track.START)
	_material.set_shader_parameter("data_length", Track.LENGTH)
	_material.set_shader_parameter("sled_start", -SledView.FRONT_OFFSET)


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


func _build_lines() -> void:
	var chalk := Shapes.paint(Color(0.93, 0.92, 0.88), 1.0)
	var gold := Shapes.paint(Color(0.95, 0.72, 0.15), 0.8)
	for feet in range(0, 301, 50):
		var z := -feet / PullSim.FEET + SledView.FRONT_OFFSET
		var material := gold if feet == 300 else chalk
		Shapes.box(self, Vector3(WIDTH, 0.01, 0.3 if feet == 300 else 0.12), Vector3(0, 0.006, z), material)
		# Boards stand on the left, out of the camera's way. Only the finish has a pair.
		for side: float in ([-1.0, 1.0] if feet == 300 else [-1.0]):
			var x := side * (WIDTH / 2.0 + 0.9)
			Shapes.post(self, 0.05, 1.5, Vector3(x, 0.75, z), chalk)
			var sign_board := Shapes.box(self, Vector3(1.5, 0.75, 0.08), Vector3(x, 1.75, z), material)
			var text := Label3D.new()
			text.text = "START" if feet == 0 else ("FULL PULL" if feet == 300 else str(feet))
			text.font_size = 60 if feet in [0, 300] else 110
			text.pixel_size = 0.0045
			text.modulate = Color(0.12, 0.1, 0.09)
			text.outline_size = 0
			text.position.z = 0.05
			sign_board.add_child(text)


func _build_fair() -> void:
	var fence := Shapes.paint(Color(0.82, 0.8, 0.75))
	var bench := Shapes.paint(Color(0.55, 0.56, 0.58))
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH / 2.0 + 2.6)
		for rail: float in [0.5, 0.95]:
			Shapes.box(self, Vector3(0.06, 0.1, 130), Vector3(x, rail, -45), fence)
		for i in 33:
			Shapes.box(self, Vector3(0.12, 1.1, 0.12), Vector3(x, 0.55, 20 - i * 4.0), fence)
	# Grandstand on the left, where the default camera looks.
	for row in 6:
		Shapes.box(self, Vector3(1.0, 0.45 * (row + 1), 60),
				Vector3(-11.0 - row, 0.225 * (row + 1), -48), bench)
	_build_crowd()
	var tent_colors: Array[Color] = [Color(0.8, 0.25, 0.2), Color(0.9, 0.85, 0.75), Color(0.25, 0.45, 0.6)]
	for i in 5:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.1
		cone.bottom_radius = 4.0
		cone.height = 2.2
		cone.radial_segments = 8
		var tent := MeshInstance3D.new()
		tent.mesh = cone
		tent.material_override = Shapes.paint(tent_colors[i % 3])
		tent.position = Vector3(20 + (i % 2) * 5, 3.6, 5 - i * 24)
		add_child(tent)
		Shapes.box(self, Vector3(5, 2.5, 5), tent.position + Vector3(0, -2.35, 0), fence)
	for i in 5:
		for x: float in [-19.0, 14.0]:
			Shapes.post(self, 0.12, 11, Vector3(x, 5.5, 8 - i * 30), bench)
			Shapes.box(self, Vector3(1.6, 0.7, 0.25), Vector3(x, 11, 8 - i * 30), fence)


func _build_crowd() -> void:
	var person := BoxMesh.new()
	person.size = Vector3(0.35, 0.75, 0.42)
	var material := Shapes.paint(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	person.material = material
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_colors = true
	crowd.mesh = person
	crowd.instance_count = 420
	# A fixed seed keeps the scenery the same every time. It never touches the physics.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in crowd.instance_count:
		var row := i % 6
		var at := Vector3(-11.1 - row, 0.45 * (row + 1) + 0.37, -19.0 - rng.randf() * 58.0)
		crowd.set_instance_transform(i, Transform3D(Basis(), at))
		crowd.set_instance_color(i, Color.from_hsv(rng.randf(), 0.45, rng.randf_range(0.35, 0.85)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = crowd
	add_child(node)
