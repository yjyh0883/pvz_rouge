#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pansidong_cocoon (egg-sac carrier zombie)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_cocoon Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 188
BASE = 184
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":          ((64, 65), (0.60, 0.90)),
    "torso":         ((56, 54), (0.50, 0.90)),
    "hips":          ((54, 52), (0.50, 0.24)),
    "near_arm":      ((42, 56), (0.66, 0.14)),
    "near_arm_stump":((42, 56), (0.66, 0.14)),
    "far_arm":       ((32, 58), (0.58, 0.14)),
    "near_leg_boot": ((36, 62), (0.58, 0.05)),
    "far_leg_boot":  ((36, 62), (0.60, 0.05)),
    "egg_sack":      ((86, 100), (0.24, 0.56)),
    "rope_strap":    ((40, 42), (0.22, 0.20)),
    "loose_silk":    ((18, 44), (0.50, 0.08)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 105.0) / 96.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 202.0) / 70.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 198)), out.crop((0, 0, w, 198))).getbbox() is None
    return out


JAWS = (-6, -10, 4, 14, 18, -10, -13, -8, 4, 14, -10, -6)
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
    dx = 18.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 6.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, has_sack: bool, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    lean_base = 10.0 if has_sack else 6.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = 98.0 + 0.6 * sw, 128.0 - 1.5 * abs(sw)
        pitch = lean_base + 2.2 * sw
        sack_ang = 3.0 * sw_lag
        head_pitch = pitch * 0.6 + 1.8 * sw_h
        f_foot = step(u, 0.0, 108.0)
        r_foot = step(u, 0.5, 84.0)
        arm_n = -18.0 + 10.0 * sw
        arm_f = -24.0 - 9.0 * sw
        head_dx = 0.0
    else:
        dx_arr = [0, 2, 0, -4, -8, -10, -8, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -4, -5, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_arr = [0, -2, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 10.0)
        x, y = 98.0 + dx, 128.0 + dy
        pitch = lean_base + pt_arr[i]
        sack_ang = pt_arr[(i - 3) % 12] * 0.55
        head_pitch = pitch * 0.6 + eh_arr[i]
        f_foot = (108.0, BASE)
        r_foot = (84.0, BASE)
        arm_n = -22.0 - 15.0 * strike
        arm_f = -26.0 - 14.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.2 * strike

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 14.0 + head_dx, y - 34.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.68, 0.30))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.28, 0.30))
    back_pt = point_world("torso", torso_anc, pitch * 0.70, (0.78, 0.30))

    if has_sack:
        # Loose silk trailing off bottom of egg sack
        silk_pt = point_world("egg_sack", (back_pt[0] + 6.0, back_pt[1] - 12.0), sack_ang, (0.58, 0.90))
        paint(c, "loose_silk", silk_pt, sack_ang * 1.4)
        paint(c, "egg_sack", (back_pt[0] + 6.0, back_pt[1] - 12.0), sack_ang)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    footlock(c, "near_leg_boot", (x + 8.0, y + 10.0), f_foot)
    paint(c, "torso", torso_anc, pitch * 0.70)
    paint(c, "hips", hips_anc, pitch * 0.35)
    if has_sack:
        strap_pt = point_world("torso", torso_anc, pitch * 0.70, (0.48, 0.14))
        paint(c, "rope_strap", strap_pt, pitch * 0.55)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.4 + 10.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True, True, False),
    ("eat", 12, 10.0, True, True, False),
    ("walk_alt", 16, 12.0, True, False, False),
    ("eat_alt", 12, 10.0, True, False, False),
    ("walk_armless", 16, 12.0, True, True, True),
    ("eat_armless", 12, 10.0, True, True, True),
    ("walk_alt_armless", 16, 12.0, True, False, True),
    ("eat_alt_armless", 12, 10.0, True, False, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
for r, (name, count, fps, loop, has_sack, armless) in enumerate(ROWS):
    mode = "walk" if name.startswith("walk") else "eat"
    frames = [assemble(i, mode, has_sack, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:17s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})

atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "pansidong_cocoon", "cell_w": W, "cell_h": H, "pos": [0.0, -32.7], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "pansidong_cocoon_head.png", optimize=True)
_padded(parts["near_arm"], (40, 56)).save(OUT / "pansidong_cocoon_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows -> {OUT}")
