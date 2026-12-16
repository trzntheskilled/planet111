#!/usr/bin/env python3
"""Pixel art for the Lancer (sniper) and Warden (assault) guns (v0.14.36 redraw).

Each gun is laid out as whole-pixel polygons of a material (no anti-aliasing). Every
vertical run of a material is then shaded like a lit cylinder (highlight row, light, mid,
dark, deep bottom row), so barrels and slabs read round; panel seams, rivets, scuffs and
glints are placed by hand; one dark outline goes round the whole gun. Palette follows the
v2.1 arsenal: gunmetal, dark steel, hazard gold, cyan lights, red sensors.
Prints each gun's grip / fore / muzzle points for data/prototype_rules.json.

usage: python3 -I tools/draw_class_guns.py <out dir>
"""
import json, sys
from PIL import Image, ImageDraw

MATS = {
    1: [(196, 196, 206), (150, 149, 162), (112, 111, 124), (80, 78, 91), (52, 50, 61)],   # gunmetal
    2: [(112, 110, 122), (82, 80, 92), (60, 58, 69), (43, 41, 51), (28, 27, 35)],         # dark steel
    3: [(255, 238, 150), (255, 202, 72), (226, 154, 30), (176, 108, 18), (118, 70, 12)],  # hazard gold
    4: [(240, 255, 255), (128, 246, 255), (3, 222, 245), (10, 150, 190), (10, 88, 128)], # cyan
    5: [(255, 176, 166), (255, 84, 84), (210, 36, 48), (150, 22, 34), (90, 14, 22)],      # red
}
G, S, Y, C, R = 1, 2, 3, 4, 5
OUT = (11, 9, 16)
SEAM = (24, 22, 30)


class Gun:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.mat = Image.new("L", (w, h), 0)
        self.dr = ImageDraw.Draw(self.mat)
        self.over = {}

    def poly(self, pts, m):
        self.dr.polygon(pts, fill=m)

    def box(self, x0, y0, x1, y1, m):
        self.dr.rectangle((x0, y0, x1, y1), fill=m)

    def seam(self, x0, y0, x1, y1):
        """A dark panel line (horizontal or vertical)."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.over[(x, y)] = SEAM

    def rivet(self, x, y):
        self.over[(x, y)] = MATS[G][0]
        self.over[(x, y + 1)] = SEAM

    def glint(self, x, y, n=3):
        for i in range(n):
            self.over[(x + i, y)] = (236, 240, 250)

    def image(self):
        m = self.mat.load()
        im = Image.new("RGBA", (self.w + 2, self.h + 2))
        px = im.load()
        for x in range(self.w):
            y = 0
            while y < self.h:
                k = m[x, y]
                if k == 0:
                    y += 1
                    continue
                y1 = y
                while y1 < self.h and m[x, y1] == k:
                    y1 += 1
                n = y1 - y
                for i in range(n):
                    if n == 1:
                        sh = 2
                    elif i == 0:
                        sh = 0
                    elif i == n - 1:
                        sh = 4
                    else:
                        t = i / (n - 1)
                        sh = 1 if t < 0.34 else (2 if t < 0.67 else 3)
                    # Hard material edges get a dark separation on the right of a part.
                    if x + 1 < self.w and m[x + 1, y + i] not in (0, k) and k != C:
                        sh = min(4, sh + 1)
                    # Battle wear: a few scuffs and chips, fixed per pixel (no randomness).
                    hsh = (x * 73856093 ^ (y + i) * 19349663) % 97
                    if k in (G, S, Y) and 1 <= sh <= 3 and hsh < 4:
                        sh = sh - 1 if hsh < 2 else sh + 1
                    c = self.over.get((x, y + i), MATS[k][sh])
                    px[x + 1, y + i + 1] = (*c, 255)
                y = y1
        a = [[px[x, y][3] for x in range(im.width)] for y in range(im.height)]
        for y in range(im.height):
            for x in range(im.width):
                if a[y][x]:
                    continue
                if any(0 <= x + dx < im.width and 0 <= y + dy < im.height and a[y + dy][x + dx]
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    px[x, y] = (*OUT, 255)
        return im


def stock(g, x0, y0, y1, length, solid=True):
    """Angled stock with a gold butt pad."""
    g.poly([(x0, y0 + 1), (x0 + 3, y0), (x0 + 3, y1), (x0, y1 - 1)], Y)
    if solid:
        g.poly([(x0 + 4, y0 + 1), (x0 + length, y0), (x0 + length, y1 - 3), (x0 + 4, y1)], S)
    else:
        g.box(x0 + 4, y0 + 1, x0 + length, y0 + 3, G)
        g.poly([(x0 + 4, y1 - 2), (x0 + length - 2, y1 - 4), (x0 + length - 2, y1 - 2), (x0 + 4, y1)], G)
        g.box(x0 + 4, y0 + 1, x0 + 6, y1, S)


def grip(g, x, y, h, w=5):
    g.poly([(x, y), (x + w, y), (x + w - 3, y + h), (x - 3, y + h)], S)
    g.seam(x - 1, y + h - 1, x + w - 4, y + h - 1)


def longshot():
    """Lancer: a bigger-than-life anti-armour rifle."""
    g = Gun(124, 26)
    stock(g, 0, 7, 19, 18, solid=False)
    g.poly([(18, 6), (50, 6), (52, 8), (52, 15), (18, 15)], G)        # receiver
    g.box(20, 12, 48, 13, Y)
    g.poly([(32, 6), (41, 6), (40, 8), (33, 8)], Y)
    for x in range(22, 48, 5):
        g.seam(x, 12, x + 1, 13)
    g.seam(30, 7, 30, 11); g.seam(42, 7, 42, 11)
    g.rivet(24, 8); g.rivet(46, 8)
    grip(g, 28, 16, 7)
    g.poly([(38, 16), (46, 16), (47, 23), (39, 23)], S); g.seam(39, 19, 46, 19)   # mag
    g.box(20, 0, 46, 4, S); g.box(17, 1, 19, 3, G)                     # scope
    g.box(47, 0, 49, 4, C); g.over[(48, 1)] = (240, 255, 255)
    g.box(25, 5, 28, 5, G); g.box(39, 5, 42, 5, G)
    g.glint(22, 1, 5)
    g.poly([(53, 7), (90, 7), (92, 9), (92, 13), (53, 14)], G)         # shroud
    for x in range(56, 89, 6):
        g.box(x, 9, x + 3, 11, C)
    g.seam(53, 7, 53, 14)
    g.box(93, 9, 112, 11, S)                                           # barrel
    g.box(104, 8, 106, 12, Y)
    g.poly([(113, 6), (121, 6), (123, 8), (123, 13), (121, 15), (113, 15)], G)   # brake
    for x in (115, 118):
        g.seam(x, 8, x, 13)
    g.box(62, 15, 86, 16, S); g.box(84, 16, 87, 17, S)                 # folded bipod
    return g, (30, 16), (64, 15), (123, 10)


def antimat():
    """Lancer: anti-materiel cannon, a slab body and a huge brake."""
    g = Gun(112, 30)
    stock(g, 0, 8, 22, 14)
    g.poly([(14, 6), (56, 6), (60, 10), (60, 18), (14, 19)], G)        # body
    for i, x in enumerate(range(17, 38, 4)):                           # chevrons
        g.poly([(x, 15), (x + 2, 15), (x + 4, 17), (x + 2, 17)], Y)
    g.box(40, 9, 46, 11, R); g.over[(41, 9)] = (255, 200, 190)
    g.seam(38, 7, 38, 18); g.rivet(50, 8); g.rivet(50, 14)
    g.box(18, 1, 48, 5, S); g.box(49, 1, 51, 5, R); g.box(15, 2, 17, 4, G)
    g.glint(21, 2, 6)
    grip(g, 25, 20, 7, 6)
    g.poly([(45, 19), (55, 19), (56, 28), (46, 28)], S); g.seam(46, 23, 55, 23)
    g.poly([(61, 8), (80, 8), (80, 16), (61, 17)], G)                  # handguard
    for x in range(63, 79, 4):
        g.seam(x, 10, x + 1, 14)
    g.box(81, 10, 96, 13, S)                                           # barrel
    g.box(88, 9, 90, 14, Y)
    g.poly([(14, 6), (30, 6), (28, 9), (14, 9)], Y)
    g.poly([(97, 4), (109, 4), (111, 7), (111, 16), (109, 19), (97, 19)], G)   # brake
    for x in (100, 104, 108):
        g.seam(x, 6, x, 17)
    return g, (27, 20), (70, 17), (111, 11)


def rail():
    """Lancer: rail sniper, twin rails with a cyan charge between them."""
    g = Gun(104, 24)
    stock(g, 0, 6, 17, 13)
    g.poly([(13, 4), (40, 4), (42, 6), (42, 15), (13, 16)], G)
    g.box(16, 12, 38, 13, Y); g.seam(27, 5, 27, 11); g.rivet(36, 6)
    g.poly([(28, 4), (40, 4), (41, 6), (29, 7)], Y)
    g.box(17, 0, 37, 3, S); g.box(38, 0, 40, 3, C); g.glint(19, 0, 4)
    grip(g, 22, 17, 6)
    g.box(32, 17, 39, 21, C); g.seam(32, 19, 39, 19)                   # power cell
    g.poly([(43, 3), (99, 3), (101, 5), (43, 6)], G)                   # upper rail
    g.poly([(43, 13), (101, 13), (99, 16), (43, 16)], G)               # lower rail
    g.box(43, 7, 98, 12, C)
    for x in range(48, 97, 9):
        g.box(x, 7, x + 1, 12, S)
    g.poly([(100, 1), (103, 3), (103, 7), (100, 7)], G)
    g.poly([(100, 13), (103, 13), (103, 17), (100, 18)], G)
    return g, (24, 17), (58, 16), (103, 10)


def assault():
    """Warden: battle rifle with a sight rail, curved mag and a foregrip."""
    g = Gun(66, 26)
    stock(g, 0, 6, 16, 11)
    g.poly([(11, 5), (38, 5), (39, 7), (39, 14), (11, 14)], G)         # receiver
    g.box(13, 11, 36, 12, Y); g.seam(24, 6, 24, 10); g.rivet(14, 7); g.rivet(35, 7)
    g.poly([(26, 5), (37, 5), (37, 8), (27, 8)], Y)
    g.box(15, 1, 33, 3, S); g.box(34, 1, 35, 3, C); g.glint(17, 1, 4)
    g.box(18, 4, 20, 4, G); g.box(29, 4, 31, 4, G)
    grip(g, 17, 15, 7)
    g.poly([(28, 15), (34, 15), (38, 23), (32, 24)], S); g.seam(31, 19, 36, 19)   # curved mag
    g.poly([(40, 6), (54, 6), (54, 13), (40, 13)], S)                  # handguard
    for x in range(42, 53, 3):
        g.box(x, 8, x, 10, C)
    g.box(45, 14, 48, 19, G)                                           # foregrip
    g.box(55, 8, 60, 10, S)                                            # barrel
    g.poly([(61, 6), (65, 6), (65, 12), (61, 12)], G); g.seam(63, 8, 63, 10)
    return g, (19, 15), (46, 15), (65, 9)


def shotgun():
    """Warden: pump shotgun, thick barrel, tube mag, ribbed pump."""
    g = Gun(64, 24)
    stock(g, 0, 6, 17, 12)
    g.poly([(12, 4), (34, 4), (35, 6), (35, 14), (12, 15)], G)
    g.box(20, 6, 24, 8, R); g.over[(21, 6)] = (255, 200, 190)
    g.box(14, 12, 32, 13, Y); g.seam(28, 5, 28, 11); g.rivet(14, 6)
    grip(g, 17, 16, 7)
    g.box(36, 4, 61, 8, S)                                             # barrel
    g.box(36, 9, 56, 12, G)                                            # tube mag
    g.box(56, 4, 57, 8, Y)
    g.poly([(40, 9), (53, 9), (53, 15), (40, 15)], G)                  # pump
    for x in range(41, 53, 2):
        g.seam(x, 10, x, 14)
    g.poly([(59, 2), (63, 2), (63, 10), (59, 10)], G); g.glint(37, 4, 6)
    return g, (19, 16), (46, 16), (63, 6)


def plasma():
    """Warden: plasma rifle, cyan coils round the emitter."""
    g = Gun(62, 26)
    stock(g, 0, 7, 18, 11)
    g.poly([(11, 5), (33, 5), (34, 7), (34, 15), (11, 16)], G)
    g.box(13, 12, 31, 13, Y); g.seam(22, 6, 22, 11); g.rivet(30, 7)
    g.poly([(23, 5), (33, 5), (34, 7), (24, 8)], Y)
    g.box(15, 1, 29, 3, S); g.box(30, 1, 31, 3, C); g.glint(17, 1, 4)
    grip(g, 16, 17, 7)
    g.box(25, 17, 32, 21, C); g.seam(25, 19, 32, 19)
    g.box(35, 6, 52, 14, S)
    for x in range(37, 51, 4):
        g.poly([(x, 4), (x + 2, 4), (x + 2, 16), (x, 16)], C)
    g.poly([(53, 7), (59, 7), (61, 9), (61, 13), (59, 15), (53, 15)], G)
    g.box(58, 9, 61, 13, C)
    return g, (18, 17), (43, 16), (61, 11)


GUNS = {"rifle_longshot": longshot, "rifle_antimat": antimat, "rifle_rail_sniper": rail,
        "rifle_assault": assault, "rifle_shotgun": shotgun, "rifle_plasma": plasma}

if __name__ == "__main__":
    out = sys.argv[1]
    pts = {}
    for name, fn in GUNS.items():
        g, grp, fore, muzzle = fn()
        g.image().save(f"{out}/{name}.png")
        # +1: the outline border added round the gun.
        pts[name] = {"grip": [grp[0] + 1, grp[1] + 1], "fore": [fore[0] + 1, fore[1] + 1], "muzzle": [muzzle[0] + 1, muzzle[1] + 1]}
    print(json.dumps(pts))
