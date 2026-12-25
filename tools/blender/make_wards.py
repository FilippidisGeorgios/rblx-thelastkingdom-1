"""
make_wards.py - the churchyard, the siege engine and the yard's plain furniture (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_wards.py -- <out_dir>

What was still balls, boxes and cylinders (2026-12-25):

  GRAVES   Mound_1..3 earth heaped by a spade; Pit_1..2 an opened grave (a bank of thrown earth round a hole) + Pit_Dark its
           floor; WCross_1..3 two hewn boughs lashed with rope; Stone_1..6 headstones (origin: the ground under them, the
           carved face toward -Z, where the grave lies); Kerb; Board_1..2 split coffin boards; Spade; Shroud; Posy; Clod
  ENGINE   the counterweight engine of area 8, its origin the ground under its middle, +Z the way it throws. Moving pieces
           each stand at their own origin as the game turns them (Shared/Anim/EngineMotion): LongArm and ShortArm along Z,
           the end at -Z; Counter its middle; Drum its axle along X; Sling from the arm's finger along -Z; Shot
  YARD     Rack + Spear, Post (a lantern post: post, iron, stone), Wattle (one woven panel, 4.2 studs)

One unit is one stud, +Y up. Each object is one mesh with one material; tools/DressWards.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "wards_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(1225)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "earth": material("earth", srgb(86, 68, 52), 0, 1.0),
    "dark": material("dark", srgb(12, 9, 8), 0, 1.0),
    "wood": material("wood", srgb(122, 98, 74), 0, 0.8),
    "oak": material("oak", srgb(98, 74, 54), 0, 0.75),
    "iron": material("iron", srgb(70, 66, 62), 0.8, 0.55),
    "rope": material("rope", srgb(140, 116, 82), 0, 0.95),
    "stone": material("stone", srgb(128, 124, 118), 0, 0.9),
    "linen": material("linen", srgb(176, 166, 146), 0, 0.95),
    "leather": material("leather", srgb(72, 52, 38), 0, 0.8),
    "straw": material("straw", srgb(140, 116, 78), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
# ======================================================================================================================
# GRAVES
# ======================================================================================================================
for i, (h, sag) in enumerate(((1.15, 0.0), (0.95, 0.22), (1.35, 0.1)), 1):
    finish(f"Mound_{i}", each(merge([heap(3.0, 6.6, h, i, sag=sag)] + lumps(2.9, 6.3, 9, 0.10, 0.24) + onto(3.0, 6.6, h, 15))), "earth", 22)


def bank(iw, il, ow, ol, seed, nu=48):
    """thrown earth round a hole: down the inside to below the ground, up over a ragged crest, out to nothing"""
    s = V((seed * 5.3, seed * 9.1, seed))
    prof = [(0.0, -0.10, 0.0), (0.10, 0.22, 0.3), (0.26, 0.60, 0.8), (0.42, 0.78, 1.0), (0.60, 0.62, 1.0), (0.80, 0.26, 0.9), (0.95, 0.04, 0.6), (1.0, -0.30, 0.2)]

    def f(u, v):
        a = u * math.tau
        i = v * (len(prof) - 1)
        k = min(int(i), len(prof) - 2)
        fr = i - k
        t, y, rough = (prof[k][j] * (1 - fr) + prof[k + 1][j] * fr for j in range(3))
        ca, sa = math.cos(a), math.sin(a)
        p = 5.0
        kk = (abs(ca) ** p + abs(sa) ** p) ** (-1 / p)
        w, l = iw + (ow - iw) * t, il + (ol - il) * t
        x, z = ca * kk * w / 2, sa * kk * l / 2
        q = V((x, 0, z))
        big = 0.75 + noise.noise(q * 0.55 + s) * 0.85                                 # heaped where they stood to dig, thin elsewhere
        if y > 0:
            y = y * max(0.25, big) + (noise.noise(q * 2.2 + V((0, y * 3, 0)) + s) * 0.24 + noise.noise(q * 5.1 + s) * 0.18) * rough
        out = 1 + noise.noise(q * 0.9 + s) * 0.10 * t
        return V((x * out, y, z * out))
    return grid_surface(f, nu, (len(prof) - 1) * 1, closed_u=True, cap=False)


for i in (1, 2):
    finish(f"Pit_{i}", each(merge([bank(2.3, 5.5, 4.9, 8.2, i)] + lumps(4.7, 8.0, 12, 0.10, 0.27) + lumps(3.6, 6.9, 12, 0.14, 0.30, 0.45))), "earth", 22)
finish("Pit_Dark", grid_surface(lambda u, v: V(((u - 0.5) * 2.9, 0.05 + 0.02 * math.sin(u * 9) * math.sin(v * 13), (0.5 - v) * 6.0)), 6, 10), "dark", 60)
finish("Clod", rock((0, 0.18, 0), 0.42, (1, 0.72, 1.1), 1, 0.6), "earth", 50)

for i, (tall, arm, at, twist) in enumerate(((3.55, 1.75, 2.55, 0.03), (3.15, 1.60, 2.25, -0.06), (3.80, 1.95, 2.75, 0.05)), 1):
    top = 0.10 * (1 if i % 2 else -1)
    w = [timber((0, -0.55, 0), (top, tall, 0), 0.34, 0.26, 0.25, 0.21, up=(0, 0, 1), bev=0.055, n=9, worn=0.035),
         timber((-arm / 2, at - twist * 4, -0.20), (arm / 2, at + twist * 4, -0.20), 0.28, 0.20, 0.23, 0.18, up=(0, 0, 1), bev=0.05, n=6, worn=0.03)]
    finish(f"WCross_{i}_Wood", each(merge(w)), "wood", 34)
    mid = V((top * at / tall, at, -0.10))
    r = []
    for s in (-1, 1):
        ax = V((s, 1, 0)).normalized()                                                # two crossed lashings, the way a hurried hand ties them
        r.append(coil(mid, ax, 0.27, 0.20, 3, 0.036, 5, 12, (1.0, 0.98), hint=(0, 0, 1)))
    e = mid + V((0.16, -0.18, -0.24))
    r.append(tube([mid + V((0.05, -0.05, -0.27)), e, e + V((0.05, -0.22, 0.02)), e + V((0.02, -0.40, 0.05))], [0.034, 0.034, 0.03, 0.04], 5))
    finish(f"WCross_{i}_Rope", each(merge(r)), "rope", 60)


def arc(cx, cy, r, a0, a1, n):
    return [(cx + math.cos(math.radians(a0 + (a1 - a0) * k / n)) * r, cy + math.sin(math.radians(a0 + (a1 - a0) * k / n)) * r) for k in range(n + 1)]


def bar(x0, y0, x1, y1, z=-0.27, d=0.07):
    return prism([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z, z + d, 0.02, 0.008)


def ring2(cx, cy, r0, r1, z=-0.27, d=0.07, n=22):
    def f(u, v):
        a = u * math.tau
        prof = ((r0, d), (r0 + 0.02, 0), (r1 - 0.02, 0), (r1, d))[int(round(v * 3))]
        return V((cx + math.cos(a) * prof[0], cy + math.sin(a) * prof[0], z + prof[1]))
    return grid_surface(f, n, 3, closed_u=True, cap=False)


def stone_1():                                                                        # a round head, a cross in a ring
    w = 1.05
    o = [(-w, -0.9), (w, -0.9), (w, 1.75)] + arc(0, 1.75, w, 0, 180, 12) + [(-w, 1.75)]
    return [prism(o, -0.22, 0.24, 0.06, 0.018), ring2(0, 1.72, 0.60, 0.76), bar(-0.10, 1.10, 0.10, 2.34), bar(-0.62, 1.62, 0.62, 1.82),
            bar(-0.72, 0.62, 0.72, 0.70, -0.25, 0.05), bar(-0.72, 0.40, 0.60, 0.47, -0.25, 0.05)]


def stone_2():                                                                        # a pointed head with a rolled border: someone's wife
    w = 0.98
    a = arc(-0.62, 1.70, 1.60, 0, 52, 7)
    b = arc(0.62, 1.70, 1.60, 128, 180, 7)
    o = [(-w, -0.9), (w, -0.9)] + a + b
    k = 0.80
    pts = [V((x * k, 0.42 + (y - 0.42) * k + 0.10, -0.24)) for x, y in [(w, 0.35)] + a + b + [(-w, 0.35)]]
    return [prism(o, -0.22, 0.24, 0.06, 0.012), tube(pts, [0.055] * len(pts), 6), bar(-0.08, 0.72, 0.08, 2.05), bar(-0.40, 1.50, 0.40, 1.66)]


def stone_3():                                                                        # square shoulders, a sword laid on it: a soldier
    w = 1.15
    o = [(-w, -0.9), (w, -0.9), (w, 2.05), (w - 0.28, 2.10), (w - 0.34, 2.32)] + arc(0, 2.05, 0.86, 22, 158, 8) + [(-w + 0.34, 2.32), (-w + 0.28, 2.10), (-w, 2.05)]
    return [prism(o, -0.24, 0.26, 0.06, 0.015),
            prism([(-0.10, 1.72), (-0.09, 0.62), (0, 0.38), (0.09, 0.62), (0.10, 1.72)], -0.31, -0.22, 0.025),
            bar(-0.46, 1.72, 0.46, 1.86, -0.32, 0.10), bar(-0.055, 1.86, 0.055, 2.28, -0.31, 0.08), rock((0, 2.36, -0.25), 0.11, (1, 1, 0.6), 1, 0.05)]


def stone_4():                                                                        # a cross with a ring, on a foot
    p = [timber((0, -0.8, 0), (0, 3.55, 0), 0.62, 0.40, 0.46, 0.34, up=(0, 0, 1), bev=0.07, n=9, worn=0.02),
         timber((-1.05, 2.45, 0), (1.05, 2.45, 0), 0.46, 0.33, up=(0, 0, 1), bev=0.07, n=6, worn=0.02),
         prism([(-0.72, -0.8), (0.72, -0.8), (0.66, 0.30), (0.46, 0.44), (-0.46, 0.44), (-0.66, 0.30)], -0.36, 0.36, 0.05, 0.012)]

    def f(u, v):
        a = u * math.tau
        q = (((0.62, -0.11), (0.80, -0.11), (0.80, 0.11), (0.62, 0.11)))[int(round(v * 4)) % 4]
        return V((math.cos(a) * q[0], 2.45 + math.sin(a) * q[0], q[1]))
    p.append(grid_surface(f, 26, 4, closed_u=True, cap=False))
    p.append(rock((0, 2.45, -0.18), 0.17, (1, 1, 0.55), 1, 0.05))
    return p


def stone_5():                                                                        # its head broken off
    w = 1.05
    o = [(-w, -0.9), (w, -0.9), (w, 1.02), (0.74, 1.20), (0.52, 1.08), (0.20, 1.42), (-0.05, 1.36), (-0.34, 1.74), (-0.60, 1.66), (-w, 1.92)]
    return [prism(o, -0.22, 0.24, 0.05, 0.02), bar(-0.10, 0.30, 0.10, 1.10), bar(-0.62, 0.30, 0.62, 0.38, -0.25, 0.05)]


def stone_6():                                                                        # the head of it, lying by (flat on the ground: its back at y 0)
    w = 1.05
    o = [(w, -0.55), (0.74, -0.38), (0.52, -0.50), (0.20, -0.16), (-0.05, -0.22), (-0.34, 0.16), (-0.60, 0.08), (-w, 0.30), (-w, 0.42)] + list(reversed(arc(0, 0.42, w, 0, 180, 12)))
    b = merge([prism(o, -0.22, 0.24, 0.05, 0.015), ring2(0, 0.40, 0.60, 0.76), bar(-0.62, 0.30, 0.62, 0.50), bar(-0.10, 0.0, 0.10, 1.02)])
    return [transform(b, lambda p: V((p.x, 0.24 - p.z, p.y)))]


for i, f in enumerate((stone_1, stone_2, stone_3, stone_4, stone_5, stone_6), 1):
    st = V((i * 7.3, i * 3.1, 0))
    b = each(merge(f()))
    transform(b, lambda p: p + V((noise.noise(p * 1.7 + st), noise.noise(p * 1.7 + st + V((9, 9, 9))), noise.noise(p * 1.1 + st + V((5, 1, 7))) * 0.7)) * 0.075)
    finish(f"Stone_{i}", b, "stone", 34)
finish("Kerb", each(merge([timber((0, 0.05, -3.4), (0, 0.05, -1.05), 0.48, 0.72, bev=0.06, n=3), timber((0.02, 0.02, -1.0), (0, 0.06, 1.25), 0.46, 0.70, bev=0.06, n=3),
                           timber((-0.01, 0.04, 1.30), (0, 0.0, 3.4), 0.48, 0.72, bev=0.06, n=3)])), "stone", 34)


def splinter(l, w, t, seed):
    """a board broken across: a run of long teeth at one end, a nail or two"""
    random.seed(seed)
    n = 9
    pts = [(-w / 2, -l / 2), (w / 2, -l / 2)]
    for k in range(n + 1):
        x = w / 2 - w * k / n
        pts.append((x, l / 2 - (random.uniform(0.0, 0.18) if k % 2 else random.uniform(0.35, 0.95))))
    b = prism(pts, -t / 2, t / 2, 0.018, 0.0)
    return transform(b, lambda p: V((p.x, p.z + noise.noise(V((p.x * 2, p.y, seed))) * 0.03, p.y)))


finish("Board_1", splinter(3.4, 0.92, 0.17, 4), "wood", 34)
finish("Board_2", splinter(2.6, 0.86, 0.17, 9), "wood", 34)
random.seed(1301)

# a spade of its day: one piece of ash, the wooden blade shod with an iron edge. Origin: where the edge meets the ground
face = [(-0.52, 0.42), (0.52, 0.42), (0.56, 1.45), (0.30, 1.72), (0.13, 1.86), (-0.13, 1.86), (-0.30, 1.72), (-0.56, 1.45)]
finish("Spade_Wood", each(merge([prism(face, -0.055, 0.055, 0.02), cyl((0, 1.7, 0), (0, 5.4, 0), [(0, 0.11), (0.4, 0.10), (2.0, 0.092), (3.55, 0.088)], 9),
                                 cyl((-0.48, 5.28, 0), (0.48, 5.28, 0), [(0, 0.07), (0.05, 0.095), (0.48, 0.105), (0.91, 0.095), (0.96, 0.07)], 9)])), "wood", 40)
shoe = [(-0.60, 0.92), (-0.60, 0.22), (-0.42, 0.04), (0, -0.04), (0.42, 0.04), (0.60, 0.22), (0.60, 0.92), (0.47, 0.92), (0.44, 0.52), (-0.44, 0.52), (-0.47, 0.92)]
finish("Spade_Iron", prism(shoe, -0.085, 0.085, 0.03, 0.006), "iron", 40)

# --- a body sewn in its sheet: along X, the head at +X, lying on y = 0
BODY = [(-2.95, 0.10, 0.12), (-2.80, 0.30, 0.42), (-2.45, 0.33, 0.52), (-1.9, 0.27, 0.36), (-1.0, 0.33, 0.44), (-0.2, 0.42, 0.62), (0.4, 0.43, 0.63),
        (1.1, 0.50, 0.80), (1.65, 0.46, 0.80), (1.95, 0.32, 0.42), (2.2, 0.34, 0.38), (2.55, 0.36, 0.38), (2.82, 0.22, 0.24), (2.98, 0.12, 0.13), (3.15, 0.18, 0.22)]
CORDS = (-2.62, -1.55, -0.15, 1.05, 1.93, 2.95)


def wrap(a, x, out=0.0):
    for (x0, h0, w0), (x1, h1, w1) in zip(BODY, BODY[1:]):
        if x <= x1:
            t = max(0, min(1, (x - x0) / (x1 - x0)))
            t = t * t * (3 - 2 * t)
            h, w = h0 + (h1 - h0) * t, w0 + (w1 - w0) * t
            break
    for c in CORDS:
        g = math.exp(-((x - c) / 0.11) ** 2)
        h, w = h * (1 - 0.13 * g), w * (1 - 0.13 * g)
    q = V((x * 1.3, math.sin(a) * 1.6, math.cos(a) * 1.6))
    fold = 0.030 * math.sin(a * 5 + x * 5.5 + noise.noise(q) * 4) + 0.045 * noise.noise(q * 1.8)
    y = math.sin(a) * (h + fold + out)
    y = max(y, -h * 0.72)                                                             # it lies: flat underneath
    return V((x, y + h * 0.72, math.cos(a) * (w + fold + out)))


finish("Shroud_Linen", grid_surface(lambda u, v: wrap(u * math.tau, -2.95 + 6.10 * v), 22, 60, closed_u=True, cap=True), "linen", 60)
c = []
for x in CORDS:
    for d in (-0.035, 0.035):
        c.append(tube([wrap(k / 18 * math.tau, x + d, 0.022) for k in range(19)], [0.036] * 19, 5, cap=False))
finish("Shroud_Cord", merge(c), "rope", 60)

p = []
for k in range(15):
    a = random.uniform(-0.42, 0.42)
    L = random.uniform(0.85, 1.25)
    lift = random.uniform(0.02, 0.16)
    e = V((math.cos(a) * L, 0.05 + lift, math.sin(a) * L))
    p.append(tube([V((-0.18, 0.05, -math.sin(a) * 0.16)), V((0.1, 0.06, 0)), e * 0.6 + V((0, 0.05, 0)), e], [0.012, 0.014, 0.012, 0.010], 3))
    p.append(rock(e, random.uniform(0.045, 0.085), (1.2, 0.8, 1), 1, 0.5))
p.append(coil((0.08, 0.06, 0), (1, 0, 0), 0.075, 0.07, 3, 0.017, 4, 10))
finish("Posy", merge(p), "straw", 60)

# ======================================================================================================================
# THE ENGINE. Pivot (the axle) at y 8.6, z 0.6.
# ======================================================================================================================
PY, PZ, LONG, SHORT = 8.6, 0.6, 11.2, 4.4
DY, DZ = 3.0, -13.2                                                                   # the windlass' axle
wd, ir, rp = [], [], []
for s in (-1, 1):
    x = 2.4 * s
    wd.append(timber((x, 0.62, -15.4), (x, 0.62, 7.4), 0.95, 1.06, bev=0.07, n=14, worn=0.03))
    wd.append(timber((x, 1.05, PZ), (x, PY + 0.85, PZ), 1.0, 1.05, 0.86, 0.90, up=(1, 0, 0), bev=0.07, n=8, worn=0.02))
    wd.append(timber((x, 1.0, 5.9), (x, 7.7, PZ + 0.42), 0.66, 0.60, up=(1, 0, 0), bev=0.05, n=6))
    wd.append(timber((x, 1.0, -4.7), (x, 7.7, PZ - 0.42), 0.66, 0.60, up=(1, 0, 0), bev=0.05, n=6))
    wd.append(timber((5.5 * s, 0.75, PZ), (2.75 * s, 6.3, PZ), 0.60, 0.58, up=(0, 0, 1), bev=0.05, n=6))
    # the bearing: an iron saddle on the post's head, a strap over the axle
    ir.append(timber((x, PY - 0.55, PZ - 0.54), (x, PY + 0.10, PZ - 0.54), 0.30, 0.07, up=(0, 0, 1), bev=0.015, n=1, worn=0))
    pts = [V((x, PY - 0.75, PZ - 0.56)), V((x, PY + 0.05, PZ - 0.56))] + [V((x, PY + 0.35 + math.sin(a) * 0.56, PZ - math.cos(a) * 0.56)) for a in [k / 8 * math.pi for k in range(9)]] + [V((x, PY + 0.05, PZ + 0.56)), V((x, PY - 0.75, PZ + 0.56))]
    for q0, q1 in zip(pts, pts[1:]):
        ir.append(timber(q0, q1 + (q1 - q0).normalized() * 0.03, 0.34, 0.08, up=(q1 - q0).cross(V((1, 0, 0))), bev=0.015, n=1, worn=0))
    for dz in (-0.60, 0.60):
        ir += [peg((x, PY - 0.62, PZ + dz), (0, 0, 1 if dz > 0 else -1), 0.08, 0.07), peg((x, PY - 0.22, PZ + dz), (0, 0, 1 if dz > 0 else -1), 0.08, 0.07)]
    ir.append(cyl((x + 0.52 * s, PY, PZ), (x + 1.0 * s, PY, PZ), [(0, 0.52), (0.06, 0.55), (0.14, 0.55), (0.18, 0.40), (0.42, 0.36), (0.46, 0.28)], 14))
    # iron angles where the posts meet the rails, and pegs through every joint
    for dz in (-0.62, 0.62):
        ir.append(timber((x + 0.50 * s, 0.35, PZ + dz * 0.55), (x + 0.50 * s, 2.3, PZ + dz * 0.55), 0.24, 0.07, up=(1, 0, 0), bev=0.015, n=1, worn=0))
        for y in (0.6, 1.5, 2.05):
            ir.append(peg((x + 0.53 * s, y, PZ + dz * 0.55), (s, 0, 0), 0.07, 0.06))
    for (py, pz) in ((7.2, PZ + 0.62), (7.2, PZ - 0.62), (1.35, 5.55), (1.35, -4.3)):
        wd.append(peg((x + 0.33 * s, py, pz), (s, 0, 0), 0.10, 0.10))
        wd.append(peg((x - 0.33 * s, py, pz), (-s, 0, 0), 0.10, 0.10))
    # ropes round the heads of the struts
    rp.append(coil((x, 6.75, PZ), (0, 1, 0), 0.62, 0.62, 5, 0.075, 6, 16, (1.12, 1.32), hint=(1, 0, 0)))
    # the cheeks of the windlass
    wd.append(timber((x, 1.0, DZ), (x, DY + 0.95, DZ), 0.80, 1.15, 0.72, 1.0, up=(0, 0, 1), bev=0.06, n=5))
    wd.append(timber((x, 1.05, DZ + 2.6), (x, DY + 0.35, DZ + 0.48), 0.42, 0.42, up=(1, 0, 0), bev=0.04, n=4))
    wd.append(timber((x, 1.05, DZ - 1.9), (x, DY + 0.35, DZ - 0.48), 0.42, 0.42, up=(1, 0, 0), bev=0.04, n=4))
    ir += collar((x, DY + 0.68, DZ), 0.40, 0.55)
for z, half in ((-15.0, 3.3), (-10.9, 3.3), (-6.6, 3.5), (PZ, 5.9), (6.7, 3.5)):
    if z == PZ:                                                                       # the long sill that carries the buttresses goes under, in two halves: the weight falls between
        for s in (-1, 1):
            wd.append(timber((1.95 * s, 0.36, z), (half * s, 0.36, z), 0.95, 0.72, bev=0.06, n=4))
    else:
        wd.append(timber((-half, 0.40, z), (half, 0.40, z), 0.85, 0.80, bev=0.06, n=6))
        for s in (-1, 1):
            ir.append(peg((2.4 * s, 1.15, z), (0, 1, 0), 0.12, 0.09))
# the trough the stone slides back in
for x, w in ((-0.62, 0.58), (0, 0.60), (0.62, 0.58)):
    wd.append(timber((x, 0.98, -11.3), (x, 0.98, -2.3), w, 0.20, bev=0.03, n=8))
for s in (-1, 1):
    wd.append(timber((1.12 * s, 1.18, -11.3), (1.12 * s, 1.18, -2.3), 0.24, 0.62, bev=0.04, n=8))
# the pawl of the ratchet, on the right cheek
ir.append(timber((1.72, DY + 1.18, DZ + 1.35), (1.72, DY + 0.66, DZ + 0.56), 0.16, 0.20, up=(1, 0, 0), bev=0.03, n=2, worn=0))
ir.append(rod((1.60, DY + 1.16, DZ + 1.35), (2.40, DY + 1.16, DZ + 1.35), 0.08, 8))
wd.append(timber((2.40, 1.05, DZ + 1.35), (2.40, DY + 1.45, DZ + 1.35), 0.34, 0.34, up=(0, 0, 1), bev=0.04, n=4))
finish("Engine_Wood", each(merge(wd)), "oak", 34)
finish("Engine_Iron", each(merge(ir)), "iron", 40)
finish("Engine_Rope", each(merge(rp)), "rope", 60)
finish("Axle", each(merge([rod((-3.3, PY, PZ), (3.3, PY, PZ), 0.33, 16, 0.08)])), "iron", 40)

# --- the arms, along Z about their own middles; the far end at -Z
L = LONG / 2


def armw(z):                                                                          # from the axle (+L) to the finger (-L)
    t = (L - z) / LONG
    return 1.02 - 0.44 * t


a = []
secs = 12
for x in (-0.5, 0.5):                                                                 # two baulks side by side, strapped
    pts = []
    bm = bmesh.new()
    rows = []
    for i in range(secs + 1):
        z = L + 0.75 - (LONG + 0.72) * i / secs
        w = armw(min(z, L))
        h = w * 0.55
        o = 0.05
        x0, x1 = (-w * 0.46, -0.012) if x < 0 else (0.012, w * 0.46)
        bow = 0.16 * math.sin((L - z) / LONG * math.pi)                               # green wood set by the weight it carried
        prof = [(x0 + o, -h), (x1 - 0.02, -h), (x1, -h + 0.02), (x1, h - 0.02), (x1 - 0.02, h), (x0 + o, h), (x0, h - o), (x0, -h + o)] if x < 0 else \
               [(x0 + 0.02, -h), (x1 - o, -h), (x1, -h + o), (x1, h - o), (x1 - o, h), (x0 + 0.02, h), (x0, h - 0.02), (x0, -h + 0.02)]
        rows.append([bm.verts.new(B((px + noise.noise(V((px * 3, py * 3, z))) * 0.02, py - bow + noise.noise(V((px * 2, z, 4))) * 0.03, z))) for px, py in prof])
    for i in range(secs):
        for k in range(8):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 8], rows[i + 1][(k + 1) % 8], rows[i + 1][k]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    a.append(bm)
finish("LongArm_Wood", each(merge(a)), "oak", 34)
a = []
for z in (L - 1.2, L - 3.4, L - 5.6, L - 7.8, L - 9.9, -L + 0.35):
    w = armw(z)
    bow = 0.16 * math.sin((L - z) / LONG * math.pi)
    X, Y = w * 0.46 + 0.035, w * 0.55 + 0.035
    for p0, p1 in (((-X, -Y), (X, -Y)), ((X, -Y), (X, Y)), ((X, Y), (-X, Y)), ((-X, Y), (-X, -Y))):
        d = V((p1[0] - p0[0], p1[1] - p0[1], 0)).normalized() * 0.03
        a.append(timber(V((p0[0], p0[1] - bow, z)) - d, V((p1[0], p1[1] - bow, z)) + d, 0.34, 0.07, up=V((0, 0, 1)).cross(d.normalized()), bev=0.015, n=1, worn=0))
    a.append(peg((X + 0.02, -bow, z), (1, 0, 0), 0.075, 0.06))
    a.append(peg((-X - 0.02, -bow, z), (-1, 0, 0), 0.075, 0.06))
a.append(tube([V((0, 0, -L + 0.25)), V((0, 0.02, -L - 0.15)), V((0, 0.12, -L - 0.42)), V((0, 0.26, -L - 0.60))], [0.13, 0.115, 0.09, 0.06], 8))   # the finger the sling slips from
finish("LongArm_Iron", each(merge(a)), "iron", 40)
S = SHORT / 2
finish("ShortArm_Wood", each(merge([timber((0, 0, S + 0.5), (0, 0, -S - 0.25), 1.0, 1.14, 1.06, 1.20, bev=0.07, n=7, worn=0.02),
                                     timber((0, 0.70, S), (0, 0.66, -S + 0.5), 0.72, 0.28, bev=0.05, n=5)])), "oak", 34)
a = []
for z in (S - 0.5, 0.0, -S + 0.45):
    for p0, p1 in (((-0.56, -0.63), (0.56, -0.63)), ((0.56, -0.63), (0.56, 0.86)), ((0.56, 0.86), (-0.56, 0.86)), ((-0.56, 0.86), (-0.56, -0.63))):
        d = V((p1[0] - p0[0], p1[1] - p0[1], 0)).normalized()
        a.append(timber(V((p0[0], p0[1], z)) - d * 0.03, V((p1[0], p1[1], z)) + d * 0.03, 0.36, 0.07, up=V((0, 0, 1)).cross(d), bev=0.015, n=1, worn=0))
a.append(rod((-1.15, 0, -S), (1.15, 0, -S), 0.17, 12))
for s in (-1, 1):
    a.append(cyl((1.02 * s, 0, -S), (1.2 * s, 0, -S), [(0, 0.27), (0.05, 0.30), (0.14, 0.30), (0.18, 0.2)], 10))
finish("ShortArm_Iron", each(merge(a)), "iron", 40)

# --- the weight: a planked box on two straps, filled with stones. Its middle is 2.55 under the pin it hangs from (nearer, the arm cut through it when the engine was cocked).
w = []
for s in (-1, 1):
    for k in range(5):
        y = -1.18 + k * 0.52
        w.append(timber((-1.52, y, 1.28 * s), (1.52, y, 1.28 * s), 0.17, 0.50, bev=0.03, n=3, worn=0.012))
        w.append(timber((1.44 * s, y, -1.18), (1.44 * s, y, 1.18), 0.17, 0.50, bev=0.03, n=3, worn=0.012))
for k in range(5):
    w.append(timber((-1.08 + k * 0.54, -1.36, -1.3), (-1.08 + k * 0.54, -1.36, 1.3), 0.52, 0.16, bev=0.03, n=2, worn=0.01))
finish("Counter_Wood", each(merge(w)), "oak", 34)
a = []
for x in (-0.95, 0.95):
    for z in (-1.40, 1.40):
        a.append(timber((x, -1.48, z), (x, 1.30, z), 0.26, 0.07, up=(0, 0, 1), bev=0.015, n=1, worn=0))
        a.append(timber((x, 1.26, z), (x, 2.55, 0), 0.24, 0.10, up=(0, 0, 1), bev=0.02, n=1, worn=0))
        for y in (-0.92, 0.1, 1.05):
            a.append(peg((x, y, z * 1.02), (0, 0, 1 if z > 0 else -1), 0.075, 0.06))
    a.append(timber((x, -1.47, -1.42), (x, -1.47, 1.42), 0.26, 0.07, bev=0.015, n=1, worn=0))
    a.append(cyl((x - 0.10, 2.55, 0), (x + 0.10, 2.55, 0), [(0, 0.24), (0.03, 0.28), (0.17, 0.28), (0.20, 0.24)], 12))
finish("Counter_Iron", each(merge(a)), "iron", 40)
a = []
for _ in range(26):
    r = random.uniform(0.28, 0.50)
    x, z = random.uniform(-1.05, 1.05), random.uniform(-0.90, 0.90)
    y = 1.02 + (1 - (abs(x) / 1.3) ** 2 - (abs(z) / 1.1) ** 2) * 0.32 + random.uniform(-0.12, 0.06)
    a.append(rock((x, y, z), r, (1, 0.8, random.uniform(0.8, 1.2)), 1, 0.4))
a.append(timber((-1.34, 0.72, 0), (1.34, 0.72, 0), 2.36, 0.1, bev=0.01, n=1, worn=0))
finish("Counter_Stone", each(merge(a)), "stone", 30)

# --- the windlass' drum, along X
finish("Drum_Wood", each(merge([cyl((-3.6, 0, 0), (3.6, 0, 0), [(0, 0.40), (0.06, 0.46), (1.62, 0.46), (1.68, 0.74), (5.52, 0.74), (5.58, 0.46), (7.14, 0.46), (7.2, 0.40)], 18)]
                                + [cyl(V((3.12 * s, -math.sin(q) * 1.95, -math.cos(q) * 1.95)), V((3.12 * s, math.sin(q) * 1.95, math.cos(q) * 1.95)),
                                       [(0, 0.09), (0.05, 0.12), (1.2, 0.15), (2.7, 0.15), (3.85, 0.12), (3.9, 0.09)], 8) for s in (-1, 1) for q in (0.2, 0.2 + math.pi / 2)])), "oak", 40)
teeth = 14
o = []
for k in range(teeth):
    q = k / teeth * math.tau
    o += [(math.cos(q) * 0.80, math.sin(q) * 0.80), (math.cos(q + 0.05) * 1.06, math.sin(q + 0.05) * 1.06)]
g = prism(o, -0.11, 0.11, 0.015)
transform(g, lambda p: V((p.z + 1.72, p.y, p.x)))
finish("Drum_Iron", each(merge([g] + [cyl((x - 0.1, 0, 0), (x + 0.1, 0, 0), [(0, 0.76), (0.02, 0.79), (0.18, 0.79), (0.2, 0.76)], 18) for x in (-1.78, 1.45)]
                               + [cyl((3.42 * s, 0, 0), (3.62 * s, 0, 0), [(0, 0.48), (0.02, 0.50), (0.16, 0.50), (0.2, 0.42)], 14) for s in (-1, 1)])), "iron", 40)
finish("Drum_Rope", merge([coil((-0.1, 0, 0), (1, 0, 0), 0.82, 2.3, 13, 0.088, 6, 18)]), "rope", 60)

# --- the sling: two cords from the finger (0,0,0) to a leather pouch 4.4 away toward -Z
r = []
for s in (-1, 1):
    r.append(tube([V((0.02 * s, 0, 0.05)), V((0.10 * s, -0.04, -1.2)), V((0.34 * s, -0.10, -2.5)), V((0.80 * s, -0.22, -3.60)), V((0.97 * s, -0.46, -4.25))], [0.055] * 5, 6))
r.append(coil((0, 0, 0.0), (1, 0, 0), 0.17, 0.12, 2, 0.05, 5, 12))
finish("Sling_Rope", each(merge(r)), "rope", 60)


def pouch(u, v):
    """a cap of leather the stone sits in: part of a ball a little larger than the stone"""
    x = (u - 0.5) * 2.04 * (1 - 0.16 * ((v - 0.5) * 2) ** 2)
    z = (v - 0.5) * 1.70 * (1 - 0.26 * ((u - 0.5) * 2) ** 2)
    return V((x, 0.08 - math.sqrt(max(1.19 ** 2 - x * x - z * z, 0.04)), -4.55 + z))


finish("Sling_Leather", thicken(grid_surface(pouch, 16, 12), -0.06), "leather", 60)
st = rock((0, 0, 0), 1.06, (1, 0.97, 1.02), 3, 0.10)
finish("Shot", st, "stone", 26)

# ======================================================================================================================
# THE YARD'S PLAIN FURNITURE
# ======================================================================================================================
# a rack for spears: 5.8 wide, the notched bar at y 4.0, the trough at the foot 0.6 in front (toward -Z)
w = []
for s in (-1, 1):
    w.append(timber((2.6 * s, 0, 0), (2.6 * s, 5.1, 0), 0.46, 0.46, 0.40, 0.40, up=(0, 0, 1), bev=0.05, n=5))
    w.append(timber((2.6 * s, 0.17, -1.35), (2.6 * s, 0.17, 1.0), 0.50, 0.34, bev=0.05, n=3))
    w.append(timber((2.6 * s, 0.34, 0.95), (2.6 * s, 2.2, 0.16), 0.30, 0.26, up=(1, 0, 0), bev=0.03, n=3))
    w.append(peg((2.6 * s, 4.02, -0.22), (0, 0, -1), 0.08, 0.16))
    w.append(cyl((2.6 * s, 5.08, 0), (2.6 * s, 5.4, 0), [(0, 0.20), (0.07, 0.25), (0.20, 0.23), (0.30, 0.08)], 8))
w.append(timber((-2.9, 4.02, 0.02), (2.9, 4.02, 0.02), 0.36, 0.42, bev=0.05, n=8))
w.append(timber((-2.55, 0.42, -0.95), (2.55, 0.42, -0.95), 0.16, 0.44, bev=0.03, n=6))
w.append(timber((-2.55, 0.42, -0.35), (2.55, 0.42, -0.35), 0.16, 0.44, bev=0.03, n=6))
w.append(timber((-2.55, 0.26, -0.65), (2.55, 0.26, -0.65), 0.52, 0.14, bev=0.03, n=6))
for k in range(7):                                                                    # the pegs the shafts stand between
    x = -1.95 + k * 0.65
    w.append(cyl((x, 4.06, -0.10), (x, 4.12, -0.62), [(0, 0.075), (0.42, 0.065), (0.50, 0.045)], 7))
finish("Rack_Wood", each(merge(w)), "oak", 36)
# a spear standing on its butt: origin the butt, along +Y
finish("Spear_Wood", cyl((0, 0.12, 0), (0, 8.1, 0), [(0, 0.075), (0.3, 0.095), (3.5, 0.10), (7.0, 0.085), (7.95, 0.075)], 8), "wood", 50)
b = blade(0.0, 1.35, lambda u: 0.245 * max(0.0, math.sin((0.2 + 0.8 * u) * math.pi)) ** 0.8, lambda u: 0.052 * (1 - u) ** 0.5 + 0.004, None, 14)
transform(b, lambda p: V((p.y, p.x + 8.35, p.z)))
finish("Spear_Iron", each(merge([b, cyl((0, 7.72, 0), (0, 8.55, 0), [(0, 0.105), (0.05, 0.112), (0.6, 0.085), (0.83, 0.05)], 8), cyl((0, 0, 0), (0, 0.42, 0), [(0, 0.02), (0.1, 0.07), (0.14, 0.10), (0.42, 0.105)], 8)])), "iron", 40)

# a lantern post: 9.5 tall, its arm to +X at 9.0, the chain's lowest link at (2.3, 7.65). Origin the ground under the post
w = [timber((0, 0.3, 0), (0, 9.5, 0), 0.68, 0.68, 0.54, 0.54, up=(0, 0, 1), bev=0.12, n=9, worn=0.02),
     timber((-0.55, 9.0, 0), (2.55, 9.06, 0), 0.32, 0.38, 0.26, 0.28, bev=0.05, n=6)]
pts = [V((0.18, 7.1, 0)), V((0.55, 7.75, 0)), V((1.05, 8.35, 0)), V((1.62, 8.86, 0))]  # a grown knee, not a sawn stick
for q0, q1 in zip(pts, pts[1:]):
    w.append(timber(q0, q1 + (q1 - q0).normalized() * 0.08, 0.24, 0.27, up=(0, 0, 1), bev=0.04, n=2, worn=0.01))
w.append(cyl((0, 9.45, 0), (0, 9.85, 0), [(0, 0.38), (0.08, 0.40), (0.16, 0.30), (0.38, 0.04)], 4, math.pi / 4))
w += [peg((0, 9.0, -0.27), (0, 0, -1), 0.07, 0.09), peg((0, 7.35, -0.30), (0, 0, -1), 0.07, 0.09)]
finish("Post_Wood", each(merge(w)), "oak", 34)
a = [tube([V((2.3, 9.25, 0)), V((2.3, 8.82, 0)), V((2.30, 8.62, 0)), V((2.38, 8.53, 0)), V((2.46, 8.60, 0))], [0.045] * 5, 6), cyl((2.3, 9.2, 0), (2.3, 9.3, 0), [(0, 0.12), (0.08, 0.12), (0.1, 0.06)], 8)]
for k in range(5):
    y = 8.46 - k * 0.185
    turn = math.pi / 2 * (k % 2)
    ring = []
    for q in range(11):
        t = q / 10 * math.tau
        ring.append(V((2.33 + math.cos(t) * 0.075 * math.cos(turn), y + math.sin(t) * 0.125, math.cos(t) * 0.075 * math.sin(turn))))
    a.append(tube(ring, [0.026] * 11, 5, cap=False))
a += collar((0, 0.98, 0), 0.355, 0.355, 0.22) + collar((0, 8.62, 0), 0.30, 0.30, 0.16)
finish("Post_Iron", merge(a), "iron", 50)
finish("Post_Stone", each(merge([prism([(math.cos(q) * 0.92, math.sin(q) * 0.92) for q in [math.pi / 8 + k * math.pi / 4 for k in range(8)]], -0.55, 0.55, 0.10, 0.03)])), "stone", 34)
ob = made[-1]                                                                         # lie the foot down: its axis up
for v in ob.data.vertices:
    p = R(v.co)
    v.co = B((p.x, 0.05 - p.z, p.y))
bm = bmesh.new()
bm.from_mesh(ob.data)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
if bm.calc_volume(signed=True) < 0:
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
bm.to_mesh(ob.data)
bm.free()

# one woven panel: 4.2 wide (X), 3.3 tall, sails every 1.05, withies in and out of them. Panels stand edge to edge.
w = []
for k in range(4):
    x = -1.575 + k * 1.05
    top = 3.25 + random.uniform(-0.10, 0.16)
    w.append(cyl((x, -0.3, 0), (x + random.uniform(-0.05, 0.05), top, random.uniform(-0.04, 0.04)), [(0, 0.085), (1.5, 0.085), (3.35, 0.070), (top + 0.28, 0.050)], 7))
rows = 15
for i in range(rows):
    y = 0.16 + i * 0.198 + random.uniform(-0.02, 0.02)
    side = 1 if i % 2 else -1
    r = random.uniform(0.066, 0.082)
    pts = []
    n = 16
    for k in range(n + 1):
        x = -2.1 + 4.2 * k / n
        z = side * 0.125 * math.sin((x + 1.575 + 0.525) / 1.05 * math.pi)
        edge = min(1.0, (2.1 - abs(x)) / 0.35)                                        # the ends keep one height, so the next panel meets them
        pts.append(V((x, y + noise.noise(V((x * 0.9, i * 3.7, 2))) * 0.06 * edge, z)))
    w.append(tube(pts, [r] * (n + 1), 5, cap=True))
finish("Wattle", merge(w), "wood", 60)

markers("Wards", M["marker"])

total = 0
for ob in made:
    ob.data.calc_loop_triangles()
    t = len(ob.data.loop_triangles)
    total += t
    d = ob.dimensions
    print("%-15s tris %5d  size %.2f %.2f %.2f" % (ob.name, t, d.x, d.z, d.y))
print("TOTAL", total)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "wards.glb"), export_format="GLB", export_apply=True, export_animations=False)

# ----------------------------------------------------------------------------------------------------------------------
# the sheets
# ----------------------------------------------------------------------------------------------------------------------
show = sheets(OUT, ("Wards_M0", "Wards_MX", "Wards_MY"))
show("graves", [("Stone_1", (-9, 0, 3), 0), ("Stone_2", (-6, 0, 3), 0), ("Stone_3", (-3, 0, 3), 0), ("Stone_4", (0, 0, 3), 0), ("Stone_5", (3, 0, 3), 0), ("Stone_6", (3.4, 0, 0.8), 25),
                ("WCross_1", (6, 0, 3), 0), ("WCross_2", (8, 0, 3), 0), ("WCross_3", (10, 0, 3), 0), ("Mound_1", (6, 0, -1), 0), ("Mound_2", (-9, 0, -1), 0), ("Mound_3", (10, 0, -1), 0),
                ("Pit_1", (-3.5, 0, -2.2), 0), ("Pit_Dark", (-3.5, 0, -2.2), 0), ("Spade", (1.6, 0.0, -2), 20), ("Shroud", (1.5, 0, -5), 8), ("Posy", (6, 1.2, -1), 30),
                ("Board_1", (-6.8, 0.3, -4.5), 30), ("Board_2", (3.2, 0.1, -2.8), 70), ("Kerb", (-11.6, 0, -1), 0), ("Clod", (0.4, 0, -0.4), 0)], (1, 9.5, -17), (0.3, 0.6, 0.3), lens=26)
def along(direction, right=1):
    """a piece built along -Z, turned to look along `direction` (Roblox axes)"""
    d = V(direction).normalized()
    x = V((right, 0, 0))
    z = -d
    y = z.cross(x).normalized()
    # Blender basis: X -> x, Y -> -z, Z -> y
    m = Matrix((B(x), -B(z), B(y))).transposed().to_4x4()
    return m


for tag, phi in (("cocked", 215), ("rest", 80)):
    q = math.radians(phi)
    u = V((0, math.sin(q), math.cos(q)))
    P = V((0, PY, PZ))
    tip = P + u * LONG
    se = P - u * SHORT
    sl = V((0, 0.03, 1)) if tag == "cocked" else V((0, -1, 0.05))
    show("engine_" + tag, [("Engine", (0, 0, 0), 0), ("Axle", (0, 0, 0), 0), ("LongArm", P + u * LONG / 2, along(u)), ("ShortArm", P - u * SHORT / 2, along(-u)),
                           ("Counter", se + V((0, -2.55, 0)), 0), ("Drum", (0, DY, DZ), 0), ("Sling", tip, along(sl, -1 if tag == "cocked" else 1)), ("Shot", tip + sl.normalized() * 4.55 + V((0, 0.10 if tag == "cocked" else 60, 0)), 0),
                           ("Shot", (5.6, 1.0, -7), 40), ("Shot", (7.8, 1.0, -6.4), 90)], (20, 10, -21) if tag == "cocked" else (-22, 11, -21), (0, 8.2 if tag == "rest" else 5.0, -4), lens=26)
show("yard", [("Rack", (-6, 0, 0), 0), ("Spear", (-6.9, 0.36, -0.65), 0), ("Spear", (-5.6, 0.36, -0.65), 0), ("Spear", (-4.4, 0.36, -0.65), 0), ("Post", (0, 0, 0), 0),
              ("Wattle", (6.1, 0, 0), 0), ("Wattle", (10.3, 0, 0), 0)], (3, 6.5, -19), (2.2, 4.3, 0), lens=26)
print("DONE", len(made))
