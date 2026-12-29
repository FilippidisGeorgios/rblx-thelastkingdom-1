"""
still.py - one picture of a shot, large and careful: for the page of the game.
  blender -b --factory-startup -P tools/film/still.py -- <shot.blend> <Wide|Tall> <frame> <out.png> <width> <height> <samples> [cycles|eevee] [lens x] [shift x] [shift y]
Cycles follows the light as it really goes (slow, for a single picture); EEVEE is what the film is drawn with.
"""
import bpy, json, os, sys, time
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stage
A = sys.argv[sys.argv.index("--") + 1:]
blend, cam, frame, out, w, h, samples = A[0], A[1], int(A[2]), A[3], int(A[4]), int(A[5]), int(A[6])
engine = A[7] if len(A) > 7 else "cycles"
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene; r = sc.render
r.resolution_x, r.resolution_y, r.resolution_percentage = w, h, 100
sc.camera = bpy.data.objects[cam]
for c, names in json.loads(sc.get("only", "{}")).items():
	for nm in names: bpy.data.objects[nm].hide_render = c != cam
if engine == "cycles":
	stage.cycles(sc, samples); sc.cycles.volume_bounces = 1; sc.cycles.volume_step_rate = 1.0; sc.cycles.volume_max_steps = 256
	try: sc.cycles.volume_biased = True
	except AttributeError: print("NOTE no volume_biased")
	print("NOTE device", sc.cycles.device, bpy.context.preferences.addons["cycles"].preferences.compute_device_type)
else:  # what a single picture can afford and the film cannot: light that bounces, corners that are dark, steel that mirrors what is round it
	e = sc.eevee; e.use_raytracing = True; e.ray_tracing_method = "SCREEN"; e.use_fast_gi = True; e.fast_gi_method = "GLOBAL_ILLUMINATION"; e.fast_gi_distance = 3.0; e.fast_gi_ray_count = 4; e.fast_gi_step_count = 16; e.fast_gi_quality = 0.5
	o = e.ray_tracing_options; o.resolution_scale = "1"; o.trace_max_roughness = 0.5; o.screen_trace_quality = 0.75
stage.ready(sc, w / (2560 if cam == "Wide" else 1080), samples)
r.use_motion_blur = False; r.dither_intensity = 1.0
r.image_settings.file_format = "PNG"; r.image_settings.color_mode = "RGB"; r.image_settings.color_depth = "8"
sc.frame_set(frame)
if len(A) > 8:  # the same place, a wider or a longer glass, and the picture moved a little
	c = sc.camera.data
	if c.animation_data: c.animation_data_clear()
	c.lens *= float(A[8]); c.shift_x, c.shift_y = (float(A[9]) if len(A) > 9 else 0), (float(A[10]) if len(A) > 10 else 0)
r.filepath = out; t = time.time(); bpy.ops.render.render(write_still=True); print("STILL", out, engine, round(time.time() - t, 1), "s", flush=True)
