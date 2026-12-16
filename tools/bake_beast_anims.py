#!/usr/bin/env python3
"""Bake drawn-style idle + attack flipbooks for Kaiju and monsters (v0.14.30).

Kaiju art is one whole sprite (no cut parts), so the frames are made by moving whole
rows of pixels, offline, never by rotating or filtering:
  idle   - a breath: the upper body sinks 1-2 px by closing up the most uniform belly rows
           (seam rows), so no detail row is lost, then rises again.
  attack - a lunge facing right: wind-up (lean back, crouch), strike (lean forward),
           impact (full reach, held), recover. Rows above the hips slide sideways; the
           legs between shear by whole pixels; the feet never move.
Every frame keeps the original palette. Strips are 4 frames wide: row 0 idle, row 1 attack.
Kaiju lead designs (big 288 px illustrations) are first reduced to the exact size the board
draws them at (majority vote, shared grid), so they also become true 1:1 pixels.

usage: python3 -I tools/bake_beast_anims.py <project dir>
Writes assets/units/beast_anim/*.png and manifest.json (read by scripts/ui/beast_anim.gd).
"""
import json, os, sys
from PIL import Image
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bake_rig_poses import reduce, palette_of  # noqa: E402

PAD_X, PAD_TOP = 10, 6
IDLE_MS = [300, 230, 300, 230]
ATTACK_MS = [150, 70, 200, 160]
# (lean px at the top, rows closed up) per frame. Lean is toward the facing side.
IDLE = [(0, 0), (0, 1), (0, 2), (0, 1)]
ATTACK = [(-2, 1), (4, 0), (6, 0), (2, 0)]
OUT = "assets/units/beast_anim"
BEASTS = ["stone_titan", "storm_beast", "inferno", "tentacle", "leviathan", "solar_lion"]
ELEMENTS = ["fire", "water", "earth", "wind", "energy", "void"]


def seam_rows(a, top, feet, k):
    """The k rows in the belly band that differ least from the row above (closing them
    up is invisible). Returns them bottom-first."""
    h = feet - top
    lo, hi = top + int(h * 0.35), top + int(h * 0.75)
    scores = []
    for y in range(max(lo, 1), hi):
        d = np.any(a[y] != a[y - 1], axis=-1).sum()
        scores.append((d, y))
    scores.sort()
    picked = []
    for _, y in scores:
        if all(abs(y - p) > 3 for p in picked):
            picked.append(y)
        if len(picked) == k:
            break
    return sorted(picked, reverse=True)


def frame(a, top, feet, lean, drop):
    """One frame from the padded RGBA array a (feet row = feet)."""
    out = a.copy()
    if drop:
        rows = seam_rows(a, top, feet, drop)
        keep = [y for y in range(a.shape[0]) if y not in rows]
        # Delete the seam rows and pad the top, so everything above them sinks.
        out = np.concatenate([np.zeros((drop,) + a.shape[1:], a.dtype), a[keep]], axis=0)
    if lean:
        h = feet - top
        hips = feet - int(h * 0.18)
        band = max(1, int(h * 0.38))
        res = np.zeros_like(out)
        for y in range(out.shape[0]):
            f = min(1.0, max(0.0, (hips - y) / band))
            dx = int(round(lean * f))
            res[y] = np.roll(out[y], dx, axis=0)
        out = res
        # Close 1 px stair gaps left between rows that slid different amounts.
        alpha = out[..., 3] > 0
        gap = (~alpha[1:-1]) & alpha[:-2] & alpha[2:]
        ys, xs = np.nonzero(gap)
        out[ys + 1, xs] = out[ys, xs]
    return out


def bake(img, feet_xy, name, out_dir):
    a = np.asarray(img.convert("RGBA")).copy()
    a[a[..., 3] < 128] = 0
    a[..., 3][a[..., 3] > 0] = 255
    ys = np.nonzero(a[..., 3].any(axis=1))[0]
    top = int(ys[0])
    w, h = img.size
    cw, ch = w + 2 * PAD_X, h + PAD_TOP
    base = np.zeros((ch, cw, 4), np.uint8)
    base[PAD_TOP:, PAD_X:PAD_X + w] = a
    feet = feet_xy[1] + PAD_TOP
    top += PAD_TOP
    sheet = np.zeros((ch * 2, cw * 4, 4), np.uint8)
    for row, frames in enumerate([IDLE, ATTACK]):
        for i, (lean, drop) in enumerate(frames):
            sheet[row * ch:(row + 1) * ch, i * cw:(i + 1) * cw] = frame(base, top, feet, lean, drop)
    path = f"{OUT}/{name}.png"
    Image.fromarray(sheet, "RGBA").save(os.path.join(out_dir, f"{name}.png"))
    return {"sheet": path, "w": cw, "h": ch, "feet": [feet_xy[0] + PAD_X, feet]}


def anims(entry):
    strip = lambda row, ms, loop: {"sheet": entry["sheet"], "w": entry["w"], "h": entry["h"],
                                   "row": row, "frames": 4, "ms": ms, "loop": loop, "feet": entry["feet"]}
    return {"idle": strip(0, IDLE_MS, True), "walk": strip(0, IDLE_MS, True),
            "attack": strip(1, ATTACK_MS, False), "feet": entry["feet"]}


def main():
    project = sys.argv[1]
    out_dir = os.path.join(project, OUT)
    os.makedirs(out_dir, exist_ok=True)
    manifest = {}
    # 1) Brood support creatures: 96 cell, feet 48,93, already true pixels.
    for el in ELEMENTS:
        for i in range(6):
            src = f"assets/units/broods/{el}_{i}.png"
            manifest[src] = anims(bake(Image.open(os.path.join(project, src)), (48, 93), f"brood_{el}_{i}", out_dir))
    # 2) The water / wind / earth birds (fire Ashwing has its own art-thread animation).
    for el in ["water", "wind", "earth"]:
        for s, (size, fy) in enumerate([(96, 93), (128, 125), (160, 157)]):
            src = f"assets/units/kaiju_v2/ashwing_s{s + 1}_{el}.png"
            manifest[src] = anims(bake(Image.open(os.path.join(project, src)), (size // 2, fy), f"bird_s{s + 1}_{el}", out_dir))
    # 3) Kaiju lead designs, reduced to the size the board shows them (86 / 100 / 114 px).
    for b in BEASTS:
        stages = [Image.open(os.path.join(project, f"assets/units/leads/{b}_{s}.png")).convert("RGBA") for s in range(3)]
        pal = palette_of(stages, 60)
        for s, img in enumerate(stages):
            extent = 86 + 14 * s
            k = extent / max(img.size)
            bbox = img.getbbox()
            feet = ((bbox[0] + bbox[2]) / 2.0, bbox[3])
            small, org = reduce(img, feet, k, pal)
            fx, fy = -org[0], -org[1]
            src = f"assets/units/leads/{b}_{s}.png"
            manifest[src] = anims(bake(small, (fx, fy), f"lead_{b}_{s}", out_dir))
    json.dump(manifest, open(os.path.join(out_dir, "manifest.json"), "w"), indent=1)
    print("baked", len(manifest), "Kaiju flipbooks")


if __name__ == "__main__":
    main()
