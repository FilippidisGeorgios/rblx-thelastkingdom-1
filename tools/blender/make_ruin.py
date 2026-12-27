"""
make_ruin.py - the stone of the castle that was boxes: the tower that came down, the heaps one climbs it by, the arches of the
gates and of the tower windows, a stand of arms (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_ruin.py -- <out_dir>

  Shaft_1 .. _3        a length of the fallen tower, hollow, laid course by course, both ends broken: 22 along X, 8.6 round
                       its own middle
  Stump_Stone          what still stands of it: its foot at y = 0, 9.4 round, 8 to 17 high
  Scree_Stone          a slope of fallen stone one can walk up: 27 long, 16.2 high, its foot at z = +13.5, y = 0
  Parapet_1, _2        a merlon with its piece of wall, thrown down
  GateArch_Ring, _Wall the arch over a passage: 42 wide; zero at the middle of its springing line. The wall reaches 22.3 up
  Grille_Wood, _Iron   the portcullis: 41 wide, 30 high, its spikes on y = 0 (Server/World/AreaService lifts it)
  WindowArch_Stone, _Hood, _Dark    the head of a tower window 4 wide: zero at the middle of its springing line, its face at +Z
  Arms_Wood, _Iron, _Cord           eight spears stood together, their feet on y = 0
  prints how a wagon (make_wagon.py) lies when it is turned over

One unit is one stud, +Y up. tools/MendStone.luau sets them down.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "ruin_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(404)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(150, 138, 116), 0, 0.95),
    "dark": material("dark", srgb(22, 20, 20), 0, 1),
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "iron": material("iron", srgb(66, 62, 58), 0.7, 0.6),
    "cord": material("cord", srgb(140, 120, 88), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform


def solid(pts, bev=0.0):
    """a closed stone from its eight corners: near face a b c d, far face e f g h, each going round the same way"""
    bm = bmesh.new()
    v = [bm.verts.new(B(p)) for p in pts]
    for q in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([v[i] for i in q])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bev:
        front = bm.faces[:1] if False else [f for f in bm.faces if set(f.verts) == set(v[:4])]
        bmesh.ops.bevel(bm, geom=list({e for f in front for e in f.edges}), offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    return bm


def masonry(r, wall, lo, hi, top, course, per, put, gone=0.03, seed=1):
    """
    a round wall laid course by course. `put(t, a, r)` gives the place of a point t along the axis, a round it, r from it;
    the wall stands between lo(a) and hi(a), and `top` is the farthest it can reach.
    """
    random.seed(seed)
    out = []
    n = int(math.ceil(top / course))
    for i in range(n):
        t0, t1 = i * course, (i + 1) * course
        shift = (i % 2) * 0.5 + uni(-0.12, 0.12)
        cuts = sorted((k + shift + uni(-0.16, 0.16)) / per * math.tau for k in range(per))
        for k in range(per):
            a0, a1 = cuts[k], cuts[(k + 1) % per] + (math.tau if k == per - 1 else 0)
            am, tm = (a0 + a1) / 2, (t0 + t1) / 2
            if tm < lo(am) or tm > hi(am):
                continue
            ragged = tm - course < lo(am) or tm + course > hi(am)
            if not ragged and random.random() < gone:
                continue
            g, h = 0.045 / r, 0.045
            rr = r + uni(-0.09, 0.12)
            deep = wall if ragged else 0.75
            tl = uni(0, 0.5) if ragged and random.random() < 0.5 else 0
            c = [(t0 + h, a0 + g), (t1 - h - tl, a0 + g), (t1 - h - tl, a1 - g), (t0 + h, a1 - g)]
            near = [put(t, a, rr + uni(-0.05, 0.05)) for t, a in c]
            far = [put(t, a, r - deep) for t, a in c]
            out.append(solid(near + far, 0.1))
    # what lies behind the joints, and the inside of the wall
    rows = 40
    bm = bmesh.new()
    ring = []
    for k in range(rows):
        a = k / rows * math.tau
        l, u = lo(a) + course * 0.35, hi(a) - course * 0.35
        ring.append([bm.verts.new(B(put(t, a, q))) for t, q in ((l, r - 0.42), (u, r - 0.42), (u, r - wall), ((l + u) / 2, r - wall - 0.1), (l, r - wall))])
    for k in range(rows):
        x, y = ring[k], ring[(k + 1) % rows]
        for j in range(5):
            bm.faces.new((x[j], x[(j + 1) % 5], y[(j + 1) % 5], y[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    out.append(bm)
    return out


# ----------------------------------------------------------------- the tower that lies across the yard
def ragged(seed, by):
    s = V((seed * 3.7, seed * 1.9, 0))
    return lambda a: by * (0.5 + 0.5 * noise.noise(V((math.cos(a) * 1.5, math.sin(a) * 1.5, 0)) + s) + 0.35 * noise.noise(V((math.cos(a) * 4, math.sin(a) * 4, 3)) + s))


R1, L1 = 8.6, 22.0
for i in range(3):
    lo, hi = ragged(11 + i * 7, 2.6), ragged(14 + i * 5, 2.6)
    parts = masonry(R1, 2.0, lambda a: max(0, lo(a)), lambda a: L1 - max(0, hi(a)), L1, L1 / 14, 21,
                    lambda t, a, r: V((t - L1 / 2, math.cos(a) * r, math.sin(a) * r)), 0.03, 60 + i)
    finish(f"Shaft_{i + 1}", merge(parts), "stone", 30)

s = V((5.5, 2.5, 0))
def crest(a):
    return 12.2 + 4.2 * math.cos(a - 2.5) + 2.2 * noise.noise(V((math.cos(a) * 2.4, math.sin(a) * 2.4, 1)) + s)
parts = masonry(9.4, 2.4, lambda a: -1.6, crest, 18.0, 1.5, 23, lambda t, a, r: V((math.cos(a) * r, t, math.sin(a) * r)), 0.02, 71)
finish("Stump_Stone", merge(parts), "stone", 30)

# ----------------------------------------------------------------- the slope one climbs
RUN, RISE, WIDE = 27.0, 16.2, 9.0
def face(x, z):
    """the height of the heap at a place"""
    t = max(0.0, min(1.0, (RUN / 2 - z) / RUN))
    y = RISE * t
    out = max(0.0, abs(x) - WIDE / 2)
    return y - out * 1.45


random.seed(93)
seed = V((4, 9, 2))
def ground(u, v):
    z = RUN / 2 + 1.2 - (RUN + 1.2) * v
    top = max(0.0, face(0, z))
    half = WIDE / 2 + top / 1.45 + 0.8
    x = (u * 2 - 1) * half
    y = face(x, z) - 0.55
    q = V((x, 0, z))
    y += 0.5 * noise.noise(q * 0.45 + seed) + 0.5 * noise.noise(q * 1.1 + seed) + 0.25 * noise.noise(q * 2.6 + seed)
    return V((x, max(-0.5, y), z))
parts = [grid_surface(ground, 34, 28)]
for i in range(340):
    z = uni(-RUN / 2, RUN / 2 + 1.5)
    top = max(0.0, face(0, z))
    half = WIDE / 2 + top / 1.45 + 1.4
    x = uni(-half, half)
    y = max(0.0, face(x, z))
    way = abs(x) < WIDE / 2 - 0.4
    r = uni(0.7, 1.5) if way else (uni(0.6, 1.2) if random.random() < 0.6 else uni(1.2, 2.1))
    b = chunk(r, random.choice((8, 9, 11)), 300 + i, random.choice(((1.25, 0.7, 1), (1, 0.65, 1.3), (1.1, 0.9, 1))), 0.06 if r > 1.25 else 0)
    lean = Matrix.Rotation(math.atan2(RISE, RUN) * (1 if way else uni(0.4, 1.4)), 3, "X")
    turn = Matrix.Rotation(uni(0, math.tau), 3, "Y")
    side = Matrix.Rotation(0 if way else -math.copysign(uni(0.2, 0.9), x), 3, "Z")
    sink = r * (uni(0.62, 0.86) if way else uni(0.35, 0.7))
    transform(b, lambda p: side @ (lean @ (turn @ p)) + V((x, y - sink, z)))
    parts.append(b)
finish("Scree_Stone", merge(parts), "stone", 30)

# ----------------------------------------------------------------- a piece of the crown
def blocks(rows, h, depth, seed):
    """a flat piece of wall: rows of (x from, x to) from the foot up"""
    random.seed(seed)
    out = []
    for i, row in enumerate(rows):
        for x0, x1 in row:
            y = (i + 0.5) * h
            out.append(timber((x0 + 0.03, y, uni(-0.05, 0.05)), (x1 - 0.03, y + uni(-0.02, 0.02), uni(-0.05, 0.05)), depth + uni(-0.1, 0.1), h - 0.05, bev=0.1, n=2, worn=0.05))
    return out
finish("Parapet_1", merge(blocks([[(-2.6, -0.9), (-0.9, 1.1), (1.1, 3.1)], [(-1.8, 0.2), (0.2, 1.9)], [(-1.8, -0.5), (-0.5, 1.9)], [(-1.8, 0.4), (0.4, 1.9)]], 1.3, 2.4, 8)), "stone", 40)
finish("Parapet_2", merge(blocks([[(-2.2, -0.2), (-0.2, 2.6)], [(-1.2, 0.6), (0.6, 1.8)], [(-1.2, 1.1)]], 1.3, 2.4, 9)), "stone", 40)

# ----------------------------------------------------------------- the arch over a passage
def ring_stones(r0, r1, count, zs, seed, key=0.0, bev=0.09, gap=0.05):
    random.seed(seed)
    out = []
    for j in range(len(zs) - 1):
        for k in range(count):
            a0, a1 = k / count * math.pi + gap / r1, (k + 1) / count * math.pi - gap / r1
            ro = r1 + (key if k == count // 2 else 0) + uni(-0.03, 0.03) * r1 * 0.2
            pts = [(math.cos(a0) * r0, math.sin(a0) * r0), (math.cos((a0 + a1) / 2) * r0, math.sin((a0 + a1) / 2) * r0), (math.cos(a1) * r0, math.sin(a1) * r0),
                   (math.cos(a1) * ro, math.sin(a1) * ro), (math.cos((a0 + a1) / 2) * ro, math.sin((a0 + a1) / 2) * ro), (math.cos(a0) * ro, math.sin(a0) * ro)]
            e = uni(-0.08, 0.08) if j in (0, len(zs) - 2) else 0
            out.append(prism(pts, zs[j] + gap / 2 + (e if j == 0 else 0), zs[j + 1] - gap / 2 + (e if j == len(zs) - 2 else 0), bev))
    return out


# (a slot is left open along the middle: the portcullis goes up through it)
parts = ring_stones(21.0, 24.6, 21, (-9.8, -5.4, -1.3), 15, 1.0, 0.12, 0.07) + ring_stones(21.0, 24.6, 21, (1.3, 5.4, 9.8), 16, 1.0, 0.12, 0.07)
for s in (-1, 1):
    parts.append(prism([(s * 20.6, -1.3), (s * 25, -1.3), (s * 25, 0), (s * 20.4, 0), (s * 20.4, -0.5)][::s], -10.1, 10.1, 0.12))
finish("GateArch_Ring", merge(parts), "stone", 30)
parts = []
for z, flip in ((-9.0, 1), (9.0, -1)):
    def f(u, v, z=z):
        # (the corners of the wall are among the points)
        q, c = u * 40, math.atan2(22.3, 25)
        a = q / 10 * c if q <= 10 else (c + (q - 10) / 20 * (math.pi - 2 * c) if q <= 30 else math.pi - (40 - q) / 10 * c)
        inner = V((math.cos(a) * 23.4, math.sin(a) * 23.4, z))
        k = min(25 / max(1e-6, abs(math.cos(a))), 22.3 / max(1e-6, math.sin(a)))
        outer = V((math.cos(a) * k, math.sin(a) * k, z))
        return inner.lerp(outer, v)
    parts.append(grid_surface(f, 40, 1))
bm = merge(parts)
for f in bm.faces:
    f.normal_update()
    want = -1 if R(f.calc_center_median()).z < 0 else 1
    if R(f.normal).z * want < 0:
        f.normal_flip()
ob = new_obj("GateArch_Wall", bm, M["stone"], False)
made.append(ob)

# ----------------------------------------------------------------- the grille
random.seed(5)
wood, iron = [], []
N, SPAN, TALL = 13, 41.0, 30.0
xs = [-SPAN / 2 + 0.5 + k * (SPAN - 1) / (N - 1) for k in range(N)]
ys = [4.4 + k * 4.1 for k in range(7)]
for x in xs:
    wood.append(timber((x, 1.7, 0), (x, TALL, 0), 0.84, 0.72, up=(0, 0, 1), bev=0.08, n=10, worn=0.03))
    # the shoe: a sleeve of iron and a square point
    iron.append(cyl((x, 2.5, 0), (x, 0, 0), [(0, 0.6), (0.9, 0.62), (1.0, 0.5), (2.5, 0.02)], 4, math.pi / 4))
for y in ys:
    wood.append(timber((-SPAN / 2, y, 0.52), (SPAN / 2, y + uni(-0.05, 0.05), 0.52), 0.42, 0.95, bev=0.07, n=14, worn=0.03))
    iron.append(timber((-SPAN / 2 - 0.05, y, 0.77), (SPAN / 2 + 0.05, y, 0.77), 0.1, 0.34, bev=0.02, n=10, worn=0.01))
    for x in xs:
        iron.append(ball((x, y, 0.84), 0.2, 6, (1, 1, 0.55)))
finish("Grille_Wood", merge(wood), "wood", 40)
finish("Grille_Iron", merge(iron), "iron", 40)

# ----------------------------------------------------------------- the head of a tower window
parts = ring_stones(2.0, 3.25, 7, (-1.4, 1.75), 22, 0.35, 0.07, 0.03)
finish("WindowArch_Stone", merge(parts), "stone", 30)
def drip(u, v):
    a = u * math.pi
    r, z = ((3.18, 1.0), (3.18, 2.0), (3.55, 2.25), (3.9, 2.05), (3.9, 1.0), (3.18, 1.0))[int(round(v * 5))]
    return V((math.cos(a) * r, math.sin(a) * r, z))
parts = [grid_surface(drip, 22, 5)]
for s in (-1, 1):
    parts.append(timber((s * 3.62, -0.55, 1.6), (s * 3.62, 0.1, 1.6), 0.95, 0.95, up=(0, 0, 1), bev=0.12, n=2, worn=0.03))
finish("WindowArch_Hood", merge(parts), "stone", 30)
bm = bmesh.new()
c = bm.verts.new(B((0, 0, 1.2)))
edge = [bm.verts.new(B((math.cos(k / 14 * math.pi) * 2.1, math.sin(k / 14 * math.pi) * 2.1, 1.2))) for k in range(15)]
for k in range(14):
    f = bm.faces.new((c, edge[k], edge[k + 1]))
    f.normal_update()
    if R(f.normal).z < 0:
        f.normal_flip()
ob = new_obj("WindowArch_Dark", bm, M["dark"], False)
made.append(ob)

# ----------------------------------------------------------------- spears stood together
random.seed(12)
wood, iron = [], []
top = V((0, 7.0, 0))
for k in range(8):
    a = k / 8 * math.tau + uni(-0.14, 0.14)
    foot = V((math.cos(a) * 2.3, 0.0, math.sin(a) * 2.3))
    near = top + V((math.cos(a + 1.9) * 0.22, 0, math.sin(a + 1.9) * 0.22))
    d = (near - foot).normalized()
    long = uni(8.7, 9.3)
    end = foot + d * long
    wood.append(cyl(foot, end, [(0, 0.085), (0.1, 0.1), (long * 0.5, 0.105), (long, 0.085)], 7))
    iron.append(cyl(end - d * 0.45, end + d * 0.35, [(0, 0.12), (0.06, 0.13), (0.5, 0.115), (0.8, 0.07)], 8))
    # the leaf: a flat diamond, thick in the middle
    side = d.cross(V((0, 1, 0))).normalized()
    side = Matrix.Rotation(uni(0, math.pi), 3, d) @ side
    flat = d.cross(side)
    rows = [(0.2, 0.05, 0.05), (0.42, 0.2, 0.06), (0.62, 0.23, 0.06), (1.1, 0.14, 0.045), (1.5, 0.015, 0.01)]
    bm = bmesh.new()
    vs = [[bm.verts.new(B(end + d * t + side * w * x + flat * h * y)) for x, y in ((1, 0), (0, 1), (-1, 0), (0, -1))] for t, w, h in rows]
    for i in range(len(vs) - 1):
        for j in range(4):
            bm.faces.new((vs[i][j], vs[i][(j + 1) % 4], vs[i + 1][(j + 1) % 4], vs[i + 1][j]))
    bm.faces.new(vs[0][::-1]); bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    iron.append(bm)
    iron.append(cyl(foot - d * 0.0, foot + d * 0.4, [(0, 0.03), (0.2, 0.11), (0.4, 0.115)], 7))
finish("Arms_Wood", merge(wood), "wood", 50)
finish("Arms_Iron", merge(iron), "iron", 25)
finish("Arms_Cord", coil((0, 7.0, 0), (0, 1, 0), 0.42, 0.36, 4, hint=(1, 0, 0), thick=0.055), "cord", 60)

# ----------------------------------------------------------------- how a wagon lies when it is turned over
try:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(OUT), "wagon", "wagon.glb"))
    pts = []
    for ob in set(bpy.data.objects) - before:
        if ob.type == "MESH" and ob.name.startswith("Wagon"):
            pts += [R(ob.matrix_world @ v.co) for v in ob.data.vertices]
    for ob in set(bpy.data.objects) - before:
        bpy.data.objects.remove(ob, do_unlink=True)
    lo, hi = [min(p[i] for p in pts) for i in range(3)], [max(p[i] for p in pts) for i in range(3)]
    print("WAGON box", [round(x, 2) for x in lo], [round(x, 2) for x in hi])
    # the line it rests on when it lies on its side: the lowest hull edge of its section, by the angle that levels it
    best = []
    for deg in range(60, 181, 2):
        r = math.radians(deg)
        c, s_ = math.cos(r), math.sin(r)
        ys = [(p.x * s_ + p.y * c, p.x * c - p.y * s_) for p in pts]
        low = min(y for y, _ in ys)
        near = [x for y, x in ys if y < low + 0.12]
        best.append((round(max(near) - min(near), 2), deg, round(low, 3), round(min(near), 2), round(max(near), 2)))
    best.sort(reverse=True)
    print("WAGON rests", best[:6])
except Exception as e:  # the album's wagon is not made yet
    print("WAGON not measured", e)

markers("Ruin", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ruin.glb"), export_format="GLB", export_apply=True, export_animations=False)
show = sheets(OUT, ("Ruin_M0", "Ruin_MX", "Ruin_MY"))
show("a", [("Stump", (-24, 0, 0), 0), ("Shaft_1", (-2, 7.7, 0), 0), ("Shaft_2", (20.5, 7.7, 0.4), Matrix.Rotation(1.1, 4, "X")), ("Scree", (-2, 0, 13), 0), ("Parapet_1", (34, 1.2, 6), Matrix.Rotation(1.4, 4, "X")), ("Parapet_2", (30, 0, 11), 30)], (22, 22, 58), (2, 5, 2), lens=30)
show("b", [("GateArch", (0, 25, 0), 0), ("Grille", (0, 22, 0), 0)], (12, 9, 62), (0, 30, 0), lens=26)
show("c", [("WindowArch", (0, 3, 0), 0), ("Arms", (9, 0, 0), 0)], (3, 5, 17), (4, 4.4, 0), lens=30)
