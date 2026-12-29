"""
shots.py - the film's shots inside the castle, each saved as its own .blend, ready for render.py.
  blender -b --factory-startup -P tools/film/shots.py -- <work folder> <shot> [shot ...]
The times are in cut.json, the reasons in docs/plans/Trailer.md.
"""
import bpy, json, math, os, random, sys, time
import numpy as np
from mathutils import Vector, Matrix, Quaternion, noise
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.append(HERE)
import stage as G, castle as C, figures as F
from stage import P, S, driver, flicker, fly, ease, mix, lamp

A = sys.argv[sys.argv.index("--") + 1:]
WORK, WANT = A[0], A[1:]
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
CUT = json.load(open(os.path.join(HERE, "cut.json"), encoding="utf-8")); FPS = CUT["fps"]
LONG = {s["name"]: int(round((s["to"] - s["at"]) * FPS)) for s in CUT["shots"]}
os.makedirs(os.path.join(WORK, "shots"), exist_ok=True); os.makedirs(os.path.join(WORK, "sets"), exist_ok=True)
V = Vector


# ------------------------------------------------------------------ help
def save(sc, name, last, grain=0.006, **lens):
	sc["grain"] = grain
	for li in bpy.data.lights:  # the panes of far windows: a glow, too weak to throw a shadow anyone would see
		if li.type == "POINT" and li.energy < 3 and li.name.startswith("lamp"): li.use_shadow = False
	sc.frame_start, sc.frame_end = 0, last; sc.frame_set(0); G.finish(sc, **lens)
	p = os.path.join(WORK, "shots", name + ".blend"); bpy.ops.wm.save_as_mainfile(filepath=p, compress=False)
	print("SAVED", name, last + 1, "pictures", flush=True)


def region(name, eye, far, low=-40, high=90, lamps=60, power=1.0, keep=None, flames=True, small=0.0016, without=()):
	"""a piece of the castle, built once and kept"""
	f = os.path.join(WORK, "sets", name + ".blend")
	if not os.path.exists(f):
		sc = G.fresh(samples=16, fps=FPS); c = C.Castle(os.path.join(WORK, "castle"), os.path.join(WORK, "mesh"))
		c.build(eye, far=far, keep=keep, small=small, without=without); print("NOTE missing", c.missing)
		g = far * 1.15; c.ground([eye[0] - g, low, eye[2] - g], [eye[0] + g, high, eye[2] + g])
		L = c.lamps(eye, far=far * 0.85, most=lamps, power=power); i = 0
		for o in L: i += 1; driver(o.data, "energy", flicker(o.data.energy, 0.19 + 0.021 * (i % 9), 0.66 + 0.043 * (i % 5), 0.10))
		if flames: c.flames(eye, far=far * 0.85)
		bpy.ops.wm.save_as_mainfile(filepath=f, compress=False); print("NOTE set", name, "lamps", len(L), flush=True)
	bpy.ops.wm.open_mainfile(filepath=f); sc = bpy.context.scene; sc.render.fps = FPS; return sc


def models(file, *names):
	"""pieces of one of our own .glb files, as Blender brings them (x, -z, y)"""
	before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "Models", file)); got = {}
	for o in [o for o in bpy.data.objects if o not in before]:
		if o.type == "MESH" and (not names or any(o.name.split(".")[0] == k or (k.endswith("*") and o.name.startswith(k[:-1])) for k in names)): got[o.name.split(".")[0]] = o; o.parent = None
		else: bpy.data.objects.remove(o)
	return got


def hang(o, figure, bone, at=(0, 0, 0), turn=(0, 0, 0), size=1.0, facing=180, raw=False):
	"""a thing of ours on a bone: at in studs (right, up, back) from the bone; turn in degrees round those axes"""
	o.parent = figure.rig; o.parent_type = "BONE"; o.parent_bone = bone; o.matrix_parent_inverse = Matrix.Identity(4)
	m = Matrix.Translation((at[0], at[1] - 0.15, at[2])) @ Matrix(F.turn(*turn).tolist()).to_4x4() @ Matrix.Rotation(math.radians(facing), 4, "Y") @ Matrix.Rotation(-math.pi / 2, 4, "X")
	if raw: m = Matrix.Translation((at[0], at[1] - 0.15, at[2])) @ Matrix(F.turn(*turn).tolist()).to_4x4()
	o.matrix_basis = m @ (Matrix.Diagonal((*size, 1)) if hasattr(size, "__len__") else Matrix.Scale(size, 4)); return o


def stuff(name, colour, rough, metal=0.0, bump=0.3, scale=30.0, dark=0.35):
	m = bpy.data.materials.get(name)
	if m: return m
	m = bpy.data.materials.new(name); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); co = n.new("ShaderNodeTexCoord")
	x = n.new("ShaderNodeTexNoise"); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = 8; x.inputs["Roughness"].default_value = 0.65; l.new(co.outputs["Object"], x.inputs["Vector"])
	r = n.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position, r.color_ramp.elements[1].position = 0.3, 0.7; r.color_ramp.elements[0].color = (*[c * dark for c in colour], 1); r.color_ramp.elements[1].color = (*colour, 1); l.new(x.outputs[0], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"])
	k = n.new("ShaderNodeMapRange"); k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = min(1, rough * 1.35), rough * 0.75; l.new(x.outputs[0], k.inputs["Value"]); l.new(k.outputs[0], b.inputs["Roughness"]); b.inputs["Metallic"].default_value = metal
	bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = 0.004; l.new(x.outputs[0], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
	return m


def paint(o, m): o.data.materials.clear(); o.data.materials.append(m); return o
def dots(o, attr="location"): return o


def steps(owner, first=0):
	"""keys that jump instead of gliding"""
	from bpy_extras import anim_utils
	a = owner.animation_data.action; bag = anim_utils.action_get_channelbag_for_slot(a, owner.animation_data.action_slot)
	for c in bag.fcurves:
		for k in c.keyframe_points: k.interpolation = "CONSTANT"


def face_of(fig, up=0.42, ahead=0.30):
	"""where the face of a posed figure is (metres)"""
	bpy.context.view_layer.update(); b = fig.rig.pose.bones["HeadBase"]; m = fig.rig.matrix_world @ b.matrix; return m @ V((0, up, -ahead))


def antler(side, mat, long=1.0):
	"""a red deer's: a stump out of the brow, a rough knobbed ring round it, a furrowed beam that goes out and then up, five tines; in studs (right, up, back)"""
	import wood
	beam = lambda t: np.array([side * (0.95 * math.sin(t * 2.05) + 0.05 * t), 2.05 * max(t, 0) ** 1.12 + 2.2 * min(t, 0), 0.42 * math.sin(math.pi * min(1, t * 1.05)) - 0.35 * t * t]) * long
	def horn(path, radii, sides, seed, furrow, knob=None):
		path = np.asarray(path, float); n = len(path); d = np.gradient(path, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); X = np.cross(d, np.array([0.0, 0.2, 1.0])); X /= np.linalg.norm(X, axis=1, keepdims=True); Y = np.cross(d, X); a = np.arange(sides + 1) / sides * 2 * np.pi; k = np.linspace(0, 1, n)[:, None]
		q = 1 + furrow * (0.55 * np.cos(9 * a[None] + 2.2 * k * 3 + seed) + 0.45 * np.cos(14 * a[None] - 3.1 * k * 3 + seed * 2) + 0.5 * np.cos(3 * a[None] + 5 * k + seed)) * np.minimum(1, (1 - k) * 6)
		if knob is not None: q = q + knob[:, None] * (0.55 + 0.45 * np.cos(11 * a[None] + seed) * np.cos(5 * a[None] + 1.3))
		v = path[:, None] + (X[:, None] * np.cos(a)[None, :, None] + Y[:, None] * np.sin(a)[None, :, None]) * (np.asarray(radii)[:, None] * q)[..., None]; run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]); uv = np.stack([np.broadcast_to(a * 0.1, (n, sides + 1)), np.broadcast_to(run[:, None], (n, sides + 1))], -1)
		i = np.arange(n - 1)[:, None] * (sides + 1) + np.arange(sides)[None]; return v.reshape(-1, 3), np.stack([i, i + 1, i + sides + 2, i + sides + 1], -1).reshape(-1, 4), uv.reshape(-1, 2)
	T = np.concatenate([np.linspace(-0.06, 0.075, 28), np.linspace(0.085, 1, 44)]); up_ = np.maximum(T, 0); parts = [horn([beam(t) for t in T], np.where(T < 0.02, 0.092, 0.088) * (1 - 0.80 * up_ ** 1.15) * (1 - 0.88 * up_ ** 16), 40, 3.0 + side, 0.055, 0.62 * np.exp(-((T - 0.028) / 0.0125) ** 2))]
	for t, d, L in ((0.05, (0.35, 0.35, -1.0), 0.72), (0.22, (0.55, 0.55, -0.8), 0.50), (0.48, (0.35, 0.75, -0.85), 0.66), (0.72, (1.0, 0.8, 0.1), 0.55), (0.82, (-0.5, 1.0, -0.35), 0.48)):
		p = [beam(t)]; d = np.array([d[0] * side, d[1], d[2]], float)
		for _ in range(18): d /= np.linalg.norm(d); p.append(p[-1] + d * L * long / 18); d = d + np.array([0, 0.065, 0])
		u = np.linspace(0, 1, 19); b = 0.088 * (1 - 0.80 * t ** 1.15); parts.append(horn(p, 0.60 * b * (1 - u) ** 0.75 + 0.30 * b * np.exp(-u / 0.10) + 0.0035, 22, t * 40, 0.045))
	V_, F_, U_, at = [], [], [], 0
	for v, f, u in parts: V_.append(v); F_.append(f + at); U_.append(u); at += len(v)
	o = bpy.data.objects.new("Antler", wood.mesh("Antler", np.concatenate(V_), [np.concatenate(F_)], np.concatenate(U_), [mat])); bpy.context.scene.collection.objects.link(o); return o


def huntsman(name="Huntsman"):
	"""the King's Master of the Hunt: hood, a skull in it, antlers, two pale eyes, empty hands"""
	f = F.Figure("dead_huntsman", WORK, scale=1.32, name=name); f.eyes((0.115, 0.205, -0.335), 0.022, (0.78, 0.92, 1.0), 26.0)
	m = stuff("Antler", (0.24, 0.165, 0.105), 0.5, 0, 0.6, 9, 0.28)
	for side in (-1, 1): hang(antler(side, m), f, "HeadBase", (side * 0.20, 0.66, 0.02), (0, 0, 0), 1.0, raw=True)
	return f


# ------------------------------------------------------------------ the sets
SETS = {  # name: eye of the build, how far, lowest and highest earth, lamps, their power
	"gate": dict(eye=(0, 12, 20), far=250, lamps=70), "cata": dict(eye=(0, -62, -840), far=150, low=-104, high=24, lamps=60), "market": dict(eye=(0, 10, -1590), far=190, lamps=70),
	"line": dict(eye=(20, 12, -1840), far=200, lamps=60), "bell": dict(eye=(-69, -62, -819), far=70, low=-104, high=24, lamps=30, without=("Bell_Bronze", "BellClapper_Iron", "BellHang_Iron", "BellRope_Rope", "BellRope_Wool", "Rope")),
	"engine": dict(eye=(-147, 10, -1880), far=170, lamps=40, without=("LongArm_Wood", "LongArm_Iron", "ShortArm_Wood", "ShortArm_Iron", "Counter_Wood", "Counter_Stone", "Counter_Iron", "Sling_Leather", "Sling_Rope", "Shot", "Drum_Rope")),
	"doors": dict(eye=(0, 30, -2186), far=72, lamps=40, keep=lambda r: ~door(r)), "keep": dict(eye=(0, 20, -2110), far=230, lamps=60), "hall": dict(eye=(0, 30, -2186), far=62, lamps=40),
}
def door(r): return (np.abs(r[:, 0]) < 5.8) & (r[:, 2] > -2164.2) & (r[:, 2] < -2158) & (r[:, 1] > 20.6) & (r[:, 1] < 37)
def place(name, **k): d = dict(SETS[name]); d.update(k); return region(name, **d)


def look_around(name, views, moon=(0.4, -0.5, 0.5), density=0.012, exposure=1.0, strength=2.4):
	"""stills of a set from several spots, to choose from: "x,y,z;x,y,z;lens" in studs"""
	sc = place(name); G.night(sc, moon=moon, strength=strength); sc.view_settings.exposure = exposure; e = SETS[name]["eye"]; E = P(*e); r = SETS[name]["far"] * S
	G.eevee(sc, 10); sc.eevee.use_raytracing = False; sc.eevee.volumetric_end = 160
	G.fog(sc, (E.x - r, E.y - r, E.z - 6 if name == "cata" else -2), (E.x + r, E.y + r, E.z + (6 if name in ("cata", "hall") else 24)), density=density); G.finish(sc)
	sc.render.resolution_x, sc.render.resolution_y = 896, 504; cam = None
	for i, w in enumerate(views):
		a, b, c = w.split(";"); a, b = [float(x) for x in a.split(",")], [float(x) for x in b.split(",")]
		if cam: bpy.data.objects.remove(cam)
		cam = G.camera(sc, P(*a), P(*b), lens=float(c)); G.still(sc, os.path.join(WORK, "look", f"{name}_{i}.png"))


# ------------------------------------------------------------------ who walks here
FOLK = ["dead_guard", "dead_villager", "dead_burned", "dead_soldier", "dead_starved", "dead_buried", "dead_archer", "dead_spearman"]
def crowd(sc, spots, last, speed=(3.2, 5.2), run=0.0, seed=1, look=0.0, ground=None, who=None, step=2):
	"""the dead: spots are (x, z, yaw) in studs; yaw 0 looks toward -z. Each has a pace, a lame leg and a head of its own"""
	r = random.Random(seed); out = []; z = ground or under(sc)
	for i, (x, zz, yaw) in enumerate(spots):
		w = (who or FOLK)[i % len(who or FOLK)]; f = F.Figure(w, WORK, name="%s_%d" % (w, i), scale=r.uniform(0.97, 1.10)); p = P(x, 0, zz)
		f.walk((p.x, p.y, 0), yaw, r.uniform(*speed), (0, last), FPS, step, ground=lambda a, b: z(a, b), t0=r.uniform(0, 9), run=run, seed=r.random(), reach=r.uniform(0.05, 0.75) if not run else r.uniform(0.6, 1.0), lame=r.uniform(0.15, 0.55), sway=r.uniform(0.8, 1.4), look=look + r.uniform(-12, 12), nod=r.uniform(-8, 10))
		out.append(f)
	return out


def under(sc, name="Ground", top=30.0, extra=("Castle_ashlar", "Castle_stone")):
	"""how high the earth (or a floor of stone) lies at a point, metres"""
	from mathutils.bvhtree import BVHTree
	dg = bpy.context.evaluated_depsgraph_get(); T = [BVHTree.FromObject(bpy.data.objects[name], dg)]
	def z(x, y): h = T[0].ray_cast(V((x, y, top)), V((0, 0, -1)))[0]; return h.z if h else 2 * S
	return z


# ------------------------------------------------------------------ 1. he only moves when you look away
def shot_huntsman():
	import wood
	N = LONG["huntsman"]; sc = G.fresh(samples=24, fps=FPS); O = V((-16.8, 361.0, 0)); z = wood.height
	at = lambda x, y: O + V((x, y, z(O.x + x, O.y + y)))
	wood.grow(sc, WORK, (O.x, O.y + 9), 44, clear=[(at(0, -2).xy, at(0.2, 15).xy, 0.95)], more=165)
	G.night(sc, moon=(0.30, 0.80, 0.40), strength=3.4, sky=(0.006, 0.010, 0.020), glow=(0.020, 0.032, 0.055), soft=0.8); sc.view_settings.exposure = 0.8
	G.fog(sc, (O.x - 42, O.y - 8, -1.2), (O.x + 42, O.y + 50, 13), density=0.046, colour=(0.60, 0.72, 0.92), low=5.0, patches=0.55, scale=0.13, wind=(0.5, 0.1, 0), aniso=0.55, floor=0.30)
	e = sc.eevee; e.volumetric_end = 48; e.volumetric_samples = 96; e.use_raytracing = False; e.use_volumetric_shadows = True; e.volumetric_shadow_samples = 12; e.volumetric_light_clamp = 0
	h = huntsman()
	def pose(x, y, face, turns, lift=(0, 0, 0), feet=None):
		p = at(x, y); h.place(p, face); T = {k: np.eye(3) for k in h.used}; T.update({k: F.turn(*v) for k, v in turns.items()})
		L, R = h.ankle("Left"), h.ankle("Right"); a, b = feet or ((0, 0, 0), (0, 0, 0)); h.legs(T, lift, (L + np.array(a), R + np.array(b))); h.pose(T, lift)
	hang_ = {"LeftUpperArm": (6, 0, 9), "RightUpperArm": (4, 0, -9), "LeftLowerArm": (14, 0, 0), "RightLowerArm": (18, 0, 0), "LeftHand": (-10, 0, 0), "RightHand": (-8, 0, 0)}
	t = lambda s: int(round(s * FPS))
	faces = []
	def eyes(s, size):
		for e_ in h.eye: e_.scale = (size,) * 3; e_.keyframe_insert("scale", frame=t(s))
		faces.append(face_of(h))
	pose(0.20, 11.6, 180, {**hang_, "Spine": (-3, 0, 0), "Head": (-4, 0, 9), "HeadBase": (2, 0, 7)}, (0, -0.05, 0)); h.key(0); eyes(0, 2.3)
	pose(-0.62, 7.3, 176, {**hang_, "LowerTorso": (-4, 8, 0), "Spine": (-8, -6, 0), "Chest": (-4, 0, 0), "Head": (6, -6, -9), "HeadBase": (4, 0, -10), "RightUpperArm": (26, 0, -12), "RightLowerArm": (30, 0, 0), "RightHand": (-6, 0, 0)}, (0, -0.20, -0.1), ((0, 0, 0.55), (0, 0, -0.75))); h.key(t(1.55)); eyes(1.55, 1.45)
	pose(0.30, 3.55, 183, {**hang_, "LowerTorso": (-10, -8, 0), "Spine": (-12, 4, 0), "Chest": (-8, 0, 0), "Head": (14, 4, 10), "HeadBase": (10, 0, 14), "LeftUpperArm": (44, 0, 13), "LeftLowerArm": (34, 0, 0), "LeftHand": (4, 0, 0), "RightUpperArm": (20, 0, -13), "RightLowerArm": (30, 0, 0), "RightHand": (2, 0, 0)}, (0, -0.42, -0.25), ((0, 0, -0.95), (0, 0, 0.8))); h.key(t(3.0)); eyes(3.0, 1.1)
	pose(0.03, 0.98, 180, {**hang_, "LowerTorso": (-24, 0, 0), "Spine": (-20, 0, 0), "Chest": (-16, 0, 0), "Head": (26, 0, -8), "HeadBase": (26, 0, -11), "LeftUpperArm": (40, 0, 20), "LeftLowerArm": (50, 0, 0), "LeftHand": (0, 0, 0), "RightUpperArm": (112, 0, -26), "RightLowerArm": (30, 0, 0), "RightHand": (16, 0, 0)}, (0, -0.95, 0.35), ((0, 0, -0.9), (0, 0, 1.0))); h.key(t(3.90)); eyes(3.90, 0.95)
	# and when the light comes back he does not stand: he comes. The hand opens over the glass
	claw = lambda side, k: [setattr(pb, "rotation_quaternion", F.quat(F.turn(a * k, 0, 0))) or pb.keyframe_insert("rotation_quaternion", frame=f) for fi in ("Index", "Middle", "Ring", "Pinky") for j, a in ((1, -14), (2, 34), (3, 30)) for pb in [h.rig.pose.bones.get(f"{side}Hand{fi}{j}")] if pb]
	for f in range(t(3.98), N + 1):
		u = max(0, min(1, (f / FPS - 4.02) / 0.43)); q = u ** 1.35; mx = lambda a, b: a + (b - a) * q
		T = {k: np.eye(3) for k in h.used}; T.update({k: F.turn(*v) for k, v in {"LowerTorso": (mx(-24, -30), 0, 0), "Spine": (mx(-20, -24), mx(0, 8), 0), "Chest": (mx(-16, -18), mx(0, 9), 0), "Head": (mx(26, 34), mx(0, -7), mx(-8, 5)), "HeadBase": (mx(26, 33), mx(0, -8), mx(-11, 7))}.items()})
		h.arm(T, "Right", mx(104, 160), mx(26, -6), mx(62, 16), mx(10, 4), mx(6, -30)); h.arm(T, "Left", mx(86, 138), mx(30, 22), mx(70, 40), mx(8, 12), mx(10, -16)); claw("Right", mx(0.6, 1.1)); claw("Left", mx(0.8, 1.2))
		lift = (0, mx(-0.95, -1.05), mx(0.35, -0.35)); p = at(mx(0.03, -0.15), mx(0.98, 0.80)); h.place(p, 180); L, R = h.ankle("Left"), h.ankle("Right"); h.legs(T, lift, (L + np.array((0, 0, -0.9)), R + np.array((0, 0, 1.0)))); h.pose(T, lift); h.key(f)
	steps(h.rig); [steps(e_) for e_ in h.eye]; print("NOTE faces", [tuple(round(c, 2) for c in p - O) for p in faces])
	f1, f2, f3, f4 = [p - O for p in faces]; hh = lambda p: p.z - z(O.x + p.x, O.y + p.y)
	# a paler air behind him, so that he is found at the first glance
	lamp(sc, at(2.6, 21.5) + V((0, 0, 15.0)), 9000.0, (0.62, 0.78, 1.0), 0.6, "SPOT", at(0.2, 13.4), 22, 0.9, name="Behind")
	# where the eyes of the player go: (second, x, y ahead, height)
	A1, A2, A3, A4 = (f1.x, f1.y, hh(f1) - 0.35), (f2.x, f2.y, hh(f2) - 0.35), (f3.x, f3.y, hh(f3) - 0.10), (f4.x, f4.y, hh(f4) + 0.02)
	W = [(0.0, *A1), (1.22, *A1), (1.42, 13.0, 2.6, 1.5), (1.66, 13.4, 3.4, 1.55), (1.86, *A2), (2.72, *A2), (2.92, -12.5, 2.2, 1.5), (3.06, -12.8, 2.8, 1.5), (3.26, *A3), (3.80, *A3), (4.02, *A4), (4.45, *A4)]
	def look(s):
		for a, b in zip(W, W[1:]):
			if a[0] <= s <= b[0]:
				u = ease((s - a[0]) / (b[0] - a[0])); aa, ab = math.atan2(a[1], a[2]), math.atan2(b[1], b[2]); an = aa + (ab - aa) * u; da, db = math.hypot(a[1], a[2]), math.hypot(b[1], b[2]); d = da + (db - da) * u; return d * math.sin(an), d * math.cos(an), a[3] + (b[3] - a[3]) * u
		return W[-1][1:]
	def path(k):
		def go(u):
			s = u * N / FPS; back = 0.42 * ease(max(0, min(1, (s - 3.24) / 0.5))) + 0.26 * ease(max(0, min(1, (s - 4.02) / 0.12))); y = -0.9 + 0.75 * min(s, 1.3) / 1.3 - back - 0.10 * max(0, s - 4.1); x, d, hh = look(s); g = at(0, y); bob = 0.012 * math.sin(s * 7.5)
			jolt = math.exp(-max(0, s - 4.02) * 7) * (s >= 4.02); return (g.x + 0.02 * math.sin(s * 3.7), g.y, g.z + 1.66 + bob + 0.05 * jolt), (O.x + x, O.y + y + d if d < 3 and abs(x) > 5 else O.y + d, O.z + hh + z(O.x, O.y + d) + (0.0 if s < 3.9 else k)), 0.020 * math.sin(s * 2.1) + 0.10 * jolt
		return go
	w = fly(sc, "Wide", path(0.0), 27, (0, N), 0.010, 2.0); v = fly(sc, "Tall", path(0.02), lambda u: 41 if u * N / FPS < 3.9 else 30, (0, N), 0.010, 2.0)
	# the lantern in the hand, low on the right; it sputters, it fails
	for cam in (w, v):
		li = lamp(sc, (0.34, -0.40, -0.34), 62.0, (1.0, 0.60, 0.28), 0.05, name="Lantern_" + cam.name); li.parent = cam; d = li.data
		for f in range(0, N + 1):
			s = f / FPS; k = 1 + 0.10 * math.sin(s * 13) + 0.07 * math.sin(s * 29 + 1)
			if 3.62 <= s < 3.78: k *= 0.35 + 0.5 * (math.sin(s * 95) > 0)
			if 3.78 <= s < 4.02: k = 0.0
			if 4.02 <= s < 4.14: k *= 0.35 + 0.8 * (math.sin(s * 80) > -0.2)
			d.energy = 62.0 * k * (0.40 if s >= 4.0 else 0.62 if s > 3.2 else 1.0); d.keyframe_insert("energy", frame=f)
	if bpy.data.objects.get("Lantern_Tall"): only(sc, {"Wide": ["Lantern_Wide"], "Tall": ["Lantern_Tall"]})
	sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.5
	save(sc, "huntsman", N, bloom=0.55, dark=0.72)


def only(sc, by):
	"""what belongs to one of the two cameras alone; render.py and peek.py put away the other's"""
	sc["only"] = json.dumps(by)


def air(sc, a, b, moon, strength=2.6, density=0.012, low=6.0, floor=0.25, patches=0.6, scale=0.06, wind=(0.5, 0.2, 0), aniso=0.55, exposure=0.7, end=90, sky=(0.006, 0.010, 0.021), glow=(0.022, 0.034, 0.058), clouds=True):
	"""one night for every shot out of doors: a cold moon that stands behind what we look at, a low mist it shines through"""
	G.night(sc, moon=moon, strength=strength, sky=sky, glow=glow, clouds=clouds); sc.view_settings.exposure = exposure
	G.fog(sc, tuple(P(*a)), tuple(P(*b)), density=density, low=low, patches=patches, scale=scale, wind=wind, aniso=aniso, floor=floor)
	e = sc.eevee; e.volumetric_end = end; e.volumetric_samples = 128; e.use_raytracing = False; e.use_volumetric_shadows = True; e.volumetric_shadow_samples = 16; e.volumetric_light_clamp = 0


# ------------------------------------------------------------------ 5. the gate
def pieces(group, *names):
	"""the rows of those pieces in the castle's list: place (3), turn (9), size (3), ..."""
	c = C.Castle(os.path.join(WORK, "castle"), os.path.join(WORK, "mesh")); return np.array([r for r in c.p if c.names[int(r[23])] in names and c.groups[int(r[22])].endswith(group)])


def rings(lines, r, sides=14):
	"""closed rounds of iron rod: lines [(points (n,3) of a flat closed line, the way its plane looks)], studs"""
	V_, F_, at = [], [], 0
	for p, up in lines:
		p = np.asarray(p, float); up = np.asarray(up, float); n = len(p); t = np.roll(p, -1, 0) - np.roll(p, 1, 0); t /= np.linalg.norm(t, axis=1, keepdims=True); out = np.cross(t, up); a = np.arange(sides) / sides * 2 * np.pi
		V_.append((p[:, None] + (out[:, None] * np.cos(a)[None, :, None] + up[None, None] * np.sin(a)[None, :, None]) * r).reshape(-1, 3)); i, j = np.arange(n)[:, None], np.arange(sides)[None]
		F_.append(np.stack([i * sides + j, i * sides + (j + 1) % sides, (i + 1) % n * sides + (j + 1) % sides, (i + 1) % n * sides + j], -1).reshape(-1, 4) + at); at += n * sides
	V_ = np.concatenate(V_); return np.stack([V_[:, 0], -V_[:, 2], V_[:, 1]], -1) * S, np.concatenate(F_)


def ironwork():
	"""the drawbridge from near: true links, each turned a quarter against the last and hanging in it, where the game has a row of plates; and baskets for the two fires, where it has boxes"""
	import wood
	sc = bpy.context.scene; iron = stuff("OldIron", (0.155, 0.135, 0.118), 0.50, 1.0, 0.55, 7, 0.40); put = lambda name, v, f, m: sc.collection.objects.link(bpy.data.objects.new(name, wood.mesh(name, v, [f], None, (m,))))
	rows = pieces("Bridge/Drawbridge", "Link"); bpy.data.objects.remove(pull("Bridge/Drawbridge", ("Link",), "Plates")); d, wide = 0.27, 0.98; lines = []; a = np.linspace(0, math.pi, 17)
	for side in (-1, 1):
		k = rows[np.sign(rows[:, 0]) == side]; k = k[np.argsort(k[:, 1])]; at = k[:, :3]; gap = np.linalg.norm(np.diff(at, axis=0), axis=1); gap = np.concatenate([gap, gap[-1:]])
		for i, r in enumerate(k):
			R = r[3:12].reshape(3, 3); along = R[:, 2]; flat = i % 2; w, up = (R[:, 0], R[:, 1]) if flat else (R[:, 1], R[:, 0]); q = (wide - d) / 2; h = (gap[i] + d * 1.92) / 2 - d / 2 - q
			lines.append((np.concatenate([[at[i] + w * q * math.cos(x) + along * (h + q * math.sin(x)) for x in a], [at[i] - w * q * math.cos(x) - along * (h + q * math.sin(x)) for x in a]]), np.cross(w, along)))
	v, f = rings(lines, d / 2); put("Chain", v, f, iron)
	bpy.data.objects.remove(pull("Bridge/Fires", ("Cage",), "Boxes")); rnd = random.Random(8); coal = stuff("Charred", (0.030, 0.022, 0.018), 0.9, 0, 0.8, 30); tubes, logs = [], []
	for x in (-11.5, 11.5):
		O = np.array([x, 0, 72.0]); circle = lambda y, r: [O + np.array([r * math.cos(t), y, r * math.sin(t)]) for t in np.linspace(0, 2 * math.pi, 48, False)]
		v, f = rings([(circle(y, r), (0, 1, 0)) for y, r in ((8.02, 0.27), (8.48, 0.44), (9.05, 0.56))], 0.042); put("Hoops", v, f, iron)
		for i in range(9):
			t = i / 9 * 2 * math.pi + 0.2; prof = [(7.45, 0.215), (7.80, 0.225), (8.02, 0.27), (8.25, 0.36), (8.48, 0.44), (8.76, 0.51), (9.05, 0.56), (9.28, 0.62), (9.42, 0.70)]
			tubes.append((wood.tube([P(x + r * math.cos(t), y, 72 + r * math.sin(t)) for y, r in prof], [0.036 * S * (1 - 0.5 * (j / 8) ** 4) for j in range(9)], 9, i, None, 0.05), 0))
		tubes.append((wood.tube([P(x, y, 72) for y in (7.35, 7.40, 7.70, 7.95, 8.00)], [r * S for r in (0.20, 0.255, 0.245, 0.265, 0.10)], 28, 2, None, 0.03), 0))
		for i in range(9):
			t, u = rnd.uniform(0, 6.28), rnd.uniform(-0.12, 0.12); y = 8.30 + 0.075 * i; r = 0.30 + 0.02 * i; c_, s_ = math.cos(t), math.sin(t)
			logs.append((wood.tube([P(x + c_ * r * k + s_ * u, y + 0.10 * k * rnd.choice((-1, 1)), 72 + s_ * r * k - c_ * u) for k in (-1, -0.33, 0.33, 1)], [q * S for q in (0.075, 0.095, 0.09, 0.06)], 9, i + 20, None, 0.25), 0))
	shape("Baskets", tubes, [iron]); shape("Logs", logs, [coal])


def shot_gate():
	# the moon stands straight ahead of our way in: then we go along the shadows of the bars and not through them (each one crossed was a black line that flashed)
	N = LONG["gate"]; sc = place("gate"); air(sc, (-150, -4, 170), (150, 110, -230), (0.055, 0.86, 0.40), 3.9, 0.0095, 9.0, 0.35, end=100, exposure=0.6)
	# the portcullis goes up
	bars, rungs = pull("Gatehouse", ("Bar",), "Portcullis"), pull("Gatehouse", ("Rung",), "Rungs"); rungs.visible_shadow = False
	for f in range(0, N + 1):
		u = f / N
		for o in (bars, rungs): o.location.z = (-13.5 + 26 * (0.35 * u + 0.65 * u * u)) * S + 0.010 * math.sin(f * 0.9) + 0.006 * math.sin(f * 2.3); o.keyframe_insert("location", frame=f)
	ironwork()
	# the fires of the yard behind it: the bars throw their shadows at us
	for x in (-11.5, 11.5): lamp(sc, P(x, 10.0, 72), 260, (1.0, 0.55, 0.24), 0.10, name="Bridge", wavy=0.12)  # right in the flames, or a second ball of light hangs in the mist
	for x, z, k in ((-30, -30, 1.0), (31, -34, 1.0)): lamp(sc, P(x, 8, z), 700 * k, (1.0, 0.48, 0.18), 0.3, name="Inside", wavy=0.12)
	crowd(sc, [(0.8, 0, 180), (-5.2, -5, 178), (6.4, -7, 183), (-11, -13, 176), (12.5, -15, 184), (2.2, -20, 181), (-17, -24, 174), (18.5, -26, 187), (-6, -33, 179), (8.5, -36, 182), (-1.5, -44, 178), (-13, -46, 176), (15, -49, 184), (22, -58, 186), (-22, -60, 174)], N, speed=(1.2, 2.0), seed=9)
	fly(sc, "Wide", lambda u: (mix(P(-3.5, 7.5, 128), P(0.5, 8.0, 66), 0.25 * u + 0.75 * ease(u)), mix(P(1, 25, 0), P(0, 21, -30), u), -0.012 * math.sin(u * 3)), lambda u: 21 + 1.5 * u, (0, N), 0.020, 4.0)
	fly(sc, "Tall", lambda u: (mix(P(-3.5, 7.0, 134), P(0.35, 7.5, 74), 0.25 * u + 0.75 * ease(u)), mix(P(0, 33, 0), P(0, 27, -20), u), -0.012 * math.sin(u * 3)), lambda u: 25 + 1.0 * u, (0, N), 0.020, 4.0)
	for f, v in ((0, 0.62), (70, 0.58), (N, 0.12)): sc.view_settings.exposure = v; sc.keyframe_insert("view_settings.exposure", frame=f)  # out of the dark arch into the moon's mist: the eye draws together
	embers(sc, P(0, 8, 95), N, near=16.0); save(sc, "gate", N, bloom=0.7)


def pull(group, name, new, set_=None, mat="iron"):
	"""takes the pieces of that name out of the built set and hands them back as one thing of their own"""
	c = C.Castle(os.path.join(WORK, "castle"), os.path.join(WORK, "mesh")); g = c.groups; nn = c.names
	pick = np.array([nn[int(r[23])] in name and g[int(r[22])].endswith(group) for r in c.p]); rows = c.p[pick]
	# the old ones go away: every face whose middle lies in one of those boxes
	for o in [o for o in bpy.data.objects if o.name.startswith("Castle_")]:
		me = o.data; n = len(me.polygons); mid = np.zeros(n * 3, np.float32); me.polygons.foreach_get("center", mid); mid = mid.reshape(-1, 3) / S; mid = np.stack([mid[:, 0], mid[:, 2], -mid[:, 1]], 1); hit = np.zeros(n, bool)
		for r in rows:
			R = r[3:12].reshape(3, 3); q = np.abs((mid - r[:3]) @ R); hit |= (q <= r[12:15] / 2 + 0.06).all(1)
		if hit.any():
			import bmesh
			bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(hit)[0]], context="FACES"); bm.to_mesh(me); bm.free()
	c.paint.made = {m.name.lower(): m for m in bpy.data.materials}
	made = c.build((0, 0, 0), far=1e9, small=0, keep=lambda r: (np.isin(np.arange(len(r)), np.nonzero(pick)[0]) if len(r) == len(c.p) else np.zeros(len(r), bool)), name=new)
	o = next(iter(made.values())); print("NOTE pulled", new, len(rows), "pieces", list(made)); return o


# ------------------------------------------------------------------ 6. the yard
def shot_yard():
	N = LONG["yard"]; sc = place("gate"); air(sc, (-130, -2, -40), (130, 60, -240), (0.22, 0.82, 0.36), 4.6, 0.030, 4.0, 0.22, 0.7, 0.08, (0.7, 0.2, 0), end=62)
	spots = [(1.5, -101, 180), (-7.5, -106, 176), (9.5, -108, 185), (-15, -113, 172), (17, -116, 188), (4, -118, 181), (-3, -124, 178), (-22, -124, 170), (12, -128, 184)]
	crowd(sc, spots, N, speed=(3.6, 5.6), seed=5)
	for x, z, k in ((-3.06, -122.05, 1.0), (23.94, -124.06, 1.2)): lamp(sc, P(x, 7.4, z), 520 * k, (1.0, 0.46, 0.16), 0.3, name="Behind", wavy=0.12)
	fly(sc, "Wide", lambda u: (mix(P(-1.5, 5.6, -80), P(-0.5, 5.2, -84.5), u), mix(P(0.5, 7.4, -110), P(0.8, 6.8, -110), u)), 32, (0, N), 0.018, 9.0)
	fly(sc, "Tall", lambda u: (mix(P(0.5, 5.6, -80), P(0.8, 5.2, -84.5), u), mix(P(1.2, 7.4, -110), P(1.5, 6.8, -110), u)), 44, (0, N), 0.018, 9.0)
	embers(sc, P(0, 6, -96), N); save(sc, "yard", N, bloom=0.7)


# ------------------------------------------------------------------ 7. the doctor
def shape(name, parts, mats, extra=None):
	"""tubes (points, faces, uv) joined into one thing; parts: [(tube, number of the material)]"""
	import wood
	V_, U_, F_, at = [], [], [[] for _ in mats], 0
	for (v, f, u), k in parts: V_.append(v); U_.append(u); F_[k].append(f + at); at += len(v)
	o = bpy.data.objects.new(name, wood.mesh(name, np.concatenate(V_), [np.concatenate(f) if f else np.zeros((0, 4), np.int32) for f in F_], np.concatenate(U_), mats)); bpy.context.scene.collection.objects.link(o); return o


def folds(stations, n, deep, seed, sides=96, ragged=0.0, flat=0.8, open_=None):
	"""cloth that hangs: stations (height, half width); n folds that deepen toward the hem. studs, y up"""
	T = np.array([s[0] for s in stations], float); R = np.array([s[1] for s in stations], float); k = 40; t = np.linspace(0, 1, k); tt = np.linspace(0, 1, len(T)); y, r = np.interp(t, tt, T), np.interp(t, tt, R)
	r = np.convolve(np.pad(r, 3, "edge"), np.ones(7) / 7, "valid"); a = np.arange(sides + 1) / sides * 2 * np.pi; V_, U_ = np.zeros((k, sides + 1, 3)), np.zeros((k, sides + 1, 2)); rg = np.random.default_rng(int(seed)); p1, p2, p3 = rg.uniform(0, 6.28, 3)
	for i in range(k):
		w = t[i] ** 1.2; fo = np.cos(a * n + p1 + 0.7 * np.sin(a * 2 + p2) + 0.8 * w) + 0.45 * np.cos(a * (n * 2 - 1) + p3 - 0.5 * w); rr = r[i] * (1 + deep * w * fo)
		yy = y[i] + (ragged * w ** 6 * (np.sin(a * 23 + p2) * 0.5 + np.sin(a * 41 + p1) * 0.35 + np.sin(a * 9 + p3) * 0.6) if ragged else 0)
		V_[i, :, 0] = rr * np.cos(a); V_[i, :, 1] = yy; V_[i, :, 2] = rr * np.sin(a) * flat; U_[i, :, 0] = a * r[i]; U_[i, :, 1] = y[i]
	V_[:, -1] = V_[:, 0]; i = np.arange(k - 1)[:, None] * (sides + 1) + np.arange(sides)[None]; return V_.reshape(-1, 3), np.stack([i, i + 1, i + sides + 2, i + sides + 1], -1).reshape(-1, 4), U_.reshape(-1, 2)


def swell(v, x=1.0, y=1.0, z=1.0, at=(0, 0, 0)): a = np.array(at, float); return (v - a) * np.array([x, y, z]) + a


def glasses():
	"""black glass, and behind it something that is not quite dark (tools/zombie/Cast: two dim lights)"""
	m = stuff("Glasses", (0.012, 0.014, 0.014), 0.06, 0, 0.0, 3, 0.8); b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); b.inputs["Emission Color"].default_value = (1.0, 0.50, 0.17, 1)
	n, l = m.node_tree.nodes, m.node_tree.links; w = n.new("ShaderNodeLayerWeight"); w.inputs[0].default_value = 0.5; k = n.new("ShaderNodeMapRange"); k.interpolation_type = "SMOOTHSTEP"  # deep in the middle, dark at the rim: glass with a light behind it, not a lit plate
	k.inputs["From Min"].default_value, k.inputs["From Max"].default_value, k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = 0.0, 0.36, 0.30, 0.006; l.new(w.outputs[1], k.inputs["Value"]); l.new(k.outputs[0], b.inputs["Emission Strength"]); return m


def doctor(name="Doctor"):
	"""the Doctor of the Catacombs: a wide hat, a leather beak with two round glasses, a cape, a long grey smock, a butcher's apron; empty hands"""
	import wood
	f = F.Figure("dead_doctor", WORK, scale=1.16, name=name, bare=("Head",), wear=dict(LeftHand="leather", RightHand="leather", UpperTorso="dark", LowerTorso="dark"))
	hide, felt, iron, glass, cape, smock, apron = stuff("Beak", (0.15, 0.115, 0.085), 0.42, 0, 0.5, 5, 0.35), stuff("Felt", (0.022, 0.018, 0.015), 0.95, 0, 0.6, 14, 0.5), stuff("Rim", (0.34, 0.27, 0.17), 0.36, 0.9, 0.2, 9, 0.4), glasses(), stuff("Cape", (0.030, 0.028, 0.028), 0.94, 0, 0.7, 6, 0.35), stuff("Smock", (0.075, 0.072, 0.066), 0.95, 0, 0.7, 5, 0.3), stuff("Apron", (0.070, 0.046, 0.032), 0.5, 0, 0.5, 5, 0.25)
	for m in (cape, smock, felt): m.use_backface_culling = False
	T = wood.tube; col = lambda ys, zs=0.0: [(0, y, zs) for y in ys]; ring = lambda at, r, n, w, z=1.0: [np.array(at) + np.array([math.cos(a) * r, math.sin(a) * r * math.cos(w), math.sin(a) * r * math.sin(w) * z]) for a in np.linspace(0, 2 * math.pi, n)]
	# the hood of the mask and its beak
	hs = np.array([-0.42, -0.30, -0.15, 0.0, 0.14, 0.28, 0.42, 0.55, 0.66, 0.73, 0.76]); hr = np.array([0.30, 0.27, 0.29, 0.335, 0.375, 0.40, 0.395, 0.35, 0.26, 0.14, 0.01]); v, fa, u = T(col(hs, 0.02), hr, 40, 3.0, None, 0.02); parts = [((swell(v, 0.97, 1, 1.12, (0, 0, 0.02)), fa, u), 0)]
	b = lambda t: np.array([0, 0.17 - 0.05 * t - 0.62 * t ** 2.1, -0.26 - 1.32 * t + 0.10 * t * t]); br = lambda t: 0.285 * (1 - t) ** 0.72 * (1 - 0.18 * math.sin(math.pi * t)) + 0.012
	ts = np.linspace(0, 1, 26); v, fa, u = T([b(t) for t in ts], [br(t) for t in ts], 34, 8.0, None, 0.018); parts.append(((swell(v, 0.80, 1, 1), fa, u), 0))
	top = [b(t) + np.array([0, br(t) * 1.0 + 0.004, 0]) for t in np.linspace(0.03, 0.97, 30)]; parts.append((T(top, np.full(30, 0.013), 6, 1.0, None, 0.1), 0))
	for t in np.linspace(0.06, 0.92, 15): c = b(t) + np.array([0, br(t) + 0.012, 0]); w = 0.045 * (1 - 0.5 * t); parts.append((T([c + np.array([-w, -0.016, 0.012]), c + np.array([0, 0.008, 0]), c + np.array([w, -0.016, -0.012])], np.full(3, 0.0075), 5, t * 9, None, 0.1), 2 if False else 0))
	for side in (-1, 1):  # two breathing holes and the glasses
		at = np.array([side * 0.185, 0.285, -0.375]); n_ = np.array([side * 0.42, 0.06, -0.90]); n_ /= np.linalg.norm(n_); e1 = np.cross([0, 1, 0], n_); e1 /= np.linalg.norm(e1); e2 = np.cross(n_, e1)
		cir = lambda r, off: [at + n_ * off + (e1 * math.cos(a) + e2 * math.sin(a)) * r for a in np.linspace(0, 2 * math.pi, 41)]
		parts.append((T(cir(0.118, 0.012), np.full(41, 0.026), 10, 2.0, None, 0.02), 1)); parts.append((T(cir(0.148, -0.010), np.full(41, 0.020), 8, 4.0, None, 0.04), 0))
		g = np.linspace(0, 1, 9); v, fa, u = T([at + n_ * (0.012 + 0.030 * math.cos(q * math.pi / 2)) for q in g], [max(0.001, 0.112 * math.sin(q * math.pi / 2)) for q in g], 30, 0, None, 0.0); parts.append(((v, fa, u), 2))
	for y0, r0 in ((0.30, 0.43),): parts.append((T([np.array([math.cos(a) * r0 * 0.96, y0 + 0.02 * math.sin(a * 2), 0.02 + math.sin(a) * r0 * 1.10]) for a in np.linspace(0, 2 * math.pi, 49)], np.full(49, 0.022), 8, 5.0, None, 0.05), 0))
	hang(shape("Doctor_Mask", parts, [hide, iron, glass]), f, "HeadBase", (0, 0, 0), raw=True)
	# the hat: a wide brim that has lost its shape, a low crown
	n = 72; a = np.arange(n + 1) / n * 2 * np.pi; rows = []
	for r, y in ((0.34, 0.00), (0.42, -0.010), (0.60, -0.020), (0.80, -0.045), (0.98, -0.085), (1.03, -0.10), (1.035, -0.125), (1.02, -0.145), (0.98, -0.125), (0.80, -0.085), (0.60, -0.06), (0.34, -0.05)):
		d = (r - 0.34) / 0.7; rows.append(np.stack([np.cos(a) * r * (1 + 0.02 * np.sin(a * 3 + 1)), y + d * d * (0.10 * np.cos(2 * a + 0.4) + 0.035 * np.sin(3 * a + 2) - 0.03 * np.cos(a)), np.sin(a) * r], 1))
	V_ = np.array(rows); i = np.arange(len(rows) - 1)[:, None] * (n + 1) + np.arange(n)[None]; brim = (V_.reshape(-1, 3), np.stack([i, i + 1, i + n + 2, i + n + 1], -1).reshape(-1, 4), np.zeros((len(rows) * (n + 1), 2)))
	cy, cr = np.array([-0.05, 0.02, 0.12, 0.26, 0.38, 0.44, 0.465, 0.47]), np.array([0.425, 0.42, 0.405, 0.385, 0.365, 0.31, 0.18, 0.005]); crown = T(col(cy), cr, 40, 11.0, None, 0.03); band = T([np.array([math.cos(a_) * 0.428, 0.045, math.sin(a_) * 0.428]) for a_ in np.linspace(0, 2 * math.pi, 49)], np.full(49, 0.030), 8, 5.0, None, 0.04)
	hang(shape("Doctor_Hat", [(brim, 0), (crown, 0), (band, 1)], [felt, hide]), f, "HeadBase", (0, 0.50, 0.03), (-7, 0, 2), raw=True)
	# the cape lies on his shoulders, the smock hangs from his belt to the floor
	J = f.J; ch = J["Chest"]; cap = folds([(2.04, 0.31), (1.95, 0.34), (1.82, 0.50), (1.68, 0.80), (1.45, 1.00), (1.05, 1.10), (0.66, 1.16)], 9, 0.055, 4, ragged=0.05, flat=0.70); cap = (cap[0] - np.array([0, ch[1], -0.06]), cap[1], cap[2]); hang(shape("Doctor_Cape", [(cap, 0)], [cape]), f, "Chest", (0, 0, 0), raw=True)
	sk = folds([(0.50, 0.56), (0.25, 0.60), (-0.4, 0.70), (-1.4, 0.82), (-2.5, 0.95), (-3.02, 1.02)], 11, 0.085, 7, ragged=0.07, flat=0.80); v = sk[0]; o = shape("Doctor_Smock", [((np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1), sk[1], sk[2]), 0)], [smock]); o.parent = f.rig; f.smock = o
	ap = folds([(0.42, 0.60), (0.1, 0.66), (-0.6, 0.76), (-1.6, 0.88), (-2.45, 0.99)], 4, 0.03, 12, ragged=0.04, flat=0.84); v = ap[0]; q = v.reshape(40, 97, 3); front = (np.arctan2(-q[0, :, 2], q[0, :, 0]) > 0.45) & (np.arctan2(-q[0, :, 2], q[0, :, 0]) < math.pi - 0.45); fa = ap[1].reshape(39, 96, 4)[:, front[:-1] & front[1:]].reshape(-1, 4)
	o = shape("Doctor_Apron", [((np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1), fa, ap[2]), 0)], [apron]); o.parent = f.rig; m = o.modifiers.new("Thick", "SOLIDIFY"); m.thickness = 0.03
	return f


def stand(fig, turns, lift=(0, 0, 0), feet=None):
	"""a pose written as degrees; the feet stay where they stand"""
	T = {k: np.eye(3) for k in fig.used}; T.update({k: F.turn(*v) for k, v in turns.items() if k in T}); [fig.arm(T, s, *turns[s + "Arm"]) for s in ("Left", "Right") if s + "Arm" in turns]; L, R = fig.ankle("Left"), fig.ankle("Right"); a, b = feet or ((0, 0, 0), (0, 0, 0)); fig.legs(T, lift, (L + np.array(a), R + np.array(b))); fig.pose(T, lift)


def shot_doctor():
	N = LONG["doctor"]; t = lambda s: int(round(s * FPS)); sc = place("cata"); G.night(sc, moon=(0.2, 0.3, 0.9), strength=0.0, sky=(0, 0, 0), glow=(0.0006, 0.0009, 0.0014), clouds=False); sc.view_settings.exposure = 0.9
	G.fog(sc, tuple(P(-62, -71, -822)), tuple(P(-8, -52, -866)), density=0.050, colour=(0.80, 0.78, 0.74), low=8.0, patches=0.6, scale=0.35, wind=(0.10, 0.05, 0), aniso=0.35, floor=0.4)
	e = sc.eevee; e.volumetric_end = 16; e.volumetric_samples = 128; e.use_raytracing = False; e.volumetric_shadow_samples = 16; e.volumetric_light_clamp = 0
	z = under(sc, top=-62 * S); fl = lambda x, zz: z(*P(x, 0, zz).xy); d = doctor(); at = P(-36.0, 0, -843.2); d.place((at.x, at.y, fl(-36.0, -843.2)), -90)
	# somebody lies on the bier, under a sheet
	sh = models("tombs/tombs2.glb", "Shroud_Linen")["Shroud_Linen"]; sh.rotation_euler = (0, 0, 0); bpy.context.view_layer.update(); lo = np.min([sh.matrix_world @ V(c) for c in sh.bound_box], 0); hi = np.max([sh.matrix_world @ V(c) for c in sh.bound_box], 0); print("NOTE shroud", lo, hi)
	size = hi - lo; k = (6.1 * S / size[0], 1.75 * S / size[1], 1.15 * S / size[2]); sh.matrix_world = Matrix.Translation(P(-33.0, -68.15, -843.0)) @ Matrix.Rotation(math.pi / 2, 4, "Z") @ Matrix.Diagonal((*k, 1)) @ Matrix.Translation(-V((lo + hi) / 2 * np.array([1, 1, 0]) + lo * np.array([0, 0, 1]))) @ sh.matrix_world; paint(sh, stuff("Linen", (0.40, 0.36, 0.29), 0.95, 0, 0.6, 7, 0.35))
	work = {"LowerTorso": (-12, 0, 0), "UpperTorso": (-8, 0, 0), "Spine": (-12, 0, 0), "Chest": (-12, 0, 0), "Head": (-6, 0, 0), "HeadBase": (-8, 0, 0), "LeftUpperArm": (46, 0, 8), "RightUpperArm": (40, 0, -8), "LeftLowerArm": (38, 0, 0), "RightLowerArm": (48, 0, 0), "LeftHand": (-14, 0, 0), "RightHand": (-10, 0, 0)}
	for i, s in enumerate((0, 0.45, 0.95, 1.4, 1.75)):
		w = dict(work); g = math.sin(i * 2.1); w["LeftUpperArm"] = (46 + 5 * g, 4 * g, 8); w["RightLowerArm"] = (48 - 9 * g, 6 * math.cos(i * 1.7), 0); w["LeftLowerArm"] = (38 + 8 * math.cos(i * 2.4), 0, 0); w["HeadBase"] = (-8 + 4 * math.sin(i * 1.3), 3 * g, 2 * g); w["Chest"] = (-12 + 1.5 * g, 2 * g, 0); stand(d, w, (0, -0.18, 0.10)); d.key(t(s))
	still = dict(work); still.update({"Chest": (-10, 0, 0), "HeadBase": (-2, 4, 0), "Head": (0, 2, 0)}); stand(d, still, (0, -0.18, 0.10)); d.key(t(1.92)); d.key(t(2.06))
	hears = dict(work); hears.update({"LowerTorso": (-8, 2, 0), "UpperTorso": (-5, 3, 0), "Spine": (-7, 4, 0), "Chest": (-6, 5, 0), "Head": (7, 11, 3), "HeadBase": (8, 15, 5), "LeftUpperArm": (22, 0, 9), "RightUpperArm": (20, 0, -9), "LeftLowerArm": (52, 0, 0), "RightLowerArm": (58, 0, 0), "LeftHand": (-22, 0, 6), "RightHand": (-22, 0, -6)}); face = dict(hears); hears.update({"LowerTorso": (-9, 0, 0), "UpperTorso": (-6, 0, 0), "Spine": (-9, 0, 0), "Chest": (-8, 1, 0), "Head": (9, 3, 6), "HeadBase": (12, 4, 11)}); stand(d, hears, (0, -0.14, 0.05)); d.key(t(2.24)); hears.update({"HeadBase": (13, 5, 14)}); stand(d, hears, (0, -0.14, 0.05)); d.key(t(2.62))
	face.update({"HeadBase": (15, 16, 4), "Head": (12, 13, 2)}); stand(d, face, (0, -0.12, 0.02)); d.key(t(2.80)); face.update({"HeadBase": (16, 17, 13), "Head": (12, 13, 8), "Chest": (-11, 6, 2), "Spine": (-11, 5, 0)}); stand(d, face, (0, -0.15, -0.08)); d.key(N)
	import wood
	log = np.array([P(x, -58.72 + 0.10 * math.sin(x * 0.55), -837.1 + (x + 36.3) * 0.643) for x in np.linspace(-52, -25, 24)]); parts = [(wood.tube(log, 0.098 + 0.006 * np.sin(np.arange(24) * 1.7), 12, 3.0, None, 0.07), 0)]; on = V(log[12] - log[11]).normalized(); up_, out_ = V((0, 0, 1)), on.cross(V((0, 0, 1))).normalized()
	for x0 in (-36.05, -36.55, -37.45, -37.95):  # the cords they are tied with
		c = V(P(x0, -58.72 + 0.10 * math.sin(x0 * 0.55), -837.1 + (x0 + 36.3) * 0.643)); a = np.linspace(0, 6 * math.pi, 60); parts.append((wood.tube([c + (up_ * math.cos(q) + out_ * math.sin(q)) * 0.108 + on * (0.012 * (q / math.pi - 3)) for q in a], np.full(60, 0.0075), 5, 1.0, None, 0), 1))
	shape("Beam", parts, [stuff("BeamWood", (0.085, 0.055, 0.034), 0.9, 0, 0.9, 6, 0.4), stuff("Cord", (0.20, 0.15, 0.09), 0.95, 0, 0.6, 30, 0.5)])
	g = bpy.data.objects["Ground"].data; names = [m.name.split(".")[0] for m in g.materials]
	if "Sand" in names and "Mud" in names:  # splinters of sand high in the wall: black lines in it
		for p in g.polygons:
			if names[p.material_index] == "Sand" and p.center.z > -66 * S and p.center.y < 850 * S and p.center.y > 820 * S: p.material_index = names.index("Mud")
	lamp(sc, P(-34.53, -64.25, -832.6), 90, (1.0, 0.56, 0.23), 0.05, name="Trestle", wavy=0.13); lamp(sc, P(-39.57, -65.25, -836.95), 55, (1.0, 0.54, 0.22), 0.04, name="Side", wavy=0.15); lamp(sc, P(-21, -61, -862), 34, (0.50, 0.66, 1.0), 0.6, name="Way")
	ours = lamp(sc, P(-25.2, -65.2, -855.6), 300, (1.0, 0.70, 0.42), 0.05, "SPOT", P(-35.4, -62.3, -843.2), 26, 0.9, name="Ours")
	for f in range(0, N + 1): u = ease(min(1, max(0, (f / FPS - 2.45) / 0.5))); ours.data.energy = (45 + 420 * u) * (1 + 0.06 * math.sin(f * 0.31) + 0.04 * math.sin(f * 0.77)); ours.data.keyframe_insert("energy", frame=f)
	fly(sc, "Wide", lambda u: (mix(P(-26.6, -67.0, -853.8), P(-28.4, -66.5, -851.0), 0.4 * u + 0.6 * ease(u)), mix(P(-34.6, -65.3, -842.6), P(-34.9, -64.6, -842.8), u)), 29, (0, N), 0.010, 11.0, near=0.02, far=200)
	fly(sc, "Tall", lambda u: (mix(P(-27.4, -67.0, -854.4), P(-29.2, -66.5, -851.6), 0.4 * u + 0.6 * ease(u)), mix(P(-35.0, -64.9, -842.8), P(-35.2, -64.4, -843.0), u)), 38, (0, N), 0.010, 11.0, near=0.02, far=200)
	save(sc, "doctor", N, bloom=0.7)


# ------------------------------------------------------------------ 8. the storm: nine quick ones, a drum for each
def rot(cf):
	"""a turn written in Roblox's axes, for a thing brought in by models()"""
	K = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); return K @ cf @ K.inverted()


def frame4(at, right, back):
	r, b = V(right), V(back); u = b.cross(r); return Matrix(((r.x, u.x, b.x, at[0]), (r.y, u.y, b.y, at[1]), (r.z, u.z, b.z, at[2]), (0, 0, 0, 1)))


def sparks(sc, seeds, colour=(1.0, 0.45, 0.12), power=40.0, name="Sparks", fall=9.8, streak=2.2):
	"""little hot things that fly: seeds = [(frame, place, speed, life in frames, size)], metres; drawn as short streaks"""
	m = bpy.data.materials.new(name); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); e = n.new("ShaderNodeEmission"); e.inputs[0].default_value = (*colour, 1); e.inputs[1].default_value = power; o_ = n.new("ShaderNodeOutputMaterial"); l.new(e.outputs[0], o_.inputs[0])
	bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, radius=1); base = bpy.context.object; base.data.materials.append(m); me = base.data; bpy.data.objects.remove(base); out = []
	for i, (f0, at, v, life, size) in enumerate(seeds):
		o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.visible_shadow = False; o.rotation_mode = "QUATERNION"; at, v = V(at), V(v)
		o.scale = (0, 0, 0); o.keyframe_insert("scale", frame=max(0, f0 - 1))
		for k in range(0, life + 1, 1):
			t = k / FPS; p = at + v * t + V((0, 0, -fall / 2 * t * t)); w = v + V((0, 0, -fall * t)); o.location = p; o.rotation_quaternion = w.to_track_quat("X", "Z"); q = size * (1 - k / life) ** 0.5; o.scale = (q * (1 + min(14, w.length * streak)), q, q) if k < life else (0, 0, 0)
			for c in ("location", "rotation_quaternion", "scale"): o.keyframe_insert(c, frame=f0 + k)
		steps(o); out.append(o)
	return out


def embers(sc, eye, last, near=22.0, each=16, seed=2, wind=(0.30, 0.12, 0.0)):
	"""what flies up out of the fires near us and goes out"""
	r = random.Random(seed); eye = V(eye); m = bpy.data.materials.get("Ember")
	if not m: m = bpy.data.materials.new("Ember"); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); e = n.new("ShaderNodeEmission"); e.inputs[0].default_value = (1.0, 0.34, 0.05, 1); e.inputs[1].default_value = 30.0; o_ = n.new("ShaderNodeOutputMaterial"); l.new(e.outputs[0], o_.inputs[0])
	bpy.ops.mesh.primitive_uv_sphere_add(segments=6, ring_count=4, radius=1); base = bpy.context.object; base.data.materials.append(m); me = base.data; bpy.data.objects.remove(base)
	for fl in [o for o in bpy.data.objects if o.get("flame") and (o.location - eye).length < near]:
		h = fl.scale.z
		for _ in range(each if h > 0.9 else 5):
			life = r.randint(50, 125); f0 = r.randint(-life + 8, last); a, ph, k, sp, size = r.uniform(0, 6.3), r.uniform(0, 6.3), r.uniform(0, 0.30) * h, r.uniform(0.8, 1.7), r.uniform(0.0030, 0.0072); side = V((r.uniform(-0.22, 0.22), r.uniform(-0.22, 0.22), 0)) + V(wind)
			o = bpy.data.objects.new("Ember", me); sc.collection.objects.link(o); o.visible_shadow = False
			if f0 > 0: o.scale = (0, 0, 0); o.keyframe_insert("scale", frame=f0 - 1)
			for f in range(max(0, f0), min(last, f0 + life) + 1, 2):
				t, u = (f - f0) / FPS, (f - f0) / life; o.location = fl.location + V((k * math.cos(a), k * math.sin(a), 0.30 * h + sp * t * (1 - 0.30 * u))) + side * t + V((math.sin(ph + t * 5.2), math.cos(ph * 1.7 + t * 4.1), 0)) * 0.055 * t
				q = size * max(0.0, 1 - u) ** 0.6 * (0.72 + 0.28 * math.sin(ph + t * 24)); o.scale = (q, q, q * 2.0); o.keyframe_insert("location", frame=f); o.keyframe_insert("scale", frame=f)


def shot_market():
	N = LONG["market"]; sc = place("market"); air(sc, (-140, -2, -1500), (140, 80, -1760), (-0.35, 0.80, 0.42), 4.2, 0.016, 5.0, 0.25, 0.7, 0.07, (0.6, 0.2, 0), end=70)
	crowd(sc, [(-3.5, -1556, 180), (5.5, -1562, 186), (-12, -1566, 172), (1.5, -1572, 181), (-20, -1577, 168), (11, -1580, 190), (-7, -1586, 178), (19, -1571, 196)], N, speed=(0.3, 0.6), seed=21)
	fly(sc, "Wide", lambda u: (mix(P(12.0, 4.6, -1524), P(7.0, 4.9, -1541), u), mix(P(-6, 11.5, -1592), P(-3, 10.0, -1592), u), -0.03 + 0.05 * u), 24, (0, N), 0.02, 3.0)
	fly(sc, "Tall", lambda u: (mix(P(9.0, 4.6, -1522), P(4.6, 4.9, -1540), u), mix(P(-1, 14, -1592), P(-1, 12.0, -1592), u), -0.03 + 0.05 * u), 27, (0, N), 0.02, 3.0)
	save(sc, "market", N, bloom=0.7)


def steel(name="Steel"):
	m = bpy.data.materials.get(name)
	if m: return m
	m = stuff(name, (0.62, 0.63, 0.66), 0.30, 1.0, 0.12, 24, 0.55); return m


def shot_sword():
	N = LONG["sword"]; sc = place("gate"); air(sc, (-130, -2, -40), (130, 60, -240), (0.30, 0.80, 0.34), 4.4, 0.022, 4.0, 0.22, 0.7, 0.08, (0.7, 0.2, 0), end=62)
	z = under(sc); eye = P(2.0, 0, -96); eye = V((eye.x, eye.y, z(eye.x, eye.y) + 1.62)); foe = F.Figure("dead_soldier", WORK, scale=1.06, name="Foe"); lo = P(1.0, 0, -102.5)
	base = {"LowerTorso": (-8, 0, 0), "UpperTorso": (-6, 0, 0), "Spine": (-9, 0, 0), "Chest": (-9, 6, 0), "Head": (14, 0, 6), "HeadBase": (16, 0, 9), "LeftArm": (104, 6, 14, 6, 26), "RightArm": (84, 8, 34, 8, 16)}
	def at(k, T, lift=(0, 0, 0), feet=None, back=0.0): foe.place((lo.x, lo.y + back, z(lo.x, lo.y)), 180); stand(foe, T, lift, feet); foe.key(k)
	at(0, base, (0, -0.25, -0.2), ((0, 0, -0.5), (0, 0, 0.6)), 0.35); at(15, {**base, "Chest": (-14, 0, 0)}, (0, -0.3, -0.4), ((0, 0, -0.9), (0, 0, 0.7)), 0.0)
	hit = {"LowerTorso": (22, -16, 9), "UpperTorso": (10, -12, 8), "Spine": (14, -14, 10), "Chest": (16, -20, 10), "Head": (-22, -24, 18), "HeadBase": (-18, -20, 22), "LeftArm": (128, 34, 52, 0, -14), "RightArm": (62, 60, 46, 0, 30)}
	at(19, {k: tuple(0.45 * b + 0.55 * h for b, h in zip(tuple(base[k]) + (0,) * 5, v)) for k, v in hit.items()}, (0.1, -0.3, 0.1), ((0, 0, -0.7), (0, 0, 0.7)), 0.12); at(27, hit, (0.5, -0.7, 1.0), ((0, 0.1, 0.1), (0, 0, 1.5)), 0.46); at(N, {**hit, "LowerTorso": (40, -20, 16), "Chest": (24, -22, 12), "HeadBase": (-28, -22, 26)}, (0.9, -1.35, 1.9), ((0, 0.35, 0.7), (0, 0, 2.1)), 0.80)
	for x, zz, k in ((-3.06, -122.05, 1.0), (23.94, -124.06, 1.2)): lamp(sc, P(x, 7.4, zz), 520 * k, (1.0, 0.46, 0.16), 0.3, name="Behind", wavy=0.12)
	lamp(sc, eye + V((-2.6, -0.8, 1.5)), 130, (0.72, 0.84, 1.0), 0.4, "SPOT", V((lo.x, lo.y, eye.z - 0.1)), 40, 0.9, name="Fill")
	# straw and dust where the edge went through his coat
	r = random.Random(4); hitp = V((lo.x, lo.y + 0.12, z(lo.x, lo.y) + 1.36)); sparks(sc, [(17 + r.randint(0, 2), hitp + V((r.uniform(-0.25, 0.2), r.uniform(-0.1, 0.1), r.uniform(-0.25, 0.25))), V((r.uniform(-3.4, -0.4), r.uniform(-1.2, 0.8), r.uniform(-0.6, 2.2))), r.randint(12, 19), r.uniform(0.0016, 0.0050)) for _ in range(150)], (0.55, 0.46, 0.33), 0.35, "Dust")
	sw, arm = armed()
	# where the hand is, seen from the eye (right, ahead, up; metres) and where the blade points: up on the right, then across and down to the left
	keys = [(0, (0.25, 0.56, -0.17), (-0.05, 0.66, 0.74)), (7, (0.30, 0.52, -0.03), (0.30, 0.30, 0.90)), (12, (0.27, 0.54, 0.05), (0.52, 0.52, 0.68)), (15, (0.17, 0.60, 0.02), (0.36, 0.78, 0.52)), (17, (0.05, 0.64, -0.05), (-0.06, 0.93, 0.34)), (19, (-0.08, 0.62, -0.11), (-0.60, 0.79, 0.10)), (22, (-0.21, 0.55, -0.19), (-0.93, 0.32, -0.16)), (28, (-0.27, 0.50, -0.23), (-0.96, 0.02, -0.24)), (N, (-0.25, 0.50, -0.22), (-0.94, 0.12, -0.26))]
	for form, ln, dy in (("Wide", 24, 0.0), ("Tall", 30, 0.0)):
		fly(sc, form, lambda u: (eye + V((0.03 * math.sin(u * 5), 0.28 * ease(u), -0.05 * math.sin(math.pi * u))), V((lo.x + 0.05, lo.y, z(lo.x, lo.y) + 1.42)) + V((-0.10 * ease(max(0, (u - 0.35) / 0.4)) if u > 0.35 else 0, 0, -0.06 * u)), 0.05 * math.sin(u * 4) - 0.05 * u), ln, (0, N), 0.012, 6.0)
	cam = bpy.data.objects["Wide"]; prev = None
	for k in range(0, N + 1):
		sc.frame_set(k); M = cam.matrix_world; i = max(j for j, q in enumerate(keys) if q[0] <= k) if k < N else len(keys) - 2; a, b = keys[i], keys[min(i + 1, len(keys) - 1)]; u = ease((k - a[0]) / max(1, b[0] - a[0]))
		h, d = V(a[1]).lerp(V(b[1]), u), V(a[2]).lerp(V(b[2]), u).normalized(); w = M @ V((h[0], h[2], -h[1])); dd = (M.to_3x3() @ V((d[0], d[2], -d[1]))).normalized(); fwd = (M.to_3x3() @ V((0, 0, -1)))
		# the blade's edge leads: its flat looks across the way it goes
		side = dd.cross(fwd).normalized(); X, Z_ = side, -dd; Y = Z_.cross(X); R = Matrix((X, Y, Z_)).transposed(); q = R.to_quaternion()  # (the sword is modelled standing on its point)
		if prev and q.dot(prev) < 0: q.negate()
		prev = q.copy(); sw.location = w + dd * 4.05 * S * 0.92; sw.rotation_quaternion = q; sw.scale = (S * 0.92,) * 3; [sw.keyframe_insert(c, frame=k) for c in ("location", "rotation_quaternion", "scale")]
		# the hand sits on the grip, the forearm comes from below on the right
		J = arm.J; hand = J["RightHand"]; elbow = J["RightLowerArm"]; el = M @ V((h[0] * 0.7 + 0.20, h[2] - 0.30, -h[1] + 0.36)); along = (w - el).normalized()
		arm_hold(arm, w + dd * 0.022, along, dd, k)
	sc.frame_set(0); sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.5
	save(sc, "sword", N, bloom=0.7)


def armed():
	"""the veteran's sword and the forearm that holds it"""
	sw = models("veteran_sword/veteran_sword.glb")["VeteranSword"]; paint_sword(sw); sw.rotation_mode = "QUATERNION"
	arm = F.Figure("living_woman", WORK, scale=1.10, name="Arm", bare=[p for p in F.PARTS if p not in ("RightHand", "RightLowerArm")], core="RightLowerArm", wear=dict(RightHand="glove", RightLowerArm="sleeve")); arm.hold("Right", 0.072); arm.rig["wrist"], arm.rig["elbow"], arm.rig["k"] = [float(v) for v in arm.J["RightHand"]], [float(v) for v in arm.J["RightLowerArm"]], arm.scale; return sw, arm


NEAR = [("dead_buried", -36.6, -1840.0, 92, 0.62, (96, 58)), ("dead_knight", -32.0, -1837.3, 90, 0.40, (40, 88))]
def shot_fight():
	"""not of the film: what one sees when one plays, for the game's page"""
	N = 2; sc = place("line"); air(sc, (-150, -4, -1770), (120, 60, -1930), (0.86, 0.12, 0.34), 4.6, 0.020, 4.0, 0.22, 0.7, 0.08, (0.4, 0.4, 0), end=60)
	crowd(sc, [(-25.5, -1838.2, 90), (-24, -1846.5, 91), (-19, -1842.6, 91), (-13, -1837.4, 88), (-11, -1848.5, 93), (-4, -1841.8, 90)], N, speed=(17, 21), run=1.0, seed=33, step=1)
	z = under(sc)
	for who, x, zz, yaw, t, up in NEAR:  # the two in front have a pose of their own
		r = F.Figure(who, WORK, scale=1.08, name="Near_" + who); p = P(x, 0, zz); p.z = z(p.x, p.y); r.place(p, yaw); T, li = r.gait(t, 15.5, run=1.0, seed=0.2, reach=0.9, look=0, nod=-6); G_ = {}; r.arm(G_, "Right", up[0], -4, 26, 8, -14); r.arm(G_, "Left", up[1], 8, 44, 6, -6); T.update(G_); r.pose(T, li); r.key(0); r.key(N)
	eye = P(-45.0, 0, -1836.9); eye = V((eye.x, eye.y, z(eye.x, eye.y) + 1.55)); to = P(-14.0, 0, -1835.6); to = V((to.x, to.y, eye.z + 0.62))
	fly(sc, "Wide", lambda u: (eye, to, 0.02), 24, (0, N), 0.0, 1.0, near=0.02, far=400); fly(sc, "Tall", lambda u: (eye, to, 0.02), 30, (0, N), 0.0, 1.0, near=0.02, far=400)
	sw, arm = armed(); sc.frame_set(0); M = bpy.data.objects["Wide"].matrix_world; k = 0.92; h, d = V((0.350, 0.62, -0.185)), V((-0.24, 0.68, 0.69)).normalized(); w = M @ V((h[0], h[2], -h[1])); dd = (M.to_3x3() @ V((d[0], d[2], -d[1]))).normalized(); fwd = M.to_3x3() @ V((0, 0, -1)); t = 0.85  # so turned, the flat of the blade has the moon in it
	X, Z_ = dd.cross(fwd).normalized(), -dd; Y = Z_.cross(X); X, Y = (X * math.cos(t) + Y * math.sin(t)), (Y * math.cos(t) - X * math.sin(t)); sw.rotation_quaternion = Matrix((X, Y, Z_)).transposed().to_quaternion(); sw.location = w + dd * 4.05 * S * k; sw.scale = (S * k,) * 3
	al = (M.to_3x3() @ V((-0.26, 0.10, -0.24))).normalized(); print("NOTE the wrist gives", round(arm_hold(arm, w + dd * 0.022, al, dd, 0)))  # the forearm comes in from the right, a little from below; the haft stands across it
	mine = bpy.data.collections.new("Mine"); sc.collection.children.link(mine)  # a little light that falls on the hand and the sword alone; the dead stay dark
	for o in (sw, *[o for o in bpy.data.objects if o.name.startswith("Arm") and o.type == "MESH"]): mine.objects.link(o)
	li = lamp(sc, M @ V((-0.55, 0.55, 0.25)), 9, (0.74, 0.85, 1.0), 0.30, name="Fill"); li.light_linking.receiver_collection = mine
	lamp(sc, P(-30, 7.9, -1834), 360, (1.0, 0.45, 0.15), 0.40, name="Bowl", wavy=0.1)  # so great a fire lights the palisade and the earth round it
	embers(sc, eye, N, each=34, seed=5); save(sc, "fight", N, bloom=0.7)


def paint_sword(o):
	"""blade, guard, grip and pommel told apart by where they are along it (z is up the blade, studs)"""
	me = o.data; keep = [m for m in me.materials]; print("NOTE sword materials", [m.name for m in keep if m])
	if any(n.type == "TEX_IMAGE" for m in keep if m and m.use_nodes for n in m.node_tree.nodes):
		# in the game the point has dry earth on it (the sword stood in the ground). In a hand it is clean: the skin of a piece further up the blade
		uv = me.uv_layers[0].data; z = lambda p: p.center.z
		for p in me.polygons:
			if z(p) < 1.15:
				for l in p.loop_indices: uv[l].uv = (uv[l].uv[0] - 0.274, uv[l].uv[1] + 0.308)
		return
	me.materials.clear(); [me.materials.append(m) for m in (steel(), stuff("Grip", (0.07, 0.045, 0.03), 0.6, 0, 0.6, 20, 0.4), stuff("Guard", (0.30, 0.27, 0.22), 0.4, 1.0, 0.3, 12, 0.4))]
	for p in me.polygons: h = p.center.z; p.material_index = 1 if 0.25 < h < 0.95 else 2 if h <= 1.25 else 0


def arm_hold(fig, hand_at, along, haft, frame, most=34):
	"""the closed hand on the haft: its hollow lies along the haft at hand_at, thumb toward the blade; round the haft it is turned so that the forearm comes from where it is wanted, and the wrist gives the rest (never more than 'most' degrees)"""
	J, k = fig.J, S * fig.scale; N = lambda v: np.array([v[0], v[2], -v[1]], float); un = lambda v: v / np.linalg.norm(v); al, h = un(N(along)), un(N(haft)); mid, ax = fig.haft; e = un(J["RightHand"] - J["RightLowerArm"])
	def spin(x, an): c, s = math.cos(an), math.sin(an); K = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
	def between(p, q, share=1.0): c = np.cross(p, q); l = float(np.linalg.norm(c)); return np.eye(3) if l < 1e-7 else spin(c / l, math.atan2(l, float(p @ q)) * share)
	H0 = between(ax, h); H = max((spin(h, a) @ H0 for a in np.linspace(0, 2 * math.pi, 181)), key=lambda m: float((m @ e) @ al)); off = math.degrees(math.acos(max(-1, min(1, float((H @ e) @ al))))); F_ = between(H @ e, al, min(1.0, most / max(off, 1e-6))) @ H
	bones = fig.rig.pose.bones; W_ = F_.T @ H; q = F.quat(W_); bones["RightHand"].rotation_quaternion = q; bones["RightHand"].keyframe_insert("rotation_quaternion", frame=frame)
	K4 = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float); Rb = Matrix((K4 @ F_ @ K4.T).tolist()); at = V((K4 @ (J["RightHand"] + W_ @ mid)).tolist()) * k; fig.rig.rotation_mode = "QUATERNION"; q = Rb.to_quaternion(); last = fig.rig.get("last")
	if last is not None and sum(x * y for x, y in zip(last, q)) < 0: q.negate()
	fig.rig["last"] = list(q); fig.rig.rotation_quaternion = q; fig.rig.location = V(hand_at) - Rb @ at; fig.rig.keyframe_insert("rotation_quaternion", frame=frame); fig.rig.keyframe_insert("location", frame=frame); return off


def clasp(fig, dv, frame, side="Right"):
	"""turns the closed hand (hold) of a whole figure so that the haft in it runs along dv, thumb toward dv, the wrist bent as little as may be; gives back the haft's middle, in the world"""
	rig = fig.rig; b = side + "Hand"; bones, rest = rig.pose.bones, rig.data.bones; bpy.context.view_layer.update(); K = lambda v: V((v[0], -v[2], v[1])); W_ = rig.matrix_world.to_quaternion().to_matrix(); mid, ax = fig.haft; J = fig.J; e = K((J[b] - J[side + "LowerArm"]).tolist()).normalized()
	r0 = rest[b].matrix_local.to_3x3().normalized(); D = bones[side + "LowerArm"].matrix.to_3x3().normalized() @ rest[side + "LowerArm"].matrix_local.to_3x3().normalized().inverted(); L = W_ @ D; a, dv = L @ K(ax.tolist()).normalized(), dv.normalized(); H0 = a.rotation_difference(dv).to_matrix() @ L; want = L @ e
	H = max((Matrix.Rotation(q, 3, dv) @ H0 for q in np.linspace(0, 2 * math.pi, 121)), key=lambda m: (m @ e) @ want); q = (r0.inverted() @ D.inverted() @ W_.inverted() @ H @ r0).to_quaternion()
	if bones[b].rotation_quaternion.dot(q) < 0: q.negate()
	bones[b].rotation_quaternion = q; bones[b].keyframe_insert("rotation_quaternion", frame=frame); bpy.context.view_layer.update(); return (rig.matrix_world @ bones[b].matrix).translation + H @ K(mid.tolist()) * rig.matrix_world.to_scale()[0]


def arm_pose(fig, hand_at, along, haft, frame):
	"""puts the forearm so that the wrist is at hand_at and the forearm runs along 'along'; the knuckles look along the haft"""
	J = fig.J; k = S * fig.scale; rest = V((J["RightHand"] - J["RightLowerArm"]).tolist()).normalized(); K = lambda v: V((v.x, v.z, -v.y))
	a, h = K(along).normalized(), K(haft).normalized(); up0 = V((0, 1, 0)); up0 = (up0 - rest * up0.dot(rest)).normalized(); h2 = (h - a * h.dot(a)).normalized()
	A = Matrix((rest, up0, rest.cross(up0))).transposed(); B = Matrix((a, h2, a.cross(h2))).transposed(); R = B @ A.transposed()
	for b in fig.order: pb = fig.rig.pose.bones[b]; (setattr(pb, "rotation_quaternion", (1, 0, 0, 0)) if "Hand" not in b else None)
	# the whole rig is turned: only the forearm and the hand of it are there
	K4 = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))); Rb = K4 @ R @ K4.transposed(); fig.rig.rotation_mode = "QUATERNION"; w = V((J["RightHand"][0], -J["RightHand"][2], J["RightHand"][1])) * k
	fig.rig.rotation_quaternion = Rb.to_quaternion(); fig.rig.location = V(hand_at) - (Rb @ w) - V(along) * 0.10; fig.rig.keyframe_insert("rotation_quaternion", frame=frame); fig.rig.keyframe_insert("location", frame=frame)


def shot_running():
	N = LONG["running"]; sc = place("line"); air(sc, (-150, -4, -1770), (120, 60, -1930), (0.86, -0.10, 0.36), 4.6, 0.022, 4.0, 0.22, 0.7, 0.08, (0.4, 0.4, 0), end=60)
	crowd(sc, [(-29, -1837.6, 90), (-23, -1843.6, 92), (-19, -1835.6, 90), (-15, -1846.5, 94), (-9, -1836.2, 90), (-7, -1843.2, 92), (-3, -1849, 95), (3, -1835.8, 90), (6, -1844, 92), (12, -1847.6, 94), (17, -1836.4, 90)], N, speed=(17, 21), run=1.0, seed=33, step=1)
	fly(sc, "Wide", lambda u: (mix(P(-46, 3.1, -1838.6), P(-49.5, 3.0, -1838.2), u), mix(P(-20, 6.0, -1838), P(-20, 6.6, -1838), u), 0.03 * math.sin(u * 6)), 24, (0, N), 0.05, 12.0)
	fly(sc, "Tall", lambda u: (mix(P(-46, 3.1, -1838.6), P(-49.5, 3.0, -1838.2), u), mix(P(-20, 6.6, -1838), P(-20, 7.2, -1838), u), 0.03 * math.sin(u * 6)), 32, (0, N), 0.05, 12.0)
	embers(sc, P(-46, 5, -1838), N); sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.35; save(sc, "running", N, bloom=0.7)


def fall_of_the_arm():
	"""Shared/Anim/EngineMotion, the act 'loose': the angle of the beam at every 240th of a second, and when the stone is let go"""
	at, speed, gone, let, out = math.radians(215), 0.0, False, 0.0, []
	for i in range(int(5.4 * 240) + 1):
		out.append(at); speed += (6.5 * math.cos(at) - (1.1 * speed if gone else 0)) / 240; at += speed / 240
		if not gone and at <= math.radians(128): gone = True; speed *= 0.55; let = (i + 1) / 240
	return out, let


def shot_engine():
	N = LONG["engine"]; sc = place("engine"); air(sc, (-190, -4, -1790), (-60, 70, -1960), (0.22, -0.86, 0.40), 3.6, 0.0125, 6.0, 0.35, 0.6, 0.06, (0.4, 0.4, 0), end=70, exposure=0.55)
	wood_, iron, rope, stone_, hide = stuff("Oak", (0.17, 0.105, 0.062), 0.8, 0, 0.7, 3, 0.35), stuff("Band", (0.20, 0.19, 0.18), 0.45, 0.9, 0.4, 8, 0.4), stuff("Hemp", (0.30, 0.235, 0.15), 0.9, 0, 0.6, 12, 0.4), stuff("Rock", (0.27, 0.265, 0.25), 0.9, 0, 0.9, 1.5, 0.45), stuff("Hide", (0.10, 0.066, 0.042), 0.6, 0, 0.5, 5, 0.4)
	g = models("wards/wards.glb", "LongArm_Wood", "LongArm_Iron", "ShortArm_Wood", "ShortArm_Iron", "Counter_Wood", "Counter_Stone", "Counter_Iron", "Sling_Leather", "Sling_Rope", "Shot")
	for n_, o in g.items(): paint(o, dict(Wood=wood_, Iron=iron, Rope=rope, Stone=stone_, Leather=hide, Shot=stone_)[n_.split("_")[-1]]); o.rotation_mode = "QUATERNION"
	B = Matrix.Translation(P(-147.0, 2.0, -1887.0)) @ Matrix.Rotation(math.radians(183.97), 4, "Z") @ Matrix.Scale(S, 4); PV = V((0, 8.6, 0.6)); L, H, HANG, CORD = 11.2, 4.4, 2.55, 4.55; fall, let = fall_of_the_arm(); print("NOTE lets go at", round(let, 2)); way = lambda a: V((0, math.sin(a), math.cos(a))); prev = {}
	T0 = let - 0.30; tip0 = None
	for f in range(0, N + 1):
		t = T0 + f / FPS * 1.05; a = fall[int(t * 240)]; u = way(a); tip = PV + u * L; pin = PV - u * H
		if t < let: p = max(0, min(1, (math.radians(189) - a) / math.radians(61))); c = math.radians(-90 - 140 * p ** 1.6) if a <= math.radians(189) else -math.asin(max(-1, min(1, (PV.y + L * math.sin(a) - 2.15) / CORD)))
		else: q = t - let; c = math.radians(-450) + math.radians(220) * math.exp(-1.7 * q) * math.cos(4.6 * q)
		d = way(c); sway = -math.radians(17) * math.exp(-0.75 * t) * math.sin(3.4 * t); long_ = frame4(PV + u * L / 2, (1, 0, 0), -u); short = frame4(PV - u * H / 2, (-1, 0, 0), u); counter = Matrix.Translation(pin) @ Matrix.Rotation(sway, 4, "X") @ Matrix.Translation((0, -HANG, 0)); sling = frame4(tip, (-1, 0, 0), -d); st = sling @ Matrix.Translation((0, 0.1, -CORD))
		if t >= let:
			if tip0 is None: tip0 = (last.translation.copy(), (last.translation - before.translation) * FPS / 1.05)
			q = t - let; st = Matrix.Translation(tip0[0] + tip0[1] * 0.85 * q + V((0, -22 * q * q, 0))) @ Matrix.Rotation(q * 5, 4, "X")
		if t < let: before, last = (last if f else st), st
		for n_, o in g.items():
			m = {"Long": long_, "Shor": short, "Coun": counter, "Slin": sling, "Shot": st}[n_[:4]]; o.matrix_world = B @ rot(m); qn = o.rotation_quaternion.copy()
			if n_ in prev and qn.dot(prev[n_]) < 0: qn.negate(); o.rotation_quaternion = qn
			prev[n_] = qn; [o.keyframe_insert(k, frame=f) for k in ("location", "rotation_quaternion", "scale")]
	C.burn([(-157.4 + x, 2.0, -1874 + y, h) for x, y, h in ((0, 0, 3.4), (0.9, 0.5, 2.6), (-0.8, 0.4, 2.8), (0.2, -0.8, 2.2))], None, "Camp"); lamp(sc, P(-157.2, 4.2, -1874), 620, (1.0, 0.45, 0.15), 0.35, name="CampFire", wavy=0.14); lamp(sc, P(-128, 9, -1868), 480, (1.0, 0.46, 0.16), 0.3, name="Fires", wavy=0.12)
	jolt = lambda u: 0.10 * math.exp(-max(0, u * N / FPS - 0.38) * 9) * (u * N / FPS > 0.38)
	fly(sc, "Wide", lambda u: (V(P(-139.0, 3.4, -1901.5)) + V((0, 0, jolt(u) * math.sin(u * 60))), mix(P(-147.4, 9.5, -1887), P(-146.6, 15.5, -1888), ease(u)), -0.06 + 0.04 * u), 19, (0, N), 0.02, 8.0)
	fly(sc, "Tall", lambda u: (V(P(-140.5, 3.4, -1903)) + V((0, 0, jolt(u) * math.sin(u * 60))), mix(P(-147.2, 11.5, -1887), P(-146.8, 16.5, -1888), ease(u)), -0.04 + 0.03 * u), 22, (0, N), 0.02, 8.0)
	sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.45; embers(sc, P(-147, 5, -1887), N); save(sc, "engine", N, bloom=0.6)


def bolt(sc, a, b, seed, frames, power=900.0, wide=0.10):
	"""lightning: a broken line from a to b with branches, seen only in these frames"""
	import wood
	r = np.random.default_rng(seed); m = bpy.data.materials.get("Bolt")
	if not m: m = bpy.data.materials.new("Bolt"); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; n.clear(); e = n.new("ShaderNodeEmission"); e.inputs[0].default_value = (0.72, 0.84, 1.0, 1); e.inputs[1].default_value = power; o_ = n.new("ShaderNodeOutputMaterial"); l.new(e.outputs[0], o_.inputs[0])
	def line(p, q, rough, times):  # it leaps aside, never back: a line that turned round on itself would look like string
		pts = np.array([p, q], float); on = (pts[1] - pts[0]) / np.linalg.norm(pts[1] - pts[0])
		for i in range(times):
			x, y = pts[:-1], pts[1:]; d = np.linalg.norm(y - x, axis=1)[:, None]; j = r.normal(0, 1, x.shape) * rough * d * (1.25 if i > 3 else 1.0); j -= on * (j @ on)[:, None] * 0.85; new = np.empty((len(pts) * 2 - 1, 3)); new[0::2] = pts; new[1::2] = (x + y) / 2 + j; pts = new
		return pts
	main = line(a, b, 0.075, 8); parts = [(wood.tube(main, wide * (1 - 0.45 * np.linspace(0, 1, len(main))) * r.uniform(0.75, 1.25, len(main)), 5, 0, None, 0), 0)]; whole = float(np.linalg.norm(main[-1] - main[0]))
	def branch(p, on, long, w0, deep, aside):  # out to one side and down, thinner and thinner, and once more from its middle
		on = on / np.linalg.norm(on); s = np.array([aside, r.normal(0, 0.25), 0.0]); s -= on * (s @ on); s /= np.linalg.norm(s); an = r.uniform(0.35, 0.85); d = on * math.cos(an) + s * math.sin(an); d[2] = min(d[2], -0.15); w = line(p, p + d * long, 0.085, 7 if deep else 5); parts.append((wood.tube(w, np.linspace(w0, w0 * 0.10, len(w)), 4, 0, None, 0), 0))
		for _ in range(deep): i = r.integers(int(len(w) * 0.25), int(len(w) * 0.7)); branch(w[i], w[min(len(w) - 1, i + 14)] - w[i], long * r.uniform(0.25, 0.5), w0 * 0.42, 0, aside * (1 if r.random() < 0.7 else -1))
	for n in range(9): i = r.integers(int(len(main) * 0.12), int(len(main) * 0.90)); branch(main[i], main[min(len(main) - 1, i + 26)] - main[max(0, i - 10)], whole * r.uniform(0.07, 0.24) * (1.15 - i / len(main) * 0.6), wide * r.uniform(0.26, 0.46), 2, 1 if n % 2 else -1)
	o = shape("Bolt", parts, [m]); o.visible_shadow = False; o.hide_render = True; o.keyframe_insert("hide_render", frame=0)
	for f0, f1 in frames: o.hide_render = False; o.keyframe_insert("hide_render", frame=f0); o.hide_render = True; o.keyframe_insert("hide_render", frame=f1)
	return o


def crows(sc, spots, last, seed=5):
	"""black birds that fly up: spots = [(place, speed vector)], metres"""
	b = models("opening/opening.glb", "Bird_Body", "Bird_Wing"); black = stuff("Crow", (0.012, 0.012, 0.014), 0.6, 0, 0.2, 10); [paint(o, black) for o in b.values()]; r = random.Random(seed); body, wing = b["Bird_Body"], b["Bird_Wing"]
	# the wing of a crow: a bent front edge, five long feathers spread at the tip; the game's own wing is for far away
	edge = [(0.0, 0.30), (0.22, 0.40), (0.50, 0.50), (0.74, 0.47), (1.02, 0.36), (1.34, 0.18), (1.62, -0.06), (1.40, 0.00), (1.60, -0.24), (1.36, -0.12), (1.50, -0.38), (1.26, -0.22), (1.33, -0.48), (1.12, -0.29), (1.12, -0.54), (0.95, -0.36), (0.72, -0.44), (0.45, -0.40), (0.22, -0.46), (0.0, -0.40)]
	me = bpy.data.meshes.new("CrowWing"); bend = lambda x: 0.10 * math.sin(min(1, x / 0.75) * math.pi / 2) - 0.16 * max(0, x - 0.7) ** 1.5; me.from_pydata([(x, y, bend(x)) for x, y in edge], [], [tuple(range(len(edge)))]); me.materials.append(black); wing.data = me
	fan = bpy.data.meshes.new("CrowTail"); fan.from_pydata([(-0.07, -0.70, 0.02), (0.07, -0.70, 0.02), (0.30, -1.36, 0.0), (0.21, -1.42, 0.0), (0.16, -1.50, 0.0), (0.05, -1.50, 0.0), (-0.05, -1.50, 0.0), (-0.16, -1.50, 0.0), (-0.21, -1.42, 0.0), (-0.30, -1.36, 0.0)], [], [tuple(range(10))]); fan.materials.append(black)
	for (at, v) in spots:
		o = bpy.data.objects.new("Crow", body.data); sc.collection.objects.link(o); at, v = V(at), V(v); k = 0.30 * r.uniform(0.85, 1.2); o.scale = (k,) * 3; o.rotation_mode = "QUATERNION"; ph = r.uniform(0, 6); beat = r.uniform(0.55, 0.75); wob = r.uniform(0, 6)
		for f in range(0, last + 1, 2): t = f / FPS; o.location = at + v * t + V((0.4 * math.sin(t * 5 + wob), 0, 0.25 * math.sin(t * 9 + ph))); o.rotation_quaternion = (-v).to_track_quat("-Y", "Z"); o.keyframe_insert("location", frame=f); o.keyframe_insert("rotation_quaternion", frame=f)
		tail = bpy.data.objects.new("Tail", fan); sc.collection.objects.link(tail); tail.parent = o
		for side in (1, -1): w = bpy.data.objects.new("Wing", wing.data); sc.collection.objects.link(w); w.parent = o; w.location = (0.12 * side, 0, 0.08); w.scale = (side, 1, 1); driver(w, "rotation_euler", f"{side}*(-0.15+0.95*sin(frame*{beat:.3f}+{ph:.2f}))", 1)
	for o in b.values(): bpy.data.objects.remove(o)


def shot_tower():
	N = LONG["tower"]; sc = place("keep"); air(sc, (-160, -4, -2020), (160, 150, -2290), (0.25, 0.70, 0.55), 1.6, 0.010, 14.0, 0.40, 0.6, 0.03, (0.8, 0.3, 0), end=110)
	flash = lambda f: max([0.0] + [p * math.exp(-(f - a) / d) for a, p, d in ((3, 1.0, 3.0), (8, 0.55, 2.0), (12, 1.25, 8.0), (30, 0.9, 5.0)) if f >= a])
	w = sc.world.node_tree.nodes["Background"].inputs[1]; back = lamp(sc, P(60, 190, -2330), 1.0, (0.70, 0.82, 1.0), 6.0, "SPOT", P(0, 40, -2150), 80, 0.6, name="Flash"); side = bpy.data.lights.new("Sheet", "SUN"); side.color = (0.70, 0.82, 1.0); side.angle = 0.03; so = bpy.data.objects.new("Sheet", side); sc.collection.objects.link(so); so.rotation_euler = V((0.55, 0.62, 0.42)).to_track_quat("Z", "Y").to_euler()
	for f in range(0, N + 1): k = flash(f); w.default_value = 1.0 + 3.2 * k; w.keyframe_insert("default_value", frame=f); back.data.energy = 5.5e5 * k + 1; back.data.keyframe_insert("energy", frame=f); side.energy = 5.0 * k; side.keyframe_insert("energy", frame=f)
	bolt(sc, P(110, 620, -2420), P(62, 60, -2330), 3, ((3, 6), (8, 10)), wide=0.20); bolt(sc, P(-110, 620, -2430), P(-66, 60, -2330), 8, ((12, 17), (19, 21)), wide=0.24); bolt(sc, P(30, 620, -2430), P(76, 60, -2330), 12, ((30, 34),), wide=0.19)
	r = random.Random(3); crows(sc, [(P(r.uniform(-34, 34), r.uniform(50, 84), r.uniform(-2150, -2120)), V((r.uniform(-6, 6), r.uniform(-9, -3), r.uniform(2, 7)))) for _ in range(26)], N)
	fly(sc, "Wide", lambda u: (mix(P(-3, 21, -2058), P(1, 20.5, -2067), u), mix(P(0, 47, -2150), P(0, 51, -2150), u), 0.02 - 0.04 * u), 22, (0, N), 0.02, 7.0)
	fly(sc, "Tall", lambda u: (mix(P(-2, 20, -2052), P(1, 19.5, -2061), u), mix(P(0, 56, -2150), P(0, 60, -2150), u), 0.02 - 0.04 * u), 24, (0, N), 0.02, 7.0)
	save(sc, "tower", N, bloom=0.7)


def rounder(o, level=2, hold=0.8):
	"""a turned thing (a bell) made truly round for a near look: the corners round its middle go, the rings of its shape stay"""
	import bmesh
	me = o.data; bm = bmesh.new(); bm.from_mesh(me); co = np.array([v.co for v in bm.verts]); mid = (co.min(0) + co.max(0)) / 2; size = float((co.max(0) - co.min(0)).max())
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4 * size); bmesh.ops.join_triangles(bm, faces=bm.faces, cmp_seam=False, cmp_sharp=False, cmp_uvs=False, cmp_vcols=False, cmp_materials=False, angle_face_threshold=math.radians(40), angle_shape_threshold=math.radians(50))
	lay = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge"); far = lambda v: math.hypot(v.co.x - mid[0], v.co.y - mid[1]); rings = 0
	for e in bm.edges:
		a, b = e.verts
		if abs(a.co.z - b.co.z) < 2e-3 * size and abs(far(a) - far(b)) < 4e-3 * size: e[lay] = hold; rings += 1
	quads = sum(len(x.verts) == 4 for x in bm.faces); print("NOTE rounder", o.name, len(bm.verts), "points", len(bm.faces), "faces", quads, "of four,", rings, "ring edges", flush=True)
	bm.to_mesh(me); bm.free()
	if "custom_normal" in me.attributes: me.attributes.remove(me.attributes["custom_normal"])
	me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38)); m = o.modifiers.new("Round", "SUBSURF"); m.levels = m.render_levels = level


def shot_bell():
	N = LONG["bell"]; sc = place("bell"); G.night(sc, moon=(0.2, 0.3, 0.9), strength=0.0, sky=(0, 0, 0), glow=(0.0006, 0.0009, 0.0014), clouds=False); sc.view_settings.exposure = 0.9
	G.fog(sc, tuple(P(-100, -71, -795)), tuple(P(-45, -52, -845)), density=0.055, colour=(0.80, 0.78, 0.74), low=8.0, patches=0.6, scale=0.4, wind=(0.15, 0.05, 0), aniso=0.4, floor=0.4)
	e = sc.eevee; e.volumetric_end = 16; e.volumetric_samples = 128; e.use_raytracing = False; e.volumetric_light_clamp = 0
	b = models("vault/vault.glb", "Bell_Bronze", "BellClapper_Iron", "BellHang_Iron", "BellRope_Rope"); bronze = stuff("Bronze", (0.52, 0.33, 0.14), 0.34, 1.0, 0.25, 5, 0.28); iron = stuff("Band", (0.20, 0.19, 0.18), 0.45, 0.9, 0.4, 8, 0.4)
	root = bpy.data.objects.new("Swing", None); sc.collection.objects.link(root); root.location = P(-68.8, -63.0, -819.0); root.scale = (S * 1.35,) * 3; root.rotation_euler = (0, 0, math.radians(20))
	hang2 = bpy.data.objects.new("Clap", None); sc.collection.objects.link(hang2); hang2.parent = root
	for n_, o in b.items():
		if n_ == "BellRope_Rope": bpy.data.objects.remove(o); continue
		paint(o, bronze if "Bronze" in n_ else iron); o.parent = hang2 if "Clapper" in n_ else root; o.matrix_parent_inverse = Matrix.Identity(4)
		if "Bronze" in n_: rounder(o)
	for f in range(0, N + 1): t = f / FPS; root.rotation_euler = (math.radians(52) * math.cos(t * 8.2 + 0.25), 0, math.radians(20)); hang2.rotation_euler = (math.radians(-15) * math.cos(t * 8.2 - 0.55), 0, 0); root.keyframe_insert("rotation_euler", frame=f); hang2.keyframe_insert("rotation_euler", frame=f)
	c = P(-68.8, -63.8, -819.0); lamp(sc, c + V((-0.10, 1.25, -0.16)), 105, (1.0, 0.56, 0.23), 0.06, name="Candle", wavy=0.12); lamp(sc, c + V((-1.5, -1.0, 0.5)), 26, (0.55, 0.70, 1.0), 0.3, name="Cold"); lamp(sc, c + V((1.3, -1.6, -0.3)), 26, (1.0, 0.66, 0.36), 0.2, name="Ours")
	r = random.Random(8); sparks(sc, [(r.randint(0, 12), c + V((r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6), r.uniform(0.35, 0.6))), V((r.uniform(-0.35, 0.35), r.uniform(-0.35, 0.35), r.uniform(-0.45, 0.05))), 26, r.uniform(0.0010, 0.0028)) for _ in range(130)], (0.70, 0.50, 0.30), 0.30, "Dust", 0.7, 0.8)
	fly(sc, "Wide", lambda u: (c + V((0.30 - 0.12 * u, -1.55 + 0.10 * u, -0.38)), c + V((0.0, 0, -0.02)), 0.05 - 0.05 * u), 33, (0, N), 0.012, 2.0, dof=1.5, fstop=2.0, near=0.02, far=200)
	fly(sc, "Tall", lambda u: (c + V((0.30 - 0.12 * u, -1.60 + 0.10 * u, -0.38)), c + V((0.0, 0, -0.02)), 0.05 - 0.05 * u), 36, (0, N), 0.012, 2.0, dof=1.55, fstop=2.0, near=0.02, far=200)
	sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.4; save(sc, "bell", N, bloom=0.7)


def shot_wood():
	"""a trunk goes by, and he stands where nobody stood"""
	import wood
	N = LONG["wood"]; sc = G.fresh(samples=24, fps=FPS); O = V((-16.8, 361.0, 0)); z = wood.height; at = lambda x, y: O + V((x, y, z(O.x + x, O.y + y)))
	wood.grow(sc, WORK, (O.x, O.y + 9), 44, clear=[(at(-1.4, -2).xy, at(1.2, 12).xy, 1.35)], more=165)
	air2(sc, O); h = huntsman(); p = at(0.05, 4.0); h.place(p, 180)
	T = {"LowerTorso": (-7, 0, 0), "Spine": (-10, 0, 0), "Chest": (-8, 0, 0), "Head": (12, 0, -10), "HeadBase": (8, 0, -13), "LeftUpperArm": (10, 0, 12), "RightUpperArm": (14, 0, -12), "LeftLowerArm": (22, 0, 0), "RightLowerArm": (26, 0, 0), "LeftHand": (-6, 0, 0), "RightHand": (-6, 0, 0)}
	stand(h, T, (0, -0.35, -0.15)); h.key(0); [setattr(e_, "scale", (1.2,) * 3) for e_ in h.eye]; f1 = face_of(h)
	V_, F_, U_ = wood.pine(77, 15.0, 0.21, 0); tr = bpy.data.objects.new("Near", wood.mesh("Near", V_, [F_], U_, [bpy.data.materials.get("PineBark") or wood.bark()])); sc.collection.objects.link(tr); tr.location = at(0.02, 0.62)
	# before the trunk has gone by there is nobody
	cross = None; eye = lambda u: at(-1.05 + 2.1 * u, -0.75) + V((0, 0, 1.62)); to = V((f1.x, f1.y, f1.z - 0.45))
	for f in range(0, N + 1): e_ = eye(f / N); k = (tr.location.y - e_.y) / (to.y - e_.y); cross = f if cross is None and e_.x + (to.x - e_.x) * k >= tr.location.x else cross
	print("NOTE the trunk covers him at", cross)
	for o in [h.mesh] + h.eye + [c for c in h.rig.children if c not in h.eye and c != h.mesh]:
		for q, hid in ((0, True), (cross, False)): o.hide_render = hid; o.keyframe_insert("hide_render", frame=q)
	lamp(sc, at(2.6, 15.5) + V((0, 0, 14.0)), 9000.0, (0.62, 0.78, 1.0), 0.6, "SPOT", at(0.2, 7.0), 26, 0.9, name="Behind"); li = lamp(sc, at(0.6, -0.9) + V((0, 0, 1.2)), 46, (1.0, 0.60, 0.28), 0.05, name="Lantern", wavy=0.10)
	fly(sc, "Wide", lambda u: (eye(u), to + V((0, 0, 0.1)), 0.02 - 0.04 * u), 27, (0, N), 0.012, 4.0); fly(sc, "Tall", lambda u: (eye(u), to + V((0, 0, 0.25)), 0.02 - 0.04 * u), 34, (0, N), 0.012, 4.0)
	sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.5; save(sc, "wood", N, bloom=0.55, dark=0.72)


def air2(sc, O):
	"""the air of the King's Wood"""
	G.night(sc, moon=(0.30, 0.80, 0.40), strength=3.4, sky=(0.006, 0.010, 0.020), glow=(0.020, 0.032, 0.055), soft=0.8); sc.view_settings.exposure = 0.8
	G.fog(sc, (O.x - 42, O.y - 8, -1.2), (O.x + 42, O.y + 50, 13), density=0.046, colour=(0.60, 0.72, 0.92), low=5.0, patches=0.55, scale=0.13, wind=(0.5, 0.1, 0), aniso=0.55, floor=0.30)
	e = sc.eevee; e.volumetric_end = 48; e.volumetric_samples = 96; e.use_raytracing = False; e.use_volumetric_shadows = True; e.volumetric_shadow_samples = 12; e.volumetric_light_clamp = 0


def indoors(sc, a, b, density=0.03, exposure=0.9, end=30, moon=(0.2, 0.3, 0.9), strength=0.0, scale=0.25, aniso=0.4):
	G.night(sc, moon=moon, strength=strength, sky=(0.002, 0.003, 0.006), glow=(0.004, 0.006, 0.010), clouds=False); sc.view_settings.exposure = exposure
	G.fog(sc, tuple(P(*a)), tuple(P(*b)), density=density, colour=(0.80, 0.80, 0.80), low=12.0, patches=0.5, scale=scale, wind=(0.10, 0.15, 0), aniso=aniso, floor=0.4)
	e = sc.eevee; e.volumetric_end = end; e.volumetric_samples = 128; e.use_raytracing = False; e.use_volumetric_shadows = True; e.volumetric_shadow_samples = 16; e.volumetric_light_clamp = 0


def wax(at, foot, top, r, seed=1):
	"""a thick candle of old wax (candle.py). at, foot, top, r in studs"""
	import candle
	return candle.wax(P(at[0], foot, at[1]), top - foot, r, S, seed)


def turned(*boxes, level=2, hold=0.75):
	"""cups, jugs and candles near the lens, made truly round: taken out of the castle's heaps (boxes in studs: x0, y0, z0, x1, y1, z1; whole pieces only) and smoothed, the rings of their shape kept"""
	import bmesh
	B = [(np.array([b[0], -b[5], b[1]]) * S, np.array([b[3], -b[2], b[4]]) * S) for b in boxes]
	for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Castle_") and o.name.split("_")[1] in ("smooth", "iron", "stone", "metal", "clay", "plain", "oak", "wax")]:
		me = o.data; n = len(me.vertices); v = np.empty(n * 3); me.vertices.foreach_get("co", v); v = v.reshape(-1, 3); m = np.array(o.matrix_world); v = v @ m[:3, :3].T + m[:3, 3]; near = np.zeros(n, bool)
		for lo, hi in B: near |= ((v > lo) & (v < hi)).all(1)
		if not near.any(): continue
		bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); seen = set(); take = []; waxen = False
		for i in np.nonzero(near)[0].tolist():
			if i in seen: continue
			stack, isle = [bm.verts[i]], []; seen.add(i)
			while stack:
				x = stack.pop(); isle.append(x)
				for ed in x.link_edges:
					y = ed.other_vert(x)
					if y.index not in seen: seen.add(y.index); stack.append(y)
			if all(near[x.index] for x in isle):
				take += isle; c = np.array([(o.matrix_world @ x.co)[:] for x in isle]) / S; lo, hi = c.min(0), c.max(0)
				if o.name.startswith("Castle_smooth") and hi[2] - lo[2] > 0.8: wax(((lo[0] + hi[0]) / 2 + 0.012, -(lo[1] + hi[1]) / 2), lo[2], hi[2] + 0.02, 0.198, len(take)); waxen = True
		if not take: bm.free(); continue
		if waxen: bmesh.ops.delete(bm, geom=take, context="VERTS"); bm.to_mesh(me); bm.free(); continue  # the candles are made new
		idx = {x.index for x in take}; new = o.copy(); new.data = me.copy(); new.name = "Turned_" + o.name.split("_")[1]; bpy.context.scene.collection.objects.link(new)
		bmesh.ops.delete(bm, geom=take, context="VERTS"); bm.to_mesh(me); bm.free()
		bm = bmesh.new(); bm.from_mesh(new.data); bmesh.ops.delete(bm, geom=[x for x in bm.verts if x.index not in idx], context="VERTS"); size = 0.3
		bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-4 * size); bmesh.ops.join_triangles(bm, faces=bm.faces, cmp_seam=False, cmp_sharp=False, cmp_uvs=False, cmp_vcols=False, cmp_materials=False, angle_face_threshold=math.radians(40), angle_shape_threshold=math.radians(50))
		lay = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge"); bm.verts.ensure_lookup_table(); done = set(); rings = 0; pieces = 0
		for s0 in bm.verts:
			if s0.index in done: continue
			stack, isle = [s0], []; done.add(s0.index)
			while stack:
				x = stack.pop(); isle.append(x)
				for ed in x.link_edges:
					y = ed.other_vert(x)
					if y.index not in done: done.add(y.index); stack.append(y)
			c = np.array([x.co[:] for x in isle]); mid = np.median(c, 0); far = lambda x: math.hypot(x.co.x - mid[0], x.co.y - mid[1]); w = max(1e-6, float((c.max(0) - c.min(0)).max())); pieces += 1
			for ed in {ed for x in isle for ed in x.link_edges}:
				a, b = ed.verts
				if abs(a.co.z - b.co.z) < 0.004 * w and abs(far(a) - far(b)) < 0.012 * w: ed[lay] = hold; rings += 1
		k = len(bm.faces); bm.to_mesh(new.data); bm.free(); at = new.data.attributes.get("custom_normal")
		if at: new.data.attributes.remove(at)
		new.data.shade_smooth(); q = new.modifiers.new("round", "SUBSURF"); q.levels = q.render_levels = level; print("NOTE turned", new.name, pieces, "pieces", k, "faces,", rings, "ring edges", flush=True)


def smooth_iron():
	"""the iron of the castle is old and pitted; what stands on the King's table is not"""
	for n in bpy.data.materials["Iron"].node_tree.nodes:
		if n.type == "NORMAL_MAP": n.inputs["Strength"].default_value = 0.16


def shot_hall():
	"""the doors of the great hall are thrown open"""
	N = LONG["hall"]; sc = place("doors"); indoors(sc, (-31, 19.5, -2140), (31, 58, -2214), 0.032, 1.0, 34); turned((-3.6, 23.4, -2195, 3.6, 27.2, -2164))
	smooth_iron(); c = C.Castle(os.path.join(WORK, "castle"), os.path.join(WORK, "mesh")); c.paint.made = {m.name.lower(): m for m in bpy.data.materials}
	for side in (-1, 1):
		made = c.build((0, 28, -2162), far=60, small=0, keep=lambda r: door(r) & (np.sign(r[:, 0] + 1e-6) == side) & (r[:, 2] < -2160.4) & (np.abs(r[:, 12]) < 9), name="Leaf%d" % side); hinge = bpy.data.objects.new("Hinge", None); sc.collection.objects.link(hinge); hinge.location = P(5.3 * side, 28, -2162)
		for o in made.values(): o.parent = hinge; o.matrix_parent_inverse = Matrix.Translation(-V(hinge.location))
		for f in range(0, N + 1): t = f / FPS; u = min(1, (t + 0.03) / 0.30); a = 96 * (1 - (1 - u) ** 2.4) - 7 * math.exp(-max(0, t - 0.27) * 9) * math.sin(max(0, t - 0.27) * 34); hinge.rotation_euler = (0, 0, math.radians(a) * side); hinge.keyframe_insert("rotation_euler", frame=f)
	# the cold night outside, and somebody in it
	lamp(sc, P(5, 52, -2104), 52000, (0.60, 0.76, 1.0), 1.2, "SPOT", P(0, 24, -2168), 46, 0.5, name="Night"); lamp(sc, P(-2, 30, -2126), 5200, (0.60, 0.76, 1.0), 1.5, name="Glow")
	for side in (-1, 1):  # the two baskets by the doors burn high: with the small flame of the game they were lost in the cold mist and it hung in the air
		C.burn([(side * 9.0 + x, 23.75, -2170.5 + z, h) for x, z, h in ((0.0, 0.0, 3.6), (-0.75, 0.35, 2.7), (0.8, 0.2, 2.9), (0.35, -0.7, 2.4), (-0.45, -0.55, 2.2))], None, "Basket%d" % side); lamp(sc, P(side * 9.0, 25.1, -2170.5), 95, (1.0, 0.47, 0.16), 0.16, name="Basket", wavy=0.13)
	crowd(sc, [(0.4, -2159.6, 0), (-3.0, -2156.6, 3), (3.5, -2155.4, -4), (-1.0, -2151, 1), (2.0, -2148.6, -1), (-4.4, -2150, 5), (4.9, -2149, -6), (0.4, -2144, 0)], N, speed=(7, 10), seed=41, ground=lambda x, y: 20.6 * S)
	fly(sc, "Wide", lambda u: (mix(P(0.5, 26.0, -2199), P(0.3, 25.7, -2190), 0.5 * u + 0.5 * ease(u)), mix(P(0, 27.6, -2162), P(0, 27.0, -2162), u), 0.015 * math.sin(u * 5)), 22, (0, N), 0.02, 9.0, near=0.02)
	fly(sc, "Tall", lambda u: (mix(P(0.5, 26.0, -2200), P(0.3, 25.7, -2191), 0.5 * u + 0.5 * ease(u)), mix(P(0, 28.6, -2162), P(0, 28.0, -2162), u), 0.015 * math.sin(u * 5)), 27, (0, N), 0.02, 9.0, near=0.02)
	save(sc, "hall", N, bloom=0.8)


def shot_rush():
	"""out of the dark, at our face"""
	N = LONG["rush"]; sc = place("cata"); G.night(sc, moon=(0.2, 0.3, 0.9), strength=0.0, sky=(0, 0, 0), glow=(0.0006, 0.0009, 0.0014), clouds=False); sc.view_settings.exposure = 0.9
	G.fog(sc, tuple(P(-45, -71, -825)), tuple(P(30, -52, -875)), density=0.050, colour=(0.80, 0.80, 0.82), low=8.0, patches=0.6, scale=0.35, wind=(0.10, 0.05, 0), aniso=0.35, floor=0.4)
	e = sc.eevee; e.volumetric_end = 20; e.volumetric_samples = 96; e.use_raytracing = False; e.volumetric_light_clamp = 0
	z = under(sc, top=-62 * S); eye = V((*P(-27.6, 0, -847.2).xy, 0)); eye.z = z(eye.x, eye.y) + 1.60; to = P(-8.0, -65.5, -851.6); d2 = V((to.x - eye.x, to.y - eye.y, 0)).normalized(); yaw = math.degrees(math.atan2(d2.x, -d2.y)); r = F.Figure("dead_buried", WORK, scale=1.10, name="Rusher"); far, near = 7.0, 0.62
	for f in range(0, N + 1):
		u = f / N; k = far + (near - far) * (0.80 * u + 0.20 * u * u); p = eye + d2 * k; p.z = z(p.x, p.y); r.place(p, yaw); T, li = r.gait(0.35 + f / FPS, 15.5, run=1.0, seed=0.2, reach=1.0, look=0, nod=-4); T["Chest"] = T["Chest"] @ F.turn(4, 0, 0); w = ease(min(1, max(0, (f - 13) / 17))); G_ = {}
		T["HeadBase"] = F.turn(-6 + 19 * w, 0, 10 * math.sin(f * 0.25)); T["Head"] = np.asarray(T.get("Head", np.eye(3))) @ F.turn(9 * w, 0, 0)  # he lifts his face to us as he comes
		r.arm(G_, "Right", 112, -6, 24, 10, -20); r.arm(G_, "Left", 84, 6, 40, 8, -8)
		for b, m in G_.items(): a_, _, c_ = np.linalg.svd((1 - w) * T[b] + w * m); T[b] = a_ @ c_
		r.pose(T, li); r.key(f)
	for form, ln in (("Wide", 26), ("Tall", 34)):
		cam = fly(sc, form, lambda u: (eye - d2 * 0.25 * ease(u) + V((0, 0, 0.02 * math.sin(u * 20))), eye + d2 * 4 + V((0, 0, -0.10 - (0.80 if form == "Wide" else 0.30) * ease(min(1, max(0, (u - 0.55) / 0.40))))), 0.05 * u), ln, (0, N), 0.03, 5.0, near=0.01, far=200); li = lamp(sc, (0.30, -0.30, -0.10), 34, (1.0, 0.72, 0.48), 0.05, name="Lantern_" + form); li.parent = cam
		for f in range(0, N + 1): li.data.energy = 34 * (1 - 0.55 * (f / N)) * (1 + 0.12 * math.sin(f * 1.3)); li.data.keyframe_insert("energy", frame=f)
	only(sc, {"Wide": ["Lantern_Wide"], "Tall": ["Lantern_Tall"]}); lamp(sc, P(-2, -61, -853), 160, (0.55, 0.70, 1.0), 0.4, name="Behind")
	sc.render.use_motion_blur = True; sc.render.motion_blur_shutter = 0.5; save(sc, "rush", N, bloom=0.6, dark=0.75)


# ------------------------------------------------------------------ 9. the King
def king(name="King"):
	"""the Fallen King: his crown, long grey hair, fur on the shoulders, a cloak to the floor, two dim eyes"""
	import wood
	f = F.Figure("dead_knight", WORK, scale=1.24, name=name, bare=("Head",), wrist=1.22, wear=dict(UpperTorso="dark", LowerTorso="dark", LeftHand="leather", RightHand="leather", LeftLowerArm="iron", RightLowerArm="iron", LeftUpperArm="dark", RightUpperArm="dark", LeftUpperLeg="dark", RightUpperLeg="dark", LeftLowerLeg="iron", RightLowerLeg="iron", LeftFoot="iron", RightFoot="iron"))
	h = models("heads/heads.glb", "Head_old__Hair", "Head_old__Skin", "Head_old__Teeth"); hair, skin = stuff("Hair", (0.26, 0.245, 0.225), 0.7, 0, 0.8, 26, 0.35), stuff("KingSkin", (0.20, 0.165, 0.135), 0.6, 0, 0.7, 7, 0.4)
	for n_, o in h.items(): paint(o, hair if "Hair" in n_ else skin); hang(o, f, "HeadBase", (0, 0.44, -0.02), (0, 0, 0), 1.0, facing=0)
	gold = stuff("Gold", (0.62, 0.42, 0.14), 0.32, 1.0, 0.25, 7, 0.30); gem = stuff("Gem", (0.16, 0.012, 0.012), 0.08, 0, 0.0, 4, 0.8); c = models("arms/arms.glb", "Crown_Band", "Crown_Gems", "Crown_Sapphires")
	for n_, o in c.items(): paint(o, gold if "Band" in n_ else gem); hang(o, f, "HeadBase", (0, 0.42, 0.0), (-3, 0, 0), 1.0, facing=0)
	f.eyes((0.125, 0.52, -0.50), 0.017, (1.0, 0.30, 0.07), 3.6)
	J = f.J; ch = J["Chest"]; fur = stuff("Fur", (0.30, 0.285, 0.26), 0.98, 0, 1.0, 34, 0.35); wool = stuff("Royal", (0.030, 0.020, 0.024), 0.95, 0, 0.7, 5, 0.35); [setattr(m, "use_backface_culling", False) for m in (fur, wool)]
	a = folds([(2.10, 0.34), (2.02, 0.44), (1.92, 0.66), (1.76, 0.98), (1.52, 1.18), (1.20, 1.26), (0.98, 1.24)], 13, 0.05, 6, ragged=0.03, flat=0.74); hang(shape("King_Fur", [((a[0] - np.array([0, ch[1], -0.02]), a[1], a[2]), 0)], [fur]), f, "Chest", (0, 0, 0), raw=True)
	# the cloak: open in front, to the floor behind; two shapes to sway between
	ck = folds([(1.50, 0.98), (0.9, 1.10), (0.0, 1.24), (-1.2, 1.42), (-2.4, 1.66), (-3.12, 1.92)], 8, 0.11, 15, ragged=0.05, flat=0.86); v = ck[0]; q = v.reshape(40, 97, 3); an = np.arctan2(q[0, :, 2], q[0, :, 0]); back = (np.sin(an) > -0.42); fa = ck[1].reshape(39, 96, 4)[:, back[:-1] & back[1:]].reshape(-1, 4); bl = lambda w: np.stack([w[:, 0], -w[:, 2], w[:, 1]], 1)
	o = shape("King_Cloak", [((bl(v), fa, ck[2]), 0)], [wool]); o.parent = f.rig; dn = np.clip((1.5 - v[:, 1]) / 4.6, 0, 1); o.shape_key_add(name="Basis")
	for nm, dx, dz in (("side", 0.42, 0.0), ("trail", 0.0, 0.75)): k = o.shape_key_add(name=nm); w = v + np.stack([dx * dn ** 1.6 * (1 + 0.3 * np.sin(v[:, 2] * 3)), 0.10 * dn ** 3 * (dz > 0), dz * dn ** 1.5 * (1 + 0.25 * np.sin(v[:, 0] * 4))], 1); k.data.foreach_set("co", bl(w).astype(np.float32).ravel())
	f.cloak = o; sk = folds([(0.46, 0.60), (0.1, 0.66), (-0.8, 0.84), (-1.7, 1.0), (-2.35, 1.12)], 10, 0.08, 3, ragged=0.05, flat=0.95); o = shape("King_Coat", [((sk[0], sk[1], sk[2]), 0)], [stuff("Coat", (0.050, 0.034, 0.030), 0.9, 0, 0.7, 5, 0.3)]); hang(o, f, "LowerTorso", (0, 0, 0), raw=True)
	return f


def shot_king():
	"""he comes from the fire, and his sword draws a line of sparks on the floor"""
	N = LONG["king"]; sc = place("hall"); indoors(sc, (-31, 19.5, -2160), (31, 58, -2214), 0.026, 0.95, 26, scale=0.3); turned((-3.6, 23.4, -2195, 3.6, 27.2, -2164))
	smooth_iron(); k = king(); floor = 20.55 * S; start = P(21.0, 0, -2185.9); goal = P(9.5, 0, -2184.0); dirn = V((goal.x - start.x, goal.y - start.y, 0)).normalized(); yaw = math.degrees(math.atan2(-dirn.x, dirn.y)); speed = 3.1; g = models("arms/arms.glb", "KingSword_Blade", "KingSword_Grip", "KingSword_Guard", "KingSword_Pommel"); sw = bpy.data.objects.new("Sword", None); sc.collection.objects.link(sw); sw.rotation_mode = "QUATERNION"; BIG = 1.55 * S
	for n_, o in g.items(): paint(o, steel() if "Blade" in n_ else stuff("Guard", (0.30, 0.27, 0.22), 0.4, 1.0, 0.3, 12, 0.4)); o.parent = sw; o.matrix_parent_inverse = Matrix.Identity(4)
	for v in g["KingSword_Grip"].data.vertices: v.co.y *= 0.70; v.co.z *= 0.70  # a haft his fingers reach round
	k.hold("Right", 0.075); [b.keyframe_insert("rotation_quaternion", frame=0) for b in k.rig.pose.bones if b.name.startswith("RightHand") and b.name != "RightHand"]; prev = None; seeds = []; r = random.Random(12); cl = k.cloak.data.shape_keys.key_blocks; reach = 3.84 * BIG
	for f in range(0, N + 1):
		t = f / FPS; p = start + dirn * speed * S * t; k.place((p.x, p.y, floor), yaw); T, li = k.gait(t + 0.15, speed, run=0.0, seed=0.0, reach=0.0, sway=1.15, lame=0.0, lean=-5, look=0, nod=0)
		u = ease(min(1, max(0, (t - 0.9) / 0.9))); T["Head"] = F.turn(-16 + 14 * u, 3 * math.sin(t * 1.4), 2 * math.sin(t * 1.1)); T["HeadBase"] = F.turn(-20 + 21 * u, 0, -4 * u); T["RightUpperArm"] = F.turn(-22 + 4 * math.sin(t * 5), 0, -14); T["RightLowerArm"] = F.turn(8, 0, 0); T["RightHand"] = F.turn(0, 0, 0); T["LeftUpperArm"] = T["LeftUpperArm"] @ F.turn(0, 0, 6); k.pose(T, li); k.key(f)
		cl["side"].value = 0.5 * math.sin(t * 6.3 + 0.8); cl["trail"].value = 0.65 + 0.2 * math.sin(t * 12.6); [cl[c].keyframe_insert("value", frame=f) for c in ("side", "trail")]
		bpy.context.view_layer.update(); hand = (k.rig.matrix_world @ k.rig.pose.bones["RightHand"].matrix).translation.copy(); side = V((dirn.y, -dirn.x, 0))
		for _ in range(3):  # where the haft lies depends on the hand, how the hand turns on the haft, and the point must lie on the floor
			down = hand.z - floor; flat_ = math.sqrt(max(0.01, reach * reach - down * down)); tip = V((hand.x, hand.y, floor)) + (-dirn * 0.94 + side * 0.34).normalized() * flat_; dv = (tip - hand).normalized(); hand = clasp(k, dv, f)
		up = V((0, 0, 1)); y = dv.cross(up).normalized(); zz = dv.cross(y); R = Matrix((dv, zz, dv.cross(zz))).transposed(); qn = R.to_quaternion()
		if prev and qn.dot(prev) < 0: qn.negate()
		prev = qn.copy(); sw.location = hand; sw.rotation_quaternion = qn; sw.scale = (BIG,) * 3; [sw.keyframe_insert(c, frame=f) for c in ("location", "rotation_quaternion", "scale")]
		for _ in range(5 if (math.sin(t * 9) > -0.2) else 1): seeds.append((f, tip + V((0, 0, 0.01)), -dirn * r.uniform(-0.4, 1.4) + V((r.uniform(-1.0, 1.0), r.uniform(-1.0, 1.0), r.uniform(0.6, 4.3) if r.random() < 0.6 else r.uniform(0.3, 1.6))), r.randint(12, 34), r.uniform(0.0016, 0.0036)))
		if f % 4 == 0: tl = bpy.data.objects.get("TipLight") or lamp(sc, tip, 3.0, (1.0, 0.50, 0.16), 0.02, name="TipLight"); tl.location = tip + V((0, 0, 0.05)); tl.data.energy = r.uniform(1.0, 5.0); tl.keyframe_insert("location", frame=f); tl.data.keyframe_insert("energy", frame=f)
	sparks(sc, seeds, (1.0, 0.42, 0.10), 60.0)
	# the hearth burns high behind him
	C.burn([(27.6, 21.6, -2188 + x, h_) for x, h_ in ((-3.0, 3.4), (-1.6, 4.6), (-0.2, 5.4), (1.2, 4.8), (2.6, 3.8), (3.4, 2.6))], None, "Hearth"); lamp(sc, P(26.0, 24.6, -2187.8), 900, (1.0, 0.44, 0.14), 0.5, name="Hearth", wavy=0.12); lamp(sc, P(-10, 41, -2168), 300, (0.55, 0.70, 1.0), 0.8, name="Cold")
	fly(sc, "Wide", lambda u: (mix(P(-7.4, 24.9, -2180.6), P(-5.6, 24.7, -2181.0), ease(u)), mix(P(14, 25.6, -2184.6), P(14, 25.0, -2184.6), u)), 33, (0, N), 0.008, 10.0, dof=lambda u: 6.6 - 1.9 * u, fstop=2.8, near=0.02, far=200)
	fly(sc, "Tall", lambda u: (mix(P(-7.4, 24.9, -2180.6), P(-5.6, 24.7, -2181.0), ease(u)), mix(P(14, 25.4, -2184.8), P(14, 24.9, -2184.8), u)), 50, (0, N), 0.008, 10.0, dof=lambda u: 6.6 - 1.9 * u, fstop=2.8, near=0.02, far=200)
	save(sc, "king", N, bloom=0.8)


if WANT[0] == "look": look_around(WANT[1], WANT[2:]); WANT = []
for name in WANT:
	t0 = time.time(); globals()["shot_" + name](); print("NOTE built", name, round(time.time() - t0, 1), "s", flush=True)
