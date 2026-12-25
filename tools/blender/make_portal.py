"""
make_portal.py - the way out of the castle (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_portal.py -- <out_dir>

The stone of the marshal's stair and of the door at the end of the wall-walk. One unit is one stud, +Y up, -Z the front.
Each object is one mesh with one material; tools/BuildKeepStair.luau puts them up.

  Portal_Stone   the arch: two jambs of long-and-short stones with a colonnette, a ring of voussoirs, a hood over them, a
                 corbel under its right jamb (that one stands past the edge of the walk). 5.2 clear, origin on the walk
  Portal_Star    the eight-pointed star of Asterfall on the keystone
  Portal_Light   the opening itself, one thin face the shape of the arch
  Step_Stone     one stair stone, 4 wide, 1.8 deep, 0.9 high, hollowed in the middle by forty kings' marshals. Origin: the
                 middle of its top; it climbs towards +Z
  Rail_Flight    the wall beside a flight of nineteen steps: courses and a coping, sheared to the slope. It climbs along +X
                 from the origin (the foot of the first step), 0.7 thick, 2.6 over the steps
  Rail_Flat      the same wall, level, 4.4 long from the origin along +X
  Newel          the post they end in
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "portal_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(911)
bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    "stone": material("stone", srgb(128, 122, 112), 0, 0.9),
    "star": material("star", srgb(150, 124, 70), 0.8, 0.5),
    "light": material("light", srgb(255, 236, 200), 0, 1),
    "marker": material("marker", (1, 0, 1), 0, 1),
}
V = Vector
made = []


def finish(name, bm, mat, angle=32, smooth=True):
    ob = new_obj(name, bm, M[mat], smooth)
    ob.data.validate()
    if smooth:
        ob.data.set_sharp_from_angle(angle=math.radians(angle))
    made.append(ob)
    return ob


def solid(bm, bev=0.05, worn=0.0):
    if worn:
        for v in bm.verts:
            v.co += V((random.uniform(-worn, worn), random.uniform(-worn, worn), random.uniform(-worn, worn)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)                                                   # the bevel reads the normals: stale ones push it outward
    if bev:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def stone(x0, x1, y0, y1, z0, z1, bev=0.05, worn=0.02):
    return solid(box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0)), bev, worn)


def wedge(r0, r1, a0, a1, cy, z0, z1, bev=0.05, worn=0.015, seg=3):
    """one stone of a ring round (0, cy): radii, angles (0 = +X, 90 = up)"""
    ring = []
    for z in (z0, z1):
        pts = [(r0, a0 + (a1 - a0) * k / seg) for k in range(seg + 1)] + [(r1, a1 - (a1 - a0) * k / seg) for k in range(seg + 1)]
        ring.append((z, [(math.cos(a) * r, cy + math.sin(a) * r) for r, a in pts]))
    bm = bmesh.new()
    rows = [[bm.verts.new(B((x, y, z))) for x, y in pts] for z, pts in ring]
    n = len(rows[0])
    for k in range(n):
        bm.faces.new((rows[0][k], rows[0][(k + 1) % n], rows[1][(k + 1) % n], rows[1][k]))
    for i in (0, 1):
        for k in range(seg):                                                                            # the two faces, in quads
            q = (rows[i][k], rows[i][k + 1], rows[i][n - 2 - k], rows[i][n - 1 - k])
            bm.faces.new(q if i else tuple(reversed(q)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
    bmesh.ops.bevel(bm, geom=sharp, offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


# --- the arch ---------------------------------------------------------------------------------------------------------
HALF, SPRING = 2.62, 5.0
D0, D1 = -1.05, 1.05                                                                                    # front and back
parts = []
for side in (-1, 1):
    y, k = 0.55, 0
    a, b = HALF + 0.02, HALF + 1.40
    parts.append(stone(*sorted((side * (HALF - 0.10), side * (b + 0.14))), -0.05, 0.55, D0 - 0.16, D1 + 0.16, 0.07))
    while y < SPRING - 0.55:
        h = min(random.uniform(0.62, 0.86), SPRING - 0.50 - y)
        if SPRING - 0.50 - y - h < 0.3:
            h = SPRING - 0.50 - y
        out = b + (0.0 if k % 2 else -0.22)                                                             # long, short, long
        parts.append(stone(*sorted((side * a, side * out)), y, y + h - 0.02, D0 + random.uniform(0, 0.03), D1 - random.uniform(0, 0.03), 0.055, 0.018))
        y += h
        k += 1
    parts.append(stone(*sorted((side * (a + 0.10), side * (b - 0.30))), 0.1, SPRING - 0.1, D0 + 0.12, D1 - 0.12, 0))     # what the joints show: more stone
    # the impost the ring stands on: three mouldings
    for i, (y0, y1, o) in enumerate(((SPRING - 0.50, SPRING - 0.32, 0.05), (SPRING - 0.32, SPRING - 0.14, 0.13), (SPRING - 0.14, SPRING, 0.20))):
        parts.append(stone(*sorted((side * (HALF - o), side * (b + o * 0.7))), y0, y1, D0 - o, D1 + o, 0.03, 0.006))
    # a colonnette in the front corner, with a ring at its middle
    cx, cz = side * (HALF + 0.30), D0 - 0.02
    prof = [(0.54, 0.27), (0.62, 0.27), (0.70, 0.20), (0.76, 0.155), (2.44, 0.150), (2.48, 0.20), (2.56, 0.22), (2.64, 0.20), (2.68, 0.150), (4.02, 0.145), (4.06, 0.19), (4.12, 0.17), (4.40, 0.28), (4.52, 0.28)]
    parts.append(lathe_y(prof, 12, center=(cx, 0, cz)))
# the ring and the hood
N = 11
for i in range(N):
    a0, a1 = math.pi * i / N, math.pi * (i + 1) / N
    key = i == N // 2
    g = 0.006
    parts.append(wedge(HALF + (-0.10 if key else 0.0), HALF + (1.30 if key else 0.92 + random.uniform(-0.02, 0.03)), a0 + g, a1 - g, SPRING,
                       D0 - (0.16 if key else random.uniform(0, 0.03)), D1 + (0.16 if key else 0.0), 0.055))
for i in range(N - 1):                                                                                  # the hood breaks its joints with the ring
    a0, a1 = math.pi * (i + 0.5) / N, math.pi * (i + 1.5) / N
    if abs((a0 + a1) / 2 - math.pi / 2) < math.pi / N * 1.05:                                           # the keystone goes through it
        lo, hi = math.pi * (N // 2) / N, math.pi * (N // 2 + 1) / N
        a0, a1 = (a0, min(a1, lo)) if (a0 + a1) / 2 < math.pi / 2 else (max(a0, hi), a1)
    parts.append(wedge(HALF + 0.94, HALF + 1.34, a0 + 0.004, a1 - 0.004, SPRING, D0 - 0.13, D1 + 0.13, 0.05))
for s in (0, 1):
    a0, a1 = (0.0, math.pi * 0.5 / N) if s == 0 else (math.pi * (N - 0.5) / N, math.pi)
    parts.append(wedge(HALF + 0.94, HALF + 1.34, a0 + 0.004, a1 - 0.004, SPRING, D0 - 0.13, D1 + 0.13, 0.05, seg=2))
# the corbel that carries the right jamb past the edge of the walk
for i in range(4):
    parts.append(stone(HALF - 0.35, HALF + 1.42 - i * 0.36, -0.05 - (i + 1) * 0.62, -0.05 - i * 0.62 - 0.015, D0 + 0.05 + i * 0.06, D1 - 0.05 - i * 0.06, 0.06))
finish("Portal_Stone", merge(parts), "stone")

# the star on the keystone, both sides
stars = []
for f in (-1, 1):
    bm = bmesh.new()
    zc = f * (D1 + 0.15)
    cy = SPRING + HALF + 0.60
    rim = []
    for k in range(16):
        r = (0.47 if k % 4 == 0 else 0.33) if k % 2 == 0 else 0.135
        a = k / 16 * math.tau
        rim.append(bm.verts.new(B((math.sin(a) * r, cy + math.cos(a) * r, zc))))
    top = bm.verts.new(B((0, cy, zc + f * 0.10)))
    low = bm.verts.new(B((0, cy, zc - f * 0.03)))
    for k in range(16):
        bm.faces.new((rim[k], rim[(k + 1) % 16], top))
        bm.faces.new((rim[(k + 1) % 16], rim[k], low))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    stars.append(bm)
finish("Portal_Star", merge(stars), "star", 5, False)

# the opening
outline = [(HALF + 0.06, 0.02), (HALF + 0.06, SPRING)] + [(math.cos(math.pi * k / 24) * (HALF + 0.06), SPRING + math.sin(math.pi * k / 24) * (HALF + 0.06)) for k in range(1, 24)] + [(-HALF - 0.06, SPRING), (-HALF - 0.06, 0.02)]
bm = bmesh.new()
rows = [[bm.verts.new(B((x, y, z))) for x, y in outline] for z in (0.10, 0.18)]
n = len(outline)
for k in range(n):
    bm.faces.new((rows[0][k], rows[0][(k + 1) % n], rows[1][(k + 1) % n], rows[1][k]))
bm.faces.new(rows[0]); bm.faces.new(list(reversed(rows[1])))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish("Portal_Light", bm, "light", 30, False)

# --- a stair stone ----------------------------------------------------------------------------------------------------
sec = []
for i in range(17):
    x = -2 + 4 * i / 16
    dip = 0.085 * math.exp(-((x + 0.12) / 1.05) ** 2) + 0.012 * noise.noise(V((x * 1.3, 4, 1)))
    chip = 0.05 * max(0, noise.noise(V((x * 2.1, 8.2, 3))))
    pts = [(-0.95, -0.90), (-0.24, -0.90), (-0.17 - dip * 0.6, -0.965 + chip), (-0.05 - dip, -0.965 + chip), (-dip - 0.004, -0.88 + chip), (-dip * 0.8, -0.45), (-dip * 0.5, 0.15), (-dip * 0.2, 0.92), (-0.95, 0.92)]
    sec.append((x, pts))
bm = section_loft(sec)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
finish("Step_Stone", bm, "stone", 40)

# --- the wall beside the stair ----------------------------------------------------------------------------------------
T = 0.35                                                                                                # half its thickness


def wall(length, bottom, top, slope):
    out = []
    shear = lambda p: V((p.x, p.y + p.x * slope, p.z))
    out.append(transform(box((length / 2, (bottom + top) / 2, 0), (length - 0.02, top - bottom - 0.02, (T - 0.05) * 2)), shear))
    rows = max(1, round((top - bottom) / 0.95))
    h = (top - bottom) / rows
    for r in range(rows):
        x = 0.0
        first = True
        while x < length - 1e-6:
            w = random.uniform(1.35, 2.5) * (0.5 if first and r % 2 else 1)
            first = False
            if length - x - w < 0.7:
                w = length - x
            o = random.uniform(0, 0.03)
            s = stone(x + 0.012, x + w - 0.012, bottom + r * h + 0.012, bottom + (r + 1) * h - 0.012, -T - o + 0.02, T + o - 0.02, 0.045, 0.012)
            out.append(transform(s, shear))
            x += w
    x = 0.0
    while x < length - 1e-6:
        w = random.uniform(2.2, 3.2)
        if length - x - w < 1.2:
            w = length - x
        s = [(top, -T - 0.13), (top + 0.20, -T - 0.13), (top + 0.36, -0.12), (top + 0.36, 0.12), (top + 0.20, T + 0.13), (top, T + 0.13)]
        c = section_loft([(x + 0.012, s), (x + w - 0.012, s)])
        bmesh.ops.recalc_face_normals(c, faces=c.faces)
        out.append(transform(solid(c, 0.03, 0.008), shear))
        x += w
    for b in out:
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
    return merge(out)


RUN, RISE, STEPS = 1.8, 0.9, 19
finish("Rail_Flight", wall(RUN * STEPS, -0.35, RISE + 2.25, RISE / RUN), "stone")
finish("Rail_Flat", wall(4.4, -0.30, 2.60, 0.0), "stone")

nw = [stone(-0.62, 0.62, -0.55, 0.45, -0.62, 0.62, 0.07), stone(-0.50, 0.50, 0.45, 1.75, -0.50, 0.50, 0.06), stone(-0.50, 0.50, 1.76, 3.05, -0.50, 0.50, 0.06), stone(-0.64, 0.64, 3.05, 3.35, -0.64, 0.64, 0.07)]
cap = bmesh.new()
base = [cap.verts.new(B((x * 0.52, 3.34, z * 0.52))) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
mid = [cap.verts.new(B((x * 0.14, 3.92, z * 0.14))) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
cap.faces.new(base); cap.faces.new(mid)
for k in range(4):
    cap.faces.new((base[k], base[(k + 1) % 4], mid[(k + 1) % 4], mid[k]))
nw.append(solid(cap, 0.04))
finish("Newel", merge(nw), "stone")

markers("Portal", M["marker"])

for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    print("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "portal.glb"), export_format="GLB", export_apply=True, export_animations=False)

# --- the sheets -------------------------------------------------------------------------------------------------------
for n in ("Portal_M0", "Portal_MX", "Portal_MY"):
    bpy.data.objects[n].hide_render = True
sc = bpy.context.scene
by = {o.name: o for o in made}


def place(name, x, y, z, turn=0.0):
    o = bpy.data.objects.new(name + "_", by[name].data)
    o.location = B((x, y, z))
    o.rotation_euler = (0, 0, math.radians(turn))
    sc.collection.objects.link(o)


for i in range(8):                                                                                      # a stretch of the stair, off to the right
    place("Step_Stone", 14, (i + 1) * RISE, 0.9 + i * RUN)
place("Rail_Flight", 11.65, 0, 0, -90)
place("Rail_Flat", 5.2, 0, -1.2)
place("Newel", 11.65, 0, -0.5)
for n in ("Step_Stone", "Rail_Flight", "Rail_Flat", "Newel"):
    by[n].hide_render = True
for loc, e, s in (((-6, 12, 12), 3200, 4), ((18, 10, 9), 2400, 4)):
    l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = s
    o = bpy.data.objects.new("l", l); o.location = loc; sc.collection.objects.link(o)
    o.rotation_euler = (V((5, 0, 3)) - V(loc)).to_track_quat("-Z", "Y").to_euler()
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.20, 0.22, 0.27, 1)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 42
sc.render.resolution_x, sc.render.resolution_y = 1000, 900
sc.render.image_settings.file_format = "JPEG"
for name, loc, to in (("arch", (2.5, 15.0, 5.2), (0, 0, 4.2)), ("stair", (4.0, 11.0, 6.0), (13, -5, 3.6))):
    cam.location = loc
    cam.rotation_euler = (V(to) - V(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "sheet_" + name + ".jpg")
    bpy.ops.render.render(write_still=True)
print("DONE", len(made))
