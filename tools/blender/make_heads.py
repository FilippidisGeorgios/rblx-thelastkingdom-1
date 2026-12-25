"""
make_heads.py - the faces of the dead, sculpted as fields and baked (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_heads.py -- <out_dir> <gaunt|torn|old|heavy|man|elder> [preview]
  ... -- <out_dir> join     the four dead into heads.glb, the two living into living.glb

The heads they had were unions of small cubes (2026-10-20); from three studs away a face was a flight of steps. Here a
head is a distance field: a skull, a jaw, cheekbones and a brow melted together, the eyes, the cheeks and the mouth cut
out of them, wrinkles and rot laid on as noise. OpenVDB turns the field into a dense mesh, a light mesh is taken from it,
and the colour and the relief of the dense one are baked into two square pictures for the light one.

man, elder (LIVE): the villagers who were cured, the prisoner of the Rows, the scribe of the keep. The same skull with the
flesh still on it: the mouth shut, eyes that look at you, skin the colour of skin, hair and a beard that are combed.

Written in ROBLOX axes (x right, y up, the face looks to -Z), one unit = one stud, for a head of the shambler's size
(0.95 x 1.056 x 1.003 round the Head part's middle). The eyes sit where the bodies' HollowLight sparks are:
(+-0.144, 0.032, -0.404). Out: <name>.glb (Head_<name>__Skin, __Teeth, __Hair), <name>_colour.png, <name>_normal.png.
"""
import bpy, bmesh, sys, os, math, time
import numpy as np
import openvdb
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, KIND = os.path.abspath(argv[0]), argv[1]
if KIND == "join":  # the four finished heads into one file, for one upload
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for file, kinds in (("heads.glb", ("gaunt", "torn", "old", "heavy")), ("living.glb", ("man", "elder"))):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for k in kinds:
            bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, k + ".glb"))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file), export_format="GLB", export_apply=True, export_materials="EXPORT")
        print("JOINED", file, sorted(o.name for o in bpy.data.objects))
    sys.exit(0)
PREVIEW = "preview" in argv
LIVE = KIND in ("man", "elder")
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng({"gaunt": 11, "torn": 22, "old": 33, "heavy": 44, "man": 55, "elder": 66}[KIND])
T0 = time.time()

# ---------------------------------------------------------------------------------------------------------- the field
VOX = 0.0085 if not PREVIEW else 0.013
LO = np.array([-0.62, -0.74, -0.70])
HI = np.array([0.62, 0.66, 0.66])
if KIND == "elder":
    LO = np.array([-0.62, -0.84, -0.70])   # room for the beard
DIM = np.ceil((HI - LO) / VOX).astype(int)
ax = [LO[i] + (np.arange(DIM[i]) + 0.5) * VOX for i in range(3)]
X, Y, Z = np.meshgrid(*[a.astype(np.float32) for a in ax], indexing="ij")
AX = np.abs(X)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def ell(c, r, x=None, tilt=0.0):
    """An ellipsoid (nearly a distance). `tilt` turns it about X (degrees): + brings its top forward."""
    px, py, pz = (X if x is None else x) - c[0], Y - c[1], Z - c[2]
    if tilt:
        s, co = math.sin(math.radians(tilt)), math.cos(math.radians(tilt))
        py, pz = py * co - pz * s, py * s + pz * co
    k0 = np.sqrt((px / r[0]) ** 2 + (py / r[1]) ** 2 + (pz / r[2]) ** 2)
    k1 = np.sqrt((px / r[0] ** 2) ** 2 + (py / r[1] ** 2) ** 2 + (pz / r[2] ** 2) ** 2) + 1e-6
    return k0 * (k0 - 1) / k1


def cap(a, b, ra, rb=None, x=None):
    """A capsule from a to b, its radius going from ra to rb."""
    rb = ra if rb is None else rb
    px, py, pz = (X if x is None else x) - a[0], Y - a[1], Z - a[2]
    bx, by, bz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
    h = np.clip((px * bx + py * by + pz * bz) / (bx * bx + by * by + bz * bz), 0, 1)
    return np.sqrt((px - bx * h) ** 2 + (py - by * h) ** 2 + (pz - bz * h) ** 2) - (ra + (rb - ra) * h)


LAT = rng.random((48, 48, 48)).astype(np.float32)


def noise(x, y, z, f, seed=0):
    x, y, z = x * f + 7.3 + seed * 3.1, y * f + 11.9 + seed * 5.7, z * f + 3.7 + seed * 2.3
    xi, yi, zi = np.floor(x).astype(np.int32), np.floor(y).astype(np.int32), np.floor(z).astype(np.int32)
    s = lambda t: t * t * (3 - 2 * t)
    fx, fy, fz = s(x - xi), s(y - yi), s(z - zi)
    g = lambda a, b, c: LAT[a % 48, b % 48, c % 48]
    l = lambda a, b, k: a + (b - a) * k
    return l(l(l(g(xi, yi, zi), g(xi + 1, yi, zi), fx), l(g(xi, yi + 1, zi), g(xi + 1, yi + 1, zi), fx), fy),
             l(l(g(xi, yi, zi + 1), g(xi + 1, yi, zi + 1), fx), l(g(xi, yi + 1, zi + 1), g(xi + 1, yi + 1, zi + 1), fx), fy), fz)


def fbm(x, y, z, f, n=3, seed=0):
    s, a, t = 0.0, 1.0, 0.0
    for o in range(n):
        s = s + a * noise(x, y, z, f * 2 ** o, seed + o)
        t += a
        a *= 0.5
    return s / t


# the four men: how wide the face is, how far the cheeks have fallen in, how much of it is gone
P = {
    "gaunt": dict(face=0.94, hollow=1.0, brow=1.0, jaw=0.95, nose="thin", mouth=0.050, wr=0.5, rot=0.45, wound=None),
    "torn": dict(face=0.92, hollow=0.9, brow=1.05, jaw=1.0, nose="gone", mouth=0.085, wr=0.35, rot=0.9, wound="cheek"),
    "old": dict(face=0.97, hollow=0.8, brow=0.95, jaw=0.92, nose="hooked", mouth=0.035, wr=1.0, rot=0.35, wound=None),
    "heavy": dict(face=1.10, hollow=0.35, brow=1.35, jaw=1.22, nose="broken", mouth=0.040, wr=0.6, rot=0.55, wound="brow"),
    "man": dict(face=1.0, hollow=0.05, brow=0.80, jaw=1.06, nose="thin", mouth=0.004, wr=0.15, rot=0.0, wound=None),
    "elder": dict(face=0.98, hollow=0.45, brow=0.92, jaw=0.96, nose="hooked", mouth=0.004, wr=0.85, rot=0.0, wound=None),
}[KIND]
fw, jw = P["face"], P["jaw"]

d = ell((0, 0.165, 0.055), (0.395, 0.365, 0.455))                                     # the skull
d = smin(d, ell((0, -0.09, -0.10), (0.300 * fw, 0.37, 0.345)), 0.10)                  # the face
d = smin(d, ell((0, -0.345, -0.155), (0.235 * jw, 0.135, 0.245)), 0.07)               # the jaw
d = smin(d, ell((0.215 * jw, -0.27, 0.02), (0.070, 0.135, 0.115), x=AX), 0.06)        # its corners
d = smin(d, ell((0.045 * jw, -0.425, -0.335), (0.075 * jw, 0.060, 0.065), x=AX), 0.05) # the chin
d = smin(d, cap((0, -0.25, 0.08), (0, -0.66, 0.06), 0.185, 0.175), 0.06)              # the neck's stump
br = 0.047 * P["brow"]
d = smin(d, cap((0.045, 0.105, -0.425), (0.215 * fw, 0.125, -0.350), br, br * 0.9, x=AX), 0.05)  # the brow
d = smin(d, cap((0.215 * fw, 0.125, -0.350), (0.310 * fw, 0.03, -0.20), br * 0.85, 0.035, x=AX), 0.05)
d = smin(d, cap((0.165 * fw, -0.085, -0.395), (0.300 * fw, -0.045, -0.210), 0.042, 0.034, x=AX), 0.045)  # the cheekbone
d = smin(d, cap((0.300 * fw, -0.045, -0.210), (0.365, -0.02, -0.02), 0.032, 0.028, x=AX), 0.05)

if LIVE:   # the flesh of the cheek, which the dead have lost
    k = 1.0 if KIND == "man" else 0.86
    d = smin(d, ell((0.215, -0.175, -0.165), (0.112 * k, 0.170 * k, 0.185 * k), x=AX), 0.09)
    d = smin(d, ell((0.285, -0.075, -0.040), (0.070 * k, 0.110 * k, 0.150 * k), x=AX), 0.08)

# the hollows: temple, cheek, under the cheekbone, the throat
hol = P["hollow"]
d = smax(d, -ell((0.415, 0.115, -0.155), (0.055 + 0.035 * hol, 0.150, 0.165), x=AX), 0.07)
if KIND != "man":
    d = smax(d, -ell((0.325 * fw if not LIVE else 0.345, -0.205, -0.215), (0.050 + 0.072 * hol, 0.125, 0.155), x=AX), 0.055 if not LIVE else 0.09)
if LIVE:
    d = smin(d, ell((0.262 if KIND == "man" else 0.280, -0.150, -0.020), (0.078 * k, 0.150 * k, 0.175 * k), x=AX), 0.07)

# the nose
if P["nose"] == "gone":
    d = smin(d, cap((0, 0.055, -0.415), (0, 0.0, -0.450), 0.036, 0.034), 0.03)
    d = smax(d, -ell((0.030, -0.080, -0.455), (0.028, 0.062, 0.085), x=AX), 0.012)   # the hole that is left: a pear in two halves
    d = smin(d, cap((0, -0.02, -0.425), (0, -0.13, -0.420), 0.007, 0.007), 0.006)
else:
    tip = {"thin": (-0.115, -0.530, 0.036), "hooked": (-0.135, -0.545, 0.044), "broken": (-0.115, -0.515, 0.052)}[P["nose"]] if not LIVE else {"man": (-0.112, -0.500, 0.037), "elder": (-0.130, -0.514, 0.042)}[KIND]
    bend = 0.022 if P["nose"] == "broken" else 0.0
    d = smin(d, cap((0, 0.070, -0.420), (bend, -0.020, (-0.490 if not LIVE else -0.472) if P["nose"] == "hooked" else (-0.470 if not LIVE else -0.460)), 0.032, 0.034), 0.035)
    d = smin(d, cap((bend, -0.020, (-0.490 if not LIVE else -0.472) if P["nose"] == "hooked" else (-0.470 if not LIVE else -0.460)), (0, tip[0], tip[1]), 0.034, tip[2]), 0.02)
    d = smin(d, ell((0.040, tip[0] - 0.008, tip[1] + 0.060), (0.030, 0.026, 0.045), x=AX), 0.018)  # the wings
    if not LIVE:
        d = smax(d, -ell((0.022, tip[0] - 0.036, tip[1] + 0.040), (0.013, 0.020, 0.028), x=AX), 0.008)  # the nostrils
    else:    # only dimples: the nose is smaller, and a deep hole came out through its tip
        d = smax(d, -ell((0.021, tip[0] - 0.045, tip[1] + 0.046), (0.011, 0.012, 0.019), x=AX), 0.007)
    if not LIVE:
        d = smax(d, -ell((0.075, tip[0] + 0.01, tip[1] + 0.110), (0.030, 0.07, 0.05), x=AX), 0.03)

# the eyes: deep sockets, a dead eye far back in each, heavy lids over it
EZ = 0.334 if LIVE else 0.322
sock = ell((0.142, 0.018, -0.440), (0.094, 0.076, 0.118), x=AX) if not LIVE else ell((0.142, 0.020, -0.448), (0.086, 0.054, 0.100), x=AX)
d = smax(d, -sock, 0.030 if not LIVE else 0.040)
eye = np.sqrt((AX - 0.142) ** 2 + (Y - 0.026) ** 2 + (Z + EZ) ** 2) - 0.066
d = smin(d, eye, 0.006)
lid = cap((0.078, 0.046, -0.374), (0.146, 0.069, -0.392), 0.014, 0.017, x=AX)
lid = smin(lid, cap((0.146, 0.069, -0.392), (0.218, 0.026, -0.338), 0.017, 0.013, x=AX), 0.012)
if LIVE:   # a lid that a living man holds up himself: thinner, close on the eye
    lid = cap((0.082, 0.031, -0.378), (0.144, 0.061, -0.394), 0.013, 0.017, x=AX)
    lid = smin(lid, cap((0.144, 0.061, -0.394), (0.208, 0.021, -0.350), 0.017, 0.013, x=AX), 0.012)
d = smin(d, lid, 0.016)
bag = cap((0.080, -0.008, -0.380), (0.150, -0.030, -0.386), 0.009, 0.013, x=AX)
bag = smin(bag, cap((0.150, -0.030, -0.386), (0.214, 0.004, -0.336), 0.013, 0.010, x=AX), 0.012)
d = smin(d, bag, 0.018)

# the mouth: open, the lips drawn back off the teeth
my, mo = -0.262, P["mouth"]
zl = -0.452 + 1.35 * AX ** 2 * 1.6                                                       # the lips lie round the jaw
if LIVE:                                                                                # shut: two lips and the line between them
    zl = -0.432 + 1.9 * AX ** 2
    d = smin(d, ell((0, -0.250, -0.345), (0.165, 0.110, 0.080)), 0.05)
    bow = 0.006 * np.cos(np.clip(AX / 0.05, 0, 1) * math.pi)                             # the dip in the middle of the upper lip
    up = np.sqrt(((Y - (my + 0.013 - bow * 0.5)) / 0.85) ** 2 + (Z - zl) ** 2) - 0.0170 * np.clip(1.15 - AX / 0.105, 0.05, 1)
    lo = np.sqrt(((Y - (my - 0.017)) / 1.0) ** 2 + (Z - zl - 0.003) ** 2) - 0.0195 * np.clip(1.15 - AX / 0.098, 0.05, 1)
    d = smin(d, np.maximum(up, AX - 0.112), 0.013)
    d = smin(d, np.maximum(lo, AX - 0.106), 0.013)
    d = smax(d, -np.maximum(np.sqrt((Y - (my - 0.002 - 0.35 * AX ** 2 + bow * 0.3)) ** 2 + (Z - zl + 0.017) ** 2) - 0.0062, AX - 0.112), 0.005)
    d = smax(d, -ell((0, my - 0.055, -0.440), (0.060, 0.014, 0.020)), 0.022)             # under the lower lip
else:
  d = smax(d, -np.maximum(np.sqrt((AX / 0.125) ** 2 + ((Y - my) / mo) ** 2) * mo - mo, Z + 0.300), 0.010)
  arch = lambda s: np.sqrt(np.maximum(0.0, 1 - (AX / 0.128) ** 2)) * mo * s
  up = np.sqrt((Y - (my + arch(1.0) + 0.010)) ** 2 + (Z - zl - 0.012) ** 2) - 0.0165
  up = np.maximum(up, AX - 0.132)
  lo = np.sqrt((Y - (my - arch(1.0) - 0.012)) ** 2 + (Z - zl - 0.018) ** 2) - 0.0185
  lo = np.maximum(lo, AX - 0.126)
  d = smin(d, up, 0.014)
  d = smin(d, lo, 0.014)
d = smax(d, -cap((0.080, -0.150, -0.462), (0.150, -0.265, -0.420), 0.012 if not LIVE else 0.007, 0.010 if not LIVE else 0.006, x=AX), 0.030)  # nose to mouth
d = smax(d, -cap((0.0, -0.182, -0.492), (0.0, -0.222, -0.482), 0.010), 0.015)

# the ears, thin and torn
ear = ell((0.392, -0.010, 0.045), (0.030, 0.108, 0.066), x=AX, tilt=-14)
ear = smax(ear, -ell((0.425, 0.002, 0.030), (0.030, 0.070, 0.036), x=AX, tilt=-14), 0.012)
if not LIVE:
    ear = np.maximum(ear, -(fbm(X, Y, Z, 9, 2, 3) - 0.40) * 0.35)
d = smin(d, ear, 0.018)

# wounds
if P["wound"] == "cheek":      # the left cheek is gone: the teeth show to the back of the jaw
    w = ell((-0.225, -0.215, -0.325), (0.095, 0.085, 0.120)) + (fbm(X, Y, Z, 14, 2, 5) - 0.5) * 0.05
    d = smax(d, -w, 0.010)
    w2 = ell((0.17, 0.33, -0.30), (0.10, 0.12, 0.09)) + (fbm(X, Y, Z, 13, 2, 8) - 0.5) * 0.05
    d = np.where(w2 < 0.02, np.maximum(d, -(w2 - 0.0) * 0.16 + d * 0 - 0.0) if False else d + 0.014 * np.clip((0.02 - w2) / 0.03, 0, 1), d)
elif P["wound"] == "brow":      # an old cut from the brow down over the eye to the cheek
    c1 = cap((-0.075, 0.300, -0.385), (-0.150, 0.110, -0.420), 0.010, 0.013)
    c1 = np.minimum(c1, cap((-0.150, 0.110, -0.420), (-0.205, -0.160, -0.385), 0.013, 0.009)) + (fbm(X, Y, Z, 26, 2, 5) - 0.5) * 0.016
    d = smax(d, -c1, 0.014)

# the skin: lines on the brow, crow's feet, cords down the throat, rot
wr = P["wr"]
front = np.clip((-Z - 0.12) / 0.2, 0, 1)
fore = np.exp(-(((Y - 0.255) / 0.085) ** 2)) * front * np.clip(1 - AX / 0.28, 0, 1)
d = d + wr * 0.0065 * fore * np.sin((Y + 0.05 * AX + 0.02 * noise(X, Y, Z, 8, 4)) * 150)
crow = np.exp(-(((AX - 0.262) / 0.045) ** 2 + ((Y - 0.010) / 0.06) ** 2)) * front
d = d + wr * 0.004 * crow * np.sin((Y - 0.4 * AX) * 190)
fold = np.exp(-(((Y + 0.20) / 0.14) ** 2)) * np.exp(-(((AX - 0.225) / 0.07) ** 2)) * front
d = d + wr * 0.0045 * fold * np.sin((AX * 0.9 + Y * 0.25) * 170)
throat = np.clip((-0.42 - Y) / 0.06, 0, 1)
d = d + 0.010 * throat * np.sin(np.arctan2(X, -Z + 0.06) * 9)
big = fbm(X, Y, Z, 5.5, 3, 1) - 0.5
fine = fbm(X, Y, Z, 22, 2, 2) - 0.5
d = d + (0.018 if not LIVE else 0.005) * big + (0.0075 if not LIVE else 0.0020) * fine
pits = np.clip((fbm(X, Y, Z, 16, 2, 9) - (0.78 - 0.17 * P["rot"])) * 9, 0, 1)
d = d + pits * 0.012 * P["rot"] * np.clip((AX + 0.25 * np.abs(Y)) / 0.2, 0.3, 1)

# ---------------------------------------------------------------------------------------------------------- the meshes
grid = openvdb.FloatGrid(0.2)
grid.copyFromArray(d.astype(np.float32), tolerance=0.0)
pts, quads = grid.convertToQuads(isovalue=0.0)
co = (pts + 0.5) * VOX + LO
print("FIELD", d.shape, "verts", len(co), "%.1fs" % (time.time() - T0))


def sample(vol, p):
    i = np.clip(((p - LO) / VOX - 0.5), 0, np.array(DIM) - 1.001)
    a = np.floor(i).astype(int)
    f = i - a
    out = 0
    for k in range(8):
        o = np.array([k & 1, (k >> 1) & 1, (k >> 2) & 1])
        w = np.prod(np.where(o, f, 1 - f), axis=1)
        q = a + o
        out = out + w * vol[q[:, 0], q[:, 1], q[:, 2]]
    return out


def mesh_from(name, co, faces):
    me = bpy.data.meshes.new(name)
    b = np.stack([co[:, 0], -co[:, 2], co[:, 1]], 1)
    me.from_pydata(b.tolist(), [], faces.tolist() if hasattr(faces, "tolist") else faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return ob


def fix_out(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    # only the largest piece (noise can leave crumbs)
    left, groups = set(bm.verts), []
    while left:
        s = [left.pop()]
        g = {s[0]}
        while s:
            for e in s.pop().link_edges:
                for v in e.verts:
                    if v not in g:
                        g.add(v)
                        left.discard(v)
                        s.append(v)
        groups.append(g)
    big = max(groups, key=len)
    bmesh.ops.delete(bm, geom=[v for g in groups if g is not big for v in g], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


high = mesh_from("High", co, quads)
fix_out(high)

# --- the colour, a number at every vertex of the dense mesh
n = len(high.data.vertices)
c = np.empty(n * 3, np.float32)
high.data.vertices.foreach_get("co", c)
c = c.reshape(-1, 3)
p = np.stack([c[:, 0], c[:, 2], -c[:, 1]], 1)  # back to Roblox axes
nor = np.empty(n * 3, np.float32)
high.data.vertices.foreach_get("normal", nor)
nor = nor.reshape(-1, 3)
nr = np.stack([nor[:, 0], nor[:, 2], -nor[:, 1]], 1)
# how closed in a place is: the field a little way out along the normal (0 = in a hollow, 1 = open)
open1 = np.clip(sample(d, p + nr * 0.030) / 0.030, 0, 1)
open2 = np.clip(sample(d, p + nr * 0.080) / 0.080, 0, 1)
ao = np.clip(0.55 * open1 + 0.45 * open2, 0, 1)
curv = np.clip((sample(d, p + nr * 0.012) + sample(d, p - nr * 0.012)) / 0.004, -1, 1)
x, y, z = p[:, 0], p[:, 1], p[:, 2]
aX = np.abs(x)
nz = lambda f, k, s: fbm(x, y, z, f, k, s)
S = lambda *rgb: np.array(rgb, np.float32) / 255.0
SKIN = {"gaunt": S(148, 145, 130), "torn": S(126, 129, 118), "old": S(164, 154, 138), "heavy": S(136, 134, 126), "man": S(202, 158, 130), "elder": S(206, 170, 146)}[KIND]
DEAD = {"gaunt": S(96, 104, 92), "torn": S(84, 92, 84), "old": S(116, 108, 92), "heavy": S(92, 96, 96), "man": S(176, 124, 98), "elder": S(182, 140, 116)}[KIND]
mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[:, None]
col = np.tile(SKIN, (n, 1))
if LIVE:
    W = lambda *rgb: S(*rgb)
    col = mix(col, DEAD, (nz(5, 3, 11) - 0.42) * 1.6)                                    # the skin is not one colour
    blush = np.exp(-(((aX - 0.225) / 0.085) ** 2 + ((y + 0.095) / 0.075) ** 2)) + 1.1 * np.exp(-((aX / 0.055) ** 2 + ((y + 0.115) / 0.05) ** 2)) + 0.8 * (aX > 0.375)
    col = mix(col, W(198, 112, 90), blush * (z < 0.12) * 0.42)
    sockt = np.exp(-(((aX - 0.142) / 0.088) ** 2 + ((y - 0.012) / 0.060) ** 2)) * (z < -0.2)
    col = mix(col, W(140, 92, 78), sockt * (0.55 if KIND == "man" else 0.75))
    lipd = np.minimum(np.abs(y - (my + 0.013)) - 0.012, np.abs(y - (my - 0.017)) - 0.015)
    lips = np.clip((0.006 - lipd) / 0.008, 0, 1) * np.clip((0.112 - aX) / 0.014, 0, 1) * (z < -0.36)
    col = mix(col, W(160, 100, 86) if KIND == "man" else W(172, 120, 106), lips * 0.65)
    col = mix(col, W(84, 42, 38), np.clip((0.0065 - np.abs(y - (my - 0.002 - 0.35 * aX ** 2))) / 0.003, 0, 1) * (aX < 0.108) * (z < -0.36) * 0.9)
    nost = np.sqrt(((aX - 0.021) / 0.014) ** 2 + ((y - tip[0] + 0.040) / 0.014) ** 2 + ((z - tip[1] - 0.046) / 0.022) ** 2)
    col = mix(col, W(74, 40, 34), (1.15 - nost) * 3)
    HAIRC = W(66, 47, 34) if KIND == "man" else W(188, 182, 170)
    strand = nz(60, 2, 21)
    bx = (aX - 0.055) / 0.175
    brow_y = 0.118 + 0.050 * np.sin(np.clip(bx, 0, 1) * 2.4) - 0.028 * np.clip(bx, 0, 1)
    brow = np.clip((0.017 * (1 - 0.45 * np.clip(bx, 0, 1)) - np.abs(y - brow_y)) / 0.008, 0, 1) * (bx > 0) * (bx < 1.05) * (z < -0.2)
    col = mix(col, HAIRC, brow * np.clip(0.45 + 1.6 * (strand - 0.35), 0, 1))
    if KIND == "man":                                                                    # two days without a razor
        beard = np.clip((-0.165 - y) / 0.05, 0, 1) * np.clip((0.02 - z) / 0.10, 0, 1) * np.clip((y + 0.50) / 0.06, 0, 1)
        beard = np.maximum(beard * np.clip((aX + (-y - 0.20) * 0.9 - 0.03) / 0.08, 0, 1), np.exp(-(((y + 0.198) / 0.026) ** 2)) * (aX < 0.125) * (z < -0.3))
        col = mix(col, W(96, 74, 62), beard * (1 - lips) * np.clip(0.35 + 0.9 * (nz(75, 2, 22) - 0.35), 0, 0.75))
    else:
        col = mix(col, W(150, 104, 78), np.clip((nz(13, 2, 13) - 0.66) * 6, 0, 1) * 0.55 * (y > 0.0))   # the spots of age
    eb = np.sqrt((aX - 0.142) ** 2 + (y - 0.026) ** 2 + (z + EZ) ** 2)
    inn = np.clip((0.0705 - eb) / 0.003, 0, 1)
    col = mix(col, W(214, 204, 192), inn)
    ir = np.sqrt((aX - 0.140) ** 2 + (y - 0.026) ** 2)
    col = mix(col, W(52, 34, 22) if KIND == "man" else W(62, 78, 88), np.clip((0.0275 - ir) / 0.003, 0, 1) * (eb < 0.0705))
    col = mix(col, W(104, 70, 42) if KIND == "man" else W(120, 142, 152), np.clip((0.0225 - ir) / 0.004, 0, 1) * (eb < 0.0705))
    col = mix(col, W(12, 9, 9), np.clip((0.0115 - ir) / 0.002, 0, 1) * (eb < 0.0705))
    col = mix(col, W(240, 238, 232), np.clip((0.0050 - np.sqrt((x - np.sign(x) * 0.140 - 0.008) ** 2 + (y - 0.036) ** 2)) / 0.0015, 0, 1) * (eb < 0.0705))
    col = col * (0.42 + 0.58 * ao ** 1.2)[:, None] * (1 + 0.12 * curv)[:, None] * (0.96 + 0.08 * nz(45, 2, 16))[:, None]
else:
  col = mix(col, DEAD, (nz(4.5, 3, 11) - 0.40) * 3.2)                                   # the grey-green that spreads
  col = mix(col, S(104, 74, 70), (nz(6, 3, 12) - 0.55) * 3.0 * 0.6)                       # bruises
  col = mix(col, S(74, 60, 50), np.clip((nz(15, 2, 13) - 0.68) * 7, 0, 1) * 0.45)         # old spots
  vein = np.abs(nz(6.5, 2, 14) - 0.5)
  col = mix(col, S(72, 78, 86), np.clip((0.018 - vein) / 0.018, 0, 1) * 0.55)           # veins, a dull blue
  eyes = np.exp(-(((aX - 0.142) / 0.088) ** 2 + ((y - 0.022) / 0.075) ** 2)) * (z < -0.2)
  col = mix(col, S(40, 30, 32), eyes * 1.45)                                              # the sockets
  mouth = np.exp(-((aX / 0.15) ** 2 + ((y - my) / 0.075) ** 2)) * (z < -0.25)
  col = mix(col, S(76, 48, 44), mouth * 0.75)
  col = mix(col, S(26, 16, 15), np.clip((np.where(z < -0.2, z, -1) + 0.415) / 0.05, 0, 1) * (np.abs(y - my) < mo * 1.15) * (aX < 0.125))  # inside
  eb = np.sqrt((aX - 0.142) ** 2 + (y - 0.026) ** 2 + (z + 0.322) ** 2)
  col = mix(col, S(150, 156, 150), np.clip((0.0705 - eb) / 0.003, 0, 1))                 # the dead eye, filmed over
  col = mix(col, S(186, 200, 206), np.clip((0.022 - np.sqrt((aX - 0.142) ** 2 + (y - 0.030) ** 2)) / 0.006, 0, 1) * (eb < 0.0705))
  if P["wound"] == "cheek":
      w = np.sqrt(((x + 0.225) / 0.125) ** 2 + ((y + 0.215) / 0.115) ** 2 + ((z + 0.325) / 0.15) ** 2)
      col = mix(col, S(70, 32, 28), (1.12 - w) * 4)
      w = np.sqrt(((x - 0.17) / 0.12) ** 2 + ((y - 0.33) / 0.14) ** 2 + ((z + 0.30) / 0.14) ** 2) + (nz(14, 2, 8) - 0.5) * 0.9
      col = mix(col, S(74, 50, 42), (1.05 - w) * 5)
      col = mix(col, S(168, 156, 130), (0.84 - w) * 7)                                    # the bone of the skull
  if P["wound"] == "brow":
      s1 = np.minimum(np.abs(x + 0.075 + (0.300 - y) * 0.395) + (y < 0.10) * 9, np.abs(x + 0.150 + (0.110 - y) * 0.204) + (y > 0.12) * 9 + (y < -0.17) * 9)
      col = mix(col, S(92, 62, 54), (0.026 + 0.012 * (nz(30, 2, 5) - 0.5) - s1) / 0.014 * (z < -0.25) * 0.8)
  col = mix(col, S(58, 46, 40), (0.36 - nz(9, 2, 15)) * 3.5)                              # earth in the skin
  rot = np.clip((nz(16, 2, 9) - (0.76 - 0.17 * P["rot"])) * 9, 0, 1)
  hol2 = np.exp(-(((aX - 0.30) / 0.09) ** 2 + ((y + 0.20) / 0.12) ** 2)) * (z < 0.05)
  col = mix(col, S(86, 82, 76), hol2 * 0.55)                                              # the fallen cheeks
  col = mix(col, S(58, 38, 32), rot * 0.7)
  dust = np.clip(nr[:, 1], 0, 1) * 0.25
  col = mix(col, S(126, 118, 104), dust)
  col = col * (0.22 + 0.78 * ao ** 1.35)[:, None] * (1 + 0.20 * curv)[:, None] * (0.93 + 0.14 * nz(40, 2, 16))[:, None]
col = np.clip(col, 0.02, 0.95)
lin = np.where(col <= 0.04045, col / 12.92, ((col + 0.055) / 1.055) ** 2.4)
layer = high.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
layer.data.foreach_set("color", np.concatenate([lin, np.ones((n, 1), np.float32)], 1).astype(np.float32).ravel())

# --- the light mesh: the dense one, thinned, unwrapped
low = high.copy()
low.data = high.data.copy()
low.name = low.data.name = "Head_%s__Skin" % KIND
bpy.context.scene.collection.objects.link(low)
low.data.color_attributes.remove(low.data.color_attributes["Col"])
TRIS = 3600
mod = low.modifiers.new("d", "DECIMATE")
mod.ratio = TRIS / (len(high.data.polygons) * 2)
bpy.context.view_layer.objects.active = low
for o in bpy.context.selected_objects:
    o.select_set(False)
low.select_set(True)
bpy.ops.object.modifier_apply(modifier="d")
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.006, area_weight=0.2)
bpy.ops.object.mode_set(mode="OBJECT")
low.data.polygons.foreach_set("use_smooth", [True] * len(low.data.polygons))
print("LOW", len(low.data.polygons), "%.1fs" % (time.time() - T0))

# --- the two pictures
SIZE = 1024 if not PREVIEW else 512
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 1
hm = bpy.data.materials.new("HighCol")
hm.use_nodes = True
nt = hm.node_tree
nt.nodes.clear()
em, out, vc = nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
nt.links.new(vc.outputs["Color"], em.inputs["Color"])
nt.links.new(em.outputs[0], out.inputs["Surface"])
high.data.materials.clear()
high.data.materials.append(hm)
lm = bpy.data.materials.new("Skin_%s" % KIND)
lm.use_nodes = True
low.data.materials.clear()
low.data.materials.append(lm)
bsdf = next(nn for nn in lm.node_tree.nodes if nn.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.72
tex = lm.node_tree.nodes.new("ShaderNodeTexImage")
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low


def bake(kind, name, space):
    img = bpy.data.images.new(name, SIZE, SIZE, alpha=False)
    img.colorspace_settings.name = space
    tex.image = img
    lm.node_tree.nodes.active = tex
    bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.03 if not LIVE else 0.05, max_ray_distance=0.08 if not LIVE else 0.13, margin=10)
    if LIVE:    # where a ray found nothing the picture is black: filled from what is round it
        px = np.empty(SIZE * SIZE * 4, np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(SIZE, SIZE, 4)
        hole = px[:, :, :3].sum(2) < 0.05
        for _ in range(60):
            if not hole.any():
                break
            good = (~hole).astype(np.float32)[:, :, None]
            total, n8 = np.zeros_like(px), np.zeros_like(good)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                total += np.roll(px * good, (dy, dx), (0, 1))
                n8 += np.roll(good, (dy, dx), (0, 1))
            fill = hole & (n8[:, :, 0] > 0)
            px[fill] = (total / np.maximum(n8, 1))[fill]
            hole &= ~fill
        px[hole] = (0.5, 0.5, 1.0, 1.0) if kind == "NORMAL" else (0.5, 0.4, 0.33, 1.0)
        px[:, :, 3] = 1
        img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


imc = bake("EMIT", KIND + "_colour", "sRGB")
imn = bake("NORMAL", KIND + "_normal", "Non-Color")
print("BAKED %.1fs" % (time.time() - T0))
tex.image = imc
lm.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
t2 = lm.node_tree.nodes.new("ShaderNodeTexImage")
t2.image = imn
nm = lm.node_tree.nodes.new("ShaderNodeNormalMap")
lm.node_tree.links.new(t2.outputs["Color"], nm.inputs["Color"])
lm.node_tree.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
high.hide_render = True

# --- the teeth: each one its own, long at the root, a few of them gone
bone = material("bone", srgb(188, 172, 132), 0, 0.5)
teeth = []
lost = {"gaunt": (2, 9), "torn": (5,), "old": (1, 3, 8, 10), "heavy": (4,)}.get(KIND, ())
i = 0
for row, yy, h, w0 in () if LIVE else ((1, my + mo * 0.72, 0.036, 0.0235), (-1, my - mo * 0.80, 0.030, 0.021)):
    for k in range(-5, 6):
        i += 1
        if (k + 5 + (0 if row > 0 else 13)) in lost or (row < 0 and (k + 5) in lost[:1]):
            continue
        a = k * 0.215
        x0, z0 = 0.122 * math.sin(a), -0.318 - 0.112 * math.cos(a)
        hh = h * (1.25 if abs(k) == 3 and row > 0 else 1.0) * (0.9 + 0.25 * rng.random())
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
        for v in bm.verts:
            q = Vector((v.co.x, v.co.y, v.co.z)) * 2
            r = 0.62 + 0.38 * (1 - 0.35 * (abs(q.x) + abs(q.y) + abs(q.z) - 1) / 2)
            tx, ty, tz = q.x * w0 * 0.5 * r * (1.0 - 0.18 * (q.z * row)), q.z * hh * 0.5, q.y * 0.012 * r
            tilt = (rng.random() - 0.5) * 0.0
            v.co = B((x0 + tx * math.cos(a) + tz * math.sin(a), yy + ty - row * 0.004, z0 + tx * math.sin(a) - tz * math.cos(a)))
        teeth.append(bm)
if P["wound"] == "cheek":
    for row, yy in ((1, -0.205), (-1, -0.262)):
        for k in range(4):
            a = 1.18 + 0.20 * k
            x0, z0 = -0.150 * math.sin(a) - 0.012, -0.312 - 0.090 * math.cos(a) + 0.028 * k
            teeth.append(box((x0, yy, z0), (0.020, 0.044, 0.030)))
if teeth:
    tm = merge(teeth)
    bmesh.ops.recalc_face_normals(tm, faces=tm.faces)
    new_obj("Head_%s__Teeth" % KIND, tm, bone)

# --- the hair: thin wet strands from the crown, what is left of it
hair = material("hair", srgb(*{"gaunt": (46, 40, 34), "torn": (40, 34, 30), "old": (150, 146, 136), "heavy": (38, 34, 32), "man": (66, 47, 34), "elder": (188, 182, 170)}[KIND]), 0, 0.6)
count = {"gaunt": 110, "torn": 80, "old": 130, "heavy": 60, "man": 70, "elder": 90}[KIND]
clumps = [rng.uniform(0.75, 2 * math.pi - 0.75) for _ in range(14)]
long = {"gaunt": 0.48, "torn": 0.55, "old": 0.62, "heavy": 0.26, "man": 0.20, "elder": 0.34}[KIND]
strands = []
for k in range(0 if LIVE else count):
    a = clumps[k % 14] + rng.normal(0, 0.13) if k % 5 else rng.uniform(0.62, 2 * math.pi - 0.62)  # round the head, not over the face
    if KIND == "torn" and 0.3 < a < 2.4:
        continue
    el = rng.uniform(0.35, 1.15) if KIND not in ("old", "man", "elder") else rng.uniform(0.10, 0.75) if KIND == "old" else rng.uniform(-0.05, 0.45)
    pts3, rad = [], []
    L = long * rng.uniform(0.6, 1.1)
    p0 = np.array([math.sin(a) * math.cos(el), math.sin(el), -math.cos(a) * math.cos(el)])
    q = np.array([0.0, 0.165, 0.055]) + p0 * np.array([0.395, 0.365, 0.455]) * 0.99
    steps = 5
    side = rng.uniform(-0.12, 0.12)
    for s in range(steps + 1):
        t = s / steps
        pts3.append(Vector(q))
        rad.append((0.0105 if KIND != "heavy" else 0.010) * (1 - 0.80 * t) * rng.uniform(0.8, 1.2))
        # it falls, kept a finger off the skull
        q = q + np.array([side * 0.10, -1.0, side * 0.06]) * (L / steps)
        g = max(1, 0)
        out_d = float(sample(d, np.array([[q[0], q[1], q[2]]]))[0]) if LO[1] + 0.02 < q[1] else 0.1
        c0 = np.array([0.0, q[1], 0.02])
        away = q - c0
        away[1] = 0
        away = away / (np.linalg.norm(away) + 1e-6)
        tries = 0
        while out_d < 0.014 and tries < 30:
            q = q + away * 0.008
            out_d = float(sample(d, np.array([[q[0], q[1], q[2]]]))[0])
            tries += 1
    bm = tube(pts3, rad, 3)
    strands.append(bm)
if LIVE:    # combed hair is one mass with the comb's lines in it; the loose strands above only break its edge
    ang = np.arctan2(X, -Z + 0.05)
    comb = noise(ang * 9.0, Y * 1.6, X * 0, 1.0, 31) + 0.5 * noise(ang * 21.0, Y * 2.4, X * 0, 1.0, 32)
    H = np.full(X.shape, 9.0, np.float32)
    if KIND == "man":
        line = np.interp(Z, [-0.46, -0.30, -0.16, -0.05, 0.10, 0.50], [0.285, 0.255, 0.10, -0.06, -0.20, -0.33]) - 0.06 * np.exp(-((AX / 0.09) ** 2))
        cap_h = ell((0, 0.183, 0.072), (0.424, 0.386, 0.476)) - 0.034 * (comb - 0.75)
        cap_h = smin(cap_h, ell((0, -0.02, 0.24), (0.37, 0.26, 0.28)) - 0.026 * (comb - 0.75), 0.06)
        H = smax(cap_h, (line - Y) * 0.8, 0.030)
        H = np.maximum(H, -(ell((0.42, -0.02, 0.03), (0.075, 0.10, 0.075), x=AX)))       # round the ear
    else:
        line = np.interp(Z, [-0.46, -0.16, -0.05, 0.10, 0.50], [0.60, 0.30, -0.06, -0.22, -0.36])
        ring = ell((0, 0.165, 0.070), (0.420, 0.375, 0.480)) - 0.030 * (comb - 0.75)
        ring = smin(ring, ell((0, -0.06, 0.23), (0.36, 0.28, 0.28)) - 0.026 * (comb - 0.75), 0.06)
        ring = smax(ring, (line - Y) * 0.8, 0.030)
        ring = smax(ring, Y - 0.215 - 0.05 * (comb - 0.75), 0.03)
        ring = np.maximum(ring, -(ell((0.42, -0.02, 0.03), (0.075, 0.10, 0.075), x=AX)))
        b = cap((0.330, -0.120, -0.060), (0.255, -0.330, -0.190), 0.030, 0.055, x=AX)
        b = smin(b, cap((0.255, -0.330, -0.190), (0.040, -0.450, -0.370), 0.055, 0.085, x=AX), 0.05)
        b = smin(b, ell((0, -0.560, -0.375), (0.150, 0.200, 0.085)), 0.06)
        b = smin(b, cap((0.006, -0.203, -0.470), (0.070, -0.216, -0.448), 0.023, 0.025, x=AX), 0.02)
        b = smin(b, cap((0.070, -0.216, -0.448), (0.140, -0.300, -0.375), 0.025, 0.020, x=AX), 0.02)
        comb2 = noise(X * 30, Y * 3.5, Z * 9, 1.0, 33) + 0.5 * noise(X * 62, Y * 5, Z * 14, 1.0, 34)
        b = b - 0.026 * (comb2 - 0.75)
        b = np.maximum(b, -(np.sqrt((AX / 0.072) ** 2 + ((Y - my + 0.014) / 0.027) ** 2) - 1) * 0.027)    # the mouth stays clear
        H = np.minimum(b, ring)
        masses = [b, ring]
    if KIND == "man":
        masses = [H]
    for one in masses:
        one = np.maximum(one, -(d + 0.016))                                              # not inside the head
        hg = openvdb.FloatGrid(0.2)
        hg.copyFromArray(one.astype(np.float32), tolerance=0.0)
        hp, hq = hg.convertToQuads(isovalue=0.0)
        mass = mesh_from("HairMass", (hp + 0.5) * VOX + LO, hq)
        fix_out(mass)
        md = mass.modifiers.new("d", "DECIMATE")
        md.ratio = 2000 / len(masses) / max(1, len(mass.data.polygons) * 2)
        bpy.context.view_layer.objects.active = mass
        for o in bpy.context.selected_objects:
            o.select_set(False)
        mass.select_set(True)
        bpy.ops.object.modifier_apply(modifier="d")
        hb = bmesh.new()
        hb.from_mesh(mass.data)
        strands.append(hb)
        bpy.data.objects.remove(mass)

    # the locks that lie on it: each one runs down the mass, a finger's breadth proud of it, and ends in a point
    both = np.minimum(d, H)

    def lock(q, L, r, to, stop=None, steps=5):
        q, pts4, rad4 = np.array(q, float), [], []
        for s in range(steps + 1):
            t = s / steps
            for _ in range(12):                                                          # onto the skin of the mass
                e = 0.02
                at = np.clip(np.stack([q, q + [e, 0, 0], q + [0, e, 0], q + [0, 0, e]]), LO + 0.03, HI - 0.03)
                v = sample(both, at)
                if abs(v[0] - 0.004) < 0.002:
                    break
                g = (v[1:] - v[0]) / e
                q = q - g / (np.linalg.norm(g) + 1e-6) * (v[0] - 0.004) * 0.9
            if stop is not None and s > 1 and stop(q):
                break
            if abs(v[0] - 0.004) > 0.02 or (pts4 and (Vector(q) - pts4[-1]).length > 1.4 * L / steps):                 # thrown off: it ends here
                break
            pts4.append(Vector(q))
            rad4.append(r * (1.0 - 0.85 * max(0.0, (t - 0.45) / 0.55)) * rng.uniform(0.85, 1.15))
            q = q + np.array(to(q)) * (L / steps)
        if len(pts4) > 2:
            rad4[-1] = 0.001
            strands.append(tube(pts4, rad4, 3))

    if KIND == "man":
        edge = lambda q: q[1] < np.interp(q[2], [-0.46, -0.30, -0.16, -0.05, 0.10, 0.50], [0.255, 0.225, 0.07, -0.09, -0.23, -0.36])
        for k in range(150):
            a, el = rng.uniform(0, 2 * math.pi), rng.uniform(0.25, 1.35)
            p0 = np.array([math.sin(a) * math.cos(el), math.sin(el), -math.cos(a) * math.cos(el)])
            q0 = np.array([0, 0.183, 0.072]) + p0 * np.array([0.43, 0.39, 0.48])
            drift = rng.uniform(-0.25, 0.25)
            # down and away from the crown
            to = lambda q, dr=drift: (lambda v: v / (np.linalg.norm(v) + 1e-6))(np.array([q[0] * 1.6 + dr * -q[2], -0.75, (q[2] - 0.10) * 1.6 + dr * q[0]]))
            lock(q0, rng.uniform(0.30, 0.55), rng.uniform(0.012, 0.020), to, edge)
    else:
        for k in range(60):
            a = rng.uniform(1.75, 2 * math.pi - 1.75)
            q0 = np.array([0.42 * math.sin(a), rng.uniform(-0.02, 0.21), 0.07 - 0.47 * math.cos(a)])
            dr = rng.uniform(-0.15, 0.15)
            lock(q0, rng.uniform(0.25, 0.45), rng.uniform(0.010, 0.017), lambda q, dr=dr: (dr, -1.0, 0.0), lambda q: q[1] < -0.40)
        for k in range(90):
            side = -1 if k % 2 else 1
            u = rng.uniform(0, 1)
            q0 = np.array([side * np.interp(u, [0, 0.35, 1], [0.33, 0.26, 0.01]), np.interp(u, [0, 0.35, 1], [-0.14, -0.30, -0.335]) - rng.uniform(0, 0.13), np.interp(u, [0, 0.35, 1], [-0.07, -0.20, -0.46])])
            lock(q0, rng.uniform(0.18, 0.40), rng.uniform(0.009, 0.016), lambda q, s=side: (-0.35 * q[0] / 0.3, -1.0, -0.10), lambda q: q[1] < -0.76)
        for k in range(26):                                                              # the moustache, out from under the nose
            side = -1 if k % 2 else 1
            q0 = (side * rng.uniform(0.005, 0.075), rng.uniform(-0.212, -0.192), -0.47)
            lock(q0, rng.uniform(0.09, 0.16), rng.uniform(0.007, 0.011), lambda q, s=side: (s * 0.85, -0.62 - 2.0 * abs(q[0]), 0.35), None, 5)
# the scalp under them: a thin cap where the hair grows
new_obj("Head_%s__Hair" % KIND, merge(strands), hair)
markers("Head_%s" % KIND, bone)

tri = {o.name: sum(len(pp.vertices) - 2 for pp in o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and o != high}
print("TRIS", tri)
bpy.data.objects.remove(high)

# --- look at it
if True:
    sc = bpy.context.scene
    sc.cycles.samples = 24
    sc.render.resolution_x, sc.render.resolution_y = 520, 560
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.06, 0.09, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 70
    sc.collection.objects.link(cam)
    sc.camera = cam
    for nm2, at, e, cl, sz in (("key", (1.6, 1.5, -2.2), 95, (1, 0.80, 0.58), 0.7), ("rim", (-1.9, 1.2, 1.2), 110, (0.55, 0.68, 1.0), 0.8), ("fill", (-1.5, 0.1, -2.0), 16, (0.7, 0.8, 1), 1.5)):
        l = bpy.data.objects.new(nm2, bpy.data.lights.new(nm2, "AREA"))
        l.data.energy, l.data.color, l.data.size = e, cl, sz
        l.location = B(at)
        l.rotation_euler = (B((0, 0, 0)) - l.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    for o in bpy.data.objects:
        if o.name.endswith(("_M0", "_MX", "_MY")):
            o.hide_render = True
    for vn, at in (("front", (0.0, 0.10, -3.1)), ("three", (1.9, 0.25, -2.4)), ("side", (3.1, 0.1, -0.1))):
        cam.location = B(at)
        cam.rotation_euler = (B((0, -0.02, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%s.png" % (KIND, vn))
        bpy.ops.render.render(write_still=True)
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o)
print("RENDERED %.1fs" % (time.time() - T0))
for m in (lm,):   # the pictures go up on their own (SurfaceAppearance): the model carries only the shapes
    for l in list(m.node_tree.links):
        if l.to_node == bsdf:
            m.node_tree.links.remove(l)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, KIND + ".glb"), export_format="GLB", export_apply=True, export_materials="EXPORT")
print("EXPORTED %.1fs" % (time.time() - T0))
