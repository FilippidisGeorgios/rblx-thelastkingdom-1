"""
make_tombs.py - what men built in the earth of the Catacombs (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_tombs.py -- <out_dir>

  Pier_Stone     a square pier of dressed blocks, 4.0 wide, 17 tall, for the hall in the middle (the map is pasted on it)
  Column_Stone   a round column of drums, 3.0 wide, 14 tall, chipped
  Arch_Stone     a doorway of rough voussoirs, 8.6 wide and 9.2 high inside, 1.9 deep; its middle at the origin, along X
  Frame_Wood     a miner's frame, two raking posts and a cap, 8.4 wide at the foot, 8.7 high inside; along X
  Hole_Stone     rough stones round a small hole, 4.2 wide and 4.1 high inside; along X
  Shelves_Stone  a wall of burial shelves, 9.4 wide, 7.4 high, 2.7 deep, six openings; its back at z = 0, front toward -Z
  Stand_Stone    a cut block for a lever, 2.2 wide, 4.5 high; its front face at z = 0 (toward -Z), its middle at x = 0
  Grille_Iron    the gate: 8.8 wide, 9.6 high, pointed below; its foot at y = 0
  Nail_Iron      a large hand-made nail, its head at the origin toward -Z

One unit is one stud, +Y up. One object, one material; tools/BuildTombs.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "tombs_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(2712)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(150, 138, 116), 0, 0.95),
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "iron": material("iron", srgb(62, 58, 55), 0.8, 0.6),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform


def worn(bm, k=0.05, f=0.8, bite=0.0):
    """stone that was cut square and has stood in the wet since: its faces wander, its corners are bitten"""
    s = V((uni(0, 60), uni(0, 60), uni(0, 60)))
    bm.normal_update()
    for v in bm.verts:
        p = R(v.co)
        d = noise.noise(p * f + s) * k + noise.noise(p * f * 3.7 + s) * k * 0.45
        if bite:
            b = noise.noise(p * 1.6 + s * 1.7)
            if b > 0.22:
                d -= (b - 0.22) * bite
        v.co += v.normal * d
    return bm


def block(c, size, bev=0.09, cuts=3, k=0.05, bite=0.0, rot=None):
    """a dressed block, finely enough divided to be worn"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = B((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=1, affect="EDGES", clamp_overlap=True)
    long = [e for e in bm.edges if e.calc_length() > 0.7]
    bmesh.ops.subdivide_edges(bm, edges=long, cuts=cuts, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    worn(bm, k, 0.8, bite)
    for v in bm.verts:
        p = R(v.co)
        if rot:
            p = rot @ p
        v.co = B((p.x + c[0], p.y + c[1], p.z + c[2]))
    return bm


def turn(ax, a):
    return Matrix.Rotation(a, 3, ax)


# the square pier: courses of two blocks, laid across each other, a plinth and a rough head
parts = [block((0, 0.45, 0), (5.0, 0.9, 5.0), 0.16, 3, 0.07, 0.3), block((0, 1.2, 0), (4.5, 0.6, 4.5), 0.14, 3, 0.05, 0.2)]
y = 1.5
i = 0
while y < 15.2:
    h = uni(1.15, 1.6)
    s = uni(-0.35, 0.35)
    w1, w2 = 2.0 + s, 2.0 - s
    if i % 2 == 0:
        parts.append(block((-2 + w1 / 2, y + h / 2, 0), (w1 - 0.03, h - 0.03, 4.0), 0.07, 3, 0.045, 0.18))
        parts.append(block((2 - w2 / 2, y + h / 2, 0), (w2 - 0.03, h - 0.03, 4.0), 0.07, 3, 0.045, 0.18))
    else:
        parts.append(block((0, y + h / 2, -2 + w1 / 2), (4.0, h - 0.03, w1 - 0.03), 0.07, 3, 0.045, 0.18))
        parts.append(block((0, y + h / 2, 2 - w2 / 2), (4.0, h - 0.03, w2 - 0.03), 0.07, 3, 0.045, 0.18))
    y += h
    i += 1
parts += [block((0, y + 0.35, 0), (4.7, 0.7, 4.7), 0.16, 3, 0.06, 0.25), block((0, y + 1.15, 0), (5.6, 0.95, 5.6), 0.2, 3, 0.08, 0.35)]
finish("Pier_Stone", merge(parts), "stone", 42)

# the round column: drums that no longer sit quite true
parts = [block((0, 0.4, 0), (3.9, 0.8, 3.9), 0.14, 3, 0.06, 0.3)]
y = 0.8
while y < 12.4:
    h = uni(1.5, 2.2)
    r = 1.42 - 0.012 * y
    d = cyl((uni(-0.05, 0.05), y, uni(-0.05, 0.05)), (0, y + h, 0), [(0, r - 0.09), (0.07, r), (h * 0.33, r + 0.02), (h * 0.66, r + 0.02), (h - 0.09, r), (h - 0.02, r - 0.09)], 22, uni(0, 6))
    parts.append(worn(d, 0.05, 0.9, 0.35))
    y += h
parts += [worn(cyl((0, y, 0), (0, y + 0.8, 0), [(0, 1.3), (0.12, 1.42), (0.5, 1.75), (0.8, 1.85)], 22), 0.05, 0.9, 0.3), block((0, y + 1.15, 0), (4.0, 0.75, 4.0), 0.14, 3, 0.06, 0.35)]
finish("Column_Stone", merge(parts), "stone", 42)

# the doorway: jambs of three stones, eleven wedge stones over
parts = []
HW, SPRING = 4.3, 4.9
for s in (-1, 1):
    y = -0.6
    for h, w in ((2.0, 1.75), (1.9, 1.45), (1.7, 1.7)):
        parts.append(block((s * (HW + w / 2), y + h / 2, 0), (w, h - 0.04, uni(1.8, 2.05)), 0.13, 3, 0.09, 0.3))
        y += h
N = 11
for k in range(N):
    a0, a1 = math.pi * k / N, math.pi * (k + 1) / N
    am = (a0 + a1) / 2
    r0, r1 = HW, HW + uni(1.35, 1.75) + (0.35 if k == N // 2 else 0)
    wide = (r0 + r1) / 2 * (a1 - a0) - 0.05
    b = block((0, 0, 0), (wide, r1 - r0, uni(1.75, 2.1)), 0.12, 2, 0.08, 0.3)
    bw = (r1 - r0) / 2
    for v in b.verts:
        p = R(v.co)
        t = (p.y + bw) / (2 * bw)
        p.x *= (r0 + (r1 - r0) * t) / ((r0 + r1) / 2)                                  # a wedge
        q = turn("Z", am - math.pi / 2) @ p
        m = (r0 + r1) / 2
        v.co = B((q.x + math.cos(am) * m, q.y + math.sin(am) * m + SPRING, q.z))
    parts.append(b)
finish("Arch_Stone", merge(parts), "stone", 42)

# the miner's frame
parts = [
    timber((-4.75, -0.5, 0), (-4.05, 8.9, 0), 0.95, 0.9, 0.85, 0.8, (0, 0, 1), 0.12, 9, 0.05),
    timber((4.8, -0.5, 0.1), (4.0, 8.9, 0), 0.9, 0.95, 0.8, 0.85, (0, 0, 1), 0.12, 9, 0.05),
    timber((-5.3, 9.25, 0), (5.35, 9.15, 0.05), 1.0, 0.95, 0.95, 0.9, (0, 1, 0), 0.13, 10, 0.055),
    timber((-4.15, 6.7, 0.02), (-2.7, 8.75, 0.02), 0.5, 0.5, None, None, (0, 0, 1), 0.07, 4, 0.03),
    timber((4.1, 6.8, 0.02), (2.8, 8.75, 0.02), 0.5, 0.5, None, None, (0, 0, 1), 0.07, 4, 0.03),
    timber((-4.6, 9.85, -0.5), (-1.2, 9.9, -0.3), 0.7, 0.22, None, None, (0, 1, 0), 0.04, 4, 0.03),
    timber((0.4, 9.88, 0.3), (4.7, 9.82, 0.45), 0.7, 0.22, None, None, (0, 1, 0), 0.04, 4, 0.03),
]
for s in (-1, 1):
    parts.append(peg((s * 3.2, 8.72, -0.28), (0, 0, -1), 0.08, 0.08))
    parts.append(peg((s * 4.05, 7.1, -0.28), (0, 0, -1), 0.08, 0.08))
finish("Frame_Wood", merge(parts), "wood", 40)

# rough stones round the small hole
parts = []
K = 11
for k in range(K):
    a = math.radians(-14 + 208 * k / (K - 1))
    r = uni(0.62, 0.92)
    x, yy = math.cos(a) * (2.1 + r * 0.72), 1.9 + math.sin(a) * (2.2 + r * 0.72)
    parts.append(rock((x, yy, uni(-0.2, 0.25)), r, (uni(0.95, 1.25), uni(0.75, 0.95), uni(1.0, 1.4)), 3, 0.34))
finish("Hole_Stone", merge(parts), "stone", 48)

# the burial shelves
parts = []
W, Hh, D = 9.4, 7.4, 2.7
rows = [0.0, 2.45, 4.75, 6.95]
for k, yy in enumerate(rows):
    x = -W / 2
    while x < W / 2 - 0.1:
        w = min(uni(2.6, 3.9), W / 2 - x)
        if W / 2 - x - w < 1.2:
            w = W / 2 - x
        parts.append(block((x + w / 2, yy + 0.2, -D / 2), (w - 0.03, 0.42, D + uni(-0.05, 0.18)), 0.07, 3, 0.045, 0.22))
        x += w
for x in (-W / 2 + 0.28, 0.0, W / 2 - 0.28):
    for k in range(3):
        y0, y1 = rows[k] + 0.4, rows[k + 1]
        parts.append(block((x, (y0 + y1) / 2, -D / 2 + 0.1), (0.56, y1 - y0 + 0.04, D - 0.2), 0.08, 3, 0.05, 0.25))
parts.append(block((0, Hh / 2, -0.12), (W - 0.1, Hh - 0.3, 0.24), 0.04, 5, 0.07))
finish("Shelves_Stone", merge(parts), "stone", 42)

# the block a lever stands on
finish("Stand_Stone", merge([block((0, 0.25, 0.75), (2.7, 0.9, 2.0), 0.12, 3, 0.05, 0.25), block((0, 2.5, 0.72), (2.2, 4.0, 1.44), 0.1, 4, 0.045, 0.16)]), "stone", 42)

# the gate
parts = []
xs = [-4.0 + 0.8 * k for k in range(11)]
for x in xs:
    parts.append(cyl((x, 0.0, 0), (x, 9.6, 0), [(0, 0.01), (0.55, 0.17), (0.62, 0.135), (4.8, 0.14), (9.6, 0.135)], 8))
for yy in (1.7, 4.4, 7.1, 9.0):
    parts.append(timber((-4.35, yy, -0.02), (4.35, yy, 0.02), 0.14, 0.42, bev=0.03, n=10, worn=0.012, up=(0, 1, 0)))
    for x in xs:
        parts.append(peg((x, yy, -0.10), (0, 0, -1), 0.075, 0.05))
for x in (-4.38, 4.38):
    parts.append(timber((x, 0.7, 0), (x, 9.6, 0), 0.3, 0.34, bev=0.04, n=8, worn=0.015, up=(0, 0, 1)))
finish("Grille_Iron", merge(parts), "iron", 40)

finish("Nail_Iron", merge([chunk(0.12, 14, 5, (1, 1, 0.6), 0.1), cyl((0, 0.05, 0), (0, 0.05, 0.4), [(0, 0.035), (0.35, 0.025), (0.4, 0.002)], 6)]), "iron", 40)

markers("Tombs", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "tombs.glb"), export_format="GLB", export_apply=True, export_animations=False)

show = sheets(OUT, ("Tombs_M0", "Tombs_MX", "Tombs_MY"))
show("stone", [("Pier", (-7, 0, 0), 25), ("Column", (-1, 0, 1), 0), ("Arch", (8, 0.6, 1), -15)], (1, 8.5, -25), (1, 7.2, 0), lens=30)
show("wood", [("Frame", (-6, 0.5, 0), 20), ("Grille", (6, 0, 0), -15)], (0, 5.6, -18), (0, 4.8, 0), lens=28)
show("small", [("Hole", (-6, 0.2, 0), 10), ("Shelves", (4.4, 0, 1), -14), ("Stand", (-1.6, 0, -1.5), 18), ("Nail", (-2.6, 5.2, -1), 30)], (0, 4.6, -14), (0, 3.2, 0), lens=30)
print("DONE", len(made))
