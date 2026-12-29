"""
title_steel.py - the name of the game in forged steel (2026-12-28, for the loading screen).

The letters (Grenze Gotisch, OFL, in Studio's own fonts) come in as a white-on-black picture. From how far every point
lies from the letter's edge a chiselled shape is raised (two slopes meeting in a ridge), beaten a little, scratched and
nicked; that shape is made as a real thing of worn steel and drawn under a cold sky above and a warm fire below. Out comes
a picture 2048 wide with a clear background.

Run:  blender -b --factory-startup --python-exit-code 1 -P tools/textures/title_steel.py -- <letters.png> <out.png>
"""
import bpy, sys, numpy as np

src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
img = bpy.data.images.load(src)
W, H = img.size
px = np.empty(W * H * 4, np.float32)
img.pixels.foreach_get(px)
a = px.reshape(H, W, 4)[::-1, :, 0]  # the first row is the top
rng = np.random.default_rng(7)


def edt1(f):
	"""squared distance along the last axis (Felzenszwalb), many rows at once is not worth it here: rows are few"""
	n = f.shape[0]
	d, v, z = np.zeros(n), np.zeros(n, int), np.zeros(n + 1)
	k = 0
	z[0], z[1] = -1e20, 1e20
	for q in range(1, n):
		s = ((f[q] + q * q) - (f[v[k]] + v[k] ** 2)) / (2 * q - 2 * v[k])
		while s <= z[k]:
			k -= 1
			s = ((f[q] + q * q) - (f[v[k]] + v[k] ** 2)) / (2 * q - 2 * v[k])
		k += 1
		v[k], z[k], z[k + 1] = q, s, 1e20
	k = 0
	for q in range(n):
		while z[k + 1] < q:
			k += 1
		d[q] = (q - v[k]) ** 2 + f[v[k]]
	return d


def distance(inside):
	"""how far each inside point is from the outside, by a wide search over offsets (letters are at most 2R thick)"""
	R = 64
	best = np.where(inside, 1e9, 0.0)
	# along the rows: the nearest outside point to the left and to the right
	run = np.zeros_like(best)
	left = np.full(inside.shape, 1e6)
	c = np.full(inside.shape[0], 1e6)
	for x in range(inside.shape[1]):
		c = np.where(inside[:, x], c + 1, 0)
		left[:, x] = c
	right = np.full(inside.shape, 1e6)
	c = np.full(inside.shape[0], 1e6)
	for x in range(inside.shape[1] - 1, -1, -1):
		c = np.where(inside[:, x], c + 1, 0)
		right[:, x] = c
	g = np.minimum(left, right) ** 2
	out = g.copy()
	for dy in range(1, R):
		up = np.zeros_like(g)
		up[dy:] = g[:-dy]
		dn = np.zeros_like(g)
		dn[:-dy] = g[dy:]
		out = np.minimum(out, np.minimum(up, dn) + dy * dy)
	return np.sqrt(np.where(inside, out, 0))


def blur(x, s):
	r = max(1, int(s * 3))
	k = np.exp(-0.5 * (np.arange(-r, r + 1) / s) ** 2)
	k /= k.sum()
	p = np.pad(x, ((r, r), (r, r)), mode="edge")
	p = np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 0, p)
	return np.apply_along_axis(lambda m: np.convolve(m, k, "valid"), 1, p)


def grid_noise(cell, stretch=1.0):
	gh, gw = int(H / cell) + 3, int(W / (cell * stretch)) + 3
	g = rng.random((gh, gw))
	y, x = np.mgrid[0:H, 0:W]
	y, x = y / cell, x / (cell * stretch)
	yi, xi = y.astype(int), x.astype(int)
	f = lambda t: t * t * (3 - 2 * t)
	fy, fx = f(y - yi), f(x - xi)
	return (g[yi, xi] * (1 - fx) + g[yi, xi + 1] * fx) * (1 - fy) + (g[yi + 1, xi] * (1 - fx) + g[yi + 1, xi + 1] * fx) * fy


def fbm(cell, octaves=4, stretch=1.0):
	s, k, t = 0, 1.0, 0
	for i in range(octaves):
		s = s + grid_noise(cell / 2 ** i, stretch) * k
		t += k
		k *= 0.55
	return s / t


# the letters' own edge, eaten a little by the years
rough = (fbm(9, 3) - 0.5) * 0.30 + (fbm(34, 2) - 0.5) * 0.16
soft = blur(a, 1.6)
inside = soft + rough * 0.55 > 0.5
# nicks: small bites out of the edge
for _ in range(46):
	x, y, r = rng.integers(0, W), rng.integers(0, H), rng.uniform(2.0, 6.5)
	yy, xx = np.ogrid[0:H, 0:W]
	if 0.08 < soft[max(0, y - 3):y + 4, max(0, x - 3):x + 4].mean() < 0.92:
		inside &= ~(((xx - x) ** 2 + ((yy - y) * 1.8) ** 2) < r * r)
d = distance(inside)
ridge = 21.0
h = np.minimum(d, ridge)
h = h - np.maximum(0, h - ridge * 0.86) * 0.5
beat = fbm(17, 3)
h = h + (beat - 0.5) * 1.5 + (fbm(5, 2) - 0.5) * 0.32
# scratches
sc = np.zeros((H, W))
for _ in range(210):
	x0, y0 = rng.uniform(0, W), rng.uniform(0, H)
	an, ln = rng.normal(0.5, 0.75), rng.uniform(14, 95)
	n = int(ln * 2)
	t = np.linspace(0, 1, n)
	xs = (x0 + np.cos(an) * ln * t + 3 * np.sin(t * 3)).astype(int)
	ys = (y0 + np.sin(an) * ln * t).astype(int)
	ok = (xs >= 0) & (xs < W) & (ys >= 0) & (ys < H)
	sc[ys[ok], xs[ok]] = np.maximum(sc[ys[ok], xs[ok]], np.sin(t[ok] * np.pi) * rng.uniform(0.3, 1.0))
sc = np.maximum(sc, blur(sc, 0.8) * 1.6)
h = h - sc * 0.9
h = blur(h, 0.75)
rust = np.clip((fbm(26, 5) - 0.585) / 0.10, 0, 1) * np.clip(1 - d / 30, 0.12, 1)
worn = np.clip((d - ridge * 0.70) / (ridge * 0.2), 0, 1) * np.clip(1 - np.abs(d - ridge) / 9, 0, 1)
mask = np.clip(blur(inside.astype(float), 0.9), 0, 1)

# ------------------------------------------------------------------ the letters as a real thing, and a real light on it
scene = bpy.context.scene
for o in list(bpy.data.objects):
	bpy.data.objects.remove(o)
use = blur(inside.astype(float), 2.0) > 0.02
ys, xs = np.nonzero(use)
number = -np.ones((H, W), np.int64)
number[ys, xs] = np.arange(len(ys))
S = 0.01  # one point of the picture is a centimetre
co = np.stack([(xs - W / 2) * S, (H / 2 - ys) * S, h[ys, xs] * S * 0.72], -1).astype(np.float32)
q = np.stack([number[1:, :-1], number[1:, 1:], number[:-1, 1:], number[:-1, :-1]], -1).reshape(-1, 4)
q = q[(q >= 0).all(1)]
me = bpy.data.meshes.new("Letters")
me.vertices.add(len(co))
me.vertices.foreach_set("co", co.ravel())
me.loops.add(len(q) * 4)
me.loops.foreach_set("vertex_index", q.ravel().astype(np.int32))
me.polygons.add(len(q))
me.polygons.foreach_set("loop_start", np.arange(0, len(q) * 4, 4, dtype=np.int32))
me.update(calc_edges=True)
me.shade_smooth()
wear = me.color_attributes.new("wear", "FLOAT_COLOR", "POINT")
wear.data.foreach_set("color", np.stack([rust[ys, xs], np.clip(sc[ys, xs], 0, 1), worn[ys, xs], mask[ys, xs]], -1).astype(np.float32).ravel())
ob = bpy.data.objects.new("Letters", me)
scene.collection.objects.link(ob)

m = bpy.data.materials.new("Steel")
m.use_nodes = True
n, l = m.node_tree.nodes, m.node_tree.links
b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
at = n.new("ShaderNodeAttribute")
at.attribute_name = "wear"
se = n.new("ShaderNodeSeparateColor")
l.new(at.outputs["Color"], se.inputs[0])
tc = n.new("ShaderNodeTexCoord")


def tex(scale, detail, rough, stretch=(1, 1, 1)):
	mp = n.new("ShaderNodeMapping")
	mp.inputs["Scale"].default_value = stretch
	l.new(tc.outputs["Object"], mp.inputs[0])
	x = n.new("ShaderNodeTexNoise")
	x.inputs["Scale"].default_value, x.inputs["Detail"].default_value, x.inputs["Roughness"].default_value = scale, detail, rough
	l.new(mp.outputs[0], x.inputs["Vector"])
	return x.outputs[0]


def ramp(x, a_, b_, lo, hi):
	r = n.new("ShaderNodeMapRange")
	r.interpolation_type = "SMOOTHSTEP"
	for k, v in zip(("From Min", "From Max", "To Min", "To Max"), (a_, b_, lo, hi)):
		r.inputs[k].default_value = v
	l.new(x, r.inputs["Value"])
	return r.outputs[0]


def mix(f, a_, b_):
	x = n.new("ShaderNodeMix")
	x.data_type = "RGBA"
	for i, v in ((0, f), (6, a_), (7, b_)):
		if isinstance(v, tuple):
			x.inputs[i].default_value = v + (1,)
		else:
			l.new(v, x.inputs[i])
	return x.outputs[2]


def math_(op, a_, b_):
	x = n.new("ShaderNodeMath")
	x.operation, x.use_clamp = op, True
	for i, v in enumerate((a_, b_)):
		if isinstance(v, (int, float)):
			x.inputs[i].default_value = v
		else:
			l.new(v, x.inputs[i])
	return x.outputs[0]


stain, fine = tex(1.5, 9, 0.62), tex(16, 6, 0.6)
steel = mix(ramp(stain, 0.36, 0.66, 0, 1), (0.085, 0.088, 0.096), (0.36, 0.365, 0.38))
steel = mix(se.outputs[1], steel, (0.62, 0.62, 0.62))
steel = mix(math_("MULTIPLY", se.outputs[2], 0.6), steel, (0.60, 0.61, 0.63))
iron = mix(ramp(fine, 0.38, 0.64, 0, 1), (0.030, 0.014, 0.008), (0.115, 0.046, 0.020))
old = math_("MULTIPLY", se.outputs[0], ramp(fine, 0.36, 0.56, 0.35, 1))
l.new(mix(old, steel, iron), b.inputs["Base Color"])
l.new(math_("SUBTRACT", 1.0, old), b.inputs["Metallic"])
ro = math_("ADD", math_("ADD", ramp(stain, 0.36, 0.66, 0.46, 0.27), math_("MULTIPLY", old, 0.45)), ramp(fine, 0.3, 0.7, -0.05, 0.07))
l.new(ro, b.inputs["Roughness"])
bp = n.new("ShaderNodeBump")
bp.inputs["Strength"].default_value, bp.inputs["Distance"].default_value = 0.35, 0.02
l.new(math_("ADD", math_("MULTIPLY", fine, 0.6), math_("MULTIPLY", tex(3.4, 5, 0.6), 0.6)), bp.inputs["Height"])
l.new(bp.outputs[0], b.inputs["Normal"])
l.new(ramp(at.outputs["Alpha"], 0.44, 0.56, 0, 1), b.inputs["Alpha"])
me.materials.append(m)

w = bpy.data.worlds.new("Dark")
w.use_nodes = True
next(x for x in w.node_tree.nodes if x.type == "BACKGROUND").inputs[0].default_value = (0.010, 0.013, 0.020, 1)
scene.world = w
from mathutils import Vector


def lamp(col, power, place, to, wide, tall):
	x = bpy.data.lights.new("l", "AREA")
	x.shape, x.size, x.size_y, x.color, x.energy = "RECTANGLE", wide, tall, col, power
	o = bpy.data.objects.new("l", x)
	scene.collection.objects.link(o)
	o.location = place
	o.rotation_euler = (Vector(to) - Vector(place)).to_track_quat("-Z", "Y").to_euler()


lamp((0.62, 0.78, 1.0), 900, (-3.0, 9.0, 6.5), (0, 0.3, 0), 17, 3.2)  # the moon's sky, above
lamp((0.66, 0.80, 1.0), 240, (-13.0, 1.0, 5.5), (0, 0, 0), 2.2, 9)  # the same, from the left
lamp((1.0, 0.44, 0.13), 620, (1.5, -9.0, 4.6), (0, -0.3, 0), 15, 2.0)  # the fire, below
lamp((1.0, 0.50, 0.20), 60, (13.0, -3.0, 4.0), (0, 0, 0), 1.6, 5)
lamp((0.9, 0.95, 1.0), 45, (0, 1.5, 15), (0, 0, 0), 7, 1.2)  # what the flat ridges show

cd = bpy.data.cameras.new("c")
cd.type, cd.ortho_scale = "ORTHO", W * S
cam = bpy.data.objects.new("c", cd)
cam.location = (0, 0, 20)
scene.collection.objects.link(cam)
scene.camera = cam
scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
	try:
		prefs.compute_device_type = kind
		prefs.get_devices()
		if any(x.type == kind for x in prefs.devices):
			for x in prefs.devices:
				x.use = x.type == kind
			scene.cycles.device = "GPU"
			break
	except TypeError:
		pass
scene.cycles.samples, scene.cycles.use_denoising = 96, True
scene.render.film_transparent = True
OW = 2048
scene.render.resolution_x, scene.render.resolution_y = OW, round(OW * H / W)
scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - High Contrast"
scene.view_settings.exposure = 0.55
scene.render.filepath = dst
bpy.ops.render.render(write_still=True)

# a dark breath round the letters, so that they stand off any picture
im = bpy.data.images.load(dst)
OW, OH = im.size
o = np.empty(OW * OH * 4, np.float32)
im.pixels.foreach_get(o)
o = o.reshape(OH, OW, 4)
C, alpha = o[..., :3], o[..., 3]
halo = np.clip(blur(alpha, 13) * 1.45, 0, 1) * 0.66
A = alpha + halo * (1 - alpha)
C = C * (alpha / np.maximum(A, 1e-4))[..., None]
out = bpy.data.images.new("title", OW, OH, alpha=True)
out.alpha_mode = "STRAIGHT"
out.pixels.foreach_set(np.concatenate([C, A[..., None]], -1).astype(np.float32).ravel())
out.filepath_raw, out.file_format = dst, "PNG"
out.save()
print("TITLE", OW, OH, "faces", len(q))
