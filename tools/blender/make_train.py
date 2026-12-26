"""
make_train.py - the train of the lobby as a medieval thing (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_train.py -- <out_dir>

The developer, 2026-12-26: "make the train much more beautiful, more beautiful and medieval".

What a kingdom without factories would have built: coopers, wheelwrights, smiths and a bell-founder.

  Engine_*   the boiler is a great cask of oak staves in iron hoops; the chimney a small castle tower with a parapet and lit slits;
             the wheels are cart wheels, spoked in oak and shod in iron; before it goes a wedge like a portcullis with a ram; the
             driver stands in a timbered house with a steep shingle roof; behind him split logs. A bell, a bronze dome, a lantern.
  Wagon_*    an oak wagon on four spoked wheels, open to the platform (+Z), planked on the far side and at the ends, with bent
             hoops over it and a linen cover, its edge a bordeaux valance

One unit is one stud, +Y up, +X is where the engine goes, y = 0 is the top of the rails, z = 0 their middle. One object, one
material; tools/BuildLobbyTrain.luau gives them the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "train_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(1226)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "oak": material("oak", srgb(104, 80, 58), 0, 0.78),
    "post": material("post", srgb(112, 88, 64), 0, 0.78),
    "stave": material("stave", srgb(82, 58, 42), 0, 0.6),
    "board": material("board", srgb(96, 76, 58), 0, 0.82),
    "iron": material("iron", srgb(66, 62, 60), 0.85, 0.5),
    "bronze": material("bronze", srgb(150, 110, 60), 0.9, 0.38),
    "shingle": material("shingle", srgb(70, 60, 54), 0, 0.85),
    "cloth": material("cloth", srgb(88, 26, 32), 0, 0.9),
    "trim": material("trim", srgb(160, 122, 66), 0, 0.8),
    "linen": material("linen", srgb(168, 152, 124), 0, 0.92),
    "bark": material("bark", srgb(80, 64, 52), 0, 0.95),
    "cut": material("cut", srgb(170, 132, 88), 0, 0.85),
    "glow": material("glow", srgb(255, 170, 80), 0, 1),
    "dark": material("dark", srgb(16, 15, 15), 0, 1),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
g = next(n for n in M["glow"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
g.inputs["Emission Color"].default_value = (*srgb(255, 160, 70), 1)
g.inputs["Emission Strength"].default_value = 4
sin, cos, tau, pi = math.sin, math.cos, math.tau, math.pi


# --- more tools ----------------------------------------------------------------------------------------------------------
def rows_to(rows, close_ring=True, caps=True):
    """rings of points (Roblox axes) skinned one to the next"""
    bm = bmesh.new()
    vs = [[bm.verts.new(B(p)) for p in r] for r in rows]
    n = len(rows[0])
    for i in range(len(vs) - 1):
        for k in range(n if close_ring else n - 1):
            bm.faces.new((vs[i][k], vs[i][(k + 1) % n], vs[i + 1][(k + 1) % n], vs[i + 1][k]))
    if caps and close_ring:
        bm.faces.new(list(reversed(vs[0])))
        bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def bent(points, w, h, side=(1, 0, 0), bev=0.03):
    """a bent timber or bar through the points: `w` along `side`, `h` across the bend"""
    pts = [V(p) for p in points]
    s = V(side).normalized()
    rows = []
    for i, p in enumerate(pts):
        d = ((pts[min(i + 1, len(pts) - 1)]) - pts[max(i - 1, 0)]).normalized()
        u = d.cross(s).normalized()
        a, b, c = w / 2, h / 2, min(bev, w * 0.3, h * 0.3)
        rows.append([p + s * x + u * y for x, y in ((-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c))])
    return rows_to(rows)


def stud(at, d, r=0.085, h=0.07):
    """a smith's nail head"""
    return cyl(V(at) - V(d).normalized() * 0.02, V(at) + V(d), [(0, r), (0.02 + h * 0.55, r * 0.86), (0.02 + h, r * 0.3)], 6)


def round_x(x, cy, cz, r, t, seg=40, side=6):
    """a bar bent into a ring round the X axis"""
    return tube([(x, cy + r * sin(k / seg * tau), cz + r * cos(k / seg * tau)) for k in range(seg + 1)], [t] * (seg + 1), seg=side, cap=False)


def ring_y(y, r, t, cx=0.0, cz=0.0, seg=32, side=6):
    return tube([(cx + r * sin(k / seg * tau), y, cz + r * cos(k / seg * tau)) for k in range(seg + 1)], [t] * (seg + 1), seg=side, cap=False)


def sector(cx, cz, a0, a1, r0, r1, y0, y1, n=3, bev=0.03):
    """a block of a round wall"""
    rows = []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        s, c = sin(a), cos(a)
        rows.append([V((cx + r * s, y, cz + r * c)) for r, y in ((r0, y0), (r1, y0), (r1, y1 - bev), (r1 - bev, y1), (r0 + bev, y1), (r0, y1 - bev))])
    return rows_to(rows)


def facing_x(bm, x, y, z):
    """what was drawn in (x, y) and looks toward -Z is stood up to look toward +X, its middle at (x, y, z)"""
    return transform(bm, lambda p: V((-p.z + x, p.y + y, p.x + z)))


def facing_side(bm, x, y, z, s):
    """... to look toward +Z (s = 1) or -Z (s = -1)"""
    return transform(bm, lambda p: V((x + p.x * -s, y + p.y, z - p.z * s)))


def link(at, d, up, l=0.42, w=0.24, t=0.05):
    """one link of a chain, long along d, its hole seen along d x up"""
    d, up = V(d).normalized(), V(up).normalized()
    pts = [V(at) + d * (cos(a) * (w / 2) + (l - w) / 2 * (1 if cos(a) > 0 else -1)) + up * sin(a) * w / 2 for a in [(k + 0.5) / 12 * tau for k in range(13)]]
    return tube(pts, [t] * 13, seg=5, cap=False)


CROWN = [(-1.0, -0.62), (1.0, -0.62), (1.0, -0.36), (1.26, 0.52), (0.66, 0.02), (0.5, 0.74), (0.2, 0.08), (0.0, 0.98), (-0.2, 0.08), (-0.5, 0.74), (-0.66, 0.02), (-1.26, 0.52), (-1.0, -0.36)]
CROWN_TIPS = [(1.26, 0.56), (0.5, 0.8), (0, 1.05), (-0.5, 0.8), (-1.26, 0.56)]


def crown(size, deep):
    """the kingdom's sign, drawn in (x, y), looking toward -Z"""
    w = [prism([(x * size, y * size) for x, y in CROWN], -deep, 0, bev=0.02 * size, jit=0)]
    w += [ball((x * size, y * size, -deep / 2), 0.12 * size, 8, (1, 1, 0.8)) for x, y in CROWN_TIPS]
    w.append(box((0, -0.49 * size, -deep * 1.05), (1.9 * size, 0.1 * size, deep * 0.35)))
    return w


def cartwheel(cx, cz, r, spokes, s, spin=0.0):
    """an oak cart wheel shod in iron, its face toward z = s; gives (wood, iron, bronze)"""
    wood, iron, bronze = [], [], []

    def turned(bm):          # hoop() stands round the X axis: laid round Z, at its place
        return transform(bm, lambda p: V((cx + p.z, r + p.y, cz + p.x)))
    n = max(28, int(r * 16))
    iron.append(turned(hoop((0, 0, 0), r * 0.93, r, 0.28, n)))                       # the tyre
    iron.append(transform(hoop((0, 0, 0), r * 0.9, r + 0.14, 0.05, n), lambda p: V((cx + p.z, r + p.y, cz - s * 0.33 + p.x))))   # its flange
    wood.append(turned(hoop((0, 0, 0), r * 0.775, r * 0.935, 0.2, n, 0.01)))          # the felloes
    for k in range(spokes):
        a = (k + 0.5) / spokes * tau + spin
        d = V((cos(a), sin(a), 0))
        c = V((cx, r, cz))
        wood.append(timber(c + d * r * 0.17, c + d * r * 0.8, 0.17 * r ** 0.5, 0.2, 0.125 * r ** 0.5, 0.17, up=(0, 0, 1), bev=0.045, n=2, worn=0.008))
    hub = r * 0.2 + 0.05
    a, b = V((cx, r, cz - s * 0.34)), V((cx, r, cz + s * 0.52))
    wood.append(cyl(a, b, [(0, hub * 0.8), (0.1, hub), (0.5, hub * 1.04), (0.72, hub * 0.8), (0.86, hub * 0.7)], 14))
    for t, k in ((0.13, 1.04), (0.6, 1.0)):
        iron.append(cyl(a + (b - a).normalized() * t, b, [(0, hub * k), (0, hub * k + 0.04), (0.09, hub * k + 0.04), (0.09, hub * k)], 14))
    bronze.append(cyl(b - V((0, 0, s * 0.03)), b + V((0, 0, s)), [(0, hub * 0.72), (0.07, hub * 0.7), (0.16, hub * 0.45), (0.2, 0.0)], 12))
    return wood, iron, bronze


def pull(bins, got):
    for k, w in zip(bins, got):
        k += w


# =========================================================================================================================
# THE ENGINE
# =========================================================================================================================
OAK, POST, IRON, IRON2, BRONZE, GLOW, CLOTH, TRIM, DARK = [], [], [], [], [], [], [], [], []
CY, BR = 8.4, 3.32                                        # the boiler's middle above the rails, its girth
X0, X1 = -5.7, 10.4                                       # the staves

# --- the cask ------------------------------------------------------------------------------------------------------------
staves = []
N = 28


def girth(x):
    t = (x - (X0 + X1) / 2) / ((X1 - X0) / 2)
    return BR + 0.13 * (1 - t * t)


for k in range(N):
    a0, a1 = k / N * tau, (k + 1) / N * tau
    lift = random.uniform(-0.018, 0.018)
    rows = []
    for i in range(9):
        x = X0 + (X1 - X0) * i / 8
        r = girth(x)
        d = (a1 - a0)
        rows.append([V((x, CY + q * sin(a), q * cos(a))) for a, q in ((a0, r - 0.07), (a0 + d * 0.1, r + lift), (a0 + d * 0.5, r + 0.012 + lift), (a0 + d * 0.9, r + lift), (a1, r - 0.07))])
    staves.append(rows_to(rows, close_ring=False))
bm = merge(staves)
for f in bm.faces:                                        # outward from the boiler's own middle line
    m = R(f.calc_center_median())
    if R(f.normal).dot(V((0, m.y - CY, m.z))) < 0:
        f.normal_flip()
ob = new_obj("Engine_Stave", bm, M["stave"], True)
ob.data.set_sharp_from_angle(angle=math.radians(30))
made.append(ob)

for x in (-5.3, -2.35, 0.6, 3.55, 6.5, 9.45):             # its hoops, riveted where they meet
    r = girth(x)
    IRON.append(transform(hoop((0, 0, 0), r - 0.05, r + 0.075, 0.2, 44), lambda p, x=x: V((p.x + x, p.y + CY, p.z))))
    for s in (-1, 1):
        for q in (-0.12, 0.12):
            for da in (0.0, 0.13):
                a = 0.36 + da
                IRON2.append(stud((x + q, CY + (r + 0.07) * sin(a), s * (r + 0.07) * cos(a)), (0, sin(a), s * cos(a)), 0.055, 0.05))

# --- the iron head of it, its round door and the kingdom's sign ------------------------------------------------------------
HX0, HX1, HR = 10.3, 15.2, 3.52
IRON.append(cyl((HX0, CY, 0), (HX1, CY, 0), [(0, BR), (0, HR - 0.06), (0.06, HR), (4.84, HR), (4.9, HR - 0.06), (4.9, 0)], 44))
for x in (HX0 + 0.25, HX1 - 0.25):
    IRON.append(transform(hoop((0, 0, 0), HR - 0.05, HR + 0.1, 0.22, 44), lambda p, x=x: V((p.x + x, p.y + CY, p.z))))
    for k in range(26):
        a = (k + 0.5) / 26 * tau
        IRON2.append(stud((x, CY + (HR + 0.09) * sin(a), (HR + 0.09) * cos(a)), (0, sin(a), cos(a)), 0.085, 0.07))
IRON.append(cyl((HX1 - 0.02, CY, 0), (HX1 + 1, CY, 0), [(0, 2.75), (0.1, 2.75), (0.16, 2.66), (0.2, 2.5), (0.33, 2.05), (0.43, 1.45), (0.48, 0.8), (0.5, 0)], 40))
IRON.append(round_x(HX1 + 0.1, CY, 0, 2.72, 0.075, 44))
for k in range(18):
    a = (k + 0.5) / 18 * tau
    IRON2.append(stud((HX1 - 0.01, CY + 3.12 * sin(a), 3.12 * cos(a)), (1, 0, 0), 0.1, 0.08))
for y in (-1.35, 1.35):                                   # the straps of the door, forged to a leaf at the end
    pts = [(HX1 + 0.12, CY + y, 3.0), (HX1 + 0.2, CY + y, 2.4), (HX1 + 0.44, CY + y, 1.4), (HX1 + 0.53, CY + y, 0.2), (HX1 + 0.5, CY + y, -0.9)]
    IRON.append(bent(pts, 0.42, 0.09, side=(0, 1, 0), bev=0.02))
    IRON.append(ball((HX1 + 0.49, CY + y, -1.05), 0.24, 8, (0.25, 1.1, 1.0)))
    for z in (2.2, 1.3, 0.3, -0.6):
        IRON2.append(stud((HX1 + 0.52 - 0.055 * z * z + (0.02 if z < 2 else -0.0), CY + y, z), (1, 0, 0), 0.075, 0.08))
    IRON.append(cyl((HX1 + 0.08, CY + y - 0.36, 3.02), (HX1 + 0.08, CY + y + 1, 3.02), [(0, 0.1), (0.04, 0.14), (0.68, 0.14), (0.72, 0.1)], 10))
shield = [(-1.12, 1.2), (1.12, 1.2), (1.1, 0.1), (0.9, -0.62), (0.52, -1.16), (0, -1.56), (-0.52, -1.16), (-0.9, -0.62), (-1.1, 0.1)]
CLOTH_SIGN = facing_x(prism([(x * 0.92, y * 0.92) for x, y in shield], -0.16, 0, bev=0.03), HX1 + 0.55, CY + 0.1, 0)
BRONZE.append(facing_x(tube([(x * 1.0, y * 1.0, -0.12) for x, y in shield + shield[:1]], [0.085] * (len(shield) + 1), 7, cap=False), HX1 + 0.55, CY + 0.1, 0))
BRONZE += [facing_x(w, HX1 + 0.7, CY + 0.32, 0) for w in crown(0.62, 0.1)]

# --- the chimney: a tower ---------------------------------------------------------------------------------------------------
TX, T0 = 12.8, CY + HR - 0.35
prof = [(0, 1.72), (0.36, 1.66), (0.52, 1.42), (0.7, 1.3), (2.0, 1.24), (3.55, 1.22), (3.85, 1.34), (4.2, 1.7), (4.32, 1.78), (5.02, 1.78), (5.02, 1.4), (4.5, 1.36), (4.42, 0.0)]
IRON.append(transform(lathe_y([(prof[0][0], 0.0)] + prof, 32), lambda p: p + V((TX, T0, 0))))
for y, r in ((0.78, 1.33), (2.05, 1.28), (3.42, 1.26)):
    IRON.append(ring_y(T0 + y, r, 0.075, TX))
IRON.append(ring_y(T0 + 4.34, 1.79, 0.07, TX))
for k in range(8):                                        # its battlements
    a = (k + 0.5) / 8 * tau
    IRON.append(sector(TX, 0, a - 0.23, a + 0.23, 1.4, 1.78, T0 + 4.98, T0 + 5.62, 3))
for k in range(16):                                       # the corbels under them
    a = k / 16 * tau
    c = V((TX + 1.45 * sin(a), T0 + 3.98, 1.45 * cos(a)))
    IRON2.append(timber(c - V((0, 0.3, 0)) - V((sin(a), 0, cos(a))) * 0.12, c + V((0, 0.26, 0)) + V((sin(a), 0, cos(a))) * 0.18, 0.16, 0.2, up=(sin(a), 0, cos(a)), bev=0.03, n=1, worn=0))
for k in range(4):                                        # and its lit slits
    a = k / 4 * tau + tau / 8
    s, c = sin(a), cos(a)
    side = V((c, 0, -s))
    m = V((TX + 1.25 * s, T0 + 2.75, 1.25 * c))
    GLOW.append(timber(m - V((0, 0.42, 0)), m + V((0, 0.42, 0)), 0.13, 0.05, up=(s, 0, c), bev=0.01, n=1, worn=0))
    for q in (-1, 1):
        IRON2.append(timber(m + side * q * 0.14 - V((0, 0.5, 0)), m + side * q * 0.14 + V((0, 0.5, 0)), 0.1, 0.13, up=(s, 0, c), bev=0.02, n=1, worn=0))
        IRON2.append(timber(m - side * 0.2 + V((0, q * 0.5, 0)), m + side * 0.2 + V((0, q * 0.5, 0)), 0.13, 0.1, up=(0, 1, 0), bev=0.02, n=1, worn=0))

# --- the bronze dome, the bell, the whistle ----------------------------------------------------------------------------------
top = CY + BR + 0.1
BRONZE.append(transform(lathe_y([(-0.25, 1.5), (0.06, 1.48), (0.16, 1.3), (0.3, 1.12), (0.42, 1.08), (1.2, 1.06), (1.34, 1.14), (1.46, 1.12), (1.62, 1.02), (1.98, 0.76), (2.2, 0.42), (2.28, 0.2), (2.42, 0.14), (2.5, 0.2), (2.64, 0.17), (2.78, 0.0)], 30), lambda p: p + V((0.2, top, 0))))
for k in range(12):
    a = k / 12 * tau
    BRONZE.append(ball((0.2 + 1.13 * sin(a), top + 1.4, 1.13 * cos(a)), 0.075, 6))
bx, by = 6.1, top + 0.15
for s in (-1, 1):
    pts = [(bx, by - 0.25, s * 1.15), (bx, by + 0.4, s * 1.02), (bx, by + 1.1, s * 0.86), (bx, by + 1.75, s * 0.86)]
    IRON.append(bent(pts, 0.34, 0.14, side=(1, 0, 0)))
    IRON.append(tube([(bx, by + 0.45, s * 1.0), (bx + 0.45, by + 0.2, s * 1.05), (bx + 0.8, by - 0.18, s * 1.12)], [0.06] * 3, 6))
    IRON.append(tube([(bx, by + 0.45, s * 1.0), (bx - 0.45, by + 0.2, s * 1.05), (bx - 0.8, by - 0.18, s * 1.12)], [0.06] * 3, 6))
OAK.append(timber((bx, by + 1.85, -1.15), (bx, by + 1.85, 1.15), 0.36, 0.42, bev=0.07, n=4))
for z in (-0.5, 0.5):
    IRON.append(box((bx, by + 1.85, z), (0.42, 0.48, 0.12)))
BRONZE.append(transform(lathe_y([(0.0, 0.0), (0.06, 0.6), (0.0, 0.74), (0.1, 0.72), (0.34, 0.56), (0.72, 0.45), (1.0, 0.4), (1.14, 0.3), (1.2, 0.12), (1.34, 0.1), (1.4, 0.0)], 24), lambda p: p + V((bx, by + 0.3, 0))))
IRON.append(rod((bx, by + 0.62, 0), (bx, by + 0.12, 0), 0.05, 6))
IRON.append(ball((bx, by + 0.12, 0), 0.13, 8))
IRON.append(tube([(bx, by + 2.05, 0.0), (bx - 0.5, by + 2.15, 0.0), (bx - 0.9, by + 1.95, 0.0)], [0.05, 0.05, 0.04], 6))   # its arm for the rope
BRONZE.append(cyl((-3.6, top - 0.15, 1.0), (-3.6, top + 2, 1.0), [(0, 0.16), (0.3, 0.12), (0.75, 0.1), (0.8, 0.2), (1.5, 0.2), (1.56, 0.12), (1.72, 0.05), (1.76, 0)], 12))

# --- the rail a man holds along the cask ---------------------------------------------------------------------------------------
for s in (-1, 1):
    a = 0.62
    y, z = CY + (BR + 0.42) * sin(a), s * (BR + 0.42) * cos(a)
    IRON.append(tube([(-5.4, y, z), (4.0, y, z), (14.6, y, z)], [0.06] * 3, 6))
    for x in (-4.9, -1.0, 2.9, 6.9, 10.8, 14.4):
        IRON.append(tube([(x, CY + (BR + 0.02) * sin(a), s * (BR + 0.02) * cos(a)), (x, y, z)], [0.05, 0.06], 6))
        IRON2.append(ball((x, y, z), 0.1, 6))

UPPER, IRON = IRON, []                                    # (one mesh may have 20,000 triangles: the iron goes in two)
# --- the frame -----------------------------------------------------------------------------------------------------------------
for s in (-1, 1):
    OAK.append(timber((-21.7, 3.95, s * 1.75), (15.8, 3.95, s * 1.75), 0.72, 1.15, bev=0.08, n=16, worn=0.03))
    for x in (-20.6, -16.4, -11.6, -4.9, 1.8, 7.9, 13.6):
        IRON += collar((0, 0, 0), 0.4, 0.62, 0.3, 0.06) and [transform(w, lambda p, x=x: V((p.y + x, p.z + 3.95, p.x + s * 1.75))) for w in collar((0, 0, 0), 0.4, 0.62, 0.3, 0.06)]
for x in (-21.2, -14.0, -5.0, 4.6, 12.8):
    OAK.append(timber((x, 3.95, -1.5), (x, 3.95, 1.5), 0.6, 0.8, bev=0.06, n=2))
IRON.append(box((12.8, 4.95, 0), (4.2, 1.0, 3.3)))         # the saddle the head sits in
IRON.append(box((-5.7, 4.6, 0), (4.4, 3.4, 3.1)))          # the fire's box between the great wheels

# --- the wheels -----------------------------------------------------------------------------------------------------------------
OAKW, IRONW = [], []
for x, r, n in ((-18.7, 1.9, 10), (-14.2, 1.9, 10), (-8.6, 3.0, 14), (-1.6, 3.0, 14), (5.2, 1.9, 10), (10.9, 1.9, 10)):
    for s in (-1, 1):
        pull((OAKW, IRONW, BRONZE), cartwheel(x, s * 2.66, r, n, s, random.uniform(0, 1)))
    IRON.append(rod((x, r, -2.8), (x, r, 2.8), 0.24, 10))
    for s in (-1, 1):
        IRON.append(timber((x, r - 0.45, s * 1.75), (x, 3.5, s * 1.75), 0.95, 0.5, up=(0, 0, 1), bev=0.06, n=1, worn=0))

# --- what turns them --------------------------------------------------------------------------------------------------------------
for s in (-1, 1):
    ph = 0.5 if s > 0 else 0.5 + pi / 2
    off = V((1.25 * cos(ph), 1.25 * sin(ph), 0))
    z = s * 3.42
    pins = [V((x, 3.0, 0)) + off for x in (-8.6, -1.6)]
    IRON.append(timber(pins[0] + V((0, 0, z)), pins[1] + V((0, 0, z)), 0.16, 0.42, bev=0.03, n=2, worn=0))
    for p in pins:
        IRON.append(cyl(p + V((0, 0, s * 2.9)), p + V((0, 0, s * 4)), [(0, 0.2), (0.35, 0.2), (0.36, 0.4), (0.7, 0.4), (0.72, 0.2), (0.86, 0.17)], 12))
        BRONZE.append(cyl(p + V((0, 0, s * 3.58)), p + V((0, 0, s * 5)), [(0, 0.27), (0.1, 0.27), (0.14, 0.2), (0.18, 0)], 10))
    # the cylinder, a hooped cask of iron, and its rod
    cz = s * 4.2
    IRON.append(cyl((6.5, 3.0, cz), (12, 3.0, cz), [(0, 0.86), (0.05, 0.95), (0.3, 0.95), (0.34, 0.84), (3.1, 0.84), (3.14, 0.95), (3.4, 0.95), (3.46, 0.86), (3.62, 0.5), (3.68, 0)], 20))
    for x in (7.6, 8.8):
        IRON.append(transform(hoop((0, 0, 0), 0.8, 0.92, 0.1, 20), lambda p, x=x: V((p.x + x, p.y + 3.0, p.z + cz))))
    for x in (6.65, 9.75):
        for k in range(8):
            a = (k + 0.5) / 8 * tau
            IRON2.append(stud((x, 3.0 + 0.94 * sin(a), cz + 0.94 * cos(a)), (0, sin(a), cos(a)), 0.07, 0.06))
    IRON.append(timber((8.2, 3.75, s * 2.0), (8.2, 3.75, s * 4.2), 1.5, 0.5, bev=0.06, n=1, worn=0))
    head = V((3.6, 3.0, s * 4.2))
    IRON.append(rod((6.6, 3.0, cz), head, 0.12, 8))
    for q in (-0.42, 0.42):
        IRON.append(timber((6.6, 3.0 + q, cz), (2.2, 3.0 + q, cz), 0.26, 0.13, bev=0.02, n=1, worn=0))
    IRON.append(timber((2.2, 2.4, cz), (2.2, 4.0, cz), 0.3, 0.2, up=(1, 0, 0), bev=0.03, n=1, worn=0))
    IRON.append(timber((2.2, 3.95, s * 2.0), (2.2, 3.95, cz + s * 0.1), 0.24, 0.24, bev=0.03, n=1, worn=0))
    IRON.append(box(head, (0.7, 0.68, 0.5)))
    IRON.append(timber(head, pins[1] + V((0, 0, s * 3.78)), 0.17, 0.4, bev=0.03, n=2, worn=0))
    # the running board over the wheels, oak shod with iron
    for q in range(3):
        OAK.append(timber((-5.6, 6.34, s * (2.92 + q * 0.62)), (15.1, 6.34, s * (2.92 + q * 0.62)), 0.6, 0.2, bev=0.035, n=8, worn=0.012))
    IRON.append(timber((-5.6, 6.32, s * 4.52), (15.1, 6.32, s * 4.52), 0.08, 0.36, bev=0.02, n=6, worn=0.006))
    for x in range(-5, 16, 2):
        IRON2.append(stud((x, 6.32, s * 4.55), (0, 0, s), 0.07, 0.06))
    for x in (-4.9, 1.8, 7.9, 13.6):
        IRON.append(bent([(x, 4.3, s * 2.05), (x, 5.1, s * 2.3 if x > 7 else s * 2.12), (x, 5.95, s * 3.1), (x, 6.2, s * 4.3)], 0.22, 0.12, side=(1, 0, 0)))

# --- the front: the beam, two targes for buffers, the chain, the lances ---------------------------------------------------------------
OAK.append(timber((16.05, 4.1, -4.7), (16.05, 4.1, 4.7), 0.85, 1.5, bev=0.1, n=8, worn=0.03))
for z in (-4.25, -1.0, 1.0, 4.25):
    IRON += [transform(w, lambda p, z=z: V((p.x + 16.05, p.z + 4.1, p.y + z))) for w in collar((0, 0, 0), 0.46, 0.79, 0.34, 0.07)]
for s in (-1, 1):
    c = V((16.4, 4.15, s * 2.7))
    IRON.append(cyl(c, c + V((1, 0, 0)), [(0, 0.5), (0.16, 0.46), (0.3, 0.3), (0.72, 0.3)], 14))
    OAK.append(cyl(c + V((0.66, 0, 0)), c + V((2, 0, 0)), [(0, 0.0), (0, 0.98), (0.1, 1.0), (0.2, 0.9), (0.24, 0)], 26))
    IRON.append(round_x(c.x + 0.8, c.y, c.z, 0.98, 0.085, 28))
    IRON.append(cyl(c + V((0.86, 0, 0)), c + V((2, 0, 0)), [(0, 0.44), (0.05, 0.42), (0.17, 0.33), (0.27, 0.18), (0.42, 0.06), (0.5, 0)], 16))
    for k in range(8):
        a = (k + 0.5) / 8 * tau
        IRON2.append(stud((c.x + 0.89, c.y + 0.7 * sin(a), c.z + 0.7 * cos(a)), (1, 0, 0), 0.075, 0.07))
    # a lance with the kingdom's colours at each end of the beam
    p = V((15.75, 4.6, s * 4.35))
    OAK.append(cyl(p, p + V((0, 1, 0)), [(0, 0.09), (0.1, 0.1), (4.9, 0.07), (5.0, 0.05)], 8))
    IRON.append(cyl(p + V((0, 4.9, 0)), p + V((0, 9, 0)), [(0, 0.09), (0.16, 0.1), (0.22, 0.05), (0.34, 0.14), (0.9, 0.0)], 6))

    def flag(u, v, p=p, s=s):
        l = 2.7 * u
        h = 0.62 * (1 - 0.86 * u)
        return V((p.x - 0.07 - l, p.y + 4.2 + (v - 0.5) * 2 * h + 0.06 * sin(u * 7) - 0.3 * u * u, p.z + 0.17 * sin(u * 6.5 + s) * u ** 0.5))
    CLOTH.append(thicken(grid_surface(flag, 14, 4), 0.03))
k0 = V((16.5, 3.55, -1.2))
for k in range(9):
    t = k / 8
    IRON2.append(link((16.62, 3.62 - 0.9 * sin(t * pi), -1.25 + 2.5 * t), (0, -cos(t * pi) * 0.9, 1), (1, 0, 0) if k % 2 else (0.1, 1, cos(t * pi) * 0.9)))

# --- the wedge: a portcullis and a ram ------------------------------------------------------------------------------------------
for s in (-1, 1):
    P0, P1 = V((16.7, 0.62, s * 4.35)), V((21.2, 0.62, s * 0.42))
    Q0, Q1 = V((16.5, 3.3, s * 4.2)), V((18.0, 3.3, s * 0.42))
    OAK.append(timber(P0, P1, 0.42, 0.5, bev=0.06, n=4))
    OAK.append(timber(Q0, Q1, 0.36, 0.42, bev=0.05, n=3))
    out = V((0.62, 0.3, s * 0.72)).normalized()
    for k in range(7):
        t = (k + 0.35) / 6.7
        a, b = Q0.lerp(Q1, t), P0.lerp(P1, t)
        d = (b - a).normalized()
        a, b = a + out * 0.2 - d * 0.15, b + out * 0.28 + d * 0.22
        IRON.append(timber(a, b, 0.2, 0.15, up=out, bev=0.03, n=1, worn=0))
        IRON.append(cyl(b - d * 0.02, b + d, [(0, 0.12), (0.06, 0.17), (0.5, 0.0)], 4, spin=pi / 4))
    for h in (0.3, 0.66):
        a, b = Q0.lerp(P0, h) + out * 0.3, Q1.lerp(P1, h) + out * 0.3
        IRON.append(timber(a, b, 0.2, 0.13, up=out, bev=0.03, n=2, worn=0))
        for k in range(7):
            t = (k + 0.35) / 6.7
            IRON2.append(stud(a.lerp(b, t) + out * 0.06, out, 0.075, 0.06))
a, b = V((16.3, 3.35, 0)), V((21.7, 1.05, 0))
OAK.append(cyl(a, b, [(0, 0.4), (0.1, 0.46), (4.6, 0.42), (4.9, 0.42)], 14))
d = (b - a).normalized()
IRON.append(cyl(a + d * 4.7, b + d * 3, [(0, 0.46), (0.08, 0.53), (0.42, 0.53), (0.5, 0.47), (0.9, 0.47), (1.0, 0.54), (1.2, 0.5), (1.55, 0.3), (1.72, 0)], 16))
for t in (0.9, 2.4, 3.8):
    IRON.append(cyl(a + d * t, b, [(0, 0.44), (0, 0.5), (0.24, 0.5), (0.24, 0.42)], 16))

# --- the lantern before the tower ---------------------------------------------------------------------------------------------------
lx, ly = 15.1, CY + HR + 0.1
IRON.append(bent([(14.2, ly - 0.14, 0), (14.9, ly + 0.02, 0), (15.5, ly + 0.02, 0)], 0.5, 0.12, side=(0, 0, 1)))
IRON.append(transform(lathe_y([(0, 0.0), (0, 0.62), (0.1, 0.62), (0.16, 0.52), (0.16, 0.0)], 8), lambda p: p + V((lx, ly, 0))))
IRON.append(transform(lathe_y([(1.36, 0.0), (1.36, 0.7), (1.44, 0.7), (1.62, 0.44), (1.9, 0.2), (2.02, 0.16), (2.06, 0.0)], 8), lambda p: p + V((lx, ly, 0))))
for k in range(8):
    a = k / 8 * tau
    IRON.append(rod((lx + 0.53 * sin(a), ly + 0.1, 0.53 * cos(a)), (lx + 0.55 * sin(a), ly + 1.4, 0.55 * cos(a)), 0.045, 5))
IRON.append(ring_y(ly + 0.72, 0.55, 0.035, lx, 0, 8, 5))
IRON.append(ring_y(ly + 2.2, 0.17, 0.035, lx, 0, 12, 5))
GLOW.append(transform(lathe_y([(0.16, 0.0), (0.2, 0.36), (0.7, 0.4), (1.3, 0.34), (1.34, 0.0)], 8), lambda p: p + V((lx, ly, 0))))

# --- the driver's house ----------------------------------------------------------------------------------------------------------------
C0, C1, CZ, FL, EAVE = -13.5, -5.7, 4.45, 4.85, 12.1
for k in range(9):                                        # its floor, boards along the train
    OAK.append(timber((C0 - 0.9, FL - 0.12, -4.4 + k * 1.1), (C1, FL - 0.12, -4.4 + k * 1.1), 1.06, 0.24, bev=0.03, n=3, worn=0.012))
for s in (-1, 1):
    OAK.append(timber((C0 - 0.9, FL - 0.42, s * 4.4), (C1 + 0.2, FL - 0.42, s * 4.4), 0.5, 0.62, bev=0.06, n=5))
    for x in (C0, C1):
        POST.append(timber((x, FL - 0.1, s * CZ), (x, EAVE + 0.1, s * CZ), 0.52, 0.52, up=(1, 0, 0), bev=0.07, n=5))
    OAK.append(timber((C0 - 0.75, EAVE + 0.25, s * CZ), (C1 + 0.75, EAVE + 0.25, s * CZ), 0.5, 0.52, bev=0.06, n=5))
    OAK.append(timber((C0 + 0.2, 8.5, s * CZ), (C1 - 0.2, 8.5, s * CZ), 0.46, 0.4, bev=0.06, n=4))      # the sill
    n = 9
    for k in range(n):                                    # boards standing under it
        x = C0 + 0.3 + (C1 - C0 - 0.6) * (k + 0.5) / n
        POST.append(timber((x, FL, s * (CZ + 0.02)), (x, 8.36, s * (CZ + 0.02)), (C1 - C0 - 0.6) / n - 0.03, 0.2, up=(0, 0, 1), bev=0.03, n=2, worn=0.012))
    for y in (5.5, 7.75):
        IRON.append(timber((C0 - 0.1, y, s * (CZ + 0.16)), (C1 + 0.1, y, s * (CZ + 0.16)), 0.07, 0.3, bev=0.015, n=2, worn=0.004))
        for k in range(10):
            IRON2.append(stud((C0 + 0.25 + (C1 - C0 - 0.5) * k / 9, y, s * (CZ + 0.18)), (0, 0, s), 0.075, 0.07))
    # the window: a post in the middle and two round arches
    xm = (C0 + C1) / 2
    POST.append(timber((xm, 8.6, s * CZ), (xm, EAVE + 0.1, s * CZ), 0.34, 0.4, up=(0, 0, 1), bev=0.05, n=3))
    for x0, x1 in ((C0 + 0.2, xm - 0.14), (xm + 0.14, C1 - 0.2)):
        r = (x1 - x0) / 2
        pts = [((x0 + x1) / 2 - r * cos(t * pi), 10.2 + 1.72 * sin(t * pi), s * CZ) for t in [k / 12 for k in range(13)]]
        OAK.append(bent(pts, 0.34, 0.24, side=(0, 0, 1)))
    # the kingdom's colours hang from the sill
    def banner(u, v, s=s):
        w = 1.25
        y = 8.2 - 3.35 * v
        tail = 0.55 * abs(u - 0.5) * 2 * v ** 6
        return V((xm + (u - 0.5) * 2 * w * -s, y - tail + 0.25 * v ** 6, s * (CZ + 0.27 + 0.05 * sin(u * 9 + v * 4) * v)))
    CLOTH.append(thicken(grid_surface(banner, 12, 12), 0.05))
    TRIM.append(tube([banner(u, 1.0) + V((0, 0, s * 0.02)) for u in [k / 12 for k in range(13)]], [0.06] * 13, 6))
    for u in (0.04, 0.96):
        TRIM.append(tube([banner(u, v) + V((0, 0, s * 0.03)) for v in [k / 10 for k in range(11)]], [0.045] * 11, 5))
    IRON.append(rod((xm - 1.5, 8.24, s * (CZ + 0.3)), (xm + 1.5, 8.24, s * (CZ + 0.3)), 0.07, 8))
    for q in (-1.5, 1.5):
        IRON.append(ball((xm + q, 8.24, s * (CZ + 0.3)), 0.12, 8))
    TRIM += [facing_side(w, xm, 6.75, s * (CZ + 0.38), s) for w in crown(0.62, 0.05)]
    # two steps up
    for y, z in ((1.6, 4.75), (3.1, 4.65)):
        OAK.append(timber((C0 - 0.62, y, s * z), (C0 + 0.62, y, s * z), 0.7, 0.14, bev=0.03, n=1))
    for x in (C0 - 0.66, C0 + 0.66):
        IRON.append(bent([(x, 4.4, s * 4.45), (x, 3.0, s * 4.7), (x, 1.45, s * 4.85)], 0.1, 0.28, side=(1, 0, 0), bev=0.02))
    IRON.append(tube([(C0 - 0.95, 5.2, s * 4.75), (C0 - 0.98, 6.4, s * 4.8), (C0 - 0.95, 8.4, s * 4.75)], [0.055] * 3, 6))
RIDGE, LOW, OUTZ = 17.05, 12.0, 5.55
for x in (C0, C1):                                        # the ends: a tie, a king post, two raked rafters, boards between
    OAK.append(timber((x, EAVE + 0.25, -CZ), (x, EAVE + 0.25, CZ), 0.46, 0.5, bev=0.06, n=4))
    POST.append(timber((x, EAVE + 0.4, 0), (x, 16.0, 0), 0.4, 0.4, up=(1, 0, 0), bev=0.05, n=3))
    for k in range(10):
        z = -CZ + 0.45 + (2 * CZ - 0.9) * (k + 0.5) / 10
        y1 = LOW + (RIDGE - LOW) * (1 - (abs(z) - 0.4) / OUTZ) + 0.2
        if y1 < EAVE + 0.75:
            continue
        b = timber((x, EAVE + 0.4, z), (x, y1, z), 0.77, 0.14, up=(1, 0, 0), bev=0.02, n=1, worn=0.01)
        for v in b.verts:                                 # its top sawn to the rake of the roof
            p = R(v.co)
            if p.y > EAVE + 0.8:
                v.co = B(V((p.x, min(p.y, max(EAVE + 0.42, LOW + (RIDGE - LOW) * (1 - abs(p.z) / OUTZ) - 0.2)), p.z)))
        POST.append(b)
for s in (-1, 1):                                         # the front, beside the cask: boards standing
    for k in range(3):
        z = s * (4.0 - k * 0.42)
        POST.append(timber((C1, FL, z), (C1, EAVE + 0.1, z), 0.4, 0.18, up=(1, 0, 0), bev=0.03, n=2, worn=0.01))
for k in range(10):
    z = -3.2 + 6.4 * (k + 0.5) / 10
    y0 = CY + math.sqrt(max(0, (BR - 0.1) ** 2 - z * z))
    if y0 < EAVE - 0.15:
        POST.append(timber((C1, y0 - 0.25, z), (C1, EAVE + 0.1, z), 0.63, 0.18, up=(1, 0, 0), bev=0.03, n=1, worn=0.01))
# the roof: shingles in courses, an iron crest
shingles = []
COURSES = 9
for s in (-1, 1):
    run, rise = OUTZ, RIDGE - LOW
    slope = V((0, rise, -s * run)).normalized()
    up = V((0, run, s * rise)).normalized()
    for c in range(COURSES):
        t = c / COURSES
        base = V((0, LOW, s * OUTZ)) + V((0, rise, -s * run)) * t
        x = C0 - 1.0 - random.uniform(0, 0.4)
        while x < C1 + 1.0:
            w = random.uniform(0.62, 1.0)
            x1 = min(x + w, C1 + 1.02)
            l = 1.12 + random.uniform(-0.04, 0.1)
            m = base + V(((x + x1) / 2, 0, 0)) - slope * random.uniform(0, 0.09)
            tilt = up * 0.13
            shingles.append(timber(m + tilt + up * random.uniform(0, 0.03), m + slope * l + up * 0.02, x1 - x - 0.03, 0.1, up=up, bev=0.02, n=1, worn=0.008))
            x += w
    for x in (C0 - 0.86, C1 + 0.86):                      # barge boards
        OAK.append(timber(V((x, LOW - 0.12, s * (OUTZ + 0.06))), V((x, RIDGE + 0.02, s * 0.06)), 0.2, 0.52, up=(0, 1, 0), bev=0.04, n=4))
    OAK.append(timber(V((C0 - 0.8, LOW + 0.03, s * (OUTZ - 0.25))), V((C1 + 0.8, LOW + 0.03, s * (OUTZ - 0.25))), 0.26, 0.22, bev=0.04, n=4))
    # its underside, seen from the footplate
    OAK.append(rows_to([[V((x, LOW + 0.05, s * (OUTZ - 0.1))), V((x, RIDGE - 0.15, 0)), V((x, RIDGE - 0.27, 0)), V((x, LOW - 0.07, s * (OUTZ - 0.1)))] for x in (C0 - 0.8, C1 + 0.8)]))
finish("Engine_Shingle", merge(shingles), "shingle", 30)
IRON.append(timber((C0 - 1.0, RIDGE + 0.12, 0), (C1 + 1.0, RIDGE + 0.12, 0), 0.3, 0.2, bev=0.05, n=4, worn=0.01))
for k in range(11):
    x = C0 - 0.4 + (C1 - C0 + 0.8) * k / 10
    IRON.append(cyl((x, RIDGE + 0.16, 0), (x, RIDGE + 2, 0), [(0, 0.05), (0.2, 0.045), (0.26, 0.09), (0.55, 0.0)], 5))
for x in (C0 - 0.95, C1 + 0.95):
    IRON.append(cyl((x, RIDGE - 0.4, 0), (x, RIDGE + 4, 0), [(0, 0.05), (0.1, 0.13), (0.6, 0.12), (0.68, 0.2), (0.82, 0.2), (0.92, 0.08), (1.15, 0.07), (1.25, 0.15), (1.36, 0.07), (2.0, 0.0)], 8))

# within: the fire's mouth, a turncock, a rope to the whistle
IRON.append(cyl((C1 - 1.0, CY, 0), (C1 + 1, CY, 0), [(0, 0.0), (0, 2.75), (0.08, 2.85), (1.3, 2.85)], 28))
for k in range(16):
    a = (k + 0.5) / 16 * tau
    IRON2.append(stud((C1 - 1.0, CY + 2.45 * sin(a), 2.45 * cos(a)), (-1, 0, 0), 0.09, 0.07))
# an iron plate closes the front between the cask and the boards, and a guard stands over each great wheel that comes up through the floor
IRON.append(cyl((C1 - 0.2, CY, 0), (C1 + 1, CY, 0), [(0, 0.0), (0, 3.72), (0.07, 3.78), (0.14, 3.72), (0.14, 0.0)], 40))
for x, r, n in ((-8.6, 3.0, 14),):
    top_y = 2 * r + 0.3
    if top_y > FL and C0 < x < C1 + 0.5:
        OAK.append(timber((C1 - 0.06, FL + 0.42, -4.2), (C1 - 0.06, FL + 0.42, 4.2), 0.2, 0.9, bev=0.04, n=5, worn=0.012))   # a board along the foot of the front
        for s in (-1, 1):
            half = math.sqrt(max(0.0, (r + 0.3) ** 2 - (FL - r) ** 2))
            a0 = math.asin((FL - r) / (r + 0.3))
            arc = [(x + (r + 0.3) * cos(a), r + (r + 0.3) * sin(a)) for a in [a0 + (pi - 2 * a0) * k / 10 for k in range(11)]]
            arc = [(p, q) for p, q in arc if p < C1 - 0.02]
            end = min(x + half, C1 - 0.02)
            z0, z1 = sorted((s * 2.15, s * 3.3))
            IRON.append(prism([(end, FL - 0.02)] + arc + [(x - half, FL - 0.02)], z0, z1, bev=0))
mouth = [(-0.85, -0.7), (0.85, -0.7), (0.85, 0.25), (0.6, 0.62), (0, 0.8), (-0.6, 0.62), (-0.85, 0.25)]
GLOW.append(transform(prism([(x, y) for x, y in mouth], -0.06, 0.06, bev=0), lambda p: V((p.z + C1 - 1.03, p.y + 7.0, p.x))))
IRON.append(transform(tube([(x * 1.06, y * 1.06, 0) for x, y in mouth + mouth[:1]], [0.12] * (len(mouth) + 1), 7, cap=False), lambda p: V((p.z + C1 - 1.1, p.y + 7.0, p.x))))
for z in (-0.5, 0, 0.5):
    IRON.append(rod((C1 - 1.13, 6.3, z), (C1 - 1.13, 7.66, z), 0.045, 5))
IRON.append(box((C1 - 1.35, 6.1, 0), (0.9, 0.14, 2.2)))
BRONZE.append(transform(tube([(0.42 * sin(k / 16 * tau), 0.42 * cos(k / 16 * tau), 0) for k in range(17)], [0.06] * 17, 6, cap=False), lambda p: V((p.z + C1 - 1.45, p.y + 9.4, p.x))))
for k in range(3):
    a = k / 3 * tau
    BRONZE.append(rod((C1 - 1.45, 9.4, 0), (C1 - 1.45, 9.4 + 0.42 * cos(a), 0.42 * sin(a)), 0.035, 5))
IRON.append(rod((C1 - 1.0, 9.4, 0), (C1 - 1.5, 9.4, 0), 0.07, 6))

# --- behind him: the wood ------------------------------------------------------------------------------------------------------------------
W0, W1, WZ = -21.5, -14.7, 4.2
for k in range(8):
    OAK.append(timber((W0, FL - 0.12, -3.68 + k * 1.05), (W1, FL - 0.12, -3.68 + k * 1.05), 1.02, 0.24, bev=0.03, n=2, worn=0.012))
for s in (-1, 1):
    OAK.append(timber((W0 - 0.1, FL - 0.42, s * 4.1), (W1 + 0.1, FL - 0.42, s * 4.1), 0.5, 0.62, bev=0.06, n=4))
    for k in range(4):
        OAK.append(timber((W0, FL + 0.42 + k * 0.82, s * WZ), (W1, FL + 0.42 + k * 0.82, s * WZ), 0.2, 0.78, bev=0.035, n=4, worn=0.02))
    for x in (W0 + 0.2, (W0 + W1) / 2, W1 - 0.2):
        POST.append(timber((x, FL - 0.7, s * (WZ + 0.22)), (x, 8.75, s * (WZ + 0.22)), 0.42, 0.34, up=(0, 0, 1), bev=0.05, n=3))
        IRON.append(cyl((x, 8.7, s * (WZ + 0.22)), (x, 12, s * (WZ + 0.22)), [(0, 0.3), (0.12, 0.3), (0.2, 0.22), (0.42, 0.0)], 4, spin=pi / 4))
    for y in (FL + 0.62, FL + 2.45):
        IRON.append(timber((W0 - 0.05, y, s * (WZ + 0.42)), (W1 + 0.05, y, s * (WZ + 0.42)), 0.06, 0.26, bev=0.015, n=2, worn=0.004))
        for x in (W0 + 0.2, (W0 + W1) / 2, W1 - 0.2):
            IRON2.append(stud((x, y, s * (WZ + 0.44)), (0, 0, s), 0.09, 0.08))
for k in range(4):
    OAK.append(timber((W0, FL + 0.42 + k * 0.82, -WZ), (W0, FL + 0.42 + k * 0.82, WZ), 0.2, 0.78, bev=0.035, n=4, worn=0.02))
bark, cut = [], []
for row in range(6):
    n = 7 - row % 2
    for k in range(n):
        r = random.uniform(0.48, 0.58)
        z = (k - (n - 1) / 2) * 1.1 + random.uniform(-0.04, 0.04)
        y = FL + 0.55 + row * 0.92 + (random.uniform(-0.05, 0.05))
        if row == 5 and k in (0, n - 1):
            continue
        x0, x1 = W0 + 0.35 + random.uniform(0, 0.3), W1 - 0.25 - random.uniform(0, 0.35)
        a, b = V((x0, y, z)), V((x1, y + random.uniform(-0.05, 0.05), z + random.uniform(-0.05, 0.05)))
        L = (b - a).length
        bark.append(cyl(a, b, [(0, r * 0.98)] + [(L * t, r * random.uniform(0.95, 1.05)) for t in (0.25, 0.5, 0.75)] + [(L, r * 0.96)], 11, spin=random.uniform(0, 1)))
        for p, d in ((a, V((-1, 0, 0))), (b, V((1, 0, 0)))):
            cut.append(cyl(p - d * 0.01, p + d, [(0, r * 0.9), (0.04, r * 0.88), (0.05, 0)], 11))
finish("Engine_Bark", merge(bark), "bark", 50)
finish("Engine_Cut", merge(cut), "cut", 30)
for s in (-1, 1):                                         # the hook for the first wagon
    IRON.append(cyl((W0 - 0.1, 2.5 + 0.9, s * 1.9), (W0 - 3, 3.4, s * 1.9), [(0, 0.3), (0.3, 0.24), (0.5, 0.24), (0.5, 0.52), (0.6, 0.54), (0.68, 0.4), (0.74, 0)], 16))
OAK.append(timber((W0 - 0.25, 3.6, -4.2), (W0 - 0.25, 3.6, 4.2), 0.6, 1.0, bev=0.08, n=6))

finish("Engine_Oak", merge(OAK), "oak", 34)
finish("Engine_Post", merge(POST), "post", 34)
finish("Engine_Wheels", merge(OAKW), "oak", 34)
finish("Engine_Iron", merge(UPPER), "iron", 40)
finish("Engine_Ironwork", merge(IRON), "iron", 40)
finish("Engine_Rivets", merge(IRON2), "iron", 50)
finish("Engine_Tyres", merge(IRONW), "iron", 34)
finish("Engine_Bronze", merge(BRONZE), "bronze", 42)
finish("Engine_Glow", merge(GLOW), "glow", 30)
finish("Engine_Cloth", merge(CLOTH + [CLOTH_SIGN]), "cloth", 50)
finish("Engine_Trim", merge(TRIM), "trim", 40)

# =========================================================================================================================
# A WAGON: x from -9.9 to 9.9, open toward +Z, its floor 3.15 above the rails
# =========================================================================================================================
OAK, POST, BOARD, IRON, BRONZE, CLOTH, TRIM = [], [], [], [], [], [], []
HALF, ZF, ZN, FLOOR = 9.9, -3.72, 4.02, 3.15              # half its length; the far and the near row of posts; the floor
for s in (-1, 1):
    OAK.append(timber((-HALF - 0.2, 2.42, s * 3.42), (HALF + 0.2, 2.42, s * 3.42), 0.56, 0.82, bev=0.07, n=9, worn=0.025))
for x in (-9.8, -4.0, 0.0, 4.0, 9.8):
    OAK.append(timber((x, 2.4, -3.3), (x, 2.4, 3.3), 0.5, 0.66, bev=0.06, n=3))
cut_at = [-2.2, 3.4, 0.4, -4.6, 2.0, -1.0, 4.6, -3.2, 1.2]
for k in range(9):                                        # the floor, boards along the wagon, two to a row
    z = -3.92 + 0.913 * (k + 0.5)
    for a, b in ((-HALF, cut_at[k] - 0.02), (cut_at[k] + 0.02, HALF)):
        BOARD.append(timber((a, FLOOR - 0.15 + random.uniform(-0.012, 0.012), z), (b, FLOOR - 0.15 + random.uniform(-0.012, 0.012), z), 0.88, 0.3, bev=0.035, n=4, worn=0.01))
IRON.append(timber((-HALF, FLOOR - 0.17, 4.33), (HALF, FLOOR - 0.17, 4.33), 0.08, 0.34, bev=0.02, n=6, worn=0.005))   # the lip toward the platform
for k in range(12):
    IRON.append(stud((-HALF + 0.6 + k * 1.69, FLOOR - 0.17, 4.36), (0, 0, 1), 0.075, 0.06))
for x in (-6.9, 6.9):                                     # wheels, axles, their boxes and springs
    for s in (-1, 1):
        pull((OAK, IRON, BRONZE), cartwheel(x, s * 2.66, 1.35, 9, s, random.uniform(0, 1)))
        IRON.append(box((x, 1.35, s * 3.42), (0.75, 0.72, 0.42)))
        IRON.append(bent([(x - 1.7, 2.02, s * 3.42), (x - 0.9, 1.86, s * 3.42), (x, 1.76, s * 3.42), (x + 0.9, 1.86, s * 3.42), (x + 1.7, 2.02, s * 3.42)], 0.3, 0.13, side=(0, 0, 1), bev=0.02))
    IRON.append(rod((x, 1.35, -3.5), (x, 1.35, 3.5), 0.17, 8))
EAVE = 10.1
POSTX = (-9.6, -4.8, 0.0, 4.8, 9.6)
for x in POSTX:                                           # the far side: posts, four lying boards, a rail
    POST.append(timber((x, 2.1, ZF), (x, EAVE, ZF), 0.42, 0.42, up=(1, 0, 0), bev=0.06, n=5))
for x in (-9.6, 9.6):
    POST.append(timber((x, 2.1, ZN), (x, EAVE, ZN), 0.42, 0.42, up=(1, 0, 0), bev=0.06, n=5))
for k in range(4):
    y = FLOOR + 0.42 + k * 0.79
    OAK.append(timber((-HALF, y, ZF + 0.08), (HALF, y, ZF + 0.08), 0.17, 0.76, bev=0.03, n=8, worn=0.018))
    for x in (-9.66, 9.66):
        OAK.append(timber((x, y, ZF), (x, y, ZN), 0.17, 0.76, bev=0.03, n=4, worn=0.018))
OAK.append(timber((-HALF - 0.05, FLOOR + 3.26, ZF + 0.02), (HALF + 0.05, FLOOR + 3.26, ZF + 0.02), 0.5, 0.2, bev=0.05, n=8, worn=0.015))
for x in (-9.66, 9.66):
    OAK.append(timber((x, FLOOR + 3.26, ZF - 0.1), (x, FLOOR + 3.26, ZN + 0.12), 0.46, 0.2, bev=0.05, n=4, worn=0.015))
for x in POSTX:                                           # iron straps over the boards, within and without
    for z, s in ((ZF - 0.24, -1),):
        for y in (FLOOR + 0.5, FLOOR + 2.7):
            a, b = max(x - 0.62, -9.86), min(x + 0.62, 9.86)
            IRON.append(timber((a, y, z), (b, y, z), 0.05, 0.24, bev=0.012, n=1, worn=0))
            for q in (a + 0.16, (a + b) / 2, b - 0.16):
                IRON.append(stud((q, y, z - 0.02), (0, 0, s), 0.07, 0.06))
for k in range(4):
    x = -7.2 + k * 4.8
    IRON.append(timber((x, FLOOR + 0.12, ZF + 0.19), (x, FLOOR + 3.14, ZF + 0.19), 0.26, 0.05, up=(0, 0, 1), bev=0.012, n=1, worn=0))
    for y in (0.42, 1.21, 2.0, 2.79):
        IRON.append(stud((x, FLOOR + y, ZF + 0.21), (0, 0, 1), 0.075, 0.06))
for sx in (-1, 1):                                        # ... and at the ends, seen from the next wagon
    for z in (-1.9, 0.15, 2.2):
        IRON.append(timber((sx * 9.77, FLOOR + 0.1, z), (sx * 9.77, FLOOR + 3.14, z), 0.26, 0.05, up=(1, 0, 0), bev=0.012, n=1, worn=0))
        for y in (0.42, 1.21, 2.0, 2.79):
            IRON.append(stud((sx * 9.79, FLOOR + y, z), (sx, 0, 0), 0.075, 0.06))
    # a small targe and a drawbar with its ring
    for z in (-1.9, 1.9):
        IRON.append(cyl((sx * 9.95, 2.42, z), (sx * 12, 2.42, z), [(0, 0.28), (0.24, 0.2), (0.42, 0.2), (0.42, 0.44), (0.5, 0.46), (0.57, 0.34), (0.62, 0)], 14))
    IRON.append(timber((sx * 9.9, 2.35, 0), (sx * 10.75, 2.35, 0), 0.22, 0.26, bev=0.04, n=1, worn=0))
    IRON.append(tube([(sx * 10.9 + 0.22 * cos(a), 2.35, 0.22 * sin(a)) for a in [k / 12 * tau for k in range(13)]], [0.065] * 13, 6, cap=False))
for z in (ZF, ZN):                                        # the plates the hoops stand in
    OAK.append(timber((-HALF - 0.15, EAVE + 0.12, z), (HALF + 0.15, EAVE + 0.12, z), 0.42, 0.4, bev=0.055, n=8, worn=0.018))
for x, s in ((-9.6, 1), (9.6, -1)):                       # knees at the corners: bent oak
    for z in (ZF, ZN):
        POST.append(bent([(x + s * 0.16, 7.7, z), (x + s * 0.34, 8.6, z), (x + s * 0.85, 9.45, z), (x + s * 1.75, 10.0, z)], 0.26, 0.24, side=(0, 0, 1), bev=0.04))
    POST.append(bent([(x, 7.9, ZF + 0.16), (x, 8.7, ZF + 0.34), (x, 9.45, ZF + 0.85), (x, 9.95, ZF + 1.7)], 0.24, 0.22, side=(1, 0, 0), bev=0.04))
    POST.append(bent([(x, 7.9, ZN - 0.16), (x, 8.7, ZN - 0.34), (x, 9.45, ZN - 0.85), (x, 9.95, ZN - 1.7)], 0.24, 0.22, side=(1, 0, 0), bev=0.04))
MID, SPAN, RISE = (ZF + ZN) / 2, (ZN - ZF) / 2, 2.55


def over(t, lift=0.0):
    """the bend of the hoops, t from 0 (far) to 1 (near)"""
    a = pi * t
    return V((0, EAVE + 0.2 + (RISE + lift) * sin(a) ** 0.85, MID - (SPAN + lift) * cos(a)))


for x in POSTX:
    POST.append(bent([over(k / 18) + V((x, 0, 0)) for k in range(19)], 0.3, 0.2, side=(1, 0, 0), bev=0.03))
OAK.append(timber((-HALF, EAVE + 0.05 + RISE, MID), (HALF, EAVE + 0.05 + RISE, MID), 0.24, 0.2, bev=0.04, n=8, worn=0.012))


def cover(u, v):
    """the linen, lying on the hoops and sinking a little between them"""
    x = -HALF - 0.45 + (2 * HALF + 0.9) * u
    near = min(abs(x - p) for p in POSTX)
    sag = 0.2 * (1 - math.exp(-(near / 1.1) ** 2)) * sin(pi * min(max(v, 0.02), 0.98)) ** 0.5
    p = over(v, 0.17 - sag)
    p.y += 0.035 * noise.noise(V((x * 0.9, v * 6, 3)))
    return V((x, p.y, p.z))


def solid_sheet(fn, nu, nv, t):
    bm = grid_surface(fn, nu, nv)
    return thicken(bm, t)


finish("Wagon_Linen", solid_sheet(cover, 46, 22, 0.05), "linen", 60)
SC = 14                                                   # the dags along a side: the pointed tabs of a tournament tent


def dag(k):
    """how far a tab hangs at k of its breadth: straight sides, then in to a point"""
    m = abs(2 * k - 1)
    return 0.0 if m > 0.94 else 0.42 + 0.58 * min(1, (0.94 - m) / 0.86)


for z0, s in ((ZF - 0.2, -1), (ZN + 0.2, 1)):
    def edge(u):
        return 0.5 + 0.62 * dag((u * SC) % 1)

    def hang(u, v, z0=z0, s=s):
        x = -HALF - 0.42 + (2 * HALF + 0.84) * u
        return V((x, EAVE + 0.4 - edge(u) * v, z0 + s * (0.05 + 0.05 * sin(u * 61) * v)))
    nu = SC * 16
    CLOTH.append(solid_sheet(hang, nu, 3, 0.04))
    TRIM.append(tube([hang(k / nu, 1.0) for k in range(nu + 1)], [0.042] * (nu + 1), 5))
    TRIM.append(timber(hang(0, 0.1) + V((0, 0, s * 0.03)), hang(1, 0.1) + V((0, 0, s * 0.03)), 0.05, 0.14, bev=0.015, n=6, worn=0.004))
for sx in (-1, 1):                                        # and round the two ends, along the bend
    def gable(u, v, sx=sx):
        p = over(u, 0.2)
        d = V((0, EAVE - 1.2 - p.y, MID - p.z)).normalized()
        return V((sx * (HALF + 0.44), 0, 0)) + p + d * (0.28 + 0.42 * dag((u * 9) % 1)) * v
    CLOTH.append(solid_sheet(gable, 144, 2, 0.04))
    TRIM.append(tube([gable(k / 144, 1.0) for k in range(145)], [0.036] * 145, 5))
finish("Wagon_Oak", merge(OAK), "oak", 34)
finish("Wagon_Post", merge(POST), "post", 34)
finish("Wagon_Boards", merge(BOARD), "board", 34)
finish("Wagon_Iron", merge(IRON), "iron", 40)
finish("Wagon_Bronze", merge(BRONZE), "bronze", 42)
finish("Wagon_Cloth", merge(CLOTH), "cloth", 60)
finish("Wagon_Trim", merge(TRIM), "trim", 50)

markers("Train", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
    lo = [min(R(v.co)[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(R(v.co)[i] for v in ob.data.vertices) for i in range(3)]
    print(f"{ob.name:16} {tris[ob.name]:6} tris  {lo[0]:.1f}..{hi[0]:.1f}  {lo[1]:.1f}..{hi[1]:.1f}  {lo[2]:.1f}..{hi[2]:.1f}")
print("TOTAL", sum(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "train.glb"), export_format="GLB", export_apply=True, export_animations=False)

if "--no-photo" not in argv:
    photograph = sheets(OUT, ("Train_M0", "Train_MX", "Train_MY"))
    for l in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        l.location = l.location * 2.4
        l.data.energy *= 6.5
        l.data.size *= 2
    E = [("Engine", (0, 0, 0), 0)]
    photograph("engine_front", E, (34, 11, 25), (1.5, 7, 0), res=(1600, 1000), lens=42)
    photograph("engine_side", E, (0, 9, 52), (0, 7.4, 0), res=(1700, 850), lens=40)
    photograph("engine_nose", E, (31, 8.5, 9), (14, 6.5, 0), res=(1300, 1000), lens=36)
    photograph("engine_cab", E, (-24, 12, 24), (-11, 7.5, 0), res=(1500, 1000), lens=38)
    W = [("Wagon", (0, 0, 0), 0)]
    photograph("wagon", W, (15, 9.5, 24), (0, 6, 0), res=(1600, 950), lens=36)
    photograph("wagon_far", W, (-17, 7, -22), (0, 6, 0), res=(1600, 950), lens=36)
    photograph("train", E + [("Wagon", (-31.9, 0, 0), 0), ("Wagon", (-53.5, 0, 0), 0)], (30, 14, 44), (-14, 6, 0), res=(1800, 800), lens=32)
print("DONE", len(made))
