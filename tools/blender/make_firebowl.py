"""
make_firebowl.py - the fire bowl of the lobby (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_firebowl.py -- <out_dir>

The developer, 2026-12-26: "not the wooden hangers: like what stood at altars, a kind of tripod with a bowl and a fire in it".

  Bowl_Bronze   the bowl: 2.9 across, its lip at y 3.72, beaten bronze with a rolled lip, a raised band and studs
  Bowl_Iron     three legs forged in one sweep: a scroll at the shoulder, in to a ring at the waist, out to a foot on a pad; a drop
                hangs from the ring
  Bowl_Coal     the bed of coals and three charred logs on it (their top about y 3.95)

One unit is one stud, +Y up, the origin on the ground under the middle. One object, one material; tools/LightLobby.luau gives
them the game's own and lights the fire at (0, 3.75, 0).
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "firebowl_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(26)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "bronze": material("bronze", srgb(132, 98, 58), 0.85, 0.45),
    "iron": material("iron", srgb(62, 58, 55), 0.8, 0.55),
    "coal": material("coal", srgb(40, 34, 30), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
sin, cos, tau, pi = math.sin, math.cos, math.tau, math.pi


def smooth(points, n):
    """a Catmull-Rom line through the points, n steps between two"""
    p = [V(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    return out


# --- the bowl -------------------------------------------------------------------------------------------------------------
LIP, R, DEEP = 3.72, 1.45, 0.98
outer = [(LIP - DEEP + DEEP * (1 - cos(t * pi / 2)) ** 0.92, R * sin(t * pi / 2) ** 0.9) for t in [k / 9 for k in range(10)]]
inner = [(y + 0.09, r * 0.94) for y, r in reversed(outer[:-1])]
prof = [(outer[0][0], 0.0)] + outer[1:] + [(LIP + 0.03, R * 0.975)] + [(LIP - 0.06, R * 0.93)] + inner[1:-1] + [(outer[0][0] + 0.1, 0.0)]


def bowl_fn(u, v):
    i = v * (len(prof) - 1)
    k = min(int(i), len(prof) - 2)
    f = i - k
    y = prof[k][0] * (1 - f) + prof[k + 1][0] * f
    r = prof[k][1] * (1 - f) + prof[k + 1][1] * f
    a = tau * u
    beat = 1 + 0.012 * noise.noise(V((cos(a) * 3.2, y * 4.0, sin(a) * 3.2)))      # the hammer's marks
    return V((r * beat * sin(a), y, r * beat * cos(a)))


def ring(y, r, t, seg=40, side=7):
    return tube([(r * sin(k / seg * tau), y, r * cos(k / seg * tau)) for k in range(seg + 1)], [t] * (seg + 1), seg=side, cap=False)


b = [grid_surface(bowl_fn, 40, len(prof) - 1, closed_u=True)]
b.append(ring(LIP + 0.02, R + 0.02, 0.085))                                       # the rolled lip
b.append(ring(LIP - 0.27, R * 0.985, 0.04))
for k in range(18):
    a = (k + 0.5) / 18 * tau
    b.append(ball((1.465 * sin(a), LIP - 0.14, 1.465 * cos(a)), 0.062, 8))
b.append(ball((0, LIP - DEEP - 0.02, 0), 0.2, 12, (1, 0.7, 1)))                    # the boss under it
finish("Bowl_Bronze", merge(b), "bronze", 50)

# --- the legs -------------------------------------------------------------------------------------------------------------
w = []
WAIST = 1.52
for k in range(3):
    a = k / 3 * tau + pi
    s, c = sin(a), cos(a)
    line = [(1.62, 3.42), (1.78, 3.50), (1.86, 3.36), (1.74, 3.22), (1.56, 3.26), (1.33, 3.06), (1.02, 2.66), (0.66, 2.14), (0.5, WAIST),
            (0.62, 0.98), (0.92, 0.44), (1.24, 0.13), (1.5, 0.12)]
    pts = smooth([(r * s, y, r * c) for r, y in line], 4)
    n = len(pts)
    rad = [0.05 + 0.075 * min(1, i / 14) - 0.02 * max(0, (i - n + 8) / 8) for i in range(n)]
    w.append(tube(pts, rad, seg=8))
    # the pad under the foot, the leaf where the leg takes the bowl
    w.append(cyl((1.42 * s, 0.0, 1.42 * c), (1.42 * s, 1, 1.42 * c), [(0.0, 0.0), (0.0, 0.25), (0.05, 0.27), (0.11, 0.2), (0.13, 0.0)], 14))
    w.append(ball((1.3 * s, 3.05, 1.3 * c), 0.17, 10, (1, 1.2, 1)))
    # the band where the leg is bound to the ring
    w.append(ball((0.5 * s, WAIST, 0.5 * c), 0.17, 10, (1, 0.8, 1)))
w.append(ring(WAIST, 0.47, 0.06, 24, 6))
w.append(ring(2.42, 0.86, 0.045, 28, 6))
# a drop from the middle of the ring, on three thin bars
for k in range(3):
    a = k / 3 * tau
    w.append(rod((0.45 * sin(a), WAIST, 0.45 * cos(a)), (0, WAIST - 0.12, 0), 0.035, 5))
w.append(cyl((0, WAIST - 0.62, 0), (0, WAIST, 0), [(0.0, 0.0), (0.1, 0.05), (0.26, 0.13), (0.4, 0.07), (0.5, 0.09), (0.56, 0.0)], 10))
finish("Bowl_Iron", merge(w), "iron", 50)

# --- the fire's bed -------------------------------------------------------------------------------------------------------
w = [lathe_y([(LIP - 0.55, 0.0), (LIP - 0.5, 1.02), (LIP - 0.3, 1.24), (LIP - 0.24, 1.0), (LIP - 0.1, 0.5), (LIP - 0.04, 0.0)], 22)]   # the ash
rnd = random.Random(5)
for k in range(46):
    a, r = rnd.uniform(0, tau), 1.16 * math.sqrt(rnd.random())
    y = LIP - 0.14 + 0.24 * (1 - (r / 1.2) ** 2) + rnd.uniform(-0.05, 0.05)
    bm = chunk(rnd.uniform(0.15, 0.25), 9, k + 3)
    for v in bm.verts:
        v.co = v.co + B((r * cos(a), y - 0.08, r * sin(a)))
    w.append(bm)
for k, (a, t) in enumerate(((0.4, 0.16), (2.5, 0.13), (4.4, 0.15))):
    s, c = sin(a), cos(a)
    p0, p1 = V((-0.95 * s, LIP - 0.02, -0.95 * c)), V((0.55 * s, LIP + 0.34 + 0.05 * k, 0.55 * c))
    side = V((c, 0, -s)) * (0.28 if k % 2 else -0.24)
    w.append(cyl(p0 + side, p1 + side * 0.3, [(0, 0), (0, t * 0.9), (0.4, t * 1.08), (0.9, t), (1.35, t * 0.95), (1.5, t * 0.8), (1.52, 0)], 8, spin=k))
finish("Bowl_Coal", merge(w), "coal", 30)

markers("Firebowl", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()), "TOTAL", sum(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "firebowl.glb"), export_format="GLB", export_apply=True, export_animations=False)
photograph = sheets(OUT, ("Firebowl_M0", "Firebowl_MX", "Firebowl_MY"))
photograph("bowl", [("Bowl", (-2.1, 0, 0), 0), ("Bowl", (2.1, 0, 0), 40)], (0.4, 5.6, -10), (0, 2.0, 0), res=(1300, 850), lens=42)
print("DONE", len(made))
