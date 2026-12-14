"""v0.14.10 battlefield readability (creator playtest: hexes too bright, blend together).

Reads the approved terrain v3 tiles (docs/art_reference/terrain_v3_tiles_src, 128x148 = 64x74
logical pixels at 2x) and writes calmer versions to assets/terrain/v2:
  - ground BRIGHTNESS x0.83 and SATURATION x0.87 (ChatGPT review: 15-20% darker, 10-15% less saturated)
  - inner bevel (ring 2) at 40% of its old strength
  - baked dark rim (ring 1) softened to a ~20% darkening; the grid is drawn by the board instead
Whole pixels are kept: work happens on the 64x74 grid, then exact x2 nearest.
Run: python3 tools/soften_terrain_v3.py
"""
import os
import numpy as np
from PIL import Image


def erode(m):
    p = np.pad(m, 1)
    return m & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]


def grow_fill(rgb, known):
    """Copy colours outward from known pixels, one 4-neighbour step at a time (numpy only)."""
    rgb, known = rgb.copy(), known.copy()
    for _ in range(4):
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            src_k = np.roll(known, (dy, dx), (0, 1))
            src_c = np.roll(rgb, (dy, dx), (0, 1))
            take = src_k & ~known
            rgb[take] = src_c[take]
            known = known | take
    return rgb

SRC = "docs/art_reference/terrain_v3_tiles_src"
DST = "assets/terrain/v2"
BRIGHT, SAT, BEVEL, RIM = 0.83, 0.87, 0.4, 0.8
NAMES = ["plains", "forest_floor", "hills", "desert", "shallow", "ocean", "volcanic", "hive", "urban_ground"]

for n in NAMES:
    big = np.asarray(Image.open(f"{SRC}/{n}.png").convert("RGBA"))
    a = big[::2, ::2].astype(np.float32)
    mask = a[..., 3] > 0
    ring1 = mask & ~erode(mask)
    inner1 = mask & ~ring1
    ring2 = inner1 & ~erode(inner1)
    core = inner1 & ~ring2
    # rebuild ring 1 + 2 from the nearest untouched pixel, then re-apply a softer bevel and rim
    rgb = a[..., :3].copy()
    fill = grow_fill(rgb, core)
    H, W = mask.shape
    yy, xx = np.mgrid[0:H, 0:W]
    light = (yy + xx * 0.55) < H * 0.62
    r2l, r2d = ring2 & light, ring2 & ~light
    rgb[ring2] = fill[ring2]
    rgb[r2l] = rgb[r2l] + BEVEL * (rgb[r2l] * 0.15 + 12)
    rgb[r2d] = rgb[r2d] * (1 - BEVEL * 0.28)
    rgb[ring1] = fill[ring1] * RIM
    # calmer ground: desaturate toward luminance, then darken
    lum = (rgb * [0.299, 0.587, 0.114]).sum(-1, keepdims=True)
    rgb = (lum + (rgb - lum) * SAT) * BRIGHT
    out = np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype(np.uint8)
    Image.fromarray(out).resize((W * 2, H * 2), Image.NEAREST).save(f"{DST}/{n}.png")
    print(n, "ok")
