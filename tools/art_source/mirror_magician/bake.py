#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for mirror_magician (220x180, 18 rows)."""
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
SPEED = 17.0

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":           ((50, 62), (0.56, 0.92)),
    "torso":          ((50, 60), (0.50, 0.88)),
    "near_arm":       ((44, 42), (0.76, 0.14)),
    "near_arm_stump": ((44, 42), (0.76, 0.14)),
    "far_arm":        ((46, 44), (0.82, 0.16)),
    "hips":           ((54, 46), (0.50, 0.22)),
    "near_leg_boot":  ((34, 65), (0.62, 0.05)),
    "far_leg_boot":   ((32, 65), (0.62, 0.05)),
    "mirror_intact":  ((36, 68), (0.64, 0.72)),
    "mirror_dmg1":    ((36, 68), (0.64, 0.72)),
    "mirror_dmg2":    ((36, 68), (0.64, 0.72)),
    "wand":           ((24, 48), (0.24, 0.86)),
    "reflect_flash":  ((44, 58), (0.50, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=210, center_x=96.0, jaw_start_y=212.0, span_y=66.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, stage: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 132.0
    head_k = "head"
    head_dx = 0.0
    flash_sc = 0.0
    mir_ang = -8.0
    wand_ang = 18.0
    mir_k = {"": "mirror_intact", "dmg1": "mirror_dmg1", "dmg2": "mirror_dmg2", "alt": ""}[stage]
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, 118.0 - 1.5 * abs(sw)
        pitch = 4.0 + 1.8 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=6.6)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=6.6)
        arm_n = 6.0 - 10.0 * sw
        arm_f = -4.0 + 6.0 * sw
        mir_ang = -10.0 + 5.0 * sw_lag
        wand_ang = 16.0 + 10.0 * sw_lag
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
        arm_n = -10.0 - 14.0 * strike
        arm_f = -8.0 - 10.0 * strike
        mir_ang = -12.0 - 8.0 * strike
        wand_ang = -42.0 - 12.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # reflect (8f)
        lean = [0, 4, -5, -9, -8, -5, -2, 0][i]
        pt = [0, -6, 6, 10, 9, 5, 2, 0][i]
        fl_a = [0.0, 0.0, 0.45, 1.05, 1.18, 0.72, 0.25, 0.0][i]
        x, y = cx + lean, 118.0 + (1.5 if i in (3, 4) else 0.0)
        pitch = 4.0 + pt
        head_pitch = pitch * 0.7
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = 8.0 + 10.0 * fl_a
        arm_f = -6.0 - 18.0 * fl_a
        mir_ang = -10.0 - 10.0 * fl_a
        wand_ang = 24.0 + 14.0 * fl_a
        flash_sc = fl_a

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 38.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.76, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.24, 0.28))

    grip_f = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, (0.14, 0.68))
    if mir_k != "":
        rc.paint_part(c, sprites, SPEC, S, mir_k, (grip_f[0], grip_f[1] + 2.0), mir_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
    else:
        grip_n = rc.point_world(SPEC, "near_arm", near_arm_anc, arm_n, (0.18, 0.62))
        rc.paint_part(c, sprites, SPEC, S, "wand", grip_n, wand_ang)
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    if flash_sc > 0.0 and mir_k != "":
        m_pt = rc.point_world(SPEC, mir_k, (grip_f[0], grip_f[1] + 2.0), mir_ang, (0.38, 0.36))
        rc.paint_part(c, sprites, SPEC, S, "reflect_flash", (m_pt[0] - 4.0, m_pt[1]), 0.0, (flash_sc, flash_sc))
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
ROWS.append(("reflect", 8, 14.0, False, "reflect", "", False))
ROWS.append(("reflect_armless", 8, 14.0, False, "reflect", "", True))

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
meta = {"zombie_id": "mirror_magician", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "mirror_magician_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "mirror_magician_arm.png", optimize=True)
for suf, pk in [("dmg1", "mirror_dmg1"), ("dmg2", "mirror_dmg2"), ("broken", "mirror_broken")]:
    rc.padded_icon(Image.open(PDIR / f"{pk}.png").convert("RGBA"), (56, 56)).save(OUT / f"mirror_magician_{suf}.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk_dmg1", 4), ("walk_dmg2", 8), ("walk_alt", 12),
    ("eat", 4), ("walk_armless", 4), ("reflect", 4), ("reflect_armless", 4),
])
print(f"[DONE] mirror_magician {atlas.size} -> {OUT}")
