# SUPERSEDED in v0.14.4 by tools/cut_terrain_hd.py (no pixelizing, speckle removed). Kept for reference.
# Cuts the approved seamless terrain sheet (docs/art_reference/terrain_v2_seamless.png) into
# pixelized ground hexes (128x148, 2x2 chunky pixels) and multi-hex set pieces.
# Usage: python3 tools/cut_terrain_v2.py docs/art_reference/terrain_v2_seamless.png assets/terrain/v2
from PIL import Image
import numpy as np, sys, os
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
im = np.array(Image.open(src).convert('RGB')).astype(float)
bg = im[880, 10]

def cut(box, w, h):
    x0, y0, x1, y1 = box
    c = im[y0:y1, x0:x1]
    a = np.clip((np.abs(c - bg).sum(2) - 30) / 40.0, 0, 1)
    rgba = np.dstack([c, a * 255]).astype(np.uint8)
    img = Image.fromarray(rgba, 'RGBA').resize((w // 2, h // 2), Image.BOX)
    arr = np.array(img)
    arr[..., 3] = np.where(arr[..., 3] > 110, 255, 0)
    return Image.fromarray(arr, 'RGBA').resize((w, h), Image.NEAREST)

names = ['plains', 'forest_floor', 'hills', 'desert', 'shallow', 'ocean', 'volcanic', 'hive', 'urban_ground']
cols = [(21, 202), (216, 396), (409, 591), (604, 784), (797, 979), (991, 1172), (1185, 1366), (1379, 1560), (1572, 1754)]
for n, (x0, x1) in zip(names, cols):
    cut((x0, 65, x1 + 1, 274), 128, 148).save(f'{out}/{n}.png')
# Set pieces: one sheet hex is ~182 px wide; the game stores 128 px per hex (drawn at 64).
k = 128.0 / 182.0
for n, box in [('setpiece_mountain', (20, 420, 589, 853)), ('setpiece_forest', (894, 420, 1471, 849))]:
    w = int(round((box[2] - box[0]) * k)) // 2 * 2
    h = int(round((box[3] - box[1]) * k)) // 2 * 2
    cut(box, w, h).save(f'{out}/{n}.png')
# v0.14.3: clean UniWar-style hex edges (hex mask alpha, dark rim, inner bevel) on the 9 ground tiles.
import subprocess, sys, os
rim = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hex_rim.py')
for n in names:
    subprocess.run([sys.executable, rim, f'{out}/{n}.png', f'{out}/{n}.png', '0'], check=True)
print('done')
