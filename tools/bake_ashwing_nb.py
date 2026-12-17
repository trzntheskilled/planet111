"""Bake the Nano Banana Ashwing line (stages I-III) into true-pixel stills + idle/walk/attack strips.

Every pose of a stage is sampled on ONE shared pixel grid, registered on the talons (feet), and
snapped to the shared KAIJU NOIDS palette, so frames never swim.
usage: python bake_ashwing_nb.py <raw_dir> <palette.png> <out_dir>
"""
import sys, os, json
import numpy as np
from PIL import Image

RAW, PAL_P, OUT = sys.argv[1:4]
os.makedirs(OUT, exist_ok=True)
PAL = np.unique(np.array(Image.open(PAL_P).convert("RGB")).reshape(-1, 3).astype(np.int32), axis=0)
OUTLINE = np.array([20, 18, 26])

STAGES = [
    # size, feet, sprite width, attack frame width, poses
    dict(n=1, size=96, feet=(48, 93), tw=80, aw=160, base="ashwing_s1_folded_00001_.png",
         up="s1_up_00001_.png", down=None, blast="s1_blast_00001_.png", jet_only=True),
    dict(n=2, size=128, feet=(64, 125), tw=124, aw=208, base="ashwing_00001_.png",
         up="s2_up_00001_.png", down="s2_down_00001_.png", blast="s2_blast_00001_.png", jet_only=False),
    dict(n=3, size=160, feet=(80, 157), tw=156, aw=256, base="ashwing_s3_00001_.png",
         up="s3_up_00001_.png", down=None, blast="s3_blast_00001_.png", jet_only=False),
]

def load(name):
    p = os.path.join(RAW, name)
    im = np.array(Image.open(p).convert("RGB")).astype(np.int32)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    fg = ~((g > 140) & (g > r + 50) & (g > b + 50))
    return im, fg

def talons(fg, spread=False):
    """Anchor = centre x of the lowest 4% of the silhouette rows, and its bottom y."""
    ys, xs = np.nonzero(fg)
    bot = ys.max()
    band = ys > bot - (bot - ys.min()) * 0.04
    if spread:
        b = ys > bot - 40
        return xs[b].mean(), bot, np.percentile(xs[b], 95) - np.percentile(xs[b], 5)
    return xs[band].mean(), bot

def snap(rgb):
    d = ((PAL[None, :, :] - rgb[:, None, :]) ** 2).sum(-1)
    return PAL[d.argmin(1)]

def sample(im, fg, ax, ay, cell, W, H, fx, fy):
    """Sample a W x H frame; canvas pixel (fx, fy) is the feet, which sits on raw (ax, ay)."""
    rgb = np.zeros((H, W, 3), int); a = np.zeros((H, W), bool)
    for cy in range(H):
        for cx in range(W):
            x0 = ax + (cx - fx) * cell; y0 = ay + (cy - fy - 1) * cell
            xa, xb, ya, yb = int(x0), int(x0 + cell), int(y0), int(y0 + cell)
            if xb <= 0 or yb <= 0 or xa >= im.shape[1] or ya >= im.shape[0]:
                continue
            xa, ya = max(xa, 0), max(ya, 0)
            cm, cc = fg[ya:yb, xa:xb], im[ya:yb, xa:xb]
            if cm.size == 0 or cm.mean() < 0.5:
                continue
            if cm.shape[0] > 3 and cm.shape[1] > 3 and cm[1:-1, 1:-1].any():
                cm, cc = cm[1:-1, 1:-1], cc[1:-1, 1:-1]
            rgb[cy, cx] = np.median(cc[cm], axis=0); a[cy, cx] = True
    rgb[a] = snap(rgb[a])
    return rgb, a

def outline(rgb, a):
    rgb, a = rgb.copy(), a.copy()
    lum = rgb.sum(-1)
    edge = np.zeros_like(a); light = np.zeros_like(a)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        edge |= np.roll(np.roll(a, dy, 0), dx, 1)
        light |= np.roll(np.roll(a & (lum > 150), dy, 0), dx, 1)
    ol = edge & ~a & light
    rgb[ol] = OUTLINE; a |= ol
    return rgb, a

def rgba(rgb, a):
    return Image.fromarray(np.dstack([rgb, a * 255]).astype(np.uint8), "RGBA")

def is_flame(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return (r > 180) & (b < 120) & (g > 40)

def flicker(rgb, a, seed):
    """Flame pixels step one palette shade brighter/darker (deterministic)."""
    out = rgb.copy(); m = a & is_flame(rgb)
    rng = np.random.default_rng(seed)
    flip = m & (rng.random(m.shape) < 0.35)
    lum_pal = PAL.sum(1)
    for y, x in zip(*np.nonzero(flip)):
        c = rgb[y, x]; l = c.sum()
        cand = PAL[(np.abs(lum_pal - (l + rng.choice([-60, 60]))) < 40) & (PAL[:, 0] > 170) & (PAL[:, 2] < 120)]
        if len(cand):
            out[y, x] = cand[((cand - c) ** 2).sum(1).argmin()]
    return out

def breathe(rgb, a, hip_y, k):
    """Rows above the hips sink k px (feet stay)."""
    r2, a2 = rgb.copy(), a.copy()
    if k:
        r2[k:hip_y] = rgb[: hip_y - k]; a2[k:hip_y] = a[: hip_y - k]
        r2[:k] = 0; a2[:k] = False
    return r2, a2

def squash_wings(rgb, a, top_y, shoulder_y, f=0.55):
    """Fake downstroke: everything above the shoulder line squeezed toward it."""
    r2, a2 = rgb.copy(), a.copy()
    r2[:shoulder_y] = 0; a2[:shoulder_y] = False
    span = shoulder_y - top_y
    for y in range(top_y, shoulder_y):
        ny = shoulder_y - int((shoulder_y - y) * f)
        a_row = a[y]; r2[ny][a_row] = rgb[y][a_row]; a2[ny] |= a_row
    return r2, a2

def lean(rgb, a, hip_y, px):
    """Upper body leans px sideways, sheared toward the hips."""
    r2 = np.zeros_like(rgb); a2 = np.zeros_like(a)
    H = rgb.shape[0]
    for y in range(H):
        s = int(round(px * max(0, hip_y - y) / max(1, hip_y))) if y < hip_y else 0
        r2[y] = np.roll(rgb[y], s, 0); a2[y] = np.roll(a[y], s, 0)
    return r2, a2

manifest = {}
for st in STAGES:
    S, (fx, fy) = st["size"], st["feet"]
    im, fg = load(st["base"])
    ys, xs = np.nonzero(fg)
    cell = (xs.max() - xs.min() + 1) / st["tw"]
    ax, ay = talons(fg)
    _, _, base_spread = talons(fg, True)
    def pose(name, W=S, H=S, rescale=False):
        pim, pfg = load(name)
        px, py, sp = talons(pfg, True)
        c = cell * (sp / base_spread) if rescale else cell
        return sample(pim, pfg, px, py, c, W, H, fx, fy)
    base = sample(im, fg, ax, ay, cell, S, S, fx, fy)
    still = outline(*base)
    n = st["n"]
    rgba(*still).save(f"{OUT}/ashwing_s{n}_fire.png")
    rows = np.nonzero(base[1].any(1))[0]; top = rows.min()
    hip = int(fy - (fy - top) * 0.35); shoulder = int(top + (fy - top) * 0.45)
    # idle: breath + flame flicker
    idle = [still,
            outline(*breathe(flicker(base[0], base[1], 1), base[1], hip, 1)),
            outline(flicker(base[0], base[1], 2), base[1]),
            outline(*breathe(flicker(base[0], base[1], 3), base[1], hip, 1))]
    # walk (hover flap): base, up, base, down
    up = pose(st["up"])
    if st["down"]:
        dn = pose(st["down"])
    else:
        dn = squash_wings(base[0], base[1], top, shoulder)
    walk = [still, outline(*up), outline(flicker(base[0], base[1], 4), base[1]), outline(*dn)]
    # attack: wind-up, jet growing, full blast, recover
    AW = st["aw"]
    bl = pose(st["blast"], AW, S, rescale=True)
    def wide(rgb_a):
        r, a = rgb_a; R = np.zeros((S, AW, 3), int); A = np.zeros((S, AW), bool)
        R[:, :S], A[:, :S] = r, a; return R, A
    if st["jet_only"]:
        # keep the locked body; add only the fire jet (pixels right of the body's reach)
        body_r = np.nonzero(base[1].any(0))[0].max()
        jet_a = bl[1].copy(); jet_a[:, : body_r + 1] = False
        R, A = wide(base); R[jet_a] = bl[0][jet_a]; A |= jet_a
        blast = (R, A)
        mouth_x = body_r
    else:
        blast = bl
        mouth_x = np.nonzero(base[1].any(0))[0].max() - 2
    def jet_upto(frac):
        R, A = blast[0].copy(), blast[1].copy()
        jet_cols = np.nonzero(A[:, mouth_x:].any(0))[0]
        if len(jet_cols):
            cut = mouth_x + int(jet_cols.max() * frac)
            A[:, cut + 1:] = False
        return R, A
    windup = wide(lean(base[0], base[1], hip, -3))
    attack = [wide(still), outline(*windup), outline(*jet_upto(0.25)), outline(*jet_upto(0.6)),
              outline(*blast), outline(flicker(blast[0], blast[1], 7), blast[1]),
              outline(flicker(blast[0], blast[1], 8), blast[1]), wide(still)]
    def strip(frames, W, name):
        s = Image.new("RGBA", (W * len(frames), S), (0, 0, 0, 0))
        for i, fr in enumerate(frames):
            s.paste(rgba(*fr), (i * W, 0))
        s.save(f"{OUT}/{name}")
    strip(idle, S, f"ashwing_s{n}_fire_idle.png")
    strip(walk, S, f"ashwing_s{n}_fire_fly.png")
    strip(attack, AW, f"ashwing_s{n}_fire_blast.png")
    manifest[n] = dict(size=S, attack_w=AW, cell=round(cell, 3))
    print("stage", n, manifest[n])
json.dump(manifest, open(f"{OUT}/bake.json", "w"), indent=1)
