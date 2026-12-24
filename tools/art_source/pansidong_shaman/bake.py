#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pansidong_shaman (spider lantern shaman)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_shaman Method 4C animation atlas.")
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
    "head":          ((58, 70), (0.50, 0.80)),
    "robe_upper":    ((48, 54), (0.50, 0.90)),
    "robe_skirt":    ((76, 76), (0.44, 0.08)),
    "near_arm":      ((48, 63), (0.86, 0.11)),
    "near_arm_stump":((48, 63), (0.86, 0.11)),
    "far_arm":       ((38, 62), (0.72, 0.12)),
    "near_leg_boot": ((32, 45), (0.60, 0.08)),
    "far_leg_boot":  ((32, 45), (0.60, 0.08)),
    "lantern_staff": ((46, 134), (0.72, 0.56)),
    "pouch":         ((22, 36), (0.55, 0.12)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 86.0) / 72.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 216.0) / 68.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 215)), out.crop((0, 0, w, 215))).getbbox() is None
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
    x1 = w * 0.45; y1 = h - round(2.2 * S)
    hx, hy = hip; fx, fy = foot
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0; ty = hy * S - dy * y0
    c.alpha_composite(im.transform(c.size, Image.Transform.AFFINE, (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy), B))


def step(u: float, phase: float, cx: float) -> tuple[float, float]:
    q = (u + phase) % 1.0
    dx = 20.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 5.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = 112.0 + 0.5 * sw, 107.0 - 1.2 * abs(sw)
        pitch = 2.0 + 1.8 * sw
        head_pitch = pitch + 1.5 * sw_h
        f_foot = step(u, 0.0, 114.0)
        r_foot = step(u, 0.5, 92.0)
        arm_n = -14.0 + 4.5 * sw
        arm_f = -10.0 * sw
        staff_ang = (arm_n + 14.0) * 0.35 + 2.0
        head_dx = 0.0
    else:
        dx_arr = [0, 2, 0, -4, -7, -9, -7, -4, -5, -7, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 7, 10, 8, 4, 5, 8, 3, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 9.0)
        x, y = 112.0 + dx, 107.0 + dy
        pitch = 2.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (114.0, BASE)
        r_foot = (92.0, BASE)
        arm_n = -14.0 - 10.0 * strike
        arm_f = -18.0 * strike
        staff_ang = (arm_n + 14.0) * 0.32 + 1.0
        head_k = f"head_bite_{i:02d}"
        head_dx = -1.8 * strike

    torso_anc = (x, y + 6.0)
    skirt_anc = (x + 2.0, y - 2.0)
    head_anc = (x - 4.0 + head_dx, y - 34.0)
    near_arm_anc = point_world("robe_upper", torso_anc, pitch * 0.60, (0.68, 0.28))
    far_arm_anc = point_world("robe_upper", torso_anc, pitch * 0.60, (0.28, 0.28))
    pouch_anc = point_world("robe_skirt", skirt_anc, pitch * 0.35, (0.66, 0.16))

    # Z-order: far_arm -> far_leg -> near_leg -> robe_skirt (covers legs!) -> pouch -> robe_upper -> head -> lantern_staff -> near_arm (fist wraps shaft!)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 9.0, 134.0), r_foot)
    footlock(c, "near_leg_boot", (x + 9.0, 134.0), f_foot)
    paint(c, "robe_skirt", skirt_anc, pitch * 0.35)
    paint(c, "pouch", pouch_anc, pitch * 0.6)
    paint(c, "robe_upper", torso_anc, pitch * 0.60)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.4 + 6.0)
    else:
        # Lock staff STRICTLY behind near_arm's curled left fist (knuckles face viewer, thumb hidden)
        grip = point_world("near_arm", near_arm_anc, arm_n, (0.16, 0.43))
        paint(c, "lantern_staff", (grip[0] - 2.0, grip[1] + 2.0), staff_ang)
        paint(c, "near_arm", near_arm_anc, arm_n)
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
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:14s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})

atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "pansidong_shaman", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "pansidong_shaman_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "pansidong_shaman_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows -> {OUT}")
