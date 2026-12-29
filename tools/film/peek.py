"""
peek.py - a few small pictures out of a shot, both forms, to look at before it is drawn whole.
  ... -P tools/film/peek.py -- <shot.blend> <folder> <frames, by comma> [share] [samples] [wide|tall|both]
"""
import bpy, json, os, sys, time
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stage
A = sys.argv[sys.argv.index("--") + 1:]
blend, out, frames = A[0], A[1], [int(x) for x in A[2].split(",")]
share = float(A[3]) if len(A) > 3 else 0.375; samples = int(A[4]) if len(A) > 4 else 12; which = A[5] if len(A) > 5 else "both"
bpy.ops.wm.open_mainfile(filepath=blend); sc = bpy.context.scene; r = sc.render; name = os.path.splitext(os.path.basename(blend))[0]
r.image_settings.file_format = "PNG"; r.resolution_percentage = 100
os.makedirs(out, exist_ok=True)
for form, (w, h) in (("wide", (2560, 1440)), ("tall", (1080, 1920))):
	if which not in ("both", form): continue
	r.resolution_x, r.resolution_y = int(w * share) // 2 * 2, int(h * share) // 2 * 2; sc.camera = bpy.data.objects["Wide" if form == "wide" else "Tall"]; stage.ready(sc, share, samples); r.image_settings.file_format = "PNG"
	for cam, names in json.loads(sc.get("only", "{}")).items():
		for nm in names: bpy.data.objects[nm].hide_render = cam != sc.camera.name
	for f in frames:
		sc.frame_set(min(f, sc.frame_end)); r.filepath = os.path.join(out, f"{name}_{form}_{f:04d}.png"); t = time.time(); bpy.ops.render.render(write_still=True); print("STILL", name, form, f, round(time.time() - t, 2), "s", flush=True)
