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

PAD_X, PAD_TOP = 14, 6
N_IDLE = 6
IDLE_MS = [170] * N_IDLE
ATTACK_MS = [150, 70, 200, 160]
FLY_MS = [90, 80, 90, 90, 80, 90]
# Breath per idle frame (rows closed up) and attack (lean px at the top, rows closed up).
BREATH = [0, 1, 1, 2, 1, 1]
ATTACK = [(-2, 1), (4, 0), (6, 0), (2, 0)]
OUT = "assets/units/beast_anim"
BEASTS = ["stone_titan", "storm_beast", "inferno", "tentacle", "leviathan", "solar_lion"]
ELEMENTS = ["fire", "water", "earth", "wind", "energy", "void"]

# Creature motion recipes (v0.14.31, creator: "flames moving on the fire, birds flying,
# serpent water dragon to twirl its body, and other creative ideas").
#   fire    - flame and lava pixels flow (colour waves rise) and flame tips flicker
#   glow    - glowing lines pulse with a travelling glint (cracks, eyes, runes)
#   crackle - energy sparks flash white along the glowing lines
#   coil    - the whole body twirls in a slow S-wave, rising from the anchored base
#   writhe  - only the top of the creature (tentacles, plumes) waves
#   flutter - feathers / fins ripple lightly at the top
#   flap    - real wing flaps from the bird wing layers (fly row) with a body bob
LEADS = {
    "stone_titan": ["glow"], "storm_beast": ["flutter", "crackle", "glow"],
    "inferno": ["fire"], "tentacle": ["writhe", "glow"], "leviathan": ["coil", "glow"],
    "solar_lion": ["fire", "flutter"],
}
BROODS = {
    "fire": [["fire"], ["fire", "coil"], ["fire"], ["fire", "flutter"], ["fire", "crackle"], ["fire", "writhe"]],
    "water": [["glow"], ["coil", "glow"], ["glow"], ["flutter", "glow"], ["writhe", "glow"], ["glow", "flutter"]],
    "earth": [["glow"], ["glow"], ["glow"], ["flutter", "glow"], ["glow"], ["glow"]],
    "wind": [["flutter", "glow"], ["flutter", "glow"], ["flutter"], ["flutter", "crackle"], ["flutter", "crackle"], ["flutter", "glow"]],
    "energy": [["fire", "flutter"], ["coil", "crackle"], ["crackle", "glow"], ["flutter", "crackle"], ["crackle"], ["crackle", "writhe"]],
    "void": [["glow"], ["writhe", "glow"], ["glow"], ["flutter", "glow"], ["glow", "crackle"], ["writhe", "glow"]],
}
BIRDS = {"water": ["glow", "flutter"], "wind": ["glow", "flutter", "crackle"], "earth": ["glow"]}


def _hsv(a):
    rgb = a[..., :3].astype(float) / 255.0
    mx, mn = rgb.max(-1), rgb.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1e-3)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return rgb, mx, sat, r, g, b


def masks(a):
    rgb, v, sat, r, g, b = _hsv(a)
    solid = a[..., 3] > 0
    fire = solid & (r >= g) & (g >= b * 0.9) & (sat > 0.45) & (v > 0.55)
    glow = solid & ~fire & (sat > 0.35) & (v > 0.62)
    return fire, glow


def ramp_shift(a, m, shift):
    """Move each masked pixel up or down its own colour ramp (sorted by brightness)
    by an integer step: colour cycling, so no new colours appear."""
    out = a.copy()
    cols = a[m][:, :3]
    if len(cols) == 0:
        return out
    uniq, inv = np.unique(cols, axis=0, return_inverse=True)
    lum = uniq.astype(int) @ np.array([3, 6, 1])
    order = np.argsort(lum)
    rank = np.empty_like(order)
    rank[order] = np.arange(len(order))
    lvl = np.clip(rank[inv.ravel()] + shift[m], 0, len(uniq) - 1)
    out[m, :3] = uniq[order[lvl]]
    return out


def color_fx(a, fx, f, n):
    fire, glow = masks(a)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    ph = 2 * np.pi * f / n
    out = a
    if "fire" in fx and fire.any():
        # Heat rises: brightness waves travel up through flames and lava.
        shift = np.round(1.6 * np.sin(ph * 2 + yy * 0.45 + xx * 0.18)).astype(int)
        out = ramp_shift(out, fire, shift)
        # Flame tips: each column's top flame pixel licks up or pulls down a pixel.
        top = fire & ~np.vstack([np.zeros((1, w), bool), fire[:-1]])
        ys, xs = np.nonzero(top)
        for y, x in zip(ys, xs):
            lick = int(round(1.2 * np.sin(ph * 2 + x * 0.9))) + (1 if (x * 7 + f * 3) % 5 == 0 else 0)
            if lick > 0:
                for k in range(1, lick + 1):
                    if y - k >= 0 and out[y - k, x, 3] == 0:
                        out[y - k, x] = out[y, x]
            elif lick < 0 and y + 1 < h and fire[y + 1, x]:
                out[y, x] = 0
    if "glow" in fx and glow.any():
        shift = np.round(1.1 * np.sin(ph + (xx + yy) * 0.16)).astype(int)
        out = ramp_shift(out, glow, shift)
    if "crackle" in fx and (glow | fire).any():
        lit = (glow | fire) & (((xx * 13 + yy * 7 + f * 29) % 23) == 0)
        out = out.copy()
        out[lit, :3] = (255, 255, 240)
    return out


def wave_rows(a, top, feet, amp, phase, mode):
    """Shift whole rows sideways in a travelling wave. coil: grows from the base up;
    writhe / flutter: only the top part of the creature moves."""
    h = feet - top
    out = np.zeros_like(a)
    for y in range(a.shape[0]):
        up = (feet - y) / max(1, h)
        if mode == "coil":
            weight = max(0.0, up) ** 1.2
        else:
            band = 0.4 if mode == "writhe" else 0.3
            weight = min(1.0, max(0.0, (up - (1 - band)) / band))
        dx = int(round(amp * weight * np.sin(phase + up * (2.6 if mode == "coil" else 5.0))))
        out[y] = np.roll(a[y], dx, axis=0)
    return close_gaps(out)


def close_gaps(out):
    alpha = out[..., 3] > 0
    gap = (~alpha[1:-1]) & alpha[:-2] & alpha[2:]
    ys, xs = np.nonzero(gap)
    out[ys + 1, xs] = out[ys, xs]
    return out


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


def frame(a, top, feet, lean, drop, seams=None):
    """One frame from the padded RGBA array a (feet row = feet)."""
    out = a.copy()
    if drop:
        rows = (seams or seam_rows(a, top, feet, 2))[:drop]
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


def pad(img, extra_top=0):
    a = np.asarray(img.convert("RGBA")).copy()
    a[a[..., 3] < 128] = 0
    a[..., 3][a[..., 3] > 0] = 255
    w, h = img.size
    base = np.zeros((h + PAD_TOP + extra_top, w + 2 * PAD_X, 4), np.uint8)
    base[PAD_TOP + extra_top:, PAD_X:PAD_X + w] = a
    return base


def top_of(a):
    return int(np.nonzero(a[..., 3].any(axis=1))[0][0])


def animate(base, feet, fx, f, n, lean=0, drop=0):
    top = top_of(base)
    # Seams come from the still picture, so the breath closes the same rows every frame.
    seams = seam_rows(base, top, feet, 2)
    out = color_fx(base, fx, f, n)
    ph = 2 * np.pi * f / n
    size = feet - top
    if "coil" in fx:
        out = wave_rows(out, top, feet, max(3, round(size * 0.05)), ph, "coil")
    if "writhe" in fx:
        out = wave_rows(out, top, feet, max(2, round(size * 0.035)), ph, "writhe")
    if "flutter" in fx:
        out = wave_rows(out, top, feet, 1, ph * 2, "flutter")
    return frame(out, top, feet, lean, drop, seams)


def flap(wings, root_y, k):
    """Wing pose k of 6 from the raised wing layer: up, half, down, down, half, up.
    Rows are resampled about the wing root, so every pixel stays a whole source pixel."""
    scale = [1.0, 0.45, -0.55, -0.7, 0.4, 1.0][k]
    if scale == 1.0:
        return wings
    out = np.zeros_like(wings)
    h = wings.shape[0]
    for y in range(h):
        if scale == 0:
            continue
        sy = root_y + (y - root_y) / scale
        sy = int(round(sy))
        if 0 <= sy < h and ((scale > 0 and sy <= root_y) or (scale < 0 and sy <= root_y)):
            out[y] = wings[sy]
    return out


def write(rows, name, out_dir, feet_xy):
    cw = max(r[0].shape[1] for r in rows)
    ch = max(r[0].shape[0] for r in rows)
    sheet = np.zeros((ch * len(rows), cw * N_IDLE, 4), np.uint8)
    for ri, frames in enumerate(rows):
        for i, fr in enumerate(frames):
            sheet[ri * ch:ri * ch + fr.shape[0], i * cw:i * cw + fr.shape[1]] = fr
    Image.fromarray(sheet, "RGBA").save(os.path.join(out_dir, f"{name}.png"))
    return {"sheet": f"{OUT}/{name}.png", "w": cw, "h": ch, "feet": list(feet_xy)}


def bake(img, feet_xy, name, out_dir, fx):
    base = pad(img)
    feet = feet_xy[1] + PAD_TOP
    idle = [animate(base, feet, fx, f, N_IDLE, 0, BREATH[f]) for f in range(N_IDLE)]
    attack = [animate(base, feet, fx, f + 1, N_IDLE, lean, drop) for f, (lean, drop) in enumerate(ATTACK)]
    e = write([idle, attack], name, out_dir, (feet_xy[0] + PAD_X, feet))
    e["rows"] = {"idle": 0, "attack": 1, "walk": 0}
    return e


def bake_bird(body, wings, feet_xy, name, out_dir, fx):
    """Birds with separate wing layers: idle wings breathe, the fly row really flaps."""
    b = pad(body)
    wg = pad(wings)
    feet = feet_xy[1] + PAD_TOP
    ys = np.nonzero(wg[..., 3].any(axis=1))[0]
    root = int(ys[0] + (ys[-1] - ys[0]) * 0.85)
    def comp(wk, bob):
        out = b.copy()
        wl = flap(wg, root, wk) if wk is not None else wg
        m = wl[..., 3] > 0
        out[m] = wl[m]
        if bob:
            out = np.roll(out, -bob, axis=0)
        return out
    full = comp(None, 0)
    idle = [animate(full, feet, fx, f, N_IDLE, 0, BREATH[f]) for f in range(N_IDLE)]
    attack = [animate(full, feet, fx, f + 1, N_IDLE, lean, drop) for f, (lean, drop) in enumerate(ATTACK)]
    bob = [0, 1, 2, 2, 1, 0]
    fly = []
    for k in range(6):
        fr = comp(k, bob[k])
        fly.append(color_fx(fr, fx, k, 6))
    e = write([idle, attack, fly], name, out_dir, (feet_xy[0] + PAD_X, feet))
    e["rows"] = {"idle": 0, "attack": 1, "walk": 2}
    e["lift"] = 14
    return e


def anims(entry):
    rows = entry["rows"]
    def strip(row, ms, loop, extra=None):
        d = {"sheet": entry["sheet"], "w": entry["w"], "h": entry["h"], "row": row,
             "frames": len(ms), "ms": ms, "loop": loop, "feet": entry["feet"]}
        d.update(extra or {})
        return d
    walk = strip(rows["walk"], FLY_MS if "lift" in entry else IDLE_MS, True,
                 {"lift": entry["lift"]} if "lift" in entry else None)
    return {"idle": strip(0, IDLE_MS, True), "walk": walk,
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
            manifest[src] = anims(bake(Image.open(os.path.join(project, src)), (48, 93), f"brood_{el}_{i}", out_dir, BROODS[el][i]))
    # 2) The water / wind / earth birds, flapping from their wing layers
    #    (the fire Ashwing keeps its own hand-made animation).
    L = "assets/units/kaiju_v2/layers/"
    for el in ["water", "wind", "earth"]:
        for s, (size, fy) in enumerate([(96, 93), (128, 125), (160, 157)]):
            st = "" if s == 0 else f"_s{s + 1}"
            body = Image.open(os.path.join(project, f"{L}body{st}_{el}.png"))
            wings = Image.open(os.path.join(project, f"{L}wings{st}_{el}.png"))
            src = f"assets/units/kaiju_v2/ashwing_s{s + 1}_{el}.png"
            manifest[src] = anims(bake_bird(body, wings, (size // 2, fy), f"bird_s{s + 1}_{el}", out_dir, BIRDS[el]))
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
            src = f"assets/units/leads/{b}_{s}.png"
            manifest[src] = anims(bake(small, (-org[0], -org[1]), f"lead_{b}_{s}", out_dir, LEADS[b]))
    json.dump(manifest, open(os.path.join(out_dir, "manifest.json"), "w"), indent=1)
    print("baked", len(manifest), "Kaiju flipbooks")


if __name__ == "__main__":
    main()
