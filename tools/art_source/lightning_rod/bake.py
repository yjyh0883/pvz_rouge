#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for lightning_rod (220x220, 18 rows, swapped hands)."""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
PDIR = HERE / "parts"
sys.path.insert(0, str(HERE.parent))
import remake_common as rc

parser = argparse.ArgumentParser()
parser.add_argument("output_dir", type=Path)
OUT = parser.parse_args().output_dir.resolve()
OUT.mkdir(parents=True, exist_ok=True)

S = 4
W, H = 220, 220
BASE = 212
SPEED = 21.0
FIST_UV = (0.175, 0.445)


def _measure_umbrella(im: Image.Image) -> tuple[tuple[float, float], tuple[float, float]]:
    w, h = im.size
    a = im.getchannel("A")
    top_y = next(y for y in range(h) if any(a.getpixel((x, y)) > 80 for x in range(w)))
    top_xs = [x for x in range(w) if a.getpixel((x, min(h - 1, top_y + 2))) > 80]
    tip_uv = (sum(top_xs) / len(top_xs) / w, top_y / h)
    # Brown wood handle strictly inside lower band (y in 0.84*h..0.96*h) to ignore upper rust flecks on dmg2
    wood_ys = [
        y for y in range(int(h * 0.84), int(h * 0.96))
        for x in range(int(w * 0.38), int(w * 0.62))
        if a.getpixel((x, y)) > 120 and im.getpixel((x, y))[0] > 90 and im.getpixel((x, y))[0] > im.getpixel((x, y))[1] * 1.15
    ]
    wy0, wy1 = min(wood_ys), max(wood_ys)
    grip_y = int(wy0 + (wy1 - wy0) * 0.32)
    gxs = [x for x in range(w) if a.getpixel((x, grip_y)) > 100]
    grip_uv = (sum(gxs) / len(gxs) / w, grip_y / h)
    return grip_uv, tip_uv


UMB_KEYS = ("umbrella_intact_tall", "umbrella_dmg1_tall", "umbrella_dmg2_tall")
UMB_GRIP: dict[str, tuple[float, float]] = {}
UMB_TIP: dict[str, tuple[float, float]] = {}
parts: dict[str, Image.Image] = {}
for uk in UMB_KEYS:
    uim = Image.open(PDIR / f"{uk}.png").convert("RGBA")
    parts[uk] = uim
    UMB_GRIP[uk], UMB_TIP[uk] = _measure_umbrella(uim)
    print(f"[UMB] {uk:22s} grip={tuple(round(v, 3) for v in UMB_GRIP[uk])} tip={tuple(round(v, 3) for v in UMB_TIP[uk])}")

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":                 ((50, 48), (0.56, 0.90)),
    "torso":                ((48, 60), (0.50, 0.88)),
    "far_arm_hold":         ((47, 32), (0.86, 0.24)),
    "far_arm_hold_fingers": ((47, 32), (0.86, 0.24)),
    "far_arm":              ((36, 56), (0.68, 0.13)),
    "near_arm_open":        ((36, 56), (0.68, 0.13)),
    "near_arm_stump":       ((36, 56), (0.68, 0.13)),
    "hips":                 ((52, 42), (0.50, 0.22)),
    "near_leg_boot":        ((34, 65), (0.62, 0.05)),
    "far_leg_boot":         ((32, 65), (0.62, 0.05)),
    "umbrella_intact_tall": ((92, 120), UMB_GRIP["umbrella_intact_tall"]),
    "umbrella_dmg1_tall":   ((92, 120), UMB_GRIP["umbrella_dmg1_tall"]),
    "umbrella_dmg2_tall":   ((92, 120), UMB_GRIP["umbrella_dmg2_tall"]),
    "lightning_arc":        ((46, 34), (0.577, 0.50)),
}

for k in SPEC:
    if k not in parts:
        parts[k] = Image.open(PDIR / f"{k}.png").convert("RGBA")
# Flip lightning_arc vertically so bright core anchors to spire tip and forks shoot UP away from face
parts["lightning_arc"] = ImageOps.flip(parts["lightning_arc"])

JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(
        parts["head"], op, freeze_y=142, center_x=96.0, jaw_start_y=144.0, span_y=64.0
    )
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, stage: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 138.0
    y_base = 154.0
    head_k = "head"
    head_dx = 0.0
    arc_a = 0.0
    arc_sc = 1.0
    umb_k = {
        "": "umbrella_intact_tall",
        "dmg1": "umbrella_dmg1_tall",
        "dmg2": "umbrella_dmg2_tall",
        "alt": "",
    }[stage]
    has_umb = umb_k != ""
    arm_f_hold = -6.0
    arm_f_open = -14.0
    arm_n_open = 6.0
    arm_n_stump = 6.0
    umb_ang = -5.0

    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.6 * sw, y_base - 1.5 * abs(sw)
        pitch = 4.0 + 1.8 * sw
        head_pitch = pitch + 1.4 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=6.8)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=6.8)
        arm_f_hold = -6.0 - 3.5 * sw
        arm_f_open = -14.0 - 12.0 * sw
        arm_n_open = 6.0 - 16.0 * sw
        arm_n_stump = 6.0 - 6.0 * sw
        umb_ang = -5.0 + 2.0 * sw_lag
    elif mode == "eat":
        dx_a = [0, 2, 0, -4, -9, -11, -9, -4, -5, -8, -3, 0]
        dy_a = [0, 0, -1, 0, 1, 2, 2, 1, 1, 2, 1, 0]
        pt_a = [0, -3, -4, 3, 8, 11, 9, 5, 6, 9, 4, 0]
        eh_a = [0, -1, -2, 1, 3, 4, 3, 1, 2, 3, 1, 0]
        dx, dy = dx_a[i], dy_a[i]
        strike = max(0.0, -dx / 11.0)
        x, y = cx + dx, y_base + dy
        pitch = 4.0 + pt_a[i]
        head_pitch = pitch + eh_a[i]
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_f_hold = -8.0 - 4.0 * strike
        arm_f_open = -20.0 - 14.0 * strike
        arm_n_open = -22.0 - 16.0 * strike
        arm_n_stump = -6.0 - 6.0 * strike
        umb_ang = -6.0 + 3.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # absorb (8f): brace tall upright umbrella cleanly with far hand, lightning strictly at spire tip
        sh = [0, -2, 2, -3, 3, -1, 1, 0][i]
        x, y = cx + sh * 0.7, y_base + (3.0 if 1 <= i <= 6 else 0.0)
        pitch = 4.0 + (-3.0 if i in (2, 3, 4) else 0.0)
        head_pitch = pitch * 0.7
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_f_hold = -8.0 if 1 <= i <= 6 else -6.0
        arm_f_open = -16.0
        arm_n_open = 10.0
        arm_n_stump = 8.0
        umb_ang = -5.0 + 1.0 * sh
        if 1 <= i <= 6:
            arc_a = [0.0, 0.60, 0.96, 1.0, 0.92, 0.70, 0.35, 0.0][i]
            arc_sc = 0.78 + 0.14 * arc_a

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 4.0 + head_dx, y - 34.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.61, 0.30))
    far_hold_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.44, 0.30))
    far_open_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.28, 0.24))

    # 1. Far side (behind torso & head): holds umbrella with 3-layer grip, or swings open arm in _alt
    umb_anc = far_hold_anc
    if has_umb:
        rc.paint_part(c, sprites, SPEC, S, "far_arm_hold", far_hold_anc, arm_f_hold)
        grip_f = rc.point_world(SPEC, "far_arm_hold", far_hold_anc, arm_f_hold, FIST_UV)
        umb_anc = (grip_f[0] + 0.5, grip_f[1] + 0.5)
        rc.paint_part(c, sprites, SPEC, S, umb_k, umb_anc, umb_ang)
        rc.paint_part(c, sprites, SPEC, S, "far_arm_hold_fingers", far_hold_anc, arm_f_hold)
    else:
        rc.paint_part(c, sprites, SPEC, S, "far_arm", far_open_anc, arm_f_open)

    # 2. Body & head
    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)

    # 3. Near side (in front of torso): free open arm, or classic PvZ1 severed bone stump on front shoulder
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n_stump)
    else:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_open", near_arm_anc, arm_n_open)

    # 4. Spire lightning strictly on umbrella tip socket
    if arc_a > 0.05 and has_umb:
        tip = rc.point_world(SPEC, umb_k, umb_anc, umb_ang, UMB_TIP[umb_k])
        rc.paint_part(
            c, sprites, SPEC, S, "lightning_arc",
            (tip[0], tip[1] + 2.5), 0.0, (arc_sc, arc_sc), alpha=arc_a
        )
    return c.resize((W, H), rc.L)


def save_grip_closeup(walk0: Image.Image, out_path: Path) -> None:
    crop_box = (36, 48, 184, 178)
    crop = walk0.crop(crop_box)
    bg = Image.new("RGB", (crop.width * 4, crop.height * 4 + 34), (70, 126, 54))
    dr = ImageDraw.Draw(bg)
    dr.text((8, 8), "lightning_rod walk[0] 4x swapped arms, grip & hood-clearance closeup", fill=(255, 252, 216))
    big = crop.resize((crop.width * 4, crop.height * 4), Image.Resampling.NEAREST)
    bg.paste(big, (0, 34), big)
    bg.save(out_path, "PNG")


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
ROWS.append(("absorb", 8, 14.0, False, "absorb", "", False))
ROWS.append(("absorb_armless", 8, 14.0, False, "absorb", "", True))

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
meta = {"zombie_id": "lightning_rod", "cell_w": W, "cell_h": H, "pos": [0.0, -42.1], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "lightning_rod_head.png", optimize=True)
rc.padded_icon(parts["near_arm_open"], (36, 52)).save(OUT / "lightning_rod_arm.png", optimize=True)
for suf, pk in [("dmg1", "umbrella_dmg1"), ("dmg2", "umbrella_dmg2"), ("broken", "umbrella_broken")]:
    rc.padded_icon(Image.open(PDIR / f"{pk}.png").convert("RGBA"), (56, 56)).save(OUT / f"lightning_rod_{suf}.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk_dmg1", 4), ("walk_dmg2", 8), ("walk_alt", 12),
    ("eat", 4), ("walk_armless", 4), ("absorb", 3), ("absorb_armless", 3),
])
save_grip_closeup(dict(row_frames)["walk"][0], OUT / "preview_grip_closeup.png")
print(f"[DONE] lightning_rod {atlas.size} -> {OUT}")
