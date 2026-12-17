"""Fireball flipbook, muzzle flames and glow. Run from the project root: python3 tools/gen_fx.py"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom
rng = np.random.default_rng(7)

def fbm(n, octs=5, base=4):
    out = np.zeros((n, n)); a = 1
    for o in range(octs):
        c = base * 2 ** o; g = rng.random((c + 3, c + 3)); out += a * zoom(g, n / c, order=3)[:n, :n]; a *= .55
    out -= out.min(); return out / out.max()

def heat(v):
    """0..1 to black-body-like fire colour."""
    k = np.array([0, .18, .38, .58, .78, 1]); r = [10, 95, 225, 255, 255, 255]; g = [8, 22, 78, 160, 226, 252]; b = [8, 12, 14, 38, 120, 228]
    return np.stack([np.interp(v, k, c) for c in (r, g, b)], -1)

def fireball(N=160, cols=6, rows=5, takes=1):
    M = N * 2; y, x = np.mgrid[0:M, 0:M] / M * 2 - 1; d = np.hypot(x, y); ang = np.arctan2(y, x)
    n1, n2, n3 = fbm(M * 2, 5, 11), fbm(M * 2, 5, 22), fbm(M, 4, 4)
    sheet = Image.new("RGBA", (N * cols, N * rows))
    tot = cols * rows
    for i in range(tot):
        t = i / (tot - 1); R = .16 + .66 * (1 - np.exp(-t * 5.2))
        # Sample the noise outwards so billows roll away from the centre.
        s = 1 - .5 * (1 - np.exp(-t * 3))
        u = (x * s * .5 + .5) * M + M * .5; v = (y * s * .5 + .5 + t * .06) * M + M * .5
        a = map_coordinates(n1, [v % (2 * M - 1), u % (2 * M - 1)], order=1); b = map_coordinates(n2, [(v * 1.3) % (2 * M - 1), (u * 1.3) % (2 * M - 1)], order=1)
        lump = a * .65 + b * .35; lump = (lump - lump.mean()) / lump.std() * .17
        edge = R * (1 + lump * .85 + (n3 - .5) * .28) - d
        dens = np.clip(edge / (.09 + .12 * t), 0, 1)
        burn = np.clip(1.22 - t * 1.9 + lump * 2.3 - d / max(R, .05) * .35, 0, 1)
        col = heat(burn); smoke = 52 + 70 * np.clip(lump * 2 + .4, 0, 1)
        cool = np.clip((.30 - burn) / .30, 0, 1)[..., None]; col = col * (1 - cool) + smoke[..., None] * np.array([1, .93, .86]) * cool
        alpha = dens * (1 - np.clip((t - .45) / .55, 0, 1) ** 1.3)
        im = np.dstack([col, alpha * 255]); im[..., :3] = np.clip(im[..., :3], 0, 255)
        sheet.paste(Image.fromarray(im.astype("uint8"), "RGBA").resize((N, N), Image.LANCZOS), ((i % cols) * N, (i // cols) * N))
    return sheet

def muzzle(w=192, h=128, cells=4, length=.82, width=.2, lobes=2, tint=None):
    sheet = Image.new("RGBA", (w * cells, h))
    for c in range(cells):
        W, H = w * 2, h * 2; y, x = np.mgrid[0:H, 0:W]; x = x / W; y = (y / H - .5) * H / W
        n = zoom(fbm(W, 5, 6), 1)[:H, :W]; n = (n - n.mean()) / n.std()
        L = length * rng.uniform(.82, 1.1); px = np.clip(x / L, 0, 1.4)
        prof = width * (np.sin(np.clip(px, 0, 1) * np.pi) ** .55) * (1 - .45 * px) + .006
        f = np.clip((prof * (1 + n * .33) - np.abs(y + n * .012 * px)) / (prof * .75 + 1e-4), 0, 1) * np.clip((1.0 - px + n * .10) * 4, 0, 1) * (x > .004)
        for k in range(lobes):
            for sgn in (-1, 1):
                a = sgn * rng.uniform(.65, 1.15); l = rng.uniform(.14, .26); u = x * np.cos(a) + y * np.sin(a); v = -x * np.sin(a) + y * np.cos(a)
                q = np.clip(u / l, 0, 1); pw = .032 * np.sin(q * np.pi) ** .6 * (1 - .4 * q)
                f = np.maximum(f, np.clip((pw * (1 + n * .4) - np.abs(v)) / (pw * .7 + 1e-4), 0, 1) * (u > 0) * (u < l))
        core = np.clip(f * 1.15 - px * .35, 0, 1); col = heat(np.clip(.35 + core * .75, 0, 1))
        if tint is not None:
            lum = np.clip(.25 + core, 0, 1)[..., None]; col = np.array(tint) * (1 - lum ** 2.2) + 255 * lum ** 2.2
        im = np.dstack([np.clip(col, 0, 255), np.clip(f * 1.4, 0, 1) * 255])
        sheet.paste(Image.fromarray(im.astype("uint8"), "RGBA").resize((w, h), Image.LANCZOS), (c * w, 0))
    return sheet

fireball().save("assets/rig/fx_fireball.png")
muzzle().save("assets/rig/fx_muzzle_m.png")
muzzle(length=.7, width=.34, lobes=3).save("assets/rig/fx_muzzle_s.png")
muzzle(length=.8, width=.13, lobes=3, tint=(40, 255, 160)).save("assets/rig/fx_muzzle_l.png")
y, x = np.mgrid[0:128, 0:128] / 63.5 - 1; g = np.clip(1 - np.hypot(x, y), 0, 1) ** 2.2
Image.fromarray(np.dstack([np.full((128, 128, 3), 255), g * 255]).astype("uint8"), "RGBA").save("assets/rig/fx_glow.png")
