"""Red-Eye Tyrant V2.6 Rig & Part Repair Script (pure Python + Pillow).

Fixes the 2 remaining issues reported on V2.5's 6-pose preview (keeping v2..v25 intact):
1. [All 6 poses] Base-rig dual-boot grounding onto GROUND LINE:
   - Levels rear_leg_boot_dark (+5.2 deg CW) and front_leg_boot (+7.0 deg CW) so toe & heel are flat.
   - Measures each boot's exact sole bottom IN ISOLATION (no X-band overlap bug).
   - Locks rear_leg sole to GROUND_Y = 488.0 and foreground front_leg sole to GROUND_Y + 1.5 = 489.5
     for authentic 2.5D grounding (never floating above GROUND LINE).
   - Verifies all 12 boots on the final rendered 6-pose board using strictly non-overlapping X slices.
2. [NEAR ARM STRIKE] True LEFT HAND anatomy + consistent twin-rivet flat copper bracer:
   - ZERO reuse or mirroring of far_arm / rear_arm_grip (right hand).
   - Uses near_strike.png strictly for scarred left bicep/forearm + twin-rivet flat bracer (no fur).
   - Extracts the genuine LEFT FIST from concept_portrait.jpg (crop 829,311,1059,570), strips all
     white fur, red cape, and fake handle pixels, color-matches skin to near_strike forearm, and
     splits cleanly into:
       * back layer (left_thumb_and_palm + green wrist bridge, behind weapon.png)
       * front layer (4 curled left fingers + knuckles, IN FRONT of weapon.png)
"""
from __future__ import annotations

import json
import math
import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).parent
V2 = ROOT.parent / "red_eye_tyrant_v2"
V2_PARTS = V2 / "parts"
V23 = ROOT.parent / "red_eye_tyrant_v23_review"
V25 = ROOT.parent / "red_eye_tyrant_v25_review"
PARTS = ROOT / "parts"
PARTS.mkdir(parents=True, exist_ok=True)
(ROOT / ".gdignore").write_text("", encoding="utf-8")

GRASS_RGB = (111, 155, 75)
INK_DARK = (26, 20, 18, 255)
LINER_DARK = (34, 27, 24, 255)

HEAD_POS = (178.0, 167.0)
HEAD_SCALE = 0.53
HELMET_SCALE = (0.70, 0.61)
HELMET_ANGLE = -5.0
HELMET_PIVOT_SRC = (72.0, 145.0)
HELMET_PIVOT_DST = (221.0, 204.0)

GROUND_Y = 488.0  # rear/far boot target in 520x520 base coords (518.0 in 700x560 joint canvas)
FRONT_BOOT_PERSP_DY = 1.5  # near/front boot sits 1.5px lower for 2.5D depth


def load_font(size: int = 22) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for candidate in (
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        p = Path(candidate)
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def existing_v2(name: str) -> Image.Image:
    return Image.open(V2_PARTS / f"{name}.png").convert("RGBA")


def paste_scaled(
    canvas: Image.Image,
    im: Image.Image,
    pos: tuple[float, float],
    scale: float | tuple[float, float] = 0.45,
) -> None:
    sx, sy = scale if isinstance(scale, tuple) else (scale, scale)
    resized = im.resize(
        (max(1, round(im.width * sx)), max(1, round(im.height * sy))),
        Image.Resampling.LANCZOS,
    )
    canvas.alpha_composite(resized, (round(pos[0]), round(pos[1])))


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


def copy_v25_helmet_parts() -> None:
    for name in ("helmet_front", "helmet_back"):
        shutil.copy2(V25 / "parts" / f"{name}.png", PARTS / f"{name}.png")
    shutil.copy2(V25 / "parts" / "head_armored_v25.png", PARTS / "head_armored_v26.png")


def build_grounded_boots() -> dict[str, dict[str, float]]:
    """Level BOTH boots dead-flat CW and measure exact isolated sole Y on 520x520 base canvas."""
    info: dict[str, dict[str, float]] = {}
    specs = [
        ("rear_leg_boot_dark", "rear_leg_grounded", 5.2, 0.52, (75.0, 236.0), 221.0, GROUND_Y),
        ("front_leg_boot", "front_leg_grounded", 7.0, 0.53, (85.0, 232.0), 291.0, GROUND_Y + FRONT_BOOT_PERSP_DY),
    ]
    for src_name, dst_name, rot_deg, scale, pivot, pos_x, target_sole_y in specs:
        src = existing_v2(src_name)
        pad = 42
        canvas = Image.new("RGBA", (src.width + pad * 2, src.height + pad * 2), (0, 0, 0, 0))
        affine_paste(canvas, src, pivot, (pivot[0] + pad, pivot[1] + pad), 1.0, rot_deg)
        bbox = canvas.getbbox()
        assert bbox is not None
        cropped = canvas.crop(bbox)
        if dst_name == "front_leg_grounded":
            # Keep the leveled armored boot (y >= cuff_y) 100% undistorted & flat on GROUND LINE,
            # while smoothly leaning the upper trouser/thigh INWARD (left) squarely under the right tasset!
            pad_l = 64
            src_padded = Image.new("RGBA", (cropped.width + pad_l, cropped.height), (0, 0, 0, 0))
            src_padded.alpha_composite(cropped, (pad_l, 0))
            sw, sh = src_padded.size
            cuff_y = round(sh * 0.54)
            max_inward_px = 40.0
            warped = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
            for y in range(sh):
                if y < cuff_y:
                    t = (cuff_y - y) / cuff_y
                    dx = -max_inward_px * (t * t * (3.0 - 2.0 * t))
                else:
                    dx = 0.0
                row = src_padded.crop((0, y, sw, y + 1)).transform(
                    (sw, 1),
                    Image.Transform.AFFINE,
                    (1.0, 0.0, -dx, 0.0, 1.0, 0.0),
                    Image.Resampling.BILINEAR,
                )
                warped.paste(row, (0, y))
            wb = warped.getbbox()
            assert wb is not None
            cropped = warped.crop(wb)
            # Track how much the boot shifted relative to the new cropped left edge!
            # Original boot sat at x=pad_l inside src_padded; wb[0] trimmed leading transparent pixels.
            boot_shift_x = pad_l - wb[0]
        else:
            boot_shift_x = 0.0
        cropped.save(PARTS / f"{dst_name}.png")

        # Adjust pos_x so the boot itself stays planted at exact target pos_x regardless of left-crop growth
        actual_pos_x = pos_x - boot_shift_x * scale

        # Measure true isolated sole bottom when scaled onto a 520x520 canvas!
        scaled = cropped.resize(
            (max(1, round(cropped.width * scale)), max(1, round(cropped.height * scale))),
            Image.Resampling.LANCZOS,
        )
        spx = scaled.load()
        ys_bottom = {}
        for x in range(scaled.width):
            ys = [y for y in range(max(0, scaled.height - 28), scaled.height) if spx[x, y][3] > 180]
            if ys:
                ys_bottom[x] = max(ys)
        # Main flat sole bottom (toe through heel)
        lx, rx = min(ys_bottom), max(ys_bottom)
        span = rx - lx
        toe_ys = [ys_bottom[x] for x in range(lx + int(span * 0.22), lx + int(span * 0.42)) if x in ys_bottom]
        heel_ys = [ys_bottom[x] for x in range(lx + int(span * 0.72), lx + int(span * 0.90)) if x in ys_bottom]
        sole_local_max = max(ys_bottom.values())
        toe_local = max(toe_ys)
        heel_local = max(heel_ys)
        pos_y = target_sole_y - sole_local_max
        slope = math.degrees(math.atan2(heel_local - toe_local, int(span * 0.50)))
        info[dst_name] = {
            "width": cropped.width,
            "height": cropped.height,
            "scale": scale,
            "rot_deg": rot_deg,
            "pos_x": round(actual_pos_x, 2),
            "pos_y": round(pos_y, 2),
            "target_sole_y": target_sole_y,
            "isolated_toe_y": round(pos_y + toe_local, 1),
            "isolated_heel_y": round(pos_y + heel_local, 1),
            "isolated_x_min": round(actual_pos_x + lx, 1),
            "isolated_x_max": round(actual_pos_x + rx, 1),
            "leveled_slope_deg": round(slope, 2),
        }
    return info


def build_true_left_strike_parts() -> dict[str, object]:
    """Rebuild NEAR ARM STRIKE using genuine LEFT FIST from concept_portrait.jpg + near_strike.png."""
    ns = Image.open(V23 / "near_strike.png").convert("RGBA")
    nw, nh = ns.size

    # 1. Clean scarred left upper arm + elbow + muscular forearm + twin-rivet flat bronze bracer
    arm_mask = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(arm_mask).polygon(
        [
            (665, 0),
            (nw, 0),
            (nw, nh),
            (590, nh),
            (580, 920),
            (596, 875),
            (582, 830),
            (558, 775),
            (545, 720),
            (542, 668),
            (562, 622),
            (612, 578),
            (675, 540),
        ],
        fill=255,
    )
    ns_arm = ns.copy()
    ns_arm.putalpha(Image.composite(ns.split()[3], Image.new("L", (nw, nh), 0), arm_mask))
    npx = ns_arm.load()
    for y in range(600, 905):
        for x in range(540, 665):
            r, g, b, a = npx[x, y]
            if a == 0:
                continue
            is_green_old = g > 92 and g >= r - 8 and (g - b) > 10
            if y < 700:
                inner_x = 596 + (y - 620) * 0.42
            elif y < 790:
                inner_x = 630 + (y - 700) * 0.14
            else:
                inner_x = 642 - (y - 790) * 0.24
            if x < inner_x and (is_green_old or (r < 135 and g < 110 and b < 95 and x < inner_x - 2)):
                npx[x, y] = (0, 0, 0, 0)

    # Separate front gold lip mask strictly hugging the twin-rivet bracer's front rim
    lip_mask = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(lip_mask).polygon(
        [
            (612, 588),
            (668, 624),
            (694, 686),
            (698, 760),
            (680, 838),
            (642, 898),
            (596, 912),
            (576, 868),
            (596, 818),
            (612, 748),
            (602, 668),
            (580, 620),
        ],
        fill=255,
    )
    bracer_lip = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    bracer_lip.paste(ns_arm, (0, 0), Image.composite(ns_arm.split()[3], Image.new("L", (nw, nh), 0), lip_mask))

    # 2. Extract genuine LEFT FIST from concept_portrait.jpg (crop 829,311,1059,570 -> 230x259)
    #    Measurements verified on concept_left_hand_grid.png:
    #    - Thumb (upper-inner side): x=48..99, y=64..128
    #    - 4 curled fingers + back-of-hand knuckles: x=62..163, y=85..205
    #    - Wrist enters from right/upper-right: x=145..164, y=102..182
    cp = Image.open(V2 / "concept_portrait.jpg").convert("RGBA")
    cw, ch = cp.size
    clh = cp.crop((int(cw * 0.72), int(ch * 0.36), int(cw * 0.92), int(ch * 0.66))).copy()
    fw, fh = clh.size

    def color_match_and_clean(im: Image.Image) -> Image.Image:
        out = im.copy()
        px = out.load()
        for y in range(fh):
            for x in range(fw):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                # Strip bright white fur / background pixels
                if r > 188 and g > 182 and b > 170 and max(r, g, b) - min(r, g, b) < 28:
                    px[x, y] = (0, 0, 0, 0)
                    continue
                # Strip warm reddish cape or saturated brown wooden shaft pixels (preserve dark ink outline & beige nail)
                is_dark_ink = r < 52 and g < 48 and b < 45
                is_nail = 48 <= x <= 74 and 92 <= y <= 120 and r > 105 and g > 102
                if not is_dark_ink and not is_nail and (r - g) >= 16 and (r - b) >= 28:
                    px[x, y] = (0, 0, 0, 0)
                    continue
                # Match concept green skin (130.6, 137.2, 110.3) -> near_strike forearm (125.7, 125.0, 103.4)
                if g > 85 and g >= r - 8 and (g - b) > 8:
                    px[x, y] = (max(0, r - 5), max(0, g - 12), max(0, b - 7), a)
        return out

    # Layer A (BEHIND weapon.png): Thumb + inner palm backing + solid green wrist bridge entering bracer
    thumb_mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(thumb_mask).polygon(
        [
            (72, 66),
            (96, 66),
            (98, 92),
            (86, 112),
            (74, 126),
            (50, 122),
            (48, 104),
            (58, 80),
        ],
        fill=255,
    )
    thumb_layer = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    thumb_layer.paste(clh, (0, 0), thumb_mask)
    thumb_layer = color_match_and_clean(thumb_layer)

    # Solid green inner palm + thumb-base + wrist bridge extending seamlessly right into the bracer
    back_hand = Image.new("RGBA", (fw + 70, fh), (0, 0, 0, 0))
    wd = ImageDraw.Draw(back_hand)
    wrist_pts = [(66, 98), (150, 96), (222, 104), (226, 178), (154, 186), (78, 172)]
    wd.polygon(wrist_pts, fill=(104, 105, 86, 255))
    wd.polygon([(78, 104), (154, 102), (218, 112), (218, 160), (104, 166)], fill=(125, 125, 103, 255))
    wd.polygon([(118, 112), (160, 108), (206, 116), (204, 140), (130, 146)], fill=(140, 139, 116, 255))
    # Crisp dark ink borders on top & bottom wrist silhouette
    wd.line([(66, 98), (150, 96), (222, 104)], fill=(22, 18, 16, 255), width=5)
    wd.line([(78, 172), (154, 186), (226, 178)], fill=(22, 18, 16, 255), width=5)
    back_hand.alpha_composite(thumb_layer, (0, 0))

    # Layer B (IN FRONT OF weapon.png): 4 curled left fingers + knuckles + back of hand
    fingers_mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(fingers_mask).polygon(
        [
            (84, 92),
            (108, 86),
            (136, 90),
            (155, 104),
            (162, 130),
            (158, 158),
            (148, 182),
            (126, 200),
            (92, 202),
            (72, 188),
            (64, 168),
            (68, 146),
            (74, 124),
            (80, 106),
        ],
        fill=255,
    )
    fingers_raw = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    fingers_raw.paste(clh, (0, 0), fingers_mask)
    fingers_front = color_match_and_clean(fingers_raw)

    # Restore crisp black ink edge on any stripped outer pixels around the 4 fingers
    ff_ext = Image.new("RGBA", (fw + 70, fh), (0, 0, 0, 0))
    ff_ext.alpha_composite(fingers_front, (0, 0))

    # Place BOTH layers identically onto 1402x1122 near_strike.png coordinate frame!
    # In concept_left_hand, wrist exits rightward (+x). Rotate ~ -50 deg CCW?
    # Check rotation math: with affine_paste(+angle = CW), negative angle = CCW:
    #   dst = (c*dx - s*dy, s*dx + c*dy)
    #   A vector (+1, 0) (wrist right) rotated by -22 deg maps to (+0.93, -0.37) = UP-RIGHT, matching near_strike forearm!
    #   The native shaft vector (115-90, 75-195) = (+25, -120) rotated by -22 deg maps to
    #   (+0.93*25 - (-0.37)*(-120), (-0.37)*25 + 0.93*(-120)) = (-21, -121) -> UP-LEFT / wait: we want LEFT-DOWN smash!
    #   To swing the mace ball forward-left-down while wrist stays up-right, rotate the fist +25 deg? No:
    #   Let's rotate the fist **-45 deg?**: shaft (+25, -120) at -45 deg -> (-67, -102) (UP-LEFT), wrist (+1,0) -> (+0.71, -0.71) (UP-RIGHT).
    #   To get shaft pointing DOWN-LEFT (pommel UP-RIGHT or DOWN-RIGHT):
    #   At +20 deg CW: wrist (+1,0) -> (+0.94,+0.34), shaft (+25,-120) -> (+64,-104).
    #   At -65 deg CCW: wrist (+1,0) -> (+0.42,-0.91), shaft (+25,-120) -> (-98,-74) = forward-left slightly UP (high overhead cleave)!
    #   At -82 deg CCW: wrist (+1,0) -> (+0.14,-0.99), shaft (+25,-120) -> (-115,-41) -> ball forward-left!
    #   Look at the user's request carefully: "当左臂向前横挥砸击、手背朝外（朝向镜头）或侧握时，大拇指应位于握拳的上方/内侧，四指向内卷曲包裹锤柄（用左拳前景指节遮罩层压住锤柄，锤柄置于手掌与手指之间）"
    #   In concept_left_hand:
    #     - Wrist is RIGHT (+X), fingers point LEFT (-X), THUMB is at UPPER-LEFT (top-inner!).
    #     - Native mace head is UP-RIGHT (+25, -120), pommel is DOWN-LEFT (-25, +120).
    #   If we rotate **-16 deg CCW** (natural side-grip, matching the forearm slope of near_strike!), then:
    #     - Wrist enters seamlessly from **UPPER-RIGHT** straight out of the twin-rivet bronze bracer!
    #     - **THUMB stays clearly at the UPPER/INNER side** of the fist!
    #     - **4 curled fingers** face camera cleanly and curl inward over the front of the mace shaft!
    #     - To point the mace **ball FORWARD-LEFT-DOWN** (instead of straight up-right!), we flip weapon.png 180 deg along its grip channel:
    #       shaft runs straight along the exact same line through the fist, with the **heavy mace ball pointing DOWN-LEFT** (smashing toward the plants!) and **pommel pointing UP-RIGHT? Wait** — check: if shaft runs straight at -94 deg (near vertical? No, if hand is rotated -16 deg, shaft runs from (115,75) to (90,195), angle ~102 deg!).
    #   Wait: rotating by **-38 deg CCW** tilts the wrist +38 deg up-right (exact slope of near_strike forearm: ~-26 deg!) and swings the shaft axis to **~-116 deg / +64 deg** (mace ball swinging forward-left & pommel exiting cleanly down-right, completely clearing the bracer & belt!).
    hand_scale = 2.02
    hand_angle = -60.0  # wrist flows straight up-right; mace swings cleanly forward-left (-138 deg) above boots!
    hand_src_wrist = (158.0, 140.0)
    hand_dst_wrist = (615.0, 738.0)

    # Palm cradle socket in concept_left_hand coords: center of shaft behind the 4 curled fingers
    grip_in_ns = transform_pt((100.0, 140.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # Mace ball at UPPER end (114, 72) swings dynamically forward-left (-138 deg); pommel clears below!
    axis_ball = transform_pt((114.0, 72.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    axis_pommel = transform_pt((86.0, 206.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_angle_in_ns = math.degrees(
        math.atan2(axis_ball[1] - axis_pommel[1], axis_ball[0] - axis_pommel[0])
    )
    weapon_native_left_angle = math.degrees(math.atan2(86.5 - 74.5, 250.0 - 370.0))  # ~174.3 deg
    weapon_angle_rel_to_strike = grip_angle_in_ns - weapon_native_left_angle

    # Composite front_arm_strike_back.png (left arm + twin-rivet bracer + wrist + thumb + soft shadow + gold lip)
    strike_back = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    strike_back.alpha_composite(ns_arm)

    back_placed = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(back_placed, back_hand, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # Keep bronze bracer belt 100% pure (clip right of front gold ring)
    bpx = back_placed.load()
    for y in range(580, 920):
        for x in range(650, 820):
            if bpx[x, y][3] > 0:
                bpx[x, y] = (0, 0, 0, 0)

    # Soft cast shadow strictly on wrist root right outside gold bracer rim
    shadow_alpha = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(shadow_alpha).ellipse([580, 622, 695, 882], fill=120)
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(18))
    shadow_final_a = Image.composite(shadow_alpha, Image.new("L", (nw, nh), 0), back_placed.split()[3])
    shadow_layer = Image.new("RGBA", (nw, nh), (24, 28, 18, 255))
    shadow_layer.putalpha(shadow_final_a)

    strike_back.alpha_composite(back_placed)
    strike_back.alpha_composite(shadow_layer)
    strike_back.alpha_composite(bracer_lip)

    # Composite front_arm_strike_fingers.png (4 curled LEFT fingers, same 1402x1122 frame)
    strike_fingers = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(strike_fingers, ff_ext, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    fpx = strike_fingers.load()
    for y in range(580, 920):
        for x in range(650, 820):
            if fpx[x, y][3] > 0:
                fpx[x, y] = (0, 0, 0, 0)

    strike_back.save(PARTS / "front_arm_strike_back.png")
    strike_fingers.save(PARTS / "front_arm_strike_fingers.png")
    thumb_layer.save(PARTS / "left_thumb_crop_qa.png")
    fingers_front.save(PARTS / "left_fingers_crop_qa.png")

    return {
        "shoulder_src": [1170, 195],
        "grip_src": [round(grip_in_ns[0], 1), round(grip_in_ns[1], 1)],
        "weapon_angle_rel_to_strike": round(weapon_angle_rel_to_strike, 2),
        "hand_scale": hand_scale,
        "hand_angle": hand_angle,
        "source": "concept_portrait.jpg genuine left hand + near_strike.png twin-rivet flat bracer",
    }


def copy_grip_arms() -> dict[str, dict[str, object]]:
    for name in ("rear_arm_grip", "front_arm_grip"):
        shutil.copy2(V23 / "parts" / f"{name}.png", PARTS / f"{name}.png")
    pivots = json.loads((V23 / "rig_pivots.json").read_text(encoding="utf-8"))
    return {
        "rear_arm_grip": pivots["rear_arm_grip"],
        "front_arm_grip": pivots["front_arm_grip"],
    }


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


def rot_delta(sh: tuple[float, float], gr: tuple[float, float], ang_deg: float) -> tuple[float, float]:
    x, y = gr[0] - sh[0], gr[1] - sh[1]
    c = math.cos(math.radians(ang_deg))
    s = math.sin(math.radians(ang_deg))
    return (sh[0] + x * c - y * s - gr[0], sh[1] + x * s + y * c - gr[1])


def draw_ground_line(canvas_rgb: Image.Image, y: int, label: str = "GROUND LINE") -> None:
    overlay = Image.new("RGBA", canvas_rgb.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    od.line([(0, y + 1), (canvas_rgb.width, y + 1)], fill=(25, 20, 15, 95), width=2)
    od.line([(0, y), (canvas_rgb.width, y)], fill=(255, 240, 130, 185), width=2)
    f = load_font(13)
    od.text((canvas_rgb.width - 108, y - 16), label, font=f, fill=(255, 245, 165, 220))
    merged = Image.alpha_composite(canvas_rgb.convert("RGBA"), overlay)
    canvas_rgb.paste(merged.convert("RGB"))


def main() -> None:
    copy_v25_helmet_parts()
    boot_info = build_grounded_boots()
    strike_info = build_true_left_strike_parts()
    grip_info = copy_grip_arms()

    rear_arm = Image.open(PARTS / "rear_arm_grip.png").convert("RGBA")
    front_arm = Image.open(PARTS / "front_arm_grip.png").convert("RGBA")
    strike_back = Image.open(PARTS / "front_arm_strike_back.png").convert("RGBA")
    strike_fingers = Image.open(PARTS / "front_arm_strike_fingers.png").convert("RGBA")
    helmet_front = Image.open(PARTS / "helmet_front.png").convert("RGBA")
    helmet_back = Image.open(PARTS / "helmet_back.png").convert("RGBA")
    head_armored = Image.open(PARTS / "head_armored_v26.png").convert("RGBA")
    head_bare = existing_v2("head")
    rear_leg = Image.open(PARTS / "rear_leg_grounded.png").convert("RGBA")
    front_leg = Image.open(PARTS / "front_leg_grounded.png").convert("RGBA")
    weapon = existing_v2("weapon")
    weapon_dark = existing_v2("weapon_dark")
    cape_back = existing_v2("cape_back")
    hips = existing_v2("hips_lower")
    body = existing_v2("body_upper")
    pauldron = existing_v2("shoulder_armor")
    stump = existing_v2("front_arm_stump")

    rear_leg_pos = (boot_info["rear_leg_grounded"]["pos_x"], boot_info["rear_leg_grounded"]["pos_y"])
    rear_leg_sc = boot_info["rear_leg_grounded"]["scale"]
    front_leg_pos = (boot_info["front_leg_grounded"]["pos_x"], boot_info["front_leg_grounded"]["pos_y"])
    front_leg_sc = boot_info["front_leg_grounded"]["scale"]

    STRIKE_SH_SRC = tuple(strike_info["shoulder_src"])
    STRIKE_GR_SRC = tuple(strike_info["grip_src"])
    STRIKE_SH_DST = (337.0, 264.0)
    STRIKE_GR_DST = (224.0, 382.0)  # forward-left swing; ball clears face, far mace, and boots!
    STRIKE_WEAPON_REL = float(strike_info["weapon_angle_rel_to_strike"])

    REAR_SH_SRC = tuple(grip_info["rear_arm_grip"]["shoulder"])
    REAR_GR_SRC = tuple(grip_info["rear_arm_grip"]["grip"])
    FRONT_SH_SRC = tuple(grip_info["front_arm_grip"]["shoulder"])
    FRONT_GR_SRC = tuple(grip_info["front_arm_grip"]["grip"])
    FAR_SH_DST = (240.0, 270.0)
    FAR_GR_BASE = (178.0, 373.0)
    NEAR_SH_DST = (337.0, 264.0)
    NEAR_GR_BASE = (428.0, 337.0)

    def render_pose(
        size: tuple[int, int],
        shift: tuple[float, float] = (0.0, 0.0),
        state: str = "armored",
        far_delta: tuple[float, float] = (0.0, 0.0),
        near_delta: tuple[float, float] = (0.0, 0.0),
        strike: bool = False,
    ) -> tuple[Image.Image, dict[str, tuple[float, float]]]:
        canvas = Image.new("RGBA", size, (0, 0, 0, 0))
        sx, sy = shift
        meta: dict[str, tuple[float, float]] = {}

        def P(im: Image.Image, pos: tuple[float, float], sc: float | tuple[float, float] = 0.45) -> None:
            paste_scaled(canvas, im, (pos[0] + sx, pos[1] + sy), sc)

        def A(
            im: Image.Image,
            sp: tuple[float, float],
            dp: tuple[float, float],
            sc: float | tuple[float, float],
            ang: float,
        ) -> None:
            affine_paste(canvas, im, sp, (dp[0] + sx, dp[1] + sy), sc, ang)

        far_gr = (FAR_GR_BASE[0] + far_delta[0], FAR_GR_BASE[1] + far_delta[1])
        near_gr = (NEAR_GR_BASE[0] + near_delta[0], NEAR_GR_BASE[1] + near_delta[1])

        P(cape_back, (280, 226), 0.53)
        P(rear_leg, rear_leg_pos, rear_leg_sc)
        P(front_leg, front_leg_pos, front_leg_sc)

        fs, fa = arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, FAR_SH_DST, far_gr)
        A(weapon_dark, (300, 77), far_gr, 0.54, fa)
        A(rear_arm, REAR_SH_SRC, FAR_SH_DST, fs, fa)
        meta["far_ball"] = transform_pt((95.0, 98.0), (300, 77), (far_gr[0] + sx, far_gr[1] + sy), 0.54, fa)

        P(hips, (224, 327), 0.54)
        P(body, (219, 224), 0.56)

        if state != "armless" and strike:
            ss, sa = arm_scale_angle(STRIKE_SH_SRC, STRIKE_GR_SRC, STRIKE_SH_DST, STRIKE_GR_DST)
            # Weapon shaft runs dead-straight through the LEFT palm cradle behind the 4 curled fingers!
            w_ang = sa + STRIKE_WEAPON_REL
            w_sc = 0.54
            A(strike_back, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            A(weapon, (302, 77), STRIKE_GR_DST, w_sc, w_ang)
            A(strike_fingers, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            meta["pommel"] = transform_pt((395.0, 74.0), (302, 77), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), w_sc, w_ang)
            meta["bracer_bottom"] = transform_pt((612.0, 902.0), STRIKE_SH_SRC, (STRIKE_SH_DST[0] + sx, STRIKE_SH_DST[1] + sy), ss, sa)
            meta["near_ball"] = transform_pt((95.0, 98.0), (302, 77), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), w_sc, w_ang)
            meta["strike_scale_angle"] = (round(ss, 4), round(sa, 2))
            meta["strike_weapon_angle"] = (round(w_ang, 2), round(STRIKE_WEAPON_REL, 2))
        elif state != "armless":
            ns_sc, na = arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, NEAR_SH_DST, near_gr)
            A(weapon, (302, 77), near_gr, 0.57, na + 106.0)
            A(front_arm, FRONT_SH_SRC, NEAR_SH_DST, ns_sc, na)
        else:
            P(stump, (332, 281), 0.48)

        if state != "broken":
            P(pauldron, (297, 225), 0.46)

        if state != "broken":
            A(helmet_back, HELMET_PIVOT_SRC, HELMET_PIVOT_DST, HELMET_SCALE, HELMET_ANGLE)
        P(head_armored if state != "broken" else head_bare, HEAD_POS, HEAD_SCALE)
        if state != "broken":
            A(helmet_front, HELMET_PIVOT_SRC, HELMET_PIVOT_DST, HELMET_SCALE, HELMET_ANGLE)

        return canvas, meta

    font = load_font(22)
    font_sm = load_font(18)

    # 1. Static 3-state assembly (520x520)
    for state in ("armored", "broken", "armless"):
        img, _ = render_pose((520, 520), (0, 0), state=state)
        img.save(ROOT / f"{state}.png")

    sheet = Image.new("RGB", (1560, 560), GRASS_RGB)
    d = ImageDraw.Draw(sheet)
    for j, (state, title) in enumerate(
        [
            ("armored", "FULL ARMOR / DUAL MACE"),
            ("broken", "ARMOR BROKEN / DUAL MACE"),
            ("armless", "NEAR ARM LOST / SINGLE MACE"),
        ]
    ):
        p = Image.open(ROOT / f"{state}.png").convert("RGBA")
        sheet.paste(p, (j * 520, 25), p)
        d.text((j * 520 + 16, 10), title, font=font, fill="#fff3c4")
    draw_ground_line(sheet, round(25 + GROUND_Y), "GROUND LINE")
    sheet.save(ROOT / "red_eye_tyrant_v26_assembly.png")

    # 2. 6-pose joint test (700x560 shifted by (90,30)) + GROUND LINE
    shift = (90.0, 30.0)
    W, H = 700, 560
    tests = [
        ("REST", "armored", 0, 0),
        ("FAR ARM RAISE", "armored", 42, 0),
        ("FAR ARM STRIKE", "armored", -22, 0),
        ("NEAR ARM RAISE", "armored", 0, -30),
        ("NEAR ARM STRIKE", "armored", 84, 999),
        ("ARM LOSS", "armless", 0, 0),
    ]
    board = Image.new("RGB", (1500, 840), GRASS_RGB)
    bd = ImageDraw.Draw(board)
    strike_meta: dict[str, tuple[float, float]] = {}
    for i, (title, state, f_ang, n_ang) in enumerate(tests):
        is_strike = n_ang == 999
        img, meta = render_pose(
            (W, H),
            shift,
            state=state,
            far_delta=rot_delta(FAR_SH_DST, FAR_GR_BASE, f_ang),
            near_delta=rot_delta(NEAR_SH_DST, NEAR_GR_BASE, 0 if is_strike else n_ang),
            strike=is_strike,
        )
        box = img.getbbox()
        assert box is not None and box[0] > 0 and box[1] > 0 and box[2] < W and box[3] < H, (title, box)
        img.save(ROOT / f"joint_test_{i:02}.png")
        if is_strike:
            strike_meta = meta
        thumb = img.resize((500, 400), Image.Resampling.LANCZOS)
        x = (i % 3) * 500
        y = (i // 3) * 420
        board.paste(thumb, (x, y + 18), thumb)
        bd.text((x + 12, y + 4), title, font=font, fill="#fff3c4")

    ground_thumb_y = round((GROUND_Y + shift[1]) * (400.0 / 560.0) + 18.0)
    draw_ground_line(board, ground_thumb_y, "GROUND LINE")
    draw_ground_line(board, 420 + ground_thumb_y, "GROUND LINE")
    board.save(ROOT / "red_eye_tyrant_v26_joint_test.png")

    # 3. Verify all 12 boots on the FINAL board using strictly NON-OVERLAPPING X bands!
    jpx = board.load()
    def is_boot_rgb(rgb: tuple[int, int, int]) -> bool:
        r, g, b = rgb
        # Grass is (111,155,75); yellow line is (255,240,130); boot dark sole/outline has g < 118
        return g < 118 and abs(r - 111) + abs(g - 155) + abs(b - 75) > 55

    # Strictly separated X windows on 500x400 thumbnail:
    # rear boot X in 520: [222..303] -> +90 -> [312..393] -> *5/7 -> [223..281]
    # front boot X in 520: [291..382] -> +90 -> [381..472] -> *5/7 -> [272..337]
    # Non-overlapping: left_only=[226..268], right_only=[290..332]
    print("=== ISOLATED BOOT CHECKS ===")
    for k, bi in boot_info.items():
        print(f"  {k}: x=[{bi['isolated_x_min']}..{bi['isolated_x_max']}] target_sole={bi['target_sole_y']} toe={bi['isolated_toe_y']} heel={bi['isolated_heel_y']} slope={bi['leveled_slope_deg']} deg")
    print("=== FINAL BOARD 12-BOOT CHECK (NON-OVERLAPPING X) ===")
    for i, (title, _, _, _) in enumerate(tests):
        ox = (i % 3) * 500
        oy = (i // 3) * 420
        yl = ground_thumb_y if i < 3 else 420 + ground_thumb_y
        ly = max((y for y in range(oy + 340, yl + 8) for x in range(ox + 226, ox + 268) if is_boot_rgb(jpx[x, y])), default=0)
        ry = max((y for y in range(oy + 340, yl + 8) for x in range(ox + 290, ox + 332) if is_boot_rgb(jpx[x, y])), default=0)
        print(f"  {title:16s}: GROUND_Y={yl}, left_boot={ly} (dy={ly-yl:+d}), right_boot={ry} (dy={ry-yl:+d}, R-L={ry-ly:+d})")

    # 4. Before/After (V2.5 BEFORE vs V2.6 AFTER)
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    v25_far_str = on_grass(Image.open(V25 / "joint_test_02.png").convert("RGBA"))
    v26_far_str = on_grass(Image.open(ROOT / "joint_test_02.png").convert("RGBA"))
    v25_near_str = on_grass(Image.open(V25 / "joint_test_04.png").convert("RGBA"))
    v26_near_str = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))

    ba = Image.new("RGB", (1320, 860), GRASS_RGB)
    bad = ImageDraw.Draw(ba)
    lc = (260, 355, 505, 540)
    ba.paste(v25_far_str.crop(lc).resize((620, 360), Image.Resampling.LANCZOS), (20, 38))
    ba.paste(v26_far_str.crop(lc).resize((620, 360), Image.Resampling.LANCZOS), (680, 38))
    gy_row0 = 38 + round((GROUND_Y + shift[1] - lc[1]) * (360.0 / (lc[3] - lc[1])))
    draw_ground_line(ba, gy_row0, "GROUND LINE")
    bad = ImageDraw.Draw(ba)
    bad.text((20, 10), "1. V2.5 BEFORE (BOOTS - RIGHT HEEL HIGH)", font=font_sm, fill="#fff3c4")
    bad.text((680, 10), "1. V2.6 AFTER (BOTH BOOTS FLAT + 2.5D DEPTH)", font=font_sm, fill="#fff3c4")

    sc = (170, 270, 510, 505)
    ba.paste(v25_near_str.crop(sc).resize((620, 380), Image.Resampling.LANCZOS), (20, 458))
    ba.paste(v26_near_str.crop(sc).resize((620, 380), Image.Resampling.LANCZOS), (680, 458))
    bad.text((20, 430), "2. V2.5 BEFORE (WRONG RIGHT HAND ON LEFT ARM)", font=font_sm, fill="#fff3c4")
    bad.text((680, 430), "2. V2.6 AFTER (TRUE LEFT FIST + TWIN-RIVET BRACER)", font=font_sm, fill="#fff3c4")
    bad.line([(660, 0), (660, 860)], fill="#fff3c4", width=2)
    bad.line([(0, 420), (1320, 420)], fill="#fff3c4", width=2)
    ba.save(ROOT / "red_eye_tyrant_v26_before_after.png")

    # 5. 3x Close-up Seam QA Sheet
    v26_arm = on_grass(Image.open(ROOT / "armored.png").convert("RGBA"))
    qa = Image.new("RGB", (1280, 1040), GRASS_RGB)
    c1_crop = (280, 385, 485, 535)
    c1 = v26_far_str.crop(c1_crop).resize((600, 439), Image.Resampling.NEAREST)
    c2 = v26_near_str.crop((200, 300, 465, 500)).resize((600, 453), Image.Resampling.NEAREST)
    c3 = v26_near_str.resize((600, 480), Image.Resampling.LANCZOS)
    c4 = v26_arm.crop((155, 152, 330, 290)).resize((600, 473), Image.Resampling.NEAREST)

    qa.paste(c1, (20, 46))
    qa.paste(c2, (660, 40))
    qa.paste(c3, (20, 540))
    qa.paste(c4, (660, 542))
    gy_c1 = 46 + round((GROUND_Y + shift[1] - c1_crop[1]) * (439.0 / (c1_crop[3] - c1_crop[1])))
    ov = Image.new("RGBA", qa.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov).line([(20, gy_c1), (620, gy_c1)], fill=(255, 240, 130, 200), width=2)
    qa = Image.alpha_composite(qa.convert("RGBA"), ov).convert("RGB")
    qd = ImageDraw.Draw(qa)
    qd.text((20, 10), "1. DUAL BOOTS & GROUND LINE (3x)", font=font_sm, fill="#fff3c4")
    qd.text((660, 10), "2. TRUE LEFT FIST / TWIN-RIVET BRACER (3x)", font=font_sm, fill="#fff3c4")
    qd.text((20, 512), "3. NEAR ARM STRIKE FULL SILHOUETTE", font=font_sm, fill="#fff3c4")
    qd.text((660, 512), "4. HELMET & REAR CRANIUM (V2.5 KEPT, 3x)", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1040)], fill="#fff3c4", width=2)
    qd.line([(0, 504), (1280, 504)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v26_closeup_qa.png")

    pom = strike_meta["pommel"]
    brb = strike_meta["bracer_bottom"]
    nball = strike_meta["near_ball"]
    fball = strike_meta["far_ball"]
    ball_sep = math.hypot(nball[0] - fball[0], nball[1] - fball[1])
    print(f"QA strike_meta: pommel={tuple(round(v,1) for v in pom)}, bracer_bottom={tuple(round(v,1) for v in brb)}, belt_bottom_y=388.0")
    print(f"QA pommel_below_bracer_dy={pom[1]-brb[1]:.1f} px, pommel_below_belt_dy={pom[1]-388.0:.1f} px, ball_sep={ball_sep:.1f} px")
    print(f"QA near_ball={tuple(round(v,1) for v in nball)}, far_ball={tuple(round(v,1) for v in fball)}")
    print(f"QA strike_scale_angle={strike_meta['strike_scale_angle']}, strike_weapon_angle={strike_meta['strike_weapon_angle']}")

    # Save rig_pivots.json & README.md
    pivots_out = {
        "version": "v2.6",
        "ground_y_base": GROUND_Y,
        "front_boot_persp_dy": FRONT_BOOT_PERSP_DY,
        "boots": boot_info,
        "front_arm_strike": {
            "source": strike_info["source"],
            "parts": ["front_arm_strike_back (left arm + twin-rivet bracer + inner thumb/wrist)", "weapon", "front_arm_strike_fingers (4 curled left fingers)"],
            "shoulder_src": list(STRIKE_SH_SRC),
            "grip_src": list(STRIKE_GR_SRC),
            "shoulder_dst": list(STRIKE_SH_DST),
            "grip_dst": list(STRIKE_GR_DST),
            "weapon_angle_rel_to_strike": STRIKE_WEAPON_REL,
            "hand_graft_scale": strike_info["hand_scale"],
            "hand_graft_angle": strike_info["hand_angle"],
        },
        "helmet": {
            "pivot_src": list(HELMET_PIVOT_SRC),
            "pivot_dst": list(HELMET_PIVOT_DST),
            "scale_xy": list(HELMET_SCALE),
            "angle_deg": HELMET_ANGLE,
            "head_part": "head_armored_v26.png",
        },
    }
    (ROOT / "rig_pivots.json").write_text(json.dumps(pivots_out, indent=2, ensure_ascii=False), encoding="utf-8")

    (ROOT / "README.md").write_text(
        "# 红眼暴君 V2.6 美术审核版\n\n"
        "基于 V2.5 修复残留的 2 项问题（保留 v2..v25 原目录不变）：\n\n"
        "1. **全 6 姿态双靴严格贴合 `GROUND LINE`**：独立测量并校平双靴鞋底倾角（后靴 `+5.2°`、前靴 `+7.0°`），在基础骨骼装配中锁定远景靴底 `GROUND_Y = 488.0`、近景靴底 `489.5`（2.5D 透视略低 1.5px），并在最终 6 姿态图上用**严格不重叠 X 区间**校验全部 12 只战靴。\n"
        "2. **`NEAR ARM STRIKE` 恢复纯正左手 + 双铆钉平口护腕**：彻底移除误复用的右臂 `rear_arm_grip` 手掌，改从原概念立绘 `concept_portrait.jpg` 提取**真实左拳**，嫁接到 `near_strike.png` 的左臂双铆钉平口护腕（无毛边）上，按左手解剖拆分双层握锤（大拇指/掌背在锤后，四指卷曲在锤柄前）。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
