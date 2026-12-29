"""
render_road_home.py - the picture of the loading screen (2026-12-28).

One place seen from one spot, four times nearer each time: the valley with the castle under the moon, the village, the
family's house, the window with the candle and the child's wooden horse. The four pictures are the same camera with a
longer lens, so each one lies exactly inside the one before it, and the loading screen can draw back from the candle to
the castle without ever showing a blurred picture (scripts/ReplicatedFirst/TitleScreen).

The fifth (4) is the castle, nearer: behind the walls the same picture is walked INTO (the gate of the Forgotten Lands).

Run:  blender -b --factory-startup --python-exit-code 1 -P tools/blender/render_road_home.py -- <folder> <which 0..4|all> <width> <samples> [share]
(as they are in the game: all 2048 48 0.75)
Prints  FOCUS u v r  for each picture: where the window lies in the widest picture (from its left and top) and how many
times nearer it is.

Everything is made here from nothing; no picture or model is taken from anywhere. One unit is one metre.
"""
import bpy, bmesh, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bakelib as K

ARG = sys.argv[sys.argv.index("--") + 1:]
OUT, WHICH = ARG[0], ARG[1]
WIDTH = int(ARG[2]) if len(ARG) > 2 else 960
SAMPLES = int(ARG[3]) if len(ARG) > 3 else 48
LESS = float(ARG[4]) if len(ARG) > 4 else 1.0  # how wide the nearer pictures are, for the width of the first
os.makedirs(OUT, exist_ok=True)
rng = random.Random(40)

LENS = 25.0
NEARER = [1.0, 3.2, 10.2, 31.0]
CASTLE = (0.402, 0.262, 2.45)  # the fifth picture: where in the wide one the castle stands, and how many times nearer
HOUSE = Vector((9.6, 31.0, 0.0))
TURN = math.radians(-17)  # the house looks a little toward the road

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in () if K.quiet(scene) else ("OPTIX", "CUDA"):
	try:
		prefs.compute_device_type = kind
		prefs.get_devices()
		if any(d.type == kind for d in prefs.devices):
			for d in prefs.devices:
				d.use = d.type == kind
			scene.cycles.device = "GPU"
			break
	except TypeError:
		pass


# ------------------------------------------------------------------ small helpers
def nodes(mat):
	mat.use_nodes = True
	t = mat.node_tree
	return t, t.nodes, t.links


def mat(name, colour, rough=0.8, metal=0.0, scale=6.0, dark=0.45, bump=0.3, stretch=(1, 1, 1), spots=None):
	"""a plain worn surface: its colour goes from `dark` of itself to itself by a rough noise, with a matching bump"""
	m = bpy.data.materials.new(name)
	t, n, l = nodes(m)
	b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	co = n.new("ShaderNodeTexCoord")
	mp = n.new("ShaderNodeMapping")
	mp.inputs["Scale"].default_value = stretch
	l.new(co.outputs["Object"], mp.inputs[0])
	a = n.new("ShaderNodeTexNoise")
	a.inputs["Scale"].default_value = scale
	a.inputs["Detail"].default_value = 8
	a.inputs["Roughness"].default_value = 0.65
	l.new(mp.outputs[0], a.inputs["Vector"])
	r = n.new("ShaderNodeValToRGB")
	r.color_ramp.elements[0].position, r.color_ramp.elements[1].position = 0.32, 0.70
	r.color_ramp.elements[0].color = tuple(c * dark for c in colour) + (1,)
	r.color_ramp.elements[1].color = tuple(colour) + (1,)
	l.new(a.outputs[0], r.inputs[0])
	l.new(r.outputs[0], b.inputs["Base Color"])
	b.inputs["Roughness"].default_value = rough
	b.inputs["Metallic"].default_value = metal
	bp = n.new("ShaderNodeBump")
	bp.inputs["Strength"].default_value = bump
	bp.inputs["Distance"].default_value = 0.03
	l.new(a.outputs[0], bp.inputs["Height"])
	l.new(bp.outputs[0], b.inputs["Normal"])
	return m


def glow(name, colour, power):
	m = bpy.data.materials.new(name)
	t, n, l = nodes(m)
	n.clear()
	e = n.new("ShaderNodeEmission")
	e.inputs[0].default_value = tuple(colour) + (1,)
	e.inputs[1].default_value = power
	o = n.new("ShaderNodeOutputMaterial")
	l.new(e.outputs[0], o.inputs[0])
	return m


def put(name, bm, m, smooth=False, at=None):
	me = bpy.data.meshes.new(name)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	bm.to_mesh(me)
	bm.free()
	if smooth:
		me.shade_smooth()
	me.materials.append(m)
	o = bpy.data.objects.new(name, me)
	if at is not None:
		o.matrix_world = at
	scene.collection.objects.link(o)
	return o


def box(bm, size, at, turn=(0, 0, 0), warp=0.0):
	m = Matrix.Translation(at) @ Matrix.Rotation(turn[2], 4, "Z") @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X")
	vs = bmesh.ops.create_cube(bm, size=1.0)["verts"]
	for v in vs:
		p = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
		if warp:
			p += Vector([rng.uniform(-warp, warp) for _ in range(3)])
		v.co = m @ p
	return vs


def ground_height(x, y):
	"""the valley: flat round the road, folds of land beside it, the castle's hill far off"""
	far = math.hypot(x, y)
	h = 1.7 * noise.noise(Vector((x * 0.021, y * 0.021, 0.3))) + 0.5 * noise.noise(Vector((x * 0.07, y * 0.07, 7.0)))
	h *= min(1.0, max(0.0, (far - 16) / 60))
	d = math.hypot((x + 46) / 1.35, y - 285)
	hill = math.exp(-((d / 78) ** 2))
	h += 58 * hill + 7 * math.exp(-((d / 38) ** 2))
	# its sides are broken: ribs of rock running down, and hollows between them
	if hill > 0.02 and d > 34:
		a = math.atan2(y - 285, x + 46)
		rib = 1 - abs(noise.noise(Vector((a * 3.4, d * 0.012, 8.0)))) * 2.2
		crag = 1 - abs(noise.noise(Vector((x * 0.055, y * 0.055, 31.0)))) * 2.0
		h += hill * min(1.0, (d - 34) / 20) * (9.5 * (rib - 0.5) + 5.0 * (crag - 0.5))
	# dark ridges closing the valley
	h += 46 * max(0.0, (y - 330) / 260) ** 1.2 * (0.7 + 0.6 * noise.noise(Vector((x * 0.008, 4.0, 1.0))))
	h += 22 * max(0.0, (abs(x) - 120) / 160) ** 1.3 * (0.8 + 0.5 * noise.noise(Vector((3.0, y * 0.012, 1.0))))
	road = road_away(x, y)
	h *= min(1.0, 0.25 + road / 14) if y < 210 else 1.0
	h += 0.16 * math.exp(-((road - 2.6) / 0.9) ** 2) - 0.12 * math.exp(-(road / 1.7) ** 2)
	return h


ROAD = [(-0.6, -8), (0.2, 6), (1.8, 20), (1.2, 36), (-6.5, 58), (-15, 84), (-14, 116), (-26, 150), (-47, 182), (-60, 214), (-44, 238), (-36, 256)]


def road_points():
	pts = []
	for i in range(len(ROAD) - 1):
		p0 = Vector(ROAD[max(0, i - 1)])
		p1, p2 = Vector(ROAD[i]), Vector(ROAD[i + 1])
		p3 = Vector(ROAD[min(len(ROAD) - 1, i + 2)])
		for k in range(12):
			t = k / 12
			pts.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
	return pts


ROAD_PTS = road_points()
ROAD_NP = np.array([(p.x, p.y) for p in ROAD_PTS])


def road_away(x, y):
	d = ROAD_NP - np.array((x, y))
	return float(np.sqrt((d * d).sum(1).min()))


# ------------------------------------------------------------------ the ground
def land():
	bm = bmesh.new()
	lay = bm.verts.layers.float.new("road")
	# fine near the eye, coarse far away
	ys = [-6 + 0.16 * i for i in range(260)]
	while ys[-1] < 620:
		ys.append(ys[-1] + 0.16 + (ys[-1] - 35.6) * 0.021)
	cols = 260
	rows = []
	for y in ys:
		half = 14 + max(0, y + 6) * 1.12
		row = []
		for c in range(cols + 1):
			u = c / cols * 2 - 1
			x = half * (0.45 * u + 0.55 * u * abs(u))
			r = road_away(x, y)
			h = ground_height(x, y)
			if y < 60:
				h += 0.045 * noise.noise(Vector((x * 1.4, y * 1.4, 2.0))) + 0.018 * noise.noise(Vector((x * 5, y * 5, 9.0)))
				# two ruts, and hoof marks between them
				h -= 0.075 * (math.exp(-((r - 0.78) / 0.16) ** 2)) * (0.7 + 0.5 * noise.noise(Vector((x * 0.9, y * 0.9, 5.0))))
				h -= 0.03 * max(0, noise.noise(Vector((x * 3.1, y * 2.2, 13.0)))) * math.exp(-(r / 0.8) ** 2)
			v = bm.verts.new((x, y, h))
			v[lay] = r
			row.append(v)
		rows.append(row)
	for a, b in zip(rows, rows[1:]):
		for c in range(cols):
			bm.faces.new((a[c], a[c + 1], b[c + 1], b[c]))
	m = bpy.data.materials.new("Earth")
	t, n, l = nodes(m)
	b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	at = n.new("ShaderNodeAttribute")
	at.attribute_name = "road"
	co = n.new("ShaderNodeTexCoord")

	def tex(scale, detail=8, rough=0.62):
		a = n.new("ShaderNodeTexNoise")
		a.inputs["Scale"].default_value = scale
		a.inputs["Detail"].default_value = detail
		a.inputs["Roughness"].default_value = rough
		l.new(co.outputs["Object"], a.inputs["Vector"])
		return a.outputs[0]

	def ramp(x, stops):
		r = n.new("ShaderNodeValToRGB")
		e = r.color_ramp.elements
		while len(e) < len(stops):
			e.new(0.5)
		for i, (p, c) in enumerate(stops):
			e[i].position = p
			e[i].color = tuple(c) + (1,) if len(c) == 3 else c
		l.new(x, r.inputs[0])
		return r.outputs[0]

	def rng_(x, a, b_, c, d):
		r = n.new("ShaderNodeMapRange")
		r.interpolation_type = "SMOOTHSTEP"
		for k, v in zip(("From Min", "From Max", "To Min", "To Max"), (a, b_, c, d)):
			r.inputs[k].default_value = v
		l.new(x, r.inputs["Value"])
		return r.outputs[0]

	def m2(op, a, b_):
		x = n.new("ShaderNodeMath")
		x.operation = op
		for i, v in enumerate((a, b_)):
			if isinstance(v, (int, float)):
				x.inputs[i].default_value = v
			else:
				l.new(v, x.inputs[i])
		return x.outputs[0]

	big, mid, fine = tex(0.35), tex(2.3), tex(17)
	field = ramp(mid, [(0.30, (0.020, 0.017, 0.012)), (0.55, (0.060, 0.050, 0.032)), (0.75, (0.105, 0.090, 0.058))])
	mud = ramp(fine, [(0.32, (0.013, 0.009, 0.006)), (0.68, (0.040, 0.028, 0.018))])
	on = rng_(m2("ADD", at.outputs["Fac"], m2("MULTIPLY", m2("SUBTRACT", mid, 0.5), 2.2)), 1.5, 2.6, 1, 0)
	mx = n.new("ShaderNodeMix")
	mx.data_type = "RGBA"
	l.new(on, mx.inputs[0])
	l.new(field, mx.inputs[6])
	l.new(mud, mx.inputs[7])
	# water stands in the ruts and in the low places of the road
	wet = m2("MULTIPLY", rng_(big, 0.50, 0.60, 0, 1), rng_(at.outputs["Fac"], 0.95, 1.45, 1, 0))
	wet = m2("MULTIPLY", wet, rng_(mid, 0.44, 0.56, 0, 1))
	dk = n.new("ShaderNodeMix")
	dk.data_type = "RGBA"
	l.new(wet, dk.inputs[0])
	l.new(mx.outputs[2], dk.inputs[6])
	dk.inputs[7].default_value = (0.006, 0.006, 0.007, 1)
	l.new(dk.outputs[2], b.inputs["Base Color"])
	ro = n.new("ShaderNodeMix")
	ro.data_type = "FLOAT"
	l.new(wet, ro.inputs[0])
	l.new(m2("SUBTRACT", 0.90, m2("MULTIPLY", on, m2("ADD", 0.06, m2("MULTIPLY", rng_(big, 0.42, 0.60, 0, 1), 0.20)))), ro.inputs[2])
	ro.inputs[3].default_value = 0.03
	l.new(ro.outputs[0], b.inputs["Roughness"])
	sh = n.new("ShaderNodeMix")
	sh.data_type = "FLOAT"
	l.new(wet, sh.inputs[0])
	sh.inputs[2].default_value, sh.inputs[3].default_value = 0.05, 0.55
	l.new(sh.outputs[0], b.inputs["Specular IOR Level"])
	bp = n.new("ShaderNodeBump")
	l.new(m2("SUBTRACT", 1.0, wet), bp.inputs["Strength"])
	bp.inputs["Distance"].default_value = 0.05
	l.new(m2("ADD", m2("MULTIPLY", fine, 0.6), mid), bp.inputs["Height"])
	l.new(bp.outputs[0], b.inputs["Normal"])
	return put("Land", bm, m, True)


# ------------------------------------------------------------------ dead grass
def grass():
	straw = mat("Straw", (0.115, 0.092, 0.050), 0.85, scale=1.3, dark=0.35, bump=0.0)
	tufts = []
	for k in range(7):
		bm = bmesh.new()
		for _ in range(rng.randint(26, 44)):
			a, lean = rng.uniform(0, math.tau), rng.uniform(0.05, 0.75)
			tall, w = rng.uniform(0.18, 0.62), rng.uniform(0.004, 0.009)
			base = Vector((rng.gauss(0, 0.09), rng.gauss(0, 0.09), 0))
			out = Vector((math.cos(a), math.sin(a), 0))
			side = Vector((-out.y, out.x, 0)) * w
			prev = None
			for s in range(5):
				u = s / 4
				p = base + out * (lean * tall * u * u) + Vector((0, 0, tall * (u - 0.32 * lean * u * u)))
				q = (bm.verts.new(p - side * (1 - u * 0.9)), bm.verts.new(p + side * (1 - u * 0.9)))
				if prev:
					bm.faces.new((prev[0], prev[1], q[1], q[0]))
				prev = q
		me = bpy.data.meshes.new("Tuft")
		bm.to_mesh(me)
		bm.free()
		me.materials.append(straw)
		tufts.append(me)
	count = 0
	for _ in range(15000):
		y = 1.5 + 62 * rng.random() ** 1.6
		x = rng.uniform(-1, 1) * (3 + y * 0.95)
		r = road_away(x, y)
		if r < 1.9 + rng.random() * 1.1 or (r < 3.4 and rng.random() < 0.4):
			continue
		if noise.noise(Vector((x * 0.16, y * 0.16, 21))) < rng.uniform(-0.45, 0.25):
			continue
		p = (Vector((x, y, 0)) - HOUSE)
		p.rotate(Matrix.Rotation(-TURN, 3, "Z"))
		if -4.6 < p.x < 4.6 and -3.3 < p.y < 3.3:
			continue
		o = bpy.data.objects.new("t", rng.choice(tufts))
		s = rng.uniform(0.7, 1.45)
		o.location = (x, y, ground_height(x, y) - 0.02)
		o.rotation_euler = (rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), rng.uniform(0, 6.3))
		o.scale = (s, s, s * rng.uniform(0.8, 1.2))
		scene.collection.objects.link(o)
		count += 1
	print("tufts", count)


# ------------------------------------------------------------------ bare trees
def tree_mesh(seed, tall, wide=1.0):
	r = random.Random(seed)
	bm = bmesh.new()

	def limb(at, way, length, rad, level):
		steps = max(3, int(7 - level))
		sides = (9, 7, 5, 4, 3, 3)[min(level, 5)]
		ring_before, kids = None, []
		p, d = Vector(at), Vector(way).normalized()
		for s in range(steps + 1):
			u = s / steps
			ra = rad * (1 - 0.62 * u) if level < 4 else rad * (1 - 0.85 * u)
			x = d.orthogonal().normalized()
			y = d.cross(x)
			ring = [bm.verts.new(p + (x * math.cos(k / sides * math.tau) + y * math.sin(k / sides * math.tau)) * ra * r.uniform(0.86, 1.14)) for k in range(sides)]
			if ring_before:
				for k in range(sides):
					bm.faces.new((ring_before[k], ring_before[(k + 1) % sides], ring[(k + 1) % sides], ring[k]))
			ring_before = ring
			if s < steps:
				if level < 5 and s >= (2 if level == 0 else 1):
					for _ in range(r.choice((1, 1, 2)) if level < 3 else r.choice((1, 2))):
						kids.append((p.copy(), d.copy(), u, ra))
				d = (d + Vector((r.gauss(0, 0.17), r.gauss(0, 0.17), r.gauss(0.03 if level else 0.0, 0.13))) * (0.6 if level == 0 else 1.15)).normalized()
				p = p + d * (length / steps)
		kids.append((p.copy(), d.copy(), 1.0, rad * 0.4))
		for (kp, kd, u, ra) in kids:
			if level >= 5 or length < 0.12:
				continue
			side = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0.15, 0.5))).normalized()
			turn = r.uniform(0.55, 1.15)
			nd = (kd * math.cos(turn) + side * math.sin(turn) * wide).normalized()
			limb(kp, nd, length * r.uniform(0.42, 0.70) * (1 - 0.35 * u), min(ra * 0.72, rad * 0.62), level + 1)

	limb((0, 0, -0.3), (r.gauss(0, 0.07), r.gauss(0, 0.07), 1), tall * 0.46, tall * 0.034, 0)
	me = bpy.data.meshes.new("Tree")
	bm.to_mesh(me)
	bm.free()
	me.shade_smooth()
	return me


def trees():
	bark = mat("Bark", (0.050, 0.040, 0.032), 0.9, scale=5, dark=0.3, bump=0.9, stretch=(3, 3, 0.7))
	kinds = [tree_mesh(3 + k, t, w) for k, (t, w) in enumerate(((13, 1.1), (10, 1.0), (15, 0.9), (8, 1.25)))]
	for me in kinds:
		me.materials.append(bark)
		print("tree faces", len(me.polygons))
	spots = [(-7.6, 13.5, 0, 0.92, 2.3), (17.8, 37.5, 2, 0.9, 0.4), (-15, 31, 1, 1.0, 1.0), (26, 27, 1, 0.95, 4.0), (-24, 45, 2, 0.9, 5.0)]
	for _ in range(330):
		y = rng.uniform(44, 320)
		x = rng.uniform(-1, 1) * (10 + y * 0.85)
		if road_away(x, y) < 6 or math.hypot((x + 46) / 1.2, y - 285) < 54:
			continue
		if rng.random() < 0.45 and noise.noise(Vector((x * 0.02, y * 0.02, 33))) < 0:
			continue
		spots.append((x, y, rng.randrange(4), rng.uniform(0.6, 1.1), rng.uniform(0, 6.3)))
	for _ in range(420):  # the wood on the castle's hill, thin toward the walls
		a, d = rng.uniform(-math.pi, 0.15), rng.uniform(56, 128)
		x, y = -46 + 1.3 * d * math.cos(a), 285 + d * math.sin(a)
		if road_away(x, y) < 5 or rng.random() > (d - 44) / 60 or noise.noise(Vector((x * 0.035, y * 0.035, 3))) < -0.12:
			continue
		spots.append((x, y, rng.randrange(4), rng.uniform(0.45, 0.95), rng.uniform(0, 6.3)))
	for (x, y, k, s, a) in spots:
		o = bpy.data.objects.new("Tree", kinds[k])
		o.location = (x, y, ground_height(x, y))
		o.rotation_euler = (0, 0, a)
		o.scale = (s, s, s)
		scene.collection.objects.link(o)


# ------------------------------------------------------------------ houses
PLASTER = OAK = SHINGLE = STONE = IRON = None


def shingles(bm, half, eave, ridge, run, gone=0.0, seed=1):
	"""both slopes of a gable roof, board by board. half: half the length; run: from the eave out to the ridge"""
	r = random.Random(seed)
	rise = ridge - eave
	slope = math.hypot(rise, run)
	a = math.atan2(rise, run)
	rows = int(slope / 0.21)
	for side in (-1, 1):
		for i in range(rows + 1):
			u = i / rows
			x = -half + r.uniform(-0.1, 0)
			while x < half:
				w = r.uniform(0.11, 0.24)
				if gone and noise.noise(Vector((x * 0.55, u * 3.0 * side, seed * 3.1))) > 0.42 - gone:
					x += w
					continue
				y = side * (run * (1 - u))
				z = eave + rise * u
				sag = -0.13 * math.cos(x / half * math.pi / 2) * (0.3 + 0.7 * u)
				box(bm, (w - 0.012, 0.40 * r.uniform(0.9, 1.12), 0.020), (x + w / 2, y, z + sag + 0.03 + r.uniform(0, 0.016)), (side * (-a) + r.gauss(0, 0.025), r.gauss(0, 0.02), r.gauss(0, 0.028)))
				x += w


def house(at, turn, half=3.7, deep=2.55, wall=2.55, ridge=5.5, gone=0.0, seed=1, home=False):
	r = random.Random(seed)
	world = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z")
	# walls: plaster, with a hole for each window and the door (front is -Y)
	bm = bmesh.new()
	holes = [(1.45, 1.52, 0.86, 0.98), (-0.55, 1.02, 0.98, 2.04)] if home else [(1.5, 1.45, 0.8, 0.9), (-0.8, 1.0, 0.95, 2.0)]
	if home:
		holes.append((-2.45, 1.52, 0.72, 0.86))

	def panel(x0, x1, z0, z1):
		if x1 - x0 > 0.01 and z1 - z0 > 0.01:
			box(bm, (x1 - x0, 0.20, z1 - z0), ((x0 + x1) / 2, -deep, (z0 + z1) / 2))
	xs = sorted([(cx - w / 2, cx + w / 2, cz - h / 2, cz + h / 2) for (cx, cz, w, h) in holes])
	x = -half
	for (a, b, c, d) in xs:
		panel(x, a, 0, wall)
		panel(a, b, 0, c)
		panel(a, b, d, wall)
		x = b
	panel(x, half, 0, wall)
	box(bm, (2 * half, 0.2, wall), (0, deep, wall / 2))
	for s in (-1, 1):
		box(bm, (0.2, 2 * deep, wall), (s * half, 0, wall / 2))
		f = [bm.verts.new((s * (half - o), y, z)) for o in (0, 0.18) for (y, z) in ((-deep, wall), (deep, wall), (0, ridge - 0.12))]
		bm.faces.new(f[:3])
		bm.faces.new(f[3:])
	put("Walls", bm, PLASTER, at=world)
	# stone foot
	bm = bmesh.new()
	x = -half - 0.1
	while x < half + 0.1:
		w = r.uniform(0.25, 0.5)
		for k in range(2):
			box(bm, (w - 0.02, 0.3, 0.2), (x + w / 2, -deep - 0.06, 0.06 + k * 0.2), (r.gauss(0, 0.04), r.gauss(0, 0.03), r.gauss(0, 0.05)), 0.018)
		x += w
	y = -deep
	while y < deep:
		w = r.uniform(0.25, 0.5)
		for s in (-1, 1):
			for k in range(2):
				box(bm, (0.3, w - 0.02, 0.2), (s * (half + 0.06), y + w / 2, 0.06 + k * 0.2), (r.gauss(0, 0.04), r.gauss(0, 0.03), r.gauss(0, 0.05)), 0.018)
		y += w
	o = put("Foot", bm, STONE, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.03, 2
	# timbers
	bm = bmesh.new()
	F = -deep - 0.115
	def beam(x0, z0, x1, z1, w=0.17, t=0.09, y=F):
		dx, dz = x1 - x0, z1 - z0
		box(bm, (math.hypot(dx, dz) + 0.04, t, w * r.uniform(0.9, 1.1)), ((x0 + x1) / 2, y, (z0 + z1) / 2), (0, -math.atan2(dz, dx), r.gauss(0, 0.004)), 0.007)
	beam(-half, 0.46, half, 0.46)
	beam(-half, wall - 0.08, half, wall - 0.08, 0.2)
	for x in (-half + 0.09, -1.62 if home else -1.7, 0.42, half - 0.09, 2.36):
		beam(x, 0.46, x, wall)
	beam(-half + 0.1, 0.6, -half + 0.95, wall - 0.2)
	beam(half - 0.1, 0.6, half - 0.95, wall - 0.2)
	for (cx, cz, w, h) in holes[:1] + holes[2:]:
		beam(cx - w / 2 - 0.09, cz - h / 2 - 0.06, cx + w / 2 + 0.09, cz - h / 2 - 0.06, 0.13, 0.13, F - 0.02)
		beam(cx - w / 2 - 0.09, cz + h / 2 + 0.06, cx + w / 2 + 0.09, cz + h / 2 + 0.06, 0.13, 0.12, F - 0.01)
		beam(cx - w / 2 - 0.05, cz - h / 2, cx - w / 2 - 0.05, cz + h / 2, 0.10, 0.12, F - 0.01)
		beam(cx + w / 2 + 0.05, cz - h / 2, cx + w / 2 + 0.05, cz + h / 2, 0.10, 0.12, F - 0.01)
	(cx, cz, w, h) = holes[1]
	beam(cx - w / 2 - 0.07, 0, cx - w / 2 - 0.07, h + 0.06, 0.15, 0.14, F - 0.02)
	beam(cx + w / 2 + 0.07, 0, cx + w / 2 + 0.07, h + 0.06, 0.15, 0.14, F - 0.02)
	beam(cx - w / 2 - 0.2, h + 0.08, cx + w / 2 + 0.2, h + 0.08, 0.18, 0.16, F - 0.02)
	# rafters, and the ends of them under the eave
	n = 9
	rise, run = ridge - wall, deep + 0.45
	ang = math.atan2(rise, run)
	low = wall - 0.45 * math.tan(ang) + 0.18
	for i in range(n):
		x = -half - 0.28 + (2 * half + 0.56) * i / (n - 1)
		for s in (-1, 1):
			box(bm, (0.11, math.hypot(rise, run) + 0.1, 0.13), (x, s * run / 2, (low + ridge) / 2 - 0.02), (s * -ang, 0, r.gauss(0, 0.01)), 0.006)
	for s in (-1, 1):  # the gable's own frame
		box(bm, (0.09, 2 * deep, 0.17), (s * (half + 0.11), 0, wall - 0.05), warp=0.006)
		box(bm, (0.09, 0.15, ridge - wall), (s * (half + 0.11), 0, (ridge + wall) / 2 - 0.1), warp=0.006)
	o = put("Timber", bm, OAK, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.012, 2
	bm = bmesh.new()
	shingles(bm, half + 0.36, low + 0.1, ridge + 0.12, run + 0.06, gone, seed)
	x = -half - 0.36
	while x < half + 0.36 and not gone:
		w = r.uniform(0.3, 0.45)
		for s in (-1, 1):
			box(bm, (w, 0.20, 0.025), (x + w / 2, s * 0.075, ridge + 0.12 - 0.13 * math.cos(x / half * math.pi / 2) + 0.04), (s * -0.75, 0, 0))
		x += w
	put("Roof", bm, SHINGLE, at=world)
	# the chimney, of field stone
	bm = bmesh.new()
	cx, cy = (-half + 1.0, 0.75)
	for k in range(17):
		z = wall + 0.4 + k * 0.17
		for (sx, sy, lx, ly) in ((-0.24, 0, 0.26, 0.74), (0.24, 0, 0.26, 0.74), (0, -0.27, 0.3, 0.24), (0, 0.27, 0.3, 0.24)):
			box(bm, (lx * r.uniform(0.9, 1.1), ly * r.uniform(0.9, 1.05), 0.158), (cx + sx, cy + sy, z), (r.gauss(0, 0.03), r.gauss(0, 0.03), r.gauss(0, 0.06)), 0.018)
	o = put("Chimney", bm, STONE, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.03, 2
	return world, holes, deep


def window(world, hole, deep):
	"""the window with the light: a wooden cross with six old panes, a deep sill, the candle, the horse on wheels"""
	(cx, cz, w, h) = hole
	F = -deep
	bm = bmesh.new()
	cols, rows = 2, 3
	yo = F + 0.03
	for i in range(cols + 1):
		box(bm, (0.026 if 0 < i < cols else 0.05, 0.026, h), (cx - w / 2 + w * i / cols, yo, cz), (0, rng.gauss(0, 0.006), 0))
	for j in range(rows + 1):
		box(bm, (w, 0.026, 0.024 if 0 < j < rows else 0.05), (cx, yo, cz - h / 2 + h * j / rows), (0, rng.gauss(0, 0.005), 0))
	o = put("Leads", bm, OAK, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.004, 2
	# old glass: thick, a little green, uneven; three panes are gone
	g = bpy.data.materials.new("Glass")
	t, n, l = nodes(g)
	b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	b.inputs["Base Color"].default_value = (0.90, 0.95, 0.90, 1)
	b.inputs["Roughness"].default_value = 0.045
	b.inputs["Transmission Weight"].default_value = 1.0
	b.inputs["IOR"].default_value = 1.12
	no = n.new("ShaderNodeTexNoise")
	no.inputs["Scale"].default_value = 9
	bp = n.new("ShaderNodeBump")
	bp.inputs["Strength"].default_value = 0.10
	bp.inputs["Distance"].default_value = 0.01
	l.new(no.outputs[0], bp.inputs["Height"])
	l.new(bp.outputs[0], b.inputs["Normal"])
	bm = bmesh.new()
	gone = {(1, 2)}
	for i in range(cols):
		for j in range(rows):
			if (i, j) in gone:
				continue
			box(bm, (w / cols - 0.008, 0.005, h / rows - 0.008), (cx - w / 2 + w * (i + 0.5) / cols, yo, cz - h / 2 + h * (j + 0.5) / rows), (rng.gauss(0, 0.022), 0, rng.gauss(0, 0.022)))
	put("Panes", bm, g, at=world)
	# the reveal and the sill
	bm = bmesh.new()
	box(bm, (w + 0.1, 0.42, 0.06), (cx, F + 0.22, cz - h / 2 - 0.03), warp=0.004)
	for s in (-1, 1):
		box(bm, (0.05, 0.36, h + 0.04), (cx + s * (w / 2 + 0.025), F + 0.21, cz))
	box(bm, (w + 0.1, 0.36, 0.05), (cx, F + 0.21, cz + h / 2 + 0.025))
	o = put("Reveal", bm, OAK, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.008, 2
	sill = cz - h / 2
	# the candle: a stub, run down on one side, on a clay saucer
	wax = bpy.data.materials.new("Wax")
	t, n, l = nodes(wax)
	b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	b.inputs["Base Color"].default_value = (0.60, 0.49, 0.33, 1)
	b.inputs["Roughness"].default_value = 0.42
	b.inputs["Subsurface Weight"].default_value = 0.7
	b.inputs["Subsurface Radius"].default_value = (0.03, 0.014, 0.006)
	b.inputs["Emission Color"].default_value = (1.0, 0.50, 0.17, 1)
	b.inputs["Emission Strength"].default_value = 0.05
	kx, ky = cx - 0.150, F + 0.135
	bm = bmesh.new()
	rows_, seg = [], 28
	prof = [(0.0, 0.034), (0.01, 0.031), (0.05, 0.028), (0.12, 0.0275), (0.150, 0.0265), (0.157, 0.023), (0.153, 0.013), (0.150, 0.0)]
	for (z, ra) in prof:
		ring = []
		for k in range(seg):
			a = k / seg * math.tau
			run_ = max(0, math.cos(a - 0.9)) ** 6
			ring.append(bm.verts.new((kx + math.cos(a) * ra * (1 + 0.20 * run_ + 0.06 * math.sin(3 * a)), ky + math.sin(a) * ra * (1 + 0.20 * run_), sill + 0.012 + z * (1 - 0.10 * run_))))
		rows_.append(ring)
	for a, c in zip(rows_, rows_[1:]):
		for k in range(seg):
			bm.faces.new((a[k], a[(k + 1) % seg], c[(k + 1) % seg], c[k]))
	for (dx, dy, dz, ra) in ((0.026, -0.018, 0.09, 0.006), (0.020, -0.024, 0.055, 0.007), (-0.012, -0.029, 0.11, 0.005), (0.031, -0.004, 0.03, 0.008)):
		vs = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=ra)["verts"]
		for v in vs:
			v.co = Vector((v.co.x, v.co.y, v.co.z * 4.2)) + Vector((kx + dx, ky + dy, sill + dz))
	put("Candle", bm, wax, True, world)
	clay = mat("Clay", (0.22, 0.10, 0.052), 0.7, 0, 40, 0.5, 0.2)
	bm = bmesh.new()
	rows_ = []
	for (ra, z) in ((0.0, 0.004), (0.05, 0.004), (0.066, 0.018), (0.072, 0.020), (0.070, 0.012), (0.045, 0.0), (0, 0)):
		rows_.append([bm.verts.new((kx + math.cos(k / 32 * math.tau) * ra, ky + math.sin(k / 32 * math.tau) * ra, sill + z)) for k in range(32)])
	for a, c in zip(rows_, rows_[1:]):
		for k in range(32):
			bm.faces.new((a[k], a[(k + 1) % 32], c[(k + 1) % 32], c[k]))
	put("Saucer", bm, clay, True, world)
	# the flame
	fl = bpy.data.materials.new("Flame")
	t, n, l = nodes(fl)
	n.clear()
	e = n.new("ShaderNodeEmission")
	co = n.new("ShaderNodeTexCoord")
	sp = n.new("ShaderNodeSeparateXYZ")
	l.new(co.outputs["Generated"], sp.inputs[0])
	rp = n.new("ShaderNodeValToRGB")
	els = rp.color_ramp.elements
	els[0].position, els[0].color = 0.0, (0.05, 0.12, 0.9, 1)
	els[1].position, els[1].color = 1.0, (1.0, 0.36, 0.05, 1)
	for p, c in ((0.16, (0.85, 0.36, 0.10, 1)), (0.36, (1.0, 0.80, 0.42, 1)), (0.70, (1.0, 0.66, 0.24, 1))):
		x = els.new(p)
		x.color = c
	l.new(sp.outputs[2], rp.inputs[0])
	l.new(rp.outputs[0], e.inputs[0])
	e.inputs[1].default_value = 11
	o = n.new("ShaderNodeOutputMaterial")
	l.new(e.outputs[0], o.inputs[0])
	bm = bmesh.new()
	rows_ = []
	for i in range(15):
		u = i / 14
		ra = 0.0125 * (math.sin(math.pi * min(1, u * 0.92 + 0.08) ** 0.72)) * (1 - 0.25 * u) + 0.0003
		rows_.append([bm.verts.new((kx + 0.004 * u * u + math.cos(k / 16 * math.tau) * ra, ky + math.sin(k / 16 * math.tau) * ra, sill + 0.172 + 0.072 * u)) for k in range(16)])
	for a, c in zip(rows_, rows_[1:]):
		for k in range(16):
			bm.faces.new((a[k], a[(k + 1) % 16], c[(k + 1) % 16], c[k]))
	flame = put("Flame", bm, fl, True, world)
	flame.visible_shadow = False
	bm = bmesh.new()
	box(bm, (0.003, 0.003, 0.018), (kx, ky, sill + 0.170))
	put("Wick", bm, mat("Black", (0.01, 0.01, 0.01), 1), at=world)
	d = bpy.data.lights.new("Candle", "POINT")
	d.color, d.energy, d.shadow_soft_size = (1.0, 0.52, 0.19), 15.0, 0.012
	lo = bpy.data.objects.new("Candle", d)
	lo.matrix_world = world @ Matrix.Translation((kx + 0.002, ky, sill + 0.215))
	scene.collection.objects.link(lo)
	# embers in the hearth, out of sight: the far wall of the room is just seen, and the bars of the window stand dark before it
	d = bpy.data.lights.new("Embers", "POINT")
	d.color, d.energy, d.shadow_soft_size = (1.0, 0.40, 0.13), 34.0, 0.22
	eo = bpy.data.objects.new("Embers", d)
	eo.matrix_world = world @ Matrix.Translation((cx - 1.15, 0.35, 0.75))
	eo.visible_glossy = eo.visible_transmission = False
	scene.collection.objects.link(eo)
	# the room behind: boards, a beam, the back of a chair
	bm = bmesh.new()
	for i in range(18):
		box(bm, (0.24, 0.05, 2.6), (-2.1 + 0.25 * i + 0.4, 1.4, 1.25), (0, 0, rng.gauss(0, 0.012)))
	for i in range(5):
		box(bm, (5.0, 0.2, 0.2), (0.6, -1.9 + 0.8 * i, 2.42), warp=0.01)
	for s in (-1, 1):
		box(bm, (0.045, 0.045, 1.05), (cx + 0.30 + s * 0.19, -1.15, 0.95), (0.05, s * 0.02, 0.3))
	for z in (1.05, 1.24, 1.42):
		box(bm, (0.40, 0.02, 0.09), (cx + 0.30, -1.17 + 0.02, z), (0.05, 0, 0.3))
	put("Room", bm, OAK, at=world)
	# the horse on wheels: cut with a knife out of one board, painted once
	toy(world @ Matrix.Translation((cx + 0.150, F + 0.265, sill)) @ Matrix.Rotation(math.radians(196), 4, "Z"))


def toy(at):
	wood = mat("ToyWood", (0.42, 0.235, 0.10), 0.55, 0, 22, 0.42, 0.25, (1, 1, 5))
	red = mat("ToyPaint", (0.26, 0.050, 0.028), 0.5, 0, 34, 0.30, 0.25)
	shape = [(-0.080, 0.150), (-0.100, 0.143), (-0.109, 0.118), (-0.106, 0.086), (-0.097, 0.088), (-0.093, 0.114), (-0.086, 0.110), (-0.083, 0.070), (-0.090, 0.030), (-0.065, 0.030), (-0.057, 0.066), (-0.040, 0.083),
		(0.018, 0.085), (0.033, 0.070), (0.036, 0.030), (0.061, 0.030), (0.062, 0.080), (0.072, 0.112), (0.083, 0.138), (0.093, 0.158), (0.104, 0.158), (0.127, 0.141), (0.139, 0.148), (0.138, 0.164),
		(0.115, 0.195), (0.110, 0.218), (0.098, 0.203), (0.086, 0.203), (0.066, 0.186), (0.050, 0.163), (0.030, 0.147), (-0.006, 0.139), (-0.050, 0.141)]
	bm = bmesh.new()
	rings = []
	for (y, grow) in ((-0.021, 0.93), (-0.015, 1.0), (0.015, 1.0), (0.021, 0.93)):
		c = Vector((0.0, 0.11))
		rings.append([bm.verts.new((c.x + (x - c.x) * grow, y, c.y + (z - c.y) * grow)) for (x, z) in shape])
	for a, b in zip(rings, rings[1:]):
		for k in range(len(shape)):
			bm.faces.new((a[k], a[(k + 1) % len(shape)], b[(k + 1) % len(shape)], b[k]))
	bm.faces.new(rings[0])
	bm.faces.new(rings[-1][::-1])
	bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
	put("Horse", bm, wood, at=at)
	bm = bmesh.new()
	box(bm, (0.22, 0.066, 0.014), (-0.004, 0, 0.026), warp=0.0008)
	o = put("Board", bm, wood, at=at)
	bm = bmesh.new()
	for x in (-0.075, 0.066):
		for s in (-1, 1):
			vs = bmesh.ops.create_cone(bm, cap_ends=True, segments=26, radius1=0.022, radius2=0.022, depth=0.011)["verts"]
			for v in vs:
				v.co = Matrix.Translation((x, s * 0.041, 0.022)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ v.co
	# a painted band for a saddle, a bridle, an eye
	box(bm, (0.046, 0.0445, 0.058), (-0.012, 0, 0.114))
	box(bm, (0.007, 0.0440, 0.034), (0.112, 0, 0.160), (0, -0.55, 0))
	box(bm, (0.058, 0.0440, 0.006), (0.092, 0, 0.176), (0, 0.62, 0))
	put("Wheels", bm, red, at=at)
	bm = bmesh.new()
	for s in (-1, 1):
		vs = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.0042)["verts"]
		for v in vs:
			v.co = v.co + Vector((0.104, s * 0.0205, 0.186))
	# the mane, cut into the wood and blacked
	for i in range(7):
		u = i / 6
		box(bm, (0.016, 0.0445, 0.006), (0.083 - 0.045 * u, 0, 0.196 - 0.040 * u - 0.006 * math.sin(u * math.pi)), (0, -0.55, 0))
	put("Mane", bm, mat("Soot", (0.022, 0.016, 0.013), 0.8), at=at)
	bm = bmesh.new()  # a string, lost over the edge of the sill
	prev = None
	for i in range(15):
		u = i / 14
		p = Vector((0.105 + 0.075 * u, -0.03 - 0.05 * math.sin(u * 2.6), 0.030 - 0.027 * min(1, u * 3) + 0.001))
		q = [bm.verts.new(p + Vector((0, math.cos(k / 5 * math.tau), math.sin(k / 5 * math.tau))) * 0.0013) for k in range(5)]
		if prev:
			for k in range(5):
				bm.faces.new((prev[k], prev[(k + 1) % 5], q[(k + 1) % 5], q[k]))
		prev = q
	put("String", bm, mat("Hemp", (0.30, 0.24, 0.15), 0.9), at=at)


def door(world, hole, deep):
	(cx, cz, w, h) = hole
	bm = bmesh.new()
	n = 5
	for i in range(n):
		box(bm, (w / n - 0.008, 0.05, h - 0.02), (cx - w / 2 + w * (i + 0.5) / n, -deep + 0.03, h / 2 + 0.02), (0, rng.gauss(0, 0.003), 0), 0.003)
	o = put("Door", bm, OAK, at=world)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.008, 2
	bm = bmesh.new()
	for z in (0.45, 1.6):
		box(bm, (w * 0.82, 0.012, 0.055), (cx - 0.05, -deep - 0.004, z))
	vs = bmesh.ops.create_cone(bm, cap_ends=False, segments=20, radius1=0.055, radius2=0.055, depth=0.014)["verts"]
	for v in vs:
		v.co = Matrix.Translation((cx + w * 0.34, -deep - 0.012, 1.02)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ v.co
	put("Iron", bm, IRON, at=world)


# ------------------------------------------------------------------ the castle on its hill
def castle():
	c = Vector((-46, 285, 0))
	base = ground_height(c.x, c.y)
	bm = bmesh.new()
	lit, slits = bmesh.new(), bmesh.new()
	DEEP = base - 48  # how far down into the hill the walls go

	def tower(x, y, ra, tall, cone=0.0, seg=22, foot=-9.0):
		z0 = base + foot
		rows = []
		belt = z0 + tall * 0.64
		for (r_, z) in ((ra * 1.20, DEEP), (ra * 1.05, base - 3), (ra, base + 3), (ra, belt), (ra * 1.05, belt + 0.2), (ra * 1.05, belt + 0.8), (ra, belt + 1.0), (ra, z0 + tall), (ra * 1.17, z0 + tall + 1.2), (ra * 1.17, z0 + tall + 3.0)):
			rows.append([bm.verts.new((x + math.cos(k / seg * math.tau) * r_, y + math.sin(k / seg * math.tau) * r_, z)) for k in range(seg)])
		for a, b in zip(rows, rows[1:]):
			for k in range(seg):
				bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
		bm.faces.new(rows[-1])
		top = z0 + tall + 3.0
		for k in range(0, seg, 2):
			if rng.random() < 0.10:
				continue
			a = (k + 0.5) / seg * math.tau
			box(bm, (0.9, ra * 1.17 * math.tau / seg, 1.3), (x + math.cos(a) * ra * 1.10, y + math.sin(a) * ra * 1.10, top + 0.6), (0, 0, a))
		if cone:
			tip = bm.verts.new((x + rng.uniform(-0.4, 0.4), y, top + 0.6 + cone))
			ring = [bm.verts.new((x + math.cos(k / seg * math.tau) * ra * 1.06, y + math.sin(k / seg * math.tau) * ra * 1.06, top + 0.5)) for k in range(seg)]
			for k in range(seg):
				bm.faces.new((ring[k], ring[(k + 1) % seg], tip))
			bm.faces.new(ring)
		for k in range(seg):  # the stones that carry the overhang
			a = k / seg * math.tau
			box(bm, (0.5, 0.42, 1.3), (x + math.cos(a) * ra * 1.09, y + math.sin(a) * ra * 1.09, z0 + tall + 0.35), (0, 0, a))
		for u in (0.34, 0.50, 0.76, 0.88):
			if rng.random() < 0.75:
				a = -math.pi / 2 + rng.uniform(-0.9, 0.9)
				box(slits, (0.12, 0.42, 2.2), (x + math.cos(a) * (ra + 0.02), y + math.sin(a) * (ra + 0.02), z0 + tall * u), (0, 0, a))
		for _ in range(2):
			if rng.random() < 0.55:
				a = -math.pi / 2 + rng.uniform(-0.8, 0.8)
				z = z0 + tall * rng.uniform(0.55, 0.92)
				box(lit, (0.12, 0.75, 1.9), (x + math.cos(a) * (ra + 0.02), y + math.sin(a) * (ra + 0.02), z), (0, 0, a))

	def wall(x0, y0, x1, y1, tall, foot=-9.0):
		d = math.hypot(x1 - x0, y1 - y0)
		a = math.atan2(y1 - y0, x1 - x0)
		z0 = base + foot
		box(bm, (d, 3.0, z0 + tall - DEEP), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + tall + DEEP) / 2), (0, 0, a))
		box(bm, (d, 3.7, 0.7), ((x0 + x1) / 2, (y0 + y1) / 2, z0 + tall - 2.6), (0, 0, a))
		for i in range(1, int(d / 7.5)):  # what holds the wall up from outside
			u = i / int(d / 7.5)
			px, py = x0 + (x1 - x0) * u + math.sin(a) * 2.0, y0 + (y1 - y0) * u - math.cos(a) * 2.0
			box(bm, (1.7, 2.0, z0 + tall - 6 - DEEP), (px, py, (z0 + tall - 6 + DEEP) / 2), (0, 0, a))
		n = int(d / 2.1)
		for i in range(n):
			if rng.random() < 0.12:
				continue
			u = (i + 0.5) / n
			box(bm, (1.15, 0.8, 1.4), (x0 + (x1 - x0) * u + math.sin(a) * 1.1, y0 + (y1 - y0) * u - math.cos(a) * 1.1, z0 + tall + 0.65), (0, 0, a))

	x, y = c.x, c.y
	front = [(-39, -16), (-15, -24), (13, -24), (37, -15)]
	for i, (a, b) in enumerate(front):
		tower(x + a, y + b, 5.4 if i in (0, 3) else 4.9, 33 if i in (0, 3) else 30, 15 if i in (0, 3) else 13)
	for (a, b) in zip(front, front[1:]):
		wall(x + a[0], y + a[1], x + b[0], y + b[1], 21)
	for (a, b, h) in ((-44, 22, 27), (42, 24, 29), (-30, 52, 30), (30, 54, 27)):
		tower(x + a, y + b, 5.0, h, 12 if h > 27 else 0)
	wall(x - 39, y - 16, x - 44, y + 22, 21)
	wall(x + 37, y - 15, x + 42, y + 24, 21)
	# the keep: square, tall, with corner turrets and one spire above it all
	box(bm, (25, 22, 60), (x - 2, y + 14, base - 9 + 30))
	for z in (26, 41):
		box(bm, (26, 23, 0.9), (x - 2, y + 14, base + z))
	for a in (-10.2, -3.6, 3.6, 10.2):
		box(bm, (1.8, 1.6, 48), (x - 2 + a, y + 2.6, base + 24))
	# the great hall behind its tall windows: a fire still burns in there
	for a in (-6.9, 0, 6.9):
		for s in (-0.95, 0.95):
			box(lit if a <= 0 else slits, (1.05, 0.3, 6.2), (x - 2 + a + s, y + 2.95, base + 33))
			box(lit if a <= 0 else slits, (0.74, 0.3, 0.74), (x - 2 + a + s, y + 2.95, base + 36.1), (0, math.pi / 4, 0))
	# the gatehouse between the two middle towers, and the fire in its arch
	box(bm, (14, 7, 29 + 48), (x - 1, y - 25, base + 19 - (29 + 48) / 2))
	for i in range(5):
		box(bm, (1.5, 1.0, 1.6), (x - 6.6 + 2.8 * i, y - 28.2, base + 19.7))
	ag = bmesh.new()
	pts = [(-2.9, 0), (2.9, 0), (2.9, 5.4), (2.3, 7.4), (1.2, 8.9), (0, 9.7), (-1.2, 8.9), (-2.3, 7.4), (-2.9, 5.4)]
	ag.faces.new([ag.verts.new((x - 1 + a, y - 28.6, base - 4.5 + b)) for a, b in pts])
	put("GateFire", ag, glow("GateGlow", (1.0, 0.40, 0.11), 1.7))
	for i in range(6):
		box(bm, (0.22, 0.22, 10), (x - 1 - 2.5 + i, y - 28.8, base))
	for i in range(5):
		box(bm, (5.8, 0.22, 0.22), (x - 1, y - 28.8, base - 2.8 + 2 * i))
	d = bpy.data.lights.new("GateLight", "POINT")
	d.color, d.energy, d.shadow_soft_size = (1.0, 0.45, 0.15), 6500, 1.5
	lo = bpy.data.objects.new("GateLight", d)
	lo.location = (x - 1, y - 32, base - 1)
	scene.collection.objects.link(lo)
	# broken rock under the walls
	rocks = bmesh.new()
	for _ in range(90):
		a, far = rng.uniform(-math.pi, 0.1), rng.uniform(40, 66)
		rx, ry, big = x + 1.12 * far * math.cos(a), y + 6 + far * math.sin(a), rng.uniform(1.6, 6.2)
		if road_away(rx, ry) < big + 3:
			continue
		seedv = Vector((rng.random() * 90, rng.random() * 90, 0))
		for v in bmesh.ops.create_icosphere(rocks, subdivisions=4, radius=1.0)["verts"]:
			k = 1 + 0.60 * noise.noise(v.co * 1.3 + seedv) + 0.34 * abs(noise.noise(v.co * 2.9 + seedv)) + 0.13 * noise.noise(v.co * 7.5 + seedv)
			v.co = Vector((v.co.x * big * k, v.co.y * big * k * 0.8, v.co.z * big * k * 0.85)) + Vector((rx, ry, ground_height(rx, ry) + big * 0.1))
	put("Rocks", rocks, STONE, True)
	for (a, b) in ((-14.5, 3), (10.5, 3), (-14.5, 25), (10.5, 25)):
		tower(x + a, y + b, 3.1, 62, 13, 16)
	tower(x - 2, y + 15, 5.4, 78, 26, 20)
	for i in range(7):
		box(lit, (0.9, 0.2, 2.3), (x - 11 + 3.0 * i, y + 2.9, base + 30 + (i % 2) * 9)) if rng.random() < 0.45 else None
	st = mat("CastleStone", (0.16, 0.155, 0.150), 0.9, scale=0.28, dark=0.45, bump=1.0)
	for nd in st.node_tree.nodes:
		if nd.type == "BUMP":
			nd.inputs["Distance"].default_value = 0.6
	put("Castle", bm, st)
	put("CastleFires", lit, glow("Fires", (1.0, 0.36, 0.09), 13))
	put("Slits", slits, mat("Hole", (0.004, 0.004, 0.005), 1.0, bump=0.0))


# ------------------------------------------------------------------ somebody on the road, with a lantern
def walker(at, look):
	w = Matrix.Translation(at) @ Matrix.Rotation(look, 4, "Z")
	cloth = mat("Cloak", (0.055, 0.042, 0.034), 0.95, scale=9, dark=0.4, bump=0.6)
	bm = bmesh.new()
	seg = 72
	prof = [(0.16, 0.37), (0.34, 0.345), (0.62, 0.30), (0.92, 0.262), (1.20, 0.245), (1.36, 0.232), (1.455, 0.165), (1.50, 0.112), (1.56, 0.126), (1.66, 0.138), (1.76, 0.122), (1.83, 0.075), (1.862, 0.0)]
	rows = []
	for i, (z, r_) in enumerate(prof):
		ring = []
		for k in range(seg):
			a = k / seg * math.tau
			deep = max(0, 1 - z / 1.3)
			fold = 1 + deep * (0.10 * math.sin(9 * a + 1.3 * math.sin(2 * a)) + 0.06 * math.sin(17 * a + 2))
			hem = -0.10 * math.sin(5 * a) * (1 if i == 0 else 0)
			step = 0.10 * deep * math.cos(a)  # one leg is ahead
			ring.append(bm.verts.new((math.cos(a) * r_ * fold * (1.0 if z > 1.3 else 1.06), math.sin(a) * r_ * fold * 0.82 + step - 0.05 * max(0, z - 1.4), z + hem * 0.6)))
		rows.append(ring)
	for a, b in zip(rows, rows[1:]):
		for k in range(seg):
			bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
	# the arm that holds the light, out from under the cloak
	put("Walker", bm, cloth, True, w)
	bm = bmesh.new()
	box(bm, (0.10, 0.10, 0.52), (0.31, 0.10, 1.12), (0.55, -0.30, 0))
	box(bm, (0.075, 0.075, 0.09), (0.40, 0.26, 0.90))
	for s, y in ((-0.10, -0.10), (0.11, 0.17)):
		box(bm, (0.11, 0.26, 0.10), (s, y, 0.05))
		box(bm, (0.12, 0.13, 0.34), (s, y - 0.05, 0.2))
	o = put("Limbs", bm, cloth, at=w)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.03, 3
	bm = bmesh.new()
	L = Vector((0.40, 0.27, 0.60))
	for s in (-1, 1):
		for t in (-1, 1):
			box(bm, (0.012, 0.012, 0.19), L + Vector((s * 0.055, t * 0.055, 0)))
	box(bm, (0.14, 0.14, 0.018), L + Vector((0, 0, -0.10)))
	box(bm, (0.14, 0.14, 0.018), L + Vector((0, 0, 0.10)))
	box(bm, (0.07, 0.07, 0.04), L + Vector((0, 0, 0.13)))
	box(bm, (0.008, 0.008, 0.16), L + Vector((0, 0, 0.22)))
	put("Lantern", bm, IRON, at=w)
	bm = bmesh.new()
	vs = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.026)["verts"]
	for v in vs:
		v.co = Vector((v.co.x, v.co.y, v.co.z * 1.7)) + L
	o = put("LanternFlame", bm, glow("LFlame", (1.0, 0.56, 0.20), 120), True, w)
	o.visible_shadow = False
	d = bpy.data.lights.new("Lantern", "POINT")
	d.color, d.energy, d.shadow_soft_size = (1.0, 0.50, 0.17), 30, 0.11
	lo = bpy.data.objects.new("Lantern", d)
	lo.matrix_world = w @ Matrix.Translation(L)
	scene.collection.objects.link(lo)


# ------------------------------------------------------------------ sky, moon, mist
MOON = Vector((0.085, 1.0, 0.335)).normalized()  # over the castle's shoulder, to the right of it


def sky():
	w = bpy.data.worlds.new("Night")
	scene.world = w
	t = w.node_tree if w.use_nodes else (setattr(w, "use_nodes", True) or w.node_tree)
	n, l = t.nodes, t.links
	n.clear()
	co = n.new("ShaderNodeTexCoord")
	d = co.outputs["Generated"]

	def m2(op, a, b=0.0, clamp=False):
		x = n.new("ShaderNodeMath")
		x.operation, x.use_clamp = op, clamp
		for i, v in enumerate((a, b)):
			if isinstance(v, (int, float)):
				x.inputs[i].default_value = v
			else:
				l.new(v, x.inputs[i])
		return x.outputs[0]

	def smooth(x, a, b):
		r = n.new("ShaderNodeMapRange")
		r.interpolation_type = "SMOOTHSTEP"
		flip = a > b
		r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = min(a, b), max(a, b)
		r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = (1, 0) if flip else (0, 1)
		l.new(x, r.inputs["Value"])
		return r.outputs[0]

	def mix(f, a, b):
		x = n.new("ShaderNodeMix")
		x.data_type = "RGBA"
		for i, v in ((0, f), (6, a), (7, b)):
			if isinstance(v, (int, float)):
				x.inputs[i].default_value = v
			elif isinstance(v, tuple):
				x.inputs[i].default_value = v + (1,)
			else:
				l.new(v, x.inputs[i])
		return x.outputs[2]

	nr = n.new("ShaderNodeVectorMath")
	nr.operation = "NORMALIZE"
	l.new(d, nr.inputs[0])
	d = nr.outputs[0]
	sp = n.new("ShaderNodeSeparateXYZ")
	l.new(d, sp.inputs[0])
	up = sp.outputs[2]
	dot = n.new("ShaderNodeVectorMath")
	dot.operation = "DOT_PRODUCT"
	l.new(d, dot.inputs[0])
	dot.inputs[1].default_value = MOON
	near = dot.outputs["Value"]
	# air: blue-black above, paler toward the land
	air = mix(smooth(up, 0.02, 0.55), (0.030, 0.043, 0.066), (0.0042, 0.0068, 0.0145))
	glow1 = m2("POWER", m2("MAXIMUM", near, 0.0), 26.0)
	glow2 = m2("POWER", m2("MAXIMUM", near, 0.0), 420.0)
	air = mix(m2("MULTIPLY", glow1, 0.55), air, (0.115, 0.150, 0.205))
	# clouds on a flat sheet above the land
	dv = n.new("ShaderNodeCombineXYZ")
	h = m2("ADD", m2("MAXIMUM", up, 0.0), 0.10)
	l.new(m2("DIVIDE", sp.outputs[0], h), dv.inputs[0])
	l.new(m2("DIVIDE", sp.outputs[1], h), dv.inputs[1])
	def fbm(scale, detail, move):
		a = n.new("ShaderNodeTexNoise")
		a.inputs["Scale"].default_value = scale
		a.inputs["Detail"].default_value = detail
		a.inputs["Roughness"].default_value = 0.56
		a.inputs["Distortion"].default_value = 0.35
		mp = n.new("ShaderNodeMapping")
		mp.inputs["Location"].default_value = move
		mp.inputs["Scale"].default_value = (0.62, 1, 1)
		l.new(dv.outputs[0], mp.inputs[0])
		l.new(mp.outputs[0], a.inputs["Vector"])
		return a.outputs[0]
	c1 = fbm(0.62, 12, (3.7, 1.9, 0.0))
	thick = smooth(c1, 0.44, 0.70)
	edge = m2("MULTIPLY", smooth(c1, 0.40, 0.54), smooth(c1, 0.66, 0.50))
	lightc = mix(smooth(near, 0.72, 0.995), (0.016, 0.021, 0.031), (0.125, 0.150, 0.190))
	cloud = mix(m2("MULTIPLY", edge, m2("ADD", m2("MULTIPLY", glow1, 1.0), 0.10)), lightc, (0.72, 0.80, 0.92))
	air = mix(m2("MULTIPLY", thick, 0.93), air, cloud)
	# stars, not through the clouds
	v = n.new("ShaderNodeTexVoronoi")
	v.inputs["Scale"].default_value = 135
	l.new(d, v.inputs["Vector"])
	pick = n.new("ShaderNodeSeparateColor")
	l.new(v.outputs["Color"], pick.inputs[0])
	star = m2("MULTIPLY", smooth(v.outputs["Distance"], 0.090, 0.02), smooth(pick.outputs[0], 0.80, 1.0))
	star = m2("MULTIPLY", star, m2("MULTIPLY", m2("SUBTRACT", 1.0, thick), smooth(up, 0.10, 0.4)))
	air = mix(m2("MULTIPLY", star, 0.9), air, (0.85, 0.92, 1.0))
	# the moon, with its grey seas, behind a thin veil
	disc = smooth(near, math.cos(math.radians(1.62)), math.cos(math.radians(1.56)))
	seas = n.new("ShaderNodeTexNoise")
	seas.inputs["Scale"].default_value = 26
	seas.inputs["Detail"].default_value = 6
	l.new(d, seas.inputs["Vector"])
	face = mix(smooth(seas.outputs[0], 0.40, 0.62), (0.52, 0.55, 0.60), (1.0, 0.99, 0.95))
	bg = n.new("ShaderNodeBackground")
	l.new(mix(m2("MULTIPLY", glow2, 0.35), air, (0.55, 0.62, 0.74)), bg.inputs[0])
	bg.inputs[1].default_value = 1.0
	bm_ = n.new("ShaderNodeBackground")
	l.new(face, bm_.inputs[0])
	bm_.inputs[1].default_value = 2.3
	mixs = n.new("ShaderNodeMixShader")
	l.new(m2("MULTIPLY", disc, m2("SUBTRACT", 1.0, m2("MULTIPLY", thick, 0.75))), mixs.inputs[0])
	l.new(bg.outputs[0], mixs.inputs[1])
	l.new(bm_.outputs[0], mixs.inputs[2])
	out = n.new("ShaderNodeOutputWorld")
	l.new(mixs.outputs[0], out.inputs[0])
	s = bpy.data.lights.new("Moonlight", "SUN")
	s.color, s.energy, s.angle = (0.66, 0.78, 1.0), 0.95, math.radians(1.2)
	o = bpy.data.objects.new("Moonlight", s)
	o.rotation_euler = MOON.to_track_quat("Z", "Y").to_euler()
	scene.collection.objects.link(o)
	# a little of the sky's own light from behind the eye, so that what faces us is not a black hole
	s = bpy.data.lights.new("Fill", "SUN")
	s.color, s.energy, s.angle = (0.50, 0.62, 0.92), 0.135, math.radians(60)
	o = bpy.data.objects.new("Fill", s)
	o.rotation_euler = Vector((-0.5, -0.8, 0.9)).to_track_quat("Z", "Y").to_euler()
	scene.collection.objects.link(o)


def mist():
	bm = bmesh.new()
	box(bm, (900, 640, 95), (0, 300, 40))
	m = bpy.data.materials.new("Mist")
	t, n, l = nodes(m)
	n.clear()
	co = n.new("ShaderNodeTexCoord")
	sp = n.new("ShaderNodeSeparateXYZ")
	l.new(co.outputs["Object"], sp.inputs[0])

	def m2(op, a, b=0.0):
		x = n.new("ShaderNodeMath")
		x.operation = op
		for i, v in enumerate((a, b)):
			if isinstance(v, (int, float)):
				x.inputs[i].default_value = v
			else:
				l.new(v, x.inputs[i])
		return x.outputs[0]
	no = n.new("ShaderNodeTexNoise")
	no.inputs["Scale"].default_value = 0.035
	no.inputs["Detail"].default_value = 3
	mp = n.new("ShaderNodeMapping")
	mp.inputs["Scale"].default_value = (0.7, 0.7, 2.6)
	l.new(co.outputs["Object"], mp.inputs[0])
	l.new(mp.outputs[0], no.inputs["Vector"])
	low = m2("EXPONENT", m2("MULTIPLY", m2("MAXIMUM", sp.outputs[2], 0.0), -0.135))
	puff = m2("MAXIMUM", m2("SUBTRACT", m2("MULTIPLY", no.outputs[0], 3.0), 1.02), 0.05)
	far = n.new("ShaderNodeMapRange")
	far.inputs["From Min"].default_value, far.inputs["From Max"].default_value = 26, 95
	l.new(sp.outputs[1], far.inputs["Value"])
	dens = m2("ADD", m2("MULTIPLY", m2("MULTIPLY", low, puff), m2("ADD", m2("MULTIPLY", far.outputs[0], 0.0195), 0.0022)), 0.00038)
	v = n.new("ShaderNodeVolumeScatter")
	v.inputs["Color"].default_value = (0.84, 0.89, 1.0, 1)
	v.inputs["Anisotropy"].default_value = 0.34
	l.new(dens, v.inputs["Density"])
	o = n.new("ShaderNodeOutputMaterial")
	l.new(v.outputs[0], o.inputs["Volume"])
	put("Mist", bm, m)


def fence():
	bm = bmesh.new()
	pts = [p for p in ROAD_PTS if 9 < p.y < 30]
	for i in range(0, len(pts) - 2, 2):
		p = Vector((pts[i].x + 3.0 + 0.1 * rng.random(), pts[i].y))
		q = Vector((pts[i + 2].x + 3.0, pts[i + 2].y)) if i + 2 < len(pts) else None
		z = ground_height(p.x, p.y)
		tall = rng.uniform(0.95, 1.2)
		box(bm, (0.10, 0.10, tall + 0.3), (p.x, p.y, z + tall / 2 - 0.1), (rng.gauss(0, 0.06), rng.gauss(0, 0.08), rng.random()), 0.01)
		if q is not None and rng.random() < 0.8:
			for hh in (0.45, 0.85):
				if rng.random() < 0.25:
					continue
				z2 = ground_height(q.x, q.y)
				d = q - p
				box(bm, (0.05, d.length + 0.15, 0.085), ((p.x + q.x) / 2, (p.y + q.y) / 2, (z + z2) / 2 + hh + rng.gauss(0, 0.03)), (math.atan2(z2 - z, d.length) + rng.gauss(0, 0.05), 0, math.atan2(-d.x, d.y)), 0.006)
	o = put("Fence", bm, OAK)
	m = o.modifiers.new("b", "BEVEL")
	m.width, m.segments = 0.012, 2


def torches():
	"""small fires on poles beside the road, from the village's far end up to the castle's gate"""
	poles, fires = bmesh.new(), bmesh.new()
	run = 0.0
	for a, b in zip(ROAD_PTS, ROAD_PTS[1:]):
		run += (b - a).length
		if a.y < 96 or run < 15:
			continue
		run = 0.0
		side = Vector((-(b - a).y, (b - a).x)).normalized() * 3.4
		z = ground_height(a.x + side.x, a.y + side.y)
		box(poles, (0.16, 0.16, 3.0), (a.x + side.x, a.y + side.y, z + 1.4))
		box(fires, (0.42, 0.42, 0.75), (a.x + side.x, a.y + side.y, z + 3.2))
		d = bpy.data.lights.new("Torch", "POINT")
		d.color, d.energy, d.shadow_soft_size = (1.0, 0.45, 0.15), 1000 if a.y > 130 else 420, 0.3
		lo = bpy.data.objects.new("Torch", d)
		lo.location = (a.x + side.x, a.y + side.y, z + 3.9)
		scene.collection.objects.link(lo)
	put("Poles", poles, OAK)
	o = put("Torches", fires, glow("TorchFire", (1.0, 0.38, 0.10), 22))
	o.visible_shadow = False


# ------------------------------------------------------------------ all of it
PLASTER = mat("Plaster", (0.36, 0.33, 0.28), 0.92, scale=1.6, dark=0.40, bump=0.8)
OAK = mat("Oak", (0.090, 0.064, 0.044), 0.82, scale=7, dark=0.35, bump=0.9, stretch=(1, 4, 4))
SHINGLE = mat("Shingle", (0.105, 0.085, 0.070), 0.85, scale=3.2, dark=0.33, bump=0.5)
STONE = mat("Stone", (0.21, 0.20, 0.19), 0.9, scale=4, dark=0.42, bump=0.8)
IRON = mat("Iron", (0.055, 0.052, 0.050), 0.55, 0.8, 20, 0.5, 0.4)

land()
grass()
trees()
castle()
fence()
torches()
z = ground_height(HOUSE.x, HOUSE.y)
w, holes, deep = house(HOUSE + Vector((0, 0, z)), TURN, home=True)
window(w, holes[0], deep)
door(w, holes[1], deep)
# the dark second window: panes only
others = [((-13.5, 47), 0.35, 0.34), ((-26, 62), 0.5, 0.30), ((13, 62), -0.3, 0.38), ((-2, 82), 0.1, 0.36), ((-34, 92), 0.7, 0.42), ((10, 104), -0.2, 0.40), ((-28, 124), 0.4, 0.44)]
for i, ((x, y), a, g) in enumerate(others):
	house(Vector((x, y, ground_height(x, y) - 0.1)), a, half=rng.uniform(3.0, 4.3), deep=rng.uniform(2.2, 2.8), wall=rng.uniform(2.2, 2.8), ridge=rng.uniform(4.7, 5.8), gone=g, seed=20 + i)
wy = 10.4
wx = float(ROAD_NP[np.abs(ROAD_NP[:, 1] - wy).argmin()][0]) - 1.1
walker(Vector((wx, wy, ground_height(wx, wy) + 0.0)), math.radians(6))
sky()
mist()

cam = bpy.data.cameras.new("Eye")
cam.sensor_width, cam.lens, cam.clip_end = 36, LENS, 2000
eye = bpy.data.objects.new("Eye", cam)
eye.location = (0.35, 0.0, ground_height(0.35, 0) + 1.62)
eye.rotation_euler = (math.radians(90 + 6.2), 0, math.radians(1.5))
scene.collection.objects.link(eye)
scene.camera = eye
bpy.context.view_layer.update()

HEIGHT = int(WIDTH * 9 / 16)
scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
(cx, cz, ww, hh) = holes[0]
target = w @ Vector((cx + 0.0, -deep, cz - hh / 2 + 0.235))
p = eye.matrix_world.inverted() @ target
# what the candle throws out over the grass: it looks straight out, so that the house's own wall and the bars get none of it
d = bpy.data.lights.new("Spill", "AREA")
d.shape, d.size, d.size_y = "RECTANGLE", ww * 0.8, hh * 0.7
d.color, d.energy = (1.0, 0.47, 0.15), 16
o = bpy.data.objects.new("Spill", d)
o.matrix_world = Matrix.Translation(w @ Vector((cx, -deep - 0.14, cz))) @ (w.to_3x3() @ Matrix.Rotation(math.radians(90), 3, "X")).to_4x4()
o.visible_camera = o.visible_glossy = o.visible_transmission = False
scene.collection.objects.link(o)
du, dv = LENS * p.x / -p.z / 36, LENS * p.y / -p.z / 36  # from the middle, in widths of the picture

scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = True
scene.cycles.volume_step_rate = 4.0
scene.cycles.volume_max_steps = 96
scene.cycles.max_bounces, scene.cycles.volume_bounces = 6, 1
scene.cycles.transparent_max_bounces = 8
scene.cycles.sample_clamp_indirect = 4.0
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = 1.35
scene.render.image_settings.file_format = "PNG"

for i, near in enumerate(NEARER + [CASTLE[2]]):
	if WHICH != "all" and str(i) not in WHICH.split(","):
		continue
	cam.lens = LENS * near
	at = (0, 0) if i == 0 else (du, dv) if i < 4 else (CASTLE[0] - 0.5, (0.5 - CASTLE[1]) * HEIGHT / WIDTH)
	cam.shift_x, cam.shift_y = at[0] * near, at[1] * near
	print("FOCUS", i, round(0.5 + at[0], 5), round(0.5 - at[1] * WIDTH / HEIGHT, 5), near)
	scene.render.resolution_x, scene.render.resolution_y = (WIDTH, HEIGHT) if i == 0 else (round(WIDTH * LESS), round(HEIGHT * LESS))
	scene.render.filepath = os.path.join(OUT, f"road_home_{i}.png")
	bpy.ops.render.render(write_still=True)
