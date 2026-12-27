"""Genera assets/sprites/*.png y atlas.json.  Uso: python3 tools_dev/art/build.py"""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import story
import tiles, plants, buildings, people, icons, ui, animals, machines
from pixel import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'sprites')
CROPS = ['trigo', 'maiz', 'papa', 'tomate', 'zanahoria', 'arroz', 'fresa', 'sandia', 'algodon', 'girasol', 'uva', 'manzano', 'naranjo', 'duraznero']
FLOORS = ['grava', 'piedra', 'ladrillo', 'madera', 'cemento']
GROUND = ['grass', 'meadow', 'forest', 'highland', 'fertile', 'road', 'sand', 'rock', 'snow', 'pave', 'bridge']

def ground_sheet():
    """Filas: una por terreno (4 variantes); luego agua (4 cuadros), bordes (16 máscaras), tierra y cursores."""
    im = Image.new('RGBA', (32 * 16, 20 * (len(GROUND) + 9 + len(FLOORS))))
    def put(c, col, row): im.paste(c.image(), (col * 32, row * 20))
    for r, k in enumerate(GROUND):
        for v in range(4): put(tiles.terrain(k, v), v, r)
    n = len(GROUND)
    for f in range(4): put(tiles.water(f), f, n)
    for i, k in enumerate(('grass', 'forest', 'snow', 'bank')):
        for m in range(1, 16): put(tiles.edge(m, k), m, n + 1 + i)
    for lv in range(3):
        for v in range(4): put(tiles.soil(lv, v), lv * 4 + v, n + 5)
    for i, col in enumerate((R['white'][4], R['red'][3], R['leaf'][4], R['yellow'][3])): put(tiles.cursor(col), i, n + 6)
    for m in range(16): put(tiles.asphalt(m), m, n + 7)
    put(tiles.asphalt(0, 'x'), 0, n + 8); put(tiles.asphalt(0, 'y'), 1, n + 8)
    for i, k in enumerate(FLOORS):
        for v in range(4): put(tiles.floor(k, v), v, n + 9 + i)
    im.save(f'{OUT}/ground.png')

def g_trees():
    o = {}
    for k in ('oak', 'birch', 'forest', 'pine', 'snowpine'):
        for v in (1, 2): o[f'{k}_{v}'] = plants.tree(k, v)
    o['autumn_1'] = plants.tree('autumn', 1); o['dead_1'] = plants.tree('dead')
    for k in ('oak', 'birch', 'pine'):
        for s in (0, 1): o[f'young_{k}_{s}'] = plants.young(k, s)
    for k in ('bush', 'bush_dark', 'bush_berry'): o[k] = plants.bush(k)
    for i in (1, 2): o[f'palm_{i}'] = plants.palm(i); o[f'debris_{i}'] = plants.debris(i)
    for i in (1, 2, 3): o[f'rock_{i}'] = plants.rock(i)
    for k in ('tallgrass', 'reeds', 'flower_r', 'flower_y', 'flower_p', 'flower_w', 'mushroom', 'lily', 'stump', 'weeds1', 'weeds2'): o[k] = plants.small(k)
    return o
def g_crops():
    o = {f'crop_{k}_{s}': plants.crop(k, s) for k in CROPS for s in range(5)}; o['crop_withered'] = plants.withered(); return o
def g_build():
    o = buildings.buildings()
    for f in range(4): o[f'blades_{f}'] = buildings.blades(f)
    return o
def g_people():
    o = {f'{l}_{d}_{f}': people.person(l, d, f) for l in people.LOOKS for d in people.DIRS for f in range(7 if l.startswith('player') else 5)}
    for f in (0, 1, 2): o[f'crow_{f}'] = people.crow(f)
    for f in (0, 1): o[f'bird_{f}'] = people.bird(f); o[f'butterfly_{f}'] = people.butterfly(f)
    return o
def g_icons():
    o = {'icon_' + k: c for k, c in icons.icons().items()}
    o.update(icons.marks())
    for k in FLOORS: o['icon_piso_' + k] = tiles.swatch(tiles.floor(k, 0))
    o['icon_piso_tierra'] = tiles.swatch(tiles.terrain('road', 0)); o['icon_piso_asfalto'] = tiles.swatch(tiles.asphalt(0, 'x')); o['icon_libro'] = book(); o['icon_pajaro'] = people.crow(0)
    c = C(64, 64, 32, 32)
    for y in range(64):
        for x in range(64):
            d = math.hypot(x + .5 - 32, y + .5 - 32) / 32
            if d < 1: c.a[y, x] = (255, 214, 140, int(150 * (1 - round(d * 9) / 9) ** 1.3) if d < .95 else 0)
    o['glow'] = c; return o
def book():
    c = C(16, 16); c.rect(1, 3, 14, 11, R['red'][2]); c.rect(2, 2, 6, 10, R['cream'][4]); c.rect(8, 2, 6, 10, R['cream'][3]); c.rect(7, 2, 1, 11, R['cream'][1])
    for y in (4, 6, 8): c.rect(3, y, 3, 1, R['bark'][2]); c.rect(9, y, 4, 1, R['bark'][2])
    c.rect(11, 1, 2, 6, R['yellow'][3]); return c.outline()
def g_animals(): return {**animals.sprites(), **animals.icons_()}
def g_machines(): return {**machines.sprites(), **machines.icons_()}
def run(f): return f()

def pack(sprites, width=2048, pad=4):
    order = sorted(sprites.items(), key=lambda kv: (-kv[1].h, kv[0])); x = y = pad; row = 0; meta = {}; pos = []
    for n, c in order:
        if x + c.w + pad > width: x = pad; y += row + pad; row = 0
        pos.append((c, x, y)); meta[n] = [x, y, c.w, c.h, int(c.ax), int(c.ay)]; x += c.w + pad; row = max(row, c.h)
    H = y + row + pad; im = Image.new('RGBA', (width, H))
    for c, x, y in pos: im.paste(c.image(), (x, y))
    return im, meta

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); sprites = {}
    with ProcessPoolExecutor() as ex:
        g = ex.submit(ground_sheet)
        for part in ex.map(run, [g_trees, g_crops, g_build, g_people, g_icons, g_animals, g_machines]): sprites.update(part)
        g.result()
    im, meta = pack(sprites); im.save(f'{OUT}/atlas.png')
    json.dump(meta, open(f'{OUT}/atlas.json', 'w'), separators=(',', ':'), sort_keys=True)
    # icono de la app
    ic = Image.new('RGBA', (48, 48), R['grass'][3])
    h = sprites['cottage_r'].image()
    ic.paste(Image.new('RGBA', (48, 22), R['water'][4]), (0, 0)); ic.paste(h.crop(h.getbbox()).resize((44, 38), Image.NEAREST), (2, 4), h.crop(h.getbbox()).resize((44, 38), Image.NEAREST))
    ic.resize((192, 192), Image.NEAREST).save(f'{OUT}/../icon.png')
    pc = Image.new('RGBA', (256, 256)); pc.paste(ic.resize((240, 240), Image.NEAREST), (8, 8)); pc.save(f'{OUT}/../icon_pc.png')
    story.save(f'{OUT}/../story', sprites)
    ui.save(f'{OUT}/../ui')
    print('atlas', im.size, len(meta))
