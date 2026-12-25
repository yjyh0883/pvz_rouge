#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for garden_face_changer (Sichuan opera face changer)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake garden_face_changer Method 4C animation atlas.")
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
    "head_red":       ((70, 70), (0.44, 0.92)),
    "head_white":     ((72, 70), (0.43, 0.92)),
    "head_black":     ((73, 70), (0.42, 0.92)),
    "torso":          ((56, 58), (0.44, 0.88)),
    "hips":           ((62, 54), (0.48, 0.16)),
    "near_arm":       ((30, 62), (0.40, 0.14)),
    "near_arm_stump": ((30, 62), (0.40, 0.14)),
    "far_arm":        ((52, 52), (0.80, 0.20)),
    "near_leg_boot":  ((34, 60), (0.64, 0.05)),
    "far_leg_boot":   ((34, 60), (0.64, 0.05)),
    "fan":            ((60, 47), (0.40, 0.84)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 108.0) / 86.0) ** 0.55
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
    assert ImageChops.difference(base.crop((0, 0, w, 210)), out.crop((0, 0, w, 210))).getbbox() is None
    return out


JAWS = (-4, -7, 3, 11, 14, -7, -9, -6, 3, 11, -7, -4)
for mask in ("red", "white", "black"):
    hk = f"head_{mask}"
    for i, op in enumerate(JAWS):
        parts[f"{hk}_bite_{i:02d}"] = jaw_frame(parts[hk], op)
        SPEC[f"{hk}_bite_{i:02d}"] = SPEC[hk]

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
    dx = 24.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 6.5 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, mask: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = f"head_{mask}"
    cx_base = 104.0
    fan_on_top = False
    fan_off = (0.0, 0.0)
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        y_drop = 4.0 if mask == "black" else 0.0
        x, y = cx_base + 0.6 * sw, 118.0 + y_drop - 1.5 * abs(sw)
        pitch = (2.0 if mask == "black" else 4.0) + 2.0 * sw
        head_pitch = pitch + 1.5 * sw_h
        f_foot = step(u, 0.0, cx_base + 11.0)
        r_foot = step(u, 0.5, cx_base - 13.0)
        arm_n = 2.0 + 10.0 * sw
        arm_f = (-26.0 - 4.0 * sw) if mask == "white" else (-8.0 - 6.0 * sw)
        fan_ang = (-24.0 if mask == "white" else -10.0) + 5.0 * sw
        fan_on_top = (mask == "white")
        head_dx = 0.0
    elif mode == "eat":
        dx_arr = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 11.0)
        y_drop = 4.0 if mask == "black" else 0.0
        x, y = cx_base + dx, 118.0 + y_drop + dy
        pitch = 4.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (cx_base + 11.0, BASE)
        r_foot = (cx_base - 13.0, BASE)
        arm_n = -16.0 - 18.0 * strike
        arm_f = -18.0 - 12.0 * strike
        fan_ang = -22.0 * strike
        head_k = f"head_{mask}_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # face_swap (8f sweep fan across face!)
        swp = [0.0, 0.35, 0.80, 1.0, 1.0, 0.65, 0.20, 0.0][i]
        cur_mask = "red" if i <= 2 else ("white" if i <= 4 else "black")
        head_k = f"head_{cur_mask}"
        x, y = cx_base + 2.0 * math.sin(i * 0.8), 118.0 - 2.0 * swp
        pitch = 3.0 - 6.0 * swp
        head_pitch = pitch - 4.0 * swp
        f_foot = (cx_base + 12.0, BASE)
        r_foot = (cx_base - 14.0, BASE)
        arm_n = 14.0 - 28.0 * swp
        arm_f = -8.0 - 44.0 * swp
        fan_ang = -12.0 - 24.0 * swp
        fan_on_top = (2 <= i <= 5)
        fan_off = (14.0 * swp, -14.0 * swp)
        head_dx = 0.0

    torso_anc = (x + 2.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 40.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.58, 0.32))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.16, 0.34))

    grip = point_world("far_arm", far_arm_anc, arm_f, (0.22, 0.60))
    fan_pt = (grip[0] + fan_off[0], grip[1] + fan_off[1])
    if not fan_on_top:
        paint(c, "fan", fan_pt, fan_ang)
    paint(c, "far_arm", far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 11.0, y + 10.0), r_foot)
    footlock(c, "near_leg_boot", (x + 11.0, y + 10.0), f_foot)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, "torso", torso_anc, pitch * 0.65)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    if fan_on_top:
        paint(c, "fan", fan_pt, fan_ang)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True, "red", False),
    ("eat", 12, 10.0, True, "red", False),
    ("walk_armless", 16, 12.0, True, "red", True),
    ("eat_armless", 12, 10.0, True, "red", True),
    ("walk_white", 16, 12.0, True, "white", False),
    ("eat_white", 12, 10.0, True, "white", False),
    ("walk_white_armless", 16, 12.0, True, "white", True),
    ("eat_white_armless", 12, 10.0, True, "white", True),
    ("walk_black", 16, 12.0, True, "black", False),
    ("eat_black", 12, 10.0, True, "black", False),
    ("walk_black_armless", 16, 12.0, True, "black", True),
    ("eat_black_armless", 12, 10.0, True, "black", True),
    ("face_swap", 8, 20.0, False, "red", False),
    ("face_swap_armless", 8, 20.0, False, "red", True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, mask, armless) in enumerate(ROWS):
    mode = "face_swap" if name.startswith("face_swap") else ("walk" if name.startswith("walk") else "eat")
    frames = [assemble(i, mode, mask, armless) for i in range(count)]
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
meta = {"zombie_id": "garden_face_changer", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head_red"], (56, 56)).save(OUT / "garden_face_changer_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "garden_face_changer_arm.png", optimize=True)

pick_rows = [r for r in row_frames if r[0] in ("walk", "walk_white", "walk_black", "face_swap", "eat")]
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
