"""Núcleo de dibujo pixel art: lienzo, sombreado por tonos, contornos y caras isométricas."""
import math, random
import numpy as np
from PIL import Image

LIGHT = np.array([-0.55, -0.65, 0.55]); LIGHT = LIGHT / np.linalg.norm(LIGHT)

def rgb(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3)) + (255,)

# Rampas de color de oscuro a claro. Todo el juego sale de aquí.
R = {k: [rgb(c) for c in v.split()] for k, v in {
    'leaf':   '1f4a3a 2c6b3f 448a3f 6cab42 9ccb52',
    'forest': '1a3d38 24563c 37743d 54913f 7fb04a',
    'pine':   '16343a 1f4d44 2f6a4c 4a8755 75a862',
    'birch':  '3c5a2c 5c7f30 85a43a b2c64c d9df72',
    'autumn': '6b2a26 9c4227 cc6a2c e6973c f6c65a',
    'grass':  '3f7a3c 55953f 6cab46 7fbb4c 97cc58',
    'wood':   '3b2430 5a3535 7f4f3c a87248 cf9d60',
    'bark':   '35252f 4d3638 6b4d42 8b6a52 b08f6c',
    'dirt':   '4b2f35 6a4338 8a5b40 a97a4f c89a66',
    'soil':   '3a2430 50303a 6a4038 85543e 9f6d4a',
    'wet':    '261a2a 35222e 482c32 5c3a36 71493c',
    'stone':  '3b4152 565f70 7a8490 a1aaae cdd2ca',
    'sand':   'b08a58 cba768 dfc27c ecd592 f7e8b0',
    'water':  '23508a 2f6fa6 3f8fc0 62b2d3 a6e0e6',
    'snow':   '8fa6c4 b4c8dc d3e2ec eaf3f5 ffffff',
    'red':    '5e1f35 8f2b3a c0403a e0694a f4a06a',
    'orange': '7a3322 b0501f dd7a2a f2a23c fbcf6a',
    'yellow': '8a5a24 bd8a2a e3b838 f6d95a fdf09a',
    'blue':   '22315e 2f4d8a 4274b5 62a0d6 9ccbea',
    'purple': '35234f 55356f 7c4d94 a873b5 d3a3d3',
    'pink':   '7a2e52 b04a6e d9738c f0a0a8 fbd0c8',
    'white':  '7f8699 aeb4c0 d3d7da eef0ea ffffff',
    'skin':   '7a4136 a9624a d08d64 ebb588 f9d6ab',
    'skin2':  '4a2a2c 6b3f36 8f5a44 b17a58 d09c74',
    'hair':   '2b1a24 472a2c 6a4034 8f5c3e b98050',
    'straw':  '7d5a2e a9803a d0a94c ecce6c fae9a0',
    'steel':  '39424f 5c6977 8896a1 b7c3c8 e6eeec',
    'roofr':  '55233a 7e3040 a8453f c96650 e39068',
    'roofb':  '26355a 36507c 4d729c 6e97b8 98bfd0',
    'roofg':  '1f463f 2f6550 4a8560 72a874 a5ca90',
    'cream':  '8a6f5e b59a7c d8c29c efe0ba fbf4d8',
}.items()}
INK = rgb('231a2b')

class C:
    """Lienzo RGBA con origen lógico (ax, ay): el punto que toca el suelo."""
    def __init__(s, w, h, ax=None, ay=None):
        s.w, s.h = w, h
        s.a = np.zeros((h, w, 4), dtype=np.uint8)
        s.ax = w // 2 if ax is None else ax
        s.ay = h - 1 if ay is None else ay
    def p(s, x, y, c):
        x, y = int(math.floor(x)), int(math.floor(y))
        if c is not None and 0 <= x < s.w and 0 <= y < s.h: s.a[y, x] = c
    def get(s, x, y):
        return tuple(int(v) for v in s.a[y, x]) if 0 <= x < s.w and 0 <= y < s.h else (0, 0, 0, 0)
    def rect(s, x, y, w, h, c):
        for j in range(int(h)):
            for i in range(int(w)): s.p(x + i, y + j, c)
    def line(s, x0, y0, x1, y1, c, t=1):
        n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
        for i in range(n + 1):
            x = round(x0 + (x1 - x0) * i / n); y = round(y0 + (y1 - y0) * i / n)
            s.rect(x, y, t, 1 if t < 3 else t, c)
    def ball(s, cx, cy, rx, ry, ramp, bias=0.0, rng=None, noise=0.0, squash=1.0):
        """Elipse sombreada como volumen, en tonos planos."""
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                d = dx * dx + dy * dy
                if d <= 1:
                    n = np.array([dx, dy, math.sqrt(1 - d)])
                    l = float(n @ LIGHT) * .5 + .5 + bias
                    if rng: l += rng.uniform(-noise, noise)
                    s.p(x, y, ramp[max(0, min(len(ramp) - 1, int(l * len(ramp))))])
    def poly(s, pts, c):
        ys = [p[1] for p in pts]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            xs = []
            for i in range(len(pts)):
                (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
                if (y0 <= y + .5 < y1) or (y1 <= y + .5 < y0):
                    xs.append(x0 + (y + .5 - y0) * (x1 - x0) / (y1 - y0))
            xs.sort()
            for a, b in zip(xs[::2], xs[1::2]):
                for x in range(int(round(a)), int(round(b))): s.p(x, y, c)
    def paste(s, o, x, y):
        for j in range(o.h):
            for i in range(o.w):
                if o.a[j, i, 3]: s.p(x + i, y + j, tuple(int(v) for v in o.a[j, i]))
    def outline(s, c=INK, alpha=255):
        m = s.a[:, :, 3] > 200
        g = np.pad(m, 1)
        n = g[:-2, 1:-1] | g[2:, 1:-1] | g[1:-1, :-2] | g[1:-1, 2:]
        s.a[n & ~m] = c[:3] + (alpha,)
        return s
    def shadow(s, rx, ry=None, dx=0, dy=0):
        """Sombra de contacto debajo de lo ya dibujado."""
        ry = ry or rx / 2
        for y in range(s.h):
            for x in range(s.w):
                if s.a[y, x, 3] == 0:
                    if ((x + .5 - s.ax - dx) / rx) ** 2 + ((y + .5 - s.ay - dy) / ry) ** 2 <= 1:
                        s.a[y, x] = (25, 22, 50, 80)
        return s
    def flip(s):
        s.a = s.a[:, ::-1].copy(); s.ax = s.w - 1 - s.ax; return s
    def image(s): return Image.fromarray(s.a, 'RGBA')

def quad3(cv, o, u, v, su, sv, fn):
    """Rasteriza una cara plana 3D (casillas en x,y; píxeles en z). fn(a, b) recibe píxeles de textura."""
    def pr(q): return np.array([(q[0] - q[1]) * 16 + cv.ax, (q[0] + q[1]) * 8 - q[2] + cv.ay], float)
    o, u, v = np.array(o, float), np.array(u, float), np.array(v, float)
    P0 = pr(o); U = pr(o + u) - P0; V = pr(o + v) - P0
    det = U[0] * V[1] - U[1] * V[0]
    if abs(det) < 1e-6: return
    pts = [P0, P0 + U, P0 + V, P0 + U + V]
    for y in range(int(min(p[1] for p in pts)) - 1, int(max(p[1] for p in pts)) + 2):
        for x in range(int(min(p[0] for p in pts)) - 1, int(max(p[0] for p in pts)) + 2):
            d = np.array([x + .5, y + .5]) - P0
            a = (d[0] * V[1] - d[1] * V[0]) / det; b = (U[0] * d[1] - U[1] * d[0]) / det
            if -1e-6 <= a < 1 and -1e-6 <= b < 1:
                c = fn(a * su, b * sv)
                if c is not None: cv.p(x, y, c)

def in_diamond(x, y):
    if not (0 <= y < 16 and 0 <= x < 32): return False
    w = 4 * y + 2 if y < 8 else 4 * (15 - y) + 2
    return 16 - w // 2 <= x < 16 + w // 2
