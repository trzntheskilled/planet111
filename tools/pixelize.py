"""Turn a Nano Banana render (flat #00FF00 backdrop) into a game-ready pixel sprite.

Steps (same idea as the palette tools in the video):
 1. key out the green backdrop
 2. split into separate objects (for sheets) by empty space
 3. downsample each object to a target width, one median colour per cell (cell edges ignored)
 4. snap every pixel to the shared KAIJU NOIDS palette (built from the locked style sheet + current sprites)
 5. add a 1px dark outline outside the silhouette where the art has none
Usage: python -I pixelize.py palette.png in.png out_prefix target_w [--split] [--canvas N]
"""
import sys
from PIL import Image
import numpy as np

pal_path, src, out, target_w = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
split = "--split" in sys.argv
canvas = int(sys.argv[sys.argv.index("--canvas") + 1]) if "--canvas" in sys.argv else 0

PAL = np.array(Image.open(pal_path).convert("RGB")).reshape(-1, 3).astype(np.int32)
PAL = np.unique(PAL, axis=0)
OUTLINE = np.array([20, 18, 26])

im = np.array(Image.open(src).convert("RGB")).astype(np.int32)
r, g, b = im[..., 0], im[..., 1], im[..., 2]
bg = (g > 140) & (g > r + 50) & (g > b + 50)
fg = ~bg

def objects(mask):
    """Connected components on a coarse grid so small gaps inside one object do not split it."""
    from collections import deque
    h, w = mask.shape
    s = 8
    cm = mask[: h // s * s, : w // s * s].reshape(h // s, s, w // s, s).any(axis=(1, 3))
    lab = np.zeros(cm.shape, int); n = 0
    for y, x in zip(*np.nonzero(cm)):
        if lab[y, x]:
            continue
        n += 1; q = deque([(y, x)]); lab[y, x] = n
        while q:
            cy, cx = q.popleft()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < cm.shape[0] and 0 <= nx < cm.shape[1] and cm[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = n; q.append((ny, nx))
    boxes = []
    for i in range(1, n + 1):
        ys, xs = np.nonzero(lab == i)
        if len(ys) < 12:
            continue  # stray sparks
        boxes.append((ys.min() * s, xs.min() * s, (ys.max() + 1) * s, (xs.max() + 1) * s))
    return sorted(boxes, key=lambda b: (b[0] // 120, b[1]))

def snap(rgb):
    d = ((PAL[None, :, :] - rgb[:, None, :]) ** 2).sum(-1)
    return PAL[d.argmin(1)]

def pixelize(box):
    y0, x0, y1, x1 = box
    sub, m = im[y0:y1, x0:x1], fg[y0:y1, x0:x1]
    ys, xs = np.nonzero(m)
    sub, m = sub[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1], m[ys.min(): ys.max() + 1, xs.min(): xs.max() + 1]
    cell = sub.shape[1] / target_w
    tw, th = target_w, max(1, round(sub.shape[0] / cell))
    out_rgb = np.zeros((th, tw, 3), int); out_a = np.zeros((th, tw), bool)
    for ty in range(th):
        for tx in range(tw):
            ya, yb = int(ty * cell), max(int(ty * cell) + 1, int((ty + 1) * cell))
            xa, xb = int(tx * cell), max(int(tx * cell) + 1, int((tx + 1) * cell))
            cm, cc = m[ya:yb, xa:xb], sub[ya:yb, xa:xb]
            if cm.mean() < 0.5:
                continue
            # ignore the cell border (anti-aliased seams), as in the video
            if cm.shape[0] > 3 and cm.shape[1] > 3:
                inner_m, inner_c = cm[1:-1, 1:-1], cc[1:-1, 1:-1]
                if inner_m.any():
                    cm, cc = inner_m, inner_c
            out_rgb[ty, tx] = np.median(cc[cm], axis=0)
            out_a[ty, tx] = True
    flat = out_rgb[out_a]
    out_rgb[out_a] = snap(flat)
    # pad 1px and add an outline outside the silhouette
    H, W = th + 2, tw + 2
    rgb = np.zeros((H, W, 3), int); a = np.zeros((H, W), bool)
    rgb[1:-1, 1:-1], a[1:-1, 1:-1] = out_rgb, out_a
    edge = np.zeros_like(a)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= np.roll(np.roll(a, dy, 0), dx, 1)
    edge &= ~a
    # only where the touching art pixel is not already dark
    lum = rgb.sum(-1)
    near_light = np.zeros_like(a)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        near_light |= np.roll(np.roll(a & (lum > 150), dy, 0), dx, 1)
    ol = edge & near_light
    rgb[ol] = OUTLINE; a = a | ol
    img = np.dstack([rgb, a * 255]).astype(np.uint8)
    return Image.fromarray(img, "RGBA")

boxes = objects(fg) if split else [(0, 0, im.shape[0], im.shape[1])]
for i, bx in enumerate(boxes):
    spr = pixelize(bx)
    if canvas:
        c = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
        c.paste(spr, ((canvas - spr.width) // 2, canvas - 4 - spr.height), spr)
        spr = c
    name = f"{out}_{i + 1}.png" if split else f"{out}.png"
    spr.save(name)
    ncol = len(np.unique(np.array(spr).reshape(-1, 4)[np.array(spr).reshape(-1, 4)[:, 3] > 0], axis=0))
    print(name, spr.size, ncol, "colours")
