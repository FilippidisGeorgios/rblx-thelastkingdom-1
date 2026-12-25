"""
make_worn.py - what the scribe of area 9 wears on his head (Blender 5.x, headless).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_worn.py -- <out_dir> [assets/Models/heads/living.glb]

A soft wool cap with a rolled edge, sunk on one side after forty years, and spectacles as they were first made: two round
frames of bone, each with an arm, held together by one rivet over the nose. Before this: a flattened ball and two grey
discs over his eyes. In the frame of a kit head (tools/blender/make_heads.py: origin in the middle of the skull, -Z the
face), so tools/zombie/Kit puts them on with the head's own pivot and scale. With living.glb given, a picture of them on
the elder's head is written next to the model.
"""
import bpy, bmesh, sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from meshlib import *  # noqa
from mathutils import Vector, Matrix, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0])
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
M = {
    "cloth": material("cloth", srgb(58, 60, 70), 0, 0.95),
    "bone": material("bone", srgb(168, 150, 112), 0, 0.5),
    "glass": material("glass", srgb(190, 205, 200), 0, 0.05),
    "marker": material("marker", (1, 0, 1), 0, 1),
}
made = []


def finish(name, bm, mat, angle=60):
    ob = new_obj(name, bm, M[mat])
    ob.data.validate()
    ob.data.set_sharp_from_angle(angle=math.radians(angle))
    made.append(ob)


# --- the cap: from its edge (v=0) up over the crown to the middle (v=1) ------------------------------------------------
def cap(u, v):
    a = u * math.tau                       # 0 at the back (+Z), half way at the face
    s, c = math.sin(a), math.cos(a)
    # the edge: above the brows in front, low on the nape behind
    y0 = 0.165 + 0.055 * c * -1 - 0.10 * max(0, c) ** 1.5
    rx, rz = 0.468, 0.548
    if v < 0.55:                            # up and out: the soft bag bulges over the roll
        t = v / 0.55
        out = 1.0 + 0.155 * math.sin(t * math.pi * 0.62)
        y = y0 + 0.26 * t ** 1.2
    else:                                   # over, to the button in the middle, which has sunk
        t = (v - 0.55) / 0.45
        out = (1.0 + 0.155 * math.sin(math.pi * 0.62)) * math.cos(t * math.pi / 2) ** 0.85
        y = y0 * (1 - t) + 0.17 * t + 0.26 + 0.150 * math.sin(t * math.pi / 2) - 0.045 * t ** 6
    n = noise.noise(Vector((s * 2.1, c * 2.1, v * 3.0)))
    fold = 0.018 * math.sin(a * 9 + 2.4 * n) * math.sin(v * math.pi) ** 1.2          # gathered at the roll and at the button
    out += (0.05 * n * v + fold) * min(1, (1 - v) * 6)                                # nothing left of either in the middle
    side = 0.055 * v * (1 - 0.3 * v)                                                  # it hangs to his left
    y -= (0.075 * v * max(0, -s) - 0.016 * n) * min(1, (1 - v) * 4)
    return Vector((rx * out * s - side, y, rz * out * c + 0.012))


bag = grid_surface(cap, 40, 16, closed_u=True)
rim = [bm_e for bm_e in bag.edges if len(bm_e.link_faces) == 1]
top = [e for e in rim if min(R(v.co).y for v in e.verts) > 0.40]
bmesh.ops.holes_fill(bag, edges=top)
bmesh.ops.recalc_face_normals(bag, faces=bag.faces)
if sum(f.normal.z * f.calc_area() for f in bag.faces) < 0:
    bmesh.ops.reverse_faces(bag, faces=bag.faces)
roll = []
for i in range(41):
    a = i / 40 * math.tau
    p = cap(i / 40 % 1.0, 0.0)
    n = noise.noise(Vector((math.sin(a) * 3, math.cos(a) * 3, 5)))
    roll.append(Vector((p.x * 1.03, p.y + 0.012 + 0.012 * n, p.z * 1.03)))
finish("Worn_Cap", merge([bag, tube(roll[:-1] + [roll[0]], [0.056 + 0.010 * noise.noise(Vector((i * 0.7, 2, 3))) for i in range(40)] + [0.056], 9, cap=False),
                          ball((-0.038, 0.548, 0.012), 0.036, 8, (1, 0.6, 1))]), "cloth", 75)

# --- the spectacles --------------------------------------------------------------------------------------------------
EX, EY, EZ, ER = 0.150, 0.022, -0.468, 0.108
WRAP = math.radians(9)                     # the frames follow the face a little


def eyeframe(s):
    c = Vector((s * EX, EY, EZ))
    x = Vector((math.cos(WRAP), 0, s * math.sin(WRAP)))
    y = Vector((0, 1, 0))
    return c, x, y


rims, glass = [], []
rivet = Vector((0, EY + 0.105, EZ - 0.040))
for s in (-1, 1):
    c, x, y = eyeframe(s)
    ring = [c + (x * math.cos(a) + y * math.sin(a)) * ER for a in [i / 28 * math.tau for i in range(29)]]
    rims.append(tube(ring, [0.0135] * 29, 7, cap=False))
    st = c + (x * -s * math.cos(0.85) + y * math.sin(0.85)) * ER
    rims.append(tube([st, st.lerp(rivet, 0.5) + Vector((0, 0.018, -0.006)), rivet + Vector((s * 0.004, 0, 0.006 * s))], [0.013, 0.012, 0.017], 7))
    n = x.cross(y)
    bm = bmesh.new()
    fr = [bm.verts.new(B(c + (x * math.cos(a) + y * math.sin(a)) * (ER - 0.006) + n * 0.003)) for a in [i / 24 * math.tau for i in range(24)]]
    bk = [bm.verts.new(B(c + (x * math.cos(a) + y * math.sin(a)) * (ER - 0.006) - n * 0.003)) for a in [i / 24 * math.tau for i in range(24)]]
    bm.faces.new(fr)
    bm.faces.new(list(reversed(bk)))
    for i in range(24):
        bm.faces.new((fr[i], bk[i], bk[(i + 1) % 24], fr[(i + 1) % 24]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    glass.append(bm)
rims.append(ball(rivet + Vector((0, 0, -0.012)), 0.020, 8))
finish("Worn_Specs", merge(rims), "bone")
finish("Worn_Glass", merge(glass), "glass")
markers("Worn", M["marker"])

for ob in made:
    ob.data.calc_loop_triangles()
    print("%-12s tris %5d" % (ob.name, len(ob.data.loop_triangles)))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "worn.glb"), export_format="GLB", export_apply=True, export_animations=False)

if len(argv) > 1:
    import pathlib
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(argv[1]))
    new = [o for o in bpy.data.objects if o not in before]
    m0 = next(o for o in new if o.name.startswith("Head_elder_M0")).matrix_world.translation.copy()
    folder = pathlib.Path(argv[1]).resolve().parent
    for o in new:
        if o.name.startswith("Head_elder__"):
            o.location -= m0
            o.data.materials.clear()
            m = bpy.data.materials.new("face")
            m.use_nodes = True
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs["Roughness"].default_value = 0.7
            if o.name.endswith("Skin"):
                t = m.node_tree.nodes.new("ShaderNodeTexImage")
                t.image = bpy.data.images.load(str(folder / "elder_colour.png"))
                m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
            else:
                b.inputs["Base Color"].default_value = (0.35, 0.33, 0.28, 1)
            o.data.materials.append(m)
        elif o.type == "MESH":
            o.hide_render = True
    for o in bpy.data.objects:
        if "_M" in o.name:
            o.hide_render = True
    g = next(n for n in M["glass"].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    g.inputs["Alpha"].default_value = 0.12
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.12, 0.13, 0.16, 1)
    def light(at, e, c, r):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "POINT")); l.data.energy = e; l.data.color = c; l.data.shadow_soft_size = r
        l.location = B(at); sc.collection.objects.link(l)
    light((-1.2, 0.2, -1.8), 45, (1, .78, .5), 0.2); light((2, 2, -1), 60, (.7, .8, 1), 0.6)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 70
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 560
    for i, a in enumerate(((0, 0.05, -3.4), (-2.3, 0.3, -2.4), (3.4, 0.25, -0.1), (1.6, 1.9, 2.4))):
        cam.location = B(a); cam.rotation_euler = (B((0, 0.05, 0)) - B(a)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "w%d.png" % i); bpy.ops.render.render(write_still=True)
print("DONE")
