# Cuts decaying-remains sprites from ChatGPT's Combat FX / Remains kit
# (docs/art_reference/world_kit/combat_fx_remains_kit_v1.png), pixelized like the rest of the world art.
# Usage: python3 tools/cut_remains_v1.py assets/remains
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
import numpy as np
from collections import deque
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
src = np.array(Image.open('docs/art_reference/world_kit/combat_fx_remains_kit_v1.png').convert('RGB')).astype(float)

def largest_box(mask):
    h, w = mask.shape; seen = np.zeros_like(mask, bool); best = None
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if mask[y, x] and not seen[y, x]:
                q = deque([(y, x)]); seen[y, x] = True; n = 0; y0 = y1 = y; x0 = x1 = x
                while q:
                    cy, cx = q.popleft(); n += 1
                    y0 = min(y0, cy); y1 = max(y1, cy); x0 = min(x0, cx); x1 = max(x1, cx)
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; q.append((ny, nx))
                if best is None or n > best[0]:
                    best = (n, x0, y0, x1 + 1, y1 + 1)
    return best[1:]

def cut(name, box, out_w):
    x0, y0, x1, y1 = box
    c = src[y0:y1, x0:x1]
    bg = np.median(np.concatenate([c[:3].reshape(-1, 3), c[-3:].reshape(-1, 3)]), axis=0)
    a = np.clip((np.abs(c - bg).sum(2) - 45) / 40.0, 0, 1)
    bx0, by0, bx1, by1 = largest_box(a > 0.5)
    c = c[by0:by1, bx0:bx1]; a = a[by0:by1, bx0:bx1]
    h = int(round(out_w * c.shape[0] / c.shape[1]))
    img = Image.fromarray(np.dstack([c, a * 255]).astype(np.uint8), 'RGBA').resize((out_w // 2, max(1, h // 2)), Image.BOX)
    arr = np.array(img); arr[..., 3] = np.where(arr[..., 3] > 120, 255, 0)
    Image.fromarray(arr, 'RGBA').resize((out_w // 2 * 2, max(1, h // 2) * 2), Image.NEAREST).save(f'{out}/{name}.png')
    print(name, bx1 - bx0, by1 - by0)

cut('carcass_0', (285, 418, 505, 535), 150)   # fresh collapse
cut('carcass_1', (525, 440, 790, 535), 170)   # decaying, smoking
cut('carcass_2', (815, 425, 1098, 535), 170)  # skeleton: ripe
cut('wreck_0', (1310, 255, 1532, 368), 150)   # burning wreck
cut('wreck_1', (1310, 255, 1532, 368), 150)
cut('wreck_2', (1205, 820, 1305, 928), 110)   # cold scrap: ripe
