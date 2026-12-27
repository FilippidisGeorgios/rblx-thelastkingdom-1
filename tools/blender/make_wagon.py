"""
make_wagon.py - an open country wagon, and a hood to be worn up (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_wagon.py -- <out_dir>

  Wagon_Bed (wood, about its own middle), Wagon_Wood, Wagon_Iron   bed 3.6 x 7.6, its floor 2.3 over the ground, sides that
        lean outward, spoked wheels, two shafts toward -Z. Whole, so it can stand anywhere: in the album's pictures, and in
        the castle where carts made of blocks stood
  Hood_Cloth    round a head 0.6 wide and 1 high whose middle is the zero, its face toward -Z

One unit is one stud, +Y up. tools/LoadAlbum.luau (lobby) and tools/BuildWorks.luau (castle) give it the game's own material.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "wagon_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(31)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "iron": material("iron", srgb(66, 62, 58), 0.7, 0.6),
    "cloth": material("cloth", srgb(62, 58, 42), 0, 0.95),
})
uni = random.uniform

L, W, Y = 7.6, 3.6, 2.3
bed = []
n = 7
for k in range(n):
    x = -W / 2 + (k + 0.5) * W / n
    bed.append(timber((x, Y, -L / 2 + uni(-0.06, 0.06)), (x, Y + uni(-0.02, 0.02), L / 2 + uni(-0.06, 0.06)), W / n - 0.03, 0.16, bev=0.025, n=6, worn=0.015))
for s in (-1, 1):
    bed.append(timber((s * 1.25, Y - 0.26, -L / 2 - 0.1), (s * 1.25, Y - 0.26, L / 2 + 0.1), 0.3, 0.36, bev=0.05, n=7, worn=0.02))
for z in (-3.5, -1.3, 1.3, 3.5):
    bed.append(timber((-2.05, Y - 0.03, z), (2.05, Y - 0.03, z), 0.26, 0.22, bev=0.04, n=5, worn=0.02))
finish("Wagon_Bed", merge(bed), "wood", 40)

wood, iron = [], []
lean = 0.34
for s in (-1, 1):
    # the side: three boards with a hand's breadth between, on four stakes that lean out
    for z in (-3.5, -1.3, 1.3, 3.5):
        wood.append(timber((s * 1.86, Y - 0.1, z), (s * (1.86 + lean * 1.2), Y + 1.72, z), 0.2, 0.18, 0.16, 0.15, up=(0, 0, 1), bev=0.03, n=4, worn=0.015))
        iron.append(cyl((s * 1.98, Y + 0.02, z), (s * 2.1, Y + 0.02, z), [(0, 0.06), (0.05, 0.06), (0.08, 0.03)], 6))
    for h, tall in ((0.34, 0.4), (0.86, 0.38), (1.4, 0.34)):
        x = s * (1.79 + lean * 1.2 * (h + 0.1) / 1.82)
        a = uni(-0.05, 0.05)
        wood.append(timber((x, Y + h, -L / 2 - 0.12 + a), (x, Y + h + uni(-0.03, 0.03), L / 2 + 0.12 + a), 0.09, tall, up=(s * 0.21, 0.978, 0), bev=0.02, n=8, worn=0.02))
for e in (-1, 1):
    for h, tall in ((0.32, 0.38), (0.8, 0.36)):
        half = 1.72 + lean * 1.2 * h / 1.82
        wood.append(timber((-half, Y + h, e * (L / 2 - 0.05)), (half, Y + h + uni(-0.02, 0.02), e * (L / 2 - 0.05)), 0.09, tall, bev=0.02, n=5, worn=0.02))
    for x in (-0.9, 0.9):
        wood.append(timber((x, Y, e * (L / 2 + 0.05)), (x, Y + 1.12, e * (L / 2 + 0.05)), 0.18, 0.12, up=(0, 0, 1), bev=0.025, n=3, worn=0.01))


def wheel(cx, cy, cz, r):
    wood.append(hoop((cx, cy, cz), r - 0.3, r - 0.05, 0.13, 28, 0.012))
    hub = [(0, 0.2), (0.06, 0.25), (0.3, 0.3), (0.42, 0.3), (0.62, 0.24), (0.68, 0.18)]
    wood.append(cyl((cx - 0.34, cy, cz), (cx + 0.34, cy, cz), hub, 12))
    turn = uni(0, 1)
    for k in range(10):
        t = k / 10 * math.tau + turn
        d = (0, math.sin(t), math.cos(t))
        wood.append(timber((cx, cy + d[1] * 0.24, cz + d[2] * 0.24), (cx, cy + d[1] * (r - 0.24), cz + d[2] * (r - 0.24)), 0.15, 0.13, 0.12, 0.11, up=(1, 0, 0), bev=0.03, n=2, worn=0.006))
    iron.append(hoop((cx, cy, cz), r - 0.07, r, 0.15, 28))
    s = 1 if cx > 0 else -1
    iron.append(cyl((cx + s * 0.3, cy, cz), (cx + s * 0.5, cy, cz), [(0, 0.23), (0.05, 0.23), (0.07, 0.12), (0.2, 0.1)], 10))
    iron.append(cyl((cx - 0.2, cy, cz), (cx - 0.13, cy, cz), [(0, 0.27), (0.01, 0.3), (0.06, 0.3), (0.07, 0.27)], 12))


for z, r in ((2.35, 1.55), (-2.35, 1.3)):
    for s in (-1, 1):
        wheel(s * 2.4, r, z, r)
    wood.append(timber((-2.15, r, z), (2.15, r, z), 0.34, 0.34, bev=0.06, n=5, worn=0.02))
    for s in (-1, 1):
        wood.append(timber((s * 1.25, r, z), (s * 1.25, Y - 0.4, z), 0.4, 0.34, up=(0, 0, 1), bev=0.05, n=2, worn=0.01))
wood.append(timber((0, 1.45, 2.4), (0, 1.35, -2.4), 0.26, 0.26, bev=0.05, n=5, worn=0.02))
for s in (-1, 1):
    wood.append(timber((s * 1.1, 1.35, -2.3), (s * 1.15, 1.75, -8.0), 0.22, 0.24, 0.15, 0.16, bev=0.04, n=8, worn=0.03))
wood.append(timber((-1.2, 1.44, -3.7), (1.2, 1.44, -3.7), 0.2, 0.2, bev=0.04, n=3, worn=0.02))
for s in (-1, 1):
    ring = [(s * 1.15 + math.cos(t) * 0.14, 1.72, -7.6 + math.sin(t) * 0.14) for t in [i / 10 * math.tau for i in range(11)]]
    iron.append(tube(ring, [0.03] * 11, 5))
finish("Wagon_Wood", merge(wood), "wood", 40)
finish("Wagon_Iron", merge(iron), "iron", 40)

# ----------------------------------------------------------------- the hood
# rings from the shoulders to the crown: y, half width, front, back, the half angle of the opening at the face
rings = [
    (-0.98, 0.74, 0.50, 0.66, 0.16), (-0.86, 0.68, 0.46, 0.63, 0.10), (-0.72, 0.55, 0.42, 0.56, 0.16), (-0.6, 0.45, 0.42, 0.52, 0.42),
    (-0.45, 0.405, 0.45, 0.53, 0.78), (-0.28, 0.40, 0.47, 0.57, 0.92), (-0.1, 0.40, 0.49, 0.60, 0.94), (0.08, 0.40, 0.51, 0.62, 0.92),
    (0.24, 0.395, 0.52, 0.63, 0.84), (0.38, 0.375, 0.52, 0.62, 0.66), (0.5, 0.32, 0.49, 0.59, 0.38), (0.575, 0.22, 0.40, 0.50, 0.08), (0.61, 0.09, 0.22, 0.34, 0.02), (0.62, 0.01, 0.06, 0.16, 0.01),
]
seg = 34
bm = bmesh.new()
grid = []
for i, (y, hw, f, b, o) in enumerate(rings):
    row = []
    for k in range(seg + 1):
        a = o + (math.tau - 2 * o) * k / seg
        x, z = math.sin(a) * hw, -math.cos(a) * (f if math.cos(a) > 0 else b)
        p = V((x, y, z))
        fold = 0.02 + 0.035 * max(0.0, -y - 0.35)
        r = 1 + fold * math.sin(a * 5 + y * 6) + 0.05 * noise.noise(p * 2.6)
        lift = 0.05 * noise.noise(V((x * 2, 3.0, z * 2))) if i == 0 else 0
        row.append(bm.verts.new(B((p.x * r, p.y + lift, p.z * r))))
    grid.append(row)
for i in range(len(grid) - 1):
    for k in range(seg):
        bm.faces.new((grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("hood")
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new("hood", me)
bpy.context.collection.objects.link(ob)
sub = ob.modifiers.new("s", "SUBSURF")
sub.levels = 1
sol = ob.modifiers.new("t", "SOLIDIFY")
sol.thickness, sol.offset = 0.05, 0
dg = bpy.context.evaluated_depsgraph_get()
bm = bmesh.new()
bm.from_mesh(ob.evaluated_get(dg).to_mesh())
bpy.data.objects.remove(ob)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
finish("Hood_Cloth", bm, "cloth", 70)

tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "wagon.glb"), export_format="GLB", export_apply=True, export_animations=False)
if len(argv) > 1:
    show = sheets(OUT, [o.name for o in made])
    show("wagon", [("Wagon", (0, 0, 0), 0)], (-9, 6, -11), (0, 2, -0.5))
    show("hood", [("Hood", (0, 1.2, 0), 0), ("Hood", (2.2, 1.2, 0), 150)], (0.6, 1.9, -4.4), (1.0, 1.1, 0))
