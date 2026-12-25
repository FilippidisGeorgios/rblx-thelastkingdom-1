"""
make_camp.py - what the last kingdom's camp (Kingdom Hub) needed and had not (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_camp.py -- <out_dir> [sheet,sheet]

  WELL      Well_Stone (3.1 across the kerb, 2.7 high), Well_Wood (posts, windlass, crank), Well_Shingle (its small roof, 8.4 high),
            Well_Rope (wound on the windlass, down into the shaft), Well_Dark (the water far down)
  STALL     Stall_Wood 9 x 5, counter at 3.3, the awning's posts 8.0 / 6.4; Stall_Canvas the awning (one sheet with thickness)
  SIGNS     Bracket_Iron (from the wall at the origin out along -Z, 2.6), Board_Wood hangs under it: 2.2 x 1.5, its middle 1.15 below the
            bracket's arm; on both faces one of Mark_Anvil, Mark_Mug, Mark_Loaf, Mark_Star, Mark_Shield; Plate_Wood (a carved board
            for a wagon, 1.9 x 1.3, flat on XY, face -Z) with Mark_1 .. Mark_4 (I, II, III, IIII)
            Guide_Wood: a guide post 8.6 high with three arms (y 7.2 to +X, 6.2 to -X, 5.2 to -Z), each 3.4 x 0.75
  STABLE    Saddle_Leather, Saddle_Wood (its rack), Saddle_Iron, Rail_Wood (a hitching rail, 7 long)
  FIRE      LogSeat_1..2 (a split log on two billets, 5 long), Tripod_Iron (3 legs, a chain, a hook at y 2.9), Pot_Iron (hangs by its bail,
            the bail's top is the origin), Spit... no: the pot is enough
  FAR       Far_Castle (380 wide, 150 high: the crag and the castle on it), Far_Ridge_1..2 (hills, 700 long, 60 high): only a shape
            against the sky. WINDOWS gives where its one lit window is.

One unit is one stud, +Y up. One object, one material; tools/DressLobby.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "camp_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(140, 132, 120), 0, 0.95),
    "oak": material("oak", srgb(104, 80, 58), 0, 0.8),
    "wood": material("wood", srgb(122, 98, 74), 0, 0.8),
    "bark": material("bark", srgb(92, 74, 58), 0, 0.95),
    "shingle": material("shingle", srgb(84, 74, 64), 0, 0.95),
    "iron": material("iron", srgb(60, 57, 54), 0.8, 0.55),
    "rope": material("rope", srgb(140, 116, 82), 0, 0.95),
    "canvas": material("canvas", srgb(178, 162, 130), 0, 1.0),
    "leather": material("leather", srgb(92, 58, 36), 0, 0.55),
    "paint": material("paint", srgb(206, 190, 150), 0, 0.9),
    "dark": material("dark", srgb(14, 16, 18), 0, 0.2),
    "far": material("far", srgb(34, 38, 46), 0, 1.0),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
U = V((0, 1, 0))
uni = random.uniform


def bevelled(size, c, b=0.05, rot=None):
    bm = box((0, 0, 0), size)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=b, segments=1, affect="EDGES", clamp_overlap=True)
    return transform(bm, lambda p: (rot @ p if rot else p) + V(c))


def shingle(a, down, side, nrm, wide, long, thick):
    bm = bmesh.new()
    lift, twist = uni(0.0, 0.04), uni(-0.02, 0.02)
    v = []
    for (x, y, h) in ((-0.5, 0, 0), (0.5, 0, 0), (0.5, 1, 0), (-0.5, 1, 0), (-0.5, 0, 0.02), (0.5, 0, 0.02), (0.5, 1, thick), (-0.5, 1, thick)):
        v.append(bm.verts.new(B(a + side * (x * wide) + down * (y * long + (uni(-0.04, 0.04) if y else 0)) + nrm * (h + (lift + twist * x * 2) * y))))
    for f in ((4, 5, 6, 7), (3, 2, 1, 0), (7, 6, 2, 3), (0, 1, 5, 4), (5, 1, 2, 6), (0, 4, 7, 3)):
        bm.faces.new([v[i] for i in f])
    return bm


# ----------------------------------------------------------------------------------------------------------------------
# the well
# ----------------------------------------------------------------------------------------------------------------------
def arc_stone(r0, r1, a0, a1, y0, y1, bev=0.06):
    bm = bmesh.new()
    k = 3
    rows = []
    for y in (y0, y1):
        row = []
        for r in (r0, r1):
            row.append([bm.verts.new(B((math.cos(a0 + (a1 - a0) * i / k) * r, y, math.sin(a0 + (a1 - a0) * i / k) * r))) for i in range(k + 1)])
        rows.append(row)
    (bi, bo), (ti, to) = rows
    for i in range(k):
        bm.faces.new((bo[i], bo[i + 1], to[i + 1], to[i]))
        bm.faces.new((bi[i + 1], bi[i], ti[i], ti[i + 1]))
        bm.faces.new((ti[i], to[i], to[i + 1], ti[i + 1]))
        bm.faces.new((bi[i], bi[i + 1], bo[i + 1], bo[i]))
    bm.faces.new((bi[0], bo[0], to[0], ti[0]))
    bm.faces.new((bi[k], ti[k], to[k], bo[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > 0.6], offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    return bm


w = []
y = -0.5
for row, (h, n) in enumerate(((0.95, 11), (0.55, 12), (0.60, 11), (0.55, 13), (0.42, 9))):
    cap = row == 4
    y1 = y + h
    cuts = [uni(0, 0.4) + (k + uni(-0.12, 0.12)) / n * math.tau for k in range(n)]
    for k in range(n):
        a0, a1 = cuts[k] + 0.014, (cuts[(k + 1) % n] + (math.tau if k == n - 1 else 0)) - 0.014
        o = uni(-0.05, 0.06)
        w.append(arc_stone(1.68 if not cap else 1.58, 2.42 + o if not cap else 2.62 + o * 0.5, a0, a1, y + 0.012, y1 + (uni(-0.02, 0.03) if cap else 0), 0.06))
    y = y1
for k in range(13):                                                       # flags round its foot
    a = k / 13 * math.tau
    w.append(transform(bevelled((uni(1.1, 1.35), 0.4, uni(1.0, 1.4)), (3.15, -0.10 + uni(-0.03, 0.03), 0), 0.05), lambda p, a=a: V((p.x * math.cos(a) - p.z * math.sin(a), p.y, p.x * math.sin(a) + p.z * math.cos(a)))))
finish("Well_Stone", merge(w), "stone", 30, smooth=False)
w = []
for s in (-1, 1):
    w.append(timber((s * 2.12, 1.7, 0), (s * 2.12, 7.2, 0), 0.42, 0.42, up=(0, 0, 1), bev=0.06, n=7, worn=0.022))
    w.append(timber((s * 2.12, 6.95, -1.75), (s * 2.12, 6.95, 1.75), 0.30, 0.34, bev=0.05, n=4, worn=0.016))
    for z in (-1, 1):
        w.append(timber((s * 2.12, 5.6, z * 0.1), (s * 2.12, 6.85, z * 1.25), 0.24, 0.26, bev=0.04, n=3, worn=0.014))
        w.append(timber((s * 2.12, 6.85, z * 1.85), (s * 2.12, 8.35, 0), 0.26, 0.28, bev=0.04, n=4, worn=0.014))
w.append(timber((-2.75, 8.25, 0), (2.75, 8.25, 0), 0.26, 0.30, bev=0.04, n=6, worn=0.015))
for z in (-1, 1):
    w.append(timber((-2.75, 6.92, z * 1.78), (2.75, 6.92, z * 1.78), 0.22, 0.22, bev=0.04, n=6, worn=0.014))
w.append(cyl((-2.45, 5.0, 0), (2.85, 5.0, 0), [(0, 0.12), (0.4, 0.14), (0.62, 0.14), (0.66, 0.40), (4.2, 0.40), (4.24, 0.14), (5.1, 0.13), (5.3, 0.11)], 14))
w.append(timber((2.80, 5.0, 0), (2.80, 3.9, 0.55), 0.20, 0.16, bev=0.04, n=3, worn=0.012))
w.append(rod((2.74, 3.95, 0.52), (3.65, 3.95, 0.52), 0.085, 9))
finish("Well_Wood", each(merge(w)), "oak", 34)
sh = []
for z in (-1, 1):
    a, b = V((0, 8.42, 0)), V((0, 6.92, z * 2.2))
    d = (b - a).normalized()
    L = (b - a).length
    nrm = V((0, -d.z * z, d.y * z)) if z > 0 else V((0, d.z * z, 0))
    nrm = V((0, abs(d.z), -d.y * z))
    for i in range(5):
        x = -2.9
        first = True
        while x < 2.88:
            wd = min(uni(0.5, 0.95) * (0.6 if first and i % 2 else 1), 2.9 - x)
            first = False
            if 2.9 - (x + wd) < 0.3:
                wd = 2.9 - x
            sh.append(shingle(V((x + wd / 2, 0, 0)) + a + d * (L * i / 5 - 0.05) + nrm * 0.06, d, V((1, 0, 0)), nrm, wd - 0.035, L / 5 * 1.32, 0.09))
            x += wd
for i in range(7):
    x = -2.9 + 5.8 * (i + 0.5) / 7
    for z in (-1, 1):
        d = V((0, -1.5, z * 2.2)).normalized()
        sh.append(shingle(V((x, 8.56, 0)), d, V((1, 0, 0)), V((0, 2.2, z * 1.5)).normalized(), 5.8 / 7 + 0.03, 0.55, 0.07))
finish("Well_Shingle", each(merge(sh)), "shingle", 30, smooth=False)
finish("Well_Rope", merge([coil((0.1, 5.0, 0), (1, 0, 0), 0.44, 1.5, 11, 0.065, 6, 14), tube([(0.9, 5.0, -0.44), (0.9, 4.3, -0.42), (0.86, 3.0, -0.25), (0.85, 0.0, -0.12), (0.85, -0.6, -0.12)], [0.06] * 5, 6)]), "rope", 60)
finish("Well_Dark", cyl((0, -0.45, 0), (0, 0.0, 0), [(0, 1.7), (0.4, 1.7)], 24), "dark", 30)

# ----------------------------------------------------------------------------------------------------------------------
# the market stall
# ----------------------------------------------------------------------------------------------------------------------
w = []
FX, BZ, FZ = 4.3, 2.1, -2.3
for s in (-1, 1):
    w.append(timber((s * FX, 0, BZ), (s * FX, 8.0, BZ), 0.34, 0.34, up=(0, 0, 1), bev=0.05, n=7, worn=0.022))
    w.append(timber((s * FX, 0, FZ), (s * FX, 6.45, FZ), 0.34, 0.34, up=(0, 0, 1), bev=0.05, n=7, worn=0.022))
    w.append(timber((s * FX, 7.62, BZ + 0.3), (s * FX, 5.98, FZ - 0.35), 0.24, 0.28, bev=0.04, n=4, worn=0.015))
    w.append(timber((s * FX, 1.1, BZ), (s * FX, 1.1, FZ), 0.20, 0.30, bev=0.04, n=4, worn=0.015))
    w.append(timber((s * FX, 5.2, FZ), (s * (FX - 1.1), 6.25, FZ), 0.20, 0.22, bev=0.03, n=3, worn=0.012))
for y, z in ((7.98, BZ), (6.38, FZ)):
    w.append(timber((-FX - 0.45, y, z), (FX + 0.45, y, z), 0.26, 0.28, bev=0.04, n=8, worn=0.018))
for i in range(4):                                                         # the counter's boards
    z = -2.0 + (i + 0.5) * 0.62
    w.append(timber((-FX - 0.25, 3.22, z), (FX + 0.25, 3.22, z), 0.59, 0.17, bev=0.03, n=10, worn=0.016))
for x in (-FX, 0, FX):
    w.append(timber((x, 3.02, -2.1), (x, 3.02, 0.55), 0.24, 0.24, bev=0.04, n=3, worn=0.012))
w.append(timber((0, 0, -1.6), (0, 3.0, -1.6), 0.30, 0.30, up=(0, 0, 1), bev=0.04, n=4, worn=0.016))
for i in range(5):                                                         # boards nailed on under its front, one gone
    if i != 3:
        w.append(timber((-FX - 0.05, 0.62 + i * 0.50, FZ - 0.14 + uni(-0.02, 0.02)), (FX + 0.05, 0.62 + i * 0.50 + uni(-0.05, 0.05), FZ - 0.14), 0.45, 0.11, up=(0, 0, 1), bev=0.025, n=8, worn=0.012))
for i in range(3):                                                         # a shelf behind
    w.append(timber((-FX, 4.6, 1.55 + i * 0.36), (FX, 4.6, 1.55 + i * 0.36), 0.34, 0.12, bev=0.025, n=8, worn=0.012))
finish("Stall_Wood", each(merge(w)), "wood", 34)


def awning(u, v):
    x = (u - 0.5) * 2 * (FX + 0.75)
    if v < 0.84:
        k = v / 0.84
        z = BZ + 0.35 + (FZ - 0.75 - BZ - 0.35) * k
        y = 8.18 + (6.44 - 8.18) * k - 0.42 * math.sin(math.pi * min(1, k * 1.05)) * (1 - 0.5 * abs(math.cos(u * math.pi * 1.0))) * 0.9
        y += 0.05 * math.sin(u * 19 + 1.0) * math.sin(math.pi * k) + 0.05 * noise.noise(V((x * 0.8, 0, z * 0.8)))
        return V((x, y, z))
    k = (v - 0.84) / 0.16
    drop = 0.95 + 0.30 * abs(math.sin(u * math.pi * 7))                      # its front edge, cut in scallops
    z = FZ - 0.75 - 0.10 * math.sin(k * math.pi / 2) + 0.05 * math.sin(u * 22 + 2) * k
    return V((x, 6.44 - drop * k, z))


finish("Stall_Canvas", thicken(grid_surface(awning, 56, 22), 0.05), "canvas", 70)

# ----------------------------------------------------------------------------------------------------------------------
# signs
# ----------------------------------------------------------------------------------------------------------------------
w = [timber((0, 0.55, 0), (0, -0.95, 0), 0.24, 0.10, up=(0, 0, 1), bev=0.03, n=2, worn=0.004)]
w.append(tube([(0, 0.18, 0), (0, 0.18, -2.6)], [0.065, 0.05], 7))
curl = [V((0, 0.18 + math.sin(t) * 0.17, -2.6 - 0.0 - (1 - math.cos(t)) * 0.17)) for t in [i / 10 * math.tau * 0.8 for i in range(11)]]
w.append(tube(curl, [0.05] * 10 + [0.03], 6))
s_ = []
for i in range(17):                                                        # the brace: a long S from the wall to the arm
    t = i / 16
    s_.append(V((0, -0.80 + 0.92 * t + 0.10 * math.sin(t * math.tau), -0.06 - 1.55 * t ** 0.8)))
w.append(tube(s_, [0.045] * 17, 6))
for z in (-0.75, -2.15):
    w.append(coil((0, 0.06, z), (1, 0, 0), 0.10, 0.0, 1, 0.026, 5, 12))
    w.append(coil((0, -0.12, z), (0, 0, 1), 0.10, 0.0, 1, 0.026, 5, 12))
finish("Bracket_Iron", merge(w), "iron", 40)


def plaque(wd, ht, t, cz=0.0, cy=0.0, corner=0.16):
    pts = []
    for (sx, sy) in ((1, -1), (1, 1), (-1, 1), (-1, -1)):
        cx_, cy_ = sx * (wd / 2 - corner), sy * (ht / 2 - corner)
        a0 = {(1, -1): -math.pi / 2, (1, 1): 0, (-1, 1): math.pi / 2, (-1, -1): math.pi}[(sx, sy)]
        for i in range(4):
            a = a0 + i / 3 * math.pi / 2
            pts.append((cx_ + math.cos(a) * corner, cy_ + math.sin(a) * corner + cy))
    return prism(pts, -t / 2 + cz, t / 2 + cz, 0.025, 0.004)


# the board hangs in the plane of the arm: its faces look along X
HANG = V((0, -1.02, -1.45))


def turned(bm):
    return transform(bm, lambda p: V((p.z, p.y, p.x)) + HANG)


w = [plaque(2.2, 1.5, 0.15)]
for y in (-0.66, 0.66):
    for z in (-0.10, 0.10):
        w.append(timber((-1.02, y, z), (1.02, y, z), 0.14, 0.06, up=(0, 1, 0), bev=0.015, n=3, worn=0.004))
for x in (-1.0, 1.0):
    for z in (-0.10, 0.10):
        w.append(timber((x, -0.60, z), (x, 0.60, z), 0.14, 0.06, up=(1, 0, 0), bev=0.015, n=3, worn=0.004))
finish("Board_Wood", each(turned(merge(w))), "oak", 34)


def poly(pts):
    return [(x, y) for x, y in pts]


def ring_pts(cx, cy, r, n=14, a0=0.0, a1=math.tau):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * r, cy + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n)]


ANVIL = [(-0.42, -0.46), (0.42, -0.46), (0.42, -0.34), (0.20, -0.22), (0.17, 0.02), (0.46, 0.12), (0.46, 0.36), (-0.36, 0.36), (-0.80, 0.30), (-0.50, 0.14), (-0.18, 0.02), (-0.20, -0.22), (-0.42, -0.34)]
MUG = [(-0.34, -0.48), (0.30, -0.48), (0.34, 0.30), (-0.38, 0.30)]
LOAF = [(-0.70, -0.26), (0.70, -0.26), (0.78, -0.04), (0.62, 0.20), (0.30, 0.33), (-0.10, 0.36), (-0.52, 0.26), (-0.76, 0.02)]
SHIELD = [(-0.46, 0.44), (0, 0.52), (0.46, 0.44), (0.47, 0.02), (0.34, -0.28), (0, -0.56), (-0.34, -0.28), (-0.47, 0.02)]
STAR = [(math.cos(i / 16 * math.tau + math.pi / 2) * (0.58 if i % 4 == 0 else 0.40 if i % 2 == 0 else 0.17), math.sin(i / 16 * math.tau + math.pi / 2) * (0.58 if i % 4 == 0 else 0.40 if i % 2 == 0 else 0.17)) for i in range(16)]


def mark(name, shapes, holes=()):
    w = []
    for z in (-1, 1):
        for s in shapes:
            w.append(prism(s, z * 0.12 - 0.045, z * 0.12 + 0.045, 0.014))
    return turned(merge(w))


finish("Mark_Anvil", mark("a", [ANVIL]), "paint", 34)
finish("Mark_Mug", mark("m", [MUG, [(-0.42, 0.33), (0.40, 0.33), (0.46, 0.44), (0.20, 0.54), (-0.12, 0.50), (-0.46, 0.46)], [(0.34, 0.16), (0.62, 0.12), (0.66, -0.24), (0.34, -0.32), (0.34, -0.22), (0.54, -0.17), (0.52, 0.03), (0.34, 0.06)]]), "paint", 34)
cutl = [[(x - 0.05, 0.02), (x + 0.10, 0.27), (x + 0.16, 0.25), (x + 0.02, 0.0)] for x in (-0.4, -0.05, 0.3)]
finish("Mark_Loaf", mark("l", [LOAF]), "paint", 34)
finish("Mark_Star", mark("s", [STAR]), "paint", 34)
finish("Mark_Shield", mark("s", [SHIELD]), "paint", 34)

w = [plaque(1.9, 1.3, 0.16, 0, 0, 0.12)]
for y in (-0.56, 0.56):
    w.append(timber((-0.86, y, -0.10), (0.86, y, -0.10), 0.13, 0.07, up=(0, 1, 0), bev=0.015, n=3, worn=0.004))
for x in (-0.86, 0.86):
    w.append(timber((x, -0.50, -0.10), (x, 0.50, -0.10), 0.13, 0.07, up=(1, 0, 0), bev=0.015, n=3, worn=0.004))
finish("Plate_Wood", each(merge(w)), "oak", 34)
for k in range(1, 5):                                                       # numerals as a chisel cuts them
    w = []
    for i in range(k):
        x = (i - (k - 1) / 2) * 0.30
        w.append(prism([(x - 0.055, -0.27), (x + 0.055, -0.27), (x + 0.045, 0.27), (x - 0.045, 0.27)], -0.125, -0.06, 0.012))
        for y, d in ((-0.31, -1), (0.31, 1)):
            w.append(prism([(x - 0.125, y - 0.035), (x + 0.125, y - 0.035), (x + 0.10, y + 0.035), (x - 0.10, y + 0.035)], -0.125, -0.06, 0.012))
    # (seen from the front, -Z, the viewer's right is -X: four strokes read the same both ways)
    finish("Mark_%d" % k, merge(w), "paint", 34)

w = [timber((0, -0.4, 0), (0, 8.4, 0), 0.52, 0.52, 0.42, 0.42, up=(0, 0, 1), bev=0.09, n=9, worn=0.03)]
w.append(cyl((0, 8.35, 0), (0, 9.0, 0), [(0, 0.24), (0.06, 0.30), (0.12, 0.30), (0.45, 0.10), (0.6, 0.02)], 8, 0.39))
ARM = [(0.0, -0.37), (2.95, -0.37), (3.45, 0.0), (2.95, 0.37), (0.0, 0.37), (-0.55, 0.34), (-0.42, 0.0), (-0.55, -0.34)]
for y, turn in ((7.2, 0), (6.2, 180), (5.2, 90)):
    b = prism(ARM, -0.09, 0.09, 0.03, 0.02)
    r = Matrix.Rotation(math.radians(turn), 3, "Y")
    w.append(transform(b, lambda p, r=r, y=y: r @ V((p.x + 0.05, p.y, p.z - 0.30)) + V((0, y, 0))))
finish("Guide_Wood", each(merge(w)), "wood", 34)

# ----------------------------------------------------------------------------------------------------------------------
# the stable: a saddle on its rack, a rail to tie a horse to
# ----------------------------------------------------------------------------------------------------------------------
w = [timber((0, 3.35, -1.5), (0, 3.35, 1.5), 0.42, 0.42, bev=0.12, n=5, worn=0.015)]
for z in (-1.15, 1.15):
    for s in (-1, 1):
        w.append(timber((s * 0.12, 3.3, z), (s * 0.95, 0, z * 1.12), 0.24, 0.24, up=(0, 0, 1), bev=0.04, n=4, worn=0.018))
    w.append(timber((-0.72, 1.0, z * 1.08), (0.72, 1.0, z * 1.08), 0.14, 0.24, bev=0.03, n=3, worn=0.012))
w.append(timber((0, 1.0, -1.3), (0, 1.0, 1.3), 0.16, 0.24, bev=0.03, n=4, worn=0.012))
finish("Saddle_Wood", each(merge(w)), "wood", 34)


def saddle(u, v):
    """the seat and the flaps in one skin: v along the horse's back (front -1 .. back 1), u across it"""
    z = (v - 0.5) * 2
    s = (u - 0.5) * 2
    long = 0.92 - 0.16 * max(0, abs(s) - 0.45) ** 1
    rise = 0.52 * max(0, -z - 0.35) ** 1.3 * 1.9 + 0.62 * max(0, z - 0.30) ** 1.4 * 1.9      # pommel and cantle
    seat = 1 - min(1, abs(s) / 0.32)
    rise *= 0.35 + 0.65 * max(0, 1 - (abs(s) / 0.36) ** 2)
    a = min(1, abs(s) / 0.42) * math.pi / 2
    r = 0.62
    if abs(s) < 0.42:
        x, y = math.sin(a) * r, math.cos(a) * r
    else:
        x, y = r + 0.16 * (abs(s) - 0.42) / 0.58, -(abs(s) - 0.42) / 0.58 * 1.55
    flap = 1 + (0.18 if z < 0 else -0.10) * max(0, abs(s) - 0.5) * 2 * abs(z)
    return V((x * (1 if s > 0 else -1), 3.18 + y + rise * 1.0, z * long * flap - 0.18 * max(0, abs(s) - 0.42)))


lea = [thicken(grid_surface(saddle, 40, 22), 0.07)]
for s in (-1, 1):
    lea.append(band([(s * 0.70, 3.0, -0.1), (s * 0.84, 2.3, -0.16), (s * 0.90, 1.55, -0.2)], (0, 0, 1), 0.14, 0.03) if "band" in globals() else tube([(s * 0.70, 3.0, -0.1), (s * 0.84, 2.3, -0.16), (s * 0.90, 1.55, -0.2)], [0.05, 0.05, 0.05], 5))
lea.append(tube([(0.5, 3.1, 0.9), (0.62, 2.2, 1.15), (0.30, 1.75, 1.35), (0.05, 2.3, 1.42), (-0.3, 3.0, 1.2)], [0.035] * 5, 5))
finish("Saddle_Leather", merge(lea), "leather", 60)
w = []
for s in (-1, 1):
    c = V((s * 0.92, 1.18, -0.2))
    pts = [c + V((0, math.cos(a) * 0.36, math.sin(a) * 0.26)) for a in [k / 14 * math.pi * 1.5 - math.pi * 0.75 for k in range(15)]]
    w.append(tube(pts, [0.035] * 15, 6))
    w.append(timber(c + V((0, -0.27, -0.20)), c + V((0, -0.27, 0.20)), 0.20, 0.05, bev=0.012, n=1, worn=0))
finish("Saddle_Iron", merge(w), "iron", 40)
w = [timber((-3.6, 3.15, 0), (3.6, 3.22, 0), 0.34, 0.34, bev=0.11, n=12, worn=0.04)]
for x in (-3.0, 0, 3.0):
    w.append(timber((x, -0.4, 0), (x, 3.45, 0), 0.40, 0.40, up=(0, 0, 1), bev=0.07, n=5, worn=0.03))
finish("Rail_Wood", each(merge(w)), "wood", 34)

# ----------------------------------------------------------------------------------------------------------------------
# round the fire
# ----------------------------------------------------------------------------------------------------------------------
for k in (1, 2):
    random.seed(40 + k)
    sd = V((k * 9.1, 3, 1))

    def log(u, v, sd=sd):
        a = u * math.tau
        x = (v - 0.5) * 5.0
        r = 0.62 * (1 + 0.10 * noise.noise(V((x * 0.7, math.cos(a), math.sin(a))) + sd) + 0.05 * noise.noise(V((x * 2.5, math.cos(a) * 4, math.sin(a) * 4)) + sd))
        yy, zz = math.sin(a) * r, math.cos(a) * r
        yy = min(yy, 0.12 + 0.02 * noise.noise(V((x * 2, 0, zz * 3)) + sd))     # split: a flat side to sit on
        return V((x, 1.42 + yy, zz))
    w = [grid_surface(log, 22, 16, closed_u=True, cap=True)]
    for x in (-1.7, 1.6):
        w.append(cyl((x, 0.36, -0.95), (x, 0.36, 0.95), [(0, 0.40), (0.05, 0.45), (0.95, 0.47), (1.85, 0.44), (1.9, 0.40)], 11, uni(0, 1)))
    finish("LogSeat_%d" % k, merge(w), "bark", 45)
w = []
top = V((0, 6.0, 0))
for i in range(3):
    a = i / 3 * math.tau + 0.4
    foot = V((math.cos(a) * 2.35, 0, math.sin(a) * 2.35))
    w.append(tube([foot, foot.lerp(top, 0.5) + V((0, 0.02, 0)), top + (top - foot).normalized() * 0.5], [0.075, 0.07, 0.055], 7))
w.append(coil((0, 5.98, 0), (0, 1, 0), 0.16, 0.24, 3, 0.04, 5, 12))
n = 15
for i in range(n):
    c = V((0, 5.9 - (5.9 - 3.15) * (i + 0.5) / n, 0))
    w.append(coil(c, (1, 0, 0) if i % 2 else (0, 0, 1), 1.0, 0.0, 1, 0.022, 4, 9, oval=(0.12, 0.07), hint=(0, 1, 0)))
w.append(tube([V((0, 3.2, 0)), V((0, 3.0, 0)), V((0.10, 2.88, 0)), V((0.16, 3.0, 0))], [0.035, 0.035, 0.035, 0.02], 6))
finish("Tripod_Iron", merge(w), "iron", 40)
w = [cyl((0, -2.02, 0), (0, 0, 0), [(0, 0.0), (0.02, 0.35), (0.12, 0.70), (0.38, 0.92), (0.70, 0.94), (0.98, 0.78), (1.06, 0.74), (1.14, 0.86), (1.18, 0.84), (1.10, 0.68), (0.9, 0.72), (0.86, 0.0)], 22)]
w.append(tube([V((math.cos(a) * 0.80, -0.92 + math.sin(a) * 0.92, 0)) for a in [k / 14 * math.pi for k in range(15)]], [0.035] * 15, 6))
finish("Pot_Iron", merge(w), "iron", 45)

# ----------------------------------------------------------------------------------------------------------------------
# far away
# ----------------------------------------------------------------------------------------------------------------------
random.seed(99)


def crag(x, z):
    """the rock the castle stands on: steep to the left, falling in shelves to the right"""
    q = V((x * 0.012, z * 0.02, 3.0))
    d = max(0, 1 - ((x + 10) / 175) ** 2) ** 1.3 * max(0, 1 - (z / 70) ** 2) ** 0.7
    y = 66 * d
    shelf = max(0, 1 - ((x - 110) / 90) ** 2) * 26 * max(0, 1 - (z / 60) ** 2)
    y = max(y, shelf)
    y *= 1 + noise.noise(q * 3) * 0.22 + noise.noise(q * 9) * 0.10
    y += noise.noise(q * 24) * 2.6 * min(1, d * 3)
    return y - 4


FARW = []
FARW.append(grid_surface(lambda u, v: V(((u - 0.5) * 400, crag((u - 0.5) * 400, (v - 0.5) * 140), (v - 0.5) * 140)), 90, 26))


def tower(x, z, r, h, cap, seg=10, broken=0.0):
    y0 = crag(x, z) - 8
    top = y0 + 8 + h
    prof = [(0, r * 1.12), (12, r), (h + 6, r * 0.96), (h + 7.2, r * 1.22), (h + 11.5, r * 1.22), (h + 11.5, r * 0.98), (h + 9, r * 0.95)]
    bm = cyl((x, y0, z), (x, y0 + 200, z), prof, seg)
    FARW.append(bm)
    for k in range(seg // 2):                                                  # merlons
        a = (k + 0.5) / (seg // 2) * math.tau
        if uni(0, 1) > broken:
            FARW.append(box((x + math.cos(a) * r * 1.10, y0 + h + 12.8, z + math.sin(a) * r * 1.10), (r * 0.42, 3.4, r * 0.42)))
    if cap:
        FARW.append(cyl((x, y0 + h + 9.5, z), (x, y0 + 300, z), [(0, r * 1.02), (cap * 0.5, r * 0.52), (cap, 0.15)], seg))
        FARW.append(cyl((x, y0 + h + 9.5 + cap, z), (x, y0 + 400, z), [(-1, 0.25), (5, 0.12)], 4))


def wall(x0, z0, x1, z1, h):
    n = max(2, int(math.hypot(x1 - x0, z1 - z0) / 7))
    a, b = V((x0, 0, z0)), V((x1, 0, z1))
    top = min(crag(x0, z0), crag(x1, z1)) + h
    d = (b - a).normalized()
    FARW.append(timber(a + V((0, top - 22, 0)), b + V((0, top - 22, 0)), 5, 46, bev=0.3, n=2, worn=0))
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        if uni(0, 1) > 0.18:
            FARW.append(timber(V((p.x, top + 2.2, p.z)) - d * 1.8, V((p.x, top + 2.2, p.z)) + d * 1.8, 3.6, 3.6, bev=0.2, n=1, worn=0))


ring = [(-96, 8), (-62, 34), (-14, 42), (38, 34), (74, 14), (112, 22)]
for (a, b) in zip(ring, ring[1:]):
    wall(a[0], a[1], b[0], b[1], 17)
for (x, z), (r, h, cap, br) in zip(ring, ((7.0, 30, 17, 0), (6.4, 25, 0, 0.5), (7.6, 30, 18, 0), (6.2, 24, 0, 0.6), (7.0, 28, 16, 0), (6.4, 22, 0, 0.4))):
    tower(x, z, r, h, cap, 10, br)
KY = crag(-10, 0)                                                                    # the keep, two great towers and a stair turret
FARW.append(timber((-32, KY + 22, 0), (16, KY + 22, 0), 30, 62, bev=0.8, n=1, worn=0))
FARW.append(prism([(-34, KY + 53), (18, KY + 53), (13, KY + 74), (-29, KY + 74)], -14, 14, 0.4))
tower(-37, -4, 9.0, 74, 27, 12)
tower(20, 4, 8.0, 58, 24, 12)
tower(-6, -16, 5.6, 92, 21, 10)
finish("Far_Castle", merge(FARW), "far", 30, smooth=False)
top = crag(-6, -16) + 74
print("WINDOWS", (-6 + 0.5, round(top, 1), -16 + 5.9), "keep", round(KY, 1))
for k in (1, 2):
    s = V((k * 31.7, k * 5.1, 0))

    def ridge(u, v, s=s, k=k):
        x, z = (u - 0.5) * 760, (v - 0.5) * 170
        e = max(0, 1 - (abs(u - 0.5) * 2) ** 3)
        y = (30 + 26 * noise.noise(V((x * 0.006, 1, 1)) + s) + 13 * noise.noise(V((x * 0.017, z * 0.01, 2)) + s) + 5 * noise.noise(V((x * 0.05, z * 0.05, 3)) + s)) * e * max(0, 1 - ((v - 0.5) * 2) ** 2) ** 0.8
        return V((x, y - 3, z))
    w = [grid_surface(ridge, 90, 14)]
    random.seed(k * 7)
    for i in range(210):                                                             # firs along the back of it
        u = uni(0.03, 0.97)
        v = 0.5 + uni(-0.16, 0.12)
        p = ridge(u, v)
        h = uni(6, 13) * (1.15 if noise.noise(V((u * 9, k, 0))) > 0 else 0.7)
        w.append(cyl((p.x, p.y - 1.5, p.z), (p.x + uni(-0.3, 0.3), p.y + 30, p.z), [(0, h * 0.20), (h * 0.35, h * 0.145), (h * 0.37, h * 0.17), (h * 0.68, h * 0.08), (h * 0.70, h * 0.10), (h, 0.06)], 5))
    finish("Far_Ridge_%d" % k, merge(w), "far", 30, smooth=False)

markers("Camp", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print("TRIS", " ".join(f"{k}:{v}" for k, v in tris.items()))
print("TRIS TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "camp.glb"), export_format="GLB", export_apply=True, export_animations=False)

photograph = sheets(OUT, ("Camp_M0", "Camp_MX", "Camp_MY"))


def show(name, *a, **k):
    if len(argv) < 2 or name in argv[1].split(","):
        photograph(name, *a, **k)


show("market", [("Well", (-6, 0, 1), 25), ("Stall", (5.5, 0, 1), -14)], (0.5, 6.5, -17), (0.5, 3.6, 1), lens=30)
show("signs", [("Bracket", (-5, 5, 0), 90), ("Board", (-5, 5, 0), 90), ("Mark_Anvil", (-5, 5, 0), 90), ("Bracket", (-1.8, 5, 0), 90), ("Board", (-1.8, 5, 0), 90), ("Mark_Mug", (-1.8, 5, 0), 90), ("Plate", (3.0, 4.6, 0), 0), ("Mark_3", (3.0, 4.6, 0), 0), ("Plate", (5.4, 4.6, 0), 0), ("Mark_4", (5.4, 4.6, 0), 0), ("Guide", (9.5, 0, 1), 20)], (1.6, 4.8, -12), (1.6, 4.2, 0), lens=30)
show("stable", [("Saddle", (-4, 0, 0), 60), ("Rail", (3, 0, 2), 10), ("LogSeat_1", (0.5, 0, -2.5), 20), ("Tripod", (6.8, 0, -1.5), 0), ("Pot", (6.95, 2.95, -1.5), 0)], (0.8, 4.5, -11.5), (0.8, 2.2, 0), lens=30)
show("far", [("Far_Castle", (0, 0, 0), 0), ("Far_Ridge_1", (-300, 0, 120), 0), ("Far_Ridge_2", (330, 0, 140), 0)], (0, 8, -430), (0, 60, 0), lens=36)
print("DONE", len(made))
