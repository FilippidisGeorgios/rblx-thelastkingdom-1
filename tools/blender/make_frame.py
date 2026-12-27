"""
make_frame.py - a small wooden frame for a picture, on its own leg (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_frame.py -- <out_dir> [sheet]

  Frame_Wood    a carved frame, its opening 1.12 x 0.83, leaning back 15 degrees on a leg behind; it stands on the ground under
        its middle and looks toward -Z. The picture lies in it at (0, 0.545, 0.142), leaning as it does
  Frame_Back    the thin board behind the picture

One unit is one stud, +Y up. The old pictures of the album stand in it in the castle (tools/BuildWorks.luau "album").
"""
import bpy, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "frame_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({"wood": material("wood", srgb(96, 70, 48), 0, 0.7), "back": material("back", srgb(60, 46, 34), 0, 0.9)})

A = math.radians(15)
LIFT = 0.02


def T(x, y, z):  # the frame's own plane (z behind it) -> leaning back
    return (x, y * math.cos(A) - z * math.sin(A) + LIFT, y * math.sin(A) + z * math.cos(A))


N = (0, math.sin(A), -math.cos(A))
W, H, B = 1.12, 0.83, 0.13
parts = []
x1, y0, y1 = W / 2 + B / 2, B / 2, B + H + B / 2
# the wide moulding, its four sides running past each other at the corners
for s in (-1, 1):
    parts.append(timber(T(s * x1, -0.02, 0), T(s * x1, y1 + B / 2 + 0.02, 0), B, 0.09, up=N, bev=0.028, n=5, worn=0.005))
for y in (y0, y1):
    parts.append(timber(T(-x1 - B / 2 - 0.02, y, 0), T(x1 + B / 2 + 0.02, y, 0), B, 0.075, up=N, bev=0.026, n=6, worn=0.005))
# a thin raised edge round the opening
for s in (-1, 1):
    parts.append(timber(T(s * (W / 2 + 0.018), B, -0.05), T(s * (W / 2 + 0.018), B + H, -0.05), 0.034, 0.03, up=N, bev=0.011, n=3, worn=0.002))
for y in (B - 0.018, B + H + 0.018):
    parts.append(timber(T(-W / 2 - 0.03, y, -0.05), T(W / 2 + 0.03, y, -0.05), 0.034, 0.03, up=N, bev=0.011, n=3, worn=0.002))
# a peg at each corner
for s in (-1, 1):
    for y in (y0, y1):
        parts.append(cyl(T(s * x1, y, -0.03), T(s * x1, y, -0.062), [(0, 0.026), (0.022, 0.026), (0.032, 0.016)], 8))
# the leg behind
parts.append(timber(T(0, 0.86, 0.06), (0, 0.03, 0.68), 0.12, 0.04, bev=0.012, n=4, worn=0.004))
finish("Frame_Wood", merge(parts), "wood", 40)
finish("Frame_Back", merge([timber(T(-W / 2 - 0.04, B + H / 2, 0.03), T(W / 2 + 0.04, B + H / 2, 0.03), H + 0.08, 0.02, up=N, bev=0.004, n=2, worn=0)]), "back", 40)

for ob in made:
    ob.data.calc_loop_triangles()
    print(ob.name, len(ob.data.loop_triangles))
print("picture", T(0, B + H / 2, 0.012))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "frame.glb"), export_format="GLB", export_apply=True, export_animations=False)
if len(argv) > 1:
    show = sheets(OUT, [o.name for o in made])
    show("frame", [("Frame", (0, 0, 0), 0), ("Frame", (2.0, 0, 0), 150)], (0.6, 1.3, -3.4), (0.9, 0.5, 0))
