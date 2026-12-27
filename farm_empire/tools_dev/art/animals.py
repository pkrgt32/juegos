"""Animales de corral de perfil (miran a la derecha), corral y sus objetos."""
from pixel import *
from icons import handle

DARK = [rgb(h) for h in ('1c1722', '2b2431', '3b3342', '51485a', '6d6377')]
COATS = {'gallina': ('white', 'autumn', 'yellow'), 'oveja': ('white', 'bark', 'straw'), 'cerdo': ('pink', 'bark', 'orange'), 'vaca': ('white', 'wood', 'yellow')}

def legs(c, xs, top, bottom, ramp, frame, w=2, foot=None):
    """Patas: en los pasos se alternan de dos en dos."""
    for i, x in enumerate(xs):
        lift = 2 if frame and (i + frame) % 2 else 0; dx = (1 if (i + frame) % 2 else -1) if frame else 0
        c.rect(x + dx, top, w, bottom - top - lift, ramp[1 if i % 2 else 2]); c.rect(x + dx, bottom - lift - 1, w, 1, foot or INK)

def gallina(r, male, f):
    c = C(24, 24, 12, 21); o = R['orange']
    for i, x in enumerate((10, 13)):
        up = 2 if f and (i + f) % 2 else 0; c.rect(x, 17, 1, 4 - up, o[2]); c.rect(x, 20 - up, 2, 1, o[2])
    if male:
        for k, q in enumerate((R['leaf'][1], R['leaf'][0], R['blue'][1])): c.line(6, 13, 2 + k, 5 + k * 2, q, 2)
    else: c.poly([(4, 8), (9, 12), (7, 16)], r[2])
    c.ball(11, 14, 6, 4.6, r, .08); c.ball(10, 14, 3.4, 2.4, r, -.12); y = 6 if male else 7
    c.poly([(12, 13), (17, 14), (17, y), (14, y)], r[3]); c.ball(16, y + 1.5, 3, 2.8, r, .15)
    c.rect(19, y + 1, 2, 2, o[3]); c.p(17, y + 1, INK); red = R['red'][3]
    c.rect(14, y - 3, 4, 2, red); c.p(13, y - 2, red); c.p(18, y - 2, red); c.rect(18, y + 3, 1, 2, red)
    if male: c.rect(14, y - 4, 1, 1, red); c.rect(16, y - 4, 1, 1, red)
    return c.outline().shadow(7, 3)

def oveja(r, male, f):
    c = C(34, 28, 16, 25); legs(c, (9, 12, 19, 22), 18, 25, DARK, f)
    for x, y, a in ((9, 13, 5), (14, 11, 6), (20, 12, 6), (12, 16, 6), (19, 16, 6), (23, 14, 4)): c.ball(x, y, a, a - .8, r, .14)
    for x, y in ((9, 12), (14, 9), (19, 13), (13, 16), (22, 16)): c.p(x, y, r[1]); c.p(x + 1, y + 1, r[1])
    c.ball(27, 12, 3.6, 4, DARK, .12); c.ball(25, 8.5, 3.4, 2.4, r, .2); c.p(28, 11, R['white'][4]); c.rect(23, 11, 2, 2, DARK[3])
    if male: c.ball(24.5, 11.5, 3, 3, R['sand'], .0); c.ball(24.5, 11.5, 1.2, 1.2, DARK, 0)
    return c.outline().shadow(11, 4)

def cerdo(r, male, f):
    c = C(34, 24, 16, 21); legs(c, (8, 11, 19, 22), 15, 21, r, f)
    c.ball(15, 12, 10, 6, r, .08); c.ball(25, 11, 4.8, 4.6, r, .12); c.rect(28, 11, 3, 4, r[1]); c.p(30, 12, INK); c.p(30, 14, INK)
    c.poly([(21, 4), (25, 6), (22, 9)], r[1]); c.p(26, 9, INK); c.line(5, 10, 3, 8, r[2], 1); c.p(3, 7, r[1]); c.p(4, 7, r[1])
    if male: c.p(28, 15, R['white'][4]); c.p(28, 14, R['white'][4]); c.rect(11, 5, 8, 1, r[0])
    return c.outline().shadow(12, 4)

def vaca(r, male, f, spots):
    c = C(48, 36, 22, 32); legs(c, (9, 13, 27, 31), 22, 32, r, f, 3)
    c.ball(21, 16, 14.5, 8, r, .1); c.rect(9, 9, 22, 4, r[3]); c.ball(37, 11, 5, 5, r, .1); c.poly([(28, 9), (36, 7), (36, 16), (30, 18)], r[3])
    c.ball(41, 13.5, 3.4, 3, R['pink'], .1); c.p(42, 13, INK); c.p(38, 10, INK); c.rect(31, 7, 3, 2, r[1])
    if spots:
        for x, y, a, b in ((13, 13, 4.5, 3.4), (23, 17, 4, 3), (29, 11, 3, 2.6)): c.ball(x, y, a, b, DARK, .1)
        c.ball(36, 8, 3, 2.4, DARK, .1); c.p(38, 10, INK)
    c.line(7, 11, 5, 20, r[1], 1); c.rect(4, 20, 2, 3, DARK[1]); h = R['cream']
    c.line(35, 6, 34, 3 if male else 4, h[3], 2); c.line(39, 6, 41, 3 if male else 4, h[3], 2)
    if male: c.p(42, 16, R['yellow'][3]); c.p(41, 16, R['yellow'][3]); c.ball(29, 11, 5, 5, r if not spots else DARK, 0)
    else: c.ball(24, 24, 3.4, 2.4, R['pink'], .1)
    return c.outline().shadow(15, 5)

def sprites():
    o = {}
    for k, coats in COATS.items():
        for i, ramp in enumerate(coats):
            for s in 'hm':
                for f in range(3):
                    a = (R[ramp], s == 'm', f); o[f'{k}_{s}_{i}_{f}'] = {'gallina': gallina, 'oveja': oveja, 'cerdo': cerdo}[k](*a) if k != 'vaca' else vaca(*a, i == 0)
    W = R['wood']
    # esquina de cerca: medio tramo hacia ±x y medio hacia ±y desde el centro de la casilla
    for n, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        c = C(36, 38, 18, 26)
        for dx, dy in sorted(((sx, 0), (0, sy)), key=lambda d: d[0] + d[1]):
            for z in (5, 10):
                for i in range(9):
                    u, v = dx * i / 16, dy * i / 16; x, y = 18 + (u - v) * 16, 26 + (u + v) * 8; c.p(x, y - z, W[4]); c.p(x, y - z + 1, W[3]); c.p(x, y - z + 2, W[1])
        c.rect(17, 12, 3, 15, W[3]); c.rect(19, 12, 1, 15, W[1]); c.p(17, 11, W[4]); c.p(18, 11, W[4]); o[f'fence_c{n}'] = c.outline()
    for kind in ('comedero', 'bebedero'):
        for full in (0, 1):
            c = C(32, 24, 16, 17); fill = (R['straw'] if kind == 'comedero' else R['water']) if full else R['bark'][:3]
            c.ball(16, 16, 12, 5, W, -.1); c.rect(4, 11, 24, 5, W[2]); c.rect(4, 11, 3, 5, W[3]); c.rect(25, 11, 3, 5, W[1]); c.ball(16, 11, 12, 4.6, W, .25); c.ball(16, 11, 10, 3.4, fill, .1)
            if full and kind == 'comedero': [c.line(x, 11, x + d, 6, R['straw'][4], 1) for x, d in ((10, -2), (14, 1), (18, -1), (22, 2))]
            if full and kind == 'bebedero': c.rect(11, 10, 5, 1, R['water'][4])
            o[f'{kind}_{full}'] = c.outline().shadow(13, 6)
    return o

def icons_():
    o = {}
    def new(n): o['icon_' + n] = C(16, 16); return o['icon_' + n]
    c = new('huevo'); c.ball(8, 9, 4.6, 5.8, R['cream'], .15)
    c = new('leche'); c.rect(4, 5, 8, 10, R['white'][3]); c.rect(4, 5, 2, 10, R['white'][4]); c.rect(10, 5, 2, 10, R['white'][1]); c.rect(6, 1, 4, 4, R['white'][3]); c.rect(5, 1, 6, 2, R['blue'][2]); c.rect(4, 9, 8, 3, R['blue'][3])
    c = new('lana'); [c.ball(x, y, 3.8, 3.6, R['white'], .15) for x, y in ((5, 7), (10, 6), (8, 10), (12, 10), (4, 11))]
    c = new('pienso'); c.poly([(3, 5), (13, 5), (14, 15), (2, 15)], R['sand'][2]); c.rect(3, 5, 3, 9, R['sand'][3]); c.rect(4, 2, 8, 3, R['sand'][1]); c.rect(4, 4, 8, 1, R['red'][2]); c.ball(8, 10, 2.6, 2.6, R['straw'], .1)
    c = new('medicina'); c.rect(5, 4, 6, 11, R['white'][3]); c.rect(5, 4, 2, 11, R['white'][4]); c.rect(6, 1, 4, 3, R['purple'][2]); c.rect(7, 7, 2, 6, R['red'][3]); c.rect(5, 9, 6, 2, R['red'][3])
    c = new('kit_corral'); W = R['wood']
    for y in (6, 10): c.rect(1, y, 14, 2, W[3]); c.rect(1, y + 1, 14, 1, W[1])
    for x in (2, 7, 12): c.rect(x, 3, 2, 11, W[4]); c.rect(x + 1, 3, 1, 11, W[2])
    c = new('camino'); c.poly([(6, 1), (10, 1), (14, 15), (2, 15)], R['dirt'][3]); [c.rect(x, y, 2, 1, R['dirt'][4]) for x, y in ((7, 3), (6, 7), (9, 9), (5, 12), (10, 13))]; [c.rect(x, y, 2, 1, R['dirt'][1]) for x, y in ((8, 5), (8, 12))]
    c = new('corazon'); c.ball(5, 6, 3.6, 3.6, R['red'], .2); c.ball(11, 6, 3.6, 3.6, R['red'], .1); c.poly([(1, 7), (15, 7), (8, 15)], R['red'][3])
    for x in o.values(): x.outline()
    return o
