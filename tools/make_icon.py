"""Draws the app icon: a guide book with colour tabs and a bookmark ribbon, on ink.

Run: python3 tools/make_icon.py  (needs Pillow). Writes App/Assets.xcassets/AppIcon.appiconset.
The book uses the same projection as the shelf (see tools/shelf_proto.py), so the icon and the
shelf look like the same object. Colours: tangerine + ink from taste.md, paper for the pages.
"""
import json, math, os
from PIL import Image, ImageDraw

INK = (49, 61, 69)
PAPER, PAPER_LINE = (250, 250, 247), (214, 210, 200)
TANGERINE, TANGERINE_DEEP = (240, 138, 44), (196, 102, 27)
MANGO = (247, 190, 64)
W, H, T, D = 172.0, 238.0, 46.0, 2200.0
S = 4096  # drawn big, then shrunk to 1024 for clean edges


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def ident():
    return [[1.0 if i == j else 0.0 for j in range(4)] for i in range(4)]


def trans(x, y, z):
    m = ident(); m[3][0], m[3][1], m[3][2] = x, y, z; return m


def roty(a):
    m = ident(); c, s = math.cos(a), math.sin(a); m[0][0], m[0][2], m[2][0], m[2][2] = c, s, -s, c; return m


def rotx(a):
    m = ident(); c, s = math.cos(a), math.sin(a); m[1][1], m[1][2], m[2][1], m[2][2] = c, s, -s, c; return m


def place(face):
    if face == "front":
        return trans(-W / 2, -H / 2, T / 2)
    if face == "spine":
        return [[0, 0, 1, 0], [0, 1, 0, 0], [1, 0, 0, 0], [-W / 2, -H / 2, -T / 2, 1]]
    if face == "edge":
        return [[0, 0, -1, 0], [0, 1, 0, 0], [1, 0, 0, 0], [W / 2 - 3, -H / 2 + 3, T / 2 - 2, 1]]
    if face == "top":
        return [[1, 0, 0, 0], [0, 0, 1, 0], [0, 1, 0, 0], [-W / 2 + 2, -H / 2 + 3, -T / 2, 1]]
    raise ValueError(face)


SIZES = {"front": (W, H), "spine": (T, H), "edge": (T - 2, H - 6), "top": (W - 5, T - 2)}
POSE = mul(rotx(-0.20), mul(roty(0.46), mul(trans(0, 0, 0), [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, -1 / D], [0, 0, 0, 1]])))


def projector(face, scale, cx, cy):
    m = mul(place(face), POSE)

    def p(u, v):
        x = u * m[0][0] + v * m[1][0] + m[3][0]
        y = u * m[0][1] + v * m[1][1] + m[3][1]
        w = u * m[0][3] + v * m[1][3] + m[3][3]
        return (cx + x / w * scale, cy + y / w * scale)
    return p


def rect(p, u0, v0, u1, v1):
    return [p(u0, v0), p(u1, v0), p(u1, v1), p(u0, v1)]


def draw_book(d, scale, cx, cy):
    front, spine, edge, top = (projector(f, scale, cx, cy) for f in ("front", "spine", "edge", "top"))
    # Pages: top and fore edge, with fine lines like a real block of paper.
    ew, eh = SIZES["edge"]; tw, th = SIZES["top"]
    d.polygon(rect(top, 0, 0, tw, th), fill=PAPER)
    for i in range(1, 9):
        v = th * i / 9
        d.line([top(0, v), top(tw, v)], fill=PAPER_LINE, width=max(2, int(scale // 3)))
    d.polygon(rect(edge, 0, 0, ew, eh), fill=PAPER)
    for i in range(1, 9):
        u = ew * i / 9
        d.line([edge(u, 0), edge(u, eh)], fill=PAPER_LINE, width=max(2, int(scale // 3)))
    # Colour tabs on the fore edge, like a guidebook's chapter tabs.
    for i, colour in enumerate((MANGO, TANGERINE_DEEP, MANGO, TANGERINE_DEEP)):
        v0 = 26 + i * 44
        d.polygon(rect(edge, ew - 16, v0, ew + 1, v0 + 30), fill=colour)
    # Spine (mostly hidden at this angle) and the cover.
    d.polygon(rect(front, 0, 0, W, H), fill=TANGERINE)
    d.line([front(9, 0), front(9, H)], fill=TANGERINE_DEEP, width=int(scale))  # the hinge fold
    # Cover label: a paper plate with two ink rules, no words.
    d.polygon(rect(front, 26, 46, 106, 120), fill=PAPER)
    d.polygon(rect(front, 38, 66, 94, 74), fill=INK)
    d.polygon(rect(front, 38, 88, 76, 94), fill=INK)
    # Bookmark ribbon: comes out of the pages, over the top, down the cover, notched end.
    rx0, rx1 = 124, 144
    d.polygon(rect(top, rx0, th * 0.35, rx1, th), fill=PAPER)
    d.polygon([front(rx0, -1), front(rx1, -1), front(rx1, 176), front((rx0 + rx1) / 2, 160), front(rx0, 176)], fill=PAPER)
    d.line([front(rx0, 1), front(rx1, 1)], fill=PAPER_LINE, width=max(2, int(scale // 2)))
    # Crisp ink outline on the cover's open sides, for the printed look.
    d.line([front(0, 0), front(W, 0), front(W, H), front(0, H), front(0, 0)], fill=INK, width=max(3, int(scale)))


def render(size=1024):
    img = Image.new("RGB", (S, S), INK)
    d = ImageDraw.Draw(img)
    scale = S / 330.0
    pts = []
    for face in ("front", "edge", "top"):
        p = projector(face, scale, 0, 0); fw, fh = SIZES[face]
        pts += [p(0, 0), p(fw, 0), p(fw, fh), p(0, fh)]
    xs, ys = [q[0] for q in pts], [q[1] for q in pts]
    draw_book(d, scale, S / 2 - (min(xs) + max(xs)) / 2, S / 2 - (min(ys) + max(ys)) / 2 - S * 0.01)
    return img.resize((size, size), Image.LANCZOS)


def main():
    root = os.path.join(os.path.dirname(__file__), "..", "App", "Assets.xcassets")
    icon_dir = os.path.join(root, "AppIcon.appiconset")
    os.makedirs(icon_dir, exist_ok=True)
    render().save(os.path.join(icon_dir, "Icon-1024.png"), optimize=True)
    with open(os.path.join(root, "Contents.json"), "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2); f.write("\n")
    with open(os.path.join(icon_dir, "Contents.json"), "w") as f:
        json.dump({"images": [{"filename": "Icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
                   "info": {"author": "xcode", "version": 1}}, f, indent=2); f.write("\n")
    print("Wrote", os.path.normpath(icon_dir))


if __name__ == "__main__":
    main()
