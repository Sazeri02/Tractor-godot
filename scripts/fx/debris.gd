class_name Debris
extends Node3D
## Loose pieces that fly, tumble, bounce and settle: bent metal, clods, coins, confetti.
## Purely for show. Old pieces are dropped once there are too many.

const LIMIT := 140

var _pieces: Array[Dictionary] = []


## Hands a node over to be thrown. It must already be inside this one.
func toss(node: Node3D, speed: Vector3, seconds := 4.0, gravity := 14.0, bounce := 0.35) -> void:
	_pieces.append({"node": node, "speed": speed, "left": seconds, "gravity": gravity, "bounce": bounce,
			"spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})
	while _pieces.size() > LIMIT:
		(_pieces.pop_front().node as Node3D).queue_free()


## `count` copies of a mesh thrown out from one spot.
func spray(mesh: Mesh, material: Material, at: Vector3, count: int, speed: float, size := 1.0, seconds := 2.5,
		gravity := 14.0, bounce := 0.35) -> void:
	for i in count:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.position = at + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.2), randf_range(-0.3, 0.3))
		node.scale = Vector3.ONE * size * randf_range(0.6, 1.4)
		node.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var way := Vector3(randf_range(-1, 1), randf_range(0.5, 1.6), randf_range(-1, 1))
		toss(node, way * speed * randf_range(0.5, 1.0), seconds * randf_range(0.7, 1.2), gravity, bounce)


func clear() -> void:
	for piece in _pieces:
		(piece.node as Node3D).queue_free()
	_pieces.clear()


func _process(delta: float) -> void:
	var still: Array[Dictionary] = []
	for piece in _pieces:
		var node := piece.node as Node3D
		piece.left -= delta
		if piece.left <= 0.0:
			node.queue_free()
			continue
		var speed: Vector3 = piece.speed
		speed.y -= piece.gravity * delta
		node.position += speed * delta
		if node.position.y < 0.08 and speed.y < 0.0:
			node.position.y = 0.08
			speed = Vector3(speed.x * 0.55, -speed.y * piece.bounce, speed.z * 0.55)
			piece.spin *= 0.5
		piece.speed = speed
		node.rotation += (piece.spin as Vector3) * delta
		still.append(piece)
	_pieces = still
