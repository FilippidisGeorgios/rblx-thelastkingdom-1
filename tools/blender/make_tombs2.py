"""
make_tombs2.py - the smaller things of the Catacombs (Blender 5.x, headless). make_tombs.py makes the stone and the frames.

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_tombs2.py -- <out_dir>

  Sign_Wood       three weathered planks on two stakes, 7.6 wide, 5.6 high; its front toward -Z, its foot at y = 0
  Roots_1, _2     roots that hang from the earth: they grow at y = 0 and hang down, 3 to 5 long
  Coffin_Wood     a plain coffin, open, 6.6 long along Z (the head toward -Z)      CoffinLid_Wood  its lid, lying flat
  Shroud_Linen    a body wrapped in linen, on its back, 5.6 long along X (head toward +X), its under side at y = 0
  Rubble_Stone    broken stone and clods, a low heap 4.6 wide
  Bier_Wood       a bier of two poles and slats, 7 long along Z, 1.5 high

One unit is one stud, +Y up. One object, one material; tools/BuildTombs.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "tombs2_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(31)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(150, 138, 116), 0, 0.95),
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "linen": material("linen", srgb(176, 162, 134), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform

# the sign: split planks, not sawn: their ends uneven
parts = []
for k, (y, w, dx, a) in enumerate(((2.55, 7.3, 0.1, 0.6), (3.55, 7.6, -0.08, -0.8), (4.52, 7.1, 0.05, 0.5))):
    t = math.radians(a)
    parts.append(timber((-w / 2 + dx, y - math.sin(t) * w / 2, 0), (w / 2 + dx, y + math.sin(t) * w / 2, 0), 0.2, 0.92, 0.2, uni(0.84, 0.95), (0, 1, 0), 0.05, 10, 0.03))
for s in (-1, 1):
    parts.append(timber((s * 2.7, -1.2, 0.26), (s * 2.62, 5.6, 0.2), 0.42, 0.36, 0.34, 0.3, (0, 0, 1), 0.06, 8, 0.03))
    for y in (2.55, 3.55, 4.52):
        parts.append(peg((s * 2.65, y + 0.1, -0.1), (0, 0, -1), 0.06, 0.04))
finish("Sign_Wood", merge(parts), "wood", 40)


def roots(n, spread, lo, hi):
    out = []
    for _ in range(n):
        x, z = uni(-spread, spread), uni(-spread * 0.6, spread * 0.6)
        L = uni(lo, hi)
        r = uni(0.07, 0.17)
        pts, rad = [], []
        dx, dz = uni(-0.35, 0.35), uni(-0.35, 0.35)
        k = 9
        ph = uni(0, 6)
        for i in range(k + 1):
            t = i / k
            pts.append((x + dx * L * t * t + 0.16 * math.sin(ph + t * 7) * (t + 0.15), 0.5 - (L + 0.5) * t, z + dz * L * t * t + 0.14 * math.cos(ph * 1.3 + t * 6) * (t + 0.15)))
            rad.append(max(r * (1 - t) ** 0.8, 0.012))
        out.append(tube(pts, rad, 6))
        for _b in range(random.randint(1, 3)):
            i = random.randint(2, k - 3)
            p = V(pts[i])
            l2 = uni(0.5, 1.5)
            a = uni(0, 6.28)
            sub = [tuple(p + V((math.cos(a) * l2 * 0.5 * s, -l2 * s, math.sin(a) * l2 * 0.5 * s)) + V((0.05 * math.sin(s * 9), 0, 0.05 * math.cos(s * 8)))) for s in (0, 0.25, 0.5, 0.75, 1)]
            out.append(tube(sub, [rad[i] * 0.6, rad[i] * 0.45, rad[i] * 0.3, rad[i] * 0.2, 0.01], 5))
    return out


finish("Roots_1", merge(roots(6, 1.3, 1.6, 4.2)), "wood", 60)
finish("Roots_2", merge(roots(4, 0.8, 2.4, 5.0)), "wood", 60)

# the coffin
OUTL = [(-0.72, -3.3), (0.72, -3.3), (1.22, -1.7), (0.78, 3.3), (-0.78, 3.3), (-1.22, -1.7)]
parts = []
for i in range(6):
    (x0, z0), (x1, z1) = OUTL[i], OUTL[(i + 1) % 6]
    parts.append(timber((x0, 0.72, z0), (x1, 0.72, z1), 0.14, 1.3, bev=0.03, n=5, worn=0.018))
bot = prism([(x * 0.97, z * 0.985) for x, z in OUTL], 0, 0.14, 0.02, 0.0)
parts.append(transform(bot, lambda p: V((p.x, 0.06 + p.z, p.y))))
finish("Coffin_Wood", merge(parts), "wood", 40)
lid = [prism([(x * 1.06 * (0.5 if x > 0 else 1), z * 1.02) for x, z in OUTL], 0, 0.13, 0.03, 0.02)]
parts = []
for a, b, k in ((-1.0, -0.36, 0), (-0.34, 0.32, 1), (0.34, 1.0, 2)):
    # three boards, cut to the coffin's outline
    def side(z):
        if z < -1.7:
            return 0.76 + (1.28 - 0.76) * (z + 3.36) / 1.66
        return 1.28 + (0.82 - 1.28) * (z + 1.7) / 5.0
    zs = [-3.36 + 6.7 * i / 12 for i in range(13)]
    pts = [(a * side(z), z) for z in zs] + [(b * side(z), z) for z in reversed(zs)]
    q = prism(pts, 0, 0.13, 0.015, 0.012)
    parts.append(transform(q, lambda p, k=k: V((p.x, p.z + 0.01 * k, p.y))))
for z in (-2.2, 1.9):
    parts.append(timber((-0.95 if z < 0 else -0.75, 0.2, z), (0.95 if z < 0 else 0.75, 0.2, z), 0.4, 0.12, bev=0.03, n=4, worn=0.01))
finish("CoffinLid_Wood", merge(parts), "wood", 40)

# the wrapped body
KEY = [(-2.85, 0.02, 0.34), (-2.75, 0.24, 0.36), (-2.45, 0.27, 0.40), (-2.0, 0.24, 0.26), (-1.3, 0.34, 0.34), (-0.6, 0.38, 0.38), (0.0, 0.58, 0.50), (0.5, 0.64, 0.52), (1.1, 0.72, 0.60), (1.55, 0.76, 0.56), (1.82, 0.55, 0.42), (2.0, 0.30, 0.34), (2.2, 0.40, 0.44), (2.5, 0.42, 0.48), (2.72, 0.30, 0.36), (2.85, 0.03, 0.30)]


def at_x(x):
    for (x0, w0, h0), (x1, w1, h1) in zip(KEY, KEY[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0)
            t = t * t * (3 - 2 * t)
            return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
    return KEY[-1][1], KEY[-1][2]


def wrapped(u, v):
    x = -2.85 + 5.7 * v
    w, h = at_x(min(max(x, -2.85), 2.85))
    a = u * math.tau
    c, s = math.cos(a), math.sin(a)
    # the linen goes round in slanting bands; it is drawn in where cords tie it
    band = 0.028 * abs(math.sin((x * 3.1 + math.sin(a) * 0.55) * math.pi))
    tie = sum(0.10 * math.exp(-((x - t) / 0.055) ** 2) for t in (-2.1, -0.65, 0.75, 1.93))
    k = 1 + band * 2.2 - tie + 0.05 * noise.noise(V((x * 1.4, c * 1.5, s * 1.5)))
    y = h * 0.92 + s * h * k * (0.95 if s > 0 else 0.9)
    return V((x, max(y, 0.0), c * w * k))


sh = grid_surface(wrapped, 20, 74, closed_u=True, cap=True)
cords = []
for t in (-2.1, -0.65, 0.75, 1.93):
    w, h = at_x(t)
    cords.append(tube([(t + 0.03 * math.sin(a * 2), max(h * 0.92 + math.sin(a) * h * 0.92, 0.02), math.cos(a) * w * 0.93) for a in [i / 16 * math.tau for i in range(17)]], [0.035] * 17, 5))
finish("Shroud_Linen", merge([sh] + cords), "linen", 60)

# broken stone and clods
parts = []
for _ in range(30):
    a, r = uni(0, 6.28), 2.3 * math.sqrt(uni(0, 1))
    k = uni(0.16, 0.6) * (1.15 - r / 3.2)
    parts.append(rock((math.cos(a) * r, k * 0.25 + 0.45 * max(0, 1 - r / 1.7), math.sin(a) * r * 0.75), k, (uni(0.9, 1.4), uni(0.6, 0.9), uni(0.8, 1.2)), 2, 0.5))
finish("Rubble_Stone", merge(parts), "stone", 34)

# the bier
parts = []
for s in (-1, 1):
    parts.append(timber((s * 0.95, 1.3, -3.6), (s * 0.95, 1.3, 3.6), 0.26, 0.28, bev=0.05, n=8, worn=0.02))
    for z in (-2.4, 2.4):
        parts.append(timber((s * 0.95, 0.0, z), (s * 0.95, 1.25, z), 0.24, 0.24, up=(0, 0, 1), bev=0.04, n=3, worn=0.015))
z = -2.8
while z < 2.9:
    parts.append(timber((-1.2, 1.5, z), (1.2, 1.5, z + uni(-0.05, 0.05)), 0.34, 0.1, bev=0.025, n=3, worn=0.012))
    z += 0.62
finish("Bier_Wood", merge(parts), "wood", 40)

markers("Tombs", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "tombs2.glb"), export_format="GLB", export_apply=True, export_animations=False)
show = sheets(OUT, ("Tombs_M0", "Tombs_MX", "Tombs_MY"))
show("a", [("Sign", (-5, 0, 0), 12), ("Coffin", (1.2, 0, 0), 60), ("CoffinLid", (2.5, 0, -4), 75), ("Bier", (7.5, 0, 0), 50)], (0, 6.5, -14), (1.2, 1.8, 0), lens=30)
show("b", [("Shroud", (-3, 0, -1), 15), ("Rubble", (3.4, 0, -1), 0), ("Roots_1", (-2.5, 6.6, 2), 0), ("Roots_2", (3, 6.6, 2), 0)], (0, 5, -13), (0, 2.6, 0), lens=34)
print("DONE", len(made))
