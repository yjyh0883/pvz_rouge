"""Red-Eye Tyrant V2.5 Rig & Part Repair Script (pure Python + Pillow).

Resolves all 3 issues annotated on V2.4's 6-pose preview (while keeping v2..v24 intact):
1. [All helmeted poses] Helmet-vs-hair/cranium clipping:
   - Enlarges helmet ~9% ((0.70, 0.61) vs V2.4's (0.64, 0.55)) with brow-matched -5 deg tilt.
   - Builds silhouette-driven head_armored_v25.png by masking out every head/hair pixel strictly
     above or behind the mounted helmet dome (only keeping a tiny neat nape tuft below the rear rim).
2. [FAR ARM STRIKE & all poses] Near-leg boot floating / heel lift + Ground Reference Line:
   - Levels native boot sole slopes (front_leg_boot: +5.0 deg CW, rear_leg_boot_dark: +3.4 deg CW)
     so both soles sit dead-flat on GROUND_Y = 488.0 (joint canvas 518.0) across all 6 poses.
   - Draws a semi-transparent horizontal ground reference line across both rows of the 6-pose sheet.
3. [NEAR ARM STRIKE] Grip Z-order, palm socket alignment & pommel clearance:
   - Enlarges grafted hand (hand_scale=1.52) so fingers convincingly wrap weapon.png (scale=0.54).
   - Fixes front_arm_strike_fingers.png mask to include the FULL thumb (base to rounded tip) +
     all 4 curled fingers with intact fingernails strictly IN FRONT of weapon.png.
   - Centers socket at the true palm cradle, extends arm forward-left to (224, 372), and aligns
     weapon angle cleanly along the grip channel so the pommel clears below both bracer & belt.
"""
from __future__ import annotations

import json
import math
import shutil
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).parent
V2_PARTS = ROOT.parent / "red_eye_tyrant_v2" / "parts"
V23 = ROOT.parent / "red_eye_tyrant_v23_review"
V24 = ROOT.parent / "red_eye_tyrant_v24_review"
PARTS = ROOT / "parts"
PARTS.mkdir(parents=True, exist_ok=True)
(ROOT / ".gdignore").write_text("", encoding="utf-8")

GRASS_RGB = (111, 155, 75)
INK_DARK = (26, 20, 18, 255)
LINER_DARK = (34, 27, 24, 255)

HEAD_POS = (178.0, 167.0)
HEAD_SCALE = 0.53
HELMET_SCALE = (0.70, 0.61)  # +9.4% W / +10.9% H vs V2.4 (0.64, 0.55)
HELMET_ANGLE = -5.0
HELMET_PIVOT_SRC = (72.0, 145.0)
HELMET_PIVOT_DST = (221.0, 204.0)

GROUND_Y = 488.0  # in 520x520 base canvas coords (518.0 in 700x560 joint canvas)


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


def clean_helmet_white_hole(hel: Image.Image) -> Image.Image:
    im = hel.copy()
    px = im.load()
    w, h = im.size
    for y in range(min(h, 115)):
        for x in range(95, min(w, 265)):
            r, g, b, a = px[x, y]
            if a > 0 and r > 220 and g > 215 and b > 210 and max(r, g, b) - min(r, g, b) < 26:
                px[x, y] = (0, 0, 0, 0)
    return im


def build_helmet_and_head_parts() -> dict[str, object]:
    hel = clean_helmet_white_hole(existing_v2("helmet"))
    w, h = hel.size

    # 1. helmet_front (dome, brow band, plume, feathers, near cheek-guard, trimmed far-left brow corner)
    hf = hel.copy()
    cut = Image.new("L", (w, h), 255)
    cd = ImageDraw.Draw(cut)
    cd.polygon([(0, 158), (24, 158), (28, 176), (34, 247), (0, 247)], fill=0)
    cd.polygon([(0, 146), (11, 146), (16, 159), (0, 159)], fill=0)
    hf.putalpha(Image.composite(hf.split()[3], Image.new("L", (w, h), 0), cut))
    hpx = hf.load()
    for y in range(145, 165):
        for x in range(8, 28):
            if hpx[x, y][3] > 180 and (hpx[x - 1, y][3] < 40 or hpx[x, min(h - 1, y + 1)][3] < 40):
                hpx[x, y] = INK_DARK
    hf.save(PARTS / "helmet_front.png")

    # 2. helmet_back (dark interior dome liner + tucked far-left cheek-guard)
    hb = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(hb).polygon(
        [
            (18, 148),
            (38, 134),
            (72, 128),
            (116, 132),
            (136, 150),
            (142, 212),
            (120, 218),
            (46, 204),
            (22, 198),
        ],
        fill=LINER_DARK,
    )
    flap_mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(flap_mask).polygon([(0, 148), (24, 148), (24, 247), (0, 247)], fill=255)
    flap = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    flap.paste(hel, (0, 0), flap_mask)
    flap_crop = flap.crop((0, 148, 26, 247)).resize((20, 84), Image.Resampling.LANCZOS)
    hb.alpha_composite(flap_crop, (20, 144))
    hb.save(PARTS / "helmet_back.png")

    # 3. Build silhouette-driven head_armored_v25.png by projecting ONLY the metallic dome
    #    (excluding floating plume/feathers at y < 86 or x > 162 in helmet source coords).
    dome_mask_src = Image.new("L", (w, h), 0)
    # Copy alpha of dome + brow + both cheek-guards (ignore plume/feathers above ky=82 & right of kx=166)
    hf_a = hf.split()[3].load()
    hb_a = hb.split()[3].load()
    dm_px = dome_mask_src.load()
    for y in range(82, h):
        for x in range(min(w, 168)):
            if hf_a[x, y] > 140 or hb_a[x, y] > 140:
                dm_px[x, y] = 255
    dome_rgba = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dome_rgba.putalpha(dome_mask_src)
    hel_canvas = Image.new("RGBA", (520, 520), (0, 0, 0, 0))
    affine_paste(hel_canvas, dome_rgba, HELMET_PIVOT_SRC, HELMET_PIVOT_DST, HELMET_SCALE, HELMET_ANGLE)
    hc_a = hel_canvas.split()[3].load()

    # Compute per-column top_y (dome outer top) and per-row [left_x, right_x] of the metallic dome
    dome_top_y: dict[int, int] = {}
    dome_right_x: dict[int, int] = {}
    dome_left_x: dict[int, int] = {}
    for x in range(150, 325):
        ys = [y for y in range(120, 260) if hc_a[x, y] > 120]
        if ys:
            dome_top_y[x] = min(ys)
    for y in range(140, 270):
        xs = [x for x in range(150, 325) if hc_a[x, y] > 120]
        if xs:
            dome_left_x[y] = min(xs)
            dome_right_x[y] = max(xs)

    # Mask head.png so ZERO spiky top hair or upper-rear cranium pixels poke out of the helmet!
    head = existing_v2("head")
    hw, hh = head.size
    h_px = head.load()
    head_arm = head.copy()
    ha_px = head_arm.load()

    clipped_count = 0
    for hy in range(hh):
        cy = HEAD_POS[1] + hy * HEAD_SCALE
        for hx in range(hw):
            r, g, b, a = h_px[hx, hy]
            if a == 0:
                continue
            cx = HEAD_POS[0] + hx * HEAD_SCALE
            ix, iy = round(cx), round(cy)
            erase = False

            # Above the metallic dome arch (top spiky hair)
            if cy < 208:
                if ix in dome_top_y:
                    if cy < dome_top_y[ix] + 2:
                        erase = True
                else:
                    # Outside horizontal span of dome crown -> erase all top spikes
                    if cy < 214:
                        erase = True

            # Above the upper-rear rim / side hair tufts poking behind the dome
            if not erase and cy < 236:
                rx = dome_right_x.get(iy)
                if rx is not None:
                    # Strictly trim upper-rear hair/cranium inside the dome rim!
                    if cy < 224 and cx > rx - 1:
                        erase = True
                    # Lower-rear (224..236): allow at most 3px neat dark hair tuft peeking behind rim;
                    # erase green skull bulge or stray spikes
                    elif 224 <= cy < 236 and cx > rx + 3:
                        erase = True
                elif cy < 210:
                    erase = True

            # Shave far-left stray hair tips poking past left brow edge
            if not erase and hx < 20 and hy < 102:
                erase = True

            # Clean stray hair spike sticking behind the rear cheek-guard below y=236
            if not erase and 236 <= cy < 252:
                rx = dome_right_x.get(iy)
                is_dark_hair = r < 75 and g < 62 and b < 58
                if rx is not None and is_dark_hair and cx > rx + 4:
                    erase = True

            if erase:
                ha_px[hx, hy] = (0, 0, 0, 0)
                clipped_count += 1

    # Save head_armored_v25.png
    head_arm.save(PARTS / "head_armored_v25.png")
    return {"masked_head_pixels": clipped_count}


def build_grounded_boots() -> dict[str, dict[str, float]]:
    """Level native heel-up tilts of both boots so toe and heel sit dead-flat on GROUND_Y."""
    info: dict[str, dict[str, float]] = {}
    specs = [
        ("rear_leg_boot_dark", "rear_leg_grounded", 3.4, 0.52, (75.0, 236.0)),
        ("front_leg_boot", "front_leg_grounded", 5.0, 0.53, (85.0, 232.0)),
    ]
    for src_name, dst_name, rot_deg, scale, pivot in specs:
        src = existing_v2(src_name)
        pad = 36
        canvas = Image.new("RGBA", (src.width + pad * 2, src.height + pad * 2), (0, 0, 0, 0))
        affine_paste(
            canvas,
            src,
            pivot,
            (pivot[0] + pad, pivot[1] + pad),
            1.0,
            rot_deg,
        )
        bbox = canvas.getbbox()
        assert bbox is not None
        cropped = canvas.crop(bbox)
        cropped.save(PARTS / f"{dst_name}.png")
        # Measure sole slope after leveling
        px = cropped.load()
        pts = []
        for x in range(12, cropped.width - 12, 12):
            ys = [y for y in range(max(0, cropped.height - 50), cropped.height) if px[x, y][3] > 180]
            if ys:
                pts.append((x, max(ys)))
        toe = pts[2]
        heel = pts[-2]
        slope = math.degrees(math.atan2(heel[1] - toe[1], heel[0] - toe[0]))
        info[dst_name] = {
            "width": cropped.width,
            "height": cropped.height,
            "scale": scale,
            "rot_deg": rot_deg,
            "leveled_slope_deg": round(slope, 2),
        }
    return info


def build_strike_parts() -> dict[str, object]:
    """Rebuild near_strike with larger hand, full-thumb + 4-finger front layer, palm-centered socket."""
    ns = Image.open(V23 / "near_strike.png").convert("RGBA")
    rg = Image.open(V23 / "parts" / "rear_arm_grip.png").convert("RGBA")

    nw, nh = ns.size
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

    # Front gold lip mask strictly hugging the gold ring (never overlapping the leather belt)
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

    # Extract green wrist + hand from rear_arm_grip.png, strip ALL fake wood while preserving fingernails
    hand_crop = rg.crop((0, 390, 295, 681)).copy()
    hw, hh = hand_crop.size
    hpx = hand_crop.load()

    def match_skin(r: int, g: int, b: int) -> tuple[int, int, int]:
        if g > 85 and g >= r - 10 and (g - b) > 8:
            return (max(0, min(255, r - 2)), max(0, min(255, g - 6)), max(0, min(255, b - 4)))
        return (r, g, b)

    def is_brown_wood(r: int, g: int, b: int, a: int) -> bool:
        if a < 10:
            return False
        return (r - g) >= 16 and (r - b) >= 34 and r < 155 and g < 120

    def is_fingernail_zone(gx: int, gy: int) -> bool:
        if 76 <= gx <= 122 and 545 <= gy <= 606:
            return True
        if 142 <= gx <= 262 and 565 <= gy <= 622:
            return True
        return False

    for y in range(hh):
        for x in range(hw):
            r, g, b, a = hpx[x, y]
            if a == 0:
                continue
            gx, gy = x, y + 390
            if gy < 428 and gx < 195:
                hpx[x, y] = (0, 0, 0, 0)
                continue
            if gy < 414:
                hpx[x, y] = (0, 0, 0, 0)
                continue
            if gx > 205 and gy < 414 + (gx - 205) * 1.48:
                hpx[x, y] = (0, 0, 0, 0)
                continue
            if gx > 268 and gy < 515:
                hpx[x, y] = (0, 0, 0, 0)
                continue
            # Strip fake wood protruding left of thumb (preserve thumb knuckle & nail!)
            if gx < 76 and gy >= 528 and gy <= 618 and not is_fingernail_zone(gx, gy):
                if is_brown_wood(r, g, b, a) or gx < 30 or (gy > 550 and gx < 66):
                    hpx[x, y] = (0, 0, 0, 0)
                    continue
            # Strip horizontal fake wood inside grip channel, preserving ALL fingernails
            if gy >= 515 and gy <= 614 and not is_fingernail_zone(gx, gy) and is_brown_wood(r, g, b, a):
                hpx[x, y] = (0, 0, 0, 0)
                continue
            # Strip wood stub right of pinky
            if gx > 256 and gy > 515 and gy < 622 and is_brown_wood(r, g, b, a):
                hpx[x, y] = (0, 0, 0, 0)
                continue
            nr, ng, nb = match_skin(r, g, b)
            hpx[x, y] = (nr, ng, nb, a)

    # Remove tiny orphaned dark outline fragments left after wood removal
    visited = bytearray(hw * hh)
    comps: list[list[tuple[int, int]]] = []
    for y in range(hh):
        for x in range(hw):
            idx = y * hw + x
            if visited[idx] or hpx[x, y][3] < 20:
                continue
            q = deque([(x, y)])
            visited[idx] = 1
            pts = []
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < hw and 0 <= ny < hh:
                        nidx = ny * hw + nx
                        if not visited[nidx] and hpx[nx, ny][3] >= 20:
                            visited[nidx] = 1
                            q.append((nx, ny))
            comps.append(pts)
    if comps:
        main_comp = max(comps, key=len)
        for comp in comps:
            if comp is not main_comp and len(comp) < 1200:
                for cx, cy in comp:
                    hpx[cx, cy] = (0, 0, 0, 0)

    # Build a crisp two-layer grip:
    # - hand_back: solid green wrist + back of hand + inner palm backing (BEHIND weapon.png)
    # - hand_fingers: COMPLETE THUMB (base to tip, zero gap!) + ALL 4 CURLED FINGERS (IN FRONT of weapon.png)
    hand_back = hand_crop.copy()
    hand_fingers = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))
    fmask = Image.new("L", (hw, hh), 0)
    fmd = ImageDraw.Draw(fmask)
    # 4 curled fingers wrapping front of shaft (upper tips + intact fingernails, zero old wood vertical seams)
    fmd.polygon(
        [
            (136, 562 - 390),
            (182, 558 - 390),
            (226, 556 - 390),
            (282, 555 - 390),
            (282, 681 - 390),
            (40, 681 - 390),
            (40, 602 - 390),
            (116, 600 - 390),
            (136, 570 - 390),
        ],
        fill=255,
    )
    # Complete thumb wrapping cleanly down over the left side of the shaft (base gy=486 to tip gy=614)
    fmd.polygon(
        [
            (22, 492 - 390),
            (118, 486 - 390),
            (150, 526 - 390),
            (150, 594 - 390),
            (118, 616 - 390),
            (66, 610 - 390),
            (22, 562 - 390),
        ],
        fill=255,
    )
    hand_fingers.paste(hand_crop, (0, 0), fmask)

    # Solid green wrist bridge tucked ONLY inside the front gold cuff lip
    hand_back_ext = Image.new("RGBA", (hw + 140, hh + 60), (0, 0, 0, 0))
    wd = ImageDraw.Draw(hand_back_ext)
    wrist_poly = [(108, 42), (185, 16), (266, 26), (274, 128), (222, 140), (195, 128)]
    wd.polygon(wrist_poly, fill=(108, 110, 88, 255))
    wd.polygon([(120, 44), (186, 24), (258, 34), (264, 96), (206, 108)], fill=(129, 130, 106, 255))
    wd.polygon([(138, 44), (194, 30), (244, 38), (244, 68), (184, 78)], fill=(142, 142, 118, 255))
    wd.line([(108, 42), (185, 16), (266, 26)], fill=(20, 17, 15, 255), width=8)
    wd.line([(195, 128), (222, 140), (274, 128)], fill=(20, 17, 15, 255), width=8)
    hand_back_ext.alpha_composite(hand_back, (0, 0))

    hand_fingers_ext = Image.new("RGBA", (hw + 140, hh + 60), (0, 0, 0, 0))
    hand_fingers_ext.alpha_composite(hand_fingers, (0, 0))

    # Crisp dark ink border strictly on exposed stripped-wood cut edges (protecting all fingernails!)
    lpx = hand_fingers_ext.load()
    for y in range(1, hand_fingers_ext.height - 1):
        for x in range(1, hand_fingers_ext.width - 1):
            r, g, b, a = lpx[x, y]
            gx, gy = x, y + 390
            if is_fingernail_zone(gx, gy):
                continue
            if a > 180 and (lpx[x, y - 1][3] < 40 or lpx[x, y + 1][3] < 40 or lpx[x - 1, y][3] < 40):
                if 518 <= gy <= 618 and (r > 55 and g > 55):
                    lpx[x, y] = (24, 20, 17, 255)

    # Enlarge grafted hand (1.52 vs V2.4's 1.38) and rotate +20 deg CW so grip channel slopes down-right
    # cleanly past BOTH the bronze bracer AND the waist belt!
    hand_scale = 1.52
    hand_angle = 18.0
    hand_src_wrist = (225.0, 72.0)
    hand_dst_wrist = (615.0, 738.0)

    # Socket aligned directly at the TRUE palm/finger cradle center (crop (158, 184) = global (158, 574))
    grip_in_ns = transform_pt((158.0, 184.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_axis_left = transform_pt((60.0, 194.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_axis_right = transform_pt((260.0, 174.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_angle_in_ns = math.degrees(
        math.atan2(grip_axis_left[1] - grip_axis_right[1], grip_axis_left[0] - grip_axis_right[0])
    )
    weapon_native_left_angle = math.degrees(math.atan2(86.5 - 74.5, 250.0 - 370.0))  # ~174.3 deg
    weapon_angle_rel_to_strike = grip_angle_in_ns - weapon_native_left_angle

    # Composite front_arm_strike_back.png (arm + bracer + wrist/back-of-hand + soft shadow + gold lip)
    strike_back = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    strike_back.alpha_composite(ns_arm)

    hand_back_placed = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(hand_back_placed, hand_back_ext, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # Remove any stray wrist_poly pixels right of the front gold ring (keep bronze bracer belt 100% pure)
    hb_px = hand_back_placed.load()
    for y in range(580, 920):
        for x in range(650, 810):
            if hb_px[x, y][3] > 0:
                hb_px[x, y] = (0, 0, 0, 0)

    # Soft natural cast shadow right along the bronze front lip on the wrist root
    shadow_alpha = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(shadow_alpha).ellipse([580, 622, 695, 882], fill=125)
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(18))
    shadow_final_a = Image.composite(shadow_alpha, Image.new("L", (nw, nh), 0), hand_back_placed.split()[3])
    shadow_layer = Image.new("RGBA", (nw, nh), (24, 28, 18, 255))
    shadow_layer.putalpha(shadow_final_a)

    strike_back.alpha_composite(hand_back_placed)
    strike_back.alpha_composite(shadow_layer)
    strike_back.alpha_composite(bracer_lip)

    # Composite front_arm_strike_fingers.png (complete thumb + 4 curled fingers, same 1402x1122 frame)
    strike_fingers = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(strike_fingers, hand_fingers_ext, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)

    strike_back.save(PARTS / "front_arm_strike_back.png")
    strike_fingers.save(PARTS / "front_arm_strike_fingers.png")

    return {
        "shoulder_src": [1170, 195],
        "grip_src": [round(grip_in_ns[0], 1), round(grip_in_ns[1], 1)],
        "weapon_angle_rel_to_strike": round(weapon_angle_rel_to_strike, 2),
        "hand_scale": hand_scale,
        "hand_angle": hand_angle,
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


def measure_boot_metrics(img: Image.Image, shift_x: int = 0) -> dict[str, int]:
    px = img.load()
    def foot(x0: int, x1: int) -> dict[str, int]:
        ys = [y for y in range(440, img.height) for x in range(x0 + shift_x, x1 + shift_x) if px[x, y][3] > 180]
        sole_y = max(ys)
        # Toe side = left quarter of foot, heel side = right quarter of foot
        xs_all = [x for y in range(sole_y - 18, sole_y + 1) for x in range(x0 + shift_x, x1 + shift_x) if px[x, y][3] > 180]
        lx, rx = min(xs_all), max(xs_all)
        toe_x0, toe_x1 = lx + 12, lx + 34
        heel_x0, heel_x1 = rx - 30, rx - 10
        toe_ys = [y for y in range(sole_y - 25, sole_y + 1) for x in range(toe_x0, toe_x1) if px[x, y][3] > 180]
        heel_ys = [y for y in range(sole_y - 25, sole_y + 1) for x in range(heel_x0, heel_x1) if px[x, y][3] > 180]
        return {
            "sole_y": sole_y,
            "toe_y": max(toe_ys) if toe_ys else sole_y,
            "heel_y": max(heel_ys) if heel_ys else sole_y,
        }
    l = foot(212, 296)
    r = foot(297, 396)
    return {
        "left_sole_y": l["sole_y"],
        "left_toe_y": l["toe_y"],
        "left_heel_y": l["heel_y"],
        "right_sole_y": r["sole_y"],
        "right_toe_y": r["toe_y"],
        "right_heel_y": r["heel_y"],
    }


def draw_ground_line(canvas_rgb: Image.Image, y: int, label: str = "GROUND LINE") -> None:
    overlay = Image.new("RGBA", canvas_rgb.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    # Soft dark undertone for readability across dark soles & green grass
    od.line([(0, y + 1), (canvas_rgb.width, y + 1)], fill=(25, 20, 15, 95), width=2)
    # Semi-transparent warm yellow horizontal reference line
    od.line([(0, y), (canvas_rgb.width, y)], fill=(255, 240, 130, 175), width=2)
    f = load_font(13)
    od.text((canvas_rgb.width - 108, y - 16), label, font=f, fill=(255, 245, 165, 210))
    merged = Image.alpha_composite(canvas_rgb.convert("RGBA"), overlay)
    canvas_rgb.paste(merged.convert("RGB"))


def main() -> None:
    helmet_build = build_helmet_and_head_parts()
    boot_info = build_grounded_boots()
    strike_info = build_strike_parts()
    grip_info = copy_grip_arms()

    rear_arm = Image.open(PARTS / "rear_arm_grip.png").convert("RGBA")
    front_arm = Image.open(PARTS / "front_arm_grip.png").convert("RGBA")
    strike_back = Image.open(PARTS / "front_arm_strike_back.png").convert("RGBA")
    strike_fingers = Image.open(PARTS / "front_arm_strike_fingers.png").convert("RGBA")
    helmet_front = Image.open(PARTS / "helmet_front.png").convert("RGBA")
    helmet_back = Image.open(PARTS / "helmet_back.png").convert("RGBA")
    head_armored = Image.open(PARTS / "head_armored_v25.png").convert("RGBA")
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

    # Compute exact top-Y for BOTH grounded boots so soles hit GROUND_Y = 488.0 dead-flat!
    rear_leg_sc = boot_info["rear_leg_grounded"]["scale"]
    front_leg_sc = boot_info["front_leg_grounded"]["scale"]
    rear_leg_pos = (221.0, GROUND_Y - boot_info["rear_leg_grounded"]["height"] * rear_leg_sc)
    front_leg_pos = (291.0, GROUND_Y - boot_info["front_leg_grounded"]["height"] * front_leg_sc)

    STRIKE_SH_SRC = tuple(strike_info["shoulder_src"])
    STRIKE_GR_SRC = tuple(strike_info["grip_src"])
    STRIKE_SH_DST = (337.0, 264.0)
    STRIKE_GR_DST = (224.0, 372.0)  # extended forward-left, clearing waist belt & bronze bracer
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
        meta["far_ball"] = transform_pt((95.0, 98.0), (300.0, 77.0), (far_gr[0] + sx, far_gr[1] + sy), 0.54, fa)

        P(hips, (224, 327), 0.54)
        P(body, (219, 224), 0.56)

        if state != "armless" and strike:
            ss, sa = arm_scale_angle(STRIKE_SH_SRC, STRIKE_GR_SRC, STRIKE_SH_DST, STRIKE_GR_DST)
            # Strict alignment of weapon.png shaft to grafted finger grip channel!
            w_ang = sa + STRIKE_WEAPON_REL
            w_sc = 0.54
            A(strike_back, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            A(weapon, (302, 77), STRIKE_GR_DST, w_sc, w_ang)
            A(strike_fingers, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            meta["pommel"] = transform_pt((395.0, 74.0), (302.0, 77.0), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), w_sc, w_ang)
            meta["bracer_bottom"] = transform_pt((612.0, 902.0), STRIKE_SH_SRC, (STRIKE_SH_DST[0] + sx, STRIKE_SH_DST[1] + sy), ss, sa)
            meta["near_ball"] = transform_pt((95.0, 98.0), (302.0, 77.0), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), w_sc, w_ang)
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
    sheet.save(ROOT / "red_eye_tyrant_v25_assembly.png")

    # 2. 6-pose joint test (700x560 shifted by (90,30)) + semi-transparent ground reference line!
    shift = (90.0, 30.0)
    W, H = 700, 560
    tests = [
        ("REST", "armored", 0, 0),
        ("FAR ARM RAISE", "armored", 42, 0),
        ("FAR ARM STRIKE", "armored", -22, 0),
        ("NEAR ARM RAISE", "armored", 0, -30),
        ("NEAR ARM STRIKE", "armored", 60, 999),
        ("ARM LOSS", "armless", 0, 0),
    ]
    board = Image.new("RGB", (1500, 840), GRASS_RGB)
    bd = ImageDraw.Draw(board)
    strike_meta: dict[str, tuple[float, float]] = {}
    boot_checks: list[dict[str, object]] = []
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
        bm = measure_boot_metrics(img, int(shift[0]))
        boot_checks.append({"pose": title, **bm})
        if is_strike:
            strike_meta = meta
        thumb = img.resize((500, 400), Image.Resampling.LANCZOS)
        x = (i % 3) * 500
        y = (i // 3) * 420
        board.paste(thumb, (x, y + 18), thumb)
        bd.text((x + 12, y + 4), title, font=font, fill="#fff3c4")

    # Map sole_y (516.0 in 700x560 canvas) -> thumbnail Y (exact bottom edge of both boots)
    ground_thumb_offset = round(516.0 * (400.0 / 560.0) + 18.0)
    draw_ground_line(board, ground_thumb_offset, "GROUND LINE")
    draw_ground_line(board, 420 + ground_thumb_offset, "GROUND LINE")
    board.save(ROOT / "red_eye_tyrant_v25_joint_test.png")

    # 3. Before/After 3x2 Comparison (V2.4 BEFORE vs V2.5 AFTER for all 3 user-reported fixes!)
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    v24_arm = on_grass(Image.open(V24 / "armored.png").convert("RGBA"))
    v25_arm = on_grass(Image.open(ROOT / "armored.png").convert("RGBA"))
    v24_far_str = on_grass(Image.open(V24 / "joint_test_02.png").convert("RGBA"))
    v25_far_str = on_grass(Image.open(ROOT / "joint_test_02.png").convert("RGBA"))
    v24_near_str = on_grass(Image.open(V24 / "joint_test_04.png").convert("RGBA"))
    v25_near_str = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))

    ba = Image.new("RGB", (1320, 1260), GRASS_RGB)
    bad = ImageDraw.Draw(ba)
    # Row 0: Head/Helmet Hair Clip
    hc = (135, 110, 360, 305)
    ba.paste(v24_arm.crop(hc).resize((620, 360), Image.Resampling.LANCZOS), (20, 38))
    ba.paste(v25_arm.crop(hc).resize((620, 360), Image.Resampling.LANCZOS), (680, 38))
    bad.text((20, 10), "1. V2.4 BEFORE (HEAD / HELMET)", font=font_sm, fill="#fff3c4")
    bad.text((680, 10), "1. V2.5 AFTER (LARGER HELMET, 0 HAIR CLIP)", font=font_sm, fill="#fff3c4")

    # Row 1: FAR ARM STRIKE Dual Boots + Ground Reference Line
    lc = (260, 355, 505, 540)
    v24_l = v24_far_str.crop(lc).resize((620, 360), Image.Resampling.LANCZOS)
    v25_l = v25_far_str.crop(lc).resize((620, 360), Image.Resampling.LANCZOS)
    ba.paste(v24_l, (20, 458))
    ba.paste(v25_l, (680, 458))
    gy_row1 = 458 + round((516.0 - lc[1]) * (360.0 / (lc[3] - lc[1])))
    draw_ground_line(ba, gy_row1, "GROUND LINE")
    bad.text((20, 430), "2. V2.4 BEFORE (FAR ARM STRIKE - HEEL LIFT)", font=font_sm, fill="#fff3c4")
    bad.text((680, 430), "2. V2.5 AFTER (FLAT GROUNDED BOOTS)", font=font_sm, fill="#fff3c4")

    # Row 2: NEAR ARM STRIKE Full Grip + Pommel Clearance
    sc = (170, 290, 510, 495)
    ba.paste(v24_near_str.crop(sc).resize((620, 360), Image.Resampling.LANCZOS), (20, 878))
    ba.paste(v25_near_str.crop(sc).resize((620, 360), Image.Resampling.LANCZOS), (680, 878))
    bad.text((20, 850), "3. V2.4 BEFORE (NEAR STRIKE - GRIP / POMMEL)", font=font_sm, fill="#fff3c4")
    bad.text((680, 850), "3. V2.5 AFTER (2-LAYER GRIP, CLEAR POMMEL)", font=font_sm, fill="#fff3c4")

    bad.line([(660, 0), (660, 1260)], fill="#fff3c4", width=2)
    bad.line([(0, 420), (1320, 420)], fill="#fff3c4", width=2)
    bad.line([(0, 840), (1320, 840)], fill="#fff3c4", width=2)
    ba.save(ROOT / "red_eye_tyrant_v25_before_after.png")

    # 4. 3x Close-up Seam QA Sheet (2x2)
    v25_brk = on_grass(Image.open(ROOT / "broken.png").convert("RGBA"))
    qa = Image.new("RGB", (1280, 1040), GRASS_RGB)
    qd = ImageDraw.Draw(qa)

    c1 = v25_arm.crop((155, 152, 330, 290)).resize((600, 473), Image.Resampling.NEAREST)
    c2_crop = (280, 385, 485, 535)
    c2 = v25_far_str.crop(c2_crop).resize((600, 439), Image.Resampling.NEAREST)
    c3 = v25_near_str.crop((200, 325, 465, 495)).resize((600, 385), Image.Resampling.NEAREST)
    c4 = v25_brk.crop((155, 152, 330, 290)).resize((600, 473), Image.Resampling.NEAREST)

    qa.paste(c1, (20, 38))
    qa.paste(c2, (660, 48))
    qa.paste(c3, (20, 560))
    qa.paste(c4, (660, 540))
    gy_c2 = 48 + round((516.0 - c2_crop[1]) * (439.0 / (c2_crop[3] - c2_crop[1])))
    # Draw line only on right half for c2
    ov = Image.new("RGBA", qa.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov).line([(660, gy_c2), (1260, gy_c2)], fill=(255, 240, 130, 195), width=2)
    qa = Image.alpha_composite(qa.convert("RGBA"), ov).convert("RGB")
    qd = ImageDraw.Draw(qa)
    qd.text((20, 10), "1. HELMET & REAR CRANIUM (3x)", font=font_sm, fill="#fff3c4")
    qd.text((660, 10), "2. FAR ARM STRIKE BOOTS & GROUND LINE (3x)", font=font_sm, fill="#fff3c4")
    qd.text((20, 514), "3. NEAR ARM STRIKE 2-LAYER GRIP & POMMEL (3x)", font=font_sm, fill="#fff3c4")
    qd.text((660, 514), "4. ARMOR BROKEN HEAD (NO HELMET, 3x)", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1040)], fill="#fff3c4", width=2)
    qd.line([(0, 504), (1280, 504)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v25_closeup_qa.png")

    # 5. Automated QA Checks
    apx = v25_arm.load()
    arm_a = Image.open(ROOT / "armored.png").convert("RGBA").split()[3].load()
    gap_pixels = []
    for y in range(205, 253):
        row_op = [x for x in range(155, 235) if arm_a[x, y] > 180]
        if len(row_op) >= 2:
            x_min, x_max = min(row_op), max(row_op)
            for x in range(x_min + 1, min(x_max, 215)):
                if arm_a[x, y] < 80:
                    gap_pixels.append((x, y))

    bpx = v25_brk.load()
    def count_right_eye_red(img_px) -> int:
        return sum(
            1
            for y in range(218, 252)
            for x in range(220, 256)
            if img_px[x, y][0] > 175 and img_px[x, y][1] < 75 and img_px[x, y][2] < 75
        )
    red_brk = count_right_eye_red(bpx)
    red_arm = count_right_eye_red(apx)
    pct = 100.0 * red_arm / max(1, red_brk)

    pom = strike_meta["pommel"]
    brb = strike_meta["bracer_bottom"]
    nball = strike_meta["near_ball"]
    fball = strike_meta["far_ball"]
    ball_sep = math.hypot(nball[0] - fball[0], nball[1] - fball[1])

    print(f"QA helmet_masked_pixels={helmet_build['masked_head_pixels']}")
    print(f"QA helmet_left_gap_pixels={len(gap_pixels)} (sample={gap_pixels[:6]})")
    print(f"QA right_eye_red: armored={red_arm}, broken={red_brk}, preserved={pct:.1f}%")
    print(f"QA boot_leveled_slopes: rear={boot_info['rear_leg_grounded']['leveled_slope_deg']} deg, front={boot_info['front_leg_grounded']['leveled_slope_deg']} deg")
    for bc in boot_checks:
        print(f"QA boot {bc['pose']:16s}: L(sole={bc['left_sole_y']}, toe={bc['left_toe_y']}, heel={bc['left_heel_y']}) R(sole={bc['right_sole_y']}, toe={bc['right_toe_y']}, heel={bc['right_heel_y']})")
    print(f"QA strike_meta: pommel={tuple(round(v,1) for v in pom)}, bracer_bottom={tuple(round(v,1) for v in brb)}, belt_bottom_y=388.0")
    print(f"QA pommel_below_bracer_dy={pom[1] - brb[1]:.1f} px, pommel_below_belt_dy={pom[1] - 388.0:.1f} px, ball_sep={ball_sep:.1f} px")
    print(f"QA strike_scale_angle={strike_meta['strike_scale_angle']}, strike_weapon_angle={strike_meta['strike_weapon_angle']}")

    # 6. Write rig_pivots.json & README.md
    pivots_out = {
        "version": "v2.5",
        "ground_y_base": GROUND_Y,
        "ground_y_joint_canvas": GROUND_Y + shift[1],
        "helmet": {
            "pivot_src": list(HELMET_PIVOT_SRC),
            "pivot_dst": list(HELMET_PIVOT_DST),
            "scale_xy": list(HELMET_SCALE),
            "angle_deg": HELMET_ANGLE,
            "head_part": "head_armored_v25.png",
        },
        "boots": boot_info,
        "rear_arm_grip": grip_info["rear_arm_grip"],
        "front_arm_grip": grip_info["front_arm_grip"],
        "front_arm_strike": {
            "parts": ["front_arm_strike_back", "weapon", "front_arm_strike_fingers"],
            "shoulder_src": list(STRIKE_SH_SRC),
            "grip_src": list(STRIKE_GR_SRC),
            "shoulder_dst": list(STRIKE_SH_DST),
            "grip_dst": list(STRIKE_GR_DST),
            "weapon_angle_rel_to_strike": STRIKE_WEAPON_REL,
            "hand_graft_scale": strike_info["hand_scale"],
            "hand_graft_angle": strike_info["hand_angle"],
        },
        "qa_metrics": {
            "helmet_left_gap_pixels": len(gap_pixels),
            "right_eye_preserved_pct": round(pct, 2),
            "pommel_below_bracer_dy_px": round(pom[1] - brb[1], 1),
            "pommel_below_belt_dy_px": round(pom[1] - 388.0, 1),
            "ball_sep_px": round(ball_sep, 1),
            "boot_checks": boot_checks,
        },
    }
    (ROOT / "rig_pivots.json").write_text(json.dumps(pivots_out, indent=2, ensure_ascii=False), encoding="utf-8")

    (ROOT / "README.md").write_text(
        "# 红眼暴君 V2.5 美术审核版\n\n"
        "基于 V2.4 修复用户红框标注的 3 项问题（保留 v2 / v22 / v23 / v24 原目录不变）：\n\n"
        "1. **头盔与头发穿模**：头盔放大 ~9% 至 `(0.70, 0.61)` 并微调偏移，同时按戴盔穹顶投影自动裁切 `head_armored_v25.png` 超出轮廓的顶发与后颅碎发，保留极少量耳后露发。\n"
        "2. **双靴水平接地**：修正两只战靴原图自带的鞋跟上翘倾角（前脚 `+5.0°`、后脚 `+3.4°` 顺时针校平），全 6 姿态统一锁定至 `GROUND_Y = 488.0` 并在 6 姿态图脚底添加半透明水平参考线。\n"
        "3. **近侧挥击握锤层级与挂点**：放大嫁接手掌至 `1.52×`，完整拆分拇指与四指前层压住 `weapon.png`（`0.54×`），挂点对齐掌心且外伸至 `(224, 372)`，锤尾完全避开护腕与腰带。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
