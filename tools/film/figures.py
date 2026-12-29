"""
figures.py - the game's own dead (and living) as skinned figures in Blender, for films and pictures.

The bodies are the one-piece bodies the game uses (docs/systems/ZombieLooks.md): fifteen skinned parts each, with bones down
to the fingers. bodies.json (tools/film/export_bodies.js) says which mesh belongs where; the meshes are <asset>.npz files. A
part that is not on this computer is taken from another body and fitted to the bones of this one.

Every bone rests in the same turn as Roblox's axes (x right, y up, -z forward), so a pose is written as plain turns:
  f = Figure("dead_guard", folder); f.place(P(0, 3, -40), yaw=180); f.walk(...)
"""
import bpy, json, math, os
import numpy as np

S = 0.28
PARTS = ["Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
NEXT = {"UpperTorso": "Head", "LeftUpperArm": "LeftLowerArm", "LeftLowerArm": "LeftHand", "LeftHand": "LeftHandMiddle2", "RightUpperArm": "RightLowerArm", "RightLowerArm": "RightHand",
	"RightHand": "RightHandMiddle2", "LeftUpperLeg": "LeftLowerLeg", "LeftLowerLeg": "LeftFoot", "LeftFoot": "LeftToeBase", "RightUpperLeg": "RightLowerLeg", "RightLowerLeg": "RightFoot", "RightFoot": "RightToeBase", "Head": "HeadBase", "LowerTorso": "UpperTorso"}
# whose arm or leg to borrow, best first
LEND = ["dead_burned", "dead_buried", "dead_guard", "dead_gravedigger", "dead_starved", "dead_spearman", "dead_soldier", "dead_scullion", "dead_villager", "dead_archer", "dead_huntsman", "dead_doctor"]
LIVING = ["living_man", "living_scribe", "living_archer", "living_woman"]


def rx(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(d): c, s = math.cos(math.radians(d)), math.sin(math.radians(d)); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def turn(x=0, y=0, z=0): return ry(y) @ rx(x) @ rz(z)


def other_side(b):
	return "Right" + b[4:] if b.startswith("Left") else "Left" + b[5:] if b.startswith("Right") else b


def quat(m):
	from mathutils import Matrix
	return Matrix(m.tolist()).to_quaternion()


def frame(down, fwd):
	"""the turn whose -y runs along `down` and whose -z leans toward `fwd`"""
	y = -down / np.linalg.norm(down); z = -(fwd - y * (fwd @ y)); z /= np.linalg.norm(z); x = np.cross(y, z)
	return np.stack([x, y, z], 1)


# ------------------------------------------------------------------ what they are made of
def surface(name, colour, rough=0.85, dark=0.25, scale=5.0, bump=0.5, weave=0.0, metal=0.0, sheen=0.0, deep=0.02, fine=0.35):
	"""old cloth, old skin, old bone: the hollows are dark, the edges worn pale (the `hollow` of each point is in the mesh)"""
	m = bpy.data.materials.get(name)
	if m: return m
	m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links
	b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
	h = n.new("ShaderNodeAttribute"); h.attribute_name = "hollow"
	co = n.new("ShaderNodeTexCoord")
	x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = 9; x.inputs["Roughness"].default_value = 0.68; l.new(co.outputs["Object"], x.inputs["Vector"])
	f = n.new("ShaderNodeTexNoise"); f.inputs["Scale"].default_value = scale * 9; f.inputs["Detail"].default_value = 4; l.new(co.outputs["Object"], f.inputs["Vector"])
	r = n.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = 0.30; r.color_ramp.elements[1].position = 0.72
	r.color_ramp.elements[0].color = (*[c * dark for c in colour], 1); r.color_ramp.elements[1].color = (*colour, 1)
	a = n.new("ShaderNodeMath"); a.operation = "MULTIPLY_ADD"; a.inputs[1].default_value = 0.62; l.new(h.outputs[2], a.inputs[0])
	q = n.new("ShaderNodeMapRange"); q.inputs["From Min"].default_value = 0.3; q.inputs["From Max"].default_value = 0.7; q.inputs["To Min"].default_value = -0.02; q.inputs["To Max"].default_value = 0.45; l.new(x.outputs[0], q.inputs["Value"])
	l.new(q.outputs[0], a.inputs[2]); l.new(a.outputs[0], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"])
	b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
	if sheen:
		try: b.inputs["Sheen Weight"].default_value = sheen
		except KeyError: pass
	hh = n.new("ShaderNodeMath"); hh.operation = "MULTIPLY_ADD"; hh.inputs[1].default_value = fine; l.new(f.outputs[0], hh.inputs[0]); l.new(x.outputs[0], hh.inputs[2])
	bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = deep; l.new(hh.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
	return m


def skins(kind):
	return {
		"bone": lambda: surface("Dead_Bone", (0.30, 0.245, 0.175), 0.52, 0.07, 7, 0.55, deep=0.0075, fine=0.12),  # skin: folds and stains, no grain, or it looks like plaster
		"flesh": lambda: surface("Dead_Flesh", (0.22, 0.185, 0.15), 0.52, 0.14, 8, 0.55, deep=0.0075, fine=0.12),
		"cloth": lambda: surface("Dead_Cloth", (0.115, 0.092, 0.070), 0.95, 0.18, 4, 0.6, sheen=0.15),
		"dark": lambda: surface("Dead_Dark", (0.045, 0.042, 0.042), 0.92, 0.22, 4, 0.6, sheen=0.2),
		"grey": lambda: surface("Dead_Grey", (0.15, 0.145, 0.135), 0.95, 0.2, 4, 0.6, sheen=0.15),
		"red": lambda: surface("Dead_Red", (0.085, 0.045, 0.040), 0.95, 0.2, 4, 0.6, sheen=0.15),
		"leather": lambda: surface("Dead_Leather", (0.075, 0.050, 0.035), 0.55, 0.25, 6, 0.5),
		"glove": lambda: surface("Living_Glove", (0.105, 0.062, 0.036), 0.48, 0.40, 5, 0.5, deep=0.0035, fine=0.10),  # seen from very near: hide, not rock
		"sleeve": lambda: surface("Living_Sleeve", (0.070, 0.062, 0.056), 0.92, 0.40, 5, 0.5, sheen=0.25, deep=0.005, fine=0.30),
		"iron": lambda: surface("Dead_Iron", (0.32, 0.30, 0.28), 0.42, 0.18, 6, 0.4, metal=0.85),
	}[kind]()


DRESS = {  # what each part of a body is made of
	"dead_guard": dict(Head="bone", UpperTorso="red", LowerTorso="red", hand="flesh", arm="grey", leg="cloth", foot="leather"),
	"dead_buried": dict(Head="bone", UpperTorso="grey", LowerTorso="grey", hand="flesh", arm="flesh", leg="cloth", foot="flesh"),
	"dead_burned": dict(Head="flesh", UpperTorso="cloth", LowerTorso="cloth", hand="flesh", arm="flesh", leg="dark", foot="leather"),
	"dead_soldier": dict(Head="flesh", UpperTorso="red", LowerTorso="cloth", hand="flesh", arm="cloth", leg="dark", foot="leather"),
	"dead_villager": dict(Head="flesh", UpperTorso="cloth", LowerTorso="cloth", hand="flesh", arm="cloth", leg="dark", foot="leather"),
	"dead_huntsman": dict(Head="dark", UpperTorso="dark", LowerTorso="dark", hand="flesh", arm="dark", leg="dark", foot="leather"),
	"dead_doctor": dict(Head="bone", UpperTorso="dark", LowerTorso="dark", hand="bone", arm="dark", leg="dark", foot="leather"),
}


def dress(who, part):
	d = DRESS.get(who, DRESS["dead_villager"])
	if part in d: return d[part]
	return d["hand" if "Hand" in part else "arm" if "Arm" in part else "foot" if "Foot" in part else "leg"]


class Figure:
	def __init__(self, who, folder, group="Undead", lend=None, scale=1.0, name=None, eyes=None, wear=None, bare=(), core=True, wrist=1.02):
		self.folder, self.who, self.wrist = folder, who, wrist
		self.scene = bpy.context.scene
		bodies = json.load(open(os.path.join(folder, "bodies.json")))
		self.bodies = bodies
		me = bodies[f"{group}/{who}"]["parts"]
		full = float(np.mean([np.linalg.norm(p["size"]) / max(np.linalg.norm(p["init"]), 1e-6) for p in me.values()]))
		self.J, self.up = {}, {}
		got = {}
		for part in PARTS:
			d = self._read(me[part]["mesh"]) if part in me else None
			if d:
				got[part] = d
				for b, j in d["J"].items(): self.J.setdefault(b, j)
				self.up.update(d["up"])
		self.own = set(got)
		# an arm or a leg of my own from the other side is better than anybody's
		for part in PARTS:
			if part in got: continue
			twin = other_side(part)
			if twin != part and twin in self.own:
				got[part] = self._mirror(got[twin])
				for b, j in got[part]["J"].items(): self.J.setdefault(b, j)
				for b, p in got[part]["up"].items(): self.up.setdefault(b, p)
		lend = lend or (LEND if who.startswith("dead") else LIVING)
		spare = {}
		for part in PARTS:
			if part in got: continue
			for other in lend:
				o = bodies.get(f"{group}/{other}")
				if not o or part not in o["parts"]: continue
				d = self._read(o["parts"][part]["mesh"])
				if not d and other_side(part) != part:
					d = self._read(o["parts"][other_side(part)]["mesh"]); d = self._mirror(d) if d else None
				if d: spare[part] = (other, d); break
		# the bones nobody of my own knows: from the lender, hung on the nearest one that is known
		for part in ("LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"):
			if part not in spare: continue
			other, d = spare[part]
			for b in d["order"]:
				p = d["up"].get(b)
				self.up.setdefault(b, p)
				if b not in self.J: self.J[b] = self.J[p] + (d["J"][b] - d["J"][p]) if p in self.J else d["J"][b]
		V, N, I, M, W, H = [], [], [], [], [], []; at = 0; mats = []
		waist = None
		for part in PARTS:
			if part in bare: continue  # (somebody else's head goes there)
			if part in got: d, src = got[part], who
			elif part in spare: src, d = spare[part]
			else: continue
			v = d["pos"].copy()
			if part not in got:
				a, z = part, NEXT[part]; k = 1.0
				if z in self.J and z in d["J"] and a in d["J"]:
					la, lb = np.linalg.norm(self.J[z] - self.J[a]), np.linalg.norm(d["J"][z] - d["J"][a])
					k = float(np.clip(la / max(lb, 1e-6), 0.8, 1.25))
				v = self.J[a] + (v - d["J"][a]) * k
			# the two halves of a body that come from two people must meet at the belt
			if part == "UpperTorso": waist = float(np.percentile(v[:, 1], 4))
			if part == "LowerTorso" and waist is not None:
				top, bot = float(np.percentile(v[:, 1], 98)), float(v[:, 1].min())
				if top < waist + 0.22:
					e = np.clip((v[:, 1] - bot) / (top - bot), 0, 1.05); v[:, 1] += (waist + 0.22 - top) * e
			kind = (wear or {}).get(part) or dress(who, part)
			mt = skins(kind)
			if mt not in mats: mats.append(mt)
			V.append(v); N.append(d["nrm"]); I.append(d["idx"] + at); M.append(np.full(len(d["idx"]), mats.index(mt))); H.append(self._hollow(v, d["nrm"], d["idx"]))
			for b, i, w in d["skin"]: W.append((b, i + at, w))
			at += len(v)
		# what is under the clothes: without it one looks through him wherever two pieces do not meet
		for (kind, v, n, i, skin) in (self._core(wear or {}, core if isinstance(core, str) else None) if core else ()):
			mt = skins(kind)
			if mt not in mats: mats.append(mt)
			V.append(v); N.append(n); I.append(i + at); M.append(np.full(len(i), mats.index(mt))); H.append(np.full(len(v), 0.42))
			for b, k, w in skin: W.append((b, k + at, w))
			at += len(v)
		V, N, I, M, H = np.concatenate(V), np.concatenate(N), np.concatenate(I), np.concatenate(M), np.concatenate(H)
		mesh = bpy.data.meshes.new(name or who)
		co = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1)
		mesh.vertices.add(len(co)); mesh.vertices.foreach_set("co", co.astype(np.float32).ravel())
		mesh.loops.add(I.size); mesh.loops.foreach_set("vertex_index", I.astype(np.int32).ravel())
		mesh.polygons.add(len(I)); mesh.polygons.foreach_set("loop_start", np.arange(0, I.size, 3, dtype=np.int32))
		mesh.update(calc_edges=True); mesh.polygons.foreach_set("material_index", M.astype(np.int32)); mesh.shade_smooth()
		nn = np.stack([N[:, 0], -N[:, 2], N[:, 1]], 1); mesh.normals_split_custom_set_from_vertices((nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)).tolist())
		for m in mats: mesh.materials.append(m)
		a = mesh.attributes.new("hollow", "FLOAT", "POINT"); a.data.foreach_set("value", H.astype(np.float32))
		self.mesh = bpy.data.objects.new(name or who, mesh); self.scene.collection.objects.link(self.mesh)
		by = {}
		for b, i, w in W: by.setdefault(b, []).append((i, w))
		self.scale = scale * full
		self._bones(name or who)
		for b, L in by.items():
			g = self.mesh.vertex_groups.new(name=b)
			for i, w in L:
				q = np.round(w * 32).astype(int)
				for lv in np.unique(q):
					if lv: g.add(i[q == lv].tolist(), lv / 32.0, "ADD")
		mod = self.mesh.modifiers.new("Bones", "ARMATURE"); mod.object = self.rig
		self.mesh.parent = self.rig
		self.size = V.max(0) - V.min(0); self.low = float(V[:, 1].min())
		if eyes: self.eyes(*eyes)

	def _core(self, wear, only=None):
		J = self.J; out = []; sides = 14
		kind = lambda part: wear.get(part) or dress(self.who, part)
		def tube(stations, kind):
			"""stations: (place, half width, half depth, {bone: weight})"""
			a = np.arange(sides) / sides * 2 * np.pi; P = np.array([s[0] for s in stations], float); d = np.gradient(P, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
			v, n = [], []
			for (p, w, k, _), t in zip(stations, d):
				x = np.array([1.0, 0, 0]) - t * t[0]; x /= np.linalg.norm(x); z = np.cross(x, t); r = x[None] * np.cos(a)[:, None] * w + z[None] * np.sin(a)[:, None] * k
				v.append(np.asarray(p) + r); n.append(r / np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-9))
			m = len(stations); i = (np.arange(m - 1)[:, None] * sides + np.arange(sides)[None]).ravel(); j = (np.arange(m - 1)[:, None] * sides + (np.arange(sides)[None] + 1) % sides).ravel()
			f = np.concatenate([np.stack([i, i + sides, j], -1), np.stack([j, i + sides, j + sides], -1)]); v, n = np.concatenate(v), np.concatenate(n)
			if (np.cross(v[f[0][1]] - v[f[0][0]], v[f[0][2]] - v[f[0][0]]) @ n[f[0][0]]) < 0: f = f[:, ::-1]
			skin = {}
			for q, s in enumerate(stations):
				for b, w in s[3].items(): skin.setdefault(b, []).append((q, w))
			out.append((kind, v, n, f, [(b, np.concatenate([np.arange(sides) + q * sides for q, _ in L]), np.concatenate([np.full(sides, w) for _, w in L])) for b, L in skin.items()]))
		need = ("LowerTorso", "UpperTorso", "Spine", "Chest", "Head", "HeadBase")
		if all(b in J for b in need) and not only:
			lt, ut, sp, ch, hd, hb = (J[b] for b in need); down = lt + np.array([0, -0.50, 0])
			tube([(down, 0.40, 0.24, {"LowerTorso": 1}), (lt, 0.52, 0.30, {"LowerTorso": 1}), (lt * 0.4 + ut * 0.6, 0.50, 0.30, {"LowerTorso": 0.6, "UpperTorso": 0.4}), (ut * 0.6 + sp * 0.4, 0.50, 0.30, {"UpperTorso": 1}), (sp, 0.52, 0.32, {"UpperTorso": 0.4, "Spine": 0.6}),
				(ch, 0.56, 0.32, {"Spine": 0.4, "Chest": 0.6}), (ch * 0.4 + hd * 0.6, 0.36, 0.24, {"Chest": 1})], kind("LowerTorso"))
			tube([(ch * 0.5 + hd * 0.5, 0.19, 0.19, {"Chest": 1}), (hd, 0.165, 0.165, {"Chest": 0.5, "Head": 0.5}), (hb + np.array([0, 0.10, 0.02]), 0.15, 0.15, {"Head": 0.5, "HeadBase": 0.5}), (hb + np.array([0, 0.34, 0.03]), 0.14, 0.14, {"HeadBase": 1})], "flesh")
		if all(b in J for b in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg")) and not only:  # hips and seat: the legs of these bodies begin apart from each other, and light came through between them
			h = (J["LeftUpperLeg"] + J["RightUpperLeg"]) / 2; w = min(0.65, abs(J["RightUpperLeg"][0] - J["LeftUpperLeg"][0]) / 2 + 0.22); L, R_ = "LeftUpperLeg", "RightUpperLeg"
			tube([(h + np.array([0, y, -0.02]), a, b, m) for y, a, b, m in ((0.40, 0.49, 0.29, {"LowerTorso": 1}), (0.22, w * 0.94, 0.33, {"LowerTorso": 1}), (0.06, w, 0.36, {"LowerTorso": 1}), (-0.10, w * 0.95, 0.37, {"LowerTorso": 1}), (-0.25, w * 0.72, 0.35, {"LowerTorso": 0.8, L: 0.1, R_: 0.1}),
				(-0.38, w * 0.44, 0.30, {"LowerTorso": 0.6, L: 0.2, R_: 0.2}), (-0.48, w * 0.24, 0.21, {"LowerTorso": 0.5, L: 0.25, R_: 0.25}), (-0.53, 0.04, 0.08, {"LowerTorso": 0.5, L: 0.25, R_: 0.25}))], kind("LeftUpperLeg"))
		for s in ("Left", "Right"):
			for (a, b, c, up), (ra, rb, rc), part in (((s + "UpperArm", s + "LowerArm", s + "Hand", "Chest"), (0.155, 0.125, 0.085), s + "LowerArm"), ((s + "UpperLeg", s + "LowerLeg", s + "Foot", "LowerTorso"), (0.27, 0.185, 0.115), s + "UpperLeg")):
				if not all(x in J for x in (a, b, c)): continue
				if only and b != only: continue
				A, B, D = J[a], J[b], J[c]; mix = lambda p, q, t: p * (1 - t) + q * t
				if only: tube([(mix(B, D, 0.25), rb, rb, {b: 1}), (mix(B, D, 0.7), rb * 0.9, rb * 0.8, {b: 1}), (mix(B, D, 0.98), rc * 1.05, rc * 0.9, {b: 0.6, c: 0.4}), (mix(B, D, 1.12), rc * 1.05, rc * 0.75, {c: 1})], "leather"); continue
				k = "flesh" if "Arm" in part else kind(part)
				tube([(mix(A, B, -0.03), ra * 0.9, ra * 0.9, {a: 1}), (mix(A, B, 0.45), ra * 1.02, ra * 1.02, {a: 1}), (mix(A, B, 0.86), rb * 1.02, rb * 1.02, {a: 0.85, b: 0.15}), (B, rb, rb, {a: 0.5, b: 0.5}), (mix(B, D, 0.14), rb * 1.02, rb * 1.02, {a: 0.15, b: 0.85}), (mix(B, D, 0.40), rb * 1.06, rb * 1.06, {b: 1}), *([(mix(B, D, 0.84), rc * 1.42, rc * 1.30, {b: 1}), (mix(B, D, 1.0), rc * 1.36, rc * 1.16, {b: 0.5, c: 0.5}), (mix(B, D, self.wrist), rc * 1.34, rc * 1.05, {c: 1})] if self.wrist > 1.1 else [(mix(B, D, self.wrist), rc, rc, {b: 0.7, c: 0.3})])], k)
		return out

	# -------------------------------------------------------------- reading
	def _read(self, number):
		f = os.path.join(self.folder, "mesh", f"{number}.npz")
		if not os.path.exists(f): return None
		s = np.load(f, allow_pickle=True)
		if "bones" not in s: return None
		bones = json.loads(str(s["bones"]))
		pos = s["pos"].astype(float); names = [b[0] for b in bones]; J = {b[0]: np.array(b[-1], float) for b in bones}
		root = J["HumanoidRootNode"].copy()
		up = {b[0]: (names[b[1]] if b[1] < len(names) else None) for b in bones}
		ids, w = s["sk_ids"], s["sk_w"]
		skin = []
		for k in np.unique(ids):
			if k < 0 or k >= len(names): continue
			ww = np.where(ids == k, w, 0).sum(1); i = np.nonzero(ww > 0.01)[0]
			if len(i): skin.append((names[k], i, ww[i]))
		return dict(pos=pos - root, nrm=s["nrm"].astype(float), idx=s["idx"].astype(np.int64), J={k: v - root for k, v in J.items()}, up=up, order=names, skin=skin)

	def _mirror(self, d):
		m = np.array([-1.0, 1, 1])
		return dict(pos=d["pos"] * m, nrm=d["nrm"] * m, idx=d["idx"][:, ::-1], J={other_side(k): v * m for k, v in d["J"].items()}, up={other_side(k): (other_side(v) if v else v) for k, v in d["up"].items()},
			order=[other_side(b) for b in d["order"]], skin=[(other_side(b), i, w) for b, i, w in d["skin"]])

	def _hollow(self, v, n, idx):
		"""how sunken each point is: 0 in a fold, 1 on an edge"""
		e = np.concatenate([idx[:, [0, 1]], idx[:, [1, 2]], idx[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
		s = np.zeros((len(v), 3)); c = np.zeros(len(v))
		np.add.at(s, e[:, 0], v[e[:, 1]]); np.add.at(c, e[:, 0], 1)
		mean = s / np.maximum(c, 1)[:, None]; out = -((mean - v) * n).sum(1)
		for _ in range(3):
			q = np.zeros(len(v)); np.add.at(q, e[:, 0], out[e[:, 1]]); out = 0.5 * out + 0.5 * q / np.maximum(c, 1)
		k = np.percentile(np.abs(out), 92) + 1e-9
		return np.clip(0.5 + 0.5 * out / k, 0, 1)

	def _bones(self, name):
		arm = bpy.data.armatures.new(name + "_bones"); self.rig = bpy.data.objects.new(name + "_rig", arm); self.scene.collection.objects.link(self.rig)
		bpy.context.view_layer.objects.active = self.rig; bpy.ops.object.mode_set(mode="EDIT")
		order = []
		def visit(b):
			if b in order or b is None: return
			visit(self.up.get(b)); order.append(b)
		for b in self.J: visit(b)
		for b in order:
			j = self.J[b]; e = arm.edit_bones.new(b); e.head = (j[0], -j[2], j[1]); e.tail = (j[0], -j[2], j[1] + 0.15); e.roll = 0
			p = self.up.get(b)
			if p: e.parent = arm.edit_bones[p]
		bpy.ops.object.mode_set(mode="OBJECT")
		self.order = order
		for pb in self.rig.pose.bones: pb.rotation_mode = "QUATERNION"
		self.rig.scale = (S * self.scale,) * 3
		self.rig.hide_render = False

	def eyes(self, at=(0.10, 0.10, -0.33), size=0.022, colour=(0.75, 0.9, 1.0), power=6.0):
		"""two pale lights deep in the skull; `at` from the bone at the bottom of the skull, in studs"""
		m = bpy.data.materials.new("Eyes"); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
		e = t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = (*colour, 1); e.inputs[1].default_value = power
		o = t.nodes.new("ShaderNodeOutputMaterial"); t.links.new(e.outputs[0], o.inputs[0]); self.eye_light = e
		self.eye = []
		for side in (-1, 1):
			bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=size); b = bpy.context.object; b.name = "Eye_of_" + self.who; b.data.materials.append(m)
			b.parent = self.rig; b.parent_type = "BONE"; b.parent_bone = "HeadBase"
			# a child of a bone hangs at the bone's tail, in the bone's axes (which are Roblox's)
			b.location = (at[0] * side, at[1] - 0.15, at[2]); self.eye.append(b)

	# -------------------------------------------------------------- standing and moving
	def place(self, at, yaw=0.0):
		"""feet on this point (Blender's metres); yaw 0 looks along Roblox's -z (Blender's +y)"""
		self.at, self.yaw = np.array(at, float), yaw
		self.rig.location = (at[0], at[1], at[2] - self.low * S * self.scale); self.rig.rotation_mode = "XYZ"; self.rig.rotation_euler = (0, 0, math.radians(yaw))

	def pose(self, turns, lift=(0, 0, 0)):
		"""turns: bone -> 3x3 turn against its parent; lift: the hips moved, studs"""
		for b in self.order:
			pb = self.rig.pose.bones[b]
			pb.rotation_quaternion = quat(turns[b]) if b in turns else (1, 0, 0, 0)
		self.rig.pose.bones["LowerTorso"].location = lift

	def key(self, frame):
		self.rig.keyframe_insert("location", frame=frame); self.rig.keyframe_insert("rotation_euler", frame=frame)
		for b in self.used:
			self.rig.pose.bones[b].keyframe_insert("rotation_quaternion", frame=frame)
		self.rig.pose.bones["LowerTorso"].keyframe_insert("location", frame=frame)

	def fist(self, side="Right", close=1.0, frame=None):
		"""the fingers round a haft"""
		for f in ("Index", "Middle", "Ring", "Pinky"):
			for k, a in ((1, 62), (2, 78), (3, 52)):
				pb = self.rig.pose.bones.get(f"{side}Hand{f}{k}")
				if pb: pb.rotation_quaternion = quat(turn(a * close, 0, 0)); (pb.keyframe_insert("rotation_quaternion", frame=frame) if frame is not None else None)
		for k, x, y in ((1, 15, -45), (2, 8, -8), (3, 10, -8)):
			pb = self.rig.pose.bones.get(f"{side}HandThumb{k}")
			if pb: pb.rotation_quaternion = quat(turn(x * close, (1 if side == "Right" else -1) * y * close, 0)); (pb.keyframe_insert("rotation_quaternion", frame=frame) if frame is not None else None)

	def hold(self, side="Right", radius=0.072, lean=(16, -8), finger=0.030, palm=0.046, thumb=0.038):
		"""closes the hand round a haft of this radius (studs of the body): every joint of every finger is laid on the circle round the haft, the thumb comes
		over from the other side. Gives back where the haft then runs, seen from the wrist, in the body's own axes: (a point of it, its direction toward the thumb)"""
		J = self.J; O = J[side + "Hand"]; at = lambda f, k: J[f"{side}Hand{f}{k}"] - O; un = lambda v: v / np.linalg.norm(v); four = ("Index", "Middle", "Ring", "Pinky")
		def spin(ax, an): c, s = math.cos(an), math.sin(an); K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
		across = un(at("Pinky", 1) - at("Index", 1)); u = np.mean([un(at(f, 3) - at(f, 1)) for f in four], 0); u = un(u - across * (u @ across)); bend = np.mean([(at(f, 3) - at(f, 2)) / np.linalg.norm(at(f, 3) - at(f, 2)) - (at(f, 2) - at(f, 1)) / np.linalg.norm(at(f, 2) - at(f, 1)) for f in four], 0); n = np.cross(across, u); n = n if n @ bend > 0 else -n
		C = lambda f, b: at(f, 1) + (radius + palm) * (math.cos(math.radians(b)) * n + math.sin(math.radians(b)) * u)
		c0, c1 = C("Index", lean[0]), C("Pinky", lean[1]); a = un(c1 - c0); u = un(u - a * (u @ a)); n = un(n - a * (n @ a) - u * (n @ u)); sg = 1.0 if np.cross(u, n) @ a > 0 else -1.0  # turning by +sg round a goes from the fingers' way toward the palm's side
		flat = lambda p: np.array([(p - c0) @ u, (p - c0) @ n]); ang = lambda v: math.atan2(v[1], v[0]); set_ = lambda b, G: setattr(self.rig.pose.bones[b], "rotation_quaternion", quat(G)); R = radius + finger
		for f in four:
			P = [at(f, 1), at(f, 2), at(f, 3)]; P.append(P[2] + un(P[2] - P[1]) * 0.075); here = flat(P[0]); G0 = np.eye(3)
			for k in range(3):
				seg = flat(P[k + 1]) - flat(P[k]); L = float(np.linalg.norm(seg)); d = float(np.linalg.norm(here)); r = R if k < 2 else radius + finger * 0.85
				# where on the circle round the haft the next joint can lie: of the two places the one further round
				ca = (d * d + r * r - L * L) / (2 * d * r); w = math.acos(max(-1.0, min(1.0, ca))); base = ang(here); there = r * np.array([math.cos(base + w), math.sin(base + w)]); go = there - here; an = ang(go) - ang(seg); an = (an + math.pi) % (2 * math.pi) - math.pi
				G = spin(a, sg * an); set_(f"{side}Hand{f}{k + 1}", G0.T @ G); G0 = G; here = here + L * go / max(np.linalg.norm(go), 1e-9)
		# the thumb: sought by trying, small steps that make it better
		T = [at("Thumb", 1), at("Thumb", 2), at("Thumb", 3)]; T.append(T[2] + un(T[2] - T[1]) * 0.095); s = [T[i + 1] - T[i] for i in range(3)]; rng = np.random.default_rng(3); far = lambda p: float(np.linalg.norm(flat(p)))
		def rot(v): an = float(np.linalg.norm(v)); return spin(v / an, an) if an > 1e-6 else np.eye(3)
		def chain(x): g1 = rot(x[0:3]); g2 = g1 @ rot(x[3:6]); g3 = g2 @ rot(x[6:9]); p2 = T[0] + g1 @ s[0]; p3 = p2 + g2 @ s[1]; return p2, p3, p3 + g3 @ s[2]
		def cost(x):
			p2, p3, p4 = chain(x); m = (p3 + p4) / 2; want = radius + thumb; q = 0.0
			for p, e in ((p2, 0.012), (p3, 0.0), (m, -0.004), (p4, 0.0)): z = far(p) - want - e; q += (z * z * 60 if z < 0 else z * z * (4 if e == 0.012 else 26))
			t = ang(flat(p4)); q += 0.10 * (math.radians(112) - t) ** 2 + 5.0 * ((p4 - c0) @ a + 0.020) ** 2; return q + 0.004 * float(x[0:3] @ x[0:3]) + 0.010 * float(x[3:9] @ x[3:9])
		x = np.zeros(9); best = cost(x); step = 0.5
		for i in range(9000):
			y = x + rng.normal(0, step, 9) * (rng.random(9) < 0.4); c = cost(y)
			if c < best: x, best = y, c
			if i % 1500 == 1499: step *= 0.45
		for k in range(3): set_(f"{side}HandThumb{k + 1}", rot(x[3 * k:3 * k + 3]))
		p = chain(x); print("NOTE hold: thumb", [round(far(v), 3) for v in p], "round", [round(math.degrees(ang(flat(v)))) for v in p], "worth", round(best, 4))
		mid = (C("Middle", (lean[0] + lean[1]) / 2) + C("Ring", (lean[0] + lean[1]) / 2)) / 2; mid = c0 + a * ((mid - c0) @ a); self.haft = (mid, -a); return self.haft

	used = ["LowerTorso", "UpperTorso", "Spine", "Chest", "Head", "HeadBase", "LeftClavicle", "RightClavicle", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]

	def legs(self, turns, lift, feet, pitch=(0, 0)):
		"""bends the legs so that the ankles stand on `feet` (left, right; studs, the figure's own axes)"""
		J = self.J; G = turns.get("LowerTorso", np.eye(3)); hips = J["LowerTorso"] + np.asarray(lift, float)
		for i, side in enumerate(("Left", "Right")):
			h, k, a = J[side + "UpperLeg"], J[side + "LowerLeg"], J[side + "Foot"]
			H = hips + G @ (h - J["LowerTorso"]); A = np.asarray(feet[i], float)
			l1, l2 = np.linalg.norm(k - h), np.linalg.norm(a - k); d = A - H; L = min(np.linalg.norm(d), (l1 + l2) * 0.998); u = d / np.linalg.norm(d)
			fwd = np.array([(-0.08, 0.08)[i], 0.0, -1.0]); v = fwd - u * (fwd @ u); v /= np.linalg.norm(v)
			ca = np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1); K = H + u * l1 * ca + v * l1 * math.sqrt(1 - ca * ca); A = H + u * L
			rest = np.array([0, 0, -1.0])
			G1 = frame(K - H, v) @ frame(k - h, rest).T; G2 = frame(A - K, v) @ frame(a - k, rest).T
			turns[side + "UpperLeg"] = G.T @ G1; turns[side + "LowerLeg"] = G1.T @ G2; turns[side + "Foot"] = G2.T @ rx(-pitch[i])
		return turns

	def arm(self, T, side, up=10, open=5, flex=20, inward=0, droop=14, hang=6):
		"""an arm told the way one would say it, whatever way the body happens to rest: raised `up` degrees from hanging down,
		`open` away from the middle when it is raised, the elbow bent by `flex` and turned `inward`, the hand drooping"""
		sg = 1 if side == "Left" else -1; J = self.J; a, f = J[side + "LowerArm"] - J[side + "UpperArm"], J[side + "Hand"] - J[side + "LowerArm"]
		away = lambda v: math.degrees(math.atan2(abs(v[0]), -v[1])); ahead = lambda v: math.degrees(math.atan2(-v[2], math.hypot(v[0], v[1])))
		zu, zf = away(a) - hang, away(f)
		T[side + "UpperArm"] = ry(sg * open) @ rx(up - ahead(a)) @ rz(sg * zu)
		T[side + "LowerArm"] = rz(-sg * zu) @ ry(-sg * inward) @ rx(flex - ahead(f) + ahead(a)) @ rz(sg * zf)
		T[side + "Hand"] = rz(-sg * zf) @ rx(-droop) @ rz(sg * zf)

	def ankle(self, side):
		return self.J[side + "Foot"].copy()

	def gait(self, t, speed, run=0.0, seed=0.0, reach=0.4, sway=1.0, lame=0.25, lean=None, look=0.0, nod=0.0):
		"""one moment of the way the dead go: a shuffle, one leg worse than the other; run = 0 walks, 1 runs. speed: studs/s"""
		k = self.scale; v = speed / k  # in the body's own size
		beat = (0.62 + 0.13 * v) * (1 - run) + (1.35 + 0.045 * v) * run  # steps a second for one foot
		ph = t * beat + seed; stride = v / beat; stand = 0.62 * (1 - run) + 0.40 * run
		feet, pit = [], []
		for i, off in enumerate((0.0, 0.5)):
			p = (ph + off) % 1.0; a = self.ankle(("Left", "Right")[i]); bad = lame * (1 - run) if i == 1 else 0.0
			reachz = stride * stand / 2
			if p < stand:
				z = -reachz + 2 * reachz * (p / stand); y = 0.0; q = p / stand; pt = 8 * (1 - q) ** 4 - (24 + 26 * run) * max(0, q - 0.7) / 0.3 * (1 - bad)
				y = 0.22 * max(0, (q - 0.72) / 0.28) ** 1.5 * (1 - bad)
			else:
				q = (p - stand) / (1 - stand); e = q * q * (3 - 2 * q); z = reachz - 2 * reachz * e
				y = (0.22 * (1 - q) + (0.34 + 0.9 * run) * math.sin(math.pi * q) ** 0.9) * (1 - 0.75 * bad); pt = (-24 - 40 * run) * (1 - q) ** 1.5 + 10 * q * q
			feet.append(a * np.array([0.8, 1, 1]) + np.array([0, y, z + 0.12])); pit.append(pt)
		s1, s2, c1 = math.sin(2 * math.pi * ph), math.sin(4 * math.pi * ph), math.cos(2 * math.pi * ph)
		lift = np.array([0.10 * sway * s1, -0.20 - 0.07 * s2 - 0.22 * run + 0.13 * run * s2, 0.0])
		lean = (-13 - 12 * run) if lean is None else lean
		w = math.sin(t * 1.7 + seed * 9); w2 = math.sin(t * 2.9 + seed * 5)
		T = {"LowerTorso": turn(lean * 0.35, 9 * c1 * (0.6 + 0.5 * run), 3.5 * sway * s1), "UpperTorso": turn(lean * 0.35, -6 * c1, -2.0 * sway * s1), "Spine": turn(lean * 0.4, -5 * c1, -2.5 * sway * s1 + 2 * w),
			"Chest": turn(lean * 0.45, -5 * c1 * (1 + run), -2.0 * sway * s1 + 2 * w2), "Head": turn(12 + 6 * run + nod, look * 0.5, 5 * w), "HeadBase": turn(8 + 3 * s2, look * 0.5 + 4 * w2, 6 * w + 5 * sway * s1)}
		swing = 16 * (1 - run) + 26 * run
		for i, side in enumerate(("Left", "Right")):
			sg = (1, -1)[i]; ss = c1 * sg
			up = reach * 62 + 10 * run
			T[side + "Clavicle"] = turn(0, 0, sg * -4)
			self.arm(T, side, up * (1 - 0.35 * (i == 1) * (1 - run)) + swing * ss + 4 * w, 9 - 6 * reach, 20 + 26 * reach + 10 * run + 9 * w2 * sg, 6, 18 + 10 * w * sg)
		self.legs(T, lift, feet, pit)
		return T, lift

	def walk(self, start, yaw, speed, frames, fps=60, step=1, **kw):
		"""walks (or runs) straight on from `start` (Blender's metres) for these frames"""
		first, last = frames; d = np.array([-math.sin(math.radians(yaw)), math.cos(math.radians(yaw)), 0.0]); z = kw.pop("ground", None); t0 = kw.pop("t0", 0.0)
		for f in range(first, last + 1, step):
			t = (f - first) / fps; at = np.array(start, float) + d * speed * S * t
			if z: at[2] = z(at[0], at[1])
			self.place(at, yaw); T, lift = self.gait(t + t0, speed, **kw); self.pose(T, lift); self.key(f)
