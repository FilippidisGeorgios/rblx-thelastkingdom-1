"""
make_shapes.py - the grey shapes of the weapons for the Equipment page (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_shapes.py -- <out_dir>

The developer, 2026-12-26: a list of squares, one per weapon, "with a grey shape of the weapon"; some with a padlock. Each is
modelled and rendered in ONE grey with a soft light (a shape, not a picture of the thing), on nothing, and all six are laid in one
sheet of 3 x 2 cells of 320 (shapes.png, 960 x 640): sword, bow, shield / axe, mace, lock. Client/UI/Icons shows a cell of it.
"""
import bpy, bmesh, sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from craft import *  # noqa

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else os.path.join(os.getcwd(), "shapes_out"))
os.makedirs(OUT, exist_ok=True)
sin, cos, tau, pi = math.sin, math.cos, math.tau, math.pi
CELL = 320


def lathe_x(profile, seg=18, sz=1.0):
    def f(u, v):
        i = v * (len(profile) - 1)
        k = min(int(i), len(profile) - 2)
        x = profile[k][0] + (profile[k + 1][0] - profile[k][0]) * (i - k)
        r = profile[k][1] + (profile[k + 1][1] - profile[k][1]) * (i - k)
        return V((x, r * sin(tau * u), -r * cos(tau * u) * sz))
    return grid_surface(f, seg, len(profile) - 1, closed_u=True, cap=True)


def slab(pts, thick, bev):
    return prism(pts, -thick / 2, thick / 2, bev)


def smooth(points, n=6):
    p = [V((x, y, 0)) for x, y in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
        for k in range(n):
            t = k / n
            q = 0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            out.append((q.x, q.y))
    out.append((p[-2].x, p[-2].y))
    return out


def sword():
    w = lambda u: 0.27 * (1 - 0.25 * u) * (1 if u < 0.8 else max(0.0, 1 - ((u - 0.8) / 0.2) ** 1.5))
    guard = [V((0.14 * (abs(s) / 0.95) ** 2.2, s, 0)) for s in [-0.95 + 1.9 * k / 14 for k in range(15)]]
    return [blade(0.05, 4.3, w, lambda u: 0.07 * (1 - 0.4 * u), lambda u: 0.55 * max(0, 1 - u / 0.7), 40),
            tube(guard, [0.13 - 0.04 * abs(k - 7) / 7 for k in range(15)], 10),
            lathe_x([(-1.05, 0.12), (-0.6, 0.15), (-0.08, 0.12)]), ball((-1.24, 0, 0), 0.25, 16, (1, 1, 0.8))]


def bow():
    line = smooth([(2.45, 0.02), (2.2, 0.36), (1.75, 0.3), (1.1, -0.12), (0.5, -0.32), (0, -0.26), (-0.5, -0.32), (-1.1, -0.12), (-1.75, 0.3), (-2.2, 0.36), (-2.45, 0.02)], 8)
    pts = [V((x, y, 0)) for x, y in line]
    r = [0.06 + 0.1 * max(0, 1 - abs(p.x) / 2.5) for p in pts]
    return [tube(pts, r, 10), tube([V((-0.36, -0.28, 0)), V((0, -0.26, 0)), V((0.36, -0.28, 0))], [0.19, 0.2, 0.19], 12),
            tube([V((-2.2, 0.42, 0)), V((2.2, 0.42, 0))], [0.032, 0.032], 6)]


def shield():
    half = smooth([(0.0, 2.02), (0.75, 1.92), (1.36, 1.62), (1.42, 0.9), (1.3, 0.1), (1.0, -0.8), (0.5, -1.6), (0.0, -2.1)], 6)
    out = half + [(-x, y) for x, y in reversed(half[1:-1])]
    edge = [V((x, y, -0.1)) for x, y in out + out[:1]]
    inner = [(x * 0.86, y * 0.87) for x, y in out]
    bar = lambda a, b, r: tube([V(a), V(b)], [r, r], 8)
    return [slab(list(reversed(out)), 0.18, 0.04), tube(edge, [0.13] * len(edge), 8, cap=False), slab(list(reversed(inner)), 0.36, 0.1),
            ball((0, 0.35, -0.2), 0.42, 24, (1, 1, 0.55)), bar((0, 1.6, -0.2), (0, -1.55, -0.2), 0.07), bar((-1.1, 0.35, -0.2), (1.1, 0.35, -0.2), 0.07)]


def axe():
    head = smooth([(1.02, 0.14), (1.0, 0.5), (0.72, 1.05), (0.3, 1.5)], 6) + smooth([(0.42, 1.56), (1.1, 1.72), (1.8, 1.62), (2.35, 1.3)], 6) + smooth([(2.3, 1.18), (1.95, 0.75), (1.72, 0.4), (1.68, 0.14)], 6)
    poll = [(1.02, 0.16), (1.68, 0.16), (1.62, -0.42), (1.08, -0.42)]
    return [lathe_x([(-2.5, 0.1), (-2.42, 0.16), (-1.2, 0.13), (1.9, 0.12), (2.0, 0.06)]), slab(head, 0.2, 0.09), slab(list(reversed(poll)), 0.34, 0.06),
            lathe_x([(-2.0, 0.17), (-1.1, 0.165)])]


def mace():
    p = [lathe_x([(-2.5, 0.13), (-2.38, 0.2), (-2.26, 0.12), (1.0, 0.11)]), lathe_x([(-2.1, 0.165), (-1.1, 0.16)]), lathe_x([(-1.06, 0.2), (-0.98, 0.2)]),
         lathe_x([(0.86, 0.2), (0.98, 0.24), (1.1, 0.17), (2.1, 0.17), (2.2, 0.22), (2.45, 0.1), (2.62, 0.0)])]
    for k in range(6):                                                                                        # six flanges round the head
        a = tau * k / 6 + 0.26
        out = [(1.06, 0.1), (1.16, 0.42), (1.55, 0.74), (1.8, 0.7), (2.12, 0.36), (2.16, 0.1)]
        bm = slab(out, 0.09, 0.025)
        p.append(transform(bm, lambda q, a=a: V((q.x, q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a)))))
    return p


def lock():
    body = smooth([(-1.0, 0.1), (-1.05, -0.6), (-0.95, -1.35), (-0.5, -1.62), (0, -1.68), (0.5, -1.62), (0.95, -1.35), (1.05, -0.6), (1.0, 0.1)], 5)
    bow_ = [V((-0.68, -0.1, 0)), V((-0.68, 0.7, 0))] + [V((-0.68 * cos(pi * k / 12), 0.7 + 0.68 * sin(pi * k / 12), 0)) for k in range(1, 12)] + [V((0.68, 0.7, 0)), V((0.68, -0.1, 0))]
    face = slab(body, 0.7, 0.12)
    return [face, tube(bow_, [0.17] * len(bow_), 12), "hole"]


def render(name, build, turn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    grey = material("grey", srgb(168, 170, 174), 0.0, 0.55)
    dark = material("dark", srgb(26, 27, 30), 0.0, 0.9)
    parts = build()
    hole = "hole" in parts
    ob = new_obj(name, right_way(merge([p for p in parts if p != "hole"])), grey)
    ob.data.set_sharp_from_angle(angle=math.radians(35))
    obs = [ob]
    if hole:                                                                                                  # the keyhole
        obs.append(new_obj("hole", merge([ball((0, -0.68, -0.34), 0.25, 18, (1, 1, 0.3)), slab([(-0.09, -0.7), (0.09, -0.7), (0.16, -1.2), (-0.16, -1.2)], 0.8, 0)]), dark))
    sc = bpy.context.scene
    root = bpy.data.objects.new("root", None)
    sc.collection.objects.link(root)
    for o in obs:
        o.parent = root
    # (the weapon's own +X turned to the upper right; its front, -Z, to the eye)
    root.rotation_euler = (0, math.radians(-turn), 0)
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    lo = V((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = V((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    mid = (lo + hi) / 2
    cd = bpy.data.cameras.new("cam")
    cd.type, cd.ortho_scale = "ORTHO", max(hi.x - lo.x, hi.z - lo.z) * 1.1
    cam = bpy.data.objects.new("cam", cd)
    sc.collection.objects.link(cam)
    # our front (-Z) is Blender's +Y: the eye stands there
    cam.location = mid + V((0, 20, 0))
    cam.rotation_euler = (math.radians(90), 0, math.radians(180))
    sc.camera = cam
    for loc, e, s in (((5, 9, 8), 1500, 4), ((-7, 8, -3), 420, 5)):
        ld = bpy.data.lights.new("l", "AREA")
        ld.energy, ld.size = e, s
        l = bpy.data.objects.new("l", ld)
        l.location = mid + V(loc)
        l.rotation_euler = (mid - l.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.2, 0.2, 0.21, 1)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = CELL
    sc.render.filepath = os.path.join(OUT, f"shape_{name}.png")
    bpy.ops.render.render(write_still=True)


WHAT = [("sword", sword, 135), ("bow", bow, 135), ("shield", shield, 0), ("axe", axe, 135), ("mace", mace, 135), ("lock", lock, 0)]
for name, build, turn in WHAT:
    render(name, build, turn)
import numpy as np
W, H = CELL * 3, CELL * 2
sheet = np.zeros((H, W, 4), dtype=np.float32)
for k, (name, _, _) in enumerate(WHAT):
    im = bpy.data.images.load(os.path.join(OUT, f"shape_{name}.png"))
    a = np.array(im.pixels[:], dtype=np.float32).reshape(CELL, CELL, 4)
    x, y = (k % 3) * CELL, (1 - k // 3) * CELL                                                                 # Blender's pictures start at the bottom
    sheet[y:y + CELL, x:x + CELL] = a
    bpy.data.images.remove(im)
    os.remove(os.path.join(OUT, f"shape_{name}.png"))
im = bpy.data.images.new("sheet", W, H, alpha=True)
im.pixels = sheet.ravel().tolist()
im.filepath_raw = os.path.join(OUT, "shapes.png")
im.file_format = "PNG"
im.save()
print("DONE", W, H)
