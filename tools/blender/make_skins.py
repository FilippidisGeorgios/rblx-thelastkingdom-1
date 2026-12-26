"""
make_skins.py - the bodies of the finer weapon skins (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_skins.py -- <out_dir>

configs/Skins gives a weapon a `Base` (a model in ReplicatedStorage.WeaponModels) and paints its parts. The plainer bases are
meshes the game already had (the soldiers' kit, the King's and the knight's sword, the shields); the finer ones are these:

  recurve_bow   Wood, Horn, Leather          limbs that go out, come back and curl at the tips, horn on the belly and the ends
  royal_bow     Wood, Horn, Leather, Metal   deeper curves, carved ears, sleeves and a riser of metal with a star on it
  night_sword   Blade, Guard, Pommel, Grip, Stone   a hand-and-a-half sword: a waisted blade, arms swept to the point with a bud at each end, a dark stone

FRAMES (the kit's own): a weapon runs along its +X from the grip, the hand closes at the origin. A bow's belly (the archer's side)
is +Z; its string is NOT here (the game draws it: configs/Gear, tips at +-2.43 along and 0.268 behind, before the 1.12 of the
game), so nothing of a limb may stand behind z 0.268 there. One object, one material; tools/BuildWeaponModels.luau paints them.
"""
import bpy, bmesh, sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "skins_out"))
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "wood": material("wood", srgb(96, 62, 40), 0, 0.5),
    "horn": material("horn", srgb(208, 198, 174), 0, 0.35),
    "leather": material("leather", srgb(48, 36, 32), 0, 0.75),
    "metal": material("metal", srgb(196, 158, 86), 0.85, 0.3),
    "steel": material("steel", srgb(88, 84, 94), 0.85, 0.3),
    "dark": material("dark", srgb(120, 30, 48), 0.8, 0.35),
    "stone": material("stone", srgb(120, 10, 34), 0.1, 0.1),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
sin, cos, tau, pi = math.sin, math.cos, math.tau, math.pi


def lerp(a, b, t):
    return a + (b - a) * t


def along(points, x):
    """a smooth line through (x, y) pairs (Catmull-Rom on uneven steps)"""
    if x <= points[0][0]:
        return points[0][1]
    for i in range(len(points) - 1):
        (x1, y1), (x2, y2) = points[i], points[i + 1]
        if x <= x2:
            x0, y0 = points[i - 1] if i else (2 * x1 - x2, y1)
            x3, y3 = points[i + 2] if i + 2 < len(points) else (2 * x2 - x1, y2)
            m1, m2 = (y2 - y0) / (x2 - x0) * (x2 - x1), (y3 - y1) / (x3 - x1) * (x2 - x1)
            t = (x - x1) / (x2 - x1)
            return (2 * t ** 3 - 3 * t * t + 1) * y1 + (t ** 3 - 2 * t * t + t) * m1 + (-2 * t ** 3 + 3 * t * t) * y2 + (t ** 3 - t * t) * m2
    return points[-1][1]


def limb(line, half_w, half_t, x0, x1, n=64, seg=12, flat=0.62, up=0.0, k_w=1.0):
    """
    a bow's body from x0 to x1 (mirrored by the caller's own line: it is given |x|): `line` where its middle runs behind the grip
    (+Z), half_w across (Y), half_t through (Z). The rings stand square to the line, so a curl keeps its thickness.
    """
    bm = bmesh.new()
    rings = []
    for i in range(n + 1):
        x = lerp(x0, x1, i / n)
        a = abs(x)
        h = 0.01
        slope = (line(a + h) - line(max(0, a - h))) / (h + min(a, h)) * (1 if x >= 0 else -1)
        d = V((1, 0, slope)).normalized()
        out = V((-d.z, 0, d.x))                                                       # square to the line, toward the belly
        p = V((x, 0, line(a) + up))
        w, t = half_w(a) * k_w, half_t(a)
        ring = []
        for k in range(seg):
            q = tau * k / seg
            s, c = sin(q), cos(q)
            s = math.copysign(abs(s) ** 0.8, s)
            ring.append(bm.verts.new(B(p + V((0, 1, 0)) * w * s + out * t * c * (flat if c < 0 else 1.0))))
        rings.append(ring)
    for i in range(n):
        for k in range(seg):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % seg], rings[i + 1][(k + 1) % seg], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def lathe_x(profile, seg=14, y=0.0, z=0.0, sz=1.0):
    def f(u, v):
        i = v * (len(profile) - 1)
        k = min(int(i), len(profile) - 2)
        x = lerp(profile[k][0], profile[k + 1][0], i - k)
        r = lerp(profile[k][1], profile[k + 1][1], i - k)
        a = tau * u
        return V((x, y + r * sin(a), z - r * cos(a) * sz))
    return grid_surface(f, seg, len(profile) - 1, closed_u=True, cap=True)


def star(at, normal_z, r0, r1, high, n=8):
    """a star of n points lying in the XY plane at `at`, raised `high` in the middle toward normal_z"""
    bm = bmesh.new()
    top = bm.verts.new(B(V(at) + V((0, 0, high * normal_z))))
    ring = []
    for k in range(2 * n):
        a = tau * k / (2 * n)
        r = r0 if k % 2 == 0 else r1
        ring.append(bm.verts.new(B(V(at) + V((cos(a) * r, sin(a) * r, 0)))))
    for k in range(2 * n):
        bm.faces.new((ring[k], ring[(k + 1) % (2 * n)], top))
    bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


# ================================================================================================================ recurve bow
REC = [(0, 0.0), (0.34, -0.015), (0.8, -0.17), (1.25, -0.2), (1.7, -0.04), (2.1, 0.165), (2.36, 0.195), (2.55, 0.09), (2.7, -0.09)]
rec = lambda a: along(REC, a)
rec_w = lambda a: along([(0, 0.082), (0.3, 0.078), (0.55, 0.112), (1.3, 0.104), (2.1, 0.066), (2.5, 0.042), (2.7, 0.03)], a)
rec_t = lambda a: along([(0, 0.1), (0.3, 0.092), (0.55, 0.056), (1.3, 0.046), (2.1, 0.036), (2.5, 0.034), (2.7, 0.022)], a)
finish("recurve_bow_Wood", limb(rec, rec_w, rec_t, -2.5, 2.5, 110), "wood", 60)
b = []
for s in (-1, 1):
    b.append(limb(rec, lambda a: rec_w(a) * 1.12, lambda a: rec_t(a) * 1.16, s * 2.3, s * 2.72, 14))              # the ears of horn
    b.append(limb(rec, lambda a: rec_w(a) * 0.72, lambda a: 0.014, s * 0.42, s * 2.0, 40, 8, 1.0, 0.052))         # a plate down the belly
    b.append(ball((s * 2.72, 0, rec(2.72)), 0.032, 10))
finish("recurve_bow_Horn", merge(b), "horn", 50)
b = [limb(rec, lambda a: 0.098, lambda a: 0.112, -0.3, 0.3, 14, 14, 0.95)]
for k in range(15):                                                                                              # the thong wound on it
    x = -0.28 + 0.04 * k
    b.append(tube([(x + 0.012 * sin(q / 12 * tau), 0.1 * sin(q / 12 * tau), rec(abs(x)) + 0.113 * cos(q / 12 * tau)) for q in range(13)], [0.012] * 13, 5, cap=False))
for s in (-1, 1):                                                                                                # bindings on the limbs
    for x in (0.4, 0.44, 0.48, 2.14, 2.18, 2.22):
        z, w, t = rec(x), rec_w(x) + 0.008, rec_t(x) + 0.012
        b.append(tube([(s * x, w * sin(q / 12 * tau), z + t * cos(q / 12 * tau)) for q in range(13)], [0.014] * 13, 5, cap=False))
finish("recurve_bow_Leather", merge(b), "leather", 50)

# ================================================================================================================ royal bow
ROY = [(0, 0.0), (0.4, -0.03), (0.85, -0.24), (1.3, -0.3), (1.75, -0.1), (2.12, 0.15), (2.36, 0.185), (2.58, 0.03), (2.76, -0.22), (2.82, -0.42)]
roy = lambda a: along(ROY, a)
roy_w = lambda a: along([(0, 0.088), (0.36, 0.082), (0.7, 0.13), (1.35, 0.12), (2.1, 0.07), (2.5, 0.05), (2.82, 0.028)], a)
roy_t = lambda a: along([(0, 0.11), (0.36, 0.1), (0.7, 0.058), (1.35, 0.048), (2.1, 0.04), (2.5, 0.042), (2.82, 0.024)], a)
finish("royal_bow_Wood", limb(roy, roy_w, roy_t, -2.5, 2.5, 120), "wood", 60)
b = []
for s in (-1, 1):
    b.append(limb(roy, lambda a: roy_w(a) * 1.1, lambda a: roy_t(a) * 1.14, s * 2.42, s * 2.82, 22))
    b.append(limb(roy, lambda a: roy_w(a) * 0.66, lambda a: 0.015, s * 0.66, s * 1.98, 40, 8, 1.0, 0.056))
finish("royal_bow_Horn", merge(b), "horn", 50)
b = [limb(roy, lambda a: 0.104, lambda a: 0.122, -0.27, 0.27, 14, 14, 0.95)]
for k in range(13):
    x = -0.24 + 0.04 * k
    b.append(tube([(x + 0.02 * sin(q / 12 * tau), 0.106 * sin(q / 12 * tau), roy(abs(x)) + 0.123 * cos(q / 12 * tau)) for q in range(13)], [0.012] * 13, 5, cap=False))
finish("royal_bow_Leather", merge(b), "leather", 50)
b = []
for s in (-1, 1):
    b.append(limb(roy, lambda a: 0.112 + 0.012 * cos((a - 0.42) * 34), lambda a: 0.126 - 0.16 * max(0, a - 0.4), s * 0.27, s * 0.62, 14, 14, 0.9))  # the sleeves of the riser
    for x, h in ((0.64, 0.03), (1.28, 0.022), (1.36, 0.022), (2.06, 0.026), (2.4, 0.03)):                       # rings on the limbs
        b.append(limb(roy, lambda a: roy_w(a) + 0.016, lambda a: roy_t(a) + 0.02, s * (x - h), s * (x + h), 3, 14, 0.85))
    # a leaf laid along the back of each limb
    z = lambda x: roy(x) - roy_t(x) * 0.62 - 0.004
    leaf = []
    for q in range(15):
        t = q / 14
        x = lerp(0.7, 1.22, t)
        leaf.append((x, 0.052 * sin(pi * t ** 0.75), z(x)))
    bm = bmesh.new()
    rows = [[bm.verts.new(B(V((s * x, 0, zz - 0.016)))), bm.verts.new(B(V((s * x, w, zz)))), bm.verts.new(B(V((s * x, 0, zz + 0.012)))), bm.verts.new(B(V((s * x, -w, zz))))] for x, w, zz in leaf[1:-1]]
    for i in range(len(rows) - 1):
        for k in range(4):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 4], rows[i + 1][(k + 1) % 4], rows[i + 1][k]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    b.append(bm)
    b.append(ball((s * 2.835, 0, roy(2.82) - 0.03), 0.05, 12))
# the star of Asterfall on the back of the grip (the side the enemy sees), on a small round plate
b.append(transform(lathe_y([(0.0, 0.0), (0.0, 0.1), (0.03, 0.105), (0.045, 0.08), (0.05, 0.0)], 20), lambda p: V((p.x, p.z, -0.09 - p.y))))
b.append(star((0, 0, -0.137), -1, 0.092, 0.036, 0.03))
finish("royal_bow_Metal", merge(b), "metal", 45)

# ================================================================================================================ night sword
G = 0.42                                                                                                         # where the guard stands
grip = [(-0.62, 0.062), (-0.5, 0.078), (-0.24, 0.09), (0.02, 0.086), (0.36, 0.07)]
b = [lathe_x(grip, 14, sz=0.82)]
for k in range(19):                                                                                              # a cord wound over the leather
    x = -0.58 + 0.05 * k
    r = along(grip, x) + 0.004
    b.append(tube([(x + 0.05 * q / 12, r * sin(q / 12 * tau), r * 0.82 * cos(q / 12 * tau)) for q in range(13)], [0.011] * 13, 5, cap=False))
finish("night_sword_Grip", merge(b), "leather", 50)
# the pommel: a flat drop with a ridge, a socket for the stone
b = [lathe_x([(-0.98, 0.0), (-0.965, 0.05), (-0.9, 0.12), (-0.8, 0.155), (-0.71, 0.12), (-0.64, 0.072), (-0.6, 0.075), (-0.585, 0.0)], 8, sz=0.6)]
for s in (-1, 1):
    b.append(transform(lathe_y([(0.0, 0.0), (0.0, 0.072), (0.03, 0.066), (0.03, 0.05), (0.014, 0.0)], 16), lambda p, s=s: V((-0.8 + p.x, p.z, s * (0.078 + p.y)))))
finish("night_sword_Pommel", merge(b), "dark", 30)
# the guard: arms that go out flat and sweep to the point, a blade-like section, curled ends; a shield-shaped block in the middle
b = []
for s in (-1, 1):
    pts = [V((G + x, s * y, 0)) for x, y in ((0.0, 0.04), (-0.01, 0.2), (0.0, 0.38), (0.05, 0.54), (0.14, 0.66), (0.26, 0.72), (0.36, 0.73))]
    line = []
    for i in range(6):
        for q in range(4):
            line.append(pts[i].lerp(pts[i + 1], q / 4))
    line.append(pts[-1])
    for _ in range(2):
        line = [line[0]] + [(line[i - 1] + line[i] * 2 + line[i + 1]) / 4 for i in range(1, len(line) - 1)] + [line[-1]]
    n = len(line)
    b.append(tube(line, [lerp(0.066, 0.03, (i / (n - 1)) ** 1.2) for i in range(n)], 10))
    tip = line[-1]                                                                                               # a bud at each end
    b.append(lathe_x([(tip.x - 0.05, 0.0), (tip.x - 0.03, 0.045), (tip.x + 0.01, 0.06), (tip.x + 0.06, 0.045), (tip.x + 0.13, 0.0)], 8, y=tip.y))
b.append(section_loft([(G - 0.1, [(0.075, 0.0), (0.05, 0.07), (-0.05, 0.07), (-0.075, 0.0), (-0.05, -0.07), (0.05, -0.07)]),
                       (G + 0.0, [(0.13, 0.0), (0.085, 0.098), (-0.085, 0.098), (-0.13, 0.0), (-0.085, -0.098), (0.085, -0.098)]),
                       (G + 0.12, [(0.115, 0.0), (0.07, 0.085), (-0.07, 0.085), (-0.115, 0.0), (-0.07, -0.085), (0.07, -0.085)]),
                       (G + 0.32, [(0.014, 0.0), (0.01, 0.05), (-0.01, 0.05), (-0.014, 0.0), (-0.01, -0.05), (0.01, -0.05)])]))
finish("night_sword_Guard", merge(b), "dark", 32)
finish("night_sword_Stone", merge([ball((-0.8, 0, s * 0.098), 0.05, 12, (1, 1, 0.6)) for s in (-1, 1)] + [ball((G + 0.03, 0, s * 0.094), 0.058, 12, (1.25, 0.8, 0.5)) for s in (-1, 1)]), "stone", 60)


def nw(u):                                                                                                       # waisted, then a long point
    w = 0.158 - 0.03 * sin(pi * min(1, u / 0.42)) + 0.014 * sin(pi * min(1, max(0, (u - 0.36) / 0.4)))
    return w * (1 if u < 0.7 else max(0.0, 1 - ((u - 0.7) / 0.3) ** 1.5))


finish("night_sword_Blade", blade(G + 0.03, 4.62, nw, lambda u: 0.04 * (1 - 0.55 * u), lambda u: 0.62 * max(0, 1 - (u / 0.62) ** 3), 40), "steel", 25)

markers("Skins", M["marker"])
tris = {}
for ob in made:
    ob.data.calc_loop_triangles()
    tris[ob.name] = len(ob.data.loop_triangles)
print(" ".join(f"{k}:{v}" for k, v in tris.items()), "TOTAL", sum(tris.values()))
for ob in made:                                                                                                  # nothing of a bow behind its string
    if "bow" in ob.name:
        far = max((R(v.co).z for v in ob.data.vertices if 1.95 < abs(v.co.x) < 2.43), default=0)
        print(ob.name, "behind", round(far, 3), "of 0.268")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "skins.glb"), export_format="GLB", export_apply=True, export_animations=False)
photograph = sheets(OUT, ("Skins_M0", "Skins_MX", "Skins_MY"))
up = Matrix.Rotation(math.radians(-90), 4, "Y")                                                                 # standing on its butt, seen from its flat
side = Matrix.Rotation(math.radians(90), 4, "Z") @ up
photograph("skins", [("recurve_bow", (-3.4, 3.1, 0), side), ("royal_bow", (-1.1, 3.1, 0), side), ("royal_bow", (1.0, 3.1, 0), up), ("night_sword", (3.0, 1.3, 0), up)], (0, 3.0, -13), (0, 3.0, 0), res=(1300, 900), lens=48)
photograph("close", [("royal_bow", (-0.8, 3.1, 0), up), ("night_sword", (0.7, 3.0, 0), up)], (0.6, 3.1, -4.2), (0, 3.1, 0), res=(1300, 900), lens=48)
print("DONE", len(made))
