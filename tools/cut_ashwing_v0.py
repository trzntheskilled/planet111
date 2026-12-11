"""Cut placeholder Ashwing battle sprites (256x256, feet at y=244) from the Foundry kit sheet.

Stand-ins until the art thread draws proper stage I-III battle sprites. Background is keyed out
by flood fill from the crop edges (tolerance on the sheet's flat charcoal backdrop); the soft
ground shadow is dropped because the board draws its own owner ring.
Usage: python3 -I tools/cut_ashwing_v0.py <ashwing_stage2_base.png> <out_dir>
"""
import sys
from collections import deque
from PIL import Image, ImageEnhance

SRC, OUT = sys.argv[1], sys.argv[2]
sheet = Image.open(SRC).convert("RGBA")

def key_out(img):
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    q = deque()
    for x in range(w):
        q.append((x, 0)); q.append((x, h - 1))
    for y in range(h):
        q.append((0, y)); q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        seen[y * w + x] = 1
        r, g, b, a = px[x, y]
        # Only the flat backdrop (about #1e1e27) and the soft shadow (about #131318) are keyed out;
        # the creature's own dark purple feathers are close in value, so the tolerance is tight.
        if not (abs(r - 29) <= 5 and abs(g - 30) <= 5 and abs(b - 39) <= 5) and not (r <= 24 and g <= 24 and b <= 30 and abs(r - g) <= 3):
            continue
        px[x, y] = (0, 0, 0, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return img

def place(fig, width, hot=0.0):
    fig = key_out(fig.copy())
    bbox = fig.getbbox()
    fig = fig.crop(bbox)
    s = width / fig.width
    fig = fig.resize((max(1, round(fig.width * s)), max(1, round(fig.height * s))), Image.LANCZOS)
    a = fig.split()[3].point(lambda v: 255 if v > 110 else 0)
    fig.putalpha(a)
    if hot:
        fig = ImageEnhance.Color(fig).enhance(1.0 + hot)
        fig = ImageEnhance.Brightness(fig).enhance(1.0 + hot * 0.35)
        fig.putalpha(a)
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.paste(fig, ((256 - fig.width) // 2, 244 - fig.height), fig)
    return canvas

main = sheet.crop((50, 120, 1050, 770))     # large 3/4 view, shadow excluded
chick = sheet.crop((860, 815, 1070, 965))   # small fledgling
# Every stage fills the canvas width; the board sets each stage's on-map size (stage_draw_px).
place(chick, 250).save(f"{OUT}/ashwing_stage_1.png")
place(main, 250).save(f"{OUT}/ashwing_stage_2.png")
place(main, 250, hot=0.35).save(f"{OUT}/ashwing_stage_3.png")
print("ok")


def make_egg(path):
    """Ash Egg placeholder: a 64x64 pixel egg (charcoal shell, crimson/lava cracks), x4 nearest to 256."""
    import math
    e = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    p = e.load()
    cx, cy = 32, 38
    for y in range(64):
        for x in range(64):
            dy = (y - cy) / (19.0 if y < cy else 21.0)
            dx = (x - cx) / 15.0
            d = dx * dx + dy * dy
            if d <= 1.0:
                shade = int(48 + 30 * (1 - d) - 14 * dx)
                p[x, y] = (shade, shade - 6, shade + 6, 255)
    cracks = [(32, 20), (30, 26), (34, 31), (29, 37), (33, 43), (31, 49), (24, 33), (20, 38), (40, 35), (44, 41)]
    for (x0, y0), (x1, y1) in zip(cracks, cracks[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / max(1, n)); y = round(y0 + (y1 - y0) * i / max(1, n))
            if p[x, y][3]:
                p[x, y] = (255, 120, 40, 255)
                for ox, oy in ((1, 0), (-1, 0), (0, 1)):
                    if p[x + ox, y + oy][3] and p[x + ox, y + oy][0] < 200:
                        p[x + ox, y + oy] = (200, 30, 50, 255)
    for x in range(20, 45):   # ember bed
        y = 58 + (x % 3 == 0)
        p[x, y] = (150, 40, 30, 255)
        p[x, y + 1] = (90, 25, 25, 255)
    e = e.resize((256, 256), Image.NEAREST)
    canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    canvas.paste(e, (0, 244 - 240), e)
    canvas.save(path)


make_egg(f"{OUT}/ash_egg.png")
