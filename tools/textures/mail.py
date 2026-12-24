# Blender headless:  blender -b --factory-startup --python-exit-code 1 -P tools/textures/mail.py -- <out folder> [size]
# Paints riveted mail (the rings of a hauberk) as four maps that tile: colour, normal (OpenGL), roughness, metalness.
# Every ring goes through four others: each row of rings leans the other way from the row above it, which is what gives
# worn mail its slanting rows. A ring is a torus of round wire, flattened a little where it was riveted.
# Only numpy inside Blender's own Python is used (no other Python is on the machine).
import bpy, numpy as np, sys, os

argv = sys.argv[sys.argv.index('--') + 1:]
out, N = os.path.abspath(argv[0]), int(argv[1]) if len(argv) > 1 else 1024
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(1300)

COLS, ROWS = 8, 12          # rings across, rows down (even: every second row leans the other way and sits half a ring over)
CELL = N / COLS             # one ring's width on the tile, pixels
RISE = N / ROWS             # one row's height
OUTER, WIRE = 0.62, 0.115   # the ring's middle radius and the wire's radius, in ring widths
LEAN = 0.62                 # how far a ring leans: its one side is this much higher than the other

ys, xs = np.mgrid[0:N, 0:N].astype(np.float32) + 0.5
height = np.full((N, N), -1.0, np.float32)
ring = np.zeros((N, N), np.float32)      # a number of its own for each ring (wear, colour)
along = np.zeros((N, N), np.float32)     # the angle round the ring, for the rivet
for r in range(-1, ROWS + 1):
    row = r % ROWS
    way = 1 if row % 2 == 0 else -1
    for c in range(-1, COLS + 1):
        cx = (c + (0.5 if row % 2 else 0.0) + 0.25) * CELL
        cy = (r + 0.5) * RISE
        col = c % COLS
        seed = (row * 31 + col * 17) % 97 / 97.0
        x0, x1 = int(max(0, cx - CELL)), int(min(N, cx + CELL))
        y0, y1 = int(max(0, cy - CELL)), int(min(N, cy + CELL))
        if x0 >= x1 or y0 >= y1:
            continue
        dx = (xs[y0:y1, x0:x1] - cx) / CELL
        dy = (ys[y0:y1, x0:x1] - cy) / CELL
        d = np.sqrt(dx * dx + (dy * 1.06) ** 2)
        off = d - OUTER
        inside = np.abs(off) < WIRE
        z = np.sqrt(np.maximum(WIRE * WIRE - off * off, 0.0)) * 0.85
        # it leans: up on one side, down on the other, so it passes over its neighbour there and under it here
        z = z + way * LEAN * dx * 0.5 + 0.02 * dy
        ang = np.arctan2(dy, dx)
        # the rivet: a small flat swelling of the wire at the ring's foot
        rivet = np.exp(-(((ang - 1.35 - seed * 0.4) * 5.5) ** 2)) * np.exp(-((off / (WIRE * 0.55)) ** 2)) * 0.045
        z = np.where(inside, z + rivet, -1.0)
        cur = height[y0:y1, x0:x1]
        over = z > cur
        cur[over] = z[over]
        ring[y0:y1, x0:x1][over] = seed
        along[y0:y1, x0:x1][over] = ang[over]

hole = height < -0.9
lo, hi = np.percentile(height[~hole], [1, 99.5])
h = np.clip((height - lo) / (hi - lo), 0, 1)
h[hole] = -0.25

# normal from the height (OpenGL: green is up)
k = CELL * 0.30 * (hi - lo)
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
nz = np.ones_like(gx) * 1.0
ln = np.sqrt(gx * gx + gy * gy + nz * nz)
normal = np.stack([-gx / ln, gy / ln, nz / ln], -1) * 0.5 + 0.5
normal[hole] = (0.5, 0.5, 1.0)

def smooth(a, n):
    for _ in range(n):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a

# how deep a place lies among its neighbours: the shade between the rings
deep = np.clip(smooth(h, 26) - h, 0, 1)
g = rng.random((N // 8, N // 8)).astype(np.float32)
grain = smooth(np.kron(g, np.ones((8, 8), np.float32)), 12)
grain = (grain - grain.min()) / (grain.max() - grain.min())
wear = np.clip(h, 0, 1) ** 2.2

steel = np.array([0.66, 0.66, 0.68])
rust = np.array([0.40, 0.30, 0.24])
tone = 0.70 + 0.30 * wear + (ring - 0.5) * 0.10
spots = np.clip((grain - 0.60) * 4.0, 0, 1) * (1 - wear) * 0.55
colour = steel[None, None] * tone[..., None] * (1 - spots[..., None]) + rust[None, None] * tone[..., None] * spots[..., None]
colour *= (1 - 0.62 * np.clip(deep * 2.4, 0, 1))[..., None]
colour[hole] = (0.045, 0.042, 0.040)
rough = np.clip(0.62 - 0.30 * wear + 0.16 * (grain - 0.5) + 0.35 * spots, 0.2, 0.95)
rough[hole] = 0.95
metal = np.where(hole, 0.0, 1.0)

def save(name, a, data):
    if a.ndim == 2:
        a = np.stack([a, a, a], -1)
    img = bpy.data.images.new(name, N, N, alpha=False, float_buffer=False)
    img.colorspace_settings.name = 'Non-Color' if data else 'sRGB'
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = np.clip(a, 0, 1)
    img.pixels.foreach_set(px[::-1].ravel())
    img.filepath_raw = os.path.join(out, name + '.png')
    img.file_format = 'PNG'
    img.save()

save('colour', colour, False)
save('normal', normal, True)
save('roughness', rough, True)
save('metalness', metal, True)
print('MAIL', N, 'rings', COLS * ROWS, 'holes %.1f%%' % (hole.mean() * 100))
