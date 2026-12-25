#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for pot_mover (240x180)."""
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
SPEED = 28.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((54, 55), (0.56, 0.90)),
    "torso":          ((50, 58), (0.50, 0.88)),
    "near_arm":       ((46, 52), (0.80, 0.14)),
    "near_arm_stump": ((46, 52), (0.80, 0.14)),
    "far_arm":        ((48, 48), (0.82, 0.14)),
    "hips":           ((54, 46), (0.50, 0.22)),
    "near_leg_boot":  ((38, 65), (0.62, 0.05)),
    "far_leg_boot":   ((38, 65), (0.62, 0.05)),
    "flower_pot":     ((48, 46), (0.50, 0.56)),
    "sweat_effort":   ((46, 28), (0.50, 0.50)),
    "pot_dust":       ((48, 32), (0.50, 0.86)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=168, center_x=96.0, jaw_start_y=170.0, span_y=70.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 136.0
    head_k = "head"
    head_dx = 0.0
    pot_off = (0.0, 0.0)
    pot_ang = 0.0
    pot_sc = 1.0
    sweat_a = 0.0
    dust_sc = 0.0
    dust_a = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 2.5 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.7 * sw, 118.0 - 1.6 * abs(sw)
        pitch = 5.0 + 2.0 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=7.5)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=7.5)
        arm_n = -12.0 - 5.0 * sw
        arm_f = -18.0 + 4.0 * sw
        pot_off = (0.0, -2.5 * sw_lag)
        pot_ang = 4.0 * sw_lag
    elif mode == "eat":
        dx_a = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx + dx, 118.0 + dy
        pitch = 5.0 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = -16.0 - 14.0 * strike
        arm_f = -18.0 - 10.0 * strike
        pot_off = (-6.0 * strike, 2.0 * strike)
        pot_ang = -8.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    elif mode == "lift":  # 10f loop: squats & heaves pot up/down with strain sweat arcs
        u = i / 10.0
        hoist = math.sin(math.tau * u)
        sq = max(0.0, -hoist)
        x, y = cx + 2.0 * hoist, 118.0 + 12.0 * sq - 2.0 * max(0.0, hoist)
        pitch = 8.0 + 12.0 * sq
        head_pitch = 4.0 + 6.0 * sq
        f_foot = (cx + 12.0, BASE)
        r_foot = (cx - 14.0, BASE)
        arm_n = -10.0 - 32.0 * max(0.0, hoist) + 12.0 * sq
        arm_f = -12.0 - 34.0 * max(0.0, hoist) + 12.0 * sq
        pot_off = (-4.0, -14.0 * max(0.0, hoist) + 18.0 * sq)
        pot_ang = 5.0 * hoist
        sweat_a = 0.85 if abs(hoist) > 0.35 else 0.0
        if sq > 0.5:
            dust_sc = 0.55 + 0.35 * sq
            dust_a = 0.72 * sq
    else:  # toss (8f): winds back then hurls pot rightward in arc
        hx_a = [-4, -8, -10, -2, 6, 8, 4, 0][i]
        pt_a = [6, -6, -12, 4, 14, 10, 4, 0][i]
        x, y = cx + hx_a, 118.0 + (4.0 if i in (1, 2) else 0.0)
        pitch = 4.0 + pt_a
        head_pitch = pitch * 0.65
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = [-12, 16, 26, -34, -56, -42, -20, -12][i]
        arm_f = [-14, 14, 24, -36, -58, -44, -22, -16][i]
        if i <= 2:
            pot_off = (float([-2, -10, -16][i]), float([0, -24, -38][i]))
            pot_ang = float([0, 14, 24][i])
        elif i <= 6:
            t = (i - 2) / 4.0
            pot_off = (12.0 + 58.0 * t, -46.0 - 18.0 * math.sin(t * math.pi) + 20.0 * t)
            pot_ang = 30.0 + 75.0 * t
            pot_sc = 1.0 - 0.14 * t
        else:
            pot_sc = 0.0
        sweat_a = 0.9 if i in (3, 4) else 0.0
        if i in (4, 5):
            dust_sc = 0.85
            dust_a = 0.65

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 36.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.28))
    pot_anc = (x - 32.0 + pot_off[0], y - 2.0 + pot_off[1])

    # Z: dust -> far_arm -> far_leg -> near_leg -> hips -> torso -> head -> pot -> near_arm/stump -> sweat
    if dust_a > 0.05:
        rc.paint_part(c, sprites, SPEC, S, "pot_dust", (cx - 18.0, BASE - 2.0), 0.0, (dust_sc, dust_sc), alpha=dust_a)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if pot_sc > 0.0:
        rc.paint_part(c, sprites, SPEC, S, "flower_pot", pot_anc, pot_ang, (pot_sc, pot_sc))
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.30 + 8.0)
    else:
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    if sweat_a > 0.05:
        rc.paint_part(c, sprites, SPEC, S, "sweat_effort", (head_anc[0] + 22.0, head_anc[1] - 32.0), 10.0, (0.88, 0.88), alpha=sweat_a)
    return c.resize((W, H), rc.L)


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
    ("lift", 10, 12.0, True, False),
    ("lift_armless", 10, 12.0, True, True),
    ("toss", 8, 14.0, False, False),
    ("toss_armless", 8, 14.0, False, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "lift" if name.startswith("lift") else ("toss" if name.startswith("toss") else ("walk" if name.startswith("walk") else "eat"))
    frames = [assemble(i, mode, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:16s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "pot_mover", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "pot_mover_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "pot_mover_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("eat", 4),
    ("walk_armless", 4), ("lift", 2), ("lift", 7), ("toss", 4),
])
print(f"[DONE] pot_mover {atlas.size} -> {OUT}")
