"""
make_captive.py - the chair in the tavern and the ropes round the one who sits in it (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_captive.py -- <out_dir> [sheets]

  THE CHAIR   Seat_Wood: a heavy armchair of hewn oak, its origin the floor under the middle of the seat, facing -Z; the top of the
              seat stands SEAT above the floor, the top of the arms ARM.
  THE ROPES   each in the chair's own space, wound round the body as Shared/Anim/CaptiveMotion seats it (the outline of the
              chest was measured on the body itself, at rest and pulling, 2026-12-25):
              Rope_Chest_1 (high), Rope_Chest_2 (low), Rope_Wrists, Rope_Ankles; Rope_Heap = a rope that has fallen, its
              origin the floor under it. All are three strands laid together, with a knot and two loose ends.
  THE TENT    Counter_1..3 turned pieces for the marshal's map, Linen_1..2 a roll of linen and a torn strip with it (area 8)

One unit is one stud, +Y up. tools/DressPrisoner.luau puts them in the place.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "captive_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wood": material("wood", srgb(104, 78, 56), 0, 0.8),
    "rope": material("rope", srgb(150, 126, 90), 0, 0.95),
    "linen": material("linen", srgb(186, 176, 156), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform
SEAT, ARM = 1.34, 2.06

# ======================================================================================================================
# THE CHAIR
# ======================================================================================================================
ch = []
for s in (-1, 1):
    ch.append(timber((s * 1.08, 0, -0.82), (s * 1.08, ARM - 0.10, -0.80), 0.25, 0.25, 0.22, 0.22, up=(0, 0, 1), bev=0.035, worn=0.012))          # front leg
    ch.append(timber((s * 1.08, 0, 0.90), (s * 1.08, 2.0, 0.93), 0.26, 0.26, 0.25, 0.25, up=(0, 0, 1), bev=0.035, worn=0.012))                 # back leg
    ch.append(timber((s * 1.08, 1.9, 0.93), (s * 1.08, 3.72, 1.10), 0.25, 0.25, 0.22, 0.20, up=(0, 0, 1), bev=0.035, worn=0.012))
    ch.append(cyl((s * 1.08, 3.70, 1.10), (s * 1.08, 4.02, 1.13), [(0, 0.09), (0.05, 0.07), (0.09, 0.12), (0.17, 0.135), (0.25, 0.10), (0.30, 0.03)], 10))   # a turned knob
    # the arm, worn hollow where the hands lie, its front end rounded
    ch.append(timber((s * 1.08, ARM - 0.09, -1.02), (s * 1.08, ARM - 0.06, 0.92), 0.30, 0.17, 0.24, 0.17, bev=0.06, worn=0.012, n=8))
    ch.append(timber((s * 1.08, 0.46, -0.78), (s * 1.08, 0.48, 0.88), 0.11, 0.17, bev=0.03, worn=0.01))                                       # low stretcher
    ch.append(timber((s * 1.08, SEAT - 0.17, -0.78), (s * 1.08, SEAT - 0.17, 0.88), 0.12, 0.26, bev=0.03, worn=0.01))                          # seat rail
    for (y, z) in ((SEAT - 0.17, -0.82), (0.47, -0.82), (SEAT - 0.17, 0.91), (0.47, 0.91), (3.3, 1.06), (2.45, 0.98)):
        ch.append(peg((s * 1.20, y, z), (s, 0, 0), 0.045, 0.03))
ch.append(timber((-1.0, SEAT - 0.17, -0.82), (1.0, SEAT - 0.17, -0.82), 0.12, 0.26, bev=0.03, worn=0.012))
ch.append(timber((-1.0, SEAT - 0.17, 0.91), (1.0, SEAT - 0.17, 0.91), 0.12, 0.26, bev=0.03, worn=0.012))
ch.append(timber((-1.0, 0.72, 0.90), (1.0, 0.74, 0.90), 0.11, 0.16, bev=0.03, worn=0.012))
z = -0.98
for w in (0.62, 0.55, 0.66):                                                                                   # three boards across, a finger apart
    ch.append(timber((-1.20 + uni(-.02, .02), SEAT - 0.05, z + w / 2), (1.20 + uni(-.02, .02), SEAT - 0.05, z + w / 2), w - 0.025, 0.10, bev=0.03, worn=0.012, n=8))
    z += w


def bowed(y0, y1, out, t=0.10, n=14):
    """a rail of the back, bent a little for a man's shoulders, its upper edge risen in the middle"""
    rows = []
    for i in range(n + 1):
        u = i / n
        x = -1.0 + 2.0 * u
        k = 1 - (2 * u - 1) ** 2
        zc = 0.93 + max(0, ((y0 + y1) / 2 - 1.9)) * 0.093 + 0.10 * k
        rows.append((x, [(y0, zc - t / 2), (y1 + out * k ** 0.8, zc - t / 2), (y1 + out * k ** 0.8, zc + t / 2), (y0, zc + t / 2)]))
    return section_loft(rows)


ch.append(bowed(3.18, 3.50, 0.20))
ch.append(bowed(2.30, 2.56, 0.05))
for x in (-0.56, 0.0, 0.56):                                                                                   # three flat staves between the rails
    k = 1 - x * x
    ch.append(timber((x, 2.50, 0.985 + 0.10 * k), (x, 3.24, 1.045 + 0.10 * k), 0.26, 0.06, 0.24, 0.06, up=(0, 0, 1), bev=0.015, worn=0.008))
finish("Seat_Wood", each(merge(ch)), "wood", 34)


# ======================================================================================================================
# THE ROPES
# ======================================================================================================================
def resample(pts, step):
    """a smooth line through the points, cut into even lengths"""
    pts = [V(p) for p in pts]
    fine = []
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(n - 1, i + 2)]
        for k in range(12):
            t = k / 12
            fine.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    fine.append(pts[-1])
    out, left = [fine[0]], step
    for a, b in zip(fine, fine[1:]):
        L = (b - a).length
        at = 0.0
        while L - at >= left:
            at += left
            out.append(a.lerp(b, at / L))
            left = step
        left -= L - at
    if (out[-1] - fine[-1]).length > step * 0.3:
        out.append(fine[-1])
    return out


def cable(pts, r=0.064, lay=0.56, step=0.08, fray=0.0):
    """three strands laid together: a section of three lobes, turned as it goes; `lay` = studs for one whole turn"""
    pts = resample(pts, step)
    bm = bmesh.new()
    rings, u = [], None
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if u is None:
            h = V((0, 1, 0)) if abs(d.y) < 0.9 else V((1, 0, 0))
            u = (h - d * h.dot(d)).normalized()
        else:
            u = (u - d * u.dot(d)).normalized()
        v = d.cross(u)
        ring = []
        end = min(i, len(pts) - 1 - i) * step
        wide = 1 + fray * max(0, 1 - end / 0.16)
        for k in range(9):
            a = k / 9 * math.tau
            rr = r * wide * (1.0 + 0.17 * math.cos(3 * a))
            b = a + i * step / lay * math.tau
            ring.append(bm.verts.new(B(p + (u * math.cos(b) + v * math.sin(b)) * rr)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(9):
            bm.faces.new((a[k], a[(k + 1) % 9], b[(k + 1) % 9], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def knot(c, out, r=0.060, s=0.9):
    """a hitch drawn tight: rope crossing itself, standing off the thing it is tied to along `out`, and its two ends hanging"""
    c, out = V(c), V(out).normalized()
    side = out.cross(V((0, 1, 0))).normalized()
    up = V((0, 1, 0))
    P = lambda x, y, z: c + side * x * s + up * y * s + out * z * s
    a = [P(-0.20, 0.02, 0.02), P(-0.10, 0.10, 0.10), P(0.06, 0.12, 0.17), P(0.15, 0.0, 0.13), P(0.06, -0.12, 0.09), P(-0.08, -0.10, 0.17), P(-0.13, 0.03, 0.20), P(-0.02, 0.12, 0.22), P(0.09, 0.02, 0.24), P(0.02, -0.13, 0.20), P(0.0, -0.30, 0.13), P(-0.05, -0.52, 0.09)]
    b = [P(0.20, 0.0, 0.02), P(0.12, -0.10, 0.08), P(-0.03, -0.13, 0.12), P(-0.15, -0.02, 0.11), P(-0.05, 0.10, 0.07), P(0.10, 0.06, 0.20), P(0.13, -0.10, 0.17), P(0.13, -0.28, 0.12), P(0.17, -0.42, 0.10)]
    return [cable(a, r, fray=0.55), cable(b, r, fray=0.55)]


def chest(y, front, drop):
    """two turns round the chest, back past the posts of the chair and across behind it; the knot at the back"""
    side = lambda s, y, e: [(s * front[1][0], y, front[1][1] - e), (s * front[2][0], y, front[2][1] - e), (s * (front[3][0] + e), y, front[3][1]), (s * (front[4][0] + e), y - drop * 0.3, front[4][1]),
                            (s * (1.17 + e), y - drop * 0.75, 0.62), (s * (1.28 + e), y - drop, 0.96), (s * (1.20 + e), y - drop, 1.19 + e), (s * 0.7, y - drop, 1.21 + e)]
    pts = []
    for turn in range(2):
        yy = y - 0.132 * turn + uni(-0.02, 0.02)
        e = 0.012 * turn
        r = side(1, yy, e)
        l = side(-1, yy - 0.07, e)
        if turn == 0:
            pts.append((-0.10, yy - drop, 1.23))
        pts += list(reversed(r)) if turn == 0 else [(0.12, yy - drop + 0.03, 1.23)] + list(reversed(r))
        pts.append((0, yy - 0.035, front[0] - e))
        pts += l
    pts.append((0.05, y - 0.25 - drop, 1.24))
    return merge([cable(pts)] + knot((0.02, y - 0.10 - drop, 1.24), (0, 0, 1)))


HIGH = [-0.70, (0.34, -0.72), (0.78, -0.66), (1.03, -0.32), (1.05, 0.12)]
LOW = [-0.56, (0.30, -0.59), (0.70, -0.56), (0.99, -0.28), (1.02, 0.12)]
finish("Rope_Chest_1", each(chest(2.74, HIGH, 0.0)), "rope", 60)
finish("Rope_Chest_2", each(chest(2.30, LOW, -0.02)), "rope", 60)


def bind(c, a, b, axis, turns, wide, seed, knot_at, knot_out):
    """rope wound tight round two things side by side: an oval of half-widths a and b about `axis`, the turns side by side"""
    random.seed(seed)
    c, axis = V(c), V(axis).normalized()
    u = V((1, 0, 0))
    v = axis.cross(u)
    pts = []
    per = 14
    for k in range(int(turns * per) + 1):
        t = k / per * math.tau
        # it must not lie like a machine's winding: each turn leans its own way
        lean = 0.03 * math.sin(t + int(k / per) * 1.7)
        ca, sa = math.cos(t), math.sin(t)
        q = (abs(ca) ** 2.6 + abs(sa) ** 2.6) ** (-1 / 2.6)
        pts.append(c + axis * (wide * (k / (turns * per) - 0.5) + lean) + u * ca * a * q + v * sa * b * q)
    return [cable(pts, 0.053, 0.47, 0.072)] + knot(knot_at, knot_out, 0.050, 0.72)


wr, an = [], []
for s in (-1, 1):
    wr += bind((s * 1.13, 2.17, -0.33), 0.30, 0.335, (0, 0, 1), 3.4, 0.46, 5 + s, (s * 1.43, 2.12, -0.33), (s, 0, 0))
    an += bind((s * 0.86, 0.56, -0.74), 0.50, 0.345, (0, 1, 0), 3.4, 0.46, 9 + s, (s * 1.36, 0.60, -0.74), (s, 0, 0))
finish("Rope_Wrists", each(merge(wr)), "rope", 60)
finish("Rope_Ankles", each(merge(an)), "rope", 60)

# fallen: loops thrown over one another, flat on the floor
random.seed(31)
pts = []
turns = 4
for k in range(turns * 10 + 1):
    t = k / 10 * math.tau
    i = k / 10
    r = 0.46 + 0.13 * math.sin(i * 2.3) + 0.05 * math.sin(t * 2 + i)
    pts.append((r * 1.25 * math.cos(t) + 0.16 * math.sin(i * 1.9), 0.08 + 0.055 * i + 0.05 * math.sin(t * 1.5 + i * 2), r * math.sin(t) + 0.14 * math.cos(i * 2.7)))
pts = [(1.45, 0.07, 0.62), (1.05, 0.07, 0.55), (0.8, 0.07, 0.25)] + pts + [(0.35, 0.22, -0.55), (-0.2, 0.10, -0.85), (-0.75, 0.07, -0.95)]
finish("Rope_Heap", each(merge([cable(pts, 0.064, 0.56, 0.10, fray=0.5)])), "rope", 60)

# ======================================================================================================================
# THE TENT
# ======================================================================================================================
finish("Counter_1", cyl((0, 0, 0), (0, 0.5, 0), [(0, 0.14), (0.02, 0.155), (0.06, 0.15), (0.10, 0.09), (0.20, 0.055), (0.27, 0.075), (0.29, 0.10), (0.32, 0.075), (0.36, 0.09), (0.42, 0.085), (0.47, 0.03)], 14), "wood", 40)
finish("Counter_2", merge([cyl((0, 0, 0), (0, 0.4, 0), [(0, 0.15), (0.02, 0.165), (0.07, 0.16), (0.10, 0.10), (0.24, 0.10), (0.27, 0.14), (0.34, 0.14)], 14)]
                          + [box((0.105 * math.cos(a), 0.37, 0.105 * math.sin(a)), (0.075, 0.08, 0.075)) for a in [math.tau * k / 4 + 0.78 for k in range(4)]]), "wood", 40)
finish("Counter_3", cyl((0, 0, 0), (0, 0.3, 0), [(0, 0.13), (0.02, 0.15), (0.07, 0.15), (0.09, 0.13), (0.11, 0.15), (0.16, 0.15), (0.18, 0.13)], 14), "wood", 40)


def roll(r, L, turns, tail, seed):
    """a strip of linen wound up: the spiral shows at its ends, the last hand's breadth lies loose"""
    random.seed(seed)
    n = int(turns * 14)
    line = []
    for i in range(n + 1):
        t = i / 14 * math.tau
        rr = 0.035 + (r - 0.035) * i / n
        line.append((rr * math.sin(t), r - rr * math.cos(t)))
    x0, y0 = line[-1]
    # from the last turn it runs down to the table and along it
    for i in range(1, 9):
        k = i / 8
        line.append((x0 + (r + tail - x0) * k, max(0.012, y0 * (1 - k) ** 2.2 + 0.02 * math.sin(k * 7) * (1 - k) + 0.012)))

    def f(u, v):
        i = min(int(u * (len(line) - 1)), len(line) - 2)
        k = u * (len(line) - 1) - i
        z = line[i][0] * (1 - k) + line[i + 1][0] * k
        y = line[i][1] * (1 - k) + line[i + 1][1] * k
        edge = 0.012 * math.sin(u * 60 + v * 3)
        return V(((v - 0.5) * L + edge, y, -z))
    return thicken(grid_surface(f, len(line) - 1, 2), 0.02)


finish("Linen_1", roll(0.17, 0.62, 4.2, 0.55, 1), "linen", 50)
finish("Linen_2", roll(0.13, 0.50, 3.2, 0.22, 2), "linen", 50)

markers("Captive", M["marker"])

for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    print("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "captive.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "captive.glb"), export_format="GLB", export_apply=True, export_animations=False)
if len(argv) < 2 or argv[1] != "none":
    show = sheets(OUT, ("Captive_M0", "Captive_MX", "Captive_MY"))
    parts = ["Seat_Wood", "Rope_Chest", "Rope_Wrists", "Rope_Ankles"]
    show("chair", [(k, (-2.6, 0, 0), 28) for k in parts] + [(k, (2.6, 0, 0), 205) for k in parts], (0, 4.2, -9.5), (0, 1.9, 0), lens=34)
    show("small", [("Rope_Heap", (-1.9, 0, 0), 0), ("Counter_1", (0.0, 0, 0), 0), ("Counter_2", (0.5, 0, 0), 20), ("Counter_3", (1.0, 0, 0), 0), ("Linen_1", (1.9, 0, 0), 25), ("Linen_2", (2.8, 0, 0), -20)], (0.4, 2.2, -4.2), (0.4, 0.1, 0), (1500, 700), lens=32)
print("DONE", len(made))
