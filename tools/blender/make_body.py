"""
make_body.py - the bodies of the dead under their kit: shirt, hips, sleeves, legs, boots, bare feet, hands, skirt
(Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_body.py -- <out_dir> [render]

The bodies are R15 rigs of plain blocks and cylinders (tools/BuildUndead). They stay, as bones: tools/zombie/Kit hides a
block and welds one of these on it, stretched to the block's own size and given its material and colour, so one shirt
fits the runner and the Huntsman. Every piece is therefore built round a block of a KNOWN size (REF, x y z), in its frame:

  chest, hips, skirt, tail, belt, tabard   x right, y up, the front to -Z
  limbs                                     the long axis X, the end toward the body at +X, the front to -Z
  boot, foot                                y up, the toe to -Z, the block's underside is the floor
  claw_r / claw_l                           the wrist up (+Y), the fingers down, the palm to +Z

Two ways of making: a surface with folds pressed into it (cloth), and a field melted together and thinned (flesh, leather).
Out: body.glb, objects Body_<piece>, the markers Body_M0/MX/MY, and REF printed for tools/zombie/Kit.
"""
import bpy, bmesh, sys, os, math, random
import numpy as np
import openvdb
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(argv[0])
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
TAU = 2 * math.pi
CLOTH = material("cloth", srgb(92, 84, 74), 0, 0.95)
FLESH = material("flesh", srgb(120, 122, 112), 0, 0.7)
HIDE = material("hide", srgb(62, 44, 32), 0, 0.75)
BRASS = material("brass", srgb(160, 124, 60), 1, 0.4)
REF = {}


def lerp(a, b, t):
    return a + (b - a) * t


def sm(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def table(pts, x):
    if x <= pts[0][0]:
        return pts[0][1]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x <= x1:
            return lerp(y0, y1, sm((x - x0) / (x1 - x0)))
    return pts[-1][1]


def nz(p, f, seed=0.0):
    return noise.noise(Vector((p[0] * f[0] + seed, p[1] * f[1] + seed * 1.7, p[2] * f[2] - seed * 0.6)))


def ridge(p, f, seed=0.0):
    """A fold: a round back and a sharp valley."""
    return 1 - 2 * abs(nz(p, f, seed)) ** 0.8


def add(name, ref, bm, mat, sharp=50):
    REF[name] = ref
    ob = new_obj("Body_" + name, bm, mat)
    ob.data.set_sharp_from_angle(angle=math.radians(sharp))
    return ob


def sgn_pow(s, k):
    return math.copysign(abs(s) ** (2 / k), s)


# ================================================================================================================ cloth
def chest():
    ref = (2.0, 1.6, 1.0)
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        t = sm((v - 0.70) / 0.30)
        q = min(1, v / 0.70)
        y = -0.82 + 1.36 * q + 0.30 * math.sin(max(0, (v - 0.70) / 0.30) * math.pi / 2)
        w = lerp(table([(0, 0.86), (0.25, 0.84), (0.6, 0.93), (1, 0.955)], q), 0.255, t)
        d = lerp(table([(0, 0.455), (0.25, 0.43), (0.62, 0.50), (1, 0.44)], q), 0.235, t)
        k = lerp(2.9, 2.0, t)
        x, z = w * sgn_pow(s, k), -d * sgn_pow(c, k)
        if c < 0:                                                                 # the shoulder blades, the spine between
            z += 0.030 * math.exp(-((q - 0.72) / 0.22) ** 2) * (math.exp(-((abs(x) - 0.42) / 0.24) ** 2) - 0.8 * math.exp(-(x / 0.12) ** 2)) * (1 - t)
        p = Vector((x, y, z))
        n = Vector((x * 0.55, 0.0, z)).normalized() if t < 0.98 else Vector((0, 1, 0))
        # folds: hanging ones low down, pulled ones from the armpits across the chest
        low = sm((0.55 - q) / 0.5) * (1 - t)
        pull = math.exp(-((q - 0.78) / 0.25) ** 2) * (1 - t)
        amt = 0.050 * low * ridge((p.x, p.y * 0.30, p.z), (4.2, 1.0, 4.2), 3.0)
        side = 1 if x > 0 else -1
        amt += 0.044 * pull * ridge((abs(x) * 0.8 + p.y * 0.9, p.y * 0.5 - abs(x) * 0.7, z), (4.4, 1.2, 1.0), 8.0 + side)
        amt += 0.010 * nz(p, (6, 5, 6), 2.0) * (1 - t)
        amt += 0.045 * math.exp(-((q - 0.05) / 0.07) ** 2)                       # bloused over the belt
        return p + n * amt
    add("chest", ref, grid_surface(f, 56, 32, closed_u=True, cap=True), CLOTH)


def hips():
    ref = (1.7, 0.5, 0.9)
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        y = lerp(-0.36, 0.33, v)
        r = 1 - 0.42 * sm((0.42 - v) / 0.42) ** 1.6 - 0.05 * v
        k = 2.8
        p = Vector((0.835 * r * sgn_pow(s, k), y, -0.445 * r * sgn_pow(c, k)))
        n = Vector((p.x * 0.5, 0, p.z)).normalized()
        return p + n * 0.030 * ridge((p.x, y * 0.5, p.z), (4, 1.2, 4), 6.0)
    add("hips", ref, grid_surface(f, 44, 12, closed_u=True, cap=True), CLOTH)


def limb(name, ref, rad, x0, x1, dome, wrinkle, seg=20, rows=24, hem=0.0, flat=1.0, front=None, seed=0.0, mat=CLOTH, sharp=50):
    """A sleeve or a leg along X: rad(t) at t 0 (the far end) .. 1 (the end toward the body); a dome closes the near end."""
    R0 = rad(1.0)
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        if v < 0.80:
            t = v / 0.80
            x, r = lerp(x0, x1, t), rad(t)
        else:
            q = (v - 0.80) / 0.20 * math.pi / 2
            t, x, r = 1.0, x1 + dome * math.sin(q), R0 * math.cos(q)
        p = Vector((x, r * s, -r * c * flat))
        if front:
            r2 = front(t, a, r)
            p = Vector((x, r2 * s, -r2 * c * flat))
        n = Vector((0, s, -c))
        fade = 1 if v < 0.80 else math.cos((v - 0.80) / 0.20 * math.pi / 2)
        return p + n * wrinkle(x, a, t) * fade + (n * hem * math.exp(-(t / 0.045) ** 2))
    bm = grid_surface(f, seg, rows, closed_u=True, cap=True)
    return add(name, ref, bm, mat, sharp)


def rings(amp, seed, near, far, fq=5.2):
    """Folds that run round a limb, a little aslant, thickest where it bends."""
    def w(x, a, t):
        k = near * sm((t - 0.62) / 0.3) + far * sm((0.42 - t) / 0.4) + 0.35
        slant = 0.10 * math.sin(a + seed)
        r = ridge((x + slant, math.sin(a) * 0.45, math.cos(a) * 0.45), (fq, 1.6, 1.6), seed) * 1.9
        return amp * k * r
    return w


def limbs():
    # cloth: the upper arm with its shoulder, the forearm's sleeve, the thigh, the trouser below the knee
    limb("sleeve", (1.2, 0.6, 0.6), lambda t: table([(0, 0.272), (0.35, 0.268), (0.72, 0.305), (1, 0.325)], t), -0.60, 0.55, 0.30, rings(0.020, 1.0, 0.7, 1.0), hem=0.014)
    limb("sleeve_low", (1.12, 0.48, 0.48), lambda t: table([(0, 0.205), (0.12, 0.215), (0.6, 0.235), (1, 0.238)], t), -0.54, 0.50, 0.22, rings(0.017, 4.0, 1.0, 0.8, 6.0), hem=0.020)
    limb("thigh", (1.18, 0.78, 0.78), lambda t: table([(0, 0.300), (0.4, 0.345), (0.8, 0.385), (1, 0.385)], t), -0.60, 0.50, 0.24, rings(0.024, 2.0, 1.0, 1.0, 4.2))
    def calf_front(t, a, r):
        back = max(0.0, -math.cos(a))
        return r * (1 + 0.16 * back * math.exp(-((t - 0.66) / 0.22) ** 2))
    limb("shin", (1.16, 0.56, 0.56), lambda t: table([(0, 0.205), (0.35, 0.225), (0.7, 0.262), (1, 0.272)], t), -0.60, 0.48, 0.24, rings(0.020, 7.0, 0.9, 1.1, 5.0), front=calf_front)
    # flesh: wasted, the bones and the cords showing
    def fore(t, a, r):
        s, c = math.sin(a), math.cos(a)
        cords = 0.045 * math.cos(a * 5 + 0.4) * sm((0.45 - t) / 0.35)                # tendons toward the wrist
        bone = 0.07 * math.exp(-(((a - 2.2 + math.pi) % TAU - math.pi) / 0.34) ** 2) * (1 - 0.6 * t)
        belly = 0.10 * math.exp(-((t - 0.70) / 0.18) ** 2) * (0.5 + 0.5 * math.cos(a - 0.6))
        return r * (1 + cords + bone + belly) * (1 - 0.10 * abs(c) * sm((0.4 - t) / 0.4))
    rough = lambda amp, seed: (lambda x, a, t: amp * (nz((x, math.sin(a) * 0.3, math.cos(a) * 0.3), (7, 7, 7), seed) + 0.6 * nz((x, math.sin(a) * 0.3, math.cos(a) * 0.3), (17, 17, 17), seed + 3)))
    limb("forearm", (1.12, 0.48, 0.48), lambda t: table([(0, 0.142), (0.10, 0.140), (0.35, 0.170), (0.68, 0.222), (0.88, 0.212), (1, 0.205)], t), -0.60, 0.50, 0.20, rough(0.010, 1.0), 24, 26, front=fore, mat=FLESH, sharp=70)
    def shank(t, a, r):
        s, c = math.sin(a), math.cos(a)
        shin = 0.10 * math.exp(-(((a + math.pi) % TAU - math.pi) / 0.32) ** 2) * (0.4 + 0.6 * t)
        calf = 0.24 * max(0, -c) ** 1.3 * math.exp(-((t - 0.70) / 0.17) ** 2)
        cord = 0.10 * max(0, -c) ** 8 * sm((0.35 - t) / 0.3)
        knee = 0.10 * max(0, c) ** 2 * math.exp(-((t - 0.98) / 0.10) ** 2)
        return r * (1 + shin + calf + cord + knee)
    limb("shank", (1.16, 0.56, 0.56), lambda t: table([(0, 0.150), (0.12, 0.148), (0.4, 0.178), (0.72, 0.222), (0.9, 0.225), (1, 0.232)], t), -0.60, 0.50, 0.22, rough(0.010, 5.0), 24, 26, front=shank, mat=FLESH, sharp=70)


def skirt():
    """The rags below the belt, in one piece: pleats, slits where the legs go through, a hem torn to no one length."""
    ref = (1.7, 0.5, 0.9)
    bm = bmesh.new()
    n, rows = 60, 7
    slits = {0, 30, 15, 45}                                   # front, back, the sides
    tears = [k for k in range(n) if k in slits or random.random() < 0.10]
    length = []
    for k in range(n):
        base = 0.86 + 0.13 * noise.noise(Vector((k * 0.31, 2.0, 0))) + random.uniform(-0.07, 0.07)
        length.append(base - (0.22 if random.random() < 0.10 else 0))
    grid = []
    for k in range(n + 1):
        col = []
        for j in range(rows + 1):
            t = j / rows
            a = TAU * k / n
            s, c = math.sin(a), math.cos(a)
            L = length[k % n]
            y = 0.16 - L * t
            flare = 1 + 0.05 + 0.20 * t
            pleat = 0.052 * t ** 0.6 * math.sin(k * TAU / 6.0 + 0.8 * math.sin(k * 0.37)) + 0.012 * noise.noise(Vector((k * 0.5, t * 2, 5)))
            r = 1
            x, z = 0.85 * flare * sgn_pow(s, 2.8), -0.46 * (flare + 0.12 * t) * sgn_pow(c, 2.8)
            nn = Vector((x * 0.4, 0, z)).normalized()
            col.append(Vector((x, y, z)) + nn * pleat)
        grid.append(col)
    # each column is its own strip where there is a tear: the tears open downward from half way
    vs = {}
    def vert(k, j, side):
        key = (k % n, j, side if (k % n) in tears and j >= (3 if (k % n) in slits else 5) else 0)
        if key not in vs:
            p = grid[k % n][j].copy()
            if key[2]:
                a = TAU * k / n
                p += Vector((math.cos(a), 0, math.sin(a) * 0.6)) * key[2] * (0.018 + 0.030 * (j - 2) / rows) * (1.8 if (k % n) in slits else 1)
            vs[key] = bm.verts.new(B(p))
        return vs[key]
    for k in range(n):
        for j in range(rows):
            q = [vert(k, j, 1), vert(k + 1, j, -1), vert(k + 1, j + 1, -1), vert(k, j + 1, 1)]
            if len(set(q)) == 4:
                bm.faces.new(q)
    add("skirt", ref, thicken(bm, 0.020), CLOTH, 60)


def tabard():
    """A herald's cloth over the chest, and its torn tail over the hips (a piece of its own: it rides on the hips)."""
    ref = (1.39, 1.03, 0.07)
    def f(u, v):
        x = (u - 0.5) * 1.40
        y = lerp(-0.60, 0.53, v)
        z = 0.055 * (x / 0.70) ** 2 - 0.050 * ridge((x, y * 0.25, 0), (3.6, 1.0, 1), 4.0) * (1.15 - v) - 0.010 * nz((x, y, 0), (5, 4, 1), 1.0)
        return Vector((x + 0.01 * nz((0, y, 0), (1, 6, 1), 2.0), y + 0.012 * math.sin(x * 9), z))
    add("tabard", ref, thicken(grid_surface(f, 20, 14), 0.030), CLOTH)
    ref = (1.7, 0.5, 0.9)
    bm = bmesh.new()
    n, rows = 20, 9
    cuts = {3, 7, 11, 16}
    L = [1.02 + 0.16 * noise.noise(Vector((k * 0.7, 1, 1))) - (0.26 if k in (5, 6, 13) else 0) + random.uniform(-0.05, 0.05) for k in range(n + 1)]
    vs = {}
    def vert(k, j, side):
        side = side if k in cuts and j >= 3 else 0
        if (k, j, side) not in vs:
            t = j / rows
            x = (k / n - 0.5) * 1.18 * (1 + 0.05 * t) + side * 0.004 * (j - 2)
            y = 0.30 - L[k] * t
            z = -0.53 - 0.16 * t - 0.034 * math.sin(k * 1.35 + 1) * (0.3 + t) + 0.05 * (x / 0.6) ** 2
            vs[(k, j, side)] = bm.verts.new(B((x, y, z)))
        return vs[(k, j, side)]
    for k in range(n):
        for j in range(rows):
            bm.faces.new((vert(k, j, 1), vert(k + 1, j, -1), vert(k + 1, j + 1, -1), vert(k, j + 1, 1)))
    add("tail", ref, thicken(bm, 0.022), CLOTH, 60)


def star():
    rays = []
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 2
        L = 0.30 if k % 2 == 0 else 0.215
        d, e = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        bm = bmesh.new()
        w = 0.036
        pts = [d * 0.05 + e * w, d * L, d * 0.05 - e * w, d * 0.0]
        top = Vector((0, 0, -0.022))
        vs = [bm.verts.new(B(p)) for p in pts]
        ap = bm.verts.new(B(d * 0.05 + top))
        for i in range(4):
            bm.faces.new((vs[i], vs[(i + 1) % 4], ap))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for fc in bm.faces:
            if (fc.normal.y) < 0:   # Blender's +Y is Roblox's -Z: every face looks out of the cloth
                fc.normal_flip()
        rays.append(bm)
    rays.append(ball((0, 0, -0.012), 0.052, 12, (1, 1, 0.55)))
    add("star", (0.60, 0.60, 0.03), merge(rays), BRASS, 20)


def belt():
    ref = (1.80, 0.14, 0.98)
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        dv = (v - 0.5)
        return Vector((0.895 * sgn_pow(s, 2.9), dv * 0.155 + 0.012 * math.sin(a * 3 + 1), -0.488 * sgn_pow(c, 2.9)))
    band = thicken(grid_surface(f, 48, 1, closed_u=True), 0.030)
    end = [box((0.16 + 0.03, -0.17, -0.500), (0.10, 0.30, 0.018), Matrix.Rotation(0.10, 3, "Z"))]
    add("belt", ref, merge([band] + end), HIDE, 40)
    frame = [Vector((0.075 * math.cos(t), 0.100 * math.sin(t), 0)) for t in [math.pi / 4 + k * math.pi / 2 for k in range(5)]]
    bk = []
    for p, q in zip(frame, frame[1:]):
        bk.append(tube([p * 1.25 + Vector((0, 0, -0.515)), q * 1.25 + Vector((0, 0, -0.515))], [0.016, 0.016], 6))
    bk.append(tube([Vector((-0.085, 0, -0.520)), Vector((0.075, 0, -0.530))], [0.012, 0.008], 6))
    add("buckle", ref, merge(bk), BRASS, 40)


# ========================================================================================================= melted things
def field(lo, hi, vox):
    lo, hi = np.array(lo, float), np.array(hi, float)
    dim = np.ceil((hi - lo) / vox).astype(int)
    ax = [(lo[i] + (np.arange(dim[i]) + 0.5) * vox).astype(np.float32) for i in range(3)]
    return np.meshgrid(*ax, indexing="ij"), lo, vox


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def cap(g, a, b, ra, rb=None, sq=(1, 1, 1)):
    X, Y, Z = g
    rb = ra if rb is None else rb
    px, py, pz = (X - a[0]) / sq[0], (Y - a[1]) / sq[1], (Z - a[2]) / sq[2]
    bx, by, bz = (b[0] - a[0]) / sq[0], (b[1] - a[1]) / sq[1], (b[2] - a[2]) / sq[2]
    h = np.clip((px * bx + py * by + pz * bz) / (bx * bx + by * by + bz * bz + 1e-9), 0, 1)
    return (np.sqrt((px - bx * h) ** 2 + (py - by * h) ** 2 + (pz - bz * h) ** 2) - (ra + (rb - ra) * h)) * min(sq)


def ell(g, c, r):
    X, Y, Z = g
    k0 = np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)
    return (k0 - 1) * min(r)


def melt(name, ref, d, lo, vox, tris, mat, sharp=60):
    grid = openvdb.FloatGrid(0.2)
    grid.copyFromArray(d.astype(np.float32))
    pts, quads = grid.convertToQuads(isovalue=0.0)
    co = (pts + 0.5) * vox + lo
    me = bpy.data.meshes.new("Body_" + name)
    me.from_pydata(np.stack([co[:, 0], -co[:, 2], co[:, 1]], 1).tolist(), [], quads.tolist())
    ob = bpy.data.objects.new("Body_" + name, me)
    bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.ratio = min(1, tris / (len(me.polygons) * 2))
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.ops.object.modifier_apply(modifier="d")
    ob.data.name = "Body_" + name
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    ob.data.set_sharp_from_angle(angle=math.radians(sharp))
    REF[name] = ref
    return ob


def boot():
    ref = (0.60, 0.24, 1.18)
    g, lo, vox = field((-0.42, -0.16, -0.86), (0.42, 0.56, 0.68), 0.0125)
    X, Y, Z = g
    d = cap(g, (0, 0.03, 0.36), (0, 0.06, 0.10), 0.225, 0.225, (1, 0.9, 1))                       # heel
    d = smin(d, cap(g, (0, 0.10, 0.12), (0.0, 0.00, -0.46), 0.235, 0.215, (1.12, 0.72, 1)), 0.10)   # the instep down to the ball
    d = smin(d, cap(g, (0, -0.01, -0.44), (0.0, -0.02, -0.66), 0.215, 0.115, (1.10, 0.62, 1)), 0.08)  # the toe, a little pointed
    d = smin(d, cap(g, (0, 0.10, 0.26), (0, 0.56, 0.27), 0.235, 0.245), 0.09)                     # the ankle, up into the shaft
    creases = 0.012 * np.sin((Z * 1.0 + 0.35 * Y) * 34 + 2 * np.sin(X * 5)) * np.exp(-((Z + 0.24) / 0.15) ** 2) * np.clip(Y / 0.08, 0, 1)
    ank = 0.014 * np.sin((Y + 0.25 * Z) * 40 + 1.5 * np.sin(X * 6)) * np.exp(-((Y - 0.27) / 0.12) ** 2)
    d = d + creases + ank
    seam = np.abs(Y - (0.045 + 0.05 * np.clip(Z, -1, 0.3)))
    d = d + 0.012 * np.exp(-(seam / 0.012) ** 2)
    # the sole: the same outline, a finger wider, flat underneath, a low heel
    outline = cap((X, Y * 0, Z), (0, 0, 0.36), (0, 0, -0.40), 0.235, 0.262)
    outline = smin(outline, cap((X, Y * 0, Z), (0, 0, -0.40), (0, 0, -0.68), 0.255, 0.115), 0.06)
    outline = smax(outline, -cap((X, Y * 0, Z), (-0.44, 0, -0.02), (-0.44, 0, 0.0), 0.215), 0.08)   # the waist of the sole
    sole = np.maximum(outline, np.abs(Y + 0.088) - 0.034)
    heel = np.maximum(np.maximum(outline + 0.012, -(Z - 0.20)), np.abs(Y + 0.10) - 0.028)
    d = np.minimum(np.maximum(d, -(Y + 0.075)), np.minimum(sole, heel))
    d = np.maximum(d, Y - 0.52)
    melt("boot", ref, d, lo, vox, 1300, HIDE, 45)
    # the shaft above it: slouched, its top turned down (the block it covers is a cylinder: the axis X, up is +X)
    ref2 = (0.62, 0.66, 0.66)
    def f(u, v):
        a = TAU * u
        s, c = math.sin(a), math.cos(a)
        if v < 0.78:
            t = v / 0.78
            x, r = lerp(-0.34, 0.31, t), table([(0, 0.262), (0.3, 0.285), (0.75, 0.315), (1, 0.325)], t)
            r += 0.030 * ridge((x + 0.05 * math.sin(a + 1), s * 0.4, c * 0.4), (6, 1.5, 1.5), 3.0) * (1 - 0.6 * t)
        else:
            t = (v - 0.78) / 0.22
            x, r = 0.31 + 0.022 * math.sin(t * math.pi) - 0.19 * t, 0.325 + 0.040 * sm(t * 3)
            r += 0.010 * ridge((x, s * 0.5, c * 0.5), (2, 3, 3), 9.0) * t
            x += 0.018 * math.sin(a * 4 + 1) * t
        return Vector((x, r * s, -r * c))
    add("shaft", ref2, thicken(grid_surface(f, 22, 14, closed_u=True), 0.022), HIDE, 60)


def foot():
    ref = (0.60, 0.24, 1.18)
    g, lo, vox = field((-0.42, -0.16, -0.82), (0.42, 0.50, 0.68), 0.0125)
    X, Y, Z = g
    d = ell(g, (0, 0.00, 0.40), (0.165, 0.135, 0.185))
    d = smin(d, cap(g, (0.02, 0.10, 0.22), (0.02, 0.0, -0.32), 0.165, 0.150, (1.15, 0.72, 1)), 0.09)
    d = smin(d, cap(g, (-0.06, -0.02, -0.28), (0.15, -0.03, -0.20), 0.110, 0.095, (1, 0.8, 1)), 0.08)
    d = smin(d, cap(g, (0, 0.12, 0.26), (0, 0.50, 0.27), 0.145, 0.150), 0.10)
    for s in (-1, 1):
        d = smin(d, ell(g, (s * 0.135, 0.165, 0.25), (0.05, 0.055, 0.06)), 0.04)                    # the ankle bones
    toes = [(-0.155, -0.60, 0.064), (-0.040, -0.615, 0.047), (0.050, -0.58, 0.044), (0.130, -0.535, 0.041), (0.200, -0.475, 0.039)]
    for x, z, r in toes:
        d = smin(d, cap(g, (x * 0.86, 0.0, -0.32), (x, 0.012, z + 0.09), r * 0.80, r * 0.86), 0.035)
        d = smin(d, cap(g, (x, 0.012, z + 0.09), (x, -0.055, z), r * 0.90, r), 0.012)
        d = smin(d, ell(g, (x, -0.030, z - r * 0.62), (r * 0.62, r * 0.30, r * 0.55)), 0.006)       # nails
        d = d + 0.010 * np.exp(-(((X - x * 0.7) / 0.014) ** 2)) * np.exp(-((Z + 0.10) / 0.16) ** 2) * (Y > 0) * -1  # the cords over the bridge
    d = np.maximum(d, -(Y + 0.118))
    melt("foot", ref, d, lo, vox, 1500, FLESH, 70)


def claw():
    """A dead hand, the fingers half closed. The palm looks to +Z, the thumb is on -X (a right hand)."""
    ref = (0.47, 0.43, 0.22)
    g, lo, vox = field((-0.52, -0.80, -0.26), (0.36, 0.34, 0.50), 0.0085)
    X, Y, Z = g
    d = cap(g, (-0.105, 0.02, 0.0), (0.105, 0.02, 0.0), 0.130, 0.115, (1, 1.35, 0.68))                 # the palm
    d = smin(d, cap(g, (0, 0.10, 0.0), (0, 0.33, 0.0), 0.115, 0.118, (1.12, 1, 0.86)), 0.07)           # the wrist
    d = smin(d, cap(g, (-0.13, 0.08, 0.035), (-0.185, -0.03, 0.055), 0.078, 0.060), 0.05)               # the thumb's root
    d = smax(d, -ell(g, (0.01, -0.02, 0.150), (0.115, 0.150, 0.075)), 0.05)                              # the hollow of the palm
    # finger: where it starts, how long, how it spreads and curls
    fingers = [(-0.150, 0.92, -0.10, 0.30), (-0.050, 1.05, -0.03, 0.24), (0.050, 1.00, 0.04, 0.34), (0.145, 0.80, 0.13, 0.46)]
    tips = []
    for x, L, sp, curl in fingers:
        p = np.array([x, -0.13, -0.018])
        ang = 0.10 + curl * 0.35
        seg = [0.215 * L, 0.150 * L, 0.115 * L]
        rr = [0.044, 0.037, 0.032, 0.024]
        knuckle = ell(g, (x, -0.125, -0.052), (0.046, 0.050, 0.036))
        d = smin(d, knuckle, 0.028)
        fd = None
        for i in range(3):
            q = p + np.array([sp * seg[i], -math.cos(ang) * seg[i], math.sin(ang) * seg[i]])
            c = cap(g, p, q, rr[i], rr[i + 1] * 1.02)
            c = smin(c, ell(g, tuple(q), (rr[i + 1] * 1.14,) * 3), 0.010)                                  # the joint
            fd = c if fd is None else smin(fd, c, 0.012)
            p = q
            ang += 0.42 + curl * 0.75
        n = np.array([sp, -math.cos(ang - 0.5), math.sin(ang - 0.5)])
        nail = cap(g, tuple(p + np.array([0, 0.004, -0.012])), tuple(p + n * 0.058), 0.016, 0.005, (1.1, 1, 1))
        fd = smin(fd, nail, 0.005)
        d = smin(d, fd, 0.026)
        d = d - 0.007 * np.exp(-(((X - x * 0.75) / 0.014) ** 2)) * np.clip(-Z / 0.05, 0, 1) * np.exp(-((Y - 0.02) / 0.10) ** 2)
    p, ang = np.array([-0.185, -0.03, 0.055]), 0
    for q, r0, r1 in ((np.array([-0.272, -0.165, 0.095]), 0.050, 0.041), (np.array([-0.285, -0.300, 0.150]), 0.041, 0.029)):
        c = smin(cap(g, tuple(p), tuple(q), r0, r1), ell(g, tuple(q), (r1 * 1.15,) * 3), 0.010)
        d = smin(d, c, 0.030)
        p = q
    d = smin(d, cap(g, tuple(p), (-0.284, -0.362, 0.182), 0.017, 0.006), 0.006)
    fine = np.sin(X * 61 + 3 * np.sin(Y * 23)) * np.sin(Y * 57 + 2 * np.sin(Z * 31)) * 0.0022
    d = d + fine
    d = np.maximum(d, Y - 0.30)
    mirror(melt("claw_r", ref, d, lo, vox, 1800, FLESH, 75), "claw_l", ref)


def palm():
    """The same hand without its fingers: Grip builds those round whatever the hand holds."""
    ref = (0.47, 0.43, 0.22)
    g, lo, vox = field((-0.40, -0.36, -0.22), (0.40, 0.34, 0.26), 0.0085)
    X, Y, Z = g
    d = cap(g, (-0.095, -0.03, 0.0), (0.095, -0.03, 0.0), 0.135, 0.125, (1, 1.30, 0.72))
    d = smin(d, cap(g, (0, 0.10, 0.0), (0, 0.33, 0.0), 0.115, 0.118, (1.12, 1, 0.86)), 0.07)
    d = smin(d, cap(g, (-0.13, 0.06, 0.025), (-0.165, -0.06, 0.035), 0.075, 0.062), 0.05)
    for x in (-0.145, -0.05, 0.045, 0.135):
        d = smin(d, ell(g, (x, -0.165, -0.050), (0.050, 0.052, 0.040)), 0.028)
        d = d - 0.007 * np.exp(-(((X - x * 0.75) / 0.014) ** 2)) * np.clip(-Z / 0.05, 0, 1) * np.exp(-((Y - 0.02) / 0.10) ** 2)
    d = np.maximum(d, Y - 0.30)
    mirror(melt("palm_r", ref, d, lo, vox, 700, FLESH, 75), "palm_l", ref)


def cloak():
    """A torn cloak from the shoulders down the back (built round the block of the chest)."""
    ref = (2.0, 1.6, 1.0)
    bm = bmesh.new()
    n, rows = 40, 14
    cuts = {5: 8, 11: 10, 16: 6, 22: 10, 27: 9, 33: 7, 36: 10}
    L = [2.55 + 0.22 * noise.noise(Vector((k * 0.43, 3, 1))) + random.uniform(-0.08, 0.08) - (0.45 if k in (8, 9, 28) else 0) for k in range(n + 1)]
    vs = {}
    def vert(k, j, side):
        side = side if k in cuts and j >= cuts[k] else 0
        if (k, j, side) not in vs:
            t = j / rows
            a = math.radians(lerp(-112, 112, k / n) * (1 - 0.16 * t))
            w, dd = lerp(1.03, 1.20, t), lerp(0.55, 0.92, t)
            x, z = w * sgn_pow(math.sin(a), 2.6), dd * sgn_pow(math.cos(a), 2.6)
            nn = Vector((x * 0.4, 0, z)).normalized()
            pl = (0.020 + 0.075 * sm(t * 1.3)) * math.sin(k * 1.02 + 0.9 * math.sin(k * 0.31)) + 0.03 * noise.noise(Vector((k * 0.22, t * 2.5, 9)))
            y = 0.70 - 0.10 * abs(math.sin(a)) - L[k] * t
            p = Vector((x + side * 0.010 * (j - cuts.get(k, 0) + 1), y, z)) + nn * pl
            if j == 0:
                p += Vector((-x * 0.10, 0.10, -z * 0.10))
            vs[(k, j, side)] = bm.verts.new(B(p))
        return vs[(k, j, side)]
    for k in range(n):
        for j in range(rows):
            bm.faces.new((vert(k, j, 1), vert(k + 1, j, -1), vert(k + 1, j + 1, -1), vert(k, j + 1, 1)))
    roll = []
    for k in range(0, n + 1, 2):
        a = math.radians(lerp(-118, 118, k / n))
        roll.append(Vector((0.97 * sgn_pow(math.sin(a), 2.4), 0.76 - 0.09 * abs(math.sin(a)) + 0.02 * math.sin(k), 0.50 * sgn_pow(math.cos(a), 2.4))))
    collar = tube(roll, [0.05 + 0.055 * math.sin(math.pi * i / (len(roll) - 1)) ** 0.5 for i in range(len(roll))], 9)
    add("cloak", ref, merge([thicken(bm, 0.026), collar]), CLOTH, 60)


def coat():
    """A long coat, open in front (the Doctor, the Huntsman), round the block of the chest."""
    ref = (2.0, 1.6, 1.0)
    bm = bmesh.new()
    n, rows = 52, 20
    cuts = {13: 11, 26: 10, 39: 11, 6: 16, 32: 16, 46: 17}
    L = [3.95 + 0.16 * noise.noise(Vector((k * 0.4, 7, 1))) + random.uniform(-0.05, 0.05) - (0.30 if k in (18, 19, 42) else 0) for k in range(n + 1)]
    vs = {}
    def vert(k, j, side):
        side = side if k in cuts and j >= cuts[k] else 0
        if (k, j, side) not in vs:
            t = j / rows
            y = 0.80 - L[k] * t
            top = sm((y - 0.42) / 0.38)
            waist = math.exp(-((y + 0.78) / 0.42) ** 2)
            low = sm((-0.75 - y) / 2.4)
            a = math.radians(lerp(-158, 158, k / n) * (1 - 0.10 * low))
            w = lerp(1.03, 0.66, top) - 0.09 * waist + 0.36 * low
            dd = lerp(0.575, 0.40, top) - 0.03 * waist + 0.42 * low
            x, z = w * sgn_pow(math.sin(a), 2.7), dd * sgn_pow(math.cos(a), 2.7)
            nn = Vector((x * 0.4, 0, z)).normalized()
            pl = (0.012 + 0.085 * low) * math.sin(k * 0.92 + 1.1 * math.sin(k * 0.27)) + 0.030 * ridge((x, y * 0.4, z), (2.6, 1.4, 2.6), 5.0) * (1 - top)
            vs[(k, j, side)] = bm.verts.new(B(Vector((x + side * 0.008 * (j - cuts.get(k, 0) + 1), y, z)) + nn * pl))
        return vs[(k, j, side)]
    for k in range(n):
        for j in range(rows):
            bm.faces.new((vert(k, j, 1), vert(k + 1, j, -1), vert(k + 1, j + 1, -1), vert(k, j + 1, 1)))
    add("coat", ref, thicken(bm, 0.040), CLOTH, 60)


def mantle():
    """A short cape of hide over the shoulders with the hood thrown back on it."""
    ref = (2.0, 1.6, 1.0)
    bm = bmesh.new()
    n, rows = 48, 8
    L = [0.92 + 0.10 * noise.noise(Vector((k * 0.6, 4, 2))) + (0.10 if k % 5 == 0 else 0) + random.uniform(-0.04, 0.04) for k in range(n + 1)]
    vs = []
    for k in range(n + 1):
        a = math.radians(lerp(-172, 172, k / n))
        col = []
        for j in range(rows + 1):
            t = j / rows
            w, dd = lerp(0.36, 1.21, sm(t * 1.25) ** 0.8), lerp(0.33, 0.70, sm(t * 1.25) ** 0.8)
            y = 0.98 - L[k] * (0.22 * t + 0.78 * t ** 1.7)
            x, z = w * sgn_pow(math.sin(a), 2.3), dd * sgn_pow(math.cos(a), 2.3)
            nn = Vector((x * 0.4, 0, z)).normalized()
            p = Vector((x, y, z)) + nn * 0.035 * t * math.sin(k * 0.95 + math.sin(k * 0.3))
            col.append(bm.verts.new(B(p)))
        vs.append(col)
    for k in range(n):
        for j in range(rows):
            bm.faces.new((vs[k][j], vs[k + 1][j], vs[k + 1][j + 1], vs[k][j + 1]))
    roll = []
    for k in range(17):
        a = math.radians(lerp(-150, 150, k / 16))
        roll.append(Vector((0.40 * math.sin(a), 0.96 - 0.10 * abs(math.sin(a / 2)) + 0.02 * math.sin(k * 1.3), 0.08 + 0.42 * math.cos(a) * (1.25 if math.cos(a) > 0 else 0.8))))
    hood_ = tube(roll, [0.05 + 0.13 * math.exp(-((k - 8) / 4.2) ** 2) for k in range(17)], 10)
    add("mantle", ref, merge([thicken(bm, 0.045), hood_]), HIDE, 60)


def hat():
    """A wide old hat, up along +X, round the cylinder of its crown (0.93 tall, 1.55 across)."""
    ref = (0.93, 1.55, 1.55)
    prof = [(-0.50, 0.70), (-0.47, 1.00), (-0.455, 1.35), (-0.50, 1.63), (-0.47, 1.66), (-0.425, 1.62), (-0.385, 1.35), (-0.39, 1.00), (-0.36, 0.82),
            (-0.30, 0.785), (-0.17, 0.780), (-0.165, 0.765), (0.05, 0.745), (0.30, 0.715), (0.40, 0.66), (0.425, 0.52), (0.36, 0.30), (0.345, 0.02)]
    def f(u, v):
        i = v * (len(prof) - 1)
        k = min(int(i), len(prof) - 2)
        x, r = lerp(prof[k][0], prof[k + 1][0], i - k), lerp(prof[k][1], prof[k + 1][1], i - k)
        a = TAU * u
        droop = sm((r - 0.85) / 0.8)
        x += droop * (0.10 * math.sin(a * 2 + 0.6) + 0.05 * math.sin(a * 3 + 2) - 0.06)
        if x > 0.2 and r < 0.75:
            x -= 0.10 * math.exp(-((math.sin(a)) / 0.5) ** 2) * (1 - r / 0.8)       # the crease along the top
        r *= 1 + 0.020 * math.sin(a * 3 + 1) + 0.015 * math.sin(a * 5)
        return Vector((x, r * math.sin(a), -r * math.cos(a)))
    add("hat", ref, grid_surface(f, 40, 34, closed_u=True, cap=True), HIDE, 45)


def hood():
    """A gravedigger's hood, in the frame of the heads (make_heads: the shambler's Head part, scale 1)."""
    g, lo, vox = field((-1.30, -1.30, -1.05), (1.30, 0.86, 1.25), 0.0165)
    X, Y, Z = g
    out = ell(g, (0, 0.02, 0.05), (0.56, 0.68, 0.64))
    out = smin(out, cap(g, (0, 0.40, 0.42), (0, 0.10, 1.02), 0.24, 0.07), 0.22)                     # the point, hanging back
    # the cape of the hood, over the shoulders
    t = np.clip((-0.46 - Y) / 0.62, 0, 1)
    rx, rz = 0.50 + 0.56 * t ** 0.8, 0.50 + 0.26 * t ** 0.8
    ang = np.arctan2(X / 1.06, Z / 0.76)
    pleat = 0.040 * t * np.sin(ang * 9 + 1.3 * np.sin(ang * 2))
    skirt_ = (np.sqrt((X / (rx + pleat)) ** 2 + ((Z - 0.05) / (rz + pleat)) ** 2) - 1) * np.minimum(rx, rz)
    skirt_ = np.maximum(skirt_, Y + 0.36)
    out = smin(out, skirt_, 0.10)
    out = out - 0.020 * np.sin(Y * 26 + 3 * np.sin(ang * 1.5)) * np.exp(-((Y + 0.52) / 0.16) ** 2)      # it bunches at the neck
    out = out - 0.012 * np.sin(ang * 7 + Y * 6) * np.clip((Y + 0.2) * 2, 0, 1)
    shell = np.maximum(out, -(out + 0.052))
    # the face
    face = cap(g, (0, 0.10, -0.95), (0, -0.20, -0.95), 0.360, 0.330)
    face = np.sqrt(np.maximum(X ** 2 + (Y - np.clip(Y, -0.26, 0.10)) ** 2, 1e-9)) - 0.350
    face = np.maximum(face, Z + 0.10)
    shell = smax(shell, -face, 0.03)
    rim = np.abs(np.sqrt(np.maximum(X ** 2 + (Y - np.clip(Y, -0.26, 0.10)) ** 2, 1e-9)) - 0.375)
    rim = np.sqrt(rim ** 2 + np.clip(np.abs(out + 0.02), 0, 1) ** 2) - 0.046
    shell = smin(shell, np.maximum(rim, Z + 0.06), 0.02)                                              # its rolled edge
    hem = -1.02 + 0.055 * np.sin(ang * 13) + 0.05 * np.sin(ang * 5 + 2)
    shell = np.maximum(shell, hem - Y)
    melt("hood", (1.0, 1.0, 1.0), shell, lo, vox, 3600, CLOTH, 60)


def mirror(ob, name, ref):
    me = ob.data.copy()
    me.name = "Body_" + name
    bm = bmesh.new()
    bm.from_mesh(me)
    for v in bm.verts:
        v.co.x = -v.co.x
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ol = bpy.data.objects.new("Body_" + name, me)
    bpy.context.scene.collection.objects.link(ol)
    REF[name] = ref


for f in (chest, hips, limbs, skirt, tabard, star, belt, boot, foot, claw, palm, cloak, coat, mantle, hat, hood):
    f()
markers("Body", material("marker", (1, 0, 1), 0, 1))
total = 0
for ob in sorted(bpy.data.objects, key=lambda o: o.name):
    k = ob.name[5:]
    if k in REF:
        t = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        total += t
        P = [R(v.co) for v in ob.data.vertices]
        lo, hi = [min(p[i] for p in P) for i in range(3)], [max(p[i] for p in P) for i in range(3)]
        print("PIECE %-11s tris %5d ref %s lo %s hi %s" % (k, t, REF[k], ",".join("%.2f" % c for c in lo), ",".join("%.2f" % c for c in hi)))
print("TRIS", total)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "body.glb"), export_format="GLB", export_apply=True, export_materials="EXPORT")
print("EXPORTED")

if "render" in argv:
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.render.resolution_x, sc.render.resolution_y = 1700, 850
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.09, 0.10, 0.13, 1)
    at = {"chest": (4.6, 1.3, 1), "hips": (2.4, 1.6, 1), "skirt": (0.2, 1.7, 1), "tabard": (-1.9, 1.5, 1), "tail": (-3.7, 1.7, 1), "star": (-5.2, 2.0, 1.4), "belt": (-5.0, 1.0, 0.8), "buckle": (-5.0, 1.0, 0.8),
          "sleeve": (5.0, -0.3, 1), "sleeve_low": (3.4, -0.3, 1), "forearm": (1.8, -0.3, 1.1), "thigh": (5.0, -1.5, 1), "shin": (3.4, -1.5, 1), "shank": (1.8, -1.5, 1.1),
          "boot": (0.2, -0.9, 1.3), "shaft": (0.2, 0.25, 1.0), "foot": (-1.4, -0.9, 1.3), "claw_r": (-3.0, -0.6, 2.1), "claw_l": (-4.9, -0.6, 2.1), "cloak": (-7.2, 1.2, 1), "hood": (-7.0, -1.2, 1.1), "palm_r": (6.6, -0.8, 2), "coat": (-9.9, 1.6, 0.8), "mantle": (-9.9, -1.6, 0.8), "hat": (7.6, 1.2, 0.8)}
    for ob in list(bpy.data.objects):
        k = ob.name[5:]
        if k not in at:
            ob.hide_render = True
            continue
        x, y, s = at[k]
        tw = Matrix.Rotation(math.radians(-22), 4, "Z")
        if k in ("boot", "foot"):
            tw = Matrix.Rotation(math.radians(-58), 4, "Z")
        if k == "cloak":
            tw = Matrix.Rotation(math.radians(150), 4, "Z")
        if k == "claw_l":
            tw = Matrix.Rotation(math.radians(150), 4, "Z")
        if k in ("shaft", "hat"):
            tw = Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Identity(4)
        ob.matrix_world = Matrix.Translation(B((x, y, 0))) @ tw @ Matrix.Scale(s, 4)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 62
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = B((-1.2, 0.8, -31))
    cam.rotation_euler = (B((-1.2, 0.0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    for pos, e, cl, sz in (((14, 9, -4), 5200, (1, 0.84, 0.66), 1.5), ((-9, 5, 5), 1800, (0.6, 0.72, 1), 3), ((-7, 0, -10), 500, (0.75, 0.82, 1), 6)):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
        l.data.energy, l.data.color, l.data.size = e, cl, sz
        l.location = B(pos)
        l.rotation_euler = (B((0, 0, 0)) - l.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.render.filepath = os.path.join(OUT, "body.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED")
