"""Prototype of the Swift shelf math: books as flat faces in one shared perspective."""
import math, sys
from PIL import Image, ImageDraw

S = 3  # render scale
W, H, T = 170, 236, 34
D = 900.0

def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]

def ident():
    return [[1 if i == j else 0 for j in range(4)] for i in range(4)]

def trans(x, y, z):
    m = ident(); m[3][0], m[3][1], m[3][2] = x, y, z; return m

def roty(a):  # +x goes toward +z for a > 0
    m = ident(); c, s = math.cos(a), math.sin(a)
    m[0][0], m[0][2] = c, s
    m[2][0], m[2][2] = -s, c
    return m

def rotx(a):  # +y (down) goes toward +z for a > 0
    m = ident(); c, s = math.cos(a), math.sin(a)
    m[1][1], m[1][2] = c, s
    m[2][1], m[2][2] = -s, c
    return m

def persp(d):
    m = ident(); m[2][3] = -1.0 / d; return m

def place(face, w=W, h=H, t=T):
    m = ident()
    if face == "front":
        m = trans(-w / 2, -h / 2, t / 2)
    elif face == "inside":
        m = ident(); m[0][0] = -1; m[3][0], m[3][1], m[3][2] = w / 2, -h / 2, t / 2
    elif face == "page":
        m = trans(-w / 2 + 1, -h / 2 + 2, t / 2 - 1)
    elif face == "spine":
        m = [[0, 0, 1, 0], [0, 1, 0, 0], [1, 0, 0, 0], [-w / 2, -h / 2, -t / 2, 1]]
    elif face == "edge":
        m = [[0, 0, -1, 0], [0, 1, 0, 0], [1, 0, 0, 0], [w / 2 - 2, -h / 2 + 2, t / 2, 1]]
    elif face == "top":
        m = [[1, 0, 0, 0], [0, 0, 1, 0], [0, 1, 0, 0], [-w / 2 + 1, -h / 2 + 2, -t / 2, 1]]
    return m

def size(face):
    return {"front": (W, H), "inside": (W, H), "page": (W - 3, H - 4), "spine": (T, H), "edge": (T - 1, H - 4), "top": (W - 3, T - 1)}[face]

def matrix(face, pose, center):
    m = place(face)
    if face in ("front", "inside") and pose.get("open", 0):
        a = pose["open"] * math.radians(178)
        m = mul(m, mul(trans(W / 2, 0, -T / 2), mul(roty(a), trans(-W / 2, 0, T / 2))))
    m = mul(m, rotx(pose.get("pitch", 0)))
    m = mul(m, roty(pose.get("yaw", 0)))
    m = mul(m, trans(pose["x"], pose["y"], pose["z"]))
    m = mul(m, persp(D))
    m = mul(m, trans(center[0], center[1], 0))
    return m

def proj(m, u, v):
    x = u * m[0][0] + v * m[1][0] + m[3][0]
    y = u * m[0][1] + v * m[1][1] + m[3][1]
    w = u * m[0][3] + v * m[1][3] + m[3][3]
    return (x / w, y / w)

def quad(face, pose, center):
    m = matrix(face, pose, center); fw, fh = size(face)
    return [proj(m, 0, 0), proj(m, fw, 0), proj(m, fw, fh), proj(m, 0, fh)]

def area(q):
    return sum(q[i][0] * q[(i + 1) % 4][1] - q[(i + 1) % 4][0] * q[i][1] for i in range(4)) / 2

def row_pose(k, base_yaw=-0.38):
    return {"x": k * W * 0.80, "y": 200, "z": -abs(k) * 170, "yaw": base_yaw + k * 0.40, "pitch": -0.10}

COLORS = {"spine": (30, 40, 70), "edge": (238, 238, 233), "top": (247, 247, 243), "page": (250, 250, 247), "inside": (250, 250, 247)}

def draw(img, pose, center, cover):
    d = ImageDraw.Draw(img)
    for face in ["top", "spine", "edge", "page", "inside", "front"]:
        q = quad(face, pose, center)
        if area(q) <= 0:
            continue
        qs = [(x * S, y * S) for x, y in q]
        if face == "front":
            # perspective-map the cover picture
            fw, fh = size(face)
            src = cover.resize((fw * S, fh * S))
            coeffs = find_coeffs(qs, [(0, 0), (fw * S, 0), (fw * S, fh * S), (0, fh * S)])
            warped = src.transform(img.size, Image.PERSPECTIVE, coeffs, Image.BICUBIC)
            mask = Image.new("L", img.size, 0); ImageDraw.Draw(mask).polygon(qs, fill=255)
            img.paste(warped, (0, 0), mask)
        else:
            d.polygon(qs, fill=COLORS[face])
            if face in ("edge", "top"):
                fw, fh = size(face)
                m = matrix(face, pose, center)
                if face == "edge":
                    for u in [i * 2.4 for i in range(int(fw / 2.4))]:
                        a, b = proj(m, u, 0), proj(m, u, fh)
                        d.line([(a[0] * S, a[1] * S), (b[0] * S, b[1] * S)], fill=(214, 216, 214), width=1)
                else:
                    for v in [i * 2.4 for i in range(int(fh / 2.4))]:
                        a, b = proj(m, 0, v), proj(m, fw, v)
                        d.line([(a[0] * S, a[1] * S), (b[0] * S, b[1] * S)], fill=(222, 224, 222), width=1)

def find_coeffs(dst, src):
    # maps output (dst) to input (src) for PIL
    import numpy as np
    A = []; B = []
    for (x, y), (X, Y) in zip(dst, src):
        A.append([x, y, 1, 0, 0, 0, -X * x, -X * y]); B.append(X)
        A.append([0, 0, 0, x, y, 1, -Y * x, -Y * y]); B.append(Y)
    return list(np.linalg.solve(np.array(A, float), np.array(B, float)))

def fake_cover(c1, c2):
    im = Image.new("RGB", (W * S, H * S), c1)
    d = ImageDraw.Draw(im)
    d.ellipse([W * S * 0.2, H * S * 0.15, W * S * 0.9, H * S * 0.65], fill=c2)
    d.rectangle([0, H * S * 0.78, W * S, H * S], fill=(250, 250, 247))
    return im

if __name__ == "__main__":
    p = float(sys.argv[1]) if len(sys.argv) > 1 else 0
    openv = float(sys.argv[2]) if len(sys.argv) > 2 else 0
    img = Image.new("RGB", (393 * S, 852 * S), (250, 250, 247))
    covers = [fake_cover((20, 26, 42), (217, 183, 106)), fake_cover((15, 23, 20), (127, 211, 166))]
    center = (196.5, 110)
    order = sorted(range(2), key=lambda i: -abs(i - p))
    for i in order:
        pose = row_pose(i - p)
        if abs(i - p) < 0.01:
            pose["open"] = openv
        # floor shadow
        dd = ImageDraw.Draw(img)
        m = matrix("front", {**pose, "yaw": 0, "pitch": 0, "open": 0}, center)
        cx, cy = proj(m, W / 2, H + 16)
        sw = W * 0.55 * (proj(m, W, 0)[0] - proj(m, 0, 0)[0]) / W
        dd.ellipse([(cx - sw) * S, (cy - 7) * S, (cx + sw) * S, (cy + 7) * S], fill=(232, 233, 231))
        draw(img, pose, center, covers[i])
    img.resize((393, 852)).save("/home/claude/proto/shelf_%s_%s.png" % (p, openv))
