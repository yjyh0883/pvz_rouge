#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pansidong_spinner (silk spool zombie).

Outputs (into a separate output_dir so source parts stay untouched):
  sheet.png / sheet.json          walk (16f@12), eat (12f@10), walk_armless (16f@12), eat_armless (12f@10)
  pansidong_spinner_head.png      56x56 debris head
  pansidong_spinner_arm.png       36x52 debris near arm
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_spinner Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path, help="Output directory (must be outside source dir).")
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 180
BASE = 176
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

# (size_wh, pivot_uv) in 200x180 sheet pixels
SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":          ((61, 58), (0.60, 0.90)),
    "torso":         ((52, 52), (0.50, 0.90)),
    "hips":          ((46, 36), (0.50, 0.24)),
    "near_arm":      ((47, 55), (0.68, 0.14)),
    "near_arm_stump":((47, 55), (0.68, 0.14)),
    "far_arm":       ((29, 57), (0.54, 0.13)),
    "near_leg_boot": ((40, 62), (0.58, 0.05)),
    "far_leg_boot":  ((40, 62), (0.62, 0.05)),
    "spool_pack":    ((70, 98), (0.24, 0.54)),
    "silk_hank":     ((40, 39), (0.18, 0.20)),
}

parts: dict[str, Image.Image] = {}
for key in ("head", "torso", "hips", "near_arm", "near_arm_stump", "far_arm", "near_leg_boot", "far_leg_boot", "spool_pack", "silk_hank"):
    parts[key] = Image.open(PDIR / f"{key}.png").convert("RGBA")


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    """Deterministic lower-jaw deformation for pansidong_spinner head (273x260).
    Freezes eyes, forehead, hairs, and nose completely (y <= 168)."""
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 108.0) / 102.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 172.0) / 68.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8)
            yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 168)), out.crop((0, 0, w, 168))).getbbox() is None, "Eyes/forehead moved!"
    return out


JAWS = (-6, -10, 4, 15, 20, -10, -14, -9, 4, 15, -10, -6)
for i, op in enumerate(JAWS):
    k = f"head_bite_{i:02d}"
    parts[k] = jaw_frame(parts["head"], op)
    SPEC[k] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), L) for n, im in parts.items()}


def paint(c: Image.Image, name: str, anchor: tuple[float, float], angle_deg: float = 0.0) -> None:
    src = sprites[name]
    px, py = SPEC[name][1]
    ax, ay = anchor
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
    x = src.width * px
    y = src.height * py
    c.alpha_composite(
        src.transform(
            c.size,
            Image.Transform.AFFINE,
            (co, -si, x - (co * ax - si * ay) * S, si, co, y - (si * ax + co * ay) * S),
            B,
        )
    )


def point_world(name: str, anchor: tuple[float, float], angle_deg: float, uv: tuple[float, float]) -> tuple[float, float]:
    w, h = SPEC[name][0]
    px, py = SPEC[name][1]
    x = (uv[0] - px) * w
    y = (uv[1] - py) * h
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
    return anchor[0] + co * x + si * y, anchor[1] - si * x + co * y


def footlock(c: Image.Image, name: str, hip: tuple[float, float], foot: tuple[float, float]) -> None:
    """Sole-locked affine leg solve keeping shoe bottom flat on ground line."""
    im = sprites[name]
    w, h = im.size
    x0 = w * SPEC[name][1][0]
    y0 = h * SPEC[name][1][1]
    x1 = w * 0.42  # flat shoe sole center
    y1 = h - round(2.5 * S)
    hx, hy = hip
    fx, fy = foot
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0
    ty = hy * S - dy * y0
    c.alpha_composite(im.transform(c.size, Image.Transform.AFFINE, (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy), B))


def step(u: float, phase: float, cx: float) -> tuple[float, float]:
    q = (u + phase) % 1.0
    # spinner speed = 22 px/s at 0.78x render scale, 16f / 12fps = 1.3333s cycle
    dx = 22.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 7.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, armless: bool = False) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_key = "head"
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 2.5 / 16.0))
        sw_head = math.sin(math.tau * (u - 2.0 / 16.0))
        lift = -1.6 * abs(sw)
        x, y = 104.0 + 0.6 * sw, 122.0 + lift
        pitch = 5.0 + 2.4 * sw
        pitch_spool = 2.0 + 2.8 * sw_lag
        head_pitch = pitch + 1.5 * sw_head
        f_foot = step(u, 0.0, 111.0)
        r_foot = step(u, 0.5, 86.0)
        arm_n = -22.0 + 9.0 * sw
        arm_f = -28.0 - 8.0 * sw
        silk_ang = 6.0 * sw_lag
        head_dx = 0.0
    else:
        # eat (12f @ 10fps): lunge bite + lower-jaw chomp
        dx_arr = [0, 2, 0, -4, -8, -10, -8, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -4, -5, 3, 9, 12, 9, 5, 6, 10, 4, 0]
        eh_arr = [0, -2, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        u = i / 12.0
        dx = dx_arr[i]
        dy = dy_arr[i]
        x, y = 104.0 + dx, 122.0 + dy
        pitch = 5.0 + pt_arr[i]
        pitch_spool = 2.0 + pt_arr[(i - 2) % 12] * 0.55
        head_pitch = pitch + eh_arr[i]
        strike = max(0.0, -dx / 10.0)
        f_foot = (111.0, BASE)
        r_foot = (86.0, BASE)
        arm_n = -24.0 - 16.0 * strike + 3.0 * math.sin(math.tau * u)
        arm_f = -30.0 - 14.0 * strike - 2.0 * math.sin(math.tau * u)
        silk_ang = 10.0 * strike
        head_key = f"head_bite_{i:02d}"
        head_dx = -2.2 * strike

    torso_anc = (x + 1.0, y + 3.0)
    hips_anc = (x, y - 1.0)
    head_anc = (x - 13.0 + head_dx, y - 37.0)
    # Lock spool tightly against upper back with spider clearly visible beside the ear
    spool_base = point_world("torso", torso_anc, pitch * 0.70, (0.76, 0.24))
    spool_anc = (spool_base[0] + 4.0, spool_base[1] + 2.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.64, 0.28))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.28, 0.28))

    # Strict Z-order: spool_pack -> far_arm -> far_leg -> near_leg -> torso -> hips (belt wraps outside!) -> head -> silk -> near_arm/stump
    paint(c, "spool_pack", spool_anc, pitch_spool)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 10.0, y + 5.0), r_foot)
    footlock(c, "near_leg_boot", (x + 8.0, y + 6.0), f_foot)
    paint(c, "torso", torso_anc, pitch * 0.70)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, head_key, head_anc, head_pitch)
    if not armless:
        wrist_w = point_world("near_arm", near_arm_anc, arm_n, (0.14, 0.80))
        paint(c, "silk_hank", (wrist_w[0] - 2.0, wrist_w[1] + 2.0), silk_ang)
        paint(c, "near_arm", near_arm_anc, arm_n)
    else:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.5 + 8.0)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "walk" if name.startswith("walk") else "eat"
    frames = [assemble(i, mode, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty frame {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped frame {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bottom={bb[3]} expected={BASE}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:14s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})

atlas.save(OUT / "sheet.png", optimize=True)
meta = {
    "zombie_id": "pansidong_spinner",
    "cell_w": W,
    "cell_h": H,
    "pos": [0.0, -29.6],
    "scale": [0.78, 0.78],
    "animations": anims_meta,
}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "pansidong_spinner_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "pansidong_spinner_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows ({sum(x[1] for x in ROWS)} frames) -> {OUT}")
