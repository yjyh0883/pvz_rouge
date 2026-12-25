#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for paint_vandal (240x180)."""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"
sys.path.insert(0, str(HERE.parent))
import remake_common as rc

parser = argparse.ArgumentParser()
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 240, 180
BASE = 176
SPEED = 24.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((54, 54), (0.58, 0.90)),
    "torso":          ((48, 56), (0.50, 0.88)),
    "near_arm":       ((28, 62), (0.34, 0.12)),
    "near_arm_stump": ((28, 62), (0.34, 0.12)),
    "far_arm":        ((48, 36), (0.86, 0.24)),
    "hips":           ((56, 48), (0.50, 0.22)),
    "near_leg_boot":  ((38, 65), (0.62, 0.05)),
    "far_leg_boot":   ((36, 65), (0.62, 0.05)),
    "paint_roller":   ((46, 56), (0.76, 0.82)),
    "paint_bucket":   ((36, 48), (0.50, 0.14)),
    "paint_splash":   ((56, 46), (0.50, 0.60)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=166, center_x=96.0, jaw_start_y=168.0, span_y=68.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 138.0
    head_k = "head"
    head_dx = 0.0
    roller_ang = -8.0
    bucket_ang = 0.0
    splash_sc = 0.0
    splash_a = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 2.5 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 118.0 - 1.5 * abs(sw)
        pitch = 4.0 + 2.0 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=7.2)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=7.2)
        arm_n = 6.0 - 11.0 * sw
        arm_f = -4.0 + 10.0 * sw
        roller_ang = -12.0 + 16.0 * sw_lag
        bucket_ang = 8.0 * sw_lag
    elif mode == "eat":
        dx_a = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx + dx, 118.0 + dy
        pitch = 4.0 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = -8.0 - 16.0 * strike
        arm_f = -10.0 - 18.0 * strike
        roller_ang = -18.0 - 20.0 * strike
        bucket_ang = 6.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # paint (10f loop: crouched low scrubbing roller across floor with grey splash)
        u = i / 10.0
        scrub = math.sin(math.tau * u * 2.0)
        x, y = cx - 4.0 + 3.0 * scrub, 128.0 + 2.0 * abs(scrub)
        pitch = 16.0 + 4.0 * scrub
        head_pitch = 9.0 + 3.0 * scrub
        f_foot = (cx + 14.0, BASE)
        r_foot = (cx - 14.0, BASE)
        arm_n = 12.0 - 6.0 * scrub
        arm_f = 18.0 + 12.0 * scrub
        roller_ang = 62.0 + 16.0 * scrub
        bucket_ang = -8.0 + 5.0 * scrub
        splash_sc = 0.55 + 0.30 * abs(scrub)
        splash_a = 0.85

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.22))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.22))

    # Z: far_arm -> roller -> far_leg -> near_leg -> hips -> torso -> head -> bucket -> near_arm/stump -> splash
    grip_f = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, (0.14, 0.44))
    rc.paint_part(c, sprites, SPEC, S, "paint_roller", (grip_f[0], grip_f[1] + 2.0), roller_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.30 + 8.0)
    else:
        grip_n = rc.point_world(SPEC, "near_arm", near_arm_anc, arm_n, (0.62, 0.80))
        rc.paint_part(c, sprites, SPEC, S, "paint_bucket", (grip_n[0], grip_n[1] - 2.0), bucket_ang)
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    if splash_a > 0.05:
        rc.paint_part(c, sprites, SPEC, S, "paint_splash", (cx - 58.0, BASE - 20.0), 0.0, (splash_sc, splash_sc * 0.42), alpha=splash_a)
    return c.resize((W, H), rc.L)


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
    ("paint", 10, 12.0, True, False),
    ("paint_armless", 10, 12.0, True, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "paint" if name.startswith("paint") else ("walk" if name.startswith("walk") else "eat")
    frames = [assemble(i, mode, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 2, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:16s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "paint_vandal", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "paint_vandal_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "paint_vandal_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("eat", 4),
    ("walk_armless", 4), ("paint", 2), ("paint", 7), ("paint_armless", 2),
])
print(f"[DONE] paint_vandal {atlas.size} -> {OUT}")
