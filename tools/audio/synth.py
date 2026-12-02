"""Mini synth buat bikin BGM + SFX game MONG (numpy only)."""
import numpy as np
from scipy.signal import lfilter, butter, sosfilt
import random

SR = 32000


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12.0)


NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def n(name):
    """'C4' 'F#3' 'Bb2' -> midi"""
    base = NOTE[name[0]]
    i = 1
    while i < len(name) and name[i] in "#b":
        base += 1 if name[i] == "#" else -1
        i += 1
    octave = int(name[i:])
    return 12 * (octave + 1) + base


def tt(d):
    return np.arange(int(d * SR)) / SR


def adsr(num, a=0.01, d=0.1, s=0.7, r=0.1):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    a_n = max(a_n, 1)
    sus = max(num - a_n - d_n - r_n, 0)
    env = np.concatenate([
        np.linspace(0, 1, a_n, endpoint=False),
        np.linspace(1, s, d_n, endpoint=False),
        np.full(sus, s),
        np.linspace(s, 0, r_n),
    ])
    if len(env) < num:
        env = np.pad(env, (0, num - len(env)))
    return env[:num]


def expdecay(num, tau):
    return np.exp(-np.arange(num) / SR / tau)


def phase(freq, num=None):
    if np.isscalar(freq):
        freq = np.full(num, freq, dtype=float)
    return 2 * np.pi * np.cumsum(freq) / SR


def sine(freq, num=None):
    return np.sin(phase(freq, num))


def saw(freq, num=None):
    p = phase(freq, num) / (2 * np.pi)
    return 2 * (p % 1.0) - 1


def square(freq, num=None, duty=0.5):
    p = phase(freq, num) / (2 * np.pi)
    return np.where((p % 1.0) < duty, 1.0, -1.0)


def tri(freq, num=None):
    p = phase(freq, num) / (2 * np.pi)
    return 2 * np.abs(2 * (p % 1.0) - 1) - 1


def noise(num, seed=None):
    rng = np.random.default_rng(seed)
    return rng.uniform(-1, 1, num)


def lowpass(x, fc, order=2):
    sos = butter(order, min(fc, SR * 0.45) / (SR / 2), btype="low", output="sos")
    return sosfilt(sos, x)


def highpass(x, fc, order=2):
    sos = butter(order, fc / (SR / 2), btype="high", output="sos")
    return sosfilt(sos, x)


def bandpass(x, lo, hi, order=2):
    sos = butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], btype="band", output="sos")
    return sosfilt(sos, x)


def norm(x, peak=0.9):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


# ---------------- instruments (mono arrays) ----------------

def pluck(f, dur, bright=1.0):
    num = int(dur * SR)
    x = sine(f, num) + 0.45 * sine(f * 2, num) * expdecay(num, 0.18) + 0.2 * sine(f * 3, num) * expdecay(num, 0.1)
    x = x * (0.6 + 0.4 * bright)
    return x * expdecay(num, max(dur * 0.45, 0.12)) * adsr(num, 0.003, 0.0, 1.0, 0.03)


def marimba(f, dur):
    num = int(dur * SR)
    x = sine(f, num) * expdecay(num, 0.35) + 0.5 * sine(f * 4, num) * expdecay(num, 0.06) + 0.2 * sine(f * 9.2, num) * expdecay(num, 0.03)
    return x * adsr(num, 0.002, 0.0, 1.0, 0.04)


def bell(f, dur):
    num = int(dur * SR)
    parts = [(1, 1.0, 1.2), (2.76, 0.5, 0.6), (5.4, 0.25, 0.35), (8.93, 0.12, 0.2)]
    x = np.zeros(num)
    for ratio, amp, tau in parts:
        x += amp * sine(f * ratio, num) * expdecay(num, tau * max(dur, 0.4))
    return x * adsr(num, 0.002, 0.0, 1.0, 0.05)


def musicbox(f, dur):
    num = int(dur * SR)
    x = sine(f, num) * expdecay(num, 0.9) + 0.4 * sine(f * 3, num) * expdecay(num, 0.25) + 0.15 * sine(f * 6.01, num) * expdecay(num, 0.12)
    return x * adsr(num, 0.002, 0.0, 1.0, 0.08)


def harp(f, dur):
    num = int(dur * SR)
    x = sine(f, num) * expdecay(num, 0.8) + 0.35 * sine(f * 2, num) * expdecay(num, 0.45) + 0.15 * sine(f * 3, num) * expdecay(num, 0.25)
    return x * adsr(num, 0.004, 0.0, 1.0, 0.1)


def pad(f, dur, bright=2200):
    num = int(dur * SR)
    x = np.zeros(num)
    for det in (-0.007, 0.0, 0.007):
        x += saw(f * (1 + det), num)
    x = lowpass(x / 3, bright)
    return x * adsr(num, min(0.6, dur * 0.35), 0.1, 0.85, min(0.7, dur * 0.4))


def bass(f, dur, kind="sine"):
    num = int(dur * SR)
    if kind == "saw":
        x = lowpass(saw(f, num), 500) * 0.9 + 0.5 * sine(f, num)
        return x * adsr(num, 0.004, 0.08, 0.7, 0.05)
    x = sine(f, num) + 0.35 * sine(f * 2, num) * expdecay(num, 0.12)
    return x * adsr(num, 0.005, 0.1, 0.75, 0.06)


def lead(f, dur, kind="square", vib=5.0, vib_depth=0.004):
    num = int(dur * SR)
    t = np.arange(num) / SR
    fr = f * (1 + vib_depth * np.sin(2 * np.pi * vib * t) * np.minimum(t / 0.25, 1.0))
    if kind == "saw":
        x = lowpass(saw(fr, num), 3500)
    elif kind == "tri":
        x = tri(fr, num)
    else:
        x = lowpass(square(fr, num, 0.4), 3000)
    return x * adsr(num, 0.01, 0.08, 0.75, 0.08)


def flute(f, dur):
    num = int(dur * SR)
    t = np.arange(num) / SR
    fr = f * (1 + 0.003 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(t / 0.3, 1.0))
    x = sine(fr, num) + 0.25 * sine(fr * 2, num) + 0.06 * noise(num, 5) * np.minimum(t / 0.05, 1.0)
    return x * adsr(num, 0.04, 0.05, 0.85, 0.1)


def kick(dur=0.28, f0=140, f1=42):
    num = int(dur * SR)
    t = np.arange(num) / SR
    fr = f1 + (f0 - f1) * np.exp(-t * 28)
    return sine(fr, num) * expdecay(num, 0.11) * 1.1


def tom(f=110, dur=0.35):
    num = int(dur * SR)
    t = np.arange(num) / SR
    fr = f * (1 + 0.6 * np.exp(-t * 25))
    x = sine(fr, num) * expdecay(num, 0.14) + 0.15 * lowpass(noise(num, 3), 900) * expdecay(num, 0.03)
    return x


def snare(dur=0.22):
    num = int(dur * SR)
    t = np.arange(num) / SR
    x = highpass(noise(num, 7), 1200) * expdecay(num, 0.07) + 0.5 * sine(190 * (1 + 0.3 * np.exp(-t * 30)), num) * expdecay(num, 0.05)
    return x


def clap(dur=0.2):
    num = int(dur * SR)
    x = bandpass(noise(num, 11), 900, 3500) * expdecay(num, 0.05)
    for off in (0.0, 0.012, 0.024):
        o = int(off * SR)
        x[o:] += 0.0
    return x


def hat(dur=0.06, open_=False):
    d = 0.22 if open_ else dur
    num = int(d * SR)
    return highpass(noise(num, 13), 6500) * expdecay(num, 0.09 if open_ else 0.015)


def shaker(dur=0.09):
    num = int(dur * SR)
    return bandpass(noise(num, 17), 4000, 12000) * adsr(num, 0.02, 0.02, 0.4, 0.04) * 0.7


# ---------------- effects ----------------

def delay(x, time_s, fb=0.35, mix=0.35, taps=4):
    d = int(time_s * SR)
    out = x.copy()
    cur = x
    for i in range(1, taps + 1):
        cur = np.concatenate([np.zeros(d), cur])[: len(x)] * fb
        out += cur * mix / (i ** 0.2)
    return out


def reverb(x, mix=0.25, size=1.0):
    """Schroeder kecil. x mono."""
    combs = [(0.0297, 0.77), (0.0371, 0.75), (0.0411, 0.73), (0.0437, 0.71)]
    wet = np.zeros_like(x)
    for dly, g in combs:
        d = int(dly * size * SR)
        a = np.zeros(d + 1)
        a[0] = 1.0
        a[d] = -g
        wet += lfilter([1.0], a, x)
    wet /= len(combs)
    for dly, g in [(0.005, 0.7), (0.0017, 0.7)]:
        d = int(dly * SR)
        b = np.zeros(d + 1)
        b[0] = -g
        b[d] = 1.0
        a = np.zeros(d + 1)
        a[0] = 1.0
        a[d] = -g
        wet = lfilter(b, a, wet)
    wet = lowpass(wet, 5000, 1)
    return x * (1 - mix * 0.5) + wet * mix


def loop_fx(stereo, fn):
    """Terapkan efek ke buffer yang akan di-loop, tanpa sambungan terdengar:
    ulang 3x, proses, ambil bagian tengah."""
    L = stereo.shape[0]
    out = np.zeros_like(stereo)
    for ch in range(stereo.shape[1]):
        triple = np.concatenate([stereo[:, ch]] * 3)
        out[:, ch] = fn(triple)[L:2 * L]
    return out


# ---------------- sequencer ----------------

class Track:
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.bpm = bpm
        self.spb = 60.0 / bpm
        self.beats = bars * beats_per_bar
        self.L = int(self.beats * self.spb * SR)
        self.buf = np.zeros((self.L, 2))

    def put(self, sig, start_beat, pan=0.0, gain=1.0):
        s = int(round(start_beat * self.spb * SR))
        left = gain * np.cos((pan + 1) * np.pi / 4)
        right = gain * np.sin((pan + 1) * np.pi / 4)
        e = s + len(sig)
        if s >= self.L:
            s -= self.L
            e -= self.L
        if e <= self.L:
            self.buf[s:e, 0] += sig * left
            self.buf[s:e, 1] += sig * right
        else:  # wrap -> loop mulus
            k = self.L - s
            self.buf[s:, 0] += sig[:k] * left
            self.buf[s:, 1] += sig[:k] * right
            rest = min(len(sig) - k, self.L)
            self.buf[:rest, 0] += sig[k:k + rest] * left
            self.buf[:rest, 1] += sig[k:k + rest] * right

    def note(self, inst, beat, dur_beats, m, gain=1.0, pan=0.0, **kw):
        sig = inst(midi(m), dur_beats * self.spb, **kw)
        self.put(sig, beat, pan, gain)

    def hit(self, sig, beat, gain=1.0, pan=0.0):
        self.put(sig, beat, pan, gain)


def chord_tones(root_name, kind):
    r = n(root_name)
    sets = {
        "m": (0, 3, 7), "M": (0, 4, 7), "m7": (0, 3, 7, 10), "M7": (0, 4, 7, 11),
        "7": (0, 4, 7, 10), "sus2": (0, 2, 7), "add9": (0, 4, 7, 14), "dim": (0, 3, 6),
    }
    return [r + i for i in sets[kind]]


def gen_melody(chords, scale_notes, seed, bars, density=0.6, lo=60, hi=79, rests=0.18, steps_per_bar=8):
    """Melodi sederhana: bergerak stepwise dalam skala, nada kuat ke chord tone."""
    rng = random.Random(seed)
    notes = []
    scale = sorted([m for m in scale_notes if lo <= m <= hi])
    idx = len(scale) // 2
    for bar in range(bars):
        ch = chords[bar % len(chords)]
        tones = [m % 12 for m in ch]
        step = 0
        while step < steps_per_bar:
            length = rng.choice([1, 1, 2, 2, 2, 3, 4]) if density < 0.8 else rng.choice([1, 1, 1, 2, 2])
            length = min(length, steps_per_bar - step)
            if rng.random() < rests and step != 0:
                step += length
                continue
            move = rng.choice([-2, -1, -1, 0, 1, 1, 2])
            idx = max(0, min(len(scale) - 1, idx + move))
            if step % 4 == 0:  # tekanan kuat -> chord tone terdekat
                cands = [i for i, m in enumerate(scale) if m % 12 in tones]
                if cands:
                    idx = min(cands, key=lambda i: abs(i - idx))
            notes.append((bar * steps_per_bar + step, length, scale[idx]))
            step += length
    return notes


def scale_set(root, kind):
    pats = {
        "minor": [0, 2, 3, 5, 7, 8, 10],
        "major": [0, 2, 4, 5, 7, 9, 11],
        "pent_minor": [0, 3, 5, 7, 10],
        "pent_major": [0, 2, 4, 7, 9],
        "dorian": [0, 2, 3, 5, 7, 9, 10],
    }
    r = n(root + "4") % 12
    return [m for m in range(24, 100) if (m - r) % 12 in pats[kind]]


def to_stereo_16(buf, peak=0.85):
    m = np.max(np.abs(buf))
    if m > 0:
        buf = buf * (peak / m)
    return (np.clip(buf, -1, 1) * 32767).astype(np.int16)


def write_wav(path, data, sr=SR):
    import wave
    data = np.asarray(data)
    if data.dtype != np.int16:
        data = to_stereo_16(data)
    ch = 1 if data.ndim == 1 else data.shape[1]
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
