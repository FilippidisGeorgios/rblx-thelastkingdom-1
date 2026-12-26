"""
make_opening.py - what the opening scene needs and no other place of ours has (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_opening.py -- <out_dir> [sheet,sheet]

  Wheat_1, Wheat_2   a handful of ripe wheat, 3 across, 3.4 high; stands on the ground, its middle the origin
  Ridge              the mountains behind the kingdom: 2400 wide, up to 330 high, facing +Z; the middle of its foot the origin
  Bird_Body, Bird_Wing   a crow: body along Z (its beak toward -Z), one wing from the shoulder (the origin) toward +X, 1.5 long
  Cloak_Wool, Cloak_Ermine   the King's cloak, from his shoulders to the floor behind him; the origin is the middle of his body
                     (his HumanoidRootPart: 2.5 over the floor), his front toward -Z
  Deep_*             THE DEEP ROOM under the castle: round, 30 to the wall, eight pillars, a dome; in its middle an old well that
                     was shut with a stone and is open. The middle of the well's mouth on the floor is the origin; who comes in
                     comes from +Z. Its wall is built where it is seen (the half toward -Z).
    Deep_Wall, Deep_Back   the stones, and the dark behind them     Deep_Pillar, Deep_Rib, Deep_Dome
    Deep_Floor, Deep_Step, Deep_Rim, Deep_Shaft                     Deep_Lid   the stone that shut it, in two halves
    Deep_Rune              the writing on the rim and the lid (it glows)
    Deep_Chain             the chains that held the lid

One unit is one stud, +Y up. One object, one material; tools/LoadOpening.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "opening_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(40)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wheat": material("wheat", srgb(206, 164, 92), 0, 0.9),
    "rock": material("rock", srgb(110, 104, 100), 0, 1.0),
    "crow": material("crow", srgb(24, 22, 24), 0, 0.9),
    "stone": material("stone", srgb(86, 84, 88), 0, 0.95),
    "slab": material("slab", srgb(74, 72, 76), 0, 0.9),
    "dark": material("dark", srgb(30, 30, 34), 0, 1.0),
    "rune": material("rune", srgb(170, 214, 226), 0, 0.4),
    "iron": material("iron", srgb(52, 48, 46), 0.8, 0.6),
    "velvet": material("velvet", srgb(92, 26, 34), 0, 0.95),
    "ermine": material("ermine", srgb(214, 206, 192), 0, 1.0),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform
TAU = math.tau


def ring(r, a, y=0.0):
    return V((math.sin(a) * r, y, -math.cos(a) * r))        # a = 0 is straight ahead (-Z)


def inward(name, bm, mat):
    """a sheet seen from inside: its faces toward the room's middle axis"""
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    s = 0.0
    for f in bm.faces:
        c = R(f.calc_center_median())
        n = R(f.normal)
        s += n.dot(V((-c.x, 12 - c.y, -c.z))) * f.calc_area()
    if s < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    ob = new_obj(name, bm, M[mat], True)
    made.append(ob)
    return ob


# ------------------------------------------------------------------ wheat
def ear(at, d, L, r):
    d = V(d).normalized()
    u = d.cross(V((0, 0, 1))).normalized()
    v = d.cross(u)
    bm = bmesh.new()
    rows = []
    for t, k in ((0.0, 0.35), (0.25, 1.0), (0.7, 0.85), (1.0, 0.12)):
        rows.append([bm.verts.new(B(V(at) + d * L * t + (u * math.cos(q / 4 * TAU) * r + v * math.sin(q / 4 * TAU) * r * 0.75) * k)) for q in range(4)])
    for i in range(3):
        for q in range(4):
            bm.faces.new((rows[i][q], rows[i][(q + 1) % 4], rows[i + 1][(q + 1) % 4], rows[i + 1][q]))
    # the beard: three thin blades past the tip
    for q in range(3):
        a = q / 3 * TAU + uni(0, 1)
        o = u * math.cos(a) + v * math.sin(a)
        b0 = V(at) + d * L * 0.55 + o * r * 0.8
        tip = V(at) + d * (L * 1.0 + 0.42) + o * (r + 0.13)
        s = d.cross(o).normalized() * 0.016
        x = [bm.verts.new(B(p)) for p in (b0 - s, b0 + s, tip)]
        bm.faces.new(x)
        y = [bm.verts.new(B(p)) for p in (b0 + s, b0 - s, tip)]
        bm.faces.new(y)
    return bm


def stalk(x, z, h, lean, turn):
    out = []
    d = V((math.cos(turn), 0, math.sin(turn)))
    pts = [V((x, -0.15, z)) + d * (lean * (t * t)) + V((0, (h + 0.15) * t, 0)) for t in (0, 0.55, 1.0)]
    out.append(tube(pts, [0.03, 0.026, 0.02], 3, cap=False))
    dd = (pts[2] - pts[1]).normalized() + d * 0.28 + V((0, -0.05, 0))
    out.append(ear(pts[2] - dd.normalized() * 0.04, dd, uni(0.46, 0.62), uni(0.075, 0.1)))
    # one dry leaf
    if random.random() < 0.7:
        a = uni(0, TAU)
        o = V((math.cos(a), 0, math.sin(a)))
        s = o.cross(V((0, 1, 0))) * 0.05
        p0 = pts[0].lerp(pts[1], uni(0.5, 1.0))
        p1 = p0 + o * uni(0.3, 0.5) + V((0, uni(0.3, 0.5), 0))
        p2 = p1 + o * uni(0.25, 0.45) - V((0, uni(0.1, 0.4), 0))
        bm = bmesh.new()
        for flip in (1, -1):
            vs = [bm.verts.new(B(p)) for p in (p0 - s * flip, p0 + s * flip, p1 + s * flip, p1 - s * flip)]
            bm.faces.new(vs)
            t = bm.verts.new(B(p2))
            bm.faces.new((vs[3], vs[2], t))
        out.append(bm)
    return out


for k in (1, 2):
    w = []
    for i in range(24):
        a, r = uni(0, TAU), 1.55 * math.sqrt(random.random())
        w += stalk(math.cos(a) * r, math.sin(a) * r, uni(2.35, 3.05), uni(0.1, 0.5), uni(-0.7, 0.7))
    bm = merge(w)
    ob = new_obj(f"Wheat_{k}", bm, M["wheat"], True)
    made.append(ob)

# ------------------------------------------------------------------ the mountains
seed = V((3.1, 8.2, 1.7))


def ridge(u, v):
    x = (u - 0.5) * 2400
    base = 130 + 130 * noise.noise(V((x / 420, 0.3, 0)) + seed) + 70 * noise.noise(V((x / 150, 4.3, 0)) + seed) + 26 * noise.noise(V((x / 55, 9.1, 0)) + seed)
    top = max(26, base) * (1 - 0.55 * abs(2 * u - 1) ** 3)
    y = top * v
    z = (1 - v) * 330 + noise.noise(V((x / 90, v * 3.0, 2)) + seed) * 90 * (1 - v) * v * 4 * 0.6
    y += noise.noise(V((x / 45, v * 5.0, 5)) + seed) * 22 * v * (1 - v) * 4
    return V((x, y - 6, z))


bm = grid_surface(ridge, 150, 9)
right_way(bm)
ob = new_obj("Ridge", bm, M["rock"], False)
made.append(ob)

# ------------------------------------------------------------------ a crow
w = [cyl((0, 0, -0.95), (0, 0, 0.95), [(0, 0.01), (0.22, 0.09), (0.4, 0.15), (0.6, 0.13), (1.0, 0.2), (1.35, 0.13), (1.6, 0.07), (1.9, 0.02)], 7)]
w.append(prism([(-0.03, 0), (0.03, 0), (0.03, 0.02), (-0.03, 0.02)], 0.5, 0.52, 0))
tail = bmesh.new()
vs = [tail.verts.new(B(p)) for p in ((-0.06, 0.02, 0.6), (0.06, 0.02, 0.6), (0.22, 0.0, 1.3), (-0.22, 0.0, 1.3))]
tail.faces.new(vs)
w.append(thicken(tail, 0.02))
finish("Bird_Body", merge(w), "crow", 60)
wing = bmesh.new()
pts = [(0, 0, -0.28), (0.55, 0.05, -0.42), (1.1, 0.03, -0.24), (1.55, 0, 0.12), (1.2, 0, 0.22), (0.95, 0, 0.3), (0.5, 0, 0.34), (0, 0, 0.34)]
wing.faces.new([wing.verts.new(B(p)) for p in pts])
finish("Bird_Wing", thicken(wing, 0.025), "crow", 60)

# ------------------------------------------------------------------ the King's cloak
def cloak(u, v, off=0.0):
    a = (u - 0.5) * 2 * math.radians(112 - 26 * v)          # 0 is straight behind him
    e = v ** 0.8
    rx = 1.62 + 0.75 * e
    rz = 0.86 + 0.95 * e
    fold = (0.03 + 0.15 * v) * math.cos(a * 8.5 + 0.7 * math.sin(v * 2.5)) + 0.05 * v * math.cos(a * 19)
    y = 1.72 - 0.34 * (abs(math.sin(a)) ** 3) * (1 - v) - 4.14 * v
    drag = max(0.0, v - 0.82) / 0.18                        # what lies on the floor behind him
    x = math.sin(a) * (rx + fold + off)
    z = math.cos(a) * (rz + fold + off) + 0.12 + 1.5 * drag * drag * max(0, math.cos(a))
    y = max(y, -2.45 + 0.05 * math.cos(a * 8.5)) + off * 0.4
    return V((x, y, z))


finish("Cloak_Wool", thicken(grid_surface(cloak, 60, 22), 0.07), "velvet", 60)
w = [
    thicken(grid_surface(lambda u, v: cloak(0.045 * u, v, 0.05), 3, 22), 0.16),
    thicken(grid_surface(lambda u, v: cloak(1 - 0.045 * u, v, 0.05), 3, 22), 0.16),
    thicken(grid_surface(lambda u, v: cloak(u, 0.955 + 0.045 * v, 0.05), 60, 2), 0.16),
    thicken(grid_surface(lambda u, v: cloak(u, 0.12 * v, 0.17), 60, 4), 0.26),
]
finish("Cloak_Ermine", each(merge(w)), "ermine", 60)

# ------------------------------------------------------------------ the deep room
RW, SPRING, TOP = 30.0, 19.0, 36.0


def block(a0, a1, r0, r1, y0, y1, bev=0.12, jit=0.0, n=2):
    """a stone of a ring: from angle a0 to a1, radius r0 to r1, height y0 to y1"""
    bm = bmesh.new()
    rows = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        rows.append([bm.verts.new(B(ring(r, a, y))) for r, y in ((r0, y0), (r1, y0), (r1, y1), (r0, y1))])
    for i in range(n):
        for k in range(4):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 4], rows[i + 1][(k + 1) % 4], rows[i + 1][k]))
    c0 = bm.faces.new(list(reversed(rows[0])))
    c1 = bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if jit:
        for v in bm.verts:
            p = R(v.co)
            v.co = B(p + V((uni(-jit, jit), uni(-jit, jit), uni(-jit, jit))))
    if bev:
        es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.7]
        bmesh.ops.bevel(bm, geom=es, offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    return bm


w = []
y = 0.0
row = 0
while y < SPRING - 0.2:
    h = uni(2.0, 2.9)
    h = min(h, SPRING - y)
    a = -1.95 + uni(0, 0.1)
    while a < 1.95:
        L = uni(3.4, 6.2) / RW
        out = uni(-0.28, 0.16)
        w.append(block(a + 0.004, a + L - 0.004, RW - 0.6 + out, RW + 1.2, y + 0.06, y + h - 0.06, 0.14, 0.05))
        a += L
    y += h
    row += 1
finish("Deep_Wall", merge(w), "stone", 30)

inward("Deep_Back", grid_surface(lambda u, v: ring(RW + 0.7, u * TAU, -1 + (SPRING + 1.5) * v), 40, 1, closed_u=True), "dark")


def dome(u, v):
    a = v * math.pi / 2
    return ring((RW + 0.5) * math.cos(a) + 0.2, u * TAU, SPRING + (TOP - SPRING) * math.sin(a))


inward("Deep_Dome", grid_surface(dome, 40, 9, closed_u=True), "stone")

PR = 21.5
w, rb = [], []
for k in range(8):
    a = (k + 0.5) / 8 * TAU
    p = ring(PR, a)
    w.append(cyl(p, p + V((0, SPRING - 1, 0)), [(0, 2.35), (0.7, 2.35), (0.9, 2.05), (1.5, 2.0), (1.75, 1.72), (2.0, 1.5), (9, 1.42), (SPRING - 4.4, 1.38), (SPRING - 4.1, 1.62), (SPRING - 3.8, 1.62), (SPRING - 3.4, 1.5), (SPRING - 2.4, 2.1), (SPRING - 1.9, 2.4), (SPRING - 1.0, 2.4)], 12, spin=uni(0, 1)))
    pts = []
    for i in range(11):
        t = i / 10
        b = t * math.pi / 2
        pts.append(ring(PR * math.cos(b) * 0.86 + 3.0, a, SPRING - 1.2 + (TOP - SPRING - 0.6) * math.sin(b)))
    rb.append(tube(pts, [0.85] * 11, 6))
    # and one to the wall
    rb.append(tube([ring(PR, a, SPRING - 1.0), ring(PR + 4, a, SPRING + 1.6), ring(RW + 0.4, a, SPRING + 2.4)], [0.7, 0.7, 0.7], 6))
w.append(cyl((0, TOP - 2.6, 0), (0, TOP - 0.6, 0), [(0, 2.6), (0.5, 3.4), (1.6, 3.4), (2.0, 3.0)], 16))
finish("Deep_Pillar", merge(w), "stone", 40)
finish("Deep_Rib", merge(rb), "stone", 50)

w = []
r = 10.4
while r < RW:
    d = uni(3.6, 4.6)
    n = max(10, int(r * TAU / uni(4.6, 5.6)))
    off = uni(0, 1)
    for k in range(n):
        a0, a1 = (k + off) / n * TAU, (k + 1 + off) / n * TAU
        sink = -0.22 if random.random() < 0.12 else uni(-0.05, 0.04)
        w.append(block(a0 + 0.05 / r, a1 - 0.05 / r, r + 0.05, r + d - 0.05, -0.8, sink, 0.07, 0.03, n=1))
    r += d
finish("Deep_Floor", merge(w), "slab", 30)

w = []
for r0, r1, y1, n in ((8.6, 10.4, 0.55, 20), (7.0, 8.7, 1.1, 18)):
    for k in range(n):
        w.append(block(k / n * TAU + 0.006, (k + 1) / n * TAU - 0.006, r0, r1, -0.6, y1 + uni(-0.03, 0.03), 0.09, 0.02, n=2))
finish("Deep_Step", merge(w), "slab", 30)
w = []
N = 14
for k in range(N):
    w.append(block(k / N * TAU + 0.008, (k + 1) / N * TAU - 0.008, 5.2, 7.05, 1.0, 3.1 + uni(-0.05, 0.05), 0.14, 0.03, n=3))
finish("Deep_Rim", merge(w), "stone", 30)
inward("Deep_Shaft", grid_surface(lambda u, v: ring(5.35, u * TAU, -34 + 36.0 * v), 24, 6, closed_u=True), "stone")

# the writing: every sign three or four strokes
SIGNS = [
    [((0, 0), (0, 1)), ((0, 1), (0.42, 0.62)), ((0, 0.62), (0.42, 0.28))],
    [((-0.3, 0), (-0.3, 1)), ((0.3, 0), (0.3, 1)), ((-0.3, 0.72), (0.3, 0.3))],
    [((0, 0), (0, 1)), ((0, 0.55), (0.4, 1)), ((0, 0.55), (-0.4, 1))],
    [((-0.35, 0), (0.35, 1)), ((0.35, 0), (-0.35, 1))],
    [((0, 0), (0, 1)), ((-0.32, 0.3), (0.32, 0.7))],
    [((-0.28, 0), (-0.28, 1)), ((-0.28, 1), (0.3, 0.7)), ((0.3, 0.7), (-0.28, 0.45)), ((-0.28, 0.45), (0.32, 0))],
]
w = []


def stroke(frame, p, q, width=0.09, deep=0.05):
    """a cut line in the plane of `frame` (origin, across, up, out)"""
    o, ax, up, n = frame
    a, b = o + ax * p[0] + up * p[1], o + ax * q[0] + up * q[1]
    return timber(a, b, width, deep, up=n, bev=0.01, n=1, worn=0)


for k in range(N * 2):
    a = (k + 0.5) / (N * 2) * TAU
    n = ring(1, a)
    ax = V((math.cos(a), 0, math.sin(a)))
    s = SIGNS[random.randrange(len(SIGNS))]
    for (x0, y0), (x1, y1) in s:
        w.append(stroke((ring(7.06, a, 1.45), ax, V((0, 1, 0)), n), (x0 * 0.8, y0 * 1.2), (x1 * 0.8, y1 * 1.2)))

# the stone that shut it: two halves, thrown to the left and leaning on the right
lid = []
for side in (0, 1):
    bm = bmesh.new()
    pts = []
    n = 14
    for i in range(n + 1):
        a = (i / n) * math.pi + side * math.pi
        pts.append((math.cos(a) * 6.3, math.sin(a) * 6.3))
    crack = [(-6.3 + 12.6 * i / 6, noise.noise(V((i * 1.3, 2.2, 0))) * 1.3) for i in range(1, 6)]
    pts += crack if side == 0 else list(reversed(crack))
    half = prism(pts, 0, 1.0, 0.12, 0.0)
    marks = []
    for q in range(7):
        a = (q + 0.5) / 7 * math.pi + side * math.pi
        c = V((math.cos(a) * 4.9, math.sin(a) * 4.9, -0.02))
        s = SIGNS[(q * 5 + side) % len(SIGNS)]
        ax, up = V((-math.sin(a), math.cos(a), 0)), V((math.cos(a), math.sin(a), 0))
        for (x0, y0), (x1, y1) in s:
            marks.append(stroke((c, ax, up, V((0, 0, -1))), (x0 * 0.8, y0 * 0.95 - 0.45), (x1 * 0.8, y1 * 0.95 - 0.45), 0.1, 0.06))
    if side == 0:
        # flat on the floor to the left, its writing up, one edge on the step
        turn = Matrix.Rotation(math.radians(82), 3, "X") @ Matrix.Rotation(math.radians(20), 3, "Z")
        at = V((-13.6, 1.05, 5.4))
    else:
        turn = Matrix.Rotation(math.radians(148), 3, "Y") @ Matrix.Rotation(math.radians(36), 3, "X") @ Matrix.Rotation(math.radians(168), 3, "Z")
        at = V((11.6, 3.3, -1.0))
    lid.append(transform(half, lambda p, t=turn, o=at: t @ p + o))
    for m in marks:
        w.append(transform(m, lambda p, t=turn, o=at: t @ p + o))
finish("Deep_Lid", merge(lid), "stone", 30)
finish("Deep_Rune", merge(w), "rune", 30)

# chains: from four pillars down to the floor by the well
w = []
for k, reach in ((1, 11.8), (6, 12.2), (2, 12.6), (5, 11.4)):
    a = (k + 0.5) / 8 * TAU
    p0, p1 = ring(PR - 1.5, a, 11.5), ring(reach, a + uni(-0.1, 0.1), 0.25)
    n = 26
    pts = []
    for i in range(n + 1):
        t = i / n
        p = p0.lerp(p1, t)
        p.y = 0.25 + (11.25) * (1 - t) ** 2.4
        pts.append(p)
    for i in range(n):
        c, d = (pts[i] + pts[i + 1]) / 2, (pts[i + 1] - pts[i])
        L = d.length
        d.normalize()
        side = d.cross(V((0, 1, 0))).normalized()
        if i % 2:
            side = side.cross(d).normalized()
        nrm = d.cross(side)
        w.append(coil(c, nrm, 1.0, 0.0, 1, 0.085, 4, 8, oval=(L * 0.72, 0.24), hint=d))
finish("Deep_Chain", merge(w), "iron", 50)

markers("Opening", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "opening.glb"), export_format="GLB", export_apply=True, export_animations=False)

photograph = sheets(OUT, ("Opening_M0", "Opening_MX", "Opening_MY"))


def show(name, *a, **k):
    if len(argv) < 2 or name in argv[1].split(","):
        photograph(name, *a, **k)


show("small", [("Wheat_1", (-3, 0, 0), 0), ("Wheat_2", (0, 0, 0), 0), ("Bird", (4, 2, 0), 40)], (0.5, 3.2, 9), (0.5, 1.8, 0), res=(1200, 700))
show("cloak", [("Cloak", (0, 2.5, 0), 150), ("Cloak", (7, 2.5, 0), 40)], (3.5, 4.2, 13), (3.5, 2.4, 0), res=(1200, 700))
show("deep", [("Deep", (0, 0, 0), 0)], (3, 7, 27), (0, 7, -6), res=(1300, 700), lens=19)
print("DONE", len(made))
