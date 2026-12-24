"""
make_props.py - the scenery of the castle that was still made of blocks (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_props.py -- <out_dir>

The developer's rule (2026-11-05): "mesh models, not blocks"; (2026-12-24): "look at the areas, complete them, make them
again with more precision". Walking the nine areas showed what was still a box or a stack of cylinders: the sharpened
stakes and the palisade (square heads), the dead trees (four thick pipes), the kings of the forecourt (a barrel with two
blocks for arms), the fire baskets, the tents, the solid wheels, the royal carriage (a box), the tower roofs (nine discs),
the flags (a flat board), the hedges and the broken masonry.

One unit is one stud, +Y up, a model's front is -Z, its foot (or its natural hinge) is the origin. Every object is one
mesh with one material: Studio gives it the game's own material (tools/DressProps.luau). Budgets: a small prop up to
1,500 triangles, a tree up to 6,000, the statue 15,000 (one of it, used six times).
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "props_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(1224)
bpy.ops.wm.read_factory_settings(use_empty=True)

M = {
    "wood": material("wood", srgb(120, 92, 64), 0, 0.8),
    "bark": material("bark", srgb(74, 64, 56), 0, 0.95),
    "stone": material("stone", srgb(140, 136, 128), 0, 0.9),
    "iron": material("iron", srgb(52, 50, 50), 1, 0.6),
    "coal": material("coal", srgb(30, 27, 26), 0, 0.95),
    "canvas": material("canvas", srgb(176, 158, 124), 0, 0.95),
    "tile": material("tile", srgb(74, 60, 50), 0, 0.9),
    "red": material("red", srgb(110, 30, 34), 0, 0.9),
    "gold": material("gold", srgb(196, 160, 90), 1, 0.4),
    "straw": material("straw", srgb(150, 130, 88), 0, 1),
    "twig": material("twig", srgb(84, 72, 54), 0, 1),
    "marker": material("marker", (1, 0, 1), 0, 1),
}
made = []


def finish(name, bm, mat, angle=38, smooth=True):
    if all(len(e.link_faces) == 2 for e in bm.edges) and bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)          # a closed solid that came out inside out
    ob = new_obj(name, bm, M[mat], smooth)
    ob.data.validate()
    if smooth:
        ob.data.set_sharp_from_angle(angle=math.radians(angle))
    made.append(ob)
    return ob


def n1(x, y=0.0, z=0.0):
    return noise.noise(Vector((x, y, z)))


# --- logs ---------------------------------------------------------------------------------------------------------

def log(h, r, point, seg=10, seed=0, tip=0.05, facets=5):
    """An upright log from y=0 to y=h, the top `point` studs hewn to a point by an axe (a few flat cuts, not a cone)."""
    bm = bmesh.new()
    rings = []
    ys = [0, h * 0.18, h * 0.42, h * 0.68, h - point]
    bend = 0.04 * h / 8
    for j, y in enumerate(ys):
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            rr = r * (1 + 0.09 * n1(math.cos(a) * 1.3 + seed * 7.1, math.sin(a) * 1.3, y * 0.35 + seed)) * (1.06 - 0.09 * y / h)
            cx = bend * math.sin(y / h * math.pi + seed)
            ring.append(bm.verts.new(B((cx + rr * math.cos(a), y, rr * math.sin(a)))))
        rings.append(ring)
    # the hewn point: cuts of unequal length, so the rim of the log is a broken line
    cut = [random.uniform(0.0, 0.32) for _ in range(facets)]
    for frac, scale in ((0.45, 0.6), (0.86, 0.2)):
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            f = a / (2 * math.pi) * facets
            i = int(f) % facets
            mid = (i + 0.5) / facets * 2 * math.pi
            flat = math.cos(math.pi / facets) / max(math.cos(a - mid), 0.35)       # a polygon, not a circle
            ring.append(bm.verts.new(B((r * scale * flat * math.cos(a), h - point * (1 - frac) - cut[i] * point * (1 - frac) * 0.4,
                                        r * scale * flat * math.sin(a)))))
        rings.append(ring)
    top = bm.verts.new(B((r * tip, h, -r * tip)))
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    for k in range(seg):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % seg], top))
    bm.faces.new(list(reversed(rings[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


finish("Stake_A", log(7.0, 0.29, 1.5, 9, 1), "wood", 30)
finish("Stake_B", log(7.0, 0.29, 1.9, 9, 2), "wood", 30)
finish("Pale_A", log(10.0, 0.62, 1.7, 11, 3), "wood", 30)
finish("Pale_B", log(10.0, 0.62, 2.2, 11, 4), "wood", 30)


# --- dead trees ---------------------------------------------------------------------------------------------------

def tree(name, height, trunk_r, lean, spread, seed, snag=False):
    rnd = random.Random(seed)
    tubes = []

    def limb(p, d, length, r, depth):
        """One limb: a wandering, tapering tube; returns nothing, spawns its children along itself."""
        steps = max(4, int(length / (1.6 if depth == 0 else 1.1)))
        steps = min(steps, 9 if depth == 0 else 7)
        pts, rad = [Vector(p)], [r]
        d = Vector(d).normalized()
        for i in range(1, steps + 1):
            u = i / steps
            wander = 0.10 if depth == 0 else 0.30
            d = (d + Vector((rnd.uniform(-1, 1), rnd.uniform(-0.5, 0.8), rnd.uniform(-1, 1))) * wander).normalized()
            if depth > 0:
                d = (d + Vector((0, 0.10, 0))).normalized()
            pts.append(pts[-1] + d * (length / steps))
            end = 0.62 if depth == 0 else 0.22
            rad.append(r * (1 + (end - 1) * u ** 0.9) * rnd.uniform(0.93, 1.07))
        seg = (11, 8, 6, 4, 3)[min(depth, 4)]
        if depth == 0:
            # the flare of the foot
            pts.insert(1, pts[0].lerp(pts[1], 0.28))
            rad.insert(1, r * 1.12)
            rad[0] = r * 1.55
        tubes.append(tube(pts, rad, seg=seg))
        if depth >= 4 or r < 0.05:
            return pts, rad
        # children: from the outer part of the limb, each to its own side
        count = {0: spread, 1: rnd.randint(3, 4), 2: rnd.randint(2, 4), 3: rnd.randint(2, 3)}[depth]
        turn = rnd.uniform(0, math.tau)
        for c in range(count):
            u = (0.62 + 0.38 * (c + 0.6) / count) if depth == 0 else (0.35 + 0.65 * (c + 0.7) / count)
            i = min(int(u * (len(pts) - 1)), len(pts) - 2)
            f = u * (len(pts) - 1) - i
            at = pts[i].lerp(pts[i + 1], f)
            axis = (pts[i + 1] - pts[i]).normalized()
            turn += 2.4 + rnd.uniform(-0.4, 0.4)
            side = axis.orthogonal().normalized()
            side = Matrix.Rotation(turn, 3, axis) @ side
            open_ = rnd.uniform(0.75, 1.25) if depth else rnd.uniform(0.6, 1.0)
            nd = (axis + side * open_ + Vector((0, 0.25, 0))).normalized()
            rr = rad[min(i, len(rad) - 1)] * rnd.uniform(0.5, 0.68)
            ll = length * rnd.uniform(0.5, 0.72) if depth else height * rnd.uniform(0.32, 0.5)
            limb(at - nd * rr * 0.3, nd, ll, rr, depth + 1)
        return pts, rad

    trunk_len = height * (0.42 if not snag else 0.8)
    limb((0, -0.4, 0), Vector((lean, 1, lean * 0.4)), trunk_len, trunk_r, 0)
    # roots that run along the ground and go under it
    for k in range(6):
        a = k / 6 * math.tau + rnd.uniform(-0.35, 0.35)
        L = trunk_r * rnd.uniform(2.6, 4.2)
        out = Vector((math.cos(a), 0, math.sin(a)))
        side = Vector((-out.z, 0, out.x)) * rnd.uniform(-0.5, 0.5)
        pts = [Vector((0, trunk_r * 1.5, 0)) + out * trunk_r * 0.55,
               Vector((0, trunk_r * 0.55, 0)) + out * trunk_r * 1.25,
               Vector((0, trunk_r * 0.16, 0)) + out * L * 0.62 + side * trunk_r,
               Vector((0, -0.35, 0)) + out * L + side * trunk_r * 2]
        tubes.append(tube(pts, [trunk_r * 0.5, trunk_r * 0.42, trunk_r * 0.26, trunk_r * 0.08], seg=6))
    bm = merge(tubes)
    # bark: a slow lump and a fine ridge that runs up the wood
    bm.normal_update()
    for v in bm.verts:
        p = R(v.co)
        k = 0.05 * n1(p.x * 1.4 + seed, p.y * 0.35, p.z * 1.4) + 0.025 * n1(p.x * 5, p.y * 0.8, p.z * 5)
        v.co += v.normal * k
    ob = finish(name, bm, "bark", 60)
    return ob


tree("DeadTree_A", 24, 1.15, 0.10, 4, 11)
tree("DeadTree_B", 20, 0.95, -0.22, 3, 27)
tree("DeadTree_C", 26, 1.35, 0.03, 5, 35)


# --- the kings of the forecourt ------------------------------------------------------------------------------------

def remesh(bm, voxel, smooth_it, tris):
    ob = new_obj("tmp_remesh", bm, None, True)
    m = ob.modifiers.new("r", "REMESH")
    m.mode = "VOXEL"
    m.voxel_size = voxel
    s = ob.modifiers.new("s", "SMOOTH")
    s.iterations = smooth_it
    s.factor = 0.5
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    count = sum(len(p.vertices) - 2 for p in me.polygons)
    ob.modifiers.clear()
    ob.data = me
    d = ob.modifiers.new("d", "DECIMATE")
    d.ratio = min(1.0, tris / count)
    dg = bpy.context.evaluated_depsgraph_get()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    out = bmesh.new()
    out.from_mesh(me2)
    bpy.data.objects.remove(ob, do_unlink=True)
    return out


def ring_loft(rows, seg=40, fold=None):
    """rows: (y, rx, rz, cz) ellipses about the Y axis; fold(a, v) -> a factor on the radius."""
    def f(u, v):
        i = v * (len(rows) - 1)
        k = min(int(i), len(rows) - 2)
        t = i - k
        t = t * t * (3 - 2 * t)
        y, rx, rz, cz = [rows[k][q] * (1 - t) + rows[k + 1][q] * t for q in range(4)]
        a = u * math.tau
        w = fold(a, y) if fold else 1
        return Vector((rx * w * math.sin(a), y, cz - rz * w * math.cos(a)))
    return grid_surface(f, seg, (len(rows) - 1) * 4, closed_u=True, cap=True)


def king():
    parts = []

    def folds(a, y):
        k = max(0.0, min(1.0, (6.0 - y) / 6.0))
        return 1 + k * (0.075 * math.cos(9 * a + 0.6 * math.sin(2 * a)) + 0.03 * math.cos(17 * a + 1))
    parts.append(ring_loft([(0.0, 1.55, 1.3, 0.05), (0.5, 1.5, 1.24, 0.05), (2.4, 1.24, 1.0, 0), (4.2, 1.04, 0.82, 0), (5.3, 0.95, 0.72, 0),
                            (6.2, 1.15, 0.82, 0), (7.0, 1.34, 0.86, 0.02), (7.55, 1.3, 0.72, 0.06), (7.95, 0.72, 0.56, 0.06), (8.3, 0.42, 0.42, 0)], 72, folds))
    # belt with its long end
    parts.append(ring_loft([(5.1, 1.02, 0.78, 0), (5.2, 1.08, 0.84, 0), (5.42, 1.08, 0.84, 0), (5.52, 1.02, 0.78, 0)], 40))
    parts.append(box((0.38, 3.9, -0.95), (0.26, 2.4, 0.16)))
    # the mantle: over the shoulders and down the back to the ground, open in front
    def mantle(u, v):
        a = math.radians(58 + (360 - 116) * u)
        y = 7.75 - 7.6 * v
        w = 1.22 + 0.62 * v ** 0.8 + (0.10 + 0.06 * v) * math.cos(8 * a)
        sh = 1 - 0.52 * max(0, 1 - v / 0.07)
        return Vector((w * sh * 1.12 * math.sin(a), y, 0.12 + 0.2 * v - w * sh * 0.92 * math.cos(a)))
    parts.append(thicken(grid_surface(mantle, 80, 36), 0.16))
    # collar of fur
    parts.append(ring_loft([(7.45, 1.36, 0.95, 0.06), (7.75, 1.3, 0.95, 0.06), (8.05, 0.86, 0.72, 0.06), (8.15, 0.6, 0.55, 0.05)], 48,
                           lambda a, y: 1 + 0.04 * math.sin(13 * a) * math.sin(5 * y)))
    # arms: the sleeves wide at the wrist, the hands one over the other on the pommel
    for s in (-1, 1):
        parts.append(tube([(1.18 * s, 7.35, 0.0), (1.52 * s, 6.5, -0.12), (1.5 * s, 5.75, -0.42), (0.95 * s, 5.5, -1.02), (0.42 * s, 5.5, -1.3)],
                          [0.42, 0.44, 0.42, 0.46, 0.5], seg=14))
        parts.append(ball((0.16 * s, 5.55 + 0.1 * s, -1.42), 0.27, 12, (1.15, 0.8, 1)))
        for f in range(4):
            parts.append(tube([(0.3 * s - 0.0, 5.66 + 0.1 * s - f * 0.09, -1.6), (0.02 * s, 5.68 + 0.1 * s - f * 0.09, -1.7), (-0.2 * s, 5.64 + 0.1 * s - f * 0.09, -1.62)],
                              [0.06, 0.065, 0.055], seg=6))
    # the sword, point down
    parts.append(tube([(0, 6.15, -1.42), (0, 5.0, -1.42)], [0.12, 0.12], seg=8))
    parts.append(ball((0, 6.28, -1.42), 0.24, 12, (1, 0.9, 0.7)))
    parts.append(tube([(-0.98, 4.82, -1.42), (-0.5, 4.95, -1.42), (0, 4.98, -1.42), (0.5, 4.95, -1.42), (0.98, 4.82, -1.42)], [0.1, 0.11, 0.13, 0.11, 0.1], seg=8))
    parts.append(section_loft([(0, [(0.05, -1.4), (0.05, -1.5)])] and [
        (x, [(y0, -1.42 - t) for y0, t in ((4.95, 0.09), (0.55, 0.07), (0.1, 0.03))] + [(y0, -1.42 + t) for y0, t in ((0.1, 0.03), (0.55, 0.07), (4.95, 0.09))])
        for x in (-0.26, -0.1, 0.0, 0.1, 0.26)]))
    # head
    hy = 9.05
    parts.append(ball((0, hy, -0.04), 0.60, 24, (0.86, 1.16, 0.98)))
    parts.append(ball((0, hy - 0.36, -0.16), 0.42, 16, (0.95, 0.9, 1.0)))                     # jaw
    parts.append(tube([(0, hy + 0.16, -0.58), (0, hy - 0.02, -0.73), (0, hy - 0.12, -0.7)], [0.07, 0.11, 0.1], seg=8))      # nose
    parts.append(tube([(-0.36, hy + 0.17, -0.47), (-0.16, hy + 0.23, -0.6), (0, hy + 0.17, -0.62), (0.16, hy + 0.23, -0.6), (0.36, hy + 0.17, -0.47)],
                      [0.07, 0.085, 0.07, 0.085, 0.07], seg=8))                               # brow
    for s in (-1, 1):
        parts.append(ball((0.21 * s, hy - 0.2, -0.52), 0.15, 10, (1, 0.8, 0.8)))             # cheeks
        parts.append(tube([(0.05 * s, hy - 0.25, -0.68), (0.24 * s, hy - 0.34, -0.6), (0.38 * s, hy - 0.55, -0.42)], [0.07, 0.07, 0.05], seg=6))    # moustache
    for k in range(9):                                                                       # beard: locks
        x = (k - 4) * 0.095
        parts.append(tube([(x * 1.1, hy - 0.36, -0.5 + abs(x) * 0.5), (x * 1.15 + 0.03 * math.sin(k * 2), hy - 0.8, -0.76 + abs(x) * 0.5),
                           (x * 0.95, hy - 1.15, -0.98 + abs(x) * 0.4), (x * 0.6, hy - 1.75 + abs(x) * 0.9, -1.04 + abs(x) * 0.3)], [0.13, 0.15, 0.13, 0.04], seg=7))
    for k in range(15):                                                                      # hair to the shoulders
        a = math.radians(80 + 200 * k / 14)
        sx, cz = math.sin(a), -math.cos(a)
        parts.append(tube([(0.42 * sx, hy + 0.5, 0.42 * cz), (0.6 * sx, hy + 0.05, 0.62 * cz), (0.62 * sx, hy - 0.5, 0.66 * cz),
                           (0.74 * sx, hy - 1.02, 0.72 * cz)], [0.15, 0.15, 0.14, 0.07], seg=6))
    # crown: a band and eight leaves
    parts.append(ring_loft([(hy + 0.32, 0.63, 0.7, -0.03), (hy + 0.36, 0.69, 0.76, -0.03), (hy + 0.62, 0.69, 0.76, -0.03), (hy + 0.66, 0.63, 0.7, -0.03)], 40))
    for k in range(8):
        a = k / 8 * math.tau
        sx, cz = math.sin(a), -math.cos(a)
        c = Vector((0.67 * sx, hy + 0.6, -0.03 + 0.74 * cz))
        parts.append(tube([c, c + Vector((0.02 * sx, 0.24, 0.02 * cz)), c + Vector((0.05 * sx, 0.5, 0.05 * cz))], [0.15, 0.12, 0.03], seg=6))
        parts.append(ball(c + Vector((0.04 * sx, 0.5, 0.04 * cz)), 0.07, 8))
    return merge(parts)


finish("Statue_King", remesh(king(), 0.045, 2, 15000), "stone", 65)


# --- the fire basket ----------------------------------------------------------------------------------------------

def basket():
    parts = []
    rim, foot, h0, h1 = 1.35, 0.8, 2.35, 3.5
    def ringat(y, r, t=0.075, seg=24):
        return tube([(r * math.sin(a), y, r * math.cos(a)) for a in [k / seg * math.tau for k in range(seg + 1)]], [t] * (seg + 1), seg=6, cap=False)
    parts += [ringat(h1, rim, 0.09), ringat((h0 + h1) / 2 + 0.1, rim * 0.93, 0.06), ringat(h0, foot, 0.08)]
    for k in range(14):
        a = k / 14 * math.tau
        s, c = math.sin(a), math.cos(a)
        pts = [(foot * s, h0, foot * c), ((foot + 0.36) * s, h0 + 0.22, (foot + 0.36) * c), (rim * 0.95 * s, h0 + 0.62, rim * 0.95 * c),
               (rim * s, h1, rim * c), ((rim + 0.05) * s, h1 + 0.24, (rim + 0.05) * c)]
        parts.append(tube(pts, [0.055, 0.055, 0.055, 0.055, 0.02], seg=5))
    parts.append(lathe_y([(h0 - 0.05, 0.0), (h0 - 0.05, foot), (h0 + 0.03, foot), (h0 + 0.03, 0.0)], 18))
    for k in range(3):                                              # three legs that cross a ring and end in feet
        a = k / 3 * math.tau + 0.3
        s, c = math.sin(a), math.cos(a)
        parts.append(tube([(foot * 0.85 * s, h0 + 0.05, foot * 0.85 * c), (0.62 * s, 1.5, 0.62 * c), (0.95 * s, 0.45, 0.95 * c), (1.28 * s, 0.07, 1.28 * c),
                           (1.5 * s, 0.1, 1.5 * c)], [0.1, 0.09, 0.09, 0.085, 0.05], seg=7))
    parts.append(ringat(1.42, 0.62, 0.05, 18))
    return merge(parts)


def rock(rx, ry, rz, seed, rough=0.22, sub=2):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    for v in bm.verts:
        p = v.co.normalized()
        # a hewn lump: a sphere pushed toward a box, then broken by noise
        box_ = p / max(abs(p.x), abs(p.y), abs(p.z))
        q = p.lerp(box_, 0.62)
        k = 1 + rough * noise.noise(p * 1.7 + Vector((seed * 3.1, seed, 0))) + rough * 0.4 * noise.noise(p * 4.1 + Vector((0, seed, seed)))
        v.co = Vector((q.x * rx * k, q.y * rz * k, q.z * ry * k))
    return bm


finish("Brazier_Iron", basket(), "iron", 45)
coals = []
rnd = random.Random(5)
for k in range(26):
    a, r = rnd.uniform(0, math.tau), 1.02 * math.sqrt(rnd.random())
    bm = rock(rnd.uniform(0.2, 0.34), rnd.uniform(0.14, 0.24), rnd.uniform(0.18, 0.3), k, 0.3, 1)
    rot = Matrix.Rotation(rnd.uniform(0, 6), 3, Vector((rnd.random(), rnd.random(), rnd.random())).normalized())
    y = 3.18 + 0.42 * (1 - (r / 1.1) ** 2) + rnd.uniform(-0.08, 0.08)
    for v in bm.verts:
        v.co = rot @ v.co + B((r * math.cos(a), y, r * math.sin(a)))
    coals.append(bm)
finish("Brazier_Coal", merge(coals), "coal", 25)


# --- broken masonry -------------------------------------------------------------------------------------------------

for i, (a, b, c) in enumerate(((0.5, 0.42, 0.5), (0.5, 0.36, 0.5), (0.5, 0.5, 0.42), (0.46, 0.4, 0.5))):
    finish("Rubble_%s" % "ABCD"[i], rock(a, b, c, 10 + i * 3, 0.26, 2), "stone", 28)


# --- tents ----------------------------------------------------------------------------------------------------------

def ridge_tent(L=10.0, W=8.0, H=5.0):
    """A soldier's ridge tent: ridge along X at height H, eaves at z = +-W/2; the cloth sags between the poles, the hem is
    pegged in scallops, the back is closed and the front hangs open in two flaps tied back."""
    parts = []
    def side(s):
        def f(u, v):
            x = -L / 2 + L * u
            sag = 0.42 * math.sin(math.pi * u) * (1 - v) ** 2
            belly = 0.36 * math.sin(math.pi * v)
            y = H * (1 - v) - sag * 0.8 - belly * 0.55 + 0.05 * math.sin(u * 23 + s) * v
            z = (W / 2) * v ** 0.94 - belly * 0.35 + 0.07 * math.sin(u * 17 + 2 * s) * v
            hem = 0.16 * abs(math.sin(u * math.pi * 5)) * v ** 6
            return Vector((x, max(y + hem, 0.02), s * (z - hem * 0.5)))
        return thicken(grid_surface(f, 30, 14), 0.07)
    parts += [side(1), side(-1)]
    def back(u, v):
        z = (-W / 2 + W * u) * (1 - v)
        return Vector((-L / 2 - 0.32 * math.sin(math.pi * u) * math.sin(math.pi * v) + 0.05 + 0.08 * math.sin(u * 21) * (1 - v), H * v * 0.985, z))
    parts.append(thicken(grid_surface(back, 16, 10), 0.06))
    for s in (-1, 1):
        def flap(u, v, s=s):
            # hangs from the ridge, gathered to the side pole and tied at a third of its height
            top = H * 0.97
            y = top * (1 - v) + 0.05
            edge = (W / 2) * v
            pull = math.exp(-((v - 0.62) / 0.16) ** 2)
            z0 = edge * 0.98
            z1 = edge * (0.30 + 0.62 * pull + 0.20 * v)
            z = z0 + (z1 - z0) * u
            return Vector((L / 2 - 0.05 + 0.34 * math.sin(u * 7 + v * 2) * (0.25 + 0.6 * v) * (1 - pull * 0.8), y, s * z))
        parts.append(thicken(grid_surface(flap, 12, 14), 0.06))
    return merge(parts)


def fallen_tent(L=10.0, W=11.0):
    """The same cloth with its poles down: a low heap that shows the ridge pole under it."""
    def f(u, v):
        x, z = -L / 2 + L * u, -W / 2 + W * v
        e = min(1, 5 * u, 5 * (1 - u), 5 * v, 5 * (1 - v))
        r = 0.95 * math.exp(-(z / 0.8) ** 2) * (0.75 + 0.35 * math.sin(u * 4.5 + 0.6))
        k = 0.42 * n1(x * 0.55, z * 0.8, 3.3) + 0.30 * abs(n1(x * 1.1, z * 1.5, 9.1))
        y = (r + max(k, -0.1) + 0.16) * e + 0.03
        return Vector((x + 0.5 * n1(z * 0.6, 1.7) * (1 - e * 0.4), y, z + 0.45 * n1(x * 0.6, 4.2)))
    return thicken(grid_surface(f, 34, 30), 0.06)


finish("Tent_Canvas", ridge_tent(), "canvas", 70)
finish("Tent_Fallen", fallen_tent(), "canvas", 80)


# --- wheels ---------------------------------------------------------------------------------------------------------

def wheel(r=1.0, spokes=10, w=0.2):
    """A cart wheel in the YZ plane (its axle is X), of radius r: felloes, turned spokes, a hub with its bands."""
    wood, iron = [], []
    seg = 40
    def rim(r0, r1, hw):
        pro = [(-hw, r0), (hw, r0), (hw, r1), (-hw, r1)]
        bm = bmesh.new()
        rings = [[bm.verts.new(B((x, rr * math.sin(a), rr * math.cos(a)))) for x, rr in pro] for a in [k / seg * math.tau for k in range(seg)]]
        for k in range(seg):
            for q in range(4):
                bm.faces.new((rings[k][q], rings[k][(q + 1) % 4], rings[(k + 1) % seg][(q + 1) % 4], rings[(k + 1) % seg][q]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    wood.append(rim(r * 0.80, r * 0.955, w * 0.42))
    iron.append(rim(r * 0.955, r, w * 0.46))
    for k in range(spokes):
        a = k / spokes * math.tau
        s, c = math.sin(a), math.cos(a)
        wood.append(tube([(0, s * r * q, c * r * q) for q in (0.12, 0.3, 0.55, 0.82)], [r * 0.05, r * 0.038, r * 0.03, r * 0.042], seg=6))
    wood.append(transform(lathe_y([(-w * 1.1, 0.0), (-w * 1.1, r * 0.12), (-w * 0.5, r * 0.17), (0, r * 0.19), (w * 0.5, r * 0.17), (w * 1.1, r * 0.12), (w * 1.1, 0.0)], 14),
                          lambda p: Vector((p.y, p.x, p.z))))
    for x in (-w * 0.8, w * 0.8):
        iron.append(transform(lathe_y([(-w * 0.12, r * 0.13), (-w * 0.12, r * 0.165), (w * 0.12, r * 0.165), (w * 0.12, r * 0.13)], 14),
                              lambda p, x=x: Vector((p.y + x, p.x, p.z))))
    for bm in wood + iron:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return merge(wood), merge(iron)


ww, wi = wheel()
finish("Wheel_Wood", ww, "wood", 40)
finish("Wheel_Iron", wi, "iron", 40)


# --- the king's carriage ----------------------------------------------------------------------------------------------

def carriage():
    """Front -Z. The body hangs between the axles: narrow at the floor, wide at the window, a domed roof with a finial."""
    def sect(y):                                     # half width, half length at a height
        pts = [(1.45, 1.25, 2.1), (2.0, 1.75, 2.75), (3.0, 2.2, 3.25), (4.1, 2.35, 3.4), (6.3, 2.45, 3.5)]
        for (y0, a0, b0), (y1, a1, b1) in zip(pts, pts[1:]):
            if y <= y1:
                t = (y - y0) / (y1 - y0)
                return a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
        return pts[-1][1:]
    def ringp(u, w, l, k=5.0):
        a = u * math.tau
        s, c = math.sin(a), math.cos(a)
        return w * math.copysign(abs(s) ** (2 / k), s), l * math.copysign(abs(c) ** (2 / k), c)
    def body(u, v):
        y = 1.45 + 4.85 * v
        w, l = sect(y)
        x, z = ringp(u, w, l)
        return Vector((x, y, z))
    wood, trim, roof, dark = [], [], [], []
    wood.append(grid_surface(body, 48, 12, closed_u=True, cap=True))
    def dome(u, v):
        k = math.cos(v * math.pi / 2)
        x, z = ringp(u, 2.75 * (0.06 + 0.94 * k ** 0.75), 3.8 * (0.06 + 0.94 * k ** 0.75))
        return Vector((x, 6.38 + 1.15 * math.sin(v * math.pi / 2) ** 1.2, z))
    roof.append(grid_surface(dome, 48, 9, closed_u=True, cap=True))
    def belt(y, t, grow=0.03):
        w, l = sect(min(y, 6.3))
        pts = [Vector((p[0], y, p[1])) for p in [ringp(k / 48, w + grow, l + grow) for k in range(49)]]
        return tube(pts, [t] * 49, seg=6, cap=False)
    trim += [belt(1.5, 0.09), belt(3.95, 0.07), belt(6.25, 0.1)]
    ro = [Vector((p[0], 6.42, p[1])) for p in [ringp(k / 48, 2.76, 3.81) for k in range(49)]]
    trim.append(tube(ro, [0.1] * 49, seg=6, cap=False))
    trim.append(lathe_y([(7.45, 0.0), (7.45, 0.3), (7.6, 0.34), (7.72, 0.12), (7.95, 0.24), (8.1, 0.2), (8.35, 0.0)], 14))
    for sx in (-1, 1):
        for sz in (-1, 1):
            trim.append(tube([(2.42 * sx, 6.38, 3.42 * sz), (2.42 * sx, 6.72, 3.42 * sz), (2.46 * sx, 7.0, 3.47 * sz), (2.42 * sx, 7.4, 3.42 * sz)], [0.13, 0.07, 0.14, 0.02], seg=7))
    # windows and the door on each side: a dark opening framed in gilt
    for s in (-1, 1):
        for z0, z1 in ((-2.75, -1.25), (-0.8, 0.8), (1.25, 2.75)):
            x = 2.42
            dark.append(box((s * (x - 0.02), 5.12, (z0 + z1) / 2), (0.14, 1.9, z1 - z0)))
            fr = [(z0, 4.2), (z1, 4.2), (z1, 5.6), ((z0 + z1) / 2 + 0.45, 6.02), ((z0 + z1) / 2 - 0.45, 6.02), (z0, 5.6), (z0, 4.2)]
            trim.append(tube([(s * (x + 0.05), y, z) for z, y in fr], [0.06] * len(fr), seg=5))
        door = [(-0.95, 1.75), (-0.95, 6.15), (0.95, 6.15), (0.95, 1.75), (-0.95, 1.75)]
        trim.append(tube([(s * (sect(y)[0] + 0.03), y, z) for z, y in door for _ in (0,)], [0.05] * 5, seg=5))
        trim.append(ball((s * 2.42, 3.7, 0.72), 0.12, 8))
        # a chevron, the kingdom's sign, on the door
        trim.append(tube([(s * 2.2, 2.65, -0.62), (s * 2.32, 3.35, 0), (s * 2.2, 2.65, 0.62)], [0.1, 0.1, 0.1], seg=5))
    # the frame under it: two bent perches, axles, the driver's bench and its foot board
    for sx in (-0.75, 0.75):
        wood.append(tube([(sx, 2.0, -5.0), (sx, 1.55, -3.6), (sx, 1.25, -1.5), (sx, 1.2, 1.5), (sx, 1.55, 3.4), (sx, 2.1, 4.6)], [0.17] * 6, seg=7))
    for z in (-3.3, 3.3):
        wood.append(tube([(-3.2, 2.0, z), (3.2, 2.0, z)], [0.18, 0.18], seg=8))
        wood.append(box((0, 1.75, z), (2.4, 0.5, 0.5)))
    wood.append(box((0, 3.6, -4.35), (3.4, 0.22, 1.3)))
    wood.append(box((0, 4.1, -3.78), (3.4, 1.0, 0.16)))
    for sx in (-1.3, 1.3):
        wood.append(tube([(sx, 3.55, -4.3), (sx * 0.8, 2.6, -4.5), (sx * 0.6, 1.9, -4.2)], [0.13, 0.11, 0.13], seg=6))
    wood.append(box((0, 2.55, -5.35), (3.0, 0.16, 1.1), Matrix.Rotation(-0.5, 3, "X")))
    for bm in wood + trim + roof + dark:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return merge(wood), merge(trim), merge(roof), merge(dark)


cw, ct, cr, cd = carriage()
finish("Carriage_Wood", cw, "wood", 40)
finish("Carriage_Trim", ct, "gold", 45)
finish("Carriage_Roof", cr, "red", 50)
finish("Carriage_Dark", cd, "coal", 30)


# --- the tower roof ----------------------------------------------------------------------------------------------------

def cone_roof(courses=15, seg=36):
    """A witch's-hat roof, foot radius 1 and height 1 (Studio stretches it): courses of shingles that lap, a flared eave."""
    bm = bmesh.new()
    def rad(t):                                     # t 0 at the eave, 1 at the tip: a little bell at the foot
        return (1 - t) * (1 - 0.10 * math.sin(math.pi * min(1, t * 1.5))) + 0.0
    def ring(y, r, ph, jag=0.0):
        return [bm.verts.new(B((r * math.sin((k + ph) / seg * math.tau), y + (jag * (1 if k % 2 else -1)), r * math.cos((k + ph) / seg * math.tau)))) for k in range(seg)]
    prev = None
    for c in range(courses):
        t0, t1 = c / courses, (c + 1) / courses
        lap = 0.018 * (1 - t0 * 0.6)
        low = ring(t0, rad(t0) + lap, 0, 0.007)
        high = ring(min(t1, 0.985), rad(min(t1, 0.985)) + 0.002, 0)
        for k in range(seg):
            bm.faces.new((low[k], low[(k + 1) % seg], high[(k + 1) % seg], high[k]))
        if prev:
            for k in range(seg):                    # the butt of the course above, a thin shadow line
                bm.faces.new((prev[k], prev[(k + 1) % seg], low[(k + 1) % seg], low[k]))
        else:
            bm.faces.new(list(reversed(low)))
        prev = high
    bm.faces.new(prev)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


finish("Roof_Cone", cone_roof(), "tile", 12)


# --- flags -------------------------------------------------------------------------------------------------------------

def flag(torn=0.0, seed=1):
    """Cloth 1 wide and 1 long (Studio stretches it), hung from y=0 down to y=-1, with folds that grow toward the hem.
    Depth is written for a flag 5 studs wide: z in studs / 5."""
    def wave(u, v):
        return (0.030 * math.sin(u * 9.5 + 0.7 + v * 1.6 + seed) + 0.018 * math.sin(u * 17 + v * 3 + seed * 2)) * (0.15 + 1.1 * v)
    def cloth(u, v, hang=False):
        hem = -1 + 0.035 * math.sin(u * 13 + seed) - 0.05 * (1 if 0.32 < u < 0.68 else 0) + min(0.36, torn * abs(n1(u * 6.0, seed * 2.0)) * 1.2)
        y = -v if hang or v < 0.6 else -0.6 + (hem + 0.6) * (v - 0.6) / 0.4
        x = (u - 0.5) * (1 - 0.05 * v + 0.012 * math.sin(v * 9 + seed))
        return Vector((x, y, wave(u, v)))
    c = thicken(grid_surface(cloth, 36, 26), 0.012)
    # the kingdom's chevron and the band under the pole, sewn on both faces of the same folds
    def strip(fn, nu, nv):
        out = []
        for s in (-1, 1):
            def g(u, v, s=s):
                a, b = fn(u, v)
                p = cloth(a, b, True)
                return Vector((p.x, p.y, p.z + s * 0.012 - 0.006))
            out.append(thicken(grid_surface(g, nu, nv), 0.006 * s))
        return out
    parts = strip(lambda u, v: (0.02 + 0.96 * u, 0.015 + 0.035 * v), 30, 2)
    parts += strip(lambda u, v: (0.18 + 0.64 * u, 0.36 + 0.16 * abs(u - 0.5) * 2 + 0.055 * v), 30, 3)
    return c, merge(parts)


fc, fs = flag()
finish("Flag_Cloth", fc, "red", 70)
finish("Flag_Sign", fs, "gold", 70)
tc, ts = flag(0.55, 4)
finish("FlagTorn_Cloth", tc, "red", 70)
finish("FlagTorn_Sign", ts, "gold", 70)


# --- the dead garden, straw and small things ---------------------------------------------------------------------------

def hedge(L=8.0, W=1.4, H=1.8, seed=2):
    """Eight studs of a clipped hedge that nobody has cut for forty years: bare twigs over a dark heart."""
    rnd = random.Random(seed)
    core = bmesh.new()
    bmesh.ops.create_cube(core, size=1)
    bmesh.ops.subdivide_edges(core, edges=core.edges, cuts=5, use_grid_fill=True)
    for v in core.verts:
        p = Vector((v.co.x * L, (v.co.z + 0.5) * H * 0.88, v.co.y * W * 0.82))
        k = 0.24
        p += Vector((k * 0.6 * n1(p.x * 1.1, p.y * 2, seed), k * n1(p.x * 1.3 + 5, p.y * 1.4, p.z * 2) * (1 if p.y > 0.1 else 0), k * n1(p.x * 1.2, p.y * 1.7, p.z + 9)))
        v.co = B(p)
    twigs = [core]
    for k in range(150):
        x = rnd.uniform(-L / 2, L / 2)
        side = rnd.choice((-1, 1, 0, 0))
        a = Vector((x, rnd.uniform(0.3, H * 0.8) if side else H * 0.8, side * W * 0.38 + rnd.uniform(-0.3, 0.3) * (0 if side else 1)))
        d = Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(0.2, 1) if side else 1, side * rnd.uniform(0.5, 1) + rnd.uniform(-0.3, 0.3))).normalized()
        L1 = rnd.uniform(0.25, 0.62)
        b = a + d * L1
        c = b + (d + Vector((rnd.uniform(-0.6, 0.6), 0.2, rnd.uniform(-0.6, 0.6)))).normalized() * L1 * 0.7
        twigs.append(tube([a, b, c], [0.035, 0.026, 0.01], seg=3))
    return merge(twigs)


def tuft(seed, blades=44, h=1.0, r=0.55):
    """A clump of dry grass: thin blades that lean out and break over; two-sided, cheap, never green."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    for k in range(blades):
        a = rnd.uniform(0, math.tau)
        q = r * math.sqrt(rnd.random()) * 0.6
        base = Vector((q * math.cos(a), -0.05, q * math.sin(a)))
        out = Vector((math.cos(a + rnd.uniform(-0.8, 0.8)), 0, math.sin(a + rnd.uniform(-0.8, 0.8))))
        hh = h * rnd.uniform(0.45, 1.0)
        lean = rnd.uniform(0.15, 0.7)
        w = rnd.uniform(0.022, 0.04)
        side = Vector((-out.z, 0, out.x)) * w
        mid = base + Vector((0, hh * 0.62, 0)) + out * lean * hh * 0.3
        tip = base + Vector((0, hh * (0.98 - lean * 0.35), 0)) + out * lean * hh * 0.95
        for s in (1, -1):
            v = [bm.verts.new(B(p)) for p in (base - side, base + side, mid + side * 0.8, mid - side * 0.8, tip)]
            q4 = (v[0], v[1], v[2], v[3]) if s > 0 else (v[3], v[2], v[1], v[0])
            t3 = (v[3], v[2], v[4]) if s > 0 else (v[4], v[2], v[3])
            bm.faces.new(q4)
            bm.faces.new(t3)
    return bm


finish("Hedge_A", hedge(8, 1.4, 1.8, 2), "twig", 60)
finish("Hedge_B", hedge(8, 1.4, 1.8, 7), "twig", 60)
finish("Tuft_A", tuft(3), "straw", 180, True)
finish("Tuft_B", tuft(8, 30, 0.75, 0.9), "straw", 180, True)


def rope_coil():
    pts, rad = [], []
    for k in range(0, 200):
        a = k / 26 * math.tau
        layer = k // 66
        r = 0.62 - 0.11 * ((k % 66) / 66 * 2.5) + 0.02 * n1(k * 0.13)
        pts.append((r * math.cos(a), 0.1 + layer * 0.17 + 0.02 * n1(k * 0.2, 3), r * math.sin(a)))
        rad.append(0.085)
    pts += [(0.95, 0.09, 0.45), (1.35, 0.08, 0.2)]
    rad += [0.085, 0.08]
    return tube(pts, rad, seg=5)


def bucket():
    parts = [thicken(grid_surface(lambda u, v: Vector(((0.42 + 0.16 * v) * math.sin(u * math.tau), 0.03 + 1.05 * v, (0.42 + 0.16 * v) * math.cos(u * math.tau))), 16, 3, closed_u=True), 0.06)]
    parts.append(lathe_y([(0.03, 0), (0.03, 0.43), (0.1, 0.43), (0.1, 0)], 16))
    return merge(parts)


def bucket_iron():
    def ringat(y, r):
        return tube([(r * math.sin(a), y, r * math.cos(a)) for a in [k / 18 * math.tau for k in range(19)]], [0.035] * 19, seg=5, cap=False)
    parts = [ringat(0.22, 0.47), ringat(0.86, 0.565)]
    parts.append(tube([(0.57 * math.cos(a), 1.0 + 0.55 * math.sin(a), 0.12 * math.sin(a)) for a in [k / 10 * math.pi for k in range(11)]], [0.028] * 11, seg=5))
    return merge(parts)


finish("Rope_Coil", rope_coil(), "canvas", 60)
finish("Bucket_Wood", bucket(), "wood", 40)
finish("Bucket_Iron", bucket_iron(), "iron", 60)

markers("Props", M["marker"])

# --- out ------------------------------------------------------------------------------------------------------------------
report = []
for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    report.append("%-16s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
print("\n".join(report))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "props.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "props.glb"), export_format="GLB", export_apply=True, export_animations=False)
print("DONE", len(made))
