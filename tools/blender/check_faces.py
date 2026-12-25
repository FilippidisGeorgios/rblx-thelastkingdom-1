"""
check_faces.py: which pieces of a .glb are inside out. Roblox draws a face from its front only, so a sheet whose faces look
down is not there when one looks at it from above (the garden's beds, 2026-12-25: nobody saw it in Blender, which draws both).

    blender -b --factory-startup -P tools/blender/check_faces.py -- assets/Models/garth/garth.glb [more.glb ...]

For every loose island of every piece: rays are sent in from all round; a face met first from behind counts against it.
It prints the pieces with more than 2% of such hits, with the way most of the wrong faces look. Hoops without their cask, a
strip of leather without its boards and leaves (one face thick, `DoubleSided` in the place) are printed too: read the name.
"""
import sys, math
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

files = sys.argv[sys.argv.index("--") + 1:]
bad = 0
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    n = 0
    for o in sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name):
        if o.name.startswith("_") or "_M0" in o.name or "_MX" in o.name or "_MY" in o.name:
            continue
        n += 1
        me = o.data
        verts = [v.co.copy() for v in me.vertices]
        tree = BVHTree.FromPolygons(verts, [tuple(p.vertices) for p in me.polygons])
        lo = Vector([min(v[i] for v in verts) for i in range(3)])
        hi = Vector([max(v[i] for v in verts) for i in range(3)])
        c, r = (lo + hi) / 2, max((hi - lo).length / 2, 1e-4)
        hits = wrong = 0
        lean = Vector()
        for i in range(60):
            # points spread evenly over a sphere, each a little field of parallel rays
            y = 1 - 2 * (i + 0.5) / 60
            a = i * 2.399963
            d = Vector((math.cos(a) * math.sqrt(1 - y * y), math.sin(a) * math.sqrt(1 - y * y), y))
            s = d.orthogonal().normalized()
            t = d.cross(s)
            for j in range(9):
                for k in range(9):
                    p = c + d * r * 2 + (s * (j - 4) / 4.5 + t * (k - 4) / 4.5) * r
                    at, normal, _, _ = tree.ray_cast(p, -d)
                    if at is not None:
                        hits += 1
                        if normal.dot(d) < -0.02:
                            wrong += 1
                            lean += normal
        if hits and wrong / hits > 0.02:
            bad += 1
            l = lean.normalized()
            if l.z > 0.85:                         # only from below: a sheet that lies on something (glTF's up is Blender's Z)
                bad -= 1
                continue
            print("WRONG %-22s %-22s %4.0f%% of %d  faces look (%.1f %.1f %.1f)" % (f.replace("\\", "/").split("/")[-1], o.name, 100 * wrong / hits, hits, l.x, l.y, l.z))
    print("CHECKED", f, n, "pieces")
print("INSIDE OUT", bad)
