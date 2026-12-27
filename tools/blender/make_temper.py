"""
make_temper.py - what stands before the smithy: the three ways to finish a blade (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_temper.py -- <out_dir>

  Grind_Wood, _Stone, _Iron   the grindstone: a frame, the stone on its axle with a handle, the trough of water under it
  FileBlock_Wood, _Iron       a block of a tree with a long file, a blade's point and a rag nail on it
  PommelBlock_Wood, _Iron     the same with a heavy pommel and the hammer that sets it

All stand on y = 0. One unit is one stud, +Y up. Server/World/Trial/Forge sets them down from ServerStorage.Assets.RuinKit
(tools/MendStone.luau "temper").
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "temper_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(41)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "iron": material("iron", srgb(66, 62, 58), 0.7, 0.6),
    "stone": material("stone", srgb(128, 122, 112), 0, 0.9),
    "marker": material("marker", (1, 0, 1), 0, 1),
})

# ----------------------------------------------------------------- the grindstone: its axle lies along X
AX = 2.75
wood, iron, stone = [], [], []
stone.append(cyl((-0.27, AX, 0), (0.27, AX, 0), [(0, 1.32), (0.05, 1.4), (0.27, 1.36), (0.49, 1.4), (0.54, 1.32)], 36))
for s in (-1, 1):
    x = s * 0.86
    for z in (-1, 1):
        wood.append(timber((x + s * 0.12, 0.0, z * 1.35), (x, AX + 0.1, z * 0.16), 0.34, 0.3, up=(1, 0, 0), bev=0.04, n=6, worn=0.03))
    wood.append(timber((x + s * 0.02, 1.05, -1.0), (x + s * 0.02, 1.05, 1.0), 0.26, 0.3, bev=0.04, n=4, worn=0.02))
    wood.append(timber((x, AX + 0.02, -0.5), (x, AX + 0.02, 0.5), 0.42, 0.42, bev=0.05, n=3, worn=0.02))
    iron.append(cyl((x - s * 0.36, AX, 0), (x - s * 0.24, AX, 0), [(0, 0.36), (0.03, 0.4), (0.09, 0.4), (0.12, 0.36)], 14))
    iron.append(peg((x + s * 0.14, 1.08, 0.86), (s * 0.1, 0, 0), 0.07, 0.06))
    iron.append(peg((x + s * 0.14, 1.08, -0.86), (s * 0.1, 0, 0), 0.07, 0.06))
# the trough hangs between the rails: a hollowed half log
for z in (-1, 1):
    wood.append(timber((-0.62, 1.3, z * 0.98), (0.62, 1.3, z * 0.98), 0.14, 0.56, bev=0.03, n=3, worn=0.02))
for s in (-1, 1):
    wood.append(timber((s * 0.56, 1.3, -1.0), (s * 0.56, 1.3, 1.0), 0.12, 0.56, bev=0.03, n=4, worn=0.02))
wood.append(timber((0, 1.06, -1.0), (0, 1.06, 1.0), 1.14, 0.12, bev=0.03, n=4, worn=0.02))
# axle and handle
iron.append(rod((-1.35, AX, 0), (1.5, AX, 0), 0.11, 10))
iron.append(timber((1.42, AX - 0.06, 0), (1.42, AX - 0.95, 0.35), 0.24, 0.13, 0.2, 0.12, up=(1, 0, 0), bev=0.03, n=3, worn=0.01))
iron.append(rod((1.4, AX - 0.9, 0.34), (2.0, AX - 0.9, 0.34), 0.07, 8))
wood.append(cyl((1.56, AX - 0.9, 0.34), (2.02, AX - 0.9, 0.34), [(0, 0.1), (0.04, 0.13), (0.22, 0.15), (0.42, 0.13), (0.46, 0.09)], 9))
finish("Grind_Wood", merge(wood), "wood", 40)
finish("Grind_Stone", merge(stone), "stone", 40)
finish("Grind_Iron", merge(iron), "iron", 38)


def block(seed, at, r=0.98, h=2.35):
    """a length of a trunk on its end: not quite round, wider at the foot; and the iron band round it at height `at`, which lies on it"""
    random.seed(seed)
    b = cyl((0, 0, 0), (0, h, 0), [(0, r * 1.06), (0.08, r * 1.12), (h * 0.35, r * 1.02), (h * 0.8, r), (h - 0.07, r * 0.985), (h, r * 0.93)], 22)
    ph = [random.uniform(0, math.tau) for _ in range(3)]

    def f(p):
        a = math.atan2(p.z, p.x)
        k = 1 + 0.035 * math.sin(3 * a + ph[0]) + 0.022 * math.sin(5 * a + ph[1]) + 0.012 * math.sin(9 * a + ph[2])
        return V((p.x * k, p.y + (0.03 * math.sin(2 * a) if p.y > h * 0.9 else 0), p.z * k))
    ring = cyl((0, at, 0), (0, at + 0.2, 0), [(0, r * 0.97), (0.02, r + 0.045), (0.18, r + 0.04), (0.2, r * 0.97)], 22)
    transform(b, f)
    transform(ring, f)
    return b, ring


TOP = 2.35
# ----------------------------------------------------------------- the file, and the point it makes
b, ring = block(5, 1.7)
wood, iron = [b], [ring]
iron.append(timber((-1.25, TOP + 0.13, 0.28), (0.62, TOP + 0.13, 0.05), 0.24, 0.09, 0.2, 0.09, bev=0.015, n=3, worn=0.0))
iron.append(timber((0.6, TOP + 0.13, 0.05), (0.86, TOP + 0.13, 0.02), 0.08, 0.07, bev=0.01, n=2, worn=0.0))
wood.append(cyl((0.78, TOP + 0.15, 0.03), (1.42, TOP + 0.15, -0.05), [(0, 0.07), (0.05, 0.12), (0.3, 0.15), (0.58, 0.12), (0.64, 0.07)], 9))
# the end of a blade held by two staples: flat, a point at one end
iron.append(prism([(-0.95, -0.17), (0.35, -0.2), (0.8, 0.0), (0.35, 0.2), (-0.95, 0.17)], -0.035, 0.035, 0.02))
transform(iron[-1], lambda p: V((p.x - 0.1, TOP + 0.07 + p.z, p.y - 0.42)))
for x in (-0.7, 0.05):
    iron.append(timber((x, TOP + 0.13, -0.72), (x, TOP + 0.13, -0.12), 0.1, 0.07, bev=0.015, n=2, worn=0.0))
finish("FileBlock_Wood", merge(wood), "wood", 40)
finish("FileBlock_Iron", merge(iron), "iron", 38)

# ----------------------------------------------------------------- the pommel and its hammer
b, ring = block(9, 1.62)
wood, iron = [b], [ring]
iron.append(cyl((-0.34, TOP, 0.18), (-0.34, TOP + 0.82, 0.18), [(0, 0.2), (0.05, 0.27), (0.14, 0.3), (0.2, 0.36), (0.4, 0.45), (0.58, 0.38), (0.7, 0.22), (0.76, 0.14), (0.82, 0.12)], 18))
for k in range(8):
    a = k / 8 * math.tau
    iron.append(ball((-0.34 + math.cos(a) * 0.43, TOP + 0.4, 0.18 + math.sin(a) * 0.43), 0.07, 6))
# the hammer lies across the block
iron.append(timber((0.3, TOP + 0.17, -0.62), (0.3, TOP + 0.17, 0.18), 0.3, 0.32, 0.26, 0.28, bev=0.05, n=3, worn=0.01))
wood.append(timber((0.22, TOP + 0.17, -0.24), (1.62, TOP + 0.15, -0.06), 0.14, 0.17, 0.17, 0.2, bev=0.04, n=5, worn=0.01))
finish("PommelBlock_Wood", merge(wood), "wood", 40)
finish("PommelBlock_Iron", merge(iron), "iron", 38)

markers("Temper", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "temper.glb"), export_format="GLB", export_apply=True, export_animations=False)
show = sheets(OUT, ("Temper_M0", "Temper_MX", "Temper_MY"))
show("a", [("Grind", (-3.6, 0, 0), 0.5), ("FileBlock", (0.4, 0, 0), 0.2), ("PommelBlock", (3.8, 0, 0), -0.2)], (1.5, 6.5, 10.5), (0, 1.6, 0), lens=36)
