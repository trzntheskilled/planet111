# v0.14.5: the 9 ground tiles now come from tools/cut_terrain_v3.py (approved terrain v3 pixel art); use this script only for the set pieces (setpiece_mountain, setpiece_forest).
# Cuts the approved terrain sheet (docs/art_reference/terrain_v2_seamless.png) into HD game tiles:
# full-resolution cut, 3x3 median to remove AI/JPEG speckle, Lanczos down to the 128x148 game hex
# (no 2x2 pixelizing), light unsharp mask, anti-aliased pointy-hex alpha and a thin dark rim.
# Set pieces get the same smooth treatment with a soft background key.
# Usage: python3 tools/cut_terrain_hd.py docs/art_reference/terrain_v2_seamless.png assets/terrain/v2
import sys, os, numpy as np
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
sheet = Image.open(src).convert('RGB')
bg = np.array(sheet).astype(np.int32)[880, 10]

def hex_mask(w, h):
    m = Image.new('L', (w * 4, h * 4), 0)
    W, H = w * 4 - 1, h * 4 - 1
    ImageDraw.Draw(m).polygon([(W / 2, 0), (W, H / 4), (W, H * 3 / 4), (W / 2, H), (0, H * 3 / 4), (0, H / 4)], fill=255)
    return m.resize((w, h), Image.LANCZOS)

def smooth(box, w, h):
    c = sheet.crop(box).filter(ImageFilter.MedianFilter(3))
    return c.resize((w, h), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 60, 2))

names = ['plains', 'forest_floor', 'hills', 'desert', 'shallow', 'ocean', 'volcanic', 'hive', 'urban_ground']
cols = [(21, 202), (216, 396), (409, 591), (604, 784), (797, 979), (991, 1172), (1185, 1366), (1379, 1560), (1572, 1754)]
mask = hex_mask(128, 148)
ma = np.array(mask)
rim = (ma > 0) & (np.array(mask.filter(ImageFilter.MinFilter(5))) < 200)
for n, (x0, x1) in zip(names, cols):
    a = np.array(smooth((x0, 65, x1 + 1, 274), 128, 148)).astype(np.int32)
    a[rim] = (a[rim] * 0.55).astype(np.int32)
    Image.fromarray(np.dstack([np.clip(a, 0, 255), ma]).astype(np.uint8), 'RGBA').save(f'{out}/{n}.png')
k = 128.0 / 182.0
for n, box in [('setpiece_mountain', (20, 420, 589, 853)), ('setpiece_forest', (894, 420, 1471, 849))]:
    w = int(round((box[2] - box[0]) * k)) // 2 * 2
    h = int(round((box[3] - box[1]) * k)) // 2 * 2
    full = np.array(sheet.crop(box)).astype(np.int32)
    alpha = np.clip((np.abs(full - bg).sum(2) - 30) * 255 // 40, 0, 255).astype(np.uint8)
    al = Image.fromarray(alpha).filter(ImageFilter.MedianFilter(5)).resize((w, h), Image.LANCZOS)
    rgb = smooth(box, w, h)
    Image.merge('RGBA', (*rgb.split(), al)).save(f'{out}/{n}.png')
print('done')
