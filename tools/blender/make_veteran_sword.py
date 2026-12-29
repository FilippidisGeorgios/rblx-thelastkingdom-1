"""
The Veteran's sword (2026-12-28): a longsword that was carried for forty years, stuck in the earth at his right hand.
The developer: "a very, very realistic sword, as realistic as it gets".

The point is at (0, 0, 0) and the pommel up (+Z), so that it is set into the ground by its own origin.
With the word "bar" after the size it is not baked: the clean sword is drawn lying on its side, twice, on a clear ground
(dark under the moon, and shining in firelight): the bar of the loading screen (ReplicatedFirst/TitleScreen).
Run: blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_veteran_sword.py -- <folder>
"""
import bpy, bmesh, math, os, sys, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bakelib as K
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
SIZE = int(sys.argv[sys.argv.index("--") + 2]) if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 2 else 1024
BAR = "bar" in sys.argv
K.begin()
rng = random.Random(41)

LONG = 3.52  # the blade, point to guard
GUARD, GRIP0, GRIP1 = LONG, LONG + 0.13, LONG + 1.02
POMMEL = GRIP1 + 0.17


def smooth(t):
	t = max(0.0, min(1.0, t))
	return t * t * (3 - 2 * t)


#------------------------------------------------------------------ surfaces
def steel(g):
	o = g.obj()
	x, y, z = g.split(o)
	edge = g.attr("edge")
	fuller = g.attr("fuller")
	grain = g.noise(g.place(o, scale=(95, 95, 1.7)), 1.0, 3.0, 0.6)
	cloud = g.noise(o, 3.2, 5.0, 0.6, 0.4)
	fine = g.noise(o, 26.0, 6.0, 0.62)
	marks = g.scratches(3, (12, -24, 48, 81), 85.0, 0.52)
	# where it was honed the metal is bright; the flats have gone grey; in the fuller it is dark
	colour = g.mix(g.step(cloud, 0.32, 0.70), (0.30, 0.305, 0.315), (0.52, 0.525, 0.54))
	colour = g.mix(g.mul(g.step(grain, 0.42, 0.66), 0.35), colour, (0.62, 0.625, 0.64))
	honed = g.step(g.add(edge, g.mul(g.sub(fine, 0.5), 0.10)), 0.80, 0.875)
	colour = g.mix(g.mul(honed, 0.80), colour, (0.70, 0.705, 0.72))
	dark = g.mul(g.step(g.noise(o, 5.5, 8.0, 0.68, 0.8), 0.50, 0.66), 0.75)
	dark = g.most(dark, g.mul(fuller, 0.55))
	dark = g.mul(dark, g.inv(g.mul(honed, 0.75)))
	colour = g.mix(dark, colour, (0.135, 0.125, 0.12))
	colour = g.mix(g.mul(marks, 0.65), colour, (0.78, 0.78, 0.80))
	# rust: freckles everywhere, more of it under the guard and where the earth holds it
	low = 0.0 if BAR else g.step(z, 1.05, 0.35)
	high = g.step(z, LONG - 0.62, LONG - 0.02)
	need = g.sub(0.655, g.add(g.mul(low, 0.115), g.mul(high, 0.09)))
	spots = g.noise(o, 17.0, 9.0, 0.72, 0.5)
	rust = g.step(g.sub(spots, need), 0.0, 0.055)
	halo = g.step(g.sub(spots, need), -0.075, 0.03)
	rustc = g.mix(g.noise(o, 60.0, 4.0), (0.105, 0.040, 0.017), (0.255, 0.105, 0.040))
	colour = g.mix(g.mul(halo, 0.40), colour, (0.20, 0.125, 0.085))
	colour = g.mix(rust, colour, rustc)
	# dry earth on the part that has been in it
	mud = 0.0 if BAR else g.mul(g.step(z, 0.98, 0.62), g.step(g.noise(o, 9.0, 7.0, 0.7), 0.36, 0.56))
	colour = g.mix(mud, colour, g.mix(fine, (0.060, 0.043, 0.030), (0.125, 0.092, 0.064)))
	rough = g.lerp(g.step(cloud, 0.3, 0.7), 0.44, 0.30)
	rough = g.add(rough, g.mul(g.sub(grain, 0.5), 0.16))
	rough = g.lerp(honed, rough, 0.20)
	rough = g.lerp(dark, rough, 0.58)
	rough = g.lerp(rust, rough, 0.90)
	rough = g.lerp(mud, rough, 0.95)
	metal = g.inv(g.most(g.mul(rust, 0.95), mud))
	pits = g.step(g.noise(o, 44.0, 5.0, 0.6), 0.62, 0.75)
	h = g.mul(g.sub(grain, 0.5), 0.05)
	h = g.sub(h, g.mul(marks, 0.10))
	h = g.sub(h, g.mul(g.mul(pits, g.add(0.15, dark)), 0.30))
	h = g.add(h, g.mul(rust, g.add(0.10, g.mul(fine, 0.45))))
	h = g.add(h, g.mul(mud, g.add(0.25, g.mul(fine, 0.6))))
	return dict(color=colour, rough=g.clamp(rough), metal=metal, bump=h)


def iron(g):
	o = g.obj()
	rims, hollow = g.rims(0.022), g.hollows(0.16)
	beat = g.cells(o, 13.0, "SMOOTH_F1", 0.6)
	cloud, fine = g.noise(o, 6.0, 6.0, 0.6), g.noise(o, 40.0, 6.0, 0.65)
	marks = g.scratches(9, (25, -48, 70), 60.0, 0.50)
	colour = g.mix(g.step(cloud, 0.35, 0.68), (0.090, 0.088, 0.088), (0.185, 0.183, 0.185))
	worn = g.mul(rims, g.step(g.add(rims, g.mul(fine, 0.5)), 0.45, 0.95))
	colour = g.mix(g.mul(worn, 0.85), colour, (0.50, 0.50, 0.515))
	colour = g.mix(g.mul(marks, 0.5), colour, (0.42, 0.42, 0.43))
	rust = g.mul(g.step(g.add(g.noise(o, 15.0, 9.0, 0.72), g.mul(hollow, 0.34)), 0.60, 0.72), g.inv(g.mul(worn, 0.8)))
	colour = g.mix(rust, colour, g.mix(fine, (0.080, 0.032, 0.015), (0.22, 0.092, 0.038)))
	rough = g.lerp(worn, g.lerp(cloud, 0.62, 0.42), 0.26)
	rough = g.lerp(rust, rough, 0.90)
	h = g.add(g.mul(beat, 0.55), g.mul(g.sub(fine, 0.5), 0.12))
	h = g.sub(h, g.mul(marks, 0.10))
	h = g.add(h, g.mul(rust, g.mul(fine, 0.35)))
	return dict(color=colour, rough=g.clamp(rough), metal=g.inv(g.mul(rust, 0.92)), bump=h)


def pommel(g):
	said = iron(g)
	o = g.obj()
	x, y, z = g.split(o)
	z = g.sub(z, POMMEL)
	r = g.math("SQRT", g.add(g.mul(x, x), g.mul(z, z)))
	# the aster of Asterfall, a flower of eight petals, let into both faces in brass.
	# (It was a cross in a ring. That is a real sign, and on the side of the one who reads it a bad one: no real sign stands on anything of ours.)
	turn = g.mul(g.math("ARCTAN2", z, x), 8 / math.tau)
	off = g.mul(g.sub(g.math("FRACT", g.add(turn, 8.5)), 0.5), math.tau / 8)  # how far from the middle line of the nearest petal, as an angle
	along, across = g.mul(r, g.math("COSINE", off)), g.mul(r, g.math("SINE", off))
	belly = g.math("ABSOLUTE", g.math("DIVIDE", across, 0.0235))
	reach = g.math("DIVIDE", g.sub(along, 0.070), 0.046)
	petal = g.step(g.add(g.power(belly, 2.0), g.mul(reach, reach)), 1.06, 0.90)
	petal = g.sub(petal, g.mul(petal, g.mul(g.step(belly, 0.13, 0.05), g.step(along, 0.036, 0.046))), )  # a fine line down each petal
	arm = g.most(g.clamp(petal), g.step(r, 0.0185, 0.0165))
	face = g.step(g.math("ABSOLUTE", y), 0.046, 0.054)
	ring = g.mul(g.step(r, 0.122, 0.126), g.step(r, 0.139, 0.135))
	inlay = g.mul(face, g.most(g.mul(arm, g.step(r, 0.114, 0.110)), ring))
	fine = g.noise(o, 38.0, 5.0)
	brass = g.mix(g.step(g.noise(o, 12.0, 6.0), 0.4, 0.66), (0.42, 0.262, 0.095), (0.78, 0.545, 0.235))
	said["color"] = g.mix(inlay, said["color"], brass)
	said["rough"] = g.lerp(inlay, said["rough"], g.lerp(fine, 0.26, 0.50))
	said["metal"] = g.lerp(inlay, said["metal"], 1.0)
	said["bump"] = g.lerp(inlay, said["bump"], g.add(0.15, g.mul(fine, 0.08)))
	return said


def leather(g):
	o = g.obj()
	x, y, z = g.split(o)
	round_ = g.math("ARCTAN2", y, x)
	# a cord wound under the skin: it stands through it, slanting
	turn = g.math("SINE", g.add(round_, g.mul(z, 2 * math.pi * 17)))
	cord = g.power(g.add(0.5, g.mul(turn, 0.5)), 0.7)
	rims, hollow = g.rims(0.03), g.hollows(0.10)
	cloud, fine = g.noise(o, 5.0, 6.0, 0.62), g.noise(o, 70.0, 5.0, 0.6)
	crack = g.step(g.cells(g.place(o, scale=(1, 1, 0.55)), 46.0, "DISTANCE_TO_EDGE"), 0.075, 0.0)
	crack = g.mul(crack, g.step(cloud, 0.42, 0.62))
	# black with sweat in the hollows, brown and polished where the hand was
	colour = g.mix(g.step(cloud, 0.30, 0.72), (0.030, 0.0155, 0.0095), (0.080, 0.040, 0.021))
	worn = g.clamp(g.mul(g.power(cord, 2.0), g.step(cloud, 0.34, 0.60)))
	colour = g.mix(g.mul(worn, 0.62), colour, (0.175, 0.098, 0.055))
	colour = g.mix(g.mul(g.inv(cord), 0.55), colour, (0.014, 0.0085, 0.006))
	colour = g.mix(g.mul(crack, 0.75), colour, (0.013, 0.008, 0.006))
	# the seam at the back: long stitches of waxed thread
	seam = g.mul(g.step(g.math("ABSOLUTE", x), 0.016, 0.008), g.step(y, 0.03, 0.05))
	stitch = g.mul(seam, g.step(g.math("SINE", g.mul(z, 2 * math.pi * 21)), -0.25, 0.10))
	colour = g.mix(g.mul(stitch, 0.9), colour, (0.26, 0.205, 0.135))
	rough = g.lerp(worn, 0.74, 0.40)
	rough = g.add(rough, g.mul(g.sub(fine, 0.5), 0.14))
	h = g.add(g.mul(cord, 0.85), g.mul(g.sub(fine, 0.5), 0.10))
	h = g.sub(h, g.mul(crack, 0.30))
	h = g.sub(h, g.mul(seam, 0.40))
	h = g.add(h, g.mul(stitch, 0.55))
	return dict(color=colour, rough=g.clamp(rough), metal=0.0, bump=h)


STEEL = K.Surface("Steel", steel, 0.55, 0.012)
IRON = K.Surface("Iron", iron, 0.60, 0.014)
POM = K.Surface("Pommel", pommel, 0.60, 0.014)
LEATHER = K.Surface("Leather", leather, 0.85, 0.014)

#------------------------------------------------------------------ the blade
ALONG, ACROSS = 150, 14
nicks = []
for _ in range(11):
	z = rng.uniform(0.75, LONG - 0.35)
	nicks.append((rng.choice((-1, 1)), z, rng.uniform(0.006, 0.020) * (1.8 if rng.random() < 0.25 else 1), rng.uniform(0.014, 0.034)))


def half_width(z):
	u = z / LONG
	w = 0.118 + 0.047 * u  # it tapers all the way
	if u < 0.085:
		w *= math.sqrt(max(0.0, 1 - (1 - u / 0.085) ** 2)) * 0.62 + 0.38 * (u / 0.085)
	return w


def half_thick(z):
	return 0.0150 + 0.0235 * (z / LONG) ** 0.85


bm = bmesh.new()
edge_l = bm.verts.layers.float.new("edge")
full_l = bm.verts.layers.float.new("fuller")
uv = bm.loops.layers.uv.new("UVMap")
zs = sorted(set([LONG * (i / ALONG) ** 1.0 for i in range(1, ALONG + 1)] + [n[1] + d * n[3] for n in nicks for d in (-1, -0.45, 0, 0.45, 1)]))
zs = [0.022] + [z for z in zs if z > 0.05 and z <= LONG]
us = [-1.0, -0.955, -0.84, -0.66, -0.46, -0.36, -0.22, 0.0, 0.22, 0.36, 0.46, 0.66, 0.84, 0.955, 1.0]


def bend(z):  # forty years: it is not quite straight any more
	return 0.016 * math.sin(z * 0.92 + 0.3) - 0.016 * math.sin(0.3)


def skin(z, u, s):
	w, h = half_width(z), half_thick(z)
	for (side, at, deep, wide) in nicks:
		if side * u > 0.80:
			d = abs(z - at) / wide
			if d < 1:
				w -= deep * (1 - d) ** 0.8 * (abs(u) - 0.80) / 0.20
	a = abs(u)
	# hollow-ground: a flat, then the bevel to the edge
	prof = 1 - 0.30 * smooth(a / 0.84) if a < 0.84 else 0.70 * max(0.0, 1 - (a - 0.84) / 0.16) ** 0.9
	deep = 0.0
	fade = smooth((z - LONG * 0.30) / 0.30)
	if a < 0.42 and fade > 0:
		deep = 0.0150 * fade * (1 - (a / 0.42) ** 2) ** 0.75
	return Vector((u * w, s * (h * prof - deep) + bend(z), z)), (0.42 - a > 0 and fade * (1 - a / 0.42) ** 0.6 or 0.0)


grid = {}
for s in (1, -1):
	for i, z in enumerate(zs):
		for j, u in enumerate(us):
			if s == -1 and (j == 0 or j == len(us) - 1):
				grid[(s, i, j)] = grid[(1, i, j)]
				continue
			p, f = skin(z, u, s)
			v = bm.verts.new(p)
			v[edge_l], v[full_l] = abs(u), f
			grid[(s, i, j)] = v
tip = bm.verts.new((0, bend(0), 0))
tip[edge_l] = 1.0
for s in (1, -1):
	off = 0.0 if s == 1 else 0.5
	for i in range(len(zs) - 1):
		for j in range(len(us) - 1):
			q = [grid[(s, i, j)], grid[(s, i, j + 1)], grid[(s, i + 1, j + 1)], grid[(s, i + 1, j)]]
			f = bm.faces.new(q if s == 1 else q[::-1])
			for l in f.loops:
				l[uv].uv = (l.vert.co.x + off, l.vert.co.z)
	for j in range(len(us) - 1):
		q = [tip, grid[(s, 0, j + 1)], grid[(s, 0, j)]]
		f = bm.faces.new(q if s == 1 else q[::-1])
		for l in f.loops:
			l[uv].uv = (l.vert.co.x + off, l.vert.co.z)
blade = K.add("Blade", bm, STEEL, 24)


#------------------------------------------------------------------ guard, grip, pommel
def lathe_z(rings, seg, squash=1.0, cap=True):
	"""rings: (z, r)"""
	b = bmesh.new()
	rows = []
	for (z, r) in rings:
		rows.append([b.verts.new((math.cos(k / seg * math.tau) * r, math.sin(k / seg * math.tau) * r * squash, z)) for k in range(seg)])
	for a, c in zip(rows, rows[1:]):
		for k in range(seg):
			b.faces.new((a[k], a[(k + 1) % seg], c[(k + 1) % seg], c[k]))
	if cap:
		b.faces.new(rows[0][::-1])
		b.faces.new(rows[-1])
	return b


# the guard: a bar beaten a little down toward the blade, thin at the middle, its ends spread like a fishtail
bm = bmesh.new()
N = 30
rows = []
for i in range(N + 1):
	u = i / N * 2 - 1
	a = abs(u)
	x = u * 0.545
	tall = 0.040 + 0.012 * a + 0.050 * smooth((a - 0.80) / 0.20) + 0.028 * (1 - smooth(a / 0.20))
	deep = 0.050 - 0.012 * a + 0.018 * (1 - smooth(a / 0.24)) + 0.002 * smooth((a - 0.8) / 0.2)
	z = GUARD + 0.060 - 0.085 * a ** 2.2
	c = 0.30  # corners taken off
	ring = [(-1, -1 + c), (-1, 1 - c), (-1 + c, 1), (1 - c, 1), (1, 1 - c), (1, -1 + c), (1 - c, -1), (-1 + c, -1)]
	rows.append([bm.verts.new((x, p * deep, z + q * tall)) for (p, q) in ring])
for a, c in zip(rows, rows[1:]):
	for k in range(8):
		bm.faces.new((a[k], a[(k + 1) % 8], c[(k + 1) % 8], c[k]))
bm.faces.new(rows[0][::-1])
bm.faces.new(rows[-1])
guard = K.add("Guard", bm, IRON, 32)
m = guard.modifiers.new("b", "BEVEL")
m.width, m.segments, m.limit_method, m.angle_limit = 0.007, 2, "ANGLE", math.radians(35)

# the block in its middle that holds the blade
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
	v.co = Vector((v.co.x * 0.235, v.co.y * 0.150, GUARD + 0.050 + v.co.z * 0.150))
rain = K.add("Block", bm, IRON, 32)
m = rain.modifiers.new("b", "BEVEL")
m.width, m.segments = 0.022, 3

# the grip: oval, swelling in the middle, three risers under the leather
rings = []
M = 64
for i in range(M + 1):
	u = i / M
	z = GRIP0 + (GRIP1 - GRIP0) * u
	r = 0.0830 + 0.0165 * math.sin(math.pi * min(1.0, u / 0.62 * 0.5 + 0.0)) - 0.020 * smooth((u - 0.55) / 0.45)
	for at, big in ((0.035, 0.012), (0.36, 0.0105), (0.97, 0.012)):
		r += big * math.exp(-(((u - at) / 0.020) ** 2))
	rings.append((z, r))
bm = lathe_z(rings, 30, 0.74)
grip = K.add("Grip", bm, LEATHER, 60)

# iron collars above and below it
collars = []
for z, r in ((GRIP0 + 0.008, 0.103), (GRIP1 - 0.004, 0.087)):
	bm = lathe_z([(z - 0.020, r * 0.96), (z - 0.014, r), (z + 0.014, r), (z + 0.020, r * 0.96)], 30, 0.76)
	collars.append(K.add("Collar", bm, IRON, 35))

# the pommel: a wheel, its faces dished, with a brass flower let in
bm = bmesh.new()
prof = [(0.0, 0.058), (0.108, 0.058), (0.112, 0.066), (0.140, 0.070), (0.150, 0.064), (0.182, 0.036), (0.190, 0.022)]
prof = prof + [(r, -y) for (r, y) in prof[::-1]]
SEG = 40
rows = []
for (r, y) in prof:
	if r == 0:
		rows.append([bm.verts.new((0, y, POMMEL))])
	else:
		rows.append([bm.verts.new((math.cos(k / SEG * math.tau) * r, y, POMMEL + math.sin(k / SEG * math.tau) * r)) for k in range(SEG)])
for a, c in zip(rows, rows[1:]):
	for k in range(SEG):
		if len(a) == 1:
			bm.faces.new((a[0], c[(k + 1) % SEG], c[k]))
		elif len(c) == 1:
			bm.faces.new((a[k], a[(k + 1) % SEG], c[0]))
		else:
			bm.faces.new((a[k], a[(k + 1) % SEG], c[(k + 1) % SEG], c[k]))
pom = K.add("Wheel", bm, POM, 30)
# the end of the tang, hammered flat over a small block
bm = lathe_z([(POMMEL + 0.178, 0.050), (POMMEL + 0.200, 0.048), (POMMEL + 0.210, 0.030), (POMMEL + 0.222, 0.027), (POMMEL + 0.228, 0.014)], 14, 0.8)
peen = K.add("Peen", bm, IRON, 35)
neck = K.add("Neck", lathe_z([(GRIP1 - 0.01, 0.062), (GRIP1 + 0.03, 0.058)], 20, 0.8), IRON, 35)

ob = K.join([blade, guard, rain, grip, *collars, pom, peen, neck], "VeteranSword")

if BAR:
	s = bpy.context.scene
	s.render.film_transparent = True
	s.render.resolution_x, s.render.resolution_y = SIZE, int(SIZE * 0.24)
	s.render.image_settings.color_mode = "RGBA"
	s.cycles.samples, s.cycles.use_denoising = 96, True
	s.view_settings.view_transform = "AgX"
	s.view_settings.look = "AgX - High Contrast"
	cd = bpy.data.cameras.new("c")
	cd.type, cd.ortho_scale = "ORTHO", 5.02
	cam = bpy.data.objects.new("c", cd)
	s.collection.objects.link(cam)
	s.camera = cam
	# seen from -Y with the pommel to the left and the point to the right
	cam.matrix_world = Matrix(((0, 0, 0, 0), (0, 0, -1, -4), (-1, 0, 0, 2.469), (0, 0, 0, 1))) @ Matrix.Rotation(0, 4, "Z")
	cam.matrix_world = Matrix.Translation((0, -4, 2.469)) @ Matrix(((0, 1, 0, 0), (0, 0, -1, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))
	w = bpy.data.worlds.new("w")
	w.use_nodes = True
	s.world = w
	bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")

	def lamp(col, power, at, to, wide, tall):
		d = bpy.data.lights.new("l", "AREA")
		d.shape, d.size, d.size_y, d.color, d.energy = "RECTANGLE", wide, tall, col, power
		o = bpy.data.objects.new("l", d)
		s.collection.objects.link(o)
		K.look_at(o, at, to)
		return o
	for name, sky_, lamps in (
		("cold", (0.020, 0.027, 0.042, 1), (((0.58, 0.72, 1.0), 62, (2.6, -1.6, 2.4), (0, 0, 2.4), 0.4, 6.0), ((0.5, 0.62, 0.9), 24, (-2.4, -2.2, 2.4), (0, 0, 2.4), 0.4, 6.0))),
		("warm", (0.050, 0.040, 0.030, 1), (((1.0, 0.70, 0.36), 150, (2.4, -1.5, 2.4), (0, 0, 2.4), 0.35, 6.0), ((1.0, 0.86, 0.62), 60, (-2.2, -1.9, 2.4), (0, 0, 2.4), 0.3, 6.0), ((1.0, 0.62, 0.28), 20, (0.35, -3.6, 2.4), (0, 0, 2.4), 0.25, 6.0))),
	):
		bg.inputs[0].default_value = sky_
		here = [lamp(*a) for a in lamps]
		s.render.filepath = os.path.join(OUT, "bar_" + name + ".png")
		bpy.ops.render.render(write_still=True)
		for o in here:
			bpy.data.objects.remove(o)
	sys.exit(0)

# the blade keeps its two flat pictures; the rest is unfolded
K.only(ob)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="DESELECT")
bpy.context.tool_settings.mesh_select_mode = (False, False, True)
bpy.ops.object.mode_set(mode="OBJECT")
steel_index = [m.name for m in ob.data.materials].index("Steel")
for p in ob.data.polygons:
	p.select = p.material_index != steel_index
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.select_all(action="SELECT")
bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin=0.003, rotate=True)
bpy.ops.object.mode_set(mode="OBJECT")

K.bake(ob, OUT, "veteran_sword", SIZE, 8, 0.6, 0.12)
K.shots(OUT, "veteran_sword", [
	((2.3, -7.0, 3.0), (0, 0, 2.47), 50),
	((0.70, -2.10, 4.75), (0, 0, 4.22), 50),
	((0.42, -1.25, 1.75), (0, 0, 1.55), 50),
], (760, 1000))
