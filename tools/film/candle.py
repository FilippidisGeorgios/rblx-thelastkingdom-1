"""
candle.py - a thick candle of old wax, for shots.py and valley.py: runs down its side, a hollow full of melted wax round
the wick, and light inside the wax near the flame. Rounded copies of the game's candles stayed many-cornered; this is made new.
"""
import bpy, math
import numpy as np
from mathutils import Vector, noise
import wood


def wax(at, tall, r, unit, seed=1):
	"""at: the middle of its foot, metres; tall and r in studs of `unit` metres"""
	rng = np.random.default_rng(seed); A, H = 112, 90; a = np.arange(A) / A * 2 * np.pi; h = np.linspace(0, 1, H); ns = lambda x, y, z: noise.noise(Vector((x, y, z)))
	runs = [(i / 7 * 2 * math.pi + rng.uniform(-0.35, 0.35), rng.uniform(0.13, 0.26), rng.uniform(0.18, 0.86), rng.uniform(0.09, 0.17)) for i in range(7)]; rim = np.array([-0.030 * abs(ns(math.cos(x) * 1.3, math.sin(x) * 1.3, seed)) for x in a])
	rad = np.array([[1.05 - 0.07 * k + 0.05 * ns(math.cos(x) * 1.1, math.sin(x) * 1.1, k * 2 + seed) + 0.012 * ns(math.cos(x) * 4, math.sin(x) * 4, k * 9) for x in a] for k in h])
	for at_, w, end, thick in runs:
		g = np.exp(-((np.angle(np.exp(1j * (a - at_)))) / w) ** 2); low = 1 / (1 + np.exp(-(h - end) / 0.010)); t = thick * low * (0.55 + 0.75 * np.exp(-((h - end - 0.035) / 0.045) ** 2) + 0.45 * np.exp(-((1 - h) / 0.06) ** 2)); rad += t[:, None] * g[None]; rim -= 0.020 * g
	rad[-4:] *= np.array([0.995, 0.985, 0.965, 0.93])[:, None]; z = h[:, None] * tall + rim[None] * h[:, None] ** 3; P_ = [np.stack([rad * r * np.cos(a), rad * r * np.sin(a), z], -1)]; glow = [np.exp(-(tall - z) / 0.12)]
	for q, d in ((0.86, 0.004), (0.76, -0.012), (0.64, -0.026), (0.48, -0.036), (0.30, -0.040), (0.14, -0.040), (0.02, -0.038)): P_.append(np.stack([q * r * np.cos(a), q * r * np.sin(a), np.full(A, tall + d) + rim * (0.9 if q > 0.8 else 0.35)], -1)[None]); glow.append(np.full((1, A), 1.0))
	Q = np.concatenate(P_); M = len(Q); i = np.arange(M - 1)[:, None] * A; j = np.arange(A)[None]; F_ = np.stack([i + j, i + (j + 1) % A, i + A + (j + 1) % A, i + A + j], -1).reshape(-1, 4); V_ = Q.reshape(-1, 3) * unit + np.array(at)
	m = bpy.data.materials.get("CandleWax")
	if not m:
		m = bpy.data.materials.new("CandleWax"); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links; b = next(x for x in n if x.type == "BSDF_PRINCIPLED"); b.inputs["Base Color"].default_value = (0.70, 0.58, 0.40, 1); b.inputs["Roughness"].default_value = 0.42; b.inputs["Subsurface Weight"].default_value = 0.40; b.inputs["Subsurface Radius"].default_value = (1.0, 0.62, 0.38); b.inputs["Subsurface Scale"].default_value = 0.012
		t = n.new("ShaderNodeAttribute"); t.attribute_name = "glow"; k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY"; k.inputs[1].default_value = 0.50; l.new(t.outputs["Fac"], k.inputs[0]); b.inputs["Emission Color"].default_value = (1.0, 0.56, 0.24, 1); l.new(k.outputs[0], b.inputs["Emission Strength"])
	o = bpy.data.objects.new("CandleWax", wood.mesh("CandleWax", V_, [F_], None, (m,), True, {"glow": np.concatenate(glow).ravel()})); bpy.context.scene.collection.objects.link(o); return o
