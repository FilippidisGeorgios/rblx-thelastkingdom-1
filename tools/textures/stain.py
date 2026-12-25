"""
stain.py - old dried stains for a stone floor and wall (numpy; run with Blender's own Python).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/stain.py -- <out_dir>

What the Catacombs had were plain dark-red rectangles lying on the sand. These are pictures with nothing round them:

  stain_pool.png    something that stood in a hollow and dried from its edge inward: a dark rim, a paler middle, a few drops
  stain_drag.png    something heavy pulled along: thin streaks that break up and give out (along the picture's height)
  stain_smear.png   a hand's width down a wall: thick at the top, five runs, dry below

Brown, almost black: years old. Nothing here is fresh, and nothing is bright.
"""
import bpy, sys, os
import numpy as np

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
os.makedirs(OUT, exist_ok=True)


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(X, Y, seed, octaves=5, rough=0.55):
    """value noise in two directions"""
    r = np.random.default_rng(seed)
    out, amp, total = np.zeros_like(X), 1.0, 0.0
    for o in range(octaves):
        g = r.uniform(-1, 1, (257, 257))
        x, y = X * 2 ** o, Y * 2 ** o
        i, j = np.floor(x).astype(int), np.floor(y).astype(int)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        i0, i1, j0, j1 = i % 257, (i + 1) % 257, j % 257, (j + 1) % 257
        out += amp * ((g[j0, i0] * (1 - u) + g[j0, i1] * u) * (1 - v) + (g[j1, i0] * (1 - u) + g[j1, i1] * u) * v)
        total += amp
        amp *= rough
    return out / total


def grid(w, h):
    return np.meshgrid((np.arange(w) + 0.5) / w * 2 - 1, (np.arange(h) + 0.5) / h * 2 - 1)


DARK, PALE = np.array([30, 17, 13], float) / 255, np.array([74, 42, 30], float) / 255


def save(name, alpha, tone):
    """tone 0 = the dark of the rim, 1 = the pale of what dried thin"""
    h, w = alpha.shape
    px = np.zeros((h, w, 4), np.float32)
    px[..., :3] = DARK * (1 - tone[..., None]) + PALE * tone[..., None]
    px[..., 3] = np.clip(alpha, 0, 1)
    px = px[::-1]                                                                      # Blender's rows go up
    im = bpy.data.images.new(name, w, h, alpha=True)
    im.pixels.foreach_set(px.ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png")
    im.file_format = "PNG"
    im.save()
    print("SAVED", im.filepath_raw, "covers %.0f%%" % (100 * (alpha > 0.1).mean()))


# --- the pool -------------------------------------------------------------------------------------------------------
X, Y = grid(512, 512)
a = np.arctan2(Y, X)
r = np.hypot(X, Y * 1.12)
edge = 0.62 + 0.13 * noise(np.cos(a) * 1.4 + 9, np.sin(a) * 1.4 + 9, 3, 4) + 0.05 * noise(X * 5 + 40, Y * 5 + 40, 4, 3)
d = edge - r                                                                           # inside is positive
body = smooth(0.0, 0.018, d)
rim = np.exp(-((d - 0.035) / 0.035) ** 2)
old = np.exp(-((d - 0.17 - 0.05 * noise(X * 3 + 7, Y * 3 + 7, 5)) / 0.025) ** 2)        # it stood lower for a while
grain = noise(X * 14 + 50, Y * 14 + 50, 6, 4)
thin = smooth(0.05, 0.45, d)
alpha = body * np.clip(0.80 - 0.34 * thin + 0.22 * grain + 0.35 * rim + 0.18 * old, 0, 0.94)
tone = np.clip(0.30 + 0.65 * thin + 0.25 * grain - 0.7 * rim - 0.35 * old, 0, 1)
rng = np.random.default_rng(8)
for _ in range(26):                                                                    # drops thrown round it
    t, q = rng.uniform(0, 2 * np.pi), rng.uniform(0.72, 0.96)
    s = rng.uniform(0.008, 0.030) * (1.25 - q * 0.6)
    cx, cy = np.cos(t) * q, np.sin(t) * q
    ex = np.hypot((X - cx) * np.cos(t) + (Y - cy) * np.sin(t), 1.6 * (-(X - cx) * np.sin(t) + (Y - cy) * np.cos(t)))
    alpha = np.maximum(alpha, 0.85 * smooth(s * 1.15, s * 0.8, ex))
save("stain_pool", alpha, tone)

# --- the drag -------------------------------------------------------------------------------------------------------
X, Y = grid(320, 1024)
along = (Y + 1) / 2
wander = 0.20 * noise(Y * 0.9 + 20, np.zeros_like(Y) + 3, 11, 3)
U = X - wander
streak = noise(U * 5 + 30, Y * 0.8 + 12, 12, 5, 0.6)                                    # broad bands along it
fine = noise(U * 26 + 30, Y * 2.2 + 4, 13, 4)                                           # hairs in them
patch = noise(X * 2.2 + 70, Y * 5.5 + 70, 15, 5, 0.6)                                   # where the ground was high, or low
wide = 0.56 + 0.20 * noise(Y * 3.1 + 8, np.zeros_like(Y) + 9, 14, 4)
ragged = 0.10 * noise(U * 6 + 80, np.zeros_like(Y) + 5, 16, 4)
inside = smooth(wide, wide - 0.34, np.abs(U) + 0.10 * fine)
start = smooth(0.05, 0.12, along + ragged)
dry = 0.05 + 0.85 * along ** 1.3                                                        # it gives out
alpha = inside * start * smooth(dry - 0.40, dry + 0.16, 0.42 + 0.9 * streak + 0.35 * fine + 0.55 * patch) * smooth(1.0, 0.86, along)
save("stain_drag", alpha * np.clip(0.80 + 0.3 * patch, 0.4, 0.9), np.clip(0.40 + 0.5 * fine + 0.3 * along - 0.4 * patch, 0, 1))

# --- the smear ------------------------------------------------------------------------------------------------------
X, Y = grid(384, 512)
top = (Y + 1) / 2                                                                       # 0 = the top
rng = np.random.default_rng(5)
# a hand put flat, and drawn down and a little aside
U = X - 0.34 * (top - 0.15) ** 2 - 0.05 * noise(top * 3 + 5, np.zeros_like(top) + 2, 30, 3)
palm = 0.36 - (np.hypot(U * 0.95, (top - 0.20) * 2.6) + 0.13 * noise(X * 3.4 + 20, top * 7 + 20, 60, 5))
alpha = smooth(0.0, 0.05, palm) * np.clip(0.66 + 0.7 * noise(X * 8 + 60, top * 11 + 60, 61, 5), 0, 0.92)
hairs = noise(U * 22 + 60, top * 1.6 + 60, 62, 4)
bands = noise(U * 6.5 + 60, top * 1.0 + 40, 63, 4)
swipe = smooth(0.34, 0.20, np.abs(U) + 0.06 * hairs) * smooth(0.14, 0.24, top)
dry = np.clip((top - 0.2) / 0.55, 0, 2)
alpha = np.maximum(alpha, swipe * 0.80 * smooth(-0.45 + 0.95 * dry, 0.15 + 0.95 * dry, 0.30 + 0.95 * bands + 0.5 * hairs))
for k in range(4):                                                                      # and what ran down from it
    cx, a0, a1 = [-0.24, -0.05, 0.12, 0.27][k] + rng.uniform(-0.03, 0.03), 0.28, [0.66, 0.93, 0.74, 0.58][k]
    line = cx + 0.012 * noise(top * 9 + k * 9, np.zeros_like(top) + k, 20 + k, 3)
    w = 0.014 + 0.010 * np.exp(-((top - a1 + 0.012) / 0.014) ** 2)
    m = smooth(w + 0.010, w - 0.004, np.abs(X - line)) * smooth(a0, a0 + 0.05, top) * smooth(a1 + 0.012, a1, top)
    alpha = np.maximum(alpha, m * 0.82)
save("stain_smear", alpha, np.clip(0.20 + 0.35 * top + 0.5 * noise(X * 9 + 8, top * 9 + 8, 64, 5), 0, 1))
