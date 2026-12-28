#!/usr/bin/env python3
# Copyright (c) 2026 Simon Peter
#
# SPDX-License-Identifier: BSD-2-Clause
#
# Models a Xerox Alto II on a desk and renders the pictures the app shows,
# into Art/.  The shapes follow photographs of real machines; no photograph is
# part of the pictures.  Needs Blender's Python module:
#   python3 -m venv venv && venv/bin/pip install bpy
#   venv/bin/python tools/render-art.py [--draft | --layout]
# --draft is quick and rough, --layout only rewrites Art/layout.json.
# Lengths are in centimetres.  The viewer looks along +y, z is up.

import json
import math
import os
import sys

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

DRAFT = "--draft" in sys.argv
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, "..", "Art")

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def linear(c):
    return tuple((v / 255 / 12.92 if v / 255 <= 0.04045
                  else ((v / 255 + 0.055) / 1.055) ** 2.4) for v in c) + (1,)


def material(name, color, rough=0.5, metal=0.0, grain=0.0, mottle=0.0,
             emit=0.0, scale=3.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = linear(color)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = linear(color)
        bsdf.inputs["Emission Strength"].default_value = emit
    where = nodes.new("ShaderNodeNewGeometry")
    if grain:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = scale
        noise.inputs["Detail"].default_value = 4
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = grain
        bump.inputs["Distance"].default_value = 0.08
        links.new(where.outputs["Position"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    if mottle:
        # Age: slow patches of yellowing and wear.
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 0.09
        noise.inputs["Detail"].default_value = 7
        noise.inputs["Roughness"].default_value = 0.65
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.32
        ramp.color_ramp.elements[0].color = linear(
            tuple(v * (1 - mottle) for v in (color[0], color[1], color[2] * 0.92)))
        ramp.color_ramp.elements[1].position = 0.68
        ramp.color_ramp.elements[1].color = linear(color)
        links.new(where.outputs["Position"], noise.inputs["Vector"])
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def wood(name, dark, light, rough):
    m = material(name, dark, rough)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes["Principled BSDF"]
    where = nodes.new("ShaderNodeNewGeometry")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (0.05, 0.7, 0.7)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1.0
    noise.inputs["Detail"].default_value = 9
    noise.inputs["Roughness"].default_value = 0.62
    noise.inputs["Distortion"].default_value = 0.8
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.38
    ramp.color_ramp.elements[0].color = linear(dark)
    ramp.color_ramp.elements[1].position = 0.66
    ramp.color_ramp.elements[1].color = linear(light)
    links.new(where.outputs["Position"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return m


CREAM = material("cream", (222, 212, 180), 0.42, grain=0.25, mottle=0.09, scale=5)
CREAM2 = material("yellowed", (214, 196, 148), 0.4, grain=0.2, mottle=0.1, scale=6)
CABINET = material("cabinet", (178, 171, 156), 0.55, grain=0.3, mottle=0.06)
HOOD = material("hood", (22, 23, 27), 0.82, grain=0.5, scale=8)
GLASS = material("glass", (20, 24, 24), 0.08)
KEYGREY = material("keygrey", (176, 170, 156), 0.38, grain=0.15, scale=9)
KEYDARK = material("keydark", (58, 50, 44), 0.36, grain=0.15, scale=9)
PADDLE = material("paddle", (24, 25, 28), 0.45, grain=0.5, scale=10)
BLACK = material("black", (12, 12, 13), 0.3)
FELT = material("felt", (30, 29, 28), 0.95, grain=0.8, scale=6)
ALU = material("aluminium", (188, 190, 192), 0.32, metal=1.0, grain=0.15, scale=14)
SMOKE = material("smoke", (10, 11, 14), 0.06)
RUBBER = material("rubber", (20, 20, 20), 0.6)
PAD = material("pad", (105, 108, 112), 0.9, grain=0.6, scale=9)
INK = material("ink", (38, 34, 30), 0.6)
PALE = material("pale", (226, 222, 210), 0.5)
# The Alto's software calls its mouse buttons by these colors.  The real ones
# are black, so the app can lay a picture of the black ones over these.
BUTTONS = {name: material("button-" + name, color, 0.3) for name, color in
           (("red", (190, 34, 28)), ("yellow", (228, 180, 24)), ("blue", (32, 84, 176)))}
BLACKBUTTON = material("button-black", (26, 26, 28), 0.28, grain=0.1, scale=12)
WHITE = material("white", (228, 226, 218), 0.35, grain=0.1)
WALL = material("wall", (150, 143, 132), 0.9, grain=0.7, mottle=0.05, scale=1.6)
DESK = wood("desk", (80, 48, 27), (146, 98, 58), 0.33)

LAMPS = {"white": (232, 230, 214), "yellow": (232, 204, 52),
         "orange": (232, 120, 30), "red": (208, 36, 28)}
DARKLAMP = {k: material("lamp-" + k, tuple(v * 0.72 for v in c), 0.25)
            for k, c in LAMPS.items()}
LITLAMP = {k: material("lit-" + k, c, 0.25, emit=2.2) for k, c in LAMPS.items()}

# The things that can be pressed: name -> (objects, how far down they go)
parts = {}
lamps = []


def add(mesh_name, verts, faces, mat, bevel=0.0, segments=3, smooth=True):
    mesh = bpy.data.meshes.new(mesh_name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(mesh_name, mesh)
    scene.collection.objects.link(obj)
    mesh.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segments
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(35)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
        mesh.set_sharp_from_angle(angle=math.radians(40))
    return obj


def box(x0, x1, y0, y1, z0, z1, mat, bevel=0.2):
    v = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5),
         (2, 3, 7, 6), (3, 0, 4, 7)]
    return add("box", v, f, mat, bevel)


def extrude(profile, x0, x1, mat, bevel=0.3):
    """A side view (y, z), run from x0 to x1."""
    n = len(profile)
    v = [(x0, y, z) for y, z in profile] + [(x1, y, z) for y, z in profile]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    f += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    return add("extrusion", v, f, mat, bevel)


def rounded(w, h, r, cx=0.0, cz=0.0, steps=8):
    pts = []
    for ax, az, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(steps + 1):
            a = math.radians(a0 + 90 * i / steps)
            pts.append((cx + ax * (w / 2 - r) + r * math.cos(a),
                        cz + az * (h / 2 - r) + r * math.sin(a)))
    return pts


def loft(sections, mat, caps=(False, False), bevel=0.0):
    """Sections are (y, outline of (x, z)), all with as many points."""
    n = len(sections[0][1])
    v = [(x, y, z) for y, outline in sections for x, z in outline]
    f = []
    for s in range(len(sections) - 1):
        a, b = s * n, (s + 1) * n
        f += [(a + i, a + (i + 1) % n, b + (i + 1) % n, b + i) for i in range(n)]
    if caps[0]:
        f.append(tuple(range(n - 1, -1, -1)))
    if caps[1]:
        f.append(tuple(range((len(sections) - 1) * n, len(sections) * n)))
    return add("loft", v, f, mat, bevel)


def text(body, at, size, mat, flat=True, tilt=0.0):
    curve = bpy.data.curves.new("text", "FONT")
    curve.body = body
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.offset = size * 0.012
    obj = bpy.data.objects.new("text", curve)
    scene.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (tilt if flat else math.radians(90), 0, 0)
    curve.materials.append(mat)
    return obj


def cable(points, radius, mat):
    curve = bpy.data.curves.new("cable", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for p, co in zip(spline.bezier_points, points):
        p.co = co
        p.handle_left_type = p.handle_right_type = "AUTO"
    obj = bpy.data.objects.new("cable", curve)
    scene.collection.objects.link(obj)
    curve.materials.append(mat)
    return obj


# ---------------------------------------------------------------- monitor
SW, SH = 20.0, 20.0 * 808 / 606
SCREEN_Y = 3.4
SZ = 32.0                      # middle of the screen above the desk
MW, MTOP, MBOTTOM = 30.6, SZ + SH / 2 + 6.4, SZ - SH / 2 - 5.4
MH, MZ = MTOP - MBOTTOM, (MTOP + MBOTTOM) / 2


def monitor():
    def shell(w, h, r, dz=0.0):
        return rounded(w, h, r, 0, MZ + dz)

    loft([(0.0, shell(MW, MH, 2.2)), (0.5, shell(MW + 0.3, MH + 0.3, 2.3)),
          (8.0, shell(MW + 0.2, MH + 0.2, 2.6)), (17.0, shell(MW - 1.6, MH - 2.6, 4, -0.4)),
          (25.0, shell(MW - 6.0, MH - 8.5, 5, -1.6)), (29.0, shell(MW - 12, MH - 16, 5, -2.5))],
         CREAM, caps=(False, True))
    # The rim of the front, the black hood and the tube.
    loft([(0.0, shell(MW, MH, 2.2)), (-0.25, shell(MW - 0.5, MH - 0.5, 2.0)),
          (0.0, shell(MW - 1.5, MH - 1.5, 1.6))], CREAM)
    loft([(0.0, shell(MW - 1.5, MH - 1.5, 1.6)), (0.35, shell(MW - 2.3, MH - 2.3, 1.4)),
          (1.2, rounded(SW + 4.6, SH + 4.8, 1.1, 0, SZ)),
          (SCREEN_Y, rounded(SW + 0.05, SH + 0.05, 0.25, 0, SZ))], HOOD)
    loft([(SCREEN_Y, rounded(SW + 0.05, SH + 0.05, 0.25, 0, SZ)),
          (SCREEN_Y + 0.02, rounded(SW, SH, 0.25, 0, SZ))], GLASS, caps=(False, True))
    # The swivel under it.
    for r, z0, z1 in ((5.8, 10.6, 11.8), (4.4, 11.8, MBOTTOM + 0.2)):
        loft([(0, rounded(1, 1, 0.5))] * 0 or
             [(9 - r, rounded(2 * r * 0.62, z1 - z0, 0.2, 0, (z0 + z1) / 2)),
              (9, rounded(2 * r, z1 - z0, 0.2, 0, (z0 + z1) / 2)),
              (9 + r, rounded(2 * r * 0.62, z1 - z0, 0.2, 0, (z0 + z1) / 2))],
             CREAM, caps=(True, True), bevel=0.2)


def console():
    """The base under the monitor, with its two cheeks round the keyboard."""
    cheek = [(-13, 0.3), (-13, 3.6), (-8, 7.6), (-3, 10.0), (2, 10.7), (24, 10.7),
             (27, 8.5), (27, 0.3)]
    for x0, x1 in ((-23.6, -20.4), (19.6, 22.8)):
        extrude(cheek, x0, x1, CREAM, 0.7)
    extrude([(-3.5, 7.2), (-2.6, 10.0), (2, 10.65), (24, 10.65), (26.8, 8.6),
             (26, 7.2)], -20.5, 19.7, CREAM, 0.35)
    box(-20.5, 19.7, 22, 26, 0.3, 7.4, CREAM, 0.4)
    box(-20.5, 19.7, 2, 24, 0.0, 0.5, BLACK, 0)
    for x, sag in ((-5.0, -1), (-1.6, 2), (3.5, 1), (6.0, -2)):
        cable([(x, 20, 7.5), (x + sag, 12, 3.2), (x + 2 * sag, 2, 0.8),
               (x + sag * 0.5, -4, 0.8)], 0.32, RUBBER)
    # A plate with the machine's name.
    box(14.2, 19.0, -3.75, -3.35, 8.0, 9.25, ALU, 0.08)
    box(14.4, 18.8, -3.85, -3.7, 8.18, 9.07, BLACK, 0.02)
    text("ALTO", (16.6, -3.87, 8.62), 0.85, ALU, flat=False)


# ---------------------------------------------------------------- keyboard
KX = -0.9                       # middle of the keyboard
UNIT = 2.06
ROWS = [
    [("esc", "ESC", 1, 1), ("1", "1", 1, 0), ("2", "2", 1, 0), ("3", "3", 1, 0),
     ("4", "4", 1, 0), ("5", "5", 1, 0), ("6", "6", 1, 0), ("7", "7", 1, 0),
     ("8", "8", 1, 0), ("9", "9", 1, 0), ("0", "0", 1, 0), ("-", "-", 1, 0),
     ("=", "=", 1, 0), ("\\", "\\", 1, 0), ("lf", "LF", 1, 1), ("bs", "BS", 1, 1)],
    [("tab", "TAB", 1.5, 1), ("q", "Q", 1, 0), ("w", "W", 1, 0), ("e", "E", 1, 0),
     ("r", "R", 1, 0), ("t", "T", 1, 0), ("y", "Y", 1, 0), ("u", "U", 1, 0),
     ("i", "I", 1, 0), ("o", "O", 1, 0), ("p", "P", 1, 0), ("[", "[", 1, 0),
     ("]", "]", 1, 0), ("arrow", "\u2190", 1, 0), ("del", "DEL", 1, 1),
     ("top", "", 1, 1)],
    [("ctrl", "CTRL", 1.25, 1), ("lock", "LOCK", 1, 1), ("a", "A", 1, 0),
     ("s", "S", 1, 0), ("d", "D", 1, 0), ("f", "F", 1, 0), ("g", "G", 1, 0),
     ("h", "H", 1, 0), ("j", "J", 1, 0), ("k", "K", 1, 0), ("l", "L", 1, 0),
     (";", ";", 1, 0), ("'", "'", 1, 0), ("return", "RETURN", 1.9, 1),
     ("middle", "", 1, 1)],
    [("shift", "SHIFT", 2.1, 1), ("z", "Z", 1, 0), ("x", "X", 1, 0),
     ("c", "C", 1, 0), ("v", "V", 1, 0), ("b", "B", 1, 0), ("n", "N", 1, 0),
     ("m", "M", 1, 0), (",", ",", 1, 0), (".", ".", 1, 0), ("/", "/", 1, 0),
     ("rshift", "SHIFT", 2.1, 1), ("bottom", "", 1, 1)],
]
KB_FRONT, KB_BACK, KB_LOW, KB_HIGH = -23.0, -8.0, 3.7, 5.6
SLOPE = math.atan((KB_HIGH - KB_LOW) / (KB_BACK - KB_FRONT))


def deck(y):
    return KB_LOW + (KB_HIGH - KB_LOW) * (y - KB_FRONT) / (KB_BACK - KB_FRONT)


def keycap(x, y, w, d, mat, z):
    def ring(sx, sy, dz):
        return [(px, py, z + dz + (py - y) * math.tan(SLOPE))
                for px, py in rounded(sx, sy, 0.28, x, y, 4)]

    rings = [ring(w, d, 0), ring(w - 0.14, d - 0.14, 0.45), ring(w - 0.42, d - 0.5, 1.05),
             ring(w - 0.62, d - 0.72, 1.0)]
    n = len(rings[0])
    v = [p for r in rings for p in r]
    f = [(s * n + i, s * n + (i + 1) % n, (s + 1) * n + (i + 1) % n, (s + 1) * n + i)
         for s in range(3) for i in range(n)]
    f.append(tuple(range(3 * n, 4 * n)))
    return add("key", v, f, mat)


def keyboard():
    extrude([(KB_FRONT, 0.4), (KB_FRONT, KB_LOW), (KB_BACK, KB_HIGH),
             (KB_BACK, 0.4)], KX - 19.4, KX + 19.4, CREAM, 0.55)
    box(KX - 19, KX + 19, KB_FRONT + 0.6, KB_BACK - 0.6, 0, 0.4, BLACK, 0)
    y = -11.2
    for row in ROWS:
        width = sum(k[2] for k in row) * UNIT
        x = KX - width / 2
        for name, label, units, dark in row:
            w = units * UNIT
            z = deck(y) + 0.02
            objs = [keycap(x + w / 2, y, w - 0.16, 1.9, KEYDARK if dark else KEYGREY, z)]
            if label:
                size = 0.95 if len(label) == 1 else 0.52
                objs.append(text(label, (x + w / 2, y, z + 1.05), size,
                                 PALE if dark else INK, tilt=SLOPE))
            parts["key:" + name] = (objs, 0.55)
            x += w
        y -= 2.12
    z = deck(y) + 0.02
    parts["key:space"] = ([keycap(KX - 0.6, y, 9 * UNIT, 1.8, KEYGREY, z)], 0.55)


# ---------------------------------------------------------------- keyset
def keyset():
    x0, x1 = -33.0, -21.4
    extrude([(-22.0, 0.0), (-22.0, 1.3), (-12.6, 2.0), (-12.6, 0.0)], x0, x1, CREAM, 0.3)
    box(x0 + 0.5, x1 - 0.5, -21.4, -12.8, 1.0, 1.75, FELT, 0.05)
    extrude([(-15.0, 1.5), (-14.6, 4.0), (-9.5, 4.3), (-9.0, 1.5)],
            x0 + 0.55, x1 - 0.55, CREAM, 0.3)
    for x in (x0, x1 - 0.55):
        extrude([(-15.6, 1.2), (-14.8, 4.3), (-9.0, 4.6), (-9.0, 0.0), (-15.6, 0.0)],
                x, x + 0.55, CREAM, 0.15)
    pitch = (x1 - x0 - 1.5) / 5
    for i in range(5):
        cx = x0 + 0.75 + pitch * (i + 0.5)
        parts["keyset:%d" % i] = ([extrude(
            [(-21.0, 2.0), (-21.0, 2.75), (-14.0, 3.15), (-14.0, 2.4)],
            cx - 0.72, cx + 0.72, PADDLE, 0.18)], 0.6)
    cable([(-28.6, -9, 2.5), (-28, -2, 0.4), (-24, 4, 0.3), (-22, 12, 0.3)], 0.22, RUBBER)


# ---------------------------------------------------------------- mouse
def mouse():
    box(21.6, 36.4, -27.0, -8.0, 0.0, 0.25, PAD, 0.1)
    mx = 27.8
    extrude([(-22.0, 0.3), (-22.0, 2.5), (-20.8, 3.4), (-15.4, 4.0), (-14.6, 3.4),
             (-14.6, 0.3)], mx - 3.1, mx + 3.1, CREAM2, 0.55)
    for i, name in enumerate(("red", "yellow", "blue")):
        x = mx - 1.75 + 1.75 * i
        parts["mouse:" + name] = ([extrude(
            [(-19.4, 3.35), (-19.4, 3.95), (-15.8, 4.35), (-15.8, 3.8)],
            x - 0.68, x + 0.68, BUTTONS[name], 0.3)], 0.35)
    cable([(mx, -14.8, 1.8), (mx - 0.5, -10, 0.45), (25, -6, 0.45), (24, 2, 0.3),
           (23.4, 9, 0.6)], 0.22, RUBBER)


# ---------------------------------------------------------------- drive
def drive():
    """A Diablo 31 in its rack, with the vented panel of the cabinet below."""
    x0, x1, y = 18.2, 49.0, 22.0
    box(x0 - 0.5, x1 + 0.5, y + 0.8, y + 22, 0.0, 25.4, CABINET, 0.35)
    for x in (x0, x1 - 1.9):
        box(x, x + 1.9, y - 1.4, y + 1, 10.4, 24.6, ALU, 0.14)
    box(x0 + 1.9, x1 - 1.9, y - 0.2, y + 1, 10.8, 24.2, BLACK, 0.05)
    box(x0 + 2.0, x1 - 2.0, y - 1.0, y, 23.0, 23.9, ALU, 0.12)
    box(x0 + 2.4, x1 - 2.4, y - 0.55, y, 18.0, 22.8, SMOKE, 0.35)
    box(x0 + 2.0, x1 - 2.0, y - 0.9, y, 16.6, 17.5, ALU, 0.1)
    box(x0 + 2.0, x1 - 2.0, y - 0.5, y, 11.4, 15.9, BLACK, 0.08)
    box(x0 + 1.9, x1 - 1.9, y - 0.95, y, 10.7, 11.2, ALU, 0.06)
    # The rocker switch at the left.
    box(x0 + 3.0, x0 + 6.2, y - 0.75, y - 0.4, 12.6, 14.5, ALU, 0.1)
    parts["drive:power"] = ([extrude(
        [(y - 1.7, 12.95), (y - 1.3, 14.25), (y - 0.6, 14.2), (y - 0.6, 12.9)],
        x0 + 3.3, x0 + 5.9, WHITE, 0.16)], -0.0)
    for i, name in enumerate(("white", "yellow", "orange", "red")):
        x = x0 + 9.3 + 2.45 * i
        box(x - 0.95, x + 0.95, y - 0.65, y - 0.45, 12.55, 14.45, BLACK, 0.05)
        cap = box(x - 0.75, x + 0.75, y - 1.55, y - 0.5, 12.75, 14.25, DARKLAMP[name], 0.2)
        parts["drive:" + name] = ([cap], 0.0)
        lamps.append((cap, name))
    text("LOAD / RUN", (x0 + 4.6, y - 0.52, 15.2), 0.55, PALE, flat=False)
    for x, word in zip(range(4), ("PAUSE", "ABORT", "PHOTO", "PRINT")):
        text(word, (x0 + 9.3 + 2.45 * x, y - 0.52, 15.2), 0.52, PALE, flat=False)
    # Vents.
    box(x0, x1, y - 0.1, y + 0.9, 0.3, 9.9, CABINET, 0.2)
    for col in range(7):
        for row in range(5):
            cx = x0 + 3.0 + col * 4.1
            cz = 1.6 + row * 1.6
            loft([(y - 0.14, rounded(3.0, 0.7, 0.34, cx, cz)),
                  (y - 0.13, rounded(2.9, 0.6, 0.29, cx, cz))], BLACK, caps=(False, True))


# ---------------------------------------------------------------- the rest
def cartridge(cx, cy, cz, turn, mat=WHITE):
    """A 2315 disk cartridge lying flat: round at the back, square in front."""
    outline = []
    for i in range(33):
        a = math.radians(-20 + 220 * i / 32)
        outline.append((9.4 * math.cos(a), 9.4 * math.sin(a)))
    outline += [(-9.0, -8.6), (-7.4, -9.6), (7.4, -9.6), (9.0, -8.6)]
    c, s = math.cos(turn), math.sin(turn)
    pts = [(cx + x * c - y * s, cy + x * s + y * c) for x, y in outline]
    n = len(pts)
    v = [(x, y, cz) for x, y in pts] + [(x, y, cz + 2.0) for x, y in pts]
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    f += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    add("cartridge", v, f, mat, 0.45)


def furniture():
    box(-90, 90, -33, 34, -4, -0.02, DESK, 0.5)
    box(-120, 120, 48, 50, -30, 110, WALL, 0)
    cartridge(-30.5, 13, 0.0, 0.25)
    cartridge(-31.0, 13.5, 2.05, -0.12, CREAM2)


# ---------------------------------------------------------------- camera
FRAME_X = (-40.0, 40.0)        # what is seen at the monitor's front
FRAME_Z = (-15.5, 54.0)
DISTANCE, HEIGHT = 135.0, 74.0


def camera(frame_x, frame_z, width_px):
    cam = bpy.data.cameras.new("camera")
    obj = bpy.data.objects.new("camera", cam)
    scene.collection.objects.link(obj)
    obj.location = ((frame_x[0] + frame_x[1]) / 2, -DISTANCE, HEIGHT)
    obj.rotation_euler = (math.radians(90), 0, 0)
    w, h = frame_x[1] - frame_x[0], frame_z[1] - frame_z[0]
    cam.sensor_width = 36
    cam.sensor_fit = "HORIZONTAL" if w >= h else "VERTICAL"
    if w < h:
        cam.sensor_height = 36
    cam.lens = 36 * DISTANCE / max(w, h)
    cam.shift_y = ((frame_z[0] + frame_z[1]) / 2 - HEIGHT) / max(w, h)
    scene.camera = obj
    scene.render.resolution_x = width_px
    scene.render.resolution_y = round(width_px * h / w)
    bpy.context.view_layer.update()
    return obj


def lights():
    world = bpy.data.worlds.new("room")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.75, 0.72, 0.68, 1)
    bg.inputs["Strength"].default_value = 0.32
    scene.world = world
    for name, at, size, power, color in (
            ("window", (-75, -55, 95), 45, 100000, (1.0, 0.95, 0.86)),
            ("fill", (80, -80, 45), 70, 30000, (0.86, 0.9, 1.0)),
            ("top", (10, 10, 100), 40, 25000, (1.0, 0.97, 0.92))):
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size, light.color = power, size, color
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = at
        obj.rotation_euler = (Vector((0, 0, 20)) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


def settings():
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12 if DRAFT else 48
    scene.cycles.use_denoising = True
    scene.cycles.seed = 1
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.15


def on_picture(cam, points):
    """The rectangle (x, y, w, h) that the points cover, from the top left."""
    W, H = scene.render.resolution_x, scene.render.resolution_y
    xs, ys = [], []
    for p in points:
        v = world_to_camera_view(scene, cam, Vector(p))
        xs.append(v.x * W)
        ys.append((1 - v.y) * H)
    return [round(min(xs), 1), round(min(ys), 1),
            round(max(xs) - min(xs), 1), round(max(ys) - min(ys), 1)]


def corners(objs):
    bpy.context.view_layer.update()
    pts = []
    for o in objs:
        if o.type == "MESH":
            pts += [o.matrix_world @ v.co for v in o.data.vertices]
    return pts


def render(name, kind="PNG"):
    if "--layout" in sys.argv:
        return
    path = os.path.join(ART, name)
    scene.render.image_settings.file_format = kind
    scene.render.image_settings.color_mode = "RGBA" if kind == "PNG" else "RGB"
    scene.render.image_settings.quality = 92
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered", path)


def press(down):
    for name, (objs, depth) in parts.items():
        for o in objs:
            o.location.z += -depth if down else depth


def rocker(down):
    """The white switch tips the other way."""
    for o in parts["drive:power"][0]:
        for v in o.data.vertices:
            v.co.z += (-0.45 if down else 0.45)


def shelf():
    """A cartridge standing on its straight edge."""
    for o in list(scene.collection.objects):
        if o.type != "LIGHT" and o.type != "CAMERA":
            bpy.data.objects.remove(o)
    scene.render.film_transparent = True
    for light in bpy.data.lights:
        light.energy *= 1.0
    scene.view_settings.exposure = 0.8

    def disc(r, flat, bottom):
        pts = []
        for i in range(48):
            a = math.radians(-35 + 250 * i / 47)
            pts.append((r * math.cos(a), r * math.sin(a)))
        return pts + [(-flat, bottom + 0.9), (-flat + 1.2, bottom), (flat - 1.2, bottom),
                      (flat, bottom + 0.9)]

    for name, mat in (("cartridge.png", WHITE), ("cartridge-old.png", CREAM2)):
        objs = [loft([(1.2, disc(9.4, 8.6, -8.6)), (-1.0, disc(9.4, 8.6, -8.6))], mat,
                     caps=(True, True), bevel=0.5),
                loft([(-1.0, disc(8.6, 7.8, -7.8)), (-1.25, disc(8.4, 7.6, -7.6))], mat,
                     caps=(False, True), bevel=0.15),
                box(-6.3, 6.3, -1.4, -1.2, -4.0, 6.2, PALE, 0.08),
                box(-3.4, 3.4, -1.75, -1.2, -6.9, -5.2, mat, 0.3)]
        cam = camera((-10, 10), (-9.2, 9.8), 260 if DRAFT else 384)
        cam.location.z = 20
        cam.data.shift_y = (0.3 - 20) / 20
        bpy.context.view_layer.update()
        layout = on_picture(cam, [(x, -1.4, z) for x in (-6.0, 6.0) for z in (-3.7, 5.9)])
        render(name)
        for o in objs:
            bpy.data.objects.remove(o)
    return {"size": [260 if DRAFT else 384, round((260 if DRAFT else 384) * 0.95)],
            "label": layout}


def button_outline(cam, i):
    """Button i from halfway to its neighbor on each side, so that drawing it
    pressed leaves the others as they are."""
    W, H = scene.render.resolution_x, scene.render.resolution_y
    mid = 27.8 - 1.75 + 1.75 * i
    out = []
    for x, y in ((-0.875, -20.2), (0.875, -20.2), (0.875, -15.0), (-0.875, -15.0)):
        v = world_to_camera_view(scene, cam, Vector((mid + x, y, 3.95 + (y + 19.4) / 9)))
        out += [round(v.x * W, 1), round((1 - v.y) * H, 1)]
    return out


def black_mouse(cam, objs):
    """The mouse with its buttons as they were made, up and down.  Only the
    piece of the desk round the mouse is rendered."""
    W, H = scene.render.resolution_x, scene.render.resolution_y
    x, y, w, h = on_picture(cam, corners(objs))
    x0, y0 = int(x) - 8, int(y) - 8
    x1, y1 = min(W, int(x + w) + 9), min(H, int(y + h) + 9)
    r = scene.render
    r.use_border = r.use_crop_to_border = True
    r.border_min_x, r.border_max_x = (x0 + 0.01) / W, (x1 + 0.01) / W
    r.border_min_y, r.border_max_y = (H - y1 + 0.01) / H, (H - y0 + 0.01) / H
    buttons = {n: parts["mouse:" + n][0][0] for n in BUTTONS}
    for button in buttons.values():
        button.data.materials[0] = BLACKBUTTON
    render("mouse-black.jpg", "JPEG")
    press(True)
    render("mouse-black-down.jpg", "JPEG")
    press(False)
    for name, button in buttons.items():
        button.data.materials[0] = BUTTONS[name]
    r.use_border = r.use_crop_to_border = False
    return [x0, y0, x1 - x0, y1 - y0]


def screen_points():
    return [(sx * SW / 2, SCREEN_Y, SZ + sz * SH / 2)
            for sx in (-1, 1) for sz in (-1, 1)]


def monitor_points():
    return [(sx * (MW + 0.4) / 2, 0, z) for sx in (-1, 1) for z in (MBOTTOM - 3.4, MTOP + 0.3)]


def main():
    os.makedirs(ART, exist_ok=True)
    settings()
    lights()
    before = set(scene.collection.objects)
    monitor()
    screen_objects = set(scene.collection.objects) - before
    before = set(scene.collection.objects)
    console()
    console_objects = set(scene.collection.objects) - before
    keyboard()
    keyset()
    before = set(scene.collection.objects)
    mouse()
    mouse_objects = set(scene.collection.objects) - before
    drive()
    before = set(scene.collection.objects)
    furniture()

    width = 1100 if DRAFT else 2000
    cam = camera(FRAME_X, FRAME_Z, width)
    layout = {"size": [scene.render.resolution_x, scene.render.resolution_y],
              "screen": on_picture(cam, screen_points()),
              "monitor": on_picture(cam, monitor_points()),
              "cartridges": on_picture(cam, [(x, 8, z) for x in (-40, -21) for z in (0, 6)]),
              "parts": {}}
    for name, (objs, depth) in parts.items():
        if not objs:
            continue
        points = corners(objs)
        hit = on_picture(cam, points)
        low = on_picture(cam, points + [(p.x, p.y, p.z - max(depth, 0.5)) for p in points])
        patch = [low[0] - 5, low[1] - 5, low[2] + 10, low[3] + 10]
        layout["parts"][name] = {"hit": hit, "patch": [round(v) for v in patch]}

    for i, name in enumerate(BUTTONS):
        layout["parts"]["mouse:" + name]["outline"] = button_outline(cam, i)
    layout["blackMouse"] = black_mouse(cam, mouse_objects)
    render("desk.jpg", "JPEG")
    press(True)
    rocker(True)
    render("desk-down.jpg", "JPEG")
    press(False)
    rocker(False)
    for cap, name in lamps:
        cap.data.materials[0] = LITLAMP[name]
    render("desk-lit.jpg", "JPEG")
    for cap, name in lamps:
        cap.data.materials[0] = DARKLAMP[name]

    # A room of several Altos shows its monitors alone, above the same desk.
    for o in screen_objects:
        o.hide_render = True
    render("desk-bare.jpg", "JPEG")
    for o in scene.collection.objects:
        if o.type != "LIGHT" and o.type != "CAMERA":
            o.hide_render = o not in screen_objects
    scene.render.film_transparent = True
    mx, mz = (-16.2, 16.2), (MBOTTOM - 3.6, MTOP + 1.6)
    cam = camera(mx, mz, 560 if DRAFT else 960)
    layout["alone"] = {"size": [scene.render.resolution_x, scene.render.resolution_y],
                       "screen": on_picture(cam, screen_points())}
    render("monitor.png")

    layout["cartridge"] = shelf()

    with open(os.path.join(ART, "layout.json"), "w") as f:
        json.dump(layout, f, indent=1, sort_keys=True)


main()
