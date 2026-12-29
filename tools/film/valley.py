"""
valley.py - the valley of the loading screen (tools/blender/render_road_home.py), made to move, for the film's shots under the open sky.
  blender -b --factory-startup -P tools/film/valley.py -- <road.blend> <folder for the shots> <child|castle|window|title ...>
"""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix, noise
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stage as G, candle
from stage import driver, flicker, fly, ease, mix

A = sys.argv[sys.argv.index("--") + 1:]
ROAD, OUT, SHOTS = A[0], A[1], A[2:]
FPS = 60


def straw_in_the_wind(sc):
	"""all the grass as one mesh; each blade knows how high above its root it is, and the wind moves it by that"""
	tufts = [o for o in sc.objects if o.type == "MESH" and (o.name == "t" or o.name.startswith("t."))]
	P, F, H, at = [], [], [], 0
	cache = {}
	for o in tufts:
		me = o.data
		if me.name not in cache:
			v = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get("co", v); f = np.zeros(len(me.polygons) * 4, int); me.polygons.foreach_get("vertices", f)
			cache[me.name] = (v.reshape(-1, 3), f.reshape(-1, 4))
		v, f = cache[me.name]; m = np.array(o.matrix_world)
		P.append(v @ m[:3, :3].T + m[:3, 3]); F.append(f + at); H.append(v[:, 2]); at += len(v)
	mat = tufts[0].data.materials[0]
	bpy.data.batch_remove(tufts)
	P, F, H = np.concatenate(P), np.concatenate(F), np.concatenate(H)
	me = bpy.data.meshes.new("Straw"); me.vertices.add(len(P)); me.vertices.foreach_set("co", P.astype(np.float32).ravel())
	me.loops.add(F.size); me.loops.foreach_set("vertex_index", F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set("loop_start", np.arange(0, F.size, 4, dtype=np.int32)); me.update(calc_edges=True)
	a = me.attributes.new("high", "FLOAT", "POINT"); a.data.foreach_set("value", H.astype(np.float32)); me.materials.append(mat)
	o = bpy.data.objects.new("Straw", me); sc.collection.objects.link(o)
	# the wind: slow waves over the field, a small shiver on top
	mat.displacement_method = "DISPLACEMENT"; t = mat.node_tree; n, l = t.nodes, t.links
	out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
	h = n.new("ShaderNodeAttribute"); h.attribute_name = "high"; g = n.new("ShaderNodeNewGeometry")
	def wave(scale, speed, size):
		mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (scale,) * 3; l.new(g.outputs["Position"], mp.inputs[0])
		driver(mp.inputs["Location"], "default_value", f"-frame*{speed / FPS:.5f}", 0)
		x = n.new("ShaderNodeTexNoise"); x.inputs["Detail"].default_value = 1.5; x.inputs["Scale"].default_value = 1; l.new(mp.outputs[0], x.inputs["Vector"])
		s = n.new("ShaderNodeVectorMath"); s.operation = "SUBTRACT"; s.inputs[1].default_value = (0.42, 0.5, 0.5); l.new(x.outputs[1], s.inputs[0])
		k = n.new("ShaderNodeVectorMath"); k.operation = "SCALE"; k.inputs["Scale"].default_value = size; l.new(s.outputs[0], k.inputs[0]); return k.outputs[0]
	ad = n.new("ShaderNodeVectorMath"); ad.operation = "ADD"; l.new(wave(0.35, 0.55, 1.5), ad.inputs[0]); l.new(wave(2.1, 1.6, 0.35), ad.inputs[1])
	fl = n.new("ShaderNodeVectorMath"); fl.operation = "MULTIPLY"; fl.inputs[1].default_value = (1, 1, 0.12); l.new(ad.outputs[0], fl.inputs[0])
	p = n.new("ShaderNodeMath"); p.operation = "POWER"; p.inputs[1].default_value = 1.7; l.new(h.outputs[2], p.inputs[0])
	k = n.new("ShaderNodeVectorMath"); k.operation = "SCALE"; l.new(fl.outputs[0], k.inputs[0]); l.new(p.outputs[0], k.inputs["Scale"]); l.new(k.outputs[0], out.inputs["Displacement"])
	return o


# ------------------------------------------------------------------ the one who walks
def body(phase, still=False):
	"""the cloak round a walking body at one moment of the step (phase 0..1 is two steps)"""
	seg = 72; f = phase * math.tau
	prof = [(0.16, 0.37), (0.34, 0.345), (0.62, 0.30), (0.92, 0.262), (1.20, 0.245), (1.36, 0.232), (1.455, 0.165), (1.50, 0.112), (1.56, 0.126), (1.66, 0.138), (1.76, 0.122), (1.83, 0.075), (1.862, 0.0)]
	m = 0.0 if still else 1.0; P = []
	bob = 0.022 * m * math.cos(2 * f); sway = 0.022 * m * math.sin(f)
	for i, (z, r) in enumerate(prof):
		low = max(0, 1 - z / 1.3); lag = f - 0.55 * low
		for k in range(seg):
			a = k / seg * math.tau
			fold = 1 + low * (0.10 * math.sin(9 * a + 1.3 * math.sin(2 * a) + 0.35 * m * math.sin(lag)) + 0.06 * math.sin(17 * a + 2 + 0.5 * m * math.cos(lag)))
			hem = -0.10 * math.sin(5 * a + 0.4 * m * math.sin(lag)) * (1 if i == 0 else 0)
			# each leg in its turn pushes the cloth before it, and leaves it behind
			leg = low * m * 0.085 * (math.exp(-((a - 1.05) ** 2) / 0.5) * math.sin(lag) - math.exp(-((a - 2.09) ** 2) / 0.5) * math.sin(lag)) + low * m * 0.05 * (-math.exp(-((a - 5.24) ** 2) / 0.5) * math.sin(lag) + math.exp(-((a - 4.19) ** 2) / 0.5) * math.sin(lag))
			step = 0.10 * low * math.cos(a) if still else 0.0
			turn = 0.05 * m * math.sin(f) * (0.4 + low); x = math.cos(a + turn) * r * fold * (1.0 if z > 1.3 else 1.06); y = math.sin(a + turn) * r * fold * 0.82 + step - 0.05 * max(0, z - 1.4)
			rr = 1 + leg / max(r, 0.1)
			P.append((x * rr + sway * (0.4 + 0.6 * z / 1.86), y * rr + 0.035 * m * (z / 1.86), z + hem * 0.6 + bob * min(1, z / 0.5)))
	faces = []
	for a in range(len(prof) - 1):
		for k in range(seg): faces.append((a * seg + k, a * seg + (k + 1) % seg, (a + 1) * seg + (k + 1) % seg, (a + 1) * seg + k))
	return P, faces


def limbs(phase, still=False, lantern=True):
	V = []
	def box(size, at, turn=(0, 0, 0)):
		m = Matrix.Translation(at) @ Matrix.Rotation(turn[2], 4, "Z") @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X")
		for x in (-0.5, 0.5):
			for y in (-0.5, 0.5):
				for z in (-0.5, 0.5): V.append(tuple(m @ Vector((x * size[0], y * size[1], z * size[2]))))
	f = phase * math.tau; bob = 0.0 if still else 0.022 * math.cos(2 * f); sway = 0.0 if still else 0.022 * math.sin(f)
	if lantern: box((0.072, 0.080, 0.092), (0.40 + sway, 0.262, 0.915 + bob), (0.25, 0, 0))
	for i, s in enumerate((-0.10, 0.11)):
		p = (phase + 0.5 * i) % 1.0
		if still: y, z, tilt = (-0.10, 0.17)[i], 0.0, 0.0
		elif p < 0.6: q = p / 0.6; y = 0.24 - 0.48 * q; z = 0.05 * max(0, (q - 0.7) / 0.3) ** 1.5; tilt = -0.65 * max(0, (q - 0.65) / 0.35)
		else: q = (p - 0.6) / 0.4; e = q * q * (3 - 2 * q); y = -0.24 + 0.48 * e; z = 0.05 * (1 - q) + 0.085 * math.sin(math.pi * q); tilt = -0.65 * (1 - q) ** 1.5 + 0.25 * q
		box((0.11, 0.26, 0.10), (s, y, 0.05 + z), (tilt, 0, 0)); box((0.12, 0.13, 0.36), (s, y * 0.80 - 0.05, 0.22 + z), (tilt * 0.4 + y * 0.35, 0, 0))
	F = []
	for b in range(len(V) // 8):
		i = b * 8
		F += [(i, i + 1, i + 3, i + 2), (i + 4, i + 6, i + 7, i + 5), (i, i + 4, i + 5, i + 1), (i + 2, i + 3, i + 7, i + 6), (i, i + 2, i + 6, i + 4), (i + 1, i + 5, i + 7, i + 3)]
	return V, F


def sleeve(phase, still=False, sides=28, rows=34):
	"""the arm that holds the lantern: out of the cloak at the shoulder, down along it, bent at the elbow, a wide cuff. (It was a roll stuck on the side, with air behind the shoulder)"""
	f = phase * math.tau; bob = 0.0 if still else 0.022 * math.cos(2 * f); sway = 0.0 if still else 0.022 * math.sin(f)
	at = [Vector(p) for p in ((0.085, 0.00, 1.235), (0.172, -0.005, 1.272), (0.256, -0.032, 1.165), (0.298, -0.030, 1.045), (0.352, 0.105, 0.985), (0.392, 0.225, 0.945))]; at = [at[0] * 2 - at[1], *at, at[-1] * 2 - at[-2]]
	def way(u):
		u = min(max(u, 0.0), 0.99999) * 5; i = int(u); u -= i; a, b, c, d = at[i:i + 4]; return 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)
	P = []; ends = [(k / (rows - 7), None) for k in range(rows - 6)] + [(1.0, r) for r in (0.080, 0.074, 0.062, 0.052, 0.030, 0.002)]
	for k, (u, inner) in enumerate(ends):
		p = way(u); d = (way(u + 0.01) - way(u - 0.01)).normalized(); X = d.cross(Vector((0, 1, 0.3))).normalized(); Y = d.cross(X)
		r = inner if inner else 0.090 - 0.022 * min(1, u / 0.78) + 0.018 * max(0, (u - 0.80) / 0.20) ** 1.4
		if inner: p = p - d * (0.0 if inner > 0.078 else 0.004 if inner > 0.07 else 0.05)
		for j in range(sides):
			a = j / sides * math.tau; fold = 0 if inner else 0.0055 * math.sin(3 * a + 9 * u) + 0.0065 * math.exp(-((u - 0.62) / 0.16) ** 2) * math.sin(46 * u + 1.6 * math.sin(a)) + 0.0035 * math.sin(5 * a - 21 * u)
			q = p + (X * math.cos(a) + Y * math.sin(a)) * (r + fold); P.append((q.x + sway * (0.5 + 0.5 * u), q.y, q.z + bob * (0.7 + 0.3 * u)))
	return P, [(i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j) for i in range(len(ends) - 1) for j in range(sides)]


def moving(sc, name, make, mat, parent, rate, keys=16, smooth=True):
	"""a mesh that runs through its `keys` moments, `rate` rounds a second"""
	P, F = make(0.0); me = bpy.data.meshes.new(name); me.from_pydata(P, [], F); me.materials.append(mat)
	bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(me); bm.free()
	if smooth: me.shade_smooth()
	o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.parent = parent
	if rate:
		for i in range(keys + 1):
			k = o.shape_key_add(name=str(i)); Q = make((i % keys) / keys)[0]; k.data.foreach_set("co", np.array(Q, np.float32).ravel())
		sk = me.shape_keys; sk.use_relative = False
		for i, k in enumerate(sk.key_blocks): k.interpolation = "KEY_CARDINAL"
		span = sk.key_blocks[-1].frame - sk.key_blocks[0].frame; first = sk.key_blocks[0].frame
		driver(sk, "eval_time", f"{first}+{span}*fmod(frame*{rate / FPS:.6f},1.0)")
	return o


def walker(sc, at, yaw, size=1.0, speed=0.0, sword=False, lantern=True, first=0):
	"""the hooded one on the road: `size` 0.66 is a child of eight; speed in metres a second"""
	base = bpy.data.objects.new("Going", None); sc.collection.objects.link(base); base.scale = (size,) * 3; base.rotation_euler = (0, 0, yaw)
	stride = 0.96 * size / 0.6 * 0.5 * 2 if speed else 1
	rate = speed / stride if speed else 0
	cloth = bpy.data.materials["Cloak"]; iron = bpy.data.materials["Iron"]
	moving(sc, "Cloak", lambda p: body(p, not speed), cloth, base, rate)
	b = moving(sc, "Limbs2", lambda p: limbs(p, not speed, lantern), cloth, base, rate, smooth=False); m = b.modifiers.new("b", "BEVEL"); m.width, m.segments = 0.03, 3
	light = None
	if lantern:
		moving(sc, "Sleeve", lambda p: sleeve(p, not speed), cloth, base, rate)
		hang = bpy.data.objects.new("Hang", None); sc.collection.objects.link(hang); hang.parent = base; hang.location = (0.40, 0.27, 0.90)
		if speed:
			driver(hang, "rotation_euler", f"0.16*sin(frame*{rate / FPS * math.tau * 2:.5f}+0.9)", 0); driver(hang, "rotation_euler", f"0.09*sin(frame*{rate / FPS * math.tau:.5f}+0.3)", 1)
			driver(hang, "location", f"0.90+0.022*cos(frame*{rate / FPS * math.tau * 2:.5f})", 2); driver(hang, "location", f"0.40+0.022*sin(frame*{rate / FPS * math.tau:.5f})", 0)
		for nm in ("Lantern", "LanternFlame", "Lantern.001"):
			o = bpy.data.objects[nm]; o.parent = hang; o.matrix_parent_inverse = Matrix.Identity(4); o.location = (0, 0, 0); o.rotation_euler = (0, 0, 0); o.scale = (1, 1, 1)
			if o.type == "MESH":
				if "moved" not in o.data: o.data.transform(Matrix.Translation((-0.40, -0.27, -0.90))); o.data["moved"] = 1
			else: o.location = (0, 0, -0.30); light = o
		light.data.energy = 30 * size; driver(light.data, "energy", flicker(30 * size, 0.31, 0.83, 0.07))
	else:
		for nm in ("Lantern", "LanternFlame", "Lantern.001"): bpy.data.objects.remove(bpy.data.objects[nm])
	if sword:  # the veteran's, slung over the back: the hilt stands over the right shoulder
		before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(__file__), "..", "..", "assets", "Models", "veteran_sword", "veteran_sword.glb"))
		new = [o for o in bpy.data.objects if o not in before]; sw = next(o for o in new if o.type == "MESH"); sw.parent = None
		for o in new:
			if o is not sw: bpy.data.objects.remove(o)
		uv = sw.data.uv_layers[0].data
		for p in sw.data.polygons:  # the point has the dry earth of the ruin on it: the skin of a clean piece further up
			if p.center.z < 1.15:
				for l in p.loop_indices: uv[l].uv = (uv[l].uv[0] - 0.274, uv[l].uv[1] + 0.308)
		low, high = Vector((-0.30, -0.27, 0.60)), Vector((0.31, -0.29, 1.80)); up = (high - low).normalized(); y = Vector((0, -1, 0)); y = (y - up * y.dot(up)).normalized(); x = y.cross(up)
		sw.name = "BackSword"; sw.parent = base; sw.matrix_parent_inverse = Matrix.Identity(4); sw.matrix_basis = Matrix.Translation(low) @ Matrix((x, y, up)).transposed().to_4x4() @ Matrix.Scale((high - low).length / 4.94, 4)
	return base, light


def edge(sc, at, energy=900.0, colour=(0.72, 0.84, 1.0), base=None):
	"""the moon's edge on the one who walks, and on nothing else: a dark shape before a dark hill is no shape. base: he who walks, and the light goes with him"""
	c = bpy.data.collections.new("Walker"); sc.collection.children.link(c)
	for o in bpy.data.objects:
		if o.type == "MESH" and o.name.split(".")[0] in ("Cloak", "Limbs2", "Sleeve", "BackSword") and o.parent: c.objects.link(o)
	for o in c.objects:  # and so near, no corner may be seen on hood and sleeve
		if o.name.startswith("Cloak"): m = o.modifiers.new("s", "SUBSURF"); m.levels = m.render_levels = 2
		if o.name.startswith("Limbs2"): o.modifiers["b"].width, o.modifiers["b"].segments = 0.046, 5; o.data.shade_smooth()
	for dx, k in ((1.5, 1.0), (-1.7, 0.55)):
		l = G.lamp(sc, (at[0] + dx, at[1] + 2.6, at[2] + 2.9), energy * k, colour, 0.7, "AREA", look=(at[0], at[1], at[2] + 1.35), name="Edge"); l.data.volume_factor = 0.0; l.light_linking.receiver_collection = c
		if base: bpy.context.view_layer.update(); l.parent = base; l.matrix_parent_inverse = base.matrix_world.inverted()


def ground_under(sc, name="Land"):
	from mathutils.bvhtree import BVHTree
	dg = bpy.context.evaluated_depsgraph_get(); o = bpy.data.objects[name]; t = BVHTree.FromObject(o, dg)
	return lambda x, y: (t.ray_cast(Vector((x, y, 200)), Vector((0, 0, -1)))[0] or Vector((0, 0, 0))).z


def prepare(sc):
	"""what moves in every shot: grass, clouds, mist, fires"""
	for nm in ("Walker", "Limbs"): bpy.data.objects.remove(bpy.data.objects[nm])
	straw_in_the_wind(sc)
	# (the trees stay what they are: four meshes standing in many places; joined they are forty million faces)
	# clouds
	for x in sc.world.node_tree.nodes:
		if x.type == "MAPPING":
			a, b = x.inputs["Location"].default_value[0], x.inputs["Location"].default_value[1]
			driver(x.inputs["Location"], "default_value", f"{a:.4f}-frame*{0.030 / FPS:.7f}", 0); driver(x.inputs["Location"], "default_value", f"{b:.4f}+frame*{0.012 / FPS:.7f}", 1)
	for x in bpy.data.materials["Mist"].node_tree.nodes:
		if x.type == "MAPPING": driver(x.inputs["Location"], "default_value", f"-frame*{0.55 / FPS:.6f}", 0); driver(x.inputs["Location"], "default_value", f"-frame*{0.10 / FPS:.6f}", 2)
	old_glass()
	i = 0
	for o in sc.objects:
		if o.type == "LIGHT" and o.name.startswith(("Torch", "GateLight", "Candle", "Embers", "Spill")):
			i += 1; driver(o.data, "energy", flicker(o.data.energy, 0.23 + 0.031 * (i % 7), 0.71 + 0.047 * (i % 5), 0.10))
	for nm in ("TorchFire", "Fires", "GateGlow"):
		e = next(x for x in bpy.data.materials[nm].node_tree.nodes if x.type == "EMISSION"); driver(e.inputs[1], "default_value", flicker(e.inputs[1].default_value, 0.27, 0.93, 0.08))


def old_glass():
	"""EEVEE does not look through a pane by itself: here it is a clear skin with a little shine on it"""
	m = bpy.data.materials["Glass"]; t = m.node_tree; n, l = t.nodes, t.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); wavy = b.inputs["Normal"].links[0].from_socket
	out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
	c = n.new("ShaderNodeBsdfTransparent"); c.inputs[0].default_value = (0.90, 0.93, 0.88, 1); g = n.new("ShaderNodeBsdfGlossy"); g.inputs["Roughness"].default_value = 0.09; g.inputs[0].default_value = (0.6, 0.7, 0.8, 1); l.new(wavy, g.inputs["Normal"])
	k = n.new("ShaderNodeMixShader"); k.inputs[0].default_value = 0.055; l.new(c.outputs[0], k.inputs[1]); l.new(g.outputs[0], k.inputs[2]); l.new(k.outputs[0], out.inputs["Surface"])
	m.surface_render_method = "BLENDED"; m.use_transparent_shadow = True


def middle(*names):
	"""the middle of these things as they stand in the world"""
	dg = bpy.context.evaluated_depsgraph_get(); P = []
	for nm in names:
		o = bpy.data.objects[nm].evaluated_get(dg); P += [o.matrix_world @ Vector(c) for c in o.bound_box]
	return Vector((min(p.x for p in P) + max(p.x for p in P), min(p.y for p in P) + max(p.y for p in P), min(p.z for p in P) + max(p.z for p in P))) / 2


def windows_out(sc, first, last):
	"""the lights of the castle go out, one after another, the highest last"""
	o = bpy.data.objects["CastleFires"]; me = o.data; n = len(me.polygons) // 6
	z = np.array([np.mean([me.vertices[v].co.z for p in range(i * 6, i * 6 + 6) for v in me.polygons[p].vertices]) for i in range(n)])
	rnd = np.random.default_rng(5); order = np.argsort(z + rnd.uniform(-9, 9, n)); when = np.zeros(n); when[order] = (np.arange(n) + 0.5) / n
	mid = np.array([np.mean([me.vertices[v].co[:] for p in range(i * 6, i * 6 + 6) for v in me.polygons[p].vertices], 0) for i in range(n)])
	one = np.arange(n)  # a great window is two pieces, its body and its pointed top, and two such side by side light one room: they go out together
	for i in range(n):
		for j in range(i):
			dx, dy, dz = np.abs(mid[i] - mid[j])
			if dy < 0.5 and ((dx < 0.15 and dz < 2.2) or (dx < 2.1 and dz < 0.3)): one[one == one[i]] = one[j]
	for k in np.unique(one): when[one == k] = when[one == k].max()
	for k in np.unique(one): print("NOTE   room", [(int(i), *np.round(mid[i], 1).tolist()) for i in np.flatnonzero(one == k)], round(float(when[k]), 2), flush=True)
	print("NOTE windows", n, "rooms", len(np.unique(one)), "largest", np.bincount(one).max(), flush=True)
	a = me.attributes.new("when", "FLOAT", "FACE"); a.data.foreach_set("value", np.repeat(when, 6).astype(np.float32))
	t = bpy.data.materials["Fires"].node_tree; nn, l = t.nodes, t.links; e = next(x for x in nn if x.type == "EMISSION"); old = e.inputs[1].default_value
	e.inputs[1].driver_remove("default_value")
	at = nn.new("ShaderNodeAttribute"); at.attribute_name = "when"; r = nn.new("ShaderNodeMapRange"); r.inputs["To Max"].default_value = old
	l.new(at.outputs[2], r.inputs["Value"]); l.new(r.outputs[0], e.inputs[1])
	g = f"min(1.05,max(-0.05,(frame-{first})/{last - first}))"
	driver(r.inputs["From Min"], "default_value", g + "-0.004"); driver(r.inputs["From Max"], "default_value", g + "+0.018")
	gate = next(x for x in bpy.data.materials["GateGlow"].node_tree.nodes if x.type == "EMISSION"); v = gate.inputs[1].default_value; gate.inputs[1].driver_remove("default_value")
	off = f"max(0,min(1,({last}-frame)/7))"
	driver(gate.inputs[1], "default_value", f"{v:.3f}*{off}"); L = bpy.data.objects["GateLight"].data; v = L.energy; L.driver_remove("energy"); driver(L, "energy", f"{v:.2f}*{off}")


def begin():
	ready = os.path.join(OUT, "valley_ready.blend")
	if not os.path.exists(ready):
		bpy.ops.wm.open_mainfile(filepath=ROAD); sc = bpy.context.scene; sc.render.fps = FPS
		bpy.data.objects.remove(bpy.data.objects["Eye"])
		sc.render.engine = "BLENDER_EEVEE"; G.eevee(sc, 24)
		e = sc.eevee; e.volumetric_end = 420; e.volumetric_samples = 96; e.volumetric_tile_size = "8"; e.use_raytracing = False; e.use_volumetric_shadows = False
		prepare(sc); bpy.ops.wm.save_as_mainfile(filepath=ready, compress=False)
	bpy.ops.wm.open_mainfile(filepath=ready)
	return bpy.context.scene


def lean(me, far, seed=4):
	"""the same tree with fewer faces, for the distance. Nine in ten of its faces are twigs, little tubes of three sides and three lengths: they become flat strips (far away: a
	third of them, wider). Thinned by a 'decimate' the twigs turned into big hard triangles, like leaves cut out of paper"""
	n = len(me.vertices); V = np.zeros(n * 3); me.vertices.foreach_get("co", V); V = V.reshape(-1, 3); F = np.zeros(len(me.polygons) * 4, int); me.polygons.foreach_get("vertices", F); F = F.reshape(-1, 4)
	E = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 3]], F[:, [3, 0]]]); lab = np.arange(n)
	while True:
		m = np.minimum(lab[E[:, 0]], lab[E[:, 1]]); new = lab.copy(); np.minimum.at(new, E[:, 0], m); np.minimum.at(new, E[:, 1], m); new = new[new]
		if (new == lab).all(): break
		lab = new
	of = lab[F[:, 0]]; size = np.bincount(of, minlength=n); pts = np.bincount(lab, minlength=n); twig = np.nonzero((size == 9) & (pts == 12))[0]; order = np.argsort(lab, kind="stable"); first = np.searchsorted(lab[order], twig)
	T = V[order[first[:, None] + np.arange(12)[None]]].reshape(-1, 4, 3, 3); rng = np.random.default_rng(seed); wide = 1.15
	if far: T = T[rng.random(len(T)) < 0.34][:, [0, 3]]; wide = 1.9
	k = T.shape[1]; C = T.mean(2); s = (T[:, :, 0] - C) * wide; P = np.stack([C + s, C - s], 2).reshape(-1, 3); a = (np.arange(len(T))[:, None] * (k * 2) + np.arange(k - 1)[None] * 2).ravel(); G_ = np.stack([a, a + 1, a + 3, a + 2], -1)
	limb = ~np.isin(of, twig); L = F[limb]; use, inv = np.unique(L, return_inverse=True); Q, L = V[use], inv.reshape(-1, 4)
	pts_, faces = np.concatenate([Q, P]), np.concatenate([L, G_ + len(Q)]); new = bpy.data.meshes.new(me.name + ("_far" if far else "_lean")); new.vertices.add(len(pts_)); new.vertices.foreach_set("co", pts_.astype(np.float32).ravel())
	new.loops.add(faces.size); new.loops.foreach_set("vertex_index", faces.astype(np.int32).ravel()); new.polygons.add(len(faces)); new.polygons.foreach_set("loop_start", np.arange(0, faces.size, 4, dtype=np.int32)); new.update(calc_edges=True); new.shade_smooth()
	for m in me.materials: new.materials.append(m)
	print("NOTE lean", me.name, "far" if far else "near", len(F), "faces ->", len(faces), "of them twigs", len(G_), flush=True); return new


def over_the_teeth(z):
	"""the great windows of the castle begin above the teeth of the gatehouse that stand before them: half covered, a lit window looked like a broken shape"""
	me = bpy.data.objects["CastleFires"].data; n = 0
	for i in range(len(me.polygons) // 6):
		vs = {v for p in range(i * 6, i * 6 + 6) for v in me.polygons[p].vertices}; h = [me.vertices[v].co.z for v in vs]
		if max(h) - min(h) > 5:
			n += 1
			for v in vs: me.vertices[v].co.z = max(z, me.vertices[v].co.z)
		elif max(h) < z + 0.5 and all(287.7 < me.vertices[v].co.y < 288.2 for v in vs):  # a small one that only a splinter of is ever seen
			for v in vs: me.vertices[v].co.z -= 80
	print("NOTE windows over the teeth:", n, flush=True)


def oak(way):
	"""the wood of the valley with its grain another way: upright, or into the picture"""
	m = bpy.data.materials.get("Oak" + way)
	if not m: m = bpy.data.materials["Oak"].copy(); m.name = "Oak" + way; next(x for x in m.node_tree.nodes if x.type == "MAPPING").inputs["Scale"].default_value = {"Up": (4, 4, 1), "In": (4, 1, 4)}[way]
	return m


def wood_round_the_window(at, n):
	"""the opening in the wall is lined with old wood: its white plaster, a hand from the candle, shone like snow"""
	o = bpy.data.objects["Walls"]; me = o.data; me.materials.append(bpy.data.materials["Oak"]); me.materials.append(oak("Up")); s = Vector((-n.y, n.x, 0)); R = o.matrix_world.to_3x3(); k = 0
	for p in me.polygons:
		c = o.matrix_world @ p.center - at; q = (R @ p.normal).normalized()
		if abs(q.dot(n)) < 0.3 and abs(c.dot(n)) < 0.5 and abs(c.dot(s)) < 0.62 and abs(c.z) < 1.2: p.material_index = len(me.materials) - (1 if abs(q.dot(s)) > 0.7 else 2); k += 1
	print("NOTE lined", k, flush=True)


def grain():
	"""the grain runs along a board. The wood of the valley had it along x everywhere: posts, window bars and upright boards were striped across"""
	old = bpy.data.materials["Oak"]; new = [oak("Up"), oak("In")]; turned = 0
	for me in {o.data for o in bpy.data.objects if o.type == "MESH"}:
		at = [i for i, m in enumerate(me.materials) if m == old]
		if not at or not len(me.polygons): continue
		n = len(me.vertices); V_ = np.zeros(n * 3); me.vertices.foreach_get("co", V_); V_ = V_.reshape(-1, 3); E = np.zeros(len(me.edges) * 2, int); me.edges.foreach_get("vertices", E); E = E.reshape(-1, 2); lab = np.arange(n)
		while True:  # the pieces: what hangs together
			m_ = np.minimum(lab[E[:, 0]], lab[E[:, 1]]); nw = lab.copy(); np.minimum.at(nw, E[:, 0], m_); np.minimum.at(nw, E[:, 1], m_); nw = nw[nw]
			if (nw == lab).all(): break
			lab = nw
		_, lab = np.unique(lab, return_inverse=True); k = lab.max() + 1; num = np.bincount(lab, minlength=k)[:, None]; mid = np.stack([np.bincount(lab, V_[:, i], k) for i in range(3)], 1) / num; D = V_ - mid[lab]
		C_ = np.stack([np.bincount(lab, D[:, i] * D[:, j], k) for i in range(3) for j in range(3)], 1).reshape(-1, 3, 3); way = np.abs(np.linalg.eigh(C_)[1][:, :, 2]).argmax(1)  # the axis nearest to its length
		first = np.zeros(len(me.polygons), int); me.polygons.foreach_get("loop_start", first); lv = np.zeros(len(me.loops), int); me.loops.foreach_get("vertex_index", lv); of = way[lab[lv[first]]]
		mi = np.zeros(len(me.polygons), int); me.polygons.foreach_get("material_index", mi); wood = np.isin(mi, at)
		if not (wood & (of != 0)).any(): continue
		s = len(me.materials); [me.materials.append(m) for m in new]; mi[wood & (of == 2)] = s; mi[wood & (of == 1)] = s + 1; me.polygons.foreach_set("material_index", mi.astype(np.int32)); me.update(); turned += int((wood & (of != 0)).sum())
	print("NOTE faces whose grain was turned:", turned, flush=True)


def window_candle():
	"""the candle of the house: the old one was a pillar of 28 corners with four beans stuck on it. The flame and its light stay where they are"""
	L = bpy.data.objects["Candle.001"].matrix_world.translation; sill = bpy.data.objects["Horse"].matrix_world.translation.z; bpy.data.objects.remove(bpy.data.objects["Candle"])
	u = 0.030 / 0.198; o = candle.wax((L.x, L.y, sill + 0.006), 0.168 / u, 0.198, u, 3); o.name = "Candle"; return o


def thin(sc, near=48.0, middle_=120.0, most=20000):
	"""far things need few faces: copies of the heavy shapes with a quarter and a sixteenth of them (the whole wood was 42 million);
	and the grass and the far trees throw no shadow: it cannot be seen in the picture, and it was nine tenths of the time (21 s -> 3 s)"""
	eyes = [bpy.data.objects[n].matrix_world.translation.copy() for n in ("Wide", "Tall")]; less = {}; saved = 0
	for o in [o for o in sc.objects if o.type == "MESH" and len(o.data.polygons) > most and o.data.users > 1]:
		c = sum((o.matrix_world @ Vector(b) for b in o.bound_box), Vector()) / 8; d = min((c - e).length for e in eyes); k = 1.0 if d < near else 0.24 if d < middle_ else 0.06
		if d > 60: o.visible_shadow = False
		if k == 1.0: continue
		if (o.data.name, k) not in less and o.data.name.startswith("Tree"): less[(o.data.name, k)] = lean(o.data, k < 0.1)
		if (o.data.name, k) not in less:
			t = bpy.data.objects.new("thin", o.data); sc.collection.objects.link(t); m = t.modifiers.new("d", "DECIMATE"); m.ratio = k; dg = bpy.context.evaluated_depsgraph_get(); less[(o.data.name, k)] = bpy.data.meshes.new_from_object(t.evaluated_get(dg)); bpy.data.objects.remove(t)
		saved += len(o.data.polygons); o.data = less[(o.data.name, k)]; saved -= len(o.data.polygons)
	if "Straw" in bpy.data.objects: bpy.data.objects["Straw"].visible_shadow = False
	print("NOTE thinned by", round(saved / 1e6, 1), "million faces", flush=True)


def finish(sc, name, last):
	grain(); sc.frame_start, sc.frame_end = 0, last; sc.frame_set(0)
	if name != "home": thin(sc)  # a single picture can wait for every leaf
	G.finish(sc)
	os.makedirs(OUT, exist_ok=True); p = os.path.join(OUT, name + ".blend"); bpy.ops.wm.save_as_mainfile(filepath=p, compress=False); print("SAVED", name, last + 1, "pictures", flush=True)


for shot in SHOTS:
	sc = begin(); z = ground_under(sc)
	if shot == "child":
		N = 288; go = 0.95; over_the_teeth(96.6); yaw = math.radians(2)
		base, light = walker(sc, None, yaw, 0.70, go)
		for f in range(0, N + 1, 2):
			y = 8.6 + go * f / FPS; x = -0.62 + 0.03 * y; base.location = (x, y, z(x, y) + 0.01); base.keyframe_insert("location", frame=f)
		sc.frame_set(0); edge(sc, base.location[:], 420.0, base=base)
		fly(sc, "Wide", lambda u: (mix((0.35, 0.4, z(0.35, 0.4) + 1.05), (0.30, 2.6, z(0.3, 2.6) + 1.35), u), mix((0.2, 40, 9.6), (-0.9, 40, 9.0), u)), 25, (0, N), 0.012, 1.0)
		fly(sc, "Tall", lambda u: (mix((-0.5, 0.2, z(-0.5, 0.2) + 1.0), (-0.45, 2.4, z(-0.45, 2.4) + 1.3), u), mix((-3.4, 40, 10.4), (-3.9, 40, 9.8), u)), 27, (0, N), 0.012, 1.0)
	elif shot == "castle":
		N = 180; over_the_teeth(98.5); windows_out(sc, 34, 128)
		for nm in ("Lantern", "LanternFlame", "Lantern.001"): bpy.data.objects.remove(bpy.data.objects[nm])
		fly(sc, "Wide", lambda u: (mix((-9, 60, 11.0), (-10.5, 72, 13.0), u), mix((-44, 285, 88), (-44, 285, 92), u)), 40, (0, N), 0.02, 3.0)
		fly(sc, "Tall", lambda u: (mix((-9, 60, 11.0), (-10.5, 72, 13.0), u), mix((-45, 285, 97), (-45, 285, 101), u)), 42, (0, N), 0.02, 3.0)
	elif shot == "window":
		N = 210
		for nm in ("Lantern", "LanternFlame", "Lantern.001"): bpy.data.objects.remove(bpy.data.objects[nm])
		n = (bpy.data.objects["Candle"].matrix_world.to_3x3() @ Vector((0, -1, 0))).normalized(); s = Vector((-n.y, n.x, 0))
		t = middle("Candle", "Horse"); window_candle(); wood_round_the_window(t.copy(), n); t.z += 0.10; print("NOTE the window", tuple(round(x, 2) for x in t), tuple(round(x, 2) for x in n))
		fly(sc, "Wide", lambda u: (mix(t + n * 4.6 + s * 0.9 + Vector((0, 0, 0.10)), t + n * 2.15 + s * 0.35 + Vector((0, 0, 0.04)), ease(u) * 0.6 + u * 0.4), mix(t, t, u)), 42, (0, N), 0.006, 5.0)
		fly(sc, "Tall", lambda u: (mix(t + n * 5.2 + s * 0.8 + Vector((0, 0, 0.12)), t + n * 2.6 + s * 0.3 + Vector((0, 0, 0.05)), ease(u) * 0.6 + u * 0.4), t + Vector((0, 0, 0.22 - 0.10 * u))), 52, (0, N), 0.006, 5.0)
	elif shot == "title":
		N = 330; windows_out(sc, -60, -30); yaw = math.radians(4)
		base, light = walker(sc, None, yaw, 1.0, 0.0, lantern=True)
		x, y = -0.42, 10.6; base.location = (x, y, z(x, y) + 0.0); edge(sc, base.location[:], 520.0)
		fly(sc, "Wide", lambda u: (mix((0.35, 1.2, z(0.35, 1.2) + 1.20), (0.32, 2.9, z(0.32, 2.9) + 1.45), 1 - (1 - u) ** 1.6), mix((0.2, 40, 9.6), (-0.4, 40, 10.4), u)), 25, (0, N), 0.010, 7.0)
		fly(sc, "Tall", lambda u: (mix((-0.45, 0.9, z(-0.45, 0.9) + 1.15), (-0.42, 2.6, z(-0.42, 2.6) + 1.4), 1 - (1 - u) ** 1.6), mix((-3.4, 40, 10.6), (-3.6, 40, 11.4), u)), 27, (0, N), 0.010, 7.0)
	elif shot == "home":  # not of the film: the road home, for the game's page. He is near and we are low, the castle stands over him
		N = 72; go = 1.0; yaw = math.radians(3); over_the_teeth(96.6)
		base, light = walker(sc, None, yaw, 1.0, go, sword=True); sc.view_settings.exposure += 0.22
		for f in range(0, N + 1, 2):
			y = 9.0 + go * f / FPS; x = 0.62 + 0.03 * (y - 9); base.location = (x, y, z(x, y) + 0.01); base.keyframe_insert("location", frame=f)
		edge(sc, (0.65, 9.6, z(0.65, 9.6)))
		eye = (0.30, 1.6, z(0.30, 1.6) + 0.66); fly(sc, "Wide", lambda u: (eye, (-0.55, 40, eye[2] + 8.4)), 30, (0, N), 0.0, 1.0); fly(sc, "Tall", lambda u: (eye, (-2.6, 40, eye[2] + 9.6)), 31, (0, N), 0.0, 1.0)
	finish(sc, shot, N)
