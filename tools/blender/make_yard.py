"""
make_yard.py - the straw man of the muster yard (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_yard.py -- <out_dir>

A sack stuffed with straw, tied to a post and a crossbar: what recruits hacked at every morning. It was two drums, a ball
and two boxes. One unit is one stud, +Y up, -Z its front; origin the ground under the post. Each object is one mesh with
one material; tools/DressHall.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "yard_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    "sack": material("sack", srgb(134, 116, 90), 0, 0.95),
    "rope": material("rope", srgb(92, 74, 52), 0, 0.95),
    "straw": material("straw", srgb(170, 142, 88), 0, 0.9),
    "wood": material("wood", srgb(96, 68, 46), 0, 0.7),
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


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# --- the sack: one skin from the knot under the belly to the knot on the head -----------------------------------------
KEYS = [(2.18, 0.30), (2.30, 0.24), (2.50, 0.52), (2.85, 0.76), (3.25, 0.80), (3.62, 0.60), (3.72, 0.60), (4.10, 0.86), (4.60, 0.95), (5.00, 0.84),
        (5.26, 0.46), (5.40, 0.27), (5.48, 0.27), (5.62, 0.44), (5.90, 0.58), (6.20, 0.60), (6.50, 0.44), (6.66, 0.17), (6.72, 0.15), (6.86, 0.24), (6.92, 0.20)]
TIES = [(2.30, 0.10), (3.67, 0.16), (5.44, 0.12), (6.69, 0.07)]


def rad(y):
    for (y0, r0), (y1, r1) in zip(KEYS, KEYS[1:]):
        if y <= y1:
            return r0 + (r1 - r0) * smooth((y - y0) / (y1 - y0)) if y > y0 else r0
    return KEYS[-1][1]


def skin(a, y, out=0.0):
    """a point of the sack: angle round it (0 = the front, -Z), height"""
    r = rad(y)
    for ty, w in TIES:                                                                                  # gathered into folds at every tie
        r *= 1 + 0.085 * math.exp(-((y - ty) / (w * 2.6)) ** 2) * math.sin(a * 11 + ty * 3 + math.sin(a * 3))
    p = V((math.sin(a) * r, y, -math.cos(a) * r * (0.86 if y < 5.4 else 0.98)))
    n = noise.noise(p * 1.7 + V((3, 9, 1))) * 0.13 + noise.noise(p * 4.1) * 0.035                       # lumps of straw under the cloth
    s = 1 + n * min(1, r / 0.5) + out / max(r, 0.2)
    q = V((p.x * s, y - 0.10 * smooth((r - 0.6) / 0.4) * (1 - math.cos(a)) * 0.0, p.z * s))
    if 4.0 < y < 4.75 and abs(a) < 1.2:                                                                 # the cut across its chest: pressed in along a slant
        d = (y - (4.36 + a * 0.30))
        q.z += 0.16 * math.exp(-(d / 0.075) ** 2) * smooth((0.85 - abs(a)) / 0.25)
    if y > 5.4:                                                                                         # the head hangs to one side
        k = smooth((y - 5.4) / 1.3)
        q.x += 0.17 * k
        q.z -= 0.13 * k
    return q


cloth = [grid_surface(lambda u, v: skin(math.pi + u * math.tau, 2.18 + 4.74 * v), 48, 70, closed_u=True, cap=True)]


def arm(side):
    def f(u, v):
        x = 0.55 + 1.62 * v
        r = 0.36 - 0.05 * v
        r *= 1 - 0.62 * math.exp(-((v - 0.90) / 0.055) ** 2)
        a = u * math.tau
        r *= 1 + 0.10 * math.exp(-((v - 0.90) / 0.13) ** 2) * math.sin(a * 8)
        c = V((side * x, 4.86 - 0.10 * v - 0.05 * math.sin(v * 3), 0))
        p = c + V((0, math.cos(a) * r, math.sin(a) * r * side))
        return p + V((0, 1, 0)) * noise.noise(p * 2.6) * 0.07
    return grid_surface(f, 24, 26, closed_u=True, cap=True)


cloth += [arm(-1), arm(1)]
finish("Dummy_Sack", merge(cloth), "sack", 70)

# --- rope: three turns at every tie, and a cross over the chest -------------------------------------------------------
rope = []
for ty, w in TIES:
    turns = 3 if ty != 6.69 else 2
    pts = []
    for k in range(turns * 20 + 1):
        a = k / 20 * math.tau
        pts.append(skin(a, ty - w * 0.35 + w * 0.7 * k / (turns * 20), 0.035))
    rope.append(tube(pts, [0.047] * len(pts), 6))
    e = pts[-1]
    rope.append(tube([e, e + V((0.10, -0.05, -0.08)), e + V((0.16, -0.24, -0.08)), e + V((0.13, -0.44, -0.05))], [0.045, 0.045, 0.042, 0.050], 6))
for s in (-1, 1):
    pts = [skin(s * (-0.95 + 1.75 * t), 5.02 - 1.30 * t, 0.030) for t in [k / 22 for k in range(23)]]
    rope.append(tube(pts, [0.040] * len(pts), 6))
    pts = [skin(math.pi + s * (-0.95 + 1.75 * t), 5.02 - 1.30 * t, 0.030) for t in [k / 22 for k in range(23)]]
    rope.append(tube(pts, [0.040] * len(pts), 6))
    x = 0.55 + 1.62 * 0.90
    for d in (-0.05, 0.03):
        rope.append(tube([V((s * (x + d), 4.86 - 0.10 * 0.9 + math.cos(a) * 0.165, math.sin(a) * 0.165)) for a in [k / 14 * math.tau for k in range(15)]], [0.040] * 15, 6, cap=False))
finish("Dummy_Rope", merge(rope), "rope", 50)

# --- straw ------------------------------------------------------------------------------------------------------------
stalks = []


def tuft(at, d, n, spread, length, wide=0.05):
    d = V(d).normalized()
    side = d.orthogonal().normalized()
    up = d.cross(side)
    for _ in range(n):
        a, r = random.uniform(0, math.tau), random.uniform(0, 1) ** 0.6
        base = V(at) + (side * math.cos(a) + up * math.sin(a)) * r * wide
        way = (d + (side * math.cos(a) + up * math.sin(a)) * r * spread + V((0, -0.22, 0)) * random.uniform(0, 1)).normalized()
        L = length * random.uniform(0.55, 1.1)
        mid = base + way * L * 0.55
        end = base + way * L + V((0, -0.10 * L, 0)) + V((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))) * 0.05
        t = random.uniform(0.013, 0.021)
        stalks.append(tube([base - way * 0.06, mid, end], [t, t, t * 0.5], 3))


for s in (-1, 1):
    tuft((s * 2.12, 4.76, 0), (s, -0.10, 0), 34, 0.55, 0.52, 0.10)
for k in range(9):                                                                                      # out of the cut
    a = -0.62 + 1.24 * k / 8
    p = skin(a, 4.36 + a * 0.30)
    tuft(p, (math.sin(a) * 0.7, -0.35, -1), 7, 0.7, 0.34, 0.04)
tuft((0.17, 6.88, -0.13), (0.1, 1, -0.1), 16, 0.6, 0.30, 0.09)
for k in range(7):
    a = k / 7 * math.tau
    tuft(skin(a, 2.24), (math.sin(a) * 0.5, -1, -math.cos(a) * 0.5), 6, 0.5, 0.42, 0.05)
tuft(skin(2.2, 3.0), (0.8, -0.5, 0.6), 9, 0.8, 0.30, 0.05)
finish("Dummy_Straw", merge(stalks), "straw", 60)

# --- wood: the post, the crossbar, two sleepers and four braces ------------------------------------------------------
wd = [rings((0, 0.1, 0), (0, 7, 0), [(0, 0.20), (2.3, 0.19), (5.0, 0.18), (6.3, 0.14)], 10),
      rings((-2.42, 4.77, 0), (2.42, 4.77, 0), [(0, 0.10), (0.04, 0.125), (2.4, 0.14), (4.80, 0.125), (4.84, 0.10)], 9),
      bbox(-1.35, 1.35, 0.0, 0.34, -0.19, 0.19, 0.04),
      bbox(-0.18, 0.18, 0.03, 0.31, -1.30, 1.30, 0.04)]
for x, z in ((1, 0), (-1, 0), (0, 1), (0, -1)):
    wd.append(rings((x * 1.05, 0.26, z * 1.05), (x * 0.10, 1.62, z * 0.10), [(0, 0.10), (0.05, 0.115), (1.55, 0.105), (1.64, 0.08)], 7))
finish("Dummy_Wood", merge(wd), "wood", 40)

markers("Yard", M["marker"])

for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    print("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "yard.glb"), export_format="GLB", export_apply=True, export_animations=False)

for n in ("Yard_M0", "Yard_MX", "Yard_MY"):
    bpy.data.objects[n].hide_render = True
sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=60)
bpy.context.object.data.materials.append(material("floor", srgb(110, 104, 98), 0, 0.9))
for loc, e, s in (((-5, 8, 8), 1500, 3), ((7, 7, 5), 900, 3), ((2, -7, 7), 500, 4)):
    l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = s
    o = bpy.data.objects.new("l", l); o.location = loc; sc.collection.objects.link(o)
    o.rotation_euler = (Vector((0, 0, 3.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.25, 0.27, 0.32, 1)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
sc.render.resolution_x, sc.render.resolution_y = 800, 1000
sc.render.image_settings.file_format = "JPEG"
for name, loc in (("front", (2.2, 12.0, 4.6)), ("side", (-9.5, -7.0, 4.2))):
    cam.location = loc
    cam.rotation_euler = (Vector((0, 0, 3.4)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "sheet_" + name + ".jpg")
    bpy.ops.render.render(write_still=True)
print("DONE", len(made))
