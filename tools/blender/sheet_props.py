"""
sheet_props.py - one contact sheet of every model in a .blend (Blender 5.x, headless), to look before anything is uploaded.

  blender -b props.blend --python-exit-code 1 -P tools/blender/sheet_props.py -- <out.png> [name part ...]

Each object is drawn at its own scale in its own cell, from the front quarter, with BACK FACES CULLED (what Roblox draws).
"""
import bpy, sys, math
from mathutils import Vector, Matrix
argv = sys.argv[sys.argv.index("--") + 1:]
out, want = argv[0], argv[1:]
obs = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("Props_M") and (not want or any(w in o.name for w in want))]
cols = math.ceil(math.sqrt(len(obs) * 1.7))
rows = math.ceil(len(obs) / cols)
for o in bpy.data.objects:
    o.hide_render = o not in obs
import os
turn = Matrix.Rotation(math.radians(float(os.environ.get("TURN", "208"))), 4, "Z")
tilt = Matrix.Rotation(math.radians(16), 4, "X")
for i, o in enumerate(obs):
    pts = [tilt @ turn @ Vector(c) for c in o.bound_box]
    lo = Vector([min(p[k] for p in pts) for k in range(3)])
    hi = Vector([max(p[k] for p in pts) for k in range(3)])
    s = 0.92 / max(hi.x - lo.x, hi.z - lo.z)
    mid = (lo + hi) / 2
    cell = Vector((i % cols, 0, -(i // cols)))
    o.matrix_world = Matrix.Translation(cell) @ Matrix.Scale(s, 4) @ Matrix.Translation(-mid) @ tilt @ turn
    for m in o.data.materials:
        m.use_backface_culling = True
    c = bpy.data.curves.new("t" + o.name, "FONT")
    c.body = o.name
    c.size = 0.07
    t = bpy.data.objects.new("t" + o.name, c)
    bpy.context.scene.collection.objects.link(t)
    t.matrix_world = Matrix.Translation(cell + Vector((-0.45, -3, -0.49))) @ Matrix.Rotation(math.radians(90), 4, "X")
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
bpy.context.scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = max(cols, rows * 1.0) + 0.05
cam.matrix_world = Matrix.Translation(((cols - 1) / 2, -20, -(rows - 1) / 2)) @ Matrix.Rotation(math.radians(90), 4, "X")
sc = bpy.context.scene
sc.camera = cam
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"
sc.world = sc.world or bpy.data.worlds.new("w")
sh.background_type = "VIEWPORT"
sh.background_color = (0.25, 0.26, 0.28)
sh.color_type = "MATERIAL"
sh.show_cavity = True
sh.cavity_type = "BOTH"
sh.show_shadows = True
sh.show_backface_culling = True
sc.render.resolution_x = 1900
sc.render.resolution_y = int(1900 * rows / cols)
sc.render.filepath = out
sc.render.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
print("SHEET", len(obs), cols, rows)
