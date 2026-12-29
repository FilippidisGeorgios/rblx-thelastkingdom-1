"""
wood.py - the King's Wood (area 6) for the film. The trees stand where the game's trees stand; they are grown here from nothing,
because the game's own carry pictures that are not ours to take along.
  import wood; wood.grow(sc, work, centre, far)
"""
import bpy, json, math, os, random
import numpy as np
from mathutils import Vector, noise
import stage as G

S = 0.28
MATS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "Materials")


def mesh(name, V, F, uv=None, mats=(), smooth=True, extra=None):
	"""V (n,3), F: list of index tables, one for each material"""
	me = bpy.data.meshes.new(name); V = np.asarray(V, np.float32); me.vertices.add(len(V)); me.vertices.foreach_set("co", V.ravel())
	F = [np.asarray(f, np.int32) for f in F]; loops = np.concatenate([f.ravel() for f in F]); tot = np.concatenate([np.full(len(f), f.shape[1] if f.ndim == 2 else 3, np.int32) for f in F])
	me.loops.add(len(loops)); me.loops.foreach_set("vertex_index", loops); me.polygons.add(len(tot)); me.polygons.foreach_set("loop_start", np.concatenate([[0], np.cumsum(tot)[:-1]]).astype(np.int32))
	me.polygons.foreach_set("material_index", np.concatenate([np.full(len(f), i, np.int32) for i, f in enumerate(F)])); me.update(calc_edges=True)
	if uv is not None: u = me.uv_layers.new(name="uv"); u.uv.foreach_set("vector", np.asarray(uv, np.float32)[loops].ravel())
	for k, v in (extra or {}).items(): a = me.attributes.new(k, "FLOAT", "POINT"); a.data.foreach_set("value", np.asarray(v, np.float32))
	for m in mats: me.materials.append(m)
	if smooth: me.shade_smooth()
	return me


def bark(name="PineBark", tint=(0.60, 0.55, 0.50), tile=1.5):
	m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	uv = n.new("ShaderNodeUVMap"); uv.uv_map = "uv"; mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / tile,) * 3; l.new(uv.outputs[0], mp.inputs[0])
	def tex(f, colour=True):
		x = n.new("ShaderNodeTexImage"); x.image = bpy.data.images.load(os.path.abspath(os.path.join(MATS, "bark_brown_02", f)), check_existing=True); l.new(mp.outputs[0], x.inputs[0])
		if not colour: x.image.colorspace_settings.name = "Non-Color"
		return x
	c, nt, r = tex("Diffuse_1k.jpg"), tex("nor_gl_1k.jpg", False), tex("Rough_1k.jpg", False)
	mul = n.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1; l.new(c.outputs[0], mul.inputs[6]); mul.inputs[7].default_value = (*tint, 1); l.new(mul.outputs[2], b.inputs["Base Color"])
	nm = n.new("ShaderNodeNormalMap"); nm.uv_map = "uv"; nm.inputs["Strength"].default_value = 1.6; l.new(nt.outputs[0], nm.inputs["Color"]); l.new(nm.outputs[0], b.inputs["Normal"]); l.new(r.outputs[0], b.inputs["Roughness"])
	return m


def tube(path, radii, sides, seed, flare=None, rough=0.05):
	"""a limb along a path; flare: how much the foot spreads into roots"""
	path = np.asarray(path, float); n = len(path); d = np.gradient(path, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True)
	ref = np.array([1.0, 0, 0]) if abs(d[0][0]) < 0.8 else np.array([0, 1.0, 0]); X = np.cross(d, ref); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(d, X)
	a = np.arange(sides + 1) / sides * 2 * np.pi; V = np.zeros((n, sides + 1, 3)); uv = np.zeros((n, sides + 1, 2)); run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
	for i in range(n):
		r = radii[i]; k = 1 + rough * np.array([noise.noise(Vector((math.cos(x) * 1.6 + seed, math.sin(x) * 1.6, run[i] * 0.9))) * 2 + noise.noise(Vector((math.cos(x) * 5 + seed, math.sin(x) * 5, run[i] * 2.6))) for x in a])
		if flare is not None: k = k + flare[i] * (0.35 + 0.65 * np.maximum(0, np.cos(a * 5 + seed + 0.6 * np.sin(a * 2 + seed))) ** 1.4)
		V[i] = path[i] + (X[i] * np.cos(a)[:, None] + Y[i] * np.sin(a)[:, None]) * (r * k)[:, None]; uv[i, :, 0] = a * max(radii[0], 0.02) * 1.15; uv[i, :, 1] = run[i]
	i = np.arange(n - 1)[:, None] * (sides + 1) + np.arange(sides)[None]; F = np.stack([i, i + 1, i + sides + 2, i + sides + 1], -1).reshape(-1, 4)
	return V.reshape(-1, 3), F, uv.reshape(-1, 2)


def pine(seed, tall=17.0, r0=0.24, twigs=26):
	"""an old pine: a straight pillar, roots at its foot, dead branches low down that point at nothing"""
	rng = np.random.default_rng(seed); h = np.concatenate([[-0.25, 0.0, 0.06, 0.14, 0.26, 0.42, 0.65, 0.95], np.linspace(1.3, tall, 26)])
	bend = np.cumsum(rng.normal(0, 0.018, (len(h), 2)), 0) + np.outer(np.maximum(h, 0), rng.normal(0, 0.012, 2)); path = np.stack([bend[:, 0], bend[:, 1], h], 1)
	rad = r0 * (1 - 0.72 * np.clip(h / tall, 0, 1) ** 0.9); fl = 1.15 * np.exp(-np.maximum(h, 0) / 0.26)
	parts = [tube(path, rad, 26, seed * 3.1, fl, 0.09)]
	for _ in range(twigs):
		z = rng.uniform(1.4, tall * 0.62) if rng.random() < 0.8 else rng.uniform(0.8, 3); at = np.array([np.interp(z, h, path[:, 0]), np.interp(z, h, path[:, 1]), z]); an = rng.uniform(0, 6.28); L = rng.uniform(0.25, 1.9) * (0.7 + 0.6 * rng.random()); up = rng.uniform(-0.45, 0.25)
		d = np.array([math.cos(an), math.sin(an), up]); q = [at - d * 0.05]; k = 7
		for j in range(k): d = d + rng.normal(0, 0.13, 3) + np.array([0, 0, -0.03]); d /= np.linalg.norm(d); q.append(q[-1] + d * L / k)
		r = rng.uniform(0.012, 0.034) * (0.6 + 0.4 * L); parts.append(tube(q, np.linspace(r, r * 0.22, k + 1), 6, rng.uniform(0, 50), None, 0.12))
		for _ in range(int(L * 2.2)):
			j = rng.integers(2, k); e = np.array([rng.normal(), rng.normal(), rng.normal(-0.2, 0.6)]); e = e / np.linalg.norm(e) * 0.8 + d * 0.5; p = [q[j]]
			for _i in range(4): e = e + rng.normal(0, 0.16, 3); p.append(p[-1] + e / np.linalg.norm(e) * L * 0.09)
			parts.append(tube(p, np.linspace(r * 0.45, r * 0.12, 5), 4, rng.uniform(0, 50), None, 0.1))
	V, F, U, at = [], [], [], 0
	for v, f, u in parts: V.append(v); F.append(f + at); U.append(u); at += len(v)
	return np.concatenate(V), np.concatenate(F), np.concatenate(U)


def fern(seed):
	rng = np.random.default_rng(seed); V, F, H, at = [], [], [], 0; n = rng.integers(8, 13)
	for i in range(n):
		an = i / n * 6.283 + rng.uniform(-0.25, 0.25); L = rng.uniform(0.45, 0.85); up = rng.uniform(0.75, 1.15); k = 15
		p = np.zeros((k, 3)); e = up; q = np.zeros(3)
		for j in range(k): p[j] = q; q = q + np.array([math.cos(an) * math.cos(e), math.sin(an) * math.cos(e), math.sin(e)]) * L / k; e -= 0.105 + 0.02 * rng.random()
		side = np.array([-math.sin(an), math.cos(an), 0.0])
		for j in range(1, k):
			w = 0.20 * L * math.sin(math.pi * min(1, (j / k) ** 0.62 + 0.08)) * rng.uniform(0.85, 1.1); d = p[j] - p[j - 1]; d /= np.linalg.norm(d); b = 0.030 * L
			for s in (-1, 1):
				tip = p[j] + side * s * w + d * w * 0.42 - np.array([0, 0, 0.16 * w]); mid = (p[j] + tip) / 2
				V += [p[j] - d * b, p[j] + d * b, mid + d * b * 1.05 + np.array([0, 0, 0.02 * L]), mid - d * b * 0.9 + np.array([0, 0, 0.02 * L]), tip]; F += [(at, at + 1, at + 2), (at, at + 2, at + 3), (at + 3, at + 2, at + 4)]; H += [j / k * 0.7, j / k * 0.7, j / k * 0.85, j / k * 0.85, j / k]; at += 5
	return np.array(V), np.array(F), np.array(H)


def leafage(name, colour, rough=0.6):
	m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); o = n.new("ShaderNodeObjectInfo"); h = n.new("ShaderNodeHueSaturation"); h.inputs["Color"].default_value = (*colour, 1)
	r = n.new("ShaderNodeMapRange"); r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = 0.55, 1.25; l.new(o.outputs["Random"], r.inputs["Value"]); l.new(r.outputs[0], h.inputs["Value"]); l.new(h.outputs[0], b.inputs["Base Color"])
	b.inputs["Roughness"].default_value = rough; b.inputs["Subsurface Weight"].default_value = 0.0; m.use_backface_culling = False
	return m


def floor_mat():
	"""needles, wet black earth, a leaf here and there"""
	m = bpy.data.materials.new("WoodFloor"); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); g = n.new("ShaderNodeNewGeometry")
	def no(scale, detail=8, stretch=None):
		x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; x.inputs["Roughness"].default_value = 0.65; l.new(g.outputs["Position"], x.inputs["Vector"]); return x.outputs[0]
	big, mid, fine = no(0.5), no(4.5), no(38, 4); v = n.new("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 17; v.feature = "F1"; l.new(g.outputs["Position"], v.inputs["Vector"])
	c = n.new("ShaderNodeValToRGB"); e = c.color_ramp.elements; e[0].position, e[0].color = 0.30, (0.010, 0.008, 0.006, 1); e[1].position, e[1].color = 0.74, (0.105, 0.070, 0.042, 1); x = e.new(0.52); x.color = (0.042, 0.029, 0.019, 1)
	a = n.new("ShaderNodeMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = 0.55; l.new(fine, a.inputs[0]); k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = 0.48; l.new(mid, k.inputs[0]); l.new(k.outputs[0], a.inputs[2]); l.new(a.outputs[0], c.inputs[0]); l.new(c.outputs[0], b.inputs["Base Color"])
	r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = 0.36, 0.52; r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = 0.28, 0.92; l.new(big, r.inputs["Value"]); l.new(r.outputs[0], b.inputs["Roughness"])
	h = n.new("ShaderNodeMath"); h.operation = "MULTIPLY_ADD"; h.inputs[1].default_value = -0.35; l.new(v.outputs[0], h.inputs[0]); l.new(a.outputs[0], h.inputs[2]); bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 1.0; bp.inputs["Distance"].default_value = 0.05; l.new(h.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
	return m


def height(x, y):
	return 0.28 * noise.noise(Vector((x * 0.11, y * 0.11, 3))) + 0.10 * noise.noise(Vector((x * 0.42, y * 0.42, 9))) + 0.035 * noise.noise(Vector((x * 1.7, y * 1.7, 1)))


def grow(sc, work, centre, far=46.0, clear=(), seed=4, more=150, road=None, canopy=True):
	"""the wood round `centre` (Blender's metres); clear: (from, to, half width) ways where nothing stands"""
	rng = random.Random(seed); cx, cy = centre
	trunks = json.load(open(os.path.join(work, "castle", "trunks.json"))); spots = [(t[0] * S, -t[2] * S) for t in trunks]
	spots = [p for p in spots if math.hypot(p[0] - cx, p[1] - cy) < far]; own = len(spots)
	def free(x, y, gap=0.0):
		for (a, b, w) in clear:
			a, b = Vector(a), Vector(b); d = b - a; u = max(0, min(1, (Vector((x, y)) - a).dot(d) / d.length_squared))
			if (Vector((x, y)) - a - d * u).length < w + gap: return False
		return True
	tries = 0
	while len(spots) < own + more and tries < 9000:
		tries += 1; r = far * math.sqrt(rng.random()); a = rng.uniform(0, math.tau); p = (cx + r * math.cos(a), cy + r * math.sin(a))
		if all(math.hypot(p[0] - q[0], p[1] - q[1]) > 1.55 for q in spots): spots.append(p)
	spots = [p for p in spots if free(*p)]
	skin = bark(); kinds = []
	for k, (h, r, t) in enumerate(((17, 0.23, 26), (19, 0.31, 20), (15, 0.17, 34), (18, 0.26, 30), (14, 0.13, 30))):
		V, F, U = pine(11 + k, h, r, t); kinds.append(mesh("Pine%d" % k, V, [F], U, [skin]))
	for x, y in spots:
		o = bpy.data.objects.new("Pine", kinds[rng.randrange(5)]); s = rng.uniform(0.85, 1.25); o.location = (x, y, height(x, y)); o.rotation_euler = (rng.gauss(0, 0.02), rng.gauss(0, 0.02), rng.uniform(0, 6.3)); o.scale = (s, s, s); sc.collection.objects.link(o)
	# the floor
	n = 260; q = np.linspace(-far * 1.15, far * 1.15, n); q = np.sign(q) * (np.abs(q) / (far * 1.15)) ** 1.5 * far * 1.15; X, Y = np.meshgrid(q + cx, q + cy, indexing="ij"); Z = np.array([[height(X[i, j], Y[i, j]) for j in range(n)] for i in range(n)])
	i = (np.arange(n - 1)[:, None] * n + np.arange(n - 1)[None]).ravel(); o = bpy.data.objects.new("Floor", mesh("Floor", np.stack([X, Y, Z], -1).reshape(-1, 3), [np.stack([i, i + n, i + n + 1, i + 1], -1)], None, [floor_mat()])); sc.collection.objects.link(o)
	# ferns, fallen branches
	green = leafage("Fern", (0.050, 0.085, 0.026)); ferns = []
	for k in range(6): V, F, H = fern(30 + k); ferns.append(mesh("Fern%d" % k, V, [F], None, [green], True, {"up": H}))
	for _ in range(520):
		r = far * 0.8 * rng.random() ** 0.9; a = rng.uniform(0, math.tau); x, y = cx + r * math.cos(a), cy + r * math.sin(a)
		if noise.noise(Vector((x * 0.22, y * 0.22, 7))) < -0.10 or not free(x, y, -0.35): continue
		o = bpy.data.objects.new("Fern", ferns[rng.randrange(6)]); s = rng.uniform(0.7, 1.5); o.location = (x, y, height(x, y) - 0.02); o.rotation_euler = (rng.gauss(0, 0.12), rng.gauss(0, 0.12), rng.uniform(0, 6.3)); o.scale = (s, s, s); sc.collection.objects.link(o)
	for _ in range(60):
		r = far * 0.6 * rng.random(); a = rng.uniform(0, math.tau); x, y = cx + r * math.cos(a), cy + r * math.sin(a)
		if not free(x, y, 0.2): continue
		o = bpy.data.objects.new("Fallen", kinds[rng.choice((2, 4))]); s = rng.uniform(0.10, 0.32); o.location = (x, y, height(x, y) + 0.03); o.rotation_euler = (math.pi / 2 + rng.gauss(0, 0.05), 0, rng.uniform(0, 6.3)); o.scale = (s, s, s); sc.collection.objects.link(o)
	if canopy:  # the roof of needles: only its holes matter, for the moon comes through them
		r = np.random.default_rng(seed); N = 9000; c = np.stack([r.uniform(-far, far, N) + cx, r.uniform(-far, far, N) + cy, r.uniform(8.5, 15, N)], 1); c = c[[noise.noise(Vector((p[0] * 0.20, p[1] * 0.20, 2))) > -0.16 for p in c]]; N = len(c)
		u = r.normal(size=(N, 3)); u /= np.linalg.norm(u, axis=1, keepdims=True); w = np.cross(u, r.normal(size=(N, 3))); w /= np.linalg.norm(w, axis=1, keepdims=True); u, w = u * r.uniform(0.3, 1.1, (N, 1)), w * r.uniform(0.15, 0.45, (N, 1))
		V = np.stack([c - u - w, c + u - w, c + u + w, c - u + w], 1).reshape(-1, 3); o = bpy.data.objects.new("Needles", mesh("Needles", V, [np.arange(N * 4).reshape(-1, 4)], None, [leafage("Needle", (0.012, 0.020, 0.010), 0.9)], False)); sc.collection.objects.link(o); o.visible_camera = False
	print("NOTE wood:", own, "trees of the game,", len(spots), "in all", flush=True)
	return spots
