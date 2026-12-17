"""Cut the still hero art into jointed parts for scenes/vfx/hero_rig.gd.

Run from the project root:  python3 tools/gen_rig.py
Writes assets/rig/rig_<name>.png (one atlas each) and scenes/vfx/rig_data.gd.
All coordinates below are pixels in the source picture, facing right.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC = "assets/aaa/"
K = 0.6  # atlas scale

# Leg pieces come from the leading leg, which is a clean side view; both legs reuse them.
def legs(dx=0.0, tx=0.0):
    return {
        "thigh": ([(72 + tx, 222), (84 + tx, 205), (112 + tx, 200), (134 + tx, 214), (142 + tx, 240), (134 + tx, 275), (121 + tx, 300),
                   (112 + tx, 324), (98 + tx, 334), (78 + tx, 334), (62 + tx, 318), (60 + tx, 280), (64 + tx, 240)], (104 + tx, 230), (88 + tx, 322)),
        "shin": ([(172 + dx, 338), (186 + dx, 326), (206 + dx, 340), (226 + dx, 358), (226 + dx, 400), (232 + dx, 432), (212 + dx, 446),
                  (190 + dx, 456), (170 + dx, 448), (168 + dx, 420), (160 + dx, 392), (160 + dx, 360)], (190 + dx, 330), (190 + dx, 440)),
        "knee": ([(172 + dx, 318), (186 + dx, 312), (202 + dx, 318), (212 + dx, 298), (226 + dx, 300), (238 + dx, 322), (234 + dx, 346),
                  (222 + dx, 362), (206 + dx, 344), (196 + dx, 348), (178 + dx, 344), (170 + dx, 332)], (190 + dx, 330), (190 + dx, 360)),
        "foot": ([(166 + dx, 440), (176 + dx, 424), (200 + dx, 424), (222 + dx, 432), (244 + dx, 452), (270 + dx, 466), (272 + dx, 490),
                  (160 + dx, 490), (160 + dx, 462)], (190 + dx, 440), (190 + dx, 482)),
    }

HEROES = {
    "marcus": {
        "file": "hero_marcus.png", "tint": (0.62, 0.78, 1.05), "chest": (4, 2), "aim": 2.0,
        "head": ([(104, 0), (208, 0), (208, 62), (194, 84), (166, 85), (140, 74), (120, 60), (106, 44)], (146, 74)),
        "arms": ([(70, 62), (95, 55), (114, 62), (126, 80), (132, 83), (192, 86), (224, 90), (224, 70), (272, 68), (272, 90), (310, 90), (318, 82),
                  (326, 96), (369, 100), (369, 120), (336, 128), (300, 140), (282, 154), (250, 178), (218, 192), (202, 188), (186, 163), (176, 147),
                  (150, 158), (125, 170), (100, 166), (88, 152), (81, 136), (78, 120), (60, 114), (54, 98), (58, 80)], (98, 94), (362, 109)),
        "legs": legs(),
    },
    "rex": {
        "file": "hero_rex.png", "tint": None, "chest": (0, 0), "aim": 31.0,
        "head": ([(96, 0), (200, 0), (200, 62), (184, 84), (160, 76), (136, 62), (112, 52), (98, 40)], (134, 66)),
        "arms": ([(62, 64), (80, 57), (100, 62), (113, 78), (114, 98), (106, 116), (108, 138), (118, 158), (142, 180), (164, 188), (200, 206), (196, 196),
                  (178, 184), (176, 172), (190, 158), (206, 158), (226, 178), (252, 206), (258, 236), (285, 262), (375, 318), (375, 356), (340, 348),
                  (256, 306), (214, 300), (160, 284), (118, 238), (120, 214), (90, 196), (56, 182), (44, 160), (50, 140), (46, 118), (44, 92), (50, 74)],
                 (84, 92), (367, 322)),
        "legs": legs(2, -2),
    },
    "elena": {
        "file": "hero_elena.png", "tint": (0.62, 0.82, 0.68), "chest": (-10, 0), "aim": 2.5,
        "head": ([(90, 0), (186, 0), (186, 56), (168, 80), (146, 80), (124, 66), (104, 50), (92, 34)], (130, 68)),
        "arms": ([(72, 74), (90, 66), (106, 76), (110, 96), (118, 80), (124, 78), (184, 80), (212, 80), (212, 62), (264, 62), (264, 82), (330, 88),
                  (382, 98), (382, 122), (300, 126), (270, 140), (236, 162), (206, 180), (194, 174), (170, 154), (166, 138), (140, 154), (114, 163),
                  (104, 150), (94, 136), (84, 122), (70, 106), (62, 90)], (90, 92), (378, 104)),
        "legs": legs(-10, -4),
    },
    "leo": {
        "file": "hero_leo.png", "tint": (1.05, 0.78, 0.36), "chest": (2, 2), "aim": 2.0,
        "head": ([(106, 0), (206, 0), (206, 60), (192, 84), (164, 84), (138, 72), (120, 60), (108, 44)], (146, 74)),
        "arms": ([(66, 66), (88, 57), (108, 64), (120, 78), (130, 80), (190, 82), (226, 84), (226, 60), (282, 60), (282, 84), (318, 82), (330, 92),
                  (372, 100), (372, 120), (340, 128), (306, 140), (280, 156), (240, 178), (212, 192), (200, 186), (184, 163), (176, 147), (150, 158),
                  (120, 172), (98, 166), (86, 152), (80, 136), (76, 118), (54, 108), (52, 90), (56, 76)], (92, 94), (369, 107)),
        "legs": legs(-5, -2),
    },
}
W = 419.0
def mir(pts):
    return [(W - x, y) for x, y in pts]
HEROES["trooper"] = {
    "file": "enemy_trooper.png", "flip": True, "tint": (0.62, 0.62, 0.6), "chest": (62, 12), "waist": 36, "aim": 1.5,
    "head": (mir([(150, 0), (252, 0), (252, 44), (236, 62), (206, 80), (184, 99), (166, 92), (152, 60)]), (W - 206, 78)),
    "arms": (mir([(0, 108), (36, 92), (98, 92), (98, 80), (140, 80), (140, 98), (182, 98), (176, 118), (196, 126), (212, 106), (214, 88), (236, 72),
                  (262, 72), (282, 92), (284, 112), (270, 138), (258, 152), (246, 164), (222, 182), (206, 200), (180, 203), (146, 192), (108, 172),
                  (74, 164), (58, 142), (28, 142), (0, 128)]), (W - 246, 100), (W - 8, 118)),
    "legs": {
        "thigh": (mir([(300, 238), (286, 222), (252, 218), (222, 226), (196, 252), (172, 282), (168, 306), (176, 326), (190, 338), (206, 338), (240, 314), (276, 290), (298, 262)]), (W - 264, 246), (W - 188, 328)),
        "shin": (mir([(206, 338), (188, 322), (172, 340), (150, 358), (146, 400), (136, 444), (152, 460), (176, 472), (200, 462), (200, 430), (216, 396), (216, 366)]), (W - 187, 330), (W - 177, 456)),
        "knee": (mir([(206, 320), (190, 312), (176, 314), (166, 300), (150, 298), (138, 322), (140, 350), (152, 364), (166, 346), (184, 350), (200, 346), (206, 334)]), (W - 187, 330), (W - 184, 360)),
        "foot": (mir([(202, 456), (194, 438), (170, 438), (146, 446), (126, 466), (94, 484), (92, 512), (204, 512), (204, 480)]), (W - 177, 456), (W - 177, 508)),
    },
}
BELT = {"marcus": 214, "rex": 216, "elena": 214, "leo": 214, "trooper": 232}

def load(cfg):
    im = Image.open(SRC + cfg["file"]).convert("RGBA")
    return im.transpose(Image.FLIP_LEFT_RIGHT) if cfg.get("flip") else im

def mask(size, pts, blur=0.7):
    big = Image.new("L", (size[0] * 4, size[1] * 4), 0)
    ImageDraw.Draw(big).polygon([(x * 4, y * 4) for x, y in pts], fill=255)
    return big.resize(size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(blur))

def cut(im, m):
    a = np.array(im).astype(float)
    a[..., 3] *= np.array(m) / 255.0
    return Image.fromarray(a.astype("uint8"), "RGBA")

def tinted(im, tint):
    if tint is None:
        return im
    a = np.array(im).astype(float)
    lum = a[..., :3] @ np.array([0.6, 0.25, 0.15])
    for c in range(3):
        a[..., c] = np.clip(lum * 1.05 * tint[c], 0, 255)
    return Image.fromarray(a.astype("uint8"), "RGBA")

REX = load(HEROES["rex"])
# Rex holds his gun low, so his breastplate is the only one fully visible.
CHEST = cut(REX, mask(REX.size, [(96, 62), (116, 56), (150, 78), (184, 86), (198, 100), (202, 140), (190, 172), (176, 196), (100, 196), (92, 150), (112, 118)], 1.2))

def torso(name, cfg, im):
    size = im.size
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    cx, cy = cfg["chest"]
    wx = cfg.get("waist", cx)
    nx, ny = cfg["head"][1]
    d.polygon([(nx - 26, ny - 18), (nx + 18, ny - 16), (nx + 30, ny + 22), (nx - 34, ny + 24)], fill=(26, 26, 30, 255))
    body = [(62 + cx, 80 + cy), (84 + cx, 62 + cy), (130 + cx, 66 + cy), (184 + cx, 92 + cy), (196 + cx, 120 + cy), (186 + cx, 160 + cy), (172 + wx, 200), (84 + wx, 200), (72 + (cx + wx) // 2, 150 + cy)]
    d.polygon(body, fill=(34, 34, 38, 255))
    out = out.filter(ImageFilter.GaussianBlur(0.8))
    fill = tinted(CHEST, cfg["tint"])
    a = np.array(fill).astype(float); a[..., :3] *= 0.8
    fill = Image.fromarray(a.astype("uint8"), "RGBA")
    layer = Image.new("RGBA", size, (0, 0, 0, 0)); layer.paste(fill, (cx, cy)); out.alpha_composite(layer)
    keep = np.array(mask(size, [(0, 0), (size[0], 0), (size[0], BELT[name]), (0, BELT[name])], 0.6)).astype(float)
    for k in ("arms", "head"):
        # Grow the hole so no rim of the old arm or helmet is left behind.
        keep *= 1 - np.array(mask(size, cfg[k][0], 0.8).filter(ImageFilter.MaxFilter(9))) / 255.0
    # Anything out past the chest belongs to the gun or the far arm.
    xs = np.arange(size[0])[None, :]
    keep[:200] *= np.clip((205 + cx - xs) / 4.0, 0, 1)
    out.alpha_composite(cut(im, Image.fromarray(keep.astype("uint8"), "L")))
    return biggest(out)

def biggest(im):
    """Drop crumbs: keep only the largest connected blob."""
    from scipy import ndimage
    a = np.array(im)
    lab, n = ndimage.label(ndimage.binary_opening(a[..., 3] > 40, iterations=3))
    if n > 1:
        main_blob = lab == 1 + int(np.argmax(ndimage.sum(lab > 0, lab, range(1, n + 1))))
    else:
        main_blob = lab > 0
    a[..., 3] = np.where(ndimage.binary_dilation(main_blob, iterations=4), a[..., 3], 0)
    return Image.fromarray(a, "RGBA")

def rex_arms(im, cfg):
    """His far forearm has no visible upper arm once the gun is levelled: grow one behind it."""
    arm = cut(im, mask(im.size, cfg["arms"][0]))
    patch = cut(im, mask(im.size, [(192, 160), (210, 160), (234, 186), (226, 204), (206, 202), (186, 180)], 1.0))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(out).line([(158, 146), (206, 180)], fill=(48, 16, 15, 255), width=32)
    for dx, dy in ((-44, -30), (-22, -15)):
        layer = Image.new("RGBA", im.size, (0, 0, 0, 0)); layer.paste(patch, (dx, dy)); out.alpha_composite(layer)
    out.alpha_composite(arm)
    return out

def hips(name, cfg, im):
    tx, ty = cfg["legs"]["thigh"][1]
    b = BELT[name]
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    d.polygon([(tx - 26, b - 12), (tx + 58, b - 12), (tx + 52, b + 22), (tx + 34, b + 42), (tx + 10, b + 40), (tx - 18, b + 22)], fill=(30, 30, 34, 255))
    if name != "trooper":
        out.alpha_composite(cut(im, mask(im.size, [(tx + 34, b - 8), (tx + 66, b - 8), (tx + 64, b + 22), (tx + 52, b + 46), (tx + 38, b + 46)])))
    return out

def main():
    os.makedirs("assets/rig", exist_ok=True)
    data = []
    for name, cfg in HEROES.items():
        im = load(cfg)
        pad = 24
        parts = {
            "torso": (torso(name, cfg, im), cfg["legs"]["thigh"][1], cfg["arms"][1]),
            "hips": (hips(name, cfg, im), cfg["legs"]["thigh"][1], cfg["legs"]["thigh"][1]),
            "head": (cut(im, mask(im.size, cfg["head"][0])), cfg["head"][1], cfg["head"][1]),
            "arms": (rex_arms(im, cfg) if name == "rex" else cut(im, mask(im.size, cfg["arms"][0])), cfg["arms"][1], cfg["arms"][2]),
        }
        for k, (poly, a, b) in cfg["legs"].items():
            parts[k] = (cut(im, mask(im.size, poly)), a, b)
        x = y = rowh = 0
        sheet = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        rows = []
        for k, (pim, a, b) in parts.items():
            box = pim.getchannel("A").point(lambda v: 255 if v > 4 else 0).getbbox()
            c = pim.crop(box)
            w, h = max(1, round(c.width * K)), max(1, round(c.height * K))
            pre = np.array(c).astype(float); al = pre[..., 3:] / 255.0; pre[..., :3] *= al
            small = np.array(Image.fromarray(pre.astype("uint8"), "RGBA").resize((w, h), Image.LANCZOS)).astype(float)
            sa = np.maximum(small[..., 3:] / 255.0, 1e-3); small[..., :3] = np.clip(small[..., :3] / sa, 0, 255)
            c = Image.fromarray(small.astype("uint8"), "RGBA")
            if x + w + 4 > 512:
                x = 0; y += rowh + 4; rowh = 0
            sheet.paste(c, (x, y))
            rows.append('\t\t"%s": [Rect2(%d, %d, %d, %d), Vector2(%.1f, %.1f), Vector2(%.1f, %.1f)],' % (
                k, x, y, w, h, a[0] - box[0], a[1] - box[1], b[0] - a[0], b[1] - a[1]))
            x += w + 4; rowh = max(rowh, h)
        sheet = sheet.crop((0, 0, 512, (y + rowh + 7) // 4 * 4))
        sheet.save("assets/rig/rig_%s.png" % name)
        nx, ny = cfg["head"][1]; tx, ty = cfg["legs"]["thigh"][1]
        data.append('\t"%s": {\n\t\t"aim": %.1f, "neck": Vector2(%.1f, %.1f),\n%s\n\t},' % (name, cfg["aim"], nx - tx, ny - ty, "\n".join(rows)))
    open("scenes/vfx/rig_data.gd", "w").write(
        "extends RefCounted\n## Generated by tools/gen_rig.py: atlas rect, pivot inside the part, vector from pivot to its far joint.\n"
        "const K := %.2f\nconst PARTS := {\n%s\n}\n" % (K, "\n".join(data)))

main()
