"""Ilustraciones de la historia: 320x150, armadas con los mismos dibujos del juego."""
import math, os, random
from PIL import Image, ImageDraw
import tiles
from pixel import *
W, H = 320, 150

def iso(x, y): return W // 2 + (x - y) * 16, 74 + (x + y) * 8

def field(S, things, ground='grass', soil=(), sky=None, seed=3):
    """things: [(sprite, x, y, volteado)] en casillas; se dibujan de atrás hacia delante."""
    im = Image.new('RGBA', (W, H)); g = {v: tiles.terrain(ground, v).image() for v in range(4)}; e = tiles.soil(1, 0).image()
    r = random.Random(seed)
    for s in range(-24, 26):
        for x in range(-24, 26):
            y = s - x; px, py = iso(x, y)
            if -32 < px < W + 32 and -20 < py < H + 20: im.alpha_composite(e if (x, y) in soil else g[r.randrange(4)], (px - 16, py)) if px >= 16 and py >= 0 else im.paste(g[0], (px - 16, py), g[0])
    if sky: im.paste(sky, (0, 0), sky)
    for n, x, y, *f in sorted(things, key=lambda t: t[1] + t[2]):
        c = S[n]; i = c.image(); ax = c.ax
        if f and f[0]: i = i.transpose(Image.FLIP_LEFT_RIGHT); ax = c.w - 1 - ax
        px, py = iso(x, y); layer = Image.new('RGBA', (W, H)); layer.paste(i, (int(px - ax), int(py - c.ay))); im.alpha_composite(layer)
    return im

def tint(im, col, k):
    o = Image.new('RGBA', im.size, rgb(col)); return Image.blend(im.convert('RGBA'), o, k)
def sepia(im):
    g = im.convert('L'); return Image.merge('RGBA', [g.point(lambda v, a=a, b=b: int(a + (b - a) * v / 255)) for a, b in ((52, 255), (32, 232), (26, 176))] + [Image.new('L', im.size, 255)])

def city(S):
    im = Image.new('RGBA', (W, H), rgb('2b2f4a')); d = ImageDraw.Draw(im); r = random.Random(2)
    for y in range(70): d.line((0, y, W, y), fill=mix(rgb('27284a'), rgb('8a5a78'), y / 90))
    x = 0
    while x < W:
        w = r.randrange(16, 34); h = r.randrange(30, 84); col = mix(rgb('1d2038'), rgb('39406a'), r.random()); d.rectangle((x, 96 - h, x + w, 100), fill=col)
        for wy in range(100 - h, 94, 6):
            for wx in range(x + 3, x + w - 2, 5):
                if r.random() < .5: d.rectangle((wx, wy, wx + 1, wy + 2), fill=R['yellow'][3 if r.random() < .7 else 2])
        x += w + 1
    # marco de la ventana, muro y piso de la oficina
    wall = rgb('9aa3b4'); d.rectangle((0, 0, W, 9), fill=wall); d.rectangle((0, 84, W, H), fill=wall); d.rectangle((0, 116, W, H), fill=rgb('5d6478'))
    for q in (0, 104, 210, 314): d.rectangle((q, 0, q + 5, 86), fill=rgb('7d8699'))
    d.rectangle((0, 84, W, 87), fill=rgb('cdd2dc')); d.line((0, 116, W, 116), fill=INK)
    big = S['godin_s_0'].image().resize((26 * 3, 36 * 3), Image.NEAREST); im.alpha_composite(big, (118, 26))
    d.rectangle((155, 88, 158, 104), fill=R['red'][2])
    d.rectangle((70, 104, 252, 111), fill=R['wood'][3]); d.rectangle((70, 111, 252, 146), fill=R['wood'][2]); d.rectangle((70, 104, 252, 146), outline=INK)
    d.rectangle((196, 66, 240, 98), fill=INK); d.rectangle((199, 69, 237, 95), fill=R['blue'][3]); d.rectangle((214, 98, 222, 103), fill=INK)
    for k in range(5): d.line((203, 73 + k * 4, 203 + (17, 28, 12, 24, 20)[k], 73 + k * 4), fill=R['white'][4])
    for k in range(9): d.rectangle((80 + k % 2, 101 - k * 4, 110 + k % 2, 103 - k * 4), fill=R['white'][4 - k % 2], outline=R['stone'][1])
    d.rectangle((174, 94, 184, 103), fill=R['red'][3], outline=INK)
    d.ellipse((26, 18, 60, 52), fill=R['white'][4], outline=INK, width=2); d.line((43, 35, 43, 24), fill=INK, width=2); d.line((43, 35, 51, 40), fill=INK, width=2)
    return im

def text(im, p, s, size, fill, font): ImageDraw.Draw(im).text(p, s, font=font(size), fill=fill, anchor='mm')

def advert(S, font):
    im = Image.new('RGBA', (W, H), rgb('4d3638')); d = ImageDraw.Draw(im)
    for y in range(0, H, 15): d.line((0, y, W, y), fill=rgb('35252f')); d.rectangle((0, y + 1, W, y + 3), fill=rgb('5d4240'))
    d.rectangle((52, 8, 274, 146), fill=rgb('241a24')); d.rectangle((48, 4, 270, 142), fill=R['cream'][4], outline=INK)
    pic = field(S, [('farmhouse_grand', 0, 0), ('oak_1', -3, 2), ('oak_2', 3, -3), ('vaca_h_0_0', 3.6, 1.2)]).crop((60, 0, 260, 118)).resize((150, 88), Image.NEAREST)
    im.paste(pic, (58, 34)); d.rectangle((57, 33, 208, 122), outline=INK)
    text(im, (159, 18), 'SE VENDE RANCHO', 27, INK, font); text(im, (239, 48), '¡Barato!', 16, R['red'][2], font)
    for i, t in enumerate(('Casa bonita', 'Buena tierra', 'Listo para', 'trabajar')): text(im, (239, 68 + i * 13), t, 11, R['bark'][1], font)
    text(im, (159, 132), 'Trato rápido, sin preguntas', 11, R['bark'][1], font)
    return im

def diary(S):
    im = Image.new('RGBA', (W, H), rgb('4d3638')); d = ImageDraw.Draw(im)
    for y in range(0, H, 25): d.rectangle((0, y, W, y + 23), fill=rgb('6b4c44' if y % 50 else '745349')); d.line((0, y + 6, W, y + 6), fill=rgb('5d4240')); d.line((0, y + 24, W, y + 24), fill=rgb('35252f'))
    d.rectangle((62, 14, 258, 138), fill=R['red'][1], outline=INK); d.rectangle((68, 18, 159, 132), fill=R['cream'][4], outline=INK); d.rectangle((160, 18, 252, 132), fill=R['cream'][3], outline=INK); d.rectangle((156, 19, 163, 131), fill=R['cream'][1])
    pic = field(S, [('farmhouse', 0, 0), ('oak_1', -3, 2), ('vaca_h_0_0', 3.4, 1.6)]).crop((95, 6, 235, 116)).resize((74, 58), Image.NEAREST); im.paste(sepia(pic).convert('RGB'), (77, 26)); d.rectangle((76, 25, 151, 84), outline=R['bark'][1])
    big = S['francisco_s_0'].image().resize((52, 72), Image.NEAREST); im.alpha_composite(big, (182, 22))
    for k in range(5): d.line((78, 94 + k * 8, 148 - (k * 13) % 30, 94 + k * 8), fill=R['bark'][2]); d.line((172, 102 + k * 6, 242 - (k * 17) % 34, 102 + k * 6), fill=R['bark'][2])
    d.polygon([(226, 14), (234, 14), (234, 44), (230, 38), (226, 44)], fill=R['yellow'][3], outline=INK)
    return im

def pieces(S, font):
    im = Image.new('RGBA', (W, H), rgb('4d3638')); d = ImageDraw.Draw(im); cols = ['grass', 'leaf', 'straw', 'dirt']
    for j in range(3):
        for i in range(3):
            cx = W // 2 + (i - j) * 50; cy = 27 + (i + j) * 25 - 3; home = i == 1 and j == 1; A = R['yellow'] if home else [mix(a, R['stone'][2], .25) for a in R[cols[(i * 2 + j) % 4]]]
            for k in range(6, -1, -1): d.polygon([(cx - 44, cy + k), (cx, cy - 22 + k), (cx + 44, cy + k), (cx, cy + 22 + k)], fill=A[1] if k else A[3], outline=INK if k in (0, 6) else None)
            if home: h = S['farmhouse_ruin'].image().resize((56, 46), Image.NEAREST); im.alpha_composite(h, (cx - 28, cy - 32))
            else: d.rectangle((cx - 21, cy - 6, cx + 21, cy + 5), fill=R['red'][2], outline=INK); text(im, (cx, cy), 'VENDIDO', 11, R['white'][4], font); 
    return im

def save(out, S):
    from PIL import ImageFont
    import glob
    os.makedirs(out, exist_ok=True)
    path = glob.glob(os.path.join(out, '..', 'fonts', '*.woff2'))[0]; font = lambda s: ImageFont.truetype(path, s)
    r = random.Random(5); weeds = [(r.choice(['tallgrass', 'tallgrass', 'weeds2', 'stump', 'debris_1', 'debris_2', 'bush_dark']), r.uniform(-9, 9), r.uniform(-7, 9)) for _ in range(60)]
    weeds = [w for w in weeds if not (-3 < w[1] < 2.7 and -3 < w[2] < 2.7) and not (abs(w[1] - w[2]) < 3 and w[1] + w[2] > 4)]
    old = [('farmhouse_ruin', 0, 0), ('dead_1', -4, 1), ('dead_1', 5, -2)] + weeds
    plants_ = [(f'crop_maiz_4', -7 + i, 3 + j) for i in range(4) for j in range(4)]; beds = {(int(x), int(y)) for _, x, y in plants_}
    cows = [(n, x, y) for (x, y), n in zip(((4.5, 1), (6, -1), (7, 1.5), (5.5, 3)), [k for k in sorted(S) if k.startswith('vaca_') and k.endswith('_0')][:4] or [])]
    good = [('farmhouse_grand', 0, 0), ('oak_1', -4, 0), ('oak_2', 1, -5), ('birch_1', 9, -4), ('hay', 3, -2)] + [(n, x + .5, y + .5) for n, x, y in plants_] + cows
    P = {'ciudad': city(S), 'anuncio': advert(S, font),
         'ruina': tint(field(S, old + [('player_n_0', 4, 4)], 'highland'), '3b4a66', .22),
         'diario': diary(S),
         'gloria': sepia(field(S, good + [('francisco_s_0', 3.6, 3.6)], soil=beds)), 'partes': pieces(S, font),
         'meta': tint(field(S, old + [('player_s_0', 3.6, 3.6)], 'grass'), 'ffc070', .2),
         'gloria_color': field(S, good + [('player_s_0', 3.6, 3.6)], soil=beds)}
    f = tint(P['gloria_color'], 'ffb060', .16); d = ImageDraw.Draw(f); r = random.Random(9)
    for _ in range(70):
        x, y = r.randrange(W), r.randrange(H); d.ellipse((x, y, x + 5, y + 5), fill=R['yellow'][3], outline=R['yellow'][0]); d.point((x + 2, y + 2), fill=R['yellow'][4])
    P['final'] = f
    for k, im in P.items(): im.convert('RGB').save(f'{out}/{k}.png')
