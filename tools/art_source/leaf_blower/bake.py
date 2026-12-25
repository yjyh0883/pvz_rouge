#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for leaf_blower (220x180)."""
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
SPEED = 19.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":                ((56, 59), (0.60, 0.90)),
    "torso":               ((48, 54), (0.50, 0.88)),
    "near_arm":            ((42, 54), (0.66, 0.14)),
    "near_arm_stump":      ((42, 54), (0.66, 0.14)),
    "far_arm":             ((48, 54), (0.80, 0.14)),
    "hips":                ((54, 48), (0.50, 0.22)),
    "near_leg_boot":       ((34, 65), (0.62, 0.05)),
    "far_leg_boot":        ((32, 65), (0.62, 0.05)),
    "blower_pack":         ((56, 63), (0.28, 0.52)),
    "blower_pack_charred": ((56, 63), (0.28, 0.52)),
    "blower_nozzle":       ((68, 40), (0.58, 0.44)),
    "wind_blast":          ((54, 42), (0.94, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=172, center_x=98.0, jaw_start_y=176.0, span_y=72.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, alt: bool, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 152.0
    head_k = "head"
    wind_sc = (0.0, 0.0)
    nozzle_ang = 0.0
    pack_k = "blower_pack_charred" if alt else "blower_pack"
    head_dx = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 118.0 - 1.5 * abs(sw)
        pitch = 4.0 + 2.0 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=6.8)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=6.8)
        arm_n = 6.0 - 11.0 * sw
        arm_f = -8.0 + 5.0 * sw
        pack_ang = -4.0 + 3.0 * sw_lag
        nozzle_ang = 2.0 + 3.0 * sw_lag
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
        arm_n = -10.0 - 16.0 * strike
        arm_f = -10.0 - 10.0 * strike
        pack_ang = -6.0 + 4.0 * strike
        nozzle_ang = -6.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # detonate (8f)
        lean = [0, 4, 7, 10, 8, 4, 2, 0][i]
        pt = [0, -8, -12, -10, -5, 4, 2, 0][i]
        w_a = [0.0, 0.22, 0.65, 0.96, 1.05, 0.80, 0.40, 0.0][i]
        x, y = cx + lean, 118.0 + (2.0 if i in (3, 4) else 0.0)
        pitch = 4.0 + pt
        head_pitch = pitch + (3.0 if i in (2, 3, 4) else 0.0)
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = 12.0 + 18.0 * w_a
        arm_f = -12.0 - 20.0 * w_a
        pack_ang = -4.0 - 14.0 * w_a
        nozzle_ang = -10.0 * w_a
        if i >= 4:
            pack_k = "blower_pack_charred"
        if w_a > 0.0:
            wind_sc = (w_a, w_a * (0.90 + 0.12 * math.sin(i * 2.0)))

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 6.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.26))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.26))
    pack_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.82, 0.46))

    rc.paint_part(c, sprites, SPEC, S, pack_k, (pack_anc[0] + 6.0, pack_anc[1] - 4.0), pack_ang)
    grip = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, (0.20, 0.72))
    if not alt:
        rc.paint_part(c, sprites, SPEC, S, "blower_nozzle", (grip[0] + 8.0, grip[1] - 2.0), nozzle_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
    else:
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    if wind_sc[0] > 0.0:
        n_pt = rc.point_world(SPEC, "blower_nozzle", (grip[0] + 8.0, grip[1] - 2.0), nozzle_ang, (0.04, 0.44))
        rc.paint_part(c, sprites, SPEC, S, "wind_blast", (n_pt[0] + 2.0, n_pt[1]), -4.0, wind_sc, alpha=0.92)
    return c.resize((W, H), rc.L)


ROWS = [
    ("walk", 16, 12.0, True, False, False),
    ("eat", 12, 10.0, True, False, False),
    ("walk_alt", 16, 12.0, True, True, False),
    ("eat_alt", 12, 10.0, True, True, False),
    ("walk_armless", 16, 12.0, True, False, True),
    ("eat_armless", 12, 10.0, True, False, True),
    ("walk_alt_armless", 16, 12.0, True, True, True),
    ("eat_alt_armless", 12, 10.0, True, True, True),
    ("detonate", 8, 14.0, False, False, False),
    ("detonate_armless", 8, 14.0, False, False, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, alt, armless) in enumerate(ROWS):
    mode = "detonate" if name.startswith("detonate") else ("walk" if name.startswith("walk") else "eat")
    frames = [assemble(i, mode, alt, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:18s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "leaf_blower", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "leaf_blower_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "leaf_blower_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("walk_alt", 4),
    ("eat", 4), ("walk_armless", 4), ("detonate", 4), ("detonate_armless", 4),
])
print(f"[DONE] leaf_blower {atlas.size} -> {OUT}")
