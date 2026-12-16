#!/usr/bin/env python3
"""Class weapons for the modular mechs (v0.14.33, creator: weapons locked to builds).

Made from the approved arsenal_v21 pixel art by whole-pixel splicing only: barrel columns
are repeated to lengthen a gun and parts of two guns are joined. No scaling or filtering, so
every pixel keeps the art thread's density and palette. PLACEHOLDER art until the art
thread draws these properly.
  rifle_gatling    Bastion  minigun body + barrels, lengthened, on a shotgun stock and grip
  rifle_rocket     Bastion  rocket pod with a long launch tube and a grip
  rifle_longshot   Lancer   oversized rail rifle (Mecharashi-style), barrel x2.4
  rifle_antimat    Lancer   oversized anti-materiel cannon from the shotgun, ribbed barrel
usage: python3 -I tools/make_class_weapons.py <project dir>
Prints the grip / fore / muzzle points to put in prototype_rules.json arsenal.items.
"""
import os, sys
import numpy as np
from PIL import Image

D = "assets/arsenal_v21/"


def load(p, n):
    return np.asarray(Image.open(os.path.join(p, D + n + ".png")).convert("RGBA")).copy()


def stretch(a, x0, x1, times):
    """Insert columns x0..x1-1 `times` extra times right after themselves."""
    seg = a[:, x0:x1]
    return np.concatenate([a[:, :x1]] + [seg] * times + [a[:, x1:]], axis=1)


def canvas(w, h):
    return np.zeros((h, w, 4), np.uint8)


def paste(dst, src, x, y):
    h, w = src.shape[:2]
    m = src[..., 3] > 0
    dst[y:y + h, x:x + w][m] = src[m]


def main():
    p = sys.argv[1]
    mini, pod, rail, shot = (load(p, n) for n in ["sh_minigun", "sh_rocket_pod", "rifle_rail_sniper", "rifle_shotgun"])
    grip = shot[11:18, 5:14]            # shotgun pistol grip
    stock = shot[3:13, 0:9]             # shotgun stock
    out = {}
    # Gatling: the minigun's body + barrel block (rows 0-11), barrels lengthened.
    body = stretch(mini[0:12], 14, 19, 3)
    g = canvas(body.shape[1] + 7, 19)
    paste(g, stock, 0, 2)
    paste(g, body, 6, 0)
    paste(g, grip, 10, 11)
    out["rifle_gatling"] = (g, (14, 13), (30, 6), 6)
    # Rocket launcher: the pod (rows 0-12) with a long tube behind the warheads.
    tube = stretch(pod[0:13], 10, 14, 5)
    r = canvas(tube.shape[1] + 6, 20)
    paste(r, stock[0:8], 0, 3)
    paste(r, tube, 5, 0)
    paste(r, grip, 12, 12)
    out["rifle_rocket"] = (r, (16, 14), (30, 7), 6)
    # Longshot: rail sniper with the plain barrel section repeated (huge rifle).
    lr = stretch(rail, 22, 31, 5)
    out["rifle_longshot"] = (lr, (12, 13), (32, 9), 8)
    # Anti-materiel: shotgun barrel + ribbed magazine section repeated.
    am = stretch(shot, 24, 33, 4)
    out["rifle_antimat"] = (am, (12, 12), (34, 7), 4)
    for k, (a, gp, fp, my) in out.items():
        Image.fromarray(a, "RGBA").save(os.path.join(p, D + k + ".png"))
        print(k, a.shape[1], "x", a.shape[0], "grip", gp, "fore", fp, "muzzle", [a.shape[1] - 1, my])


if __name__ == "__main__":
    main()
