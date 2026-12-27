"""
make_works.py - the machines of the kitchens and the smithy, the stones of the buried passage, the child's room, the album
(Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_works.py -- <out_dir>

  Gallows_Wood, _Iron     a post with an arm over a fire; its front toward -Z. The chain one pulls hangs at the back
  Cauldron_Iron           hangs from the arm; its origin is the axis it tips about (the ears), its rim 0.4 above
  PitStones_Stone, PitLogs_Wood   the fire under it, about its own middle
  BellPost_Wood, SupperBell_Bronze (origin: the axis it swings about), BellRope_Hemp
  RamFrame_Wood, RamRoof_Wood, RamFrame_Iron, RamBeam_Wood, RamBeam_Iron   the ram on wheels, 18 long, its head toward -Z
  RamWheel_Wood, _Iron    one wheel about its own middle, its axle along X
  GateBoard_Wood, _Iron   one board of a timber gate: 5.7 wide, 27 high, its foot at y = 0
  Boulder_1 .. _4         broken stone, about 2 across
  ChildBed_Wood, _Linen   a small bed, its head toward +Z      ToyHorse_Wood   a carved horse on wheels, 1.5 long
  Lectern_Wood, Book_Leather, Book_Paper   the album lying open on its stand; its reader stands at -Z

One unit is one stud, +Y up. One object, one material; tools/BuildWorks.luau gives it the game's own.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "works_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "stone": material("stone", srgb(150, 138, 116), 0, 0.95),
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "pale": material("pale", srgb(150, 118, 82), 0, 0.8),
    "iron": material("iron", srgb(66, 62, 58), 0.7, 0.6),
    "bronze": material("bronze", srgb(128, 98, 54), 0.8, 0.45),
    "linen": material("linen", srgb(176, 162, 134), 0, 0.95),
    "paper": material("paper", srgb(226, 208, 170), 0, 0.95),
    "leather": material("leather", srgb(92, 54, 34), 0, 0.7),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform


def chain(a, b, link=0.42, r=0.05, wide=0.13):
    """iron links from a to b, each a quarter turn from the last"""
    a, b = V(a), V(b)
    d = (b - a)
    L = d.length
    d.normalize()
    u = d.cross(V((0, 1, 0)) if abs(d.y) < 0.9 else V((1, 0, 0))).normalized()
    v = d.cross(u)
    n = max(1, int(round(L / (link * 0.74))))
    out = []
    for i in range(n):
        c = a + d * (L * (i + 0.5) / n)
        s = u if i % 2 == 0 else v
        pts = []
        for k in range(11):
            t = k / 10 * math.tau
            pts.append(c + d * (math.cos(t) * link / 2) + s * (math.sin(t) * wide))
        out.append(tube(pts, [r] * 11, 5))
    return out


# ----------------------------------------------------------------- the gallows
parts = [
    timber((0, 0.22, -0.6), (0, 0.22, 6.4), 0.8, 0.5, bev=0.08, n=8, worn=0.03),
    timber((-3.2, 0.2, 3.2), (3.2, 0.2, 3.2), 0.8, 0.5, bev=0.08, n=8, worn=0.03),
    timber((0, 0.3, 3.2), (0, 10.4, 3.2), 0.86, 0.86, 0.72, 0.72, up=(0, 0, 1), bev=0.1, n=12, worn=0.03),
    timber((0, 9.7, 4.6), (0, 10.1, -3.9), 0.66, 0.74, 0.54, 0.56, bev=0.09, n=9, worn=0.03),
    timber((0, 6.4, 3.0), (0, 9.7, -0.5), 0.44, 0.5, bev=0.06, n=6, worn=0.02),
]
for s in (-1, 1):
    parts.append(timber((s * 2.5, 0.4, 3.2), (s * 0.3, 4.6, 3.2), 0.42, 0.42, bev=0.06, n=6, worn=0.02))
parts.append(timber((0, 0.4, 5.9), (0, 4.4, 3.5), 0.42, 0.42, bev=0.06, n=6, worn=0.02))
finish("Gallows_Wood", merge(parts), "wood", 40)
iron = []
iron += collar((0, 9.0, 3.2), 0.44, 0.44, 0.3, 0.07)
iron += collar((0, 1.1, 3.2), 0.5, 0.5, 0.3, 0.07)
# the wheel the chain runs over, on the arm's back end; the hook and the bail the cauldron hangs by
iron.append(cyl((-0.16, 9.25, 4.5), (0.16, 9.25, 4.5), [(0, 0.5), (0.04, 0.56), (0.1, 0.44), (0.22, 0.44), (0.28, 0.56), (0.32, 0.5)], 14))
iron += chain((0, 9.2, 5.0), (0, 4.5, 5.0))
ring = [(math.sin(t) * 0.34, 4.12 + math.cos(t) * 0.34, 5.0) for t in [i / 14 * math.tau for i in range(15)]]
iron.append(tube(ring, [0.07] * 15, 6))
iron += chain((0, 9.75, -2.6), (0, 8.35, -2.6))
bail = [(math.cos(t) * 2.0, 5.9 + math.sin(t) * 2.2, -2.6) for t in [i / 16 * math.pi for i in range(17)]]
iron.append(tube(bail, [0.085] * 17, 6))
finish("Gallows_Iron", merge(iron), "iron", 40)
prof = [(0.02, -2.32), (0.7, -2.28), (1.3, -2.02), (1.74, -1.5), (1.94, -0.85), (1.9, -0.25), (1.7, 0.08), (1.74, 0.22), (1.92, 0.34), (1.92, 0.44), (1.72, 0.44),
        (1.54, 0.18), (1.56, 0.02), (1.74, -0.3), (1.77, -0.85), (1.58, -1.42), (1.18, -1.86), (0.6, -2.08), (0.02, -2.1)]
pot = [lathe_y([(y, r) for r, y in prof], 26)]
for y, r in ((-0.55, 1.955), (-1.15, 1.9)):
    pot.append(tube([(math.cos(t) * r, y, math.sin(t) * r) for t in [i / 26 * math.tau for i in range(27)]], [0.045] * 27, 5))
for s in (-1, 1):
    pot.append(tube([(s * 1.78, 0.2, -0.26), (s * 2.06, 0.18, -0.2), (s * 2.14, 0, 0), (s * 2.06, -0.18, 0.2), (s * 1.8, -0.22, 0.26)], [0.1] * 5, 6))
for k in range(3):
    t = k / 3 * math.tau + 0.5
    pot.append(cyl((math.cos(t) * 1.15, -1.9, math.sin(t) * 1.15), (math.cos(t) * 1.35, -2.72, math.sin(t) * 1.35), [(0, 0.17), (0.6, 0.12), (0.84, 0.15)], 7))
finish("Cauldron_Iron", merge(pot), "iron", 44)
parts = []
for k in range(13):
    t = k / 13 * math.tau
    parts.append(rock((math.cos(t) * 2.15, 0.22, math.sin(t) * 2.15), uni(0.38, 0.55), (1.15, 0.8, 1), 2, 0.5))
finish("PitStones_Stone", merge(parts), "stone", 34)
parts = []
for k in range(7):
    t = k / 7 * math.tau + uni(-0.2, 0.2)
    parts.append(timber((math.cos(t) * 1.6, 0.18, math.sin(t) * 1.6), (math.cos(t + 2.7) * 0.3, uni(0.6, 0.95), math.sin(t + 2.7) * 0.3), uni(0.24, 0.34), uni(0.24, 0.34), bev=0.08, n=4, worn=0.04))
finish("PitLogs_Wood", merge(parts), "wood", 40)

# ----------------------------------------------------------------- the supper bell
parts = [
    timber((-3.0, 0.2, 0), (3.0, 0.2, 0), 0.7, 0.5, bev=0.07, n=6, worn=0.03),
    timber((0, 0.2, -2.6), (0, 0.2, 2.6), 0.7, 0.5, bev=0.07, n=6, worn=0.03),
]
for s in (-1, 1):
    parts.append(timber((s * 1.75, 0.3, 0), (s * 1.6, 8.3, 0), 0.56, 0.56, 0.48, 0.48, up=(0, 0, 1), bev=0.07, n=8, worn=0.03))
    parts.append(timber((s * 1.7, 2.4, 0), (s * 0.2, 0.45, 0), 0.34, 0.34, bev=0.05, n=4, worn=0.02))
    # the little roof: boards laid over one another
    for k in range(4):
        y0, z0 = 9.9 - k * 0.52, s * (0.05 + k * 0.6)
        parts.append(timber((-2.7 + uni(-0.1, 0.1), y0, z0 + s * 0.36), (2.7 + uni(-0.1, 0.1), y0 + uni(-0.03, 0.03), z0 + s * 0.36), 0.86, 0.13, up=(0, 0.755, s * 0.656), bev=0.03, n=6, worn=0.02))
    parts.append(timber((s * 1.6, 8.2, -1.9), (s * 1.6, 8.2, 1.9), 0.3, 0.34, bev=0.04, n=4, worn=0.02))
    for z in (-1, 1):
        parts.append(timber((s * 1.6, 8.3, z * 1.85), (s * 1.6, 9.8, 0), 0.26, 0.26, bev=0.04, n=4, worn=0.02))
parts.append(timber((-2.1, 7.9, 0), (2.1, 7.9, 0), 0.4, 0.46, bev=0.05, n=5, worn=0.02))
parts.append(timber((-2.75, 10.02, 0), (2.75, 10.02, 0), 0.3, 0.2, bev=0.05, n=6, worn=0.02))
finish("BellPost_Wood", merge(parts), "wood", 40)
prof = [(0.02, -0.28), (0.3, -0.3), (0.52, -0.42), (0.62, -0.7), (0.66, -1.2), (0.78, -1.62), (1.02, -1.95), (1.08, -2.08), (1.0, -2.12), (0.92, -2.0), (0.7, -1.6), (0.56, -1.2), (0.5, -0.7), (0.3, -0.5), (0.02, -0.46)]
bell = [lathe_y([(y, r) for r, y in prof], 24)]
for y, r in ((-0.86, 0.645), (-1.78, 0.9)):
    bell.append(tube([(math.cos(t) * r, y, math.sin(t) * r) for t in [i / 24 * math.tau for i in range(25)]], [0.035] * 25, 5))
bell.append(tube([(-0.2, -0.32, 0), (-0.2, 0.05, 0), (0, 0.16, 0), (0.2, 0.05, 0), (0.2, -0.32, 0)], [0.07] * 5, 6))
bell.append(cyl((0, -0.5, 0), (0, -2.3, 0), [(0, 0.05), (1.4, 0.05), (1.5, 0.17), (1.72, 0.17), (1.8, 0.05)], 8))
finish("SupperBell_Bronze", merge(bell), "bronze", 44)
rope = [tube([(0.02 * math.sin(i), -i * 0.28, 0.03 * math.cos(i * 1.3)) for i in range(11)], [0.07] * 11, 6)]
rope.append(tube([(0, -2.8, 0), (0.02, -2.95, 0), (0, -3.15, 0)], [0.13, 0.17, 0.1], 7))
finish("BellRope_Hemp", merge(rope), "linen", 60)

# ----------------------------------------------------------------- the ram
parts = []
for s in (-1, 1):
    parts.append(timber((s * 2.6, 1.95, -8.4), (s * 2.6, 1.95, 8.4), 0.8, 0.9, bev=0.1, n=12, worn=0.04))
    for z in (-6.8, 0, 6.8):
        parts.append(timber((s * 2.6, 2.2, z), (s * 2.55, 7.0, z), 0.62, 0.62, up=(0, 0, 1), bev=0.08, n=7, worn=0.03))
        parts.append(timber((s * 4.5, 6.35, z), (0, 10.2, z), 0.5, 0.56, bev=0.07, n=6, worn=0.03))
    parts.append(timber((s * 2.55, 7.1, -7.7), (s * 2.55, 7.1, 7.7), 0.6, 0.6, bev=0.08, n=10, worn=0.03))
    for z in (-3.4, 3.4):
        parts.append(timber((s * 2.6, 2.6, z - 2.4), (s * 2.6, 6.5, z + 2.4 * (1 if z < 0 else 1)), 0.36, 0.42, bev=0.05, n=6, worn=0.02))
    # the bar the crew push at, behind
    parts.append(timber((s * 2.6, 2.6, 8.0), (s * 2.6, 3.5, 10.6), 0.42, 0.42, bev=0.06, n=4, worn=0.02))
for z in (-7.4, -2.4, 2.6, 7.4):
    parts.append(timber((-3.0, 1.95, z), (3.0, 1.95, z), 0.66, 0.7, bev=0.08, n=5, worn=0.03))
for z in (-5.2, 5.2):
    parts.append(timber((-4.3, 1.55, z), (4.3, 1.55, z), 0.46, 0.46, bev=0.16, n=5, worn=0.01))
for z in (-6.8, 0, 6.8):
    parts.append(timber((-2.7, 7.1, z), (2.7, 7.1, z), 0.5, 0.5, bev=0.07, n=4, worn=0.02))
parts.append(timber((0, 10.15, -8.0), (0, 10.15, 8.0), 0.5, 0.6, bev=0.08, n=10, worn=0.03))
parts.append(timber((-3.0, 3.5, 10.4), (3.0, 3.5, 10.4), 0.4, 0.4, bev=0.12, n=5, worn=0.02))
finish("RamFrame_Wood", merge(parts), "wood", 40)
parts = []
nrm = V((3.85, 4.5, 0)).normalized()
for s in (-1, 1):
    z = -8.7
    while z < 8.6:
        w = uni(1.15, 1.5)
        lift = uni(0.0, 0.1)
        n = V((s * nrm.x, nrm.y, 0))
        a = V((s * 0.12, 10.62, z + w / 2)) + n * lift
        b = V((s * (4.95 + uni(-0.25, 0.3)), 6.25 + uni(-0.1, 0.1), z + w / 2 + uni(-0.06, 0.06))) + n * lift
        parts.append(timber(a, b, w, 0.24, up=tuple(n), bev=0.05, n=6, worn=0.03))
        z += w * 0.96
finish("RamRoof_Wood", merge(parts), "wood", 40)
iron = []
for z in (-6.8, 0, 6.8):
    for s in (-1, 1):
        iron += collar((s * 2.58, 5.9, z), 0.34, 0.34, 0.24, 0.06)
for z in (-5.0, 3.6):
    for s in (-1, 1):
        iron += chain((s * 0.35, 9.8, z), (s * 0.78, 5.0, z))
for s in (-1, 1):
    for z in (-5.2, 5.2):
        iron.append(cyl((s * 3.0, 1.55, z), (s * 4.45, 1.55, z), [(0, 0.2), (1.2, 0.2), (1.2, 0.34), (1.4, 0.34), (1.45, 0.2)], 10))
finish("RamFrame_Iron", merge(iron), "iron", 40)
# the beam: a whole trunk, and its iron
bark = [(0, 0.62), (0.3, 0.74), (4, 0.8), (9, 0.84), (14, 0.8), (18, 0.76), (18.4, 0.6)]
trunk = cyl((0, 4.5, 8.0), (0, 4.5, -10.4), bark, 18)
sd = V((3, 9, 1))
transform(trunk, lambda p: V((p.x * (1 + 0.12 * noise.noise(V((p.x * 1.2, p.y * 1.2, p.z * 0.25)) + sd)), 4.5 + (p.y - 4.5) * (1 + 0.12 * noise.noise(V((p.y, p.x * 1.2, p.z * 0.25)) + sd)), p.z)))
finish("RamBeam_Wood", merge([trunk]), "wood", 50)
iron = [cyl((0, 4.5, -9.4), (0, 4.5, -13.4), [(0, 0.86), (0.12, 0.95), (1.0, 0.95), (1.1, 1.08), (1.45, 1.08), (1.55, 0.92), (2.6, 0.86), (3.4, 0.78), (3.85, 0.55), (4.0, 0.3)], 18)]
for z in (-6.6, -5.0, 0.0, 3.6, 6.8):
    iron.append(cyl((0, 4.5, z - 0.22), (0, 4.5, z + 0.22), [(0, 0.86), (0.05, 0.94), (0.39, 0.94), (0.44, 0.86)], 18))
for k in range(8):
    t = k / 8 * math.tau
    iron.append(ball((math.cos(t) * 1.0, 4.5 + math.sin(t) * 1.0, -10.68), 0.14, 7))
finish("RamBeam_Iron", merge(iron), "iron", 42)
R0 = 1.55
parts = [hoop((0, 0, 0), R0 - 0.36, R0 - 0.05, 0.26, 26, 0.02), cyl((-0.5, 0, 0), (0.5, 0, 0), [(0, 0.34), (0.1, 0.42), (0.9, 0.42), (1.0, 0.34)], 12)]
for k in range(8):
    t = k / 8 * math.tau
    parts.append(timber((0, math.sin(t) * 0.34, math.cos(t) * 0.34), (0, math.sin(t) * (R0 - 0.28), math.cos(t) * (R0 - 0.28)), 0.26, 0.2, 0.2, 0.18, up=(1, 0, 0), bev=0.04, n=3, worn=0.01))
finish("RamWheel_Wood", merge(parts), "wood", 40)
iron = [hoop((0, 0, 0), R0 - 0.08, R0, 0.29, 26)]
for s in (-1, 1):
    iron.append(cyl((s * 0.44, 0, 0), (s * 0.58, 0, 0), [(0, 0.45), (0.1, 0.45), (0.14, 0.3)], 12))
finish("RamWheel_Iron", merge(iron), "iron", 40)

# ----------------------------------------------------------------- one board of the gate
parts = []
for k, x in enumerate((-1.9, 0.0, 1.9)):
    parts.append(timber((x, 0.02 + uni(0, 0.2), 0), (x + uni(-0.04, 0.04), 27 - uni(0.0, 0.8), 0), 1.86, 0.62, up=(0, 0, 1), bev=0.07, n=16, worn=0.035))
for y in (3.2, 13.2, 23.2):
    parts.append(timber((-2.84, y, 0.55), (2.84, y, 0.55), 1.3, 0.5, up=(0, 0, 1), bev=0.07, n=6, worn=0.03))
finish("GateBoard_Wood", merge(parts), "wood", 40)
iron = []
for y in (4.6, 14.6, 24.4):
    iron.append(timber((-2.86, y, -0.4), (2.86, y, -0.4), 0.62, 0.12, up=(0, 0, 1), bev=0.02, n=6, worn=0.012))
    for x in (-2.3, -1.4, -0.5, 0.5, 1.4, 2.3):
        iron.append(ball((x, y, -0.47), 0.13, 6, (1, 1, 0.6)))
finish("GateBoard_Iron", merge(iron), "iron", 40)

# ----------------------------------------------------------------- broken stone
for k, (n, sq) in enumerate(((13, (1.15, 0.85, 1)), (10, (1, 0.7, 1.25)), (16, (0.95, 0.95, 1.05)), (9, (1.4, 0.6, 0.9)))):
    b = chunk(1.0, n, 40 + k, sq, 0.07)
    b2 = bmesh.new()
    me = bpy.data.meshes.new("t"); b.to_mesh(me); b2.from_mesh(me); b.free()
    bmesh.ops.triangulate(b2, faces=b2.faces)
    bmesh.ops.subdivide_edges(b2, edges=b2.edges, cuts=1, use_grid_fill=True)
    sd = V((k * 7.3, 2, 5))
    transform(b2, lambda p: p * (1 + 0.05 * noise.noise(p * 2.6 + sd)))
    finish(f"Boulder_{k + 1}", b2, "stone", 30)
random.seed(91)

# ----------------------------------------------------------------- the child's bed
parts = []
for x in (-1.6, 1.6):
    parts.append(timber((x, 0, 2.9), (x, 3.0, 2.9), 0.3, 0.3, up=(0, 0, 1), bev=0.05, n=5, worn=0.02))
    parts.append(timber((x, 0, -2.9), (x, 1.9, -2.9), 0.3, 0.3, up=(0, 0, 1), bev=0.05, n=4, worn=0.02))
    parts.append(timber((x, 0.95, -2.8), (x, 0.95, 2.8), 0.16, 0.6, bev=0.04, n=6, worn=0.02))
    parts.append(ball((x, 3.1, 2.9), 0.2, 10)); parts.append(ball((x, 2.0, -2.9), 0.2, 10))
for y, h in ((1.4, 0.7), (2.2, 0.72)):
    parts.append(timber((-1.6, y, 2.9), (1.6, y, 2.9), 0.14, h, bev=0.04, n=5, worn=0.02))
parts.append(timber((-1.6, 1.35, -2.9), (1.6, 1.35, -2.9), 0.14, 0.6, bev=0.04, n=5, worn=0.02))
parts.append(timber((-1.5, 0.75, 0), (1.5, 0.75, 0), 5.5, 0.12, bev=0.03, n=3, worn=0.01))
finish("ChildBed_Wood", merge(parts), "wood", 40)


def cover(u, v):
    # a blanket over the mattress, thrown back near the head, hanging at the sides
    x = (u - 0.5) * 4.2
    z = -2.75 + v * 4.0
    side = max(0, abs(x) - 1.45)
    y = 1.5 - side * 1.15
    xx = max(-1.68, min(1.68, x))
    y += 0.07 * noise.noise(V((x * 1.3, z * 0.9, 3))) + 0.05 * noise.noise(V((x * 3.2, z * 2.1, 8)))
    if v > 0.93:
        y += 0.1
    return V((xx, y, z))


bed = [box((0, 1.08, 0), (2.95, 0.55, 5.5)), thicken(grid_surface(cover, 26, 24), 0.1)]
pil = bmesh.new()
bmesh.ops.create_uvsphere(pil, u_segments=18, v_segments=12, radius=1.0)
for vv in pil.verts:
    p = V(vv.co)
    k = lambda t: math.copysign(abs(t) ** 0.55, t)
    vv.co = B((k(p.x) * 1.05, 1.62 + p.z * 0.3, 2.05 + k(p.y) * 0.55))
bed.append(pil)
finish("ChildBed_Linen", merge(bed), "linen", 60)

# the horse the father carved
parts = [box((0, 0.17, 0), (0.42, 0.07, 1.25))]
for x in (-0.24, 0.24):
    for z in (-0.42, 0.42):
        parts.append(cyl((x - 0.03, 0.13, z), (x + 0.03, 0.13, z), [(0, 0.12), (0.01, 0.13), (0.05, 0.13), (0.06, 0.12)], 14))


def body(u, v):
    a = u * math.tau
    z = -0.44 + 0.88 * v
    r = 0.16 + 0.055 * math.cos((v - 0.12) * math.tau) + 0.02 * math.sin(v * 9)
    e = math.sin(min(max(v, 0.0), 1.0) * math.pi) ** 0.35
    return V((math.cos(a) * r * 0.85 * e, 0.74 + math.sin(a) * r * 1.05 * e, z))


parts.append(grid_surface(body, 14, 14, closed_u=True, cap=True))
parts.append(tube([(0, 0.8, -0.32), (0, 1.0, -0.44), (0, 1.2, -0.52), (0, 1.28, -0.56)], [0.15, 0.125, 0.1, 0.09], 10))
parts.append(tube([(0, 1.32, -0.48), (0, 1.27, -0.6), (0, 1.14, -0.74), (0, 1.08, -0.8)], [0.085, 0.1, 0.075, 0.06], 10))
for s in (-1, 1):
    parts.append(cyl((s * 0.05, 1.33, -0.48), (s * 0.06, 1.46, -0.47), [(0, 0.035), (0.08, 0.03), (0.13, 0.008)], 6))
    for z, dz in ((-0.33, -0.06), (0.33, 0.05)):
        parts.append(tube([(s * 0.09, 0.72, z), (s * 0.1, 0.48, z + dz), (s * 0.1, 0.2, z + dz * 0.5)], [0.085, 0.05, 0.045], 8))
parts.append(tube([(0, 0.82, 0.42), (0, 0.78, 0.55), (0, 0.55, 0.62), (0, 0.42, 0.6)], [0.05, 0.07, 0.055, 0.02], 8))
mane = [(0, 0.98, -0.3), (0, 1.16, -0.39), (0, 1.33, -0.44), (0, 1.4, -0.52)]
parts.append(tube(mane, [0.03, 0.055, 0.05, 0.02], 6))
horse = finish("ToyHorse_Wood", merge(parts), "pale", 50)
# one piece of wood: grown together, the knife's edges rounded
rm = horse.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 0.022
sm = horse.modifiers.new("s", "SMOOTH"); sm.factor = 0.5; sm.iterations = 5
dc = horse.modifiers.new("d", "DECIMATE"); dc.ratio = 0.16
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(horse.evaluated_get(dg))
horse.modifiers.clear(); horse.data = me
for p in me.polygons:
    p.use_smooth = True

# ----------------------------------------------------------------- the album on its stand
parts = [
    timber((-1.5, 0.16, 0), (1.5, 0.16, 0), 0.6, 0.32, bev=0.07, n=5, worn=0.02),
    timber((0, 0.16, -1.2), (0, 0.16, 1.2), 0.6, 0.32, bev=0.07, n=5, worn=0.02),
    cyl((0, 0.3, 0), (0, 3.1, 0), [(0, 0.34), (0.2, 0.34), (0.3, 0.22), (0.6, 0.26), (1.3, 0.2), (1.9, 0.26), (2.2, 0.2), (2.45, 0.32), (2.8, 0.36)], 14),
]
TILT = math.radians(28)
ca, sa = math.cos(TILT), math.sin(TILT)


def desk(p):
    """the slope the book lies on: x across, z up the slope (the reader at -Z), y off it"""
    return V((p.x, 3.35 + p.z * sa + p.y * ca, p.z * ca - p.y * sa))


top = [timber((-2.0, 0, z), (2.0, 0, z), 0.92, 0.2, bev=0.03, n=6, worn=0.015) for z in (-0.95, 0.0, 0.95)]
top.append(timber((-2.0, 0.2, -1.42), (2.0, 0.2, -1.42), 0.16, 0.46, bev=0.04, n=6, worn=0.015))
parts += [transform(t, desk) for t in top]
finish("Lectern_Wood", merge(parts), "wood", 42)
cov = [transform(timber((-1.72, 0.15, 0), (1.72, 0.15, 0), 2.44, 0.09, bev=0.03, n=8, worn=0.006), desk)]
finish("Book_Leather", merge(cov), "leather", 42)


def pages(side):
    def f(u, v):
        x = u * 1.62
        y = 0.2 + 0.3 * math.exp(-((x - 0.28) / 0.34) ** 2) * (1 if x > 0.04 else 0.35) + 0.12 * (1 - u) ** 0.5 * (1 if x > 0.04 else 0.6)
        return desk(V((side * x, y, (v - 0.5) * 2.24)))
    return f


pap = []
for s in (-1, 1):
    g = grid_surface(pages(s), 16, 4)
    pap.append(g)
    # the edges of the leaves
    def edge(u, v, s=s):
        t = u
        x = 1.62 * t
        y = R(B((0, 0, 0))).y
        top_y = 0.2 + 0.3 * math.exp(-((x - 0.28) / 0.34) ** 2) * (1 if x > 0.04 else 0.35) + 0.12 * (1 - t) ** 0.5 * (1 if x > 0.04 else 0.6)
        return desk(V((s * x, 0.19 + (top_y - 0.19) * v, -1.12)))
    pap.append(grid_surface(edge, 16, 1))
finish("Book_Paper", merge(pap), "paper", 60)

markers("Tombs", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "works.glb"), export_format="GLB", export_apply=True, export_animations=False)
show = sheets(OUT, ("Tombs_M0", "Tombs_MX", "Tombs_MY"))
show("a", [("Gallows", (-5, 0, 0), 20), ("Cauldron", (-5 - 2.6 * math.sin(math.radians(20)), 5.9, -2.6 * math.cos(math.radians(20))), 20), ("PitStones", (-5.9, 0, -2.5), 0), ("PitLogs", (-5.9, 0, -2.5), 0), ("BellPost", (5, 0, 0), 25), ("SupperBell", (5, 7.7, 0), 25), ("BellRope", (5, 5.6, 0), 25)], (1, 6.5, -21), (0, 4.6, 0), lens=30)
show("b", [("RamFrame", (0, 0, 0), 55), ("RamRoof", (0, 0, 0), 55), ("RamBeam", (0, 0, 0), 55)] + [("RamWheel", (sx * 3.75 * math.cos(math.radians(55)) + sz * 5.2 * math.sin(math.radians(55)), 1.55, -sx * 3.75 * math.sin(math.radians(55)) + sz * 5.2 * math.cos(math.radians(55))), 55) for sx in (-1, 1) for sz in (-1, 1)], (-4, 7.5, -26), (-1, 4.6, 0), lens=30)
show("c", [("GateBoard", (-6, 0, 0), 8), ("GateBoard", (-0.35, 0, -0.8), 8), ("Boulder_1", (6, 0, -2), 0), ("Boulder_2", (9, 0, -1), 0), ("Boulder_3", (7.4, 0, 1.5), 0), ("Boulder_4", (11, 0, 1), 0)], (3, 12, -36), (2, 11, 0), lens=34)
show("d", [("ChildBed", (-3.4, 0, 0), 150), ("ToyHorse", (0.3, 0, -1.6), 70), ("Lectern", (3.4, 0, 0.4), 8), ("Book", (3.4, 0, 0.4), 8)], (0.4, 5.4, -10.5), (0.3, 1.7, 0), lens=34)
show("e", [("ToyHorse", (0, 0, 0), 70)], (0.2, 1.4, -3.4), (0, 0.7, 0), lens=40)
print("DONE", len(made))
