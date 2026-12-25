"""
dawn.py - the morning beyond the last arch (numpy; run with Blender's own Python).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/dawn.py -- <out.png>

It is night in the castle and it has been night for forty years. Through the arch at the end of the wall-walk it is
morning: a pale gold sky, a low sun in mist, five ridges going away into it. The picture has the shape of the opening
(tools/blender/make_portal.py: 5.36 x 7.66, the head a half circle), clear outside it.
"""
import bpy, sys, os
import numpy as np

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
W, H = 716, 1024                                                                                        # 5.36 : 7.66
rng = np.random.default_rng(40)
x = (np.arange(W) + 0.5) / W
y = 1 - (np.arange(H) + 0.5) / H                                                                        # 0 = the sill, 1 = the crown
X, Y = np.meshgrid(x, y)


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fbm(p, octaves, seed, rough=0.5):
    r = np.random.default_rng(seed)
    out, amp = np.zeros_like(p), 1.0
    for o in range(octaves):
        k = r.uniform(-1, 1, 4096)
        q = p * 2 ** o
        i = np.floor(q).astype(int)
        f = q - i
        f = f * f * (3 - 2 * f)
        out += amp * (k[i % 4096] * (1 - f) + k[(i + 1) % 4096] * f)
        amp *= rough
    return out


C = lambda r, g, b: np.array([r, g, b], float) / 255
SUN = (0.56, 0.475)
img = mix(np.broadcast_to(C(255, 236, 198), (H, W, 3)), np.broadcast_to(C(186, 192, 200), (H, W, 3)), smooth(0.48, 1.0, Y))
img = mix(img, np.broadcast_to(C(250, 206, 164), (H, W, 3)), 0.55 * np.exp(-((Y - 0.62) / 0.13) ** 2))
# long thin clouds, lit from below
for k in range(9):
    cy = 0.60 + 0.045 * k + rng.uniform(-0.01, 0.01)
    line = cy + 0.012 * fbm(X * 3 + k * 7, 3, 100 + k)
    thick = (0.006 + 0.0035 * k) * (0.7 + 0.6 * fbm(X * 2.2 + 31 * k, 4, 200 + k))
    c = np.exp(-((Y - line) / np.maximum(thick, 0.002)) ** 2) * smooth(-0.35, 0.7, fbm(X * 1.6 + 13 * k, 4, 300 + k))
    img = mix(img, np.broadcast_to(C(255, 244, 222) if k % 2 else C(226, 190, 156), (H, W, 3)), 0.5 * c)
d = np.hypot((X - SUN[0]) * W / H, Y - SUN[1])
img = img + np.exp(-(d / 0.055) ** 2)[..., None] * C(255, 250, 235) * 0.7 + np.exp(-d / 0.17)[..., None] * C(255, 226, 176) * 0.42
# the ridges, far to near: each darker and warmer than the one behind it, mist in the valley between
HAZE = C(255, 230, 188)
for k in range(5):
    t = k / 4
    base = 0.445 - 0.095 * k
    amp = 0.020 + 0.016 * k
    r = base + amp * fbm(X * (2.6 - 0.25 * k) + 17 * k, 6, 400 + k, 0.48)
    if k >= 2:                                                                                          # trees on the near ones
        r = r + (0.004 + 0.0045 * (k - 2)) * np.abs(fbm(X * (60 - 12 * (k - 2)) + 5 * k, 3, 500 + k, 0.6))
    if k == 1:                                                                                          # a village church far off
        foot = r[0, int(0.30 * W)]
        dx = np.abs(X - 0.30)
        r = np.maximum(r, np.where(dx < 0.0042, foot + 0.020, 0))
        r = np.maximum(r, np.where(dx < 0.0052, foot + 0.034 - dx * 3.0, 0))
        r = np.maximum(r, np.where((X > 0.303) & (X < 0.321), foot + 0.010 - np.abs(X - 0.312) * 0.55 + 0.004, 0))
    inside = smooth(-0.0012, 0.0012, r - Y)
    body = mix(np.broadcast_to(HAZE, (H, W, 3)), np.broadcast_to(C(98, 84, 76), (H, W, 3)), np.full((H, W), 0.18 + 0.60 * t))
    fog = np.exp(-np.clip(r - Y, 0, 1) / (0.05 + 0.02 * k)) * 0 + smooth(0.0, 0.10 + 0.03 * k, r - Y) * (0.75 - 0.25 * t)
    body = mix(body, np.broadcast_to(HAZE, (H, W, 3)), fog)
    img = mix(img, body, inside)
# the sun's shafts, and everything a little too bright to look at
a = np.arctan2(Y - SUN[1], (X - SUN[0]) * W / H)
img = img + (np.exp(-d / 0.42) * 0.10 * np.clip(fbm(a * 5 + 40, 3, 900), 0, 2))[..., None] * C(255, 232, 190)
img = mix(img, np.broadcast_to(C(255, 246, 226), (H, W, 3)), 0.20 * np.exp(-d / 0.30))
g = rng.normal(0, 0.006, (H, W))[..., None]
img = np.clip(img + g, 0, 1)
# the opening's shape
u, v = (X - 0.5) * 5.36, Y * 7.66
r = 2.68
edge = np.where(v > 4.98, r - np.hypot(u, v - 4.98), r - np.abs(u))
alpha = np.clip(edge / 0.02, 0, 1)
out = np.dstack([img, alpha])[::-1].astype(np.float32)
im = bpy.data.images.new("dawn", W, H, alpha=True)
im.colorspace_settings.name = "sRGB"
im.alpha_mode = "STRAIGHT"
im.pixels.foreach_set(out.ravel())
im.filepath_raw = OUT
im.file_format = "PNG"
im.save()
print("DONE", OUT)
