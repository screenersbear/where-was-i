"""Draws the made-up demo book's region maps: original shapes only, no game art.

Run: python3 tools/make_demo_maps.py  (needs Pillow). Writes Packs/demo/maps/{town,valley,south}.png.
The spots below are the same 0..1 positions the demo pack's pins use, so a pin sits on what it names.
Place names sit well clear of the pins (about 60 px or more), so a pin and its tick never cover a name, and a
rough area's ring sits above its name, not on it. Names also keep well inside the views the app zooms to (Show on
map and the market crowd at the closest zoom): a name printed on the picture grows with the zoom, so a long one
near the edge of a zoomed view gets cut off. Hence short names, kept near the middle of what they name.
Everything is drawn at S times the base sizes below (the pack's map w/h match), so the map stays sharp when
zoomed in. Names are near-black with a light edge: after Lightning Returns' toning (grey, inverted, 60%)
they still read at 4.5:1 or better. Nothing on the ground is drawn as a dot or square that could pass for a mark.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "..", "Packs", "demo", "maps")
LAND, LAND2 = (222, 226, 204), (208, 216, 188)
WATER, WATER_EDGE = (150, 186, 203), (104, 146, 168)
ROAD, INK = (170, 158, 136), (70, 66, 58)
NAME = (28, 26, 22)        # place names: darker than the line work, for contrast in every look
STONE = (176, 168, 150)
S = 2.5                    # drawn this many times the base sizes
ROOF, WOOD, HILL = (176, 120, 96), (139, 104, 70), (150, 132, 96)
TREE = (126, 156, 110)


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:   # older Pillow
        return ImageFont.load_default()


class Scaled:
    """An ImageDraw that takes base coordinates and sizes and draws them S times larger."""

    def __init__(self, draw):
        self.d = draw

    def _xy(self, xy):
        return [v * S for v in xy] if not isinstance(xy[0], (tuple, list)) else [(x * S, y * S) for x, y in xy]

    def line(self, xy, fill=None, width=1, joint=None):
        self.d.line(self._xy(xy), fill=fill, width=max(1, round(width * S)), joint=joint)

    def ellipse(self, xy, fill=None, outline=None, width=1):
        self.d.ellipse(self._xy(xy), fill=fill, outline=outline, width=max(1, round(width * S)))

    def rectangle(self, xy, fill=None, outline=None, width=1):
        self.d.rectangle(self._xy(xy), fill=fill, outline=outline, width=max(1, round(width * S)))

    def polygon(self, xy, fill=None, outline=None, width=1):
        self.d.polygon(self._xy(xy), fill=fill, outline=outline, width=max(1, round(width * S)))

    def text(self, xy, text, size):
        self.d.text((xy[0] * S, xy[1] * S), text, fill=NAME, font=font(round(size * S)), anchor="mm",
                    stroke_width=round(4 * S), stroke_fill=LAND)


def label(d, xy, text, size=30):
    d.text(xy, text, size)


def ground(w, h, seed):
    img = Image.new("RGB", (round(w * S), round(h * S)), LAND)
    d = Scaled(ImageDraw.Draw(img))
    rnd = random.Random(seed)
    for _ in range(140):   # soft patches of meadow
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(20, 70)
        d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=LAND2)
    return img, d, rnd


def trees(d, rnd, box, n):
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=TREE, outline=(96, 124, 84))


def river(d, pts, width):
    d.line(pts, fill=WATER_EDGE, width=width + 8, joint="curve")
    d.line(pts, fill=WATER, width=width, joint="curve")


def dashed(d, pts, color=ROAD, width=6, dash=18):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        steps = max(1, int(length // dash))
        for i in range(0, steps, 2):
            a, b = i / steps, min(1, (i + 1) / steps)
            d.line((x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b),
                   fill=color, width=width)


def house(d, x, y, s=26, color=ROOF):
    d.rectangle((x - s, y - s * 0.7, x + s, y + s * 0.7), fill=color, outline=INK, width=2)


def town():
    w, h = 1000, 1000
    img, d, rnd = ground(w, h, 1)
    for y in (240, 500, 760):
        d.line((60, y, 940, y), fill=ROAD, width=26)
    for x in (220, 500, 780):
        d.line((x, 60, x, 940), fill=ROAD, width=26)
    d.rectangle((400, 400, 600, 600), fill=(226, 214, 186), outline=INK, width=3)   # market square
    d.ellipse((462, 462, 538, 538), fill=STONE, outline=INK, width=2)              # fountain: a stone basin
    d.ellipse((474, 474, 526, 526), fill=WATER, outline=WATER_EDGE, width=2)       # with water in it
    d.line((440, 474, 440, 420), fill=INK, width=4)                                 # the blue lantern's post
    d.polygon([(433, 420), (447, 420), (444, 408), (436, 408)], fill=(80, 120, 200), outline=INK)
    for x, y in [(300, 160), (360, 330), (640, 160), (860, 360), (140, 380), (330, 860), (620, 860), (880, 860)]:
        house(d, x, y)
    house(d, 280, 620, 40, (150, 96, 80))                                          # the inn
    d.rectangle((640, 250, 680, 310), fill=(160, 150, 140), outline=INK, width=3)  # bell tower
    d.ellipse((285, 425, 315, 455), fill=WATER, outline=INK, width=3)              # the well
    d.line((700, 640, 760, 760), fill=(150, 140, 120), width=12)                    # back alley
    trees(d, rnd, (40, 40, 180, 180), 14)
    trees(d, rnd, (820, 60, 960, 200), 12)
    label(d, (462, 380), "Market square", 24)   # fits the crowd's closest-zoom view round the fountain
    label(d, (280, 690), "Inn")
    label(d, (660, 200), "Bell tower")
    label(d, (300, 500), "Well", 26)
    label(d, (770, 800), "Back alley", 26)
    return img


def valley():
    w, h = 1600, 1000
    img, d, rnd = ground(w, h, 2)
    for cx, cy, n in ((1200, 400, 5), (1310, 690, 4)):   # hills as rings of contour lines
        for i in range(n, 0, -1):
            rx, ry = 60 * i + 40, 38 * i + 26
            d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), outline=HILL, width=3)
    river(d, [(480, 0), (500, 120), (560, 260), (590, 420), (620, 600), (660, 800), (680, 1000)], 60)
    d.ellipse((560, 440, 620, 520), fill=LAND, outline=WATER_EDGE, width=4)        # the island
    d.ellipse((582, 466, 598, 482), fill=(200, 170, 80), outline=INK)              # its bell
    d.rectangle((536, 174, 584, 186), fill=WOOD, outline=INK)                       # north dock, small under its pin
    for _ in range(60):                                                              # reed beds, by the east bank
        x, y = rnd.uniform(640, 720), rnd.uniform(290, 370)
        d.line((x, y, x + rnd.uniform(-4, 4), y - 18), fill=(110, 140, 70), width=3)
    cx, cy = 1152, 350                                                               # windmill
    for a in (45, 135, 225, 315):
        r = math.radians(a)
        d.line((cx, cy, cx + 46 * math.cos(r), cy + 46 * math.sin(r)), fill=INK, width=6)
    d.ellipse((cx - 10, cy - 10, cx + 10, cy + 10), fill=WOOD, outline=INK)
    d.rectangle((1360, 640, 1392, 680), fill=(160, 150, 140), outline=INK, width=3)  # watchtower
    dashed(d, [(0, 900), (300, 700), (560, 200)])
    dashed(d, [(300, 700), (900, 560), (1152, 380)])
    dashed(d, [(1152, 380), (1376, 640)])
    trees(d, rnd, (40, 60, 380, 520), 40)
    label(d, (560, 255), "North dock")
    label(d, (680, 425), "Reed beds", 24)   # under the reeds' rough-area ring (pin at 680, 330)
    label(d, (590, 565), "Island", 26)
    label(d, (1152, 272), "Windmill")
    label(d, (1376, 735), "Watchtower")
    return img


def south():
    w, h = 1200, 1000
    img, d, rnd = ground(w, h, 3)
    river(d, [(520, 0), (560, 200), (600, 420), (640, 560)], 70)
    d.ellipse((380, 520, 920, 980), fill=WATER, outline=WATER_EDGE, width=6)        # the lake
    d.rectangle((640, 700, 720, 720), fill=WOOD, outline=INK)                        # south landing
    dashed(d, [(600, 420), (660, 710)], color=(90, 120, 150), width=4, dash=14)      # ferry line
    trees(d, rnd, (60, 80, 360, 500), 30)
    trees(d, rnd, (860, 100, 1140, 480), 30)
    label(d, (680, 780), "South landing")
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, draw in (("town", town), ("valley", valley), ("south", south)):
        path = os.path.join(OUT, name + ".png")
        draw().quantize(colors=48).save(path, optimize=True)
        print(path, os.path.getsize(path), "bytes")
