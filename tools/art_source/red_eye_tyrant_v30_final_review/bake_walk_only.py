"""Standalone walk-only baker for Red-Eye Tyrant (red_eye_tyrant).

Generates ONLY the 4 walking animations (64 frames total, 16f each @ 9 FPS,
10-frame stance / 6-frame swing) with:
  - Exact 4-layer coordinate calibration (RIG_TO_WORLD = 0.50 * 0.78 * 1.28 = 0.4992)
  - Split trouser-thigh + independently rotating leather boot with hidden collar overlap
  - Exact stance-phase rightward (+x) linear sole lock (0.0 drift vs 18 px/s left move)
  - Double-support stomp bob, hunched torso, contralateral arms, heavy mace wrist lag
  - Hard assertions for stance trajectory, ground contact, mace clearance, and locked hashes

By default, writes candidate sheet.png + QA visuals into tmp/red_eye_tyrant_walk_preview/.
Pass --deploy to copy sheet.png into assets/zombies/red_eye_tyrant/ and patch ONLY the
4 walk fps values in sheet.json (never touches any locked non-walk assets).

NOTE: Intentionally does NOT import rig_v30.py or bake_runtime.py (rig_v30 writes .gdignore
at import time and bake_runtime overwrites locked attack/break/death sheets).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent.parent
V2_PARTS = HERE.parent / "red_eye_tyrant_v2" / "parts"
V23_PIV = HERE.parent / "red_eye_tyrant_v23_review" / "rig_pivots.json"
V26_PIV = HERE.parent / "red_eye_tyrant_v26_review" / "rig_pivots.json"
V30_PARTS = HERE.parent / "red_eye_tyrant_v30_final_review" / "parts"

ASSETS_DIR = PROJECT / "assets" / "zombies" / "red_eye_tyrant"
PREVIEW_DIR = PROJECT / "tmp" / "red_eye_tyrant_walk_preview"

LOCKED_HASHES: dict[str, str] = {
    "assets/zombies/red_eye_tyrant/attack_sheet.png": "13d7e5e09f1eb737",
    "assets/zombies/red_eye_tyrant/dual_slam_sheet.png": "f89d2e67a1ed9ead",
    "assets/zombies/red_eye_tyrant/quake_sheet.png": "f34929e131ae1c6d",
    "assets/zombies/red_eye_tyrant/break_sheet.png": "d892823fe46da3e5",
    "assets/zombies/red_eye_tyrant/death_sheet.png": "5801ac8a4cb86e07",
    "assets/zombies/parts/red_eye_tyrant_arm.png": "3a0a1156cb2f5d78",
    "assets/zombies/parts/red_eye_tyrant_head.png": "d06111343ec2d60b",
    "assets/zombies/parts/red_eye_tyrant_helmet_broken.png": "3f7aedaab9ea6807",
    "assets/zombies/parts/red_eye_tyrant_shoulder_broken.png": "674cdf02e2ca6f5a",
    "assets/ui/bosses/a3_red_eye_tyrant.png": "1d08b6859494efe4",
}

# === Four-layer coordinate constants ===
RIG_W, RIG_H = 740, 592
RIG_SHIFT = (115.0, 52.0)
RIG_GROUND_Y = 540.0  # 488.0 + 52.0
RIG_SCALE = 0.50
RIG_PIVOT_X = 407.0

CELL_W, CELL_H = 460, 250
COLUMNS = 8
FOOT_OFFSET = 103
NOMINAL_GROUND_Y = CELL_H // 2 + FOOT_OFFSET  # 228

Z_SCALE = 0.78
BOSS_SCALE = 1.28
RIG_TO_WORLD = RIG_SCALE * Z_SCALE * BOSS_SCALE  # 0.4992

N_FRAMES = 16
WALK_FPS = 9
REF_SPEED = 18.0
STANCE_RATIO = 10.0 / 16.0  # 0.625 (10f stance, 6f swing)
STANCE_TRAVEL_RIG = REF_SPEED * (N_FRAMES / WALK_FPS) * STANCE_RATIO / RIG_TO_WORLD
STRIDE_HALF = STANCE_TRAVEL_RIG / 2.0  # ~20.03205 rig px

# Narrowed walking stance centers (22 rig px apart, symmetric around combat midpoint 305.0)
REAR_STANCE_CX = 294.0
FRONT_STANCE_CX = 316.0
REAR_GROUND_Y = 488.0
FRONT_GROUND_Y = 489.5
LIFT_PX = 18.0

# Hip sockets tucked squarely under hips_lower (x=224..367, y=327..414)
REAR_HIP_BASE = (288.0, 368.0)
FRONT_HIP_BASE = (324.0, 372.0)

# Shared upper-body rig constants (matching bake_runtime.py / rig_v30.py)
HEAD_POS = (178.0, 167.0)
HEAD_SCALE = 0.53
HELMET_SCALE = (0.70, 0.61)
HELMET_ANGLE = -5.0
HELMET_PIVOT_SRC = (72.0, 145.0)
HELMET_PIVOT_DST = (221.0, 204.0)
PLUME_COLLAR_SRC = (92.0, 82.0)
SPINE_BASE = (292.0, 344.0)
NECK_BASE = (256.0, 250.0)
BODY_POS, BODY_SC = (219.0, 224.0), 0.56
HIPS_POS, HIPS_SC = (224.0, 327.0), 0.54
CAPE_ANCHOR_BASE = (306.0, 240.0)
FAR_SH_BASE, FAR_GR_BASE = (240.0, 270.0), (178.0, 373.0)
NEAR_SH_BASE, NEAR_GR_BASE = (337.0, 264.0), (428.0, 337.0)
PAULDRON_PIVOT_SRC, PAULDRON_ANCHOR_BASE, PAULDRON_SC = (56.0, 62.0), (323.0, 254.0), 0.46
STUMP_BASE = (356.0, 304.0)

GRASS_RGB = (111, 155, 75)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def rot_pt(pt: tuple[float, float], pivot: tuple[float, float], angle_deg: float) -> tuple[float, float]:
    dx = pt[0] - pivot[0]
    dy = pt[1] - pivot[1]
    c = math.cos(math.radians(angle_deg))
    s = math.sin(math.radians(angle_deg))
    return (pivot[0] + c * dx - s * dy, pivot[1] + s * dx + c * dy)


def rot_delta(sh: tuple[float, float], gr: tuple[float, float], ang_deg: float) -> tuple[float, float]:
    x, y = gr[0] - sh[0], gr[1] - sh[1]
    c = math.cos(math.radians(ang_deg))
    s = math.sin(math.radians(ang_deg))
    return (sh[0] + x * c - y * s - gr[0], sh[1] + x * s + y * c - gr[1])


def transform_pt(
    pt: tuple[float, float],
    src_pt: tuple[float, float],
    dst_pt: tuple[float, float],
    scale: float | tuple[float, float],
    angle_deg: float,
) -> tuple[float, float]:
    sx, sy = scale if isinstance(scale, tuple) else (scale, scale)
    dx = (pt[0] - src_pt[0]) * sx
    dy = (pt[1] - src_pt[1]) * sy
    c = math.cos(math.radians(angle_deg))
    s = math.sin(math.radians(angle_deg))
    return (dst_pt[0] + c * dx - s * dy, dst_pt[1] + s * dx + c * dy)


def affine_paste(
    canvas: Image.Image,
    im: Image.Image,
    src_pt: tuple[float, float],
    dst_pt: tuple[float, float],
    scale: float | tuple[float, float],
    angle_deg: float,
) -> None:
    sx, sy = scale if isinstance(scale, tuple) else (scale, scale)
    c = math.cos(math.radians(angle_deg))
    s = math.sin(math.radians(angle_deg))
    A = c / sx
    B = s / sx
    D = -s / sy
    E = c / sy
    C = src_pt[0] - A * dst_pt[0] - B * dst_pt[1]
    F = src_pt[1] - D * dst_pt[0] - E * dst_pt[1]
    layer = im.transform(canvas.size, Image.Transform.AFFINE, (A, B, C, D, E, F), Image.Resampling.BICUBIC)
    canvas.alpha_composite(layer)


def arm_scale_angle(
    src_sh: tuple[float, float],
    src_gr: tuple[float, float],
    dst_sh: tuple[float, float],
    dst_gr: tuple[float, float],
) -> tuple[float, float]:
    dx = dst_gr[0] - dst_sh[0]
    dy = dst_gr[1] - dst_sh[1]
    scale = math.hypot(dx, dy) / math.hypot(src_gr[0] - src_sh[0], src_gr[1] - src_sh[1])
    angle = math.degrees(math.atan2(dy, dx) - math.atan2(src_gr[1] - src_sh[1], src_gr[0] - src_sh[0]))
    return scale, angle


def load_font(size: int = 16) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for candidate in (
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arial.ttf",
    ):
        p = Path(candidate)
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def verify_locked_hashes() -> None:
    mismatches: list[str] = []
    for rel, expected in LOCKED_HASHES.items():
        p = PROJECT / rel
        if not p.exists():
            mismatches.append(f"MISSING: {rel}")
            continue
        actual = hashlib.sha256(p.read_bytes()).hexdigest()[:16]
        if actual != expected:
            mismatches.append(f"DRIFT: {rel} expected={expected} actual={actual}")
    if mismatches:
        raise RuntimeError("Locked asset hash check failed:\n  " + "\n  ".join(mismatches))
    print(f"[HASH OK] All {len(LOCKED_HASHES)} locked non-walk assets match SHA-256 baseline.")


def load_parts() -> dict[str, Image.Image]:
    return {
        "rear_leg": Image.open(V30_PARTS / "rear_leg_grounded.png").convert("RGBA"),
        "front_leg": Image.open(V30_PARTS / "front_leg_grounded.png").convert("RGBA"),
        "rear_arm": Image.open(V30_PARTS / "rear_arm_grip.png").convert("RGBA"),
        "front_arm": Image.open(V30_PARTS / "front_arm_grip.png").convert("RGBA"),
        "helmet_back": Image.open(V30_PARTS / "helmet_back.png").convert("RGBA"),
        "helmet_dome": Image.open(V30_PARTS / "helmet_dome_front.png").convert("RGBA"),
        "helmet_plume": Image.open(V30_PARTS / "helmet_plume.png").convert("RGBA"),
        "head_armored": Image.open(V30_PARTS / "head_armored_v26.png").convert("RGBA"),
        "head_bare": Image.open(V2_PARTS / "head.png").convert("RGBA"),
        "weapon": Image.open(V2_PARTS / "weapon.png").convert("RGBA"),
        "weapon_dark": Image.open(V2_PARTS / "weapon_dark.png").convert("RGBA"),
        "cape_back": Image.open(V2_PARTS / "cape_back.png").convert("RGBA"),
        "hips": Image.open(V2_PARTS / "hips_lower.png").convert("RGBA"),
        "body": Image.open(V2_PARTS / "body_upper.png").convert("RGBA"),
        "pauldron": Image.open(V2_PARTS / "shoulder_armor.png").convert("RGBA"),
        "stump": Image.open(V30_PARTS / "front_arm_stump_v27.png").convert("RGBA"),
    }


def split_leg_part(leg_im: Image.Image, ext_px: int = 22, min_scan_y: int = 105) -> dict:
    """Split unified leg_grounded.png into rigid thigh_pant + boot with hidden collar extension.

    Follows the jagged trouser hem where brown leather (r - b > 20 and r > 55) begins.
    Boot includes an upward darkened collar extrusion tucked behind the trouser hem so
    ankle rotation (+4..-6 deg) never exposes a transparent gap.
    """
    w, h = leg_im.size
    px = leg_im.load()

    # Determine boot shaft valid x-range from narrowest ankle slice (excluding protruding toe)
    med_guess = int(h * 0.62)
    shaft_xs = [
        x for x in range(w)
        if any(px[x, y][3] > 120 for y in range(max(0, med_guess - 6), min(h, med_guess + 6)))
    ]
    sx0, sx1 = min(shaft_xs), max(shaft_xs)

    # Detect per-column trouser->leather transition y strictly within the boot shaft
    raw_seam: list[int | None] = [None] * w
    for x in range(max(0, sx0 - 4), min(w, sx1 + 5)):
        # Scan from top down after min_scan_y for sustained brown leather pixels
        for y in range(min_scan_y, h - 40):
            r, g, b, a = px[x, y]
            if a < 100:
                continue
            if r > 55 and (r - b) > 20 and (r - g) > 4:
                # Confirm at least 2 of next 4 pixels are also leather/dark cuff (avoid stray highlights)
                hits = 0
                for dy in range(1, 5):
                    if y + dy < h:
                        nr, ng, nb, na = px[x, y + dy]
                        if na > 100 and (nr - nb) > 16 and nr > 45:
                            hits += 1
                if hits >= 2:
                    raw_seam[x] = y
                    break

    valid = [(x, y) for x, y in enumerate(raw_seam) if y is not None]
    if not valid:
        raise RuntimeError("Failed to detect trouser->boot seam")
    # Fill gaps by nearest valid column
    filled: list[int] = [0] * w
    for x in range(w):
        if raw_seam[x] is not None:
            filled[x] = int(raw_seam[x])
        else:
            nearest = min(valid, key=lambda pair: abs(pair[0] - x))
            filled[x] = nearest[1]

    # Mild median/box smooth (preserve natural jagged trouser silhouette while rejecting spikes)
    seam: list[int] = [0] * w
    for x in range(w):
        win = sorted(filled[max(0, x - 3) : min(w, x + 4)])
        seam[x] = win[len(win) // 2]

    # Refine median seam height from valid shaft columns
    valid_ys = sorted(y for _, y in valid)
    med_seam = valid_ys[len(valid_ys) // 2]

    thigh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    boot = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tpx = thigh.load()
    bpx = boot.load()

    # Copy trouser pixels strictly above seam[x] (keeping full jagged outline, NO color hole punching!).
    # Outside the boot shaft, exclude anything near/below the ankle seam so the protruding boot toe stays clean.
    for x in range(w):
        sy = seam[x]
        in_shaft = sx0 <= x <= sx1
        hem_end = max(0, sy - 1)
        for y in range(h):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if in_shaft and y <= hem_end:
                tpx[x, y] = (r, g, b, a)
            elif (not in_shaft) and y < med_seam - 16:
                tpx[x, y] = (r, g, b, a)
            if y >= sy - 3 or (not in_shaft and y >= med_seam - 16):
                bpx[x, y] = (r, g, b, a)

    # Keep only the largest connected component on both thigh_pant and boot (zero stray slivers/specks)
    def _keep_largest(im: Image.Image) -> Image.Image:
        ch_a = im.getchannel("A")
        visited = bytearray(w * h)
        best_comp: list[tuple[int, int]] = []
        apx = ch_a.load()
        for yy in range(h):
            for xx in range(w):
                idx = yy * w + xx
                if visited[idx] or apx[xx, yy] <= 24:
                    continue
                stack = [(xx, yy)]
                visited[idx] = 1
                comp: list[tuple[int, int]] = []
                while stack:
                    cx, cy = stack.pop()
                    comp.append((cx, cy))
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            nidx = ny * w + nx
                            if not visited[nidx] and apx[nx, ny] > 24:
                                visited[nidx] = 1
                                stack.append((nx, ny))
                if len(comp) > len(best_comp):
                    best_comp = comp
        keep_mask = Image.new("L", (w, h), 0)
        kmpx = keep_mask.load()
        for cx, cy in best_comp:
            kmpx[cx, cy] = 255
        clean = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        clean.paste(im, (0, 0), keep_mask)
        return clean

    thigh = _keep_largest(thigh)
    boot = _keep_largest(boot)
    bpx = boot.load()

    # Extend boot collar upward behind the trouser hem (ext_px) using darkened top leather tone
    # Sample per-column leather color right below seam, constrained to shaft width & leg silhouette
    col_colors: dict[int, tuple[int, int, int]] = {}
    for x in range(sx0, sx1 + 1):
        sy = max(0, min(h - 1, seam[x]))
        sample = None
        for dy in range(2, 16):
            yy = min(h - 1, sy + dy)
            r, g, b, a = px[x, yy]
            if a > 180 and r > 45 and (r - b) > 12:
                sample = (r, g, b)
                break
        if sample is not None:
            col_colors[x] = sample

    if col_colors:
        avg_r = sum(c[0] for c in col_colors.values()) // len(col_colors)
        avg_g = sum(c[1] for c in col_colors.values()) // len(col_colors)
        avg_b = sum(c[2] for c in col_colors.values()) // len(col_colors)
    else:
        avg_r, avg_g, avg_b = (78, 52, 34)

    for x in range(sx0, sx1 + 1):
        sy = seam[x]
        cr, cg, cb = col_colors.get(x, (avg_r, avg_g, avg_b))
        # Darken 0.78x for interior cuff shadow
        dr, dg, db = round(cr * 0.78), round(cg * 0.78), round(cb * 0.78)
        is_edge = (x <= sx0 + 2) or (x >= sx1 - 2)
        for y in range(max(0, sy - ext_px), min(h, sy + 2)):
            if bpx[x, y][3] > 200:
                continue
            # Only fill inside original leg opaque mask so silhouette never balloons out
            orig_a = px[x, y][3]
            if orig_a < 100:
                continue
            # Darken outer border of hidden plug so even extreme angles look solid
            if is_edge:
                bpx[x, y] = (round(dr * 0.45), round(dg * 0.45), round(db * 0.45), orig_a)
            else:
                bpx[x, y] = (dr, dg, db, orig_a)

    # Measure key anchors in raw image pixels
    top_xs = [x for y in range(0, 14) for x in range(w) if px[x, y][3] > 120]
    sole_xs = [x for y in range(h - 12, h) for x in range(w) if px[x, y][3] > 120]
    thigh_top = (sum(top_xs) / len(top_xs), 6.0)
    sole_center = (sum(sole_xs) / len(sole_xs), float(h - 1))
    ankle_x = (sx0 + sx1) / 2.0
    # Ankle pivot sits slightly inside trouser hem for seamless hinge
    ankle_pivot = (ankle_x, float(med_seam - 6))
    return {
        "thigh": thigh,
        "boot": boot,
        "seam": seam,
        "med_seam": med_seam,
        "thigh_top": thigh_top,
        "ankle_pivot": ankle_pivot,
        "sole_center": sole_center,
        "shaft_bounds": (sx0, sx1),
        "raw_size": (w, h),
    }


def leg_kinematics(i: int, phase_off: float) -> tuple[float, float, float, bool]:
    """Return (dx_rig, lift_rig, ankle_deg, is_stance) using continuous 10/6 phase.

    In rig Y-down clockwise rotation (affine_paste):
      +angle lifts LEFT toe UP (heel-strike)
      -angle pushes LEFT toe DOWN (toe-off)
    """
    u = ((i / float(N_FRAMES)) + phase_off) % 1.0
    if u < STANCE_RATIO:
        s = u / STANCE_RATIO
        dx = -STRIDE_HALF + 2.0 * STRIDE_HALF * s
        lift = 0.0
        if s < 0.14:
            ankle_deg = lerp(4.0, 0.0, s / 0.14)
        elif s <= 0.80:
            ankle_deg = 0.0
        else:
            ankle_deg = lerp(0.0, -6.0, (s - 0.80) / 0.20)
        return dx, lift, ankle_deg, True
    else:
        s_sw = (u - STANCE_RATIO) / (1.0 - STANCE_RATIO)
        ease = 0.5 - 0.5 * math.cos(math.pi * s_sw)
        dx = lerp(STRIDE_HALF, -STRIDE_HALF, ease)
        lift = LIFT_PX * (math.sin(math.pi * s_sw) ** 0.90)
        if s_sw < 0.45:
            ankle_deg = lerp(-6.0, 0.0, s_sw / 0.45)
        else:
            ankle_deg = lerp(0.0, 4.0, (s_sw - 0.45) / 0.55)
        return dx, lift, ankle_deg, False


def render_split_leg(
    canvas: Image.Image,
    split: dict,
    scale: float,
    hip_world: tuple[float, float],
    target_foot_x: float,
    ground_y_world: float,
    lift_rig: float,
    ankle_deg: float,
) -> dict:
    """Render boot (rotated around ankle, grounded by true solid bottom pixel) then rigid thigh."""
    boot_im: Image.Image = split["boot"]
    thigh_im: Image.Image = split["thigh"]
    ankle_src = split["ankle_pivot"]
    sole_src = split["sole_center"]
    top_src = split["thigh_top"]

    # Step 1: place boot at preliminary vertical guess so rotated solid bottom can be measured exactly
    pre_y = ground_y_world - lift_rig - (sole_src[1] - ankle_src[1]) * scale
    sole_dx_rot = transform_pt(sole_src, ankle_src, (0.0, 0.0), scale, ankle_deg)[0]
    ankle_x_target = target_foot_x - sole_dx_rot

    boot_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    affine_paste(boot_layer, boot_im, ankle_src, (ankle_x_target, pre_y), scale, ankle_deg)

    # Measure true lowest solid pixel (alpha >= 128) & solid sole x bounds
    bb = boot_layer.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
    if bb is None:
        raise RuntimeError("Boot layer rendered empty")
    target_bot = ground_y_world - lift_rig
    dy_snap = target_bot - (bb[3] - 1)
    # Re-render boot snapped to exact ground_y_world - lift_rig (no double resampling)
    ankle_world = (ankle_x_target, pre_y + dy_snap)
    boot_final = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    affine_paste(boot_final, boot_im, ankle_src, ankle_world, scale, ankle_deg)

    bb_f = boot_final.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
    # Also compute rotated sole_center world pos
    sole_world = transform_pt(sole_src, ankle_src, ankle_world, scale, ankle_deg)

    # Step 2: render rigid/uniform-X thigh connecting hip_world -> ankle_world (ON TOP of boot collar)
    rest_dx = (ankle_src[0] - top_src[0]) * scale
    rest_dy = (ankle_src[1] - top_src[1]) * scale
    rest_len = math.hypot(rest_dx, rest_dy)
    rest_ang = math.degrees(math.atan2(rest_dy, rest_dx))

    vec_x = ankle_world[0] - hip_world[0]
    vec_y = ankle_world[1] - hip_world[1]
    cur_len = max(12.0, math.hypot(vec_x, vec_y))
    cur_ang = math.degrees(math.atan2(vec_y, vec_x))
    thigh_rot = cur_ang - rest_ang
    sy_fit = max(0.86, min(1.14, cur_len / rest_len))

    # Align thigh_top to hip_world; mild axial scale only along leg axis (no S-curve warping!)
    thigh_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    affine_paste(thigh_layer, thigh_im, top_src, hip_world, (scale, scale * sy_fit), thigh_rot)

    canvas.alpha_composite(boot_final)
    canvas.alpha_composite(thigh_layer)

    return {
        "ankle_world": ankle_world,
        "sole_world": sole_world,
        "boot_bbox": bb_f,
        "boot_bot_y": bb_f[3] - 1,
        "sy_fit": sy_fit,
        "thigh_rot": thigh_rot,
    }


def make_walk_renderer(parts: dict[str, Image.Image], rear_split: dict, front_split: dict):
    v26_piv = json.loads(V26_PIV.read_text(encoding="utf-8"))
    v23_piv = json.loads(V23_PIV.read_text(encoding="utf-8"))
    rl_scale = float(v26_piv["boots"]["rear_leg_grounded"]["scale"])
    fl_scale = float(v26_piv["boots"]["front_leg_grounded"]["scale"])
    REAR_SH_SRC = tuple(v23_piv["rear_arm_grip"]["shoulder"])
    REAR_GR_SRC = tuple(v23_piv["rear_arm_grip"]["grip"])
    FRONT_SH_SRC = tuple(v23_piv["front_arm_grip"]["shoulder"])
    FRONT_GR_SRC = tuple(v23_piv["front_arm_grip"]["grip"])

    def render_frame(i: int, *, armored: bool, armless: bool) -> tuple[Image.Image, dict]:
        canvas = Image.new("RGBA", (RIG_W, RIG_H), (0, 0, 0, 0))
        sx, sy = RIG_SHIFT
        ph = (i / float(N_FRAMES)) * math.tau

        # Double-support heavy stomp bob: lowest right after touchdown (i=1..2 & 9..10),
        # highest at single-leg pass (i=5..6 & 13..14)
        pdy = 1.2 + 3.2 * math.cos(2.0 * ph - 0.85) + 0.5 * math.cos(4.0 * ph - 1.7)
        pdx = -1.5 + 1.4 * math.sin(2.0 * ph - 0.5)

        # Sustained forward hunched posture (NEVER tilts backward past -3.8 deg)
        torso_deg = -5.8 - 1.4 * math.cos(2.0 * ph - 1.1) - 0.6 * math.cos(ph - 0.4)
        # Head counter-stabilization (1.5f lag)
        head_extra = 3.2 + 1.2 * math.cos(2.0 * ph - 1.3)

        # Contralateral arm swing (1.5f lag):
        # At i=0, rear leg is forward (-STRIDE_HALF) -> near arm swings forward (+near_ang), far arm back (-far_ang)
        ca = math.cos(((i - 1.5) / float(N_FRAMES)) * math.tau)
        far_ang = -1.0 - 8.5 * ca
        near_ang = 10.0 + 7.5 * ca

        # Heavy weapon wrist inertia (2f behind arm = 3.5f total lag)
        cw_lag = math.cos(((i - 3.5) / float(N_FRAMES)) * math.tau)
        far_w_extra = 4.0 - 5.0 * cw_lag  # biased slightly upward so far mace stays >=4px off ground
        near_w_extra = 18.0 + 5.5 * cw_lag

        # Secondary follow-through
        pauldron_extra = 1.5 + 2.8 * math.cos(ph - 0.6)
        plume_deg = 5.5 * math.sin(2.0 * ph - 1.8) + 2.5 * math.cos(ph - 1.0)
        cape_deg = -10.0 - 4.5 * math.cos(2.0 * ph - 2.2) + 3.5 * math.sin(ph - 1.2)

        spine = (SPINE_BASE[0] + pdx, SPINE_BASE[1] + pdy)

        def t_world(pt: tuple[float, float]) -> tuple[float, float]:
            rp = rot_pt((pt[0] + pdx, pt[1] + pdy), spine, torso_deg)
            return (rp[0] + sx, rp[1] + sy)

        # 1. Cape behind everything
        affine_paste(canvas, parts["cape_back"], (58.0, 24.0), t_world(CAPE_ANCHOR_BASE), 0.58, torso_deg + cape_deg)

        # 2. Split legs (rear then front)
        r_dx, r_lift, r_ank, r_stance = leg_kinematics(i, 0.0)
        f_dx, f_lift, f_ank, f_stance = leg_kinematics(i, 0.5)
        r_hip_w = (REAR_HIP_BASE[0] + pdx * 0.85 + sx, REAR_HIP_BASE[1] + pdy + sy)
        f_hip_w = (FRONT_HIP_BASE[0] + pdx + sx, FRONT_HIP_BASE[1] + pdy + sy)

        r_meta = render_split_leg(canvas, rear_split, rl_scale, r_hip_w, REAR_STANCE_CX + r_dx + sx, REAR_GROUND_Y + sy, r_lift, r_ank)
        f_meta = render_split_leg(canvas, front_split, fl_scale, f_hip_w, FRONT_STANCE_CX + f_dx + sx, FRONT_GROUND_Y + sy, f_lift, f_ank)

        # 3. Far weapon + far arm (track weapon_dark bbox for clearance assertion)
        far_sh_w = t_world(FAR_SH_BASE)
        far_gr_rel = rot_delta(FAR_SH_BASE, FAR_GR_BASE, far_ang)
        far_gr_base = (FAR_GR_BASE[0] + far_gr_rel[0], FAR_GR_BASE[1] + far_gr_rel[1])
        far_gr_w = (far_sh_w[0] + (far_gr_base[0] - FAR_SH_BASE[0]), far_sh_w[1] + (far_gr_base[1] - FAR_SH_BASE[1]))
        fs, fa = arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, far_sh_w, far_gr_w)

        far_w_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        affine_paste(far_w_layer, parts["weapon_dark"], (300, 77), far_gr_w, 0.54, fa + far_w_extra)
        far_w_bb = far_w_layer.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
        canvas.alpha_composite(far_w_layer)
        affine_paste(canvas, parts["rear_arm"], REAR_SH_SRC, far_sh_w, fs, fa)

        # 4. Hips & torso
        hips_pivot_dst = (292.0 + pdx + sx, 360.0 + pdy + sy)
        affine_paste(canvas, parts["hips"], ((292.0 - HIPS_POS[0]) / HIPS_SC, (360.0 - HIPS_POS[1]) / HIPS_SC), hips_pivot_dst, HIPS_SC, torso_deg * 0.25)
        body_src_pivot = ((SPINE_BASE[0] - BODY_POS[0]) / BODY_SC, (SPINE_BASE[1] - BODY_POS[1]) / BODY_SC)
        affine_paste(canvas, parts["body"], body_src_pivot, (spine[0] + sx, spine[1] + sy), BODY_SC, torso_deg)

        # 5. Near weapon + near arm (or armless stump)
        near_gr_w = None
        near_w_bb = None
        near_sh_w = t_world(NEAR_SH_BASE)
        if not armless:
            near_gr_rel = rot_delta(NEAR_SH_BASE, NEAR_GR_BASE, near_ang)
            near_gr_local = (NEAR_GR_BASE[0] + near_gr_rel[0], NEAR_GR_BASE[1] + near_gr_rel[1])
            near_gr_w = (near_sh_w[0] + (near_gr_local[0] - NEAR_SH_BASE[0]), near_sh_w[1] + (near_gr_local[1] - NEAR_SH_BASE[1]))
            ns_sc, na = arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, near_sh_w, near_gr_w)
            near_w_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
            affine_paste(near_w_layer, parts["weapon"], (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
            near_w_bb = near_w_layer.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
            canvas.alpha_composite(near_w_layer)
            affine_paste(canvas, parts["front_arm"], FRONT_SH_SRC, near_sh_w, ns_sc, na)
        else:
            stump_w = t_world(STUMP_BASE)
            affine_paste(canvas, parts["stump"], (62.0, 56.0), stump_w, 0.49, torso_deg + 8.0 + 4.5 * ca)

        # 6. Pauldron (armored only)
        if armored:
            paul_w = t_world(PAULDRON_ANCHOR_BASE)
            affine_paste(canvas, parts["pauldron"], PAULDRON_PIVOT_SRC, paul_w, PAULDRON_SC, torso_deg + pauldron_extra)

        # 7. Head + helmet layers
        neck_w = t_world(NECK_BASE)
        head_ang = torso_deg + head_extra
        head_src_neck = ((NECK_BASE[0] - HEAD_POS[0]) / HEAD_SCALE, (NECK_BASE[1] - HEAD_POS[1]) / HEAD_SCALE)
        hel_dst_offset = (HELMET_PIVOT_DST[0] - NECK_BASE[0], HELMET_PIVOT_DST[1] - NECK_BASE[1])
        c, s = math.cos(math.radians(head_ang)), math.sin(math.radians(head_ang))
        hel_pivot_w = (neck_w[0] + c * hel_dst_offset[0] - s * hel_dst_offset[1], neck_w[1] + s * hel_dst_offset[0] + c * hel_dst_offset[1])
        hel_ang_w = HELMET_ANGLE + head_ang
        if armored:
            affine_paste(canvas, parts["helmet_back"], HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
        affine_paste(canvas, parts["head_armored"] if armored else parts["head_bare"], head_src_neck, neck_w, HEAD_SCALE, head_ang)
        if armored:
            affine_paste(canvas, parts["helmet_dome"], HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
            plume_w = transform_pt(PLUME_COLLAR_SRC, HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
            affine_paste(canvas, parts["helmet_plume"], PLUME_COLLAR_SRC, plume_w, HELMET_SCALE, hel_ang_w + plume_deg)

        meta = {
            "i": i,
            "pelvis": (round(pdx, 2), round(pdy, 2)),
            "torso_deg": round(torso_deg, 2),
            "rear_dx": r_dx,
            "rear_lift": r_lift,
            "rear_stance": r_stance,
            "rear_sole_x_rig": r_meta["sole_world"][0] - sx,
            "rear_bot_y_rig": r_meta["boot_bot_y"] - sy,
            "rear_ankle_deg": round(r_ank, 2),
            "front_dx": f_dx,
            "front_lift": f_lift,
            "front_stance": f_stance,
            "front_sole_x_rig": f_meta["sole_world"][0] - sx,
            "front_bot_y_rig": f_meta["boot_bot_y"] - sy,
            "front_ankle_deg": round(f_ank, 2),
            "far_hand_x": far_gr_w[0] - sx,
            "near_hand_x": (near_gr_w[0] - sx) if near_gr_w is not None else None,
            "far_w_bot_y_rig": (far_w_bb[3] - 1) if far_w_bb else 0,
            "near_w_bot_y_rig": (near_w_bb[3] - 1) if near_w_bb else 0,
        }
        return canvas, meta

    return render_frame


def fit_to_cell(rig_im: Image.Image) -> tuple[Image.Image, float, float]:
    scaled = rig_im.resize((round(RIG_W * RIG_SCALE), round(RIG_H * RIG_SCALE)), Image.Resampling.LANCZOS)
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    dst_x = round(CELL_W * 0.5 - RIG_PIVOT_X * RIG_SCALE)
    dst_y = round(NOMINAL_GROUND_Y - RIG_GROUND_Y * RIG_SCALE)
    cell.alpha_composite(scaled, (dst_x, dst_y))
    return cell, float(dst_x), float(dst_y)


def checker_bg(w: int, h: int, tile: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (62, 74, 68, 255))
    dr = ImageDraw.Draw(bg)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            if ((x // tile) + (y // tile)) % 2 == 0:
                dr.rectangle((x, y, x + tile - 1, y + tile - 1), fill=(92, 108, 96, 255))
    return bg


def export_split_diag(rear_split: dict, front_split: dict, out_path: Path) -> None:
    font = load_font(15)
    pw, ph = 260, 290
    board = Image.new("RGB", (pw * 4, ph + 36), (34, 42, 38))
    dr = ImageDraw.Draw(board)
    items = [
        ("rear thigh_pant", rear_split["thigh"]),
        ("rear boot (+collar)", rear_split["boot"]),
        ("front thigh_pant", front_split["thigh"]),
        ("front boot (+collar)", front_split["boot"]),
    ]
    for idx, (label, im) in enumerate(items):
        bg = checker_bg(pw - 16, ph - 16)
        cx = (pw - 16 - im.width) // 2
        cy = (ph - 16 - im.height) // 2
        bg.alpha_composite(im, (cx, cy))
        board.paste(bg.convert("RGB"), (idx * pw + 8, 28))
        dr.text((idx * pw + 10, 6), label, font=font, fill=(255, 245, 190))
    board.save(out_path)


def export_seams_2x(variants: dict[str, list[Image.Image]], out_path: Path) -> None:
    font = load_font(16)
    picks = [
        ("walk", 0), ("walk", 4), ("walk", 5), ("walk", 8), ("walk", 12), ("walk", 13),
        ("walk_armless", 0), ("walk_armless", 8), ("walk_alt", 0), ("walk_alt", 8),
    ]
    bx0, by0, bx1, by1 = 110, 40, 340, 242
    cw, ch = (bx1 - bx0) * 2, (by1 - by0) * 2
    cols = 5
    rows = math.ceil(len(picks) / cols)
    board = Image.new("RGB", (cols * cw, rows * (ch + 24)), GRASS_RGB)
    dr = ImageDraw.Draw(board)
    for idx, (name, fi) in enumerate(picks):
        fr = variants[name][fi].crop((bx0, by0, bx1, by1)).resize((cw, ch), Image.Resampling.NEAREST)
        gx, gy = (idx % cols) * cw, (idx // cols) * (ch + 24)
        board.paste(fr, (gx, gy + 24), fr)
        gl_y = gy + 24 + (NOMINAL_GROUND_Y - by0) * 2
        dr.line([(gx, gl_y), (gx + cw, gl_y)], fill=(255, 240, 120), width=2)
        dr.line([(gx, gy), (gx, gy + ch + 24)], fill=(50, 75, 36), width=1)
        dr.rectangle((gx, gy, gx + cw, gy + 23), fill=(36, 52, 28))
        dr.text((gx + 6, gy + 4), f"{name} f{fi:02d} (2x)", font=font, fill=(255, 246, 195))
    board.save(out_path)


def export_walk_to_eat_grid(new_walk: list[Image.Image], eat_f0: Image.Image, out_path: Path) -> None:
    font = load_font(15)
    # Crop around character body/feet from 460x250 (ground=228) and 440x302 (ground=254)
    w_crop = (100, 30, 360, 244)  # 260x214, ground_rel = 198
    e_crop = (90, 56, 350, 270)   # 260x214, ground_rel = 198
    pw, ph = 260, 214
    eat_sub = eat_f0.crop(e_crop)
    board = Image.new("RGB", (4 * pw, 4 * (ph + 22)), GRASS_RGB)
    dr = ImageDraw.Draw(board)
    for i in range(16):
        gx, gy = (i % 4) * pw, (i // 4) * (ph + 22)
        w_sub = new_walk[i].crop(w_crop)
        # Ghost eat_f0 behind in cyan-tinted 45% alpha for direct stance-jump inspection
        ghost = eat_sub.copy()
        r, g, b, a = ghost.split()
        ghost = Image.merge("RGBA", (r.point(lambda v: v // 3), g.point(lambda v: min(255, int(v * 1.1))), b.point(lambda v: min(255, int(v * 1.2))), a.point(lambda v: int(v * 0.42))))
        panel = Image.new("RGBA", (pw, ph), (*GRASS_RGB, 255))
        panel.alpha_composite(ghost)
        panel.alpha_composite(w_sub)
        board.paste(panel.convert("RGB"), (gx, gy + 22))
        gl_y = gy + 22 + 198
        dr.line([(gx, gl_y), (gx + pw, gl_y)], fill=(255, 240, 120), width=1)
        dr.rectangle((gx, gy, gx + pw, gy + 21), fill=(36, 52, 28))
        dr.text((gx + 6, gy + 3), f"walk f{i:02d} vs eat f0 ghost", font=font, fill=(255, 246, 195))
    board.save(out_path)


def export_treadmill_compare_gif(old_sheet: Image.Image, new_walk: list[Image.Image], out_path: Path) -> None:
    font = load_font(15)
    old_frames = [
        old_sheet.crop(((i % COLUMNS) * CELL_W, (i // COLUMNS) * CELL_H, ((i % COLUMNS) + 1) * CELL_W, ((i // COLUMNS) + 1) * CELL_H))
        for i in range(N_FRAMES)
    ]
    W_G, H_HALF = 560, 260
    gif_frames: list[Image.Image] = []
    # Run 3 full cycles at 18 FPS display? Use exact 32 frames (2 cycles of 16) at 9 FPS (~111ms)
    # Wait: show old at 11 FPS? Align on common timeline of 36 ticks (~3.6s @ 100ms) so each plays at real speed!
    n_ticks = 36
    dt = 0.09  # 90 ms/tick
    stomp_events: list[tuple[float, float]] = []  # (spawn_time, spawn_scroll_x_offset)
    prev_step = -1
    for tick in range(n_ticks):
        t = tick * dt
        # World travel leftward -> ground scrolls RIGHTWARD at exact REF_SPEED * (1 / 1.0)
        # In atlas pixels (1 atlas px = 0.9984 world px):
        scroll_x = (t * REF_SPEED / (Z_SCALE * BOSS_SCALE))
        old_i = int(t * 11.0) % N_FRAMES
        new_i = int(t * WALK_FPS) % N_FRAMES
        cur_step = 0 if new_i < 8 else 1
        if prev_step != -1 and cur_step != prev_step:
            foot_off = -9.5 if cur_step == 0 else 1.5
            stomp_events.append((t, scroll_x - foot_off))
        prev_step = cur_step
        canvas = Image.new("RGB", (W_G, H_HALF * 2), GRASS_RGB)
        dr = ImageDraw.Draw(canvas)
        for row_idx, (label, fr) in enumerate((
            (f"OLD walk @ 11 FPS  f{old_i:02d} (reverse moonwalk + rubber leg)", old_frames[old_i]),
            (f"NEW walk @  9 FPS  f{new_i:02d} (10/6 split-boot + ground stomp)", new_walk[new_i]),
        )):
            y0 = row_idx * H_HALF
            gy = y0 + 228
            # Lawn stripe + 16px ruler ticks moving rightward as tyrant walks left
            stripe_w = 64
            off_s = int(scroll_x) % (stripe_w * 2)
            for sx in range(-stripe_w * 2 + off_s, W_G + stripe_w * 2, stripe_w * 2):
                dr.rectangle((sx, gy - 44, sx + stripe_w - 1, y0 + H_HALF - 1), fill=(98, 142, 65))
            dr.line([(0, gy), (W_G, gy)], fill=(255, 240, 120), width=2)
            off_t = int(scroll_x) % 16
            for tx in range(-16 + off_t, W_G + 16, 16):
                tick_h = 10 if ((tx - int(scroll_x)) % 64 == 0) else 5
                dr.line([(tx, gy), (tx, gy + tick_h)], fill=(255, 245, 165), width=2)
            thud_y = 0
            if row_idx == 1:
                ov = Image.new("RGBA", (W_G, H_HALF), (0, 0, 0, 0))
                od = ImageDraw.Draw(ov)
                for st_t, st_scr in stomp_events:
                    age = t - st_t
                    if age < 0.0 or age > 0.72:
                        continue
                    if age < 0.10:
                        thud_y = 2
                    cx_e = W_G * 0.5 + (scroll_x - st_scr)
                    cy_e = 228.0
                    ca = max(0, round(220 * (1.0 - age / 0.72)))
                    # Short radial ground cracks
                    for ang_deg in (-160, -25, 20, 155, 180):
                        ar = math.radians(ang_deg)
                        x2 = cx_e + math.cos(ar) * 20.0
                        y2 = cy_e + math.sin(ar) * 7.5
                        od.line([(cx_e, cy_e), (x2, y2)], fill=(45, 26, 14, ca), width=2)
                    # Expanding perspective shock oval
                    if age < 0.34:
                        u = age / 0.34
                        eu = 1.0 - (1.0 - u) ** 2.2
                        rx = 12.0 + 36.0 * eu
                        ry = rx * 0.38
                        oa = max(0, round(230 * (1.0 - u)))
                        od.ellipse((cx_e - rx, cy_e - ry, cx_e + rx, cy_e + ry), outline=(220, 178, 112, oa), width=3)
                    # Twin low dust puffs
                    if age < 0.42:
                        du = age / 0.42
                        da = max(0, round(215 * (1.0 - du)))
                        for sd in (-1.0, 1.0):
                            px_d = cx_e + sd * (10.0 + 28.0 * du)
                            py_d = cy_e - 3.0 - 11.0 * du
                            rad = 6.0 + 4.0 * du
                            od.ellipse((px_d - rad, py_d - rad, px_d + rad, py_d + rad), fill=(196, 172, 134, da), outline=(32, 22, 14, da))
                canvas.paste(ov, (0, y0), ov)
            # Paste frame centered with ground at gy (+2px vertical thud on stomp)
            px_x = (W_G - CELL_W) // 2
            canvas.paste(fr, (px_x, y0 + thud_y), fr)
            dr.rectangle((0, y0, W_G, y0 + 24), fill=(28, 38, 24))
            dr.text((10, y0 + 4), label, font=font, fill=(255, 246, 195))
        dr.line([(0, H_HALF), (W_G, H_HALF)], fill=(255, 255, 255), width=2)
        gif_frames.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
    gif_frames[0].save(out_path, save_all=True, append_images=gif_frames[1:], duration=round(dt * 1000), loop=0, optimize=True)


def export_all4_gif(variants: dict[str, list[Image.Image]], out_path: Path) -> None:
    font = load_font(15)
    names = ["walk", "walk_armless", "walk_alt", "walk_alt_armless"]
    cw, ch = 320, 236
    crop = (70, 22, 390, 250)  # 320x228, ground at 206
    frames: list[Image.Image] = []
    for i in range(N_FRAMES):
        canvas = Image.new("RGB", (cw * 2, ch * 2), GRASS_RGB)
        dr = ImageDraw.Draw(canvas)
        for idx, n in enumerate(names):
            gx, gy = (idx % 2) * cw, (idx // 2) * ch
            sub = variants[n][i].crop(crop)
            canvas.paste(sub, (gx, gy + 8), sub)
            dr.line([(gx, gy + 8 + 206), (gx + cw, gy + 8 + 206)], fill=(255, 240, 120), width=1)
            dr.text((gx + 8, gy + 4), f"{n} f{i:02d}", font=font, fill=(255, 246, 195))
        frames.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
    frames[0].save(out_path, save_all=True, append_images=frames[1:], duration=round(1000.0 / WALK_FPS), loop=0, optimize=True)


def export_transition_gif(new_walk: list[Image.Image], out_path: Path) -> None:
    font = load_font(15)

    def load_row(sheet_name: str, cw: int, ch: int, row: int, count: int) -> list[Image.Image]:
        sh = Image.open(ASSETS_DIR / sheet_name).convert("RGBA")
        out = []
        for i in range(count):
            c = i % COLUMNS
            r = row + i // COLUMNS
            out.append(sh.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)))
        return out

    def normalize(fr: Image.Image, cw: int, ch: int, canvas_w: int = 460, canvas_h: int = 304) -> Image.Image:
        # Lock foot_y = ch // 2 + FOOT_OFFSET to target_foot = canvas_h // 2 + FOOT_OFFSET (255)
        target_foot = canvas_h // 2 + FOOT_OFFSET
        src_foot = ch // 2 + FOOT_OFFSET
        out = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
        out.alpha_composite(fr, ((canvas_w - cw) // 2, target_foot - src_foot))
        return out

    seq: list[tuple[str, Image.Image, int]] = []
    for i in range(16):
        seq.append((f"walk f{i:02d}", normalize(new_walk[i], 460, 250), round(1000 / 9)))
    for i, fr in enumerate(load_row("attack_sheet.png", 440, 302, 0, 10)):
        seq.append((f"eat f{i:02d}", normalize(fr, 440, 302), round(1000 / 11)))
    for i, fr in enumerate(load_row("dual_slam_sheet.png", 440, 302, 0, 12)):
        seq.append((f"dual_slam f{i:02d}", normalize(fr, 440, 302), round(1000 / 12)))
    for i, fr in enumerate(load_row("quake_sheet.png", 440, 302, 0, 12)):
        seq.append((f"ground_quake f{i:02d}", normalize(fr, 440, 302), round(1000 / 12)))
    for i, fr in enumerate(load_row("break_sheet.png", 460, 274, 0, 8)):
        seq.append((f"armor_break f{i:02d}", normalize(fr, 460, 274), round(1000 / 10)))
    for i, fr in enumerate(load_row("break_sheet.png", 460, 274, 4, 8)):
        seq.append((f"stance_break_alt f{i:02d}", normalize(fr, 460, 274), round(1000 / 11)))
    alt_walk = []
    cand_atlas = Image.open(PREVIEW_DIR / "sheet.png").convert("RGBA")
    for i in range(16):
        c, r = i % COLUMNS, 4 + i // COLUMNS
        alt_walk.append(cand_atlas.crop((c * CELL_W, r * CELL_H, (c + 1) * CELL_W, (r + 1) * CELL_H)))
    for i in range(16):
        seq.append((f"walk_alt f{i:02d}", normalize(alt_walk[i], 460, 250), round(1000 / 9)))

    gif_frames: list[Image.Image] = []
    durations: list[int] = []
    for label, fr, dur in seq:
        bg = Image.new("RGB", (460, 304), GRASS_RGB)
        bg.paste(fr, (0, 0), fr)
        dr = ImageDraw.Draw(bg)
        dr.line([(0, 152 + FOOT_OFFSET), (460, 152 + FOOT_OFFSET)], fill=(255, 240, 120), width=2)
        dr.rectangle((0, 0, 460, 24), fill=(28, 38, 24))
        dr.text((10, 4), f"TRANSITION DEMO — {label}", font=font, fill=(255, 246, 195))
        gif_frames.append(bg.convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        durations.append(dur)
    gif_frames[0].save(out_path, save_all=True, append_images=gif_frames[1:], duration=durations, loop=0, optimize=True)


def run_bake(deploy: bool) -> None:
    verify_locked_hashes()
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    # Ensure tmp/.gdignore stays intact
    gdign = PROJECT / "tmp" / ".gdignore"
    if not gdign.exists():
        gdign.write_text("", encoding="utf-8")

    parts = load_parts()
    rear_split = split_leg_part(parts["rear_leg"], ext_px=22, min_scan_y=115)
    front_split = split_leg_part(parts["front_leg"], ext_px=22, min_scan_y=110)
    export_split_diag(rear_split, front_split, PREVIEW_DIR / "walk_parts_split.png")
    print(f"[SPLIT] rear med_seam={rear_split['med_seam']} ankle={rear_split['ankle_pivot']} sole={rear_split['sole_center']}")
    print(f"[SPLIT] front med_seam={front_split['med_seam']} ankle={front_split['ankle_pivot']} sole={front_split['sole_center']}")

    render_frame = make_walk_renderer(parts, rear_split, front_split)
    variant_specs = [
        ("walk", 0, True, False),
        ("walk_armless", 2, True, True),
        ("walk_alt", 4, False, False),
        ("walk_alt_armless", 6, False, True),
    ]
    atlas = Image.new("RGBA", (CELL_W * COLUMNS, CELL_H * 8), (0, 0, 0, 0))
    variants: dict[str, list[Image.Image]] = {}
    metrics: dict[str, dict] = {}
    max_sole_err_px = 0.0
    max_ground_err_px = 0.0
    min_mace_clearance_px = 999.0

    for name, r0, armored, armless in variant_specs:
        frames: list[Image.Image] = []
        v_meta: list[dict] = []
        for i in range(N_FRAMES):
            rig_im, fm = render_frame(i, armored=armored, armless=armless)
            cell, dst_x, dst_y = fit_to_cell(rig_im)
            bb = cell.getbbox()
            assert bb is not None and bb[0] >= 4 and bb[1] >= 4 and bb[2] <= CELL_W - 4 and bb[3] <= CELL_H - 4, f"{name}[{i}] clipped: {bb}"

            # Verify stance sole linear accuracy & ground contact (convert rig -> atlas px)
            for side, base_cx, base_gy in (("rear", REAR_STANCE_CX, REAR_GROUND_Y), ("front", FRONT_STANCE_CX, FRONT_GROUND_Y)):
                if fm[f"{side}_stance"]:
                    ideal_x_rig = base_cx + fm[f"{side}_dx"]
                    err_atlas = abs((fm[f"{side}_sole_x_rig"] - ideal_x_rig) * RIG_SCALE)
                    g_err_atlas = abs((fm[f"{side}_bot_y_rig"] - base_gy) * RIG_SCALE)
                    max_sole_err_px = max(max_sole_err_px, err_atlas)
                    max_ground_err_px = max(max_ground_err_px, g_err_atlas)
                    fm[f"{side}_sole_err_atlas"] = round(err_atlas, 3)
                    fm[f"{side}_ground_err_atlas"] = round(g_err_atlas, 3)
                    assert err_atlas <= 0.5, f"{name}[{i}] {side} sole error {err_atlas:.3f}px > 0.5px"
                    assert g_err_atlas <= 1.0, f"{name}[{i}] {side} ground error {g_err_atlas:.3f}px > 1.0px"

            # Verify far mace clearance >= 4 atlas px above nominal ground (228)
            far_mace_bot_cell = fm["far_w_bot_y_rig"] * RIG_SCALE + dst_y
            clearance = NOMINAL_GROUND_Y - far_mace_bot_cell
            min_mace_clearance_px = min(min_mace_clearance_px, clearance)
            fm["far_mace_bot_cell"] = round(far_mace_bot_cell, 2)
            fm["far_mace_clearance_px"] = round(clearance, 2)
            assert clearance >= 4.0, f"{name}[{i}] far mace clearance {clearance:.2f}px < 4.0px (bot={far_mace_bot_cell:.1f})"

            frames.append(cell)
            v_meta.append(fm)
            atlas.alpha_composite(cell, ((i % COLUMNS) * CELL_W, (r0 + i // COLUMNS) * CELL_H))

        # Contralateral check on f0 (rear forward) vs f8 (front forward)
        if not armless:
            assert v_meta[0]["near_hand_x"] < v_meta[8]["near_hand_x"], f"{name}: near arm not contralateral!"
            assert v_meta[0]["far_hand_x"] > v_meta[8]["far_hand_x"], f"{name}: far arm not contralateral!"

        variants[name] = frames
        metrics[name] = {
            "frames": v_meta,
            "f0_rear_foot_x": round(REAR_STANCE_CX + v_meta[0]["rear_dx"], 2),
            "f0_front_foot_x": round(FRONT_STANCE_CX + v_meta[0]["front_dx"], 2),
            "f8_rear_foot_x": round(REAR_STANCE_CX + v_meta[8]["rear_dx"], 2),
            "f8_front_foot_x": round(FRONT_STANCE_CX + v_meta[8]["front_dx"], 2),
        }

    # Confirm alternating crossover actually passes!
    w0 = metrics["walk"]
    assert w0["f0_rear_foot_x"] < w0["f0_front_foot_x"], "f0 rear should be ahead of front"
    assert w0["f8_front_foot_x"] < w0["f8_rear_foot_x"], "f8 front should pass ahead of rear"

    cand_sheet = PREVIEW_DIR / "sheet.png"
    atlas.save(cand_sheet)
    print(f"[BAKED] Candidate sheet.png {atlas.size} -> {cand_sheet}")
    print(f"[ASSERT OK] max_sole_err={max_sole_err_px:.3f}px (<=0.5), max_ground_err={max_ground_err_px:.3f}px (<=1.0), min_mace_clearance={min_mace_clearance_px:.2f}px (>=4.0)")
    print(f"[CROSSOVER] f0: rear={w0['f0_rear_foot_x']} < front={w0['f0_front_foot_x']} | f8: front={w0['f8_front_foot_x']} < rear={w0['f8_rear_foot_x']}")

    summary = {
        "rig_to_world": RIG_TO_WORLD,
        "walk_fps": WALK_FPS,
        "stance_ratio": STANCE_RATIO,
        "stride_half_rig": round(STRIDE_HALF, 4),
        "stance_travel_rig": round(STANCE_TRAVEL_RIG, 4),
        "rear_stance_cx": REAR_STANCE_CX,
        "front_stance_cx": FRONT_STANCE_CX,
        "lift_px": LIFT_PX,
        "max_sole_err_atlas_px": round(max_sole_err_px, 4),
        "max_ground_err_atlas_px": round(max_ground_err_px, 4),
        "min_mace_clearance_atlas_px": round(min_mace_clearance_px, 2),
        "variants": metrics,
    }
    (PREVIEW_DIR / "walk_metrics.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")

    # Export QA visuals
    old_sheet = Image.open(ASSETS_DIR / "sheet.png").convert("RGBA")
    atk_sheet = Image.open(ASSETS_DIR / "attack_sheet.png").convert("RGBA")
    eat_f0 = atk_sheet.crop((0, 0, 440, 302))
    export_seams_2x(variants, PREVIEW_DIR / "walk_seams_2x.png")
    export_walk_to_eat_grid(variants["walk"], eat_f0, PREVIEW_DIR / "walk_to_eat_16phases.png")
    export_treadmill_compare_gif(old_sheet, variants["walk"], PREVIEW_DIR / "walk_treadmill_compare.gif")
    export_all4_gif(variants, PREVIEW_DIR / "walk_all4_variants.gif")
    export_transition_gif(variants["walk"], PREVIEW_DIR / "walk_transition_demo.gif")
    print(f"[QA VISUALS] Exported all preview artifacts to {PREVIEW_DIR}")

    if deploy:
        shutil.copy2(cand_sheet, ASSETS_DIR / "sheet.png")
        manifest_path = ASSETS_DIR / "sheet.json"
        raw_text = manifest_path.read_text(encoding="utf-8")
        manifest = json.loads(raw_text)
        walk_names = {"walk", "walk_armless", "walk_alt", "walk_alt_armless"}
        patched = 0
        for anim in manifest["animations"]:
            if anim["name"] in walk_names:
                anim["fps"] = WALK_FPS
                patched += 1
        assert patched == 4, f"Expected 4 walk anims, patched {patched}"
        assert len(manifest["animations"]) == 23
        assert sum(int(a["count"]) for a in manifest["animations"]) == 260
        manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        verify_locked_hashes()
        print(f"[DEPLOYED] Replaced sheet.png and updated {patched} walk fps -> {WALK_FPS} in sheet.json.")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--deploy", action="store_true", help="Copy candidate sheet.png to assets and patch walk fps in sheet.json")
    args = parser.parse_args()
    run_bake(args.deploy)


if __name__ == "__main__":
    main()
