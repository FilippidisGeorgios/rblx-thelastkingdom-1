"""
make_chapel.py - the chapel of the last kingdom's camp (Kingdom Hub) and what stands in it (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_chapel.py -- <out_dir> [sheet,sheet]

  THE HOUSE   origin: the middle of the floor plan on the ground; its door looks toward -Z. 30 wide, 28 long, wall tops at 10.5,
              ridge at 24.5; the floor lies at 0.6 (0.3 for the step before the door), the dais behind at 1.0 and 1.4.
    Chapel_Wall     the walls' core: what is seen inside (plaster) and between the stones
    Chapel_Stone    the stones of the four walls, outside, each its own
    Chapel_Dress    what the mason dressed: door, windows, corners, plinth, buttresses, copings, the stars on the gables
    Chapel_Floor    slabs, the step, the dais
    Chapel_Timber   four trusses, plates, purlins, the bell's turret
    Chapel_Boards   the boards the roof lies on
    Chapel_Shingle  the shingles, the ridge, the turret's cap
    Chapel_Glass    small panes, thin, in the middle of the wall; Chapel_Lead their leads and the round window's tracery
    Chapel_Door     the two leaves, thrown open against the wall inside; Chapel_DoorIron
  WHAT STANDS IN IT (each at its own origin, on the floor, its front toward -Z)
    Altar_Stone 6.4 x 2.6, 3.5 high, Altar_Cloth over it; Star_Bronze, the star of nine points for the wall, 4.6 across, flat on
    the XY plane, its middle the origin (Star_Stone the disc behind it)
    Shrine_Bronze, Shrine_Glass, Shrine_Wood: a small house for relics, 2.7 x 1.5, 2.1 high; Shrine_Foot the stone it stands on, 2.6 high
    Alms_Wood, Alms_Iron: the box on its post, 3.4 high; Scales_Bronze, Bowl_Wood, Bowl_Dust
    Corona_Iron, Corona_Wax: the ring of candles on its chains; its hook is the origin, the ring 4.2 below. FLAMES gives where.
    Kneeler_Wood: a low bench

One unit is one stud, +Y up. One object, one material; tools/BuildLobbyChapel.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "chapel_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(2612)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(140, 132, 120), 0, 0.95),
    "dress": material("dress", srgb(168, 158, 142), 0, 0.9),
    "plaster": material("plaster", srgb(176, 164, 142), 0, 1.0),
    "slab": material("slab", srgb(122, 116, 108), 0, 0.9),
    "oak": material("oak", srgb(98, 76, 56), 0, 0.8),
    "boards": material("boards", srgb(82, 64, 48), 0, 0.85),
    "shingle": material("shingle", srgb(74, 66, 60), 0, 0.95),
    "glass": material("glass", srgb(214, 150, 70), 0, 0.4),
    "lead": material("lead", srgb(50, 50, 54), 0.6, 0.6),
    "iron": material("iron", srgb(60, 57, 54), 0.8, 0.55),
    "bronze": material("bronze", srgb(136, 106, 60), 0.9, 0.4),
    "linen": material("linen", srgb(186, 174, 148), 0, 1.0),
    "wax": material("wax", srgb(206, 192, 158), 0, 0.5),
    "dust": material("dust", srgb(200, 194, 180), 0, 1.0),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
U = V((0, 1, 0))
uni = random.uniform

HW, HL, T = 15.0, 14.0, 1.4                       # half width, half length, how thick the walls are
EAVE, RISE = 10.5, 14.0
PAR = 0.9                                         # how far the gables stand over the roof


# ----------------------------------------------------------------------------------------------------------------------
# an opening with a pointed head
# ----------------------------------------------------------------------------------------------------------------------
class Arch:
    def __init__(self, c, a, sill, spring, rise):
        self.c, self.a, self.sill, self.spring, self.rise = c, a, sill, spring, rise
        self.r = (rise * rise + a * a) / (2 * a)

    def half(self, y):
        if y < self.sill or y > self.spring + self.rise:
            return 0.0
        if y <= self.spring:
            return self.a
        k = self.r ** 2 - (y - self.spring) ** 2
        return max(0.0, math.sqrt(max(k, 0)) - (self.r - self.a))

    def path(self, n=9, off=0.0):
        """from the right foot up, over the point and down to the left foot; `off` studs outside the opening"""
        pts = [(self.a + off, self.sill)]
        r, m = self.r + off, self.r - self.a
        top = math.acos(min(1, m / r))
        for i in range(n + 1):
            t = i / n * top
            pts.append((r * math.cos(t) - m, self.spring + r * math.sin(t)))
        return [(self.c + x, y) for x, y in pts] + [(self.c - x, y) for x, y in reversed(pts[:-1])]


class Round:
    def __init__(self, c, y, r):
        self.c, self.y, self.r = c, y, r
        self.sill, self.spring, self.rise = y - r, y, r

    def half(self, y):
        k = self.r ** 2 - (y - self.y) ** 2
        return math.sqrt(k) if k > 0 else 0.0

    def path(self, n=20, off=0.0):
        return [(self.c + (self.r + off) * math.cos(i / n * math.tau), self.y + (self.r + off) * math.sin(i / n * math.tau)) for i in range(n)]


DOOR = Arch(0, 4.6, 0, 5.4, 4.9)
ROSE = Round(0, 16.2, 2.1)
SIDE = [Arch(z, 1.1, 3.7, 6.4, 1.9) for z in (-8.4, 0.0, 8.4)]
REAR = [Arch(0, 1.35, 6.4, 11.6, 2.4), Arch(-3.7, 1.1, 6.4, 9.6, 1.9), Arch(3.7, 1.1, 6.4, 9.6, 1.9)]

FRONT_AT = lambda u, y, d: V((u, y, -HL - d))
REAR_AT = lambda u, y, d: V((-u, y, HL + d))
EAST_AT = lambda u, y, d: V((HW + d, y, u))
WEST_AT = lambda u, y, d: V((-HW - d, y, -u))
WALLS = [(FRONT_AT, HW, [DOOR, ROSE], True), (REAR_AT, HW, REAR, True), (EAST_AT, HL, SIDE, False), (WEST_AT, HL, [Arch(-a.c, a.a, a.sill, a.spring, a.rise) for a in SIDE], False)]


def gable(u):
    return EAVE + PAR + RISE * (1 - abs(u) / HW)


def pierced(outline, holes, t):
    """a flat shape with holes in it, `t` thick: x along, y up, z 0 (front) .. t"""
    cu = bpy.data.curves.new("c", "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = t / 2
    for loop in [outline] + holes:
        sp = cu.splines.new("POLY")
        sp.points.add(len(loop) - 1)
        for p, (x, y) in zip(sp.points, loop):
            p.co = (x, y, 0, 1)
        sp.use_cyclic_u = True
    ob = bpy.data.objects.new("c", cu)
    bpy.context.scene.collection.objects.link(ob)
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bm = bmesh.new()
    bm.from_mesh(me)
    for v in bm.verts:                                                   # curve space (x, y, z) -> Roblox (x, y, z)
        v.co = B((v.co.x, v.co.y, v.co.z + t / 2))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    return bm


# the core of the four walls -------------------------------------------------------------------------------------------
core = []
for at, half, holes, peak in WALLS:
    if peak:
        out = [(-half, 0), (half, 0), (half, EAVE), (half, gable(half)), (0, gable(0)), (-half, gable(half)), (-half, EAVE)]
    else:
        out = [(-half + T, 0), (half - T, 0), (half - T, EAVE), (-half + T, EAVE)]
    loops = []
    for h in holes:
        p = h.path()
        loops.append(list(reversed(p)))
    bm = pierced(out, loops, T)
    core.append(transform(bm, lambda p, at=at: at(p.x, p.y, -p.z)))
finish("Chapel_Wall", merge(core), "plaster", 30, smooth=False)


# the stones ------------------------------------------------------------------------------------------------------------
def stone(at, quad, out):
    """one stone of the wall: its face stands out, its edges are broken"""
    bm = bmesh.new()
    cu = sum(p[0] for p in quad) / 4
    cy = sum(p[1] for p in quad) / 4
    g, b = 0.045, 0.10
    back, rim, face = [], [], []
    tilt = (uni(-0.03, 0.03), uni(-0.03, 0.03))
    for u, y in quad:
        su, sy = (1 if u > cu else -1), (1 if y > cy else -1)
        ju, jy = uni(-0.035, 0.035), uni(-0.03, 0.03)
        uu, yy = u - su * g + ju, y - sy * g + jy
        o = out + tilt[0] * su + tilt[1] * sy
        back.append(bm.verts.new(B(at(uu, yy, -0.05))))
        rim.append(bm.verts.new(B(at(uu, yy, o - b * 0.8))))
        face.append(bm.verts.new(B(at(uu - su * b, yy - sy * b, o))))
    for a, c in ((back, rim), (rim, face)):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], c[j], c[i]))
    bm.faces.new(face)
    return bm


laid = []
for at, half, holes, peak in WALLS:
    y = 0.95
    row = 0
    while True:
        h = uni(0.82, 1.12)
        y1 = y + h
        lim = half - 0.75
        if peak and y1 > EAVE + PAR:
            lim = min(lim, half * (1 - (y + h * 0.45 - EAVE - PAR) / RISE))
        elif not peak and y1 > EAVE:
            break
        if lim < 0.6:
            break
        # where the course is stopped by an opening and its dressed stones
        stops = []
        for o in holes:
            w = max(o.half(y + h * k) for k in (0.1, 0.5, 0.9))
            if w > 0:
                stops.append((o.c - w - 0.5, o.c + w + 0.5))
        stops.sort()
        spans, a = [], -lim
        for s0, s1 in stops:
            if s0 > a:
                spans.append((a, s0))
            a = max(a, s1)
        if lim > a:
            spans.append((a, lim))
        for s0, s1 in spans:
            if s1 - s0 < 0.35:
                continue
            n = max(1, int(round((s1 - s0) / uni(1.75, 2.35))))
            cuts = [s0] + sorted(s0 + (s1 - s0) * (i + (0.5 if row % 2 else 0) * 0 + uni(-0.22, 0.22)) / n for i in range(1, n)) + [s1]
            for u0, u1 in zip(cuts, cuts[1:]):
                q = [(u0, y), (u1, y), (u1, y1), (u0, y1)]
                if peak:
                    q = [(u, min(v, gable(u) - 0.05)) for u, v in q]
                    if min(q[2][1], q[3][1]) < y + 0.12:
                        q[2] = (q[2][0], max(q[2][1], y + 0.14))
                        q[3] = (q[3][0], max(q[3][1], y + 0.14))
                laid.append(stone(at, q, uni(0.10, 0.24)))
        y = y1
        row += 1
finish("Chapel_Stone", merge(laid), "stone", 30, smooth=False)


# what the mason dressed -------------------------------------------------------------------------------------------------
def block(at, quad, d0, d1, bev=0.06):
    """a dressed stone: any four corners in the wall's own plane, from depth d0 to d1 (out)"""
    bm = bmesh.new()
    f = [bm.verts.new(B(at(u, y, d1))) for u, y in quad]
    b = [bm.verts.new(B(at(u, y, d0))) for u, y in quad]
    ff = bm.faces.new(f)
    bf = bm.faces.new(list(reversed(b)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((f[j], f[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bev:
        bmesh.ops.bevel(bm, geom=list({e for g in (ff, bf) for e in g.edges}), offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    return bm


def dressed(at, o, wide, out, long, closed=False):
    inner, outer = o.path(24 if closed else 14), o.path(24 if closed else 14, wide)
    n = len(inner)
    L = [0.0]
    for i in range(1, n + (1 if closed else 0)):
        a, b = inner[i - 1], inner[i % n]
        L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))

    def along(path, s):
        for i in range(1, len(L)):
            if s <= L[i] + 1e-6:
                t = (s - L[i - 1]) / max(L[i] - L[i - 1], 1e-6)
                a, b = path[i - 1], path[i % n]
                return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
        return path[-1]
    k = max(5, int(round(L[-1] / long)))
    if not closed and k % 2 == 0:
        k += 1                                                             # a stone at the point
    res = []
    for i in range(k):
        s0, s1 = L[-1] * i / k + 0.02, L[-1] * (i + 1) / k - 0.02
        w = uni(-0.02, 0.05)
        long_one = (not closed) and i % 2 == 0 and inner[0][1] + 0.1 < along(inner, (s0 + s1) / 2)[1] < o.spring - 0.2
        a0, a1, b1, b0 = along(inner, s0), along(inner, s1), along(outer, s1), along(outer, s0)
        if long_one:                                                       # the jambs are toothed into the wall
            sgn = 1 if a0[0] > o.c else -1
            b1, b0 = (b1[0] + sgn * 0.42, b1[1]), (b0[0] + sgn * 0.42, b0[1])
        res.append(block(at, [a0, b0, b1, a1], -T - 0.12, out + w))
    return res


dress = []
for at, half, holes, peak in WALLS:
    for o in holes:
        big = o is DOOR
        dress += dressed(at, o, 0.85 if big else 0.55, 0.42 if big else 0.32, 1.35 if big else 0.95, isinstance(o, Round))
        if big:                                                            # a second ring stands out of the wall over the door
            hood = o.path(18, 1.02)
            keep = [p for p in hood if p[1] >= o.spring - 0.3]
            dress.append(tube([at(u, y, 0.36) for u, y in keep], [0.24] * len(keep), 7))
            for p in (keep[0], keep[-1]):
                dress.append(rock(tuple(at(p[0], p[1] - 0.15, 0.40)), 0.42, (1, 1, 1), 2, 0.14))
        elif not isinstance(o, Round):
            dress.append(block(at, [(o.c - o.a - 0.75, o.sill - 0.5), (o.c + o.a + 0.75, o.sill - 0.5), (o.c + o.a + 0.75, o.sill + 0.06), (o.c - o.a - 0.75, o.sill + 0.06)], -T - 0.12, 0.5, 0.09))
    # the plinth: a wider foot with a sloping top
    gaps = [(-half - 0.4, half + 0.4)]
    if holes[0] is DOOR:
        gaps = [(-half - 0.4, -DOOR.a - 0.95), (DOOR.a + 0.95, half + 0.4)]
    for s0, s1 in gaps:
        n = max(2, int(round((s1 - s0) / 2.7)))
        for i in range(n):
            u0, u1 = s0 + (s1 - s0) * i / n + 0.02, s0 + (s1 - s0) * (i + 1) / n - 0.02
            o = 0.42 + uni(-0.02, 0.03)
            bm = bmesh.new()
            prof = [(-0.1, -0.6), (o, -0.6), (o, 0.62), (0.16, 0.98), (-0.1, 0.98)]
            e0 = [bm.verts.new(B(at(u0, y, d))) for d, y in prof]
            e1 = [bm.verts.new(B(at(u1, y, d))) for d, y in prof]
            for a in range(5):
                bm.faces.new((e0[a], e0[(a + 1) % 5], e1[(a + 1) % 5], e1[a]))
            bm.faces.new(e0)
            bm.faces.new(list(reversed(e1)))
            dress.append(bm)
    # copings along the gables, and at the top a stone with a star
    if peak:
        L = math.hypot(half, RISE)
        n = 9
        for s in (-1, 1):
            for i in range(n):
                t0, t1 = i / n, (i + 1) / n
                a, b = V((s * (half + 0.35) * (1 - t0), EAVE + PAR + RISE * t0 - 0.12, 0)), V((s * (half + 0.35) * (1 - t1), EAVE + PAR + RISE * t1 - 0.12, 0))
                d = (b - a).normalized()
                up = V((-d.y * s, d.x * s, 0)) if s > 0 else V((-d.y, d.x, 0)) * 1
                if up.y < 0:
                    up = -up
                q = [a + d * 0.02, b - d * 0.02, b - d * 0.02 + up * uni(0.46, 0.54), a + d * 0.02 + up * uni(0.46, 0.54)]
                dress.append(block(at, [(p.x, p.y) for p in q], -T - 0.28, 0.42, 0.10))
            dress.append(block(at, [(s * (half + 0.62), EAVE - 0.35), (s * (half - 1.1), EAVE - 0.35), (s * (half - 1.1), EAVE + PAR + 0.5), (s * (half + 0.62), EAVE + PAR + 0.5)], -T - 0.30, 0.50, 0.10))
        top = EAVE + PAR + RISE
        dress.append(block(at, [(-0.62, top - 0.2), (0.62, top - 0.2), (0.42, top + 0.85), (-0.42, top + 0.85)], -T - 0.05, 0.30, 0.10))
        star = []
        for i in range(16):
            a = i / 16 * math.tau + math.pi / 2
            r = 1.15 if i % 4 == 0 else (0.78 if i % 2 == 0 else 0.34)
            star.append((math.cos(a) * r, top + 1.85 + math.sin(a) * r))
        st = prism(star, -0.20, 0.20, 0.06)
        dress.append(transform(st, lambda p, at=at: at(p.x, p.y, -T / 2 + 0.1 + p.z)))
# the corners: long and short
for sx in (-1, 1):
    for sz in (-1, 1):
        y, k = 0.98, 0
        while y < EAVE - 0.5:
            h = uni(0.95, 1.12)
            lx, lz = (2.0, 1.15) if k % 2 == 0 else (1.15, 2.0)
            bm = box((0, 0, 0), (lx, h - 0.05, lz))
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.075, segments=1, affect="EDGES", clamp_overlap=True)
            o = 0.34 + uni(-0.03, 0.03)
            dress.append(transform(bm, lambda p, lx=lx, lz=lz, y=y, h=h, o=o: p + V((sx * (HW + o - lx / 2), y + h / 2, sz * (HL + o - lz / 2)))))
            y += h
            k += 1
# buttresses between the windows
for at in (EAST_AT, WEST_AT):
    for u in (-4.2, 4.2):
        for (y0, y1, d, d1, w) in ((-0.6, 3.3, 1.75, 1.45, 0.86), (3.3, 6.9, 1.30, 1.0, 0.78), (6.9, 9.2, 0.92, 0.2, 0.70)):
            tall = y1 - y0
            n = max(2, int(round(tall / 1.15)))
            for i in range(n):
                a, b = y0 + tall * i / n, y0 + tall * (i + 1) / n - 0.05
                last = i == n - 1
                bm = bmesh.new()
                o = d + uni(-0.04, 0.05)
                ww = w + uni(-0.03, 0.05)
                if last:                                                   # its top slopes to throw the water off
                    prof = [(-0.1, a), (o + 0.10, a), (o + 0.10, a + 0.22), (d1 * 0.55, b + 0.42), (-0.1, b + 0.42)]
                else:
                    prof = [(-0.1, a), (o, a), (o, b), (-0.1, b)]
                e0 = [bm.verts.new(B(at(u - ww, y, dd))) for dd, y in prof]
                e1 = [bm.verts.new(B(at(u + ww, y, dd))) for dd, y in prof]
                m = len(prof)
                for j in range(m):
                    bm.faces.new((e0[j], e0[(j + 1) % m], e1[(j + 1) % m], e1[j]))
                bm.faces.new(e0)
                bm.faces.new(list(reversed(e1)))
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                bmesh.ops.bevel(bm, geom=[e for e in bm.edges], offset=0.06, segments=1, affect="EDGES", clamp_overlap=True)
                dress.append(bm)
# corbels the trusses stand on
TRUSS = (-8.7, -2.9, 2.9, 8.7)
for z in TRUSS:
    for s in (-1, 1):
        dress.append(prism([(s * (HW - T + 0.05), 6.7), (s * (HW - T - 0.55), 7.5), (s * (HW - T - 0.55), 8.0), (s * (HW - T + 0.05), 8.0)], z - 0.38, z + 0.38, 0.05))
finish("Chapel_Dress", merge(dress), "dress", 30, smooth=False)


# floor -------------------------------------------------------------------------------------------------------------------
def slab_stone(x0, x1, z0, z1, top, thick=0.35, jig=0.03):
    bm = box((0, 0, 0), (x1 - x0 - 0.06, thick, z1 - z0 - 0.06))
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(R(v.co).y > 0 for v in e.verts)], offset=0.05, segments=1, affect="EDGES", clamp_overlap=True)
    tx, tz, dy = uni(-0.006, 0.006), uni(-0.006, 0.006), uni(-jig, jig * 0.4)
    c = V(((x0 + x1) / 2, top - thick / 2, (z0 + z1) / 2))
    return transform(bm, lambda p: V((p.x, p.y + p.x * tx + p.z * tz + dy, p.z)) + c)


slabs = []
z = -HL + 0.1
while z < HL - T - 0.2:
    d = min(uni(2.0, 2.7), HL - T - z)
    if HL - T - (z + d) < 1.0:
        d = HL - T - z
    inside = z > -HL + T - 0.6
    x, end = (-(HW - T), HW - T) if inside else (-DOOR.a, DOOR.a)
    while x < end - 0.01:
        w = min(uni(2.2, 3.6), end - x)
        if end - (x + w) < 1.1:
            w = end - x
        slabs.append(slab_stone(x, x + w, z, z + d, 0.6))
        x += w
    z += d
for x0, x1 in ((-5.6, -2.2), (-2.2, 1.6), (1.6, 5.6)):                       # the step
    slabs.append(slab_stone(x0, x1, -HL - 2.0, -HL + 0.1, 0.3, 0.5))
for lvl, x, z0 in ((1.0, 6.6, 5.4), (1.4, 5.4, 6.8)):                       # the dais
    n = 4
    for i in range(n):
        for z1, z2 in ((z0, z0 + 2.4), (z0 + 2.4, HL - T)):
            slabs.append(slab_stone(-x + 2 * x * i / n, -x + 2 * x * (i + 1) / n, z1, z2, lvl, 0.5, 0.012))
finish("Chapel_Floor", merge(slabs), "slab", 30, smooth=False)

# timber --------------------------------------------------------------------------------------------------------------------
IW = HW - T
SL = RISE / HW


def roof_y(x):
    return EAVE + 0.35 + RISE * (1 - abs(x) / HW)


w = []
for z in TRUSS:
    w.append(timber((-IW - 0.5, 10.55, z), (IW + 0.5, 10.55, z), 0.72, 0.86, bev=0.09, n=12, worn=0.03))                # the tie
    w.append(timber((0, 10.9, z), (0, roof_y(0) - 0.7, z), 0.62, 0.62, up=(0, 0, 1), bev=0.09, n=6, worn=0.02))          # the king post
    for s in (-1, 1):
        a, b = V((s * (HW - 0.4), roof_y(HW - 0.4) - 0.75, z)), V((0, roof_y(0) - 0.75, z))
        w.append(timber(a, b, 0.56, 0.72, up=(0, 1, 0), bev=0.08, n=9, worn=0.025))
        w.append(timber((s * 0.2, 12.0, z), (s * 6.6, roof_y(6.6) - 1.05, z), 0.42, 0.46, bev=0.06, n=5, worn=0.02))     # struts
        w.append(timber((s * (IW - 0.18), 7.9, z), (s * (IW - 0.18), 10.3, z), 0.5, 0.5, up=(0, 0, 1), bev=0.07, n=3, worn=0.02))
        bow = [V((s * (IW - 0.35 - 3.3 * (1 - math.cos(t * math.pi / 2))), 8.0 + 2.3 * math.sin(t * math.pi / 2), z)) for t in (0, 0.25, 0.5, 0.75, 1)]
        for p, q in zip(bow, bow[1:]):                                                                                      # a curved brace
            w.append(timber(p - (q - p) * 0.06, q + (q - p) * 0.06, 0.40, 0.46, bev=0.05, n=1, worn=0.012))
        for y in (10.55,):
            w.append(peg((s * (IW - 1.2), y, z - 0.36), (0, 0, -1), 0.09, 0.08))
            w.append(peg((s * (IW - 1.6), y, z - 0.36), (0, 0, -1), 0.09, 0.08))
for s in (-1, 1):
    w.append(timber((s * (HW - 0.75), EAVE + 0.18, -HL + T - 0.1), (s * (HW - 0.75), EAVE + 0.18, HL - T + 0.1), 0.7, 0.44, bev=0.06, n=10, worn=0.02))
    for x in (4.4, 9.2):
        w.append(timber((s * x, roof_y(x) - 0.42, -HL + T - 0.1), (s * x, roof_y(x) - 0.42, HL - T + 0.1), 0.46, 0.52, bev=0.06, n=10, worn=0.03, spin=s * math.atan(SL)))
    n = 13
    for i in range(n):                                                                                                      # the rafters' tails under the eaves
        z = -HL + T + 0.6 + (2 * (HL - T) - 1.2) * i / (n - 1)
        a, b = V((s * (HW - 1.0), roof_y(HW - 1.0) - 0.27, z)), V((s * (HW + 1.15), roof_y(HW + 1.15) - 0.27, z))
        w.append(timber(a, b, 0.32, 0.40, bev=0.05, n=1, worn=0.01))
w.append(timber((0, roof_y(0) - 0.35, -HL + T - 0.1), (0, roof_y(0) - 0.35, HL - T + 0.1), 0.42, 0.62, bev=0.06, n=10, worn=0.02))
# the bell's turret, astride the ridge near the front
TZ, TH = -9.2, roof_y(0)
for sx in (-1, 1):
    for sz in (-1, 1):
        w.append(timber((sx * 1.35, TH - 1.6, TZ + sz * 1.35), (sx * 1.25, TH + 3.6, TZ + sz * 1.25), 0.40, 0.40, up=(0, 0, 1), bev=0.05, n=5, worn=0.018))
for y, half, hh in ((TH + 0.62, 1.42, 0.40), (TH + 3.45, 1.40, 0.42)):
    for (a, b) in (((-1, -1), (1, -1)), ((-1, 1), (1, 1)), ((-1, -1), (-1, 1)), ((1, -1), (1, 1))):
        e = V((b[0] - a[0], 0, b[1] - a[1])).normalized() * 0.22
        w.append(timber(V((a[0] * half, y, TZ + a[1] * half)) - e, V((b[0] * half, y, TZ + b[1] * half)) + e, 0.32, hh, bev=0.05, n=3, worn=0.015))
w.append(timber((-1.35, TH + 3.2, TZ), (1.35, TH + 3.2, TZ), 0.34, 0.36, bev=0.05, n=3, worn=0.015))                       # what the bell hangs from
for sz in (-1, 1):
    for s in (-1, 1):
        w.append(timber((s * 1.25, TH + 2.3, TZ + sz * 1.27), (s * 0.45, TH + 3.25, TZ + sz * 1.27), 0.20, 0.24, bev=0.03, n=2, worn=0.01))
finish("Chapel_Timber", each(merge(w)), "oak", 34)

# boards -----------------------------------------------------------------------------------------------------------------------
w = []
for s in (-1, 1):
    a, b = V((0, roof_y(0), 0)), V((s * (HW + 1.25), roof_y(HW + 1.25), 0))
    d = (b - a).normalized()
    L = (b - a).length
    n = 17
    nrm = V((-d.y * s, d.x * s, 0)) if s > 0 else V((d.y, -d.x, 0))
    if nrm.y < 0:
        nrm = -nrm
    for i in range(n):
        p = a + d * L * (i + 0.5) / n
        w.append(timber(p + V((0, 0, -HL + T - 0.05)) + nrm * uni(-0.02, 0.02), p + V((0, 0, HL - T + 0.05)) + nrm * uni(-0.02, 0.02), L / n - 0.05, 0.13, up=nrm, bev=0.02, n=2, worn=0.008))
finish("Chapel_Boards", each(merge(w)), "boards", 34)


# shingles -----------------------------------------------------------------------------------------------------------------------
def shingle(a, down, side, nrm, wide, long, thick):
    """a riven shingle: thin above, thick at its foot, a little warped. a: the middle of its upper edge"""
    bm = bmesh.new()
    lift = uni(0.0, 0.05)
    twist = uni(-0.025, 0.025)
    v = []
    for (x, y, h) in ((-0.5, 0, 0), (0.5, 0, 0), (0.5, 1, 0), (-0.5, 1, 0), (-0.5, 0, 0.03), (0.5, 0, 0.03), (0.5, 1, thick), (-0.5, 1, thick)):
        p = a + side * (x * wide) + down * (y * long + (uni(-0.05, 0.05) if y else 0)) + nrm * (h + (lift + twist * x * 2) * y)
        v.append(bm.verts.new(B(p)))
    for f in ((4, 5, 6, 7), (3, 2, 1, 0), (7, 6, 2, 3), (0, 1, 5, 4), (5, 1, 2, 6), (0, 4, 7, 3)):
        bm.faces.new([v[i] for i in f])
    return bm


sh = []
for s in (-1, 1):
    a, b = V((0, roof_y(0) + 0.10, 0)), V((s * (HW + 1.45), roof_y(HW + 1.45) + 0.10, 0))
    d = (b - a).normalized()
    L = (b - a).length
    nrm = V((d.y, -d.x, 0))
    if nrm.y < 0:
        nrm = -nrm
    rows = 19
    for i in range(rows):
        s0 = L * i / rows
        z = -HL + T - 0.02
        zend = HL - T + 0.02
        first = True
        while z < zend - 0.02:
            wd = uni(0.9, 1.75) * (0.55 if first and i % 2 else 1)
            wd = min(wd, zend - z)
            if zend - (z + wd) < 0.5:
                wd = zend - z
            first = False
            p = a + d * (s0 - 0.12) + V((0, 0, z + wd / 2)) + nrm * 0.10
            sh.append(shingle(p, d, V((0, 0, 1)), nrm, wd - 0.045, L / rows * 1.34, 0.12))
            z += wd
n = 15
for i in range(n):                                                                                                             # the ridge
    z = -HL + T + (2 * (HL - T)) * (i + 0.5) / n
    for s in (-1, 1):
        d = V((s * HW, -RISE, 0)).normalized()
        nrm = V((s * RISE, HW, 0)).normalized()
        sh.append(shingle(V((0, roof_y(0) + 0.34, z)), d, V((0, 0, 1)), nrm, 2 * (HL - T) / n + 0.06, 1.15, 0.10))
for q in range(4):                                                                                                             # the turret's cap
    rot = Matrix.Rotation(q * math.pi / 2, 3, "Y")
    apex, foot = V((0, TH + 7.0, 0)), V((0, TH + 3.62, -2.15))
    d = (foot - apex).normalized()
    L = (foot - apex).length
    nrm = V((0, -d.z, d.y))
    if nrm.y < 0:
        nrm = -nrm
    rows = 6
    for i in range(rows):
        half = 2.15 * (i + 1.15) / rows
        k = max(1, int(round(half * 2 / 0.75)))
        for j in range(k):
            x = -half + 2 * half * (j + 0.5) / k
            p = rot @ (apex + d * (L * i / rows - 0.05) + V((x, 0, 0)) + nrm * 0.04)
            sh.append(shingle(p + V((0, 0, TZ)), rot @ d, rot @ V((1, 0, 0)), rot @ nrm, 2 * half / k - 0.03, L / rows * 1.3, 0.09))
finish("Chapel_Shingle", each(merge(sh)), "shingle", 30, smooth=False)

# glass ------------------------------------------------------------------------------------------------------------------------------
gl, ld = [], []
for at, half, holes, peak in WALLS:
    for o in holes:
        if o is DOOR:
            continue
        p = o.path(12) if not isinstance(o, Round) else o.path(24)
        g = pierced(p, [], 0.10)
        gl.append(transform(g, lambda q, at=at: at(q.x, q.y, -T * 0.5 - q.z)))
        step = 0.72
        y0, y1 = o.sill, o.spring + o.rise
        for sgn in (-1, 1):                                                # the leads: a net of small lozenges
            k = -12
            while k < 12:
                run = []
                for i in range(61):
                    y = y0 + (y1 - y0) * i / 60
                    u = sgn * (y - y0) * 0.62 + k * step
                    if abs(u) < o.half(y) - 0.01:
                        run.append((o.c + u, y))
                if len(run) > 2:
                    for side in (-T * 0.5 + 0.03, -T * 0.5 - 0.13):
                        ld.append(tube([at(run[0][0], run[0][1], side), at(run[-1][0], run[-1][1], side)], [0.035, 0.035], 4))
                k += 1
        if isinstance(o, Round):                                           # tracery: four lobes in the round window
            for q in range(4):
                a = q * math.pi / 2 + math.pi / 4
                cx, cy = math.cos(a) * o.r * 0.46, math.sin(a) * o.r * 0.46
                pts = [at(o.c + cx + math.cos(t / 16 * math.tau) * o.r * 0.44, o.y + cy + math.sin(t / 16 * math.tau) * o.r * 0.44, -T * 0.35) for t in range(17)]
                ld.append(tube(pts, [0.15] * 17, 6, cap=False))
        else:                                                              # two bars across a tall one
            for f in (0.36, 0.72):
                y = o.sill + (o.spring - o.sill) * f * 1.1
                ld.append(tube([at(o.c - o.half(y), y, -T * 0.5 + 0.10), at(o.c + o.half(y), y, -T * 0.5 + 0.10)], [0.05, 0.05], 5))
finish("Chapel_Glass", merge(gl), "glass", 30, smooth=False)
finish("Chapel_Lead", merge(ld), "lead", 60)

# the door's two leaves, open: they lie against the wall inside -------------------------------------------------------------------------
w, i_ = [], []
for s in (-1, 1):
    # built shut (x from the hinge toward the middle), then thrown open about the hinge
    n = 7
    leaf_, iron_ = [], []
    for k in range(n):
        x0, x1 = DOOR.a * k / n + 0.02, DOOR.a * (k + 1) / n - 0.02       # x from the middle (0) to the jamb (a)
        ys = []
        for x in (x0, x1):
            y = DOOR.spring + math.sqrt(max(0, DOOR.r ** 2 - (x + DOOR.r - DOOR.a) ** 2))
            ys.append(y - 0.10)
        leaf_.append(prism([(x0, 0.72), (x1, 0.72), (x1, ys[1]), (x0, ys[0])], -0.11, 0.11, 0.035, 0.006))
    for y in (1.7, 4.4, 6.9):
        leaf_.append(timber((0.15, y, 0.20), (DOOR.a - 0.15 if y < 6 else DOOR.a - 0.6, y, 0.20), 0.62, 0.17, up=(0, 0, 1), bev=0.03, n=3, worn=0.01))
        iron_.append(timber((0.5, y, -0.15), (DOOR.a + 0.05 if y < 6 else DOOR.a - 0.55, y, -0.15), 0.30, 0.06, up=(0, 0, 1), bev=0.012, n=3, worn=0.004))
        for x in (0.8, 1.7, 2.6, 3.5):
            iron_.append(ball((x, y, -0.19), 0.085, 7, (1, 1, 0.7)))
    iron_.append(coil((0.62, 3.1, -0.27), (0, 0, 1), 0.27, 0.0, 1, 0.045, 6, 16))
    iron_.append(cyl((0.62, 3.38, -0.1), (0.62, 3.38, -0.3), [(0, 0.17), (0.06, 0.17), (0.08, 0.09), (0.2, 0.07)], 10))

    def swing(p, s=s):
        ang = math.radians(172)
        r = V((p.x - DOOR.a, p.y, p.z))
        # about the hinge at x = a, z = 0, in toward +z
        c, si = math.cos(ang), math.sin(ang)
        q = V((r.x * c + r.z * si, r.y, -r.x * si + r.z * c))
        return V((s * (DOOR.a + 0.30 + q.x), q.y, -HL + T + 0.30 + abs(q.z)))
    for bm in leaf_:
        w.append(transform(bm, swing))
    for bm in iron_:
        i_.append(transform(bm, swing))
finish("Chapel_Door", each(merge(w)), "oak", 34)
finish("Chapel_DoorIron", merge(i_), "iron", 40)

# ======================================================================================================================
# WHAT STANDS IN IT
# ======================================================================================================================
# the altar: a slab on a chest of stone, five small arches cut in its front
w = []
front = [(-2.85, 0.35), (2.85, 0.35), (2.85, 3.0), (-2.85, 3.0)]
arches = [Arch(x, 0.40, 0.75, 1.9, 0.62) for x in (-2.2, -1.1, 0, 1.1, 2.2)]
w.append(transform(pierced(front, [list(reversed(a.path(6))) for a in arches], 0.22), lambda p: p + V((0, 0, -1.10))))
w.append(transform(box((0, 1.68, 0.06), (5.6, 2.66, 1.95)), lambda p: p))
for x in (-2.72, 2.72):
    w.append(timber((x, 0.3, -1.0), (x, 3.0, -1.0), 0.34, 0.34, up=(0, 0, 1), bev=0.08, n=2, worn=0.008))
for y, hx, hz, h in ((0.17, 3.1, 1.3, 0.36), (3.22, 3.2, 1.35, 0.46)):
    bm = box((0, y, 0), (hx * 2, h, hz * 2))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.09, segments=2, affect="EDGES", clamp_overlap=True)
    w.append(bm)
finish("Altar_Stone", merge(w), "dress", 30, smooth=False)


def cloth(u, v):
    """linen over the slab's middle, its two ends hanging, in folds"""
    x = (u - 0.5) * 2.5
    s = v * 2 - 1                                                          # -1 the front hem .. 1 the back hem
    flat = 1.42
    fall = 1.55
    k = abs(s) * (flat + fall)
    sg = -1 if s < 0 else 1
    if k <= flat - 0.05:
        return V((x, 3.485 + 0.012 * noise.noise(V((x * 2, 0, k * 2))), sg * k))
    down = k - (flat - 0.05)
    if down < 0.16:
        a = down / 0.16 * math.pi / 2
        return V((x, 3.485 - (1 - math.cos(a)) * 0.10, sg * (flat - 0.05 + math.sin(a) * 0.10)))
    f = (down - 0.16) / (fall - 0.11)
    wave = 0.055 * f * math.sin(x * 7.5 + 0.6) + 0.03 * f * noise.noise(V((x * 3, down, 4)))
    return V((x * (1 - 0.03 * f), 3.385 - (down - 0.16), sg * (flat + 0.05 + wave + 0.02)))


finish("Altar_Cloth", thicken(grid_surface(cloth, 34, 46), 0.03), "linen", 70)

# the star of nine points, one for each area of the castle that has been taken back
star = []
for i in range(18):
    a = i / 18 * math.tau + math.pi / 2
    r = 2.3 if i % 2 == 0 else 1.02
    star.append((math.cos(a) * r, math.sin(a) * r))
bm = bmesh.new()                                                           # each point a ridge: light on one side, dark on the other
c0 = bm.verts.new(B((0, 0, -0.30)))
rim = [bm.verts.new(B((x, y, -0.05))) for x, y in star]
bk = [bm.verts.new(B((x, y, 0.06))) for x, y in star]
for i in range(18):
    j = (i + 1) % 18
    bm.faces.new((c0, rim[j], rim[i]))
    bm.faces.new((rim[i], rim[j], bk[j], bk[i]))
bm.faces.new(bk)
parts = [bm, coil((0, 0, -0.02), (0, 0, 1), 2.62, 0.0, 1, 0.085, 8, 54), cyl((0, 0, -0.42), (0, 0, -0.1), [(0, 0.12), (0.03, 0.30), (0.10, 0.40), (0.30, 0.42)], 18)]
for i in range(9):
    a = i / 9 * math.tau + math.pi / 2
    parts.append(ball((math.cos(a) * 2.62, math.sin(a) * 2.62, -0.06), 0.15, 10))
finish("Star_Bronze", merge(parts), "bronze", 24, smooth=True)
finish("Star_Stone", cyl((0, 0, -0.02), (0, 0, 0.5), [(0, 2.80), (0.05, 2.90), (0.5, 2.90)], 48), "dress", 30)

# the shrine: a little house of bronze and glass for what was brought back
w, g, o_ = [], [], []
SX, SZ = 1.25, 0.66
o_.append(timber((-1.45, 0.10, 0), (1.45, 0.10, 0), 1.62, 0.20, bev=0.05, n=3, worn=0.006))
for sx in (-1, 1):
    for sz in (-1, 1):
        w.append(cyl((sx * SX, 0.2, sz * SZ), (sx * SX, 1.32, sz * SZ), [(0, 0.10), (0.05, 0.10), (0.09, 0.055), (0.55, 0.062), (1.02, 0.055), (1.07, 0.095), (1.12, 0.10)], 10))
        w.append(ball((sx * SX, 1.46, sz * SZ), 0.085, 10, (1, 1.25, 1)))
for y, h in ((0.25, 0.09), (1.30, 0.10)):
    for sz in (-1, 1):
        w.append(timber((-SX, y, sz * SZ), (SX, y, sz * SZ), 0.10, h, bev=0.02, n=1, worn=0))
    for sx in (-1, 1):
        w.append(timber((sx * SX, y, -SZ), (sx * SX, y, SZ), 0.10, h, bev=0.02, n=1, worn=0))
for sz in (-1, 1):                                                          # its roof: two panes in a frame, a crest of small leaves
    w.append(timber((-SX - 0.05, 1.34, sz * (SZ + 0.04)), (SX + 0.05, 1.34, sz * (SZ + 0.04)), 0.09, 0.08, bev=0.02, n=1, worn=0))
    for x in (-SX, 0, SX):
        w.append(timber((x, 1.34, sz * SZ), (x, 1.92, 0), 0.09, 0.07, bev=0.015, n=1, worn=0))
    q = bmesh.new()
    pts = [(-SX, 1.34, sz * SZ), (SX, 1.34, sz * SZ), (SX, 1.90, 0), (-SX, 1.90, 0)]
    q.faces.new([q.verts.new(B(p)) for p in pts])
    g.append(thicken(q, 0.03))
w.append(timber((-SX - 0.12, 1.94, 0), (SX + 0.12, 1.94, 0), 0.10, 0.10, bev=0.02, n=1, worn=0))
for i in range(9):
    x = -SX + 2 * SX * i / 8
    w.append(ball((x, 2.05, 0), 0.06 if i % 2 else 0.085, 8, (0.8, 1.5, 0.8)))
for sz in (-1, 1):
    g.append(box((0, 0.78, sz * SZ), (SX * 2 - 0.1, 0.98, 0.03)))
for sx in (-1, 1):
    g.append(box((sx * SX, 0.78, 0), (0.03, 0.98, SZ * 2 - 0.1)))
    tri = bmesh.new()
    tri.faces.new([tri.verts.new(B(p)) for p in ((sx * SX, 1.34, -SZ), (sx * SX, 1.34, SZ), (sx * SX, 1.90, 0))])
    g.append(thicken(tri, 0.03))
finish("Shrine_Bronze", merge(w), "bronze", 36)
finish("Shrine_Glass", merge(g), "glass", 30, smooth=False)
finish("Shrine_Wood", each(merge(o_)), "oak", 34)
w = []
for y0, y1, hx, hz in ((0, 0.34, 1.9, 1.15), (0.34, 2.12, 1.45, 0.80), (2.12, 2.34, 1.62, 0.95), (2.34, 2.6, 1.85, 1.10)):
    bm = box((0, (y0 + y1) / 2, 0), (hx * 2, y1 - y0, hz * 2))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.07, segments=2, affect="EDGES", clamp_overlap=True)
    w.append(bm)
for x in (-0.72, 0.72):                                                     # two sunk panels, each with a small star
    for (ax, ay, bx, by) in ((-0.55, 0.62, 0.55, 0.62), (-0.55, 1.86, 0.55, 1.86), (-0.55, 0.62, -0.55, 1.86), (0.55, 0.62, 0.55, 1.86)):
        w.append(timber((x + ax, ay, -0.84), (x + bx, by, -0.84), 0.11, 0.10, bev=0.025, n=1, worn=0))
    st = [(x + math.cos(i / 16 * math.tau + math.pi / 2) * (0.36 if i % 2 == 0 else 0.15), 1.24 + math.sin(i / 16 * math.tau + math.pi / 2) * (0.36 if i % 2 == 0 else 0.15)) for i in range(16)]
    w.append(prism(st, -0.87, -0.78, 0.02))
finish("Shrine_Foot", merge(w), "dress", 30, smooth=False)

# the alms box on its post, the scales, the bowl of bone dust
w = [timber((0, 0.2, 0), (0, 2.35, 0), 0.62, 0.62, up=(0, 0, 1), bev=0.10, n=5, worn=0.02)]
for a in range(2):
    d = V((1, 0, 0)) if a else V((0, 0, 1))
    w.append(timber(-d * 0.85 + U * 0.14, d * 0.85 + U * 0.14, 0.34, 0.28, bev=0.05, n=2, worn=0.012))
for (x, z, sx, sz) in ((0, -0.52, 1.36, 0.14), (0, 0.52, 1.36, 0.14), (-0.61, 0, 0.14, 0.92), (0.61, 0, 0.14, 0.92)):
    bm = box((x, 2.86, z), (sx, 1.0, sz))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.03, segments=1, affect="EDGES", clamp_overlap=True)
    w.append(bm)
w.append(box((0, 2.42, 0), (1.2, 0.12, 0.95)))
for z0, z1 in ((-0.66, -0.07), (0.07, 0.66)):                               # the lid has a slot along its middle
    w.append(timber((-0.76, 3.42, (z0 + z1) / 2), (0.76, 3.42, (z0 + z1) / 2), z1 - z0, 0.13, bev=0.03, n=3, worn=0.008))
for x in (-0.60, 0.60):
    w.append(box((x, 3.42, 0), (0.32, 0.12, 0.2)))
finish("Alms_Wood", each(merge(w)), "oak", 34)
w = []
for x in (-0.42, 0.42):
    w.append(timber((x, 3.50, -0.62), (x, 3.50, 0.62), 0.16, 0.05, bev=0.012, n=1, worn=0))
    w.append(timber((x, 3.52, -0.62), (x, 2.42, -0.62), 0.16, 0.05, up=(0, 0, 1), bev=0.012, n=1, worn=0))
    for y in (2.6, 2.95, 3.3):
        w.append(ball((x, y, -0.65), 0.05, 7))
w += collar((0, 2.2, 0), 0.32, 0.32, 0.18, 0.05)
w.append(cyl((0, 2.98, -0.58), (0, 2.98, -0.74), [(0, 0.17), (0.11, 0.17), (0.16, 0.14)], 12))
w.append(coil((0, 3.18, -0.66), (0, 0, 1), 0.13, 0.0, 0.5, 0.035, 6, 14, hint=(1, 0, 0)))
finish("Alms_Iron", merge(w), "iron", 40)
w = [cyl((0, 0, 0), (0, 2, 0), [(0, 0.44), (0.05, 0.46), (0.10, 0.36), (0.16, 0.12), (0.3, 0.06), (0.9, 0.055), (1.35, 0.05), (1.42, 0.10), (1.5, 0.10), (1.56, 0.04), (1.66, 0.02)], 14)]
w.append(tube([(-0.85, 1.36, 0), (-0.45, 1.46, 0), (0, 1.46, 0), (0.45, 1.44, 0), (0.85, 1.30, 0)], [0.03, 0.04, 0.05, 0.04, 0.03], 7))
for x, y in ((-0.85, 1.36), (0.85, 1.30)):
    low = y - 0.92
    for k in range(3):
        a = k / 3 * math.tau
        w.append(tube([(x, y, 0), (x + math.cos(a) * 0.30, low, math.sin(a) * 0.30)], [0.012, 0.012], 4))
    w.append(cyl((x, low - 0.10, 0), (x, low + 0.02, 0), [(0, 0.04), (0.01, 0.16), (0.05, 0.27), (0.11, 0.33), (0.115, 0.31), (0.06, 0.24), (0.03, 0.12), (0.025, 0.0)], 16))
finish("Scales_Bronze", merge(w), "bronze", 40)
finish("Bowl_Wood", cyl((0, 0, 0), (0, 0.5, 0), [(0, 0.26), (0.05, 0.28), (0.10, 0.42), (0.24, 0.60), (0.42, 0.70), (0.44, 0.66), (0.28, 0.56), (0.14, 0.38), (0.12, 0.0)], 20), "oak", 50)


def dust(u, v):
    a, r = u * math.tau, v
    return V((math.cos(a) * r * 0.60, 0.33 + 0.16 * (1 - r) ** 1.3 + 0.03 * noise.noise(V((math.cos(a) * r * 4, 1, math.sin(a) * r * 4))), math.sin(a) * r * 0.60))


finish("Bowl_Dust", grid_surface(dust, 20, 6, closed_u=True), "dust", 60)

# the ring of candles
w, wx = [], []
RY, RR = -4.2, 2.3
w.append(hoop((0, 0, 0), RR - 0.05, RR + 0.05, 0.16, 36))
w[-1] = transform(w[-1], lambda p: V((p.y, p.x + RY, p.z)))
w.append(tube([(-RR, RY, 0), (RR, RY, 0)], [0.05, 0.05], 6))
w.append(tube([(0, RY, -RR), (0, RY, RR)], [0.05, 0.05], 6))
w.append(ball((0, RY, 0), 0.16, 10))
for k in range(4):
    a = k / 4 * math.tau
    p0, p1 = V((math.cos(a) * RR, RY + 0.12, math.sin(a) * RR)), V((0, -0.55, 0))
    n = 12
    side = V((-math.sin(a), 0, math.cos(a)))
    for i in range(n):                                                      # chain: links turned one across the other
        c = p0.lerp(p1, (i + 0.5) / n)
        d = (p1 - p0).normalized()
        ax = side if i % 2 else d.cross(side)
        h = (p1 - p0).length / n * 0.62
        w.append(coil(c, ax, 1.0, 0.0, 1, 0.024, 4, 10, oval=(h, 0.085), hint=d))
w.append(coil((0, -0.42, 0), (0, 0, 1), 0.16, 0.0, 1, 0.04, 6, 14))
w.append(tube([(0, -0.28, 0), (0, 0.05, 0)], [0.05, 0.05], 6))
random.seed(5)
FLAMES = []
for k in range(10):
    a = (k + 0.5) / 10 * math.tau
    x, z = math.cos(a) * RR, math.sin(a) * RR
    w.append(cyl((x, RY + 0.12, z), (x, RY + 0.24, z), [(0, 0.05), (0.03, 0.20), (0.07, 0.22), (0.075, 0.10), (0.08, 0.0)], 12))
    h = uni(0.42, 0.74)
    wx.append(cyl((x, RY + 0.17, z), (x, RY + 0.17 + h, z), [(0, 0.155), (0.04, 0.13), (h * 0.5, 0.118), (h - 0.04, 0.115), (h, 0.09), (h - 0.02, 0.0)], 12))
    FLAMES.append((round(x, 3), round(RY + 0.17 + h, 3), round(z, 3)))
finish("Corona_Iron", merge(w), "iron", 40)
finish("Corona_Wax", merge(wx), "wax", 50)
print("FLAMES", FLAMES)

w = [timber((-2.4, 1.50, 0.0), (2.4, 1.50, 0.0), 0.95, 0.20, bev=0.04, n=8, worn=0.015)]
for x in (-1.95, 1.95):
    w.append(prism([(-0.45, 0), (-0.28, 0), (0, 0.32), (0.28, 0), (0.45, 0), (0.34, 1.42), (-0.34, 1.42)], -0.09, 0.09, 0.03))
    w[-1] = transform(w[-1], lambda p, x=x: V((x + p.z, p.y, p.x)))
w.append(timber((-2.1, 0.85, 0), (2.1, 0.85, 0), 0.10, 0.42, bev=0.03, n=3, worn=0.01))
finish("Kneeler_Wood", each(merge(w)), "oak", 34)

markers("Chapel", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "chapel.glb"), export_format="GLB", export_apply=True, export_animations=False)

photograph = sheets(OUT, ("Chapel_M0", "Chapel_MX", "Chapel_MY"))


def show(name, *a, **k):
    if len(argv) < 2 or name in argv[1].split(","):
        photograph(name, *a, **k)


show("house", [("Chapel", (0, 0, 0), 0)], (-30, 12, -42), (0, 10.5, 0), lens=30)
show("side", [("Chapel", (0, 0, 0), 0)], (46, 22, 30), (0, 9, 0), lens=30)
show("inside", [("Chapel", (0, 0, 0), 0), ("Altar", (0, 1.4, 9.2), 0), ("Corona", (0, 12.0, -2.9), 0)], (0, 6.2, -12.0), (0, 7.4, 12), lens=17)
show("things", [("Altar", (-6, 0, 2), 0), ("Star", (-6, 6.4, 4), 0), ("Shrine_Foot", (0, 0, 1), 15), ("Shrine_Bronze", (0, 2.6, 1), 15), ("Shrine_Wood", (0, 2.6, 1), 15), ("Alms", (3.6, 0, 0), -15), ("Scales", (6.0, 0, 0), 10), ("Bowl", (8.0, 0, 0), 0), ("Kneeler", (6.6, 0, 3), 0)], (0.6, 5.2, -13), (0.6, 2.6, 1), lens=30)
print("DONE", len(made))
