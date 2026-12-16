# Sonidos de ambiente ORIGINALES por mundo (sintetizados) para Turbo Chaos 3D.
# Cada uno es un bucle sin corte de 24 s. Uso: python3 tools/generar_ambiente.py <carpeta_salida>
import numpy as np, sys, wave, os
from scipy.signal import lfilter

SR = 44100
LEN = 24.0
XF = 2.0  # cruce para que el bucle no se note


def lpf(x, cut):
    a = 1 - np.exp(-2 * np.pi * cut / SR)
    return lfilter([a], [1, -(1 - a)], x)


def bpf(x, lo, hi):
    return lpf(x, hi) - lpf(x, lo)


def slow_lfo(n, rng, speed=0.15, depth=1.0):
    # curva lenta y suave (suma de senos con fase al azar)
    t = np.arange(n) / SR; y = np.zeros(n)
    for k in range(4):
        f = speed * (0.5 + rng.random()); y += np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) / (k + 1)
    y /= np.max(np.abs(y)) + 1e-9
    return 1 - depth * 0.5 * (1 - y)


def wind(n, rng, cut_lo=200, cut_hi=900, speed=0.12):
    nz = rng.uniform(-1, 1, n)
    m = slow_lfo(n, rng, speed, 0.9)
    a = bpf(nz, cut_lo, cut_hi) * m
    b = bpf(nz, cut_hi, cut_hi * 2.5) * slow_lfo(n, rng, speed * 1.7, 1.0) * 0.4
    return a + b


def events(n, rng, rate, make):
    out = np.zeros(n); t = 0.0
    while True:
        t += rng.exponential(1 / rate)
        i = int(t * SR)
        if i >= n: break
        e = make(rng); j = min(n, i + len(e)); out[i:j] += e[:j - i]
    return out


def bubble(rng):
    d = rng.uniform(0.05, 0.14); k = int(d * SR); t = np.arange(k) / SR
    f0 = rng.uniform(180, 520); f = f0 * (1 + 2.5 * t / d)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30) * rng.uniform(0.2, 0.6)


def crackle(rng):
    k = int(rng.uniform(0.003, 0.012) * SR)
    return rng.uniform(-1, 1, k) * np.exp(-np.arange(k) / k * 5) * rng.uniform(0.1, 0.5)


def chime(rng):
    k = int(2.5 * SR); t = np.arange(k) / SR
    f = rng.choice([1318.5, 1567.98, 1760.0, 2093.0, 2349.3, 2637.0])
    x = np.sin(2 * np.pi * f * t + 1.2 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 6)) * np.exp(-t * 2.0)
    return x * rng.uniform(0.05, 0.14)


def bird(rng):
    out = []
    for _ in range(rng.integers(2, 6)):
        d = rng.uniform(0.04, 0.11); k = int(d * SR); t = np.arange(k) / SR
        f0 = rng.uniform(2600, 4200); f = f0 + rng.uniform(-1200, 1500) * t / d
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / d) ** 2
        out.append(x); out.append(np.zeros(int(rng.uniform(0.03, 0.09) * SR)))
    return np.concatenate(out) * rng.uniform(0.04, 0.10)


def wave_swell(n, rng):
    # olas: ruido grave que sube y baja cada ~6 s
    t = np.arange(n) / SR; nz = rng.uniform(-1, 1, n)
    swell = np.zeros(n)
    period = LEN / 4  # 4 olas por bucle, así encaja exacto
    for k in range(4):
        c = k * period + rng.uniform(0, 1.5)
        swell += np.exp(-((t - c) % LEN - 1.6) ** 2 / 1.2) + 0.5 * np.exp(-((t - c - 2.6) % LEN - 1.6) ** 2 / 2.5)
    return bpf(nz, 150, 1400) * (0.25 + swell) + bpf(nz, 1400, 5000) * swell * 0.25


def drone(n, rng, base=55.0):
    t = np.arange(n) / SR; x = np.zeros(n)
    for k, (m, g) in enumerate([(1, 0.5), (1.5, 0.25), (2, 0.2), (3.01, 0.08)]):
        x += np.sin(2 * np.pi * base * m * t + 0.3 * np.sin(2 * np.pi * 0.07 * (k + 1) * t)) * g
    return x * slow_lfo(n, rng, 0.08, 0.5) + bpf(rng.uniform(-1, 1, n), 2000, 6000) * 0.03


def rumble(n, rng):
    return lpf(rng.uniform(-1, 1, n), 90) * 6 * slow_lfo(n, rng, 0.2, 0.6)


def make(name, rng):
    n = int((LEN + XF) * SR)
    if name == "viento":       # cielo, futurista: viento suave de altura
        x = wind(n, rng, 180, 800, 0.1)
    elif name == "desierto":   # viento seco con arena
        x = wind(n, rng, 300, 1400, 0.16) * 0.9 + events(n, rng, 25, crackle) * 0.25
    elif name == "lava":       # retumbo grave, burbujas y chasquidos
        x = rumble(n, rng) * 0.8 + events(n, rng, 3.5, bubble) * 0.7 + events(n, rng, 14, crackle) * 0.5 + wind(n, rng, 100, 400, 0.08) * 0.3
    elif name == "agua":       # olas del mar
        x = wave_swell(n, rng)
    elif name == "hielo":      # viento frío y campanitas de cristal
        x = wind(n, rng, 500, 2200, 0.09) * 0.6 + events(n, rng, 0.35, chime)
    elif name == "espacio":    # zumbido espacial
        x = drone(n, rng, 55.0)
    elif name == "bosque":     # brisa y pájaros
        x = wind(n, rng, 250, 1000, 0.1) * 0.8 + events(n, rng, 0.45, bird) * 0.5
    else:
        raise ValueError(name)
    # bucle sin corte: el final se funde con el inicio
    k = int(XF * SR); L = int(LEN * SR)
    y = x[:L].copy(); f = np.linspace(0, 1, k)
    y[:k] = x[:k] * f + x[L:L + k] * (1 - f)
    y *= 0.15 / np.sqrt((y ** 2).mean())
    return np.clip(y, -0.95, 0.95)


NAMES = ["viento", "desierto", "lava", "agua", "hielo", "espacio", "bosque"]

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for nm in sys.argv[2:] or NAMES:
        rng = np.random.default_rng(100 + NAMES.index(nm))
        m = make(nm, rng)
        # estéreo: dos canales algo distintos (retardo corto) para que se sienta amplio
        d = int(0.013 * SR)
        st = np.stack([m, np.roll(m, d)], 1)
        pcm = (st * 32767).astype(np.int16)
        with wave.open(os.path.join(out, "amb_" + nm + ".wav"), "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        print(nm, "ok")
