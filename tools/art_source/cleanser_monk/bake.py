#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for cleanser_monk (220x180, 18 rows)."""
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
SPEED = 16.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((54, 52), (0.58, 0.90)),
    "torso":          ((52, 58), (0.50, 0.88)),
    "near_arm":       ((46, 38), (0.82, 0.16)),
    "near_arm_stump": ((46, 52), (0.72, 0.14)),
    "far_arm":        ((46, 52), (0.78, 0.16)),
    "hips":           ((60, 56), (0.50, 0.18)),
    "near_leg_boot":  ((36, 54), (0.56, 0.05)),
    "far_leg_boot":   ((34, 54), (0.56, 0.05)),
    "censer_intact":  ((40, 56), (0.50, 0.44)),
    "censer_dmg1":    ((40, 56), (0.50, 0.44)),
    "censer_dmg2":    ((40, 56), (0.50, 0.44)),
    "bell":           ((26, 38), (0.64, 0.16)),
    "cleanse_wave":   ((68, 66), (0.50, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=156, center_x=96.0, jaw_start_y=158.0, span_y=64.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, stage: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 132.0
    head_k = "head"
    head_dx = 0.0
    censer_ang = 0.0
    bell_ang = -8.0
    wave_sc = 0.0
    wave_a = 0.0
    cen_k = {"": "censer_intact", "dmg1": "censer_dmg1", "dmg2": "censer_dmg2", "alt": ""}[stage]
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 124.0 - 1.4 * abs(sw)
        pitch = 6.0 + 1.8 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=6.2)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=6.2)
        arm_n = 4.0 - 8.0 * sw
        arm_f = -4.0 + 8.0 * sw
        censer_ang = 6.0 * sw_lag
        bell_ang = -10.0 + 8.0 * sw_lag
    elif mode == "eat":
        dx_a = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx + dx, 124.0 + dy
        pitch = 6.0 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = -10.0 - 14.0 * strike
        arm_f = -10.0 - 10.0 * strike
        censer_ang = -10.0 * strike
        bell_ang = -18.0 - 10.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # cleanse (10f)
        sw = [0, -3, -5, 4, 8, 6, 3, 1, 0, 0][i]
        w_p = [0.0, 0.0, 0.30, 0.72, 1.0, 1.18, 1.05, 0.70, 0.30, 0.0][i]
        x, y = cx + sw * 0.6, 124.0 + (2.0 if 3 <= i <= 5 else 0.0)
        pitch = 6.0 + sw
        head_pitch = pitch * 0.65
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = 10.0 - 22.0 * min(1.0, w_p)
        arm_f = -12.0 - 20.0 * min(1.0, w_p)
        censer_ang = -14.0 * math.sin(i * 1.1)
        bell_ang = -24.0 * math.sin(i * 1.4)
        wave_sc = 0.62 + 0.56 * w_p
        wave_a = min(0.92, w_p * 0.95)

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 5.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.28))

    if wave_a > 0.05:
        rc.paint_part(c, sprites, SPEC, S, "cleanse_wave", (x - 4.0, y - 16.0), 0.0, (wave_sc, wave_sc), alpha=wave_a * 0.85)
    grip_f = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, (0.14, 0.72))
    if armless and cen_k != "":
        # Keep censer held in far_arm when near arm is dropped so it never floats
        rc.paint_part(c, sprites, SPEC, S, cen_k, (grip_f[0] - 2.0, grip_f[1] + 6.0), censer_ang)
    else:
        rc.paint_part(c, sprites, SPEC, S, "bell", (grip_f[0] + 2.0, grip_f[1] + 2.0), bell_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, 12.0)
    else:
        grip_n = rc.point_world(SPEC, "near_arm", near_arm_anc, arm_n, (0.14, 0.44))
        if cen_k != "":
            rc.paint_part(c, sprites, SPEC, S, cen_k, (grip_n[0], grip_n[1] + 8.0), censer_ang)
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    return c.resize((W, H), rc.L)


ROWS: list[tuple[str, int, float, bool, str, str, bool]] = []
for st in ("", "dmg1", "dmg2", "alt"):
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        ROWS.append((f"walk{sfx}{asfx}", 16, 12.0, True, "walk", st, arm))
for st in ("", "dmg1", "dmg2", "alt"):
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        ROWS.append((f"eat{sfx}{asfx}", 12, 10.0, True, "eat", st, arm))
ROWS.append(("cleanse", 10, 12.0, False, "cleanse", "", False))
ROWS.append(("cleanse_armless", 10, 12.0, False, "cleanse", "", True))

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, mode, st, armless) in enumerate(ROWS):
    frames = [assemble(i, mode, st, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas.alpha_composite(fr, (i * W, r * H))
    print(f"[ROW] {name:22s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    row_frames.append((name, frames))

assert atlas.width <= 4096 and atlas.height <= 4096
atlas.save(OUT / "sheet.png", optimize=True)
meta = {"zombie_id": "cleanser_monk", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "cleanser_monk_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "cleanser_monk_arm.png", optimize=True)
for suf, pk in [("dmg1", "censer_dmg1"), ("dmg2", "censer_dmg2"), ("broken", "censer_broken")]:
    rc.padded_icon(Image.open(PDIR / f"{pk}.png").convert("RGBA"), (56, 56)).save(OUT / f"cleanser_monk_{suf}.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk_dmg1", 4), ("walk_dmg2", 8), ("walk_alt", 12),
    ("eat", 4), ("walk_armless", 4), ("cleanse", 5), ("cleanse_armless", 5),
])
print(f"[DONE] cleanser_monk {atlas.size} -> {OUT}")
