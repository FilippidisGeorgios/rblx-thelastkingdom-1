"""
render.py - draws the pictures of one shot, one after another; what is already there is not drawn again.
  blender -b --factory-startup -P tools/film/render.py -- <shot.blend> <wide|tall> <folder> <first> <last> [step] [samples] [share of the size]
"""
import bpy, json, os, sys, time
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stage
A = sys.argv[sys.argv.index("--") + 1:]
blend, form, out, first, last = A[0], A[1], A[2], int(A[3]), int(A[4])
step = int(A[5]) if len(A) > 5 else 1
samples = int(A[6]) if len(A) > 6 else 24
share = float(A[7]) if len(A) > 7 else 1.0
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
r = sc.render
w, h = (2560, 1440) if form == "wide" else (1080, 1920)
r.resolution_x, r.resolution_y, r.resolution_percentage = int(w * share) // 2 * 2, int(h * share) // 2 * 2, 100
sc.camera = bpy.data.objects["Wide" if form == "wide" else "Tall"]
for cam, names in json.loads(sc.get("only", "{}")).items():  # what belongs to the other camera is put away
	for nm in names: bpy.data.objects[nm].hide_render = cam != sc.camera.name
stage.ready(sc, share, samples)
r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGB"; r.image_settings.color_depth = "8"; r.image_settings.compression = 12
os.makedirs(out, exist_ok=True)
t0 = time.time(); n = 0; before = 0  # how large the last picture was
first = max(first, sc.frame_start) if first >= 0 else sc.frame_start
last = min(last, sc.frame_end)
for f in range(first, last + 1, step):
	p = os.path.join(out, f"{f:04d}.png")
	if os.path.exists(p) and os.path.getsize(p) > 1000: continue
	sc.frame_set(f); r.filepath = p + ".tmp.png"
	t = time.time(); bpy.ops.render.render(write_still=True)
	if before and os.path.getsize(p + ".tmp.png") < before * 0.55:  # with the card's memory full a picture comes out black, and Blender says nothing: once more
		print("NOTE a small picture", f, os.path.getsize(p + ".tmp.png"), "after", before, flush=True); time.sleep(2); bpy.ops.render.render(write_still=True)
	before = os.path.getsize(p + ".tmp.png"); os.replace(p + ".tmp.png", p); n += 1
	if n < 4 or n % 20 == 0: print("DREW", f, round(time.time() - t, 2), "s; all", round(time.time() - t0, 1), flush=True)
print("DONE", os.path.basename(blend), form, n, "pictures in", round(time.time() - t0, 1), "s", flush=True)
