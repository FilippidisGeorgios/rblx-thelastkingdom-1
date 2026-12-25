"""
make_hall.py - what stands about in the castle: torches, shields left on the ground, and the long table's things
(Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_hall.py -- <out_dir>

They were blocks: a wall torch was a plate, a stick, a box and a cylinder (there are 117), a shield on the ground was a
disc with a ball on it (35), a chair six boards, a goblet a golden cylinder.

One unit is one stud, +Y up, -Z is a thing's front. Each object is one mesh with one material; tools/DressHall.luau gives
it the game's own and says where each stands. Origins: Torch: the wall behind the middle of its plate. Shield: the middle
of its back. Chair, goblet, jug, plate, candle: the floor or the table under the middle.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "hall_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(1409)
bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    "wood": material("wood", srgb(96, 68, 46), 0, 0.7),
    "iron": material("iron", srgb(52, 50, 50), 1, 0.6),
    "pewter": material("pewter", srgb(120, 118, 112), 1, 0.45),
    "char": material("char", srgb(26, 22, 20), 0, 0.95),
    "wax": material("wax", srgb(200, 184, 146), 0, 0.5),
    "clay": material("clay", srgb(104, 76, 56), 0, 0.8),
    "paint": material("paint", srgb(94, 62, 50), 0, 0.85),
    "marker": material("marker", (1, 0, 1), 0, 1),
}
made = []


def finish(name, bm, mat, angle=38, smooth=True):
    if all(len(e.link_faces) == 2 for e in bm.edges) and bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    ob = new_obj(name, bm, M[mat], smooth)
    ob.data.validate()
    if smooth:
        ob.data.set_sharp_from_angle(angle=math.radians(angle))
    made.append(ob)
    return ob


def bbox(x0, x1, y0, y1, z0, z1, bev=0.03, worn=0.0):
    """a sawn piece by its extents, its edges taken off; `worn` moves the corners a little (nothing here is square)"""
    bm = box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0))
    if worn:
        for v in bm.verts:
            v.co += Vector((random.uniform(-worn, worn), random.uniform(-worn, worn), random.uniform(-worn, worn)))
    if bev:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def slab(pts, x0, x1):
    """a shape in the (z, y) plane, given a thickness along X"""
    return section_loft([(x0, [(y, z) for z, y in pts]), (x1, [(y, z) for z, y in pts])])


def rings(axis_from, axis_to, prof, seg=9, spin=0.0):
    """revolves (t along the axis in studs, radius) about the line between two points; closed at both ends"""
    a, b = Vector(axis_from), Vector(axis_to)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized()
    v = d.cross(u)
    bm = bmesh.new()
    rows = []
    for t, r in prof:
        rows.append([bm.verts.new(B(a + d * t + (u * math.cos(k / seg * math.tau + spin) + v * math.sin(k / seg * math.tau + spin)) * r)) for k in range(seg)])
    for i in range(len(rows) - 1):
        for k in range(seg):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm



V = Vector


def turned(p, q, prof, seg=10):
    """a turned leg or post: prof in fractions of its length"""
    p, q = V(p), V(q)
    L = (q - p).length
    return rings(p, q, [(t * L, r) for t, r in prof], seg)


# --- the wall torch: a forged plate, an arm that bends up, a basket of four bars, and the brand standing in it --------
def forged(x0, x1, pts, bev=0.035):
    """a plate by its outline in (x, y), lying in the XY plane from z = x0 to x1"""
    bm = bmesh.new()
    a = [bm.verts.new(B((x, y, x0))) for x, y in pts]
    b = [bm.verts.new(B((x, y, x1))) for x, y in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(R(v.co).z < min(x0, x1) + 1e-4 for v in e.verts)], offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    return bm


def plate_outline():
    """long and narrow, waisted, both ends drawn out to a leaf"""
    right = []
    for i in range(15):
        t = i / 14
        y = -1.0 + 2.0 * t
        w = 0.20 + 0.10 * math.cos(y * math.pi * 1.0) ** 2
        end = max(0.0, abs(y) - 0.62) / 0.38
        w = w * (1 - end) + end * (0.24 * math.sin(math.pi * min(1, end * 0.98)) + 0.0)
        right.append((max(w, 0.012), y))
    return right + [(-x, y) for x, y in reversed(right)]


iron = [forged(0.0, -0.09, plate_outline())]
for y in (-0.52, 0.52):
    iron.append(ball((0, y, -0.10), 0.055, 8, (1, 1, 0.6)))
arm = [V((0, -0.18, -0.06)), V((0, -0.24, -0.34)), V((0, -0.20, -0.70)), V((0, 0.02, -1.10)), V((0, 0.36, -1.36)), V((0, 0.52, -1.44))]
iron.append(tube(arm, [0.085, 0.075, 0.070, 0.066, 0.064, 0.075], 7))
curl = [V((0, -0.26 - 0.19 * math.sin(a) * (1 - a / 9), -0.42 - 0.19 * (1 - math.cos(a)) * (1 - a / 9))) for a in [k * 0.45 for k in range(13)]]
iron.append(tube(curl, [0.045 - 0.0018 * k for k in range(13)], 6))
AX = V((0, 0.985, -0.17)).normalized()                                                                 # the brand leans off the wall
C0 = V((0, 0.55, -1.45))
side = V((1, 0, 0))
fro = side.cross(AX).normalized()
def around(t, r, a):
    return C0 + AX * t + (side * math.cos(a) + fro * math.sin(a)) * r
for t, r, th in ((0.02, 0.19, 0.045), (0.46, 0.36, 0.036), (0.86, 0.43, 0.040)):
    iron.append(tube([around(t, r, k / 18 * math.tau) for k in range(19)], [th] * 19, 6, cap=False))
for k in range(6):
    a = k / 6 * math.tau + 0.3
    iron.append(tube([around(-0.02, 0.17, a), around(0.22, 0.27, a), around(0.46, 0.365, a), around(0.86, 0.435, a), around(1.02, 0.49, a), around(1.05, 0.56, a)], [0.030, 0.030, 0.030, 0.030, 0.026, 0.014], 5))
finish("Torch_Iron", merge(iron), "iron", 42)
brands = []
for k, (a, r, l, lean) in enumerate([(0.3, 0.12, 1.42, 0.05), (2.3, 0.13, 1.25, 0.10), (4.2, 0.12, 1.34, 0.08), (5.4, 0.17, 1.05, 0.16)]):
    p, q = around(0.02, r * 0.5, a), around(l, r + lean, a)
    w = 0.098 - 0.008 * k
    brands.append(rings(p, q, [(0, w * 0.8), (0.04, w), (l * 0.45, w * 1.04), (l * 0.75, w * 0.98), (l * 0.93, w * 0.72), (l * 0.99, w * 0.36)], 7, k))
finish("Torch_Brand", merge(brands), "char", 45)

# --- the round shield: seven boards, dished, a rim of iron, a boss with a grip behind it; one has lost a piece ----------
def shield(name, broken):
    RAD = 1.40
    dish = lambda x, y: 0.16 * (x * x + y * y) / (RAD * RAD)                                            # its middle stands forward (-Z)
    boards = []
    edges = [-RAD + 2 * RAD * i / 7 for i in range(8)]
    for i in range(7):
        x0, x1 = edges[i] + 0.004, edges[i + 1] - 0.004
        top = lambda x: math.sqrt(max(0.0, (RAD - 0.03) ** 2 - x * x))
        cut = lambda x: 1.0
        if broken and i >= 5:
            cut = lambda x, i=i: (0.10 + 0.16 * math.sin(x * 31 + i)) if i == 6 else (0.42 + 0.10 * math.sin(x * 40))
        def surf(u, v, front):
            x = x0 + (x1 - x0) * u
            lo, hi = -top(x), top(x) * cut(x)
            y = lo + (hi - lo) * v
            z = -0.16 + dish(x, y) + (0.0 if front else 0.09)
            return V((x, y, z + 0.006 * math.sin(i * 7.7)))
        bm = bmesh.new()
        nu, nv = 3, 12
        g = {}
        for f in (True, False):
            for a in range(nu + 1):
                for b in range(nv + 1):
                    g[f, a, b] = bm.verts.new(B(surf(a / nu, b / nv, f)))
        for a in range(nu):
            for b in range(nv):
                bm.faces.new((g[True, a, b], g[True, a + 1, b], g[True, a + 1, b + 1], g[True, a, b + 1]))
                bm.faces.new((g[False, a, b + 1], g[False, a + 1, b + 1], g[False, a + 1, b], g[False, a, b]))
        for a in range(nu):
            for b in (0, nv):
                bm.faces.new((g[True, a, b], g[False, a, b], g[False, a + 1, b], g[True, a + 1, b]))
        for b in range(nv):
            for a in (0, nu):
                bm.faces.new((g[True, a, b], g[True, a, b + 1], g[False, a, b + 1], g[False, a, b]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        boards.append(bm)
    boards.append(tube([V((0, -0.95, 0.10)), V((0, 0, 0.02)), V((0, 0.95, 0.10))], [0.07, 0.06, 0.07], 6))           # the grip, along the back
    finish(name + "_Wood", merge(boards), "paint", 34)
    ir = []
    a0, a1 = (0.62, math.tau + 0.05) if broken else (0, math.tau)                                       # the rim, torn open at the break
    n = 40
    rim = [V((RAD * math.sin(a0 + (a1 - a0) * k / n), RAD * math.cos(a0 + (a1 - a0) * k / n), 0.045)) for k in range(n + 1)]
    if broken:
        rim[0] += V((0.10, 0.12, -0.10))
        rim[-1] += V((0.05, 0.10, -0.06))
    ir.append(tube(rim, [0.062] * (n + 1), 6, cap=broken))
    ir.append(rings((0, 0, -0.10), (0, 0, -1), [(0, 0.50), (0.05, 0.50), (0.07, 0.40), (0.10, 0.335), (0.22, 0.315), (0.32, 0.25), (0.385, 0.13), (0.40, 0.05)], 18))
    for k in range(6):
        a = k / 6 * math.tau + 0.2
        ir.append(ball((0.445 * math.sin(a), 0.445 * math.cos(a), -0.155), 0.036, 6, (1, 1, 0.7)))
    for s in (-1, 1):                                                                                  # two straps across the boards
        ir.append(bbox(-0.98, 0.98, s * 0.80 - 0.055, s * 0.80 + 0.055, -0.115, -0.075, 0.012))
        for x in (-0.8, -0.4, 0.0, 0.4, 0.8):
            ir.append(ball((x, s * 0.80, -0.118), 0.028, 6, (1, 1, 0.7)))
    finish(name + "_Iron", merge(ir), "iron", 34)


shield("Shield", False)
shield("Broken", True)

# --- the chair of the high table: turned posts, a panel under a pointed crest, a seat worn hollow --------------------
def crest():
    pts = [(-0.98, 0.0), (0.98, 0.0), (0.98, 0.34)]
    n = 22
    for i in range(n + 1):
        t = i / n
        x = 0.98 - 1.96 * t
        y = 0.34 + 0.34 * (1 - abs(x) / 0.98) ** 0.75 + 0.06 * abs(math.sin(t * math.pi * 4))
        pts.append((x, y))
    return pts
ch = []
for sx in (-1, 1):
    ch.append(turned((sx * 1.0, 0, 0.95), (sx * 1.0, 4.75, 1.18), [(0, .11), (.03, .125), (.05, .10), (.10, .10), (.12, .13), (.15, .10), (.40, .10), (.42, .13), (.47, .13), (.49, .10), (.88, .095), (.90, .125), (.93, .125), (.945, .07), (.965, .11), (.985, .085), (1, .03)]))
    ch.append(turned((sx * 1.0, 0, -0.95), (sx * 1.0, 3.35, -0.95), [(0, .11), (.04, .125), (.06, .10), (.14, .10), (.17, .135), (.21, .10), (.58, .10), (.61, .135), (.68, .135), (.71, .095), (.93, .095), (.96, .12), (1, .10)]))
    ch.append(bbox(sx * 1.0 - 0.13, sx * 1.0 + 0.13, 3.30, 3.44, -1.10, 1.05, 0.045))                          # the arm
    ch.append(bbox(sx * 1.0 - 0.06, sx * 1.0 + 0.06, 0.42, 0.62, -0.92, 0.95, 0.02))
    ch.append(bbox(sx * 1.0 - 0.05, sx * 1.0 + 0.05, 1.74, 2.06, -0.92, 1.0, 0.02))
ch.append(bbox(-0.98, 0.98, 1.72, 2.06, -1.02, -0.90, 0.025))
ch.append(bbox(-0.98, 0.98, 0.70, 0.88, -1.00, -0.90, 0.02))
def seat(u, v):
    x, z = -1.06 + 2.12 * u, -1.14 + 2.22 * v
    return V((x, 2.22 - 0.075 * math.exp(-(x * x + (z + 0.05) ** 2) / 0.42), z))
ch.append(thicken(grid_surface(seat, 10, 10), 0.14))
back = merge([bbox(-0.94, 0.94, 2.30, 2.50, -0.05, 0.05, 0.02), bbox(-0.94, 0.94, 3.62, 3.86, -0.05, 0.05, 0.02), bbox(-0.9, 0.9, 2.45, 3.70, -0.005, 0.035, 0),
              transform(forged(0.055, -0.055, crest(), 0.02), lambda p: p + V((0, 3.84, 0)))]
             + [bbox(x - 0.055, x + 0.055, 2.45, 3.70, -0.045, 0.04, 0.015) for x in (-0.9, -0.3, 0.3, 0.9)]
             + [tube([V((cx + 0.245 * -math.cos(t * math.pi / 2) ** 0.8 * s if t < 1 else cx, 3.12 + 0.46 * math.sin(t * math.pi / 2) ** 1.25, -0.02)) for t in [i / 7 for i in range(8)]], [0.028] * 8, 5)
                for cx in (-0.6, 0.0, 0.6) for s in (-1, 1)])
ch.append(transform(back, lambda p: V((p.x, p.y, p.z + 1.05 + (p.y - 2.3) * 0.048))))
finish("Chair_Wood", merge(ch), "wood", 36)

# --- on the table ----------------------------------------------------------------------------------------------------
finish("Goblet", lathe_y([(0, 0), (0, 0.24), (0.035, 0.25), (0.07, 0.16), (0.13, 0.055), (0.24, 0.045), (0.28, 0.085), (0.32, 0.045), (0.37, 0.06), (0.43, 0.17), (0.55, 0.225), (0.72, 0.235), (0.84, 0.255), (0.845, 0.232), (0.72, 0.21), (0.55, 0.195), (0.46, 0.13), (0.44, 0)], 22), "pewter", 40)
finish("Plate", lathe_y([(0.0, 0), (0.0, 0.42), (0.05, 0.50), (0.115, 0.74), (0.14, 0.755), (0.13, 0.72), (0.075, 0.49), (0.04, 0.40), (0.035, 0)], 28), "pewter", 40)
belly = [(0.05 + 0.055 * i, 0.215 + 0.285 * math.sin(min(1.0, (0.05 + 0.055 * i) / 1.12) ** 0.80 * math.pi) ** 1.15) for i in range(21)]
jug = [lathe_y([(0, 0), (0, 0.29), (0.02, 0.31)] + [(y, max(r, 0.31 - y * 0.2) if y < 0.2 else r) for y, r in belly] + [(1.22, 0.235), (1.32, 0.275), (1.33, 0.24), (1.15, 0.165), (0.9, 0.25), (0.55, 0.42), (0.12, 0.25), (0.10, 0)], 24)]
for v in jug[0].verts:                                                                                 # the lip, pulled out for pouring
    p = R(v.co)
    if p.y > 1.15 and p.z < -0.05:
        k = (p.y - 1.15) / 0.18 * max(0, 1 - abs(p.x) / 0.16)
        v.co = B((p.x, p.y + 0.05 * k, p.z - 0.13 * k))
jug.append(tube([V((0, 1.19, 0.235)), V((0, 1.27, 0.35)), V((0, 1.20, 0.54)), V((0, 0.95, 0.64)), V((0, 0.72, 0.58)), V((0, 0.62, 0.46))], [0.05, 0.055, 0.055, 0.052, 0.050, 0.055], 7))
finish("Jug", merge(jug), "clay", 45)


def candle(h, r, seed):
    """burnt down, the wax run over its side and set there"""
    rnd = random.Random(seed)
    runs = [(rnd.uniform(0, math.tau), rnd.uniform(0.35, 0.95), rnd.uniform(0.20, 0.36)) for _ in range(6)]
    def f(u, v):
        a = u * math.tau
        rr = r * (1.0 + 0.08 * (1 - v))
        for ang, far, wd in runs:
            k = math.exp(-((math.sin((a - ang) / 2) * 2 / wd) ** 2))
            rr += k * r * 0.34 * (1 if v > 1 - far else max(0, 1 - (1 - far - v) * 9))
        y = 0.20 + h * v
        if v > 0.985:
            rr *= 0.72
            y -= 0.05
        return V((rr * math.sin(a), y, -rr * math.cos(a)))
    return grid_surface(f, 22, 18, closed_u=True, cap=True)


finish("Candle_Wax", candle(1.02, 0.155, 3), "wax", 60)
st = [lathe_y([(0, 0), (0, 0.36), (0.03, 0.40), (0.06, 0.38), (0.05, 0.22), (0.13, 0.08), (0.17, 0.11), (0.185, 0.30), (0.225, 0.33), (0.215, 0.27), (0.20, 0)], 22),
      tube([V((0, 1.14, 0)), V((0.005, 1.24, 0)), V((0.03, 1.30, 0.01))], [0.016, 0.014, 0.010], 5),
      tube([V((0.36 + 0.13 * math.sin(a), 0.10 + 0.10 * math.cos(a), 0)) for a in [k / 14 * math.tau for k in range(15)]], [0.022] * 15, 5, cap=False)]
finish("Candle_Iron", merge(st), "iron", 45)

markers("Hall", M["marker"])

# --- out -------------------------------------------------------------------------------------------------------------
for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    print("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "hall.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "hall.glb"), export_format="GLB", export_apply=True, export_animations=False)

# the sheet: the same things set apart, for the eye
for ob, (x, z) in ((bpy.data.objects[n], at) for n, at in {
        "Torch_Iron": (-3.6, 0), "Torch_Brand": (-3.6, 0), "Shield_Wood": (-1.2, 0), "Shield_Iron": (-1.2, 0), "Broken_Wood": (2.0, 0), "Broken_Iron": (2.0, 0),
        "Chair_Wood": (5.2, 0), "Goblet": (7.4, 0), "Plate": (8.6, 0), "Jug": (9.9, 0), "Candle_Wax": (11.1, 0), "Candle_Iron": (11.1, 0)}.items()):
    ob.location.x += x
    if ob.name[:5] in ("Torch", "Shiel", "Broke"):
        ob.location.z += 1.6
for n in ("Hall_M0", "Hall_MX", "Hall_MY"):
    bpy.data.objects[n].hide_render = True
sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=60, location=(3, 0, 0))
bpy.context.object.data.materials.append(material("floor", srgb(110, 104, 98), 0, 0.9))
for loc, e, s in (((-4, 9, 8), 2200, 3), ((12, 8, 6), 1500, 3), ((4, -6, 7), 700, 4)):
    l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = s
    o = bpy.data.objects.new("l", l); o.location = loc; sc.collection.objects.link(o)
    o.rotation_euler = (Vector((4, 0, 1.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.25, 0.27, 0.32, 1)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 46
sc.render.resolution_x, sc.render.resolution_y = 1900, 800
sc.render.image_settings.file_format = "JPEG"
for name, loc, at in (("sheet_a", (0.2, 13.5, 4.0), (0.9, 0, 1.75)), ("sheet_b", (9.6, 7.2, 3.4), (9.2, 0, 0.55))):
    cam.location = loc
    cam.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, name + ".jpg")
    bpy.ops.render.render(write_still=True)
print("DONE", len(made))
