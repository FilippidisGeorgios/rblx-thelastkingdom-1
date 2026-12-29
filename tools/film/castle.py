"""
castle.py - builds a piece of the game's own castle in Blender, for films and pictures.

The castle comes out of our place file by tools/film/export_place.js (world.json, parts.f32, meshes.f32, terrain.*), the
shapes of the models from a folder of <asset number>.npz (tools/film/README.md says how they are gathered) and from our
own GLBs. Studs become metres (0.28), Roblox's (x, y up, z) becomes Blender's (x, -z, y).

  import castle as C
  c = C.Castle(folder, meshes)          # reads the numbers, builds nothing
  c.build(eye=(x, y, z), far=220)       # studs, Roblox's axes: everything that can be seen from there
"""
import bpy, json, math, os
import numpy as np

S = 0.28
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
MATS = os.path.join(ROOT, "assets", "Materials")


def to_blender(p):
	"""studs, Roblox's axes -> metres, Blender's axes; works on one point or on a table of them"""
	p = np.asarray(p, dtype=np.float64)
	return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1) * S


def linear(c):
	c = np.asarray(c, dtype=np.float32)
	return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


# ------------------------------------------------------------------ which of Roblox's surfaces is drawn how
KIND = {256: "smooth", 272: "smooth", 288: "neon", 512: "oak", 528: "planks", 784: "stone", 788: "stone", 800: "stone", 816: "stone",
	832: "stone", 848: "stone", 864: "stone", 880: "stone", 896: "stone", 912: "stone", 1040: "iron", 1056: "iron", 1088: "iron", 1280: "grass", 1284: "grass",
	1296: "ground", 1312: "cloth", 1328: "ground", 1344: "ground", 1360: "ground", 1376: "ground", 1392: "ground", 1536: "glass", 1568: "glass",
	1584: "glass", 2308: "shingle", 2309: "leather", 2310: "plaster"}
VARIANT = [("TLK_Thatch", "thatch"), ("TLK_Hay", "hay"), ("TLK_Burlap", "burlap"), ("TLK_Iron", "iron"), ("TLK_OakBeam", "oak"),
	("TLK_Shingles", "shingle"), ("TLK_Daub", "plaster"), ("TLK_Charred", "charred"), ("TLK_OldPlanks", "planks"), ("TLK_Bark", "bark"),
	("TLK_Canvas", "cloth"), ("TLK_Mail", "iron"), ("TLK_OldIron", "iron"), ("TLK_OldLinen", "cloth"), ("TLK_OldWool", "cloth"),
	("TLK_Parchment", "parchment"), ("TLK_YardMud", "ground"), ("TLK_Cobbles", "stone"), ("TLK_Rubble", "stone")]
GRAINED = {"oak", "planks", "charred", "bark", "hay", "thatch"}
TERRAIN = {1: "water", 2: "grass", 3: "stone", 4: "stone", 5: "stone", 6: "sand", 8: "rock", 11: "sand", 12: "mud", 13: "rock", 14: "mud", 16: "rock", 17: "stone", 19: "grass", 20: "sand"}
TERRAIN_COLOUR = {1: (0.03, 0.05, 0.06), 2: (0.29, 0.32, 0.20), 3: (0.42, 0.42, 0.42), 4: (0.46, 0.45, 0.44), 6: (0.55, 0.48, 0.38), 8: (0.36, 0.35, 0.34),
	11: (0.45, 0.38, 0.30), 12: (0.25, 0.20, 0.16), 13: (0.2, 0.2, 0.2), 14: (0.35, 0.29, 0.23), 16: (0.25, 0.25, 0.25), 19: (0.28, 0.33, 0.18), 20: (0.60, 0.58, 0.55)}


# a few models of the castle carry a painted skin of their own, which is not ours to take along: what each of them is made of, and its colour
SKINS = {"86479112667058": ("iron", (0.36, 0.33, 0.30)), "138433048135240": ("cloth", (0.46, 0.39, 0.32)), "120347177079753": ("planks", (0.56, 0.46, 0.36)), "94642483333769": ("oak", (0.50, 0.38, 0.27)),
	"78172785816251": ("oak", (0.48, 0.36, 0.26)), "70674142416794": ("burlap", (0.60, 0.52, 0.40)), "124102913651592": ("planks", (0.46, 0.35, 0.26)), "4958273060": ("bark", (0.50, 0.44, 0.38)),
	"104396178747180": ("bark", (0.52, 0.44, 0.36)), "100116843479668": ("hay", (0.60, 0.48, 0.30)), "77424110412570": ("iron", (0.30, 0.29, 0.28)), "121540667731195": ("oak", (0.44, 0.34, 0.25)),
	"101294998375081": ("iron", (0.20, 0.19, 0.18)), "131883889380005": ("hay", (0.62, 0.52, 0.32)), "79316051763881": ("oak", (0.46, 0.35, 0.25)), "122457574700241": ("plaster", (0.62, 0.56, 0.46)), "106081806374109": ("plaster", (0.62, 0.56, 0.46))}


def our_shapes(folder=os.path.join(ROOT, "assets", "Models")):
	"""the shapes of our own .glb files by the name of the piece, turned half round as Studio does when it brings them in"""
	import struct
	kinds = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}; many = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
	out = {}
	for d, _, files in os.walk(folder):
		for f in files:
			if not f.endswith(".glb"): continue
			b = open(os.path.join(d, f), "rb").read(); n = struct.unpack_from("<I", b, 12)[0]; j = json.loads(b[20:20 + n]); raw = b[20 + n + 8:]
			def read(i):
				a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = kinds[a["componentType"]]; k = many[a["type"]]; at = v.get("byteOffset", 0) + a.get("byteOffset", 0); step = v.get("byteStride") or np.dtype(t).itemsize * k
				if step == np.dtype(t).itemsize * k: return np.frombuffer(raw, t, a["count"] * k, at).reshape(-1, k)
				return np.stack([np.frombuffer(raw, t, k, at + step * q) for q in range(a["count"])])
			for node in j["nodes"]:
				if "mesh" not in node: continue
				P, N, I, U, at = [], [], [], [], 0
				for p in j["meshes"][node["mesh"]]["primitives"]:
					v = read(p["attributes"]["POSITION"]).astype(np.float64); P.append(v); N.append(read(p["attributes"]["NORMAL"]).astype(np.float64) if "NORMAL" in p["attributes"] else np.zeros_like(v))
					U.append(read(p["attributes"]["TEXCOORD_0"]).astype(np.float64) if "TEXCOORD_0" in p["attributes"] else np.zeros((len(v), 2)))
					I.append(read(p["indices"]).astype(np.int64).reshape(-1, 3) + at); at += len(v)
				turn = np.array([-1.0, 1, -1]); out.setdefault(node["name"], dict(pos=np.concatenate(P) * turn, nrm=np.concatenate(N) * turn, idx=np.concatenate(I), uv=np.concatenate(U)))
	return out


# ------------------------------------------------------------------ surfaces
class Paint:
	"""the surfaces: photographs of real stuff that lie in assets/Materials (CC0), tinted by the colour the piece has in the game"""

	def __init__(self):
		self.made = {}

	def image(self, path, colour=True):
		im = bpy.data.images.load(path, check_existing=True)
		if not colour:
			im.colorspace_settings.name = "Non-Color"
		return im

	def base(self, name):
		m = bpy.data.materials.new(name)
		m.use_nodes = True
		t = m.node_tree
		b = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
		return m, t, t.nodes, t.links, b

	def textured(self, name, folder, colour, normal, rough, tile, gain=1.0, bump=1.0, roughness=(0.55, 1.0), metal=0.0, dirt=0.35, sat=1.0, tint=1.0, value=None):
		m, t, n, l, b = self.base(name)
		uv = n.new("ShaderNodeUVMap"); uv.uv_map = "studs"
		mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / tile,) * 3
		l.new(uv.outputs[0], mp.inputs[0])
		col = n.new("ShaderNodeAttribute"); col.attribute_name = "tint"
		c = n.new("ShaderNodeTexImage"); c.image = self.image(os.path.join(MATS, folder, colour))
		l.new(mp.outputs[0], c.inputs[0])
		out = c.outputs[0]
		if sat != 1.0 or value:
			h = n.new("ShaderNodeHueSaturation"); h.inputs["Saturation"].default_value = sat; h.inputs["Value"].default_value = value or 1.0
			l.new(out, h.inputs["Color"]); out = h.outputs[0]
		mul = n.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = tint; mul.clamp_result = False
		l.new(out, mul.inputs[6]); l.new(col.outputs[0], mul.inputs[7])
		# years of dirt: big soft patches, darker
		co = n.new("ShaderNodeTexCoord")
		no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 0.55; no.inputs["Detail"].default_value = 6; no.inputs["Roughness"].default_value = 0.62
		l.new(co.outputs["Object"], no.inputs["Vector"])
		r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = 0.35; r.inputs["From Max"].default_value = 0.68
		r.inputs["To Min"].default_value = gain * (1 - dirt); r.inputs["To Max"].default_value = gain
		l.new(no.outputs[0], r.inputs["Value"])
		g = n.new("ShaderNodeVectorMath"); g.operation = "SCALE"
		l.new(mul.outputs[2], g.inputs[0]); l.new(r.outputs[0], g.inputs["Scale"])
		l.new(g.outputs[0], b.inputs["Base Color"])
		if rough:
			ro = n.new("ShaderNodeTexImage"); ro.image = self.image(os.path.join(MATS, folder, rough), False)
			l.new(mp.outputs[0], ro.inputs[0])
			rr = n.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = roughness
			l.new(ro.outputs[0], rr.inputs["Value"]); l.new(rr.outputs[0], b.inputs["Roughness"])
		else:
			b.inputs["Roughness"].default_value = roughness[1]
		if normal:
			nt = n.new("ShaderNodeTexImage"); nt.image = self.image(os.path.join(MATS, folder, normal), False)
			l.new(mp.outputs[0], nt.inputs[0])
			nm = n.new("ShaderNodeNormalMap"); nm.uv_map = "studs"; nm.inputs["Strength"].default_value = bump
			l.new(nt.outputs[0], nm.inputs["Color"]); l.new(nm.outputs[0], b.inputs["Normal"])
		b.inputs["Metallic"].default_value = metal
		return m

	def stone(self, name, courses=False, wet=0.0):
		"""plain grey stone; `courses`: a wall laid in rows of cut blocks"""
		m, t, n, l, b = self.base(name)
		uv = n.new("ShaderNodeUVMap"); uv.uv_map = "studs"
		co = n.new("ShaderNodeTexCoord")
		col = n.new("ShaderNodeAttribute"); col.attribute_name = "tint"
		mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / 6.2,) * 3
		l.new(uv.outputs[0], mp.inputs[0])
		tex = n.new("ShaderNodeTexImage"); tex.image = self.image(os.path.join(MATS, "rock_wall_08", "Diffuse_1k.jpg")); l.new(mp.outputs[0], tex.inputs[0])
		bw = n.new("ShaderNodeRGBToBW"); l.new(tex.outputs[0], bw.inputs[0])
		big = n.new("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = 0.42; big.inputs["Detail"].default_value = 7; big.inputs["Roughness"].default_value = 0.66
		l.new(co.outputs["Object"], big.inputs["Vector"])
		fine = n.new("ShaderNodeTexNoise"); fine.inputs["Scale"].default_value = 9.0; fine.inputs["Detail"].default_value = 6; fine.inputs["Roughness"].default_value = 0.6
		l.new(co.outputs["Object"], fine.inputs["Vector"])

		def rng(src, a, z, lo, hi):
			r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = a, z
			r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = lo, hi
			l.new(src, r.inputs["Value"]); return r.outputs[0]

		def times(a, c):
			x = n.new("ShaderNodeMath"); x.operation = "MULTIPLY"; l.new(a, x.inputs[0]); l.new(c, x.inputs[1]); return x.outputs[0]

		shade = times(rng(big.outputs[0], 0.32, 0.70, 0.45, 1.12), rng(fine.outputs[0], 0.3, 0.7, 0.72, 1.12))
		shade = times(shade, rng(bw.outputs[0], 0.03, 0.42, 0.62, 1.18))
		height = rng(bw.outputs[0], 0.0, 0.5, 0.0, 0.35)
		add = n.new("ShaderNodeMath"); add.operation = "ADD"; l.new(height, add.inputs[0]); l.new(rng(fine.outputs[0], 0.2, 0.8, 0.0, 0.45), add.inputs[1]); height = add.outputs[0]
		if courses:
			# rows of cut blocks, each with its own shade, the joints sunk; the edge of a block is not quite straight
			wob = n.new("ShaderNodeTexNoise"); wob.inputs["Scale"].default_value = 0.55; wob.inputs["Detail"].default_value = 3
			l.new(uv.outputs[0], wob.inputs["Vector"])
			off = n.new("ShaderNodeVectorMath"); off.operation = "SUBTRACT"; off.inputs[1].default_value = (0.5, 0.5, 0.5); l.new(wob.outputs[1], off.inputs[0])
			sc = n.new("ShaderNodeVectorMath"); sc.operation = "SCALE"; sc.inputs["Scale"].default_value = 0.16; l.new(off.outputs[0], sc.inputs[0])
			ad = n.new("ShaderNodeVectorMath"); ad.operation = "ADD"; l.new(uv.outputs[0], ad.inputs[0]); l.new(sc.outputs[0], ad.inputs[1])
			br = n.new("ShaderNodeTexBrick"); br.offset = 0.5; br.squash = 1.0
			br.inputs["Color1"].default_value = (0.55, 0.55, 0.55, 1); br.inputs["Color2"].default_value = (1.12, 1.12, 1.12, 1); br.inputs["Mortar"].default_value = (0.30, 0.30, 0.30, 1)
			br.inputs["Scale"].default_value = 1.0; br.inputs["Mortar Size"].default_value = 0.055; br.inputs["Mortar Smooth"].default_value = 0.35
			br.inputs["Brick Width"].default_value = 3.3; br.inputs["Row Height"].default_value = 1.65
			l.new(ad.outputs[0], br.inputs["Vector"])
			sep = n.new("ShaderNodeRGBToBW"); l.new(br.outputs[0], sep.inputs[0])
			shade = times(shade, sep.outputs[0])
			inv = n.new("ShaderNodeMath"); inv.operation = "MULTIPLY_ADD"; inv.inputs[1].default_value = -0.9; l.new(br.outputs[1], inv.inputs[0]); l.new(height, inv.inputs[2]); height = inv.outputs[0]
			per = n.new("ShaderNodeMath"); per.operation = "MULTIPLY_ADD"; per.inputs[1].default_value = 0.30; l.new(sep.outputs[0], per.inputs[0]); l.new(height, per.inputs[2]); height = per.outputs[0]
		g = n.new("ShaderNodeVectorMath"); g.operation = "SCALE"
		l.new(col.outputs[0], g.inputs[0]); l.new(shade, g.inputs["Scale"])
		l.new(g.outputs[0], b.inputs["Base Color"])
		l.new(rng(big.outputs[0], 0.3, 0.7, 0.70 - wet, 0.95 - wet * 0.5), b.inputs["Roughness"])
		bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.85; bp.inputs["Distance"].default_value = 0.045
		l.new(height, bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
		return m

	def earth(self, name, kind):
		"""trodden ground: mud with wet hollows, grass worn thin, sand, rock"""
		m, t, n, l, b = self.base(name)
		co = n.new("ShaderNodeTexCoord")
		col = n.new("ShaderNodeAttribute"); col.attribute_name = "tint"

		def noise(scale, detail=8, rough=0.62):
			x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; x.inputs["Roughness"].default_value = rough
			l.new(co.outputs["Object"], x.inputs["Vector"]); return x.outputs[0]

		def rng(src, a, z, lo, hi):
			r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = a, z
			r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = lo, hi
			l.new(src, r.inputs["Value"]); return r.outputs[0]

		big, mid, fine = noise(0.35), noise(2.6), noise(17.0, 5)
		x = n.new("ShaderNodeMath"); x.operation = "MULTIPLY"; l.new(rng(big, 0.32, 0.68, 0.45, 1.05), x.inputs[0]); l.new(rng(mid, 0.3, 0.7, 0.55, 1.15), x.inputs[1])
		y = n.new("ShaderNodeMath"); y.operation = "MULTIPLY"; l.new(x.outputs[0], y.inputs[0]); l.new(rng(fine, 0.3, 0.7, 0.7, 1.2), y.inputs[1])
		g = n.new("ShaderNodeVectorMath"); g.operation = "SCALE"; l.new(col.outputs[0], g.inputs[0]); l.new(y.outputs[0], g.inputs["Scale"])
		l.new(g.outputs[0], b.inputs["Base Color"])
		if kind in ("mud", "sand"):
			l.new(rng(big, 0.36, 0.50, 0.22 if kind == "mud" else 0.5, 0.92), b.inputs["Roughness"])
		else:
			b.inputs["Roughness"].default_value = 0.93
		ad = n.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = 0.22; l.new(fine, ad.inputs[0]); l.new(mid, ad.inputs[2])
		bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.9; bp.inputs["Distance"].default_value = 0.075
		l.new(ad.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
		return m

	def plain(self, name, rough=0.6, metal=0.0, bump=0.25):
		m, t, n, l, b = self.base(name)
		co = n.new("ShaderNodeTexCoord"); col = n.new("ShaderNodeAttribute"); col.attribute_name = "tint"
		x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = 7; x.inputs["Detail"].default_value = 6
		l.new(co.outputs["Object"], x.inputs["Vector"])
		r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = 0.3, 0.7; r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = 0.6, 1.1
		l.new(x.outputs[0], r.inputs["Value"])
		g = n.new("ShaderNodeVectorMath"); g.operation = "SCALE"; l.new(col.outputs[0], g.inputs[0]); l.new(r.outputs[0], g.inputs["Scale"]); l.new(g.outputs[0], b.inputs["Base Color"])
		bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = 0.01; l.new(x.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
		b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
		return m

	def neon(self, name, power=6.0):
		m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); n = t.nodes
		col = n.new("ShaderNodeAttribute"); col.attribute_name = "tint"
		e = n.new("ShaderNodeEmission"); e.inputs[1].default_value = power; o = n.new("ShaderNodeOutputMaterial")
		t.links.new(col.outputs[0], e.inputs[0]); t.links.new(e.outputs[0], o.inputs[0])
		return m

	def water(self, name):
		m, t, n, l, b = self.base(name)
		co = n.new("ShaderNodeTexCoord"); x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = 1.6; x.inputs["Detail"].default_value = 5
		l.new(co.outputs["Object"], x.inputs["Vector"])
		bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.35; bp.inputs["Distance"].default_value = 0.03; l.new(x.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
		b.inputs["Base Color"].default_value = (0.010, 0.014, 0.016, 1); b.inputs["Roughness"].default_value = 0.08
		return m

	def get(self, kind):
		if kind in self.made:
			return self.made[kind]
		T = self.textured
		if kind == "ashlar": m = self.stone("Ashlar", True)
		elif kind == "stone": m = self.stone("Stone")
		elif kind == "oak": m = T("Oak", "rough_wood", "Color_tlk_side.jpg", "Normal_side.jpg", "Rough_side.jpg", 5.0, 1.0, 1.0, (0.55, 0.95), dirt=0.5)
		elif kind == "planks": m = T("Planks", "weathered_planks", "Color_tlk.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 7.0, 1.0, 1.0, (0.55, 0.95), dirt=0.5)
		elif kind == "charred": m = T("Charred", "rough_wood", "Color_tlk_side.jpg", "Normal_side.jpg", "Rough_side.jpg", 5.0, 0.22, 1.3, (0.6, 0.95), dirt=0.6)
		elif kind == "bark": m = T("Bark", "bark_brown_02", "Color_tlk.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 4.0, 0.9, 1.0, (0.7, 1.0))
		elif kind == "plaster": m = T("Plaster", "grey_plaster_03", "Color_tlk.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 8.5, 0.95, 1.0, (0.75, 1.0), dirt=0.55)
		elif kind == "thatch": m = T("Thatch", "thatch_roof_angled", "Color_tlk.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 8.6, 0.9, 1.2, (0.8, 1.0), dirt=0.5)
		elif kind == "hay": m = T("Hay", "old_thatch", "colour.png", "normal.png", "roughness.png", 3.0, 1.0, 1.0, (0.8, 1.0))
		elif kind == "shingle": m = T("Shingle", "weathered_planks", "Color_tlk.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 5.0, 0.8, 1.2, (0.6, 0.95), dirt=0.55)
		elif kind == "burlap": m = T("Burlap", "rough_linen", "Diffuse_1k.jpg", "nor_gl_1k.jpg", "Rough_1k.jpg", 2.6, 1.5, 1.0, (0.8, 1.0), sat=0.2)
		elif kind == "cloth": m = T("Cloth", "old_linen", "colour.png", "normal.png", "roughness.png", 2.6, 1.0, 0.9, (0.8, 1.0), sat=0.2)
		elif kind == "leather": m = self.plain("Leather", 0.62, 0.0, 0.5)
		elif kind == "parchment": m = T("Parchment", "parchment", "colour.png", "normal.png", "roughness.png", 3.2, 1.0, 0.8, (0.7, 1.0))
		elif kind == "iron": m = T("Iron", "old_iron", "colour.png", "normal.png", "roughness.png", 1.6, 1.25, 0.8, (0.35, 0.75), metal=0.85, dirt=0.4)
		elif kind == "neon": m = self.neon("Neon")
		elif kind == "glass": m = self.plain("Glass", 0.12, 0.0, 0.05)
		elif kind == "grass": m = self.earth("GrassPart", "grass")
		elif kind in ("ground", "mud"): m = self.earth("Mud", "mud")
		elif kind == "sand": m = self.earth("Sand", "sand")
		elif kind == "turf": m = self.earth("Turf", "grass")
		elif kind == "rock": m = self.stone("Rock")
		elif kind == "water": m = self.water("Water")
		else: m = self.plain("Smooth", 0.6)
		self.made[kind] = m
		return m


# ------------------------------------------------------------------ the shapes, all at once
def _block():
	"""a block with broken edges: 24 corners, each leaning to one of the six faces; the loops of its 26 faces"""
	signs = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])
	at = lambda s, a: int(np.nonzero((signs == s).all(1))[0][0]) * 3 + a
	normal = np.zeros((24, 3)); sign = np.zeros((24, 3)); own = np.zeros((24, 3))
	for i, s in enumerate(signs):
		for a in range(3):
			normal[i * 3 + a, a] = s[a]; sign[i * 3 + a] = s; own[i * 3 + a, a] = 1
	polys, axes = [], []
	for a in range(3):
		b, c = [k for k in range(3) if k != a]
		for sa in (-1, 1):
			ring = []
			for sb, sc in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
				s = [0, 0, 0]; s[a], s[b], s[c] = sa, sb, sc; ring.append(at(s, a))
			polys.append(ring); axes.append(a)
	main = len(polys)
	for a in range(3):
		for b in range(a + 1, 3):
			c = 3 - a - b
			for sa in (-1, 1):
				for sb in (-1, 1):
					p, q = [0, 0, 0], [0, 0, 0]; p[a] = q[a] = sa; p[b] = q[b] = sb; p[c], q[c] = -1, 1
					polys.append([at(p, a), at(q, a), at(q, b), at(p, b)]); axes.append(a)
	for s in signs:
		polys.append([at(s, 0), at(s, 1), at(s, 2)]); axes.append(0)
	pos = sign * 1.0 - (1 - own) * sign * 0.2
	for i, r in enumerate(polys):
		v = pos[r]; nn = np.cross(v[1] - v[0], v[2] - v[0])
		if nn @ v.mean(0) < 0: polys[i] = r[::-1]
	return sign, own, normal, polys, axes, main


BLOCK = _block()


class Heap:
	"""pieces of one surface, gathered into one mesh"""

	def __init__(self):
		self.v, self.n, self.uv, self.li, self.lt, self.c = [], [], [], [], [], []
		self.count = 0

	def add(self, verts, normals, loops, totals, uvs, colours):
		self.v.append(verts.astype(np.float32)); self.n.append(normals.astype(np.float32))
		self.li.append((loops + self.count).astype(np.int32)); self.lt.append(totals.astype(np.int32))
		self.uv.append(uvs.astype(np.float32)); self.c.append(colours.astype(np.float32))
		self.count += len(verts)

	def make(self, name, material, collection):
		if not self.count: return None
		v, nn, uv, li, lt, c = (np.concatenate(x) for x in (self.v, self.n, self.uv, self.li, self.lt, self.c))
		me = bpy.data.meshes.new(name)
		me.vertices.add(len(v)); me.vertices.foreach_set("co", v.ravel())
		me.loops.add(len(li)); me.loops.foreach_set("vertex_index", li)
		start = np.concatenate([[0], np.cumsum(lt)[:-1]]).astype(np.int32)
		me.polygons.add(len(lt)); me.polygons.foreach_set("loop_start", start)
		try: me.polygons.foreach_set("loop_total", lt)
		except (AttributeError, RuntimeError, TypeError): pass
		me.update(calc_edges=True)
		u = me.uv_layers.new(name="studs"); u.uv.foreach_set("vector", uv.ravel())
		a = me.attributes.new("tint", "FLOAT_COLOR", "FACE")
		rgba = np.ones((len(lt), 4), np.float32); rgba[:, :3] = c
		a.data.foreach_set("color", rgba.ravel())
		me.polygons.foreach_set("use_smooth", np.ones(len(lt), bool))
		me.normals_split_custom_set_from_vertices(nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9))
		me.materials.append(material)
		o = bpy.data.objects.new(name, me); collection.objects.link(o)
		return o


def axes_for(axis, grain, size):
	"""which two of the piece's own axes run along the picture's width and height, for a face that looks along `axis`"""
	pair = [[2, 1], [0, 2], [0, 1]][axis]
	if grain:
		u, v = pair
		swap = size[:, u] > size[:, v]
		return np.where(swap, v, u), np.where(swap, u, v)
	return np.full(len(size), pair[0]), np.full(len(size), pair[1])


class Castle:
	def __init__(self, folder, meshes, glbs=None):
		self.w = json.load(open(os.path.join(folder, "world.json"), encoding="utf-8"))
		self.folder, self.meshes = folder, meshes
		i = self.w["info"]
		self.p = np.fromfile(os.path.join(folder, "parts.f32"), np.float32).reshape(-1, i["parts"]["w"])
		self.m = np.fromfile(os.path.join(folder, "meshes.f32"), np.float32).reshape(-1, i["meshes"]["w"])
		self.names = np.array(self.w["names"]); self.groups = np.array(self.w["groups"])
		self.paint = Paint()
		self.rng = np.random.default_rng(7)
		self.kinds_p = self._kinds(self.p); self.kinds_m = self._kinds(self.m)
		self.shapes = {}; self.ours = None

	def _kinds(self, rows):
		out = []
		v = self.w["variants"]
		by = {}
		for mat, var in {(int(a), int(b)) for a, b in zip(rows[:, 19], rows[:, 20])}:
			k = KIND.get(mat, "smooth"); name = v[var]
			for start, kind in VARIANT:
				if name.startswith(start): k = kind; break
			by[(mat, var)] = k
		return np.array([by[(int(a), int(b))] for a, b in zip(rows[:, 19], rows[:, 20])])

	# -------------------------------------------------------------- choosing
	def seen(self, rows, eye, far, small):
		d = np.linalg.norm(rows[:, :3] - np.asarray(eye), axis=1)
		big = np.linalg.norm(rows[:, 12:15], axis=1)
		return (d - big / 2 < far) & (big / np.maximum(d, 1) > small) & (rows[:, 18] < 0.95)

	def skip(self, rows, words):
		g = self.groups[rows[:, 22].astype(int)]; nm = self.names[rows[:, 23].astype(int)]
		out = np.zeros(len(rows), bool)
		for w in words:
			out |= np.char.find(g.astype(str), w) >= 0
			out |= nm == w
		return out

	# -------------------------------------------------------------- building
	def build(self, eye, far=200, small=0.004, without=(), keep=None, name="Castle", bevel=0.09, seed=7):
		col = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(col)
		self.rng = np.random.default_rng(seed)
		heaps = {}
		heap = lambda k: heaps.setdefault(k, Heap())
		self.wicks = []
		def wicks(rows, pick):  # where a candle burns: a real flame is put there (burn), not the little glowing egg of the game
			w = np.isin(self.names[rows[:, 23].astype(int)], ("Flame", "CandleFlame")) & (rows[:, 19] == 288) & (rows[:, 13] < 0.6) & pick
			for r in rows[w]: self.wicks.append((float(r[0]), float(r[1] - r[13] * 0.5), float(r[2]), float(max(0.30, r[13]) * 1.35)))
			return pick & ~w
		pick = wicks(self.p, self.seen(self.p, eye, far, small))
		if without: pick &= ~self.skip(self.p, without)
		if keep is not None: pick &= keep(self.p)
		P, K = self.p[pick], self.kinds_p[pick]
		self.taken = P
		for kind in np.unique(K):
			rows = P[K == kind]
			shape = rows[:, 24]
			if kind == "stone":
				# great flat pieces are walls laid in rows; the rest is plain stone
				s = np.sort(rows[:, 12:15], axis=1)
				wall = (shape == 1) & (s[:, 2] > 7) & (rows[:, 13] > 5)
				self._blocks(rows[wall], heap("ashlar"), False, bevel, True)
				rows, shape = rows[~wall], shape[~wall]
			self._blocks(rows[(shape == 1) | (shape == 9) | (shape == 26)], heap(kind), kind in GRAINED, bevel, False)
			self._wedges(rows[(shape == 3) | (shape == 22)], heap(kind), kind in GRAINED)
			self._cylinders(rows[(shape == 2) | (shape == 24)], heap(kind))
			self._balls(rows[(shape == 0) | (shape == 23)], heap(kind))
		pick = wicks(self.m, self.seen(self.m, eye, far, small))
		if without: pick &= ~self.skip(self.m, without)
		if keep is not None: pick &= keep(self.m)
		self._models(self.m[pick], self.kinds_m[pick], heap)
		made = {}
		for k, h in heaps.items():
			o = h.make(f"{name}_{k}", self.paint.get(k), col)
			if o: made[k] = o
		self.objects = made
		return made

	def _tint(self, rows, spread=0.07):
		c = linear(rows[:, 15:18])
		return c * (1 + self.rng.uniform(-spread, spread, (len(rows), 1)))

	def _place(self, rows, local):
		"""the piece's own points (n, k, 3) to the world, in Blender's metres; and turned directions"""
		R = rows[:, 3:12].reshape(-1, 3, 3)
		world = rows[:, None, :3] + np.einsum("nij,nkj->nki", R, local)
		return to_blender(world), R

	def _turn(self, R, normals):
		w = np.einsum("nij,nkj->nki", R, normals)
		return np.stack([w[..., 0], -w[..., 2], w[..., 1]], -1)

	def _uv(self, rows, local, polys, axes, grain, world):
		"""a flat picture on every face, in studs"""
		n = len(rows); size = rows[:, 12:15]
		if world:
			R = rows[:, 3:12].reshape(-1, 3, 3)
			local = local + np.einsum("nij,ni->nj", R, rows[:, :3])[:, None, :]
			shift = np.zeros((n, 1, 2))
		else:
			shift = self.rng.uniform(0, 40, (n, 1, 2))
		out = []
		for axis in range(3):
			u, v = axes_for(axis, grain, size)
			out.append(np.stack([np.take_along_axis(local, u[:, None, None].repeat(local.shape[1], 1), 2)[..., 0],
				np.take_along_axis(local, v[:, None, None].repeat(local.shape[1], 1), 2)[..., 0]], -1) + shift)
		loops = [out[a][:, r, :] for r, a in zip(polys, axes)]
		return np.concatenate(loops, 1)

	def _emit(self, heap, rows, local, normal, polys, axes, grain, world=False):
		if not len(rows): return
		n, k = len(rows), local.shape[1]
		W, R = self._place(rows, local)
		N = self._turn(R, np.broadcast_to(normal, local.shape) if normal.ndim == 2 else normal)
		one = np.concatenate([np.asarray(r) for r in polys]); tot = np.array([len(r) for r in polys])
		loops = (one[None] + (np.arange(n) * k)[:, None]).ravel()
		uv = self._uv(rows, local, polys, axes, grain, world)
		col = np.repeat(self._tint(rows), len(polys), 0)
		heap.add(W.reshape(-1, 3), N.reshape(-1, 3), loops, np.tile(tot, n), uv.reshape(-1, 2), col)

	def _blocks(self, rows, heap, grain, bevel, world):
		if not len(rows): return
		sign, own, normal, polys, axes, main = BLOCK
		size = rows[:, 12:15].copy()
		sm = rows[:, 24] == 26
		if sm.any(): size[sm] *= rows[sm, 25:28]
		half = size / 2
		b = np.minimum(bevel, 0.24 * size.min(1))[:, None, None]
		local = sign[None] * (half[:, None, :] - b * (1 - own[None]))
		self._emit(heap, rows, local, normal, polys, axes, grain, world)

	def _wedges(self, rows, heap, grain):
		if not len(rows): return
		h = rows[:, 12:15] / 2
		P = np.array([(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), (-1, 1, 1), (1, 1, 1)], float)
		polys = [[0, 1, 2, 3], [3, 2, 5, 4], [0, 4, 5, 1], [0, 3, 4], [1, 5, 2]]
		axes = [1, 2, 1, 0, 0]
		pts, nrm, pp, k = [], [], [], 0
		for r in polys:
			pts.append(P[r]); pp.append(list(range(k, k + len(r)))); k += len(r)
		sgn = np.concatenate(pts)
		local = sgn[None] * h[:, None, :]
		normals = np.zeros_like(local); i = 0
		for r in polys:
			v = local[:, i:i + len(r)]
			nn = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); c = v.mean(1)
			flip = (nn * c).sum(1) < 0
			nn = np.where(flip[:, None], -nn, nn); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
			normals[:, i:i + len(r)] = nn[:, None, :]; i += len(r)
		one = []
		for j, r in enumerate(pp):
			v = sgn[r]; nn = np.cross(v[1] - v[0], v[2] - v[0])
			one.append(r[::-1] if nn @ v.mean(0) < 0 else r)
		self._emit(heap, rows, local, normals, one, axes, grain)

	def _cylinders(self, rows, heap, sides=20):
		if not len(rows): return
		size = rows[:, 12:15].copy(); sm = rows[:, 24] == 24
		if sm.any(): size[sm] *= rows[sm, 25:28]
		a = np.arange(sides) / sides * 2 * np.pi
		r = np.minimum(size[:, 1], size[:, 2]) / 2; L = size[:, 0] / 2
		b = np.minimum(0.07, np.minimum(r, L) * 0.3)
		ring = np.stack([np.zeros(sides), np.cos(a), np.sin(a)], -1)
		parts, normals = [], []
		for x, rad, nx, nr in ((-1, 0, -1, 0), (-1, 1, 0, 1), (1, 1, 0, 1), (1, 0, 1, 0)):
			radius = (r - b) if rad == 0 else r
			along = L if rad == 0 else (L - b)
			q = ring[None] * radius[:, None, None]; q = q + 0.0; q[..., 0] = (x * along)[:, None]
			parts.append(q)
			nn = ring[None] * nr + np.array([nx, 0, 0]) * 1.0
			normals.append(np.broadcast_to(nn, q.shape))
		local = np.concatenate(parts, 1); normal = np.concatenate(normals, 1)
		polys, axes = [], []
		polys.append(list(range(sides))[::-1]); axes.append(0)
		polys.append(list(range(3 * sides, 4 * sides))); axes.append(0)
		for band in range(3):
			for i in range(sides):
				j = (i + 1) % sides
				polys.append([band * sides + i, band * sides + j, (band + 1) * sides + j, (band + 1) * sides + i])
				axes.append(1 if abs(math.cos((i + 0.5) / sides * 2 * math.pi)) > 0.707 else 2)
		# facing outwards: looked at on one of them
		v = local[0]
		for i, q in enumerate(polys):
			c = v[q]; nn = np.cross(c[1] - c[0], c[2] - c[0])
			out = c.mean(0).copy()
			if i > 1: out[0] = 0 if sides <= q[0] < 2 * sides else out[0]
			if nn @ out < 0: polys[i] = q[::-1]
		self._emit(heap, rows, local, normal, polys, axes, False)

	def _balls(self, rows, heap):
		if not len(rows): return
		import bmesh
		bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
		P = np.array([v.co[:] for v in bm.verts]); polys = [[v.index for v in f.verts] for f in bm.faces]
		axes = [int(np.argmax(np.abs(np.array(f.normal[:])))) for f in bm.faces]; bm.free()
		size = rows[:, 12:15].copy(); sm = rows[:, 24] == 23
		size[~sm] = size[~sm].min(1, keepdims=True)
		if sm.any(): size[sm] *= rows[sm, 25:28]
		local = P[None] * size[:, None, :] / 2
		nn = P[None] / np.maximum(size[:, None, :], 1e-6)
		self._emit(heap, rows, local, nn, polys, axes, False)

	# -------------------------------------------------------------- the models
	def shape(self, number):
		if number not in self.shapes:
			f = os.path.join(self.meshes, f"{number}.npz")
			self.shapes[number] = dict(np.load(f, allow_pickle=True)) if os.path.exists(f) else None
		return self.shapes[number]

	def _models(self, rows, kinds, heap):
		ids = self.w["meshIds"]; looks = self.w["looks"]
		self.missing = {}
		leaf = {}
		key = np.stack([rows[:, 24], rows[:, 28]], 1).astype(int)
		for mesh, look in {tuple(k) for k in key}:
			sel = (key[:, 0] == mesh) & (key[:, 1] == look)
			s = self.shape(ids[mesh])
			if s is None:
				if self.ours is None: self.ours = our_shapes()
				s = self.ours.get(self.names[int(rows[sel][0][23])])
			if s is None:
				for nme in self.names[rows[sel, 23].astype(int)]: self.missing[f"{nme} {ids[mesh]}"] = self.missing.get(f"{nme} {ids[mesh]}", 0) + 1
				continue
			skin = SKINS.get(looks[look].split("/")[0][1:]) if looks[look] else None
			for kind in np.unique(kinds[sel]):
				R = rows[sel & (kinds == kind)]
				if skin: R = R.copy(); R[:, 15:18] = skin[1]
				self._model(R, s, skin[0] if skin else self.model_kind(kind, looks[look], rows[sel][0]), heap)

	def model_kind(self, kind, look, row):
		"""the few pieces of the place that carry a painted skin of their own"""
		if look.startswith("S") and "/" in look:
			f = look.split("/")
			return "leaves" if len(f) > 4 and f[4] == "1" else "bark"
		if look.startswith("T") and kind == "smooth": return "stone"
		return kind

	def _model(self, rows, s, kind, heap):
		pos, nrm, idx = s["pos"].astype(np.float64), s["nrm"].astype(np.float64), s["idx"].astype(np.int64)
		lo, hi = pos.min(0), pos.max(0); mid = (lo + hi) / 2; ext = np.maximum(hi - lo, 1e-6)
		n, k = len(rows), len(pos)
		scale = rows[:, 12:15] / ext[None]
		local = (pos - mid)[None] * scale[:, None, :]
		nn = nrm[None] / np.maximum(scale[:, None, :], 1e-9)
		W, R = self._place(rows, local)
		N = self._turn(R, nn)
		if kind == "leaves" and "uv" in s:
			uv = np.broadcast_to(s["uv"][idx.ravel()][None], (n, idx.size, 2)).copy(); uv[..., 1] = 1 - uv[..., 1]
		else:
			face = np.cross(pos[idx[:, 1]] - pos[idx[:, 0]], pos[idx[:, 2]] - pos[idx[:, 0]])
			ax = np.abs(face * (1 / ext)).argmax(1)
			long = int(np.argmax(ext)); uv = np.zeros((n, len(idx), 3, 2))
			for a in range(3):
				f = ax == a
				if not f.any(): continue
				u, v = [[2, 1], [0, 2], [0, 1]][a]
				if kind in GRAINED and long == u: u, v = v, u
				q = idx[f].ravel()
				uv[:, np.nonzero(f)[0]] = np.stack([local[:, q, u], local[:, q, v]], -1).reshape(n, -1, 3, 2)
			uv = uv.reshape(n, -1, 2) + self.rng.uniform(0, 40, (n, 1, 2))
		loops = (idx.ravel()[None] + (np.arange(n) * k)[:, None]).ravel()
		col = np.repeat(self._tint(rows), len(idx), 0)
		heap(kind).add(W.reshape(-1, 3), N.reshape(-1, 3), loops, np.full(n * len(idx), 3), uv.reshape(-1, 2), col)

	# -------------------------------------------------------------- the earth
	def ground(self, lo, hi, name="Ground", smooth=2, collection=None):
		"""the terrain inside a box of studs (Roblox's axes), as one skin"""
		t = json.load(open(os.path.join(self.folder, "terrain.json")))
		lo, hi = np.floor(np.array(lo) / 4).astype(int), np.ceil(np.array(hi) / 4).astype(int)
		dim = hi - lo + 1
		occ = np.zeros(dim, np.float32); mat = np.zeros(dim, np.uint8); wet = np.zeros(dim, np.float32)
		f = np.memmap(os.path.join(self.folder, "terrain.bin"), np.uint8, "r"); at = 0
		for cx, cy, cz, state in t["chunks"]:
			if not state: continue
			c = np.array((cx, cy, cz)) * 32
			a, z = np.maximum(c, lo), np.minimum(c + 32, hi + 1)
			if (a < z).all():
				raw = [np.asarray(f[at + 32768 * i:at + 32768 * (i + 1)]).reshape(32, 32, 32).transpose(2, 0, 1) for i in range(3)]  # y, z, x in the file
				s = tuple(slice(a[i] - c[i], z[i] - c[i]) for i in range(3)); d = tuple(slice(a[i] - lo[i], z[i] - lo[i]) for i in range(3))
				mat[d] = raw[0][s]; occ[d] = raw[1][s] / 255.0; wet[d] = raw[2][s] / 255.0
			at += 98304
		self.occ, self.mat_ids, self.wet, self.ground_lo = occ, mat, wet, lo
		return self._skin(occ, mat, lo, name, collection)

	def _skin(self, occ, mat, lo, name, collection):
		"""surface nets: one point in every cell the surface goes through, pulled to where the surface is"""
		D = occ - 0.5
		inside = D > 0
		A = [inside[:-1, :-1, :-1], inside[1:, :-1, :-1], inside[:-1, 1:, :-1], inside[1:, 1:, :-1], inside[:-1, :-1, 1:], inside[1:, :-1, 1:], inside[:-1, 1:, 1:], inside[1:, 1:, 1:]]
		cnt = sum(a.astype(np.int8) for a in A); cell = (cnt > 0) & (cnt < 8)
		ids = -np.ones(cell.shape, np.int64); where = np.argwhere(cell); ids[cell] = np.arange(len(where))
		pts = np.zeros((len(where), 3)); w = np.zeros(len(where))
		corners = np.array([(0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0), (0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1)])
		val = np.stack([D[tuple((where + c).T)] for c in corners], 1)
		for a in range(8):
			for b in range(a + 1, 8):
				if np.abs(corners[a] - corners[b]).sum() != 1: continue
				cross = (val[:, a] > 0) != (val[:, b] > 0)
				tt = np.where(cross, val[:, a] / np.where(cross, val[:, a] - val[:, b], 1), 0)
				p = corners[a] + (corners[b] - corners[a]) * tt[:, None]
				pts += np.where(cross[:, None], p, 0); w += cross
		pts = where + pts / np.maximum(w, 1)[:, None]
		studs = (pts + lo + 0.5) * 4; studs[:, 1] += 2.0  # Roblox lets the skin lie half a cell higher (measured on 400 things that stand on it)
		quads = []
		for ax in range(3):
			b, c = [(1, 2), (2, 0), (0, 1)][ax]
			s1 = [slice(None)] * 3; s2 = [slice(None)] * 3; s1[ax] = slice(0, -1); s2[ax] = slice(1, None)
			change = inside[tuple(s1)] != inside[tuple(s2)]
			e = np.argwhere(change)
			ok = (e[:, b] > 0) & (e[:, c] > 0) & (e[:, b] < inside.shape[b] - 1) & (e[:, c] < inside.shape[c] - 1)
			e = e[ok]
			if not len(e): continue
			ob, oc = np.zeros(3, int), np.zeros(3, int); ob[b] = 1; oc[c] = 1
			q = np.stack([ids[tuple((e - o).T)] for o in (ob + oc, oc, 0 * ob, ob)], 1)
			flip = inside[tuple(e.T)]
			q = np.where(flip[:, None], q, q[:, ::-1])
			quads.append(q)
		q = np.concatenate(quads); q = q[(q >= 0).all(1)]
		# what each patch is made of: the most solid of the cells round its corner
		near = np.stack([np.where(val[:, i] > 0, mat[tuple((where + corners[i]).T)], 0) for i in range(8)], 1)
		best = np.take_along_axis(near, np.where(near > 0, val, -9).argmax(1)[:, None], 1)[:, 0]
		V = to_blender(studs)
		out = {}
		col = collection or bpy.context.scene.collection
		fm = best[q[:, 2]]
		kinds = np.array([TERRAIN.get(int(k), "rock") for k in range(64)])
		kinds = np.where(kinds == "grass", "turf", kinds)
		fk = kinds[fm]
		me = bpy.data.meshes.new(name)
		me.vertices.add(len(V)); me.vertices.foreach_set("co", V.astype(np.float32).ravel())
		me.loops.add(q.size); me.loops.foreach_set("vertex_index", q.astype(np.int32).ravel())
		me.polygons.add(len(q)); me.polygons.foreach_set("loop_start", np.arange(0, q.size, 4, dtype=np.int32))
		me.update(calc_edges=True)
		uv = me.uv_layers.new(name="studs"); uv.uv.foreach_set("vector", studs[q.ravel()][:, (0, 2)].astype(np.float32).ravel())
		tint = np.ones((len(V), 4), np.float32)
		table = np.array([TERRAIN_COLOUR.get(k, (0.4, 0.4, 0.4)) for k in range(64)])
		tint[:, :3] = linear(table[best])
		a = me.attributes.new("tint", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", tint.ravel())
		names = sorted(set(fk))
		for k in names: me.materials.append(self.paint.get(k))
		me.polygons.foreach_set("material_index", np.searchsorted(names, fk).astype(np.int32))
		me.shade_smooth()
		o = bpy.data.objects.new(name, me); col.objects.link(o)
		return o

	# -------------------------------------------------------------- the lights of the game
	def lamps(self, eye, far=120, most=40, power=1.0, collection=None, warm=None):
		"""the lamps, torches and fires that burn in the game, nearest first"""
		eye = np.asarray(eye, float); rows = []
		for L in self.w["lights"]:
			if not L["on"]: continue
			at = np.array(L["at"][:3])
			if L["off"]:
				R = np.array(L["at"][3:12]).reshape(3, 3); at = at + R @ np.array(L["off"][:3])
			d = np.linalg.norm(at - eye)
			if d < far: rows.append((d, at, L))
		rows.sort(key=lambda r: r[0]); made = []
		col = collection or bpy.context.scene.collection
		for d, at, L in rows[:most]:
			li = bpy.data.lights.new("lamp", "POINT"); reach = L["range"] * S
			li.energy = 26.0 * power * L["bright"] * (reach / 7.0) ** 2
			li.color = tuple(warm or linear(L["color"])); li.shadow_soft_size = 0.07
			o = bpy.data.objects.new("lamp", li); o.location = to_blender(at); col.objects.link(o)
			o["host"] = L["host"]; o["group"] = L["group"]; made.append(o)
		return made

	# -------------------------------------------------------------- the fires of the game
	def flames(self, eye, far=120, tall=1.0, collection=None, more=()):
		"""a living flame on every torch, brazier and hearth that burns; more: extra ones as (x, y, z, height in studs)"""
		eye = np.asarray(eye, float); seen, spots = set(), []
		for f in self.w["fires"]:
			if not f["on"] or f["host"] not in ("FireCore", "Flame", "Fire") or "sparkles" in str(f.get("texture", "")) or "smoke" in str(f.get("texture", "")): continue
			p = tuple(round(x, 1) for x in f["at"][:3])
			if p in seen or np.linalg.norm(np.array(p) - eye) > far: continue
			seen.add(p); big = max(f["size"][0], f["size"][2])
			if big > 2.5:
				for k in range(int(big * 1.6)): spots.append((p[0] + self.rng.uniform(-0.4, 0.4) * f["size"][0], p[1], p[2] + self.rng.uniform(-0.48, 0.48) * f["size"][2], self.rng.uniform(1.6, 3.6) * tall))
			elif str(f.get("group", "")).split("/")[-1] in ("Brazier", "Campfire", "Surface"):  # a bowl burns all over, not in the middle alone; its fire stands on the coals
				for dx, dz, h in ((0.05, 0.0, 3.5), (0.80, 0.30, 2.3), (-0.75, -0.40, 2.6), (0.15, -0.85, 1.9), (-0.15, 0.85, 2.1)): spots.append((p[0] + dx, p[1] - 0.45, p[2] + dz, h * tall * self.rng.uniform(0.88, 1.14)))
			else: spots.append((*p, (1.7 if big < 0.5 else 2.4 if big < 0.9 else 4.2) * tall * self.rng.uniform(0.9, 1.15)))
		spots += [tuple(m) for m in more] + list(getattr(self, "wicks", []))
		return burn(spots, collection)


def burn(spots, collection=None, name="Flames"):
	"""flames: (x, y, z, height) in studs, Roblox's axes; they lick upwards by themselves with the frame.
	A candle's is a drop of light, a torch's or a bowl's has tongues"""
	big, small = [s for s in spots if s[3] >= 1.3], [s for s in spots if s[3] < 1.3]
	return blaze(big, collection, name + "Tongue") + blaze(small, collection, name + "Drop", True)


def blaze(spots, collection=None, name="Tongue", drop=False):
	"""fire with tongues: three sheets one behind the other that always turn to the eye (stage.ready tells them which eye), drawn by a moving noise"""
	if not spots: return []
	m = (bpy.data.materials.get("Drop") or _drop()) if drop else (bpy.data.materials.get("Blaze") or _blaze()); rng = np.random.default_rng(5); col = collection or bpy.context.scene.collection; made = []
	def sheets(rows, nm, low=0.07):
		V, U, W, Q = [], [], [], []
		for k, (size, x, y) in enumerate(rows):
			for u, v in ((0, 0), (1, 0), (1, 1), (0, 1)): V.append((x + (u - 0.5) * 1.3 * size, y, -low + v * 1.16 * size)); U.append((u, v)); W.append(k * 7.3)
			Q.append(tuple(range(k * 4, k * 4 + 4)))
		me = bpy.data.meshes.new(nm); me.from_pydata(V, [], Q); uv = me.uv_layers.new(name="UVMap")
		for l in me.loops: uv.data[l.index].uv = U[l.vertex_index]
		at_ = me.attributes.new("own", "FLOAT", "POINT"); at_.data.foreach_set("value", np.array(W, np.float32)); me.materials.append(m); return me
	if drop: torch = bowl = sheets(((0.86, 0.0, 0.0),), name, 0.0)
	else: torch = sheets(((1.0, 0.0, 0.0), (0.78, -0.13, 0.05), (0.66, 0.15, -0.05)), name); bowl = sheets(((1.0, 0.03, 0.0), (0.80, -0.17, 0.05), (0.70, 0.19, -0.05), (0.50, -0.31, 0.02), (0.44, 0.33, 0.04)), name + "Bowl", 0.20)
	for (x, y, z, h) in spots:
		o = bpy.data.objects.new(name, bowl if h >= 3.4 else torch); col.objects.link(o); o.location = to_blender(np.array([x, y, z])); o.scale = (h * S * (1 if rng.uniform() > 0.5 else -1),) + (h * S,) * 2; o["seed"] = float(rng.uniform(0, 60)); o.visible_shadow = False
		c = o.constraints.new("LOCKED_TRACK"); c.track_axis, c.lock_axis = "TRACK_NEGATIVE_Y", "LOCK_Z"; o["flame"] = True; made.append(o)
	return made


def _blaze(power=1.0):
	m = bpy.data.materials.new("Blaze"); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; n.clear(); fps = bpy.context.scene.render.fps
	def wire(x, i, v):
		if isinstance(v, (int, float)): x.inputs[i].default_value = v
		else: l.new(v, x.inputs[i])
	def math_(op, a, b=None, c=None):
		x = n.new("ShaderNodeMath"); x.operation = op
		for i, v in enumerate((a, b, c)):
			if v is not None: wire(x, i, v)
		return x.outputs[0]
	mul, add, sub, pow_ = (lambda a, b: math_("MULTIPLY", a, b)), (lambda a, b: math_("ADD", a, b)), (lambda a, b: math_("SUBTRACT", a, b)), (lambda a, b: math_("POWER", a, b))
	def smooth(v, a, z):
		x = n.new("ShaderNodeMapRange"); x.interpolation_type = "SMOOTHSTEP"; l.new(v, x.inputs["Value"]); x.inputs["From Min"].default_value = a; x.inputs["From Max"].default_value = z; return x.outputs[0]
	def noise(a, b, c, detail):
		v = n.new("ShaderNodeCombineXYZ"); wire(v, 0, a); wire(v, 1, b); wire(v, 2, c); x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = 1.0; x.inputs["Detail"].default_value = detail; l.new(v.outputs[0], x.inputs["Vector"]); return sub(x.outputs[0], 0.5)
	uv = n.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; sp = n.new("ShaderNodeSeparateXYZ"); l.new(uv.outputs[0], sp.inputs[0]); x, y = mul(sub(sp.outputs[0], 0.5), 2.0), sp.outputs[1]
	clock = n.new("ShaderNodeValue"); d = clock.outputs[0].driver_add("default_value").driver; d.type = "SCRIPTED"; d.expression = f"frame/{fps}"; T = clock.outputs[0]
	a = n.new("ShaderNodeAttribute"); a.attribute_name = "own"; b = n.new("ShaderNodeAttribute"); b.attribute_type = "OBJECT"; b.attribute_name = "seed"; own = add(a.outputs[2], b.outputs[2])
	# the air drags it aside, the more the higher; big slow waves and small quick ones climb through it
	big = noise(add(mul(x, 0.75), own), sub(mul(y, 1.5), mul(T, 1.9)), add(own, mul(T, 0.45)), 1.0); small = noise(add(mul(x, 2.1), own), sub(mul(y, 3.1), mul(T, 3.7)), add(own, mul(T, 0.9)), 2.5); sway = noise(own, mul(T, 0.9), 0.0, 1.0)
	X = add(add(x, mul(mul(sway, 0.9), pow_(y, 1.4))), add(mul(mul(big, 1.55), pow_(y, 0.9)), mul(mul(small, 0.50), pow_(y, 0.7))))
	wide = mul(mul(pow_(add(y, 0.015), 0.50), pow_(math_("MAXIMUM", sub(1.0, y), 0.0001), 0.95)), 1.22)
	edge = sub(1.0, math_("DIVIDE", math_("ABSOLUTE", X), wide)); body = sub(add(edge, add(mul(mul(small, 1.7), smooth(y, 0.18, 0.95)), mul(mul(big, 0.9), y))), mul(mul(y, y), 0.42))
	see = mul(smooth(body, 0.0, 0.50), smooth(y, 0.0, 0.17)); heat = mul(smooth(body, 0.0, 1.05), sub(1.0, mul(y, 0.52)))
	r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements; e[0].position, e[0].color = 0.0, (0.90, 0.090, 0.000, 1); e[1].position, e[1].color = 1.0, (1.0, 0.64, 0.17, 1)  # more yellow than one thinks: the film's own curve turns strong red to pink
	for p, c in ((0.25, (1.0, 0.180, 0.002, 1)), (0.50, (1.0, 0.33, 0.012, 1)), (0.75, (1.0, 0.48, 0.060, 1))): q = e.new(p); q.color = c
	l.new(heat, r.inputs[0]); em = n.new("ShaderNodeEmission"); l.new(r.outputs[0], em.inputs[0]); l.new(mul(mul(add(0.30, mul(pow_(heat, 2.6), 11.0)), power), see), em.inputs[1])  # light on light, and a little soot: the night behind it does not turn it pink
	tr = n.new("ShaderNodeBsdfTransparent"); l.new(sub(1.0, mul(see, 0.60)), tr.inputs[0]); mx = n.new("ShaderNodeAddShader"); l.new(tr.outputs[0], mx.inputs[0]); l.new(em.outputs[0], mx.inputs[1]); out = n.new("ShaderNodeOutputMaterial"); l.new(mx.outputs[0], out.inputs["Surface"])
	m.surface_render_method = "BLENDED"; m.use_transparency_overlap = True
	return m


def _drop(power=16.0):
	"""the flame of a candle: blue and thin at the wick, then bright, a point at the top; the air bends it a little"""
	m = bpy.data.materials.new("Drop"); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; n.clear(); fps = bpy.context.scene.render.fps
	def math_(op, *v):
		x = n.new("ShaderNodeMath"); x.operation = op
		for i, a in enumerate(v):
			if isinstance(a, (int, float)): x.inputs[i].default_value = a
			else: l.new(a, x.inputs[i])
		return x.outputs[0]
	def smooth(v, a, z): x = n.new("ShaderNodeMapRange"); x.interpolation_type = "SMOOTHSTEP"; l.new(v, x.inputs["Value"]); x.inputs["From Min"].default_value = a; x.inputs["From Max"].default_value = z; return x.outputs[0]
	uv = n.new("ShaderNodeUVMap"); uv.uv_map = "UVMap"; sp = n.new("ShaderNodeSeparateXYZ"); l.new(uv.outputs[0], sp.inputs[0]); x, y = math_("MULTIPLY", math_("SUBTRACT", sp.outputs[0], 0.5), 2.0), sp.outputs[1]
	clock = n.new("ShaderNodeValue"); d = clock.outputs[0].driver_add("default_value").driver; d.type = "SCRIPTED"; d.expression = f"frame/{fps}"
	s = n.new("ShaderNodeAttribute"); s.attribute_type = "OBJECT"; s.attribute_name = "seed"
	def noise(rate, off): v = n.new("ShaderNodeCombineXYZ"); l.new(math_("MULTIPLY_ADD", clock.outputs[0], rate, off), v.inputs[0]); l.new(s.outputs[2], v.inputs[1]); q = n.new("ShaderNodeTexNoise"); q.inputs["Scale"].default_value = 1.0; q.inputs["Detail"].default_value = 1.0; l.new(v.outputs[0], q.inputs["Vector"]); return math_("SUBTRACT", q.outputs[0], 0.5)
	bend, tall = noise(1.5, 0.0), math_("ADD", 1.0, math_("MULTIPLY", noise(2.6, 7.0), 0.22))
	y = math_("DIVIDE", y, tall); X = math_("ADD", x, math_("MULTIPLY", math_("MULTIPLY", bend, 0.95), math_("POWER", y, 1.7)))
	wide = math_("MULTIPLY", math_("MULTIPLY", math_("POWER", math_("MAXIMUM", y, 0.0001), 0.62), math_("POWER", math_("MAXIMUM", math_("SUBTRACT", 1.0, y), 0.0001), 0.80)), 0.86)
	body = math_("SUBTRACT", 1.0, math_("DIVIDE", math_("ABSOLUTE", X), wide)); see = smooth(body, 0.0, 0.62)
	warm = math_("MULTIPLY", smooth(y, 0.06, 0.42), math_("MULTIPLY_ADD", smooth(body, 0.0, 0.9), 0.8, 0.2)); r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements; e[0].position, e[0].color = 0.0, (0.10, 0.16, 0.75, 1); e[1].position, e[1].color = 1.0, (1.0, 0.72, 0.30, 1)
	for p, c in ((0.16, (0.55, 0.20, 0.16, 1)), (0.36, (1.0, 0.40, 0.06, 1)), (0.68, (1.0, 0.58, 0.16, 1))): q = e.new(p); q.color = c
	l.new(warm, r.inputs[0]); em = n.new("ShaderNodeEmission"); l.new(r.outputs[0], em.inputs[0]); l.new(math_("MULTIPLY", math_("MULTIPLY", math_("MULTIPLY_ADD", math_("POWER", warm, 1.5), 1.0, 0.02), power), see), em.inputs[1])
	tr = n.new("ShaderNodeBsdfTransparent"); l.new(math_("SUBTRACT", 1.0, math_("MULTIPLY", see, 0.55)), tr.inputs[0]); mx = n.new("ShaderNodeAddShader"); l.new(tr.outputs[0], mx.inputs[0]); l.new(em.outputs[0], mx.inputs[1]); out = n.new("ShaderNodeOutputMaterial"); l.new(mx.outputs[0], out.inputs["Surface"])
	m.surface_render_method = "BLENDED"; m.use_transparency_overlap = True
	return m
