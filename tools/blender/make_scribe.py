"""
make_scribe.py - the scribe's corner in the keep, area 9 (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_scribe.py -- <out_dir>

The one living person in the castle, at a desk he has not left in forty years. It was eight boxes, higher than his chest,
and he stood in front of it with his back to it. Now: a writing desk with a sloped board, pointed arches on the side the
party sees, a book open on it, ink, candles that have run down over each other, scrolls, and what forty years of writing
leave behind: stacks of sheets on the floor. And the chest of three drawers with the star he speaks of.

One unit is one stud, +Y up. The side the PARTY sees is -Z; he stands on the +Z side. The origin is the floor under the
middle of the desk. Each object is one mesh with one material; tools/BuildScribe.luau gives it the game's own.
The writing itself is in the game: two thin parts over the pages (configs/ScribeBook, Shared/Anim/ScribeMotion).
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "scribe_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(911)
bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    "wood": material("wood", srgb(96, 68, 46), 0, 0.7),
    "iron": material("iron", srgb(52, 50, 50), 1, 0.6),
    "leather": material("leather", srgb(70, 42, 30), 0, 0.6),
    "paper": material("paper", srgb(196, 178, 138), 0, 0.95),
    "wax": material("wax", srgb(214, 200, 164), 0, 0.5),
    "ink": material("ink", srgb(18, 16, 20), 0, 0.2),
    "clay": material("clay", srgb(92, 74, 60), 0, 0.8),
    "feather": material("feather", srgb(206, 200, 186), 0, 0.9),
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


def scroll(a, b, r, seg=9):
    """a rolled sheet: a tube whose ends show the hole it was rolled round"""
    L = (Vector(b) - Vector(a)).length
    return rings(a, b, [(0.10, r * 0.30), (0.0, r * 0.36), (0.02, r * 0.62), (0.0, r * 0.96), (0.03, r), (L - 0.03, r * 0.98), (L, r * 0.94), (L - 0.02, r * 0.62), (L, r * 0.36), (L - 0.10, r * 0.30)], seg, random.random())


# --- the slope of the writing board: everything that lies on it is built flat and laid on it here ------------------
SLOPE = math.atan2(0.80, 2.25)
O = Vector((0, 3.459, 0.15))
N = Vector((0, math.cos(SLOPE), math.sin(SLOPE)))
D = Vector((0, -math.sin(SLOPE), math.cos(SLOPE)))


def lay(bm):
    return transform(bm, lambda p: O + Vector((p.x, 0, 0)) + N * p.y + D * p.z)


# --- the desk ------------------------------------------------------------------------------------------------------
def end_board(x):
    """a side: one wide board, cut to an S on both edges, on a foot like a sledge's"""
    half = lambda y: 0.78 + 0.46 * (0.5 + 0.5 * math.cos((y - 0.28) / 2.45 * math.tau)) ** 1.3
    ys = [0.28 + 2.47 * i / 16 for i in range(17)]
    pts = [(half(y), y) for y in ys] + [(-half(y), y) for y in reversed(ys)]
    b = slab(pts, x - 0.13, x + 0.13)
    bmesh.ops.bevel(b, geom=[e for e in b.edges if abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-5], offset=0.03, segments=1, affect="EDGES", clamp_overlap=True)
    foot = slab([(-1.52, 0.0), (-1.05, 0.0), (-0.85, 0.10), (0.85, 0.10), (1.05, 0.0), (1.52, 0.0), (1.52, 0.16), (1.30, 0.32), (-1.30, 0.32), (-1.52, 0.16)], x - 0.20, x + 0.20)
    return [b, foot]


def lancet(cx, w, y0, spring, top, z, r):
    """a pointed arch as a moulding: up, over in two arcs, down"""
    pts = [(cx - w, y0)]
    for i in range(9):
        t = i / 8
        pts.append((cx - w * math.cos(t * math.pi / 2) ** 0.8 if t < 1 else cx, spring + (top - spring) * math.sin(t * math.pi / 2) ** 1.25))
    pts += [(2 * cx - x, y) for x, y in reversed(pts[:-1])]
    return tube([Vector((x, y, z)) for x, y in pts], [r] * len(pts), 6)


wood, irons = [], []
for x in (-3.12, 3.12):
    wood += end_board(x)
wood.append(bbox(-3.62, 3.62, 2.75, 2.95, -1.45, 1.45, 0.045, 0.012))                                   # the top
wood.append(bbox(-3.50, 3.50, 2.66, 2.76, -1.36, 1.36, 0.03))
wood.append(bbox(-3.0, 3.0, 2.26, 2.66, -1.20, -1.02, 0.03))                                           # the frame the party sees
wood.append(bbox(-3.0, 3.0, 0.42, 0.78, -1.20, -1.02, 0.03))
for x in (-2.86, -0.98, 0.98, 2.86):
    wood.append(bbox(x - 0.14, x + 0.14, 0.76, 2.28, -1.19, -1.03, 0.025))
for x in (-1.92, 0.0, 1.92):
    wood.append(bbox(x - 0.84, x + 0.84, 0.74, 2.30, -1.09, -1.03, 0.0))                                # panels, set back
    for q in (-0.40, 0.40):
        wood.append(lancet(x + q, 0.34, 0.80, 1.45, 2.00, -1.10, 0.042))
        wood.append(lancet(x + q, 0.21, 0.80, 1.38, 1.76, -1.095, 0.026))
    wood.append(rings((x, 2.02, -1.12), (x, 2.02, -1.06), [(0, 0.05), (0.0, 0.11), (0.06, 0.11)], 10))   # a boss between the points
    wood.append(bbox(x - 0.035, x + 0.035, 0.78, 1.45, -1.13, -1.05, 0.0))
wood.append(bbox(-3.0, 3.0, 0.40, 0.58, 0.72, 1.02, 0.04, 0.01))                                        # where he rests his feet
for x in (-3.12, 3.12):                                                                                # the pegs of the rails
    s = 1 if x > 0 else -1
    for y in (0.60, 2.46):
        wood.append(rings((x + s * 0.10, y, -1.11), (x + s * 0.20, y, -1.11), [(0, 0.055), (0.09, 0.055), (0.1, 0.04)], 6))
# the sloped box on it
W = 2.28
side = [(1.36, 2.95), (1.36, 3.02), (-0.98, 3.02 + 2.34 * math.tan(SLOPE) - 0.02), (-0.98, 2.95)]
for x in (-W + 0.07, W - 0.07):
    wood.append(slab(side, x - 0.07, x + 0.07))
wood.append(bbox(-W, W, 2.95, 3.80, -1.02, -0.92, 0.0))
for i in range(4):                                                                                      # its lid: four boards
    x0 = -W - 0.06 + (2 * W + 0.12) * i / 4
    b = bbox(x0 + 0.008, x0 + (2 * W + 0.12) / 4 - 0.008, -0.13, 0.0, -1.32, 1.26, 0.018, 0.006)
    wood.append(lay(b))
wood.append(lay(bbox(-W - 0.06, W + 0.06, -0.02, 0.16, 1.18, 1.29, 0.035)))                              # the lip that holds the book
wood.append(bbox(-W - 0.12, W + 0.12, 3.76, 3.93, -1.17, -0.98, 0.05))                                   # a moulding along its head
finish("Desk_Wood", merge(wood), "wood", 34)

for x in (-3.12, 3.12):
    s = 1 if x > 0 else -1
    for z in (-0.9, 0.9):
        irons.append(bbox(x + s * 0.125, x + s * 0.155, 0.30, 0.95, z - 0.09, z + 0.09, 0.012))
        for y in (0.45, 0.80):
            irons.append(ball((x + s * 0.16, y, z), 0.035, 6))
for x in (-W + 0.35, W - 0.35):                                                                          # the hinges of the lid
    irons.append(lay(bbox(x - 0.07, x + 0.07, 0.0, 0.022, -1.30, -0.72, 0.008)))
    irons.append(lay(rings((x - 0.10, 0.02, -1.31), (x + 0.10, 0.02, -1.31), [(0, 0.05), (0.2, 0.05)], 8)))
finish("Desk_Iron", merge(irons), "iron", 40)

# --- the book ------------------------------------------------------------------------------------------------------
PW, PH = 1.92, 2.06          # one page
ZC = 0.06


def page_h(u):               # the height of the sheets, from the gutter (0) to the edge (1)
    return 0.05 + 0.185 * (1 - math.exp(-u * 9)) * (1 - 0.20 * u)


covers = []
for s in (-1, 1):
    covers.append(lay(bbox(min(s * 0.08, s * (PW + 0.09)), max(s * 0.08, s * (PW + 0.09)), 0.0, 0.055, ZC - PH / 2 - 0.09, ZC + PH / 2 + 0.07, 0.02)))
covers.append(lay(bbox(-0.12, 0.12, 0.0, 0.045, ZC - PH / 2 - 0.09, ZC + PH / 2 + 0.07, 0.015)))
finish("Book_Cover", merge(covers), "leather")
pages = []
for s in (-1, 1):
    def top(u, v, s=s):
        x = PW * u
        z = ZC - PH / 2 + PH * v
        return Vector((s * (x + 0.004), page_h(u) + 0.004 * math.sin(v * 9 + s), z))
    g = grid_surface(top, 14, 4)
    bmesh.ops.recalc_face_normals(g, faces=g.faces)
    if sum(f.normal.z * f.calc_area() for f in g.faces) < 0:                                            # Blender's up is z
        bmesh.ops.reverse_faces(g, faces=g.faces)
    pages.append(lay(g))
    for k in range(3):                                                                                  # the edges, in three layers of sheets
        i0, i1 = k / 3, (k + 1) / 3
        def edge(u, v, s=s, i0=i0, i1=i1, k=k):
            f = i0 + (i1 - i0) * v
            # round the three open sides
            q = u * 3
            if q < 1: px, pz = PW * q, ZC - PH / 2
            elif q < 2: px, pz = PW, ZC - PH / 2 + PH * (q - 1)
            else: px, pz = PW * (3 - q), ZC + PH / 2
            out = 0.022 * (2 - k) + 0.010 * math.sin(v * math.pi)
            base = 0.055
            h = base + (page_h(px / PW) - base) * f if page_h(px / PW) > base else 0.05
            nx = 1 if 1 <= q <= 2 else 0
            nz = -1 if q < 1 else (1 if q > 2 else 0)
            return Vector((s * (px + 0.004 + out * nx), h, pz + out * nz))
        e = grid_surface(edge, 24, 1)
        bmesh.ops.recalc_face_normals(e, faces=e.faces)
        c = Vector((s * PW / 2, 0, 0))
        mid = e.faces[:]
        # outward: away from the middle of the block
        tot = 0
        for f in mid:
            p = R(f.calc_center_median())
            nrm = R(f.normal)
            tot += (Vector((p.x - c.x, 0, p.z - ZC))).dot(Vector((nrm.x, 0, nrm.z)))
        if tot < 0:
            bmesh.ops.reverse_faces(e, faces=e.faces)
        pages.append(lay(e))
finish("Book_Pages", merge(pages), "paper", 30)
# a ribbon to keep the place
rib = grid_surface(lambda u, v: O + Vector((0.05 + 0.05 * math.sin(v * 5) + 0.07 * (u - 0.5), 0, 0)) + N * (0.075 + 0.02 * math.sin(v * 3) - 0.30 * max(0, v - 0.80)) + D * (ZC - PH / 2 + (PH + 0.62) * v), 2, 16)
finish("Book_Ribbon", thicken(rib, 0.012), "leather", 60)

# --- ink, candles --------------------------------------------------------------------------------------------------
IX, IZ = 2.88, 0.55
finish("Ink_Pot", merge([lathe_y([(2.95, 0), (2.95, 0.17), (3.02, 0.235), (3.16, 0.235), (3.25, 0.15), (3.31, 0.135), (3.34, 0.165), (3.345, 0.125), (3.26, 0.11), (3.25, 0)], 18, 1.0, (IX, 0, IZ)),
                         lathe_y([(2.95, 0), (2.95, 0.12), (3.00, 0.16), (3.10, 0.155), (3.15, 0.09), (3.19, 0.10), (3.19, 0.07), (3.10, 0)], 14, 1.0, (IX + 0.42, 0, IZ - 0.30))]), "clay", 40)
finish("Ink_Black", rings((IX, 3.24, IZ), (IX, 3.275, IZ), [(0, 0.11), (0.035, 0.115)], 16), "ink", 40)


def candle(x, z, y0, h, r, seed):
    """burnt down, the wax run over its side and set there"""
    rnd = random.Random(seed)
    runs = [(rnd.uniform(0, math.tau), rnd.uniform(0.45, 1.0), rnd.uniform(0.18, 0.34)) for _ in range(6)]
    def f(u, v):
        a = u * math.tau
        rr = r * (1.0 + 0.10 * (1 - v))
        for ang, far, wd in runs:
            k = math.exp(-((math.sin((a - ang) / 2) * 2 / wd) ** 2))
            rr += k * r * 0.34 * (1 if v > 1 - far else max(0, 1 - (1 - far - v) * 9))
        y = y0 + h * v
        if v > 0.985:
            rr *= 0.72
            y -= 0.05
        if v < 0.05:
            rr *= 1.5
        return Vector((x + rr * math.sin(a), y, z - rr * math.cos(a)))
    b = grid_surface(f, 22, 18, closed_u=True, cap=True)
    return b


CANDLES = [(-2.92, 0.42, 0.98, 0.15), (-3.18, -0.10, 0.62, 0.17), (-2.74, -0.42, 0.40, 0.18)]
finish("Candle_Wax", merge([candle(x, z, 2.99, h, r, i) for i, (x, z, h, r) in enumerate(CANDLES)]
       + [rings((-2.94, 2.955, -0.03), (-2.94, 3.0, -0.03), [(0, 0.44), (0.02, 0.45), (0.045, 0.36)], 20)]), "wax", 60)
wick = []
for x, z, h, r in CANDLES:
    y = 2.99 + h - 0.06
    wick.append(tube([(x, y, z), (x + 0.005, y + 0.07, z), (x + 0.03, y + 0.13, z + 0.01)], [0.016, 0.014, 0.010], 5))
plate = lathe_y([(2.95, 0), (2.95, 0.52), (2.99, 0.60), (3.03, 0.60), (2.985, 0.50), (2.97, 0)], 24, 1.0, (-2.94, 0, -0.03))
finish("Candle_Iron", merge(wick + [plate]), "iron", 50)


# --- paper ---------------------------------------------------------------------------------------------------------
def sheet(w, h, cf, curl=0.12, seed=0, sag=0.0, nu=6, nv=10):
    rnd = random.Random(seed)
    a, b = rnd.uniform(-1, 1), rnd.uniform(0.3, 1)
    def f(u, v):
        x, z = (u - 0.5) * w, (v - 0.5) * h
        y = 0.004 + curl * (abs(v - 0.5) * 2) ** 3 * b + 0.5 * curl * max(0, (u - 0.5) * 2 * (1 if a > 0 else -1)) ** 3 + 0.004 * math.sin(u * 7 + v * 5)
        if sag and v > 0.62:                                                                            # it hangs over an edge
            t = (v - 0.62) * h
            return cf @ Vector((x, -t * 0.96 * sag + 0.01, (0.62 - 0.5) * h + t * 0.25))
        return cf @ Vector((x, y, z))
    return thicken(grid_surface(f, nu, nv), 0.010)


def flat(x, y, z, yaw):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Y")


loose = [sheet(0.95, 1.25, flat(2.80, 2.955, -0.72, 0.35), 0.10, 1), sheet(0.95, 1.25, flat(3.02, 2.985, -0.62, -0.20), 0.13, 2),
         sheet(0.9, 1.2, flat(2.86, 3.015, -0.78, 1.25), 0.16, 3),
         sheet(0.9, 1.35, flat(-1.05, 2.96, -1.19, math.pi + 0.08), 0.02, 4, 1.0), sheet(0.9, 1.35, flat(1.30, 2.96, -1.22, math.pi - 0.12), 0.02, 5, 1.0)]
finish("Paper_Desk", merge(loose), "paper", 50)
fallen = []
for i in range(15):
    a = random.uniform(0, math.tau)
    r = random.uniform(0.3, 2.3)
    fallen.append(sheet(0.9, 1.2, flat(r * math.cos(a) * 1.5, 0.0 + 0.012 * i, r * math.sin(a) * 0.8, random.uniform(0, math.tau)), random.uniform(0.05, 0.22), 20 + i, 0.0, 3, 6))
finish("Paper_Floor", merge(fallen), "paper", 50)


def stack(name, h, seed):
    """sheets on sheets, tied now and then, leaning as they were put down"""
    rnd = random.Random(seed)
    parts, y = [], 0.0
    lean = (rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05))
    cords = []
    while y < h:
        t = rnd.uniform(0.10, 0.34)
        yaw = rnd.uniform(-0.22, 0.22)
        w, d = rnd.uniform(0.92, 1.05), rnd.uniform(1.22, 1.36)
        cx, cz = lean[0] * y + rnd.uniform(-0.05, 0.05), lean[1] * y + rnd.uniform(-0.05, 0.05)
        rows = max(2, int(t / 0.055))
        def f(u, v, w=w, d=d, y=y, t=t, yaw=yaw, cx=cx, cz=cz, rows=rows):
            q = (u * 4) % 4
            k = int(q)
            s = q - k
            c = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
            px = c[k][0] + (c[(k + 1) % 4][0] - c[k][0]) * s
            pz = c[k][1] + (c[(k + 1) % 4][1] - c[k][1]) * s
            j = round(v * rows)
            o = 1 + 0.018 * noise.noise(Vector((j * 3.1, seed, y * 7)))
            ox, oz = 0.022 * noise.noise(Vector((j * 5.3, y, 1.7))), 0.022 * noise.noise(Vector((1.1, j * 4.7, y)))
            x, z = px * w / 2 * o + ox, pz * d / 2 * o + oz
            return Vector((cx + x * math.cos(yaw) + z * math.sin(yaw), y + t * v, cz - x * math.sin(yaw) + z * math.cos(yaw)))
        parts.append(grid_surface(f, 8, rows, closed_u=True, cap=True))
        y += t + 0.004
    parts.append(sheet(0.95, 1.25, flat(lean[0] * y, y, lean[1] * y, rnd.uniform(-0.6, 0.6)), 0.14, seed))
    finish(name, merge(parts), "paper", 25)


stack("Paper_Stack1", 2.3, 41)
stack("Paper_Stack2", 1.35, 42)
stack("Paper_Stack3", 0.7, 43)

# the scrolls: six on the desk's end in a heap; a basket of them; a bay of shelves
heap = []
for row, n in enumerate((3, 2, 1)):
    for i in range(n):
        r = 0.135
        x = -0.27 + 0.27 * i + 0.135 * row
        y = r + row * 0.235
        yaw = random.uniform(-0.10, 0.10)
        L = random.uniform(1.25, 1.55)
        dx, dz = math.sin(yaw) * L / 2, math.cos(yaw) * L / 2
        heap.append(scroll((x - dx, y, -dz), (x + dx, y, dz), r * random.uniform(0.88, 1.0), 10))
finish("Scroll_Heap", merge(heap), "paper", 50)

SW, SH, SD, ROWS = 4.9, 11.8, 1.4, 5
sh = [bbox(-SW / 2, -SW / 2 + 0.24, 0, SH, -SD / 2, SD / 2, 0.03, 0.01), bbox(SW / 2 - 0.24, SW / 2, 0, SH, -SD / 2, SD / 2, 0.03, 0.01),
      bbox(-SW / 2 - 0.12, SW / 2 + 0.12, SH, SH + 0.22, -SD / 2 - 0.12, SD / 2, 0.05), bbox(-SW / 2, SW / 2, 0.0, 0.35, -SD / 2 + 0.05, SD / 2, 0.03),
      bbox(-SW / 2 + 0.2, SW / 2 - 0.2, 0.3, SH, SD / 2 - 0.08, SD / 2, 0.0)]
rolls, books = [], []
step = (SH - 0.5) / ROWS
for r in range(ROWS):
    y0 = 0.35 + r * step
    bow = 0.05 * (0.4 + random.random())
    b = bbox(-SW / 2 + 0.2, SW / 2 - 0.2, y0, y0 + 0.14, -SD / 2 + 0.03, SD / 2 - 0.06, 0.0)
    bmesh.ops.subdivide_edges(b, edges=[e for e in b.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 1], cuts=4)
    for v in b.verts:
        v.co.z -= bow * (1 - (v.co.x / (SW / 2)) ** 2)                                                   # boards that have carried paper for forty years
    sh.append(b)
    for k in range(2):
        xm = -SW / 2 + 0.24 + (SW - 0.48) * (k + 1) / 3 + random.uniform(-0.05, 0.05)
        sh.append(bbox(xm - 0.05, xm + 0.05, y0 + 0.10 - bow, y0 + step + 0.02, -SD / 2 + 0.10, SD / 2 - 0.08, 0.0))
    for k in range(3):                                                                                  # three pigeonholes on each shelf
        x0 = -SW / 2 + 0.24 + (SW - 0.48) * k / 3 + 0.08
        x1 = x0 + (SW - 0.48) / 3 - 0.16
        base = y0 + 0.14 - bow * 0.9
        if (r * 3 + k) % 5 == 2:                                                                        # books, standing or fallen against each other
            x = x0
            lean = 0.0
            while x < x1 - 0.2:
                t, h, dp = random.uniform(0.17, 0.32), random.uniform(1.15, 1.6), random.uniform(0.85, 1.05)
                if x + t > x1:
                    break
                bk = bbox(0, t, 0, h, -SD / 2 + 0.16, -SD / 2 + 0.16 + dp, 0.03)
                ang = 0.0 if x < x1 - 0.55 else -0.12
                transform(bk, lambda p, x=x, a=ang: Vector((x + p.x * math.cos(a) - p.y * math.sin(a), base + p.x * math.sin(a) + p.y * math.cos(a), p.z)))
                books.append(bk)
                for q in (0.2, 0.5, 0.8):                                                               # the cords under the leather of the back
                    c = bbox(-0.004, t + 0.004, h * q - 0.02, h * q + 0.02, -SD / 2 + 0.135, -SD / 2 + 0.17, 0.0)
                    transform(c, lambda p, x=x, a=ang: Vector((x + p.x * math.cos(a) - p.y * math.sin(a), base + p.x * math.sin(a) + p.y * math.cos(a), p.z)))
                    books.append(c)
                x += t + 0.02
        else:
            n = random.choice((3, 4, 4))
            rad = (x1 - x0) / n / 2
            for row in range(random.choice((1, 2, 3))):
                for i in range(n - row):
                    rr = rad * random.uniform(0.80, 0.98)
                    x = x0 + rad * (2 * i + 1 + row) + random.uniform(-0.015, 0.015)
                    y = base + rad + row * rad * 1.74
                    z = -SD / 2 + random.uniform(0.02, 0.22)
                    # only the end that shows: the other is against the back
                    rolls.append(rings((x, y, z), (x + random.uniform(-0.03, 0.03), y, z + 1.0), [(0.09, rr * 0.30), (0.0, rr * 0.38), (0.0, rr * 0.95), (0.03, rr), (1.0, rr * 0.98)], 8, random.random()))
finish("Shelf_Wood", merge(sh), "wood", 34)
finish("Shelf_Rolls", merge(rolls), "paper", 50)
finish("Shelf_Books", merge(books), "leather", 34)

# --- the chest of three drawers, and the star ---------------------------------------------------------------------
cw, ch, cd = 2.1, 3.1, 1.6
ck = [bbox(-cw / 2, -cw / 2 + 0.14, 0.0, ch - 0.12, -cd / 2, cd / 2, 0.03), bbox(cw / 2 - 0.14, cw / 2, 0.0, ch - 0.12, -cd / 2, cd / 2, 0.03),
      bbox(-cw / 2 - 0.10, cw / 2 + 0.10, ch - 0.14, ch + 0.02, -cd / 2 - 0.10, cd / 2, 0.05), bbox(-cw / 2 + 0.1, cw / 2 - 0.1, 0.22, ch - 0.12, cd / 2 - 0.06, cd / 2, 0.0),
      bbox(-cw / 2 + 0.1, cw / 2 - 0.1, 0.20, 0.32, -cd / 2 + 0.02, cd / 2, 0.02)]
ir = []
for i in range(3):
    y0 = ch - 0.18 - (i + 1) * 0.86
    out = 0.0 if i != 2 else 0.26                                                                        # the third stands a little open
    ck.append(bbox(-cw / 2 + 0.17, cw / 2 - 0.17, y0 + 0.05, y0 + 0.80, -cd / 2 - 0.03 - out, -cd / 2 + 0.09 - out, 0.035))
    if out:
        ck.append(bbox(-cw / 2 + 0.22, cw / 2 - 0.22, y0 + 0.08, y0 + 0.60, -cd / 2 + 0.05 - out, cd / 2 - 0.1, 0.0))
    else:
        ck.append(bbox(-cw / 2 + 0.14, cw / 2 - 0.14, y0 - 0.02, y0 + 0.05, -cd / 2 + 0.01, -cd / 2 + 0.2, 0.0))
    z = -cd / 2 - 0.05 - out
    ir.append(rings((0, y0 + 0.40, z + 0.03), (0, y0 + 0.40, z - 0.03), [(0, 0.13), (0.03, 0.13), (0.06, 0.05)], 12))
    ir.append(tube([Vector((0.12 * math.sin(a), y0 + 0.27 + 0.12 * math.cos(a), z - 0.04 - 0.02 * math.cos(a))) for a in [k / 14 * math.tau for k in range(15)]], [0.018] * 15, 5, cap=False))
finish("Chest_Wood", merge(ck), "wood", 34)
star = bmesh.new()                                                                                       # eight points, raised, on the third drawer
y0 = ch - 0.18 - 3 * 0.86 + 0.40
cz = -cd / 2 - 0.03 - 0.26
for sx in (-0.52, 0.52):
    c = star.verts.new(B((sx, y0, cz - 0.05)))
    rim = []
    for k in range(16):
        r = (0.23 if k % 4 == 0 else 0.16) if k % 2 == 0 else 0.062
        a = k / 16 * math.tau
        rim.append(star.verts.new(B((sx + r * math.sin(a), y0 + r * math.cos(a), cz + 0.004))))
    for k in range(16):
        star.faces.new((c, rim[k], rim[(k + 1) % 16]))
bmesh.ops.recalc_face_normals(star, faces=star.faces)
if sum(R(f.normal).z for f in star.faces) > 0:
    bmesh.ops.reverse_faces(star, faces=star.faces)
finish("Chest_Iron", merge(ir + [star]), "iron", 25)

# --- the stool, the quill, the key ---------------------------------------------------------------------------------
st = [lathe_y([(1.62, 0), (1.62, 0.70), (1.68, 0.82), (1.80, 0.84), (1.86, 0.76), (1.835, 0.40), (1.82, 0)], 22)]
for k in range(3):
    a = k / 3 * math.tau + 0.4
    p, q = Vector((0.42 * math.sin(a), 1.66, 0.42 * math.cos(a))), Vector((0.80 * math.sin(a), 0.0, 0.80 * math.cos(a)))
    L = (q - p).length
    st.append(rings(p, q, [(0, 0.085), (L * 0.25, 0.10), (L * 0.32, 0.075), (L * 0.40, 0.11), (L * 0.75, 0.095), (L * 0.80, 0.065), (L * 0.86, 0.10), (L, 0.07)], 9))
finish("Stool_Wood", merge(st), "wood", 40)

QL = 1.42
curve = lambda t: Vector((0.10 * t * t, QL * t, -0.05 * math.sin(t * math.pi)))
q = [tube([curve(t) for t in (0, 0.025, 0.06, 0.2, 0.4, 0.6, 0.8, 1.0)], [0.002, 0.008, 0.017, 0.019, 0.016, 0.012, 0.008, 0.003], 6)]
for s, wmax in ((-1, 0.075), (1, 0.135)):
    def vane(u, v, s=s, wmax=wmax):
        t = 0.34 + 0.66 * v
        w = wmax * min(1, v * 7) ** 0.6 * (1 - max(0, v - 0.72) / 0.28 * 0.92) ** 0.7
        split = 1.0 - 0.45 * max(0, math.sin(v * 23 + s) - 0.86) / 0.14                                  # where the barbs have come apart
        p = curve(min(1, t + 0.055 * u * 1))
        return p + Vector((s * w * u * split, 0.05 * u, 0.035 * u * u * s))
    q.append(thicken(grid_surface(vane, 3, 26), 0.006))
finish("Quill", merge(q), "feather", 60)

k = [tube([Vector((0.15 * math.sin(a) * (1 + 0.12 * math.cos(3 * a)), 0.0 + 0.15 * math.cos(a) * (1 + 0.12 * math.cos(3 * a)), 0)) for a in [i / 24 * math.tau for i in range(25)]], [0.026] * 25, 6, cap=False),
     rings((0, -0.13, 0), (0, -0.78, 0), [(0, 0.05), (0.03, 0.055), (0.07, 0.030), (0.13, 0.030), (0.15, 0.042), (0.18, 0.030), (0.60, 0.028), (0.65, 0.024)], 8),
     bbox(0.0, 0.17, -0.74, -0.68, -0.018, 0.018, 0.006), bbox(0.0, 0.20, -0.66, -0.60, -0.018, 0.018, 0.006), bbox(0.0, 0.13, -0.58, -0.545, -0.018, 0.018, 0.006), bbox(0.13, 0.17, -0.74, -0.60, -0.018, 0.018, 0.0)]
finish("Key", merge(k), "iron", 40)

markers("Props", M["marker"])

# --- out -----------------------------------------------------------------------------------------------------------
report = []
for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    report.append("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
print("\n".join(report))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "scribe.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "scribe.glb"), export_format="GLB", export_apply=True, export_animations=False)
print("DONE", len(made))
