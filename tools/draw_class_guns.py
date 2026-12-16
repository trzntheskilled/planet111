#!/usr/bin/env python3
"""Hand-placed pixel art for the Lancer (sniper) and Warden (assault) guns (v0.14.35).

Every gun is laid out as whole-pixel blocks of a material; each block gets an automatic
bevel (light top edge, dark bottom edge), then details, then one dark outline. Palette
matches the v2.1 arsenal: gunmetal greys, hazard gold, cyan lights, red sensors.
Prints each gun's grip / fore / muzzle points for data/prototype_rules.json.

usage: python3 -I tools/draw_class_guns.py <out dir>
"""
import json, sys
from PIL import Image

PAL = {
    "G": [(160, 158, 170), (110, 109, 121), (68, 66, 76)],   # gunmetal
    "S": [(86, 84, 94), (60, 59, 68), (39, 38, 46)],          # dark steel
    "Y": [(255, 214, 92), (232, 166, 40), (160, 104, 16)],    # hazard gold
    "C": [(230, 255, 255), (3, 230, 245), (14, 120, 160)],    # cyan glow
    "R": [(255, 120, 110), (220, 40, 50), (120, 20, 30)],     # red sensor
}
OUT = (11, 9, 16)
DETAIL = {"k": (22, 21, 28), "w": (240, 250, 255)}


class Gun:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.m = [[None] * w for _ in range(h)]
        self.d = {}

    def box(self, x0, y0, x1, y1, mat):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if 0 <= x < self.w and 0 <= y < self.h:
                    self.m[y][x] = mat

    def slant(self, x0, y0, y1, width, mat, every=3, back=False):
        """A grip or magazine leaning back as it goes down (or forward with back=False)."""
        for i, y in enumerate(range(y0, y1 + 1)):
            dx = i // every
            xs = x0 - dx if back else x0 + dx
            self.box(xs, y, xs + width - 1, y, mat)

    def dot(self, x, y, c):
        self.d[(x, y)] = c

    def hline(self, x0, x1, y, c):
        for x in range(x0, x1 + 1):
            self.dot(x, y, c)

    def image(self):
        im = Image.new("RGBA", (self.w + 2, self.h + 2))
        px = im.load()
        for y in range(self.h):
            for x in range(self.w):
                m = self.m[y][x]
                if m is None:
                    continue
                up = self.m[y - 1][x] if y > 0 else None
                dn = self.m[y + 1][x] if y < self.h - 1 else None
                shade = 0 if up != m else (2 if dn != m else 1)
                c = self.d.get((x, y))
                if isinstance(c, str):
                    c = DETAIL.get(c) or PAL[c][1]
                px[x + 1, y + 1] = (*(c or PAL[m][shade]), 255)
        # One 1 px outline round the gun (4-neighbour), like the rest of the arsenal.
        a = [[px[x, y][3] for x in range(im.width)] for y in range(im.height)]
        for y in range(im.height):
            for x in range(im.width):
                if a[y][x]:
                    continue
                if any(0 <= x + dx < im.width and 0 <= y + dy < im.height and a[y + dy][x + dx]
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = (*OUT, 255)
        return im


def longshot():
    """Lancer: a bigger-than-life anti-armour rifle, longer than the mech is wide."""
    g = Gun(100, 22)
    g.box(0, 6, 2, 15, "Y")                      # butt pad
    g.box(3, 7, 16, 9, "G"); g.box(3, 13, 14, 14, "G"); g.box(3, 10, 4, 12, "S")   # skeleton stock
    g.box(14, 5, 41, 12, "G")                     # receiver
    g.box(17, 10, 38, 11, "Y")                    # hazard stripe
    for x in range(19, 38, 4):
        g.hline(x, x + 1, 10, "k")
    g.slant(23, 13, 19, 4, "S", back=True)        # pistol grip
    g.box(31, 13, 37, 18, "S"); g.hline(31, 37, 16, "k")   # box magazine
    g.box(17, 0, 39, 3, "S")                      # scope tube
    g.box(15, 1, 16, 2, "G"); g.box(40, 0, 41, 3, "C"); g.dot(41, 1, "w")   # eyepiece, lens
    g.box(21, 4, 23, 4, "G"); g.box(33, 4, 35, 4, "G")    # scope rings
    g.box(42, 6, 73, 11, "G")                     # barrel shroud
    for x in range(45, 71, 5):
        g.box(x, 8, x + 2, 9, "C")                # cyan vents
    g.box(74, 7, 91, 9, "S")                      # barrel
    g.box(92, 4, 99, 12, "G")                     # muzzle brake
    for x in (94, 97):
        g.box(x, 6, x, 10, "S")
    g.hline(50, 70, 12, "S"); g.box(52, 12, 70, 13, "S")   # folded bipod
    return g, (24, 13), (50, 12), (99, 8)


def antimat():
    """Lancer: heavy anti-materiel cannon, a slab body and a huge brake."""
    g = Gun(92, 24)
    g.box(0, 7, 2, 17, "Y"); g.box(3, 8, 11, 16, "S")       # stock
    g.box(12, 5, 47, 15, "G")                                # body
    for i, x in enumerate(range(14, 30, 3)):                 # hazard chevrons
        g.box(x, 13, x + 1, 14, "Y")
    g.box(30, 7, 34, 8, "R"); g.dot(31, 7, "w")              # sensor
    g.box(16, 1, 40, 4, "S"); g.box(41, 1, 42, 4, "R"); g.box(14, 2, 15, 3, "G")   # scope
    g.slant(20, 16, 22, 5, "S", back=True)                   # grip
    g.box(37, 16, 45, 22, "S"); g.hline(37, 45, 19, "k")     # magazine
    g.box(48, 6, 63, 13, "G")                                # handguard
    for x in range(50, 62, 4):
        g.box(x, 8, x + 1, 11, "S")
    g.box(64, 8, 79, 11, "S")                                # barrel
    g.box(80, 3, 91, 16, "G")                                # muzzle brake
    for x in (82, 85, 88):
        g.box(x, 5, x + 1, 14, "S")
    return g, (21, 16), (55, 13), (91, 9)


def rail():
    """Lancer: rail sniper, twin rails with a cyan charge between them."""
    g = Gun(86, 20)
    g.box(0, 5, 2, 13, "Y"); g.box(3, 6, 10, 12, "S")
    g.box(11, 4, 33, 13, "G"); g.box(14, 11, 30, 12, "Y")
    g.box(15, 0, 30, 2, "S"); g.box(31, 0, 32, 2, "C")
    g.slant(18, 14, 19, 4, "S", back=True)
    g.box(26, 14, 31, 17, "C")                               # power cell
    g.box(34, 3, 82, 5, "G"); g.box(34, 11, 82, 13, "G")     # rails
    g.box(34, 6, 81, 10, "C")                                # charge
    for x in range(38, 80, 8):
        g.box(x, 6, x, 10, "S")                              # bracing
    g.box(83, 2, 85, 6, "G"); g.box(83, 10, 85, 14, "G")     # prongs
    return g, (19, 14), (46, 13), (85, 8)


def assault():
    """Warden: battle rifle with carry sight, curved mag and a foregrip."""
    g = Gun(56, 22)
    g.box(0, 5, 2, 12, "Y"); g.box(3, 6, 9, 11, "S")         # stock
    g.box(10, 4, 31, 11, "G")                                # receiver
    g.box(12, 9, 29, 10, "Y")
    g.box(14, 1, 27, 3, "S"); g.box(28, 1, 29, 2, "C")       # sight rail + lens
    g.slant(15, 12, 17, 4, "S", back=True)                   # grip
    g.slant(24, 12, 19, 5, "S", every=2)                     # curved magazine
    g.box(32, 5, 44, 10, "S")                                # handguard
    for x in range(34, 44, 3):
        g.box(x, 7, x, 8, "C")
    g.box(37, 11, 39, 15, "G")                               # foregrip
    g.box(45, 6, 50, 8, "S")                                 # barrel
    g.box(51, 5, 55, 9, "G"); g.dot(53, 7, "k")              # flash hider
    return g, (16, 12), (38, 12), (55, 7)


def shotgun():
    """Warden: pump shotgun, thick tube and ribbed pump."""
    g = Gun(54, 20)
    g.box(0, 5, 2, 12, "Y"); g.box(3, 6, 10, 11, "S")
    g.box(11, 3, 28, 11, "G"); g.box(17, 5, 20, 6, "R"); g.dot(18, 5, "w")
    g.box(13, 9, 26, 10, "Y")
    g.slant(14, 12, 17, 4, "S", back=True)
    g.box(29, 4, 53, 7, "S")                                 # barrel
    g.box(29, 8, 48, 10, "G")                                # tube mag
    g.box(33, 8, 44, 12, "G")                                # pump
    for x in range(34, 44, 2):
        g.box(x, 9, x, 11, "S")
    g.box(50, 3, 53, 8, "G")
    return g, (15, 12), (38, 12), (53, 5)


def plasma():
    """Warden: plasma rifle, cyan coils round the emitter."""
    g = Gun(52, 22)
    g.box(0, 6, 2, 13, "Y"); g.box(3, 7, 9, 12, "S")
    g.box(10, 4, 27, 12, "G"); g.box(12, 10, 25, 11, "Y")
    g.box(14, 1, 24, 3, "S"); g.box(25, 1, 26, 2, "C")
    g.slant(14, 13, 18, 4, "S", back=True)
    g.box(21, 13, 26, 16, "C")                               # cell
    g.box(28, 5, 44, 11, "S")
    for x in range(30, 43, 4):
        g.box(x, 4, x + 1, 12, "C")                          # coils
    g.box(45, 6, 51, 10, "G"); g.box(49, 7, 51, 9, "C")      # emitter
    return g, (15, 13), (36, 12), (51, 8)


GUNS = {"rifle_longshot": longshot, "rifle_antimat": antimat, "rifle_rail_sniper": rail,
        "rifle_assault": assault, "rifle_shotgun": shotgun, "rifle_plasma": plasma}

if __name__ == "__main__":
    out = sys.argv[1]
    pts = {}
    for name, fn in GUNS.items():
        g, grip, fore, muzzle = fn()
        g.image().save(f"{out}/{name}.png")
        # +1: the outline border added round the gun.
        pts[name] = {"grip": [grip[0] + 1, grip[1] + 1], "fore": [fore[0] + 1, fore[1] + 1], "muzzle": [muzzle[0] + 1, muzzle[1] + 1]}
    print(json.dumps(pts))
