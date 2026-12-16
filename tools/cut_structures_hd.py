# v0.14.4 HD cut of the node / HQ sprites from ChatGPT's "Production Nodes, HQ, Hives, Portals" sheet
# (docs/art_reference/structures_v1.png): same boxes and sizes as cut_structures_v1.py, but no 2x2
# pixelizing: 3x3 median to drop AI/JPEG speckle, Lanczos down, light unsharp mask, soft alpha.
# Usage: python3 tools/cut_structures_hd.py docs/art_reference/structures_v1.png assets/structures
from PIL import Image, ImageFilter
import numpy as np, sys, os
from collections import deque
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
base = np.array(Image.open(src).convert('RGB')).astype(float)
# Blank out the label plates that overlap the HQ art.
for x0, y0, x1, y1 in [(18, 518, 168, 574), (428, 520, 574, 574), (0, 455, 272, 508)]:
    base[y0:y1, x0:x1] = (12, 19, 33)

def largest_box(mask):
    h, w = mask.shape
    seen = np.zeros_like(mask, bool)
    best = None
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
    c = base[y0:y1, x0:x1]
    bg = np.array([12, 19, 33.])
    d = np.abs(c - bg).sum(2)
    a = np.clip((d - 40) / 40.0, 0, 1)
    bx0, by0, bx1, by1 = largest_box(a > 0.5)
    c = c[by0:by1, bx0:bx1]; a = a[by0:by1, bx0:bx1]
    h = int(round(out_w * c.shape[0] / c.shape[1]))
    W, H = out_w // 2 * 2, max(1, h // 2) * 2
    rgb = Image.fromarray(c.astype(np.uint8), 'RGB').filter(ImageFilter.MedianFilter(3))
    rgb = rgb.resize((W, H), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 60, 2))
    al = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(3)).resize((W, H), Image.LANCZOS)
    Image.merge('RGBA', (*rgb.split(), al)).save(f'{out}/{name}.png')
    return name, (bx1 - bx0, by1 - by0)

cols = [(205, 435), (430, 660), (655, 885), (870, 1100), (1095, 1325), (1315, 1536)]
els = ['earth', 'wind', 'water', 'fire', 'void', 'energy']
for e, (x0, x1) in zip(els, cols):
    print(cut(f'node_tera_{e}', (x0, 116, x1, 274), 160))
    print(cut(f'node_kaiju_{e}', (x0, 324, x1, 458), 160))
print(cut('hq_tera', (5, 462, 468, 728), 220))
print(cut('hq_kaiju', (470, 470, 810, 726), 200))
