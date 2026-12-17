"""Layered weapon, impact and explosion sounds. Run from the project root: python3 tools/gen_sfx.py
Every shot is built from a supersonic crack, a muzzle blast, a low body, the action's metal and the
space around it, then varied per take. Energy is kept between 300 Hz and 5 kHz so phones can play it.
"""
import subprocess
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
OUT = "assets/audio/"
rng = np.random.default_rng(20261217)

def T(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.standard_normal(int(SR * d))
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, min(hi, SR * 0.45)], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def env(d, a, r): t = T(d); return np.minimum(1, t / max(a, 1e-5)) * np.exp(-t / r)
def sweep(d, f0, f1, k): t = T(d); f = f1 + (f0 - f1) * np.exp(-t / k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def var(a, b): return rng.uniform(a, b)

def mix(d, *layers):
    out = np.zeros(int(SR * d))
    for at, gain, x in layers:
        i = int(at * SR); n = min(len(x), len(out) - i)
        if n > 0: out[i:i + n] += gain * x[:n]
    return out

def metal(d, freqs, decay):
    t = T(d); x = sum(np.sin(2 * np.pi * f * var(.985, 1.015) * t + var(0, 6)) * np.exp(-t / (decay * var(.7, 1.2))) / (i + 1.5) for i, f in enumerate(freqs))
    return x + bp(noise(d), 2500, 9000) * env(d, .0002, .004) * 1.4

def space(x, size, wet, bright):
    """Early slaps off steel walls, then a short dark tail."""
    ir = noise(size * 3); n = len(ir); ir = ir * np.exp(-np.arange(n) / SR / (size * .42))
    ir = lp(ir, bright); ir[:int(.012 * SR)] *= .15
    for k in range(7):
        j = int(var(.011, size * .7) * SR); ir[j] += var(6, 13) * (.8 ** k) * (1 if k % 2 else -1)
    w = np.zeros(len(x) + n); c = fftconvolve(x, ir)[:len(w)]; w[:len(c)] = c; w /= np.max(np.abs(w)) + 1e-9
    return np.concatenate([x, np.zeros(n)]) + w * wet * np.max(np.abs(x))

def finish(x, drive, peak=.89):
    x = hp(x, 70); x = np.tanh(x / np.max(np.abs(x)) * drive); x = x / np.max(np.abs(x)) * peak
    e = np.abs(x) > .0025; n = len(x) - np.argmax(e[::-1]); x = x[:n]
    f = min(len(x), int(.02 * SR)); x[-f:] *= np.linspace(1, 0, f)
    return x

def save(name, x):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5", OUT + name + ".ogg"], input=x.astype("f4").tobytes(), check=True)

def rifle():
    s = var(.92, 1.08)
    crack = hp(noise(.02), 1800) * env(.02, .0001, .0022)
    blast = bp(noise(.16), 380 * s, 4200 * s) * env(.16, .0004, var(.020, .028))
    bark = bp(noise(.14), 620 * s, 1150 * s, 2) * env(.14, .001, .030)
    body = sweep(.16, 420 * s, 135 * s, .016) * env(.16, .0006, .034)
    bolt = metal(.07, [2350, 3720, 5200], .010)
    x = mix(.30, (0, 1.5, crack), (0, 1.5, blast), (0, 1.5, bark), (0, .95, body), (var(.040, .052), .16, bolt), (var(.070, .084), .11, metal(.06, [1850, 3100, 4600], .009)))
    return finish(space(x, .12, .34, 3800), 2.6)

def shotgun():
    s = var(.93, 1.07)
    crack = hp(noise(.03), 1400) * env(.03, .0001, .004)
    blast = bp(noise(.45), 240 * s, 3600 * s) * env(.45, .0006, var(.055, .070))
    roar = bp(noise(.5), 300 * s, 900 * s) * env(.5, .002, .085)
    body = sweep(.35, 330 * s, 88 * s, .03) * env(.35, .0008, .075)
    x = mix(.62, (0, 1.4, crack), (0, 1.7, blast), (0, 1.5, roar), (0, 1.1, body),
            (var(.235, .25), .30, metal(.09, [1250, 2100, 3300, 4700], .016)), (var(.325, .345), .36, metal(.10, [980, 1850, 2900, 4300], .019)))
    return finish(space(x, .22, .42, 3000), 3.0)

def laser():
    s = var(.95, 1.06); d = .42; t = T(d)
    f = 240 * s + 3000 * s * np.exp(-t / .045)
    ph = 2 * np.pi * np.cumsum(f) / SR
    beam = np.sin(ph + 2.6 * np.sin(ph * .503) * np.exp(-t / .09)) * env(d, .0006, .075)
    ring = np.sin(2 * np.pi * 1730 * s * t) * np.sin(2 * np.pi * 93 * t) * env(d, .002, .12)
    snap = hp(noise(.03), 2200) * env(.03, .0001, .004)
    fizz = bp(noise(d), 2600, 8200) * env(d, .002, .07) * (rng.random(int(SR * d)) < .25)
    hum = sweep(d, 520 * s, 170 * s, .05) * env(d, .002, .08)
    return finish(space(mix(d, (0, 1.3, snap), (0, 1.2, beam), (0, .35, ring), (0, .6, fizz), (0, .9, hum)), .16, .3, 5200), 2.0)

def rocket():
    s = var(.94, 1.06); d = .85; t = T(d)
    thump = sweep(.25, 380 * s, 95 * s, .03) * env(.25, .001, .055)
    pop = bp(noise(.09), 300, 3200) * env(.09, .0004, .016)
    n = noise(d); out = np.zeros_like(n)
    for lo, hi, c, w in [(350, 900, .10, .09), (800, 2200, .20, .13), (1800, 5200, .32, .18)]:
        out += bp(n, lo * s, hi * s) * np.exp(-((t - c) / w) ** 2)
    out *= 1 + .35 * np.sin(2 * np.pi * var(34, 46) * t)
    return finish(space(mix(d, (0, 1.4, thump), (0, 1.5, pop), (.015, 1.5, out)), .2, .3, 3200), 2.2)

def enemy():
    s = var(.9, 1.1)
    x = mix(.24, (0, 1.2, hp(noise(.015), 1500) * env(.015, .0001, .002)), (0, 1.6, bp(noise(.12), 700 * s, 2600 * s) * env(.12, .0005, .018)), (0, .7, sweep(.12, 700 * s, 260 * s, .012) * env(.12, .0005, .024)))
    return finish(space(x, .14, .4, 2600), 2.2)

def vent():
    d = .75; n = noise(d); t = T(d); s = var(.92, 1.08)
    shape = np.minimum(1, t / .03) * np.exp(-np.maximum(0, t - .38) / .09)
    roar = bp(n, 260 * s, 1500 * s) * (1 + .4 * np.sin(2 * np.pi * var(24, 33) * t)) + .5 * bp(noise(d), 1800, 5200)
    return finish(space(mix(d, (0, 1.2, roar * shape), (0, 1.3, bp(noise(.09), 300, 2600) * env(.09, .001, .02))), .15, .25, 3000), 1.8)

def clank():
    b = var(.8, 1.3)
    x = mix(.26, (0, .8, metal(.25, [760 * b, 1390 * b, 2230 * b, 3470 * b, 5120 * b], var(.022, .045))), (0, .7, bp(noise(.03), 900, 5000) * env(.03, .0002, .005)))
    return finish(x, 1.5)

def ricochet():
    d = .42; t = T(d); f0 = var(2600, 3900)
    f = f0 * np.exp(-t * var(1.4, 2.4)) * (1 + .012 * np.sin(2 * np.pi * var(22, 40) * t))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, .004, .10) + .7 * bp(noise(d), 1800, 6500) * env(d, .0003, .012)
    return finish(space(x, .15, .25, 4500), 1.4)

def casing():
    x = np.zeros(int(SR * .5)); at = 0; g = 1; b = var(.9, 1.15)
    for gap in (0, var(.10, .14), var(.06, .08), var(.03, .05)):
        at += gap; x = x + mix(.5, (at, g, metal(.16, [3900 * b, 5750 * b, 8100 * b], .018))); g *= .5
    return finish(x, 1.1)

def boom(d, low, crackle, size, grit=1.0):
    t = T(d); s = var(.92, 1.08)
    hit = bp(noise(.08), 400, 5000) * env(.08, .0003, .010)
    fire = bp(noise(d), 220 * s, 1900 * s) * env(d, .003, d * .17)
    roll = lp(noise(d), 420 * s) * env(d, .006, d * .26)
    sub = sweep(d, 260 * s, low, .07) * env(d, .002, d * .13)
    x = mix(d, (0, 1.6, hit), (0, 1.6, fire), (0, 2.6, roll), (0, 1.1, sub))
    for _ in range(crackle):
        a = rng.random() ** 1.5 * d * .75 + .05
        x += mix(d, (a, var(.12, .5) * grit * np.exp(-a / d * 1.6), bp(noise(.06), var(500, 1200), var(2500, 6000)) * env(.06, .0004, var(.005, .016))))
    return finish(space(x, size, .4, 2400), 2.6)

def finale():
    d = 4.6; x = np.zeros(int(SR * d))
    for a, g in ((0, 1.0), (.16, .6), (.42, .75), (.8, .4), (1.25, .3)):
        b = boom(2.4, 52, 14, .3); x += mix(d, (a, g, b))
    for _ in range(26):
        a = var(.7, 3.9); x += mix(d, (a, var(.03, .14) * (1 - a / 5), metal(.3, [420 * var(.7, 1.6), 980, 1730, 2900], var(.03, .09))))
    x += lp(noise(d), 240) * env(d, .05, 1.3) * 1.2
    return finish(x, 1.7)

takes = {"sfx_gun_m": (rifle, 6), "sfx_gun_s": (shotgun, 4), "sfx_gun_l": (laser, 4), "sfx_gun_h": (rocket, 4), "sfx_gun_enemy": (enemy, 4),
         "sfx_vent": (vent, 3), "sfx_clank": (clank, 5), "sfx_ricochet": (ricochet, 4), "sfx_casing": (casing, 4),
         "sfx_boom_small": (lambda: boom(.8, 75, 5, .18), 4), "sfx_boom_big": (lambda: boom(1.7, 58, 14, .28), 4), "sfx_boom_final": (finale, 1)}
import sys
for name, (fn, n) in takes.items():
    if len(sys.argv) > 1 and name not in sys.argv[1:]:
        continue
    for i in range(n):
        x = fn(); save("%s_%d" % (name, i + 1), x)
        if i == 0:
            F = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); F /= F.sum()
            print("%-16s %.2fs  <200Hz %2d%%  200-5k %2d%%  >5k %2d%%" % (name, len(x) / SR, 100 * F[f < 200].sum(), 100 * F[(f >= 200) & (f < 5000)].sum(), 100 * F[f >= 5000].sum()))
