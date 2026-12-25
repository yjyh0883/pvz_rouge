#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet + articulated die frames for pansidong_scout.

Outputs (into a separate output_dir so source parts stay untouched):
  sheet.png / sheet.json          walk (16f@12), eat (12f@10), walk_armless (16f@12), eat_armless (12f@10)
  die/frame_00.png .. frame_09.png  10-frame articulated forward collapse (280x220, DIE_BASE=196 -> +86px foot offset)
  pansidong_scout_head.png        56x56 debris head
  pansidong_scout_arm.png         36x52 debris near arm
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PDIR = HERE / "parts"
sys.path.insert(0, str(ROOT / "tools" / "art_source"))
import remake_common as rc

parser = argparse.ArgumentParser(description="Bake pansidong_scout Method 4C animation atlas.")
parser.add_argument("output_dir", type=Path, help="Output directory (must be outside source dir).")
OUT = parser.parse_args().output_dir.resolve()
if OUT == HERE or HERE in OUT.parents:
    parser.error("Use a separate output directory to preserve source parts.")
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 200, 180
BASE = 176
# DIE canvas shares exact center-to-foot offset: 196 - 110 == 176 - 90 == +86 px
DW, DH = 280, 220
DIE_BASE = 196
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC

# (size_wh, pivot_uv) in 200x180 sheet pixels (target standing height ~142px)
SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((52, 62), (0.50, 0.80)),
    "torso":          ((46, 49), (0.50, 0.88)),
    "hips":           ((48, 45), (0.48, 0.24)),
    "near_arm":       ((45, 52), (0.68, 0.13)),
    "near_arm_stump": ((35, 42), (0.70, 0.20)),
    "far_arm":        ((28, 57), (0.54, 0.12)),
    "near_leg_boot":  ((36, 59), (0.56, 0.08)),
    "far_leg_boot":   ((34, 57), (0.58, 0.08)),
    "silk_scarf":     ((62, 42), (0.24, 0.22)),
}

parts: dict[str, Image.Image] = {}
for key in list(SPEC.keys()):
    parts[key] = Image.open(PDIR / f"{key}.png").convert("RGBA")

# Build deterministic jaw-bite frames; freeze hood & eyes strictly (y <= 198)
JAWS = (-4, -8, 3, 12, 16, -6, -10, -6, 3, 12, -6, -4)
for i, op in enumerate(JAWS):
    k = f"head_bite_{i:02d}"
    jf = rc.jaw_frame(parts["head"], op, freeze_y=198, center_x=96.0, jaw_start_y=200.0, span_y=64.0)
    assert ImageChops.difference(parts["head"].crop((0, 0, parts["head"].width, 198)), jf.crop((0, 0, jf.width, 198))).getbbox() is None
    parts[k] = jf
    SPEC[k] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), L) for n, im in parts.items()}


def paint(c: Image.Image, name: str, anchor: tuple[float, float], angle_deg: float = 0.0, scale_xy: tuple[float, float] = (1.0, 1.0)) -> None:
    rc.paint_part(c, sprites, SPEC, S, name, anchor, angle_deg, scale_xy)


def pw(name: str, anchor: tuple[float, float], angle_deg: float, uv: tuple[float, float]) -> tuple[float, float]:
    return rc.point_world(SPEC, name, anchor, angle_deg, uv)


def foot(c: Image.Image, name: str, hip: tuple[float, float], foot_xy: tuple[float, float], sole_u: float, sole_v: float = 0.98) -> None:
    im = sprites[name]
    w, h = im.size
    x0 = w * SPEC[name][1][0]
    y0 = h * SPEC[name][1][1]
    x1 = w * sole_u
    y1 = h * sole_v
    hx, hy = hip
    fx, fy = foot_xy
    dy = (fy - hy) * S / (y1 - y0)
    q = ((fx - hx) * S - (x1 - x0)) / (y1 - y0)
    tx = hx * S - x0 - q * y0
    ty = hy * S - dy * y0
    c.alpha_composite(
        im.transform(
            c.size,
            Image.Transform.AFFINE,
            (1, -q / dy, -tx + q * ty / dy, 0, 1 / dy, -ty / dy),
            B,
        )
    )


def assemble(i: int, mode: str, armless: bool = False) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    head_k = "head"
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        sw_sc = math.sin(math.tau * (u - 3.0 / 16.0))
        lift = -2.2 * abs(sw)
        x, y = 100.0 + 0.8 * sw, 118.0 + lift
        # Agile spider scout leans forward into a brisk stride
        pitch = 9.0 + 2.8 * sw
        head_pitch = pitch * 0.55 + 2.0 * sw_h
        # speed = 34.0 px/s -> half-stride ~14.5 px (visually agile without over-stretching)
        f_foot = rc.step_pos(u, 0.0, 108.0, BASE, speed=34.0, scale_x=0.78, lift=9.0, fps=12.0, nframes=16.0)
        r_foot = rc.step_pos(u, 0.5, 86.0, BASE, speed=34.0, scale_x=0.78, lift=9.0, fps=12.0, nframes=16.0)
        # Opposite arm swing for sprint silhouette (keeps gold spider clasp & sash readable)
        arm_n = -6.0 + 18.0 * sw
        arm_f = -18.0 - 14.0 * sw
        scarf_ang = -14.0 + 10.0 * sw_sc
        scarf_sx = 1.0 + 0.08 * abs(sw_sc)
        head_dx = -1.0
    else:
        # eat (12f @ 10fps): aggressive forward lunge & chomp
        dx_arr = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_arr = [0, 0, -1, 0, 2, 3, 2, 1, 1, 2, 1, 0]
        pt_arr = [0, -4, -5, 4, 10, 13, 10, 5, 6, 10, 4, 0]
        eh_arr = [0, -2, -2, 2, 4, 5, 4, 2, 2, 4, 2, 0]
        u = i / 12.0
        dx, dy = dx_arr[i], dy_arr[i]
        strike = max(0.0, -dx / 11.0)
        x, y = 100.0 + dx, 118.0 + dy
        pitch = 9.0 + pt_arr[i]
        head_pitch = pitch * 0.55 + eh_arr[i]
        f_foot = (108.0, BASE)
        r_foot = (86.0, BASE)
        arm_n = -14.0 - 18.0 * strike + 3.0 * math.sin(math.tau * u)
        arm_f = -18.0 - 14.0 * strike - 2.0 * math.sin(math.tau * u)
        scarf_ang = -14.0 + 12.0 * strike
        scarf_sx = 1.0 + 0.08 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.6 * strike

    hips_anc = (x, y)
    torso_anc = (x + 1.0, y + 3.0)
    t_ang = pitch * 0.72
    neck_w = pw("torso", torso_anc, t_ang, (0.36, 0.16))
    head_anc = (neck_w[0] + head_dx - 1.0, neck_w[1] + 1.0)
    near_arm_anc = pw("torso", torso_anc, t_ang, (0.76, 0.32))
    far_arm_anc = pw("torso", torso_anc, t_ang, (0.18, 0.30))
    scarf_anc = pw("torso", torso_anc, t_ang, (0.52, 0.16))
    hip_f = pw("hips", hips_anc, pitch * 0.35, (0.34, 0.52))
    hip_n = pw("hips", hips_anc, pitch * 0.35, (0.64, 0.56))

    # Strict Z-order: silk_scarf -> far_arm -> far_leg -> near_leg -> hips -> torso -> head -> near_arm/stump
    paint(c, "silk_scarf", scarf_anc, scarf_ang, (scarf_sx, 1.0))
    paint(c, "far_arm", far_arm_anc, arm_f)
    foot(c, "far_leg_boot", hip_f, r_foot, sole_u=0.48, sole_v=289.0 / 295.0)
    foot(c, "near_leg_boot", hip_n, f_foot, sole_u=0.50, sole_v=292.0 / 298.0)
    paint(c, "hips", hips_anc, pitch * 0.35)
    paint(c, "torso", torso_anc, t_ang)
    paint(c, head_k, head_anc, head_pitch)
    if armless:
        paint(c, "near_arm_stump", near_arm_anc, arm_n * 0.45 + 6.0)
    else:
        paint(c, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), L)


def assemble_die_frame(i: int) -> Image.Image:
    """10-frame articulated forward-left collapse aligned to DIE_BASE=196 (+86px from center)."""
    c = Image.new("RGBA", (DW * S, DH * S), (0, 0, 0, 0))
    ox = (DW - W) * 0.5  # 40px horizontal center offset -> walk x=100 maps to die x=140
    oy = DIE_BASE - BASE  # 20px vertical offset -> walk y=118 maps to die y=138

    # Smooth eased collapse curves: recoil(0-1) -> buckle knees(2-4) -> faceplant(5-7) -> settle bounce(8-9)
    t_vals = [0.0, 0.08, 0.24, 0.46, 0.70, 0.90, 1.04, 0.97, 1.01, 1.00]
    t = t_vals[i]
    # Body root slides slightly left & drops onto knees then ground
    hx = 100.0 + ox - 18.0 * t
    hy = 118.0 + oy + 58.0 * (min(1.05, t) ** 1.25)
    if i == 0:
        # Match walk_armless[0] exact pose & ground height
        hx, hy = 100.0 + ox, 118.0 + oy
    body_ang = 9.0 + 79.0 * t  # 9 deg upright -> 88 deg flat face-down
    head_ang = 5.0 + 82.0 * t
    leg_n_ang = 0.0 + 84.0 * min(1.0, t * 1.15)
    leg_f_ang = -4.0 + 78.0 * min(1.0, t * 1.10)
    arm_f_ang = -10.0 - 70.0 * min(1.0, t * 1.15)
    stump_ang = 12.0 + 62.0 * min(1.0, t * 1.10)
    scarf_ang = -8.0 + 18.0 * math.sin(min(1.0, t) * math.pi) + 28.0 * t

    hips_anc = (hx, hy)
    torso_anc = pw("hips", hips_anc, body_ang * 0.85, (0.50, 0.16))
    t_ang = body_ang
    neck_w = pw("torso", torso_anc, t_ang, (0.36, 0.16))
    head_anc = (neck_w[0] - 1.0, neck_w[1] + 1.0)
    near_arm_anc = pw("torso", torso_anc, t_ang, (0.76, 0.32))
    far_arm_anc = pw("torso", torso_anc, t_ang, (0.18, 0.30))
    scarf_anc = pw("torso", torso_anc, t_ang, (0.52, 0.16))
    hip_f = pw("hips", hips_anc, body_ang * 0.85, (0.34, 0.52))
    hip_n = pw("hips", hips_anc, body_ang * 0.85, (0.64, 0.56))

    paint(c, "silk_scarf", scarf_anc, scarf_ang, (1.0 + 0.08 * min(1.0, t), 1.0))
    paint(c, "far_arm", far_arm_anc, arm_f_ang)
    if i == 0:
        f_foot = rc.step_pos(0.0, 0.0, 108.0 + ox, DIE_BASE, speed=34.0, scale_x=0.78, lift=9.0, fps=12.0, nframes=16.0)
        r_foot = rc.step_pos(0.0, 0.5, 86.0 + ox, DIE_BASE, speed=34.0, scale_x=0.78, lift=9.0, fps=12.0, nframes=16.0)
        foot(c, "far_leg_boot", hip_f, r_foot, sole_u=0.48)
        foot(c, "near_leg_boot", hip_n, f_foot, sole_u=0.50)
    else:
        paint(c, "far_leg_boot", hip_f, leg_f_ang)
        paint(c, "near_leg_boot", hip_n, leg_n_ang)
    paint(c, "hips", hips_anc, body_ang * 0.85)
    paint(c, "torso", torso_anc, t_ang)
    paint(c, "head", head_anc, head_ang)
    paint(c, "near_arm_stump", near_arm_anc, stump_ang)

    # Auto-align lowest opaque pixel strictly onto DIE_BASE (zero bottom dip/clip)
    fr = c.resize((DW, DH), L)
    bb = fr.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    assert bb is not None, f"Empty die frame {i}"
    shift_y = 0
    if i == 0 or i >= 5:
        shift_y = DIE_BASE - bb[3]
    elif bb[3] > DIE_BASE:
        shift_y = DIE_BASE - bb[3]
    if shift_y != 0:
        aligned = Image.new("RGBA", (DW, DH), (0, 0, 0, 0))
        aligned.alpha_composite(fr, (0, shift_y))
        fr = aligned
    # Keep horizontal margin safe inside DW
    bb2 = fr.getchannel("A").point(lambda a: 255 if a > 2 else 0).getbbox()
    assert bb2 is not None
    shift_x = 0
    if bb2[0] < 6:
        shift_x = 6 - bb2[0]
    elif bb2[2] > DW - 6:
        shift_x = (DW - 6) - bb2[2]
    if shift_x != 0:
        aligned = Image.new("RGBA", (DW, DH), (0, 0, 0, 0))
        aligned.alpha_composite(fr, (shift_x, 0))
        fr = aligned
    return fr


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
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
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {
    "zombie_id": "pansidong_scout",
    "cell_w": W,
    "cell_h": H,
    "pos": [0.0, -29.6],
    "scale": [0.78, 0.78],
    "animations": anims_meta,
}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

# Bake articulated die sequence
die_dir = OUT / "die"
die_dir.mkdir(parents=True, exist_ok=True)
die_frames: list[Image.Image] = []
for i in range(10):
    dfr = assemble_die_frame(i)
    bb = dfr.getchannel("A").point(lambda a: 255 if a > 2 else 0).getbbox()
    assert bb is not None and bb[0] > 0 and bb[1] > 0 and bb[2] < DW and bb[3] < DH, f"Border pixel in die[{i}] bb={bb}"
    # Verify strict 0 alpha>2 pixels on outer border
    px = dfr.load()
    for bx in range(DW):
        assert px[bx, 0][3] <= 2 and px[bx, DH - 1][3] <= 2, f"die[{i}] horizontal border hit at x={bx}"
    for by in range(DH):
        assert px[0, by][3] <= 2 and px[DW - 1, by][3] <= 2, f"die[{i}] vertical border hit at y={by}"
    if i == 0:
        bb_vis = dfr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert abs(bb_vis[3] - DIE_BASE) <= 1, f"die[0] foot mismatch: {bb_vis[3]} vs {DIE_BASE}"
    dfr.save(die_dir / f"frame_{i:02d}.png", optimize=True)
    die_frames.append(dfr)
print(f"[DIE] 10f ({DW}x{DH}, DIE_BASE={DIE_BASE}) saved -> {die_dir}")

# Debris parts
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "pansidong_scout_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "pansidong_scout_arm.png", optimize=True)

# Previews (contact + die strip + 2x seams)
rc.make_contact_and_seams(
    row_frames, W, H, BASE, OUT,
    [("walk", 0), ("walk", 4), ("walk", 8), ("walk", 12), ("eat", 4), ("walk_armless", 4), ("eat_armless", 4), ("walk", 2)],
)
# Also render die preview strip
dprev = Image.new("RGB", (5 * DW, 2 * (DH + 20)), (70, 126, 54))
dd = ImageDraw.Draw(dprev)
for idx, dfr in enumerate(die_frames):
    cx, cy = (idx % 5) * DW, (idx // 5) * (DH + 20)
    dprev.paste(dfr, (cx, cy + 20), dfr)
    dd.rectangle([cx, cy, cx + DW - 1, cy + DH + 19], outline=(48, 86, 36))
    dd.line([(cx, cy + 20 + DIE_BASE), (cx + DW - 1, cy + 20 + DIE_BASE)], fill=(255, 225, 110))
    dd.text((cx + 6, cy + 4), f"die[{idx}]", fill=(255, 252, 216))
dprev.save(OUT / "preview_die.png", "PNG")
print(f"[DONE] pansidong_scout {atlas.size} -> {OUT}")
