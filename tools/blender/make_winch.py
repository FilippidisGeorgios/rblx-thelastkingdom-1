"""
make_winch.py - the winch that lifts the gate of the Stables, and the handle it has lost (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_winch.py -- <out_dir>

  Frame_Wood, _Iron   two trestles on their sills, the beam over them, the bearings and the pawl. Feet on y = 0, 12 long (X), 8 deep
  Drum_Wood, _Rope, _Iron   what turns: the log, its cheeks and staves, the rope wound on it, the toothed wheel. Zero = its axle,
                      which lies along X at y = AXLE over the frame's foot
  Crank_Wood, _Iron   the handle: zero = the square end that goes on the axle; it stands out toward -X

One unit is one stud, +Y up. Server/World/WinchService sets it down from ServerStorage.Assets.WinchKit (tools/MendStone.luau "winch").
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "winch_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(77)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "iron": material("iron", srgb(66, 62, 58), 0.7, 0.6),
    "cord": material("cord", srgb(140, 120, 88), 0, 0.95),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform
AXLE = 6.4

# ----------------------------------------------------------------- the frame
wood, iron = [], []
for s in (-1, 1):
    x = s * 4.9
    # the sill it stands on, along Z, and two legs that lean to each other over the axle
    wood.append(timber((x, 0.5, -4.1), (x, 0.5, 4.1), 1.15, 1.0, bev=0.1, n=8, worn=0.05))
    for z in (-1, 1):
        wood.append(timber((x, 0.7, z * 3.0), (x, 9.3, z * 0.62), 0.95, 0.95, up=(1, 0, 0), bev=0.09, n=8, worn=0.04))
        # a knee from the sill to the leg
        wood.append(timber((x, 0.9, z * 3.75), (x, 2.7, z * 2.52), 0.6, 0.55, up=(1, 0, 0), bev=0.06, n=3, worn=0.03))
        iron.append(peg((x + s * 0.44, 1.25, z * 2.83), (s * 0.12, 0, 0), 0.14, 0.12))
        iron.append(peg((x + s * 0.44, 8.7, z * 0.78), (s * 0.12, 0, 0), 0.14, 0.12))
    # the block the axle runs in, bound with iron
    wood.append(timber((x, AXLE - 1.0, -1.75), (x, AXLE - 1.0, 1.75), 1.0, 1.1, bev=0.08, n=3, worn=0.03))
    iron.append(prism([(math.cos(a) * r, math.sin(a) * r) for r, rng in ((0.78, range(0, 13)), (0.56, range(12, -1, -1))) for a in [k / 12 * math.pi for k in rng]], 0, 0.7, 0.03))
    transform(iron[-1], lambda p, x=x: V((x - 0.35 + p.z, AXLE + p.y - 0.05, p.x)))
    wood.append(timber((x, 9.25, -1.35), (x, 9.25, 1.35), 1.05, 0.7, bev=0.08, n=3, worn=0.04))
# the beam over all, and the tie at the foot
wood.append(timber((-6.3, 9.95, 0), (6.3, 9.95, 0), 1.0, 0.95, bev=0.1, n=14, worn=0.05))
for z in (-1, 1):
    wood.append(timber((-5.4, 0.45, z * 3.05), (5.4, 0.45, z * 3.05), 0.7, 0.6, bev=0.07, n=12, worn=0.04))
# braces in the plane of the drum
for s in (-1, 1):
    wood.append(timber((s * 4.6, 8.1, 0.0), (s * 3.0, 9.6, 0.0), 0.45, 0.5, bev=0.05, n=3, worn=0.02))
# the pawl: a tongue of iron that falls into the teeth (the wheel is at x = 3.7)
iron.append(rod((3.35, 9.3, -1.25), (4.25, 9.3, -1.25), 0.13, 8))
iron.append(timber((3.7, 9.25, -1.3), (3.7, 7.95, -2.35), 0.34, 0.26, 0.3, 0.16, up=(1, 0, 0), bev=0.04, n=3, worn=0.01))
finish("Frame_Wood", merge(wood), "wood", 40)
finish("Frame_Iron", merge(iron), "iron", 40)

# ----------------------------------------------------------------- what turns
wood, iron, rope = [], [], []
R0 = 1.55
wood.append(cyl((-4.1, 0, 0), (4.1, 0, 0), [(0, R0 - 0.1), (0.1, R0), (3.0, R0 + 0.03), (5.4, R0 - 0.02), (8.1, R0), (8.2, R0 - 0.1)], 14))
for x in (-3.05, 2.35):
    wood.append(cyl((x - 0.24, 0, 0), (x + 0.24, 0, 0), [(0, 2.45), (0.06, 2.55), (0.42, 2.55), (0.48, 2.45)], 22))
    for k in range(8):
        a = k / 8 * math.tau + 0.2
        iron.append(peg((x - 0.24, math.cos(a) * 2.15, math.sin(a) * 2.15), (-0.1, 0, 0), 0.09, 0.07))
# four staves through the log, to push on where the handle is not
for a in (0.35, 0.35 + math.pi / 2):
    d = V((0, math.cos(a), math.sin(a)))
    wood.append(cyl(V((-3.72, 0, 0)) - d * 3.5, V((-3.72, 0, 0)) + d * 3.5, [(0, 0.17), (0.1, 0.22), (1.2, 0.2), (3.5, 0.26), (5.8, 0.2), (6.9, 0.22), (7.0, 0.17)], 9))
for x in (-4.05, 3.15):
    iron.append(cyl((x - 0.14, 0, 0), (x + 0.14, 0, 0), [(0, R0 + 0.02), (0.02, R0 + 0.09), (0.26, R0 + 0.09), (0.28, R0 + 0.02)], 20))
iron.append(cyl((-6.0, 0, 0), (6.0, 0, 0), [(0, 0.3), (0.08, 0.4), (1.9, 0.42), (10.1, 0.42), (11.92, 0.4), (12.0, 0.3)], 12))
iron.append(timber((-6.75, 0, 0), (-5.9, 0, 0), 0.46, 0.46, bev=0.04, n=2, worn=0.0))  # the square the handle goes on
# the toothed wheel: saw teeth, so that it turns one way, and four holes
def wheel(x0, x1, r_in, r0, r1, teeth):
    pts = []
    for k in range(teeth):
        a0, a1 = k / teeth * math.tau, (k + 1) / teeth * math.tau
        pts += [(math.cos(a0) * r0, math.sin(a0) * r0), (math.cos(a0 + 0.02) * r1, math.sin(a0 + 0.02) * r1), (math.cos((a0 + a1) / 2) * (r0 + r1) / 2, math.sin((a0 + a1) / 2) * (r0 + r1) / 2)]
    n = len(pts)
    bm = bmesh.new()
    rings = []
    for x in (x0, x1):
        rings.append([bm.verts.new(B((x, p[0], p[1]))) for p in pts])
        rings.append([bm.verts.new(B((x, p[0] * r_in / math.hypot(*p), p[1] * r_in / math.hypot(*p)))) for p in pts])
    o0, i0, o1, i1 = rings
    for k in range(n):
        j = (k + 1) % n
        for q in ((o0[k], o0[j], i0[j], i0[k]), (o1[k], i1[k], i1[j], o1[j]), (o0[k], o1[k], o1[j], o0[j]), (i0[k], i0[j], i1[j], i1[k])):
            bm.faces.new(q)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm
iron.append(wheel(3.48, 3.92, 1.95, 2.6, 3.05, 18))
for k in range(5):
    a = k / 5 * math.tau
    iron.append(timber((3.7, math.cos(a) * 0.3, math.sin(a) * 0.3), (3.7, math.cos(a) * 2.1, math.sin(a) * 2.1), 0.55, 0.3, 0.42, 0.3, up=(1, 0, 0), bev=0.03, n=3, worn=0.01))
iron.append(cyl((3.35, 0, 0), (4.05, 0, 0), [(0, 0.62), (0.05, 0.7), (0.65, 0.7), (0.7, 0.62)], 14))
# the rope: laid turn by turn, a second layer half begun
rope += [coil((-0.35, 0, 0), (1, 0, 0), R0 + 0.2, 4.7, 11, thick=0.215, seg=7, per=18, hint=(0, 1, 0))] if not isinstance(coil((0, 0, 0), (1, 0, 0), 1, 1, 1), list) else coil((-0.35, 0, 0), (1, 0, 0), R0 + 0.2, 4.7, 11, thick=0.215, seg=7, per=18, hint=(0, 1, 0))
c2 = coil((-1.55, 0, 0), (1, 0, 0), R0 + 0.56, 2.1, 5, thick=0.21, seg=7, per=18, hint=(0, 1, 0))
rope += c2 if isinstance(c2, list) else [c2]
finish("Drum_Wood", merge(wood), "wood", 40)
finish("Drum_Rope", merge(rope), "cord", 60)
finish("Drum_Iron", merge(iron), "iron", 35)

# ----------------------------------------------------------------- the handle
wood, iron = [], []
iron.append(prism([(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)], -0.35, 0.35, 0.06))
transform(iron[-1], lambda p: V((p.z, p.x, p.y)))
iron.append(timber((0, 0.2, 0), (-0.25, 3.0, 0), 0.5, 0.34, 0.4, 0.3, up=(1, 0, 0), bev=0.05, n=4, worn=0.02))
iron.append(rod((-0.05, 2.9, 0), (-3.0, 2.9, 0), 0.17, 9))
iron.append(ball((-3.05, 2.9, 0), 0.27, 9))
wood.append(cyl((-0.65, 2.9, 0), (-2.75, 2.9, 0), [(0, 0.27), (0.08, 0.34), (0.7, 0.38), (1.4, 0.36), (2.0, 0.33), (2.1, 0.26)], 11))
finish("Crank_Wood", merge(wood), "wood", 40)
finish("Crank_Iron", merge(iron), "iron", 35)

markers("Winch", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()))
print("TOTAL", sum(tris.values()), "MAX", max(tris.values()))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "winch.glb"), export_format="GLB", export_apply=True, export_animations=False)
show = sheets(OUT, ("Winch_M0", "Winch_MX", "Winch_MY"))
show("a", [("Frame", (0, 0, 0), 0), ("Drum", (0, AXLE, 0), 0), ("Crank", (-6.35, AXLE, 0), 0)], (-13, 11, 17), (0, 5, 0), lens=34)
