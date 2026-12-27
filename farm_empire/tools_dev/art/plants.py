"""Árboles, rocas, hierbas y cultivos por etapas."""
import random, math
from pixel import *

def canopy(c, blobs, ramp, rng, noise=.09):
    for (x, y, rr) in blobs: c.ball(x, y, rr, rr * .88, ramp, -.06, rng, noise)
    # grupos de hojas: pequeñas medias lunas claras y huecos oscuros
    for (x, y, rr) in blobs:
        for _ in range(int(rr * 1.3)):
            a = rng.uniform(0, 6.28); d = rng.uniform(0, rr * .75)
            px, py = int(x + math.cos(a) * d), int(y + math.sin(a) * d * .85)
            t = 4 if (px - x) + (py - y) * 1.2 < -rr * .25 else 3 if (py - y) < rr * .15 else 1
            for q in ((0, 0), (1, 0), (2, 1)): c.p(px + q[0], py + q[1], ramp[t])

def trunk(c, h, w, ramp):
    for y in range(h):
        k = w + (2 if y == 0 else 1 if y < 3 else 0)
        for x in range(k): c.p(c.ax - k // 2 + x, c.ay - y, ramp[3 if x < k * .35 else 2 if x < k * .7 else 1])

def tree(kind, seed=1):
    r = random.Random(seed * 77 + len(kind))
    if kind in ('oak', 'birch', 'autumn', 'forest'):
        c = C(52, 66, 26, 60); ramp = {'oak': R['leaf'], 'birch': R['birch'], 'autumn': R['autumn'], 'forest': R['forest']}[kind]
        if kind == 'birch':
            trunk(c, 26, 4, R['white'])
            for y in range(3, 25, 5): c.rect(c.ax - 1 + (y % 2), c.ay - y, 2, 1, INK)
            bl = [(26, 30, 12), (19, 26, 8), (33, 25, 8), (26, 15, 10), (22, 20, 8), (31, 18, 7)]
        else:
            trunk(c, 24, 6, R['bark']); c.line(26, 42, 34, 34, R['bark'][2], 2)
            bl = [(16, 32, 10), (36, 32, 10), (26, 35, 11), (26, 22, 14), (17, 22, 9), (36, 21, 9), (25, 13, 9)]
        canopy(c, [(x + r.uniform(-1.5, 1.5), y + r.uniform(-1, 1), q) for x, y, q in bl], ramp, r)
        return c.outline(ramp[0]).shadow(17, 7)
    if kind in ('pine', 'snowpine'):
        c = C(42, 70, 21, 65); trunk(c, 12, 5, R['bark']); ramp = R['pine']
        for k in range(5):
            cy = 56 - k * 10; w = 18 - k * 3.1; h = 17 - k * .9
            for y in range(int(h)):
                hw = w * (y + 1) / h; jag = 1.6 if y % 3 == 2 else 0
                for x in range(int(-hw - jag), int(hw + jag) + 1):
                    l = .52 - x / (w * 2.3) - (y / h) * .28 + r.uniform(-.09, .09)
                    if y > h - 3: l -= .22
                    col = ramp[max(0, min(4, int(l * 6)))]
                    if kind == 'snowpine' and y < h * .55 + r.uniform(-2, 2) and x < hw * .55: col = R['snow'][4 if x < 0 else 2]
                    c.p(21 + x, cy - h + y, col)
        return c.outline(ramp[0]).shadow(15, 6)
    if kind == 'dead':
        c = C(40, 50, 20, 45); trunk(c, 26, 5, R['bark'])
        for a, b, e, f in ((20, 26, 10, 14), (20, 24, 31, 11), (20, 20, 19, 6), (13, 17, 8, 19), (28, 15, 34, 18)): c.line(a, b, e, f, R['bark'][3], 2)
        return c.outline().shadow(9, 4)

def bush(kind):
    r = random.Random(len(kind)); c = C(32, 28, 16, 22)
    ramp = R['forest'] if kind == 'bush_dark' else R['leaf']
    canopy(c, [(9, 17, 7), (22, 17, 7), (16, 13, 8), (16, 19, 7)], ramp, r)
    if kind == 'bush_berry':
        for x, y in ((8, 14), (14, 9), (20, 13), (12, 19), (24, 18), (17, 17)): c.p(x, y, R['red'][3]); c.p(x + 1, y, R['red'][2]); c.p(x, y + 1, R['red'][1])
    return c.outline(ramp[0]).shadow(14, 5)

def rock(size):
    r = random.Random(size); w = [0, 18, 30, 44][size]; h = [0, 15, 25, 42][size]; c = C(w, h, w // 2, h - 5)
    ramp = R['stone']; k = w / 2 - 2
    bl = [(w / 2, h * .55, k * .95, h * .38)] if size == 1 else [(w * .36, h * .6, k * .62, h * .3), (w * .66, h * .62, k * .56, h * .27), (w * .5, h * .4, k * .6, h * .36)]
    for x, y, a, b in bl:
        # facetas: se cuantiza la normal para que parezca piedra y no bola
        for py in range(h):
            for px in range(w):
                dx, dy = (px + .5 - x) / a, (py + .5 - y) / b
                q = (abs(dx) ** 2.6 + abs(dy) ** 2.6)
                if q <= 1:
                    f = round(math.atan2(dy, dx) / 1.05) * 1.05
                    top = dy < -.15 - abs(dx) * .25
                    l = (.78 if top else .45 - math.cos(f) * .16 - math.sin(f) * .1) + r.uniform(-.03, .03)
                    c.p(px, py, ramp[max(0, min(4, int(l * 5)))])
    if size == 3:
        for i in range(12): c.p(w * .4 + i * .5, h * .3 + i, ramp[1])
        c.rect(6, h - 9, 6, 2, R['grass'][2]); c.rect(w - 16, h - 8, 7, 2, R['grass'][1])
    return c.outline(ramp[0]).shadow(w * .46, 4 + size)

def palm(v):
    c = C(56, 66, 28, 60); lean = 5 if v == 1 else -6
    for k in range(38):
        x = 27 + lean * (k / 38) ** 2; y = 59 - k; w = 5 if k < 5 else 4 if k < 22 else 3
        for i in range(w): c.p(x - w // 2 + i, y, R['wood'][1 if k % 5 == 0 else 4 - i if i < 3 else 1])
    tx, ty = 27 + lean, 21
    for n, a in enumerate((3.5, 2.75, 4.2, 5.2, .4, -.35, 1.2, 2.0)):
        for s in range(20):
            px = tx + math.cos(a) * s; py = ty + math.sin(a) * s * .55 + (s / 9) ** 2 * 1.6 - 2
            for h in range(3 if s < 15 else 2): c.p(px, py + h, R['leaf'][3 if h == 0 else 2 if n % 2 else 1])
            if s % 2 and s > 3: c.p(px, py + 3, R['leaf'][1]); c.p(px, py + 4, R['leaf'][2])
    c.ball(tx - 2, ty + 2, 2, 2, R['bark'], .1); c.ball(tx + 3, ty + 2, 2, 2, R['bark'], .1)
    return c.outline(R['leaf'][0]).shadow(13, 5)

def debris(v):
    c = C(30, 22, 15, 15); W = [mix(a, b, .35) for a, b in zip(R['wood'], R['stone'])]
    for x0, y0, x1, y1 in (((4, 12, 24, 17), (6, 18, 22, 10), (10, 8, 20, 19)) if v == 1 else ((5, 9, 23, 13), (4, 16, 20, 14), (17, 6, 24, 18))):
        c.line(x0, y0, x1, y1, W[3], 3); c.line(x0, y0 + 2, x1, y1 + 2, W[1]); c.p(x0 + 2, y0 + 1, INK)
    return c.outline().shadow(12, 5)

def small(kind):
    r = random.Random(sum(map(ord, kind))); c = C(28, 24, 14, 18)
    G = R['leaf']
    if kind == 'tallgrass' or kind == 'reeds':
        n, h = (13, 9) if kind == 'tallgrass' else (11, 16)
        for i in range(n):
            x = r.randrange(5, 23); y = r.randrange(15, 21); t = r.randrange(h - 4, h)
            for k in range(t): c.p(x + (k * k // 40) * (1 if x > 14 else -1), y - k, G[2 if k < t * .5 else 3 if k < t * .8 else 4])
            if kind == 'reeds' and i % 2 and t > 13: c.rect(x + 3 * (1 if x > 14 else -1), y - t - 1, 2, 4, R['wood'][2])
    elif kind.startswith('flower'):
        ramp = {'flower_r': R['red'], 'flower_y': R['yellow'], 'flower_p': R['purple'], 'flower_w': R['white']}[kind]
        for i in range(5):
            x, y = r.randrange(5, 23), r.randrange(10, 18)
            c.rect(x + 1, y + 1, 1, 4, G[1]); c.p(x + 2, y + 3, G[3])
            for q in ((0, 0), (2, 0), (1, -1), (1, 1)): c.p(x + q[0], y + q[1], ramp[3])
            c.p(x + 1, y, R['yellow'][4] if kind != 'flower_y' else R['orange'][1])
    elif kind == 'mushroom':
        for x, y, s in ((9, 16, 1), (16, 14, 2), (20, 18, 1)):
            c.rect(x, y, 2, 3, R['cream'][4]); c.ball(x + 1, y - 1, 2.2 + s, 1.6 + s, R['red'], .1); c.p(x, y - 1 - s // 2, R['white'][4]); c.p(x + 2, y - 1, R['white'][4])
    elif kind == 'lily':
        for x, y in ((8, 14), (18, 17)):
            c.ball(x, y, 4.6, 2.4, G, .15); c.p(x, y, G[1]); c.p(x + 1, y + 1, G[1])
        c.rect(17, 14, 3, 2, R['pink'][3]); c.p(18, 13, R['pink'][4]); return c
    elif kind == 'stump':
        c.ball(14, 17, 6, 3.6, R['bark']); c.rect(8, 12, 12, 5, R['bark'][2]); c.rect(8, 12, 3, 5, R['bark'][3]); c.ball(14, 12, 6, 3, R['wood'], .5); c.ball(14, 12, 3, 1.4, R['wood'], .1); c.p(14, 12, R['wood'][4])
        return c.outline().shadow(9, 4)
    elif kind == 'weeds1' or kind == 'weeds2':
        for i in range(5 if kind == 'weeds1' else 10):
            x, y = r.randrange(5, 23), r.randrange(13, 21)
            for k in range(r.randrange(3, 5 if kind == 'weeds1' else 8)):
                c.p(x, y - k, R['birch'][2]); 
                if k % 2: c.p(x - 1 if k % 4 == 1 else x + 1, y - k, R['birch'][3])
            if kind == 'weeds2' and i % 3 == 0: c.rect(x, y - 7, 2, 2, R['purple'][3])
    return c.shadow(6, 2.5) if kind == 'mushroom' else c

# ---------- cultivos ----------
SPOTS = [(0, -4), (-8, 0), (8, 0), (0, 4)]
SPOTS7 = [(0, -5), (-6, -2), (6, -2), (-11, 1), (0, 0), (11, 1), (-6, 3), (6, 3), (0, 6)]

def stalk(c, x, y, h, ramp, sway=0):
    for k in range(h): c.p(x + (sway if k > h * .6 else 0), y - k, ramp[1 if k < h * .3 else 2 if k < h * .7 else 3])

def leafp(c, x, y, l, d, ramp, up=.5):
    for k in range(l): 
        yy = y - k * up if k < l * .6 else y - l * .6 * up + (k - l * .6) * .7
        c.p(x + d * k, yy, ramp[3 if d < 0 else 2]); c.p(x + d * k, yy + 1, ramp[2 if d < 0 else 1])

def tuft(c, x, y, r_, ramp, rng): canopy(c, [(x, y, r_)], ramp, rng, .05)

def seedling(c, x, y, ramp, h=3):
    c.rect(x, y - h, 1, h, ramp[2]); c.p(x - 1, y - h - 1, ramp[4]); c.p(x - 2, y - h - 1, ramp[3]); c.p(x + 1, y - h - 1, ramp[3]); c.p(x + 2, y - h - 2, ramp[3])

FRUIT_TREES = {'manzano': 'red', 'naranjo': 'orange', 'duraznero': 'pink'}

def young(kind, st):
    """Árbol de madera creciendo: 0 brote, 1 joven."""
    c = C(36, 44, 18, 38); X, Y = c.ax, c.ay; r = random.Random(kind + str(st)); ramp = {'oak': R['leaf'], 'birch': R['birch'], 'pine': R['pine']}[kind]
    if kind == 'pine':
        trunk(c, 4 + st * 3, 1 + st * 2, R['bark'])
        for k in range(2 + st):
            w = (4 + st * 5) - k * (1.2 + st * 1.4); h = 6 + st * 4; cy = Y - 2 - st * 3 - k * (4 + st * 3)
            for y in range(h):
                hw = w * (y + 1) / h
                for x in range(int(-hw), int(hw) + 1): c.p(X + x, cy - h + y, ramp[max(0, min(4, int((.55 - x / (w * 2.3) - y / h * .25) * 6)))])
    else:
        trunk(c, 8 + st * 8, 1 + st * 2, R['white'] if kind == 'birch' and st else R['bark'])
        canopy(c, [(X, Y - 10, 4), (X - 3, Y - 8, 3), (X + 3, Y - 8, 3)] if st == 0 else [(X - 5, Y - 17, 6), (X + 5, Y - 17, 6), (X, Y - 23, 7)], ramp, r)
    return c.outline(ramp[0]).shadow(4 + st * 5, 2 + st * 2)

def crop(kind, st):
    """st: 0 semilla, 1 brote, 2 joven, 3 crecido, 4 maduro"""
    tree_ = kind in FRUIT_TREES
    c = C(36, 52, 18, 42); r = random.Random(kind + str(st)); L = R['leaf']; X, Y = c.ax, c.ay
    spots = SPOTS7 if kind in ('trigo', 'arroz') else SPOTS
    if tree_ or kind in ('sandia',): spots = [(0, 0)]
    if st == 0:
        if tree_:
            stalk(c, X, Y, 9, R['bark']); leafp(c, X, Y - 6, 4, -1, L); leafp(c, X, Y - 8, 4, 1, L); return c.shadow(4, 2)
        for dx, dy in spots + ([(-6, 1), (6, 1)] if kind == 'sandia' else []): c.rect(X + dx - 1, Y + dy, 3, 1, R['soil'][0]); c.p(X + dx, Y + dy - 1, R['cream'][4]); c.p(X + dx + 1, Y + dy - 1, R['cream'][2])
        return c
    if tree_:
        H = [0, 14, 22, 26, 26][st]; w = [0, 2, 3, 4, 4][st]; trunk(c, H // 2 + 2, w, R['bark'])
        if st == 1: bl = [(X, Y - 11, 5)]
        elif st == 2: bl = [(X - 4, Y - 15, 6), (X + 4, Y - 15, 6), (X, Y - 20, 7)]
        else: bl = [(X - 7, Y - 18, 7), (X + 7, Y - 18, 7), (X, Y - 17, 8), (X, Y - 27, 9), (X - 5, Y - 24, 6), (X + 5, Y - 24, 6)]
        canopy(c, bl, L, r)
        if st == 4:
            for dx, dy in ((-10, -18), (-4, -14), (3, -20), (9, -16), (-6, -27), (4, -29), (-1, -23)): c.ball(X + dx + 1, Y + dy + 1, 2, 2, R[FRUIT_TREES[kind]], .15); 
        return c.outline(L[0]).shadow(10, 4)
    if st == 1:
        for dx, dy in spots:
            if kind in ('trigo', 'arroz', 'maiz'): 
                for q in (-1, 0, 1): stalk(c, X + dx + q, Y + dy, 3 + (q == 0) * 2, L)
            else: seedling(c, X + dx, Y + dy, L)
        return c
    def fruit(x, y, ramp, s=1.6): c.ball(x, y, s, s, ramp, .12)
    if kind == 'sandia':
        for i in range(16 if st > 2 else 9):
            a = i * 2.4; d = 3 + i * (.62 if st > 2 else .7); x, y = X + math.cos(a) * d, Y + 1 + math.sin(a) * d * .45
            c.ball(x, y, 3, 1.8, L, .1 if i % 2 else -.05); c.p(x, y, L[1])
        if st >= 3:
            for x, y, s in (((-5, -2, 5), (6, 1, 5.5)) if st == 4 else ((-5, 0, 2.4), (6, 1, 2.6))):
                c.ball(X + x, Y + y, s * 1.15, s, R['leaf'], .05)
                if st == 4:
                    for k in (-3, 0, 3):
                        for q in range(-3, 4): c.p(X + x + k + (q % 2), Y + y + q, R['forest'][1])
                    c.p(X + x - 2, Y + y - 3, L[4])
        return c.outline(L[0])
    for i, (dx, dy) in enumerate(spots):
        x, y = X + dx, Y + dy
        if kind in ('trigo', 'arroz'):
            ripe = R['straw'] if st == 4 else R['birch'] if st == 3 else L
            h = {2: 8, 3: 13, 4: 14}[st] - (kind == 'arroz') * 2
            for q in (-2, 0, 2):
                sw = -1 if q < 0 else 1 if q > 0 else 0
                stalk(c, x + q, y + (q == 0), h + r.randrange(-1, 2), ripe, sw)
                if st >= 3:
                    for k in range(5 if st == 4 else 3):
                        yy = y - h + k + 1
                        if kind == 'arroz': c.p(x + q + sw * 2 + (k > 2) * sw, yy + 1, ripe[4 if k % 2 else 3])
                        else: c.p(x + q + sw, yy, ripe[4]); c.p(x + q + sw + (1 if k % 2 else -1), yy, ripe[3 if k % 2 else 2])
        elif kind == 'maiz':
            h = {2: 13, 3: 23, 4: 27}[st]
            c.rect(x, y - h, 2, h, L[2]); c.rect(x + 1, y - h, 1, h, L[1])
            for k in range(3, h - 3, 5): leafp(c, x if (k // 5) % 2 else x + 1, y - k, 6 if st > 2 else 4, -1 if (k // 5) % 2 else 1, L, .7)
            if st >= 3: 
                for q in (-1, 0, 1, 2): c.p(x + q, y - h - 1 - (q in (0, 1)), R['straw'][3]); c.p(x + q, y - h - 2, R['straw'][2])
            if st == 4: c.rect(x + 2, y - 15, 3, 6, R['yellow'][3]); c.rect(x + 2, y - 15, 1, 6, R['yellow'][4]); c.rect(x + 2, y - 10, 3, 2, L[3])
        elif kind == 'papa':
            tuft(c, x, y - 3 - (st > 2), 4 if st == 2 else 5.4, L if st < 4 else R['birch'], r)
            if st == 3: c.rect(x, y - 8, 2, 2, R['white'][4]); c.p(x + 3, y - 6, R['purple'][4])
            if st == 4: fruit(x - 3, y + 1, R['sand'], 2); fruit(x + 3, y + 1, R['sand'], 2)
        elif kind == 'tomate':
            h = {2: 8, 3: 15, 4: 16}[st]; c.rect(x, y - h - 2, 1, h + 2, R['wood'][3])
            for k in range(3, h, 4): tuft(c, x + (-1 if k % 8 == 3 else 1), y - k, 3.4, L, r)
            if st >= 3:
                rp = R['red'] if st == 4 else R['birch']
                for a, b in ((-3, 4), (2, 7), (-2, 11)): fruit(x + a + 1, y - b, rp, 1.9)
        elif kind == 'zanahoria':
            h = {2: 5, 3: 8, 4: 9}[st]
            for d in (-2, -1, 0, 1, 2):
                for k in range(h - abs(d)): c.p(x + d * k * .35, y - k, L[2 if k < h * .5 else 3 + (d < 0)])
            if st == 4: c.rect(x - 1, y - 1, 3, 3, R['orange'][2]); c.p(x - 1, y - 1, R['orange'][4]); c.p(x, y - 1, R['orange'][3])
        elif kind == 'fresa':
            tuft(c, x, y - 2, 4 if st == 2 else 5, L, r)
            if st == 3: c.rect(x - 2, y - 4, 2, 2, R['white'][4]); c.rect(x + 2, y - 2, 2, 2, R['white'][4])
            if st == 4:
                for a, b in ((-3, 0), (2, 1), (0, -4)): c.rect(x + a, y + b, 2, 2, R['red'][3]); c.p(x + a, y + b + 2, R['red'][2]); c.p(x + a + 1, y + b + 1, R['red'][1])
        elif kind == 'algodon':
            tuft(c, x, y - 4, 4 if st == 2 else 5.2, L if st < 4 else R['forest'], r)
            if st >= 3: tuft(c, x, y - 9, 4, L if st < 4 else R['forest'], r)
            if st == 4:
                for a, b in ((-3, -4), (3, -5), (0, -10), (0, -1)): c.ball(x + a, y + b, 2.2, 2, R['white'], .25)
        elif kind == 'girasol':
            h = {2: 10, 3: 18, 4: 21}[st]; c.rect(x, y - h, 1, h, L[2])
            for k in range(4, h - 2, 5): leafp(c, x, y - k, 5, -1 if (k // 5) % 2 else 1, L)
            if st == 3: c.ball(x + .5, y - h, 2.4, 2.4, L, .1)
            if st == 4:
                c.ball(x + .5, y - h, 4.4, 4.2, R['yellow'], .22); c.ball(x + .5, y - h, 2, 2, R['wood'], -.1)
        elif kind == 'uva':
            if i in (0, 3): continue
            h = 18; c.rect(x - 1, y - h, 2, h, R['wood'][2])
            if st > 2: tuft(c, x, y - 15, 6, L, r); tuft(c, x, y - 9, 4.5, L, r)
            else: tuft(c, x, y - 7, 4, L, r)
            if st == 4:
                for a, b in ((-4, -11), (3, -9)):
                    for q in ((0, 0), (2, 0), (1, 2), (0, 1), (2, 1), (1, 3)): c.p(x + a + q[0], y + b + q[1], R['purple'][3 if q[1] < 1 else 2 if q[1] < 3 else 1])
    if kind == 'uva':
        for x in range(X - 8, X + 9): 
            if not c.a[Y - 17, x, 3]: c.p(x, Y - 17, R['wood'][3])
            if not c.a[Y - 10, x, 3]: c.p(x, Y - 10, R['wood'][3])
    return c.outline((L if not (kind in ('trigo', 'arroz') and st == 4) else R['straw'])[0])

def withered():
    c = C(36, 52, 18, 42); B = R['bark']
    for dx, dy in SPOTS:
        x, y = c.ax + dx, c.ay + dy
        for k in range(8): c.p(x + (k > 4) * (k - 4), y - k, B[3])
        c.p(x - 1, y - 4, B[2]); c.p(x - 2, y - 3, B[2]); c.p(x + 4, y - 6, B[2]); c.p(x + 5, y - 5, B[1])
    return c
