"""
cloth.py - what the dead are dressed in, as tiles (Blender's Python for its numpy; nothing is rendered).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/cloth.py

Takes a woven cloth from Poly Haven (CC0: rough_linen, caban) and ages it: soft creases pressed into the relief, damp
stains with a darker edge, grime in the creases, patches worn pale where the threads show. The mean stays light and
without a hue of its own, because a part's Color multiplies the picture in Roblox. 1024 px, no seam, OpenGL normals.
Out: assets/Materials/old_linen and assets/Materials/old_wool / colour, normal, roughness (tools/ApplyMaterials:
TLK_OldLinen, TLK_OldWool).
"""
import bpy, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MAT = os.path.abspath(os.path.join(HERE, "..", "..", "assets", "Materials"))
N = 1024
yy, xx = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")


def load(folder, name, repeat):
    im = bpy.data.images.load(os.path.join(MAT, folder, name))
    im.colorspace_settings.name = "Non-Color"
    if tuple(im.size) != (N, N):                                  # some of its pictures are a row or two off square
        im.scale(N, N)
    w, h = im.size
    px = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(px)
    a = px.reshape(h, w, 4)[::-1, :, :3]
    # each source pixel is a mean of repeat x repeat, then the picture is laid that many times
    s = a.reshape(N // repeat, repeat, N // repeat, repeat, 3).mean((1, 3))
    return np.tile(s, (repeat, repeat, 1))


def value(cx, cy, seed):
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = xx * cx, yy * cy
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a, b = g[yi % cy, xi % cx], g[yi % cy, (xi + 1) % cx]
    c, d = g[(yi + 1) % cy, xi % cx], g[(yi + 1) % cy, (xi + 1) % cx]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def fbm(cx, cy, octaves, seed):
    s, t, a = 0, 0, 1.0
    for o in range(octaves):
        s, t, a = s + a * value(cx * 2 ** o, cy * 2 ** o, seed + o), t + a, a * 0.5
    return s / t


def save(folder, name, rgb):
    os.makedirs(os.path.join(MAT, folder), exist_ok=True)
    img = bpy.data.images.new(folder + name, N, N, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = rgb if rgb.ndim == 3 else rgb[..., None]
    img.pixels.foreach_set(px[::-1].ravel())
    img.filepath_raw = os.path.join(MAT, folder, name + ".png")
    img.file_format = "PNG"
    img.save()


def age(src, out, mean, stains, worn, crease, weave, seed):
    col, nor = load(src, "Diffuse_1k.jpg", 2), load(src, "nor_gl_1k.jpg", 2) * 2 - 1
    luma = col @ np.array([0.3, 0.59, 0.11])
    detail = (luma / luma.mean() - 1) * weave
    # creases: soft ones, lying mostly down the cloth, no line sharper than a thumb
    std = lambda q: (q - q.mean()) / q.std()
    w = fbm(2, 2, 3, seed) - 0.5
    h = std(fbm(9, 3, 3, seed + 10) + 0.5 * w) + 0.8 * std(-np.abs(std(fbm(7, 4, 2, seed + 20))) ** 1.6) + 0.5 * std(fbm(3, 8, 3, seed + 25))
    h = std(h)
    low = np.clip(-h, 0, 2) / 2
    # A part with no picture of its own is papered from six sides, and the paper changes at an edge: what is broad has to
    # be faint, or a stain ends in a straight cut there. What is small may be strong.
    # stains: broad and soft, their edge only a little darker; grime in the creases; pale where it rubs
    s = std(fbm(3, 3, 5, seed + 30))
    patch = 1 / (1 + np.exp(-(s - 0.95) * 4.5))
    edge = np.exp(-((s - 0.80) / 0.10) ** 2) * 0.45
    grime = np.clip(std(fbm(16, 13, 5, seed + 40)) * 0.45 + 0.3, 0, 1)
    pale = np.clip(std(fbm(5, 6, 5, seed + 50)) - 0.7, 0, 1) * np.clip(h, 0, 1)
    v = mean * (1 + detail) * (1 - stains * (0.30 * patch + 0.12 * edge + 0.22 * grime + 0.20 * low)) * (1 + worn * pale)
    tint = np.array([1.0, 0.975, 0.935]) + (np.array([1.0, 0.94, 0.86]) - 1.0) * (0.5 * patch + 0.4 * edge)[..., None]
    c = np.clip(v[..., None] * tint, 0, 1)
    gy, gx = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / 2, (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / 2
    n = np.stack([nor[..., 0] * 0.9 - gx * crease, nor[..., 1] * 0.9 + gy * crease, np.maximum(nor[..., 2], 0.2)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    r = np.clip(0.93 - 0.10 * patch + 0.05 * grime, 0, 1)                     # dry: a sheen made it look like wet bark
    save(out, "colour", c)
    save(out, "normal", n * 0.5 + 0.5)
    save(out, "roughness", r)
    print("CLOTH", out, "mean %.2f min %.2f max %.2f" % (c.mean(), c.min(), c.max()))


age("rough_linen", "old_linen", 0.82, 0.42, 0.12, 7.0, 2.3, 11)
age("caban", "old_wool", 0.82, 0.26, 0.08, 5.0, 1.9, 71)
