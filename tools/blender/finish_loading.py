"""
finish_loading.py: makes the pictures of the loading screen ready for Roblox (docs/systems/Loading.md).

The nearer pictures (1 village, 2 house, 3 window, 4 castle) lie on top of the wide one, each in its own place
(ReplicatedFirst.RoadHome). Their edges are faded here, so that nobody sees where one ends: the outer EDGE of each side
goes softly from whole to nothing.

Run:
  blender -b --factory-startup --python-exit-code 1 -P tools/blender/finish_loading.py -- <folder with road_home_N.png> <assets/UI/loading>
"""
import os
import sys

import bpy
import numpy as np

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
NAMES = {0: "valley", 1: "village", 2: "house", 3: "window", 4: "castle"}
EDGE = 0.13
os.makedirs(OUT, exist_ok=True)


def soft(x):
	x = np.clip(x, 0, 1)
	return x * x * (3 - 2 * x)


for i, name in NAMES.items():
	path = os.path.join(SRC, f"road_home_{i}.png")
	if not os.path.exists(path):
		print("MISSING", path)
		continue
	img = bpy.data.images.load(path)
	w, h = img.size
	px = np.empty(w * h * 4, np.float32)
	img.pixels.foreach_get(px)
	px = px.reshape(h, w, 4)
	if i > 0:
		u = (np.arange(w) + 0.5) / w
		v = (np.arange(h) + 0.5) / h
		ax = soft(np.minimum(u, 1 - u) / EDGE)
		ay = soft(np.minimum(v, 1 - v) / EDGE)
		px[..., 3] = ay[:, None] * ax[None, :]
	else:
		px[..., 3] = 1
	made = bpy.data.images.new(name, w, h, alpha=True)
	made.alpha_mode = "STRAIGHT"
	made.pixels.foreach_set(px.ravel())
	made.filepath_raw = os.path.join(OUT, name + ".png")
	made.file_format = "PNG"
	made.save()
	print("SAVED", name, w, h, os.path.getsize(made.filepath_raw) // 1024, "KB")
