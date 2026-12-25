"""
make_vault.py - what stands under the ground: the Catacombs and the Kitchens' cellar (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_vault.py -- <out_dir> [sheet,sheet]

  CHEST     Chest (wood, iron, linen), its front toward -Z, 3.0 x 1.9, 1.95 tall; ChestLid (wood, iron) turns about (0, 1.32, 0.95);
            Coins, for the one chest that has them
  LARDER    Cask (wood, iron) 2.6 tall; Box; Jar_1 (clay, cloth, rope), Jar_2 (clay, wood); Ham (meat, bone, rope) hung by the
            hock, its middle at the origin; Sack (cloth, rope); Loaf
  GROUND    Rock_1..3, Drift_1..3 (2.8 x 1.2, flat), Rag_1..2, Blanket, Web (its corner at the origin, walls toward +X and +Z)
  WARD      Cot_Wood, Sheet_Cloth (over it)
  CRYPT     Tomb_Stone, along Z, 2.2 tall; TombLid_Stone, its underside at y 0
  QUARRY    Cart (wood, iron, load), along Z; Pick, Hammer (haft up from the origin); Saw (frame, blade, cord), along X, its middle at the
            origin; Balk_1..2, along Z
  LEVER     LeverPlate_Iron on the wall behind (+Z); LeverThrow (iron, wood) up from the axle, which is the origin of both
  BELL      BellHang_Iron, Bell_Bronze, BellClapper_Iron: the pin they hang from is the origin; BellRope (rope, wool), y 0 = the floor
  TABLE     Table_Wood, 2.6 x 1.6, its top at y 2.475; Trestle_Wood, 6.4 x 2.9, its top at y 3.3; Bench_Wood, 5.0 x 1.2, 1.8 tall
  LETTER    Letter (page, ink, wax, ribbon): a sheet that lies open, 1.5 x 2.1, one end still rolled; read from -Z
  STRAW     Litter_Hay, a bed of straw on the floor, 4.2 x 2.4

One unit is one stud, +Y up. One object, one material; tools/DressVault.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "vault_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(2512)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "oak": material("oak", srgb(104, 80, 58), 0, 0.8),
    "wood": material("wood", srgb(122, 98, 74), 0, 0.8),
    "iron": material("iron", srgb(70, 66, 62), 0.8, 0.55),
    "bronze": material("bronze", srgb(122, 96, 56), 0.9, 0.45),
    "gold": material("gold", srgb(196, 150, 64), 1.0, 0.35),
    "linen": material("linen", srgb(164, 150, 122), 0, 1.0),
    "cloth": material("cloth", srgb(112, 98, 80), 0, 1.0),
    "rope": material("rope", srgb(140, 116, 82), 0, 0.95),
    "clay": material("clay", srgb(142, 98, 70), 0, 0.8),
    "meat": material("meat", srgb(92, 50, 38), 0, 0.55),
    "bone": material("bone", srgb(188, 176, 148), 0, 0.7),
    "bread": material("bread", srgb(136, 96, 56), 0, 0.95),
    "sand": material("sand", srgb(166, 142, 104), 0, 1.0),
    "stone": material("stone", srgb(158, 146, 122), 0, 0.95),
    "load": material("load", srgb(96, 90, 82), 0, 0.95),
    "hay": material("hay", srgb(176, 148, 96), 0, 1.0),
    "page": material("page", srgb(206, 184, 140), 0, 0.95),
    "ink": material("ink", srgb(44, 32, 26), 0, 0.9),
    "wax": material("wax", srgb(112, 30, 30), 0, 0.45),
    "web": material("web", srgb(200, 200, 196), 0, 0.9),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
U = V((0, 1, 0))
X = V((1, 0, 0))
uni = random.uniform


def band(pts, across, wide, t):
    """a flat strip of iron laid along a line of points, `across` its width; its underside is the line"""
    across = V(across).normalized()
    pts = [V(p) for p in pts]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = d.cross(across).normalized()
        rings.append([bm.verts.new(B(p + across * a + n * h)) for a, h in ((-wide / 2, 0), (wide / 2, 0), (wide / 2 - 0.01, t), (-wide / 2 + 0.01, t))])
    for i in range(len(rings) - 1):
        for k in range(4):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % 4], rings[i + 1][(k + 1) % 4], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def slab(outline, z0, z1, n=8, worn=0.02, soft=0.05):
    """an outline (x, y) drawn along Z, its long edges and its ends worn"""
    s = V((uni(0, 50), uni(0, 50), uni(0, 50)))
    cx = sum(x for x, _ in outline) / len(outline)
    cy = sum(y for _, y in outline) / len(outline)
    bm = bmesh.new()
    rows = []
    stops = [0.0, soft / (z1 - z0)] + [(i + 1) / (n + 1) for i in range(n)] + [1 - soft / (z1 - z0), 1.0]
    for t in stops:
        z = z0 + (z1 - z0) * t
        k = 1 - (soft / max(1e-3, max(abs(x - cx) for x, _ in outline)) if t in (0.0, 1.0) else 0)
        ring = []
        for x, y in outline:
            q = V((x, y, z))
            w = noise.noise(q * 1.1 + s) * worn + noise.noise(q * 3.7 + s) * worn * 0.8
            ring.append(bm.verts.new(B(V((cx + (x - cx) * k * (1 + w), cy + (y - cy) * k * (1 + w), z)))))
        rows.append(ring)
    m = len(outline)
    for i in range(len(rows) - 1):
        for j in range(m):
            bm.faces.new((rows[i][j], rows[i][(j + 1) % m], rows[i + 1][(j + 1) % m], rows[i + 1][j]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def turned(bm, a, about=(0, 0, 0), axis="Y"):
    m = Matrix.Rotation(math.radians(a), 3, axis)
    c = V(about)
    return transform(bm, lambda p: c + m @ (p - c))


# ======================================================================================================================
# THE CHEST
# ======================================================================================================================
CW, CD, CH = 1.5, 0.95, 1.32
w = []
for y, h in ((0.44, 0.60), (1.02, 0.56)):
    for z in (-CD + 0.06, CD - 0.06):
        w.append(timber((-CW + 0.02, y, z), (CW - 0.02, y, z), 0.12, h, bev=0.02, n=6, worn=0.012))
    for x in (-CW + 0.07, CW - 0.07):
        w.append(timber((x, y, -CD + 0.10), (x, y, CD - 0.10), 0.12, h, bev=0.02, n=4, worn=0.012))
for k in range(3):
    w.append(timber((-CW + 0.1, 0.20, -0.56 + k * 0.56), (CW - 0.1, 0.20, -0.56 + k * 0.56), 0.54, 0.08, bev=0.012, n=2, worn=0.006))
for x in (-1.12, 1.12):                                                              # it stands on two skids
    w.append(timber((x, 0.08, -CD - 0.02), (x, 0.08, CD + 0.02), 0.26, 0.17, bev=0.04, n=4, worn=0.02))
finish("Chest_Wood", each(merge(w)), "oak", 34)

RY, RZ = 0.56, CD + 0.03                                                             # the lid is coopered: staves on two round ends


def dome(a, out=0.0):
    return V((0, CH + 0.03 + max(0.0, math.sin(a)) * (RY + out), math.cos(a) * (RZ + out)))


w = []
N = 7
for k in range(N):
    a = (k + 0.5) / N * math.pi
    p = dome(a, -0.05)
    d = (dome(a + 0.02) - dome(a - 0.02)).normalized()
    wide = (dome((k + 1) / N * math.pi) - dome(k / N * math.pi)).length
    w.append(timber(V((-CW - 0.03, 0, 0)) + p, V((CW + 0.03, 0, 0)) + p, wide * 0.985, 0.10, up=d.cross(X), bev=0.02, n=6, worn=0.010))
for s in (-1, 1):
    bm = prism([(dome(i / 10 * math.pi, -0.10).z, dome(i / 10 * math.pi, -0.10).y) for i in range(11)], 0, 0.10, bev=0.0)
    w.append(transform(bm, lambda p, s=s: V((s * (CW - 0.03) - (p.z if s > 0 else -p.z), p.y, p.x))))
finish("ChestLid_Wood", each(merge(w)), "oak", 34)

ir, li = [], []
for x in (-0.92, 0.92):
    ir.append(band([(x, CH - 0.01, -CD - 0.012), (x, 0.7, -CD - 0.012), (x, 0.16, -CD - 0.012)], X, 0.20, 0.045))
    ir.append(band([(x, 0.16, CD + 0.012), (x, 0.7, CD + 0.012), (x, CH - 0.01, CD + 0.012)], X, 0.20, 0.045))
    li.append(band([dome(math.pi - i / 14 * math.pi, 0.008) + V((x, 0, 0)) for i in range(15)], X, 0.20, 0.04))
    for y in (0.34, 0.62, 0.90, 1.18):
        ir.append(peg((x, y, -CD - 0.05), (0, 0, -1), 0.045, 0.03))
    for i in (2, 5, 9, 12):
        q = dome(math.pi - i / 14 * math.pi, 0.03) + V((x, 0, 0))
        li.append(peg(q, q - V((x, CH, 0)), 0.045, 0.03))
    ir.append(cyl((x - 0.16, CH + 0.01, CD + 0.05), (x + 0.16, CH + 0.01, CD + 0.05), [(0, 0.05), (0.02, 0.06), (0.30, 0.06), (0.32, 0.05)], 8))    # the hinge
for sx in (-1, 1):                                                                   # corner irons, and a ring to carry it by
    for sz in (-1, 1):
        for y in (0.30, 1.10):
            ir.append(timber((sx * (CW - 0.30), y, sz * (CD + 0.012)), (sx * (CW + 0.012), y, sz * (CD + 0.012)), 0.03, 0.17, bev=0.008, n=1, worn=0))
            ir.append(timber((sx * (CW + 0.012), y, sz * (CD + 0.012)), (sx * (CW + 0.012), y, sz * (CD - 0.30)), 0.03, 0.17, bev=0.008, n=1, worn=0))
    ir.append(peg((sx * CW, 0.98, 0), (sx, 0, 0), 0.10, 0.08))
    ring = [V((sx * (CW + 0.09 + 0.05 * (1 - math.cos(a))), 0.76 + 0.21 * math.cos(a), 0.21 * math.sin(a))) for a in [i / 14 * math.tau for i in range(15)]]
    ir.append(tube(ring, [0.034] * 15, 6))
ir.append(prism([(-0.24, 0.72), (-0.17, 0.62), (0.17, 0.62), (0.24, 0.72), (0.24, 1.20), (0.17, 1.29), (-0.17, 1.29), (-0.24, 1.20)], -CD - 0.045, -CD, bev=0.012))
ir.append(peg((0, 0.86, -CD - 0.045), (0, 0, -1), 0.05, 0.012))
li.append(band([dome(math.pi - i / 14 * math.pi, 0.0) for i in range(0, 4)][::-1] + [V((0, CH - 0.18, -CD - 0.05))], X, 0.15, 0.035))     # the hasp
finish("Chest_Iron", each(merge(ir)), "iron", 40)
finish("ChestLid_Iron", each(merge(li)), "iron", 40)


def cloth(w0, l0, h, seed, nu, nv, folds=2.0, ragged=0.12, skirt=0.03, lean=0.0):
    """a cloth let fall on the floor: folds that run one way, a torn edge, its rim on the ground"""
    s = V((seed * 7.3, seed * 3.1, seed * 5.7))

    def f(u, v):
        x, z = (u - 0.5), (v - 0.5)
        e = min(u, 1 - u, v, 1 - v)
        n = noise.noise(V((x * 4, 0, z * 4)) + s)
        X0 = x * w0 * (1 + ragged * noise.noise(V((0, z * 5, 1)) + s) * 2) + n * 0.10 * w0
        Z0 = z * l0 * (1 + ragged * noise.noise(V((x * 5, 0, 2)) + s) * 2) + noise.noise(V((x * 3, 5, z * 3)) + s) * 0.10 * l0
        a = x * folds * 4.6 + z * folds * 1.7 + n * 2.4
        y = h * (0.42 + 0.58 * abs(math.sin(a))) * (0.55 + 0.9 * abs(noise.noise(V((x * 2.2, 9, z * 2.2)) + s)) * 1.5)
        k = min(1.0, e / 0.10)
        return V((X0, (y + lean * z) * (k * 0.85 + 0.15) if e > 1e-6 else -skirt, Z0))
    return grid_surface(f, nu, nv)


bm = cloth(2.68, 1.62, 0.34, 3, 16, 12, 1.5, 0.0, 0.0)
finish("Chest_Linen", transform(bm, lambda p: V((max(-1.36, min(1.36, p.x)), p.y + 0.62, max(-0.82, min(0.82, p.z))))), "linen", 70)
c = [transform(cloth(2.68, 1.62, 0.12, 8, 12, 8, 1.0, 0.0, 0.0), lambda p: V((max(-1.36, min(1.36, p.x)), p.y + 0.72 + 0.20 * max(0, 1 - (p.x / 1.3) ** 2), max(-0.82, min(0.82, p.z)))))]
for k in range(230):
    x, z = uni(-1.26, 1.26), uni(-0.74, 0.74)
    y = 0.80 + 0.22 * max(0, 1 - (x / 1.3) ** 2) + uni(-0.01, 0.05)
    d = V((uni(-0.45, 0.45), 1, uni(-0.45, 0.45))).normalized()
    c.append(cyl(V((x, y, z)), V((x, y, z)) + d, [(0, 0.115), (0.024, 0.115)], 8))
finish("Coins", merge(c), "gold", 30)

# ======================================================================================================================
# THE LARDER
# ======================================================================================================================
STAVES = 15


def cask_r(y):
    return 0.93 + 0.20 * math.sin(math.pi * (y / 2.6)) ** 0.9


PROF = [(2.6 * i / 9, cask_r(2.6 * i / 9), 1) for i in range(10)] + [(2.6, 0.84, 1), (2.44, 0.83, 0), (2.44, 0.42, 2), (2.45, 0.0, 0)]


def cask(u, v):
    y, r, kind = PROF[int(round(v * (len(PROF) - 1)))]
    k = int(round(u * STAVES * 3)) % 3
    a = (u + (0.12 / (STAVES * 3) * (1 if k == 1 else -1 if k == 2 else 0))) * math.tau
    if kind == 1:
        r -= 0.022 if k == 0 else 0
        y += (noise.noise(V((int(u * STAVES + 1e-6) * 3.1, 0, 0))) * 0.03) if y > 2.5 else 0
    return V((math.cos(a) * r, y, math.sin(a) * r))


finish("Cask_Wood", merge([grid_surface(cask, STAVES * 3, len(PROF) - 1, closed_u=True), peg((-1.10, 1.3, 0), (-1, 0, 0), 0.09, 0.06)]), "oak", 24)


def ringband(y, half, grow=0.012, seg=34):
    def f(u, v):
        a = u * math.tau
        o, dy = ((0.0, -half), (0.028, -half), (0.028, half), (0.0, half))[int(round(v * 3))]
        r = cask_r(y + dy) + grow + o
        return V((math.cos(a) * r, y + dy, math.sin(a) * r))
    return grid_surface(f, seg, 3, closed_u=True)


finish("Cask_Iron", each(merge([ringband(y, h) for y, h in ((0.16, 0.09), (0.72, 0.075), (1.88, 0.075), (2.44, 0.09))])), "iron", 40)

b = []
for side in range(4):
    for k in range(4):
        if side == 1 and k == 2:
            continue                                                                  # one board is gone
        y = 0.27 + k * 0.49
        b.append(turned(timber((-0.97, y, -0.90), (0.97, y, -0.90), 0.085, 0.455, bev=0.016, n=3, worn=0.012), side * 90))
    for x in (-0.82, 0.82):
        b.append(turned(timber((x, 0.02, -0.98), (x, 1.98, -0.98), 0.24, 0.08, up=(0, 0, 1), bev=0.016, n=3, worn=0.010), side * 90))
for k in range(4):
    b.append(timber((-0.98, 1.97, -0.735 + k * 0.49), (0.98, 1.97, -0.735 + k * 0.49), 0.455, 0.08, bev=0.016, n=3, worn=0.012))
for x in (-0.6, 0.6):
    b.append(timber((x, 2.05, -0.98), (x, 2.05, 0.98), 0.22, 0.08, bev=0.016, n=3, worn=0.010))
b.append(box((0, 0.9, 0), (1.66, 1.7, 1.66)))                                         # the dark behind the gaps
finish("Box_Wood", each(merge(b)), "wood", 34)


def pot(prof, seg=16):
    return lathe_y(prof, seg)


finish("Jar_1_Clay", pot([(0, 0), (0, 0.19), (0.05, 0.215), (0.26, 0.27), (0.48, 0.265), (0.62, 0.20), (0.68, 0.185), (0.73, 0.205), (0.74, 0.0)], 14), "clay", 50)


def cap(u, v):
    a = u * math.tau
    r = (0.02, 0.15, 0.215, 0.225, 0.215, 0.29)[int(round(v * 5))]
    y = (0.775, 0.77, 0.745, 0.70, 0.655, 0.58)[int(round(v * 5))]
    k = 1 + (0.10 * math.sin(a * 9) if v > 0.9 else 0.0)
    return V((math.cos(a) * r * k, y + (0.02 * math.sin(a * 9 + 1) if v > 0.9 else 0), math.sin(a) * r * k))


finish("Jar_1_Cloth", grid_surface(cap, 27, 5, closed_u=True), "linen", 70)
finish("Jar_1_Rope", coil((0, 0.665, 0), (0, 1, 0), 0.232, 0.03, 2, 0.013, 4, 14), "rope", 60)
finish("Jar_2_Clay", pot([(0, 0), (0, 0.24), (0.06, 0.30), (0.24, 0.37), (0.40, 0.34), (0.47, 0.29), (0.52, 0.315), (0.54, 0.30), (0.54, 0.0)], 16), "clay", 50)
finish("Jar_2_Wood", merge([cyl((0, 0.54, 0), (0, 0.62, 0), [(0, 0.29), (0.02, 0.33), (0.06, 0.33), (0.075, 0.30)], 14), cyl((0, 0.60, 0), (0, 0.72, 0), [(0, 0.05), (0.05, 0.05), (0.08, 0.08), (0.12, 0.05)], 8)]), "wood", 40)

HAM = [(1.10, 0.13), (0.92, 0.12), (0.70, 0.17), (0.42, 0.33), (0.10, 0.52), (-0.24, 0.62), (-0.56, 0.60), (-0.82, 0.46), (-0.98, 0.26), (-1.05, 0.0)]


def ham(u, v):
    i = v * (len(HAM) - 1)
    k = min(int(i), len(HAM) - 2)
    f = i - k
    y = HAM[k][0] * (1 - f) + HAM[k + 1][0] * f
    r = HAM[k][1] * (1 - f) + HAM[k + 1][1] * f
    a = u * math.tau
    q = V((math.cos(a), y, math.sin(a)))
    r *= 1 + noise.noise(q * 1.6) * 0.16 + noise.noise(q * 4.2) * 0.05
    return V((math.cos(a) * r * 1.0 + 0.10 * math.sin(y * 1.4), y, math.sin(a) * r * 0.68))


finish("Ham_Meat", grid_surface(ham, 22, 18, closed_u=True, cap=False), "meat", 60)
finish("Ham_Bone", merge([rod((0.10, 1.00, 0), (0.11, 1.24, 0), 0.055, 7), rock((0.08, 1.26, 0.01), 0.085, (1, 0.8, 1), 1, 0.2), rock((0.16, 1.26, -0.02), 0.075, (1, 0.8, 1), 1, 0.2)]), "bone", 60)
finish("Ham_Rope", merge([coil((0.09, 0.98, 0), (0, 1, 0), 0.145, 0.10, 3, 0.022, 5, 12), tube([V((0.0, 1.0, -0.13)), V((0.0, 1.2, -0.10)), V((0.0, 1.42, 0)), V((0.02, 1.2, 0.10)), V((0.05, 1.0, 0.13))], [0.022] * 5, 5)]), "rope", 60)

SK = [(-0.02, 0.0), (0.0, 0.72), (0.10, 0.92), (0.45, 1.06), (0.95, 1.05), (1.45, 0.92), (1.80, 0.66), (1.98, 0.32), (2.06, 0.20), (2.14, 0.26), (2.36, 0.46), (2.42, 0.44), (2.20, 0.14)]


def sack(u, v):
    i = v * (len(SK) - 1)
    k = min(int(i), len(SK) - 2)
    f = i - k
    y = SK[k][0] * (1 - f) + SK[k + 1][0] * f
    r = SK[k][1] * (1 - f) + SK[k + 1][1] * f
    a = u * math.tau
    q = V((math.cos(a) * 1.0, y, math.sin(a)))
    pull = max(0, min(1, (y - 1.2) / 0.8))                                            # the folds run up into the neck
    r *= 1 + noise.noise(q * 1.1 + V((4, 0, 0))) * 0.20 + math.sin(a * 11 + noise.noise(q * 2) * 2) * (0.02 + 0.10 * pull)
    sag = 0.10 * math.sin(math.pi * min(1, y / 1.9))
    return V((math.cos(a) * r + sag, y, math.sin(a) * r * 0.80))


finish("Sack_Cloth", grid_surface(sack, 44, 24, closed_u=True, cap=False), "linen", 60)
finish("Sack_Rope", coil((0.01, 2.04, 0), (0, 1, 0), 0.23, 0.10, 3, 0.03, 5, 14, (1, 0.85)), "rope", 60)


def loaf(u, v):
    a, r = u * math.tau, v
    x, z = math.cos(a) * r, math.sin(a) * r
    y = 0.46 * (1 - r ** 2.6) ** 0.62 if r < 1 else 0
    y -= 0.075 * (math.exp(-(x / 0.055) ** 2) + math.exp(-(z / 0.055) ** 2)) * (1 if r < 0.72 else 0) * (1 if r > 0.02 else 1)
    k = 1 + 0.05 * noise.noise(V((x * 2, 3, z * 2)))
    return V((x * 0.62 * k, y * (1 + 0.10 * noise.noise(V((x * 4, 0, z * 4)))), z * 0.58 * k))


finish("Loaf", grid_surface(loaf, 28, 12, closed_u=True, cap=False), "bread", 60)

# ======================================================================================================================
# WHAT LIES ON THE FLOOR
# ======================================================================================================================
for i, (n, sq) in enumerate(((22, (1.0, 0.72, 0.9)), (16, (0.8, 0.9, 1.1)), (26, (1.2, 0.55, 0.85))), 1):
    finish(f"Rock_{i}", chunk(0.5, n, 60 + i, sq, 0.035), "stone", 24)


def drift(seed):
    s = V((seed * 3.3, seed * 5.1, 0))

    def f(u, v):
        a, r = u * math.tau, v
        e = 1 + 0.30 * noise.noise(V((math.cos(a) * 1.2, math.sin(a) * 1.2, seed)))
        x, z = math.cos(a) * r * 1.4 * e, math.sin(a) * r * 0.60 * e
        y = 0.36 * (1 - r * r) ** 1.6 * (1 + 0.45 * noise.noise(V((x, 0, z * 2)) * 1.4 + s))
        return V((x + 0.14 * y, y if r < 0.99 else -0.05, z))
    return grid_surface(f, 16, 5, closed_u=True)


for i in range(1, 4):
    finish(f"Drift_{i}", drift(i), "sand", 80)
finish("Rag_1", cloth(1.8, 1.2, 0.17, 1, 12, 9, 1.6, 0.16), "cloth", 70)
finish("Rag_2", cloth(1.5, 1.4, 0.24, 2, 12, 10, 2.2, 0.22), "cloth", 70)
finish("Blanket", cloth(3.2, 2.2, 0.26, 5, 18, 13, 1.7, 0.05), "cloth", 70)

thr = []
A, C0, D = V((-2.1, 0, 0)), V((0, 0, -2.1)), V((0, -2.0, 0))
rim = []
for p, q in ((A, C0), (C0, D), (D, A)):
    for k in range(5):
        rim.append(p.lerp(q, k / 5))
hub = V((-0.62, -0.58, -0.62))


def strand(p, q, sag=0.05, r=0.008, n=3):
    pts = [V(p).lerp(V(q), i / n) + V((0, -sag * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)]
    return tube(pts, [r] * (n + 1), 3, cap=False)


for p in rim:
    thr.append(strand(hub, hub.lerp(p, 1.04 if rim.index(p) % 5 == 0 else uni(0.72, 0.98)), 0.03, 0.010))
for t in (0.16, 0.28, 0.40, 0.53, 0.67, 0.82):
    for i in range(len(rim)):
        if uni(0, 1) < 0.10 + t * 0.10:
            continue                                                                  # an old web: some of it is gone
        thr.append(strand(hub.lerp(rim[i], t), hub.lerp(rim[(i + 1) % len(rim)], t), 0.05 * t + 0.01, 0.006, 2))
finish("Web", merge(thr), "web", 80)

# ======================================================================================================================
# THE WARD, THE CRYPT
# ======================================================================================================================
c = []
for x in (-1.15, 1.15):
    c.append(timber((x, 1.32, -2.95), (x, 1.32, 2.95), 0.20, 0.26, bev=0.045, n=7, worn=0.02))
    for z, h in ((-2.75, 1.62), (2.75, 2.45)):
        c.append(timber((x, 0, z), (x, h, z), 0.25, 0.25, up=(0, 0, 1), bev=0.05, n=5, worn=0.02))
for z in (-2.75, 2.75):
    c.append(timber((-1.1, 1.32, z), (1.1, 1.32, z), 0.18, 0.24, bev=0.04, n=4, worn=0.02))
for k in range(8):
    z = -2.35 + k * 0.67
    c.append(timber((-1.1, 1.38, z), (1.1, 1.38, z + uni(-0.04, 0.04)), 0.40, 0.07, bev=0.015, n=3, worn=0.012))
for k in range(2):
    c.append(timber((-1.1, 1.82 + k * 0.40, 2.76), (1.1, 1.82 + k * 0.40, 2.76), 0.08, 0.36, bev=0.018, n=4, worn=0.014))
finish("Cot_Wood", each(merge(c)), "wood", 34)


def sheet(u, v):
    x, z = (u - 0.5) * 2, (v - 0.5) * 2
    q = V((x * 1.4, 0, z * 2.6))
    y = 1.50 + 0.10 * noise.noise(q * 0.9) + 0.07 * abs(math.sin(z * 9 + x * 2.4 + noise.noise(q) * 3)) * (0.4 + abs(noise.noise(q * 0.7 + V((3, 0, 0)))))
    X0 = x * 1.18
    if x > 0.62:                                                                       # it has slid off one side
        k = (x - 0.62) / 0.38
        X0 = 1.18 * 0.62 + 0.545 * min(1, k * 1.7) + 0.05 * k
        y -= max(0, k - 0.45) * (1.25 + 0.55 * noise.noise(V((0, 1, z * 2.4))))
    return V((X0, y, z * 2.45 + 0.12 * noise.noise(V((x * 2, 4, 0)))))


finish("Sheet_Cloth", thicken(grid_surface(sheet, 18, 26), 0.03), "cloth", 70)

t = [slab([(-1.52, 0), (1.52, 0), (1.52, 0.22), (1.44, 0.30), (-1.44, 0.30), (-1.52, 0.22)], -3.32, 3.32, 9, 0.012),
     slab([(-1.32, 0.28), (1.32, 0.28), (1.32, 1.94), (-1.32, 1.94)], -3.12, 3.12, 6, 0.008),
     slab([(-1.40, 1.90), (1.40, 1.90), (1.50, 1.98), (1.50, 2.18), (-1.50, 2.18), (-1.50, 1.98)], -3.30, 3.30, 9, 0.012)]


def arcade(place, count, bay, first):
    """blind pointed arches on little shafts, cut in the face of the stone; place(along, y) gives a point on that face"""
    for k in range(count + 1):
        z = first + k * bay
        p, q = place(z, 0.28), place(z, 1.10)
        t.append(cyl(p, q, [(0, 0.13), (0.08, 0.13), (0.14, 0.075), (0.70, 0.07), (0.74, 0.12), (0.84, 0.13)], 10))
    for k in range(count):
        a, b = first + k * bay, first + (k + 1) * bay
        for c0, c1 in ((a, b), (b, a)):                                               # each side of the arch is struck from the other's foot
            pts = [place(c1 + (c0 - c1) * math.cos(i / 6 * math.pi / 3), 1.08 + bay * 0.86 * math.sin(i / 6 * math.pi / 3)) for i in range(7)]
            t.append(tube(pts, [0.075] * 7, 7))


for s in (-1, 1):
    arcade(lambda z, y, s=s: V((s * 1.33, y, z)), 7, 0.86, -3.01)
    arcade(lambda x, y, s=s: V((x, y, s * 3.13)), 3, 0.80, -1.20)
finish("Tomb_Stone", each(merge(t)), "stone", 34)

t = [slab([(-1.62, 0.0), (1.62, 0.0), (1.65, 0.05), (1.65, 0.20), (0.62, 0.46), (0.30, 0.52), (-0.30, 0.52), (-0.62, 0.46), (-1.65, 0.20), (-1.65, 0.05)], -3.5, 3.5, 11, 0.014, 0.06),
     timber((0, 0.545, -3.0), (0, 0.545, 3.0), 0.26, 0.13, bev=0.035, n=8, worn=0.012)]                                                       # a cross lies along it
for s in (-1, 1):
    t.append(timber((0, 0.55, 1.35), (s * 1.12, 0.36, 1.35), 0.26, 0.13, bev=0.035, n=4, worn=0.012))
    t.append(timber((s * 1.12, 0.36, 1.10), (s * 1.12, 0.36, 1.60), 0.16, 0.14, bev=0.035, n=2, worn=0.012))
t.append(timber((-0.26, 0.545, 2.98), (0.26, 0.545, 2.98), 0.16, 0.14, bev=0.035, n=2, worn=0.012))
finish("TombLid_Stone", each(merge(t)), "stone", 34)

# ======================================================================================================================
# THE QUARRY
# ======================================================================================================================
w = []
for k in range(3):
    y = 1.54 + k * 0.605
    for s in (-1, 1):
        w.append(timber((s * 1.58, y, -2.5), (s * 1.58, y, 2.5), 0.11, 0.58, bev=0.02, n=6, worn=0.016))
        w.append(timber((-1.52, y, s * 2.5), (1.52, y, s * 2.5), 0.11, 0.58, bev=0.02, n=4, worn=0.016))
for k in range(5):
    w.append(timber((-1.55 + 0.62 * k + 0.31, 1.22, -2.5), (-1.55 + 0.62 * k + 0.31, 1.22, 2.5), 0.58, 0.09, bev=0.016, n=2, worn=0.01))
for s in (-1, 1):
    w.append(timber((s * 0.92, 1.02, -2.95), (s * 0.92, 1.02, 2.95), 0.30, 0.32, bev=0.05, n=6, worn=0.02))
    for z in (-1.7, 0, 1.7):
        w.append(timber((s * 1.70, 1.16, z), (s * 1.70, 3.06, z), 0.20, 0.12, up=(1, 0, 0), bev=0.025, n=4, worn=0.012))
finish("Cart_Wood", each(merge(w)), "oak", 34)


def wheel(c, s):
    c = V(c)
    return cyl(c - X * 0.16 * s, c + X * 0.2 * s, [(0, 0.12), (0.02, 0.17), (0.08, 0.17), (0.10, 0.44), (0.10, 0.62), (0.06, 0.66), (0.06, 0.76), (0.20, 0.76), (0.21, 0.88), (0.28, 0.88), (0.28, 0.66), (0.22, 0.62), (0.20, 0.44), (0.26, 0.16), (0.38, 0.14), (0.39, 0.10)], 22)


i0 = []
for z in (-1.7, 1.7):
    i0.append(rod((-1.98, 0.88, z), (1.98, 0.88, z), 0.085, 8))
    for s in (-1, 1):
        i0.append(wheel((s * 1.62, 0.88, z), s))
        i0.append(timber((s * 0.92, 0.78, z - 0.2), (s * 0.92, 0.78, z + 0.2), 0.20, 0.30, bev=0.03, n=1, worn=0))
    i0.append(band([(-1.672, 3.05, z * 0.62), (-1.672, 1.2, z * 0.62)], (0, 0, -1), 0.17, 0.035))
    i0.append(band([(1.672, 1.2, z * 0.62), (1.672, 3.05, z * 0.62)], (0, 0, -1), 0.17, 0.035))
for s in (-1, 1):                                                                     # the lip, the corners, the hook
    i0.append(timber((s * 1.60, 3.10, -2.58), (s * 1.60, 3.10, 2.58), 0.19, 0.06, bev=0.012, n=2, worn=0.004))
    i0.append(timber((-1.66, 3.10, s * 2.52), (1.66, 3.10, s * 2.52), 0.19, 0.06, bev=0.012, n=2, worn=0.004))
    for t0 in (-1, 1):
        i0.append(timber((s * 1.655, 1.2, t0 * 2.45), (s * 1.655, 3.05, t0 * 2.45), 0.24, 0.035, up=(1, 0, 0), bev=0.008, n=1, worn=0))
        i0.append(timber((s * 1.53, 1.2, t0 * 2.575), (s * 1.53, 3.05, t0 * 2.575), 0.24, 0.035, up=(0, 0, 1), bev=0.008, n=1, worn=0))
    hook = [V((0, 1.02, s * 2.6)), V((0, 1.02, s * 3.05)), V((0, 0.98, s * 3.22)), V((0, 1.10, s * 3.34)), V((0, 1.24, s * 3.26))]
    i0.append(tube(hook, [0.07, 0.065, 0.06, 0.05, 0.035], 7))
i0.append(timber((-0.95, 1.02, -2.62), (0.95, 1.02, -2.62), 0.12, 0.22, bev=0.02, n=1, worn=0))
i0.append(timber((-0.95, 1.02, 2.62), (0.95, 1.02, 2.62), 0.12, 0.22, bev=0.02, n=1, worn=0))
finish("Cart_Iron", each(merge(i0)), "iron", 40)


def load(u, v):
    x, z = (u - 0.5) * 3.08, (v - 0.5) * 4.92
    q = V((x, 0, z))
    return V((x, 2.52 + 0.34 * (1 - (x / 1.6) ** 2) * (1 - (z / 2.5) ** 2) + 0.20 * noise.noise(q * 1.3) + 0.12 * noise.noise(q * 3.1), z))


l = [grid_surface(load, 16, 24)]
random.seed(77)
for k in range(46):
    x, z = uni(-1.32, 1.32), uni(-2.2, 2.2)
    r = uni(0.16, 0.36)
    p = load(x / 3.08 + 0.5, z / 4.92 + 0.5)
    l.append(transform(turned(chunk(r, 10, 200 + k, (1, 0.8, 1), 0.0), uni(0, 360)), lambda q, p=p, r=r: q + p - U * r * 0.35))
finish("Cart_Load", merge(l), "load", 24)

finish("Pick_Wood", timber((0, 0, 0), (0.02, 3.3, 0), 0.13, 0.19, 0.14, 0.24, up=(1, 0, 0), bev=0.045, n=8, worn=0.012), "wood", 40)
pk = tube([V((-1.05, 2.86, 0)), V((-0.72, 3.02, 0)), V((-0.32, 3.13, 0)), V((0, 3.16, 0)), V((0.32, 3.13, 0)), V((0.72, 3.02, 0)), V((1.0, 2.88, 0))], [0.02, 0.075, 0.10, 0.15, 0.10, 0.085, 0.075], 6)
finish("Pick_Iron", pk, "iron", 40)
finish("Hammer_Wood", timber((0, 0, 0), (-0.01, 2.5, 0), 0.13, 0.18, 0.13, 0.20, up=(1, 0, 0), bev=0.045, n=6, worn=0.012), "wood", 40)
finish("Hammer_Iron", slab([(-0.22, 2.12), (-0.16, 2.06), (0.16, 2.06), (0.22, 2.12), (0.22, 2.42), (0.16, 2.48), (-0.16, 2.48), (-0.22, 2.42)], -0.42, 0.42, 3, 0.02, 0.06), "iron", 34)
s0 = [timber((x, -0.52, 0), (x * 0.985, 0.62, 0), 0.10, 0.14, 0.09, 0.10, up=(1, 0, 0), bev=0.03, n=6, worn=0.01) for x in (-1.05, 1.05)]
s0.append(timber((-1.02, 0.10, 0), (1.02, 0.12, 0), 0.08, 0.13, bev=0.025, n=6, worn=0.012))
s0.append(timber((0.03, 0.62, 0.03), (0.05, 0.14, 0.05), 0.05, 0.08, up=(1, 0, 0), bev=0.012, n=2, worn=0.004))
finish("Saw_Wood", each(merge(s0)), "wood", 40)
bm = bmesh.new()
teeth = 30
top = [bm.verts.new(B((-1.05 + 2.1 * i / teeth, -0.36, 0))) for i in range(teeth + 1)]
low = [bm.verts.new(B((-1.05 + 2.1 * i / teeth, -0.50 - (0.055 if i % 2 else 0), 0))) for i in range(teeth + 1)]
for i in range(teeth):
    bm.faces.new((top[i], top[i + 1], low[i + 1], low[i]))
finish("Saw_Iron", thicken(bm, 0.02), "iron", 30)
cord = []
for ph in (0, math.pi):
    cord.append(tube([V((-1.0 + 2.0 * i / 16, 0.60 + 0.028 * math.sin(i * 1.5 + ph) - 0.02, 0.028 * math.cos(i * 1.5 + ph))) for i in range(17)], [0.022] * 17, 4))
finish("Saw_Rope", merge(cord), "rope", 60)
for i in (1, 2):
    finish(f"Balk_{i}", merge([timber((uni(-0.04, 0.04), 0, -3.3), (uni(-0.04, 0.04), 0, 3.3), 0.80, 0.86, 0.88, 0.80, bev=0.12, n=12, worn=0.045)]), "wood", 34)

# ======================================================================================================================
# THE LEVER, THE BELL, THE TABLE
# ======================================================================================================================
def arc(r, a0, a1, z, wide, t, n=16):
    """a flat bar bent on edge round the axle, in the plane of the wall"""
    def f(u, v):
        a = a0 + (a1 - a0) * v
        rr, zz = ((r - wide / 2, z - t / 2), (r + wide / 2, z - t / 2), (r + wide / 2, z + t / 2), (r - wide / 2, z + t / 2))[int(round(u * 4)) % 4]
        return V((math.sin(a) * rr, math.cos(a) * rr, zz))
    return grid_surface(f, 4, n, closed_u=True, cap=True)


p0 = [prism([(-0.62, -0.72), (-0.50, -0.86), (0.50, -0.86), (0.62, -0.72), (0.62, 0.50), (0.42, 0.72), (-0.42, 0.72), (-0.62, 0.50)], 0.17, 0.26, bev=0.02),
      cyl((0, 0, 0.18), (0, 0, -0.26), [(0, 0.26), (0.06, 0.26), (0.08, 0.17), (0.36, 0.17), (0.40, 0.20), (0.44, 0.17)], 14)]
A1 = math.radians(47)
for z in (-0.13, 0.15):
    p0.append(arc(1.42, -A1, A1, z, 0.16, 0.05))
for s in (-1, 1):
    e = V((math.sin(s * A1), math.cos(s * A1), 0)) * 1.42
    p0.append(rod(e + V((0, 0, -0.17)), e + V((0, 0, 0.24)), 0.075, 8))
    p0.append(timber((s * 0.46, 0.62, 0.20), (e.x, e.y, 0.20), 0.12, 0.05, up=(0, 0, 1), bev=0.012, n=2, worn=0))
    for y in (-0.62, 0.36):
        p0.append(peg((s * 0.46, y, 0.18), (0, 0, -1), 0.07, 0.05))
finish("LeverPlate_Iron", each(merge(p0)), "iron", 36)
finish("LeverThrow_Iron", each(merge([timber((0, -0.25, 0), (0, 2.25, 0), 0.10, 0.24, 0.09, 0.14, up=(1, 0, 0), bev=0.025, n=4, worn=0.004), cyl((0, 0, -0.10), (0, 0, 0.10), [(0, 0.20), (0.03, 0.23), (0.17, 0.23), (0.20, 0.20)], 12),
                                      cyl((0, 2.12, 0), (0, 2.26, 0), [(0, 0.09), (0.02, 0.115), (0.12, 0.115), (0.14, 0.09)], 10)])), "iron", 36)
finish("LeverThrow_Wood", cyl((0, 2.22, 0), (0, 3.05, 0), [(0, 0.10), (0.06, 0.115), (0.22, 0.10), (0.45, 0.125), (0.66, 0.115), (0.76, 0.15), (0.82, 0.13), (0.83, 0.05)], 12), "wood", 50)

outer = [(-0.24, 0.0), (-0.24, 0.20), (-0.27, 0.36), (-0.36, 0.48), (-0.55, 0.52), (-0.60, 0.545), (-0.64, 0.525), (-1.00, 0.58), (-1.30, 0.67), (-1.35, 0.70), (-1.39, 0.69), (-1.58, 0.82), (-1.70, 0.93), (-1.75, 0.92)]
inner = [(-1.74, 0.84), (-1.58, 0.72), (-1.30, 0.58), (-0.90, 0.50), (-0.50, 0.44), (-0.36, 0.30), (-0.34, 0.0)]
bell = [cyl((0, 0, 0), (0, -1, 0), [(-y, max(r, 0.004)) for y, r in outer] + [(-y, max(r, 0.004)) for y, r in inner], 30)]
for a in (0, 90):                                                                    # the canons: the loops it hangs by
    bell.append(turned(tube([V((-0.17, -0.27, 0)), V((-0.17, -0.10, 0)), V((-0.08, -0.02, 0)), V((0.08, -0.02, 0)), V((0.17, -0.10, 0)), V((0.17, -0.27, 0))], [0.045] * 6, 6), a))
finish("Bell_Bronze", merge(bell), "bronze", 40)
finish("BellClapper_Iron", merge([tube([V((0, -0.34, 0)), V((0, -0.9, 0)), V((0, -1.45, 0)), V((0, -1.62, 0)), V((0, -1.78, 0)), V((0, -1.96, 0))], [0.035, 0.04, 0.055, 0.14, 0.12, 0.05], 8)]), "iron", 50)
h = [rod((0, 0.0, -0.36), (0, 0.0, 0.36), 0.055, 8)]
for s in (-1, 1):
    h.append(band([(0, -0.09, s * 0.32), (0, 0.10, s * 0.32), (0, 0.63, s * 0.32)][::-s], X, 0.15, 0.04))
h.append(timber((0, 0.64, -0.36), (0, 0.64, 0.36), 0.16, 0.05, bev=0.012, n=1, worn=0))
finish("BellHang_Iron", each(merge(h)), "iron", 40)
r0 = []
for k in range(3):
    r0.append(tube([V((0.035 * math.cos(i * 0.62 + k * 2.094), 2.30 + 5.2 * i / 64, 0.035 * math.sin(i * 0.62 + k * 2.094))) for i in range(65)], [0.034] * 65, 4))
r0.append(rock((0, 2.26, 0), 0.13, (1, 0.9, 1), 2, 0.25))
for k in range(5):
    r0.append(tube([V((0, 2.2, 0)), V((0.05 * math.cos(k * 1.26), 2.02, 0.05 * math.sin(k * 1.26))), V((0.09 * math.cos(k * 1.26), 1.88, 0.09 * math.sin(k * 1.26)))], [0.02, 0.016, 0.008], 4))
finish("BellRope_Rope", merge(r0), "rope", 60)


def sally(u, v):
    a = u * math.tau
    r = 0.075 + 0.075 * math.sin(math.pi * v) ** 0.5 + 0.010 * math.sin(a * 5 + v * 40)
    return V((math.cos(a) * r, 2.75 + 1.15 * v, math.sin(a) * r))


finish("BellRope_Wool", grid_surface(sally, 15, 26, closed_u=True), "linen", 60)

w = [timber((-1.30, 2.395, z), (1.30, 2.395, z), 0.52, 0.16, bev=0.025, n=6, worn=0.014) for z in (-0.535, 0.0, 0.535)]
for x in (-0.92, 0.92):
    w.append(timber((x, 0.09, -0.72), (x, 0.09, 0.72), 0.26, 0.18, bev=0.045, n=4, worn=0.018))
    w.append(timber((x, 0.10, 0), (x, 2.20, 0), 0.62, 0.13, up=(1, 0, 0), bev=0.03, n=5, worn=0.014))
    w.append(timber((x, 2.25, -0.70), (x, 2.25, 0.70), 0.20, 0.15, bev=0.035, n=4, worn=0.014))
w.append(timber((-1.12, 0.85, 0), (1.12, 0.85, 0), 0.10, 0.28, bev=0.025, n=5, worn=0.014))
for s in (-1, 1):
    w.append(timber((s * 1.03, 0.70, 0), (s * 1.03, 1.06, 0), 0.05, 0.07, 0.09, 0.09, up=(0, 0, 1), bev=0.012, n=1, worn=0))
finish("Table_Wood", each(merge(w)), "oak", 34)

w = [timber((-3.2, 3.20, z), (3.2, 3.20, z), 0.70, 0.19, bev=0.03, n=10, worn=0.018) for z in (-1.08, -0.36, 0.36, 1.08)]
for x in (-2.15, 2.15):                                                               # two trestles under loose boards
    w.append(timber((x, 2.98, -1.34), (x, 2.98, 1.34), 0.30, 0.26, bev=0.05, n=5, worn=0.02))
    for s in (-1, 1):
        for o in (-0.34, 0.34):
            w.append(timber((x + o * 0.35, 2.92, s * 0.92), (x + o * 1.15, 0, s * 1.22), 0.20, 0.24, 0.18, 0.22, up=(0, 0, 1), bev=0.045, n=5, worn=0.018))
        w.append(timber((x - 0.30, 0.95, s * 1.12), (x + 0.30, 0.95, s * 1.12), 0.12, 0.17, bev=0.03, n=2, worn=0.012))
    w.append(timber((x, 0.95, -1.2), (x, 0.95, 1.2), 0.13, 0.20, bev=0.035, n=4, worn=0.014))
finish("Trestle_Wood", each(merge(w)), "oak", 34)
w = [timber((-2.5, 1.68, z), (2.5, 1.68, z), 0.56, 0.20, bev=0.04, n=8, worn=0.022) for z in (-0.29, 0.29)]
for x in (-1.85, 1.85):
    w.append(timber((x, 1.52, -0.52), (x, 1.52, 0.52), 0.24, 0.16, bev=0.035, n=3, worn=0.014))
    for s in (-1, 1):
        w.append(timber((x, 1.52, s * 0.34), (x + (0.18 if x > 0 else -0.18), 0, s * 0.54), 0.22, 0.22, 0.17, 0.17, up=(0, 0, 1), bev=0.045, n=4, worn=0.018))
finish("Bench_Wood", each(merge(w)), "oak", 34)

LW, LL = 0.74, 1.0


def leaf(u, v, lift=0.0):
    """the open sheet: flat in the middle, its corners turned up, the far end wound into a roll"""
    x, s = (u - 0.5) * 2 * LW, v
    if s < 0.74:
        k = s / 0.74
        z = -LL + k * 1.62
        q = V((x * 2.1, 0, z * 1.7))
        corner = max(0, 1 - k / 0.30) ** 2 * (0.30 + 0.70 * (2 * u - 1) ** 2) * 0.30
        y = 0.035 + corner + 0.045 * abs(noise.noise(q)) + 0.05 * k * math.sin(math.pi * k)
        x += 0.018 * noise.noise(V((0, z * 5, 1 if u > 0.5 else 2)))
        return V((x, y + lift, z))
    a = (s - 0.74) / 0.26 * math.tau * 1.55
    r = 0.155 - 0.062 * (s - 0.74) / 0.26
    return V((x * (1 + 0.012 * math.sin(a)), 0.055 + 0.155 - math.cos(a) * r + lift, -LL + 1.62 + math.sin(a) * r))


finish("Letter_Page", thicken(grid_surface(leaf, 14, 44), 0.012), "page", 60)


def over(x, z, by=0.016):
    return (x, leaf(x / (2 * LW) + 0.5, (z + LL) / 1.62 * 0.74).y + by, z)


ink = bmesh.new()
random.seed(9)
for row in range(11):
    v0 = 0.10 + row * 0.052
    u = 0.13 + (0.06 if row == 0 else 0)
    end = 0.88 if row < 10 else 0.46
    while u < end:
        long = uni(0.03, 0.13)
        u1 = min(end, u + long)
        h = uni(0.010, 0.016)
        n = max(1, int((u1 - u) / 0.03))
        for i in range(n):
            a, b = u + (u1 - u) * i / n, u + (u1 - u) * (i + 1) / n
            j = uni(-0.004, 0.004)
            q = [leaf(a, v0 + j, 0.017), leaf(b, v0 - j, 0.017), leaf(b, v0 + h, 0.017), leaf(a, v0 + h, 0.017)]
            ink.faces.new([ink.verts.new(B(p)) for p in (q[3], q[2], q[1], q[0])])
        u = u1 + 0.018
finish("Letter_Ink", ink, "ink", 60)
seal = rock((0.40, 0.075, 0.45), 0.135, (1.0, 0.28, 1.0), 2, 0.16)
finish("Letter_Wax", merge([seal, cyl((0.40, 0.08, 0.45), (0.40, 0.125, 0.45), [(0, 0.09), (0.035, 0.085), (0.04, 0.07), (0.03, 0.0)], 12)]), "wax", 50)
finish("Letter_Ribbon", merge([band([over(0.42, 0.45), over(0.50, 0.33), over(0.55, 0.20), over(0.60, 0.06)], (1, 0, 0.3), 0.075, 0.010), band([over(0.38, 0.45), over(0.36, 0.33), over(0.40, 0.18)], (1, 0, -0.2), 0.075, 0.010)]), "wax", 60)


def litter(u, v):
    a, r = u * math.tau, v
    x, z = math.cos(a) * r, math.sin(a) * r
    e = 1 + 0.16 * noise.noise(V((x * 1.7, 2, z * 1.7)))
    y = 0.52 * (1 - r ** 3) ** 0.8 * (1 - 0.30 * math.exp(-(x / 0.75) ** 2 - (z / 0.5) ** 2)) + 0.11 * noise.noise(V((x * 5, 0, z * 5))) * (1 - r)
    return V((x * 2.05 * e, y if r < 0.99 else -0.04, z * 1.18 * e))


bed = [grid_surface(litter, 34, 11, closed_u=True)]
random.seed(31)
for k in range(120):                                                                  # stalks out of its edge and across the top
    a, r = uni(0, math.tau), random.choice((uni(0.2, 0.9), uni(0.82, 1.05)))
    p = litter((a / math.tau) % 1, min(r, 0.98)) + U * 0.02
    d = V((math.cos(a + uni(-1.2, 1.2)), uni(-0.02, 0.22), math.sin(a + uni(-1.2, 1.2))))
    long = uni(0.28, 0.62)
    bed.append(tube([p, p + d * long * 0.5 + U * 0.02, p + d * long - U * 0.03], [0.018, 0.016, 0.008], 3))
finish("Litter_Hay", merge(bed), "hay", 60)

markers("Vault", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "vault.glb"), export_format="GLB", export_apply=True, export_animations=False)

# ----------------------------------------------------------------------------------------------------------------------
# the sheets
# ----------------------------------------------------------------------------------------------------------------------
photograph = sheets(OUT, ("Vault_M0", "Vault_MX", "Vault_MY"))


def show(name, *a, **k):
    if len(argv) < 2 or name in argv[1].split(","):
        photograph(name, *a, **k)


def lifted(at, turn, deg):
    """a lid turned about its hinge, then set down with its chest (in Blender's axes)"""
    hinge = Matrix.Translation(B((0, CH, CD)))
    return Matrix.Rotation(math.radians(turn), 4, "Z") @ hinge @ Matrix.Rotation(math.radians(deg), 4, "X") @ hinge.inverted()


show("chest", [("Chest", (-2.6, 0, 0), 25), ("ChestLid", (-2.6, 0, 0), 25), ("Chest", (2.0, 0, 0), -15), ("ChestLid", (2.0, 0, 0), lifted(0, -15, 100)), ("Coins", (5.6, -0.6, 0), 0)], (0.4, 4.6, -7.5), (0.6, 0.9, 0), lens=34)
show("larder", [("Cask", (-5, 0, 0), 20), ("Box", (-2.2, 0, 0.2), 25), ("Sack", (0.6, 0, 0), 0), ("Ham", (2.9, 1.4, 0), 25), ("Loaf", (4.6, 0, -1.4), 0), ("Jar_1", (5.4, 0, -0.6), 0), ("Jar_2", (6.4, 0, -0.6), 0), ("Table", (6.0, 0, 2.2), 0)], (0.6, 4.4, -9.5), (0.6, 1.1, 0), lens=32)
show("floor", [("Rock_1", (-5, 0, 0), 0), ("Rock_2", (-3.8, 0, 0), 0), ("Rock_3", (-2.6, 0, 0), 0), ("Drift_1", (-4.4, 0, 2.4), 0), ("Drift_2", (-1.2, 0, 2.4), 0), ("Rag_1", (-0.6, 0, 0), 0), ("Rag_2", (1.4, 0, 0), 30), ("Blanket", (4.2, 0, 0.6), 10), ("Web", (2.4, 3.4, 3.4), 0)],
     (-0.4, 5.0, -7.5), (-0.2, 0.8, 1.0), lens=30)
show("ward", [("Cot", (-4.4, 0, 0), 40), ("Sheet", (-4.4, 0, 0), 40), ("Tomb", (1.6, 0, 0), 55), ("TombLid", (1.8, 2.2, 0.1), 60)], (-0.6, 6.4, -11), (-0.8, 1.2, 0), lens=32)
show("quarry", [("Cart", (-3.2, 0, 0), 55), ("Pick", (1.4, 0, 0), 15), ("Hammer", (3.2, 0, 0), 60), ("Saw", (5.2, 1.4, 0), 10), ("Balk_1", (4.0, 0.45, 3.0), 80)], (0.6, 5.4, -10), (0.6, 1.5, 0), lens=32)
show("bell", [("Bell", (-2.6, 3.4, 0), 10), ("BellClapper", (-2.6, 3.4, 0), 0), ("BellHang", (-2.6, 3.4, 0), 10), ("BellRope", (-0.4, -1.4, 0), 0), ("LeverPlate", (2.2, 1.4, 0), 0), ("LeverThrow", (2.2, 1.4, 0), Matrix.Rotation(math.radians(35), 4, "Y"))], (0.2, 1.4, -7.5), (0, 2.2, 0), lens=36)
show("letter", [("Letter", (0, 0, 0), 14)], (0.3, 2.3, -2.5), (0, 0.05, 0), lens=42)
show("room", [("Trestle", (-2.6, 0, 0), 12), ("Bench", (3.4, 0, -1.2), 10), ("Litter", (2.8, 0, 3.2), 0)], (0, 5.4, -9), (0.4, 1.0, 0.6), lens=32)
print("DONE", len(made))
