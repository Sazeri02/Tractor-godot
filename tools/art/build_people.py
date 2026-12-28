"""Builds the driver, the seated crowd and the flagman into assets/models/people.glb.

    blender -b --python tools/art/build_people.py

Each figure is grown from tapered limbs, melted together per colour and cut down to clean
facets, so people look like they come from the same hand as the tractor. Coordinates are
Godot's: x right, y up, -z forward. Colours are applied in Godot by material name."""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MATS = {}


def mat(name):
    if name not in MATS:
        MATS[name] = bpy.data.materials.new(name)
    return MATS[name]


def V(p):
    return Vector((p[0], -p[2], p[1]))


def ball(bm, at, radius):
    made = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=radius)
    bmesh.ops.translate(bm, verts=made["verts"], vec=V(at))
    return made["verts"]


def limb(bm, a, ra, b, rb):
    """A rounded, tapering piece from a to b."""
    piece = bmesh.new()
    ball(piece, a, ra)
    ball(piece, b, rb)
    bmesh.ops.convex_hull(piece, input=piece.verts[:])
    me = bpy.data.meshes.new("t")
    piece.to_mesh(me)
    piece.free()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def shape(name, material, limbs, faces, voxel=0.022):
    """One colour of one figure."""
    bm = bmesh.new()
    for item in limbs:
        limb(bm, *item)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(material))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    remesh = ob.modifiers.new("remesh", "REMESH")
    remesh.mode, remesh.voxel_size = "VOXEL", voxel
    bpy.ops.object.modifier_apply(modifier="remesh")
    less = ob.modifiers.new("less", "DECIMATE")
    less.ratio = min(1.0, faces / max(1, len(ob.data.polygons) * 2))
    bpy.ops.object.modifier_apply(modifier="less")
    ob.data.materials.clear()
    ob.data.materials.append(mat(material))
    for p in ob.data.polygons:
        p.use_smooth = False
    ob.select_set(False)
    return ob


def join(name, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = name
    ob.select_set(False)
    return ob


def m(p, s):
    """Mirrors a point to side s."""
    return (p[0] * s, p[1], p[2])


def figure(name, pose, shirt, legs, hat, detail=1.0):
    """pose holds the joints of the right side; the left mirrors it unless given."""
    made = []
    hip, chest, neck, head = pose["hip"], pose["chest"], pose["neck"], pose["head"]
    torso = [((-0.07, hip[1] + 0.02, hip[2]), 0.12, (0.07, hip[1] + 0.02, hip[2]), 0.12),
             (hip, 0.15, chest, 0.17),
             ((-0.14, chest[1] + 0.04, chest[2]), 0.11, (0.14, chest[1] + 0.04, chest[2]), 0.11),
             (chest, 0.14, neck, 0.08)]
    arms, hands, thighs, shoes = [], [], [], []
    for s in (-1, 1):
        sh, el, ha = (m(pose[k], s) for k in ("shoulder", "elbow", "hand"))
        kn, fo = (m(pose[k], s) for k in ("knee", "foot"))
        arms += [(sh, 0.085, el, 0.062), (el, 0.062, ha, 0.042)]
        hands += [(ha, 0.052, (ha[0], ha[1] - 0.015, ha[2] - 0.055), 0.04)]
        thighs += [(m(hip, 1) if s == 0 else (0.09 * s, hip[1], hip[2]), 0.11, kn, 0.078), (kn, 0.078, fo, 0.056)]
        shoes += [((fo[0], fo[1] - 0.03, fo[2] + 0.03), 0.065, (fo[0], fo[1] - 0.045, fo[2] - 0.13), 0.052)]
    made.append(shape("torso", shirt, torso + arms, int(520 * detail)))
    made.append(shape("legs", legs, thighs, int(300 * detail)))
    made.append(shape("shoes", "black", shoes, int(100 * detail), 0.016))
    made.append(shape("hands", pose.get("glove", "skin"), hands, int(90 * detail), 0.012))
    h = head
    if hat == "helmet":
        made.append(shape("helmet", "helmet", [(h, 0.165, (h[0], h[1] - 0.02, h[2] + 0.03), 0.16),
                                              ((h[0], h[1] - 0.09, h[2] - 0.08), 0.085, (h[0], h[1] - 0.09, h[2]), 0.1)], 420, 0.014))
        made.append(shape("visor", "visor", [((-0.09, h[1] + 0.005, h[2] - 0.13), 0.052, (0.09, h[1] + 0.005, h[2] - 0.13), 0.052)], 80, 0.012))
    else:
        made.append(shape("head", "skin", [(h, 0.11, (h[0], h[1] - 0.05, h[2] - 0.02), 0.085),
                                           (neck, 0.055, (h[0], h[1] - 0.06, h[2]), 0.055)], int(220 * detail), 0.016))
        brim = 0.19 if hat == "hat_straw" else 0.075
        cap = [((h[0], h[1] + 0.055, h[2] + 0.01), 0.108, (h[0], h[1] + 0.085, h[2] + 0.01), 0.09)]
        if hat == "hat_straw":
            for i in range(10):
                t = math.tau * i / 10
                cap.append(((h[0], h[1] + 0.06, h[2]), 0.03, (h[0] + brim * math.cos(t), h[1] + 0.05, h[2] + brim * math.sin(t)), 0.018))
        else:
            cap.append(((-0.05, h[1] + 0.065, h[2] - 0.13), 0.022, (0.05, h[1] + 0.065, h[2] - 0.13), 0.022))
        made.append(shape("hat", hat, cap, int(180 * detail), 0.012))
    return join(name, made)


# The driver, in the tractor's own space (origin on the rear axle).
figure("Driver", {"hip": (0, 0.8, -0.26), "chest": (0, 1.17, -0.3), "neck": (0, 1.37, -0.32), "head": (0, 1.53, -0.34),
                  "shoulder": (0.23, 1.25, -0.3), "elbow": (0.31, 1.01, -0.55), "hand": (0.17, 1.02, -0.9),
                  "knee": (0.2, 0.83, -0.72), "foot": (0.22, 0.42, -0.9), "glove": "glove"}, "suit", "suit", "helmet", 1.6)


def turned(name):
    """Turns a figure built facing -Z to face +X, as the bleachers want."""
    ob = bpy.data.objects[name]
    ob.data.transform(Matrix.Rotation(-math.pi / 2, 4, "Z"))


# Seated spectators: hips at the origin, on the bench.
SIT = {"hip": (0, 0.1, 0.0), "chest": (0, 0.45, -0.02), "neck": (0, 0.62, -0.04), "head": (0, 0.76, -0.05),
       "shoulder": (0.2, 0.52, -0.02), "elbow": (0.24, 0.27, -0.1), "hand": (0.1, 0.22, -0.32),
       "knee": (0.13, 0.13, -0.38), "foot": (0.14, -0.32, -0.42)}
UP = dict(SIT, elbow=(0.36, 0.72, -0.08), hand=(0.3, 0.98, -0.12))
LEAN = dict(SIT, chest=(0, 0.42, -0.12), neck=(0, 0.57, -0.19), head=(0, 0.69, -0.23), shoulder=(0.2, 0.48, -0.13),
            elbow=(0.2, 0.2, -0.3), hand=(0.06, 0.36, -0.42))
for i, (pose, shirt, legs, hat) in enumerate([
        (SIT, "shirt_blue", "jeans", "cap_red"), (LEAN, "shirt_orange", "jeans", "cap_blue"),
        (SIT, "shirt_red", "bench_dark", "hat_straw"), (UP, "shirt_green", "jeans", "cap_green"),
        (LEAN, "shirt_grey", "jeans", "hat_straw"), (SIT, "shirt_yellow", "bench_dark", "cap_blue")]):
    figure("Person%d" % i, pose, shirt, legs, hat, 0.45)
    turned("Person%d" % i)

# The flagman stands facing -Z; the right arm and its flag are a separate piece that lifts.
STAND = {"hip": (0, 0.92, 0), "chest": (0, 1.27, 0), "neck": (0, 1.46, 0), "head": (0, 1.61, 0),
         "shoulder": (0.22, 1.36, 0), "elbow": (0.3, 1.09, 0.01), "hand": (0.31, 0.84, -0.04),
         "knee": (0.13, 0.5, 0), "foot": (0.15, 0.08, 0)}
body = figure("FlagmanBody", STAND, "shirt_grey", "jeans", "hat_straw", 1.0)
# Take the right arm off the standing figure and build it again as its own piece.
bm = bmesh.new()
bm.from_mesh(body.data)
slot = [s.name for s in body.data.materials]
gone = [f for f in bm.faces if slot[f.material_index] in ("shirt_grey", "skin") and f.calc_center_median().x > 0.215
        and f.calc_center_median().z < 1.33]
bmesh.ops.delete(bm, geom=gone, context="FACES")
bm.to_mesh(body.data)
bm.free()
# The arm hangs from the shoulder at its own origin.
join("FlagArm", [shape("sleeve", "shirt_grey", [((0, 0, 0), 0.085, (0.07, -0.27, 0.0), 0.062), ((0.07, -0.27, 0.0), 0.062, (0.09, -0.5, -0.04), 0.042)], 160),
                 shape("fist", "skin", [((0.09, -0.52, -0.05), 0.052, (0.09, -0.55, -0.08), 0.042)], 60, 0.012),
                 shape("stick", "wood", [((0.09, -0.45, -0.05), 0.018, (0.09, -1.15, -0.05), 0.018)], 40, 0.008)])

bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets/models/people.glb"))
