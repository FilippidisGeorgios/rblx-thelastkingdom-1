"""
make_snow.py - the winter road of the album (docs/systems/Album.md): a piece of land under snow, one mesh.

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_snow.py -- <out_dir>

Snow_Land: 260 x 260 studs, a road along Y (Roblox Z) with two wheel ruts and a trodden middle, soft banks beside it, a flat
place for a camp at (+34, +20) and one for a house at (-34, -10); it rises toward its edges, so that nothing shows an end.
Its zero is the height of the road. One unit is one stud. No picture on it: it takes the engine's own snow.
"""
import bpy, math, sys, os
from mathutils import noise, Vector
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.read_factory_settings(use_empty=True)
N, S = 98, 260.0
def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
def height(x, y):
    road = 3.0 * math.sin(y * 0.021)            # the road is not a ruler
    d = abs(x - road)
    n = noise.fractal(Vector((x * 0.022, y * 0.022, 3.1)), 1.0, 2.0, 4) * 2.6 + noise.noise(Vector((x * 0.11, y * 0.11, 9.0))) * 0.35
    side = smooth(5.0, 13.0, d)
    h = side * (0.9 + max(-0.6, n))
    # ruts, and what the wheels pushed up beside them
    for r in (-2.3, 2.3):
        e = (x - road) - r
        h -= 0.30 * math.exp(-(e / 0.55) ** 2) * (1 - side)
        h += 0.10 * math.exp(-((abs(e) - 1.0) / 0.4) ** 2) * (1 - side)
    h += 0.10 * noise.noise(Vector((x * 0.5, y * 0.5, 2.0))) * (1 - 0.5 * side)
    for cx, cy, r0, r1 in ((34, 20, 13, 24), (-34, -10, 17, 28)):
        k = 1 - smooth(r0, r1, math.hypot(x - cx, y - cy))
        h = h * (1 - k) + k * (0.55 + 0.12 * noise.noise(Vector((x * 0.3, y * 0.3, 5.0))))
    edge = max(abs(x), abs(y) * 0.92)
    h += smooth(70, 130, edge) * (9 + 5 * noise.noise(Vector((x * 0.03, y * 0.03, 7.0)))) * (0.25 + 0.75 * smooth(8, 40, d))
    return h
verts, faces = [], []
for j in range(N + 1):
    for i in range(N + 1):
        # finer near the road: the ruts are narrow
        u = (i / N) * 2 - 1
        x = (0.42 * u + 0.58 * u ** 3) * S / 2
        y = (j / N - 0.5) * S
        verts.append((x, y, height(x, y)))
for j in range(N):
    for i in range(N):
        a = j * (N + 1) + i
        faces.append((a, a + 1, a + N + 2, a + N + 1))
m = bpy.data.meshes.new("Snow_Land")
m.from_pydata(verts, [], faces)
m.update()
for p in m.polygons: p.use_smooth = True
o = bpy.data.objects.new("Snow_Land", m)
bpy.context.scene.collection.objects.link(o)
bpy.context.view_layer.objects.active = o
o.select_set(True)
os.makedirs(out, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "snow_land.glb"), export_format="GLB", use_selection=True, export_yup=True)
zs = [v[2] for v in verts]
print("RESULT tris", len(faces) * 2, "low", round(min(zs), 2), "high", round(max(zs), 2))
