#!/usr/bin/env python3
"""Bake armless headless stagger + forward-fall death animations for 5 Method 4C Chinese Garden zombies.

Outputs (in apply mode):
  assets/zombies/<zid>/lost_head_walk/frame_00..07.png
  assets/zombies/<zid>/lost_head_eat/frame_00..07.png
  assets/zombies/<zid>/die/frame_00..11.png

Rotation sign convention matches tools/art_source/garden_*/bake.py's paint():
  POSITIVE angle_deg rotates upper body LEFT (forward toward house/plants)
  and rotates hanging legs RIGHT (backward along the ground).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
S = 4
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC


CONFIGS: dict[str, dict] = {
    "garden_tanghulu": {
        "W": 288, "H": 180, "BASE": 176, "W_walk": 240, "cx_walk": 132.0,
        "hip_y": 120.0, "torso_off": (1.0, 6.0), "neck_uv": (0.44, 0.14),
        "near_uv": (0.74, 0.28), "far_uv": (0.24, 0.28),
        "hip_dx": 11.0, "hip_dy": 10.0, "speed": 21.0,
        "walk_arm_f": -8.0, "walk_stump": 6.0, "torso_pitch": 4.0,
        "spec": {
            "torso":          ((52, 60), (0.50, 0.88)),
            "near_arm_stump": ((46, 60), (0.58, 0.14)),
            "far_arm":        ((56, 57), (0.84, 0.14)),
            "hips":           ((56, 48), (0.52, 0.20)),
            "near_leg_boot":  ((36, 60), (0.64, 0.05)),
            "far_leg_boot":   ((36, 60), (0.64, 0.05)),
            "straw_full":     ((56, 87), (0.30, 0.78)),
        },
        "prop": "tanghulu",
        "die_hip_shift_x": 28.0, "die_hip_y_end": 156.0,
        "die_leg_r_end": 88.0, "die_leg_f_end": 84.0,
    },
    "garden_taiji": {
        "W": 288, "H": 180, "BASE": 176, "W_walk": 200, "cx_walk": 108.0,
        "hip_y": 120.0, "torso_off": (1.0, 6.0), "neck_uv": (0.46, 0.14),
        "near_uv": (0.78, 0.26), "far_uv": (0.22, 0.26),
        "hip_dx": 11.0, "hip_dy": 10.0, "speed": 16.0,
        "walk_arm_f": -4.0, "walk_stump": 8.0, "torso_pitch": 3.0,
        "spec": {
            "torso":          ((48, 66), (0.52, 0.80)),
            "near_arm_stump": ((56, 52), (0.82, 0.16)),
            "far_arm":        ((56, 56), (0.76, 0.16)),
            "hips":           ((60, 53), (0.50, 0.20)),
            "near_leg_boot":  ((36, 59), (0.66, 0.05)),
            "far_leg_boot":   ((36, 59), (0.66, 0.05)),
        },
        "prop": "none",
        "die_hip_shift_x": 28.0, "die_hip_y_end": 156.0,
        "die_leg_r_end": 88.0, "die_leg_f_end": 84.0,
    },
    "garden_face_changer": {
        "W": 288, "H": 180, "BASE": 176, "W_walk": 200, "cx_walk": 104.0,
        "hip_y": 118.0, "torso_off": (2.0, 6.0), "neck_uv": (0.46, 0.14),
        "near_uv": (0.58, 0.32), "far_uv": (0.16, 0.34),
        "hip_dx": 11.0, "hip_dy": 10.0, "speed": 24.0,
        "walk_arm_f": -8.0, "walk_stump": 8.0, "torso_pitch": 4.0,
        "spec": {
            "torso":          ((56, 58), (0.44, 0.88)),
            "hips":           ((62, 54), (0.48, 0.16)),
            "near_arm_stump": ((30, 62), (0.40, 0.14)),
            "far_arm":        ((52, 52), (0.80, 0.20)),
            "near_leg_boot":  ((34, 60), (0.64, 0.05)),
            "far_leg_boot":   ((34, 60), (0.64, 0.05)),
            "fan":            ((60, 47), (0.40, 0.84)),
        },
        "prop": "fan",
        "die_hip_shift_x": 28.0, "die_hip_y_end": 156.0,
        "die_leg_r_end": 88.0, "die_leg_f_end": 84.0,
    },
    "garden_fire_breather": {
        "W": 312, "H": 180, "BASE": 176, "W_walk": 240, "cx_walk": 148.0,
        "hip_y": 118.0, "torso_off": (1.0, 6.0), "neck_uv": (0.44, 0.14),
        "near_uv": (0.76, 0.28), "far_uv": (0.24, 0.28),
        "hip_dx": 11.0, "hip_dy": 10.0, "speed": 21.0,
        "walk_arm_f": -10.0, "walk_stump": 8.0, "torso_pitch": 4.0,
        "spec": {
            "torso":          ((52, 66), (0.50, 0.88)),
            "near_arm_stump": ((28, 66), (0.42, 0.14)),
            "far_arm":        ((48, 48), (0.84, 0.18)),
            "hips":           ((56, 50), (0.50, 0.20)),
            "near_leg_boot":  ((34, 65), (0.62, 0.05)),
            "far_leg_boot":   ((34, 65), (0.62, 0.05)),
            "torch":          ((20, 68), (0.66, 0.62)),
            "oil_gourd":      ((28, 40), (0.46, 0.36)),
        },
        "prop": "fire_breather",
        "die_hip_shift_x": 28.0, "die_hip_y_end": 156.0,
        "die_leg_r_end": 88.0, "die_leg_f_end": 84.0,
    },
    "garden_stilt_walker": {
        "W": 288, "H": 200, "BASE": 194, "W_walk": 216, "cx_walk": 108.0,
        "hip_y": 142.0, "torso_off": (1.0, 6.0), "neck_uv": (0.46, 0.14),
        "near_uv": (0.72, 0.28), "far_uv": (0.24, 0.28),
        "hip_dx": 10.0, "hip_dy": 12.0, "speed": 20.0,
        "walk_arm_f": -8.0, "walk_stump": 8.0, "torso_pitch": 3.0,
        "spec": {
            "torso":          ((46, 52), (0.50, 0.88)),
            "near_arm_stump": ((42, 52), (0.66, 0.14)),
            "far_arm":        ((44, 46), (0.76, 0.14)),
            "hips":           ((50, 46), (0.50, 0.20)),
            "near_leg_boot":  ((34, 56), (0.66, 0.06)),
            "far_leg_boot":   ((34, 56), (0.66, 0.06)),
        },
        "prop": "none",
        "die_hip_shift_x": 26.0, "die_hip_y_end": 176.0,
        "die_leg_r_end": 88.0, "die_leg_f_end": 84.0,
    },
}


def smoothstep(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def ease_in(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t


def paint(c: Image.Image, sprites: dict, spec: dict, name: str, anchor: tuple[float, float],
          angle_deg: float = 0.0, scale_xy: tuple[float, float] = (1.0, 1.0)) -> None:
    src = sprites[name]
    sx, sy = scale_xy
    if abs(sx - 1.0) > 1e-3 or abs(sy - 1.0) > 1e-3:
        src = src.resize((max(1, int(round(src.width * sx))), max(1, int(round(src.height * sy)))), L)
    px, py = spec[name][1]
    ax, ay = anchor
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
    x = src.width * px
    y = src.height * py
    c.alpha_composite(src.transform(
        c.size,
        Image.Transform.AFFINE,
        (co, -si, x - (co * ax - si * ay) * S, si, co, y - (si * ax + co * ay) * S),
        B,
    ))


def point_world(spec: dict, name: str, anchor: tuple[float, float], angle_deg: float,
                uv: tuple[float, float]) -> tuple[float, float]:
    w, h = spec[name][0]
    px, py = spec[name][1]
    x = (uv[0] - px) * w
    y = (uv[1] - py) * h
    a = math.radians(angle_deg)
    co, si = math.cos(a), math.sin(a)
    return anchor[0] + co * x + si * y, anchor[1] - si * x + co * y


def footlock(c: Image.Image, sprites: dict, spec: dict, name: str,
             hip: tuple[float, float], foot: tuple[float, float], sole_u: float = 0.44) -> None:
    im = sprites[name]
    w, h = im.size
    x0 = w * spec[name][1][0]
    y0 = h * spec[name][1][1]
    x1 = w * sole_u
    y1 = h - round(2.5 * S)
    hx, hy = hip
    fx, fy = foot
    dy = max(6.0, (fy - hy) * S) / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0
    ty = hy * S - dy * y0
    c.alpha_composite(im.transform(
        c.size,
        Image.Transform.AFFINE,
        (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy),
        B,
    ))


def draw_neck_stump(can: Image.Image, center: tuple[float, float], rx: float = 7.2, ry: float = 4.2,
                    angle_deg: float = 0.0) -> None:
    """PvZ1-style severed neck cross-section (dark outline, meat ring, ivory vertebra)."""
    pad = 10 * S
    cw = int(round((rx * 2 + 12) * S)) + pad
    ch = int(round((ry * 2 + 12) * S)) + pad
    ov = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ov)
    cx, cy = cw * 0.5, ch * 0.5
    ow, oh = (rx + 1.8) * S, (ry + 1.8) * S
    dr.ellipse((cx - ow, cy - oh, cx + ow, cy + oh), fill=(40, 26, 14, 255))
    fw, fh = rx * S, ry * S
    dr.ellipse((cx - fw, cy - fh, cx + fw, cy + fh), fill=(138, 42, 36, 255))
    hw, hh = rx * 0.72 * S, ry * 0.68 * S
    dr.ellipse((cx - hw - 0.5 * S, cy - hh - 0.3 * S, cx + hw - 0.5 * S, cy + hh - 0.3 * S), fill=(182, 64, 52, 255))
    bw, bh = rx * 0.38 * S, ry * 0.42 * S
    dr.ellipse((cx - bw - 0.7 * S, cy - bh - 0.7 * S, cx + bw + 0.7 * S, cy + bh + 0.7 * S), fill=(44, 30, 16, 255))
    dr.ellipse((cx - bw, cy - bh, cx + bw, cy + bh), fill=(238, 229, 200, 255))
    if abs(angle_deg) > 0.1:
        # Match paint() sign: positive angle tilts top LEFT (CCW in screen Y-down = positive rotate in PIL).
        ov = ov.rotate(angle_deg, resample=B, expand=True)
    x = int(round(center[0] * S - ov.width * 0.5))
    y = int(round(center[1] * S - ov.height * 0.5))
    can.alpha_composite(ov, (x, y))


def clamp_to_ground(im: Image.Image, base_y: int) -> Image.Image:
    bb = im.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
    if not bb:
        return im
    dy = base_y - bb[3]
    if dy == 0:
        return im
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (0, dy))
    return out


def step_pos(u: float, phase: float, cx: float, base_y: float, speed: float) -> tuple[float, float]:
    q = (u + phase) % 1.0
    dx = speed * (16.0 / 12.0) / 0.78 / 4.0 * 0.65
    if q < 0.5:
        return cx - dx + 4.0 * dx * q, base_y
    t = 2.0 * q - 1.0
    return cx + dx * math.cos(math.pi * t), base_y - 5.2 * (math.sin(math.pi * t) ** 1.15)


def bake_frame(zid: str, cfg: dict, sprites: dict, i: int, kind: str) -> Image.Image:
    W, H, BASE = cfg["W"], cfg["H"], cfg["BASE"]
    spec = cfg["spec"]
    cx_base = W * 0.5 + (cfg["cx_walk"] - cfg["W_walk"] * 0.5)
    hip_y_base = cfg["hip_y"]
    prop = cfg["prop"]
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))

    if kind in ("lost_head_walk", "lost_head_eat"):
        u = i / 8.0
        sw = math.sin(math.tau * u)
        if kind == "lost_head_walk":
            x = cx_base + 1.0 * sw
            y = hip_y_base - 1.6 * abs(sw)
            body_deg = cfg["torso_pitch"] + 4.0 + 3.0 * sw
            f_foot = step_pos(u, 0.0, cx_base + cfg["hip_dx"], BASE, cfg["speed"])
            r_foot = step_pos(u, 0.5, cx_base - cfg["hip_dx"] - 2.0, BASE, cfg["speed"])
            arm_f = cfg["walk_arm_f"] - 10.0 * sw
            stump_deg = cfg["walk_stump"] + 5.0 * sw
        else:
            lunge = 0.5 + 0.5 * math.sin(math.tau * u)
            x = cx_base - 5.0 * lunge
            y = hip_y_base + 1.4 * lunge
            body_deg = cfg["torso_pitch"] + 7.0 + 5.5 * lunge
            f_foot = (cx_base + cfg["hip_dx"], BASE)
            r_foot = (cx_base - cfg["hip_dx"] - 2.0, BASE)
            arm_f = cfg["walk_arm_f"] - 12.0 - 14.0 * lunge
            stump_deg = cfg["walk_stump"] + 8.0 * lunge

        hips_anc = (x, y)
        torso_anc = (x + cfg["torso_off"][0], y + cfg["torso_off"][1])
        torso_deg = body_deg * 0.72
        near_anc = point_world(spec, "torso", torso_anc, torso_deg, cfg["near_uv"])
        far_anc = point_world(spec, "torso", torso_anc, torso_deg, cfg["far_uv"])
        neck_pt = point_world(spec, "torso", torso_anc, torso_deg, cfg["neck_uv"])

        if prop == "fan":
            grip = point_world(spec, "far_arm", far_anc, arm_f, (0.22, 0.60))
            paint(c, sprites, spec, "fan", grip, -10.0 + 4.0 * sw)
        elif prop == "fire_breather":
            grip = point_world(spec, "far_arm", far_anc, arm_f, (0.20, 0.68))
            paint(c, sprites, spec, "torch", grip, 8.0 + 4.0 * sw)
        paint(c, sprites, spec, "far_arm", far_anc, arm_f)
        footlock(c, sprites, spec, "far_leg_boot", (x - cfg["hip_dx"], y + cfg["hip_dy"]), r_foot)
        footlock(c, sprites, spec, "near_leg_boot", (x + cfg["hip_dx"], y + cfg["hip_dy"]), f_foot)
        paint(c, sprites, spec, "hips", hips_anc, body_deg * 0.35)
        if prop == "fire_breather":
            gourd_pt = point_world(spec, "torso", torso_anc, torso_deg, (0.80, 0.72))
            paint(c, sprites, spec, "oil_gourd", (gourd_pt[0] + 4.0, gourd_pt[1] - 2.0), torso_deg * 0.5)
        paint(c, sprites, spec, "torso", torso_anc, torso_deg)
        if prop == "tanghulu":
            bp = point_world(spec, "torso", torso_anc, torso_deg, (0.86, 0.56))
            paint(c, sprites, spec, "straw_full", bp, 14.0 + torso_deg * 0.65)
        draw_neck_stump(c, neck_pt, 6.8, 3.8, torso_deg)
        paint(c, sprites, spec, "near_arm_stump", near_anc, stump_deg)
        out = c.resize((W, H), L)
        return clamp_to_ground(out, BASE)

    # Forward fall (die): 12 frames, body collapses LEFT (POSITIVE angle_deg!), ARMLESS!
    t = i / 11.0
    p0 = cfg["torso_pitch"] + 4.0
    hip_x_end = cx_base + cfg["die_hip_shift_x"]
    hip_y_end = cfg["die_hip_y_end"]
    if t <= 0.22:
        k = smoothstep(t / 0.22)
        body_deg = p0 + 18.0 * k
        hip_x = cx_base + 3.0 * k
        hip_y = hip_y_base + 7.0 * k
        r_leg_deg = 12.0 * k
        f_leg_deg = 8.0 * k
        arm_f = cfg["walk_arm_f"] + 20.0 * k
        stump_deg = cfg["walk_stump"] + 16.0 * k
        sx, sy = 1.0, 1.0
    elif t <= 0.72:
        k = ease_in((t - 0.22) / 0.50)
        body_deg = (p0 + 18.0) + (86.0 - (p0 + 18.0)) * k
        hip_x = cx_base + 3.0 + (hip_x_end - cx_base - 3.0) * k
        hip_y = hip_y_base + 7.0 + (hip_y_end - hip_y_base - 7.0) * k
        r_leg_deg = 12.0 + (cfg["die_leg_r_end"] - 12.0) * k
        f_leg_deg = 8.0 + (cfg["die_leg_f_end"] - 8.0) * k
        arm_f = cfg["walk_arm_f"] + 20.0 + 52.0 * k
        stump_deg = cfg["walk_stump"] + 16.0 + 56.0 * k
        sx, sy = 1.0, 1.0
    elif t <= 0.86:
        k = (t - 0.72) / 0.14
        body_deg = 86.0 + 2.0 * k
        hip_x = hip_x_end + 1.5 * k
        hip_y = hip_y_end + 2.0 * math.sin(k * math.pi)
        r_leg_deg = cfg["die_leg_r_end"] + 2.0 * k
        f_leg_deg = cfg["die_leg_f_end"] + 2.0 * k
        arm_f = cfg["walk_arm_f"] + 72.0 + 6.0 * k
        stump_deg = cfg["walk_stump"] + 72.0 + 6.0 * k
        sy = 1.0 - 0.07 * math.sin(k * math.pi)
        sx = 1.0 + 0.04 * math.sin(k * math.pi)
    else:
        k = smoothstep((t - 0.86) / 0.14)
        body_deg = 88.0 + 2.0 * k
        hip_x = hip_x_end + 1.5
        hip_y = hip_y_end
        r_leg_deg = cfg["die_leg_r_end"] + 2.0
        f_leg_deg = cfg["die_leg_f_end"] + 2.0
        arm_f = cfg["walk_arm_f"] + 78.0
        stump_deg = cfg["walk_stump"] + 78.0
        sx, sy = 1.0, 1.0

    hips_anc = (hip_x, hip_y)
    # Rotate torso offset around hip pivot so upper body hinges smoothly at waist
    to = cfg["torso_off"]
    a_r = math.radians(body_deg)
    co, si = math.cos(a_r), math.sin(a_r)
    torso_anc = (hip_x + co * to[0] + si * to[1], hip_y - si * to[0] + co * to[1])
    near_anc = point_world(spec, "torso", torso_anc, body_deg, cfg["near_uv"])
    far_anc = point_world(spec, "torso", torso_anc, body_deg, cfg["far_uv"])
    neck_pt = point_world(spec, "torso", torso_anc, body_deg, cfg["neck_uv"])
    r_hip = point_world(spec, "hips", hips_anc, body_deg, (0.32, 0.45))
    f_hip = point_world(spec, "hips", hips_anc, body_deg, (0.68, 0.45))

    if prop == "fan":
        fan_arm_f = cfg["walk_arm_f"] - 14.0 * smoothstep(t / 0.72)
        fan_anc = point_world(spec, "torso", torso_anc, body_deg, cfg["far_uv"])
        grip = point_world(spec, "far_arm", fan_anc, fan_arm_f, (0.22, 0.60))
        paint(c, sprites, spec, "fan", grip, -10.0 + body_deg * 0.65)
        paint(c, sprites, spec, "far_arm", fan_anc, fan_arm_f)
    elif prop == "fire_breather":
        t_arm_f = cfg["walk_arm_f"] + 12.0 * smoothstep(t / 0.72)
        t_deg = 8.0 + 82.0 * smoothstep(min(1.0, t / 0.78))
        grip = point_world(spec, "far_arm", far_anc, t_arm_f, (0.20, 0.68))
        grip_y = min(grip[1], BASE - 14.0)
        paint(c, sprites, spec, "torch", (grip[0], grip_y), t_deg)
        paint(c, sprites, spec, "far_arm", far_anc, t_arm_f)
    else:
        paint(c, sprites, spec, "far_arm", far_anc, arm_f)
    paint(c, sprites, spec, "far_leg_boot", r_hip, r_leg_deg)
    paint(c, sprites, spec, "near_leg_boot", f_hip, f_leg_deg)
    paint(c, sprites, spec, "hips", hips_anc, body_deg, (sx, sy))
    if prop == "fire_breather":
        gourd_pt = point_world(spec, "torso", torso_anc, body_deg, (0.80, 0.72))
        paint(c, sprites, spec, "oil_gourd", (gourd_pt[0] + 2.0, gourd_pt[1]), body_deg * 0.85)
    paint(c, sprites, spec, "torso", torso_anc, body_deg, (sx, sy))
    if prop == "tanghulu":
        bp = point_world(spec, "torso", torso_anc, body_deg, (0.86, 0.56))
        paint(c, sprites, spec, "straw_full", bp, 12.0 + body_deg * 0.85)
    draw_neck_stump(c, neck_pt, 6.8, 3.8, body_deg)
    paint(c, sprites, spec, "near_arm_stump", near_anc, stump_deg)

    out = c.resize((W, H), L)
    return clamp_to_ground(out, BASE)


def make_contact_sheet(frames: list[Image.Image], title: str, base_y: int, cols: int = 6) -> Image.Image:
    w, h = frames[0].size
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w, rows * h), (236, 240, 232, 255))
    dr = ImageDraw.Draw(sheet)
    for idx, fr in enumerate(frames):
        r, c = divmod(idx, cols)
        x0, y0 = c * w, r * h
        dr.line((x0, y0 + base_y, x0 + w, y0 + base_y), fill=(110, 145, 95, 255), width=2)
        sheet.alpha_composite(fr, (x0, y0))
        dr.text((x0 + 6, y0 + 6), f"{title} f{idx:02d}", fill=(30, 30, 30, 255))
    return sheet


def load_walk_armless_f0(zid: str, cfg: dict) -> Image.Image | None:
    sdir = ROOT / "assets" / "zombies" / zid
    meta_p = sdir / "sheet.json"
    sheet_p = sdir / "sheet.png"
    if not meta_p.exists() or not sheet_p.exists():
        return None
    meta = json.loads(meta_p.read_text(encoding="utf-8"))
    target_anim = "walk_alt_armless" if zid == "garden_stilt_walker" else "walk_armless"
    row = next((int(a["row"]) for a in meta["animations"] if a["name"] == target_anim), None)
    if row is None:
        return None
    cw, ch = int(meta["cell_w"]), int(meta["cell_h"])
    sh = Image.open(sheet_p).convert("RGBA")
    f0 = sh.crop((0, row * ch, cw, (row + 1) * ch))
    # Pad/center onto die canvas width
    out = Image.new("RGBA", (cfg["W"], cfg["H"]), (0, 0, 0, 0))
    dx = (cfg["W"] - cw) // 2
    out.alpha_composite(f0, (dx, 0))
    return out


def main() -> int:
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    review = ROOT / "tmp" / "garden_death_review"
    review.mkdir(parents=True, exist_ok=True)
    seam_rows: list[tuple[str, Image.Image, Image.Image, Image.Image, int]] = []
    any_err = False

    for zid, cfg in CONFIGS.items():
        pdir = ROOT / "tools" / "art_source" / zid / "parts"
        spec = cfg["spec"]
        sprites = {
            k: Image.open(pdir / f"{k}.png").convert("RGBA").resize((spec[k][0][0] * S, spec[k][0][1] * S), L)
            for k in spec
        }
        walk0 = load_walk_armless_f0(zid, cfg)
        lh0 = None
        die0 = None
        for kind, count in [("lost_head_walk", 8), ("lost_head_eat", 8), ("die", 12)]:
            frames = [bake_frame(zid, cfg, sprites, i, kind) for i in range(count)]
            if kind == "lost_head_walk":
                lh0 = frames[0]
            elif kind == "die":
                die0 = frames[0]
            clipped = []
            drift = []
            for idx, fr in enumerate(frames):
                bb = fr.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
                if not bb or bb[0] <= 0 or bb[1] <= 0 or bb[2] >= fr.width or bb[3] >= fr.height:
                    clipped.append((idx, bb))
                if bb and abs(bb[3] - cfg["BASE"]) > 1:
                    drift.append((idx, bb[3]))
            print(f"{zid}/{kind}: {count}f clipped={clipped} drift={drift}")
            if clipped or drift:
                any_err = True
            make_contact_sheet(frames, f"{zid}:{kind}", cfg["BASE"], 6 if count > 8 else 4).save(review / f"{zid}_{kind}.png")
            if mode == "apply":
                dst = ROOT / "assets" / "zombies" / zid / kind
                dst.mkdir(parents=True, exist_ok=True)
                for old_png in dst.glob("frame_*.png"):
                    old_png.unlink()
                for idx, fr in enumerate(frames):
                    fr.save(dst / f"frame_{idx:02d}.png")
        if walk0 is not None and lh0 is not None and die0 is not None:
            seam_rows.append((zid, walk0, lh0, die0, cfg["BASE"]))

    if seam_rows:
        cw = max(cfg["W"] for cfg in CONFIGS.values())
        total_h = sum(r[1].height for r in seam_rows)
        seam = Image.new("RGBA", (cw * 4, total_h), (236, 240, 232, 255))
        dr = ImageDraw.Draw(seam)
        y = 0
        for zid, w0, lh0, d0, base_y in seam_rows:
            dx = (cw - w0.width) // 2
            dr.line((0, y + base_y, cw * 4, y + base_y), fill=(100, 145, 90, 255), width=2)
            seam.alpha_composite(w0, (dx, y))
            seam.alpha_composite(lh0, (cw + dx, y))
            seam.alpha_composite(d0, (cw * 2 + dx, y))
            ov = w0.copy()
            ov.alpha_composite(lh0.point(lambda a: a // 2 if a else 0), (0, 0))
            seam.alpha_composite(ov, (cw * 3 + dx, y))
            dr.text((6, y + 4), f"{zid}: walk_armless[0]", fill=(25, 25, 25, 255))
            dr.text((cw + 6, y + 4), "lost_head_walk[0]", fill=(25, 25, 25, 255))
            dr.text((cw * 2 + 6, y + 4), "die[0]", fill=(25, 25, 25, 255))
            dr.text((cw * 3 + 6, y + 4), "ghost overlay", fill=(25, 25, 25, 255))
            y += w0.height
        seam.save(review / "seam_check.png")

    print(f"Done mode={mode} errors={any_err}")
    return 1 if any_err else 0


if __name__ == "__main__":
    raise SystemExit(main())
