#!/usr/bin/env python3
"""Original synthesized score and SFX for STEEL BREAKOUT. No borrowed melodies."""
from __future__ import annotations

import math
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
os.makedirs(OUT, exist_ok=True)
SR = 22050


def midi(m):
    return 440.0 * (2.0 ** ((m - 69) / 12.0))


def env_adsr(n, a=0.01, d=0.06, s=0.7, r=0.08):
    e = np.ones(n, dtype=np.float32)
    na = int(min(n, max(1, a * SR)))
    nd = int(min(n - na, max(1, d * SR)))
    nr = int(min(n, max(1, r * SR)))
    e[:na] = np.linspace(0, 1, na, dtype=np.float32)
    if nd:
        e[na : na + nd] = np.linspace(1, s, nd, dtype=np.float32)
    hold = n - nr
    if hold < na + nd:
        hold = na + nd
    e[na + nd : hold] = s
    if nr:
        e[-nr:] = np.linspace(e[max(0, n - nr - 1)], 0, nr, dtype=np.float32)
    return e


def tone(freq, dur, kind="saw", vol=0.2, a=0.01, d=0.05, s=0.6, r=0.06):
    n = max(1, int(SR * dur))
    t = np.arange(n, dtype=np.float32) / SR
    if kind == "sine":
        w = np.sin(2 * np.pi * freq * t)
    elif kind == "square":
        w = np.sign(np.sin(2 * np.pi * freq * t))
    elif kind == "tri":
        ph = (t * freq) % 1.0
        w = 2 * np.abs(2 * ph - 1) - 1
    elif kind == "noise":
        w = np.random.uniform(-1, 1, n).astype(np.float32)
    else:
        ph = (t * freq) % 1.0
        w = (2.0 * ph - 1.0).astype(np.float32)
    w = w.astype(np.float32) * env_adsr(n, a, d, s, r) * np.float32(vol)
    return w


def mix_at(buf, start, clip):
    i = int(start * SR)
    if i >= len(buf) or i < 0:
        return
    j = min(len(buf), i + len(clip))
    buf[i:j] += clip[: j - i]


def lowpass(x, cutoff):
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = np.float32(0.0)
    for i in range(len(x)):
        acc += np.float32(a) * (x[i] - acc)
        y[i] = acc
    return y


def kick(vol=0.8):
    n = int(SR * 0.22)
    t = np.arange(n, dtype=np.float32) / SR
    freq = 150.0 * np.exp(-t * 22.0) + 38.0
    phase = 2 * np.pi * np.cumsum(freq) / SR
    w = np.sin(phase) * np.exp(-t * 8.0)
    return (w * vol).astype(np.float32)


def snare(vol=0.35):
    n = int(SR * 0.16)
    t = np.arange(n, dtype=np.float32) / SR
    noise = np.random.uniform(-1, 1, n).astype(np.float32) * np.exp(-t * 16)
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 22)
    return ((noise * 0.75 + body * 0.35) * vol).astype(np.float32)


def hat(vol=0.12, opened=False):
    dur = 0.18 if opened else 0.045
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float32) / SR
    noise = np.random.uniform(-1, 1, n).astype(np.float32)
    # crude high emphasis
    noise = noise - lowpass(noise, 1800)
    decay = np.exp(-t * (12 if opened else 40))
    return (noise * decay * vol).astype(np.float32)


def metal(vol=0.3, dur=0.4):
    n = int(SR * dur)
    t = np.arange(n, dtype=np.float32) / SR
    w = (
        np.sin(2 * np.pi * 320 * t)
        + 0.5 * np.sin(2 * np.pi * 540 * t)
        + 0.25 * np.sin(2 * np.pi * 890 * t)
    ) * np.exp(-t * 6)
    return (w * vol / 1.8).astype(np.float32)


def loopify(buf, fade=0.03):
    n = int(SR * fade)
    if n <= 1 or n * 2 >= len(buf):
        return buf
    ramp = np.linspace(0, 1, n, dtype=np.float32)
    buf[-n:] *= 1 - ramp
    buf[-n:] += buf[:n] * ramp
    return buf


def normalize(buf, peak=0.9):
    m = float(np.max(np.abs(buf))) if len(buf) else 1
    if m < 1e-6:
        return buf
    buf = buf * (peak / m)
    return np.tanh(buf * 1.15).astype(np.float32) * np.float32(0.92)


def write_ogg(path, buf, stereo=True):
    buf = normalize(buf)
    if stereo:
        delay = int(SR * 0.011)
        left = buf
        right = np.zeros_like(buf)
        right[delay:] = buf[:-delay] * 0.92
        right[:delay] = buf[:delay] * 0.5
        pcm = np.stack([left, right], axis=1)
    else:
        pcm = buf.reshape(-1, 1)
    ints = (np.clip(pcm, -1, 1) * 32767).astype(np.int16)
    wav = path + ".wav"
    with wave.open(wav, "w") as w:
        w.setnchannels(pcm.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(ints.tobytes())
    subprocess.check_call(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", path],
    )
    os.remove(wav)


def empty(seconds):
    return np.zeros(int(SR * seconds) + 8, dtype=np.float32)


def add_drums(buf, bpm, bars, density=1.0, kick_pat=None):
    beat = 60.0 / bpm
    for bar in range(bars):
        for step in range(8):
            t = (bar * 4 + step * 0.5) * beat
            if kick_pat is None:
                if step in (0, 4) or (density > 1.2 and step == 6 and bar % 2 == 0):
                    mix_at(buf, t, kick(0.9 if step == 0 else 0.62))
            elif step in kick_pat:
                mix_at(buf, t, kick(0.85))
            if step in (2, 6):
                mix_at(buf, t, snare(0.34 * density))
            mix_at(buf, t, hat(0.09 * min(density, 1.4), opened=(step == 6 and bar % 4 == 3)))
            if density > 1.15 and step % 2 == 1:
                mix_at(buf, t, hat(0.05))


def add_bass(buf, bpm, pattern, bars, vol=0.22):
    beat = 60.0 / bpm
    steps = len(pattern)
    for bar in range(bars):
        for i, note in enumerate(pattern):
            if note <= 0:
                continue
            t = (bar * 4 + i * (4 / steps) * 4 / 4) * beat
            # pattern is 8 notes per bar
            t = (bar * 4 + i * 0.5) * beat
            dur = 0.5 * beat * 0.95
            mix_at(buf, t, tone(midi(note), dur, "saw", vol, 0.005, 0.04, 0.55, 0.04))
            mix_at(buf, t, tone(midi(note) * 0.5, dur, "sine", vol * 0.35, 0.005, 0.05, 0.7, 0.05))


def add_lead(buf, bpm, notes, vol=0.16, kind="square", octave=0):
    """notes: list of midi per 8th note, 0 rest. Repeated to fill if shorter."""
    beat = 60.0 / bpm
    for i, note in enumerate(notes):
        if note <= 0:
            continue
        t = i * 0.5 * beat
        dur = 0.5 * beat * 0.92
        mix_at(buf, t, tone(midi(note + octave), dur, kind, vol, 0.01, 0.06, 0.45, 0.05))


def add_pad(buf, bpm, chords, bars, vol=0.07):
    beat = 60.0 / bpm
    for bar in range(bars):
        chord = chords[bar % len(chords)]
        t = bar * 4 * beat
        for note in chord:
            mix_at(buf, t, tone(midi(note), 4 * beat * 0.98, "sine", vol, 0.15, 0.2, 0.8, 0.3))
            mix_at(buf, t, tone(midi(note + 12), 4 * beat * 0.98, "tri", vol * 0.35, 0.2, 0.2, 0.6, 0.3))


def finish(buf):
    # gentle bass warmth
    low = lowpass(buf, 280)
    buf = buf * 0.82 + low * 0.18
    return loopify(buf)


# Motifs written for this game only.
MARCH_LEAD = [
    64, 0, 67, 0, 71, 69, 67, 64,
    62, 0, 64, 67, 69, 0, 67, 0,
    64, 0, 67, 71, 69, 67, 64, 62,
    64, 0, 0, 62, 64, 67, 64, 0,
    60, 0, 64, 0, 67, 64, 60, 0,
    62, 0, 65, 69, 67, 0, 64, 62,
    59, 0, 62, 67, 66, 64, 62, 59,
    60, 0, 64, 67, 64, 0, 62, 64,
]
MARCH_BASS = [40, 40, 47, 40, 43, 40, 38, 40]

SLAG_LEAD = [
    58, 58, 61, 0, 65, 63, 61, 58,
    56, 0, 58, 61, 63, 61, 58, 56,
    53, 0, 56, 60, 65, 63, 60, 56,
    58, 0, 0, 61, 58, 56, 53, 58,
]
SLAG_BASS = [34, 34, 41, 34, 37, 34, 32, 34]

STORM_LEAD = [
    67, 0, 70, 67, 74, 0, 70, 67,
    65, 0, 69, 65, 72, 69, 65, 0,
    64, 64, 67, 71, 74, 71, 67, 64,
    62, 0, 65, 69, 67, 0, 64, 62,
]
STORM_BASS = [43, 43, 38, 43, 41, 36, 41, 43]

COOL_LEAD = [
    63, 0, 67, 70, 67, 0, 63, 60,
    58, 0, 62, 65, 70, 67, 62, 0,
    65, 0, 68, 72, 68, 65, 63, 60,
    63, 67, 70, 0, 67, 63, 60, 63,
]
COOL_BASS = [39, 39, 46, 39, 41, 39, 34, 39]

BOSS_LEAD = [
    50, 50, 53, 50, 49, 50, 53, 56,
    58, 0, 56, 53, 50, 49, 46, 45,
    50, 53, 50, 46, 45, 46, 50, 53,
    56, 58, 56, 0, 53, 50, 46, 50,
]
BOSS_BASS = [38, 38, 38, 37, 36, 36, 35, 38]

FINAL_LEAD = [
    46, 0, 49, 53, 58, 56, 53, 49,
    46, 49, 53, 0, 56, 58, 56, 53,
    51, 0, 55, 58, 63, 60, 58, 55,
    53, 56, 60, 65, 63, 60, 56, 53,
]
FINAL_BASS = [34, 34, 41, 34, 39, 39, 36, 34]

TITLE_LEAD = [
    64, 0, 0, 67, 71, 0, 0, 0,
    69, 0, 67, 0, 64, 0, 0, 62,
    60, 0, 0, 64, 67, 0, 72, 0,
    71, 0, 67, 64, 0, 0, 0, 0,
]
TITLE_BASS = [40, 0, 40, 0, 35, 0, 36, 0]

END_LEAD = [
    65, 0, 69, 72, 77, 0, 74, 72,
    69, 0, 65, 69, 72, 0, 0, 69,
    64, 0, 67, 71, 74, 72, 71, 67,
    65, 69, 72, 0, 74, 72, 69, 65,
]
END_BASS = [41, 0, 48, 0, 45, 0, 43, 41]

ESCAPE_LEAD = [
    76, 0, 72, 76, 79, 76, 72, 0,
    74, 0, 70, 74, 77, 74, 70, 67,
    72, 76, 79, 0, 76, 72, 69, 72,
    71, 0, 74, 71, 67, 71, 74, 76,
]
ESCAPE_BASS = [40, 40, 40, 47, 43, 43, 38, 40]


def make_song(path, bpm, bars, lead, bass, chords, density=1.0, kind="square", pad=True, octave=0, lead_vol=0.15):
    beat = 60.0 / bpm
    total = bars * 4 * beat
    # tile lead/bass to bars
    eighths = bars * 8
    lead_full = (lead * ((eighths // len(lead)) + 1))[:eighths]
    buf = empty(total)
    add_drums(buf, bpm, bars, density=density)
    bass_full = (bass * ((eighths // max(1, len(bass))) + 1))[:eighths]
    # bass uses 8 per bar already inside add_bass via pattern length
    # Rebuild bass bar-by-bar from the tiled 8-note groups.
    beat_s = 60.0 / bpm
    for bar in range(bars):
        pat = bass_full[bar * 8 : (bar + 1) * 8]
        for i, note in enumerate(pat):
            if note <= 0:
                continue
            t = (bar * 4 + i * 0.5) * beat_s
            dur = 0.46 * beat_s
            mix_at(buf, t, tone(midi(note), dur, "saw", 0.2, 0.004, 0.03, 0.5, 0.04))
            mix_at(buf, t, tone(midi(note - 12), dur, "sine", 0.08, 0.01, 0.05, 0.6, 0.05))
    add_lead(buf, bpm, lead_full, vol=lead_vol, kind=kind, octave=octave)
    # harmony a sixth below, quieter, on accented notes
    harm = [n - 9 if n > 0 and i % 2 == 0 else 0 for i, n in enumerate(lead_full)]
    add_lead(buf, bpm, harm, vol=lead_vol * 0.35, kind="tri", octave=0)
    if pad:
        add_pad(buf, bpm, chords, bars, vol=0.055)
    # industrial bar accent
    for bar in range(0, bars, 2):
        mix_at(buf, bar * 4 * beat_s, metal(0.08, 0.25))
    buf = finish(buf)
    write_ogg(path, buf, stereo=True)
    print("song", os.path.basename(path), "sec", round(total, 2))


def songs():
    em = [[40, 47, 52], [40, 47, 52], [36, 43, 48], [38, 45, 50]]
    slag = [[34, 41, 46], [34, 41, 46], [29, 36, 41], [32, 39, 44]]
    storm = [[43, 50, 55], [41, 48, 53], [38, 45, 50], [36, 43, 48]]
    cool = [[39, 46, 51], [41, 48, 53], [34, 41, 46], [36, 43, 48]]
    boss = [[38, 45, 49], [36, 42, 46], [35, 42, 47], [38, 45, 50]]
    final = [[34, 41, 46], [37, 44, 49], [39, 46, 51], [36, 43, 48]]
    title = [[40, 47, 52], [35, 42, 47], [36, 43, 48], [33, 40, 45]]
    end = [[41, 48, 53], [45, 52, 57], [43, 50, 55], [41, 48, 53]]
    make_song(os.path.join(OUT, "mus_march.ogg"), 126, 16, MARCH_LEAD, MARCH_BASS, em, 1.0, "square", True, 0, 0.14)
    make_song(os.path.join(OUT, "mus_slag.ogg"), 118, 16, SLAG_LEAD, SLAG_BASS, slag, 1.05, "saw", True, 0, 0.13)
    make_song(os.path.join(OUT, "mus_storm.ogg"), 132, 16, STORM_LEAD, STORM_BASS, storm, 1.1, "square", True, 0, 0.13)
    make_song(os.path.join(OUT, "mus_cool.ogg"), 112, 16, COOL_LEAD, COOL_BASS, cool, 0.9, "tri", True, 0, 0.14)
    make_song(os.path.join(OUT, "mus_boss.ogg"), 144, 16, BOSS_LEAD, BOSS_BASS, boss, 1.25, "square", True, 0, 0.12)
    make_song(os.path.join(OUT, "mus_boss2.ogg"), 156, 16, BOSS_LEAD, BOSS_BASS, boss, 1.55, "saw", True, 12, 0.1)
    make_song(os.path.join(OUT, "mus_final.ogg"), 138, 16, FINAL_LEAD, FINAL_BASS, final, 1.35, "square", True, 0, 0.13)
    make_song(os.path.join(OUT, "mus_final2.ogg"), 152, 16, FINAL_LEAD, FINAL_BASS, final, 1.7, "saw", True, 12, 0.11)
    make_song(os.path.join(OUT, "mus_title.ogg"), 92, 16, TITLE_LEAD, TITLE_BASS, title, 0.75, "tri", True, 0, 0.16)
    make_song(os.path.join(OUT, "mus_ending.ogg"), 84, 16, END_LEAD, END_BASS, end, 0.55, "sine", True, 0, 0.15)
    make_song(os.path.join(OUT, "mus_escape.ogg"), 168, 8, ESCAPE_LEAD, ESCAPE_BASS, em, 1.6, "square", False, 0, 0.12)
    # short stingers
    buf = empty(3.2)
    for i, n in enumerate([64, 67, 71, 76]):
        mix_at(buf, i * 0.18, tone(midi(n), 0.5, "tri", 0.25, 0.005, 0.05, 0.4, 0.2))
        mix_at(buf, i * 0.18, tone(midi(n - 12), 0.6, "sine", 0.12))
    mix_at(buf, 0.0, kick(0.5))
    write_ogg(os.path.join(OUT, "mus_clear.ogg"), buf, stereo=True)
    buf = empty(2.4)
    for i, n in enumerate([68, 63, 59, 54]):
        mix_at(buf, i * 0.22, tone(midi(n), 0.45, "saw", 0.18, 0.005, 0.08, 0.3, 0.2))
    write_ogg(os.path.join(OUT, "mus_over.ogg"), buf, stereo=False)


def mix_add(a, b, scale=1.0):
    n = max(len(a), len(b))
    out = np.zeros(n, dtype=np.float32)
    out[: len(a)] += a
    out[: len(b)] += b * scale
    return out


def sfx():
    bank = {}
    bank["sfx_shoot_m"] = mix_add(tone(520, 0.07, "square", 0.35, 0.001, 0.02, 0.2, 0.03), tone(180, 0.05, "sine", 0.2))
    n = tone(800, 0.09, "noise", 0.5, 0.001, 0.02, 0.2, 0.04)
    bank["sfx_shoot_s"] = mix_add(n * 0.8, tone(140, 0.08, "sine", 0.3))
    t = np.arange(int(SR * 0.12), dtype=np.float32) / SR
    sweep = np.sin(2 * np.pi * (700 + t * 14000) * t) * np.exp(-t * 8)
    bank["sfx_shoot_l"] = (sweep * 0.4).astype(np.float32)
    who = mix_add(tone(200, 0.16, "noise", 0.35, 0.02, 0.04, 0.4, 0.08), tone(90, 0.12, "sine", 0.3))
    bank["sfx_shoot_h"] = who
    t = np.arange(int(SR * 0.35), dtype=np.float32) / SR
    boom = np.sin(2 * np.pi * (90 * np.exp(-t * 6) + 40) * np.cumsum(np.ones_like(t)) / SR)
    # simpler boom
    boom = np.sin(2 * np.pi * 70 * t) * np.exp(-t * 6) + np.random.uniform(-1, 1, len(t)) * np.exp(-t * 8) * 0.6
    bank["sfx_explode"] = (boom * 0.55).astype(np.float32)
    bank["sfx_hit"] = mix_add(metal(0.4, 0.12), tone(900, 0.05, "square", 0.15))
    t = np.arange(int(SR * 0.18), dtype=np.float32) / SR
    dash = (np.random.uniform(-1, 1, len(t)) * np.linspace(1, 0, len(t)) * 0.45).astype(np.float32)
    dash += (np.sin(2 * np.pi * (400 + t * 2000) * t) * np.exp(-t * 10) * 0.25).astype(np.float32)
    bank["sfx_dash"] = dash
    bank["sfx_jump"] = mix_add(tone(420, 0.09, "sine", 0.3, 0.001, 0.02, 0.3, 0.05), tone(640, 0.07, "sine", 0.12))
    bank["sfx_land"] = tone(90, 0.09, "sine", 0.4, 0.001, 0.02, 0.2, 0.04)
    t = np.arange(int(SR * 0.45), dtype=np.float32) / SR
    armor = np.sin(2 * np.pi * 60 * t) * np.exp(-t * 4) * 0.6
    armor += np.random.uniform(-1, 1, len(t)) * np.exp(-t * 7) * 0.45
    armor += np.sin(2 * np.pi * 1400 * t) * np.exp(-t * 10) * 0.15
    bank["sfx_armor"] = armor.astype(np.float32)
    bank["sfx_pickup"] = tone(660, 0.08, "sine", 0.25) 
    # concatenate pickup
    a = tone(660, 0.07, "sine", 0.28)
    b = tone(880, 0.1, "sine", 0.28)
    bank["sfx_pickup"] = np.concatenate([a, b]).astype(np.float32)
    bank["sfx_ui"] = tone(740, 0.05, "sine", 0.22, 0.001, 0.01, 0.3, 0.03)
    bank["sfx_back"] = tone(420, 0.06, "sine", 0.2)
    t = np.arange(int(SR * 0.28), dtype=np.float32) / SR
    beep = ((np.sin(2 * np.pi * 880 * t) > 0).astype(np.float32) * 2 - 1) * ((t % 0.14) < 0.07) * np.exp(-t * 2)
    bank["sfx_telegraph"] = (beep * 0.22).astype(np.float32)
    rev = np.concatenate([tone(523, 0.08, "sine", 0.25), tone(659, 0.08, "sine", 0.25), tone(784, 0.14, "sine", 0.25)])
    bank["sfx_revive"] = rev.astype(np.float32)
    t = np.arange(int(SR * 0.4), dtype=np.float32) / SR
    die = np.sin(2 * np.pi * (500 * np.exp(-t * 3)) * t) * np.exp(-t * 3)
    bank["sfx_die"] = (die * 0.4).astype(np.float32)
    bank["sfx_boss"] = mix_add(metal(0.45, 0.2), tone(70, 0.2, "sine", 0.3))
    t = np.arange(int(SR * 0.5), dtype=np.float32) / SR
    kl = np.sin(2 * np.pi * 540 * t) * ((np.sin(2 * np.pi * 6 * t) > 0) * 0.7 + 0.3)
    bank["sfx_warn"] = (kl * np.exp(-t * 1.5) * 0.25).astype(np.float32)
    t = np.arange(int(SR * 0.25), dtype=np.float32) / SR
    spl = np.random.uniform(-1, 1, len(t)).astype(np.float32) * np.exp(-t * 8)
    spl += np.sin(2 * np.pi * 300 * t) * np.exp(-t * 6) * 0.3
    bank["sfx_splash"] = (spl * 0.4).astype(np.float32)
    for name, clip in bank.items():
        if len(clip) < 8:
            continue
        # pad a hair of silence
        clip = np.concatenate([clip, np.zeros(int(SR * 0.02), dtype=np.float32)])
        write_ogg(os.path.join(OUT, name + ".ogg"), clip.astype(np.float32), stereo=False)
        print("sfx", name)


if __name__ == "__main__":
    if "--sfx" in sys.argv:
        sfx()
    else:
        songs()
        sfx()
    print("AUDIO_OK")
