"""
bakelib.py - real surfaces for the few things that are looked at closely (2026-12-28; the Veteran's sword, the child's toys).

The other models of the game wear plain materials. A thing that somebody kneels down to look at wears pictures of its own:
its scratches, its rust, the grain of its wood, worn where a hand has been. They are drawn here as Cycles materials (nodes,
nothing painted by hand, nothing taken from anywhere) and baked into four maps: colour, normal, roughness, metalness.

	import bakelib as K
	K.begin()
	steel = K.Surface("Steel", fn)            # fn(g) wires a K.Graph and returns dict(color, rough, metal, bump or normal)
	... build objects, each with one of the surfaces ...
	ob = K.join([a, b, c], "Sword")
	K.unwrap(ob)
	K.bake(ob, folder, "sword", size=1024)     # sword_color.png, _normal, _rough, _metal, and sword.glb wearing them
	K.shots(ob, folder, "sword", [...])        # pictures to look at before anything goes on Roblox

One unit is one stud. Run: blender -b --factory-startup --python-exit-code 1 -P make_x.py
"""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix

SURFACES = {}


def quiet(scene):
	"""TLK_QUIET=<threads> in the environment: render on the processor alone, with that many threads and last in the queue
	(somebody is playing on this computer). True when it is so."""
	threads = int(os.environ.get("TLK_QUIET", "0") or 0)
	if threads < 1:
		return False
	import ctypes
	k = ctypes.windll.kernel32
	k.GetCurrentProcess.restype = ctypes.c_void_p
	k.SetPriorityClass(ctypes.c_void_p(k.GetCurrentProcess()), 0x40)
	scene.cycles.device = "CPU"
	scene.render.threads_mode = "FIXED"
	scene.render.threads = threads
	return True


def begin(samples=24):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	s = bpy.context.scene
	s.render.engine = "CYCLES"
	s.cycles.samples = samples
	s.cycles.use_denoising = False
	if quiet(s):
		return s
	prefs = bpy.context.preferences.addons["cycles"].preferences
	for kind in ("OPTIX", "CUDA"):
		try:
			prefs.compute_device_type = kind
			prefs.get_devices()
			if any(d.type == kind for d in prefs.devices):
				for d in prefs.devices:
					d.use = d.type == kind
				s.cycles.device = "GPU"
				break
		except TypeError:
			pass
	return s


class Graph:
	"""A thin hand for wiring nodes: every method returns a socket."""

	def __init__(self, tree):
		self.t = tree
		self.coord = tree.nodes.new("ShaderNodeTexCoord")

	def new(self, kind, **kw):
		n = self.t.nodes.new(kind)
		for k, v in kw.items():
			setattr(n, k, v)
		return n

	def link(self, a, b):
		if isinstance(a, (int, float)):
			b.default_value = a
		elif isinstance(a, (tuple, list)):
			b.default_value = tuple(a) + ((1.0,) if len(a) == 3 and len(b.default_value) == 4 else ())
		else:
			self.t.links.new(a, b)

	def obj(self):
		return self.coord.outputs["Object"]

	def attr(self, name):
		n = self.new("ShaderNodeAttribute", attribute_name=name)
		return n.outputs["Fac"]

	def math(self, op, a, b=0.0, c=None, clamp=False):
		n = self.new("ShaderNodeMath", operation=op, use_clamp=clamp)
		self.link(a, n.inputs[0])
		self.link(b, n.inputs[1])
		if c is not None:
			self.link(c, n.inputs[2])
		return n.outputs[0]

	def add(self, a, b): return self.math("ADD", a, b)
	def sub(self, a, b): return self.math("SUBTRACT", a, b)
	def mul(self, a, b): return self.math("MULTIPLY", a, b)
	def clamp(self, a): return self.math("ADD", a, 0.0, clamp=True)
	def inv(self, a): return self.math("SUBTRACT", 1.0, a, clamp=True)
	def least(self, a, b): return self.math("MINIMUM", a, b)
	def most(self, a, b): return self.math("MAXIMUM", a, b)
	def power(self, a, b): return self.math("POWER", a, b)

	def step(self, a, lo, hi):
		"""0 below lo, 1 above hi, smooth between (lo may be the larger one: then it falls)"""
		n = self.new("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
		flip = lo > hi
		self.link(a, n.inputs["Value"])
		n.inputs["From Min"].default_value = min(lo, hi)
		n.inputs["From Max"].default_value = max(lo, hi)
		n.inputs["To Min"].default_value = 1.0 if flip else 0.0
		n.inputs["To Max"].default_value = 0.0 if flip else 1.0
		return n.outputs["Result"]

	def split(self, v):
		n = self.new("ShaderNodeSeparateXYZ")
		self.link(v, n.inputs[0])
		return n.outputs[0], n.outputs[1], n.outputs[2]

	def place(self, v, scale=(1, 1, 1), turn=(0, 0, 0), move=(0, 0, 0)):
		n = self.new("ShaderNodeMapping")
		self.link(v, n.inputs["Vector"])
		n.inputs["Scale"].default_value = scale
		n.inputs["Rotation"].default_value = turn
		n.inputs["Location"].default_value = move
		return n.outputs[0]

	def noise(self, v, scale=5.0, detail=4.0, rough=0.55, warp=0.0):
		n = self.new("ShaderNodeTexNoise")
		self.link(v, n.inputs["Vector"])
		n.inputs["Scale"].default_value = scale
		n.inputs["Detail"].default_value = detail
		n.inputs["Roughness"].default_value = rough
		n.inputs["Distortion"].default_value = warp
		return n.outputs[0]

	def cells(self, v, scale=10.0, feature="F1", smooth=0.0):
		n = self.new("ShaderNodeTexVoronoi", feature=feature)
		self.link(v, n.inputs["Vector"])
		n.inputs["Scale"].default_value = scale
		if "Smoothness" in n.inputs and feature == "SMOOTH_F1":
			n.inputs["Smoothness"].default_value = smooth
		return n.outputs["Distance"]

	def mix(self, f, a, b):
		"""colours"""
		n = self.new("ShaderNodeMix", data_type="RGBA")
		self.link(f, n.inputs[0])
		self.link(a, n.inputs[6])
		self.link(b, n.inputs[7])
		return n.outputs[2]

	def lerp(self, f, a, b):
		"""numbers"""
		n = self.new("ShaderNodeMix", data_type="FLOAT")
		self.link(f, n.inputs[0])
		self.link(a, n.inputs[2])
		self.link(b, n.inputs[3])
		return n.outputs[0]

	def shade(self, colour, by):
		"""a colour made darker by a number"""
		n = self.new("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
		n.inputs[0].default_value = 1.0
		self.link(colour, n.inputs[6])
		c = self.new("ShaderNodeCombineColor")
		for i in range(3):
			self.link(by, c.inputs[i])
		self.link(c.outputs[0], n.inputs[7])
		return n.outputs[2]

	def scratches(self, seed=0, angles=(17, -31, 62), fine=70.0, sparse=0.60):
		"""thin lines that cross each other: 1 in a scratch"""
		total = 0.0
		for i, a in enumerate(angles):
			v = self.place(self.obj(), scale=(1, 1, 1), turn=(0, math.radians(a), math.radians(a * 0.3)), move=(seed + i * 7.3, i * 3.1, seed * 1.7))
			v = self.place(v, scale=(fine, fine * 0.6, 1.4))
			line = self.step(self.noise(v, 1.0, 2.0, 0.5), 0.70, 0.76)
			where = self.step(self.noise(self.place(self.obj(), move=(i * 5.0, seed, 2.0)), 2.6, 3.0), sparse - 0.08, sparse + 0.10)
			total = self.most(total, self.mul(line, where)) if i else self.mul(line, where)
		return total

	def rims(self, radius=0.02):
		"""1 where an edge stands out (worn first), 0 on flat ground"""
		b = self.new("ShaderNodeBevel", samples=8)
		b.inputs["Radius"].default_value = radius
		geo = self.new("ShaderNodeNewGeometry")
		dot = self.new("ShaderNodeVectorMath", operation="DOT_PRODUCT")
		self.link(b.outputs[0], dot.inputs[0])
		self.link(geo.outputs["Normal"], dot.inputs[1])
		return self.step(dot.outputs["Value"], 0.985, 0.80)

	def hollows(self, reach=0.25, only_local=True):
		"""1 where little light comes in (dirt lies there), 0 in the open"""
		n = self.new("ShaderNodeAmbientOcclusion", samples=16, only_local=only_local)
		n.inputs["Distance"].default_value = reach
		return self.inv(n.outputs["AO"])


class Surface:
	def __init__(self, name, wire, bump=1.0, reach=0.02):
		m = bpy.data.materials.new(name)
		m.use_nodes = True
		t = m.node_tree
		t.nodes.clear()
		g = Graph(t)
		said = wire(g)
		self.material = m
		self.out = t.nodes.new("ShaderNodeOutputMaterial")
		self.bsdf = t.nodes.new("ShaderNodeBsdfPrincipled")
		self.emit = t.nodes.new("ShaderNodeEmission")
		self.said = said
		g.link(said["color"], self.bsdf.inputs["Base Color"])
		g.link(said["rough"], self.bsdf.inputs["Roughness"])
		g.link(said.get("metal", 0.0), self.bsdf.inputs["Metallic"])
		if "bump" in said:
			b = t.nodes.new("ShaderNodeBump")
			b.inputs["Strength"].default_value = bump
			b.inputs["Distance"].default_value = reach
			g.link(said["bump"], b.inputs["Height"])
			t.links.new(b.outputs[0], self.bsdf.inputs["Normal"])
		self.g = g
		self.picture = t.nodes.new("ShaderNodeTexImage")
		self.show("bsdf")
		SURFACES[name] = self

	def show(self, what):
		t = self.material.node_tree
		for l in list(self.out.inputs["Surface"].links):
			t.links.remove(l)
		if what == "bsdf":
			t.links.new(self.bsdf.outputs[0], self.out.inputs["Surface"])
			return
		for l in list(self.emit.inputs["Color"].links):
			t.links.remove(l)
		v = self.said.get(what, 0.0)
		if isinstance(v, (int, float)):
			self.emit.inputs["Color"].default_value = (v, v, v, 1)
		elif isinstance(v, (tuple, list)):
			self.emit.inputs["Color"].default_value = tuple(v)[:3] + (1,)
		else:
			t.links.new(v, self.emit.inputs["Color"])
		t.links.new(self.emit.outputs[0], self.out.inputs["Surface"])


def add(name, bm, surface, angle=40):
	"""a bmesh becomes an object with this surface; faces out, smooth, sharp over `angle` degrees"""
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	me.shade_smooth()
	me.set_sharp_from_angle(angle=math.radians(angle))
	ob = bpy.data.objects.new(name, me)
	bpy.context.scene.collection.objects.link(ob)
	me.materials.append(surface.material)
	return ob


def solid(ob):
	"""its modifiers become its shape"""
	bpy.context.view_layer.update()
	dg = bpy.context.evaluated_depsgraph_get()
	me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
	ob.modifiers.clear()
	ob.data = me
	return ob


def only(ob):
	bpy.ops.object.select_all(action="DESELECT")
	ob.hide_set(False)
	ob.select_set(True)
	bpy.context.view_layer.objects.active = ob


def join(obs, name):
	for o in obs:
		solid(o)
		o.data.transform(o.matrix_world)
		o.matrix_world = Matrix.Identity(4)
	only(obs[0])
	for o in obs[1:]:
		o.select_set(True)
	if len(obs) > 1:
		bpy.ops.object.join()
	ob = bpy.context.view_layer.objects.active
	ob.name = name
	ob.data.name = name
	return ob


def unwrap(ob, angle=66, margin=0.004, keep=False):
	only(ob)
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	if not keep:
		bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
	bpy.ops.uv.select_all(action="SELECT")
	bpy.ops.uv.average_islands_scale()
	bpy.ops.uv.pack_islands(margin=margin, rotate=True)
	bpy.ops.object.mode_set(mode="OBJECT")


def bake(ob, folder, name, size=1024, margin=10, shadow=0.55, reach=0.35):
	"""the four maps; `shadow`: how much of the shade in its hollows is drawn into the colour (Roblox takes no such map)"""
	os.makedirs(folder, exist_ok=True)
	s = bpy.context.scene
	mine = [x for x in SURFACES.values() if x.material.name in [m.name for m in ob.data.materials]]
	only(ob)
	got = {}
	for what in ("color", "rough", "metal", "normal", "ao"):
		img = bpy.data.images.new(name + "_" + what, size, size, alpha=False, float_buffer=False)
		img.colorspace_settings.name = "sRGB" if what == "color" else "Non-Color"
		for x in mine:
			x.picture.image = img
			x.material.node_tree.nodes.active = x.picture
			x.show("bsdf" if what in ("normal", "ao") else what)
		s.cycles.samples = {"ao": 32, "normal": 8, "color": 16, "rough": 8, "metal": 8}[what]
		kw = dict(margin=margin, use_clear=True)
		if what == "normal":
			bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", **kw)
		elif what == "ao":
			w = s.world or bpy.data.worlds.new("w")
			s.world = w
			w.light_settings.distance = reach
			bpy.ops.object.bake(type="AO", **kw)
		else:
			bpy.ops.object.bake(type="EMIT", **kw)
		px = np.empty(size * size * 4, dtype=np.float32)
		img.pixels.foreach_get(px)
		got[what] = (img, px.reshape(-1, 4))
	for x in mine:
		x.show("bsdf")
	# the shade of the hollows goes into the colour
	img, px = got["color"]
	ao = got["ao"][1][:, :1]
	px[:, :3] *= (1 - shadow) + shadow * np.clip(ao, 0, 1)
	img.pixels.foreach_set(px.ravel())
	for what in ("color", "rough", "metal", "normal"):
		img = got[what][0]
		img.filepath_raw = os.path.join(folder, f"{name}_{what}.png")
		img.file_format = "PNG"
		img.save()
	# one picture with roughness in green and metalness in blue, as a .glb wants it
	orm = bpy.data.images.new(name + "_orm", size, size, alpha=False)
	orm.colorspace_settings.name = "Non-Color"
	o = np.ones_like(px)
	o[:, 1] = got["rough"][1][:, 0]
	o[:, 2] = got["metal"][1][:, 0]
	orm.pixels.foreach_set(o.ravel())
	orm.filepath_raw = os.path.join(folder, f"{name}_orm.png")
	orm.file_format = "PNG"
	orm.save()
	# the same thing wearing them
	m = bpy.data.materials.new(name)
	m.use_nodes = True
	t = m.node_tree
	b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
	def tex(i):
		n = t.nodes.new("ShaderNodeTexImage")
		n.image = i
		return n
	t.links.new(tex(got["color"][0]).outputs[0], b.inputs["Base Color"])
	sep = t.nodes.new("ShaderNodeSeparateColor")
	t.links.new(tex(orm).outputs[0], sep.inputs[0])
	t.links.new(sep.outputs[1], b.inputs["Roughness"])
	t.links.new(sep.outputs[2], b.inputs["Metallic"])
	nm = t.nodes.new("ShaderNodeNormalMap")
	t.links.new(tex(got["normal"][0]).outputs[0], nm.inputs["Color"])
	t.links.new(nm.outputs[0], b.inputs["Normal"])
	ob.data.materials.clear()
	ob.data.materials.append(m)
	only(ob)
	bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), use_selection=True, export_format="GLB", export_yup=True, export_apply=True, export_image_format="AUTO")
	ob.data.calc_loop_triangles()
	print("TRIANGLES", name, len(ob.data.loop_triangles), "SIZE", [round(v, 3) for v in ob.dimensions])
	return m


def look_at(ob, at, to):
	ob.location = at
	ob.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()


def shots(folder, name, views, size=(900, 900), samples=32, key=(1.0, 0.86, 0.68), ground=None):
	"""views: (from, to, lens). A warm fire on one side, a cold sky on the other."""
	s = bpy.context.scene
	w = bpy.data.worlds.new("night")
	w.use_nodes = True
	bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
	bg.inputs[0].default_value = (0.05, 0.065, 0.10, 1)
	bg.inputs[1].default_value = 0.9
	s.world = w
	lights = []
	for (col, power, at, to, big) in (
		(key, 260, (3.2, -3.4, 3.6), (0, 0, 1.6), 0.9),
		((0.55, 0.68, 1.0), 170, (-3.6, -1.2, 4.6), (0, 0, 1.4), 2.2),
		((1.0, 0.95, 0.9), 120, (0.4, 4.2, 3.0), (0, 0, 1.8), 1.2),
	):
		d = bpy.data.lights.new("l", "AREA")
		d.energy, d.color, d.size = power, col, big
		o = bpy.data.objects.new("l", d)
		s.collection.objects.link(o)
		look_at(o, at, to)
		lights.append(o)
	cd = bpy.data.cameras.new("c")
	cam = bpy.data.objects.new("c", cd)
	s.collection.objects.link(cam)
	s.camera = cam
	s.render.resolution_x, s.render.resolution_y = size
	s.cycles.samples = samples
	s.cycles.use_denoising = True
	s.view_settings.view_transform = "AgX"
	for i, (at, to, lens) in enumerate(views):
		look_at(cam, at, to)
		cd.lens = lens
		s.render.filepath = os.path.join(folder, f"{name}_view{i + 1}.png")
		bpy.ops.render.render(write_still=True)
