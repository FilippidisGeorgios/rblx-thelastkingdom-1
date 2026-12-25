"""
thatch.py - the roofs of the castle's houses, as a tile (Blender's Python for its numpy; nothing is rendered).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/thatch.py

Takes the straw of Poly Haven's thatch_roof_angled (CC0) and lays it as a thatcher does: three courses to the tile, each
one's cut ends hanging ragged over the head of the course below and throwing a shadow on it. Forty winters on top: grey
where the weather lies on it, dark streaks where water ran, gold only under the ends. No green. The mean stays light,
because a part's Color multiplies the picture in Roblox. 1024 px, no seam, OpenGL normals; the slope runs down the picture.
Out: assets/Materials/old_thatch / colour, normal, roughness (tools/ApplyMaterials: TLK_Thatch, 1, 2, 3).

Why new files and not the old ones sent again: the first three were accepted by Roblox and still could not be packed into
a MaterialVariant (found 2026-12-25: every thatched roof was a smooth grey slab, while the same pictures showed as decals).
"""
import bpy, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MAT = os.path.abspath(os.path.join(HERE, "..", "..", "assets", "Materials"))
N = 1024
yy, xx = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")


def load(name):
    im = bpy.data.images.load(os.path.join(MAT, "thatch_roof_angled", name))
    im.colorspace_settings.name = "Non-Color"
    if tuple(im.size) != (N, N):
        im.scale(N, N)
    px = np.empty(N * N * 4, np.float32)
    im.pixels.foreach_get(px)
    return px.reshape(N, N, 4)[::-1, :, :3].copy()


def value(cx, cy, seed, x=xx, y=yy):
    g = np.random.default_rng(seed).random((cy, cx))
    X, Y = x * cx, y * cy
    xi, yi = np.floor(X).astype(int), np.floor(Y).astype(int)
    fx, fy = X - xi, Y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[yi % cy, xi % cx], g[yi % cy, (xi + 1) % cx]
    c, d = g[(yi + 1) % cy, xi % cx], g[(yi + 1) % cy, (xi + 1) % cx]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def fbm(cx, cy, octaves, seed):
    s, t, a = 0, 0, 1.0
    for o in range(octaves):
        s, t, a = s + a * value(cx * 2 ** o, cy * 2 ** o, seed + o), t + a, a * 0.5
    return s / t


std = lambda q: (q - q.mean()) / q.std()


def save(name, rgb):
    out = os.path.join(MAT, "old_thatch")
    os.makedirs(out, exist_ok=True)
    img = bpy.data.images.new("th_" + name, N, N, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = rgb if rgb.ndim == 3 else rgb[..., None]
    img.pixels.foreach_set(px[::-1].ravel())
    img.filepath_raw = os.path.join(out, name + ".png")
    img.file_format = "PNG"
    img.save()


col, nor = load("Diffuse_1k.jpg"), load("nor_gl_1k.jpg") * 2 - 1
luma = col @ np.array([0.3, 0.59, 0.11])
straw = std(luma)

# --- the courses -------------------------------------------------------------
COURSES = 3
# where the cut ends hang, column by column: a long wave, the bundles (a hand wide), single straws
edge = (value(5, 1, 3) - 0.5) * 0.050 + (value(26, 1, 5) - 0.5) * 0.034 + (value(170, 1, 7) - 0.5) * 0.020 + (value(512, 1, 9) - 0.5) * 0.016
pos = (yy - edge) * COURSES
k = np.floor(pos)
t = pos - k                                      # 0 just under the ends of the course above, 1 at this course's own ends
# each course is shifted along so that no bundle lines up with the one below
bundle = np.zeros_like(t)
for i in range(COURSES):
    m = (k.astype(int) % COURSES) == i
    bundle[m] = value(13, 1, 40 + i)[m]
swell = np.abs(np.sin(np.pi * (xx * 13 + (k % COURSES) * 0.37)))      # the bundles are round
h = t ** 1.5 * 1.0 + 0.10 * swell + 0.05 * bundle                      # thick at the ends, thin at the head
shadow = np.exp(-t / 0.085) * 0.62 + np.exp(-t / 0.30) * 0.20          # what the ends above throw on it
ends = np.clip((t - 0.93) / 0.07, 0, 1)                                # the cut faces themselves

# --- the winters -------------------------------------------------------------
weather = 1 / (1 + np.exp(-(std(fbm(3, 3, 5, 60)) + (t - 0.45) * 1.7) * 1.6))        # greyer toward the ends
runs = np.clip(std(fbm(22, 2, 4, 70)) - 0.55, 0, 2) / 2                # water ran here
gold, grey = np.array([0.735, 0.640, 0.480]), np.array([0.655, 0.630, 0.580])
base = gold + (grey - gold) * weather[..., None]
v = 1 + 0.155 * straw + 0.05 * (bundle - 0.5) * 2
v = v * (1 - shadow) * (1 - 0.26 * runs) * (1 + 0.10 * np.clip(t - 0.55, 0, 1)) * (1 - 0.34 * ends)
c = np.clip(base * v[..., None], 0, 1)
c *= 0.60 / c.mean()
c = np.clip(c, 0, 1)

# --- relief ------------------------------------------------------------------
gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
S = 34.0
gy, gx = np.clip(gy * S, -2.2, 2.2), np.clip(gx * S, -1.2, 1.2)
n = np.stack([nor[..., 0] * 1.05 - gx, nor[..., 1] * 1.05 + gy, np.maximum(nor[..., 2], 0.25)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
r = np.clip(0.94 - 0.05 * runs + 0.02 * straw, 0.8, 1)

save("colour", c)
save("normal", n * 0.5 + 0.5)
save("roughness", r)
print("THATCH mean", c.reshape(-1, 3).mean(0).round(3), "min %.2f max %.2f" % (c.min(), c.max()))
