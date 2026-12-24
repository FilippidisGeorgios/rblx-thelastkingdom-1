# Blender headless:  blender -b --factory-startup --python-exit-code 1 -P tools/sky/night_sky.py -- <out folder> <size> <moonX> <moonY> <moonZ> [face,face...]
# (each face takes about eight seconds at 1024: run one Blender per face and they finish together)
# Paints the night over the Forgotten Lands as the six pictures of a Roblox Sky: deep blue air, stars, a veil of high
# cloud, and a moon standing exactly where the place's directional light comes from (Lighting:GetSunDirection() of the
# "ForgottenMoon" preset in configs/Look.luau), so that every shadow in the castle points away from the moon you see.
# Only numpy inside Blender's own Python is used (no other Python is on the machine).
#
# THE SIX FACES, measured in Studio with labelled pictures (2026-12-24), seen from inside, u to the right, v down:
#   Ft looks to -Z, Bk to +Z, Lf to +X, Rt to -X; Up: the picture's top edge is +X, its left edge +Z. Dn is never seen.
import bpy, numpy as np, sys, os, math

argv = sys.argv[sys.argv.index('--') + 1:]
out, N = argv[0], int(argv[1])
moon = np.array([float(a) for a in argv[2:5]], np.float64)
moon /= np.linalg.norm(moon)
wanted = argv[5].split(',') if len(argv) > 5 else ['ft', 'bk', 'lf', 'rt', 'up']
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(40)  # forty years

t = (np.arange(N) + 0.5) / N * 2 - 1
U, V = np.meshgrid(t, t)  # V grows downward
one = np.ones_like(U)
FACES = {
    'ft': (U, -V, -one), 'bk': (-U, -V, one), 'lf': (one, -V, U), 'rt': (-one, -V, -U), 'up': (-V, one, -U),
}

# --- smooth 3D value noise -------------------------------------------------------------------------------------------
G = 64
lattice = rng.random((G, G, G)).astype(np.float32)
def noise(x, y, z):
    xi, yi, zi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64), np.floor(z).astype(np.int64)
    f = lambda a: a * a * a * (a * (a * 6 - 15) + 10)
    fx, fy, fz = f(x - xi), f(y - yi), f(z - zi)
    g = lambda a, b, c: lattice[a % G, b % G, c % G]
    l = lambda a, b, k: a + (b - a) * k
    return l(l(l(g(xi, yi, zi), g(xi + 1, yi, zi), fx), l(g(xi, yi + 1, zi), g(xi + 1, yi + 1, zi), fx), fy),
             l(l(g(xi, yi, zi + 1), g(xi + 1, yi, zi + 1), fx), l(g(xi, yi + 1, zi + 1), g(xi + 1, yi + 1, zi + 1), fx), fy), fz)
def fbm(x, y, z, octaves, gain=0.5):
    s, a, n = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + a * noise(x + 17.3 * o, y - 9.1 * o, z + 4.7 * o); n += a
        a *= gain; x, y, z = x * 2.03, y * 2.03, z * 2.03
    return s / n
def smooth(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k)

# --- stars: directions, brightness, colour ---------------------------------------------------------------------------
COUNT = 5200
sd = rng.normal(size=(COUNT, 3)); sd /= np.linalg.norm(sd, axis=1, keepdims=True)
sm = (rng.random(COUNT) ** 11) * 0.9 + 0.03       # few bright ones, many faint
sc = np.stack([0.86 + 0.14 * rng.random(COUNT), 0.90 + 0.06 * rng.random(COUNT), np.full(COUNT, 1.0)], 1)
warm = rng.random(COUNT) < 0.16; sc[warm] = [1.0, 0.88, 0.72]

# the moon's own frame, for its face
mz = moon; mx = np.cross([0, 1, 0], mz); mx /= np.linalg.norm(mx); my = np.cross(mz, mx)
R = math.radians(1.75)

# a true cube map needs neighbours: stars are splatted per face by angle, so none is cut at a seam
for name, (x, y, z) in FACES.items():
    if name not in wanted: continue
    n = np.sqrt(x * x + y * y + z * z); dx, dy, dz = x / n, y / n, z / n
    cosm = dx * moon[0] + dy * moon[1] + dz * moon[2]
    ang = np.arccos(np.clip(cosm, -1, 1))
    up = np.clip(dy, 0, 1)
    # the air: deepest overhead, paler and greyer to the horizon, a wide cold glow round the moon
    zen, hor = np.array([0.0040, 0.0068, 0.0155]), np.array([0.0170, 0.0225, 0.0345])
    k = np.exp(-up * 3.6)[..., None]
    air = zen + (hor - zen) * k
    air = air + np.array([0.030, 0.042, 0.066]) * (np.exp(-ang / 0.42) * 0.75)[..., None]
    air = air + np.array([0.20, 0.24, 0.31]) * (np.exp(-ang / 0.055) * 0.55)[..., None]
    # stars
    star = np.zeros((N, N, 3), np.float64)
    f = np.array([x[N // 2, N // 2], y[N // 2, N // 2], z[N // 2, N // 2]]); f = np.round(f)
    for i in range(COUNT):
        d = sd[i]; c = d @ f
        if c < 0.5: continue
        p = d / c  # on the face's plane
        if name == 'ft': u, v = p[0], -p[1]
        elif name == 'bk': u, v = -p[0], -p[1]
        elif name == 'lf': u, v = p[2], -p[1]
        elif name == 'rt': u, v = -p[2], -p[1]
        else: u, v = -p[2], -p[0]
        px, py = (u + 1) / 2 * N - 0.5, (v + 1) / 2 * N - 0.5
        if not (-3 < px < N + 2 and -3 < py < N + 2): continue
        r = max(0.48, 0.50 * N / 1024) * (1 + 0.45 * sm[i])
        x0, x1, y0, y1 = max(0, int(px) - 4), min(N, int(px) + 6), max(0, int(py) - 4), min(N, int(py) + 6)
        gx, gy = np.meshgrid(np.arange(x0, x1) - px, np.arange(y0, y1) - py)
        star[y0:y1, x0:x1] += (np.exp(-(gx * gx + gy * gy) / (2 * r * r)) * sm[i] * 0.95)[..., None] * sc[i]
    star *= smooth(0.02, 0.35, up)[..., None]              # lost in the haze low down
    star *= (1 - 0.92 * np.exp(-ang / 0.20))[..., None]    # and in the moon's glow
    # a faint river of far stars across the sky
    ax = np.array([0.55, 0.35, 0.76]); ax /= np.linalg.norm(ax)
    band = np.exp(-((dx * ax[0] + dy * ax[1] + dz * ax[2]) / 0.16) ** 2)
    dust = fbm(dx * 5 + 9, dy * 5 + 9, dz * 5 + 9, 6, 0.6)
    air = air + np.array([0.0060, 0.0072, 0.0105]) * (band * smooth(0.36, 0.72, dust) * smooth(0.05, 0.4, up))[..., None]
    # high cloud: flat layers seen in perspective, so they thin out and crowd together toward the horizon
    h = np.maximum(dy, 0) + 0.10
    cx, cz = dx / h, dz / h
    wx = fbm(cx * 0.55 + 3, cz * 0.55 + 7, one * 0.3, 4); wz = fbm(cx * 0.55 + 31, cz * 0.55 + 11, one * 1.3, 4)
    d1 = fbm(cx * 0.70 + wx * 1.05 + 5, cz * 1.25 + wz * 1.05 + 2, one * 2.1, 7, 0.55)
    dens = smooth(0.50, 0.76, d1) * smooth(0.0, 0.10, dy)
    through = np.exp(-dens * 2.6)
    edge = through * (1 - through) * 4                     # silver where a cloud is thin
    glow = np.exp(-ang / 0.26) * 0.30 + np.exp(-ang / 0.95) * 0.055
    cloud = np.array([0.0105, 0.0130, 0.0190])[None, None] * (1 + 0.8 * (d1 - 0.5))[..., None] + np.array([0.72, 0.82, 1.0])[None, None] * (edge * glow)[..., None]
    # the moon: a cold disc with its seas, a soft limb, behind the veil
    px = (dx * mx[0] + dy * mx[1] + dz * mx[2]) / R; py = (dx * my[0] + dy * my[1] + dz * my[2]) / R
    rr = np.sqrt(px * px + py * py)
    disc = (1 - smooth(0.965, 1.02, rr)) * (cosm > 0)
    seas = fbm(px * 1.5 + 20, py * 1.5 + 20, one * 5.5, 5)
    craters = fbm(px * 6 + 40, py * 6 + 40, one * 8.5, 4)
    face = (0.98 - 0.42 * smooth(0.47, 0.66, seas) - 0.14 * (craters - 0.5)) * (1 - 0.25 * np.clip(rr, 0, 1) ** 3)
    moonrgb = np.array([0.66, 0.68, 0.72])[None, None] * face[..., None]
    sky = air + star
    sky = sky * (1 - disc[..., None]) + moonrgb * disc[..., None]
    rgb = sky * through[..., None] + cloud * (1 - through[..., None])
    # to sRGB with half a step of grain, so the dark gradients do not band
    rgb = np.clip(rgb, 0, 1)
    s = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * rgb ** (1 / 2.4) - 0.055)
    s = s + (rng.random((N, N, 1)) + rng.random((N, N, 1)) - 1) / 255 * 0.9
    a = np.ones((N, N, 4), np.float32); a[..., :3] = np.clip(s, 0, 1)
    im = bpy.data.images.new(name, N, N, alpha=False); im.colorspace_settings.name = 'Non-Color'
    im.pixels.foreach_set(a[::-1].ravel()); im.filepath_raw = os.path.join(out, 'night_' + name + '.png'); im.file_format = 'PNG'; im.save()
    print('face', name, 'mean', a[..., :3].mean().round(4), 'max', a[..., :3].max())
# the floor of the box: the horizon's colour, never seen
a = np.ones((64, 64, 4), np.float32); a[..., :3] = [0.09, 0.105, 0.135]
im = bpy.data.images.new('dn', 64, 64, alpha=False); im.colorspace_settings.name = 'Non-Color'
im.pixels.foreach_set(a.ravel()); im.filepath_raw = os.path.join(out, 'night_dn.png'); im.file_format = 'PNG'; im.save()
