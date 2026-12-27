"""Tractor e implementos: cajas y ruedas en 3D giradas a cada dirección y pasadas a píxeles."""
import math
from pixel import *

DIRS = {'s': (1, 1), 'se': (1, 0), 'e': (1, -1), 'ne': (0, -1), 'n': (-1, -1)}
PX = 16.0  # píxeles de alto por casilla

class M:
    """Puntos de superficie (x adelante, y a la derecha, z arriba, en casillas) con normal y rampa."""
    def __init__(s): s.q = []
    def box(s, x, y, z, l, w, h, ramp, step=.03):
        """Centrada en x, y; z es la base."""
        n = lambda d: max(2, int(d / step) + 1)
        g = lambda a, d, k: [a - d / 2 + d * i / (k - 1) for i in range(k)]
        X, Y, Z = g(x, l, n(l)), g(y, w, n(w)), g(z + h / 2, h, n(h))
        for a in X:
            for b in Y: s.q.append((a, b, z + h, 0, 0, 1, ramp))
            for c in Z: s.q += [(a, y - w / 2, c, 0, -1, 0, ramp), (a, y + w / 2, c, 0, 1, 0, ramp)]
        for b in Y:
            for c in Z: s.q += [(x - l / 2, b, c, -1, 0, 0, ramp), (x + l / 2, b, c, 1, 0, 0, ramp)]
    def wheel(s, x, y, r, w, hub, spin=0):
        n = int(r * 150)
        for i in range(n):
            a = i * 2 * math.pi / n; ca, sa = math.cos(a), math.sin(a); lug = int((a + spin) / (math.pi / 5)) % 2
            for k in range(int(w / .03) + 1): s.q.append((x + ca * r, y - w / 2 + k * .03, r + sa * r, ca, 0, sa, TIRE[lug]))
            k = 0.
            while k < r:
                col = hub if k < r * .5 else TIRE[0]
                for q in (-1, 1): s.q.append((x + ca * k, y + q * w / 2, r + sa * k, 0, q, 0, col))
                k += .03
    def tube(s, x, y, z, l, r, ramp, axis='x'):
        n = int(r * 140)
        for i in range(n):
            a = i * 2 * math.pi / n; ca, sa = math.cos(a), math.sin(a)
            for k in range(int(l / .03) + 1):
                d = -l / 2 + k * .03
                s.q.append((x + d, y + ca * r, z + sa * r, 0, ca, sa, ramp) if axis == 'x' else (x + ca * r, y + d, z + sa * r, ca, 0, sa, ramp))
        k = 0.
        while k < r:
            for i in range(n):
                a = i * 2 * math.pi / n; ca, sa = math.cos(a) * k, math.sin(a) * k
                for e in (-1, 1): s.q.append((x + e * l / 2, y + ca, z + sa, e, 0, 0, ramp) if axis == 'x' else (x + ca, y + e * l / 2, z + sa, 0, e, 0, ramp))
            k += .03
    def draw(s, d, w=72, h=72, shadow=(20, 9)):
        dx, dy = DIRS[d]; n = math.hypot(dx, dy); dx, dy = dx / n, dy / n
        c = C(w, h, w // 2, h - 22); zb = {}
        for x, y, z, nx, ny, nz, ramp in s.q:
            u, v = x * dx - y * dy, x * dy + y * dx; nu, nv = nx * dx - ny * dy, nx * dy + ny * dx
            sx, sy = c.ax + (u - v) * 16, c.ay + (u + v) * 8 - z * PX; depth = u + v + z * 1.0
            key = (int(math.floor(sx)), int(math.floor(sy)))
            if depth <= zb.get(key, -99): continue
            zb[key] = depth
            # Luz desde arriba a la izquierda de la pantalla.
            l = .5 + .42 * nz + .3 * (nv - nu) * .7 - .06 * (nu + nv)
            c.p(*key, ramp[max(0, min(len(ramp) - 1, int(l * len(ramp))))])
        c.outline(); return c.shadow(*shadow)

DARK = [rgb(h) for h in ('1c1722', '2b2431', '3b3342', '51485a', '6d6377')]
TIRE = (DARK, [rgb(h) for h in ('120e18', '1c1722', '2b2431', '3b3342', '51485a')])

def tractor(driver, spin):
    m = M(); r = R['red']; y = R['yellow']; S = R['steel']
    m.box(.3, 0, .42, 1.0, .46, .5, r); m.box(.82, 0, .45, .06, .4, .4, S); m.box(-.42, 0, .4, .6, .62, .4, r)
    m.box(.3, 0, .92, .9, .1, .03, R['white']); m.box(.45, .16, .92, .08, .08, .55, DARK)
    for s in (-1, 1): m.box(-.42, s * .47, .98, .75, .24, .06, r); m.wheel(-.42, s * .47, .5, .24, y, spin); m.wheel(.55, s * .4, .3, .18, y, spin)
    if driver:
        m.box(-.4, 0, .82, .28, .34, .42, R['blue']); m.box(-.4, 0, 1.1, .3, .4, .22, R['red']); m.box(-.38, 0, 1.36, .28, .28, .26, R['skin'])
        m.box(-.38, 0, 1.6, .56, .56, .05, R['straw']); m.box(-.38, 0, 1.64, .3, .3, .16, R['straw'])
        for s in (-1, 1): m.box(-.2, s * .17, 1.12, .34, .08, .08, R['red'])
    else: m.box(-.42, 0, .8, .32, .36, .08, DARK); m.box(-.58, 0, .82, .06, .36, .3, DARK)
    m.box(-.05, 0, .92, .05, .3, .28, S)
    return m

def rider(ramp, mane, f):
    """Jugador a caballo. f: 0 quieto, 1 y 2 galope."""
    m = M(); r = ramp; dz = .06 if f == 1 else 0; st = (0, .2, -.2)[f]
    for x, y, q in ((.42, .16, 1), (.42, -.16, -1), (-.42, .16, -1), (-.42, -.16, 1)): m.box(x + st * q, y, .0, .13, .13, .1, DARK); m.box(x + st * q * .6, y, .08, .14, .14, .72, r)
    m.tube(0, 0, .95 + dz, 1.1, .3, r); m.box(.56, 0, 1.1 + dz, .3, .22, .5, r); m.box(.7, 0, 1.45 + dz, .28, .2, .32, r); m.box(.94, 0, 1.42 + dz, .34, .2, .22, r)
    m.box(.52, 0, 1.3 + dz, .1, .1, .52, mane); m.box(-.62, 0, .5 + dz, .1, .12, .6, mane); m.box(-.02, 0, 1.2 + dz, .5, .5, .1, R['wood'])
    m.box(-.05, 0, 1.28 + dz, .28, .34, .4, R['blue']); m.box(-.05, 0, 1.55 + dz, .3, .4, .26, R['red']); m.box(-.03, 0, 1.84 + dz, .28, .28, .26, R['skin']); m.box(-.03, 0, 2.1 + dz, .56, .56, .05, R['straw']); m.box(-.03, 0, 2.14 + dz, .3, .3, .16, R['straw'])
    for s in (-1, 1): m.box(.02, s * .3, .78 + dz, .16, .12, .5, R['blue']); m.box(.06, s * .3, .7 + dz, .22, .13, .12, R['bark']); m.box(.16, s * .18, 1.6 + dz, .36, .08, .08, R['red'])
    return m
def hitch(m): m.box(.62, 0, .3, .7, .07, .07, R['steel'])
def arado():
    m = M(); hitch(m); S = R['steel']; m.box(0, 0, .42, .16, 1.5, .1, R['blue']); m.box(-.25, 0, .42, .1, 1.2, .08, R['blue'])
    for i in range(-2, 3): m.box(-.1 - (i % 2) * .15, i * .32, .02, .3, .07, .42, S)
    return m
def sembradora():
    m = M(); hitch(m); m.box(0, 0, .5, .42, 1.5, .4, R['leaf']); m.box(0, 0, .9, .34, 1.4, .03, R['straw'])
    for s in (-1, 1): m.wheel(0, s * .85, .3, .14, R['yellow'])
    for i in range(-2, 3): m.box(-.2, i * .3, .02, .08, .08, .5, R['steel'])
    return m
def pipa():
    m = M(); hitch(m); m.tube(0, 0, .68, 1.0, .4, R['blue']); m.box(0, 0, 1.06, .2, .2, .1, R['steel']); m.box(-.62, 0, .3, .08, 1.5, .08, R['steel'])
    for s in (-1, 1): m.wheel(.05, s * .5, .32, .18, R['white'])
    return m
def cultivadora():
    m = M(); hitch(m); m.box(0, 0, .4, .12, 1.6, .1, R['orange'])
    for i in range(-3, 4): m.box(-.12, i * .24, .02, .07, .05, .4, R['steel']); m.box(-.05, i * .24, .02, .16, .1, .05, R['steel'])
    return m
def fertilizadora():
    m = M(); hitch(m); 
    for k in range(4): m.box(0, 0, .4 + k * .13, .4 + k * .13, .5 + k * .16, .13, R['yellow'])
    m.box(0, 0, .92, .7, .9, .03, R['cream']); m.box(-.3, 0, .28, .3, .3, .06, R['steel'])
    for s in (-1, 1): m.wheel(0, s * .5, .28, .16, R['white'])
    return m
def cosechadora():
    m = M(); hitch(m); m.box(0, .1, .45, .8, .9, .6, R['orange']); m.box(.1, .1, 1.05, .4, .6, .1, R['straw']); m.tube(-.1, 0, .32, 1.6, .26, R['yellow'], 'y')
    m.box(-.3, .4, 1.05, .1, .1, .35, R['steel']); m.box(-.5, .4, 1.36, .5, .1, .1, R['steel'])
    for s in (-1, 1): m.wheel(.2, s * .62, .34, .16, R['white'])
    return m
def remolque():
    m = M(); hitch(m); W = R['wood']; m.box(-.05, 0, .42, 1.15, .95, .08, W); m.box(-.05, 0, .5, 1.0, .8, .2, R['straw'])
    for s in (-1, 1): m.box(-.05, s * .46, .5, 1.15, .06, .36, W); m.wheel(-.05, s * .56, .32, .16, R['yellow'])
    m.box(-.6, 0, .5, .06, .95, .36, W); m.box(.5, 0, .5, .06, .95, .36, W)
    return m

IMPL = {f.__name__: f for f in (arado, sembradora, pipa, cultivadora, fertilizadora, cosechadora, remolque)}

def sprites():
    o = {}
    for d in DIRS:
        for k, a in (('0', (True, 0)), ('1', (True, math.pi / 10)), ('p', (False, 0))): o[f'tractor_{d}_{k}'] = tractor(*a).draw(d)
        for k, f in IMPL.items(): o[f'{k}_{d}'] = f().draw(d, shadow=(15, 7))
    for i, (a, b) in enumerate((('stone', R['white']), ('wood', DARK), ('straw', R['cream']))):
        for d in DIRS:
            for f in range(3): o[f'monta_{i}_{d}_{f}'] = rider(R[a], b, f).draw(d, shadow=(15, 7))
    return o

def icons_():
    """Iconos de 16x16: el mismo modelo reducido."""
    o = {}
    for k, f in list(IMPL.items()) + [('tractor', lambda: tractor(False, 0))]:
        m = f(); c = C(20, 20, 10, 14); q = .62 if k == 'tractor' else .58; zb = {}
        for x, y, z, nx, ny, nz, ramp in m.q:
            if k != 'tractor' and x > .75: continue
            u, v = x, y; sx, sy = 10 + (u - v) * 10 * q, 14 + (u + v) * 5 * q - z * 11 * q; key = (int(sx), int(sy)); d = u + v + z
            if d <= zb.get(key, -99): continue
            zb[key] = d; l = .5 + .42 * nz + .21 * (ny - nx); c.p(*key, ramp[max(0, min(4, int(l * 5)))])
        ys, xs = np.nonzero(c.a[:, :, 3]); e = C(16, 16, 8, 8); ox, oy = 8 - (xs.min() + xs.max() + 1) // 2, 8 - (ys.min() + ys.max() + 1) // 2
        for j, i in zip(ys, xs): e.p(i + ox, j + oy, tuple(int(t) for t in c.a[j, i]))
        o['icon_' + k] = e.outline()
    c = C(16, 16); c.rect(3, 4, 10, 11, R['red'][2]); c.rect(3, 4, 3, 11, R['red'][3]); c.rect(4, 1, 5, 2, R['red'][1]); c.rect(10, 1, 3, 3, R['steel'][2]); c.line(5, 7, 11, 13, R['yellow'][3]); c.line(11, 7, 5, 13, R['yellow'][3]); o['icon_diesel'] = c.outline()
    c = C(16, 16); S = R['steel']; c.line(4, 13, 11, 6, S[3], 2); c.line(5, 14, 12, 7, S[1], 1); c.ball(12, 4.5, 3.6, 3.6, S, .1); c.poly([(12, 0), (16, 0), (16, 4), (13, 5)], (0, 0, 0, 0)); c.ball(3.5, 13, 2.6, 2.6, S, 0); o['icon_llave'] = c.outline()
    c = C(16, 16); c.ball(8, 8, 6.5, 6.5, R['steel'], .05); c.ball(8, 8, 4.4, 4.4, DARK, 0); c.rect(7, 2, 2, 12, S[3]); c.rect(2, 7, 12, 2, S[3]); c.ball(8, 8, 2, 2, R['red'], .1); o['icon_volante'] = c.outline()
    c = C(16, 16); c.poly([(8, 15), (2, 8), (6, 8), (6, 1), (10, 1), (10, 8), (14, 8)], R['orange'][3]); o['icon_bajar'] = c.outline()
    return o
if __name__ == '__main__':
    s = sprites(); s.update(icons_()); im = Image.new('RGBA', (72 * 10, 72 * 6), (108, 171, 70, 255)); 
    for i, (n, c) in enumerate(sorted(s.items())): q = c.image(); im.paste(q, (i % 10 * 72, i // 10 * 72), q)
    im.resize((1440, 864), Image.NEAREST).save(__import__('sys').argv[1])
