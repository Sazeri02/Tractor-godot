"""Reworks downloaded Sketchfab models into the game's scale and parts.

    blender -b -P tools/art/import_models.py -- <folder with the unzipped tractor glTF>

Tractor: "Tractor" by le0tard, CC BY 4.0 (assets/sketchfab_credits/tractor.txt).
Writes assets/models/tractor.glb with TractorBody (origin on the rear axle) and
one object per wheel (origin at its hub). Normal maps are dropped and colour
maps shrunk to keep the browser download small."""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Metres per model unit: puts the rear tyre at 0.86 m and the wheelbase at 2.26 m.
SCALE = 0.007

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(sys.argv[-1], "scene.gltf"))
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
# Bake the file's transforms, then turn forward from +X to Blender's +Y (-Z in Godot).
for o in meshes:
    world = o.matrix_world.copy()
    o.parent = None
    o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Z") @ world)
    o.matrix_world = Matrix.Identity(4)


def centre(objects):
    points = [v.co for o in objects for v in o.data.vertices]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    return (low + high) / 2, high - low


def split_sides(obj):
    """One wheel mesh holds both sides; returns (left, right)."""
    halves = []
    for sign in (-1, 1):
        half = obj.copy()
        half.data = obj.data.copy()
        bpy.context.collection.objects.link(half)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(half.data)
        bmesh.ops.delete(bm, context="VERTS", geom=[v for v in bm.verts if v.co.x * sign < 0])
        bm.to_mesh(half.data)
        bm.free()
        halves.append(half)
    bpy.data.objects.remove(obj)
    return halves


# The picture's tractor has an open roll cage, not a roof.
for o in [o for o in meshes if o.name.startswith(("roof_", "roofbeams"))]:
    meshes.remove(o)
    bpy.data.objects.remove(o)
rear = next(o for o in meshes if o.name.startswith("backTire"))
front = next(o for o in meshes if o.name.startswith("frontTire"))
body = [o for o in meshes if o not in (rear, front)]
rear_axle = centre([rear])[0]
rear_axle.x = 0.0
wheels = dict(zip(("RearWheelL", "RearWheelR"), split_sides(rear)))
wheels.update(zip(("FrontWheelL", "FrontWheelR"), split_sides(front)))

for o in body:
    o.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation(-rear_axle))
bpy.ops.object.select_all(action="DESELECT")
for o in body:
    o.select_set(True)
bpy.context.view_layer.objects.active = body[0]
bpy.ops.object.join()
bpy.context.view_layer.objects.active.name = "TractorBody"


def roll_cage():
    """Black tubes over the seat. Coordinates are metres from the rear axle: x, forward, up."""
    paint = bpy.data.materials.new("cage")
    paint.use_nodes = True
    image = bpy.data.images.new("cage", 4, 4)
    image.pixels = [0.07, 0.07, 0.08, 1.0] * 16
    image.pack()
    node = paint.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    paint.node_tree.links.new(node.outputs["Color"], paint.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    tubes = []
    for x in (-0.5, 0.5):
        tubes += [((x * 1.1, -0.22, 0.62), (x * 0.92, -0.2, 1.92)), ((x * 0.92, -0.2, 1.92), (x * 0.92, 0.5, 1.92)),
                  ((x * 0.92, 0.5, 1.92), (x, 1.02, 0.9))]
    for forward, up in ((-0.2, 1.92), (0.5, 1.92), (-0.21, 1.35)):
        tubes.append(((-0.46, forward, up), (0.46, forward, up)))
    body = bpy.data.objects["TractorBody"]
    made = [body]
    for a, b in tubes:
        a, b = Vector(a), Vector(b)
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.05, depth=(b - a).length + 0.05,
                                            location=(a + b) / 2, rotation=(b - a).to_track_quat("Z", "Y").to_euler())
        tube = bpy.context.object
        tube.data.materials.append(paint)
        made.append(tube)
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()


roll_cage()

for name, wheel in wheels.items():
    hub, size = centre([wheel])
    wheel.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation(-hub))
    wheel.name = name
    at = (hub - rear_axle) * SCALE
    # Godot's coordinates, for the constants in tractor_view.gd.
    print("HUB", name, "x %.3f y %.3f z %.3f radius %.3f" % (at.x, at.z, -at.y, size.z * SCALE / 2))

for image in bpy.data.images:
    if image.size[0] > 512:
        image.scale(512, 512)
for material in bpy.data.materials:
    tree = material.node_tree
    for link in list(tree.links):
        if link.to_socket.name == "Normal":
            tree.links.remove(link)

bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets/models/tractor.glb"),
                          export_image_format="JPEG", export_image_quality=85)
