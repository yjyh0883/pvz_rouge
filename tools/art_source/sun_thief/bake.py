#!/usr/bin/env python3
"""Bake Method 4C foot-locked spritesheet for sun_thief (240x180, paint_vandal-style right grip)."""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw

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
SPEED = 27.0


def _measure_fist_uv(arm_im: Image.Image) -> tuple[float, float]:
    w, h = arm_im.size
    px = arm_im.load()
    pts = [
        (x, y) for y in range(h) for x in range(int(w * 0.45))
        if px[x, y][3] > 120 and px[x, y][1] > px[x, y][2] * 1.05 and px[x, y][0] > 55
    ]
    assert pts, "No fist skin pixels found on far_arm"
    return (sum(p[0] for p in pts) / len(pts) / w, sum(p[1] for p in pts) / len(pts) / h)


def _measure_horn_uvs(horn_im: Image.Image) -> tuple[tuple[float, float], tuple[float, float]]:
    w, h = horn_im.size
    px = horn_im.load()
    # Brown wooden grip inside lower middle band (y >= 0.50*h, x in 0.34..0.60*w)
    wood = [
        (x, y) for y in range(int(h * 0.50), h) for x in range(int(w * 0.34), int(w * 0.60))
        if px[x, y][3] > 120 and px[x, y][0] > 42 and px[x, y][0] >= px[x, y][1] and px[x, y][0] > px[x, y][2] * 1.08
    ]
    assert wood, "No wooden handle pixels found on siphon_horn"
    wy0, wy1 = min(p[1] for p in wood), max(p[1] for p in wood)
    gy = wy0 + (wy1 - wy0) * 0.35
    gxs = [p[0] for p in wood if abs(p[1] - gy) <= 3]
    grip_uv = ((sum(gxs) / len(gxs)) / w, gy / h)
    # Left golden brass bell mouth center
    bell = [(x, y) for y in range(h) for x in range(int(w * 0.14)) if px[x, y][3] > 120]
    nozzle_uv = (0.04, (min(p[1] for p in bell) + max(p[1] for p in bell)) / 2.0 / h)
    return grip_uv, nozzle_uv


far_arm_im = Image.open(PDIR / "far_arm.png").convert("RGBA")
horn_im = Image.open(PDIR / "siphon_horn.png").convert("RGBA")
FIST_UV = _measure_fist_uv(far_arm_im)
HORN_GRIP_UV, HORN_NOZZLE_UV = _measure_horn_uvs(horn_im)
HORN_W = 70
HORN_H = int(round(HORN_W * horn_im.height / max(1, horn_im.width)))
print(f"[MEAS] FIST_UV={tuple(round(v, 3) for v in FIST_UV)} HORN_GRIP_UV={tuple(round(v, 3) for v in HORN_GRIP_UV)} HORN_NOZZLE_UV={tuple(round(v, 3) for v in HORN_NOZZLE_UV)} size=({HORN_W},{HORN_H})")

SPEC: dict[str, tuple[tuple[int, int], tuple[float, float]]] = {
    "head":            ((54, 58), (0.58, 0.90)),
    "torso":           ((48, 66), (0.50, 0.88)),
    "near_arm":        ((26, 68), (0.34, 0.10)),
    "near_arm_stump":  ((26, 68), (0.34, 0.10)),
    "far_arm":         ((48, 36), (0.86, 0.24)),
    "far_arm_fingers": ((48, 36), (0.86, 0.24)),
    "hips":            ((58, 48), (0.44, 0.22)),
    "near_leg_boot":   ((36, 65), (0.62, 0.05)),
    "far_leg_boot":    ((34, 65), (0.62, 0.05)),
    "sun_sack":        ((58, 66), (0.28, 0.56)),
    "siphon_horn":     ((HORN_W, HORN_H), HORN_GRIP_UV),
    "sun_spark":       ((46, 44), (0.90, 0.50)),
}

parts = {k: Image.open(PDIR / f"{k}.png").convert("RGBA") for k in SPEC}
JAWS = (-5, -8, 3, 12, 16, -8, -11, -7, 3, 12, -8, -5)
for i, op in enumerate(JAWS):
    parts[f"head_bite_{i:02d}"] = rc.jaw_frame(parts["head"], op, freeze_y=170, center_x=96.0, jaw_start_y=172.0, span_y=70.0)
    SPEC[f"head_bite_{i:02d}"] = SPEC["head"]

sprites = {n: im.resize((SPEC[n][0][0] * S, SPEC[n][0][1] * S), rc.L) for n, im in parts.items()}


def assemble(i: int, mode: str, armless: bool) -> Image.Image:
    c = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    cx = 156.0
    head_k = "head"
    spark_sc = (0.0, 0.0)
    spark_ang = 0.0
    horn_ang = 2.0
    head_dx = 0.0
    if mode == "walk":
        u = i / 16.0
        sw = math.sin(math.tau * u)
        sw_lag = math.sin(math.tau * (u - 3.0 / 16.0))
        sw_h = math.sin(math.tau * (u - 2.0 / 16.0))
        x, y = cx + 0.7 * sw, 118.0 - 1.7 * abs(sw)
        pitch = 5.0 + 2.2 * sw
        head_pitch = pitch + 1.5 * sw_h
        f_foot = rc.step_pos(u, 0.0, cx + 10.0, BASE, SPEED, lift=7.5)
        r_foot = rc.step_pos(u, 0.5, cx - 12.0, BASE, SPEED, lift=7.5)
        arm_n = 8.0 - 13.0 * sw
        arm_f = -4.0 + 8.0 * sw
        sack_ang = -8.0 + 5.0 * sw_lag
        horn_ang = 2.0 + 4.0 * sw_lag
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
        arm_n = -14.0 - 20.0 * strike
        arm_f = -10.0 - 12.0 * strike
        sack_ang = -10.0 + 4.0 * strike
        horn_ang = -6.0 * strike
        head_k = f"head_bite_{i:02d}"
        head_dx = -2.0 * strike
    else:  # siphon (10f)
        lean = [0, 3, 4, -4, -9, -10, -8, -6, -3, 0][i]
        pt = [0, -5, -8, 6, 10, 11, 9, 6, 3, 0][i]
        sp_a = [0.0, 0.0, 0.35, 0.78, 1.02, 1.12, 0.96, 0.65, 0.28, 0.0][i]
        x, y = cx + lean, 118.0 + (1.5 if 4 <= i <= 6 else 0.0)
        pitch = 5.0 + pt
        head_pitch = pitch + (-2.0 if i <= 2 else 3.0)
        f_foot = (cx + 10.0, BASE)
        r_foot = (cx - 12.0, BASE)
        arm_n = 10.0 - 16.0 * sp_a
        arm_f = -6.0 - 10.0 * sp_a
        sack_ang = -12.0 - 5.0 * sp_a
        horn_ang = 4.0 - 8.0 * sp_a
        if sp_a > 0.0:
            spark_sc = (sp_a, sp_a * (0.90 + 0.14 * math.sin(i * 2.2)))
            spark_ang = 4.0 * math.sin(i * 1.9)

    torso_anc = (x + 1.0, y + 6.0)
    hips_anc = (x, y)
    head_anc = (x - 8.0 + head_dx, y - 38.0)
    near_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.72, 0.28))
    far_arm_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.28, 0.26))
    sack_anc = rc.point_world(SPEC, "torso", torso_anc, pitch * 0.65, (0.78, 0.42))

    # Z: sack -> far_arm -> siphon_horn -> far_arm_fingers -> far_leg -> near_leg -> hips -> torso -> head -> near_arm/stump -> spark
    rc.paint_part(c, sprites, SPEC, S, "sun_sack", (sack_anc[0] + 6.0, sack_anc[1] - 2.0), sack_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm", far_arm_anc, arm_f)
    grip = rc.point_world(SPEC, "far_arm", far_arm_anc, arm_f, FIST_UV)
    horn_anc = (grip[0], grip[1] + 0.5)
    rc.paint_part(c, sprites, SPEC, S, "siphon_horn", horn_anc, horn_ang)
    rc.paint_part(c, sprites, SPEC, S, "far_arm_fingers", far_arm_anc, arm_f)

    rc.footlock(c, sprites, SPEC, S, "far_leg_boot", (x - 10.0, y + 10.0), r_foot)
    rc.footlock(c, sprites, SPEC, S, "near_leg_boot", (x + 10.0, y + 10.0), f_foot)
    rc.paint_part(c, sprites, SPEC, S, "hips", hips_anc, pitch * 0.35)
    rc.paint_part(c, sprites, SPEC, S, "torso", torso_anc, pitch * 0.65)
    rc.paint_part(c, sprites, SPEC, S, head_k, head_anc, head_pitch)
    if armless:
        rc.paint_part(c, sprites, SPEC, S, "near_arm_stump", near_arm_anc, arm_n * 0.35 + 8.0)
    else:
        rc.paint_part(c, sprites, SPEC, S, "near_arm", near_arm_anc, arm_n)
    if spark_sc[0] > 0.0:
        nozzle_pt = rc.point_world(SPEC, "siphon_horn", horn_anc, horn_ang, HORN_NOZZLE_UV)
        rc.paint_part(c, sprites, SPEC, S, "sun_spark", (nozzle_pt[0] - 2.0, nozzle_pt[1]), spark_ang, spark_sc)
    return c.resize((W, H), rc.L)


def save_grip_closeup(walk0: Image.Image, out_path: Path) -> None:
    crop_box = (60, 48, 178, 146)
    crop = walk0.crop(crop_box)
    bg = Image.new("RGB", (crop.width * 4, crop.height * 4 + 34), (70, 126, 54))
    dr = ImageDraw.Draw(bg)
    dr.text((8, 8), "sun_thief walk[0] 4x right-hand grip & horn closeup", fill=(255, 252, 216))
    big = crop.resize((crop.width * 4, crop.height * 4), Image.Resampling.NEAREST)
    bg.paste(big, (0, 34), big)
    bg.save(out_path, "PNG")


ROWS = [
    ("walk", 16, 12.0, True, False),
    ("eat", 12, 10.0, True, False),
    ("walk_armless", 16, 12.0, True, True),
    ("eat_armless", 12, 10.0, True, True),
    ("siphon", 10, 14.0, False, False),
    ("siphon_armless", 10, 14.0, False, True),
]

atlas = Image.new("RGBA", (16 * W, len(ROWS) * H), (0, 0, 0, 0))
anims_meta = []
row_frames: list[tuple[str, list[Image.Image]]] = []
for r, (name, count, fps, loop, armless) in enumerate(ROWS):
    mode = "siphon" if name.startswith("siphon") else ("walk" if name.startswith("walk") else "eat")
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
meta = {"zombie_id": "sun_thief", "cell_w": W, "cell_h": H, "pos": [0.0, -29.6], "scale": [0.78, 0.78], "animations": anims_meta}
(OUT / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
rc.padded_icon(parts["head"], (56, 56)).save(OUT / "sun_thief_head.png", optimize=True)
rc.padded_icon(parts["near_arm"], (36, 52)).save(OUT / "sun_thief_arm.png", optimize=True)
rc.make_contact_and_seams(row_frames, W, H, BASE, OUT, [
    ("walk", 0), ("walk", 4), ("walk", 8), ("walk", 12),
    ("eat", 4), ("walk_armless", 4), ("siphon", 5), ("siphon_armless", 5),
])
save_grip_closeup(dict(row_frames)["walk"][0], OUT / "preview_grip_closeup.png")
print(f"[DONE] sun_thief {atlas.size} -> {OUT}")
