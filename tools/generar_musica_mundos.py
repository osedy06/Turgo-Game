# Música de fondo ORIGINAL por mundo para Turbo Chaos 3D (sintetizada, sin samples de terceros).
# Uso: python3 tools/generar_musica_mundos.py <carpeta_salida> [estilo ...]
# Escribe <estilo>.wav; luego se convierten a .ogg con ffmpeg (ver tools/generar_audio.sh).
import numpy as np, sys, wave, os
from scipy.signal import lfilter

SR = 44100


def mtof(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def lpf(x, cut):
    a = 1 - np.exp(-2 * np.pi * cut / SR)
    return lfilter([a], [1, -(1 - a)], x)


def hpf(x, cut):
    return x - lpf(x, cut)


def env(n, a=0.005, d=0.1, s=0.6, r=0.1):
    e = np.ones(n) * s
    na = min(n, int(a * SR)); nd = min(n - na, int(d * SR)); nr = min(n, int(r * SR))
    if na > 0: e[:na] = np.linspace(0, 1, na)
    if nd > 0: e[na:na + nd] = np.linspace(1, s, nd)
    if nr > 0: e[-nr:] *= np.linspace(1, 0, nr)
    return e


def saw(f, n, det=0.0):
    t = np.arange(n) / SR
    return 2 * ((t * f * (1 + det)) % 1) - 1


def sqr(f, n, pw=0.5):
    t = np.arange(n) / SR
    return np.where((t * f) % 1 < pw, 1.0, -1.0)


def sine(f, n):
    return np.sin(2 * np.pi * f * np.arange(n) / SR)


def tri(f, n):
    t = np.arange(n) / SR
    return 2 * np.abs(2 * ((t * f) % 1) - 1) - 1


# ---------- timbres ----------
def t_pluck(f, n, rng):
    # cuerda pulsada (Karplus-Strong simplificado)
    p = max(2, int(SR / f)); buf = rng.uniform(-1, 1, p); out = np.zeros(n)
    for i in range(0, n, p):
        k = min(p, n - i); out[i:i + k] = buf[:k]
        buf = 0.5 * (buf + np.roll(buf, 1)) * 0.996
    return out


def t_bell(f, n, rng):
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * f * t + 1.8 * np.sin(2 * np.pi * f * 3.5 * t) * np.exp(-t * 4)) * np.exp(-t * 3.2))


def t_epiano(f, n, rng):
    t = np.arange(n) / SR
    return np.sin(2 * np.pi * f * t + 0.9 * np.sin(2 * np.pi * f * t) * np.exp(-t * 5)) * np.exp(-t * 2.2)


def t_lead(f, n, rng):
    return sqr(f, n, 0.5) * 0.6 + saw(f, n, 0.004) * 0.4


def t_saw(f, n, rng):
    return saw(f, n) * 0.6 + saw(f, n, 0.007) * 0.4


def t_flute(f, n, rng):
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t * 3)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    return np.sin(ph) * 0.8 + 0.2 * np.sin(2 * ph) + lpf(rng.uniform(-1, 1, n), 2500) * 0.08


TIMBRES = {"pluck": t_pluck, "bell": t_bell, "epiano": t_epiano, "lead": t_lead, "saw": t_saw, "flute": t_flute}


# ---------- estilos ----------
# prog: (raíz, acorde) por compás; scale: notas para la melodía (MIDI); drums: patrón
STYLES = {
    # Menú: tranquilo, piano eléctrico, ritmo suave
    "menu": dict(bpm=92, seed=11, bars=24, swing=0.12,
                 prog=[(50, [62, 65, 69, 72]), (55, [62, 65, 67, 71]), (48, [60, 64, 67, 71]), (57, [61, 64, 67, 69])],
                 scale=[62, 64, 65, 67, 69, 72, 74, 76], lead="epiano", lead_cut=2600, lead_gain=0.13,
                 pad_cut=900, pad_gain=0.05, bass="round", bass_cut=500, drums="soft", density=0.45, sections=(2, 10, 18, 22)),
    # Desierto: escala frigia dominante, cuerda pulsada, percusión de manos
    "desierto": dict(bpm=112, seed=23, bars=32, swing=0.0,
                     prog=[(52, [52, 56, 59]), (53, [53, 57, 60]), (52, [52, 56, 59]), (50, [50, 53, 57])],
                     scale=[64, 65, 68, 69, 71, 72, 74, 76], lead="pluck", lead_cut=4200, lead_gain=0.17,
                     pad_cut=700, pad_gain=0.045, bass="pulse", bass_cut=650, drums="tribal", density=0.7, sections=(4, 12, 20, 28)),
    # Lava: oscuro y rápido, bajo distorsionado
    "lava": dict(bpm=146, seed=37, bars=40, swing=0.0,
                 prog=[(45, [57, 60, 64]), (45, [57, 60, 64]), (41, [53, 57, 60]), (44, [56, 59, 63])],
                 scale=[57, 59, 60, 62, 64, 65, 68, 69], lead="saw", lead_cut=2400, lead_gain=0.10,
                 pad_cut=800, pad_gain=0.05, bass="dist", bass_cut=900, drums="hard", density=0.8, sections=(4, 14, 24, 36)),
    # Hielo / nieve: campanas brillantes, aire frío
    "hielo": dict(bpm=124, seed=41, bars=32, swing=0.0,
                  prog=[(53, [65, 69, 72, 76]), (55, [67, 71, 74, 76]), (52, [64, 67, 71, 74]), (57, [64, 69, 72, 76])],
                  scale=[69, 71, 72, 74, 76, 79, 81, 84], lead="bell", lead_cut=6000, lead_gain=0.12,
                  pad_cut=2200, pad_gain=0.05, bass="round", bass_cut=600, drums="house", density=0.6, sections=(4, 12, 20, 28)),
    # Espacio / futurista: synthwave con arpegios
    "espacio": dict(bpm=100, seed=53, bars=32, swing=0.0,
                    prog=[(45, [57, 60, 64, 67]), (41, [57, 60, 65]), (48, [55, 60, 64]), (43, [55, 59, 62])],
                    scale=[69, 71, 72, 74, 76, 79, 81], lead="lead", lead_cut=3000, lead_gain=0.09,
                    pad_cut=1500, pad_gain=0.07, bass="octave", bass_cut=800, drums="synthwave", density=0.65, sections=(4, 12, 20, 28)),
    # Bosque / hierba: alegre, funky, flauta
    "bosque": dict(bpm=118, seed=67, bars=32, swing=0.08,
                   prog=[(55, [67, 71, 74]), (52, [64, 67, 71]), (48, [64, 67, 72]), (50, [62, 66, 69])],
                   scale=[67, 69, 71, 74, 76, 79, 81], lead="flute", lead_cut=5000, lead_gain=0.13,
                   pad_cut=1200, pad_gain=0.04, bass="funk", bass_cut=900, drums="funk", density=0.6, sections=(4, 12, 20, 28)),
}


def render(name, st):
    rng = np.random.default_rng(st["seed"])
    bpm = st["bpm"]; beat = 60 / bpm; bar = 4 * beat; bars = st["bars"]
    N = int(SR * bars * bar) + SR
    L = np.zeros(N); R = np.zeros(N)
    s1, s2, s3, s4 = st["sections"]

    def sec(b):
        return "intro" if b < s1 else ("A" if b < s2 else ("B" if b < s3 else ("A2" if b < s4 else "out")))

    def add(sig, t, pan=0.0, g=1.0, buf=None):
        i = int(t * SR); j = min(N, i + len(sig))
        if j <= i: return
        s = sig[:j - i] * g
        if buf is not None:
            buf[i:j] += s; return
        L[i:j] += s * (1 - pan) * 0.7; R[i:j] += s * (1 + pan) * 0.7

    def sw(k):  # swing en semicorcheas impares
        return (st["swing"] * beat / 4) if k % 2 == 1 else 0.0

    # ---- batería ----
    def kick(hard=False):
        n = int(0.35 * SR); t = np.arange(n) / SR
        f = 45 + (140 if hard else 105) * np.exp(-t * 28)
        x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7) * 1.1
        return np.tanh(x * 2.2) / 1.2 if hard else x

    def snare():
        n = int(0.22 * SR); t = np.arange(n) / SR
        return (hpf(lpf(rng.uniform(-1, 1, n), 6000), 900) * np.exp(-t * 18) * 0.5 + sine(190, n) * np.exp(-t * 30) * 0.4)

    def clap():
        n = int(0.25 * SR); t = np.arange(n) / SR; nz = rng.uniform(-1, 1, n)
        e = np.exp(-t * 22) + 0.6 * np.exp(-np.maximum(t - 0.012, 0) * 30) * (t > 0.012)
        return lpf(nz, 3500) * e * 0.5

    def hat(o=False):
        n = int((0.18 if o else 0.05) * SR); t = np.arange(n) / SR
        return hpf(rng.uniform(-1, 1, n), 7000) * np.exp(-t * (18 if o else 70)) * 0.2

    def tom(f):
        n = int(0.3 * SR); t = np.arange(n) / SR
        ff = f * (1 + 0.5 * np.exp(-t * 20))
        return np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 9) * 0.6

    def shaker():
        n = int(0.07 * SR); t = np.arange(n) / SR
        return hpf(rng.uniform(-1, 1, n), 5000) * np.sin(np.pi * t / t[-1]) * 0.07

    K = kick(st["drums"] in ("hard",)); S = snare(); C = clap(); H = hat(); HO = hat(True)
    T1 = tom(110); T2 = tom(160); T3 = tom(80); SH = shaker()
    dr = st["drums"]

    pad = np.zeros(N); bass = np.zeros(N); lead = np.zeros(N); pump = np.ones(N)
    for b in range(bars * 4):
        i = int(b * beat * SR); n = int(beat * SR)
        seg = np.linspace(0, 1, n); m = min(n, N - i)
        pump[i:i + m] = np.minimum(1, 0.35 + seg * 2.0)[:m]

    # motivo de melodía: 2 compases de 8 corcheas, con variación
    scale = st["scale"]
    motif = []
    deg = int(len(scale) / 2)
    for k in range(16):
        if rng.random() < st["density"] or k % 4 == 0:
            deg = int(np.clip(deg + rng.choice([-2, -1, -1, 0, 1, 1, 2, 3]), 0, len(scale) - 1))
            ln = rng.choice([1, 1, 2, 2, 3])
            motif.append((k, deg, ln))
    motif2 = [(k, int(np.clip(d + rng.choice([0, 0, 1, -1, 2]), 0, len(scale) - 1)), ln) for k, d, ln in motif]
    timbre = TIMBRES[st["lead"]]

    for b in range(bars):
        s = sec(b); root, ch = st["prog"][b % len(st["prog"])]; t0 = b * bar
        full = s in ("A", "B", "A2")
        # --- batería por estilo ---
        for q in range(4):
            tq = t0 + q * beat
            if dr == "soft":
                if s != "intro":
                    if q in (0, 2): add(K, tq + (beat * 0.5 if q == 2 and b % 2 else 0), 0, 0.6)
                    if q in (1, 3): add(S, tq, 0.05, 0.35)
                    for h in range(2): add(H, tq + h * beat / 2 + sw(h), -0.3, 0.35)
            elif dr == "tribal":
                if s != "intro" or q == 0: add(K, tq, 0, 0.7)
                pat = [T1, None, T2, T1, None, T2, T3, None]
                if s != "intro":
                    for h in range(2):
                        x = pat[(q * 2 + h) % 8]
                        if x is not None: add(x, tq + h * beat / 2, 0.35 * (1 if h else -1), 0.7)
                for h in range(4): add(SH, tq + h * beat / 4, 0.4, 0.8 if h % 2 else 0.5)
                if full and q == 3: add(C, tq, 0, 0.6)
            elif dr == "hard":
                if s != "intro" or q % 2 == 0: add(K, tq, 0, 0.95)
                if s == "B": add(K, tq + beat / 2, 0, 0.6)
                if q in (1, 3) and s != "intro": add(S, tq, 0, 0.75); add(C, tq, 0, 0.5)
                if s != "intro":
                    for h in range(2): add(HO if h else H, tq + h * beat / 2, -0.3, 0.55)
            elif dr == "house":
                add(K, tq, 0, 0.9 if s != "intro" else 0.5)
                if s != "intro": add(HO, tq + beat / 2, 0.3, 0.7)
                if q in (1, 3) and s != "intro": add(C, tq, 0.05, 0.8)
                if full:
                    for h in range(4): add(H, tq + h * beat / 4, -0.3, 0.3 + 0.25 * (h % 2))
            elif dr == "synthwave":
                if s != "intro" or q == 0: add(K, tq, 0, 0.85)
                if q in (1, 3) and s != "intro": add(S, tq, 0, 0.8)
                if s != "intro":
                    for h in range(2): add(H, tq + h * beat / 2, -0.25, 0.45)
            elif dr == "funk":
                kpat = {0: [0], 1: [3], 2: [2], 3: [1]}
                if s != "intro" or q == 0:
                    for k in kpat[q]: add(K, tq + k * beat / 4, 0, 0.8)
                if q in (1, 3) and s != "intro": add(S, tq, 0, 0.7)
                if s != "intro":
                    for h in range(4): add(H, tq + h * beat / 4 + sw(h), -0.3, 0.3 + 0.2 * (h % 2))
        # fill al final de cada 8 compases
        if b % 8 == 7 and s != "out":
            for k in range(4):
                add(T1 if k % 2 else T2, t0 + 3 * beat + k * beat / 4, 0.2, 0.55)
        # --- pad ---
        n = int(bar * SR); i = int(t0 * SR); p = np.zeros(n)
        for m_ in ch:
            for d in (-0.006, 0, 0.007): p += saw(mtof(m_), n, d)
        p = lpf(p, st["pad_cut"] * (1.4 if s == "B" else 1.0)) * env(n, 0.08, 0.2, 0.8, 0.12) * st["pad_gain"]
        if dr == "synthwave" and full:  # pad "gated"
            gate = np.tile(np.concatenate([np.ones(int(beat / 4 * SR * 0.7)), np.zeros(int(beat / 4 * SR) - int(beat / 4 * SR * 0.7))]), 17)[:n]
            p *= 0.4 + 0.6 * gate
        add(p, t0, buf=pad)
        # --- bajo ---
        if s != "intro" or b >= s1 - 2:
            bt = st["bass"]; f0 = mtof(root - 12)
            hits = {"round": [0, 6, 8, 14], "pulse": [0, 3, 6, 8, 11, 14], "dist": list(range(16)),
                    "octave": list(range(0, 16, 2)), "funk": [0, 3, 6, 7, 10, 12, 14]}[bt]
            for k in hits:
                nn = int(beat / 4 * SR * (1.9 if bt == "round" else 0.9))
                f = f0 * (2 if (bt == "octave" and k % 4 == 2) or (bt == "funk" and k in (7, 14)) else 1)
                if bt == "round":
                    x = sine(f, nn) + 0.3 * tri(f * 2, nn)
                elif bt == "dist":
                    x = np.tanh((saw(f, nn) + saw(f, nn, 0.01)) * 3) * 0.8
                else:
                    x = saw(f, nn) + 0.5 * sqr(f, nn)
                x = lpf(x, st["bass_cut"] * (1 + 0.3 * (k % 3))) * env(nn, 0.003, 0.06, 0.55, 0.02) * 0.22
                add(x, t0 + k * beat / 4 + sw(k), buf=bass)
        # --- melodía ---
        if s in ("A", "B", "A2") and not (s == "A" and b < s1 + 2):
            mt = motif if s != "B" else motif2
            half = (b % 2) * 8
            for k, d, ln in mt:
                if half <= k < half + 8:
                    note = scale[d] + (12 if (s == "B" and st["lead"] in ("bell", "pluck")) else 0)
                    nn = int(ln * beat / 2 * SR * 0.95)
                    x = timbre(mtof(note), nn, rng)
                    x = lpf(x, st["lead_cut"]) * env(nn, 0.004, 0.08, 0.6, 0.05) * st["lead_gain"]
                    add(x, t0 + (k - half) * beat / 2 + sw(k * 2), buf=lead)
        # arpegio de acorde en B (espacio/hielo/lava)
        if s == "B" and st["lead"] in ("lead", "bell", "saw"):
            notes = ch + [ch[0] + 12]
            for k in range(16):
                m_ = notes[[0, 1, 2, 3, 2, 1, 2, 3][k % 8] % len(notes)] + 12
                nn = int(beat / 4 * SR * 0.9)
                x = lpf(sqr(mtof(m_), nn, 0.3), 2800) * env(nn, 0.002, 0.05, 0.3, 0.03) * 0.045
                add(x, t0 + k * beat / 4, 0.4 if k % 2 else -0.4)
        # subida antes de B y de A2
        if b in (s2 - 1, s3 - 1):
            n = int(bar * SR); t = np.arange(n) / SR; nz = rng.uniform(-1, 1, n); lo = lpf(nz, 900)
            add((lo * (1 - t / bar) + (nz - lo) * (t / bar)) * (t / bar) ** 2 * 0.18, t0)

    mixc = (pad + bass) * pump
    L += mixc * 0.85 + lead * 0.8; R += mixc * 0.85 + lead * 0.9
    d = int(beat * 0.75 * SR)
    R[d:] += lead[:-d] * 0.3; L[d:] += lead[:-d] * 0.22
    # final con fundido: así encadena bien con la siguiente canción
    end = int(bars * bar * SR) + int(0.8 * SR)
    fade = int(2.5 * SR)
    L = L[:end]; R = R[:end]
    L[-fade:] *= np.linspace(1, 0, fade); R[-fade:] *= np.linspace(1, 0, fade)
    stt = np.stack([L, R], 1)
    # todas las canciones al mismo volumen (RMS ~ -14 dB) con limitador suave
    stt *= 0.2 / np.sqrt((stt ** 2).mean())
    stt = np.tanh(stt * 1.1) / 1.1
    stt *= 0.2 / np.sqrt((stt ** 2).mean())
    stt = np.clip(stt, -0.95, 0.95)
    return stt


def write_wav(path, stt):
    pcm = (np.clip(stt, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())


if __name__ == "__main__":
    out = sys.argv[1]
    names = sys.argv[2:] or list(STYLES.keys())
    os.makedirs(out, exist_ok=True)
    for nm in names:
        s = render(nm, STYLES[nm])
        write_wav(os.path.join(out, nm + ".wav"), s)
        print(nm, round(len(s) / SR, 1), "s")
