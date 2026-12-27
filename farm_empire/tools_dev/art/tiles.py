"""Terrenos 32x16 con faldón de 4 px (evita rendijas entre rombos), bordes y agua animada."""
import random, math
from pixel import *

def base(fn):
    c = C(32, 20); cols = [fn(x, y) for y in range(16) for x in range(32) if in_diamond(x, y)]
    main = max(set(cols), key=cols.count)  # el faldón usa el color dominante para no dejar rayas
    for x in range(32):
        last = None
        for y in range(16):
            if in_diamond(x, y): last = fn(x, y); c.p(x, y, last); ly = y
        if last is None: continue  # las columnas 0 y 31 quedan fuera del rombo
        for k in range(1, 5): c.p(x, ly + k, main)
    return c

def tc(x, y):
    """Pantalla -> coordenada continua dentro de la casilla."""
    px, py = (x + .5 - 16) / 16, (y + .5) / 8
    return (px + py) / 2, (py - px) / 2

def speck(ramp, i, seed, dens=.05, blades=0):
    r = random.Random(seed); m = {}
    for _ in range(int(320 * dens)):
        x, y = r.randrange(32), r.randrange(16); d = r.choice([-1, -1, 1])
        m[(x, y)] = d
        if r.random() < .5: m[(x + 1, y)] = d
    for _ in range(blades):
        x, y = r.randrange(4, 28), r.randrange(4, 13)
        m[(x, y)] = -1; m[(x + 2, y)] = -1; m[(x + 1, y + 1)] = -1; m[(x, y - 1)] = 1; m[(x + 2, y - 1)] = 1
    return base(lambda x, y: ramp[max(0, min(4, i + m.get((x, y), 0)))])

def terrain(kind, v):
    s = hash((len(kind) * 7 + ord(kind[0]), v)) & 0xffff
    s = (ord(kind[0]) * 131 + ord(kind[-1]) * 17 + len(kind)) * 10 + v
    if kind == 'grass': return speck(R['grass'], 2, s, .025, [0, 1, 0, 2][v])
    if kind == 'meadow': return speck(R['grass'], 3, s, .025, [0, 1, 2, 0][v])
    if kind == 'forest': return speck([mix(a, b, .35) for a, b in zip(R['grass'], R['forest'])], 1, s, .06, [0, 1, 2, 1][v])
    if kind == 'highland': return speck([mix(a, b, .4) for a, b in zip(R['grass'], R['stone'])], 2, s, .06, [0, 1, 0, 1][v])
    if kind == 'fertile': return speck([mix(a, b, .35) for a, b in zip(R['grass'], R['leaf'])], 2, s, .05, [1, 2, 1, 0][v])
    if kind == 'road': return speck(R['dirt'], 3, s, .07)
    if kind == 'sand': return speck(R['sand'], 2, s, .05)
    if kind == 'rock': return speck(R['stone'], 2, s, .08)
    if kind == 'snow': return speck(R['snow'], 3, s, .04)
    if kind == 'pave':
        def f(x, y):
            # Losas grandes (2x2 por casilla) con junta suave: a esta escala el ladrillo chico es ruido.
            a, b = tc(x, y); q = int(a * 2) + 2 * int(b * 2); tone = [0, 2, 1, 0, 1, 2, 0, 1][(q * 3 + v * 5) % 8]
            c = mix(R['stone'][3], R['sand'][1], .3 + .1 * tone)
            if (a * 2) % 1 < .1 or (b * 2) % 1 < .1: return mix(c, R['stone'][1], .45)
            return mix(c, R['stone'][4], .35) if (a * 2) % 1 > .85 or (b * 2) % 1 > .85 else c
        return base(f)
    if kind == 'bridge':
        def f(x, y):
            a, b = tc(x, y); k = (a * 4) % 1
            if k < .14: return R['wood'][1]
            return R['wood'][3 if (int(a * 4) + v) % 2 else 2] if (x * 3 + y * 5 + v) % 11 else R['wood'][4]
        return base(f)

def asphalt(mask=0, line=''):
    """mask: lados que dan al campo (raya blanca). line: 'x' o 'y' para la raya amarilla del centro."""
    r = random.Random(mask * 7 + len(line)); A = [rgb(c) for c in ('3d404c', '4a4e5b', '565b68', '656a76')]
    dots = {(r.randrange(32), r.randrange(16)): r.choice((1, 3)) for _ in range(34)}
    def f(x, y):
        a, b = tc(x, y); ds = (b, 1 - a, 1 - b, a)
        for i in range(4):
            if mask >> i & 1:
                if ds[i] < .07: return R['stone'][1]
                if .13 < ds[i] < .22: return R['white'][2 if (x * 5 + y * 3) % 9 else 1]
        if line and abs((b if line == 'x' else a) - .5) < .07 and .14 < (a if line == 'x' else b) < .86: return R['yellow'][3 if (x + y) % 7 else 2]
        return A[dots.get((x, y), 2)]
    return base(f)

def floor(kind, v):
    S = R['stone']
    if kind == 'grava': return speck([mix(a, b, .35) for a, b in zip(S, R['sand'])], 2, 900 + v, .34)
    def f(x, y):
        a, b = tc(x, y)
        if kind == 'cemento':
            if a < .05 or b < .05: return S[1]
            return mix(S[3], S[4], .5) if (x * 7 + y * 13 + v * 5) % 31 else S[3]
        if kind == 'ladrillo':
            row = int(b * 4); u = (a * 2 + (row % 2) * .5) % 1
            if (b * 4) % 1 < .16 or u < .09: return mix(R['sand'][2], S[2], .5)
            return R['roofr'][3 if (int(a * 2 + (row % 2) * .5) * 3 + row * 5 + v) % 4 else 2]
        if kind == 'madera':
            if (b * 4) % 1 < .14: return R['wood'][1]
            return R['wood'][3 if (int(b * 4) + v) % 2 else 4] if (x * 3 + y * 7 + v) % 13 else R['wood'][2]
        # piedra: losas irregulares
        pts = [((i + .5 + .32 * math.sin(i * 9 + j * 5)) / 3, (j + .5 + .32 * math.cos(i * 4 + j * 7)) / 3, i % 3 + 3 * (j % 3)) for i in range(-1, 4) for j in range(-1, 4)]
        pts = [((i + .5 + .3 * math.sin((i % 3) * 9 + (j % 3) * 5)) / 3, (j + .5 + .3 * math.cos((i % 3) * 4 + (j % 3) * 7)) / 3, i % 3 + 3 * (j % 3)) for i in range(-1, 4) for j in range(-1, 4)]
        d = sorted((math.hypot(a - p, b - q), n) for p, q, n in pts)
        if d[1][0] - d[0][0] < .05: return mix(S[1], R['leaf'][1], .3)
        return mix(S[3], [S[4], S[2], R['sand'][2]][(d[0][1] + v) % 3], .35)
    return base(f)

def swatch(c):
    """Losa vista desde arriba, para el botón que la elige."""
    o = C(16, 16)
    for y in range(14):
        for x in range(14):
            a, b = (x + .5) / 14, (y + .5) / 14; o.p(x + 1, y + 1, c.get(int((a - b) * 16 + 16), min(15, int((a + b) * 8))))
    return o.outline()

def water(frame):
    r = random.Random(5); streaks = [(r.randrange(32), r.randrange(16), r.randrange(3, 7), r.randrange(4)) for _ in range(5)]
    m = {}
    for x, y, l, ph in streaks:
        k = (frame + ph) % 4
        if k == 3: continue
        for i in range(l - (k == 2) * 2): m[((x + i + k) % 32, y)] = 3 if k != 1 else 4
    return base(lambda x, y: R['water'][m.get((x, y), 1 if (x // 3 * 7 + y * 11) % 29 == 0 else 2)])

# máscara de vecinos: bit0 = -y (arriba derecha), bit1 = +x (abajo derecha), bit2 = +y (abajo izq), bit3 = -x (arriba izq)
def edge(mask, kind):
    c = C(32, 20); r = random.Random(mask * 31 + len(kind))
    jag = [[r.uniform(0, 1) for _ in range(9)] for _ in range(4)]
    for y in range(16):
        for x in range(32):
            if not in_diamond(x, y): continue
            a, b = tc(x, y)
            ds = [b, 1 - a, 1 - b, a]; al = [a, b, a, b]; best = None
            for i in range(4):
                if mask >> i & 1:
                    j = jag[i][min(8, int(al[i] * 9))]
                    if kind == 'bank':
                        if i in (0, 3):
                            d = ds[i] * 16
                            t = 2.2 + j * .8
                            if d < t: best = R['soil'][2 if d < 1.2 else 1]
                            elif d < t + 1.2: best = best or R['water'][4]
                        elif ds[i] * 16 < 1.3 + j: best = best or R['water'][4]
                    else:
                        t = .09 + .11 * j
                        if ds[i] < t: best = 'in'
                        elif ds[i] < t + .06 and best is None: best = 'rim'
            if best is None: continue
            if kind == 'bank': c.p(x, y, best)
            else:
                ramp = {'grass': R['grass'], 'forest': [mix(p, q, .35) for p, q in zip(R['grass'], R['forest'])], 'snow': R['snow']}[kind]
                hi = {'grass': 2, 'forest': 1, 'snow': 3}[kind]
                c.p(x, y, ramp[hi] if best == 'in' else (60, 45, 40, 90))
    return c

def soil(level, v):
    """level: 0 seca (clara y agrietada), 1 húmeda, 2 recién regada (oscura con brillos de agua)"""
    ramp = [[mix(a, b, .55) for a, b in zip(R['dirt'], R['sand'])], R['soil'], [mix(c, R['water'][0], .28) for c in R['wet']]][level]; r = random.Random(v + 3); c = C(32, 20)
    j = [r.uniform(0, .035) for _ in range(40)]
    for y in range(16):
        for x in range(32):
            if not in_diamond(x, y): continue
            a, b = tc(x, y)
            e = .03 + j[int(a * 10) % 10 + (0 if b < .5 else 10)]; f = .03 + j[int(b * 10) % 10 + (20 if a < .5 else 30)]
            if min(b, 1 - b) < e or min(a, 1 - a) < f: c.p(x, y, ramp[1]); continue
            k = (b * 4) % 1
            t = 1 if k < .25 else 4 if .45 < k < .62 else 3 if k < .8 else 2
            if r.random() < .08: t = max(1, t - 1)
            c.p(x, y, ramp[t])
    if level == 0:
        for _ in range(4):
            x, y = r.randrange(8, 24), r.randrange(4, 12)
            for i in range(4):
                if in_diamond(x, y): c.p(x, y, R['dirt'][1])
                x += r.choice([-1, 1]); y += r.choice([0, 1])
    if level == 2:
        for _ in range(5):
            x, y = r.randrange(8, 23), r.randrange(4, 12)
            c.p(x, y, R['water'][3]); c.p(x + 1, y, R['water'][4])
    return c

def cursor(col):
    c = C(32, 20)
    for y in range(16):
        for x in range(32):
            if in_diamond(x, y):
                a, b = tc(x, y); m = min(a, b, 1 - a, 1 - b)
                if m < .09: c.p(x, y, col)
                else: c.p(x, y, col[:3] + (70,))
    return c
