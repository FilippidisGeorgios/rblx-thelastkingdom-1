"""
iron.py - old forged iron, as a tile (Blender's Python for its numpy; nothing is rendered).

  blender -b --factory-startup --python-exit-code 1 -P tools/textures/iron.py -- [<out_dir>]

Four pictures, 1024 px, that repeat without a seam: hammer marks laid one on another, fine scratches, pits, and rust that
has settled in the low places (brown, not orange, and never metal). Worn by the soldiers of the dead and by the iron of
the players' weapons (tools/ApplyMaterials: the variant TLK_OldIron). OpenGL normals, which Roblox reads.
"""
import bpy, os, sys
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(argv[0]) if argv else os.path.join(HERE, "..", "..", "assets", "Materials", "old_iron")
OUT = os.path.abspath(OUT)
os.makedirs(OUT, exist_ok=True)
N = 1024
rng = np.random.default_rng(1383)
yy, xx = np.meshgrid(np.arange(N) / N, np.arange(N) / N, indexing="ij")


def value(cells, seed):
    """Smooth noise that wraps at the tile's edge."""
    g = np.random.default_rng(seed).random((cells, cells))
    x, y = xx * cells, yy * cells
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a, b = g[yi % cells, xi % cells], g[yi % cells, (xi + 1) % cells]
    c, d = g[(yi + 1) % cells, xi % cells], g[(yi + 1) % cells, (xi + 1) % cells]
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def fbm(cells, octaves, seed):
    s, t, a = 0, 0, 1.0
    for o in range(octaves):
        s, t, a = s + a * value(cells * 2 ** o, seed + o), t + a, a * 0.5
    return s / t


# hammer marks: each blow a shallow dish, the later one over the earlier
h = np.zeros((N, N))
for k in range(520):
    cx, cy, r = rng.random(), rng.random(), rng.uniform(0.030, 0.062)
    dx, dy = (xx - cx + 0.5) % 1 - 0.5, (yy - cy + 0.5) % 1 - 0.5
    d = np.sqrt(dx * dx + dy * dy) / r
    m = np.clip(1 - d, 0, 1)
    m = m * m * (3 - 2 * m)
    h = h * (1 - 0.7 * m) + m * rng.uniform(-1.0, -0.25) * 0.7
h = (h - h.mean()) / h.std()
cloud, fine, grit = fbm(4, 5, 10), fbm(24, 4, 20), fbm(96, 3, 30)
# scratches: long thin lines, most of them one way
scr = np.zeros((N, N))
for k in range(260):
    cx, cy, L = rng.random(), rng.random(), rng.uniform(0.04, 0.22)
    a = rng.normal(0.5, 0.35) if rng.random() < 0.7 else rng.uniform(0, np.pi)
    dx, dy = (xx - cx + 0.5) % 1 - 0.5, (yy - cy + 0.5) % 1 - 0.5
    along, across = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
    scr = np.maximum(scr, np.clip(1 - np.abs(across) * N / rng.uniform(0.7, 1.6), 0, 1) * np.clip((L / 2 - np.abs(along)) * 60, 0, 1) * rng.uniform(0.3, 1))
pits = np.clip((grit - 0.68) * 7, 0, 1) * np.clip((cloud - 0.42) * 6, 0, 1)
rust = np.clip((cloud * 0.62 + fine * 0.38 - 0.560 - 0.022 * h) * 6, 0, 1)
rust = np.clip(rust + pits * 0.7, 0, 1)

height = 1.5 * h + 0.35 * (fine - 0.5) - 1.1 * pits - 0.35 * scr + rust * (grit - 0.5) * 1.8
gy, gx = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2, (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
K = 2.6
nrm = np.stack([-gx * K, gy * K, np.ones_like(gx)], -1)       # rows run down the picture: +Y of the normal is up
nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)

steel = np.array([122, 122, 125]) / 255
dark = np.array([74, 74, 78]) / 255
bright = np.array([176, 177, 180]) / 255
brown, deep = np.array([92, 66, 50]) / 255, np.array([54, 40, 33]) / 255
lerp = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[..., None]
col = lerp(np.broadcast_to(steel, (N, N, 3)), dark, (0.62 - cloud) * 1.6 + np.clip(-h, 0, 2) * 0.22)
col = lerp(col, bright, scr * 0.55 + np.clip(h - 0.9, 0, 1) * 0.25)
col = lerp(col, lerp(np.broadcast_to(brown, (N, N, 3)), deep, (grit - 0.35) * 2), rust * 0.92)
col = np.clip(col * (0.94 + 0.12 * fine)[..., None], 0, 1)
rough = np.clip(0.36 + 0.20 * fine + 0.10 * (cloud - 0.5) - 0.06 * scr + rust * 0.42, 0.2, 0.96)
metal = np.clip(1 - rust * 1.15, 0, 1)
metal = np.where(metal > 0.5, 1.0, metal * 0.6)


def save(name, rgb):
    img = bpy.data.images.new(name, N, N, alpha=False)
    img.colorspace_settings.name = "Non-Color"                      # the numbers go out as they are
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = rgb if rgb.ndim == 3 else rgb[..., None]
    img.pixels.foreach_set(px[::-1].ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()


save("colour", col)
save("normal", nrm * 0.5 + 0.5)
save("roughness", rough)
save("metalness", metal)
print("IRON rust share %.2f" % float((rust > 0.5).mean()), OUT)
