"""
craft.py - the joiner's and the digger's tools for the models of the areas (Blender 5.x): hewn timbers, turned rods, coils of
rope, stones, heaps of earth. Used by make_wards.py, make_garth.py and make_vault.py; meshlib.py stands under it (axes, tubes, surfaces).

A script fills M with its materials (M.update({...})), builds with these, and calls finish(name, bm, material) for every
object; the objects stand in `made`. All coordinates are Roblox axes, one unit is one stud.
"""
import bpy, bmesh, math, random, os
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

V = Vector
M = {}
made = []


def right_way(bm):
    """
    Every loose piece with its faces to the outside. Roblox draws a face from its front only, and what is wrong here cannot
    be seen in Blender, which draws both (the garden's beds were not there, 2026-12-25; check_faces.py measures it):
    a closed piece by its own volume; an open sheet that lies (earth, cloth, a page) looks up; any other, out from its middle.
    """
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    up = B((0, 1, 0))
    seen = set()
    for f in list(bm.faces):
        if f in seen:
            continue
        isle, stack = [], [f]
        seen.add(f)
        shut = True
        while stack:
            g = stack.pop()
            isle.append(g)
            for e in g.edges:
                if len(e.link_faces) != 2:
                    shut = False
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        area = sum(g.calc_area() for g in isle) or 1e-9
        lean = sum(g.normal.dot(up) * g.calc_area() for g in isle) / area
        if not shut and abs(lean) > 0.3:
            wrong = lean < 0
        else:
            mid = sum((g.calc_center_median() * g.calc_area() for g in isle), V((0, 0, 0))) / area
            wrong = sum((g.calc_center_median() - mid).dot(g.normal) * g.calc_area() for g in isle) < 0
        if wrong:
            bmesh.ops.reverse_faces(bm, faces=isle)
    return bm


def finish(name, bm, mat, angle=38, smooth=True):
    right_way(bm)
    ob = new_obj(name, bm, M[mat], smooth)
    ob.data.validate()
    if smooth:
        ob.data.set_sharp_from_angle(angle=math.radians(angle))
    made.append(ob)
    return ob


def each(bm):
    """turns every loose piece of a merged mesh the right way out by its own volume"""
    seen = set()
    for f in bm.faces:
        if f in seen:
            continue
        isle, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            isle.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        vol = 0.0
        for g in isle:
            vs = [v.co for v in g.verts]
            for i in range(1, len(vs) - 1):
                vol += vs[0].dot(vs[i].cross(vs[i + 1])) / 6
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isle)
    return bm


def timber(a, b, w0, h0, w1=None, h1=None, up=(0, 1, 0), bev=0.05, n=6, worn=0.02, spin=0.0):
    """a hewn timber from a to b: w across, h along `up`; its faces wander a little, its edges are taken off"""
    a, b = V(a), V(b)
    w1, h1 = w1 or w0, h1 or h0
    d = (b - a).normalized()
    up = V(up)
    if abs(d.dot(up)) > 0.98:
        up = V((0, 0, 1))
    s = d.cross(up).normalized()
    u = s.cross(d).normalized()
    if spin:
        r = Matrix.Rotation(spin, 3, d)
        s, u = r @ s, r @ u
    bm = bmesh.new()
    rows = []
    seed = V((random.uniform(0, 50), random.uniform(0, 50), random.uniform(0, 50)))
    for i in range(n + 1):
        t = i / n
        w, h = (w0 + (w1 - w0) * t) / 2, (h0 + (h1 - h0) * t) / 2
        c = min(bev, w * 0.6, h * 0.6)
        prof = [(-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c)]
        p = a.lerp(b, t)
        ring = []
        for (x, y) in prof:
            q = p + s * x + u * y
            k = noise.noise(q * 0.9 + seed) * worn * 2.4 + noise.noise(q * 3.1 + seed) * worn
            ring.append(bm.verts.new(B(q + (s * (1 if x > 0 else -1) + u * (1 if y > 0 else -1)) * k)))
        rows.append(ring)
    for i in range(n):
        for k in range(8):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 8], rows[i + 1][(k + 1) % 8], rows[i + 1][k]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def cyl(a, b, prof, seg=10, spin=0.0):
    """revolves (t along the axis in studs, radius) about the line from a toward b"""
    a, b = V(a), V(b)
    d = (b - a).normalized()
    u = d.cross(V((0, 1, 0)) if abs(d.y) < 0.9 else V((1, 0, 0))).normalized()
    v = d.cross(u)
    bm = bmesh.new()
    rows = [[bm.verts.new(B(a + d * t + (u * math.cos(k / seg * math.tau + spin) + v * math.sin(k / seg * math.tau + spin)) * r)) for k in range(seg)] for t, r in prof]
    for i in range(len(rows) - 1):
        for k in range(seg):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % seg], rows[i + 1][(k + 1) % seg], rows[i + 1][k]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def rod(a, b, r, seg=8, end=None):
    L = (V(b) - V(a)).length
    e = end if end is not None else r * 0.25
    return cyl(a, b, [(0, r - e), (e, r), (L - e, r), (L, r - e)], seg)


def peg(at, d, r=0.09, out=0.09):
    d = V(d).normalized()
    return cyl(V(at) - d * 0.05, V(at) + d, [(0, r), (0.05 + out * 0.6, r), (0.05 + out, r * 0.6)], 7)


def coil(centre, axis, r, wide, turns, thick=0.07, seg=6, per=14, oval=(1, 1), hint=None):
    """rope wound round an axis; `oval` stretches the ring along the two directions across it"""
    axis = V(axis).normalized()
    u = V(hint).normalized() if hint else (axis.cross(V((0, 1, 0)) if abs(axis.y) < 0.9 else V((1, 0, 0)))).normalized()
    v = axis.cross(u)
    pts = []
    n = int(turns * per)
    for k in range(n + 1):
        a = k / per * math.tau
        pts.append(V(centre) + axis * (wide * (k / n - 0.5)) + u * math.cos(a) * r * oval[0] + v * math.sin(a) * r * oval[1])
    return tube(pts, [thick] * len(pts), seg)


def collar(c, hx, hz, tall=0.26, t=0.06):
    """a flat iron band round a square post"""
    cx, y, cz = c
    out = []
    for (x0, z0), (x1, z1) in (((-hx, -hz), (hx, -hz)), ((hx, -hz), (hx, hz)), ((hx, hz), (-hx, hz)), ((-hx, hz), (-hx, -hz))):
        d = V((x1 - x0, 0, z1 - z0)).normalized() * (t / 2)
        out.append(timber(V((cx + x0, y, cz + z0)) - d, V((cx + x1, y, cz + z1)) + d, t, tall, bev=0.012, n=1, worn=0))
    return out


def prism(pts, z0, z1, bev=0.05, jit=0.0):
    """an outline in (x, y), front at z0 (toward -Z), its edges taken off"""
    bm = bmesh.new()
    f = [bm.verts.new(B((x + random.uniform(-jit, jit), y + random.uniform(-jit, jit), z0))) for x, y in pts]
    b = [bm.verts.new(B((R(v.co).x + random.uniform(-jit, jit) * 0.6, R(v.co).y + random.uniform(-jit, jit) * 0.6, z1))) for v in f]
    ff = bm.faces.new(f)
    bf = bm.faces.new(list(reversed(b)))
    for i in range(len(f)):
        j = (i + 1) % len(f)
        bm.faces.new((f[j], f[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bev:
        edges = list({e for g in (ff, bf) for e in g.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bev, segments=2, affect="EDGES", clamp_overlap=True)
    return bm


def rock(c, r, squash=(1, 1, 1), sub=2, rough=0.22, flat=False):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    seed = V((random.uniform(0, 90), random.uniform(0, 90), random.uniform(0, 90)))
    for v in bm.verts:
        p = V(v.co)
        k = 1 + noise.noise(p * 1.3 + seed) * rough + noise.noise(p * 3.2 + seed) * rough * 0.35
        q = V((p.x * squash[0], p.y * squash[1], p.z * squash[2])) * r * k
        v.co = B(q + V(c))
    return bm


def chunk(r, n, seed, squash=(1, 0.8, 1), bev=0.05):
    """a piece of ore as the hammer left it: flat broken faces, no round ones. Lies on y = 0"""
    random.seed(seed)
    bm = bmesh.new()
    for _ in range(n):
        d = V((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized() * r * random.uniform(0.78, 1.05)
        bm.verts.new(B(V((d.x * squash[0], d.y * squash[1], d.z * squash[2]))))
    res = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=list({g for g in res["geom_interior"] + res["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bev:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev * r, segments=1, affect="EDGES", clamp_overlap=True)
    low = min(R(v.co).y for v in bm.verts)
    return transform(bm, lambda p: p - V((0, 1, 0)) * (low + 0.06 * r))


def hoop(c, r0, r1, half, n=30, wob=0.0):
    """a wheel's rim: square in section, round the X axis"""
    cx, cy, cz = c

    def f(u, v):
        a = u * math.tau
        r, x = ((r0, -half), (r1, -half), (r1, half), (r0, half), (r0, -half))[int(round(v * 4))]
        r += wob * noise.noise(V((math.cos(a) * 2, math.sin(a) * 2, r)))
        return V((cx + x, cy + math.sin(a) * r, cz + math.cos(a) * r))
    return grid_surface(f, n, 4, closed_u=True, cap=False)


def heap(w, l, h, seed, nu=34, nv=12, sag=0.0):
    """earth thrown up by a spade: steep where it was cut, uneven on top, lumps in it. Its skirt goes under the ground."""
    s = V((seed * 13.1, seed * 7.7, seed * 3.3))

    def f(u, v):
        a = u * math.tau
        r = v
        ca, sa = math.cos(a), math.sin(a)
        p = 2.6                                                                       # a grave's own shape: a rounded oblong
        k = (abs(ca) ** p + abs(sa) ** p) ** (-1 / p)
        x, z = ca * k * r * w / 2, sa * k * r * l / 2
        q = V((x, 0, z))
        edge = 1 + noise.noise(q * 0.8 + s) * 0.13
        x, z = x * edge, z * edge
        t = 1 - r
        y = h * (1 - (1 - min(1, t * 1.25)) ** 2.3)
        y *= 1 + noise.noise(q * 0.7 + s) * 0.34
        y += (noise.noise(q * 1.9 + s) * 0.26 + noise.noise(q * 4.6 + s) * 0.20 + noise.noise(q * 9.7 + s) * 0.09) * min(1, t * 5)
        y -= sag * math.exp(-(z / (l * 0.22)) ** 2) * min(1, t * 2)
        if r > 0.985:
            y = -0.35
        return V((x, y, z))
    return grid_surface(f, nu, nv, closed_u=True, cap=False)


def lumps(w, l, n, small, big, y=0.0):
    out = []
    for _ in range(n):
        a = random.uniform(0, math.tau)
        k = random.uniform(0.80, 1.12)
        r = random.uniform(small, big)
        out.append(rock((math.cos(a) * w / 2 * k, y + r * 0.2, math.sin(a) * l / 2 * k), r, (1, 0.7, random.uniform(0.8, 1.2)), 1, 0.5))
    return out


def onto(w, l, h, n):
    """clods that stayed on the heap"""
    out = []
    for _ in range(n):
        a, r = random.uniform(0, math.tau), random.uniform(0.15, 0.85)
        x, z = math.cos(a) * r * w / 2, math.sin(a) * r * l / 2
        k = random.uniform(0.13, 0.30)
        out.append(rock((x, h * (1 - r ** 2.2) * 0.92 - k * 0.2, z), k, (1, 0.8, random.uniform(0.8, 1.3)), 1, 0.7))
    return out


def sheets(out, hidden):
    """a floor, three lamps and a camera; gives back show(name, spread, eye, at), which photographs a few of the objects"""
    sc = bpy.context.scene
    for n in hidden:
        bpy.data.objects[n].hide_render = True
    bpy.ops.mesh.primitive_plane_add(size=400)
    floor = bpy.context.object
    floor.data.materials.append(material("floor", srgb(74, 70, 66), 0, 0.95))
    for loc, e, s in (((-14, 22, 22), 9000, 6), ((20, 16, 12), 4500, 6), ((4, -20, 16), 3500, 8)):
        l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = s
        o = bpy.data.objects.new("l", l); o.location = loc; sc.collection.objects.link(o)
        o.rotation_euler = (Vector((0, 0, 3)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    wld = bpy.data.worlds.new("w"); sc.world = wld; wld.use_nodes = True
    next(n for n in wld.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.25, 0.27, 0.32, 1)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 40
    sc.render.image_settings.file_format = "JPEG"
    sc.view_settings.view_transform = "Standard"

    def show(name, spread, eye, at, res=(1500, 850), lens=30):
        """spread: {object: (position, turn about Y in degrees, tilt)}; everything else is hidden"""
        for ob in made:
            ob.hide_render = True
            ob.matrix_world = Matrix.Identity(4)
        extra = []
        for key, pos, turn in spread:
            for ob in [m for m in made if m.name == key or m.name.startswith(key + "_")]:
                o = ob if ob.hide_render else ob.copy()
                if o is not ob:
                    sc.collection.objects.link(o)
                    extra.append(o)
                o.hide_render = False
                o.matrix_world = Matrix.Translation(B(pos)) @ (turn if isinstance(turn, Matrix) else Matrix.Rotation(math.radians(turn), 4, "Z"))
        cam.location = B(eye)
        cam.rotation_euler = (B(at) - B(eye)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        sc.render.resolution_x, sc.render.resolution_y = res
        sc.render.filepath = os.path.join(out, "sheet_" + name + ".jpg")
        bpy.ops.render.render(write_still=True)
        for o in extra:
            bpy.data.objects.remove(o, do_unlink=True)
    return show
