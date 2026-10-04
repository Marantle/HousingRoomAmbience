"""Draws the addon's logo.

    python make_art.py

Media/Logo.png is the 64 px icon in the game's addon list and on the minimap
button, Art/logo-400.png the CurseForge logo.
"""

import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

UMBER = (31, 24, 17)
GOLD = (217, 164, 65)
CREAM = (239, 227, 196)
EMBER = (217, 100, 58)
EMBER_CORE = (246, 196, 92)

S = 1024  # the logo is drawn this big and scaled down


def p(x, y):
    """Fractions of the canvas to pixels."""
    return (x * S, y * S)


def teardrop(cx, cy, w, h, lean=0.0, steps=120):
    """A flame: a teardrop with its point up, bent a little by lean."""
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        x = math.sin(t) * math.sin(t / 2) ** 1.6
        y = -math.cos(t)
        x += lean * (1 - y) ** 2 / 4
        pts.append((cx + x * w / 2, cy + y * h / 2))
    return pts


def arc_band(cx, cy, r, width, a0, a1, steps=64):
    """A thick arc as a polygon."""
    outer, inner = [], []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        outer.append((cx + (r + width / 2) * math.cos(a), cy + (r + width / 2) * math.sin(a)))
        inner.append((cx + (r - width / 2) * math.cos(a), cy + (r - width / 2) * math.sin(a)))
    return outer + inner[::-1]


def cap(draw, cx, cy, r, width, a, fill):
    """Rounds off one end of an arc_band."""
    a = math.radians(a)
    x, y = cx + r * math.cos(a), cy + r * math.sin(a)
    draw.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=fill)


def logo():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # the tile, with a thin gold line set in from its edge
    d.rounded_rectangle((0, 0, S - 1, S - 1), radius=S * 0.16, fill=UMBER)
    d.rounded_rectangle((S * 0.045, S * 0.045, S * 0.955, S * 0.955), radius=S * 0.12, outline=GOLD, width=int(S * 0.018))

    # the house, walls and roof in one shape
    house = [p(0.16, 0.50), p(0.42, 0.22), p(0.68, 0.50), p(0.64, 0.50), p(0.64, 0.82), p(0.20, 0.82), p(0.20, 0.50)]
    d.polygon(house, fill=GOLD)
    d.rectangle((*p(0.52, 0.27), *p(0.58, 0.40)), fill=GOLD)  # chimney

    # the doorway with the hearth fire in it
    d.rounded_rectangle((*p(0.31, 0.56), *p(0.53, 0.82)), radius=S * 0.11, fill=UMBER)
    d.rectangle((*p(0.31, 0.67), *p(0.53, 0.82)), fill=UMBER)
    d.polygon(teardrop(S * 0.42, S * 0.715, S * 0.13, S * 0.17, lean=0.25), fill=EMBER)
    d.polygon(teardrop(S * 0.425, S * 0.745, S * 0.065, S * 0.10, lean=0.2), fill=EMBER_CORE)
    d.rectangle((*p(0.33, 0.795), *p(0.51, 0.805)), fill=GOLD)  # the hearth stone

    # sound going out of the house
    cx, cy = S * 0.66, S * 0.63
    for r in (0.10, 0.18, 0.26):
        width = S * 0.045
        d.polygon(arc_band(cx, cy, S * r, width, -48, 48), fill=CREAM)
        cap(d, cx, cy, S * r, width, -48, CREAM)
        cap(d, cx, cy, S * r, width, 48, CREAM)

    # Print grain, the same every run, so the flat colours read like ink on
    # paper.
    rnd = random.Random(1888)
    grain = Image.new("L", (S // 4, S // 4))
    grain.putdata([128 + rnd.randint(-14, 14) for _ in range(grain.width * grain.height)])
    grain = grain.resize((S, S), Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.2))
    r, g, b, a = img.split()
    r, g, b = (ImageChops.add(c, grain, 1, -128) for c in (r, g, b))
    return Image.merge("RGBA", (r, g, b, a))


if __name__ == "__main__":
    art = logo()
    os.makedirs("Art", exist_ok=True)
    art.resize((400, 400), Image.LANCZOS).save("Art/logo-400.png")
    art.resize((64, 64), Image.LANCZOS).save("Media/Logo.png")
    print("Media/Logo.png, Art/logo-400.png")
