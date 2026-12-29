"""
stage.py - the film's camera, its night and its air (Blender). Used by every shot (tools/film/shots/*.py).
"""
import bpy, math, os, sys, time
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.append(HERE)
S = 0.28


def P(x, y, z):
	"""a point of the game (studs, y up) in Blender's metres"""
	return Vector((x * S, -z * S, y * S))


def fresh(engine="BLENDER_EEVEE", samples=32, width=2560, height=1440, fps=60):
	bpy.ops.wm.read_factory_settings(use_empty=True)
	sc = bpy.context.scene
	sc.render.engine = engine
	sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = width, height, 100
	sc.render.fps = fps
	sc.view_settings.view_transform = "AgX"
	sc.view_settings.look = "AgX - Medium High Contrast"
	sc.view_settings.exposure = 0.6
	if engine == "CYCLES":
		cycles(sc, samples)
	else:
		eevee(sc, samples)
	return sc


def cycles(sc, samples):
	sc.render.engine = "CYCLES"
	prefs = bpy.context.preferences.addons["cycles"].preferences
	for kind in ("OPTIX", "CUDA"):
		try:
			prefs.compute_device_type = kind; prefs.get_devices()
			if any(d.type == kind for d in prefs.devices):
				for d in prefs.devices: d.use = d.type == kind
				sc.cycles.device = "GPU"; break
		except TypeError:
			pass
	sc.cycles.samples = samples; sc.cycles.use_adaptive_sampling = True; sc.cycles.adaptive_threshold = 0.03
	sc.cycles.use_denoising = True
	try: sc.cycles.denoiser = "OPENIMAGEDENOISE"; sc.cycles.denoising_use_gpu = True
	except (TypeError, AttributeError): pass
	sc.cycles.max_bounces = 6; sc.cycles.volume_bounces = 0; sc.cycles.transparent_max_bounces = 16
	sc.cycles.sample_clamp_indirect = 4


def eevee(sc, samples):
	e = sc.eevee
	e.taa_render_samples = samples
	e.use_shadows = True
	for k, v in (("shadow_ray_count", 1), ("shadow_step_count", 6), ("use_volumetric_shadows", True), ("volumetric_shadow_samples", 16), ("volumetric_tile_size", "8"),
		("volumetric_samples", 96), ("volumetric_end", 120.0), ("volumetric_start", 0.2), ("use_raytracing", True), ("shadow_pool_size", "512"), ("gi_irradiance_pool_size", "16"), ("use_fast_gi", True), ("clamp_surface_indirect", 6.0)):
		try: setattr(e, k, v)
		except (TypeError, AttributeError) as x: print("EEVEE has no", k, x)
	try:
		e.ray_tracing_options.resolution_scale = "2"
	except (TypeError, AttributeError): pass


def night(sc, moon=(0.35, 0.75, 0.55), strength=0.9, sky=(0.012, 0.018, 0.032), glow=(0.05, 0.075, 0.12), colour=(0.62, 0.76, 1.0), soft=0.6, clouds=True):
	"""the sky: dark above, a little paler toward the edge of the land, and the moon's light"""
	w = bpy.data.worlds.new("Night"); sc.world = w; w.use_nodes = True
	t = w.node_tree; n, l = t.nodes, t.links; n.clear()
	co = n.new("ShaderNodeTexCoord"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(co.outputs["Generated"], sep.inputs[0])
	r = n.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].position = 0.0; r.color_ramp.elements[1].position = 0.55
	r.color_ramp.elements[0].color = (*glow, 1); r.color_ramp.elements[1].color = (*sky, 1)
	l.new(sep.outputs[2], r.inputs[0]); out = r.outputs[0]
	if clouds:
		mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1.4, 1.4, 5.0); l.new(co.outputs["Generated"], mp.inputs[0])
		c = n.new("ShaderNodeTexNoise"); c.inputs["Scale"].default_value = 2.2; c.inputs["Detail"].default_value = 7; c.inputs["Roughness"].default_value = 0.58
		l.new(mp.outputs[0], c.inputs["Vector"])
		m = n.new("ShaderNodeMapRange"); m.inputs["From Min"].default_value = 0.46; m.inputs["From Max"].default_value = 0.74; m.inputs["To Max"].default_value = 1.0
		l.new(c.outputs[0], m.inputs["Value"])
		mix = n.new("ShaderNodeMix"); mix.data_type = "RGBA"; l.new(m.outputs[0], mix.inputs[0]); l.new(out, mix.inputs[6]); mix.inputs[7].default_value = (glow[0] * 1.9, glow[1] * 1.8, glow[2] * 1.7, 1); out = mix.outputs[2]
	bg = n.new("ShaderNodeBackground"); l.new(out, bg.inputs[0]); bg.inputs[1].default_value = 1.0
	o = n.new("ShaderNodeOutputWorld"); l.new(bg.outputs[0], o.inputs[0])
	li = bpy.data.lights.new("Moon", "SUN"); li.energy = strength; li.color = colour; li.angle = math.radians(soft)
	ob = bpy.data.objects.new("Moon", li); ob.rotation_euler = Vector(moon).normalized().to_track_quat("Z", "Y").to_euler(); sc.collection.objects.link(ob)
	return ob


def fog(sc, lo, hi, density=0.012, colour=(0.62, 0.72, 0.90), low=2.5, patches=0.6, scale=0.09, wind=(0.35, 0.0, 0.0), aniso=0.35, floor=0.15):
	"""mist that lies low, thicker in some places, drifting with the wind; lo, hi in metres"""
	bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.name = "Fog"
	lo, hi = Vector(lo), Vector(hi); o.location = (lo + hi) / 2; o.scale = hi - lo
	m = bpy.data.materials.new("Fog"); m.use_nodes = True; t = m.node_tree; n, l = t.nodes, t.links; n.clear()
	g = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(g.outputs["Position"], sep.inputs[0])
	h = n.new("ShaderNodeMath"); h.operation = "SUBTRACT"; l.new(sep.outputs[2], h.inputs[0]); h.inputs[1].default_value = lo.z
	e = n.new("ShaderNodeMath"); e.operation = "DIVIDE"; l.new(h.outputs[0], e.inputs[0]); e.inputs[1].default_value = -low
	x = n.new("ShaderNodeMath"); x.operation = "EXPONENT"; l.new(e.outputs[0], x.inputs[0])
	ad = n.new("ShaderNodeVectorMath"); ad.operation = "ADD"; l.new(g.outputs["Position"], ad.inputs[0]); ad.name = "drift"
	fps = sc.render.fps
	for i in range(3):
		if wind[i]:
			d = ad.inputs[1].driver_add("default_value", i).driver; d.expression = f"-frame*{wind[i] / fps:.6f}"
	mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (scale, scale, scale * 2.4); l.new(ad.outputs[0], mp.inputs[0])
	no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 1.0; no.inputs["Detail"].default_value = 4; l.new(mp.outputs[0], no.inputs["Vector"])
	r = n.new("ShaderNodeMapRange"); r.inputs["From Min"].default_value = 0.35; r.inputs["From Max"].default_value = 0.68; r.inputs["To Min"].default_value = 1 - patches; r.inputs["To Max"].default_value = 1.0 + patches * 0.6
	l.new(no.outputs[0], r.inputs["Value"])
	k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; l.new(x.outputs[0], k.inputs[0]); l.new(r.outputs[0], k.inputs[1])
	f = n.new("ShaderNodeMath"); f.operation = "MULTIPLY_ADD"; l.new(k.outputs[0], f.inputs[0]); f.inputs[1].default_value = density; f.inputs[2].default_value = density * floor
	v = n.new("ShaderNodeVolumePrincipled"); v.inputs["Color"].default_value = (*colour, 1); v.inputs["Anisotropy"].default_value = aniso; l.new(f.outputs[0], v.inputs["Density"])
	ou = n.new("ShaderNodeOutputMaterial"); l.new(v.outputs[0], ou.inputs["Volume"])
	o.data.materials.append(m); o.visible_shadow = False
	return o


def camera(sc, at, look, lens=28.0, dof=None, fstop=2.8, roll=0.0):
	c = bpy.data.cameras.new("Eye"); c.lens = lens; c.clip_start = 0.03; c.clip_end = 2000
	o = bpy.data.objects.new("Eye", c); sc.collection.objects.link(o); sc.camera = o
	aim(o, at, look, roll)
	if dof:
		c.dof.use_dof = True; c.dof.focus_distance = dof; c.dof.aperture_fstop = fstop
	return o


def aim(o, at, look, roll=0.0):
	at, look = Vector(at), Vector(look)
	q = (look - at).to_track_quat("-Z", "Y")
	o.location = at
	o.rotation_mode = "QUATERNION"
	o.rotation_quaternion = q @ Matrix.Rotation(roll, 3, "Z").to_quaternion()


def still(sc, path):
	t = time.time()
	sc.render.image_settings.file_format = "PNG"; sc.render.filepath = path
	bpy.ops.render.render(write_still=True)
	print("STILL", os.path.basename(path), round(time.time() - t, 1), "s", flush=True)


# ------------------------------------------------------------------ what moves
def driver(owner, path, text, index=-1):
	d = (owner.driver_add(path, index) if index >= 0 else owner.driver_add(path)).driver
	d.type = "SCRIPTED"; d.expression = text
	return d


def flicker(base, a, b, deep=0.12):
	"""a fire's light: three slow waves that never meet twice"""
	return f"{base:.4f}*(1+{deep:.3f}*sin(frame*{a:.3f})+{deep * 0.7:.3f}*sin(frame*{b:.3f}+1.7)+{deep * 0.5:.3f}*sin(frame*{a * 2.7:.3f}+0.6))"


ease = lambda u: u * u * (3 - 2 * u)
mix = lambda a, b, u: Vector(a).lerp(Vector(b), u)


def fly(sc, name, path, lens, frames, shake=0.0, seed=0.0, dof=None, fstop=4.0, near=0.03, far=2200):
	"""a camera that follows path(u) -> (place, look[, roll]), u from 0 to 1, a key on every picture"""
	from mathutils import noise
	c = bpy.data.cameras.new(name); c.clip_start, c.clip_end = near, far; c.lens = lens(0) if callable(lens) else lens
	o = bpy.data.objects.new(name, c); sc.collection.objects.link(o); o.rotation_mode = "QUATERNION"
	first, last = frames; prev = None; fps = sc.render.fps
	for f in range(first, last + 1):
		u = (f - first) / max(1, last - first); got = path(u); at, look = got[0], got[1]; roll = got[2] if len(got) > 2 else 0.0; t = f / fps
		if shake:
			q = lambda k: noise.noise(Vector((t * 0.9 + seed, k * 7.3, seed))) + 0.35 * noise.noise(Vector((t * 2.7 + seed, k * 3.1, 5)))
			at = Vector(at) + Vector((q(1), q(2), q(3))) * shake; look = Vector(look) + Vector((q(4), q(5), q(6))) * shake * 1.6
		aim(o, at, look, roll)
		if prev and o.rotation_quaternion.dot(prev) < 0: o.rotation_quaternion.negate()
		prev = o.rotation_quaternion.copy()
		o.keyframe_insert("location", frame=f); o.keyframe_insert("rotation_quaternion", frame=f)
		if callable(lens): c.lens = lens(u); c.keyframe_insert("lens", frame=f)
	if dof:
		c.dof.use_dof = True; c.dof.aperture_fstop = fstop
		if callable(dof):
			for f in range(first, last + 1, 2): c.dof.focus_distance = dof((f - first) / max(1, last - first)); c.dof.keyframe_insert("focus_distance", frame=f)
		else: c.dof.focus_distance = dof
	return o


def finish(sc, bloom=0.45, threshold=1.1, size=0.55, dark=0.55, fringe=0.004):
	"""the last touch of a real lens: lights glow a little, the corners are a little darker, the edges fringe a hair"""
	g = bpy.data.node_groups.get("Lens")
	if g: bpy.data.node_groups.remove(g)
	g = bpy.data.node_groups.new("Lens", "CompositorNodeTree"); g.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor"); n, l = g.nodes, g.links
	r = n.new("CompositorNodeRLayers"); b = n.new("CompositorNodeGlare"); b.inputs["Type"].default_value = "Bloom"; b.inputs["Quality"].default_value = "High"
	for k, v in (("Threshold", threshold), ("Smoothness", 0.5), ("Strength", bloom), ("Size", size), ("Saturation", 1.0)): b.inputs[k].default_value = v
	b.inputs["Clamp"].default_value = True; b.inputs["Maximum"].default_value = 24.0
	l.new(r.outputs["Image"], b.inputs["Image"]); out = b.outputs["Image"]
	if fringe: d = n.new("CompositorNodeLensdist"); d.inputs["Dispersion"].default_value = fringe; d.inputs["Fit"].default_value = True; l.new(out, d.inputs["Image"]); out = d.outputs[0]
	if dark:
		m = n.new("CompositorNodeEllipseMask"); m.inputs["Size"].default_value = (0.92, 0.92); m.inputs["Position"].default_value = (0.5, 0.5)
		q = n.new("CompositorNodeBlur"); q.inputs["Size"].default_value = (420, 420); q.inputs["Type"].default_value = "Fast Gaussian"; l.new(m.outputs[0], q.inputs["Image"])
		k = n.new("ShaderNodeMapRange"); k.inputs["To Min"].default_value = 1 - dark; k.inputs["To Max"].default_value = 1.0; l.new(q.outputs[0], k.inputs["Value"])
		x = n.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs[0].default_value = 1.0; l.new(out, x.inputs[6]); l.new(k.outputs[0], x.inputs[7]); out = x.outputs[2]
	o = n.new("NodeGroupOutput"); l.new(out, o.inputs[0])
	sc.compositing_node_group = g; sc.render.use_compositing = True; sc.render.compositor_device = "GPU"
	return g


def ready(sc, share, samples):
	"""the last settings before a picture is drawn, the same for the small ones we look at and for the big ones of the film"""
	if sc.render.engine != "CYCLES":
		e = sc.eevee; e.taa_render_samples = samples; e.shadow_pool_size = "1024"; e.volumetric_tile_size = "16" if share > 0.6 else "8"
		# many lamps with very fine shadows fill the room for shadows, and then some of them are missing in one picture and there in the next
		for li in bpy.data.lights: li.shadow_maximum_resolution = max(li.shadow_maximum_resolution, sc.get("grain", 0.001))
	else: sc.cycles.samples = samples
	for o in bpy.data.objects:  # the fires turn to whoever looks
		if o.get("flame"): o.constraints[0].target = sc.camera
	g = bpy.data.node_groups.get("Lens")
	for n in g.nodes if g else ():
		if n.type == "BLUR": n.inputs["Size"].default_value = (1200 * share, 1200 * share)
	sc.render.use_persistent_data = True; sc.render.dither_intensity = 1.0


def lamp(sc, at, energy, colour=(1.0, 0.62, 0.30), soft=0.08, kind="POINT", look=None, cone=60, blend=0.4, wavy=None, name="Lamp"):
	"""a light of ours, metres; wavy: how much it flickers"""
	li = bpy.data.lights.new(name, kind); li.energy = energy; li.color = colour
	if kind in ("POINT", "SPOT"): li.shadow_soft_size = soft
	if kind == "SPOT": li.spot_size = math.radians(cone); li.spot_blend = blend
	if kind == "AREA": li.size = soft
	o = bpy.data.objects.new(name, li); o.location = at; sc.collection.objects.link(o)
	if look is not None: o.rotation_euler = (Vector(at) - Vector(look)).to_track_quat("Z", "Y").to_euler()
	if wavy: driver(li, "energy", flicker(energy, 0.23 + 0.017 * (len(bpy.data.lights) % 9), 0.71 + 0.043 * (len(bpy.data.lights) % 5), wavy))
	return o
