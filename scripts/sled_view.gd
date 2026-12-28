class_name SledView
extends Node3D
## Draws the sled, its sliding weight box and the chain. The node sits on the ground at
## the front edge of the sled, which is where the distance is measured.

## Distance from the tractor's rear axle back to the sled's front edge with a tight chain.
const FRONT_OFFSET := 2.6
const LENGTH := 8.5

var _box: Node3D
var _wheels: Array[Node3D] = []
var _chain: MeshInstance3D


func _ready() -> void:
	var yellow := Shapes.paint(Color(0.85, 0.62, 0.12), 0.5)
	var steel := Shapes.paint(Color(0.36, 0.37, 0.4), 0.5)
	var weight := Shapes.paint(Color(0.2, 0.27, 0.38), 0.6)
	var rubber := Shapes.paint(Color(0.08, 0.08, 0.08), 0.95)
	# Skid at the front, which carries more and more of the load.
	Shapes.box(self, Vector3(2.3, 0.1, 2.8), Vector3(0, 0.06, 1.5), steel)
	var lip := Shapes.box(self, Vector3(2.3, 0.1, 0.5), Vector3(0, 0.17, 0.0), steel)
	lip.rotation.x = 0.5
	for side: float in [-1.0, 1.0]:
		var rail := Shapes.box(self, Vector3(0.16, 0.26, LENGTH), Vector3(side * 0.85, 0.85, LENGTH / 2.0 + 0.2), yellow)
		rail.rotation.x = 0.04
		Shapes.box(self, Vector3(0.14, 0.75, 0.14), Vector3(side * 0.85, 0.45, 0.7), yellow)
		Shapes.box(self, Vector3(0.14, 0.75, 0.14), Vector3(side * 0.85, 0.45, 2.5), yellow)
		for z: float in [LENGTH - 1.5, LENGTH - 0.4]:
			var hub := Node3D.new()
			hub.position = Vector3(side * 1.15, 0.48, z)
			add_child(hub)
			Shapes.wheel(hub, 0.48, 0.3, Vector3.ZERO, rubber)
			Shapes.box(hub, Vector3(0.34, 0.5, 0.12), Vector3.ZERO, steel)
			_wheels.append(hub)
	_box = Node3D.new()
	add_child(_box)
	Shapes.box(_box, Vector3(1.9, 1.0, 1.7), Vector3(0, 0.62, 0), weight)
	for x: float in [-0.6, 0.0, 0.6]:
		Shapes.box(_box, Vector3(0.12, 1.06, 1.76), Vector3(x, 0.62, 0), yellow)
	_chain = Shapes.box(self, Vector3(0.07, 0.07, 1.0), Vector3.ZERO, steel)


func show_sim(sim: PullSim) -> void:
	position.z = -sim.sled_x + FRONT_OFFSET
	_box.position = Vector3(0, 0.96 - 0.03 * (1.0 - sim.box_progress()), lerpf(LENGTH - 0.9, 1.1, sim.box_progress()))
	for wheel in _wheels:
		wheel.rotation.x = -sim.sled_x / 0.48
	# The chain hangs low until it is pulled tight.
	var from := Vector3(0, 0.22, 0)
	var hook_height := maxf(0.52 - 0.75 * sin(sim.pitch), 0.12)
	var to := Vector3(0, hook_height, -sim.tractor_x + 0.75 - position.z)
	if sim.chain_force <= 0.0:
		to.y -= 0.12
	_chain.position = (from + to) / 2.0
	_chain.scale.z = from.distance_to(to)
	_chain.rotation.x = atan2(to.y - from.y, from.z - to.z)
