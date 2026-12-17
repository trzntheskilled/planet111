#!/usr/bin/env python3
"""Bake drawn-style pose parts for the modular mech rig (v0.14.28 Vanguard test).

Input: the high-res cut parts of assets/units/rig/<class>_<series>_<mk>.res, dumped to PNG
plus meta.json by tools/dump_rig_parts.gd. Output: assets/units/rig_pose/<class>/ holding
one true-pixel PNG per part pose and manifest.json.

Every pose is made ONCE, offline, at the source resolution (about 3 source px per game
pixel), then reduced to whole game pixels with a palette-locked majority vote. Nothing is
rotated at runtime: the game only stacks these finished pieces with whole-pixel nudges and
draws one outer outline round the finished mech (scripts/ui/mech_pose.gd).

usage: python3 -I tools/bake_rig_poses.py <dumped parts dir> <project dir> [class]
"""
import json, math, os, sys
from PIL import Image
import numpy as np

SLOTS = ["head", "chest", "left_arm", "right_arm", "legs"]
# Game pixels per source pixel for Mk I-III: the same on-map size the rig drew before
# (board_view: height (104 + 8 * tier) / 56, mech_rig: z / 5.6).
SCALE = {1: 104 / 56 / 5.6, 2: 112 / 56 / 5.6, 3: 120 / 56 / 5.6}
# Arm poses in degrees, screen clockwise (Godot sign), per class. left_arm is the leading
# arm (the side the mech faces), right_arm the trailing one (drawn in front of the chest).
BODY = {"head": {"rest": 0}, "chest": {"rest": 0}, "legs": {"rest": 0}}
POSES = {
    # Vanguard: a lead-hand punch.
    # v0.14.34: + a level thrust and a forward shield bash for the combo.
    "melee": {"left_arm": {"rest": 0, "cock": 16, "reach": -40, "punch": -80, "thrust": -88},
              "right_arm": {"rest": 0, "brace": 10, "swing": 20, "bash": -70}},
    # Bastion: both fists rise out wide, then slam down into the ground.
    # v0.14.34: + a lead jab and a trailing haymaker (Bastion fights with fists + back missiles).
    "heavy": {"left_arm": {"rest": 0, "lift": -16, "high": -28, "slam": 10, "cock": 16, "punch": -80},
              "right_arm": {"rest": 0, "lift": 16, "high": 28, "slam": -10, "brace": 10, "bash": -60}},
    # Lancer: raises the lead arm level and fires an energy shot from the hand.
    "sniper": {"left_arm": {"rest": 0, "reach": -45, "aim": -86, "kick": -92},
               "right_arm": {"rest": 0, "brace": 8}},
    # Warden: a one-two, lead jab then the trailing arm crosses the body.
    "assault": {"left_arm": {"rest": 0, "cock": 14, "jab": -78, "reach": -36},
                "right_arm": {"rest": 0, "brace": 10, "cross": -40}},
}


# Weapon holds, shared by every class (v0.14.32, creator: rifles take both hands).
# The game picks, per design, the lead / grip pair whose fists meet a rifle best.
HOLD_LEAD = {f"hold{-a}": a for a in (-5, -15, -25, -35, -45, -55, -65)}
HOLD_GRIP = {f"grip{-a}": a for a in (-30, -42, -54, -66, -78, -90)}
# v0.14.35 shouldered aim: the arm bends at the elbow (upper arm angle, forearm angle), so
# the rifle sits level at chest height with the stock at the shoulder and both hands on it.
# v0.14.37: the bend is SOLVED per design (two-bone IK at bake time) so the fists land
# exactly on a fixed aim line: the grip hand at AIM_GRIP (game px from the near shoulder),
# the lead hand AIM_DIST px farther along the same line (the game picks the distance that
# matches each rifle's grip-to-foregrip span).
AIM_GRIP = (12, 9)
AIM_DIST = (16, 20, 24, 28, 32, 36, 40, 44)
IK_CLASSES = ("sniper", "assault")
# Sword: the lead hand raises the blade, then cuts.
SWORD = {"left_arm": {"guard": -60, "raise": -125, "cut": -20}}


def fist(img, pivot, deg):
    """The fist of an arm pose: centre of the pixels farthest along the arm, relative to the
    pivot, in source pixels."""
    a = np.asarray(img)[..., 3] > 0
    ys, xs = np.nonzero(a)
    rad = math.radians(deg)
    d = np.array([-math.sin(rad), math.cos(rad)])
    proj = (xs - pivot[0]) * d[0] + (ys - pivot[1]) * d[1]
    m = proj >= proj.max() - 12
    return float(xs[m].mean() - pivot[0]), float(ys[m].mean() - pivot[1])


def _cut(px, n):
    strip = Image.fromarray(px.reshape(1, -1, 3).astype(np.uint8), "RGB")
    q = strip.quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    used = sorted(set(np.asarray(q).ravel().tolist()))
    return np.asarray(q.getpalette()[: 3 * 256]).reshape(-1, 3)[used].tolist()


def palette_of(images, colors=44):
    """One palette for the whole class. The small glowing lights (cyan lamps, red
    vents) get their own share so a majority of armour colours cannot swallow them."""
    tiles = [np.asarray(im.convert("RGBA")) for im in images]
    px = np.concatenate([t[t[..., 3] > 128][:, :3] for t in tiles]).astype(int)
    mx, mn = px.max(1), px.min(1)
    sat = (mx - mn) / np.maximum(mx, 1)
    cyan = (px[:, 2] > px[:, 0] + 40) & (px[:, 1] > px[:, 0] + 30) & (sat > 0.35)
    red = (px[:, 0] > px[:, 1] + 70) & (px[:, 0] > px[:, 2] + 50) & (px[:, 1] < 110)
    cols = _cut(px[~(cyan | red)], colors) + _cut(px[cyan], 8) + _cut(px[red], 6)
    pal = Image.new("P", (1, 1))
    flat = [c for rgb in cols for c in rgb]
    pal.putpalette(flat + flat[:3] * (256 - len(cols)))
    return pal


def reduce(img, pivot, s, pal):
    """Majority-vote reduction on a grid anchored at the pivot (so every part of every
    series shares one pixel grid). Returns (native RGBA image, native origin offset)."""
    a = np.asarray(img.convert("RGBA"))
    h, w = a.shape[:2]
    q = np.asarray(img.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE))
    lut = np.asarray(pal.getpalette()[: 3 * 256], dtype=np.uint8).reshape(-1, 3)
    luma = lut.astype(int) @ np.array([3, 6, 1])
    opaque = a[..., 3] > 128
    px, py = pivot
    x0 = math.floor((0 - px) * s)
    x1 = math.ceil((w - px) * s)
    y0 = math.floor((0 - py) * s)
    y1 = math.ceil((h - py) * s)
    out = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
    for j in range(y0, y1):
        sy0 = max(0, int(math.floor(py + j / s)))
        sy1 = min(h, int(math.ceil(py + (j + 1) / s)))
        for i in range(x0, x1):
            sx0 = max(0, int(math.floor(px + i / s)))
            sx1 = min(w, int(math.ceil(px + (i + 1) / s)))
            if sx1 <= sx0 or sy1 <= sy0:
                continue
            m = opaque[sy0:sy1, sx0:sx1]
            if m.mean() < 0.45:
                continue
            idx = q[sy0:sy1, sx0:sx1][m]
            counts = np.bincount(idx, minlength=len(lut)).astype(float)
            # Thin dark contour lines lose majority votes at ~3:1; weight them so the
            # drawn panel lines survive the reduction.
            counts[luma < 260] *= 1.7
            c = lut[int(np.argmax(counts))]
            out[j - y0, i - x0] = (c[0], c[1], c[2], 255)
    return Image.fromarray(out, "RGBA"), (x0, y0)


def posed(img, pivot, deg):
    """Rotate a part about its pivot at source resolution (nearest, so no new colours)."""
    if deg == 0:
        return img, pivot
    w, h = img.size
    r = int(math.hypot(max(pivot[0], w - pivot[0]), max(pivot[1], h - pivot[1]))) + 2
    canvas = Image.new("RGBA", (2 * r, 2 * r))
    canvas.paste(img, (int(r - pivot[0]), int(r - pivot[1])))
    # PIL turns counter-clockwise; the rig's angles are screen clockwise.
    canvas = canvas.rotate(-deg, resample=Image.NEAREST, center=(r, r))
    box = canvas.getbbox()
    return canvas.crop(box), (r - box[0] - (pivot[0] - int(pivot[0])), r - box[1] - (pivot[1] - int(pivot[1])))


def arm_geom(img, pivot, elbow=0.5):
    """Shoulder-to-fist axis u, the split distance e along it, and the real elbow E (the
    centre of the arm's pixels at the split, which need not lie on the straight line when
    the socket sits at the edge of a shoulder pad), all relative to the pivot."""
    fx, fy = fist(img, pivot, 0)
    ln = math.hypot(fx, fy)
    ux, uy = fx / ln, fy / ln
    a = np.asarray(img)[..., 3] > 0
    ys, xs = np.nonzero(a)
    proj = (xs - pivot[0]) * ux + (ys - pivot[1]) * uy
    e = ln * elbow
    band = np.abs(proj - e) < 4
    E = (float(xs[band].mean() - pivot[0]), float(ys[band].mean() - pivot[1])) if band.any() else (ux * e, uy * e)
    return (ux, uy), e, E, (fx, fy)


def posed2(img, pivot, a1, a2, elbow=0.5, overlap=3):
    """Bend an arm at its elbow: the upper arm turns a1 about the shoulder, the forearm
    turns a2 about the elbow (both from the rest pose, screen clockwise). Returns the image,
    the pivot inside it and the fist relative to the pivot (source pixels)."""
    (ux, uy), e, E, (fx, fy) = arm_geom(img, pivot, elbow)
    ln = math.hypot(fx, fy)
    a = np.asarray(img).copy()
    ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    proj = (xs - pivot[0]) * ux + (ys - pivot[1]) * uy
    up = a.copy(); up[proj > e + overlap] = 0
    lo = a.copy(); lo[proj < e - overlap] = 0
    upper, pu = posed(Image.fromarray(up, "RGBA"), pivot, a1)
    elb = (pivot[0] + E[0], pivot[1] + E[1])
    fore, pf = posed(Image.fromarray(lo, "RGBA"), elb, a2)
    r1 = math.radians(a1)
    # Where the elbow went when the upper arm turned (clockwise on screen, y down).
    ex = E[0] * math.cos(r1) - E[1] * math.sin(r1)
    ey = E[0] * math.sin(r1) + E[1] * math.cos(r1)
    pad = int(ln * 2) + 8
    canvas = Image.new("RGBA", (2 * pad, 2 * pad))
    canvas.alpha_composite(upper, (int(round(pad - pu[0])), int(round(pad - pu[1]))))
    canvas.alpha_composite(fore, (int(round(pad + ex - pf[0])), int(round(pad + ey - pf[1]))))
    box = canvas.getbbox()
    out = canvas.crop(box)
    pv = (pad - box[0], pad - box[1])
    # The fist: the forearm pixels farthest along the turned rest direction.
    r2 = math.radians(a2)
    fl = math.hypot(fx - E[0], fy - E[1])
    vx, vy = (fx - E[0]) / fl, (fy - E[1]) / fl
    dx, dy = vx * math.cos(r2) - vy * math.sin(r2), vx * math.sin(r2) + vy * math.cos(r2)
    fa = np.asarray(fore)[..., 3] > 0
    fys, fxs = np.nonzero(fa)
    pr = (fxs - pf[0]) * dx + (fys - pf[1]) * dy
    mm = pr >= pr.max() - 12
    ffx, ffy = float(fxs[mm].mean() - pf[0]), float(fys[mm].mean() - pf[1])
    return out, pv, (ex + ffx, ey + ffy)


def solve2(pivot_img, img, target):
    """Two-bone IK: angles (a1, a2) that put the fist of `img` (pivot at pivot_img) on
    `target` (source px from the pivot), elbow kept low. Returns (a1, a2, reached)."""
    _, _, E, (fx, fy) = arm_geom(img, pivot_img)
    F = (fx - E[0], fy - E[1])
    l1, l2 = math.hypot(*E), math.hypot(*F)
    tx, ty = target
    d = math.hypot(tx, ty)
    reached = l1 + l2 - 1 >= d >= abs(l1 - l2) + 1
    d = min(max(d, abs(l1 - l2) + 1), l1 + l2 - 1)
    base = math.atan2(ty, tx)
    k = math.acos(max(-1.0, min(1.0, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d))))
    best = None
    for sgn in (1, -1):
        t1 = base + sgn * k
        ex, ey = l1 * math.cos(t1), l1 * math.sin(t1)
        px, py = tx / math.hypot(tx, ty) * d, ty / math.hypot(tx, ty) * d
        t2 = math.atan2(py - ey, px - ex)
        if best is None or ey > best[2]:
            best = (t1, t2, ey)
    a1 = math.degrees(best[0] - math.atan2(E[1], E[0]))
    a2 = math.degrees(best[1] - math.atan2(F[1], F[0]))
    return a1, a2, reached


def main():
    src, project = sys.argv[1], sys.argv[2]
    role = sys.argv[3] if len(sys.argv) > 3 else "melee"
    meta = json.load(open(os.path.join(src, "meta.json")))
    keys = sorted(k for k in meta if k.startswith(role + "_"))
    files = {(k, s): Image.open(os.path.join(src, f"{k}_{s}.png")).convert("RGBA") for k in keys for s in SLOTS}
    pal = palette_of(files.values())
    out_dir = os.path.join(project, "assets/units/rig_pose", role)
    os.makedirs(out_dir, exist_ok=True)
    poses = {k: dict(v) for k, v in dict(BODY, **POSES[role]).items()}
    poses["left_arm"].update(HOLD_LEAD)
    poses["left_arm"].update(SWORD["left_arm"])
    poses["right_arm"].update(HOLD_GRIP)

    manifest = {"role": role, "scale": {str(k): v for k, v in SCALE.items()}, "poses": poses, "frames": {}}
    for k in keys:
        mk = int(k.rsplit("_", 1)[1])
        s = SCALE[mk]
        m = meta[k]
        entry = {
            "sockets": {sl: [round(m["sockets"][sl][0] * s), round(m["sockets"][sl][1] * s)] for sl in SLOTS},
            "rise": round(m["rise"] * s),
            "parts": {},
        }
        for sl in SLOTS:
            img = files[(k, sl)]
            ox, oy = m["origins"][sl]
            pivot = (-ox, -oy)  # the socket inside the part image
            entry["parts"][sl] = {}
            for pose, deg in poses[sl].items():
                bent = isinstance(deg, list)
                if bent:
                    im, pv, ff = posed2(img, pivot, deg[0], deg[1])
                else:
                    im, pv = posed(img, pivot, deg)
                nat, org = reduce(im, pv, s, pal)
                name = f"{k}_{sl}_{pose}.png"
                nat.save(os.path.join(out_dir, name))
                entry["parts"][sl][pose] = {"file": name, "origin": list(org)}
                if sl in ("left_arm", "right_arm"):
                    fx, fy = ff if bent else fist(im, pv, deg)
                    entry["parts"][sl][pose]["fist"] = [round(fx * s), round(fy * s)]
        if role in IK_CLASSES:
            # Shouldered rifle: solve each arm onto the aim line for this design.
            so = m["sockets"]
            gx, gy = so["right_arm"][0] + AIM_GRIP[0] / s, so["right_arm"][1] + AIM_GRIP[1] / s
            jobs = [("right_arm", "ikR", (gx, gy))]
            jobs += [("left_arm", f"ikL{dd}", (gx + dd / s, gy - 1 / s)) for dd in AIM_DIST]
            for sl, pose, (ax, ay) in jobs:
                img = files[(k, sl)]
                ox, oy = m["origins"][sl]
                pivot = (-ox, -oy)
                tgt = (ax - so[sl][0], ay - so[sl][1])
                a1, a2, ok = solve2(pivot, img, tgt)
                im, pv, ff = posed2(img, pivot, a1, a2)
                nat, org = reduce(im, pv, s, pal)
                name = f"{k}_{sl}_{pose}.png"
                nat.save(os.path.join(out_dir, name))
                entry["parts"][sl][pose] = {"file": name, "origin": list(org),
                                            "fist": [round(ff[0] * s), round(ff[1] * s)], "reached": ok}
        manifest["frames"][k] = entry
        print("baked", k)
    json.dump(manifest, open(os.path.join(out_dir, "manifest.json"), "w"), indent=1)


if __name__ == "__main__":
    main()
