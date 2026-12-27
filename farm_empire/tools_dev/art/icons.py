"""Iconos 16x16 de herramientas, objetos e interfaz."""
import math
from pixel import *

def handle(c, x0=3, y0=13, x1=11, y1=4):
    W = R['wood']
    n = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(n + 1):
        x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n); c.p(x, y, W[3]); c.p(x + 1, y, W[2])
def fruit(c, k):
    L = R['leaf']
    if k == 'trigo':
        for q, h in ((4, 1), (8, 0), (11, 2)):
            c.line(8, 14, q, 5 + h, R['straw'][1]); 
            for i in range(3): c.rect(q - 1, 2 + h + i * 2, 2, 2, R['straw'][3]); c.p(q + 1, 3 + h + i * 2, R['straw'][4]); c.p(q - 2, 3 + h + i * 2, R['straw'][2])
        c.rect(6, 10, 5, 1, R['red'][2])
    elif k == 'arroz':
        c.ball(8, 10, 6, 4.4, R['bark'], .1); c.ball(8, 7, 5.4, 3.2, R['white'], .2)
        for x, y in ((5, 6), (8, 5), (10, 7), (7, 8)): c.p(x, y, R['white'][1])
    elif k == 'maiz':
        c.ball(8.5, 7, 3.4, 6, R['yellow'], .12)
        for y in range(2, 12, 2):
            for x in range(6, 12, 2): c.p(x, y, R['yellow'][1])
        c.line(4, 7, 7, 14, L[2], 2); c.line(12, 7, 9, 14, L[1], 2); c.rect(7, 12, 4, 3, L[3])
    elif k == 'papa': c.ball(8, 8.5, 6, 4.8, R['sand'], -.05); [c.p(x, y, R['dirt'][2]) for x, y in ((5, 8), (9, 6), (11, 10), (7, 11))]
    elif k == 'tomate': c.ball(8, 9, 5.6, 5, R['red'], .1); c.rect(6, 3, 5, 2, L[2]); c.p(8, 2, L[1]); c.p(5, 5, L[3]); c.p(11, 5, L[1])
    elif k == 'zanahoria':
        for i in range(10): w = 5 - i // 2; c.rect(8 - w // 2 - (i > 6), 5 + i, w, 1, R['orange'][2]); c.p(8 - w // 2 - (i > 6), 5 + i, R['orange'][4])
        c.rect(7, 8, 2, 1, R['orange'][1]); c.line(8, 5, 5, 1, L[3], 1); c.line(8, 5, 8, 0, L[4], 1); c.line(8, 5, 11, 1, L[2], 1)
    elif k == 'fresa':
        c.ball(8, 7.5, 5, 4.4, R['red'], .1); c.poly([(4, 9), (12, 9), (8, 15)], R['red'][2]); [c.p(x, y, R['yellow'][4]) for x, y in ((6, 6), (9, 7), (7, 9), (10, 10), (8, 12))]; c.rect(5, 2, 7, 2, L[3]); c.p(8, 1, L[2])
    elif k == 'sandia':
        c.ball(8, 8.5, 6.8, 5.8, L, .0)
        for x in (4, 8, 12):
            for y in range(4, 13): c.p(x + (y % 2), y, R['forest'][1])
        c.p(5, 4, L[4]); c.p(8, 2, R['wood'][2])
    elif k == 'algodon': 
        for x, y in ((5, 7), (11, 7), (8, 4.5), (8, 9)): c.ball(x, y, 3.4, 3.2, R['white'], .22)
        c.rect(6, 12, 5, 1, R['wood'][2]); c.rect(8, 12, 1, 3, R['wood'][1])
    elif k == 'girasol': 
        c.ball(8, 8, 6.6, 6.6, R['yellow'], .15)
        for i in range(8): a = i * .785 + .39; c.p(8 + math.cos(a) * 6, 8 + math.sin(a) * 6, (0, 0, 0, 0))
        c.ball(8, 8, 3.2, 3.2, R['wood'], -.05)
    elif k == 'uva':
        for x, y in ((5, 6), (8, 6), (11, 6), (6.5, 9), (9.5, 9), (8, 12)): c.ball(x, y, 2.1, 2.1, R['purple'], .12)
        c.rect(8, 1, 1, 4, R['wood'][2]); c.ball(11, 3, 2.6, 1.6, L, .1)
    elif k == 'roble': c.ball(8, 9.5, 4.4, 5, R['wood'], .1); c.ball(8, 5.5, 5.6, 3, R['bark'], .1); c.rect(8, 1, 1, 3, R['wood'][1])
    elif k == 'abedul': c.rect(7, 9, 3, 6, R['white'][3]); c.p(7, 11, INK); c.p(9, 13, INK); c.ball(8, 6, 5.6, 5, R['birch'], .1)
    elif k == 'pino': c.rect(7, 12, 2, 3, R['bark'][2]); [c.rect(8 - (1 + y % 4 + y // 4), 1 + y, 2 * (1 + y % 4 + y // 4), 1, R['pine'][3 if y % 4 < 2 else 2]) for y in range(12)]
    elif k in ('manzana', 'naranja', 'durazno'): c.ball(8, 9, 5.6, 5.2, R[{'manzana': 'red', 'naranja': 'orange', 'durazno': 'pink'}[k]], .12); c.rect(8, 2, 1, 4, R['wood'][1]); c.ball(11, 3.5, 2.4, 1.5, L, .15); c.p(5, 7, R['white'][4])

CROPS = ['trigo', 'maiz', 'papa', 'tomate', 'zanahoria', 'arroz', 'fresa', 'sandia', 'algodon', 'girasol', 'uva', 'manzana', 'naranja', 'durazno']
SEED_OF = {'manzana': 'manzano', 'naranja': 'naranjo', 'durazno': 'duraznero'}

def icons():
    o = {}; S = R['steel']
    def new(n): c = C(16, 16, 8, 8); o[n] = c; return c
    c = new('azadon'); handle(c); c.rect(8, 2, 6, 2, S[3]); c.rect(7, 3, 2, 4, S[2]); c.p(13, 4, S[1]); c.p(8, 2, S[4])
    c = new('pala'); handle(c, 12, 2, 6, 9); c.poly([(2, 8), (7, 7), (9, 10), (6, 15), (2, 14)], S[2]); c.line(3, 9, 3, 13, S[4]); c.line(7, 9, 5, 13, S[1])
    c = new('hoz'); handle(c, 3, 13, 6, 10); 
    for i in range(22): a = 2.6 + i * .19; c.rect(9 + math.cos(a) * 5.4, 7 + math.sin(a) * 5, 2, 1, S[3 if i % 3 else 4])
    c = new('hacha'); handle(c, 4, 14, 10, 3); c.poly([(8, 2), (13, 1), (15, 6), (12, 9), (9, 6)], S[2]); c.line(14, 2, 14, 7, S[4]); c.p(12, 8, S[4]); c.rect(9, 3, 2, 3, S[1])
    c = new('regadera'); c.rect(4, 6, 7, 8, R['blue'][2]); c.rect(4, 6, 2, 8, R['blue'][3]); c.rect(9, 6, 2, 8, R['blue'][1]); c.line(11, 11, 14, 6, R['blue'][2], 1); c.line(11, 10, 14, 5, R['blue'][3], 1); c.rect(13, 4, 3, 2, R['blue'][3]); c.line(3, 4, 8, 3, S[2]); c.rect(2, 4, 1, 7, S[2]); c.rect(3, 11, 1, 1, S[2]); c.rect(8, 4, 1, 2, S[2])
    c = new('herramientas'); handle(c, 2, 13, 10, 4); handle(c, 12, 13, 5, 5); c.rect(8, 1, 6, 2, S[3]); c.rect(8, 3, 2, 2, S[2]); c.poly([(1, 2), (6, 1), (8, 5), (4, 8), (1, 6)], S[2]); c.line(1, 2, 1, 6, S[4])
    c = new('carretilla'); c.poly([(1, 5), (12, 5), (10, 11), (4, 11)], R['leaf'][2]); c.rect(1, 4, 12, 2, R['leaf'][3]); c.line(11, 6, 15, 3, R['wood'][3], 2); c.ball(5, 12.5, 2.8, 2.8, S); c.rect(10, 11, 1, 4, R['wood'][2])
    c = new('mano'); K = R['skin']; c.rect(5, 7, 7, 7, K[3]); [c.rect(4 + i * 2, 3 + (i in (0, 3)), 2, 6, K[3 if i % 2 else 4]) for i in range(4)]; c.rect(12, 8, 2, 3, K[2]); c.rect(5, 13, 7, 1, K[1])
    for k in CROPS: fruit(new(k), k)
    for k in CROPS + ['roble', 'abedul', 'pino']:
        n = 'semilla_' + SEED_OF.get(k, k); c = new(n); c.rect(2, 1, 12, 14, R['cream'][3]); c.rect(2, 1, 12, 2, R['leaf'][3]); c.rect(12, 3, 2, 12, R['cream'][2]); c.rect(2, 13, 12, 2, R['cream'][1])
        t = C(16, 16); fruit(t, k); im = t.image().resize((10, 10), Image.NEAREST); a = np.array(im)
        for y in range(10):
            for x in range(10):
                if a[y, x, 3]: c.p(3 + x, 3 + y, tuple(int(v) for v in a[y, x]))
    c = new('madera'); 
    for x, y in ((1, 9), (4, 4)): c.rect(x + 2, y, 9, 5, R['bark'][3]); c.rect(x + 2, y + 3, 9, 2, R['bark'][1]); c.ball(x + 2, y + 2.5, 2.2, 2.6, R['wood'], .4); c.p(x + 1, y + 2, R['wood'][1])
    c = new('fertilizante'); c.ball(8, 9.5, 5.6, 5.4, R['straw'], -.05); c.rect(5, 2, 6, 3, R['straw'][2]); c.rect(5, 4, 6, 1, R['red'][2]); c.ball(8, 10, 2.6, 2.4, R['leaf'], .1)
    c = new('remedio'); c.rect(6, 1, 4, 3, R['wood'][3]); c.rect(5, 4, 6, 1, S[3]); c.ball(8, 10, 5, 4.8, R['purple'], .1); c.rect(5, 9, 6, 3, R['cream'][4]); c.rect(7, 9, 2, 3, R['leaf'][2])
    c = new('hierba'); [c.line(8, 14, x, y, R['leaf'][t], 1) for x, y, t in ((3, 6, 2), (6, 3, 3), (9, 2, 4), (12, 4, 3), (14, 8, 2))]
    c = new('moneda'); c.ball(8, 8, 6.4, 6.4, R['yellow'], .1); c.rect(7, 4, 2, 9, R['yellow'][0]); c.rect(5, 5, 5, 1, R['yellow'][0]); c.rect(5, 8, 6, 1, R['yellow'][0]); c.rect(6, 11, 5, 1, R['yellow'][0]); c.rect(5, 6, 1, 2, R['yellow'][0]); c.rect(10, 9, 1, 2, R['yellow'][0])
    c = new('bolsa'); c.ball(8, 9.5, 6, 5.4, R['dirt'], .02); c.rect(5, 2, 6, 3, R['dirt'][3]); c.rect(5, 4, 7, 1, R['yellow'][3]); c.rect(6, 8, 5, 4, R['dirt'][1]); c.rect(8, 9, 1, 2, R['yellow'][3])
    c = new('mapa'); c.rect(1, 3, 14, 11, R['cream'][3]); c.rect(5, 3, 1, 11, R['cream'][1]); c.rect(10, 3, 1, 11, R['cream'][1]); c.line(2, 11, 6, 7, R['blue'][2], 1); c.line(6, 7, 9, 9, R['blue'][2], 1); c.rect(11, 5, 3, 1, R['red'][2]); c.rect(12, 4, 1, 3, R['red'][2]); c.rect(3, 5, 2, 2, R['leaf'][2])
    c = new('engrane'); 
    for i in range(8): a = i * .785; c.rect(7 + math.cos(a) * 5.4, 7 + math.sin(a) * 5.4, 3, 3, S[2])
    c.ball(8.5, 8.5, 5.4, 5.4, S, .05); c.ball(8.5, 8.5, 2, 2, [INK] * 5)
    c = new('hablar'); c.rect(2, 2, 12, 9, R['white'][4]); c.rect(1, 3, 14, 7, R['white'][4]); c.rect(4, 11, 3, 1, R['white'][4]); c.rect(4, 12, 2, 1, R['white'][4]); [c.rect(x, 6, 2, 2, INK) for x in (4, 7, 10)]
    c = new('casa'); c.rect(3, 8, 10, 7, R['cream'][3]); [c.rect(8 - i - 1, 1 + i, 2 + i * 2, 1, R['roofr'][3 if i % 3 else 2]) for i in range(7)]; c.rect(7, 10, 3, 5, R['wood'][2])
    c = new('grafica'); c.rect(1, 1, 14, 14, R['cream'][4]); c.rect(2, 13, 12, 1, INK); c.rect(2, 2, 1, 12, INK); c.line(3, 11, 6, 8, R['red'][2], 2); c.line(6, 8, 9, 9, R['red'][2], 2); c.line(9, 9, 13, 3, R['red'][2], 2)
    c = new('sol'); c.ball(8, 8, 4.4, 4.4, R['yellow'], .2); [c.rect(8 + math.cos(i * .785) * 6.4 - .5, 8 + math.sin(i * .785) * 6.4 - .5, 1, 1, R['yellow'][3]) for i in range(8)]; [c.p(x, y, R['yellow'][3]) for x, y in ((8, 1), (8, 0), (0, 8), (1, 8), (14, 8), (15, 8), (8, 14), (8, 15))]
    def cloud(c, r, y=0): c.ball(5, 8 + y, 3.6, 3, r, .1); c.ball(11, 8 + y, 3.8, 3.2, r, .05); c.ball(8, 6 + y, 4, 3.8, r, .15)
    c = new('nublado'); cloud(c, R['white'], 1)
    c = new('lluvia'); cloud(c, R['stone'], -2); [c.line(x, 11, x - 1, 14, R['water'][4], 1) for x in (4, 8, 12)]
    c = new('tormenta'); cloud(c, R['stone'][:4], -2); c.line(9, 9, 6, 12, R['yellow'][3], 2); c.line(6, 12, 10, 12, R['yellow'][3], 1); c.line(10, 12, 7, 15, R['yellow'][3], 1)
    c = new('nieve'); cloud(c, R['white'], -2); [c.rect(x, y, 2, 2, R['snow'][4]) for x, y in ((3, 11), (8, 13), (12, 11))]
    c = new('luna'); c.ball(8, 8, 6, 6, R['cream'], .2); [c.p(x, y, (0, 0, 0, 0)) for x in range(16) for y in range(16) if (x - 11) ** 2 + (y - 6) ** 2 < 24]
    c = new('estrella'); c.poly([(8, 0), (10, 5), (16, 6), (11, 10), (13, 16), (8, 12), (3, 16), (5, 10), (0, 6), (6, 5)], R['yellow'][3])
    c = new('gota'); c.ball(8, 10, 4.4, 4.4, R['water'], .1); c.poly([(8, 1), (4, 9), (12, 9)], R['water'][3]); c.p(6, 9, R['water'][4])
    c = new('candado'); c.rect(3, 7, 10, 8, R['yellow'][2]); c.rect(3, 7, 3, 8, R['yellow'][3]); c.rect(4, 2, 2, 6, S[2]); c.rect(10, 2, 2, 6, S[1]); c.rect(5, 1, 6, 2, S[3]); c.rect(7, 10, 2, 3, INK)
    for n, pts, col in (('sube', [(8, 2), (14, 9), (2, 9)], 'leaf'), ('baja', [(2, 7), (14, 7), (8, 14)], 'red')):
        c = new(n); c.poly(pts, R[col][3]); c.rect(6, 9 if n == 'sube' else 2, 4, 5, R[col][3])
    c = new('pedido'); c.rect(2, 2, 12, 13, R['wood'][2]); c.rect(4, 4, 8, 10, R['cream'][4]); c.rect(5, 1, 6, 3, S[3]); [(c.rect(5, y, 1, 1, R['leaf'][2]), c.rect(7, y, 4, 1, R['bark'][1])) for y in (6, 8, 10, 12)]
    c = new('martillo'); handle(c, 3, 13, 9, 6); c.poly([(6, 5), (10, 1), (15, 6), (11, 10)], R['wood'][3]); c.line(6, 5, 10, 1, R['wood'][4] if len(R['wood']) > 4 else R['wood'][3], 2); c.line(11, 10, 15, 6, R['wood'][1], 2); c.rect(1, 14, 8, 2, R['bark'][2])
    c = new('construir'); c.poly([(8, 1), (15, 8), (1, 8)], R['roofr'][3]); c.line(8, 1, 1, 8, R['roofr'][4]); c.rect(3, 8, 10, 7, R['cream'][3]); c.rect(11, 8, 2, 7, R['cream'][1]); c.rect(6, 10, 4, 5, R['wood'][2]); c.rect(1, 14, 14, 1, R['wood'][1])
    c = new('cerca'); W = R['wood']; [c.rect(0, y, 16, 2, W[2]) for y in (6, 10)]; [(c.rect(x, 3, 3, 12, W[4]), c.rect(x + 2, 3, 1, 12, W[2]), c.p(x + 1, 2, W[4])) for x in (1, 6, 11)]
    c = new('puerta'); W = R['wood']; c.rect(1, 2, 3, 13, W[3]); c.rect(12, 2, 3, 13, W[2]); c.poly([(4, 5), (10, 8), (10, 15), (4, 12)], W[4]); c.line(4, 12, 10, 8, W[2])
    c = new('cerrar'); [(c.rect(3 + i, 3 + i, 2, 1, R['white'][4]), c.rect(12 - i, 3 + i, 2, 1, R['white'][4])) for i in range(10)]
    for c in o.values(): c.outline()
    return o

GLYPHS = {
    'agua': ('blue', ['....#....', '...###...', '...###...', '..#####..', '.#######.', '.#######.', '.#######.', '..#####..', '.........']),
    'maleza': ('leaf', ['.#.....#.', '.##.#.##.', '..#.#.#..', '#.#.#.#.#', '##.###.##', '.#.###.#.', '..#####..', '...###...', '.........']),
    'enfermo': ('purple', ['...###...', '...###...', '...###...', '#########', '#########', '#########', '...###...', '...###...', '...###...']),
    'listo': ('yellow', ['.........', '.......##', '......###', '.....###.', '##..###..', '######...', '.####....', '..##.....', '.........']),
    'hambre': ('orange', ['.........', '..#.#.#..', '..#.#.#..', '.........', '#########', '#########', '.#######.', '..#####..', '.........']),
    'corazon': ('pink', ['.........', '.##...##.', '####.####', '#########', '#########', '.#######.', '..#####..', '...###...', '....#....']),
    'marchito': ('stone', ['##.....##', '###...###', '.###.###.', '..#####..', '...###...', '..#####..', '.###.###.', '###...###', '##.....##'])}

def marks():
    """Marca de cada necesidad para el mundo: ficha con símbolo y rombo del color que pinta la casilla."""
    from tiles import in_diamond, tc
    o = {}
    for n, (ramp, rows) in GLYPHS.items():
        dark = n == 'listo'; col = R[ramp][3 if dark else 2]
        c = C(15, 15, 7, 7); c.rect(2, 1, 11, 13, col); c.rect(1, 2, 13, 11, col)
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == '#': c.p(x + 3, y + 3, INK if dark else R['white'][4])
        c.outline(); o['pin_' + n] = c
        d = C(32, 16, 16, 8)
        for y in range(16):
            for x in range(32):
                if in_diamond(x, y):
                    a, b = tc(x, y); m = min(a, b, 1 - a, 1 - b)
                    if m > .05: d.p(x, y, R[ramp][3] if m < .17 else R[ramp][3][:3] + (90,))
        o['area_' + n] = d
    return o
