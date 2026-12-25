#!/usr/bin/env python3
"""Bake dual-sheet Method 4C spritesheets for frontyard_bucket_breaker (Heavy Security-Door Boss, 240x200)."""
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
W, H = 240, 200
BASE = 194
SPEED = 21.0
SCALE_X = 0.76

# Aspect-preserving Boss rig dimensions & measured attachment pivots
SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head_bare":      ((48, 52),  (0.50, 0.86)),
    "head_drop":      ((48, 52),  (0.50, 0.50)),
    "helmet_intact":  ((60, 64),  (0.41, 0.72)),
    "helmet_dmg1":    ((60, 64),  (0.41, 0.72)),
    "helmet_dmg2":    ((60, 66),  (0.42, 0.68)),
    "torso":          ((72, 76),  (0.50, 0.82)),
    "pauldron_near":  ((52, 48),  (0.36, 0.48)),
    "near_arm":       ((34, 68),  (0.38, 0.14)),
    "near_arm_stump": ((34, 57),  (0.50, 0.16)),
    "far_arm":        ((50, 64),  (0.76, 0.14)),
    "hips":           ((64, 56),  (0.50, 0.24)),
    "near_leg_boot":  ((38, 70),  (0.56, 0.06)),
    "far_leg_boot":   ((46, 67),  (0.64, 0.06)),
    "breach_door":    ((74, 98),  (0.86, 0.54)),
    "riot_baton":     ((70, 16),  (0.74, 0.50)),
    "slam_shock":     ((88, 70),  (0.50, 0.86)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC if k != "head_drop"}
parts["head_drop"] = parts["head_bare"]
JAWS = (-4, -7, 3, 11, 15, -7, -10, -6, 3, 11, -7, -4)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(
        parts["head_bare"], op, freeze_y=134, center_x=86.0, jaw_start_y=138.0, span_y=58.0
    )
    SPEC[f"head_bite_{i:02d}"] = SPEC["head_bare"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def _draw_boss_body(
    c: Image.Image,
    x: float,
    y: float,
    pitch: float,
    head_pitch: float,
    head_k: str,
    head_dx: float,
    helm_k: str,
    arm_f: float,
    arm_n: float,
    door_ang: float,
    f_foot: tuple[float, float],
    r_foot: tuple[float, float],
    armless: bool,
    with_door: bool = True,
    with_head: bool = True,
    baton_ang: float = 22.0,
) -> None:
    torso_rot = pitch * 0.65
    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, torso_rot, (0.20, 0.24))
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, torso_rot, (0.80, 0.26))
    raw_head_anc = rc.point_world(SPEC, "torso", torso_anc, torso_rot, (0.48, 0.14))
    head_anc = (raw_head_anc[0] + head_dx, raw_head_anc[1] + 2.0)
    grip_f = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, (0.24, 0.84))

    # Strict Z-order: far_arm -> breach_door -> far_leg -> near_leg -> hips -> torso -> near_arm/stump -> pauldron_near -> head -> helmet
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    if with_door:
        rc.paint_part(c, sprites, SPEC, S, "breach_door", grip_f, door_ang)
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 13.0, y + 12.0), r_foot, sole_u=0.33)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 12.0, y + 12.0), f_foot, sole_u=0.37)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, torso_rot)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.28 + 8.0)
    else:
        # Two-layer grip: draw riot_baton right behind near_arm through center/upper fist (虎口), pointing down-left ~22-25°
        grip_n = rc.point_world(SPEC, "near_arm", near_arm_anc, arm_n, (0.46, 0.82))
        rc.paint_part(c, sprites, SPEC, S, "riot_baton", grip_n, baton_ang)
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    pauldron_anc = (near_arm_anc[0] - 4.0, near_arm_anc[1] - 3.0)
    rc.paint_part(c, sprites, SPEC, S, "pauldron_near", pauldron_anc, torso_rot + arm_n * 0.18)
    if with_head:
        rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
        if helm_k != "":
            helm_anc = rc.point_world(SPEC, head_k, head_anc, head_pitch, (0.44, 0.45))
            rc.paint_part(c, sprites, SPEC, S, helm_k, helm_anc, head_pitch - 3.0)


def assemble(i: int, mode: str, stage: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 154.0
    y_base = 132.0
    head_k = "head_bare"
    head_dx = 0.0
    helm_k = {"": "helmet_intact", "dmg1": "helmet_dmg1", "dmg2": "helmet_dmg2", "alt": ""}[stage]
    shock_a = 0.0
    shock_sc = 1.0
    door_ang = 5.0
    arm_n = 6.0
    arm_f = -4.0
    baton_ang = 22.0

    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.8 * sw, y_base - 1.5 * abs(sw)
        pitch = 3.5 + 1.8 * sw
        head_pitch = pitch + 1.3 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 11.0, BASE, SPEED, scale_x=SCALE_X, lift=6.0)
        r_foot = rc.step_pos(u, 0.5, cx - 13.0, BASE, SPEED, scale_x=SCALE_X, lift=6.0)
        arm_n = 6.0 - 11.0 * sw
        arm_f = -14.0 + 5.5 * sw
        door_ang = 4.0 + 3.5 * sw_lag
        baton_ang = arm_n * 0.55 + 19.0 + 3.0 * sw_lag
    elif mode == "eat":
        dx_a = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx + dx, y_base + dy
        pitch = 3.5 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 11.0, BASE)
        r_foot = (cx - 13.0, BASE)
        arm_n = 5.0 - 13.0 * strike
        arm_f = -16.0 - 6.0 * strike
        door_ang = -8.0 + 6.0 * strike
        baton_ang = arm_n * 0.55 + 16.0 - 6.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    elif mode == "slam":  # 10f: hoist heavy security door -> slam bottom bumper down with shockwave
        ang_d = [4, -8, -16, -24, -28, 2, 10, 12, 8, 5][i]
        arm_fa = [-14, -22, -32, -40, -46, -16, -8, -6, -8, -12][i]
        arm_na = [6, -8, -18, -26, -30, 0, 16, 18, 12, 6][i]
        pt = [3, -4, -8, -11, -12, 8, 15, 14, 9, 4][i]
        lean = [0, 3, 5, 7, 8, -3, -9, -8, -5, -1][i]
        dy = 1.0 if i in (6, 7) else (-2.0 if i in (3, 4) else 0.0)
        x, y = cx + lean, y_base + dy
        pitch = pt
        head_pitch = pitch * 0.72
        f_foot = (cx + 12.0, BASE)
        r_foot = (cx - 13.0, BASE)
        arm_n, arm_f, door_ang = arm_na, arm_fa, ang_d
        baton_ang = arm_n * 0.60 + [20, 16, 12, 8, 6, 16, 20, 22, 20, 20][i]
        if 6 <= i <= 9:
            shock_a = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.88, 0.56, 0.22][i]
            shock_sc = 0.72 + 0.34 * ((i - 6) / 3.0)
    elif mode == "recover":  # 8f: exhausted stagger leaning forward holding security door low
        bob = [0, 2, 3, 2, 1.5, 1, 0, 0][i]
        pt = [14, 15, 14, 11, 8, 6, 5, 4][i]
        x, y = cx - 2.0 + i * 0.35, y_base + bob
        pitch = pt
        head_pitch = pt * 0.82
        f_foot = (cx + 12.0, BASE)
        r_foot = (cx - 13.0, BASE)
        arm_n = 14.0 - i * 1.1
        arm_f = -4.0 - i * 1.4
        door_ang = 10.0 - i * 1.0
        baton_ang = arm_n * 0.55 + 22.0
    else:  # die (12f @ 10fps): Beat 1 head pops off & bounces forward-left -> Beat 2 headless body topples forward
        c_tmp = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
        if i < 4:
            # Beat 1: Headless stagger upright while head flies off
            tilt_deg = [0.0, 0.0, 2.0, 8.0][i]
            b_pitch = [-3.0, 3.0, 7.0, 12.0][i]
            tx = cx + [6.0, 5.0, 4.0, 3.0][i]
            ty = y_base + [1.0, 2.0, 2.0, 2.0][i]
            arm_fa = [-12.0, -4.0, 6.0, 14.0][i]
            shift_x_px = 0.0
        else:
            # Beat 2: Weighty forward topple with subtle heavy-armor ground rebound
            k = i - 4
            tilt_deg = [18.0, 34.0, 54.0, 72.0, 84.0, 88.0, 84.5, 86.0][k]
            b_pitch = 10.0 - k * 0.8
            tx = cx + 3.0
            ty = y_base + 2.0
            arm_fa = 14.0 + k * 2.0
            shift_x_px = [2.0, 5.0, 10.0, 16.0, 22.0, 26.0, 27.0, 28.0][k]

        _draw_boss_body(
            c_tmp,
            x=tx,
            y=ty,
            pitch=b_pitch,
            head_pitch=0.0,
            head_k="head_bare",
            head_dx=0.0,
            helm_k="",
            arm_f=arm_fa,
            arm_n=10.0,
            door_ang=0.0,
            f_foot=(tx + 11.0, BASE),
            r_foot=(tx - 13.0, BASE),
            armless=True,
            with_door=False,
            with_head=False,
        )
        piv = ((tx + 8.0) * S, (BASE - 10.0) * S)
        pad_s = 36 * S
        tall = Image.new("RGBA", (W * S, H * S + pad_s * 2), (0, 0, 0, 0))
        tall.alpha_composite(c_tmp, (0, pad_s))
        rot = tall.rotate(tilt_deg, resample=rc.B, center=(piv[0], piv[1] + pad_s))
        shift_x = int(round(shift_x_px * S))
        rbb = rot.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        target_bot = (BASE - 1) * S
        place_y = (target_bot - rbb[3]) if rbb is not None else -pad_s
        c.alpha_composite(rot, (shift_x, place_y))

        # Ground-impact dust puff behind crashing torso on f9..f11
        if i >= 9:
            d_alpha = [0.58, 0.38, 0.16][i - 9]
            d_scale = [0.44, 0.50, 0.54][i - 9]
            rc.paint_part(
                c, sprites, SPEC, S, "slam_shock",
                (cx - 32.0, BASE - 5.0), 0.0, (d_scale, d_scale * 0.74), alpha=d_alpha
            )

        # Severed head pops off neck, arcs forward-left, bounces once, rolls to rest in front of corpse
        hx = [148.0, 126.0, 98.0, 72.0, 56.0, 44.0, 38.0, 34.0, 32.0, 31.0, 30.0, 30.0][i]
        hy = [58.0,  58.0,  94.0, 164.0, 142.0, 166.0, 170.0, 171.0, 171.0, 171.0, 171.0, 171.0][i]
        h_rot = [16.0, 54.0, 104.0, 156.0, 204.0, 240.0, 254.0, 262.0, 266.0, 268.0, 268.0, 268.0][i]
        rc.paint_part(c, sprites, SPEC, S, "head_drop", (hx, hy), h_rot)
        return c.resize((W, H), rc.L)

    _draw_boss_body(
        c, x, y, pitch, head_pitch, head_k, head_dx, helm_k,
        arm_f, arm_n, door_ang, f_foot, r_foot, armless, with_door=True, baton_ang=baton_ang,
    )
    if shock_a > 0.05:
        rc.paint_part(
            c, sprites, SPEC, S, "slam_shock",
            (cx - 66.0, BASE - 6.0), 0.0, (shock_sc, shock_sc * 0.72), alpha=shock_a
        )
    return c.resize((W, H), rc.L)


VARIANTS = ("", "dmg1", "dmg2", "alt")
SHEET_ROWS: list[tuple[str, int, float, bool, str, str, bool]] = []
for st in VARIANTS:
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        SHEET_ROWS.append((f"walk{sfx}{asfx}", 16, 12.0, True, "walk", st, arm))
for st in VARIANTS:
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        SHEET_ROWS.append((f"eat{sfx}{asfx}", 12, 10.0, True, "eat", st, arm))

ACTION_ROWS: list[tuple[str, int, float, bool, str, str, bool]] = []
for st in VARIANTS:
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        ACTION_ROWS.append((f"slam{sfx}{asfx}", 10, 10.0, False, "slam", st, arm))
for st in VARIANTS:
    sfx = f"_{st}" if st else ""
    for arm in (False, True):
        asfx = "_armless" if arm else ""
        ACTION_ROWS.append((f"recover{sfx}{asfx}", 8, 10.0, False, "recover", st, arm))
ACTION_ROWS.append(("die", 12, 10.0, False, "die", "alt", True))

atlas_main = Image.new("RGBA", (16 * W, len(SHEET_ROWS) * H), (0, 0, 0, 0))
atlas_act = Image.new("RGBA", (12 * W, len(ACTION_ROWS) * H), (0, 0, 0, 0))
anims_meta = []
preview_rows: list[tuple[str, list[Image.Image]]] = []

for r, (name, count, fps, loop, mode, st, armless) in enumerate(SHEET_ROWS):
    frames = [assemble(i, mode, st, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas_main.alpha_composite(fr, (i * W, r * H))
    print(f"[MAIN] {name:24s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop})
    if name in ("walk", "walk_dmg1", "walk_dmg2", "walk_alt", "walk_armless", "eat"):
        preview_rows.append((name, frames))

for r, (name, count, fps, loop, mode, st, armless) in enumerate(ACTION_ROWS):
    frames = [assemble(i, mode, st, armless) for i in range(count)]
    tops, bots, lefts, rights = [], [], [], []
    for i, fr in enumerate(frames):
        bb = fr.getchannel("A").point(lambda a: 255 if a > 56 else 0).getbbox()
        assert bb is not None, f"Empty {name}[{i}]"
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < W and bb[3] < H, f"Clipped {name}[{i}] bb={bb}"
        if mode != "die":
            assert abs(bb[3] - BASE) <= 1, f"Foot drift {name}[{i}] bot={bb[3]}"
        tops.append(bb[1]); bots.append(bb[3]); lefts.append(bb[0]); rights.append(bb[2])
        atlas_act.alpha_composite(fr, (i * W, r * H))
    print(f"[ACT ] {name:24s} {count:2d}f@{fps:4.1f}  x={min(lefts)}..{max(rights)}  top={min(tops)}..{max(tops)}  bot={min(bots)}..{max(bots)}")
    anims_meta.append({"name": name, "row": r, "count": count, "fps": fps, "loop": loop, "sheet": "action_sheet.png", "cell_w": W, "cell_h": H})
    if name in ("slam", "slam_dmg2", "recover", "die"):
        preview_rows.append((name, frames))

assert atlas_main.width <= 4096 and atlas_main.height <= 4096
assert atlas_act.width <= 4096 and atlas_act.height <= 4096
atlas_main.save(OUT / "sheet.png", optimize=True)
atlas_act.save(OUT / "action_sheet.png", optimize=True)
meta = {"zombie_id": "frontyard_bucket_breaker", "cell_w": W, "cell_h": H, "pos": [-4.0, -34.0], "scale": [0.76, 0.76], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head_bare"], (56, 56)).save(OUT / "frontyard_bucket_breaker_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "frontyard_bucket_breaker_arm.png", optimize=True)
for suf, pk in [("dmg1", "helmet_dmg1"), ("dmg2", "helmet_dmg2"), ("broken", "helmet_broken")]:
    rc.padded_icon(Image.open(PDIR / f"{pk}.png").convert("RGBA"), (56, 56)).save(OUT / f"frontyard_bucket_breaker_{suf}.png", optimize=True)
rc.make_contact_and_seams(preview_rows, W, H, BASE, OUT, [
    ("walk", 0), ("walk_dmg2", 8), ("eat", 4), ("slam", 6),
    ("die", 1), ("die", 3), ("die", 6), ("die", 10),
])
print(f"[DONE] frontyard_bucket_breaker main={atlas_main.size} act={atlas_act.size} -> {OUT}")
