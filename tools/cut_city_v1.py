# Cuts city block sprites (intact / burning / ruined / devoured) from ChatGPT's City & Infrastructure kit
# (docs/art_reference/world_kit/city_infrastructure_kit_v1.png) and the city Crown node from the structures
# sheet, pixelized like the other world art. Usage: python3 tools/cut_city_v1.py assets/city
from PIL import Image
import numpy as np, sys, os
from collections import deque
out = sys.argv[1]
os.makedirs(out, exist_ok=True)

def largest_box(mask):
    h, w = mask.shape
    seen = np.zeros_like(mask, bool); best = None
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

def cut(src, name, box, out_w, bg):
    x0, y0, x1, y1 = box
    c = src[y0:y1, x0:x1]
    a = np.clip((np.abs(c - bg).sum(2) - 40) / 40.0, 0, 1)
    bx0, by0, bx1, by1 = largest_box(a > 0.5)
    c = c[by0:by1, bx0:bx1]; a = a[by0:by1, bx0:bx1]
    h = int(round(out_w * c.shape[0] / c.shape[1]))
    img = Image.fromarray(np.dstack([c, a * 255]).astype(np.uint8), 'RGBA').resize((out_w // 2, max(1, h // 2)), Image.BOX)
    arr = np.array(img); arr[..., 3] = np.where(arr[..., 3] > 120, 255, 0)
    Image.fromarray(arr, 'RGBA').resize((out_w // 2 * 2, max(1, h // 2) * 2), Image.NEAREST).save(f'{out}/{name}.png')
    print(name, bx1 - bx0, by1 - by0)

city = np.array(Image.open('docs/art_reference/world_kit/city_infrastructure_kit_v1.png').convert('RGB')).astype(float)
bg = np.array([17, 22, 34.])
sets = [[(2, 102), (102, 207), (207, 302), (300, 390)],
        [(390, 482), (482, 578), (578, 668), (668, 742)],
        [(742, 818), (818, 908), (908, 993), (993, 1062)],
        [(1062, 1162), (1162, 1255), (1255, 1342), (1440, 1534)]]
for i, s in enumerate(sets):
    for state, (x0, x1) in zip(['intact', 'burning', 'ruined', 'devoured'], s):
        cut(city, f'block_{state}_{i}', (x0, 378, x1, 505), 120, bg)
st = np.array(Image.open('docs/art_reference/structures_v1.png').convert('RGB')).astype(float)
cut(st, 'city_center', (1205, 790, 1290, 905), 130, np.array([12, 19, 33.]))
