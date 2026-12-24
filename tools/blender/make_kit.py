"""
make_kit.py - the soldiers' kit, modelled: what the dead wear and what a player carries (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_kit.py -- <out_dir> [render]

It replaces ServerStorage.Assets.UndeadKitField (tools/BuildUndeadKit, 2026-10-20), whose pieces were unions of small
cubes: from three studs a helmet was a flight of steps, and the player's own spear and bow are made of the same pieces.
Every piece here is built IN THE FRAME OF THE OLD ONE (its pivot, its axes, its size), with the same name and the same
names for its materials, so everything that places a piece (Domain/GearModels, configs/Gear, tools/zombie) places these:

  weapons   the grip at the origin, the business end along +X
  headgear  the head's frame: x right, y up, the face to -Z; helm_kettle's origin is the middle of its brim
  torso_*   the torso's frame; vambrace / greave: the limb's length along Y (+Y toward the body), the outside to -Z
  shield    the face to -Z, the point down

Objects are named <piece>__<material>; three markers (Kit_M0, MX, MY) give the frame back in Studio (tools/zombie/Kit).
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(argv[0])
os.makedirs(OUT, exist_ok=True)
random.seed(1224)
bpy.ops.wm.read_factory_settings(use_empty=True)

M = {
    "steel": material("steel", srgb(120, 120, 122), 1, 0.42), "iron": material("iron", srgb(72, 70, 68), 1, 0.5),
    "leather": material("leather", srgb(58, 38, 26), 0, 0.8), "wood": material("wood", srgb(120, 90, 60), 0, 0.7),
    "cloth": material("cloth", srgb(52, 50, 48), 0, 0.95), "brass": material("brass", srgb(140, 108, 56), 1, 0.45),
    "mail": material("mail", srgb(96, 96, 100), 1, 0.55), "paint": material("paint", srgb(70, 24, 30), 0, 0.75),
    "bone": material("bone", srgb(180, 170, 145), 0, 0.6), "feather": material("feather", srgb(84, 80, 74), 0, 0.95),
    "soil": material("soil", srgb(56, 44, 34), 0, 1), "marker": material("marker", (1, 0, 1), 0, 1),
}
TAU = 2 * math.pi


def put(piece, mat, bms, smooth=True):
    ob = new_obj(f"{piece}__{mat}", merge(bms) if isinstance(bms, list) else bms, M[mat], smooth)
    # hard edges stay hard: a plate's rim is not a balloon
    ob.data.set_sharp_from_angle(angle=math.radians(38))
    return ob


def dent(bm, amount, scale=3.0, seed=0.0):
    """Hammered and knocked about: the surface moved a hair along its normals."""
    bm.normal_update()
    moves = [(v, v.normal * amount * noise.noise(v.co * scale + Vector((seed, seed * 1.7, seed * 0.3)))) for v in bm.verts]
    for v, d in moves:
        v.co += d
    return bm


def rivet(at, normal, r=0.022):
    """A low dome of 16 triangles standing on a surface."""
    n = Vector(normal).normalized()
    a = n.orthogonal().normalized()
    b = n.cross(a)
    bm = bmesh.new()
    rings = []
    for rr, h in ((1.0, 0.0), (0.72, 0.55)):
        rings.append([bm.verts.new(B(Vector(at) + (a * math.cos(TAU * k / 6) + b * math.sin(TAU * k / 6)) * r * rr + n * h * r)) for k in range(6)])
    top = bm.verts.new(B(Vector(at) + n * r * 0.8))
    for k in range(6):
        bm.faces.new((rings[0][k], rings[0][(k + 1) % 6], rings[1][(k + 1) % 6], rings[1][k]))
        bm.faces.new((rings[1][k], rings[1][(k + 1) % 6], top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def ring_tube(fn, n, r, seg=6):
    """A closed tube along fn(t), t 0..1 (a rolled edge)."""
    return tube([Vector(fn(k / n)) for k in range(n + 1)], [r] * (n + 1), seg, cap=False)


def lerp(a, b, t):
    return a + (b - a) * t


def curve(points, t):
    """Smooth interpolation of [(x, y), ...] at x = t."""
    if t <= points[0][0]:
        return points[0][1]
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        if t <= x1:
            k = (t - x0) / (x1 - x0)
            k = k * k * (3 - 2 * k)
            return y0 + (y1 - y0) * k
    return points[-1][1]


def shell_y(rx, rz, y0, y1, a0, a1, t, nu, nv, k=2.0, bulge=None):
    """A plate round the Y axis from angle a0 to a1 (0 = the front, -Z), radii as functions of v (0 at y0)."""
    def f(u, v):
        a = a0 + (a1 - a0) * u
        s, c = math.sin(a), math.cos(a)
        x = rx(v) * math.copysign(abs(s) ** (2 / k), s)
        z = -rz(v) * math.copysign(abs(c) ** (2 / k), c)
        p = Vector((x, y0 + (y1 - y0) * v, z))
        return p + (bulge(u, v) if bulge else Vector((0, 0, 0)))
    return thicken(grid_surface(f, nu, nv), t)


# ================================================================================================================ heads
def helm_kettle():
    P = "helm_kettle"
    prof = [(0.0, 0.84), (0.012, 0.82), (0.075, 0.66), (0.135, 0.50), (0.17, 0.445), (0.24, 0.432), (0.36, 0.40), (0.47, 0.33), (0.555, 0.225), (0.605, 0.11), (0.624, 0.0)]
    n = 40
    def f(u, v):
        i = v * (len(prof) - 1)
        k = min(int(i), len(prof) - 2)
        y, r = lerp(prof[k][0], prof[k + 1][0], i - k), lerp(prof[k][1], prof[k + 1][1], i - k)
        a = TAU * u
        brim = max(0.0, (r - 0.45) / 0.39)
        y -= 0.05 * brim * (0.5 - 0.5 * math.cos(2 * a))        # the brim droops at the sides
        keel = 0.020 * math.exp(-(math.sin(a) / 0.10) ** 2) * min(1, r / 0.2) * (1 - brim)
        return Vector(((r + keel * 0) * math.sin(a) * (0.93 if r < 0.46 else lerp(0.93, 1.0, brim)), y + keel * (1 if r < 0.42 else 0), -(r + keel) * math.cos(a)))
    bowl = thicken(grid_surface(f, n, 24, closed_u=True), 0.020)
    dent(bowl, 0.020, 3.2, 4.0)
    rim = ring_tube(lambda t: (0.84 * math.sin(TAU * t), -0.05 * (0.5 - 0.5 * math.cos(2 * TAU * t)) + 0.002, -0.84 * math.cos(TAU * t)), 44, 0.018)
    put(P, "steel", [bowl, rim])
    band = shell_y(lambda v: 0.422, lambda v: 0.452, 0.165, 0.235, 0, TAU, 0.012, 40, 1)
    riv = [rivet((0.424 * math.sin(a), 0.20, -0.455 * math.cos(a)), (math.sin(a), 0, -math.cos(a)), 0.021) for a in [TAU * k / 18 for k in range(18)]]
    comb = tube([Vector((0, 0.17 + 0.462 * math.sin(t * math.pi), -0.45 * math.cos(t * math.pi))) for t in [k / 14 for k in range(15)]], [0.017] * 15, 6)
    put(P, "iron", [band, comb] + riv)
    strap = [Vector(p) for p in ((-0.385, 0.16, -0.06), (-0.375, -0.02, -0.10), (-0.325, -0.22, -0.16), (-0.20, -0.42, -0.26), (0, -0.485, -0.32), (0.20, -0.42, -0.26), (0.325, -0.22, -0.16), (0.375, -0.02, -0.10), (0.385, 0.16, -0.06))]
    bm = tube(strap, [0.03] * 9, 6)
    put(P, "leather", bm)


def helm_nasal():
    P = "helm_nasal"
    rx = lambda v: curve([(0, 0.408), (0.25, 0.404), (0.5, 0.345), (0.75, 0.215), (0.92, 0.085), (1, 0.012)], v)
    rz = lambda v: rx(v) * 1.135
    y0, y1 = 0.10, 0.775
    bowl = shell_y(rx, rz, y0, y1, 0, TAU, 0.018, 40, 14)
    dent(bowl, 0.016, 3.5, 9.0)
    brow = shell_y(lambda v: 0.424, lambda v: 0.480, 0.085, 0.185, 0, TAU, 0.016, 40, 1)
    put(P, "steel", bowl)
    parts = [brow]
    # four bands from the brow to the crown, their rivets, a button on top
    for q in range(4):
        a = q * math.pi / 2
        w = 0.105
        def rib(u, v, a=a):
            vv = v * 0.93
            r1, r2 = rx(vv) + 0.014, rz(vv) + 0.014
            da = (u - 0.5) * w * (1 - 0.45 * v) / max(r1, 0.10)
            return Vector((r1 * math.sin(a + da), y0 + (y1 - y0) * vv + 0.006, -r2 * math.cos(a + da)))
        parts.append(thicken(grid_surface(rib, 3, 12), 0.013))
        for k in range(5):
            v = 0.14 + 0.17 * k
            for s in (-0.30, 0.30):
                p, p2 = rib(0.5 + s, v), rib(0.5 + s, v + 0.02)
                nrm = Vector((p.x, 0.35 * (0.2 + v), p.z)).normalized()
                parts.append(rivet(p, nrm, 0.013))
    for k in range(16):
        a = TAU * (k + 0.5) / 16
        parts.append(rivet((0.426 * math.sin(a), 0.135, -0.482 * math.cos(a)), (math.sin(a), 0, -math.cos(a)), 0.016))
    parts.append(ball((0, 0.776, 0), 0.036, 10, (1, 0.8, 1)))
    # the nasal: a bar down over the nose, ridged, a little wider at its end
    def nas(u, v):
        x = (u - 0.5) * (0.105 + 0.055 * v ** 3)
        return Vector((x, 0.17 - 0.42 * v, -0.487 - 0.055 * math.sin(min(1, v * 1.15) * math.pi * 0.62) - 0.022 * (1 - abs(u - 0.5) * 2)))
    parts.append(thicken(grid_surface(nas, 4, 10), 0.022))
    put(P, "iron", parts)


def coif_mail():
    P = "coif_mail"
    # half-widths down the coif: skull, cheeks, neck, over the shoulders, the hem
    ys = [0.545, 0.53, 0.47, 0.36, 0.20, 0.02, -0.16, -0.32, -0.42, -0.475, -0.515, -0.56, -0.66, -0.80]
    hx = [0.02, 0.12, 0.25, 0.345, 0.392, 0.392, 0.375, 0.335, 0.345, 0.46, 0.66, 0.815, 0.90, 0.925]
    hf = [0.02, 0.14, 0.29, 0.40, 0.452, 0.462, 0.460, 0.445, 0.430, 0.445, 0.475, 0.505, 0.535, 0.555]
    hb = [0.02, 0.15, 0.31, 0.43, 0.485, 0.470, 0.400, 0.335, 0.335, 0.400, 0.455, 0.490, 0.515, 0.535]
    n = len(ys) - 1
    N = 34
    def at(a, v):
        i = min(v * n, n - 1e-6)
        k = int(i)
        t = i - k
        y, x, zf, zb = (lerp(q[k], q[k + 1], t) for q in (ys, hx, hf, hb))
        s, c = math.sin(a), math.cos(a)
        kk = 2.0 if y > -0.45 else 3.0
        z = zf if c > 0 else zb
        fold = 0.018 * math.sin(a * 9 + 1.3) * max(0.0, min(1.0, (-0.47 - y) / 0.2)) + 0.010 * math.sin(a * 5) * max(0.0, min(1, (0.1 - y) / 0.3))
        return Vector(((x + fold) * math.copysign(abs(s) ** (2 / kk), s), y - 0.05 * max(0, (-0.6 - y)) * math.sin(a * 13), -(z + fold) * math.copysign(abs(c) ** (2 / kk), c)))
    def y_of(v):
        i = min(v * n, n - 1e-6)
        k = int(i)
        return lerp(ys[k], ys[k + 1], i - k)
    def open_at(v):  # half the angle of the face's opening
        q = (y_of(v) + 0.105) / 0.330
        return 0.80 * math.sqrt(max(0.0, 1 - q * q))
    bm = thicken(grid_surface(lambda u, v: at(lerp(open_at(v), TAU - open_at(v), u), v), 46, 34), 0.022)
    # the rolled edge of the opening
    edge = []
    vs = [k / 400 for k in range(401) if open_at(k / 400) > 0]
    pick = [vs[int(i * (len(vs) - 1) / 13)] for i in range(14)]
    for v in pick:
        edge.append(at(open_at(v), v))
    for v in reversed(pick):
        edge.append(at(-open_at(v), v))
    edge.append(edge[0])
    put(P, "mail", [bm, tube(edge, [0.020] * len(edge), 6, cap=False)])


# =============================================================================================================== bodies
def body_shell(w, d, y0, y1, neck, belly=0.0, k=3.4, nu=52, nv=26):
    """A closed chest: rounded box below, sloped shoulders, a neck hole closed at `neck` = (half x, half z)."""
    H = y1 - y0
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        t = max(0.0, (v - 0.80) / 0.20)                                       # the last fifth goes in over the shoulders
        t2 = t * t * (3 - 2 * t)
        y = y0 + H * (v / 0.80 * 0.90 if v < 0.80 else 0.90 + 0.10 * math.sin(t * math.pi / 2))
        q = min(1, v / 0.8)
        waist = 1 - 0.075 * math.exp(-((q - 0.18) / 0.22) ** 2) + 0.02 * math.exp(-((q - 0.0) / 0.1) ** 2)
        ww, dd = lerp(w * waist, neck[0], t2), lerp(d * (waist * 0.5 + 0.5), neck[1], t2)
        x = ww * math.copysign(abs(s) ** (2 / k), s)
        z = -dd * math.copysign(abs(c) ** (2 / k), c)
        if c > 0:
            z -= (0.035 * math.exp(-((q - 0.68) / 0.26) ** 2) + belly * math.exp(-((q - 0.22) / 0.2) ** 2)) * (1 - (x / w) ** 2) * (1 - t2)
        return Vector((x, y, z))
    return f


def torso_hauberk():
    P = "torso_hauberk"
    f = body_shell(0.915, 0.440, -0.80, 0.72, (0.30, 0.26), 0.02)
    def g(u, v):
        p = f(u, v)
        fold = 0.012 * math.sin(p.x * 13 + 2.2 * math.sin(p.y * 3)) * max(0, 1 - (v / 0.45)) + 0.016 * max(0, 1 - v / 0.08)
        c = Vector((p.x, 0, p.z)).normalized() if abs(p.x) + abs(p.z) > 1e-4 else Vector((0, 0, 0))
        return p + c * fold
    bm = grid_surface(g, 64, 30, closed_u=True, cap=True)
    put(P, "mail", bm)
    collar = [shell_y(lambda v: 0.30 + 0.02 * v, lambda v: 0.27 + 0.02 * v, 0.70, 0.80, 0, TAU, 0.022, 24, 2)]
    put(P, "leather", collar)


def torso_brigandine():
    P = "torso_brigandine"
    # overlapping rows of small plates under cloth: the cloth shows their edges, the brass rivets hold them
    f = body_shell(0.905, 0.430, -0.80, 0.70, (0.31, 0.27), 0.0)
    rows = 8
    def g(u, v):
        p = f(u, v)
        if v < 0.80:
            q = v / 0.80 * rows
            fr = q - math.floor(q)
            step = 0.017 * (1 - fr) ** 1.5 * min(1, fr / 0.06)               # each row stands proud at its lower edge
            seam = 0.0
            c = Vector((p.x * 0.4, 0, p.z)).normalized()
            p = p + c * (step - seam)
        return p
    bm = grid_surface(g, 56, 56, closed_u=True, cap=True)
    put(P, "cloth", bm)
    riv = []
    for r in range(rows):
        v = (r + 0.16) / rows * 0.80
        for k in range(40):
            for off in ((0.5,) if r % 2 else (0.0,)):
                u = (k + off) / 40
                p, pu, pv = g(u, v), g(u + 0.004, v), g(u, v + 0.006)
                nrm = (pu - p).cross(pv - p)
                out = Vector((p.x, 0, p.z))
                if nrm.dot(out) < 0:
                    nrm = -nrm
                if nrm.length < 1e-9:
                    nrm = out
                if abs(p.z) < 0.16:                                              # none under the arms
                    continue
                riv.append(rivet(p, nrm, 0.0135))
    put(P, "brass", riv)
    straps = []
    for s in (-1, 1):
        def st(u, v, s=s):
            a = lerp(-0.40, 0.40, v)
            return Vector((s * (0.52 + 0.11 * (u - 0.5)), 0.735 - 0.55 * a * a, a * 1.0))
        straps.append(thicken(grid_surface(st, 2, 12), 0.022))
    straps.append(shell_y(lambda v: 0.31, lambda v: 0.28, 0.68, 0.76, 0, TAU, 0.022, 24, 1))
    put(P, "leather", straps)
    put(P, "iron", [rivet((s * 0.52, 0.64, -0.425), (0, 0.4, -1), 0.034) for s in (-1, 1)])


def limb_plate(P, r0, r1, y0, y1, spread, ridge, flare):
    """vambrace / greave: a gutter of plate on the outside (-Z), two straps with buckles round the back."""
    rr = lambda v: lerp(r0, r1, v) + flare[0] * math.exp(-(v / 0.10) ** 2) + flare[1] * math.exp(-((1 - v) / 0.14) ** 2)
    def bulge(u, v):
        return Vector((0, 0, -ridge * math.exp(-((u - 0.5) / 0.055) ** 2)))
    plate = shell_y(rr, lambda v: rr(v) * 1.04, y0, y1, -spread, spread, 0.022, 22, 12, 2.0, bulge)
    dent(plate, 0.012, 5.0, 2.0)
    rims = []
    for v in (0.0, 1.0):
        rims.append(tube([Vector((rr(v) * math.sin(a), lerp(y0, y1, v), -rr(v) * 1.04 * math.cos(a) - ridge * math.exp(-((a / (2 * spread)) / 0.055) ** 2))) for a in [lerp(-spread, spread, k / 16) for k in range(17)]], [0.014] * 17, 6))
    riv = []
    straps, buckles = [], []
    for v in (0.24, 0.74):
        y, r = lerp(y0, y1, v), rr(v)
        a0, a1 = spread - 0.18, TAU - spread + 0.18
        straps.append(shell_y(lambda q, r=r: r + 0.012, lambda q, r=r: r * 1.04 + 0.012, y - 0.045, y + 0.045, a0, a1, 0.014, 14, 1))
        for a in (a0 + 0.06, a1 - 0.06):
            riv.append(rivet(((r + 0.026) * math.sin(a), y, -(r * 1.04 + 0.026) * math.cos(a)), (math.sin(a), 0, -math.cos(a)), 0.020))
        a = lerp(a0, a1, 0.26)
        buckles.append(box(((r + 0.030) * math.sin(a), y, -(r * 1.04 + 0.030) * math.cos(a)), (0.075, 0.115, 0.014), Matrix.Rotation(-a, 3, "Y")))
    put(P, "steel", [plate] + rims)
    put(P, "leather", straps)
    put(P, "iron", riv + buckles)


def vambrace():
    limb_plate("vambrace", 0.232, 0.262, -0.37, 0.33, 1.95, 0.010, (0.030, 0.012))


def greave():
    limb_plate("greave", 0.262, 0.286, -0.44, 0.42, 1.80, 0.022, (0.016, 0.030))


def pauldron(side):
    P = "pauldron_r" if side > 0 else "pauldron_l"
    rx, ry, rz = 0.455, 0.352, 0.450
    out, rims, riv = [], [], []
    bands = [(132, 58, 1.0), (66, 38, 0.975), (46, 17, 0.955), (25, -8, 0.935)]
    for i, (d0, d1, s) in enumerate(bands):
        def f(u, v, d0=d0, d1=d1, s=s):
            th = math.radians(lerp(d0, d1, v))
            ph = lerp(-1.42, 1.42, u)
            lift = 0.022 * v ** 3
            k = s + lift
            return Vector((side * rx * k * math.cos(th) * math.cos(ph) ** 0.75 - side * 0.02, ry * k * math.sin(th) * math.cos(ph) ** 0.75 + 0.0, rz * k * math.sin(ph)))
        pl = thicken(grid_surface(f, 18, 8 if i == 0 else 4), 0.018)
        out.append(dent(pl, 0.010, 4.0, 3.0 + i))
        rims.append(tube([f(k / 16, 1.0) for k in range(17)], [0.013] * 17, 6))
        for u in (0.10, 0.90):
            p = f(u, 0.45)
            riv.append(rivet(p, p.normalized(), 0.017))
    rims.append(tube([f0 for f0 in [Vector((side * rx * math.cos(math.radians(132)) * math.cos(lerp(-1.42, 1.42, k / 16)) ** 0.75 - side * 0.02, ry * math.sin(math.radians(132)) * math.cos(lerp(-1.42, 1.42, k / 16)) ** 0.75, rz * math.sin(lerp(-1.42, 1.42, k / 16)))) for k in range(17)]], [0.013] * 17, 6))
    put(P, "steel", out + rims)
    put(P, "iron", riv)


# =============================================================================================================== arms
def shield_kite():
    P = "shield_kite"
    top, low, W = 0.74, -2.10, 0.835
    def half(y):
        if y > 0.02:
            return W * math.sqrt(max(0.0, 1 - ((y - 0.02) / 0.735) ** 2)) ** 0.9
        t = (0.02 - y) / (0.02 - low)
        return W * (1 - t ** 1.75) ** 0.86
    def zc(x):
        return -0.245 + 0.27 * (x / W) ** 2
    def face(u, v, off=0.0, s=1.0):
        y = lerp(top, low, 0.5 - 0.5 * math.cos(math.pi * v))
        y2 = lerp(-0.45, y, s)
        x = half(y) * (u * 2 - 1) * s
        return Vector((x, y2, zc(x) - off))
    boards = thicken(grid_surface(lambda u, v: face(u, v), 22, 40), 0.055)
    # which side thicken() went is of no matter: both faces are boarded; the planks' joints are cut as shallow grooves
    for vtx in boards.verts:
        p = R(vtx.co)
        g = min(abs(((p.x / 0.278) + 0.5) % 1), abs(1 - ((p.x / 0.278) + 0.5) % 1))
        if g < 0.06:
            p.z += 0.006 if p.z < zc(p.x) else -0.004
            vtx.co = B(p)
    put(P, "paint", boards)
    rim, iron = [], []
    pts = [face(1, k / 40) for k in range(41)] + [face(0, k / 40) for k in range(40, -1, -1)]
    clean = [pts[0]]
    for p in pts[1:]:
        if (p - clean[-1]).length > 0.02:
            clean.append(p)
    if (clean[0] - clean[-1]).length > 0.02:
        clean.append(clean[0])
    rim = tube(clean, [0.036] * len(clean), 7, cap=False)
    # the boss and its flange, bands behind
    iron.append(lathe_y([(0.0, 0.23), (0.018, 0.225), (0.022, 0.165), (0.07, 0.150), (0.115, 0.095), (0.135, 0.0)], 22))
    boss = iron[0]
    for vtx in boss.verts:                                                         # lathe about Y -> about -Z
        p = R(vtx.co)
        vtx.co = B(Vector((p.x, p.z - 0.02, -0.250 - p.y)))
    iron += [rivet((0.195 * math.cos(a), 0.195 * math.sin(a) - 0.02, -0.268), (0, 0, -1), 0.020) for a in [TAU * k / 8 for k in range(8)]]
    n = 26
    for k in range(n):
        p = clean[int(k * (len(clean) - 1) / n)]
        c = Vector((0, -0.3, 0))
        q = p + (Vector((c.x, c.y, 0)) - Vector((p.x, p.y, 0))).normalized() * 0.075
        iron.append(rivet((q.x, q.y, zc(q.x) - 0.003), (0, 0, -1), 0.018))
    put(P, "iron", [rim] + iron)
    # the star of Asterfall round the boss, eight rays of worn brass
    rays = []
    for k in range(8):
        a = math.pi / 2 + k * math.pi / 4
        L = 0.60 if k % 2 == 0 else 0.44
        d, e = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        def ray(u, v, d=d, e=e, L=L):
            r = lerp(0.25, L, v)
            p = d * r + e * (u - 0.5) * 0.095 * (1 - v) + Vector((0, -0.02, 0))
            return Vector((p.x, p.y, zc(p.x) - 0.004 - 0.010 * (1 - abs(u - 0.5) * 2)))
        rays.append(thicken(grid_surface(ray, 2, 5), 0.008))
    put(P, "brass", rays)
    back = []
    for y, w in ((0.20, 0.30), (-0.42, 0.30)):
        back.append(tube([Vector((lerp(-w, w, k / 8), y, zc(lerp(-w, w, k / 8)) + 0.075 + 0.17 * math.sin(math.pi * k / 8))) for k in range(9)], [0.034] * 9, 6))
    put(P, "leather", back)
    put(P, "wood", [box((0, -0.10, -0.150), (0.09, 1.25, 0.05))])


def sword_arming():
    P = "sword_arming"
    L0, L1 = 0.30, 3.39
    w = lambda u: 0.118 * (1 - 0.42 * u) * (1 if u < 0.88 else max(0.0, 1 - ((u - 0.88) / 0.12) ** 1.6))
    b = blade(L0, L1, w, lambda u: 0.030 * (1 - 0.55 * u), lambda u: 0.55 if u < 0.62 else max(0.0, 0.55 * (1 - (u - 0.62) / 0.08)), 34)
    # a few nicks in the edge: it has been used for forty years
    for v in b.verts:
        p = R(v.co)
        if abs(p.y) > 0.045 and noise.noise(Vector((p.x * 6.0, 1.0 if p.y > 0 else 5.0, 0))) > 0.34:
            p.y *= 0.90
            v.co = B(p)
    put(P, "steel", b)
    guard = tube([Vector((0.255 + 0.055 * (abs(t) ** 2), t * 0.49, 0)) for t in [k / 6 - 1 for k in range(13)]], [0.030 + 0.012 * abs(k / 6 - 1) for k in range(13)], 8)
    pommel = ball((-0.335, 0, 0), 0.115, 16, (0.95, 1, 0.52))
    rimp = ring_tube(lambda t: (-0.335 + 0.107 * math.cos(TAU * t), 0.112 * math.sin(TAU * t), 0), 20, 0.018)
    collar = lathe_x([(0.215, 0.044), (0.225, 0.058), (0.255, 0.058)], 12)
    put(P, "iron", [guard, pommel, rimp, collar, box((0.275, 0, 0), (0.07, 0.17, 0.085))])
    grip = lathe_x([(-0.235, 0.040)] + [(-0.23 + 0.0125 * k, (0.050 + 0.008 * math.sin(math.pi * k / 36)) + (0.005 if k % 2 else -0.002)) for k in range(37)] + [(0.225, 0.040)], 12)
    put(P, "leather", grip)


def lathe_x(profile, seg=12):
    """Revolves (x, r) points about the X axis, closed at both ends."""
    bm = bmesh.new()
    rings = [[bm.verts.new(B((x, r * math.sin(TAU * k / seg), -r * math.cos(TAU * k / seg)))) for k in range(seg)] for x, r in profile]
    for i in range(len(rings) - 1):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def arrow():
    P = "arrow"
    put(P, "wood", lathe_x([(0.03, 0.024), (0.10, 0.027), (1.3, 0.0285), (2.42, 0.026), (2.50, 0.020)], 8))
    vanes = []
    for q in range(3):
        a = TAU * q / 3 + math.pi / 2
        d = Vector((0, math.sin(a), math.cos(a)))
        def vane(u, v, d=d):
            x = lerp(0.085, 0.555, u)
            h = 0.088 * min(1, (1 - u) * 2.4) ** 0.8 * min(1, u * 9) ** 0.6 * (0.93 + 0.07 * math.sin(u * 70))
            return Vector((x - 0.05 * v, 0, 0)) + d * (0.022 + h * v)
        vanes.append(thicken(grid_surface(vane, 16, 2), 0.006))
    put(P, "feather", vanes, smooth=False)
    binds = [lathe_x([(x0 + 0.012 * k, 0.030 + (0.004 if k % 2 else 0)) for k in range(6)], 8) for x0 in (0.045, 0.555, 2.44)]
    put(P, "paint", binds)
    put(P, "bone", [box((0.022, s * 0.019, 0), (0.05, 0.014, 0.034)) for s in (-1, 1)])
    head = section_loft([(2.44, [(0.030, 0.0), (0.0, 0.030), (-0.030, 0.0), (0.0, -0.030)]), (2.52, [(0.034, 0.0), (0.0, 0.026), (-0.034, 0.0), (0.0, -0.026)]),
                         (2.535, [(0.092, 0.0), (0.0, 0.022), (-0.092, 0.0), (0.0, -0.022)]), (2.62, [(0.070, 0.0), (0.0, 0.019), (-0.070, 0.0), (0.0, -0.019)]),
                         (2.73, [(0.032, 0.0), (0.0, 0.012), (-0.032, 0.0), (0.0, -0.012)]), (2.796, [(0.002, 0.0), (0.0, 0.002), (-0.002, 0.0), (0.0, -0.002)])])
    put(P, "steel", head, smooth=False)


def bow_long():
    P = "bow_long"
    def z_at(x):
        a = abs(x)
        return 0.268 * (a / 2.43) ** 2.1 if a <= 2.43 else 0.268 - 0.10 * (a - 2.43)   # past the nock the tips turn forward
    secs = []
    n = 56
    for i in range(n + 1):
        x = lerp(-2.58, 2.58, i / n)
        a = abs(x) / 2.58
        w = lerp(0.078, 0.030, a ** 1.35) * (0.86 if abs(x) < 0.30 else 1)
        t = lerp(0.066, 0.026, a ** 1.2) + (0.012 if abs(x) < 0.32 else 0)
        z = z_at(x) + 0.006 * noise.noise(Vector((x * 1.7, 0, 0)))
        ring = []
        for k in range(12):
            q = TAU * k / 12
            y, zz = math.sin(q), math.cos(q)
            zz = zz * (0.62 if zz < 0 else 1.0)                                   # flat to the back (-Z), round to the belly
            ring.append((w * y, z + t * zz))
        secs.append((x, ring))
    put(P, "wood", section_loft(secs))
    grip = []
    for k in range(27):
        x = -0.30 + 0.60 * k / 26
        r = 0.083 + (0.006 if k % 2 else 0)
        grip.append((x, [(r * math.sin(TAU * q / 12), 0.006 + r * 0.92 * math.cos(TAU * q / 12)) for q in range(12)]))
    put(P, "leather", section_loft(grip))
    horns = []
    for s in (-1, 1):
        horns.append(tube([Vector((s * 2.36, 0, z_at(2.36))), Vector((s * 2.44, 0, z_at(2.44))), Vector((s * 2.54, 0, z_at(2.54) - 0.008)), Vector((s * 2.62, 0, z_at(2.62) - 0.035))], [0.044, 0.045, 0.034, 0.010], 8))
        horns.append(lathe_x([(s * 0.315, 0.086), (s * 0.325, 0.094), (s * 0.345, 0.094), (s * 0.355, 0.080)], 12))
    put(P, "horn", horns)
    put(P, "bone", tube([Vector((lerp(-2.43, 2.43, k / 2), 0, 0.268)) for k in range(3)], [0.011] * 3, 5))


def quiver():
    P = "quiver"
    def f(u, v):
        a = TAU * u
        y = lerp(-0.80, 0.78, v)
        r = lerp(0.165, 0.228, v ** 0.8) + 0.004 * noise.noise(Vector((math.sin(a) * 2, y * 3, math.cos(a) * 2)))
        return Vector((r * math.sin(a), y, -r * 0.88 * math.cos(a)))
    body = thicken(grid_surface(f, 24, 10, closed_u=True), 0.016)
    floor = lathe_y([(-0.82, 0.0), (-0.82, 0.150), (-0.78, 0.168)], 24, 0.88)
    dark = lathe_y([(0.58, 0.0), (0.58, 0.20)], 24, 0.88)
    put(P, "leather", [body, floor, dark])
    bands = [shell_y(lambda v, r=r: r, lambda v, r=r: r * 0.88, y - 0.045, y + 0.045, 0, TAU, 0.014, 24, 1) for y, r in ((0.745, 0.242), (0.10, 0.218), (-0.70, 0.186))]
    bands.append(tube([Vector((0.02, 0.74, 0.21)), Vector((0.05, 0.60, 0.285)), Vector((0.05, 0.30, 0.30)), Vector((0.02, 0.10, 0.205))], [0.026] * 4, 6))
    put(P, "strap", bands)
    put(P, "brass", [rivet((0.243 * math.sin(a), 0.745, -0.214 * math.cos(a)), (math.sin(a), 0, -math.cos(a)), 0.017) for a in [TAU * k / 10 for k in range(10)]])


def spade():
    P = "spade"
    def half(x):
        return curve([(2.95, 0.05), (3.10, 0.30), (3.35, 0.385), (4.35, 0.375), (4.75, 0.27), (4.92, 0.07)], x)
    shaft = lathe_x([(0.03, 0.045)] + [(lerp(0.05, 3.05, k / 10), 0.060 + 0.006 * math.sin(k * 1.7)) for k in range(11)] + [(3.3, 0.052), (3.6, 0.020)], 10)
    cross = tube([Vector((0.06, -0.30, 0)), Vector((0.05, 0, 0)), Vector((0.06, 0.30, 0))], [0.048, 0.058, 0.048], 8)
    def bl(u, v, x0=2.96, x1=4.30):
        x = lerp(x0, x1, v)
        y = half(x) * (u * 2 - 1)
        return Vector((x, y, 0.045 * (y / 0.385) ** 2 - 0.02))
    board = thicken(grid_surface(bl, 10, 12), 0.050)
    put(P, "wood", [shaft, cross, board])
    shoe = thicken(grid_surface(lambda u, v: Vector((lerp(4.02 + 0.22 * (1 - (u * 2 - 1) ** 2) * -1 + 0.12, 4.92, v), (half(lerp(4.05, 4.92, v)) + 0.012) * (u * 2 - 1), 0.045 * ((half(lerp(4.05, 4.92, v))) * (u * 2 - 1) / 0.385) ** 2 - 0.040)), 14, 10), 0.075)
    dent(shoe, 0.014, 4.0, 1.0)
    put(P, "iron", [shoe] + [rivet((4.13, y, 0.03 * 0 - 0.046), (0, 0, -1), 0.022) for y in (-0.27, -0.1, 0.1, 0.27)])
    clods = []
    for k in range(7):
        clods.append(dent(ball((random.uniform(4.35, 4.80), random.uniform(-0.20, 0.20), 0.055), random.uniform(0.05, 0.10), 8, (1.3, 1, 0.45)), 0.03, 9.0, k * 3.0))
    put(P, "soil", clods)


def spear_shaft():
    P = "spear_shaft"
    r = lambda x: 0.088 + 0.012 * math.sin(math.pi * min(1, max(0, (x + 0.3) / 10.1)))
    put(P, "wood", lathe_x([(x, r(x) + 0.003 * noise.noise(Vector((x * 1.3, 3, 0)))) for x in [lerp(-0.05, 9.85, k / 30) for k in range(31)]], 12))
    wraps = []
    for x0, x1 in ((2.35, 3.85), (4.55, 6.05)):
        n = int((x1 - x0) / 0.045)
        prof = [(x0 - 0.01, 0.092)]
        for k in range(n + 1):
            prof.append((lerp(x0, x1, k / n), 0.112 + (0.006 if k % 2 else -0.001)))
        wraps.append(lathe_x(prof + [(x1 + 0.01, 0.092)], 12))
    put(P, "leather", wraps)
    iron = [lathe_x([(-0.30, 0.004), (-0.24, 0.034), (-0.06, 0.092), (-0.04, 0.104), (0.30, 0.108), (0.33, 0.100)], 12)]
    iron += [lathe_x([(x - 0.035, 0.102), (x - 0.028, 0.120), (x + 0.028, 0.120), (x + 0.035, 0.102)], 12) for x in (2.30, 3.90, 4.50, 6.10)]
    put(P, "iron", iron)


def spear_head():
    P = "spear_head"
    w = lambda u: curve([(0, 0.055), (0.10, 0.105), (0.30, 0.200), (0.55, 0.160), (0.85, 0.062), (1, 0.004)], u)
    secs = []
    for i in range(33):
        u = i / 32
        x, hw, t = lerp(0.42, 1.89, u), w(u), lerp(0.058, 0.010, u ** 0.8)
        secs.append((x, [(hw, 0), (0.62 * hw, 0.30 * t), (0.16 * hw, 0.55 * t), (0, t), (-0.16 * hw, 0.55 * t), (-0.62 * hw, 0.30 * t), (-hw, 0), (-0.62 * hw, -0.30 * t), (-0.16 * hw, -0.55 * t), (0, -t), (0.16 * hw, -0.55 * t), (0.62 * hw, -0.30 * t)]))
    b = section_loft(secs)
    put(P, "steel", b, smooth=False)
    sock = lathe_x([(-0.22, 0.100), (-0.21, 0.120), (-0.13, 0.122), (-0.11, 0.112), (0.18, 0.090), (0.42, 0.062), (0.56, 0.052), (0.62, 0.020)], 14)
    lugs = [tube([Vector((0.20, s * 0.07, 0)), Vector((0.235, s * 0.20, 0)), Vector((0.30, s * 0.27, 0))], [0.034, 0.030, 0.014], 8) for s in (-1, 1)]
    cheeks = [box((-0.44, 0, s * 0.098), (0.50, 0.075, 0.020)) for s in (-1, 1)]
    riv = [rivet((x, 0, s * 0.108), (0, 0, s), 0.020) for s in (-1, 1) for x in (-0.60, -0.42, -0.26)]
    put(P, "iron", [sock] + lugs + cheeks + riv)


M["horn"] = material("horn", srgb(46, 38, 32), 0, 0.4)
M["strap"] = material("strap", srgb(88, 62, 42), 0, 0.8)
for f in (helm_kettle, helm_nasal, coif_mail, torso_hauberk, torso_brigandine, vambrace, greave, shield_kite, sword_arming, arrow, bow_long, quiver, spade, spear_shaft, spear_head):
    f()
pauldron(1)
pauldron(-1)
markers("Kit", M["marker"])

tris, box_of = {}, {}
for ob in bpy.data.objects:
    if ob.type == "MESH":
        k = ob.name.split("__")[0]
        tris[k] = tris.get(k, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
        for v in ob.data.vertices:
            p = R(v.co)
            lo, hi = box_of.setdefault(k, ([9] * 3, [-9] * 3))
            for i in range(3):
                lo[i], hi[i] = min(lo[i], p[i]), max(hi[i], p[i])
for k in sorted(tris):
    print("PIECE %-17s tris %5d  lo %s hi %s" % (k, tris[k], ",".join("%.2f" % c for c in box_of[k][0]), ",".join("%.2f" % c for c in box_of[k][1])))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "kit.glb"), export_format="GLB", export_apply=True, export_materials="EXPORT")
print("EXPORTED")

if "render" in argv:
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 20
    sc.render.resolution_x, sc.render.resolution_y = 1700, 900
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.10, 0.11, 0.14, 1)
    layout = {  # where each piece stands in the picture, how it is turned, how big
        "helm_kettle": (-4.6, 2.2, 0, 1.0), "helm_nasal": (-2.6, 2.0, 0, 1.2), "coif_mail": (-0.6, 2.4, 0, 1.0), "torso_hauberk": (1.8, 2.2, 0, 1.0),
        "torso_brigandine": (4.3, 2.2, 0, 1.0), "vambrace": (-5.0, 0.4, 0, 1.4), "greave": (-4.0, 0.4, 0, 1.4), "pauldron_r": (-2.8, 0.4, 0, 1.2), "pauldron_l": (-1.6, 0.4, 0, 1.2),
        "shield_kite": (5.6, -0.6, 0, 0.8), "sword_arming": (-5.4, -0.8, 0, 1.0), "arrow": (-1.2, -0.8, 0, 1.0), "bow_long": (2.2, 0.4, 0, 0.9), "quiver": (0.0, 0.5, 0, 0.8),
        "spade": (-5.4, -1.5, 0, 0.85), "spear_shaft": (-5.4, -2.4, 0, 0.75), "spear_head": (2.1, -2.4, 0, 0.75)}
    turn = Matrix.Rotation(math.radians(28), 4, "Z") @ Matrix.Rotation(math.radians(0), 4, "X")
    for ob in list(bpy.data.objects):
        k = ob.name.split("__")[0]
        if k not in layout:
            ob.hide_render = True
            continue
        x, y, _, s = layout[k]
        tw = Matrix.Rotation(math.radians(-24), 4, "Z") if k in ("helm_kettle", "helm_nasal", "coif_mail", "torso_hauberk", "torso_brigandine", "vambrace", "greave", "pauldron_r", "pauldron_l", "shield_kite", "quiver") else Matrix.Rotation(math.radians(-32), 4, "X") if k in ("bow_long",) else Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Rotation(math.radians(0), 4, "Y") if k in () else Matrix.Identity(4)
        ob.matrix_world = Matrix.Translation(B((x, y, 0))) @ tw @ Matrix.Scale(s, 4)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 60
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = B((0, 0.9, -21))
    cam.rotation_euler = (B((0, 0.1, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    # the picture is taken from the front (-Z): right and left change places, so the layout is read mirrored
    for at, e, cl, sz in (((7, 8, -9), 2600, (1, 0.84, 0.66), 3), ((-9, 5, 5), 1800, (0.6, 0.72, 1), 3), ((-6, 0, -10), 700, (0.75, 0.82, 1), 6)):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
        l.data.energy, l.data.color, l.data.size = e, cl, sz
        l.location = B(at)
        l.rotation_euler = (B((0, 0, 0)) - l.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.render.filepath = os.path.join(OUT, "kit.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED")
