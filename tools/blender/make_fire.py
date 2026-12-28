"""
make_fire.py: a real fire, burnt in Blender and photographed frame by frame (2026-12-28).

  blender -b --factory-startup --python-exit-code 1 -P tools/blender/make_fire.py -- <out_dir> [camp|torch]

Until now every flame of the game was one drawn picture of a flame that grew and shrank. This burns fuel in Blender's own smoke
and fire solver and looks at it from the side: <out_dir>/<kind>_0001.png ... 76 frames of 128 x 128 (`node tools/fx/flipbook.js`
makes one sheet of 8 x 8 out of them, whose end runs into its beginning).
"""
import bpy, sys, os, math

args = sys.argv[sys.argv.index("--") + 1:]
out = os.path.abspath(args[0])
kind = args[1] if len(args) > 1 else "camp"
quick = len(args) > 2 and args[2] == "quick"  # a small one, eight frames of it, to look at its shape
os.makedirs(out, exist_ok=True)
WARM, FRAMES = 46, 76

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 1, WARM + (24 if quick else FRAMES)

camp = kind == "camp"
W, H = (2.4, 2.8) if camp else (1.5, 2.3)

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, H / 2 - 0.25))
domain = bpy.context.object
domain.name = "Domain"
domain.scale = (W, W, H)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
mod = domain.modifiers.new("Fluid", "FLUID")
mod.fluid_type = "DOMAIN"
d = mod.domain_settings
d.domain_type = "GAS"
d.resolution_max = 64 if quick else 112
d.time_scale = 1.15 if camp else 1.25
d.use_adaptive_domain = False
d.vorticity = 0.35
d.alpha, d.beta = 0.4, 1.15
d.burning_rate = 1.15 if camp else 1.3
d.flame_smoke = 0.35
d.flame_vorticity = 0.75
d.flame_ignition, d.flame_max_temp = 1.3, 2.2
d.use_dissolve_smoke = True
d.dissolve_speed = 18
d.cache_directory = os.path.join(out, "cache_" + kind)
d.cache_type = "ALL"
d.cache_frame_start, d.cache_frame_end = scene.frame_start, scene.frame_end
for side in ("left", "right", "front", "back", "top", "bottom"):
    setattr(d, "use_collision_border_" + side, False)

# what burns: three pieces of wood that glow one more, one less
def flow(x, y, r, fuel, seed):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x, y, 0.02), segments=24, ring_count=12)
    o = bpy.context.object
    o.scale = (1.25, 1, 0.45)
    m = o.modifiers.new("Fluid", "FLUID")
    m.fluid_type = "FLOW"
    f = m.flow_settings
    f.flow_type, f.flow_behavior = "FIRE", "INFLOW"
    f.fuel_amount = fuel
    f.temperature = 1.6
    f.density = 0.2
    f.use_initial_velocity = True
    f.velocity_coord = (0, 0, 0.1)
    # it breathes: a fire is never even
    for i in range(0, scene.frame_end + 6, 6):
        f.fuel_amount = fuel * (0.75 + 0.5 * abs(math.sin(i * 0.7 + seed)) * abs(math.cos(i * 0.31 + seed * 2)))
        f.keyframe_insert("fuel_amount", frame=i + 1)
    o.hide_render = True
    return o

if camp:
    flow(-0.32, 0.05, 0.27, 1.25, 0.4)
    flow(0.28, -0.12, 0.30, 1.45, 2.1)
    flow(0.02, 0.22, 0.24, 1.05, 4.4)
else:
    flow(0, 0, 0.24, 1.3, 1.2)

mat = bpy.data.materials.new("Fire")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()
outn = nt.nodes.new("ShaderNodeOutputMaterial")
emit = nt.nodes.new("ShaderNodeEmission")
attr = nt.nodes.new("ShaderNodeAttribute"); attr.attribute_name = "flame"
ramp = nt.nodes.new("ShaderNodeValToRGB")
cr = ramp.color_ramp
cr.elements[0].position, cr.elements[0].color = 0.02, (0, 0, 0, 1)
cr.elements[1].position, cr.elements[1].color = 0.95, (1.0, 0.86, 0.52, 1)
for pos, col in ((0.12, (0.32, 0.035, 0.004, 1)), (0.30, (0.95, 0.19, 0.02, 1)), (0.55, (1.0, 0.45, 0.09, 1))):
    e = cr.elements.new(pos); e.color = col
mul = nt.nodes.new("ShaderNodeMath"); mul.operation = "POWER"; mul.inputs[1].default_value = 1.25
gain = nt.nodes.new("ShaderNodeMath"); gain.operation = "MULTIPLY"; gain.inputs[1].default_value = 3.4 if camp else 4.6
nt.links.new(attr.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(attr.outputs["Fac"], mul.inputs[0])
nt.links.new(mul.outputs[0], gain.inputs[0])
nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
nt.links.new(gain.outputs[0], emit.inputs["Strength"])
nt.links.new(emit.outputs[0], outn.inputs["Volume"])
domain.data.materials.clear()
domain.data.materials.append(mat)

cam = bpy.data.cameras.new("Cam"); cam.type = "ORTHO"; cam.ortho_scale = H * 0.93
co = bpy.data.objects.new("Cam", cam); scene.collection.objects.link(co)
co.location, co.rotation_euler = (0, -10, H / 2 - 0.25 - 0.02 * H), (math.pi / 2, 0, 0)
scene.camera = co
world = bpy.data.worlds.new("W"); scene.world = world
world.use_nodes = True
for n in world.node_tree.nodes:
    if n.type == "BACKGROUND":
        n.inputs[1].default_value = 0

scene.render.engine = "CYCLES"
c = scene.cycles
c.samples = 48
c.use_denoising = False
c.volume_step_rate = 0.6 if hasattr(c, "volume_step_rate") else 1
c.max_bounces = 0
try:
    p = bpy.context.preferences.addons["cycles"].preferences
    for t in ("OPTIX", "CUDA"):
        try:
            p.compute_device_type = t
            p.get_devices()
            for dev in p.devices:
                dev.use = dev.type == t
            c.device = "GPU"
            break
        except Exception as e:
            print("no", t, e)
except Exception as e:
    print("cpu", e)
r = scene.render
r.resolution_x = r.resolution_y = 128
r.film_transparent = False
r.image_settings.file_format = "PNG"
r.image_settings.color_mode = "RGB"
r.image_settings.color_depth = "16"
scene.view_settings.view_transform = "Standard"

print("BAKE")
with bpy.context.temp_override(object=domain, active_object=domain, selected_objects=[domain]):
    bpy.ops.fluid.bake_all()
print("RENDER")
for i in range(0, 24, 3) if quick else range(FRAMES):
    scene.frame_set(WARM + i + 1)
    r.filepath = os.path.join(out, "%s_%04d.png" % (kind, i + 1))
    bpy.ops.render.render(write_still=True)
print("DONE", kind)
