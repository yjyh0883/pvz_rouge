#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for whirlpool_diver (220x180, 10 rows)."""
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
W, H = 220, 180
BASE = 176
SPEED = 22.0
WATERLINE_Y = 160

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((54, 58), (0.56, 0.90)),
    "torso":          ((48, 56), (0.50, 0.88)),
    "near_arm":       ((32, 62), (0.34, 0.12)),
    "near_arm_stump": ((32, 62), (0.34, 0.12)),
    "far_arm":        ((48, 46), (0.84, 0.16)),
    "hips":           ((50, 44), (0.50, 0.22)),
    "near_leg_boot":  ((44, 65), (0.70, 0.05)),
    "far_leg_boot":   ((44, 65), (0.70, 0.05)),
    "swim_ring_back":  ((74, 42), (0.50, 0.50)),
    "swim_ring_front": ((74, 42), (0.50, 0.50)),
    "scuba_tank":     ((36, 58), (0.50, 0.50)),
    "water_splash":   ((78, 52), (0.50, 0.88)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=170, center_x=96.0, jaw_start_y=172.0, span_y=64.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def clip_below(img: Image.Image, y_cut: int) -> Image.Image:
    out = img.copy()
    a = out.getchannel("A")
    px = a.load()
    w, h = out.size
    for y in range(max(0, y_cut), h):
        for x in range(w):
            px[x, y] = 0
    out.putalpha(a)
    return out


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 114.0
    head_k = "head"
    head_dx = 0.0
    sink_y = 0.0
    ring_ang = -4.0
    splash_sc = 0.0
    splash_a = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 118.0 - 1.5 * abs(sw)
        pitch = 4.0 + 2.0 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=7.0)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=7.0)
        arm_n = 8.0 - 12.0 * sw
        arm_f = -8.0 + 10.0 * sw
        ring_ang = -4.0 + 4.0 * sw_lag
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
        arm_n = -14.0 - 18.0 * strike
        arm_f = -14.0 - 12.0 * strike
        ring_ang = -6.0 + 4.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    elif mode == "dive_enter":  # 8f
        t = i / 7.0
        sink_y = 74.0 * (t ** 1.35)
        x, y = cx, 118.0 + sink_y
        pitch = 6.0 + 14.0 * t
        head_pitch = 4.0 + 10.0 * t
        f_foot = (cx + 10.0, BASE + sink_y * 0.4)
        r_foot = (cx - 12.0, BASE + sink_y * 0.4)
        arm_n = -10.0 - 24.0 * t
        arm_f = -12.0 - 20.0 * t
        splash_sc = 0.55 + 0.65 * math.sin(t * math.pi)
        splash_a = 0.92 * min(1.0, t * 2.2)
    elif mode == "dive_loop":  # 12f submerged bobbing snorkel/goggles + water splash
        u = i / 12.0
        bob = math.sin(math.tau * u)
        sink_y = 92.0 + 4.5 * bob
        x, y = cx, 118.0 + sink_y
        pitch = 4.0 + 3.0 * bob
        head_pitch = 2.0 + 3.0 * bob
        f_foot = (cx + 10.0, BASE + sink_y * 0.4)
        r_foot = (cx - 12.0, BASE + sink_y * 0.4)
        arm_n = 0.0
        arm_f = 0.0
        splash_sc = 0.86 + 0.14 * abs(bob)
        splash_a = 0.92
    else:  # dive_exit (8f)
        t = i / 7.0
        sink_y = 74.0 * ((1.0 - t) ** 1.35)
        x, y = cx, 118.0 + sink_y
        pitch = 16.0 * (1.0 - t) + 4.0 * t
        head_pitch = 10.0 * (1.0 - t)
        f_foot = (cx + 10.0, BASE + sink_y * 0.4)
        r_foot = (cx - 12.0, BASE + sink_y * 0.4)
        arm_n = -28.0 * (1.0 - t) + 6.0 * t
        arm_f = -24.0 * (1.0 - t) - 6.0 * t
        splash_sc = 0.55 + 0.72 * math.sin((1.0 - t) * math.pi)
        splash_a = 0.95 * (1.0 - t * 0.5)

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.28))
    tank_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.86, 0.46))

    # Build character layer so dive states clip cleanly at waterline
    ch = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    # Back half of swim ring behind waist/hips/torso, front half in front of waist/hips/torso
    rc.paint_part(ch, sprites, SPEC, S, "scuba_tank", (tank_anc[0] + 6.0, tank_anc[1] - 4.0), pitch * 0.65 - 12.0)
    if mode not in ("dive_loop",):
        rc.paint_part(ch, sprites, SPEC, S, "swim_ring_back", (x + 2.0, y + 2.0), ring_ang)
    rc.paint_part(ch, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(ch, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot, sole_u=0.58)
    rc.footlock(ch, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot, sole_u=0.58)
    rc.paint_part(ch, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(ch, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    if mode not in ("dive_loop",):
        rc.paint_part(ch, sprites, SPEC, S, "swim_ring_front", (x + 2.0, y + 2.0), ring_ang)
    rc.paint_part(ch, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if mode != "dive_loop":
        if armless:
            rc.paint_part(ch, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
        else:
            rc.paint_part(ch, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)

    if mode in ("dive_enter", "dive_loop", "dive_exit"):
        ch = clip_below(ch, (WATERLINE_Y + 4) * S)
    c.alpha_composite(ch)
    if splash_a > 0.05:
        rc.paint_part(c, sprites, SPEC, S, "water_splash", (cx + 2.0, (WATERLINE_Y + 12)), 0.0, (splash_sc, splash_sc * 0.72), alpha=splash_a)
    return c.resize((W, H), rc.L)


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
    ("dive_enter", 8, 12.0, False, False),
    ("dive_enter_armless", 8, 12.0, False, True),
    ("dive_loop", 12, 10.0, True, False),
    ("dive_loop_armless", 12, 10.0, True, True),
    ("dive_exit", 8, 12.0, False, False),
    ("dive_exit_armless", 8, 12.0, False, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "dive_enter" if name.startswith("dive_enter") else ("dive_loop" if name.startswith("dive_loop") else ("dive_exit" if name.startswith("dive_exit") else ("walk" if name.startswith("walk") else "eat")))
    frames = [assemble(i, mode, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        if mode in ("walk", "eat"):
            assert abs(bb[3] - BASE) <= 2, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:20s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "whirlpool_diver", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "whirlpool_diver_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "whirlpool_diver_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("eat", 4),
    ("walk_armless", 4), ("dive_enter", 4), ("dive_loop", 3), ("dive_exit", 3),
])
print(f"[DONE] whirlpool_diver {atlas.size} -> {OUT}")
