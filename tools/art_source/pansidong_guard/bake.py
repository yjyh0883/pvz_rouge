#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pansidong_guard (spider carapace shield guard)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_guard Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 180
BASE = 176
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "helmet_head":    ((58, 63), (0.60, 0.90)),
    "bare_head":      ((53, 56), (0.58, 0.92)),
    "armored_torso":  ((78, 66), (0.50, 0.90)),
    "vest_torso":     ((69, 66), (0.50, 0.90)),
    "near_arm":       ((32, 64), (0.42, 0.14)),
    "near_arm_stump": ((32, 64), (0.42, 0.14)),
    "far_arm":        ((30, 66), (0.58, 0.14)),
    "hips":           ((64, 58), (0.50, 0.22)),
    "near_leg_boot":  ((44, 63), (0.62, 0.05)),
    "far_leg_boot":   ((44, 63), (0.62, 0.05)),
    "shield":         ((64, 84), (0.54, 0.50)),
}

parts: dict[str, Image.Image] = {}
for key in SPEC:
    parts[key] = Image.open(PDIR / f"{key}.png").convert("RGBA")


def jaw_frame(base: Image.Image, delta: float, freeze_y: int, cx: float, y0: float, span: float, half_w: float = 96.0) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - cx) / half_w) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - y0) / span))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    sy = max(6, h // 48)
    sx = max(8, w // 36)
    for y in range(0, h, sy):
        for x in range(0, w, sx):
            xx = min(w, x + sx); yy = min(h, y + sy)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, freeze_y)), out.crop((0, 0, w, freeze_y))).getbbox() is None
    return out


JAWS = (-5, -9, 3, 13, 17, -9, -12, -8, 3, 13, -9, -5)
for i, op in enumerate(JAWS):
    parts[f"helmet_bite_{i:02d}"] = jaw_frame(parts["helmet_head"], op, 184, 94.0, 188.0, 62.0, 96.0)
    SPEC[f"helmet_bite_{i:02d}"] = SPEC["helmet_head"]
    parts[f"bare_bite_{i:02d}"] = jaw_frame(parts["bare_head"], op * 2.82, 505, 273.0, 515.0, 185.0, 270.0)
    SPEC[f"bare_bite_{i:02d}"] = SPEC["bare_head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), L) for n, im in parts.items()}


def paint(c: Image.Image, name: str, anchor: tuple[float, float], angle_deg: float = 0.0) -> None:
    src = sprites[name]
    px, py = SPEC[name][1]
    ax, ay = anchor
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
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
    dx = 19.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 6.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, armored: bool, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    torso_k = "armored_torso" if armored else "vest_torso"
    head_k = "helmet_head" if armored else "bare_head"
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = 131.0 + 0.5 * sw, 118.0 - 1.4 * abs(sw)
        pitch = 3.0 + 1.8 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = step(u, 0.0, 143.0)
        r_foot = step(u, 0.5, 114.0)
        arm_f = -46.0 - 4.0 * sw if armored else -40.0 - 10.0 * sw
        arm_n = -48.0 + 4.0 * sw if armored else -30.0 + 11.0 * sw
        shield_ang = 3.0 * sw
        head_dx = 0.0
    else:
        dx_arr = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 7, 10, 8, 4, 5, 8, 3, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 11.0)
        x, y = 131.0 + dx, 118.0 + dy
        pitch = 3.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (143.0, BASE)
        r_foot = (114.0, BASE)
        arm_f = (-48.0 - 14.0 * strike) if armored else (-42.0 - 14.0 * strike)
        arm_n = (-50.0 - 14.0 * strike) if armored else (-32.0 - 18.0 * strike)
        shield_ang = -8.0 * strike
        head_k = f"{'helmet' if armored else 'bare'}_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x + 2.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 10.0 + head_dx, y - 40.0)
    far_arm_anc = point_world(torso_k, torso_anc, pitch * 0.65, (0.24, 0.30))
    near_arm_anc = point_world(torso_k, torso_anc, pitch * 0.65, (0.70, 0.32))

    # Z-order: far_arm -> far_leg -> near_leg -> hips -> torso -> head -> near_arm/stump -> shield (blocks body front!)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 12.0, y + 10.0), r_foot)
    footlock(c, "near_leg_boot", (x + 12.0, y + 10.0), f_foot)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, torso_k, torso_anc, pitch * 0.65)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.4 + 10.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    if armored:
        # Lock kite shield tightly between far_arm fist and near_arm fist (shield guards chest/belly, head clear above)
        fw = point_world("far_arm", far_arm_anc, arm_f, (0.38, 0.80))
        paint(c, "shield", (fw[0] + 10.0, fw[1] + 4.0), shield_ang)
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
for r, (name, count, fps, loop, armored, armless) in enumerate(ROWS):
    mode = "walk" if name.startswith("walk") else "eat"
    frames = [assemble(i, mode, armored, armless) for i in range(count)]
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
meta = {"zombie_id": "pansidong_guard", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["bare_head"], (56, 56)).save(OUT / "pansidong_guard_head.png", optimize=True)
_padded(parts["near_arm"], (40, 56)).save(OUT / "pansidong_guard_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows -> {OUT}")
