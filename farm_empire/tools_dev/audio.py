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
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); e = lambda x, p=4: x * env(len(x), .003, p)
    save('paso', e(noise(.07, 9)), .25); save('azada', seq((0, e(noise(.16, 14))), (0, tone(110, .12, 'sin', 4, -.5)))); save('agua', seq(*[(i * .05, tone(500 + rng.uniform(0, 700), .09, 'sin', 3, .5) * .5) for i in range(7)], (0, e(noise(.4, 3), 2) * .3)), .5)
    save('siembra', seq(*[(i * .05, e(noise(.05, 4))) for i in range(3)]), .4); save('cosecha', seq((0, e(noise(.08, 3)) * .4), (.03, tone(520, .1, 'tri', 3)), (.1, tone(780, .16, 'tri', 3))), .55)
    save('golpe', seq((0, e(noise(.09, 6), 5)), (0, tone(190, .1, 'tri', 4, -.4)))); save('caida', seq((0, e(noise(.5, 20), 2)), (.25, tone(70, .3, 'sin', 3)))); save('moneda', seq((0, tone(988, .08, 'sq', 2)), (.07, tone(1319, .3, 'sq', 3))), .35)
    save('clic', tone(700, .05, 'tri', 3), .35); save('error', seq((0, tone(200, .1, 'sq', 2)), (.1, tone(150, .16, 'sq', 2))), .3); save('logro', seq(*[(i * .1, tone(f, .3, 'tri', 3)) for i, f in enumerate((523, 659, 784, 1047))]), .5)
    save('lluvia', loopfade(noise(4.4, 2)), .3, True)
    x = np.zeros(int(SR * 6)); 
    for k in range(9): s = int(rng.uniform(0, 5.2) * SR); c = seq(*[(i * .09, tone(rng.uniform(2400, 3600), .08, 'sin', 2, rng.uniform(-.2, .3))) for i in range(rng.integers(2, 5))]); x[s:s + len(c)] += c[:len(x) - s] * rng.uniform(.3, 1)
    save('dia', x, .16, True); save('noche', night(), .3, True); save('musica', music(), .5, True)
    def voice(f, d, wob=0, rate=0, kind='sq', slide=0): x = t(d); s = tone(f, d, kind, 1, slide); return np.convolve(s * (1 - wob * (np.sin(2 * np.pi * rate * x) > 0)), np.ones(5) / 5, 'same')
    save('gallina', seq((0, voice(620, .09, slide=.2)), (.13, voice(600, .08)), (.25, voice(680, .22, slide=.35))), .3); save('oveja', voice(330, .55, .45, 17, slide=-.1), .3)
    save('cerdo', seq((0, voice(120, .14, .8, 45)), (.2, voice(135, .2, .8, 45, slide=-.2))), .35); save('vaca', seq((0, voice(125, .95, .12, 24, slide=-.22))), .4)
