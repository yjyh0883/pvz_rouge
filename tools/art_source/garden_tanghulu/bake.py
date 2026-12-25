#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for garden_tanghulu (tanghulu javelin zombie)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake garden_tanghulu Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 240, 180
BASE = 176
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((62, 57), (0.52, 0.90)),
    "torso":          ((52, 60), (0.50, 0.88)),
    "near_arm":       ((46, 60), (0.58, 0.14)),
    "near_arm_stump": ((46, 60), (0.58, 0.14)),
    "far_arm":        ((56, 57), (0.84, 0.14)),
    "hips":           ((56, 48), (0.52, 0.20)),
    "near_leg_boot":  ((36, 60), (0.64, 0.05)),
    "far_leg_boot":   ((36, 60), (0.64, 0.05)),
    "straw_full":     ((56, 87), (0.30, 0.78)),
    "straw_empty":    ((40, 86), (0.22, 0.78)),
    "skewer":         ((68, 13), (0.62, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 102.0) / 84.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 181.0) / 58.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 178)), out.crop((0, 0, w, 178))).getbbox() is None
    return out


JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = jaw_frame(parts["head"], op)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), L) for n, im in parts.items()}


def paint(c: Image.Image, name: str, anchor: tuple[float, float], angle_deg: float = 0.0) -> None:
    src = sprites[name]; px, py = SPEC[name][1]; ax, ay = anchor
    a = math.radians(angle_deg); co, si = math.cos(a), math.sin(a)
    x = src.width * px; y = src.height * py
    c.alpha_composite(src.transform(c.size, Image.Transform.AFFINE, (co, -si, x - (co * ax - si * ay) * S, si, co, y - (si * ax + co * ay) * S), B))


def point_world(name: str, anchor: tuple[float, float], angle_deg: float, uv: tuple[float, float]) -> tuple[float, float]:
    w, h = SPEC[name][0]; px, py = SPEC[name][1]
    x = (uv[0] - px) * w; y = (uv[1] - py) * h
    a = math.radians(angle_deg); co, si = math.cos(a), math.sin(a)
    return anchor[0] + co * x + si * y, anchor[1] - si * x + co * y


def footlock(c: Image.Image, name: str, hip: tuple[float, float], foot: tuple[float, float]) -> None:
    im = sprites[name]; w, h = im.size
    x0 = w * SPEC[name][1][0]; y0 = h * SPEC[name][1][1]
    x1 = w * 0.44; y1 = h - round(2.5 * S)
    hx, hy = hip; fx, fy = foot
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0; ty = hy * S - dy * y0
    c.alpha_composite(im.transform(c.size, Image.Transform.AFFINE, (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy), B))


def step(u: float, phase: float, cx: float) -> tuple[float, float]:
    q = (u + phase) % 1.0
    dx = 21.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 6.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, prop: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    cx_base = 132.0
    show_skewer = False
    skewer_ang = 0.0
    prop_ang = 4.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx_base + 0.6 * sw, 120.0 - 1.4 * abs(sw)
        pitch = 4.0 + 2.0 * sw
        head_pitch = pitch + 1.5 * sw_h
        f_foot = step(u, 0.0, cx_base + 11.0)
        r_foot = step(u, 0.5, cx_base - 13.0)
        arm_n = (-10.0 + 5.0 * sw) if prop != "" else (-4.0 + 10.0 * sw)
        arm_f = -8.0 - 10.0 * sw
        prop_ang = -16.0 + 4.0 * sw_lag
        head_dx = 0.0
    elif mode == "throw":
        # 10f: f0-3 windup right, f4-6 lunge whip forward holding skewer, f7-9 release follow-through
        dx_a = [0, 3, 5, 7, -3, -8, -10, -7, -3, 0]
        pt_a = [0, -5, -8, -10, 4, 10, 12, 8, 4, 0]
        af_a = [-8, 12, 26, 34, 8, -26, -42, -30, -18, -8]
        an_a = [-4, 2, 6, 8, -6, -12, -10, -6, -4, -4]
        x, y = cx_base + dx_a[i], 120.0 + (2.0 if 5 <= i <= 6 else 0.0)
        pitch = 4.0 + pt_a[i]
        head_pitch = pitch * 0.7
        f_foot = (cx_base + 12.0, BASE)
        r_foot = (cx_base - 14.0, BASE)
        arm_n = float(an_a[i])
        arm_f = float(af_a[i])
        prop_ang = -14.0 - 5.0 * (pt_a[i] / 12.0)
        show_skewer = (1 <= i <= 6)
        skewer_ang = (-28.0 if i <= 3 else (12.0 if i == 4 else -4.0))
        head_dx = -2.0 if 5 <= i <= 6 else 0.0
    elif mode == "eat_smash":
        # Empty straw bundle overhead slam cycle (12f: raise up-right, slam down-left!)
        dx_a = [0, 2, 3, -2, -8, -11, -9, -5, -2, -7, -4, 0]
        pt_a = [0, -6, -8, 2, 10, 14, 11, 5, 2, 10, 4, 0]
        an_a = [-8, 18, 28, -14, -46, -58, -48, -18, 22, -52, -20, -8]
        af_a = [-14, 10, 18, -10, -28, -36, -28, -12, 14, -32, -14, -14]
        dx = dx_a[i]
        x, y = cx_base + dx, 120.0 + (2.0 if i in (5, 9) else 0.0)
        pitch = 4.0 + pt_a[i]
        head_pitch = pitch * 0.7
        f_foot = (cx_base + 11.0, BASE)
        r_foot = (cx_base - 13.0, BASE)
        arm_n = float(an_a[i])
        arm_f = float(af_a[i])
        prop_ang = -arm_n * 1.15 - 12.0
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 if dx < -4 else 0.0
    else:  # eat_alt (unarmed bite)
        dx_arr = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx_base + dx, 120.0 + dy
        pitch = 4.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (cx_base + 11.0, BASE)
        r_foot = (cx_base - 13.0, BASE)
        arm_n = -14.0 - 18.0 * strike
        arm_f = -18.0 - 16.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 8.0 + head_dx, y - 34.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.74, 0.28))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.24, 0.28))

    # Z-order: skewer -> far_arm -> far_leg -> near_leg -> hips -> torso -> prop(behind head in walk/throw!) -> head -> near_arm/stump
    if show_skewer:
        fgrip = point_world("far_arm", far_arm_anc, arm_f, (0.22, 0.72))
        paint(c, "skewer", fgrip, skewer_ang)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 11.0, y + 10.0), r_foot)
    footlock(c, "near_leg_boot", (x + 11.0, y + 10.0), f_foot)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, "torso", torso_anc, pitch * 0.65)
    if armless:
        if prop != "":
            bp = point_world("torso", torso_anc, pitch * 0.65, (0.86, 0.56))
            paint(c, prop, bp, 18.0 + prop_ang * 0.4)
        paint(c, head_k, head_anc, head_pitch)
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.25 + 8.0)
    else:
        if prop != "" and mode != "eat_smash":
            ngrip = point_world("near_arm", near_arm_anc, arm_n, (0.24, 0.78))
            paint(c, prop, (ngrip[0] + 18.0, ngrip[1] + 2.0), prop_ang)
            paint(c, head_k, head_anc, head_pitch)
        else:
            paint(c, head_k, head_anc, head_pitch)
            if prop != "":
                ngrip = point_world("near_arm", near_arm_anc, arm_n, (0.24, 0.78))
                paint(c, prop, (ngrip[0] - 2.0, ngrip[1] + 2.0), prop_ang)
        paint(c, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True, "walk", "straw_full", False),
    ("walk_armless", 16, 12.0, True, "walk", "straw_full", True),
    ("walk_empty", 16, 12.0, True, "walk", "straw_empty", False),
    ("walk_empty_armless", 16, 12.0, True, "walk", "straw_empty", True),
    ("walk_alt", 16, 12.0, True, "walk", "", False),
    ("walk_alt_armless", 16, 12.0, True, "walk", "", True),
    ("throw", 10, 16.0, False, "throw", "straw_full", False),
    ("throw_armless", 10, 16.0, False, "throw", "straw_full", True),
    ("eat", 12, 10.0, True, "eat_smash", "straw_empty", False),
    ("eat_armless", 12, 10.0, True, "eat_smash", "straw_empty", True),
    ("eat_alt", 12, 10.0, True, "eat_alt", "", False),
    ("eat_alt_armless", 12, 10.0, True, "eat_alt", "", True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, mode, prop, armless) in enumerate(ROWS):
    frames = [assemble(i, mode, prop, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:20s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "garden_tanghulu", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "garden_tanghulu_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "garden_tanghulu_arm.png", optimize=True)

pick_rows = [r for r in row_frames if r[0] in ("walk", "walk_empty", "walk_alt", "throw", "eat", "eat_alt")]
cols = 8
prev = Image.new("RGB", (cols * W, len(pick_rows) * (H + 18)), (74, 132, 56))
dr = ImageDraw.Draw(prev)
for ri, (lbl, frs) in enumerate(pick_rows):
    y0 = ri * (H + 18)
    for ci in range(cols):
        fi = min(len(frs) - 1, int(ci * len(frs) / cols))
        x0 = ci * W
        prev.paste(frs[fi], (x0, y0 + 18), frs[fi])
        dr.rectangle([x0, y0, x0 + W - 1, y0 + H + 17], outline=(52, 98, 38))
        dr.text((x0 + 4, y0 + 3), f"{lbl}[{fi}]", fill=(255, 250, 210))
    dr.line([(0, y0 + 18 + BASE), (cols * W, y0 + 18 + BASE)], fill=(255, 225, 110))
prev.save(OUT / "preview_contact.png", "PNG")
print(f"[DONE] Baked {len(ROWS)} rows ({atlas.size}) -> {OUT}")
