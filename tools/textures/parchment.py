"""
parchment.py - what the scribe writes on, as a tile (Blender's Python for its numpy; nothing is rendered).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/parchment.py

Skin scraped thin, not paper and not stone: nearly flat, a cloud of darker and lighter places the size of a hand, faint
threads of vein, the pores of the hair side in patches, a few brown spots. The mean stays light and almost without a hue,
because a part's Color multiplies the picture in Roblox. 1024 px, no seam, OpenGL normals.
Out: assets/Materials/parchment / colour, normal, roughness (tools/ApplyMaterials: TLK_Parchment, a variant of Plaster).
"""
import bpy, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "assets", "Materials", "parchment"))
N = 1024
yy, xx = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")


def value(cx, cy, seed, x=None, y=None):
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = (xx if x is None else x) * cx, (yy if y is None else y) * cy
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a, b = g[yi % cy, xi % cx], g[yi % cy, (xi + 1) % cx]
    c, d = g[(yi + 1) % cy, xi % cx], g[(yi + 1) % cy, (xi + 1) % cx]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def fbm(cx, cy, octaves, seed, x=None, y=None):
    s, t, a = 0, 0, 1.0
    for o in range(octaves):
        s, t, a = s + a * value(cx * 2 ** o, cy * 2 ** o, seed + o, x, y), t + a, a * 0.5
    return s / t


std = lambda q: (q - q.mean()) / q.std()


def save(name, rgb):
    os.makedirs(OUT, exist_ok=True)
    img = bpy.data.images.new(name, N, N, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = rgb if rgb.ndim == 3 else rgb[..., None]
    img.pixels.foreach_set(px[::-1].ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()


# what is broad stays faint: a part without a picture of its own is papered from six sides (see cloth.py)
cloud = std(fbm(3, 3, 5, 5))
warp = 0.05 * (fbm(4, 4, 3, 40) - 0.5), 0.05 * (fbm(4, 4, 3, 50) - 0.5)
v = fbm(5, 4, 3, 60, xx + warp[0], yy + warp[1]) - 0.5
vein = np.exp(-(v / 0.006) ** 2) * np.clip(std(fbm(4, 4, 2, 70)) * 0.6, 0, 1)
fibre = std(fbm(90, 14, 3, 80)) * 0.5 + std(fbm(16, 80, 3, 85)) * 0.5
g = np.random.default_rng(9)
pores = np.zeros((N, N))
for x, y in g.integers(0, N, (5200, 2)):
    pores[y, x] = 1
    pores[y, (x + 1) % N] = pores[(y + 1) % N, x] = 0.5
pores *= np.clip(std(fbm(3, 4, 3, 90)) - 0.2, 0, 1)
spots = np.clip((std(fbm(22, 22, 2, 100)) - 2.35) * 2.2, 0, 1)
light = 0.86 * (1 + 0.035 * cloud + 0.018 * fibre - 0.10 * vein - 0.16 * pores - 0.22 * spots)
warm = np.clip(0.5 - 0.35 * cloud, 0, 1) * 0.5 + 0.5 * spots + 0.3 * vein
tint = np.array([1.0, 0.985, 0.955]) + (np.array([1.0, 0.93, 0.80]) - np.array([1.0, 0.985, 0.955])) * np.clip(warm, 0, 1)[..., None]
c = np.clip(light[..., None] * tint, 0, 1)
h = std(fbm(6, 6, 4, 110)) * 1.6 + 0.10 * fibre - 0.5 * vein - 0.35 * pores       # it cockles a little, no more
gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
n = np.stack([-gx * 1.5, gy * 1.5, np.ones((N, N))], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
save("colour", c)
save("normal", n * 0.5 + 0.5)
save("roughness", np.clip(0.88 + 0.03 * cloud - 0.05 * vein, 0, 1))
print("PARCHMENT mean %.2f min %.2f max %.2f" % (c.mean(), c.min(), c.max()))
