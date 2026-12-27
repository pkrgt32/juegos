"""Efectos y música sintetizados. Uso: python3 tools_dev/audio.py (requiere numpy y ffmpeg)"""
import numpy as np, wave, os, subprocess
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio'); SR = 22050; rng = np.random.default_rng(7)
def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=.005, p=3): x = np.linspace(0, 1, n); return np.minimum(1, x / max(a, 1e-4)) * (1 - x) ** p
def noise(d, lo=1): x = rng.uniform(-1, 1, int(SR * d)); return np.convolve(x, np.ones(lo) / lo, 'same') * lo ** .5
def tone(f, d, kind='tri', p=3, slide=0):
    x = t(d); ph = np.cumsum(f * (1 + slide * x / d)) / SR
    w = {'tri': 2 * np.abs(2 * (ph % 1) - 1) - 1, 'sq': np.sign(np.sin(2 * np.pi * ph)) * .5, 'sin': np.sin(2 * np.pi * ph)}[kind]
    return w * env(len(x), .01, p)
def seq(*parts):
    n = max(int(o * SR) + len(s) for o, s in parts); out = np.zeros(n)
    for o, s in parts: i = int(o * SR); out[i:i + len(s)] += s
    return out
def loopfade(x, d=.4): 
    k = int(SR * d); f = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * f + x[-k:] * (1 - f); return y
def save(n, x, vol=.7, ogg=False):
    x = x / max(1e-6, np.abs(x).max()) * vol; p = f'{OUT}/{n}.wav'
    with wave.open(p, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
    if ogg: subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', p, '-c:a', 'libvorbis', '-q:a', '2', f'{OUT}/{n}.ogg'], check=True); os.remove(p)
def music():
    b = 60 / 84; L = 32 * b; out = np.zeros(int(SR * (L + 2)))
    def put(o, s, v): i = int(o * SR); out[i:i + len(s)] += s[:len(out) - i] * v
    hz = lambda m: 440 * 2 ** ((m - 69) / 12)
    ch = [(48, 52, 55, 59), (45, 48, 52, 55), (41, 45, 48, 52), (43, 47, 50, 53)] * 2
    mel = [76, None, 74, 72, 67, None, 69, 72, 76, 79, None, 76, 74, None, None, None, 77, None, 76, 72, 69, None, 72, 74, 71, 74, None, 71, 67, None, None, None]
    for i, c in enumerate(ch):
        put(i * 4 * b, tone(hz(c[0] - 12), 3.6 * b, 'tri', 1), .5)
        for k in range(8): put((i * 4 + k * .5) * b, tone(hz(c[[0, 2, 1, 3, 2, 1, 3, 2][k]] + 12), .9 * b, 'sin', 3), .28)
    for i, m in enumerate(mel):
        if m: put(i * b, tone(hz(m), 1.5 * b, 'tri', 2.5), .42); put((i + .5) * b, tone(hz(m), 1 * b, 'sin', 3), .1)
    n = int(SR * L); out[:len(out) - n] += out[n:]; return out[:n]
def night():
    """Brisa grave y grillos lejanos: pulsos con entrada y salida suaves, espaciados al azar."""
    L = 16; n = int(SR * (L + .4)); f = np.fft.rfftfreq(n, 1 / SR); sp = np.fft.rfft(rng.normal(0, 1, n)); sp *= np.exp(-(f / 260) ** 2)
    wind = np.fft.irfft(sp, n); wind /= np.abs(wind).max(); wind *= .55 + .45 * np.sin(2 * np.pi * np.arange(n) / SR / 8)
    out = wind * .5; at = .8
    while at < L - 1:
        hz = rng.uniform(2100, 2500); v = rng.uniform(.05, .13)
        for k in range(3):
            m = int(SR * .055); p = np.sin(2 * np.pi * hz * np.arange(m) / SR) * np.hanning(m) * v; i = int((at + k * .085) * SR); out[i:i + m] += p
        at += rng.uniform(.9, 2.2)
    return loopfade(out)
def voice(d, pitch, formants, am=(0, 0), breath=0., jitter=0., attack=.04, release=.25):
    """Voz animal: armónicos de una garganta filtrados por la boca. pitch y cada formante son curvas (inicio, medio, fin).
    El grueso de la energía queda entre 500 y 3000 Hz, que es lo que reproduce el altavoz de un teléfono."""
    x = t(d); u = np.linspace(0, 1, len(x)); curve = lambda c: np.interp(u, np.linspace(0, 1, len(c)), c)
    wander = np.interp(u, np.linspace(0, 1, 24), rng.normal(0, 1, 24)); f = curve(pitch) * (1 + jitter * wander); ph = 2 * np.pi * np.cumsum(f) / SR
    F = [(curve(c), w, g) for c, w, g in formants]; gain = lambda h: sum(g * np.exp(-((h - c) / w) ** 2) for c, w, g in F)
    out = sum(np.sin(ph * k + k * k * .7) * gain(f * k) * (f * k < SR * .45) for k in range(1, 60))
    if breath: hiss = rng.normal(0, 1, len(x)); out = out + breath * np.abs(out).max() * np.convolve(hiss, [.5, 0, -.5], 'same') * (.4 + .6 * np.abs(np.sin(ph / 2)))
    out = out * (1 - am[1] * (.5 + .5 * np.sin(2 * np.pi * am[0] * x)))
    out = out * np.minimum(1, u * d / attack) * np.minimum(1, (1 - u) * d / release)
    out /= np.abs(out).max(); return np.tanh(out * 1.8)
def recorded(name, a, b):
    """Toma real de tools_dev/voces (ver docs/CREDITOS.md): recorta un solo llamado, quita el zumbido grave y suaviza los extremos."""
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'voces', name + '.ogg'), '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, '<i2')[int(a * SR):int(b * SR)] / 32768; f = np.fft.rfftfreq(len(x), 1 / SR)
    x = np.fft.irfft(np.fft.rfft(x) * f ** 4 / (f ** 4 + 140 ** 4), len(x)); k = int(.03 * SR); x[:k] *= np.linspace(0, 1, k); x[-2 * k:] *= np.linspace(1, 0, 2 * k); return x
def animals():
    save('vaca', recorded('vaca', .02, 2.0), .85); save('oveja', recorded('oveja', .2, 1.24), .8)
    cluck = lambda f, d: voice(d, (f, f * 1.25, f * .9), (((900, 1250, 1000), 300, 1), ((2300, 2600, 2400), 450, .7)), (0, 0), .1, .02, .008, d * .6)
    save('gallina', seq((0, cluck(420, .09)), (.17, cluck(440, .09)), (.33, cluck(430, .08)), (.47, voice(.38, (470, 760, 700, 520), (((1000, 1500, 1200), 350, 1), ((2600, 3000, 2600), 500, .8)), (28, .25), .1, .02, .02, .2))), .8)
    save('cerdo', seq((0, grunt(.2, (62, 78, 55))), (.3, grunt(.17, (66, 80, 60))), (.56, grunt(.36, (58, 96, 84, 50), .35))), .8)
def grunt(d, rate, open_=.15):
    """Gruñido: golpes de aire lentos e irregulares que hacen resonar la nariz (primero cerrada, luego abierta).
    A diferencia de una nota, no tiene tono fijo: por eso suena a cerdo y no a motor."""
    n = int(SR * d); tail = int(SR * .06); src = np.zeros(n + tail); u = np.linspace(0, 1, n); curve = lambda c: np.interp(u, np.linspace(0, 1, len(c)), c)
    hz = curve(rate); at = 0.
    while at < n - 1:
        i = int(at); m = min(int(SR * .006), n - i); src[i:i + m] += (np.hanning(m) * .5 + rng.normal(0, .55, m) * np.linspace(1, 0, m)) * rng.uniform(.65, 1.1)
        at += SR / hz[i] * rng.normal(1, .1)
    src[:n] += rng.normal(0, .07, n)
    def mouth(F):
        k = t(.05); ir = sum(g * np.exp(-np.pi * bw * k) * np.sin(2 * np.pi * f * k) for f, bw, g in F); return np.convolve(src, ir)[:n]
    shut = mouth(((430, 90, .8), (980, 130, 1), (2050, 260, .55))); wide = mouth(((680, 110, .8), (1450, 170, 1), (2600, 300, .6)))
    mix = np.clip((u - open_) / .4, 0, 1); x = shut * (1 - mix) + wide * mix
    # Lo más grave no sale por el altavoz de un teléfono: se quita para dar volumen a lo que sí se oye.
    sp = np.fft.rfft(x); f = np.fft.rfftfreq(n, 1 / SR); x = np.fft.irfft(sp * (f ** 2 / (f ** 2 + 520 ** 2)) ** 2, n)
    x *= np.minimum(1, u * d / .015) * (1 - u) ** .8; x /= np.abs(x).max(); return np.tanh(x * 1.6)
def extra():
    """Pato, cabra, conejo, caballo y cascos. Usa su propio azar para no cambiar los demás sonidos."""
    global rng; keep = rng; rng = np.random.default_rng(11)
    quack = lambda f, d: voice(d, (f, f * 1.12, f * .82), (((1100, 1350, 1000), 260, 1), ((2300, 2500, 2100), 380, .8), ((3300, 3300, 3000), 400, .3)), (70, .35), .16, .015, .008, d * .4)
    save('pato', seq((0, quack(250, .2)), (.26, quack(240, .17)), (.48, quack(228, .15)), (.68, quack(215, .13)) ), .75)
    save('cabra', voice(.95, (330, 400, 385, 340), (((700, 900, 850), 260, 1), ((1700, 1900, 1750), 320, .8), ((2800, 2900, 2700), 420, .35)), (9.5, .75), .12, .03, .05, .22), .75)
    save('conejo', seq((0, voice(.07, (1500, 1900, 1600), (((1700, 2000, 1700), 500, 1),), (0, 0), .25, .02, .01, .04)), (.12, voice(.06, (1600, 2000, 1500), (((1800, 2100, 1700), 500, 1),), (0, 0), .25, .02, .01, .04))), .35)
    save('caballo', voice(1.35, (620, 1080, 980, 800, 560, 330), (((1100, 1600, 1500, 1200, 900), 420, 1), ((2500, 2900, 2600, 2200), 520, .7)), (13, .6), .14, .03, .07, .35), .7)
    k = lambda f: (lambda x: np.sin(2 * np.pi * f * x) * np.exp(-x * 55) + rng.normal(0, .25, len(x)) * np.exp(-x * 160))(t(.09))
    save('galope', seq((0, k(310)), (.09, k(260) * .8)), .4)
    caw = lambda f, d: voice(d, (f, f * 1.15, f * .8), (((1300, 1700, 1250), 380, 1), ((2700, 3000, 2600), 480, .9)), (95, .5), .3, .015, .01, d * .4)
    save('cuervo', seq((0, caw(430, .24)), (.34, caw(410, .26))), .6)
    rng = keep
def engine():
    """Motor diésel en ralentí: golpes de cilindro regulares con cuerpo y traqueteo."""
    L = 2.; n = int(SR * L); out = np.zeros(n + SR); r = np.random.default_rng(3)
    for k in range(int(L * 22)):
        i = int(k / 22 * SR); m = int(SR * .09); x = np.arange(m) / SR; v = 1 if k % 4 else 1.25
        out[i:i + m] += v * (np.sin(2 * np.pi * 92 * x) * np.exp(-x * 34) + .55 * np.sin(2 * np.pi * 240 * x) * np.exp(-x * 60) + r.normal(0, .22, m) * np.exp(-x * 90))
    out[:SR] += out[n:]; return np.tanh(out[:n] * 1.1)
if __name__ == '__main__' and 'extra' in __import__('sys').argv: extra()
elif __name__ == '__main__' and 'motor' in __import__('sys').argv: save('motor', engine(), .5, True)
elif __name__ == '__main__' and 'cerdo' in __import__('sys').argv: animals_only = save; save = lambda n, *a, **k: animals_only(n, *a, **k) if n == 'cerdo' else None; animals()
elif __name__ == '__main__' and 'animales' in __import__('sys').argv: animals()
elif __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); e = lambda x, p=4: x * env(len(x), .003, p)
    save('paso', e(noise(.07, 9)), .25); save('azada', seq((0, e(noise(.16, 14))), (0, tone(110, .12, 'sin', 4, -.5)))); save('agua', seq(*[(i * .05, tone(500 + rng.uniform(0, 700), .09, 'sin', 3, .5) * .5) for i in range(7)], (0, e(noise(.4, 3), 2) * .3)), .5)
    save('siembra', seq(*[(i * .05, e(noise(.05, 4))) for i in range(3)]), .4); save('cosecha', seq((0, e(noise(.08, 3)) * .4), (.03, tone(520, .1, 'tri', 3)), (.1, tone(780, .16, 'tri', 3))), .55)
    save('golpe', seq((0, e(noise(.09, 6), 5)), (0, tone(190, .1, 'tri', 4, -.4)))); save('caida', seq((0, e(noise(.5, 20), 2)), (.25, tone(70, .3, 'sin', 3)))); save('moneda', seq((0, tone(988, .08, 'sq', 2)), (.07, tone(1319, .3, 'sq', 3))), .35)
    save('clic', tone(700, .05, 'tri', 3), .35); save('error', seq((0, tone(200, .1, 'sq', 2)), (.1, tone(150, .16, 'sq', 2))), .3); save('logro', seq(*[(i * .1, tone(f, .3, 'tri', 3)) for i, f in enumerate((523, 659, 784, 1047))]), .5)
    save('lluvia', loopfade(noise(4.4, 2)), .3, True)
    x = np.zeros(int(SR * 6)); 
    for k in range(9): s = int(rng.uniform(0, 5.2) * SR); c = seq(*[(i * .09, tone(rng.uniform(2400, 3600), .08, 'sin', 2, rng.uniform(-.2, .3))) for i in range(rng.integers(2, 5))]); x[s:s + len(c)] += c[:len(x) - s] * rng.uniform(.3, 1)
    save('dia', x, .16, True); save('noche', night(), .3, True); save('musica', music(), .5, True)
    animals(); save('motor', engine(), .5, True); extra()
