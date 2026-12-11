"""Sculpts the horse (and its tack) with Blender and writes the meshes for the game.

Needs the `bpy` package (pip install bpy). Run, then pack for Godot:
    python tools/make_horse.py /tmp/horse.bin
    godot --headless --path . --script res://tools/pack_models.gd -- /tmp/horse.bin res://assets/models/horse.res

Coordinates are the game's own (Y up, the horse faces -Z, about 1.6 to the withers); Blender is
only used to weld the parts into one skin, smooth it and thin it out for the three detail levels.

Vertex colour: alpha 0.85 marks the horse's hide (r = shade, g = 0 coat, 0.5 points: legs, muzzle,
mane; 1 markings: blaze and socks), recoloured per animal by the shader. Magenta and cyan are the
company's colours; anything else (alpha 1) is final.
UV2 carries the rig for shaders/soldier_anim.gdshaderinc: x = limb + w1 * 0.5,
y = floor(w2 * 100) + w3 * 0.5. Limbs: 1 fore left, 2 fore right, 3 hind left, 4 hind right,
5 neck and head, 6 tail, 7 the body (and whoever sits on it).
"""
import json
import math
import struct
import sys

import bpy

# ------------------------------------------------------------------ small vector helpers


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def mul(a, k):
    return (a[0] * k, a[1] * k, a[2] * k)


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    l = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def catmull(pts, per):
    """a smooth path through control rings (any tuples of numbers), `per` steps between two"""
    out = []
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(n - 1, i + 2)]
        for s in range(per):
            t = s / per
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t3) for k in range(len(p1))))
    out.append(pts[-1])
    return out


class Mesh:
    def __init__(self):
        self.v = []
        self.f = []

    def loft(self, rings, seg, per=1, power=1.0, caps=True, narrow_top=0.0):
        """rings: (x, y, z, half_width, half_height). Cross sections stay square to the path, with
        their width along X. `power` < 1 squares them off; `narrow_top` pinches the upper half."""
        path = catmull(rings, per) if per > 1 else rings
        base = len(self.v)
        n = len(path)
        for i, r in enumerate(path):
            a = path[max(0, i - 1)]
            b = path[min(n - 1, i + 1)]
            tan = norm(sub(b[:3], a[:3]))
            side = (1.0, 0.0, 0.0)
            if abs(dot(tan, side)) > 0.95:
                side = (0.0, 0.0, 1.0)
            up = norm(cross(tan, side))
            side = norm(cross(up, tan))
            for k in range(seg):
                th = 2 * math.pi * k / seg
                c, s = math.cos(th), math.sin(th)
                cx = math.copysign(abs(c) ** power, c)
                sy = math.copysign(abs(s) ** power, s)
                w = max(0.001, r[3])
                h = max(0.001, r[4])
                if narrow_top and sy * up[1] > 0:
                    w *= 1.0 - narrow_top * abs(sy)
                p = add(r[:3], add(mul(side, cx * w), mul(up, sy * h)))
                self.v.append(p)
        for i in range(n - 1):
            for k in range(seg):
                a = base + i * seg + k
                b = base + i * seg + (k + 1) % seg
                c = base + (i + 1) * seg + (k + 1) % seg
                d = base + (i + 1) * seg + k
                self.f.append((a, b, c))
                self.f.append((a, c, d))
        if caps:
            for end, i in ((0, 0), (1, n - 1)):
                centre = len(self.v)
                self.v.append(path[i][:3])
                for k in range(seg):
                    a = base + i * seg + k
                    b = base + i * seg + (k + 1) % seg
                    self.f.append((centre, b, a) if end == 0 else (centre, a, b))

    def ball(self, c, r, seg=10, rings=7):
        path = []
        for j in range(rings + 1):
            phi = math.pi * j / rings
            path.append((c[0], c[1] + math.cos(phi) * r[1], c[2], r[0] * max(0.02, math.sin(phi)), r[2] * max(0.02, math.sin(phi))))
        self.loft(path, seg)

    def sheet(self, rows, thick=0.0):
        """a strip of quads from rows of points (all rows the same length); two faces if thick"""
        base = len(self.v)
        w = len(rows[0])
        for row in rows:
            self.v.extend(row)
        for i in range(len(rows) - 1):
            for k in range(w - 1):
                a = base + i * w + k
                self.f.append((a, a + 1, a + w + 1))
                self.f.append((a, a + w + 1, a + w))


def fix_outward(verts, faces):
    """Blender wants consistent outward normals before remeshing"""
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(verts, [], faces)
    me.update()
    return me


def weld(src, voxel, rounds, target):
    """one closed skin out of the overlapping parts, smoothed and thinned to `target` triangles"""
    me = fix_outward(src.v, src.f)
    ob = bpy.data.objects.new("o", me)
    bpy.context.scene.collection.objects.link(ob)
    rm = ob.modifiers.new("r", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = voxel
    sm = ob.modifiers.new("s", "SMOOTH")
    sm.factor = 0.55
    sm.iterations = rounds
    tri = ob.modifiers.new("t", "TRIANGULATE")
    dg = bpy.context.evaluated_depsgraph_get()
    full = len(ob.evaluated_get(dg).data.polygons)
    dec = ob.modifiers.new("d", "DECIMATE")
    dec.ratio = min(1.0, target / max(1, full))
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    out = bpy.data.meshes.new_from_object(ev)
    out.calc_loop_triangles()
    verts = [tuple(v.co) for v in out.vertices]
    normals = [tuple(v.normal) for v in out.vertices]
    tris = [tuple(t.vertices) for t in out.loop_triangles]
    bpy.data.objects.remove(ob)
    return verts, normals, tris


def raw(src):
    """the parts as they are, with smooth normals (thin things that welding would eat)"""
    normals = [(0.0, 0.0, 0.0)] * len(src.v)
    for a, b, c in src.f:
        n = cross(sub(src.v[b], src.v[a]), sub(src.v[c], src.v[a]))
        for i in (a, b, c):
            normals[i] = add(normals[i], n)
    return list(src.v), [norm(n) for n in normals], list(src.f)


# ------------------------------------------------------------------ the animal

HIDE = 0.85


def coat(shade, kind=0.0):
    return (min(1.0, max(0.0, shade)), kind, 0.0, HIDE)


TEAM = (1.0, 0.0, 1.0, 1.0)
ACCENT = (0.0, 1.0, 1.0, 1.0)
HOOF = (0.13, 0.10, 0.09, 1.0)
EYE = (0.05, 0.035, 0.03, 1.0)
LEATHER = (0.40, 0.27, 0.17, 1.0)
DARKLEATHER = (0.26, 0.17, 0.11, 1.0)
IRON = (0.60, 0.63, 0.70, 1.0)
IRON_DARK = (0.45, 0.47, 0.54, 1.0)
GOLD = (0.92, 0.75, 0.30, 1.0)

# joints (side view): used both to shape the legs and to rig them
FORE = {"hip": (1.12, -0.56), "knee": (0.56, -0.585), "fet": (0.185, -0.575), "x": 0.15}
HIND = {"hip": (1.20, 0.55), "knee": (0.66, 0.775), "fet": (0.20, 0.70), "x": 0.165}

BODY_RINGS = [  # x, y, z, half width, half height
    (0, 1.30, 0.90, 0.07, 0.10),
    (0, 1.285, 0.82, 0.205, 0.235),
    (0, 1.265, 0.62, 0.295, 0.315),
    (0, 1.215, 0.40, 0.285, 0.300),
    (0, 1.150, 0.12, 0.275, 0.300),
    (0, 1.140, -0.14, 0.285, 0.310),
    (0, 1.170, -0.38, 0.275, 0.335),
    (0, 1.225, -0.57, 0.255, 0.345),
    (0, 1.215, -0.74, 0.205, 0.295),
    (0, 1.180, -0.86, 0.100, 0.165),
]
NECK_RINGS = [
    (0, 1.26, -0.58, 0.155, 0.285),
    (0, 1.50, -0.76, 0.125, 0.235),
    (0, 1.72, -0.90, 0.100, 0.185),
    (0, 1.92, -1.015, 0.085, 0.140),
    (0, 2.02, -1.085, 0.080, 0.105),
]
HEAD_RINGS = [
    (0, 2.035, -1.040, 0.060, 0.065),
    (0, 1.985, -1.120, 0.098, 0.128),
    (0, 1.890, -1.215, 0.095, 0.122),
    (0, 1.790, -1.315, 0.066, 0.080),
    (0, 1.700, -1.400, 0.060, 0.070),
    (0, 1.645, -1.452, 0.058, 0.062),
    (0, 1.615, -1.482, 0.030, 0.032),
]


def leg_rings(front, side):
    x = side * (FORE["x"] if front else HIND["x"])
    if front:
        return [
            (x * 0.95, 1.30, -0.54, 0.085, 0.150),
            (x * 1.02, 1.08, -0.545, 0.095, 0.130),
            (x, 0.90, -0.56, 0.072, 0.092),
            (x, 0.70, -0.575, 0.054, 0.062),
            (x, 0.575, -0.590, 0.062, 0.070),
            (x, 0.49, -0.575, 0.043, 0.047),
            (x, 0.32, -0.570, 0.038, 0.041),
            (x, 0.195, -0.575, 0.054, 0.060),
            (x, 0.12, -0.600, 0.041, 0.043),
            (x, 0.075, -0.615, 0.048, 0.050),
        ]
    return [
        (x * 0.70, 1.40, 0.55, 0.100, 0.160),
        (x * 0.98, 1.20, 0.57, 0.125, 0.205),
        (x * 1.05, 0.99, 0.56, 0.100, 0.150),
        (x, 0.82, 0.68, 0.063, 0.090),
        (x, 0.665, 0.790, 0.054, 0.078),
        (x, 0.56, 0.755, 0.043, 0.052),
        (x, 0.36, 0.720, 0.039, 0.044),
        (x, 0.20, 0.700, 0.054, 0.062),
        (x, 0.12, 0.665, 0.042, 0.044),
        (x, 0.075, 0.650, 0.050, 0.052),
    ]


def body_mesh(seg, per):
    m = Mesh()
    m.loft(BODY_RINGS, seg + 4, per, 0.9, narrow_top=0.12)
    m.loft(NECK_RINGS, seg, per, 0.92)
    m.loft(HEAD_RINGS, seg, per, 0.88)
    # jaw and brow, so the head reads as a horse's from the side and from the front
    m.ball((0, 1.915, -1.145), (0.092, 0.105, 0.105), seg, 6)
    for s in (-1, 1):
        m.ball((s * 0.055, 1.955, -1.180), (0.045, 0.042, 0.055), 8, 5)
        m.ball((s * 0.036, 1.655, -1.455), (0.036, 0.036, 0.040), 8, 5)
        # shoulder and haunch muscles
        m.ball((s * 0.155, 1.18, -0.52), (0.115, 0.215, 0.155), seg, 6)
        m.ball((s * 0.165, 1.28, 0.58), (0.130, 0.225, 0.205), seg, 6)
    for front in (True, False):
        for side in (-1, 1):
            m.loft(leg_rings(front, side), seg, per, 1.0)
    return m


def extras(detail):
    """ears, eyes, nostrils and hooves: added on top of the welded skin"""
    out = []
    seg = [8, 6, 4][detail]
    for s in (-1, 1):
        ear = Mesh()
        ear.loft([(s * 0.058, 2.045, -1.070, 0.030, 0.026), (s * 0.072, 2.125, -1.060, 0.028, 0.018),
                  (s * 0.082, 2.195, -1.070, 0.004, 0.004)], seg, 1, 1.0)
        out.append((ear, lambda p, n: coat(0.95, 0.0), "neck"))
        if detail < 2:
            eye = Mesh()
            eye.ball((s * 0.091, 1.945, -1.195), (0.017, 0.021, 0.026), 8, 5)
            out.append((eye, lambda p, n: EYE, "neck"))
        if detail == 0:
            nostril = Mesh()
            nostril.ball((s * 0.045, 1.655, -1.480), (0.012, 0.018, 0.012), 6, 4)
            out.append((nostril, lambda p, n: EYE, "neck"))
    for front in (True, False):
        for side in (-1, 1):
            j = FORE if front else HIND
            z = -0.615 if front else 0.650
            x = side * j["x"]
            hoof = Mesh()
            hoof.loft([(x, 0.088, z, 0.050, 0.053), (x, 0.045, z - 0.012, 0.064, 0.068), (x, 0.0, z - 0.022, 0.072, 0.080)], seg + 2, 1, 1.0)
            out.append((hoof, lambda p, n: HOOF, ("fore" if front else "hind", side)))
    return out


def mane_and_tail(detail):
    out = []
    n_locks = [13, 7, 4][detail]
    crest = catmull([(0, 2.085, -1.075), (0, 2.045, -0.985), (0, 1.885, -0.860), (0, 1.690, -0.700), (0, 1.590, -0.555)], 6)
    mane = Mesh()
    for i in range(n_locks):
        t0 = i / n_locks
        t1 = (i + 1.35) / n_locks
        a = crest[min(len(crest) - 1, int(t0 * (len(crest) - 1)))]
        b = crest[min(len(crest) - 1, int(t1 * (len(crest) - 1)))]
        drop = 0.17 + 0.07 * math.sin(i * 2.4) + 0.05 * math.sin(t0 * math.pi)
        side = 0.115 + 0.025 * t0
        mid_a = add(a, (side * 0.8, -drop * 0.35, 0.015))
        mid_b = add(b, (side * 0.8, -drop * 0.35, 0.015))
        tip = add(mul(add(a, b), 0.5), (side + 0.015, -drop, 0.075))
        mane.sheet([[add(a, (-0.025, 0.005, 0)), add(b, (-0.025, 0.005, 0))], [add(a, (0.03, 0.035, 0)), add(b, (0.03, 0.035, 0))],
                    [mid_a, mid_b], [tip, add(tip, (0, 0.005, 0.012))]])
    out.append((mane, lambda p, n: coat(0.9 + 0.1 * math.sin(p[2] * 40), 0.5), "neck"))
    fore = Mesh()
    fore.loft([(0, 2.085, -1.075, 0.045, 0.018), (0.012, 2.06, -1.17, 0.036, 0.016), (0.03, 1.985, -1.235, 0.006, 0.004)], [8, 6, 4][detail], [3, 2, 1][detail])
    out.append((fore, lambda p, n: coat(0.95, 0.5), "neck"))
    # the dock, then locks of hair falling from it
    tail = Mesh()
    tail.loft([(0, 1.43, 0.86, 0.048, 0.048), (0, 1.425, 0.99, 0.052, 0.052), (0, 1.33, 1.08, 0.050, 0.046)], [10, 7, 5][detail], [3, 2, 1][detail], caps=False)
    out.append((tail, lambda p, n: coat(0.92, 0.5), "tail"))
    locks = [[(0.0, 0.0, 0.0, 1.0), (-0.075, 0.07, -0.035, 0.8), (0.078, 0.11, -0.02, 0.75), (-0.035, 0.02, 0.07, 0.85), (0.04, 0.16, 0.05, 0.7)],
             [(0.0, 0.0, 0.0, 1.35), (-0.07, 0.08, -0.02, 1.0), (0.07, 0.12, 0.0, 0.95)], [(0.0, 0.0, 0.0, 1.9)]][detail]
    for i, (dx, up, dz, size) in enumerate(locks):
        lock = Mesh()
        lock.loft([(0, 1.43, 0.93, 0.030 * size, 0.034 * size), (dx * 0.6, 1.36, 1.10 + dz * 0.5, 0.048 * size, 0.040 * size),
                   (dx, 1.08, 1.17 + dz, 0.058 * size, 0.048 * size), (dx * 1.2, 0.78 + up * 0.5, 1.16 + dz, 0.046 * size, 0.036 * size),
                   (dx * 1.25, 0.48 + up, 1.10 + dz, 0.004, 0.004)], [8, 6, 5][detail], [4, 2, 1][detail])
        out.append((lock, lambda p, n, k=i: coat(0.82 + 0.1 * (k % 3) * 0.5 + 0.1 * math.sin(p[1] * 23 + k), 0.5), "tail"))
    return out


# ------------------------------------------------------------------ rigging

def leg_weights(p, front, side):
    j = FORE if front else HIND
    hy, hz = j["hip"]
    ky, kz = j["knee"]
    fy, fz = j["fet"]
    top = 1.10 if front else 1.16
    w1 = smooth(top + 0.06, top - 0.22, p[1])
    w2 = smooth(ky + 0.07, ky - 0.05, p[1])
    w3 = smooth(fy + 0.045, fy - 0.035, p[1])
    return w1, w2, w3


def rig(p, tag):
    """(limb, w1, w2, w3) for a point; tag says which part it came from"""
    if tag == "neck":
        w = smooth(-0.62, -0.90, p[2])
        return (5, max(0.2, w), smooth(1.80, 1.98, p[1]) if p[2] < -0.95 else 0.0, 0.0)
    if tag == "tail":
        return (6, smooth(1.46, 0.75, p[1]), 0.0, 0.0)
    if tag == "body":
        return (7, 0.0, 0.0, 0.0)
    if isinstance(tag, tuple):
        front = tag[0] == "fore"
        side = tag[1]
        w1, w2, w3 = leg_weights(p, front, side)
        limb = (1 if side < 0 else 2) if front else (3 if side < 0 else 4)
        return (limb, w1, w2, w3)
    # the welded skin: work out where the point is
    x, y, z = p
    for front in (True, False):
        j = FORE if front else HIND
        top = 1.10 if front else 1.16
        zc = j["hip"][1]
        reach = 0.20 if y < 0.9 else 0.16
        zpath = zc
        if not front:
            zpath = 0.56 if y > 0.95 else (0.56 + (0.99 - y) / 0.33 * 0.23 if y > 0.66 else 0.79 - (0.66 - y) / 0.55 * 0.13)
        else:
            zpath = -0.55 if y > 0.9 else -0.585
        inside = abs(z - zpath) < reach and abs(x) > 0.035
        if y < top + 0.06 and inside and (y < 0.88 or abs(x) > 0.09):
            side = -1 if x < 0 else 1
            w1, w2, w3 = leg_weights(p, front, side)
            if y > 0.84:
                # at the shoulder and the haunch the skin stretches between leg and body
                w1 *= smooth(0.07, 0.17, abs(x))
            limb = (1 if side < 0 else 2) if front else (3 if side < 0 else 4)
            return (limb, w1, w2, w3)
    if z < -0.60 and (y > 1.45 or z < -0.90):
        w = smooth(-0.55, -0.92, z) if y < 1.9 else 1.0
        return (5, w, smooth(1.80, 1.98, y) if z < -0.95 else 0.0, 0.0)
    return (7, 0.0, 0.0, 0.0)


def paint_skin(p, n):
    x, y, z = p
    shade = 0.93 + 0.09 * n[1] + 0.025 * math.sin(x * 31 + z * 17) * math.sin(y * 23 + z * 11)
    kind = 0.0
    # points: lower legs, muzzle
    if y < 0.64:
        kind = 0.5 * smooth(0.64, 0.46, y)
    if z < -1.34 and y < 1.80:
        kind = 0.5 * smooth(-1.34, -1.40, z)
    # markings: a blaze down the face, socks
    if z < -1.10 and abs(x) < 0.030 + 0.012 * math.sin(y * 30) and n[2] < -0.25 and n[1] > -0.1 and y > 1.66:
        kind = 1.0
    if y < 0.26 and ((x < 0 and z < 0) or (x > 0 and z > 0)):
        kind = 1.0
    return coat(shade, kind)


# ------------------------------------------------------------------ tack

def ring_at(rings, z):
    """the body's cross section at a given z: centre height, half width, half height"""
    path = catmull(rings, 8)
    path = sorted(path, key=lambda r: r[2])
    for i in range(len(path) - 1):
        a, b = path[i], path[i + 1]
        if a[2] <= z <= b[2]:
            t = (z - a[2]) / ((b[2] - a[2]) or 1)
            return (a[1] + (b[1] - a[1]) * t, a[3] + (b[3] - a[3]) * t, a[4] + (b[4] - a[4]) * t)
    r = path[0] if z < path[0][2] else path[-1]
    return (r[1], r[3], r[4])


def drape(z0, z1, nz, na, a0, a1, off, wave=0.0, hem_y=None):
    """a cloth over the back from z0 to z1, hanging down both sides between angles a0..a1 (from the
    top, radians); below the widest point it falls straight, to `hem_y` with a scalloped edge"""
    rows = []
    for i in range(nz + 1):
        z = z0 + (z1 - z0) * i / nz
        cy, w, h = ring_at(BODY_RINGS, z)
        # the muscles of shoulder and haunch stand proud of the barrel
        w += 0.045 * math.exp(-((z + 0.52) / 0.16) ** 2) + 0.05 * math.exp(-((z - 0.58) / 0.2) ** 2)
        row = []
        for k in range(na + 1):
            u = -1.0 + 2.0 * k / na
            a = abs(u) * a1
            s = 1 if u >= 0 else -1
            if a <= math.pi / 2:
                x = s * (w + off) * math.sin(a) * (1.0 - 0.1 * max(0.0, math.cos(a)))
                y = cy + (h + off) * math.cos(a)
            else:
                f = (a - math.pi / 2) / max(0.001, a1 - math.pi / 2)
                low = hem_y if hem_y is not None else cy - (h + off) * math.sin(a1 - math.pi / 2)
                scallop = wave * abs(math.sin(i * math.pi * 2.5 / max(1, nz) * 2.0))
                y = cy + (low + scallop - cy) * f
                x = s * (w + off + 0.035 * f)
            row.append((x, y, z))
        rows.append(row)
    return rows


def hemmed(rows, width, tag, field=None, hem=None):
    """a draped cloth with a crisp border at both ends of every row: the border is a strip of its
    own, so the two colours never blend into each other"""
    field = field or TEAM
    hem = hem or ACCENT
    wide = []
    for row in rows:
        line = list(row)
        for end, inner in ((0, 1), (len(row) - 1, len(row) - 2)):
            a, b = row[end], row[inner]
            d = math.dist(a, b) or 1.0
            t = min(0.9, width / d)
            line[inner] = tuple(a[k] + (b[k] - a[k]) * t for k in range(3))
        wide.append(line)
    out = []
    for cut, colour in ((slice(0, 2), hem), (slice(1, len(wide[0]) - 1), field), (slice(len(wide[0]) - 2, len(wide[0])), hem)):
        m = Mesh()
        m.sheet([r[cut] for r in wide])
        out.append((m, lambda p, n, c=colour: c, tag))
    return out


def sheet_part(rows, colour, tag="body", both=True):
    m = Mesh()
    m.sheet(rows)
    return (m, (lambda p, n: colour) if not callable(colour) else colour, tag)


def band(points, r, seg=6, flat=1.0):
    m = Mesh()
    m.loft([(p[0], p[1], p[2], r, r * flat) for p in points], seg, 1, 1.0)
    return m


def blanket(detail):
    """the saddle cloth: company colour with an accent hem (not under the long cloth)"""
    nz, na = [(8, 12), (5, 8), (3, 6)][detail]
    return hemmed(drape(-0.36, 0.40, nz, na, 0.0, 1.95, 0.018), 0.05, "body")


def saddle(detail):
    out = []
    seat = Mesh()
    seat.loft([(0, 1.500, 0.30, 0.150, 0.035), (0, 1.545, 0.22, 0.165, 0.052), (0, 1.505, 0.04, 0.170, 0.045),
               (0, 1.515, -0.14, 0.150, 0.045), (0, 1.585, -0.25, 0.090, 0.062)], [14, 10, 6][detail], [3, 2, 1][detail], 0.85)
    out.append((seat, lambda p, n: LEATHER, "body"))
    cantle = Mesh()
    cantle.loft([(0, 1.54, 0.27, 0.15, 0.030), (0, 1.65, 0.31, 0.12, 0.020), (0, 1.69, 0.32, 0.07, 0.012)], [10, 8, 4][detail])
    out.append((cantle, lambda p, n: DARKLEATHER, "body"))
    if detail < 1:
        for s in (-1, 1):
            iron = [(s * 0.325, 1.00, -0.20), (s * 0.325, 0.925, -0.255), (s * 0.325, 0.915, -0.19), (s * 0.325, 0.925, -0.125), (s * 0.325, 1.00, -0.20)]
            out.append((band(iron, 0.012, 5), lambda p, n: IRON, "body"))
    return out


def straps(detail):
    """flaps, girth, breast strap and stirrup leathers: hidden under the long cloth"""
    out = []
    if detail < 1:
        for s in (-1, 1):
            flap = drape(-0.22, 0.16, 3, 8, 0.0, 1.9, 0.034)
            side_rows = [[q for q in row if q[0] * s > 0.12] for row in flap]
            side_rows = [r for r in side_rows if r]
            n = min(len(r) for r in side_rows)
            out.append(sheet_part([r[:n] if s < 0 else r[-n:] for r in side_rows], DARKLEATHER))
        # girth and breast strap
        girth = [(math.sin(a) * 0.30, 1.16 - math.cos(a) * 0.33, -0.18) for a in [i * math.pi / 9 - math.pi / 2 * 1.5 for i in range(0, 28)] if math.cos(a) > -0.25]
        out.append((band(girth, 0.018), lambda p, n: DARKLEATHER, "body"))
        for s in (-1, 1):
            out.append((band([(s * 0.17, 1.44, -0.34), (s * 0.275, 1.30, -0.58), (s * 0.225, 1.16, -0.80), (0, 1.12, -0.885)], 0.016), lambda p, n: DARKLEATHER, "body"))
            # stirrup leather and iron
            out.append((band([(s * 0.20, 1.45, -0.05), (s * 0.315, 1.16, -0.17), (s * 0.325, 1.00, -0.20)], 0.012), lambda p, n: DARKLEATHER, "body"))
    return out


def bridle(detail):
    out = []
    if detail > 0:
        return out
    col = lambda p, n: DARKLEATHER
    for s in (-1, 1):
        out.append((band([(s * 0.075, 2.04, -1.085), (s * 0.108, 1.93, -1.165), (s * 0.085, 1.79, -1.325), (s * 0.068, 1.70, -1.405)], 0.011), col, "neck"))
        out.append((band([(s * 0.070, 1.70, -1.405), (s * 0.150, 1.60, -1.08), (s * 0.165, 1.63, -0.62), (s * 0.12, 1.70, -0.30)], 0.009), col, "neck"))
        bit = Mesh()
        bit.ball((s * 0.070, 1.69, -1.405), (0.012, 0.026, 0.026), 8, 4)
        out.append((bit, lambda p, n: IRON, "neck"))
    for y, z, rx, ry in ((1.755, -1.355, 0.080, 0.090), (1.99, -1.135, 0.104, 0.130)):
        loop = []
        for i in range(13):
            a = i * 2 * math.pi / 12
            loop.append((math.sin(a) * rx, y + math.cos(a) * ry * 0.72, z - math.cos(a) * ry * 0.68))
        out.append((band(loop, 0.010), col, "neck"))
    return out


def caparison(detail):
    """the long cloth of a knight's horse: over the rump, the chest and the neck"""
    out = []
    nz, na = [(20, 18), (11, 12), (6, 8)][detail]
    body = drape(-0.82, 0.93, nz, na, 0.0, 2.55, 0.030, 0.05, 0.62)
    out += hemmed(body, 0.085, "caparison")
    # the chest cloth closes the front
    chest = []
    for j, (y, w, z) in enumerate([(1.46, 0.185, -0.86), (1.25, 0.215, -0.955), (0.98, 0.235, -0.92), (0.74, 0.250, -0.878), (0.66, 0.255, -0.865)]):
        chest.append([(math.sin(a) * w, y - 0.02 * math.cos(a), z + (1 - math.cos(a)) * 0.20) for a in [(-1 + 2 * k / 6) * 1.5 for k in range(7)]])
    for rows, colour in ((chest[:4], TEAM), (chest[3:], ACCENT)):
        c = Mesh()
        c.sheet(rows)
        out.append((c, lambda p, n, k=colour: k, "caparison"))
    neck = Mesh()
    neck.loft([(0, 1.36, -0.66, 0.180, 0.292), (0, 1.55, -0.79, 0.142, 0.248), (0, 1.74, -0.91, 0.116, 0.200), (0, 1.90, -1.005, 0.100, 0.156)],
              [14, 10, 6][detail], [3, 2, 1][detail], 0.92, caps=False)
    out.append((neck, lambda p, n: TEAM, "neck"))
    hood = Mesh()
    hood.loft([(0, 2.045, -1.060, 0.075, 0.062), (0, 1.99, -1.125, 0.112, 0.140), (0, 1.885, -1.222, 0.110, 0.134), (0, 1.79, -1.318, 0.080, 0.094),
               (0, 1.73, -1.378, 0.072, 0.082)], [12, 8, 6][detail], [2, 1, 1][detail], 0.9, caps=False)
    out.append((hood, lambda p, n: ACCENT if abs(p[0]) < 0.03 and n[1] > 0 else TEAM, "neck"))
    if detail < 2:
        for s in (-1, 1):
            eye = Mesh()
            eye.ball((s * 0.108, 1.945, -1.20), (0.012, 0.030, 0.036), 8, 4)
            out.append((eye, lambda p, n: EYE, "neck"))
    return out


def headplate(detail):
    """steel for the head and neck of the heavy horse: chanfron and crinet"""
    out = []
    seg = [14, 10, 6][detail]
    per = [3, 2, 1][detail]
    chan = Mesh()
    chan.loft([(0, 2.075, -1.075, 0.050, 0.022), (0, 2.035, -1.175, 0.092, 0.040), (0, 1.915, -1.295, 0.078, 0.036), (0, 1.78, -1.40, 0.050, 0.028),
               (0, 1.70, -1.468, 0.040, 0.020)], seg, per, 0.8)
    out.append((chan, lambda p, n: GOLD if abs(p[0]) < 0.014 and n[1] > 0 else IRON, "neck"))
    if detail < 2:
        spike = Mesh()
        spike.loft([(0, 2.045, -1.19, 0.022, 0.022), (0, 2.09, -1.29, 0.003, 0.003)], 6)
        out.append((spike, lambda p, n: GOLD, "neck"))
    # overlapping lames down the crest of the neck
    n_lames = [7, 5, 3][detail]
    path = catmull([(0, 2.05, -1.07, 0.098, 0.05), (0, 1.88, -0.93, 0.118, 0.07), (0, 1.68, -0.77, 0.138, 0.08), (0, 1.52, -0.60, 0.165, 0.09)], 8)
    for i in range(n_lames):
        a = path[int(i / n_lames * (len(path) - 1))]
        b = path[min(len(path) - 1, int((i + 1.2) / n_lames * (len(path) - 1)))]
        lame = Mesh()
        lame.loft([(a[0], a[1] + 0.012, a[2] + 0.02, a[3], a[4]), (b[0], b[1] + 0.03, b[2] + 0.02, b[3] * 1.05, b[4] * 1.08)], seg, 1, 0.75, caps=False)
        shade = IRON if i % 2 == 0 else IRON_DARK
        out.append((lame, lambda p, n, c=shade: c, "neck"))
    return out


def plate(detail):
    """peytral and crupper, for a horse in iron without the long cloth"""
    out = []
    peytral = []
    for y, w, z, off in [(1.40, 0.20, -0.885, 0.0), (1.22, 0.245, -0.975, 0.0), (1.02, 0.225, -0.925, 0.0)]:
        peytral.append([(math.sin(a) * w, y, z + (1 - math.cos(a)) * 0.27) for a in [(-1 + 2 * k / 8) * 1.55 for k in range(9)]])
    m = Mesh()
    m.sheet(peytral)
    out.append((m, lambda p, n: GOLD if p[1] < 1.05 else IRON, "body"))
    crupper = drape(0.42, 0.94, [6, 4, 2][detail], [12, 8, 6][detail], 0.0, 1.9, 0.040)
    c = Mesh()
    c.sheet(crupper)
    out.append((c, lambda p, n: GOLD if p[1] < 1.14 else IRON, "body"))
    return out


# ------------------------------------------------------------------ assembly and export

class Part:
    def __init__(self):
        self.pos = []
        self.nrm = []
        self.col = []
        self.uv2 = []
        self.idx = []

    def add(self, verts, normals, tris, paint, tag):
        base = len(self.pos)
        for p, n in zip(verts, normals):
            self.pos.append(p)
            self.nrm.append(n)
            self.col.append(paint(p, n))
            if tag == "caparison":
                limb, w1, w2, w3 = (7, 0.0, 0.0, 0.0)
            else:
                limb, w1, w2, w3 = rig(p, tag)
            self.uv2.append((limb + min(1.0, w1) * 0.5, math.floor(min(1.0, w2) * 100) + min(1.0, w3) * 0.5))
        # Godot's front faces wind clockwise
        for a, b, c in tris:
            self.idx.extend((base + a, base + c, base + b))

    def add_list(self, items):
        for mesh, paint, tag in items:
            v, n, f = raw(mesh)
            self.add(v, n, f, paint, tag)

    def bytes(self):
        out = struct.pack("<II", len(self.pos), len(self.idx))
        for p in self.pos:
            out += struct.pack("<3f", *p)
        for n in self.nrm:
            out += struct.pack("<3f", *n)
        for c in self.col:
            out += struct.pack("<4B", *[int(round(min(1, max(0, q)) * 255)) for q in c])
        for u in self.uv2:
            out += struct.pack("<2f", *u)
        out += struct.pack("<%dI" % len(self.idx), *self.idx)
        return out


def build():
    parts = {}
    targets = [3400, 1100, 300]
    for lod in range(3):
        horse = Part()
        if lod < 2:
            v, n, f = weld(body_mesh([14, 10][lod], [3, 2][lod]), [0.017, 0.024][lod], [5, 3][lod], targets[lod])
            horse.add(v, n, f, paint_skin, "skin")
        else:
            m = Mesh()
            m.loft([BODY_RINGS[i] for i in (0, 2, 4, 6, 8, 9)], 6, 1, 0.9)
            m.loft([NECK_RINGS[i] for i in (0, 2, 4)], 5)
            m.loft([HEAD_RINGS[i] for i in (0, 2, 5)], 4)
            v, n, f = raw(m)
            horse.add(v, n, f, paint_skin, "skin")
            for front in (True, False):
                for side in (-1, 1):
                    leg = Mesh()
                    leg.loft([leg_rings(front, side)[i] for i in (0, 2, 4, 6, 9)], 4)
                    v, n, f = raw(leg)
                    horse.add(v, n, f, paint_skin, ("fore" if front else "hind", side))
        horse.add_list(extras(lod))
        parts["body/%d" % lod] = horse
        for name, maker in (("mane", mane_and_tail), ("blanket", blanket), ("saddle", saddle), ("straps", straps), ("bridle", bridle), ("caparison", caparison), ("plate", plate), ("headplate", headplate)):
            p = Part()
            p.add_list(maker(lod))
            parts["%s/%d" % (name, lod)] = p
    return parts


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/horse.bin"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    parts = build()
    head = []
    blob = b""
    for name, p in parts.items():
        data = p.bytes()
        head.append({"name": name, "at": len(blob), "len": len(data)})
        blob += data
        print("%-14s verts %5d  tris %5d" % (name, len(p.pos), len(p.idx) // 3))
    meta = json.dumps(head).encode()
    with open(out, "wb") as f:
        f.write(struct.pack("<I", len(meta)))
        f.write(meta)
        f.write(blob)
    print("written", out)


if __name__ == "__main__":
    main()
