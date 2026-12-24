# Add  plain  to drop every colour of the map but the chosen one (the moss on a bark).
# Blender headless:  blender -b --factory-startup --python-exit-code 1 -P tools/textures/grade.py -- <in.jpg> <out.png> <r> <g> <b> <contrast> [rot]
# Moves a colour map to a chosen MEAN colour (0-1, as seen) and contrast without touching its detail, because a part's own
# Color multiplies the map in Roblox: a dark map under a brown part is black. `rot` turns the picture a quarter (the grain
# of a beam). For normal maps, turned with the picture, give "normal" in place of the numbers:  <in> <out> normal
import bpy, numpy as np, sys, os
a = sys.argv[sys.argv.index('--') + 1:]
src, out = os.path.abspath(a[0]), os.path.abspath(a[1])
im = bpy.data.images.load(src); im.colorspace_settings.name = 'Non-Color'
w, h = im.size
px = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(px); px = px.reshape(h, w, 4)
rgb = px[..., :3].copy()
rot = 'rot' in a
if a[2] in ('normal', 'grey'):
    if rot:
        rgb = np.rot90(rgb).copy()
        if a[2] == 'normal':  # a quarter turn counter-clockwise: the slope (x, y) becomes (-y, x)
            x, y = rgb[..., 0].copy(), rgb[..., 1].copy()
            rgb[..., 0], rgb[..., 1] = 1 - y, x
else:
    want = np.array([float(v) for v in a[2:5]]); k = float(a[5])
    mean = rgb.reshape(-1, 3).mean(0)
    luma = rgb @ np.array([0.3, 0.59, 0.11])
    if 'plain' in a:                       # no hue of its own (moss, rust): the light and dark only
        rgb = np.repeat(luma[..., None], 3, 2); mean = rgb.reshape(-1, 3).mean(0)
    detail = (rgb - mean) * k * (want.mean() / max(mean.mean(), 1e-3)) ** 0.6
    rgb = np.clip(want + detail, 0, 1)
    if rot: rgb = np.rot90(rgb).copy()
    print('mean', mean.round(3), '->', rgb.reshape(-1, 3).mean(0).round(3))
o = np.ones((rgb.shape[0], rgb.shape[1], 4), np.float32); o[..., :3] = rgb
r = bpy.data.images.new('o', rgb.shape[1], rgb.shape[0], alpha=False); r.colorspace_settings.name = 'Non-Color'
r.pixels.foreach_set(o.ravel()); r.filepath_raw = out; r.file_format = 'JPEG' if out.endswith('.jpg') else 'PNG'; r.save()
