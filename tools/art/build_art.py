"""Builds every model in the game into assets/models/art.glb.

    blender -b --python tools/art/build_art.py

All coordinates below are Godot's: x right, y up, -z forward. Each asset is one
object at its own origin. Colours and wear are applied in Godot (scripts/art.gd)
by material name, so only the names matter here.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(17)
MATS = {}
parts = []


def mat(name):
    if name not in MATS:
        MATS[name] = bpy.data.materials.new(name)
    return MATS[name]


def V(x, y, z):
    """Godot coordinates to Blender's."""
    return Vector((x, -z, y))


def mesh_object(bm, material, bevel=0.0):
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("part")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(material))
    ob = bpy.data.objects.new("part", me)
    bpy.context.scene.collection.objects.link(ob)
    parts.append(ob)
    return ob


def hull(points, material, bevel=0.0):
    bm = bmesh.new()
    verts = [bm.verts.new(V(*p)) for p in points]
    res = bmesh.ops.convex_hull(bm, input=verts)
    bmesh.ops.delete(bm, geom=res["geom_interior"], context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts[:], edges=bm.edges[:])
    return mesh_object(bm, material, bevel)


def box(material, size, at, bevel=0.0, rx=0.0):
    sx, sy, sz = (s / 2 for s in size)
    rot = Matrix.Rotation(rx, 3, "X")
    pts = []
    for dx in (-sx, sx):
        for dy in (-sy, sy):
            for dz in (-sz, sz):
                p = rot @ Vector((dx, dy, dz))
                pts.append((at[0] + p.x, at[1] + p.y, at[2] + p.z))
    return hull(pts, material, bevel)


def side(material, x0, x1, outline, bevel=0.0):
    """A convex (z, y) outline seen from the side, stretched from x0 to x1."""
    return hull([(x, y, z) for x in (x0, x1) for z, y in outline], material, bevel)


def beam(material, a, b, w, h=None, bevel=0.0):
    h = h or w
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
    r = d.cross(up).normalized()
    u = r.cross(d)
    pts = [tuple(p + r * sx * w / 2 + u * sy * h / 2) for p in (a, b) for sx in (-1, 1) for sy in (-1, 1)]
    return hull(pts, material, bevel)


def cyl(material, radius, a, b, sides=12, radius2=None, bevel=0.0):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((0, 0, 1))
    r = d.cross(up).normalized()
    u = r.cross(d)
    pts = []
    for p, rad in ((a, radius), (b, radius if radius2 is None else radius2)):
        for i in range(sides):
            t = math.tau * (i + 0.5) / sides
            pts.append(tuple(p + (r * math.cos(t) + u * math.sin(t)) * rad))
    return hull(pts, material, bevel)


def blob(material, radius, at, detail=1, squash=1.0, jitter=0.12):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=radius)
    for v in bm.verts:
        v.co *= 1.0 + random.uniform(-jitter, jitter)
        v.co.z *= squash
        v.co += V(*at)
    return mesh_object(bm, material)


def torus(material, major, minor, at, axis, major_sides=24, minor_sides=6, stretch=1.0):
    """axis is 0 for x, 1 for y. stretch lengthens it along z (for chain links)."""
    bm = bmesh.new()
    rings = []
    for i in range(major_sides):
        t = math.tau * i / major_sides
        ring = []
        for j in range(minor_sides):
            s = math.tau * j / minor_sides
            rad = major + minor * math.cos(s)
            u, v, w = rad * math.cos(t), rad * math.sin(t), minor * math.sin(s)
            p = (w, u, v * stretch) if axis == 0 else (u, w, v * stretch)
            ring.append(bm.verts.new(V(p[0] + at[0], p[1] + at[1], p[2] + at[2])))
        rings.append(ring)
    for i in range(major_sides):
        a, b = rings[i], rings[(i + 1) % major_sides]
        for j in range(minor_sides):
            k = (j + 1) % minor_sides
            bm.faces.new((a[j], b[j], b[k], a[k]))
    return mesh_object(bm, material)


def finish(name):
    """Joins the parts made since the last call into one object."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    parts.clear()
    return ob


# ---------------------------------------------------------------- tractor body
# Origin: the rear axle. The hood runs forward to z = -2.85.
def tractor_body():
    # Chassis, gearbox and engine.
    box("red_dark", (0.46, 0.34, 2.5), (0, 0.06, -1.25), 0.03)
    box("iron", (0.6, 0.34, 0.9), (0, 0.16, -1.35), 0.04)
    for x in (-0.33, 0.33):
        cyl("iron", 0.09, (x, 0.2, -1.05), (x, 0.2, -1.75), 8)
        for z in (-1.15, -1.38, -1.61):
            box("metal", (0.05, 0.16, 0.09), (x * 1.08, 0.2, z), 0.012)
    cyl("iron", 0.12, (-0.72, 0, 0), (0.72, 0, 0), 10)
    # Hood.
    side("red", -0.36, 0.36, [(-0.9, 0.33), (-2.8, 0.36), (-2.86, 0.45), (-2.86, 0.98), (-0.9, 1.08)], 0.045)
    side("cream", -0.375, 0.375, [(-0.9, 1.08), (-2.86, 0.98), (-2.86, 1.08), (-0.9, 1.18)], 0.03)
    side("red", -0.3, 0.3, [(-0.92, 1.18), (-2.8, 1.085), (-2.8, 1.12), (-0.92, 1.22)], 0.02)
    # Grille.
    box("iron", (0.6, 0.56, 0.08), (0, 0.68, -2.88), 0.015)
    for i in range(6):
        box("metal", (0.62, 0.045, 0.06), (0, 0.46 + i * 0.09, -2.93), 0.012)
    for x in (-0.375, 0.375):
        for i in range(5):
            box("metal", (0.035, 0.045, 0.34), (x, 0.52 + i * 0.09, -2.64), 0.01)
        # Number plate.
        box("plate", (0.025, 0.46, 0.5), (x, 0.73, -1.62), 0.012)
    # Front weights and their carrier.
    box("red_dark", (0.5, 0.18, 0.3), (0, 0.22, -2.85), 0.03)
    for x in (-0.25, 0, 0.25):
        box("metal", (0.22, 0.44, 0.34), (x, 0.24, -3.14), 0.04)
    # Exhaust.
    cyl("iron", 0.085, (0.12, 1.1, -1.42), (0.12, 1.34, -1.42), 10)
    cyl("black", 0.066, (0.12, 1.3, -1.42), (0.12, 1.98, -1.42), 10)
    cyl("iron", 0.074, (0.12, 1.94, -1.42), (0.12, 2.0, -1.42), 10)
    # Front axle.
    box("red_dark", (0.16, 0.5, 0.2), (0, -0.12, -2.4), 0.025)
    cyl("iron", 0.06, (-0.58, -0.42, -2.4), (0.58, -0.42, -2.4), 8)
    # Operator deck, seat and dashboard.
    box("red_dark", (1.0, 0.08, 0.95), (0, 0.3, -0.3), 0.02)
    side("red", -0.34, 0.34, [(-0.92, 0.36), (-0.7, 0.36), (-0.78, 1.02), (-0.92, 1.1)], 0.04)
    box("iron", (0.5, 0.1, 0.46), (0, 0.66, 0.02), 0.035)
    box("iron", (0.2, 0.32, 0.2), (0, 0.46, 0.02), 0.02)
    box("iron", (0.5, 0.6, 0.11), (0, 0.98, 0.29), 0.045, 0.13)
    cyl("black", 0.028, (0, 0.85, -0.76), (0, 1.14, -0.56), 6)
    wheel_at, tilt = Vector((0, 1.16, -0.54)), 0.95
    u = Vector((1, 0, 0))
    v = Vector((0, math.cos(tilt), -math.sin(tilt)))
    ring = [wheel_at + (u * math.cos(math.tau * i / 12) + v * math.sin(math.tau * i / 12)) * 0.2 for i in range(12)]
    for i in range(12):
        beam("black", ring[i], ring[(i + 1) % 12], 0.042, bevel=0.008)
        if i % 4 == 0:
            beam("black", ring[i], wheel_at, 0.025)
    # Fenders over the rear wheels, steps and tail lights.
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.47, s * 1.04))
        side("red", x0, x1, [(-0.42, 0.9), (0.4, 0.9), (0.34, 0.99), (-0.36, 0.99)], 0.03)
        side("red", x0, x1, [(0.34, 0.99), (0.4, 0.9), (0.86, 0.5), (0.96, 0.57)], 0.03)
        side("red", x0, x1, [(-0.36, 0.99), (-0.42, 0.9), (-0.82, 0.52), (-0.92, 0.6)], 0.03)
        x0, x1 = sorted((s * 0.47, s * 0.55))
        side("red", x0, x1, [(-0.82, 0.5), (0.86, 0.5), (0.36, 0.95), (-0.38, 0.95)], 0.02)
        box("lamp_red", (0.14, 0.09, 0.05), (s * 0.78, 0.72, 0.78), 0.015)
        box("lamp_amber", (0.1, 0.08, 0.05), (s * 0.78, 0.7, -0.77), 0.012)
        box("red_dark", (0.24, 0.05, 0.34), (s * 0.52, -0.05, -0.78), 0.012)
        box("red_dark", (0.2, 0.05, 0.3), (s * 0.54, -0.32, -0.78), 0.012)
        beam("red_dark", (s * 0.45, 0.3, -0.78), (s * 0.55, -0.34, -0.78), 0.04, 0.08)
        # Roll cage.
        rear_low, rear_top = (s * 0.5, 0.3, 0.42), (s * 0.44, 1.88, 0.3)
        front_top, front_low = (s * 0.44, 1.88, -0.42), (s * 0.5, 0.95, -0.82)
        cyl("black", 0.055, rear_low, rear_top, 8)
        cyl("black", 0.055, rear_top, front_top, 8)
        cyl("black", 0.055, front_top, front_low, 8)
        for p in (rear_top, front_top):
            blob("black", 0.066, p, 1, jitter=0.0)
    for y, z in ((1.88, 0.3), (1.88, -0.42), (1.3, 0.35)):
        cyl("black", 0.045, (-0.45, y, z), (0.45, y, z), 8)
    # Drawbar.
    box("iron", (0.16, 0.08, 0.75), (0, -0.22, 0.42), 0.015)
    box("metal", (0.24, 0.16, 0.12), (0, -0.22, 0.8), 0.025)
    finish("TractorBody")


def driver():
    for s in (-1, 1):
        beam("suit", (s * 0.13, 0.76, 0.06), (s * 0.17, 0.82, -0.36), 0.17, 0.17, 0.045)
        beam("suit", (s * 0.17, 0.82, -0.36), (s * 0.19, 0.4, -0.55), 0.14, 0.14, 0.035)
        box("black", (0.14, 0.1, 0.26), (s * 0.19, 0.38, -0.62), 0.03)
        beam("suit", (s * 0.24, 1.27, 0.08), (s * 0.3, 1.04, -0.16), 0.13, 0.13, 0.035)
        beam("suit", (s * 0.3, 1.04, -0.16), (s * 0.17, 1.17, -0.46), 0.11, 0.11, 0.03)
        blob("glove", 0.072, (s * 0.165, 1.18, -0.49), 1, jitter=0.05)
    hull([(x * w, y, z + dz) for x in (-1, 1) for y, w, z in ((0.7, 0.19, 0.08), (1.34, 0.25, 0.06))
          for dz in (-0.14, 0.14)], "suit", 0.06)
    cyl("glove", 0.065, (0, 1.3, 0.04), (0, 1.42, 0.02), 8)
    blob("helmet", 0.21, (0, 1.57, -0.01), 2, jitter=0.0)
    # Visor.
    hull([(x, y, z) for x, z in ((-0.17, -0.13), (-0.09, -0.212), (0.09, -0.212), (0.17, -0.13))
          for y in (1.54, 1.65)] + [(0, 1.56, -0.05), (0, 1.62, -0.05)], "visor")
    finish("Driver")


# ---------------------------------------------------------------- wheels
def rim(radius, width, name_sides=16):
    for s in (-1, 1):
        face = s * width / 2
        torus("cream", radius * 0.86, radius * 0.12, (face * 0.82, 0, 0), 0, name_sides, 6)
        cyl("cream", radius * 0.84, (face * 0.45, 0, 0), (face * 0.62, 0, 0), name_sides)
        cyl("cream", radius * 0.4, (face * 0.6, 0, 0), (face * 0.82, 0, 0), 12, radius * 0.3)
        cyl("metal", radius * 0.14, (face * 0.8, 0, 0), (face * 1.02, 0, 0), 8)
        for i in range(8):
            t = math.tau * i / 8
            cyl("iron", radius * 0.045, (face * 0.82, math.cos(t) * radius * 0.25, math.sin(t) * radius * 0.25),
                (face * 0.88, math.cos(t) * radius * 0.25, math.sin(t) * radius * 0.25), 6)


def tyre(radius, inner, width, sides):
    bm = bmesh.new()
    w = width / 2
    profile = [(-w * 0.82, inner), (-w, inner + (radius - inner) * 0.55), (-w * 0.8, radius),
               (w * 0.8, radius), (w, inner + (radius - inner) * 0.55), (w * 0.82, inner)]
    rings = []
    for i in range(sides):
        t = math.tau * i / sides
        rings.append([bm.verts.new(V(x, r * math.cos(t), r * math.sin(t))) for x, r in profile])
    for i in range(sides):
        a, b = rings[i], rings[(i + 1) % sides]
        for j in range(len(profile)):
            k = (j + 1) % len(profile)
            bm.faces.new((a[j], b[j], b[k], a[k]))
    mesh_object(bm, "rubber")


def rear_wheel():
    R, W = 0.8, 0.52
    tyre(R - 0.075, 0.46, W, 20)
    # Chevron lugs.
    n = 16
    for i in range(n):
        for s in (-1, 1):
            t0 = math.tau * (i + (0.5 if s > 0 else 0.0)) / n
            t1 = t0 - math.tau * 0.75 / n
            pts = []
            for x, t in ((s * 0.0, t0), (s * (W / 2 + 0.01), t1)):
                for r in (R - 0.11, R):
                    for dt in (-0.055, 0.055):
                        pts.append((x, r * math.cos(t + dt * (1 if r < R else 0.7)), r * math.sin(t + dt * (1 if r < R else 0.7))))
            hull(pts, "rubber")
    rim(0.47, W * 0.9)
    finish("RearWheel")


def front_wheel():
    tyre(0.38, 0.24, 0.24, 18)
    for x in (-0.055, 0.055):
        torus("rubber", 0.372, 0.016, (x, 0, 0), 0, 18, 4)
    rim(0.25, 0.22, 14)
    finish("FrontWheel")


# ---------------------------------------------------------------- sled
# Origin: on the ground at the front edge. It runs back to z = 5.6.
def sled():
    side("steel", -0.92, 0.92, [(0.0, 0.14), (0.3, 0.0), (1.25, 0.0), (1.25, 0.14)], 0.02)
    for s in (-1, 1):
        x = s * 0.8
        box("yellow", (0.17, 0.2, 3.3), (x, 0.3, 2.1), 0.025)
        box("yellow", (0.18, 0.22, 4.75), (x, 0.93, 2.55), 0.03)
        box("steel", (0.1, 0.09, 4.6), (s * 0.62, 1.085, 2.5), 0.015)
        for z in (0.42, 1.45, 2.4, 3.3):
            box("yellow", (0.13, 0.5, 0.13), (x, 0.62, z), 0.015)
        beam("yellow", (x, 0.3, 0.55), (x, 0.9, 1.35), 0.11, 0.14, 0.015)
        beam("yellow", (x, 0.3, 3.3), (x, 0.9, 2.55), 0.11, 0.14, 0.015)
        # Front nose.
        side("yellow", x - 0.09, x + 0.09, [(0.02, 0.2), (0.48, 0.2), (0.42, 1.2), (0.16, 1.2)], 0.025)
        # Fender over the two wheels.
        x0, x1 = sorted((s * 0.78, s * 1.14))
        side("yellow", x0, x1, [(3.55, 0.62), (3.85, 0.62), (4.02, 0.88), (3.82, 0.92)], 0.015)
        side("yellow", x0, x1, [(3.82, 0.92), (4.02, 0.84), (5.2, 0.84), (5.35, 0.92)], 0.015)
        side("yellow", x0, x1, [(5.2, 0.84), (5.35, 0.92), (5.62, 0.62), (5.4, 0.58)], 0.015)
        box("lamp_red", (0.24, 0.14, 0.06), (s * 0.62, 1.55, 5.62), 0.02)
        box("black", (0.3, 0.2, 0.04), (s * 0.62, 1.55, 5.6), 0.015)
    for z in (0.3, 1.45, 3.3, 4.55):
        box("yellow", (1.6, 0.15, 0.15), (0, 0.3 if z < 4 else 0.62, z), 0.02)
    box("yellow", (1.6, 0.24, 0.2), (0, 0.93, 0.28), 0.025)
    # Tail housing.
    side("yellow", -0.86, 0.86, [(4.85, 0.6), (5.5, 0.6), (5.6, 1.72), (5.1, 1.72), (4.85, 1.1)], 0.05)
    # Tow hitch.
    box("yellow", (0.34, 0.22, 0.22), (0, 0.45, 0.02), 0.03)
    box("metal", (0.14, 0.12, 0.14), (0, 0.45, -0.12), 0.02)
    finish("SledFrame")
    box("yellow", (1.62, 0.7, 1.6), (0, 0.42, 0), 0.05)
    box("yellow", (1.7, 0.08, 1.68), (0, 0.8, 0), 0.02)
    box("yellow", (0.5, 0.07, 0.6), (0, 0.86, 0.2), 0.015)
    for s in (-1, 1):
        for z in (-0.55, 0.55):
            box("steel", (0.1, 0.24, 0.16), (s * 0.66, 0.04, z), 0.015)
        for y in (0.2, 0.66):
            for z in (-0.66, 0.66):
                box("steel", (0.03, 0.06, 0.06), (s * 0.82, y, z), 0.008)
    finish("SledBox")
    tyre(0.4, 0.25, 0.3, 16)
    rim(0.26, 0.28, 14)
    finish("SledWheel")
    torus("chain", 0.075, 0.024, (0, 0, 0), 0, 10, 5, stretch=1.45)
    finish("ChainLink")


def clods():
    blob("clod", 0.075, (0, 0, 0), 1, 0.8, 0.45)
    finish("Clod")


# ---------------------------------------------------------------- fair
# Bleachers face +x. Origin: ground, middle of the front row.
def bleacher():
    length = 7.0
    for row in range(6):
        x, y = -row * 0.55, 0.42 + row * 0.33
        box("bench", (0.34, 0.09, length), (x, y, 0), 0.012)
        box("bench_dark", (0.24, 0.05, length), (x + 0.24, y - 0.26, 0), 0.008)
    for z in (-3.3, -1.1, 1.1, 3.3):
        beam("steel_dark", (0.3, 0.0, z), (-2.75, 2.0, z), 0.08)
        for x, h in ((-0.55, 0.7), (-1.65, 1.36), (-2.75, 2.9)):
            box("steel_dark", (0.08, h, 0.08), (x, h / 2, z))
    for y in (2.55, 2.9):
        box("bench_dark", (0.07, 0.07, length), (-2.95, y, 0))
    for i in range(8):
        box("steel_dark", (0.06, 0.95, 0.06), (-2.95, 2.45, -3.5 + i))
    finish("Bleacher")


def person(index, shirt, cap):
    for s in (-1, 1):
        box("jeans", (0.34, 0.13, 0.13), (0.14, 0.07, s * 0.09), 0.025)
        box("jeans", (0.12, 0.36, 0.12), (0.3, -0.13, s * 0.09), 0.025)
        box("black", (0.2, 0.08, 0.12), (0.34, -0.33, s * 0.09), 0.02)
        beam(shirt, (-0.02, 0.5, s * 0.21), (0.17, 0.17, s * 0.19), 0.09, 0.09, 0.02)
    hull([(x, y, z * w) for z in (-1, 1) for x, y, w in
          ((-0.12, 0.1, 0.16), (0.11, 0.1, 0.16), (-0.12, 0.58, 0.21), (0.09, 0.58, 0.21))], shirt, 0.04)
    blob("skin", 0.12, (0, 0.73, 0), 1, jitter=0.02)
    cyl(cap, 0.13, (0, 0.78, 0), (0, 0.87, 0), 8, 0.08)
    box(cap, (0.14, 0.025, 0.14), (0.12, 0.79, 0), 0.008)
    finish("Person%d" % index)


# Faces +x. Origin: ground, middle.
def barn():
    w, d, wall, ridge = 5.5, 9.0, 3.4, 5.9
    outline = [(-d / 2, 0), (d / 2, 0), (d / 2, wall), (d * 0.3, 5.0), (0, ridge), (-d * 0.3, 5.0), (-d / 2, wall)]
    side("barn_red", -w / 2, w / 2, outline)
    roof = [(-d / 2 - 0.3, wall - 0.1), (-d * 0.31, 5.08), (0, ridge + 0.06), (d * 0.31, 5.08), (d / 2 + 0.3, wall - 0.1)]
    for (z0, y0), (z1, y1) in zip(roof, roof[1:]):
        side("roof", -w / 2 - 0.3, w / 2 + 0.3, [(z0, y0), (z1, y1), (z1, y1 + 0.18), (z0, y0 + 0.18)])
    face = w / 2 + 0.03
    box("trim", (0.06, 2.5, 2.9), (face, 1.25, 0))
    box("barn_red", (0.08, 2.2, 2.6), (face + 0.01, 1.2, 0))
    for a, b in (((0.1, -1.3), (2.3, 1.3)), ((0.1, 1.3), (2.3, -1.3))):
        beam("trim", (face + 0.07, a[0], a[1]), (face + 0.07, b[0], b[1]), 0.04, 0.16)
    box("trim", (0.08, 2.3, 0.14), (face + 0.06, 1.2, 0))
    box("trim", (0.06, 0.9, 0.9), (face, 4.3, 0))
    box("black", (0.08, 0.68, 0.68), (face + 0.01, 4.3, 0))
    for z in (-d / 2, d / 2):
        box("trim", (0.14, wall, 0.14), (face - 0.04, wall / 2, z))
    finish("Barn")


def tent():
    n, r = 14, 2.8
    for i in range(n):
        a, b = math.tau * i / n, math.tau * (i + 1) / n
        m = "tent_red" if i % 2 == 0 else "tent_white"
        pa, pb = (r * math.cos(a), 2.3, r * math.sin(a)), (r * math.cos(b), 2.3, r * math.sin(b))
        hull([pa, pb, (0, 3.9, 0), (0, 3.8, 0)], m)
        lo_a, lo_b = (pa[0], 1.95, pa[2]), (pb[0], 1.95, pb[2])
        hull([pa, pb, lo_a, lo_b, ((pa[0] + pb[0]) * 0.49, 2.1, (pa[2] + pb[2]) * 0.49)], m)
        ia = (pa[0] * 0.92, 0, pa[2] * 0.92)
        ib = (pb[0] * 0.92, 0, pb[2] * 0.92)
        if math.cos((a + b) / 2) < 0.3:
            hull([ia, ib, (ia[0], 2.3, ia[2]), (ib[0], 2.3, ib[2]), (ia[0] * 0.98, 0, ia[2] * 0.98)], m)
        cyl("trim", 0.05, (ia[0], 0, ia[2]), (ia[0], 2.3, ia[2]), 6)
    cyl("trim", 0.04, (0, 3.8, 0), (0, 4.5, 0), 6)
    hull([(0, 4.5, 0), (0, 4.2, 0), (0.6, 4.35, 0), (0, 4.35, 0.02)], "tent_red")
    box("trim", (1.8, 0.09, 0.6), (1.2, 0.8, 0))
    for z in (-0.2, 0.2):
        for x in (0.45, 1.95):
            box("steel_dark", (0.07, 0.78, 0.07), (x, 0.39, z))
    finish("Tent")


def tree():
    cyl("trunk", 0.32, (0, 0, 0), (0, 2.4, 0), 7, 0.2)
    beam("trunk", (0, 1.7, 0), (0.9, 2.9, 0.3), 0.18)
    beam("trunk", (0, 1.9, 0), (-0.8, 3.0, -0.4), 0.16)
    blob("leaf", 2.0, (0, 4.2, 0), 2, 0.85, 0.1)
    blob("leaf_dark", 1.4, (1.4, 3.3, 0.5), 2, 0.85, 0.1)
    blob("leaf_light", 1.3, (-1.3, 3.6, -0.3), 2, 0.85, 0.1)
    finish("Tree")


def corn():
    """A 2 x 2 m patch of stalks."""
    for gx in range(4):
        for gz in range(4):
            x = -0.75 + gx * 0.5 + random.uniform(-0.1, 0.1)
            z = -0.75 + gz * 0.5 + random.uniform(-0.1, 0.1)
            h = random.uniform(1.45, 1.8)
            hull([(x - 0.03, 0, z), (x + 0.03, 0, z), (x, 0, z + 0.03), (x, h, z)], "corn_stalk")
            for k in range(4):
                a = random.uniform(0, math.tau)
                y = 0.3 + k * h * 0.2
                dx, dz = math.cos(a), math.sin(a)
                hull([(x, y, z), (x + dx * 0.2 - dz * 0.07, y + 0.25, z + dz * 0.2 + dx * 0.07),
                      (x + dx * 0.2 + dz * 0.07, y + 0.25, z + dz * 0.2 - dx * 0.07),
                      (x + dx * 0.45, y + 0.14, z + dz * 0.45)], "corn_leaf")
            cyl("corn_tassel", 0.05, (x, h - 0.05, z), (x, h + 0.22, z), 4, 0.005)
    finish("Corn")


def wall():
    box("wall", (0.3, 0.78, 2.96), (0, 0.39, 0), 0.035)
    finish("Wall")


def sign():
    box("wood", (0.11, 1.75, 0.11), (-0.06, 0.87, 0), 0.012)
    box("plate", (0.07, 0.72, 1.3), (0, 1.75, 0), 0.02)
    for z in (-0.57, 0.57):
        for y in (1.47, 2.03):
            box("steel_dark", (0.02, 0.04, 0.04), (0.042, y, z))
    finish("Sign")


def flag():
    cyl("wood", 0.05, (0, 0, 0), (0, 3.2, 0), 8)
    for i in range(5):
        for j in range(4):
            box("black" if (i + j) % 2 else "trim", (0.03, 0.17, 0.2),
                (0, 2.55 + j * 0.17 + math.sin(i * 1.2) * 0.05, -0.14 - i * 0.2))
    finish("Flag")


def lights():
    cyl("trunk", 0.16, (0, 0, 0), (0, 9.0, 0), 8, 0.11)
    box("steel_dark", (0.25, 1.35, 1.9), (0, 9.3, 0), 0.03)
    for y in (8.98, 9.6):
        for z in (-0.6, 0, 0.6):
            box("lamp_white", (0.1, 0.48, 0.48), (0.16, y, z), 0.02)
    finish("Lights")


def cloud():
    for dx, r in ((-2.2, 1.1), (-0.8, 1.7), (1.0, 2.0), (2.6, 1.2)):
        blob("cloud", r, (0, r * 0.3, dx), 2, 0.55, 0.06)
    finish("Cloud")


def treeline():
    """40 m of far-off trees, running along z."""
    for i in range(34):
        z = -20 + i * 1.2 + random.uniform(-0.4, 0.4)
        r = random.uniform(1.0, 2.2)
        blob("far_leaf", r, (random.uniform(-1, 1), r * random.uniform(0.6, 1.0), z), 1, random.uniform(0.8, 1.2), 0.18)
    finish("Treeline")


def garage():
    """A pole barn workshop, open on the -x side. The tractor stands at the origin."""
    box("concrete", (17.0, 0.1, 15.0), (0, -0.05, 0))
    for z in (-2.6, 2.6):
        box("paint_line", (9.0, 0.006, 0.12), (0.2, 0.004, z))
    box("paint_line", (0.12, 0.006, 5.2), (-4.3, 0.005, 0))
    # Back wall (-z) and right wall (+x): ribbed sheet metal.
    box("sheet", (10.6, 5.2, 0.1), (1.7, 2.6, -6.0))
    for i in range(35):
        box("sheet_rib", (0.1, 5.2, 0.06), (-3.45 + i * 0.3, 2.6, -5.93))
    box("sheet", (0.1, 5.2, 12.0), (7.0, 2.6, 0))
    for i in range(40):
        box("sheet_rib", (0.06, 5.2, 0.1), (6.93, 2.6, -5.9 + i * 0.3))
    # Red steel frame.
    for x in (-3.6, 1.6, 6.8):
        box("frame", (0.22, 5.2, 0.22), (x, 2.6, -5.8), 0.02)
        beam("frame", (x, 5.1, -5.8), (x, 5.9, 1.5), 0.16)
        beam("frame", (x, 4.0, -5.8), (x, 5.15, -4.4), 0.1)
    for y in (2.3, 5.1):
        box("frame", (10.5, 0.14, 0.12), (1.6, y, -5.8))
    for z in (-5.8, -3.0, 0.0):
        box("frame", (13.0, 0.12, 0.14), (0.6, 5.2 + (z + 5.8) * 0.1, z))
    box("sheet_dark", (18.0, 0.08, 6.0), (0, 6.4, -4.0), rx=-0.1)
    # Hanging lamp.
    for x in (-0.5, 0.5):
        cyl("black", 0.015, (x, 5.4, -2.0), (x, 3.45, -2.0), 6)
    side("black", -0.8, 0.8, [(-2.25, 3.27), (-1.75, 3.27), (-1.85, 3.47), (-2.15, 3.47)])
    box("lamp_glow", (1.45, 0.04, 0.36), (0, 3.25, -2.0))
    # Workbench with a toolbox.
    box("wood", (3.0, 0.13, 0.9), (1.4, 0.98, -5.2), 0.02)
    for x in (0.05, 2.75):
        for z in (-5.55, -4.85):
            box("wood", (0.13, 0.95, 0.13), (x, 0.47, z), 0.015)
    box("wood", (2.8, 0.08, 0.7), (1.4, 0.32, -5.2), 0.01)
    box("toolbox", (0.75, 0.32, 0.36), (1.8, 1.21, -5.2), 0.03)
    box("black", (0.4, 0.05, 0.06), (1.8, 1.4, -5.2), 0.01)
    # Spare tyres.
    for k in range(2):
        torus("rubber", 0.45, 0.2, (3.9, 0.2 + k * 0.4, -5.0), 1, 16, 8)
    # Rolling tool chest.
    box("toolchest", (1.25, 1.25, 0.6), (5.5, 0.85, -5.0), 0.035)
    for k in range(6):
        box("metal", (1.0, 0.035, 0.03), (5.5, 0.45 + k * 0.17, -4.68), 0.006)
    for x in (4.98, 6.02):
        cyl("black", 0.11, (x - 0.04, 0.11, -4.8), (x + 0.04, 0.11, -4.8), 10)
    finish("Garage")


garage()
tractor_body()
driver()
rear_wheel()
front_wheel()
sled()
clods()
bleacher()
for i, (shirt, cap) in enumerate((("shirt_blue", "cap_blue"), ("shirt_orange", "cap_red"),
                                  ("shirt_red", "hat_straw"), ("shirt_green", "hat_straw"),
                                  ("shirt_grey", "cap_green"), ("shirt_yellow", "cap_blue"))):
    person(i, shirt, cap)
barn()
tent()
tree()
corn()
wall()
sign()
flag()
lights()
cloud()
treeline()

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "art.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_apply=True, export_yup=True,
                          export_texcoords=False, export_normals=True)
for o in bpy.context.scene.objects:
    print("ASSET", o.name, len(o.data.polygons))
print("BYTES", os.path.getsize(out))
