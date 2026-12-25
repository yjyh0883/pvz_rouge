#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for fog_sprayer (240x180)."""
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
SPEED = 17.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((56, 58), (0.58, 0.90)),
    "torso":          ((50, 56), (0.50, 0.88)),
    "near_arm":       ((42, 52), (0.72, 0.14)),
    "near_arm_stump": ((42, 52), (0.72, 0.14)),
    "far_arm":        ((44, 46), (0.76, 0.16)),
    "hips":           ((56, 48), (0.50, 0.22)),
    "near_leg_boot":  ((40, 64), (0.62, 0.05)),
    "far_leg_boot":   ((40, 64), (0.62, 0.05)),
    "fog_cart_body":  ((82, 66), (0.90, 0.24)),
    "cart_wheel":     ((26, 26), (0.50, 0.50)),
    "mist_puff":      ((40, 36), (0.90, 0.82)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
# Keep visor/eyes crisp; only subtly bob chin filter area on bite
JAWS = (-3, -5, 2, 7, 10, -5, -7, -4, 2, 8, -5, -3)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=182, center_x=96.0, jaw_start_y=184.0, span_y=64.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 186.0
    head_k = "head"
    head_dx = 0.0
    wheel_ang = 0.0
    mist_sc = 0.0
    mist_off = (0.0, 0.0)
    mist_alpha = 0.0
    cart_dx = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 119.0 - 1.4 * abs(sw)
        pitch = 6.0 + 1.8 * sw
        head_pitch = pitch + 1.2 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=6.5)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=6.5)
        arm_n = -18.0 + 2.0 * sw
        arm_f = -24.0 - 2.0 * sw
        cart_dx = 0.5 * sw
        # Wheel rotates proportionally with distance traveled per cycle
        dist_px = SPEED * (16.0 / 12.0) / 0.78
        wheel_ang = -math.degrees(dist_px / 13.0) * u
        mp = (u * 2.0) % 1.0
        mist_sc = 0.42 + 0.68 * mp
        mist_off = (-18.0 * mp, -14.0 * mp)
        mist_alpha = math.sin(mp * math.pi) ** 0.75 * 0.90
    else:  # eat
        dx_a = [0, 2, 0, -4, -8, -10, -8, -4, -5, -7, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -3, 3, 7, 10, 8, 5, 6, 8, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 10.0)
        x, y = cx + dx, 119.0 + dy
        pitch = 6.0 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = -26.0 - 10.0 * strike
        arm_f = -26.0 - 8.0 * strike
        cart_dx = -1.5 * strike
        mp = (i / 12.0)
        mist_sc = 0.50 + 0.45 * mp
        mist_off = (-10.0 * mp, -8.0 * mp)
        mist_alpha = 0.65 * (1.0 - 0.5 * mp)
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 8.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.28))

    # Cart anchored on ground BASE=176 so wheels sit flat on lawn
    cart_anc = (144.0 + cart_dx, 120.0)
    wheel_f_anc = (cart_anc[0] - 53.0, BASE - 13.0)
    wheel_r_anc = (cart_anc[0] - 18.0, BASE - 13.0)

    # Z: far_arm -> far_leg -> near_leg -> hips -> torso -> head -> cart -> wheels -> mist -> near_arm/stump
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    rc.paint_part(c, sprites, SPEC, S, "fog_cart_body", cart_anc, 0.0)
    rc.paint_part(c, sprites, SPEC, S, "cart_wheel", wheel_f_anc, wheel_ang)
    rc.paint_part(c, sprites, SPEC, S, "cart_wheel", wheel_r_anc, wheel_ang)
    if mist_alpha > 0.05:
        noz = rc.point_world(SPEC, "fog_cart_body", cart_anc, 0.0, (0.04, 0.72))
        rc.paint_part(c, sprites, SPEC, S, "mist_puff", (noz[0] - 4.0 + mist_off[0], noz[1] - 4.0 + mist_off[1]), -18.0, (mist_sc, mist_sc), alpha=mist_alpha)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 10.0)
    else:
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), rc.L)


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
meta = {"zombie_id": "fog_sprayer", "cell_w": W, "cell_h": H, "pos": [-8.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "fog_sprayer_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "fog_sprayer_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("walk", 12),
    ("eat", 4), ("walk_armless", 4), ("eat_armless", 4),
])
print(f"[DONE] fog_sprayer {atlas.size} -> {OUT}")
