#!/usr/bin/env python3
"""Bake Method 4C spritesheet for pansidong_rappler (spider rappelling bandit zombie).

CRITICAL: Hanging row `walk` draws ZERO rope pixels and pins the rope-gripping fist
EXACTLY onto (115.4, 32.0) to match runtime `ZombiePansidongRappler.RAPPLER_ROPE_LOCAL = (15.4, -58)`.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from PIL import Image, ImageChops, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"

parser = argparse.ArgumentParser(description="Bake pansidong_rappler Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 180
BASE = 176
ROPE_FIST_TARGET = (115.4, 32.0)  # (100, 90) + (15.4, -58.0)
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":          ((58, 58), (0.58, 0.88)),
    "torso":         ((44, 46), (0.50, 0.90)),
    "hips":          ((54, 44), (0.48, 0.24)),
    "near_arm_up":   ((56, 50), (0.14, 0.62)),  # flipped horizontally -> pivot AT shoulder end!
    "near_arm":      ((27, 62), (0.62, 0.12)),
    "near_arm_stump":((27, 62), (0.62, 0.12)),
    "far_arm":       ((48, 40), (0.82, 0.18)),
    "near_leg_boot": ((36, 56), (0.58, 0.06)),
    "far_leg_boot":  ((36, 56), (0.58, 0.06)),
    "basket":        ((38, 44), (0.50, 0.10)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
# Flip near_arm_up horizontally so shoulder attaches on RIGHT of torso and fist grips straight overhead
parts["near_arm_up"] = parts["near_arm_up"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)


def jaw_frame(base: Image.Image, delta: float) -> Image.Image:
    if delta == 0:
        return base.copy()
    w, h = base.size

    def inv(x: float, Y: float) -> tuple[float, float]:
        y = float(Y)
        wx = max(0.0, 1.0 - abs(x - 86.0) / 86.0) ** 0.55
        for _ in range(9):
            t = min(1.0, max(0.0, (y - 196.0) / 56.0))
            wy = math.sin(math.pi * t) ** 1.25
            y = Y - delta * wx * wy
        return x, y

    mesh = []
    for y in range(0, h, 6):
        for x in range(0, w, 8):
            xx = min(w, x + 8); yy = min(h, y + 6)
            mesh.append(((x, y, xx, yy), [*inv(x, y), *inv(x, yy), *inv(xx, yy), *inv(xx, y)]))
    out = base.transform(base.size, Image.Transform.MESH, mesh, B)
    assert ImageChops.difference(base.crop((0, 0, w, 192)), out.crop((0, 0, w, 192))).getbbox() is None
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
    dx = 22.0 * (16.0 / 12.0) / 0.78 / 4.0
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, BASE
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), BASE - 7.5 * (math.sin(math.pi * t) ** 1.15)


def assemble_hanging(i: int) -> tuple[Image.Image, tuple[float, float]]:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    u = i / 16.0
    sw = math.sin(math.tau * u)
    sw_lag = math.sin(math.tau * (u - 2.5 / 16.0))
    # Build body FIRST in local coordinates around torso_anc=(0,0) matching grounded anatomy
    pitch = 4.0 + 3.0 * sw
    torso_loc = (0.0, 0.0)
    hips_loc = (torso_loc[0] - 1.0, torso_loc[1] - 4.0)
    head_loc = (torso_loc[0] - 8.0, torso_loc[1] - 28.0)
    # Shoulder on near side of torso, raised arm rises BEHIND/RIGHT of head
    sh_loc = point_world("torso", torso_loc, pitch * 0.7, (0.66, 0.26))
    arm_up_ang = 44.0 + 3.0 * sw
    fist_rel = point_world("near_arm_up", sh_loc, arm_up_ang, (0.78, 0.22))
    # Translate whole hanging body so gripping fist lands EXACTLY on ROPE_FIST_TARGET
    ox = ROPE_FIST_TARGET[0] - fist_rel[0]
    oy = ROPE_FIST_TARGET[1] - fist_rel[1]
    def tr(pt: tuple[float, float]) -> tuple[float, float]:
        return (pt[0] + ox, pt[1] + oy)

    torso_anc = tr(torso_loc)
    hips_anc = tr(hips_loc)
    head_anc = tr(head_loc)
    sh_anc = tr(sh_loc)
    fist_xy = point_world("near_arm_up", sh_anc, arm_up_ang, (0.78, 0.22))
    # Assert shoulder sits STRICTLY BELOW head center (never sprouting from head!)
    head_center = point_world("head", head_anc, pitch * 0.5 + 2.0 * sw_lag, (0.50, 0.50))
    assert sh_anc[1] > head_center[1], f"Shoulder ({sh_anc[1]:.1f}) must be below head center ({head_center[1]:.1f})!"

    far_arm_anc = point_world("torso", torso_anc, pitch * 0.7, (0.26, 0.32))
    arm_f = -10.0 + 5.0 * sw_lag
    basket_anc = point_world("far_arm", far_arm_anc, arm_f, (0.14, 0.56))

    # Kicking dangling legs (no floor lock!)
    leg_n_ang = -10.0 + 16.0 * sw
    leg_f_ang = 12.0 - 16.0 * sw
    # Strict Z-order: far_arm -> basket -> legs -> torso -> hips -> near_arm_up -> head (arm emerges from behind head!)
    paint(c, "far_arm", far_arm_anc, arm_f)
    paint(c, "basket", basket_anc, -5.0 * sw_lag)
    paint(c, "far_leg_boot", (hips_anc[0] - 10.0, hips_anc[1] + 12.0), leg_f_ang)
    paint(c, "near_leg_boot", (hips_anc[0] + 10.0, hips_anc[1] + 12.0), leg_n_ang)
    paint(c, "torso", torso_anc, pitch * 0.7)
    paint(c, "hips", hips_anc, pitch * 0.4)
    paint(c, "near_arm_up", sh_anc, arm_up_ang)
    paint(c, "head", head_anc, pitch * 0.5 + 2.0 * sw_lag)
    return c.resize((W, H), L), fist_xy


def assemble_grounded(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    if mode == "walk_alt":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 2.5 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = 108.0 + 0.5 * sw, 126.0 - 1.4 * abs(sw)
        pitch = 4.0 + 2.0 * sw
        head_pitch = pitch + 1.5 * sw_h
        f_foot = step(u, 0.0, 114.0)
        r_foot = step(u, 0.5, 92.0)
        arm_n = -12.0 + 10.0 * sw
        arm_f = -10.0 - 5.0 * sw
        basket_ang = 5.0 * sw_lag
        head_dx = 0.0
    elif mode == "fall":
        # 6 frames: f0 release mid-air -> f1 drop -> f2 touch -> f3 deep crouch squash -> f4 rebound -> f5 match walk_alt[0]
        y_offs = [-34.0, -24.0, -14.0, 10.0, 4.0, 0.0]
        pts = [-6.0, -2.0, 8.0, 16.0, 8.0, 4.0]
        arm_ns = [-52.0, -36.0, -20.0, -8.0, -14.0, -12.0]
        arm_fs = [-26.0, -22.0, -16.0, -8.0, -10.0, -10.0]
        feet_lift = [22.0, 10.0, 3.0, 0.0, 0.0, 0.0]
        x = 108.0
        y = 126.0 + y_offs[i]
        pitch = pts[i]
        head_pitch = pitch * 0.7
        fl = feet_lift[i]
        if i <= 2:
            f_foot = (114.0, BASE - fl)
            r_foot = (92.0, BASE - fl * 0.9)
        else:
            f_foot = step(0.0, 0.0, 114.0) if i == 5 else (118.0 if i == 3 else 115.0, BASE)
            r_foot = step(0.0, 0.5, 92.0) if i == 5 else (88.0 if i == 3 else 91.0, BASE)
        arm_n = arm_ns[i]
        arm_f = arm_fs[i]
        basket_ang = 8.0 if i in (2, 3) else 0.0
        head_dx = 0.0
    else:
        dx_arr = [0, 2, 0, -4, -8, -10, -8, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_arr = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 10.0)
        x, y = 108.0 + dx, 126.0 + dy
        pitch = 4.0 + pt_arr[i]
        head_pitch = pitch + eh_arr[i]
        f_foot = (114.0, BASE)
        r_foot = (92.0, BASE)
        arm_n = -16.0 - 14.0 * strike
        arm_f = -14.0 - 12.0 * strike
        basket_ang = -8.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x + 1.0, y + 4.0)
    hips_anc = (x, y)
    head_anc = (x - 7.0 + head_dx, y - 24.0)
    near_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.68, 0.28))
    far_arm_anc = point_world("torso", torso_anc, pitch * 0.70, (0.28, 0.28))
    basket_anc = point_world("far_arm", far_arm_anc, arm_f, (0.14, 0.56))

    paint(c, "far_arm", far_arm_anc, arm_f)
    paint(c, "basket", basket_anc, basket_ang)
    if mode == "fall" and i <= 2:
        paint(c, "far_leg_boot", (x - 10.0, y + 8.0), 10.0 - i * 4.0)
        paint(c, "near_leg_boot", (x + 8.0, y + 8.0), -10.0 + i * 4.0)
    else:
        footlock(c, "far_leg_boot", (x - 10.0, y + 8.0), r_foot)
        footlock(c, "near_leg_boot", (x + 8.0, y + 8.0), f_foot)
    paint(c, "torso", torso_anc, pitch * 0.70)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.4 + 10.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), L)


ROWS = [
    ("walk", 16, 12.0, True),
    ("eat", 12, 10.0, True),
    ("walk_alt", 16, 12.0, True),
    ("fall", 6, 11.0, False),
    ("walk_alt_armless", 16, 12.0, True),
    ("eat_armless", 12, 10.0, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
for r, (name, count, fps, loop) in enumerate(ROWS):
    tops, bots, lefts, rights = [], [], [], []
    for i in range(count):
        if name == "walk":
            fr, fist_xy = assemble_hanging(i)
            assert abs(fist_xy[0] - ROPE_FIST_TARGET[0]) <= 2.0 and abs(fist_xy[1] - ROPE_FIST_TARGET[1]) <= 2.0, f"Fist misaligned {fist_xy}"
        elif name == "fall":
            fr = assemble_grounded(i, "fall", False)
        elif name.startswith("walk_alt"):
            fr = assemble_grounded(i, "walk_alt", name.endswith("_armless"))
        else:
            fr = assemble_grounded(i, "eat", name.endswith("_armless"))
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        if name in ("eat", "walk_alt", "walk_alt_armless", "eat_armless") or (name == "fall" and i >= 3):
            assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:17s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})

atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "pansidong_rappler", "cell_w": W, "cell_h": H, "pos": [0.0, -41.1], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def _padded(src: Image.Image, size: tuple[int, int]) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    inner = ImageOps.contain(src, (size[0] - 2, size[1] - 2), L)
    out.alpha_composite(inner, ((size[0] - inner.width) // 2, (size[1] - inner.height) // 2))
    return out


_padded(parts["head"], (56, 56)).save(OUT / "pansidong_rappler_head.png", optimize=True)
_padded(parts["near_arm"], (36, 52)).save(OUT / "pansidong_rappler_arm.png", optimize=True)
print(f"[DONE] Baked {len(ROWS)} rows -> {OUT}")
