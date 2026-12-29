"""
page.py - the last step of a picture for the game's page: the large drawing of still.py made half as large (so every edge is clean),
light and colour set for a small card on a white page, saved as PNG and as JPG under Roblox's 3 MB.
  blender -b --factory-startup -P tools/film/page.py -- <large.png> <out without ending> [light 1.0] [contrast 0.0] [colour 1.0] [title.png,width share,centre x,centre y]
"""
import bpy, os, sys
import numpy as np
A = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = A[0], A[1]; LIGHT, CONTRAST, COLOUR = (float(A[i]) if len(A) > i else d for i, d in ((2, 1.0), (3, 0.0), (4, 1.0))); TITLE = A[5].split(",") if len(A) > 5 else None
W, H = 1920, 1080
to_line = lambda v: np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)
to_page = lambda v: np.where(v <= 0.0031308, v * 12.92, 1.055 * np.maximum(v, 1e-9) ** (1 / 2.4) - 0.055)


def load(path):
	i = bpy.data.images.load(path); i.colorspace_settings.name = "Non-Color"; w, h = i.size; a = np.empty(w * h * i.channels, np.float32); i.pixels.foreach_get(a); return a.reshape(h, w, i.channels)[::-1].astype(np.float64)


def smaller(a, w, h):
	"""each new point is the mean of all the old ones it covers"""
	def one(a, n):
		m = a.shape[0]; e = np.linspace(0, m, n + 1); c = np.concatenate([np.zeros((1, *a.shape[1:])), np.cumsum(a, 0)]); k = np.minimum(e.astype(int), m - 1); f = (e - k).reshape(-1, *[1] * (a.ndim - 1)); s = c[k] + a[k] * f; return np.diff(s, axis=0) / (m / n)
	return one(one(a, h).swapaxes(0, 1), w).swapaxes(0, 1)


a = to_line(load(SRC)[..., :3]); a = smaller(a, W, H) if a.shape[1] > W else a
a = to_page(np.clip(a * LIGHT, 0, 1))
if CONTRAST: s = a * a * (3 - 2 * a); a = a + (s - a) * CONTRAST
g = (a @ np.array([0.2126, 0.7152, 0.0722]))[..., None]; a = np.clip(g + (a - g) * COLOUR, 0, 1)
soft = a.copy()  # a breath of sharpness, for small cards
for ax in (0, 1): soft = (np.roll(soft, 1, ax) + 2 * soft + np.roll(soft, -1, ax)) / 4
a = np.clip(a + (a - soft) * 0.35, 0, 1)
if TITLE:
	t = load(TITLE[0]); w = int(W * float(TITLE[1])); h = int(w * t.shape[0] / t.shape[1]); al = t[..., 3:4]; p = smaller(np.concatenate([to_line(t[..., :3]) * al, al], 2), w, h); x, y = int(W * float(TITLE[2]) - w / 2), int(H * float(TITLE[3]) - h / 2)
	b = to_line(a[y:y + h, x:x + w]); a[y:y + h, x:x + w] = to_page(np.clip(p[..., :3] + b * (1 - p[..., 3:4]), 0, 1))
rng = np.random.default_rng(1); a = np.clip(a + (rng.random(a.shape) - 0.5) / 255, 0, 1)  # no steps in the dark sky
i = bpy.data.images.new("page", W, H, alpha=False); i.colorspace_settings.name = "Non-Color"; i.pixels.foreach_set(np.concatenate([a, np.ones((H, W, 1))], 2)[::-1].astype(np.float32).ravel())
r = bpy.context.scene.render.image_settings; os.makedirs(os.path.dirname(OUT), exist_ok=True)
i.filepath_raw = OUT + ".png"; i.file_format = "PNG"; i.save()
for q in (96, 93, 90, 86, 80):
	i.filepath_raw = OUT + ".jpg"; i.file_format = "JPEG"; i.save(quality=q); size = os.path.getsize(OUT + ".jpg") / 1e6
	if size < 2.8: break
print("DONE", OUT, "png", round(os.path.getsize(OUT + ".png") / 1e6, 2), "MB, jpg", round(size, 2), "MB at", q, "mean light", round(float(g.mean()), 3), flush=True)
