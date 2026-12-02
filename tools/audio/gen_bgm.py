import os, subprocess, sys
import numpy as np
from synth import *

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/bgm"
os.makedirs(OUT, exist_ok=True)


def add_melody(tr, inst, chords, scale, seed, bars, from_bar=0, gain=0.5, pan=0.0, step=0.5,
               density=0.6, lo=60, hi=79, rests=0.18, **kw):
    ch_tones = [chord_tones(r + "4", k) for r, k in chords]
    notes = gen_melody(ch_tones, scale, seed, bars, density, lo, hi, rests, steps_per_bar=int(4 / step))
    for s, length, m in notes:
        if s * step < from_bar * 4:
            continue
        tr.note(inst, s * step, max(length * step, 0.25) * 0.95, m, gain, pan, **kw)


def master(tr, rms=0.13, fx=None):
    buf = tr.buf
    if fx:
        buf = loop_fx(buf, fx)
    r = np.sqrt(np.mean(buf ** 2))
    buf = buf * (rms / max(r, 1e-6))
    buf = np.tanh(buf * 1.4) / np.tanh(1.4)
    return norm(buf, 0.9)


def save(name, buf):
    wav = os.path.join(OUT, name + ".wav")
    write_wav(wav, to_stereo_16(buf, 0.9))
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg], check=True)
    os.remove(wav)
    print(name, round(os.path.getsize(ogg) / 1024), "KB", round(buf.shape[0] / SR, 1), "s")


def bass_line(tr, chords, pattern, octave=2, gain=0.8, kind="sine"):
    for bar, (root, kind_) in enumerate(chords):
        r = n(root[0].upper() + root[1:] + str(octave)) if False else n(root + str(octave))
        for beat, dur, step in pattern:
            m = r + {0: 0, 5: 7, 8: 12, 3: 3, 4: 4}[step] if isinstance(step, int) else r
            tr.note(bass, bar * 4 + beat, dur, m, gain, 0.0, kind=kind)


def arp(tr, chords, inst, pattern, base_oct=4, gain=0.35, step=0.5, pan_swing=0.5, **kw):
    for bar, (root, kind) in enumerate(chords):
        tones = chord_tones(root + str(base_oct), kind)
        for i, p in enumerate(pattern):
            m = tones[p % len(tones)] + 12 * (p // len(tones))
            beat = bar * 4 + i * step
            tr.note(inst, beat, step * 1.6, m, gain, pan_swing * (1 if i % 2 else -1), **kw)


def pads(tr, chords, gain=0.18, base_oct=3, bright=1800, pan=0.0):
    for bar, (root, kind) in enumerate(chords):
        for m in chord_tones(root + str(base_oct), kind):
            tr.note(pad, bar * 4, 4.1, m, gain, pan, bright=bright)


# ======================================================================
# LEVEL 2 - GUA LAVA  (D minor, tribal + petualangan)
# ======================================================================
def level2():
    bars = 16
    tr = Track(104, bars)
    ch = [("D", "m"), ("D", "m"), ("B", "M"), ("B", "M"), ("G", "m"), ("G", "m"), ("A", "M"), ("A", "M"),
          ("D", "m"), ("D", "m"), ("F", "M"), ("F", "M"), ("G", "m"), ("A", "M"), ("D", "m"), ("D", "m")]
    ch = [(("Bb" if r == "B" else r), k) for r, k in ch]
    for bar, (root, kind) in enumerate(ch):
        r = n(root + "2")
        for beat, dur, off in [(0, 0.9, 0), (1.5, 0.4, 12), (2, 0.9, 0), (3, 0.4, 7), (3.5, 0.4, 12)]:
            tr.note(bass, bar * 4 + beat, dur, r + off, 0.85)
    pads(tr, ch, 0.10, 3, 1200)
    arp(tr, ch, marimba, [0, 1, 2, 1, 0, 2, 1, 2], 4, 0.30)
    for bar in range(bars):
        b = bar * 4
        tr.hit(kick(), b, 0.7)
        tr.hit(kick(), b + 2, 0.55)
        tr.hit(tom(95), b + 1.5, 0.55, -0.3)
        tr.hit(tom(120), b + 2.5, 0.45, 0.3)
        tr.hit(tom(150), b + 3.5, 0.4, 0.5)
        if bar % 4 == 3:
            tr.hit(tom(200), b + 3.25, 0.4, -0.4)
        for i in range(8):
            tr.hit(shaker(), b + i * 0.5, 0.22 if i % 2 else 0.14, 0.4)
    scale = scale_set("D", "pent_minor")
    add_melody(tr, pluck, ch, scale, 21, bars, from_bar=4, gain=0.42, pan=0.15, density=0.55, lo=62, hi=81, rests=0.2)

    def fx(x):
        x = delay(x, 60 / 104 * 0.75, 0.4, 0.22)
        return reverb(x, 0.28, 1.2)
    save("bgm_level_2", master(tr, 0.13, fx))


# ======================================================================
# LEVEL 3 - LAUT  (F major, dreamy)
# ======================================================================
def level3():
    bars = 16
    tr = Track(88, bars)
    ch = [("F", "M7"), ("F", "M7"), ("A", "m7"), ("A", "m7"), ("Bb", "M7"), ("Bb", "M7"), ("C", "add9"), ("C", "add9"),
          ("F", "M7"), ("F", "M7"), ("D", "m7"), ("D", "m7"), ("Bb", "M7"), ("C", "add9"), ("F", "M7"), ("F", "M7")]
    for bar, (root, kind) in enumerate(ch):
        r = n(root + "2")
        tr.note(bass, bar * 4, 3.8, r, 0.8)
        tr.note(bass, bar * 4 + 2, 1.8, r + 7, 0.35)
    pads(tr, ch, 0.13, 3, 1500)
    arp(tr, ch, harp, [0, 1, 2, 3, 2, 1, 2, 3], 4, 0.34, step=0.5, pan_swing=0.7)
    # bubble blips
    import random
    rng = random.Random(8)
    for _ in range(26):
        beat = rng.uniform(0, 64)
        f0 = rng.choice([600, 760, 900, 1100])
        d = 0.14
        num = int(d * SR)
        t = np.arange(num) / SR
        sig = sine(f0 * (1 + 1.6 * t / d), num) * expdecay(num, 0.05) * adsr(num, 0.004, 0.0, 1.0, 0.04)
        tr.hit(sig, beat, 0.22, rng.uniform(-0.9, 0.9))
    scale = scale_set("F", "pent_major")
    add_melody(tr, bell, ch, scale, 33, bars, from_bar=2, gain=0.36, pan=0.2, step=1.0, density=0.4, lo=72, hi=88, rests=0.35)
    # lembut: kick halus 4 beat sekali
    for bar in range(bars):
        tr.hit(kick(0.35, 90, 45), bar * 4, 0.25)
        tr.hit(shaker(), bar * 4 + 2.5, 0.12, -0.3)

    def fx(x):
        x = delay(x, 60 / 88 * 0.75, 0.45, 0.3)
        return reverb(x, 0.45, 1.6)
    save("bgm_level_3", master(tr, 0.12, fx))


# ======================================================================
# LEVEL 4 - ANGKASA  (A minor, synth electro)
# ======================================================================
def level4():
    bars = 16
    tr = Track(118, bars)
    ch = [("A", "m"), ("A", "m"), ("F", "M"), ("F", "M"), ("C", "M"), ("C", "M"), ("G", "M"), ("G", "M"),
          ("A", "m"), ("A", "m"), ("F", "M"), ("F", "M"), ("C", "M"), ("G", "M"), ("A", "m"), ("A", "m")]
    for bar, (root, kind) in enumerate(ch):
        r = n(root + "2")
        for i in range(8):
            off = 12 if i in (3, 7) else 0
            tr.note(bass, bar * 4 + i * 0.5, 0.42, r + off, 0.7, kind="saw")
    pads(tr, ch, 0.10, 4, 3200)
    arp(tr, ch, lead, [0, 1, 2, 1, 2, 3, 2, 1, 0, 1, 2, 3, 4, 3, 2, 1], 4, 0.20, step=0.25, pan_swing=0.6, kind="square", vib_depth=0.0)
    for bar in range(bars):
        b = bar * 4
        for k in range(4):
            tr.hit(kick(), b + k, 0.85)
            tr.hit(hat(open_=True), b + k + 0.5, 0.22, 0.3)
        tr.hit(clap(), b + 1, 0.5)
        tr.hit(clap(), b + 3, 0.5)
        for i in range(16):
            tr.hit(hat(), b + i * 0.25, 0.10, -0.3)
    scale = scale_set("A", "minor")
    add_melody(tr, lead, ch, scale, 44, bars, from_bar=4, gain=0.30, pan=0.0, density=0.55, lo=69, hi=88, rests=0.15, kind="saw")

    def fx(x):
        x = delay(x, 60 / 118 * 0.75, 0.4, 0.25)
        return reverb(x, 0.2, 1.0)
    save("bgm_level_4", master(tr, 0.14, fx))


# ======================================================================
# PROLOG - misterius
# ======================================================================
def prolog():
    bars = 16
    tr = Track(72, bars)
    ch = [("C", "m"), ("C", "m"), ("Ab", "M"), ("Ab", "M"), ("Eb", "M"), ("Eb", "M"), ("Bb", "M"), ("G", "M"),
          ("C", "m"), ("C", "m"), ("Ab", "M"), ("F", "m"), ("C", "m"), ("Ab", "M"), ("G", "M"), ("G", "M")]
    for bar, (root, kind) in enumerate(ch):
        tr.note(bass, bar * 4, 4.0, n(root + "2"), 0.7)
    pads(tr, ch, 0.17, 3, 1100)
    pads(tr, ch, 0.07, 4, 2200, 0.3)
    for bar in range(bars):
        tr.hit(tom(60, 0.6), bar * 4, 0.5)
        tr.hit(tom(60, 0.6), bar * 4 + 0.6, 0.3)
    scale = scale_set("C", "minor")
    add_melody(tr, musicbox, ch, scale, 55, bars, from_bar=2, gain=0.5, pan=0.1, step=1.0, density=0.35, lo=67, hi=91, rests=0.3)
    arp(tr, ch, musicbox, [0, 2, 1, 2], 5, 0.14, step=1.0, pan_swing=0.8)

    def fx(x):
        return reverb(delay(x, 60 / 72 * 0.75, 0.5, 0.3), 0.5, 1.8)
    save("bgm_prolog", master(tr, 0.11, fx))


# ======================================================================
# CUTSCENE - petualangan hangat
# ======================================================================
def cutscene():
    bars = 16
    tr = Track(92, bars)
    ch = [("C", "M"), ("G", "M"), ("A", "m"), ("F", "M"), ("C", "M"), ("G", "M"), ("F", "M"), ("G", "M"),
          ("A", "m"), ("F", "M"), ("C", "M"), ("G", "M"), ("F", "M"), ("G", "M"), ("C", "M"), ("C", "M")]
    for bar, (root, kind) in enumerate(ch):
        r = n(root + "2")
        tr.note(bass, bar * 4, 1.8, r, 0.7)
        tr.note(bass, bar * 4 + 2, 1.8, r + 7, 0.5)
    pads(tr, ch, 0.12, 3, 1600)
    arp(tr, ch, pluck, [0, 1, 2, 1, 0, 1, 2, 3], 4, 0.30, step=0.5, pan_swing=0.45)
    for bar in range(bars):
        for i in range(4):
            tr.hit(shaker(), bar * 4 + i + 0.5, 0.16, 0.5)
        tr.hit(kick(0.3, 110, 50), bar * 4, 0.35)
        tr.hit(kick(0.3, 110, 50), bar * 4 + 2, 0.25)
    scale = scale_set("C", "pent_major")
    add_melody(tr, flute, ch, scale, 66, bars, from_bar=4, gain=0.34, pan=-0.1, step=0.5, density=0.5, lo=67, hi=86, rests=0.25)

    def fx(x):
        return reverb(delay(x, 60 / 92 * 0.75, 0.35, 0.2), 0.3, 1.2)
    save("bgm_cutscene", master(tr, 0.12, fx))


# ======================================================================
# EPILOG - bahagia, pulang
# ======================================================================
def epilog():
    bars = 16
    tr = Track(108, bars)
    ch = [("G", "M"), ("D", "M"), ("E", "m"), ("C", "M"), ("G", "M"), ("D", "M"), ("C", "M"), ("D", "M"),
          ("E", "m"), ("C", "M"), ("G", "M"), ("D", "M"), ("C", "M"), ("D", "M"), ("G", "M"), ("G", "M")]
    for bar, (root, kind) in enumerate(ch):
        r = n(root + "2")
        tr.note(bass, bar * 4, 0.9, r, 0.75)
        tr.note(bass, bar * 4 + 1.5, 0.4, r + 12, 0.4)
        tr.note(bass, bar * 4 + 2, 0.9, r, 0.65)
        tr.note(bass, bar * 4 + 3, 0.9, r + 7, 0.5)
    pads(tr, ch, 0.12, 3, 2000)
    arp(tr, ch, pluck, [0, 1, 2, 1, 2, 1, 0, 1], 4, 0.32, step=0.5, pan_swing=0.5)
    for bar in range(bars):
        b = bar * 4
        tr.hit(kick(0.3, 120, 50), b, 0.5)
        tr.hit(kick(0.3, 120, 50), b + 2, 0.4)
        tr.hit(clap(), b + 1, 0.22)
        tr.hit(clap(), b + 3, 0.22)
        for i in range(8):
            tr.hit(shaker(), b + i * 0.5, 0.15, 0.4)
    scale = scale_set("G", "major")
    add_melody(tr, bell, ch, scale, 77, bars, from_bar=0, gain=0.38, pan=0.1, step=0.5, density=0.6, lo=71, hi=91, rests=0.2)
    add_melody(tr, flute, ch, scale, 78, bars, from_bar=8, gain=0.22, pan=-0.2, step=1.0, density=0.4, lo=62, hi=76, rests=0.3)

    def fx(x):
        return reverb(delay(x, 60 / 108 * 0.75, 0.35, 0.2), 0.32, 1.3)
    save("bgm_epilog", master(tr, 0.12, fx))


if __name__ == "__main__":
    which = sys.argv[2:] or ["level2", "level3", "level4", "prolog", "cutscene", "epilog"]
    for w in which:
        globals()[w]()
