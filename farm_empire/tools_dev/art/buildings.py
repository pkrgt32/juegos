"""Edificios isométricos con caras texturizadas, puestos y mobiliario."""
import random, math
from pixel import *

def planks(ramp, d=0, w=5):
    def f(a, b):
        k = int(a) % w
        if k == 0: return ramp[max(0, 1 - d)]
        return ramp[max(0, (3 if (int(a) // w) % 3 else 2) - d)] if (int(a) * 7 + int(b) * 3) % 23 else ramp[max(0, 2 - d)]
    return f
def plaster(ramp, d=0, base=6):
    def f(a, b):
        if b < base: 
            return R['stone'][(3 if (int(a + (int(b) // 3) * 3) % 7) else 1) - (d > 0)] if int(b) % 3 else R['stone'][1]
        return ramp[(3 if (int(a) * 5 + int(b) * 11) % 37 else 2) - d]
    return f
def shingle(ramp, d=0):
    if callable(ramp): return ramp(d)
    def f(a, b):
        row = int(b) // 4
        if int(b) % 4 == 0: return ramp[max(0, 1 - d)]
        if int(a + row * 3) % 6 == 0: return ramp[max(0, 1 - d)]
        return ramp[max(0, (3 if (row * 5 + int(a + row * 3) // 6 * 7) % 4 else 2) - d + (int(b) % 4 == 3))]
    return f

def house(n, wall_h, roof_h, wall, roof, frame, door=True, sign=None, chimney=True, barn=False):
    W = n * 32 + 24; H = n * 16 + wall_h + roof_h + 24
    # origen = esquina superior de la huella; el ancla final será el centro
    c = C(W, H, W // 2, H - n * 16 - 6); o = .32; h = wall_h
    wl, wr = wall(0), wall(1)
    def win(f, spots, doorat=None, dw=11, dh=19, dark=0):
        def g(a, b):
            if doorat is not None and doorat <= a < doorat + dw and b < dh:
                if a < doorat + 1 or a >= doorat + dw - 1 or b >= dh - 1: return frame[1 - 0]
                if barn: 
                    k = (a - doorat) / dw; q = b / dh
                    if abs(k - q) < .09 or abs(1 - k - q) < .09: return R['cream'][4 - dark]
                    return R['red'][2 - dark]
                if int(a - doorat) == dw - 3 and int(b) == dh // 2: return R['yellow'][3]
                return R['wood'][(2 if int(a) % 3 else 1)]
            for s in spots:
                if s <= a < s + 9 and 12 <= b < 22:
                    x, y = int(a - s), int(b - 12)
                    if x in (0, 8) or y in (0, 9): return frame[3 - dark]
                    if x == 4 or y == 5: return frame[2 - dark]
                    return R['blue'][4] if (x + y) % 7 in (0, 1) else R['blue'][3 - dark]
                if s - 1 <= a < s + 10 and 10 <= b < 12: return R['wood'][3 - dark]
            if b >= h - 2 or a < 1.5 or a > n * 18 - 2: return frame[2 - dark]
            return f(a, b)
        return g
    L = n * 18
    # techo trasero, paredes, hastial y techo frontal, en orden de pintor
    quad3(c, (-o, n / 2, h + roof_h), (n + 2 * o, 0, 0), (0, -n / 2 - o, -roof_h * (1 + o / (n / 2))), L, 22, shingle(roof, 1))
    quad3(c, (0, n, 0), (n, 0, 0), (0, 0, h), L, h, win(wl, [6, L - 16], L / 2 - 6 if door else None, 13 if not barn else 20, 20 if not barn else 24, 0))
    quad3(c, (n, n, 0), (0, -n, 0), (0, 0, h), L, h, win(wr, [8, L - 18], dark=1))
    def gable(a, b):
        t = 1 - abs(a / L - .5) * 2
        if b / roof_h > t: return None
        if b / roof_h > t - .12: return frame[1]
        if (a - L / 2) ** 2 + (b - roof_h * .38) ** 2 < 12: return R['blue'][2] if (a - L / 2) ** 2 + (b - roof_h * .38) ** 2 < 7 else frame[3]
        return wr(a, b + 7)
    quad3(c, (n, n, h), (0, -n, 0), (0, 0, roof_h), L, roof_h, gable)
    sl = roof_h * (1 + o / (n / 2)); 
    # canto del alero, bajo el borde
    quad3(c, (-o, n + o, h + roof_h - sl - 2), (n + 2 * o, 0, 0), (0, 0, 3), L, 3, lambda a, b: frame[1])
    quad3(c, (n + o, n + o, h + roof_h - sl - 2), (0, -n / 2 - o, sl), (0, 0, 3), L, 3, lambda a, b: frame[2])
    quad3(c, (n + o, -o, h + roof_h - sl - 2), (0, n / 2 + o, sl), (0, 0, 3), L, 3, lambda a, b: frame[2])
    quad3(c, (-o, n + o, h + roof_h - sl), (n + 2 * o, 0, 0), (0, -n / 2 - o, sl), L + 8, 30 if n > 3 else 24, shingle(roof, 0))
    if chimney:
        px, py, z = n * .3, n * .62, h + roof_h * .72
        box(c, px, py, z - 6, .42, .42, 17, lambda a, b: R['stone'][3 if int(b) % 4 else 1], lambda a, b: R['stone'][2 if int(b) % 4 else 1], lambda a, b: R['stone'][0])
    if sign:
        x = int(c.ax + (n * .5 - n) * 16) ; y = int(c.ay + (n * .5 + n) * 8 - 27) + 0
        y -= 2; c.rect(x - 8, y - 6, 17, 13, R['wood'][1]); c.rect(x - 7, y - 5, 15, 11, R['cream'][4]); sign(c, x, y)
    c.outline()
    c.ay += n * 8  # ancla en el centro de la huella
    foot(c, n)
    return c

def foot(c, n, ext=.35):
    """Sombra con la forma de la huella."""
    for y in range(c.h):
        for x in range(c.w):
            if c.a[y, x, 3] == 0:
                px, py = (x + .5 - c.ax) / 16, (y + .5 - c.ay) / 8
                a, b = (px + py) / 2, (py - px) / 2
                if -n / 2 <= a <= n / 2 + ext and -n / 2 <= b <= n / 2 + ext: c.a[y, x] = (25, 22, 50, 80)

def box(c, x, y, z, w, d, h, fl, fr, ft):
    quad3(c, (x, y + d, z), (w, 0, 0), (0, 0, h), w * 18, h, fl)
    quad3(c, (x + w, y + d, z), (0, -d, 0), (0, 0, h), d * 18, h, fr)
    quad3(c, (x, y, z + h), (w, 0, 0), (0, d, 0), w * 18, d * 18, ft)

def sg_bag(c, x, y): c.ball(x, y, 4, 4, R['leaf'], .1); c.rect(x, y - 5, 1, 3, R['wood'][2])
def sg_coin(c, x, y): c.ball(x, y, 4, 4, R['yellow'], .15)
def sg_map(c, x, y): c.rect(x - 4, y - 3, 9, 7, R['grass'][3]); c.line(x - 4, y + 2, x + 4, y - 2, R['blue'][2], 1); c.p(x, y - 2, R['red'][2])

def ruin():
    """La casa abandonada: tablas grises, techo con agujeros, ventanas tapadas y maleza."""
    rng = random.Random(4); holes = [(rng.uniform(4, 70), rng.uniform(3, 26), rng.uniform(2.5, 6)) for _ in range(9)]
    gray = [mix(a, b, .5) for a, b in zip(R['bark'], R['stone'])]; old = [mix(a, b, .55) for a, b in zip(R['roofr'], R['bark'])]
    def roof(d):
        base = shingle(old, d)
        def f(a, b):
            for x, y, q in holes:
                k = math.hypot((a - x) * .8, b - y)
                if k < q: return INK if int(a) % 5 else R['wood'][1]
                if k < q + 1.2: return R['wood'][2]
            return R['leaf'][2] if (int(a) * 13 + int(b) * 7) % 41 == 0 else base(a, b)
        return f
    def wall(d):
        base = planks(gray, d)
        return lambda a, b: INK if (int(a) // 5 * 7) % 11 == 3 and 16 < b < 27 else R['leaf'][2 - d] if b < 5 + (int(a) * 7 % 5) and int(a) % 3 else base(a, b)
    c = house(4, 31, 28, wall, roof, R['bark'], chimney=False)
    # tablas clavadas y maleza al pie
    x, y = int(c.ax - 32), int(c.ay - 5)
    for dx, dy in ((-18, -8), (14, 8)): c.line(x + dx, y + dy - 16, x + dx + 13, y + dy - 7, R['wood'][3], 2); c.line(x + dx, y + dy - 6, x + dx + 13, y + dy - 11, R['wood'][2], 2)
    for i in range(46):
        s = rng.choice((-1, 1)); k = rng.random(); px = c.ax + s * 64 * (1 - k); py = c.ay + 32 * k + rng.uniform(0, 3)
        for h in range(rng.randrange(3, 9)): c.p(px + (h > 4) * s, py - h, R['leaf'][2 if h < 3 else 3])
    return c

def grand():
    """La casa como la tenía don Francisco: blanca, teja roja y flores."""
    c = house(4, 38, 32, lambda d: plaster(R['white'], d, 8), R['roofr'], R['blue'])
    rng = random.Random(8)
    for i in range(30):
        s = -1 if i % 2 else 1; k = rng.random()
        if s < 0 and .38 < k < .64: continue
        px = c.ax + s * 62 * (1 - k); py = c.ay + 32 * k; c.rect(px - 1, py - 4, 4, 4, R['leaf'][1 + i % 3]); c.rect(px, py - 6, 2, 2, R[('red', 'yellow', 'pink')[i % 3]][3])
    return c

def buildings():
    W = R['wood']; cr = R['cream']
    out = {
        'farmhouse': house(4, 33, 30, lambda d: planks(R['cream'], d), R['roofr'], W),
        'farmhouse_ruin': ruin(), 'farmhouse_grand': grand(),
        'store': house(4, 33, 28, lambda d: plaster(cr, d), R['roofg'], W, sign=sg_bag),
        'market': house(4, 33, 28, lambda d: plaster(cr, d), R['roofr'], W, sign=sg_coin, chimney=False),
        'office': house(4, 34, 28, lambda d: plaster(R['stone'], d), R['roofb'], W, sign=sg_map),
        'cottage_r': house(3, 30, 24, lambda d: plaster(cr, d), R['roofr'], W),
        'cottage_b': house(3, 30, 24, lambda d: plaster(cr, d), R['roofb'], W),
        'cottage_g': house(3, 30, 24, lambda d: planks(W, d), R['roofg'], R['bark']),
        'barn': house(4, 34, 34, lambda d: planks(R['roofr'], d), R['roofb'], cr, chimney=False, barn=True),
    }
    out['b_granero'] = house(4, 36, 36, lambda d: planks(R['roofr'], d), R['stone'], cr, chimney=False, barn=True)
    out['b_establo'] = house(4, 28, 30, lambda d: planks(W, d), R['roofr'], R['bark'], chimney=False, barn=True)
    out['b_gallinero'] = house(3, 26, 20, lambda d: planks(R['straw'], d, 4), R['roofg'], W, chimney=False)
    out['b_silo'] = silo(); out['b_pozo'] = pump()
    out['b_taller'] = house(3, 28, 20, lambda d: plaster(R['stone'], d, 4), R['orange'], R['bark'], sign=lambda c, x, y: (c.line(x - 4, y + 3, x + 3, y - 3, R['steel'][1], 2), c.ball(x + 4, y - 3, 2, 2, R['steel'], 0)), chimney=False)
    m = mill(); m.ay -= 6; out['b_molino'] = m
    out['b_lecheria'] = house(3, 28, 22, lambda d: plaster(R['white'], d, 8), R['blue'], W, sign=lambda c, x, y: (c.rect(x - 2, y - 2, 5, 6, R['white'][3]), c.rect(x - 1, y - 4, 3, 2, R['blue'][2]), c.rect(x - 2, y + 1, 5, 1, R['blue'][3])))
    out['b_fabrica'] = house(4, 34, 24, lambda d: plaster(R['orange'], d, 8), R['bark'], R['white'], sign=lambda c, x, y: (c.ball(x, y + 1, 5, 3.4, R['straw'], .1), c.line(x - 2, y - 1, x - 1, y + 1, R['wood'][2]), c.line(x + 1, y - 1, x + 2, y + 1, R['wood'][2])))
    out['b_hilanderia'] = house(3, 28, 22, lambda d: planks(R['cream'], d), R['purple'], W, sign=lambda c, x, y: (c.ball(x, y, 4, 4, R['pink'], .1), c.line(x - 3, y - 1, x + 3, y + 1, R['pink'][1]), c.line(x - 2, y + 2, x + 2, y - 2, R['pink'][1])))
    out['b_aspersor'] = sprinkler(); out.update(glass(6))
    for n in (1, 2, 3, 4): out[f'obra_{n}'] = site(n)
    out.update(fences()); out['mill'] = mill(); out['forge'] = forge(out)
    for k, r in (('stall_r', 'red'), ('stall_b', 'blue'), ('stall_g', 'leaf'), ('stall_y', 'yellow')): out[k] = stall(R[r])
    out.update(furniture()); return out

def tube(c, cx, base, k, h, ramp, seam=9):
    """Cilindro vertical con aros."""
    for y in range(h):
        for x in range(-k, k):
            yy = base - y + math.sqrt(max(0, 1 - (x / k) ** 2)) * k * .45; l = int((.62 - x / k * .42) * 5) - (y % seam == 0)
            c.p(cx + x, yy, ramp[max(0, min(4, l))])
def silo():
    c = C(72, 106, 36, 84); tube(c, 36, 84, 22, 8, R['stone'], 4); tube(c, 36, 77, 20, 50, R['steel'])
    for i in range(16):
        k = 21 * math.sqrt(1 - (i / 16) ** 2)
        for x in range(int(-k), int(k) + 1):
            for q in range(3): c.p(36 + x, 28 - i + math.sqrt(max(0, 1 - (x / (k + .1)) ** 2)) * k * .42 + q, R['roofr'][max(0, min(4, int((.6 - x / k * .4) * 5) - (i % 5 == 0)))])
    c.rect(34, 8, 5, 5, R['steel'][3])
    for y in range(36, 88, 4): c.rect(24, y, 6, 1, R['steel'][0])
    c.rect(23, 34, 1, 56, R['steel'][0]); c.rect(30, 34, 1, 56, R['steel'][0]); c.rect(38, 80, 10, 12, W0(1)); c.rect(39, 81, 8, 11, W0(3))
    c.outline(); c.shadow(26, 13); return c
def pump():
    c = C(36, 50, 18, 40); S = R['steel']; tube(c, 18, 40, 12, 7, R['stone'], 4); c.ball(18, 33, 12, 5.4, R['stone'], .3)
    c.rect(15, 12, 6, 22, S[2]); c.rect(15, 12, 2, 22, S[4]); c.rect(20, 12, 1, 22, S[0]); c.rect(14, 9, 8, 4, R['red'][2]); c.rect(20, 18, 8, 3, S[2]); c.rect(26, 20, 2, 4, S[1]); c.rect(26, 25, 2, 6, R['water'][4]); c.line(15, 10, 6, 17, S[3], 2); c.rect(4, 16, 4, 3, R['red'][2])
    return c.outline().shadow(14, 6)
def sprinkler():
    c = C(26, 34, 13, 28); S = R['steel']; c.ball(13, 27, 6, 3, R['stone'], .2); c.rect(12, 10, 3, 17, S[2]); c.rect(12, 10, 1, 17, S[4]); c.rect(6, 8, 15, 2, S[3]); c.rect(12, 5, 3, 4, R['red'][2]); c.rect(5, 7, 2, 4, S[1]); c.rect(20, 7, 2, 4, S[1])
    return c.outline().shadow(8, 4)
def glass(n):
    """Invernadero por tramos de una casilla (atrás opaco, adelante translúcido) para que cada uno tape lo que debe."""
    H = 26; W = R['white']; out = {}
    def pane(alpha, frame, site=False, door=0):
        def f(a, b):
            if door and (b < 22 and (2 <= a if door == 1 else a < 16)): return None
            if b < 4: return R['stone'][2 if int(a) % 7 else 1]
            if int(a) in (0, 1, 17) or b >= H - 2 or door and b >= 22: return frame
            if site: return None
            q = R['water'][4] if (int(a) + int(b)) % 17 in (0, 1, 2) else R['water'][3]; return q[:3] + (alpha,)
        return f
    def seg(axis, fn): c = C(22, H + 14, 11, H + 6); quad3(c, (-.5 * (axis == 0), -.5 * (axis == 1), 0), (axis == 0, axis == 1, 0), (0, 0, H), 18, H, fn); return c
    def rib():
        c = C(n * 16 + 8, n * 8 + H + 24, 4, n * 8 + H + 18)
        for i in range(161): t = i / 160; x, y = c.ax + n * t * 16, c.ay - n * t * 8 - H - math.sin(t * math.pi) * 14; c.rect(x, y, 2, 1, W[4]); c.p(x, y + 1, W[1])
        return c
    for mark, site in (('', False), ('obra_', True)):
        frame = R['wood'][3] if site else W[3]
        for axis in (0, 1):
            out[f'{mark}vidrio_a{axis}'] = seg(axis, pane(120, frame, site)); out[f'{mark}vidrio_f{axis}'] = seg(axis, pane(70, frame, site))
        for d in (1, 2): out[f'{mark}vidrio_p{d}'] = seg(0, pane(70, frame, site, d))
    out['vidrio_arco'] = rib()
    w = C(n * 32 + 24, n * 16 + H + 40, n * 16 + 12, n * 8 + H + 30); top = w.ay - n * 8
    for y in range(n * 16):
        for x in range(w.w):
            u, v = (x + .5 - w.ax) / 16, (y + .5) / 8; p, q = (u + v) / 2, (v - u) / 2
            if 0 <= p < n and 0 <= q < n: w.p(x, top + y, R['soil'][2 if int(p * 3) % 2 else 3])
    im = w.image()
    def put(name, u, v):
        nonlocal im
        c = out[name]; l = Image.new('RGBA', im.size); l.paste(c.image(), (int(w.ax + (u - v) * 16) - c.ax, int(top + (u + v) * 8) - c.ay)); im = Image.alpha_composite(im, l)
    for i in range(n): put('vidrio_a0', i + .5, 0); put('vidrio_a1', 0, i + .5)
    for i in range(n): put({n // 2 - 1: 'vidrio_p1', n // 2: 'vidrio_p2'}.get(i, 'vidrio_f0'), i + .5, n); put('vidrio_f1', n, i + .5)
    for i in range(0, n + 1, 2): put('vidrio_arco', i, n)
    w.a = np.array(im); out['b_invernadero'] = w; return out
def site(n):
    """Obra: base de tierra, postes, travesaños y material apilado."""
    H = 14 + n * 6; c = C(n * 32 + 24, n * 16 + H + 26, n * 16 + 12, H + 12); W = R['wood']; dirt = R['dirt']
    side = lambda i: (lambda a, b: R['stone'][i]); wood = lambda i: (lambda a, b: W[i])
    box(c, .08, .08, 0, n - .16, n - .16, 3, side(3), side(1), lambda a, b: dirt[3 if (int(a) * 7 + int(b) * 5) % 11 else 2])
    e = n - .28
    box(c, .12, .12, 3, .16, .16, H, wood(3), wood(1), wood(4)); box(c, .2, .12, H, e - .1, .12, 3, wood(3), wood(1), wood(4)); box(c, .12, .2, H, .12, e - .1, 3, wood(3), wood(1), wood(4))
    box(c, e, .12, 3, .16, .16, H, wood(3), wood(1), wood(4)); box(c, .12, e, 3, .16, .16, H, wood(3), wood(1), wood(4))
    if n > 1: box(c, n * .35, n * .4, 3, .9, .5, 5, planks(W, 0, 4), wood(1), lambda a, b: W[4 if int(b) % 4 else 2]); box(c, n * .65, n * .7, 3, .4, .4, 6, side(3), side(1), side(4))
    box(c, e, e, 3, .16, .16, H, wood(3), wood(1), wood(4))
    c.outline(); c.ay += n * 8; foot(c, n, .1); return c
def fences():
    """Cercas sueltas: un dibujo por combinación de vecinos (bits: -y, +x, +y, -x) y dos puertas abiertas."""
    W = R['wood']; o = {}
    def rail(c, x0, y0, x1, y1, zs=(5, 10)):
        for z in zs:
            for i in range(17):
                u, v = x0 + (x1 - x0) * i / 16, y0 + (y1 - y0) * i / 16; x, y = 18 + (u - v) * 16, 26 + (u + v) * 8; c.p(x, y - z, W[4]); c.p(x, y - z + 1, W[3]); c.p(x, y - z + 2, W[1])
    def post(c, u, v, h=14, top=4): x, y = int(18 + (u - v) * 16), int(26 + (u + v) * 8); c.rect(x - 1, y - h, 3, h + 1, W[3]); c.rect(x + 1, y - h, 1, h + 1, W[1]); c.rect(x - 1, y - h - 1, 2, 1, W[top])
    D = ((0, -.5), (.5, 0), (0, .5), (-.5, 0))
    for m in range(16):
        c = C(36, 38, 18, 26)
        for i in (0, 3): 
            if m >> i & 1: rail(c, 0, 0, *D[i])
        post(c, 0, 0)
        for i in (1, 2):
            if m >> i & 1: rail(c, 0, 0, *D[i])
        if m in (0,): rail(c, -.2, 0, .2, 0)
        o[f'valla_{m}'] = c.outline()
    for name, (a, b, leaf) in {'puerta_x': ((-.44, 0), (.44, 0), (-.44, .5)), 'puerta_y': ((0, -.44), (0, .44), (.5, -.44))}.items():
        c = C(44, 46, 18, 32); c.ay = 26; post(c, *a, h=17); rail(c, *a, *leaf, (3, 7, 11)); post(c, *b, h=17); o[name] = c.outline()
    return o
def mill():
    c = C(92, 120, 46, 100); ramp = R['cream']
    for y in range(62):
        k = 25 - y * .16; cy = 100 - y
        for x in range(int(-k), int(k)):
            yy = cy + math.sqrt(max(0, 1 - (x / k) ** 2)) * k * .42
            l = .5 - x / k * .42; t = max(0, min(4, int(l * 5)))
            if y < 8: col = R['stone'][max(0, min(4, t))] if (x + (y // 3) * 4) % 7 and y % 3 else R['stone'][1]
            else: col = ramp[t] if (x * 5 + y * 11) % 41 else ramp[max(0, t - 1)]
            c.p(46 + x, yy, col)
    for i in range(22):
        k = 19 * (1 - i / 22) + 1
        for x in range(int(-k), int(k) + 1):
            for q in range(3):
                yy = 41 - i * 1.2 + math.sqrt(max(0, 1 - (x / (k + .1)) ** 2)) * k * .42 + q
                c.p(46 + x, yy - 2, R['roofb'][max(0, min(4, int((.55 - x / k * .4) * 5 - (i % 4 == 0))))])
    c.rect(36, 91, 11, 18, W0(1)); c.rect(37, 92, 9, 17, W0(2)); c.rect(40, 70, 7, 8, W0(3)); c.rect(41, 71, 5, 6, R['blue'][3])
    c.outline(); c.shadow(29, 14); return c
def W0(i): return R['wood'][i]

def blades(f):
    c = C(84, 84, 42, 42)
    for k in range(4):
        a = f * math.pi / 8 + k * math.pi / 2
        ux, uy = math.cos(a), math.sin(a); vx, vy = -uy, ux
        for d in range(4, 40):
            for s in range(0, 9):
                if d < 10 and s > 1: continue
                x, y = 42 + ux * d + vx * s, 42 + uy * d * 1 + vy * s
                col = R['wood'][1] if s < 2 else R['wood'][2] if d % 7 == 0 or s == 8 else R['cream'][4]
                c.p(x, y, col); c.p(x + .5, y + .5, col)
    c.ball(42, 42, 3.5, 3.5, R['wood']); return c.outline()

def forge(_):
    c = house(4, 33, 26, lambda d: plaster(R['stone'], d, 0), R['bark'], R['wood'], sign=lambda c, x, y: (c.rect(x - 4, y - 2, 9, 3, R['steel'][2]), c.rect(x - 1, y + 1, 3, 2, R['steel'][1]), c.rect(x - 3, y + 3, 7, 1, R['steel'][1])))
    return c

def stall(ramp):
    n = 2; c = C(88, 72, 44, 72 - 32 - 5); W = R['wood']
    for x, y in ((0.1, .1), (1.9, .1)): box(c, x - .06, y, 0, .12, .12, 32, lambda a, b: W[2], lambda a, b: W[1], lambda a, b: W[3])
    box(c, .15, 1.05, 0, 1.7, .6, 12, planks(W, 0, 6), planks(W, 1, 6), lambda a, b: W[4] if int(b) % 4 else W[3])
    r = random.Random(3)
    for i, k in enumerate(('red', 'orange', 'leaf', 'yellow', 'purple')):
        x = .35 + i * .33
        for q in range(4):
            px = c.ax + (x - 1.3) * 16 + r.uniform(-3, 3); py = c.ay + (x + 1.3) * 8 - 13 - q % 2 * 2
            c.ball(px, py, 2, 2, R[k], .15)
    for x, y in ((.1, 1.9), (1.9, 1.9)): box(c, x - .06, y - .1, 0, .12, .12, 26, lambda a, b: W[2], lambda a, b: W[1], lambda a, b: W[3])
    def cloth(d): return lambda a, b: (ramp if int(a / 6) % 2 else R['white'])[3 - d]
    quad3(c, (-.12, -.05, 36), (2.24, 0, 0), (0, 2.2, -10), 42, 30, cloth(0))
    quad3(c, (-.12, 2.15, 21), (2.24, 0, 0), (0, 0, 5), 42, 5, lambda a, b: None if b < 2 and int(a) % 6 in (0, 5) else cloth(1)(a, b))
    c.outline(); c.ay += 16; foot(c, 2, .1); return c

def furniture():
    W = R['wood']; out = {}
    c = C(36, 44, 18, 34)
    for y in range(11):
        for x in range(-11, 11):
            yy = 34 - y + math.sqrt(max(0, 1 - (x / 11) ** 2)) * 5; t = max(0, min(4, int((.55 - x / 11 * .4) * 5)))
            c.p(18 + x, yy, R['stone'][t] if (x + (y // 4) * 3) % 6 and y % 4 else R['stone'][1])
    c.ball(18, 23, 11, 5, R['stone'], .3); c.ball(18, 23.5, 8, 3.4, R['water'], -.2)
    c.rect(7, 6, 2, 20, W[2]); c.rect(27, 6, 2, 20, W[1]); c.rect(8, 11, 20, 2, W[3]); c.rect(17, 12, 1, 8, R['straw'][3]); c.rect(15, 18, 6, 4, W[3]); c.rect(15, 19, 6, 1, R['steel'][2])
    for i in range(8): c.rect(18 - 6 - i, 1 + i, 12 + i * 2, 1, R['roofr'][3 if i % 3 else 1])
    out['well'] = c.outline().shadow(14, 6)
    # fuente 2x2
    c = C(64, 58, 32, 40)
    for y in range(8):
        for x in range(-27, 27):
            yy = 41 - y + math.sqrt(max(0, 1 - (x / 27) ** 2)) * 11; t = max(0, min(4, int((.6 - x / 27 * .4) * 5)))
            c.p(32 + x, yy, R['stone'][t] if (x + (y // 4) * 4) % 9 else R['stone'][1])
    c.ball(32, 33, 27, 12, R['stone'], .35); c.ball(32, 33.5, 23, 9.5, R['water'], -.12)
    c.rect(29, 14, 6, 20, R['stone'][3]); c.rect(33, 14, 2, 20, R['stone'][1]); c.ball(32, 15, 10, 4.5, R['stone'], .2); c.ball(32, 14.5, 7, 2.8, R['water'], .1); c.rect(31, 6, 2, 8, R['water'][4])
    for x, y in ((-5, 9), (5, 9), (-9, 17), (9, 17), (-10, 23), (10, 23), (-3, 6), (3, 6)): c.rect(32 + x, y, 1, 4, R['water'][4])
    out['fountain'] = c.outline().shadow(31, 14)
    c = C(20, 46, 10, 41); c.rect(9, 12, 3, 30, R['steel'][1]); c.rect(9, 12, 1, 30, R['steel'][2]); c.rect(7, 39, 7, 3, R['steel'][0]); c.rect(6, 4, 9, 9, R['steel'][1]); c.rect(7, 5, 7, 7, R['yellow'][4]); c.rect(9, 6, 2, 5, R['white'][4]); c.rect(5, 3, 11, 2, R['steel'][2]); c.rect(9, 1, 3, 2, R['steel'][2])
    out['lamp'] = c.outline().shadow(6, 3)
    for name, ramp in (('sign_sale', R['cream']), ('sign_owned', R['leaf'])):
        c = C(30, 34, 15, 29); c.rect(14, 14, 3, 16, W[2]); c.rect(16, 14, 1, 16, W[1]); c.rect(3, 4, 24, 13, W[1]); c.rect(4, 5, 22, 11, ramp[3])
        if name == 'sign_sale': c.ball(15, 10.5, 4, 4, R['yellow'], .1); c.rect(14, 8, 2, 5, R['yellow'][0]); c.rect(5, 6, 4, 1, ramp[1]); c.rect(21, 6, 4, 1, ramp[1])
        else: c.poly([(15, 6), (9, 11), (21, 11)], R['cream'][4]); c.rect(11, 11, 9, 4, R['cream'][4]); c.rect(14, 12, 3, 3, W[2])
        out[name] = c.outline().shadow(7, 3)
    for name, ramp in (('post', R['wood']), ('post_sale', R['stone'])):
        c = C(10, 18, 5, 14); c.rect(3, 3, 4, 12, ramp[3]); c.rect(5, 3, 2, 12, ramp[1]); c.rect(3, 2, 4, 2, ramp[4])
        if name == 'post': c.rect(3, 6, 4, 2, R['red'][3])
        out[name] = c.outline().shadow(5, 2.4)
    # cercas: tramo a lo largo de x y de y (una casilla)
    for name in ('fence_x', 'fence_y'):
        c = C(36, 34, 18, 24)
        def g(t): return (18 + (t - .5) * 16, 24 + (t - .5) * 8)
        for z in (5, 10):
            for i in range(17): 
                x, y = g(i / 16); c.p(x, y - z, W[4]); c.p(x, y - z + 1, W[3]); c.p(x, y - z + 2, W[1])
        for t in (.12, .88): x, y = g(t); c.rect(x - 1, y - 13, 3, 14, W[3]); c.rect(x + 1, y - 13, 1, 14, W[1]); c.p(x, y - 14, W[4])
        c.outline()
        if name == 'fence_y': c.flip()
        out[name] = c
    c = C(26, 28, 13, 20)
    c.ax, c.ay = 13, 12; box(c, 0, 0, 0, .95, .95, 13, planks(W, 0, 4), planks(W, 1, 4), lambda a, b: W[4] if int(a) % 4 else W[2]); c.ay = 20
    out['crate'] = c.outline().shadow(12, 6)
    c = C(22, 28, 11, 22)
    for y in range(16):
        k = 7 + (1 if 3 < y < 12 else 0)
        for x in range(-k, k):
            yy = 22 - y + math.sqrt(max(0, 1 - (x / k) ** 2)) * 3; c.p(11 + x, yy, R['steel'][2] if y in (3, 12) else W[max(0, min(4, int((.6 - x / k * .4) * 5) - (x % 4 == 0)))])
    c.ball(11, 7, 7, 3, W, .2); out['barrel'] = c.outline().shadow(9, 4.5)
    c = C(36, 34, 18, 25); c.ball(18, 18, 14, 10, R['straw'], .02, random.Random(2), .1); c.rect(9, 9, 1, 18, R['straw'][0]); c.rect(25, 10, 1, 17, R['straw'][0]); out['hay'] = c.outline(R['straw'][0]).shadow(16, 7)
    c = C(40, 30, 20, 20); c.ax, c.ay = 15, 14
    box(c, 0, 0, 5, 1.2, .5, 2, lambda a, b: W[3], lambda a, b: W[2], lambda a, b: W[4] if int(b) % 4 else W[2]); 
    for x, y in ((0, .45), (1.1, .45), (1.1, .05)): box(c, x, y, 0, .1, .1, 5, lambda a, b: W[1], lambda a, b: W[1], lambda a, b: W[1])
    c.ax, c.ay = 20, 21; out['bench'] = c.outline()
    c = C(28, 44, 14, 38); c.rect(13, 14, 2, 25, W[2]); c.rect(4, 18, 20, 2, W[3]); c.rect(8, 17, 12, 13, R['blue'][2]); c.rect(8, 17, 4, 13, R['blue'][3]); c.rect(3, 17, 5, 4, R['red'][2]); c.rect(20, 17, 5, 4, R['red'][1]); c.ball(14, 11, 5, 5, R['cream'], .1); c.p(12, 11, INK); c.p(15, 11, INK); c.rect(6, 7, 17, 2, R['straw'][2]); c.rect(10, 2, 9, 5, R['straw'][3]); c.rect(10, 6, 9, 1, R['red'][2])
    out['b_espantapajaros'] = c.outline().shadow(6, 3)
    # atril con el diario abierto
    c = C(30, 34, 15, 29); c.rect(13, 14, 4, 15, W[2]); c.rect(13, 14, 1, 15, W[3]); c.rect(9, 27, 12, 2, W[1]); c.rect(4, 13, 22, 3, W[3]); c.rect(4, 15, 22, 1, W[1])
    c.rect(4, 5, 22, 9, R['red'][2]); c.rect(5, 4, 10, 9, R['cream'][4]); c.rect(15, 4, 10, 9, R['cream'][3]); c.rect(14, 4, 2, 9, R['cream'][1])
    for y in (6, 8, 10): c.rect(7, y, 6, 1, R['bark'][2]); c.rect(17, y, 6, 1, R['bark'][2])
    c.rect(21, 3, 2, 7, R['yellow'][3]); out['diary'] = c.outline().shadow(7, 3)
    return out
