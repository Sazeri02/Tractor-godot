class_name SledView
extends Node3D
## Draws the sled, its sliding weight box and the chain. The node sits on the ground at
## the front edge of the sled, which is where the distance is measured.

## Distance from the tractor's rear axle back to the sled's front edge with a tight chain.
const FRONT_OFFSET := 2.3
const LENGTH := 5.6
const WHEEL_RADIUS := 0.4
const HITCH := Vector3(0, 0.45, -0.18)
const LINK := 0.17

## Which lane it is in, in metres right of the middle.
var lane := 0.0
## How far to the side of the sled the tractor is, for a tractor that can steer.
var tractor_aside := 0.0

var _box: Node3D
var _wheels: Array[Node3D] = []
var _links: Array[MeshInstance3D] = []


func _ready() -> void:
	Art.place(self, "SledFrame")
	_box = Art.place(self, "SledBox")
	for side: float in [-1.0, 1.0]:
		for z: float in [4.12, 4.97]:
			_wheels.append(Art.place(self, "SledWheel", Vector3(side * 0.98, WHEEL_RADIUS, z)))
	for i in 16:
		_links.append(Art.place(self, "ChainLink"))


func show_sim(sim: PullSim) -> void:
	# The skid digs in at the front while the wheels at the back stay where they are.
	position = Vector3(lane, -sim.sled_dive, -sim.sled_x + FRONT_OFFSET)
	rotation.x = -sim.sled_dive / LENGTH
	# The box slips forward one notch at a time.
	_box.position = Vector3(0, 1.13, lerpf(3.95, 1.1, sim.box_shown()))
	for wheel in _wheels:
		wheel.rotation.x = -sim.sled_x / WHEEL_RADIUS
	_lay_chain(sim)


## Links from the sled to the tractor's drawbar, hanging low until pulled tight.
func _lay_chain(sim: PullSim) -> void:
	var pitch := sim.pitch
	var on_tractor := Vector3(0, TractorView.REAR_RADIUS, 0) + TractorView.HITCH.rotated(Vector3.RIGHT, pitch)
	var ground := sim.track.height_at(sim.tractor_x) - sim.squat
	var hook := transform.affine_inverse() * (Vector3(lane + tractor_aside, ground, -sim.tractor_x) + on_tractor)
	var sag := 0.02 if sim.chain_force > 0.0 else 0.22
	var span := HITCH.distance_to(hook)
	var count := clampi(ceili(span / LINK), 2, _links.size())
	for i in _links.size():
		var link := _links[i]
		link.visible = i < count
		if i >= count:
			continue
		var t := (i + 0.5) / count
		var here := HITCH.lerp(hook, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var u := t + 0.02
		var next := HITCH.lerp(hook, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
		var facing := Basis.looking_at(next - here)
		link.transform = Transform3D(facing * Basis(Vector3.BACK, PI / 2.0 if i % 2 else 0.0), here)
