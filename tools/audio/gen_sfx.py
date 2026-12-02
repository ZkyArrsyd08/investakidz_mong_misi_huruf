import os, sys, subprocess, random
import numpy as np
from synth import *

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/sfx"
os.makedirs(OUT, exist_ok=True)


def sweep(f0, f1, dur, wave=sine, curve="exp"):
    num = int(dur * SR)
    t = np.linspace(0, 1, num)
    if curve == "exp":
        fr = f0 * (f1 / f0) ** t
    else:
        fr = f0 + (f1 - f0) * t
    return wave(fr, num)


def save(name, sig, peak=0.85, fade=0.004):
    sig = norm(np.asarray(sig, dtype=float), peak)
    f = int(fade * SR)
    if f > 0 and len(sig) > 2 * f:
        sig[-f:] *= np.linspace(1, 0, f)
    write_wav(os.path.join(OUT, name + ".wav"), to_stereo_16(sig, peak))


def mix(*parts, length=None):
    L = length or max(int(s_ + len(p)) for s_, p in parts)
    out = np.zeros(L)
    for s_, p in parts:
        s = int(s_)
        e = min(s + len(p), L)
        out[s:e] += p[: e - s]
    return out


def at(sec):
    return int(sec * SR)


# ------------------------------------------------------------- UI
def ui():
    num = at(0.09)
    save("ui_click", sweep(520, 880, 0.09) * expdecay(num, 0.03) * adsr(num, 0.002, 0, 1, 0.02) + 0.3 * highpass(noise(num, 1), 3000) * expdecay(num, 0.006))
    num = at(0.05)
    save("ui_hover", sine(1500, num) * expdecay(num, 0.015) * adsr(num, 0.002, 0, 1, 0.01), 0.5)
    a = sweep(700, 420, 0.1) * expdecay(at(0.1), 0.05)
    b = sweep(520, 300, 0.12) * expdecay(at(0.12), 0.06)
    save("ui_back", mix((0, a), (at(0.07), b)))
    num = at(0.28)
    x = sweep(300, 900, 0.28) * adsr(num, 0.005, 0.1, 0.4, 0.1) + 0.4 * sweep(600, 1800, 0.28) * expdecay(num, 0.1)
    save("ui_open", x)
    save("ui_close", sweep(900, 300, 0.22) * adsr(at(0.22), 0.004, 0.06, 0.4, 0.08))
    # tombol MULAI: whoosh + chime
    w = bandpass(noise(at(0.6), 2), 300, 4000) * np.sin(np.linspace(0, np.pi, at(0.6))) ** 2 * 0.5
    parts = [(0, w)]
    for i, m in enumerate([n("C5"), n("E5"), n("G5"), n("C6")]):
        parts.append((at(0.12 + i * 0.1), bell(midi(m), 0.6) * 0.8))
    save("ui_start", mix(*parts))
    num = at(0.6)
    t = np.linspace(0, 1, num)
    wh = bandpass(noise(num, 4), 200, 6000) * np.sin(t * np.pi) ** 1.5
    wh = lowpass(wh, 600) * (1 - np.sin(t * np.pi)) + lowpass(wh, 5000) * np.sin(t * np.pi)
    save("whoosh", wh)
    num = at(0.22)
    pg = bandpass(noise(num, 5), 1500, 7000) * np.sin(np.linspace(0, np.pi, num)) ** 1.5
    save("page", pg, 0.5)
    # mic
    save("mic_on", mix((0, bell(midi(n("E6")), 0.25)), (at(0.08), bell(midi(n("A6")), 0.3))), 0.7)
    save("mic_off", mix((0, bell(midi(n("A6")), 0.25)), (at(0.08), bell(midi(n("E6")), 0.3))), 0.7)
    # interaksi / NPC
    save("npc_hello", mix((0, bell(midi(n("G5")), 0.5)), (at(0.14), bell(midi(n("C6")), 0.7))), 0.7)
    num = at(0.1)
    save("prompt", sweep(800, 1300, 0.1) * adsr(num, 0.003, 0.02, 0.6, 0.04), 0.5)
    # tile huruf
    num = at(0.08)
    tp = sine(300, num) * expdecay(num, 0.02) + 0.5 * highpass(noise(num, 6), 2500) * expdecay(num, 0.008)
    save("tile_place", tp, 0.8)
    num = at(0.14)
    save("tile_pop", sweep(400, 1000, 0.14) * expdecay(num, 0.05))


# ------------------------------------------------------------- Player
def player():
    # langkah
    num = at(0.06)
    save("step", lowpass(noise(num, 8), 900) * expdecay(num, 0.014) + 0.4 * sine(110, num) * expdecay(num, 0.02), 0.55)
    # mendarat
    num = at(0.16)
    t = np.arange(num) / SR
    save("land", sine(130 * (1 - 0.5 * t / 0.16), num) * expdecay(num, 0.05) + 0.6 * lowpass(noise(num, 9), 700) * expdecay(num, 0.03), 0.8)
    # injak musuh: squish
    num = at(0.2)
    sq = sweep(520, 140, 0.2) * expdecay(num, 0.07) + 0.5 * lowpass(noise(num, 10), 1500) * expdecay(num, 0.02)
    save("stomp", sq)
    # musuh kalah: pop kartun
    pop = sweep(250, 900, 0.18) * expdecay(at(0.18), 0.06)
    sp = [(at(0.12), bell(midi(n("E6")), 0.35) * 0.6), (at(0.2), bell(midi(n("A6")), 0.35) * 0.5)]
    save("enemy_pop", mix((0, pop), *sp))
    # kena / mati: wah turun
    num = at(0.7)
    t = np.arange(num) / SR
    fr = 520 * (150 / 520) ** (t / 0.7) * (1 + 0.03 * np.sin(2 * np.pi * 9 * t))
    hurt = lowpass(saw(fr, num), 1800) * adsr(num, 0.01, 0.1, 0.7, 0.3)
    save("hurt", hurt * 0.9 + 0.4 * sine(fr, num) * adsr(num, 0.01, 0.1, 0.7, 0.3))
    # respawn: shimmer naik
    parts = []
    for i, nm in enumerate(["C5", "E5", "G5", "C6", "E6"]):
        parts.append((at(i * 0.07), bell(midi(n(nm)), 0.5) * 0.7))
    save("respawn", mix(*parts))
    # boing mushroom / bounce
    num = at(0.45)
    t = np.arange(num) / SR
    fr = (260 + 520 * np.exp(-t * 6)) * (1 + 0.12 * np.sin(2 * np.pi * 14 * t))
    save("bounce", sine(fr, num) * expdecay(num, 0.18) * adsr(num, 0.003, 0, 1, 0.05) + 0.2 * sine(fr * 2, num) * expdecay(num, 0.1))
    # pukul blok
    num = at(0.25)
    th = sine(90, num) * expdecay(num, 0.06) + 0.5 * lowpass(noise(num, 12), 1200) * expdecay(num, 0.02)
    save("block_hit", mix((0, th), (at(0.03), bell(midi(n("A5")), 0.3) * 0.6)))
    # item pop (pisang keluar blok)
    num = at(0.2)
    save("item_pop", sweep(300, 1000, 0.2) * adsr(num, 0.003, 0.05, 0.5, 0.08) + 0.3 * sweep(600, 2000, 0.2) * expdecay(num, 0.05))
    # huruf: chime magis
    parts = []
    for i, nm in enumerate(["E5", "G5", "B5", "E6"]):
        parts.append((at(i * 0.07), bell(midi(n(nm)), 0.7) * 0.8))
    sp = highpass(noise(at(0.6), 14), 6000) * expdecay(at(0.6), 0.2) * 0.25
    save("letter", mix(*parts, (at(0.1), sp)))
    # puff debu
    num = at(0.12)
    save("dust", bandpass(noise(num, 15), 300, 2500) * adsr(num, 0.01, 0.02, 0.5, 0.06), 0.35)
    # hati bertambah / nyawa
    save("heart", mix((0, bell(midi(n("C6")), 0.3)), (at(0.1), bell(midi(n("G6")), 0.4))), 0.7)
    # kalah (game over) - sedih
    parts = []
    for i, nm in enumerate(["G4", "E4", "D4", "C4"]):
        parts.append((at(i * 0.24), flute(midi(n(nm)), 0.5) * 0.9))
    save("lose", mix(*parts))
    # confetti pop
    num = at(0.5)
    pp = sweep(200, 90, 0.12) * expdecay(at(0.12), 0.05)
    pp = np.pad(pp, (0, num - len(pp)))
    sp = highpass(noise(num, 16), 5000) * expdecay(num, 0.18) * 0.4
    save("confetti", pp * 0.8 + sp)
    # fanfare level selesai (lebih ramai dari sfx_win)
    parts = []
    for i, (nm, dd) in enumerate([("C5", 0.16), ("E5", 0.16), ("G5", 0.16), ("C6", 0.5), ("G5", 0.14), ("C6", 0.9)]):
        st = [0, 0.16, 0.32, 0.5, 0.78, 0.94][i]
        parts.append((at(st), lead(midi(n(nm)), dd + 0.15, "square", 5, 0.002) * 0.45))
        parts.append((at(st), bell(midi(n(nm)) * 2 if False else midi(n(nm)) * 2, dd + 0.4) * 0.35))
    save("fanfare", mix(*parts))
    # jingle level mulai
    parts = []
    for i, nm in enumerate(["G4", "C5", "E5", "G5"]):
        parts.append((at(i * 0.11), pluck(midi(n(nm)), 0.5) * 0.9))
    parts.append((at(0.45), bell(midi(n("C6")), 1.0) * 0.7))
    save("level_start", mix(*parts))
    # sparkle generik
    num = at(0.5)
    sp = np.zeros(num)
    rng = random.Random(3)
    for i in range(7):
        st = rng.uniform(0, 0.3)
        sp = mix((0, sp), (at(st), bell(midi(rng.choice([n("E6"), n("G6"), n("B6"), n("D7")])), 0.2) * 0.4), length=num)
    save("sparkle", sp, 0.6)


# ------------------------------------------------------------- Musuh & lingkungan
def world():
    # kelelawar
    flap = []
    for st in (0.0, 0.14):
        num = at(0.12)
        f = lowpass(noise(num, int(st * 100)), 1200) * np.sin(np.linspace(0, np.pi, num))
        flap.append((at(st), f))
    save("bat_flap", mix(*flap), 0.45)
    num = at(0.32)
    t = np.arange(num) / SR
    fr = 1800 + 1400 * np.sin(np.pi * t / 0.32) + 120 * np.sin(2 * np.pi * 30 * t)
    scr = lowpass(square(fr, num, 0.3), 5000) * adsr(num, 0.01, 0.05, 0.6, 0.1)
    save("bat_screech", scr, 0.5)
    # ikan: blub
    def blub(f0, f1, d):
        num = at(d)
        t = np.arange(num) / SR
        return sweep(f0, f1, d) * expdecay(num, d * 0.4) * adsr(num, 0.004, 0.0, 1.0, 0.03)
    save("fish_blub", mix((0, blub(320, 800, 0.12)), (at(0.1), blub(420, 1000, 0.14)), (at(0.22), blub(500, 1200, 0.1))), 0.7)
    save("bubble_pop", blub(700, 1700, 0.07), 0.6)
    # alien: zap + wobble
    num = at(0.45)
    t = np.arange(num) / SR
    mod = np.sin(2 * np.pi * 38 * t)
    fr = 900 * (180 / 900) ** (t / 0.45) * (1 + 0.5 * mod)
    save("alien_zap", lowpass(square(fr, num, 0.35), 3500) * adsr(num, 0.005, 0.05, 0.7, 0.15), 0.5)
    num = at(0.3)
    t = np.arange(num) / SR
    fr = 300 + 500 * np.sin(2 * np.pi * 8 * t)
    save("alien_spawn", sine(fr, num) * adsr(num, 0.01, 0.05, 0.7, 0.1) * 0.8, 0.6)
    # lava: naik (gemuruh + desis)
    num = at(1.0)
    t = np.linspace(0, 1, num)
    rum = lowpass(noise(num, 20), 220) * np.sin(t * np.pi) ** 0.8
    his = highpass(noise(num, 21), 3500) * np.sin(t * np.pi) ** 2 * 0.25
    save("lava_rise", rum * 1.4 + his + 0.5 * sine(48 + 20 * t, num) * np.sin(t * np.pi), 0.75)
    num = at(0.5)
    t = np.linspace(0, 1, num)
    save("lava_hiss", highpass(noise(num, 22), 2500) * np.sin(t * np.pi) ** 1.5, 0.45)
    # peti / kerang dibuka
    num = at(0.45)
    t = np.arange(num) / SR
    fr = 180 + 260 * (t / 0.45)
    creak = lowpass(saw(fr * (1 + 0.04 * np.sin(2 * np.pi * 28 * t)), num), 900) * adsr(num, 0.02, 0.1, 0.6, 0.15)
    parts = [(0, creak * 0.6)]
    for i, nm in enumerate(["G5", "B5", "D6", "G6"]):
        parts.append((at(0.35 + i * 0.07), bell(midi(n(nm)), 0.6) * 0.7))
    save("chest_open", mix(*parts))
    # portal
    num = at(1.6)
    t = np.arange(num) / SR
    fr = 150 * (1500 / 150) ** (t / 1.6)
    por = sine(fr * (1 + 0.02 * np.sin(2 * np.pi * 12 * t)), num) * np.sin(t / 1.6 * np.pi) ** 1.2
    shim = highpass(noise(num, 23), 4000) * np.sin(t / 1.6 * np.pi) ** 2 * 0.2
    sp = [(at(1.0 + i * 0.08), bell(midi(n(nm)), 0.8) * 0.5) for i, nm in enumerate(["E6", "A6", "C7"])]
    save("portal", mix((0, por * 0.9 + shim), *sp))
    # roket
    num = at(1.3)
    t = np.linspace(0, 1, num)
    nz = noise(num, 24)
    rk = (lowpass(nz, 300) * (1 - t) + lowpass(nz, 2800) * t) * (0.2 + t) + 0.4 * sine(70 + 120 * t, num) * (0.3 + t)
    save("rocket", rk * np.minimum(1, (1 - t) * 6) , 0.8)
    # percikan air masuk level laut
    num = at(0.7)
    t = np.linspace(0, 1, num)
    spl = bandpass(noise(num, 25), 400, 6000) * np.exp(-t * 5) + 0.3 * lowpass(noise(num, 26), 300) * np.exp(-t * 3)
    save("splash", spl, 0.7)


# ------------------------------------------------------------- Ambience loop (periodik via FFT)
def periodic_noise(L, shape_fn, seed):
    rng = np.random.default_rng(seed)
    F = L // 2 + 1
    freqs = np.fft.rfftfreq(L, 1 / SR)
    mag = shape_fn(freqs)
    spec = mag * np.exp(1j * rng.uniform(0, 2 * np.pi, F))
    spec[0] = 0
    x = np.fft.irfft(spec, L)
    return x / (np.max(np.abs(x)) + 1e-9)


def ambience():
    L = SR * 14
    rng = random.Random(5)

    def put(buf, sig, sec):
        s = int(sec * SR) % L
        e = s + len(sig)
        if e <= L:
            buf[s:e] += sig
        else:
            k = L - s
            buf[s:] += sig[:k]
            buf[: len(sig) - k] += sig[k:]

    # hutan: angin lembut + kicau
    wind = periodic_noise(L, lambda f: 1 / (1 + (f / 500) ** 2) * (f > 40), 1) * 0.35
    amb = wind.copy()
    for _ in range(22):
        f0 = rng.choice([2400, 3000, 3600, 4200])
        d = rng.uniform(0.08, 0.16)
        for k in range(rng.choice([1, 2, 3])):
            num = at(d)
            t = np.arange(num) / SR
            fr = f0 * (1 + 0.25 * np.sin(np.pi * t / d))
            chirp = sine(fr, num) * np.sin(np.pi * t / d) ** 1.5 * 0.13
            put(amb, chirp, rng.uniform(0, 14) + k * (d + 0.05))
    save_loop("amb_forest", amb)

    # gua: angin rendah + tetes air + gemuruh
    amb = periodic_noise(L, lambda f: 1 / (1 + (f / 180) ** 3) * (f > 25), 2) * 0.5
    for _ in range(9):
        num = at(0.25)
        t = np.arange(num) / SR
        drip = sine(1700 * np.exp(-t * 6) + 700, num) * expdecay(num, 0.045)
        put(amb, drip * 0.22, rng.uniform(0, 14))
    for _ in range(2):
        rum = lowpass(noise(at(1.6), rng.randint(0, 99)), 120) * np.sin(np.linspace(0, np.pi, at(1.6))) * 0.45
        put(amb, rum, rng.uniform(0, 14))
    save_loop("amb_cave", amb)

    # laut: gemuruh air + gelembung
    amb = periodic_noise(L, lambda f: 1 / (1 + (f / 260) ** 2.5) * (f > 20), 3) * 0.5
    for _ in range(34):
        f0 = rng.choice([500, 700, 950, 1200])
        d = rng.uniform(0.05, 0.12)
        num = at(d)
        t = np.arange(num) / SR
        b = sine(f0 * (1 + 1.5 * t / d), num) * expdecay(num, d * 0.4) * 0.16
        put(amb, b, rng.uniform(0, 14))
    save_loop("amb_sea", amb)

    # angkasa: dengung + kerlip
    t = np.arange(L) / SR
    hum = 0.25 * sine(55, L) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 7)) + 0.12 * sine(82.4, L) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 14 + 1))
    # supaya periodik sempurna -> frekuensi bulat per 14s
    hum = 0.25 * np.sin(2 * np.pi * 56 * t / 1.0 * 1.0 / 1.0 * (1.0)) * (0.7 + 0.3 * np.sin(2 * np.pi * t / 7)) \
        + 0.12 * np.sin(2 * np.pi * 84 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 14 + 1))
    amb = hum + periodic_noise(L, lambda f: 1 / (1 + (f / 900) ** 2) * (f > 200), 4) * 0.06
    for _ in range(18):
        f0 = rng.choice([1800, 2400, 3200, 4000])
        num = at(0.35)
        tt_ = np.arange(num) / SR
        tw = sine(f0, num) * expdecay(num, 0.08) * 0.10
        put(amb, tw, rng.uniform(0, 14))
    save_loop("amb_space", amb)


def save_loop(name, sig):
    sig = norm(sig, 0.85)
    wav = os.path.join(OUT, name + ".wav")
    write_wav(wav, to_stereo_16(sig, 0.85))
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "3", ogg], check=True)
    os.remove(wav)


if __name__ == "__main__":
    ui(); player(); world(); ambience()
    print(sorted(os.listdir(OUT)))
