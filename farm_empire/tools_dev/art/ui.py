"""Marcos 9-patch de la interfaz, ya ampliados x3 para que el píxel coincida con el del mundo."""
import os
from PIL import Image
from pixel import *
def frame(n, w, border, fill, light, dark, notch=True):
    c = C(n, n)
    for y in range(n):
        for x in range(n):
            d = min(x, y, n - 1 - x, n - 1 - y); corner = (min(x, n - 1 - x) + min(y, n - 1 - y)) < 2
            if corner and notch: continue
            if d == 0 or (min(x, n - 1 - x) + min(y, n - 1 - y)) == 2: col = INK
            elif d < w: col = border[3] if (x <= y and x < n - 1 - y) or y == d and y < n // 2 else border[1]
            elif d == w and w: col = dark
            else: col = fill
            if d == w + 1 and light and y == d: col = light
            c.p(x, y, col)
    return c
def save(out):
    os.makedirs(out, exist_ok=True); W = R['wood']; K = R['cream']
    items = {
        'panel': frame(16, 3, W, K[3], K[4], W[1]), 'inset': frame(12, 0, W, K[2], None, W[1]),
        'button': frame(12, 1, W, W[3], W[4], W[3]), 'button_down': frame(12, 1, [W[4], W[3], W[2], W[1], W[0]], W[2], None, W[2]),
        'button_off': frame(12, 1, R['stone'], R['stone'][2], None, R['stone'][2]),
        'green': frame(12, 1, R['leaf'], R['leaf'][2], R['leaf'][4], R['leaf'][2]),
        'slot': frame(12, 1, W, K[2], None, K[1]), 'slot_on': frame(12, 1, R['yellow'], K[4], None, R['yellow'][3]),
        'tag': frame(12, 1, W, R['bark'][1], None, R['bark'][0]),
    }
    for k, c in items.items(): c.image().resize((c.w * 3, c.h * 3), Image.NEAREST).save(f'{out}/{k}.png')
    # botón redondo y base del joystick
    for k, r_, ramp, a in (('round', 15, W, 235), ('round_down', 15, R['yellow'], 235), ('stick_base', 26, R['bark'], 110), ('stick', 12, K, 220)):
        c = C(r_ * 2 + 2, r_ * 2 + 2); c.ball(r_ + 1, r_ + 1, r_, r_, [ramp[2], ramp[2], ramp[3], ramp[3]] if k != 'stick_base' else [ramp[1]] * 4, .05); c.outline()
        c.a[:, :, 3] = np.where(c.a[:, :, 3] > 0, a, 0); c.image().resize((c.w * 3, c.h * 3), Image.NEAREST).save(f'{out}/{k}.png')
