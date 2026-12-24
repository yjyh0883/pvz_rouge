#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pansidong_spiderling (spider-legged Imp)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_spiderling Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 140
BASE = 136
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":             ((49, 43), (0.60, 0.90)),
    "torso":            ((40, 40), (0.50, 0.90)),
    "hips":             ((34, 26), (0.50, 0.24)),
    "near_arm":         ((32, 38), (0.68, 0.12)),
    "near_arm_stump":   ((32, 38), (0.68, 0.12)),
    "far_arm":          ((34, 33), (0.84, 0.14)),
    "near_leg_boot":    ((24, 42), (0.62, 0.06)),
    "far_leg_boot":     ((24, 42), (0.62, 0.06)),
    "spider_legs_near": ((40, 43), (0.10, 0.50)),
    "spider_legs_far":  ((40, 43), (0.88, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    """Freeze clean pale-yellow eyes, headband & hairs (y <= 168); deform lower jaw/mouth."""
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 100.0) / 92.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 172.0) / 64.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 168)), out.crop((0, 0, w, 168))).getbbox() is None
    return out


JAWS = (-4, -7, 3, 12, 16, -7, -10, -6, 3, 12, -7, -4)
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
    x1 = w * 0.44; y1 = h - round(2.2 * S)
    hx, hy = hip; fx, fy = foot
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0; ty = hy * S - dy * y0
    c.alpha_composite(im.transform(c.size, Image.Transform.AFFINE, (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy), B))


def step(u: float, phase: float, cx: float) -> tuple[float, float]:
    q = (u + phase) % 1.0
    # Fast scurrying Imp: speed=38 @ 16f/14fps -> ~13.9px half-stride, clamped slightly to keep short legs natural
    dx = 12.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 8.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw2 = math.sin(math.tau * (u * 2.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = 104.0 + 0.6 * sw, 102.0 - 2.2 * abs(sw)
        pitch = 7.0 + 3.0 * sw
        head_pitch = pitch * 0.5 + 2.5 * sw_h
        f_foot = step(u, 0.0, 110.0)
        r_foot = step(u, 0.5, 92.0)
        arm_n = -18.0 + 14.0 * sw
        arm_f = -20.0 - 14.0 * sw
        sp_near_ang = 12.0 * sw2
        sp_far_ang = -12.0 * sw2
        head_dx = 0.0
    else:
        dx_arr = [0, 2, 0, -3, -7, -9, -7, -3, -4, -7, -2, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -4, -5, 3, 9, 12, 9, 5, 6, 10, 4, 0]
        eh_arr = [0, -2, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 9.0)
        x, y = 104.0 + dx, 102.0 + dy
        pitch = 7.0 + pt_arr[i]
        head_pitch = pitch * 0.5 + eh_arr[i]
        f_foot = (110.0, BASE)
        r_foot = (92.0, BASE)
        arm_n = -22.0 - 18.0 * strike
        arm_f = -24.0 - 18.0 * strike
        sp_near_ang = -8.0 * strike + 6.0 * math.sin(math.tau * i / 12.0)
        sp_far_ang = 8.0 * strike - 6.0 * math.sin(math.tau * i / 12.0)
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 10.0 + head_dx, y - 24.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.64, 0.30))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.28, 0.30))
    sp_near_anc = point_world("torso", torso_anc, pitch * 0.70, (0.76, 0.42))
    sp_far_anc = point_world("torso", torso_anc, pitch * 0.70, (0.24, 0.42))

    # Z-order: spider_legs_far -> far_arm -> far_leg -> near_leg -> spider_legs_near -> hips -> torso -> head -> near_arm/stump
    paint(c, "spider_legs_far", sp_far_anc, sp_far_ang)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 8.0, y + 6.0), r_foot)
    footlock(c, "near_leg_boot", (x + 8.0, y + 6.0), f_foot)
    paint(c, "spider_legs_near", sp_near_anc, sp_near_ang)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, "torso", torso_anc, pitch * 0.70)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.4 + 10.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 14.0, True, False),
    ("eat", 12, 12.0, True, False),
    ("walk_armless", 16, 14.0, True, True),
    ("eat_armless", 12, 12.0, True, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "walk" if name.startswith("walk") else "eat"
    frames = [assemble(i, mode, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:14s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})

atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "pansidong_spiderling", "cell_w": W, "cell_h": H, "pos": [0.0, -14.0], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (48, 48)).save(OUT / "pansidong_spiderling_head.png", optimize=True)
_padded(parts["near_arm"], (32, 44)).save(OUT / "pansidong_spiderling_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows -> {OUT}")
