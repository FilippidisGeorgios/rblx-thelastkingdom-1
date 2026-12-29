"""
edit.py - puts the film together: the drawn pictures, the words over them, the sound under them -> one MP4.
  blender -b --factory-startup -P tools/film/edit.py -- <frames folder> <words folder> <sound.wav> <wide|tall> <out.mp4> [Mbit/s] [from s] [to s] [seconds,for,stills] [share of the size]
What stands where is in cut.json; nothing is decided here but how a cut feels.
"""
import bpy, json, os, sys, time
A = sys.argv[sys.argv.index("--") + 1:]
FRAMES, WORDS, SOUND, FORM, OUT = A[:5]; RATE = float(A[5]) if len(A) > 5 else 40; FROM = float(A[6]) if len(A) > 6 else None; TO = float(A[7]) if len(A) > 7 else None; STILLS = [float(x) for x in A[8].split(",")] if len(A) > 8 and A[8] != "-" else None
C = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cut.json"), encoding="utf8")); FPS = C["fps"]; W, H = (2560, 1440) if FORM == "wide" else (1080, 1920); SHARE = float(A[9]) if len(A) > 9 else 1.0; W, H = int(W * SHARE) // 2 * 2, int(H * SHARE) // 2 * 2
f_ = lambda s: int(round(s * FPS))
sc = bpy.context.scene; r = sc.render; r.fps = FPS; r.fps_base = 1.0; r.resolution_x, r.resolution_y, r.resolution_percentage = W, H, 100
sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.view_settings.exposure = 0; sc.view_settings.gamma = 1
se = sc.sequence_editor_create()
try: sc.sequencer_colorspace_settings.name = "sRGB"
except TypeError: pass


def alpha(strip, keys):
	for s, a in keys: strip.blend_alpha = a; strip.keyframe_insert("blend_alpha", frame=f_(s) if isinstance(s, float) else s)


def scale(strip, keys):
	x, y = strip.transform.scale_x, strip.transform.scale_y  # 1 for pictures of full size, more for the small ones of a rough cut
	for f, k in keys:
		strip.transform.scale_x, strip.transform.scale_y = x * k, y * k; strip.transform.keyframe_insert("scale_x", frame=f); strip.transform.keyframe_insert("scale_y", frame=f)


black = se.strips.new_effect(name="Black", type="COLOR", channel=1, frame_start=0, length=f_(C["seconds"])); black.color = (0, 0, 0)
quick = [s for s in C["shots"] if s["to"] - s["at"] < 0.7]
for i, s in enumerate(C["shots"]):
	d = os.path.join(FRAMES, FORM, s["name"]); a, b = f_(s["at"]), f_(s["to"]); have = sorted(x for x in os.listdir(d) if x.endswith(".png") and "tmp" not in x) if os.path.isdir(d) else []
	if not have: print("NOTE no pictures of", s["name"]); continue
	n = min(b - a, len(have)); st = se.strips.new_image(name=s["name"], filepath=os.path.join(d, have[0]), channel=2 + i % 2, frame_start=a, fit_method="STRETCH")
	for x in have[1:n]: st.elements.append(x)
	if n < b - a: print("NOTE", s["name"], "has only", n, "of", b - a); st.right_handle = b
	st.blend_type = "ALPHA_OVER"
	if s.get("in"): alpha(st, [(a, 0.0), (a + f_(s["in"]), 1.0)])
	if s.get("out"): alpha(st, [(b - f_(s["out"]), 1.0), (b, 0.0)])
	# each of the quick ones lands with the drum: a breath too near, and settles
	if s in quick: scale(st, [(a, 1.055), (a + 4, 1.018), (a + 12, 1.004), (b, 1.0)])
	st.transform.filter = "CUBIC_BSPLINE" if s in quick else "AUTO"


def word(name, a, b, channel, fade=0.22, gone=0.28, grow=1.012):
	st = se.strips.new_image(name=name, filepath=os.path.join(WORDS, f"{name}_{FORM}.png"), channel=channel, frame_start=f_(a), fit_method="STRETCH"); st.right_handle = f_(b); st.blend_type = "ALPHA_OVER"
	alpha(st, ([(f_(a), 0.0), (f_(a) + f_(fade), 1.0)] if fade else [(f_(a), 1.0)]) + [(f_(b) - f_(gone), 1.0), (f_(b), 0.0)])
	if grow != 1.0: scale(st, [(f_(a), 1.0), (f_(b), grow)])


for i, w in enumerate(C["words"]): word("word%d" % i, w["at"], w["to"], 6 + i % 3, fade=w.get("in", 0.22))
T = C["title"]
for k, n in enumerate(("steel", "play", "friends")): word(n, T[n], T["to"], 6 + k, fade=0.5 if n != "steel" else 0.9, gone=0.6, grow=1.02 if n == "steel" else 1.0)
if os.path.exists(SOUND): se.strips.new_sound(name="Sound", filepath=SOUND, channel=12, frame_start=0)
sc.frame_start, sc.frame_end = f_(FROM or 0), (f_(TO) if TO else f_(C["seconds"])) - 1
r.use_sequencer = True; r.use_compositing = False
if STILLS:
	r.image_settings.file_format = "PNG"
	for s in STILLS: sc.frame_set(f_(s)); r.filepath = OUT.replace(".mp4", "_%05.2f.png" % s); bpy.ops.render.render(write_still=True); print("STILL", s, flush=True)
else:
	i = r.image_settings; i.media_type = "VIDEO"; i.file_format = "FFMPEG"; i.color_mode = "RGB"; ff = r.ffmpeg
	ff.format = "MPEG4"; ff.codec = "H264"; ff.ffmpeg_preset = "GOOD"; ff.constant_rate_factor = "NONE"; ff.video_bitrate = int(RATE * 1000); ff.maxrate = int(RATE * 1600); ff.minrate = 0; ff.buffersize = int(RATE * 2000); ff.gopsize = 30
	ff.audio_codec = "AAC"; ff.audio_bitrate = 320; ff.audio_mixrate = 48000; ff.audio_channels = "STEREO"
	os.makedirs(os.path.dirname(OUT), exist_ok=True); r.filepath = OUT; r.use_file_extension = False; t = time.time(); bpy.ops.render.render(animation=True); print("DONE", OUT, round(os.path.getsize(OUT) / 1e6, 1), "MB in", round(time.time() - t), "s", flush=True)
