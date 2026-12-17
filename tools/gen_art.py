#!/usr/bin/env python3
"""Original illustrated sprites and parallax plates for STEEL BREAKOUT."""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPR = os.path.join(ROOT, "assets", "sprites")
BG = os.path.join(ROOT, "assets", "bg")
UI = os.path.join(ROOT, "assets", "ui")
POR = os.path.join(ROOT, "assets", "portraits")
for d in (SPR, BG, UI, POR):
    os.makedirs(d, exist_ok=True)

S = 3  # supersample
F = 96


def sc(p):
    return (p[0] * S, p[1] * S)


def clamp(v, a, b):
    return max(a, min(b, v))


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def new_frame():
    return Image.new("RGBA", (F * S, F * S), (0, 0, 0, 0))


def down(im, w, h):
    return im.resize((w, h), Image.Resampling.LANCZOS)


CHARS = {
    "blue": {
        "armor": (62, 118, 176),
        "dark": (24, 46, 74),
        "deep": (14, 24, 40),
        "edge": (168, 206, 232),
        "visor": (150, 230, 255),
        "hot": (230, 250, 255),
        "pack": "antenna",
    },
    "red": {
        "armor": (158, 48, 46),
        "dark": (78, 20, 22),
        "deep": (36, 10, 12),
        "edge": (232, 150, 140),
        "visor": (255, 90, 70),
        "hot": (255, 210, 190),
        "pack": "heavy",
    },
    "green": {
        "armor": (62, 118, 64),
        "dark": (24, 52, 30),
        "deep": (12, 28, 16),
        "edge": (176, 214, 150),
        "visor": (150, 255, 120),
        "hot": (230, 255, 210),
        "pack": "optic",
    },
    "gold": {
        "armor": (176, 128, 48),
        "dark": (92, 62, 20),
        "deep": (42, 28, 10),
        "edge": (240, 214, 150),
        "visor": (255, 196, 80),
        "hot": (255, 236, 190),
        "pack": "tubes",
    },
}


def limb(draw, a, b, width, col, hi, sh):
    a = (int(a[0]), int(a[1]))
    b = (int(b[0]), int(b[1]))
    draw.line([a, b], fill=sh, width=width + 2 * S)
    draw.line([a, b], fill=col, width=width)
    draw.line([a, b], fill=hi, width=max(S, width // 5))
    r = max(S, width // 2)
    for p in (a, b):
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=col, outline=sh)


def knee(hip, foot, bend):
    return ((hip[0] + foot[0]) / 2 + bend, (hip[1] + foot[1]) / 2 - 1)


def draw_body(base, glow, pose, pal):
    d = ImageDraw.Draw(base)
    g = ImageDraw.Draw(glow)
    col = pal["armor"]
    dark = pal["dark"]
    deep = pal["deep"]
    edge = pal["edge"]
    suit = (16, 18, 22, 255)
    hip = sc(pose["hip"])
    chest = sc(pose["chest"])
    head = sc(pose["head"])
    fl = sc(pose["fl"])
    fr = sc(pose["fr"])
    hl = sc(pose["hl"])
    hr = sc(pose["hr"])
    # shadow
    d.ellipse([sc((30, 88))[0], sc((30, 88))[1], sc((66, 94))[0], sc((66, 94))[1]], fill=(0, 0, 0, 90))
    # backpack identity behind torso
    if pal["pack"] == "tubes":
        for ox in (-10, 0, 10):
            c = (chest[0] + ox * S * 0.35, chest[1] - 6 * S)
            d.rounded_rectangle(
                [c[0] - 3.2 * S, c[1] - 8 * S, c[0] + 3.2 * S, c[1] + 8 * S],
                radius=3 * S,
                fill=dark,
                outline=edge,
                width=S,
            )
            g.ellipse([c[0] - 2 * S, c[1] - 9 * S, c[0] + 2 * S, c[1] - 5 * S], fill=pal["visor"] + (180,))
    # legs: back then front. Right leg is "back" when lean >= 0 else still draw fr first if behind.
    wleg = int(7.2 * S)
    warm = int(5.4 * S)
    for foot, bend, width, shade in (
        (fr, -3.5, wleg, dark),
        (fl, 4.0, wleg, col),
    ):
        k = sc(knee(pose["hip"], (foot[0] / S, foot[1] / S), bend))
        limb(d, hip, k, width, shade if foot is fr else col, edge, deep)
        limb(d, k, foot, int(width * 0.86), shade if foot is fr else col, edge, deep)
        # boot
        bx, by = foot
        d.rounded_rectangle(
            [bx - 7 * S, by - 3 * S, bx + 8 * S, by + 3.2 * S],
            radius=2 * S,
            fill=deep,
            outline=edge,
            width=max(1, S // 1),
        )
    # back arm
    limb(d, (chest[0] - 2 * S, chest[1] + 2 * S), hr, warm, dark, edge, deep)
    # torso
    cx, cy = chest
    torso = [
        (cx - 16 * S, cy - 6 * S),
        (cx + 16 * S, cy - 4 * S),
        (cx + 13 * S, cy + 16 * S),
        (cx - 12 * S, cy + 16 * S),
    ]
    d.polygon(torso, fill=col, outline=deep)
    # chest plate
    plate = [
        (cx - 9 * S, cy - 2 * S),
        (cx + 8 * S, cy - 3 * S),
        (cx + 6 * S, cy + 10 * S),
        (cx - 7 * S, cy + 10 * S),
    ]
    d.polygon(plate, fill=mix(col, (255, 255, 255), 0.18))
    d.line([(cx, cy - 3 * S), (cx, cy + 10 * S)], fill=edge, width=max(1, S))
    # belt
    d.rectangle([cx - 12 * S, cy + 12 * S, cx + 13 * S, cy + 16 * S], fill=deep)
    d.rectangle([cx - 3 * S, cy + 12.4 * S, cx + 3 * S, cy + 15.6 * S], fill=pal["visor"])
    # front arm / weapon hand
    limb(d, (chest[0] + 4 * S, chest[1] + 1 * S), hl, warm, col, edge, deep)
    hx, hy = hl
    d.rounded_rectangle([hx - 3.5 * S, hy - 3 * S, hx + 4 * S, hy + 3.2 * S], radius=S, fill=deep, outline=edge)
    # pauldrons
    pr = 9.5 * S if pal["pack"] == "heavy" else 8 * S
    for ox, oy in ((-15, -2), (14, -3)):
        px, py = cx + ox * S, cy + oy * S
        d.ellipse([px - pr, py - pr * 0.72, px + pr, py + pr * 0.72], fill=dark, outline=edge, width=S)
        d.ellipse(
            [px - pr * 0.55, py - pr * 0.45, px + pr * 0.15, py + pr * 0.05],
            fill=mix(col, edge, 0.55),
        )
    # helmet
    hx0, hy0 = head
    hw, hh = 13.5 * S, 12.5 * S
    d.rounded_rectangle([hx0 - hw, hy0 - hh, hx0 + hw, hy0 + hh * 0.85], radius=6 * S, fill=col, outline=deep, width=S)
    d.rounded_rectangle(
        [hx0 - hw * 0.72, hy0 - hh * 0.55, hx0 + hw * 0.2, hy0 - hh * 0.05],
        radius=3 * S,
        fill=mix(col, edge, 0.65),
    )
    # cheek guards
    d.polygon(
        [(hx0 - hw, hy0), (hx0 - hw + 4 * S, hy0 + hh), (hx0 - 4 * S, hy0 + hh * 0.7)],
        fill=dark,
    )
    d.polygon(
        [(hx0 + hw, hy0 - S), (hx0 + hw - 3 * S, hy0 + hh), (hx0 + 5 * S, hy0 + hh * 0.65)],
        fill=dark,
    )
    # visor slit
    vy = hy0 + 1.5 * S
    d.rounded_rectangle(
        [hx0 - 8 * S, vy - 1.6 * S, hx0 + 9 * S, vy + 2.4 * S],
        radius=2 * S,
        fill=(8, 10, 14, 255),
    )
    g.rounded_rectangle(
        [hx0 - 7.2 * S, vy - 1.1 * S, hx0 + 8.2 * S, vy + 1.8 * S],
        radius=2 * S,
        fill=pal["hot"] + (230,),
    )
    g.rounded_rectangle(
        [hx0 - 5 * S, vy - 3.5 * S, hx0 + 6 * S, vy + 4 * S],
        radius=3 * S,
        fill=pal["visor"] + (90,),
    )
    if pal["pack"] == "antenna":
        d.line([(hx0 + 4 * S, hy0 - hh), (hx0 + 8 * S, hy0 - hh - 10 * S)], fill=edge, width=S)
        d.ellipse(
            [hx0 + 6.5 * S, hy0 - hh - 12 * S, hx0 + 10 * S, hy0 - hh - 8.5 * S],
            fill=pal["visor"],
        )
    if pal["pack"] == "optic":
        d.rounded_rectangle(
            [hx0 + hw - 2 * S, hy0 - 2 * S, hx0 + hw + 7 * S, hy0 + 3 * S],
            radius=S,
            fill=deep,
            outline=edge,
        )
        g.ellipse([hx0 + hw + S, hy0 - S, hx0 + hw + 4 * S, hy0 + 2 * S], fill=pal["hot"] + (220,))
    # rivets
    for rx, ry in ((cx - 10 * S, cy + 2 * S), (cx + 10 * S, cy + 1 * S), (cx - 8 * S, cy + 14 * S)):
        d.ellipse([rx - S, ry - S, rx + S, ry + S], fill=edge)


def compose_frame(pose, pal):
    base = new_frame()
    glow = new_frame()
    draw_body(base, glow, pose, pal)
    glow = glow.filter(ImageFilter.GaussianBlur(radius=1.6 * S))
    b = np.asarray(base).astype(np.int16)
    g = np.asarray(glow).astype(np.int16)
    k = (g[:, :, 3:4].astype(np.float32) / 255.0)
    rgb = np.clip(b[:, :, :3] + (g[:, :, :3].astype(np.float32) * k).astype(np.int16), 0, 255).astype(np.uint8)
    ba = b[:, :, 3]
    ga = g[:, :, 3]
    alpha = np.where(ba > 20, ba, np.maximum(ba, (ga.astype(np.float32) * 0.35).astype(np.int16))).astype(np.uint8)
    out = Image.fromarray(np.dstack([rgb, alpha]), "RGBA")
    return down(out, F, F)


def idle_pose(i, n=4):
    bob = math.sin(i / n * math.tau) * 1.15
    return {
        "hip": (48, 64 - bob * 0.25),
        "chest": (48, 47 - bob),
        "head": (49, 29 - bob),
        "fl": (39, 90),
        "fr": (57, 90),
        "hl": (30, 54 - bob),
        "hr": (68, 50 - bob * 0.4),
    }


def run_pose(i, n=6):
    phase = i / n * math.tau
    bob = abs(math.sin(phase)) * 2.2
    spread = math.sin(phase) * 13
    lift_l = max(0.0, math.sin(phase)) * 9
    lift_r = max(0.0, -math.sin(phase)) * 9
    return {
        "hip": (47, 63 - bob * 0.4),
        "chest": (49 + math.sin(phase) * 1.4, 46 - bob),
        "head": (50 + math.sin(phase) * 1.6, 28 - bob),
        "fl": (48 + spread, 90 - lift_l),
        "fr": (48 - spread, 90 - lift_r),
        "hl": (30 - spread * 0.35, 56 - bob),
        "hr": (70 + spread * 0.25, 48 - bob),
    }


def crouch_pose(i, n=2):
    bob = math.sin(i / max(1, n) * math.tau) * 0.6
    return {
        "hip": (48, 76 - bob),
        "chest": (50, 64 - bob),
        "head": (52, 50 - bob),
        "fl": (36, 90),
        "fr": (60, 90),
        "hl": (26, 68),
        "hr": (74, 66),
    }


def jump_pose(i, n=2):
    tuck = 6 if i == 0 else 2
    return {
        "hip": (48, 58),
        "chest": (48, 42),
        "head": (49, 26),
        "fl": (40, 78 - tuck),
        "fr": (58, 80 - tuck),
        "hl": (26, 40),
        "hr": (70, 36),
    }


def fall_pose(i, n=2):
    return {
        "hip": (48, 60 + i),
        "chest": (48, 44 + i),
        "head": (49, 28 + i),
        "fl": (40, 88),
        "fr": (58, 86),
        "hl": (28, 36),
        "hr": (68, 34),
    }


def dash_pose(i, n=3):
    lean = 4 + i * 3
    return {
        "hip": (46 + lean * 0.3, 66),
        "chest": (52 + lean * 0.45, 50),
        "head": (58 + lean * 0.35, 34),
        "fl": (34, 90),
        "fr": (50, 88),
        "hl": (70 + i * 2, 52),
        "hr": (24, 58),
    }


def downed_pose(i, n=2):
    bob = i * 1.0
    return {
        "hip": (50, 80),
        "chest": (58, 72 - bob),
        "head": (68, 64 - bob),
        "fl": (34, 90),
        "fr": (62, 90),
        "hl": (40, 84),
        "hr": (78, 78),
    }


def dead_pose(i, n=1):
    return {
        "hip": (48, 84),
        "chest": (62, 82),
        "head": (78, 80),
        "fl": (30, 88),
        "fr": (44, 90),
        "hl": (70, 86),
        "hr": (88, 84),
    }


ANIMS = [
    ("idle", idle_pose, 4),
    ("run", run_pose, 6),
    ("crouch", crouch_pose, 2),
    ("jump", jump_pose, 2),
    ("fall", fall_pose, 2),
    ("dash", dash_pose, 3),
    ("downed", downed_pose, 2),
    ("dead", dead_pose, 1),
]
COLS = 6


def build_players():
    meta = []
    for key, pal in CHARS.items():
        sheet = Image.new("RGBA", (COLS * F, len(ANIMS) * F), (0, 0, 0, 0))
        for row, (name, fn, count) in enumerate(ANIMS):
            meta.append((name, row, count))
            for col in range(count):
                frame = compose_frame(fn(col, count), pal)
                sheet.paste(frame, (col * F, row * F), frame)
        sheet.save(os.path.join(SPR, f"player_{key}.png"))
        print("player", key)
    # portrait busts
    for key, pal in CHARS.items():
        pose = idle_pose(1, 4)
        frame = compose_frame(pose, pal)
        # zoom upper body
        bust = frame.crop((18, 4, 82, 70)).resize((192, 192), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (192, 192), (12, 14, 18, 255))
        canvas.alpha_composite(bust)
        canvas.save(os.path.join(POR, f"portrait_{key}.png"))
    return meta


def rounded_metal(d, box, fill, edge, radius):
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=edge, width=2)


def build_weapons():
    specs = {
        "m": ((150, 164, 176), (40, 48, 58), (90, 170, 220)),
        "s": ((170, 120, 96), (48, 28, 24), (255, 120, 70)),
        "l": ((150, 214, 170), (20, 40, 32), (120, 255, 140)),
        "h": ((214, 176, 96), (54, 40, 18), (255, 200, 90)),
    }
    for name, (body, dark, glow) in specs.items():
        im = Image.new("RGBA", (96 * S, 40 * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        g = ImageDraw.Draw(im)
        # grip origin around x=12, y=20 in final pixels
        if name == "m":
            rounded_metal(d, [10 * S, 16 * S, 78 * S, 24 * S], body, dark, 2 * S)
            d.rectangle([16 * S, 22 * S, 28 * S, 32 * S], fill=dark)
            d.polygon([(70 * S, 16 * S), (90 * S, 14 * S), (90 * S, 22 * S), (70 * S, 24 * S)], fill=dark)
            d.rectangle([74 * S, 18 * S, 88 * S, 21 * S], fill=glow)
        elif name == "s":
            rounded_metal(d, [12 * S, 12 * S, 62 * S, 28 * S], body, dark, 3 * S)
            d.rectangle([18 * S, 24 * S, 30 * S, 36 * S], fill=dark)
            d.ellipse([40 * S, 14 * S, 58 * S, 30 * S], fill=dark, outline=glow)
            d.rectangle([60 * S, 16 * S, 88 * S, 24 * S], fill=body, outline=dark)
        elif name == "l":
            d.rectangle([8 * S, 17 * S, 92 * S, 23 * S], fill=dark)
            d.rectangle([14 * S, 18 * S, 86 * S, 22 * S], fill=body)
            g.rectangle([20 * S, 19 * S, 90 * S, 21 * S], fill=glow + (255,))
            d.rectangle([16 * S, 22 * S, 26 * S, 32 * S], fill=dark)
            d.ellipse([84 * S, 15 * S, 94 * S, 25 * S], fill=glow)
        else:
            rounded_metal(d, [14 * S, 12 * S, 80 * S, 28 * S], body, dark, 6 * S)
            d.ellipse([68 * S, 10 * S, 92 * S, 30 * S], outline=dark, width=3 * S)
            d.polygon([(78 * S, 16 * S), (94 * S, 20 * S), (78 * S, 24 * S)], fill=glow)
            d.rectangle([20 * S, 24 * S, 32 * S, 36 * S], fill=dark)
            for x in (24, 40, 56):
                d.rectangle([x * S, 13 * S, (x + 3) * S, 27 * S], fill=mix(body, (255, 255, 255), 0.3))
        im = down(im, 96, 40)
        im.save(os.path.join(SPR, f"wpn_{name}.png"))
    print("weapons")


def build_enemies():
    # 64px frames, 6 columns, rows: trooper, sniper, turret, drone, elite
    fw = 64
    sheet = Image.new("RGBA", (6 * fw, 5 * fw), (0, 0, 0, 0))
    pal_t = {
        "armor": (86, 90, 96),
        "dark": (32, 34, 38),
        "deep": (14, 14, 16),
        "edge": (180, 184, 188),
        "visor": (255, 70, 60),
        "hot": (255, 180, 160),
        "pack": "none",
    }
    pal_e = dict(pal_t)
    pal_e["armor"] = (120, 96, 64)
    pal_e["edge"] = (230, 190, 120)
    pal_e["visor"] = (255, 210, 80)
    pal_e["hot"] = (255, 240, 200)
    pal_e["pack"] = "heavy"

    def paste_pose(fn, col, row, pal, scale=0.72):
        frame = compose_frame(fn(col, 6), pal)
        small = frame.resize((int(F * scale), int(F * scale)), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (fw, fw), (0, 0, 0, 0))
        ox = (fw - small.width) // 2
        oy = fw - small.height + 2
        canvas.alpha_composite(small, (ox, oy))
        sheet.alpha_composite(canvas, (col * fw, row * fw))

    for i in range(6):
        paste_pose(run_pose, i, 0, pal_t, 0.70)
        paste_pose(crouch_pose, i % 2, 1, pal_t, 0.70)
        paste_pose(run_pose, i, 4, pal_e, 0.82)
    # turret
    for i in range(4):
        im = Image.new("RGBA", (fw * S, fw * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([16 * S, 34 * S, 112 * S, 86 * S], radius=4 * S, fill=(70, 74, 80), outline=(20, 20, 24), width=2 * S)
        d.rectangle([8 * S, 78 * S, 120 * S, 92 * S], fill=(40, 42, 46))
        ang = -0.15 + i * 0.08
        x2 = 64 * S + math.cos(ang) * 40 * S
        y2 = 40 * S + math.sin(ang) * 18 * S
        d.line([(64 * S, 42 * S), (x2, y2)], fill=(30, 32, 36), width=8 * S)
        d.line([(64 * S, 40 * S), (x2, y2 - 2 * S)], fill=(160, 40, 36), width=3 * S)
        d.ellipse([52 * S, 30 * S, 76 * S, 52 * S], fill=(50, 54, 60), outline=(200, 80, 70))
        d.ellipse([58 * S, 36 * S, 70 * S, 46 * S], fill=(255, 60, 50))
        sheet.alpha_composite(down(im, fw, fw), (i * fw, 2 * fw))
    # drone
    for i in range(4):
        im = Image.new("RGBA", (fw * S, fw * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        bob = math.sin(i / 4 * math.tau) * 4 * S
        cx, cy = 32 * S, 30 * S + bob
        d.ellipse([cx - 22 * S, cy - 10 * S, cx + 22 * S, cy + 12 * S], fill=(78, 86, 96), outline=(20, 22, 26), width=2 * S)
        d.polygon([(cx - 26 * S, cy), (cx - 40 * S, cy - 8 * S), (cx - 24 * S, cy + 6 * S)], fill=(50, 56, 64))
        d.polygon([(cx + 26 * S, cy), (cx + 40 * S, cy - 8 * S), (cx + 24 * S, cy + 6 * S)], fill=(50, 56, 64))
        d.ellipse([cx - 6 * S, cy - 4 * S, cx + 6 * S, cy + 6 * S], fill=(255, 70, 60))
        d.rectangle([cx - 2 * S, cy + 10 * S, cx + 2 * S, cy + 22 * S], fill=(40, 42, 48))
        sheet.alpha_composite(down(im, fw, fw), (i * fw, 3 * fw))
    sheet.save(os.path.join(SPR, "enemies.png"))
    print("enemies")


def build_tiles():
    tw = 32
    n = 16
    big = Image.new("RGBA", (tw * n * S, tw * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)

    def cell(i):
        return i * tw * S

    def steel(i, base, top):
        x = cell(i)
        d.rectangle([x, 0, x + tw * S, tw * S], fill=base)
        d.line([(x, 1), (x + tw * S, 1)], fill=top, width=S)
        rng = random.Random(10 + i)
        for k in range(4):
            rx = x + rng.randint(3, 28) * S
            ry = rng.randint(6, 26) * S
            d.ellipse([rx, ry, rx + 2 * S, ry + 2 * S], fill=mix(base, (255, 255, 255), 0.35))
        d.line([(x, tw * S - S), (x + tw * S, tw * S - S)], fill=mix(base, (0, 0, 0), 0.45), width=S)

    steel(0, (92, 98, 108), (180, 190, 200))
    steel(1, (62, 68, 76), (140, 148, 156))
    steel(2, (78, 84, 96), (160, 170, 180))
    steel(3, (48, 52, 60), (110, 116, 124))
    # top lip
    steel(4, (100, 108, 118), (210, 220, 230))
    d.rectangle([cell(4), 0, cell(4) + tw * S, 4 * S], fill=(186, 146, 78))
    # one-way grate
    x = cell(5)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(0, 0, 0, 0))
    d.rectangle([x, 0, x + tw * S, 8 * S], fill=(120, 128, 138, 255))
    for k in range(4):
        yy = 10 * S + k * 5 * S
        d.line([(x + 2 * S, yy), (x + tw * S - 2 * S, yy)], fill=(160, 168, 176, 220), width=S)
    # conveyor R / L
    for i, direc in ((6, 1), (7, -1)):
        x = cell(i)
        d.rectangle([x, 0, x + tw * S, tw * S], fill=(70, 62, 48))
        d.rectangle([x, 4 * S, x + tw * S, 14 * S], fill=(40, 36, 28))
        for k in range(3):
            cx0 = x + (6 + k * 9) * S
            d.polygon(
                [
                    (cx0, 18 * S),
                    (cx0 + direc * 6 * S, 24 * S),
                    (cx0, 30 * S),
                ],
                fill=(230, 180, 70),
            )
    # spikes
    x = cell(8)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(50, 52, 58))
    for k in range(4):
        cx0 = x + (4 + k * 8) * S
        d.polygon([(cx0, 28 * S), (cx0 + 4 * S, 4 * S), (cx0 + 8 * S, 28 * S)], fill=(200, 200, 206))
    # molten
    x = cell(9)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(48, 20, 12))
    rng = random.Random(3)
    for k in range(7):
        yy = rng.randint(2, 28) * S
        d.line([(x, yy), (x + tw * S, yy + rng.randint(-2, 2) * S)], fill=(255, rng.randint(90, 160), 30), width=2 * S)
    # water
    x = cell(10)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(28, 84, 112, 220))
    d.line([(x, 6 * S), (x + tw * S, 8 * S)], fill=(160, 230, 255, 180), width=2 * S)
    d.line([(x, 18 * S), (x + tw * S, 16 * S)], fill=(200, 245, 255, 120), width=S)
    # electric
    x = cell(11)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(36, 40, 64))
    d.line([(x, 4 * S), (x + tw * S, 4 * S)], fill=(120, 220, 255), width=2 * S)
    d.line([(x + 2 * S, 26 * S), (x + 16 * S, 10 * S), (x + 18 * S, 20 * S), (x + 30 * S, 8 * S)], fill=(255, 230, 90), width=2 * S)
    # bridge
    x = cell(12)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(88, 78, 64))
    d.rectangle([x + 2 * S, 2 * S, x + 14 * S, tw * S - 2 * S], fill=(120, 104, 80))
    d.rectangle([x + 18 * S, 2 * S, x + 30 * S, tw * S - 2 * S], fill=(110, 96, 74))
    # bunker
    x = cell(13)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(60, 64, 58))
    d.rectangle([x + 4 * S, 6 * S, x + 28 * S, 26 * S], fill=(28, 30, 26))
    d.rectangle([x + 8 * S, 10 * S, x + 24 * S, 16 * S], fill=(180, 60, 40))
    # cracked
    x = cell(14)
    d.rectangle([x, 0, x + tw * S, tw * S], fill=(70, 66, 62))
    d.line([(x + 4 * S, 2 * S), (x + 16 * S, 18 * S), (x + 12 * S, 30 * S)], fill=(20, 18, 16), width=S)
    d.line([(x + 16 * S, 18 * S), (x + 28 * S, 8 * S)], fill=(20, 18, 16), width=S)
    # girder
    x = cell(15)
    d.rectangle([x, 8 * S, x + tw * S, 24 * S], fill=(58, 62, 70, 255))
    d.line([(x, 8 * S), (x + tw * S, 8 * S)], fill=(190, 150, 70), width=S)
    d.line([(x, 24 * S), (x + tw * S, 24 * S)], fill=(20, 22, 26), width=S)
    down(big, tw * n, tw).save(os.path.join(SPR, "tileset.png"))
    print("tiles")


def build_fx():
    # bullets 16x16 x 6
    sheet = Image.new("RGBA", (16 * 6, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)
    colors = [
        (255, 230, 140, 255),
        (255, 180, 80, 255),
        (140, 255, 160, 255),
        (255, 200, 90, 255),
        (255, 80, 70, 255),
        (120, 220, 255, 255),
    ]
    for i, c in enumerate(colors):
        x = i * 16
        d.rounded_rectangle([x + 1, 5, x + 15, 11], radius=3, fill=c)
        d.ellipse([x + 9, 4, x + 16, 12], fill=(255, 255, 255, 230))
    sheet.save(os.path.join(SPR, "bullets.png"))
    # explosion 6 * 64
    exp = Image.new("RGBA", (64 * 6, 64), (0, 0, 0, 0))
    for i in range(6):
        im = Image.new("RGBA", (64 * S, 64 * S), (0, 0, 0, 0))
        ed = ImageDraw.Draw(im)
        r = (8 + i * 8) * S
        cx = cy = 32 * S
        ed.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 120 + i * 10, 40, 180 - i * 20))
        ed.ellipse([cx - r * 0.55, cy - r * 0.55, cx + r * 0.55, cy + r * 0.55], fill=(255, 240, 200, 220 - i * 25))
        if i > 1:
            rng = random.Random(i)
            for k in range(8):
                ang = rng.random() * math.tau
                rr = r * rng.uniform(0.4, 1.05)
                ed.ellipse(
                    [cx + math.cos(ang) * rr - 3 * S, cy + math.sin(ang) * rr - 3 * S,
                     cx + math.cos(ang) * rr + 3 * S, cy + math.sin(ang) * rr + 3 * S],
                    fill=(60, 50, 46, 200),
                )
        exp.alpha_composite(down(im, 64, 64), (i * 64, 0))
    exp.save(os.path.join(SPR, "explosion.png"))
    # muzzle 4 * 32
    mz = Image.new("RGBA", (32 * 4, 32), (0, 0, 0, 0))
    for i in range(4):
        im = Image.new("RGBA", (32 * S, 32 * S), (0, 0, 0, 0))
        ed = ImageDraw.Draw(im)
        ed.polygon(
            [(4 * S, 16 * S), (28 * S, 8 * S + i), (28 * S, 24 * S - i)],
            fill=(255, 236, 180, 230 - i * 30),
        )
        ed.ellipse([2 * S, 10 * S, 16 * S, 22 * S], fill=(255, 255, 240, 200))
        mz.alpha_composite(down(im, 32, 32), (i * 32, 0))
    mz.save(os.path.join(SPR, "muzzle.png"))
    # capsule
    cap = Image.new("RGBA", (64 * S, 96 * S), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cap)
    cd.polygon([(32 * S, 4 * S), (8 * S, 28 * S), (56 * S, 28 * S)], fill=(210, 214, 220, 230))
    cd.line([(32 * S, 28 * S), (32 * S, 40 * S)], fill=(40, 40, 44), width=S)
    cd.rounded_rectangle([16 * S, 40 * S, 48 * S, 88 * S], radius=12 * S, fill=(196, 48, 42), outline=(240, 240, 240), width=2 * S)
    cd.rectangle([16 * S, 58 * S, 48 * S, 70 * S], fill=(236, 236, 236))
    cd.ellipse([24 * S, 46 * S, 40 * S, 56 * S], fill=(255, 220, 120))
    down(cap, 48, 72).save(os.path.join(SPR, "capsule.png"))
    # chips 4 * 32 and armor chip
    chips = Image.new("RGBA", (32 * 5, 32), (0, 0, 0, 0))
    labels = ["M", "S", "L", "H", "+"]
    cols = [(120, 170, 210), (220, 120, 80), (100, 210, 120), (220, 180, 80), (140, 220, 255)]
    cdraw = ImageDraw.Draw(chips)
    for i, (ch, col) in enumerate(zip(labels, cols)):
        x = i * 32
        cdraw.rounded_rectangle([x + 4, 6, x + 28, 26], radius=3, fill=(24, 26, 30), outline=col, width=2)
        cdraw.rectangle([x + 8, 12, x + 24, 16], fill=col)
    chips.save(os.path.join(SPR, "chips.png"))
    # telegraph ring
    ring = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rd.ellipse([4, 4, 60, 60], outline=(255, 180, 60, 220), width=3)
    rd.ellipse([16, 16, 48, 48], outline=(255, 80, 60, 180), width=2)
    ring.save(os.path.join(SPR, "telegraph.png"))
    # soft ember
    ember = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    ed = ImageDraw.Draw(ember)
    ed.ellipse([2, 2, 14, 14], fill=(255, 150, 50, 180))
    ed.ellipse([5, 5, 11, 11], fill=(255, 230, 180, 220))
    ember.save(os.path.join(SPR, "ember.png"))
    print("fx")


def vgrad(img, top, bot):
    w, h = img.size
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / (h - 1)
        col = tuple(int(top[i] * (1 - t) + bot[i] * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=col)


def blob(d, x, y, rx, ry, col, w):
    for s in (-w, 0, w):
        d.ellipse([x + s - rx, y - ry, x + s + rx, y + ry], fill=col)


def build_backgrounds():
    W, H = 1024, 576
    themes = [
        # sky top, sky bot, far, mid, fire, accent
        {"id": 1, "sky": ((78, 86, 96), (28, 30, 34)), "far": (42, 46, 52), "mid": (22, 24, 28), "glow": (255, 120, 40), "kind": "outpost"},
        {"id": 2, "sky": ((64, 28, 22), (18, 8, 8)), "far": (48, 22, 18), "mid": (24, 10, 8), "glow": (255, 90, 20), "kind": "slag"},
        {"id": 3, "sky": ((90, 94, 98), (40, 42, 46)), "far": (52, 54, 58), "mid": (24, 26, 30), "glow": (255, 140, 60), "kind": "canyon"},
        {"id": 4, "sky": ((120, 132, 146), (60, 70, 86)), "far": (70, 78, 90), "mid": (30, 36, 46), "glow": (190, 220, 255), "kind": "sky"},
        {"id": 5, "sky": ((28, 22, 20), (8, 6, 8)), "far": (36, 24, 20), "mid": (16, 12, 12), "glow": (255, 100, 30), "kind": "shaft"},
        {"id": 6, "sky": ((20, 40, 48), (8, 16, 22)), "far": (24, 48, 56), "mid": (10, 22, 28), "glow": (80, 220, 210), "kind": "canal"},
        {"id": 7, "sky": ((16, 18, 36), (6, 6, 14)), "far": (24, 28, 52), "mid": (10, 12, 28), "glow": (120, 180, 255), "kind": "storm"},
        {"id": 8, "sky": ((48, 42, 36), (16, 14, 12)), "far": (42, 36, 30), "mid": (20, 16, 14), "glow": (255, 150, 50), "kind": "mine"},
        {"id": 9, "sky": ((10, 14, 28), (4, 6, 12)), "far": (18, 24, 40), "mid": (8, 10, 18), "glow": (255, 214, 140), "kind": "night"},
        {"id": 10, "sky": ((18, 10, 12), (4, 2, 4)), "far": (32, 14, 12), "mid": (10, 6, 8), "glow": (255, 80, 30), "kind": "throne"},
    ]
    for th in themes:
        rng = random.Random(1000 + th["id"])
        layers = []
        sky = Image.new("RGB", (W, H))
        vgrad(sky, th["sky"][0], th["sky"][1])
        sd = ImageDraw.Draw(sky)
        # clouds / smoke periodic
        for k in range(18):
            x = int((k / 18) * W)
            y = 40 + int(80 * (0.5 + 0.5 * math.sin(k * 1.7 + th["id"])))
            blob(sd, x, y, rng.randint(50, 120), rng.randint(12, 28), mix(th["sky"][0], (255, 255, 255), 0.08) + (255,), W)
        layers.append(sky)
        far = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        fd = ImageDraw.Draw(far)
        base_y = int(H * 0.78)
        if th["kind"] == "canyon":
            fd.polygon([(0, H), (0, 80), (180, 160), (300, 40), (460, 180), (700, 30), (860, 150), (W, 70), (W, H)], fill=th["far"] + (255,))
            # wrap seams by mirroring edge mountains: redraw shifted
        elif th["kind"] == "shaft":
            for x in range(0, W, 70):
                fd.rectangle([x, 0, x + 28, H], fill=th["far"] + (255,))
                fd.rectangle([x + 8, 0, x + 14, H], fill=mix(th["far"], th["glow"], 0.25) + (255,))
        else:
            x = 0
            while x < W:
                tw = rng.randint(40, 110)
                thh = int(90 + 220 * (0.5 + 0.5 * math.sin(2 * math.pi * x / W * 3 + th["id"])))
                for s in (-W, 0, W):
                    fd.rectangle([x + s, base_y - thh, x + s + tw, H], fill=th["far"] + (255,))
                    wy = base_y - 18
                    while wy > base_y - thh + 12:
                        wx = x + 8
                        while wx < x + tw - 10:
                            if ((wx * 3 + wy + th["id"]) % 7) > 2:
                                lit = th["glow"] if ((wx + wy) % 5 == 0) else mix(th["far"], (180, 190, 200), 0.25)
                                for sh in (-W, 0, W):
                                    fd.rectangle([wx + sh, wy, wx + sh + 5, wy + 8], fill=lit + (255,))
                            wx += 14
                        wy -= 18
                x += tw + rng.randint(10, 26)
        layers.append(far)
        mid = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        md = ImageDraw.Draw(mid)
        # girders
        for k in range(8):
            x = int((k / 8) * W)
            for s in (-W, 0, W):
                md.rectangle([x + s, 0, x + s + 10, H], fill=th["mid"] + (180,))
                md.line([(x + s, 0), (x + s + 140, H)], fill=th["mid"] + (140,), width=4)
        if th["kind"] in ("outpost", "slag", "mine", "throne"):
            for k in range(6):
                x = int((k + 0.3) / 6 * W)
                blob(md, x, int(H * 0.72), 70, 24, th["glow"] + (90,), W)
        if th["kind"] == "storm":
            for k in range(5):
                x = int((k / 5) * W + 30)
                y = 80 + k * 30
                md.line([(x, y), (x + 20, y + 40), (x + 10, y + 40), (x + 40, y + 100)], fill=th["glow"] + (200,), width=3)
        if th["kind"] == "sky":
            # giant barrel silhouette
            md.polygon([(40, 360), (700, 200), (760, 230), (80, 400)], fill=th["mid"] + (230,))
            md.polygon([(200, 420), (900, 250), (960, 290), (250, 470)], fill=(20, 24, 32, 230))
        if th["kind"] == "night":
            for k in range(4):
                cx = int((k + 0.5) / 4 * W)
                md.ellipse([cx - 90, 180, cx + 90, 360], outline=th["glow"] + (160,), width=6)
            # searchlight
            md.polygon([(120, 40), (40, H), (220, H)], fill=(255, 244, 210, 28))
        if th["kind"] == "throne":
            md.ellipse([250, 40, 780, 540], outline=(255, 60, 30, 140), width=10)
            md.ellipse([330, 120, 700, 460], outline=(80, 170, 255, 120), width=4)
            md.ellipse([470, 250, 560, 340], fill=(255, 80, 30, 160))
        if th["kind"] == "canal":
            md.rectangle([0, int(H * 0.62), W, H], fill=(16, 90, 110, 90))
        layers.append(mid)
        near = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        nd = ImageDraw.Draw(near)
        # foreground frame shapes
        nd.polygon([(0, H), (0, int(H * 0.55)), (80, int(H * 0.7)), (40, H)], fill=(0, 0, 0, 150))
        nd.polygon([(W, H), (W, int(H * 0.5)), (W - 120, int(H * 0.72)), (W - 30, H)], fill=(0, 0, 0, 150))
        for k in range(10):
            x = int((k / 10) * W)
            blob(nd, x, H - 10, rng.randint(30, 80), rng.randint(8, 18), (0, 0, 0, 70), W)
        # embers
        for k in range(16):
            x = int((k / 16) * W)
            y = rng.randint(int(H * 0.4), int(H * 0.9))
            blob(nd, x, y, 3, 3, th["glow"] + (180,), W)
        layers.append(near)
        names = ["sky", "far", "mid", "near"]
        for im, name in zip(layers, names):
            path = os.path.join(BG, f"stage{th['id']}_{name}.webp")
            im.save(path, "WEBP", quality=74, method=4)
        print("bg", th["id"])


def build_splash_and_icons():
    W, H = 960, 540
    splash = Image.new("RGBA", (W, H), (8, 10, 14, 255))
    vgrad(splash, (28, 32, 40), (6, 7, 10))
    d = ImageDraw.Draw(splash)
    # industrial skyline
    for k, bh in enumerate([180, 260, 140, 300, 200, 240, 160, 280]):
        x = k * 120
        d.rectangle([x, H - bh, x + 100, H], fill=(18, 20, 26))
        for wy in range(H - bh + 16, H - 20, 22):
            for wx in range(x + 10, x + 86, 16):
                if (wx + wy) % 3:
                    d.rectangle([wx, wy, wx + 6, wy + 10], fill=(255, 150, 70, 180) if (wx * wy) % 7 == 0 else (80, 90, 100))
    d.rectangle([0, H - 70, W, H], fill=(10, 11, 14))
    # squad
    order = ["blue", "red", "green", "gold"]
    for i, key in enumerate(order):
        pose = idle_pose(i % 4, 4)
        fr = compose_frame(pose, CHARS[key]).resize((150, 150), Image.Resampling.LANCZOS)
        splash.alpha_composite(fr, (150 + i * 180, 250))
        # weapon hint
    # chevron
    d.polygon([(480, 70), (560, 150), (480, 130), (400, 150)], outline=(214, 170, 90), width=3)
    splash.convert("RGB").save(os.path.join(UI, "boot_splash.png"), "PNG")
    # icons from blue helmet crop
    bust = Image.open(os.path.join(POR, "portrait_blue.png")).convert("RGBA")
    for size, name in ((128, "icon.png"), (144, "icon_144.png"), (180, "icon_180.png"), (512, "icon_512.png"), (32, "icon_32.png")):
        im = bust.resize((size, size), Image.Resampling.LANCZOS)
        bg = Image.new("RGBA", (size, size), (12, 16, 24, 255))
        bg.alpha_composite(im)
        path = os.path.join(ROOT, "icon.png") if name == "icon.png" else os.path.join(UI, name)
        bg.convert("RGB").save(path, "PNG")
    # ui panel noise
    panel = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    print("splash+icons")


def build_preview():
    blue = Image.open(os.path.join(SPR, "player_blue.png"))
    red = Image.open(os.path.join(SPR, "player_red.png"))
    tiles = Image.open(os.path.join(SPR, "tileset.png"))
    enemies = Image.open(os.path.join(SPR, "enemies.png"))
    prev = Image.new("RGBA", (900, 520), (20, 22, 26, 255))
    prev.alpha_composite(blue.crop((0, 0, 96 * 4, 96 * 2)), (10, 10))
    prev.alpha_composite(red.crop((0, 96, 96 * 6, 96 * 2)), (10, 210))
    prev.alpha_composite(tiles.resize((512, 32), Image.Resampling.NEAREST), (10, 420))
    prev.alpha_composite(enemies.crop((0, 0, 64 * 6, 64 * 2)), (420, 10))
    prev.save(os.path.join(UI, "preview.png"))
    print("preview")


if __name__ == "__main__":
    build_players()
    build_weapons()
    build_enemies()
    build_tiles()
    build_fx()
    build_backgrounds()
    build_splash_and_icons()
    build_preview()
    print("ART_OK")
