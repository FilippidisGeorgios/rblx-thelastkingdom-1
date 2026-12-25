"""
make_doors.py - the iron of the castle's locked doors (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_doors.py -- <out_dir> [none]

Three doors want a key: the cellar's (area 3), the iron one under the graveyard (area 4) and the marshal's (area 9). Their
locks were a box with a black box on it, and a disc for a ring. All of it is a smith's work now, its back on the door (z 0),
its front toward -Z:

  Lock_Iron     a lock's cover: a hammered plate with a waist, a raised middle, a shield round the keyhole, six nails
  Lock_Dark     the hole itself
  Pull_Iron     a ring on a round boss, hanging; its origin the middle of the boss
  Strap_A, _B   a hinge strap that runs along +X from its barrel and ends in three leaves, nailed; 3.4 and 2.1 long
  Studs_Iron    four rows of five round-headed nails, 2.8 x 1.5, their middle at the origin
  Key_Iron      the key as it goes in: its shaft along Z, the bow toward -Z, its bit inside the door and pointing down

One unit is one stud, +Y up. tools/DressDoors.luau puts them up; Shared/Anim/FixtureMotion.key turns the key.
"""
import bpy, bmesh, sys, os, math, random
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa
import craft

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "doors_out"))
os.makedirs(OUT, exist_ok=True)
random.seed(41)
bpy.ops.wm.read_factory_settings(use_empty=True)
M.update({
    "iron": material("iron", srgb(92, 88, 84), 0.7, 0.55),
    "dark": material("dark", srgb(6, 5, 5), 0, 1),
    "wood": material("wood", srgb(104, 80, 58), 0, 0.85),
    "marker": material("marker", (1, 0, 1), 0, 1),
})
uni = random.uniform


def plate(pts, back, front, bev, wob=0.0, fine=0.09):
    """a hammered plate: the outline `pts` (x, y), from z = back to z = front (front < back), its front edge taken off"""
    line = []
    n = len(pts)
    for i in range(n):                                                                                      # more points along the long sides, so that they can wander
        a, b = V((pts[i][0], pts[i][1], 0)), V((pts[(i + 1) % n][0], pts[(i + 1) % n][1], 0))
        k = max(1, int((b - a).length / fine))
        line += [a.lerp(b, j / k) for j in range(k)]
    n = len(line)
    area = sum(line[i].x * line[(i + 1) % n].y - line[(i + 1) % n].x * line[i].y for i in range(n))
    side = 1 if area > 0 else -1
    out = []
    for i in range(n):
        d = (line[(i + 1) % n] - line[i - 1]).normalized()
        out.append(V((d.y, -d.x, 0)) * side)
    seed = V((uni(0, 40), uni(0, 40), 0))
    line = [p + o * noise.noise(p * 2.2 + seed) * wob for p, o in zip(line, out)]
    bm = bmesh.new()
    rows = []
    for z, inset in ((back, 0), (front + bev, 0), (front + bev * 0.3, bev * 0.35), (front, bev), (front, bev * 1.35)):         # the last one keeps the light flat on the face
        rows.append([bm.verts.new(B(p - o * inset + V((0, 0, z)))) for p, o in zip(line, out)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    face = bm.faces.new(rows[-1])
    bm.faces.new(list(reversed(rows[0])))
    bmesh.ops.triangulate(bm, faces=bm.faces, ngon_method="EAR_CLIP")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def nail(x, y, z, r=0.06):
    """a round head, beaten by hand: not two alike"""
    r *= uni(0.92, 1.08)
    return cyl((x, y, z + 0.04), (x + uni(-.05, .05), y + uni(-.05, .05), z - 1), [(0, r * 1.02), (0.04, r), (0.04 + r * 0.35, r * 0.82), (0.04 + r * 0.6, r * 0.45), (0.04 + r * 0.68, r * 0.12)], 9, uni(0, 1))


def curve(a, b, bulge, n=8):
    """points from a to b, bowed sideways by `bulge`"""
    a, b = V((a[0], a[1], 0)), V((b[0], b[1], 0))
    d = (b - a)
    s = V((d.y, -d.x, 0)).normalized()
    return [tuple((a.lerp(b, i / n) + s * bulge * math.sin(math.pi * i / n)).xy) for i in range(n)]


# ======================================================================================================================
# THE LOCK
# ======================================================================================================================
W, H = 0.62, 0.84
outline = curve((-W, -H), (W, -H), 0.10) + curve((W, -H), (W, H), -0.07) + curve((W, H), (-W, H), 0.10) + curve((-W, H), (-W, -H), -0.07)
w, h = 0.43, 0.60
middle = curve((-w, -h), (w, -h), 0.05) + curve((w, -h), (w, h), -0.04) + curve((w, h), (-w, h), 0.05) + curve((-w, h), (-w, -h), -0.04)
KY = -0.06                                                                                                # the keyhole's height in the plate
shield = [(-0.10, 0.295), (0.0, 0.31), (0.10, 0.295)] + curve((0.21, 0.26), (0.0, -0.37), 0.05, 7) + curve((0.0, -0.37), (-0.21, 0.26), 0.05, 7) + [(-0.21, 0.26)]
shield = [(x, y + KY) for x, y in shield]
lock = [plate(outline, 0, -0.10, 0.035, 0.018), plate(middle, -0.08, -0.17, 0.05, 0.012), plate(shield, -0.15, -0.215, 0.03, 0.0, 0.06)]
for sx in (-1, 1):
    for y in (-0.70, 0.0, 0.70):
        lock.append(nail(sx * (0.515 if y else 0.49), y, -0.10, 0.058))
for (x, y) in ((-0.13, 0.215), (0.13, 0.215), (0.0, -0.275)):
    lock.append(nail(x, y + KY, -0.215, 0.026))
finish("Lock_Iron", each(merge(lock)), "iron", 42)

hole = [(0.085 * math.sin(a), 0.085 * math.cos(a) + 0.05) for a in [math.radians(d) for d in range(-140, 141, 20)]]
hole += [(0.062, -0.17), (-0.062, -0.17)]
finish("Lock_Dark", plate([(x, y + KY) for x, y in hole], -0.20, -0.2185, 0.001, 0, 0.5), "dark", 30)

# ======================================================================================================================
# THE RING
# ======================================================================================================================
def boss(u, v):
    a = u * math.tau
    leaf = 0.5 + 0.5 * math.cos(a * 8)
    r = [0.27, 0.275, 0.235, 0.15, 0.11, 0.075, 0.012]
    z = [0.0, -0.045, -0.075, -0.080, -0.125, -0.165, -0.180]
    i = min(int(v * 6), 5)
    k = v * 6 - i
    rr, zz = r[i] + (r[i + 1] - r[i]) * k, z[i] + (z[i + 1] - z[i]) * k
    rr *= 1 + (0.13 * leaf if rr > 0.16 else 0)                                                              # its edge cut into eight leaves
    return V((rr * math.cos(a), rr * math.sin(a), zz))


pull = [grid_surface(boss, 48, 12, closed_u=True, cap=True)]
eye = [(0.0, -0.075 * math.cos(a) + 0.0, -0.215 - 0.075 * math.sin(a)) for a in [i / 14 * math.tau for i in range(15)]]
pull.append(tube(eye, [0.028] * 15, 7, cap=False))
RR = 0.36
ring = []
for i in range(41):                                                                                          # it hangs from the eye, leaning on the door with its foot
    a = i / 40 * math.tau
    ring.append((RR * math.sin(a), -0.075 - RR + RR * math.cos(a), -0.215 + 0.115 * (1 - math.cos(a)) / 2))
pull.append(tube(ring, [0.040 + 0.016 * max(0, -math.cos(i / 40 * math.tau)) ** 3 + 0.004 * math.sin(i * 1.7) for i in range(41)], 9, cap=False))
for a in (2.62, 3.66):                                                                                      # two beads where a hand takes it
    c = V((RR * math.sin(a), -0.075 - RR + RR * math.cos(a), -0.215 + 0.115 * (1 - math.cos(a)) / 2))
    d = V((math.cos(a), -math.sin(a), 0))
    pull.append(cyl(c - d * 0.035, c + d, [(0, 0.045), (0.015, 0.068), (0.055, 0.068), (0.07, 0.045)], 10))
finish("Pull_Iron", each(merge(pull)), "iron", 42)


# ======================================================================================================================
# THE STRAPS
# ======================================================================================================================
def strap(L, name):
    a, b = 0.20, 0.095                                                                                       # half as wide at the hinge, at the neck of the leaves
    n = L - 0.52
    # half its width at each place along it: it narrows to a neck, then three leaves, one each side and a long one
    seed = V((uni(0, 40), 0, 0))
    line = [(n * i / 14, a + (b - a) * i / 14 + 0.010 * noise.noise(V((i * 0.7, 0, 0)) + seed)) for i in range(14)] + [(n, b)]
    line += [(n + 0.018, 0.165), (n + 0.035, 0.225), (n + 0.075, 0.268), (n + 0.12, 0.272), (n + 0.16, 0.245), (n + 0.19, 0.19), (n + 0.205, 0.13), (n + 0.235, 0.092),
             (n + 0.27, 0.098), (n + 0.32, 0.118), (n + 0.37, 0.110), (n + 0.42, 0.08), (n + 0.47, 0.045), (L, 0.004)]
    top, bev = -0.085, 0.030

    def across(x, w):
        c = min(bev, w * 0.45)
        return [(-w, 0), (-w, top + bev), (-w + c * 0.35, top + bev * 0.3), (-w + c, top), (-w + c * 1.4, top), (w - c * 1.4, top), (w - c, top), (w - c * 0.35, top + bev * 0.3), (w, top + bev), (w, 0)]
    bm = bmesh.new()
    rows = [[bm.verts.new(B((x, y, z))) for y, z in across(x, w)] for x, w in line]
    for p, q in zip(rows, rows[1:]):
        for i in range(len(p)):
            j = (i + 1) % len(p)
            bm.faces.new((p[i], p[j], q[j], q[i]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    st = [bm]
    st.append(cyl((-0.02, -0.34, -0.05), (-0.02, 1, -0.05), [(0, 0.05), (0.03, 0.105), (0.05, 0.125), (0.20, 0.125), (0.215, 0.105), (0.23, 0.125), (0.45, 0.125), (0.465, 0.105), (0.48, 0.125), (0.63, 0.125), (0.65, 0.105), (0.68, 0.05)], 14))
    k = max(3, round(n / 0.62))
    for i in range(k):
        x = 0.30 + (n - 0.42) * i / (k - 1)
        st.append(nail(x, uni(-.012, .012), -0.085, 0.062))
    for (x, y) in ((n + 0.085, 0.19), (n + 0.085, -0.19), (n + 0.35, 0.0)):
        st.append(nail(x, y, -0.085, 0.036))
    finish(name, each(merge(st)), "iron", 42)


strap(3.4, "Strap_A")
strap(2.1, "Strap_B")
finish("Studs_Iron", each(merge([nail(-1.4 + 0.7 * i, -0.75 + 0.5 * j, 0.0, 0.068) for i in range(5) for j in range(4)])), "iron", 42)

# ======================================================================================================================
# THE KEY
# ======================================================================================================================
bow = []
for i in range(37):
    a = i / 36 * math.tau
    r = 0.15 * (1 + 0.16 * math.cos(3 * a))
    bow.append((0.0, r * math.sin(a), -0.80 - r * math.cos(a)))
key = [tube(bow, [0.028] * 37, 7, cap=False),
       cyl((0, 0, -0.655), (0, 0, 1), [(0, 0.04), (0.02, 0.062), (0.06, 0.062), (0.08, 0.036), (0.13, 0.036), (0.15, 0.052), (0.19, 0.052), (0.21, 0.034), (0.80, 0.032), (0.83, 0.022)], 10)]
for z0, z1, d in ((-0.02, 0.05, 0.19), (0.07, 0.13, 0.15), (0.01, 0.10, 0.10)):
    key.append(box((0, -d / 2, (z0 + z1) / 2), (0.036, d, z1 - z0)))
kb = merge(key)
transform(kb, lambda p: p + V((0, KY + 0.045, 0)))
finish("Key_Iron", each(kb), "iron", 40)

# a piece of door, for the pictures only
door = [box((-1.72 + 0.69 * i, 0, 0.12), (0.66, 7.4, 0.24)) for i in range(6)]
finish("Show_Wood", merge(door), "wood", 30)

markers("Doors", M["marker"])
for ob in made:
    ob.data.calc_loop_triangles()
    d = ob.dimensions
    print("%-14s tris %5d  size %.2f %.2f %.2f" % (ob.name, len(ob.data.loop_triangles), d.x, d.z, d.y))
shown = [o for o in made if o.name == "Show_Wood"]
for o in shown:
    o.hide_set(True)
bpy.ops.object.select_all(action="SELECT")
for o in shown:
    o.select_set(False)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "doors.glb"), export_format="GLB", export_apply=True, export_animations=False, use_selection=True)
for o in shown:
    o.hide_set(False)
if len(argv) < 2 or argv[1] != "none":
    show = sheets(OUT, ("Doors_M0", "Doors_MX", "Doors_MY"))
    spread = [("Show_Wood", (0, 3.7, 0), 0), ("Strap_A", (-2.0, 6.2, 0), 0), ("Strap_A", (-2.0, 1.2, 0), 0), ("Lock_Iron", (1.25, 3.6, 0), 0), ("Lock_Dark", (1.25, 3.6, 0), 0),
              ("Key_Iron", (1.25, 3.6, 0), 0), ("Pull_Iron", (0.05, 4.0, 0), 0), ("Studs_Iron", (0, 5.1, 0), 0), ("Studs_Iron", (0, 2.3, 0), 0)]
    show("door", spread, (-2.6, 4.6, -8.2), (0, 3.7, 0), (1300, 1300), lens=34)
    show("lock", spread, (-0.2, 4.1, -3.4), (0.75, 3.65, 0), (1500, 1000), lens=36)
print("DONE", len(made))
