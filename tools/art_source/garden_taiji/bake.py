#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for garden_taiji (Taiji master zombie)."""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake garden_taiji Method 4C animation atlas.")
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
    "head":           ((60, 66), (0.48, 0.86)),
    "torso":          ((48, 66), (0.52, 0.80)),
    "near_arm":       ((56, 52), (0.82, 0.16)),
    "near_arm_stump": ((56, 52), (0.82, 0.16)),
    "far_arm":        ((56, 56), (0.76, 0.16)),
    "near_arm_palm":  ((62, 39), (0.84, 0.22)),
    "far_arm_palm":   ((56, 57), (0.64, 0.16)),
    "hips":           ((60, 53), (0.50, 0.20)),
    "near_leg_boot":  ((36, 59), (0.66, 0.05)),
    "far_leg_boot":   ((36, 59), (0.66, 0.05)),
    "taiji_aura":     ((60, 60), (0.50, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 86.0) / 80.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 180.0) / 58.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 174)), out.crop((0, 0, w, 174))).getbbox() is None
    return out


JAWS = (-4, -7, 3, 11, 14, -7, -9, -6, 3, 11, -7, -4)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = jaw_frame(parts["head"], op)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), L) for n, im in parts.items()}


def paint(c: Image.Image, name: str, anchor: tuple[float, float], angle_deg: float = 0.0, scale_xy: tuple[float, float] = (1.0, 1.0), alpha_mult: float = 1.0) -> None:
    src = sprites[name]
    sx, sy = scale_xy
    if abs(sx - 1.0) > 1e-3 or abs(sy - 1.0) > 1e-3:
        src = src.resize((max(1, int(round(src.width * sx))), max(1, int(round(src.height * sy)))), L)
    if alpha_mult < 0.999:
        src = src.copy()
        a_ch = src.getchannel("A").point(lambda v: int(v * alpha_mult))
        src.putalpha(a_ch)
    px, py = SPEC[name][1]; ax, ay = anchor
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
    dx = 16.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 5.2 * (math.sin(math.pi * t) ** 1.15)


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    cx_base = 108.0
    near_k = "near_arm"
    far_k = "far_arm"
    aura_sc = 0.0
    aura_ang = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx_base + 0.5 * sw, 120.0 - 1.2 * abs(sw)
        pitch = 3.0 + 1.6 * sw
        head_pitch = pitch + 1.3 * sw_h
        f_foot = step(u, 0.0, cx_base + 11.0)
        r_foot = step(u, 0.5, cx_base - 13.0)
        arm_n = 12.0 + 9.0 * sw
        arm_f = -4.0 - 9.0 * sw
        head_dx = 0.0
    elif mode == "taiji_guard":
        # 12f circular cloud-hand stance with swirling taiji_aura between palms!
        u = i / 12.0
        sw = math.sin(math.tau * u)
        cs = math.cos(math.tau * u)
        x, y = cx_base - 2.0 + 2.5 * sw, 124.0 + 2.0 * abs(cs)
        pitch = 2.0 + 3.0 * sw
        head_pitch = 1.5 * cs
        f_foot = (cx_base + 16.0, BASE)
        r_foot = (cx_base - 16.0, BASE)
        near_k = "near_arm_palm"
        far_k = "far_arm_palm"
        arm_n = 6.0 + 14.0 * sw
        arm_f = -8.0 - 16.0 * sw
        head_dx = 0.0
        aura_sc = 0.86 + 0.14 * abs(sw)
        aura_ang = i * 30.0
    else:  # eat
        dx_arr = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx_base + dx, 120.0 + dy
        pitch = 3.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (cx_base + 11.0, BASE)
        r_foot = (cx_base - 13.0, BASE)
        arm_n = 16.0 + 12.0 * strike
        arm_f = -8.0 - 12.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 34.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.78, 0.26))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.65, (0.22, 0.26))

    # Z-order: far_arm -> far_leg -> near_leg -> hips -> torso -> head -> aura(behind near arm) -> near_arm/stump
    paint(c, far_k, far_arm_anc, arm_f)
    footlock(c, "far_leg_boot", (x - 11.0, y + 10.0), r_foot)
    footlock(c, "near_leg_boot", (x + 11.0, y + 10.0), f_foot)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, "torso", torso_anc, pitch * 0.65)
    paint(c, head_k, head_anc, head_pitch)
    if aura_sc > 0.0:
        paint(c, "taiji_aura", (x - 28.0, y - 16.0), aura_ang, (aura_sc, aura_sc), 0.78)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
    else:
        paint(c, near_k, near_arm_anc, arm_n)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("taiji_guard", 12, 15.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
    ("taiji_guard_armless", 12, 15.0, True, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "taiji_guard" if name.startswith("taiji_guard") else ("walk" if name.startswith("walk") else "eat")
    frames = [assemble(i, mode, armless) for i in range(count)]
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
meta = {"zombie_id": "garden_taiji", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "garden_taiji_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "garden_taiji_arm.png", optimize=True)

pick_rows = [r for r in row_frames if r[0] in ("walk", "eat", "taiji_guard", "walk_armless")]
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
