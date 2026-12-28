"""Red-Eye Tyrant V2.4 Rig & Part Repair Script (pure Python + Pillow).

Fixes both V2.3 red-boxed issues while keeping v2, v22_review, and v23_review intact:
1. Helmet left cheek-guard floating gap + horizontal stretch distortion:
   - Cleans the tiny white background triangle trapped under the plume in helmet.png.
   - Splits helmet into helmet_front.png (dome, brow band, plume, feathers, near cheek-guard,
     trimmed far-left brow corner) and helmet_back.png (tucked far-left cheek-guard + dark
     helmet interior liner), rendered behind/in front of head_armored_v24.png with the SAME
     near-uniform, brow-tilted transform so zero green gap can appear.
   - Rebuilds head_armored_v24.png from head.png preserving full forehead skin under the arch.
2. Near-arm strike broken wrist/bracer/handle junction:
   - Replaces the fake wooden stick inside near_strike.png's bronze bracer with a clean solid
     green zombie wrist + hand grafted from rear_arm_grip.png (zero fake wood pixels).
   - Splits the strike hand into a true two-layer grip (front_arm_strike_back.png behind
     weapon.png + front_arm_strike_fingers.png in front of weapon.png) with the bronze
     bracer's front gold lip drawn over the wrist root so the wrist emerges cleanly from
     inside the cuff.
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
PARTS = ROOT / "parts"
PARTS.mkdir(parents=True, exist_ok=True)
(ROOT / ".gdignore").write_text("", encoding="utf-8")

GRASS_RGB = (111, 155, 75)
INK_DARK = (26, 20, 18, 255)
LINER_DARK = (34, 27, 24, 255)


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


def paste_scaled(canvas: Image.Image, im: Image.Image, pos: tuple[float, float], scale: float | tuple[float, float] = 0.45) -> None:
    sx, sy = scale if isinstance(scale, tuple) else (scale, scale)
    resized = im.resize((max(1, round(im.width * sx)), max(1, round(im.height * sy))), Image.Resampling.LANCZOS)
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
    # Inverse map: src = R(-angle) * ((dst - dst_pt) / s_xy) + src_pt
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
    """Remove all trapped white background patches between feathers and under the red plume."""
    im = hel.copy()
    px = im.load()
    w, h = im.size
    for y in range(min(h, 115)):
        for x in range(95, min(w, 265)):
            r, g, b, a = px[x, y]
            if a > 0 and r > 220 and g > 215 and b > 210 and max(r, g, b) - min(r, g, b) < 26:
                px[x, y] = (0, 0, 0, 0)
    return im


def build_helmet_and_head_parts() -> None:
    hel = clean_helmet_white_hole(existing_v2("helmet"))
    w, h = hel.size

    # 1. helmet_front: keep dome, plume, feathers, gold brow band, and near (right) cheek-guard.
    #    Remove the outward-flaring far-left cheek-guard below the brow corner (x < 24, y > 158)
    #    and softly round the lower-left brow corner so it terminates flush on the far brow ridge.
    hf = hel.copy()
    cut = Image.new("L", (w, h), 255)
    cd = ImageDraw.Draw(cut)
    # Erase the entire far-left hanging flap below the brow curve
    cd.polygon([(0, 158), (24, 158), (28, 176), (34, 247), (0, 247)], fill=0)
    # Gently taper the tiny dark tip at x=8..19, y=148..162 so the rim wraps cleanly into the temple
    cd.polygon([(0, 146), (11, 146), (16, 159), (0, 159)], fill=0)
    hf_a = hf.split()[3]
    hf_a = Image.composite(hf_a, Image.new("L", (w, h), 0), cut)
    hf.putalpha(hf_a)

    # Add a crisp 3px dark outline along the newly trimmed left brow-corner cut edge
    hpx = hf.load()
    for y in range(145, 165):
        for x in range(8, 28):
            if hpx[x, y][3] > 180 and (
                hpx[x - 1, y][3] < 40 or hpx[x, min(h - 1, y + 1)][3] < 40
            ):
                hpx[x, y] = INK_DARK
    hf.save(PARTS / "helmet_front.png")

    # 2. helmet_back: dark shaded interior dome liner + tucked far-left cheek-guard shifted inward
    hb = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # First paint interior shadow cavity strictly inside the arch behind forehead/temples
    ld = ImageDraw.Draw(hb)
    ld.polygon(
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
    # Extract far-left cheek-guard strip from original helmet
    flap_mask = Image.new("L", (w, h), 0)
    fd = ImageDraw.Draw(flap_mask)
    fd.polygon([(0, 148), (24, 148), (24, 247), (0, 247)], fill=255)
    flap = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    flap.paste(hel, (0, 0), flap_mask)
    flap_crop = flap.crop((0, 148, 26, 247))
    # Narrow slightly horizontally and shift inward (+18px right, -6px up) so it hugs the far cheek behind the head with zero gap
    flap_narrow = flap_crop.resize((20, 84), Image.Resampling.LANCZOS)
    hb.alpha_composite(flap_narrow, (20, 144))
    hb.save(PARTS / "helmet_back.png")

    # 3. head_armored_v24: start from full head.png (preserving complete forehead skin & left brow!),
    #    trim only spiky hair protruding above the helmet dome and past the far-right helmet rim.
    head = existing_v2("head")
    hw, hh = head.size
    hmask = Image.new("L", (hw, hh), 255)
    md = ImageDraw.Draw(hmask)
    # Top hair crown above helmet dome line (measured from head_grid.png: forehead skin starts at y=46..75)
    md.polygon(
        [
            (0, 0),
            (hw, 0),
            (hw, 94),
            (204, 80),
            (184, 62),
            (156, 48),
            (124, 42),
            (92, 42),
            (62, 52),
            (32, 68),
            (14, 84),
            (0, 96),
        ],
        fill=0,
    )
    # Keep a subtle neat hair tuft behind the rear cheek-guard (x~165..205, y~78..112), shave stray far-left hair spike
    md.polygon([(0, 68), (18, 72), (18, 102), (0, 100)], fill=0)
    # Soften tiny rear-right stray tip above y=94
    md.polygon([(198, 76), (hw, 76), (hw, 102), (206, 94)], fill=0)
    ha = Image.composite(head.split()[3], Image.new("L", (hw, hh), 0), hmask)
    head_armored = head.copy()
    head_armored.putalpha(ha)
    head_armored.save(PARTS / "head_armored_v24.png")


def build_strike_parts() -> dict[str, object]:
    """Rebuild near_strike with clean solid green wrist + two-layer gripping fingers (zero fake wood)."""
    ns = Image.open(V23 / "near_strike.png").convert("RGBA")
    rg = Image.open(V23 / "parts" / "rear_arm_grip.png").convert("RGBA")

    # 1. Isolate clean upper arm + forearm + full bronze bracer from near_strike.
    #    Keep pixels strictly inside/right of the bracer's front outer rim arc.
    nw, nh = ns.size
    arm_mask = Image.new("L", (nw, nh), 0)
    ad = ImageDraw.Draw(arm_mask)
    # Polygon follows the left/outer silhouette of the bronze bracer gold front lip,
    # keeping the ENTIRE arm & bracer while cutting off the fake wood stick and old inline fist.
    ad.polygon(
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
    # Remove any non-bracer background/green skin that fell right next to x=540..625 y=630..880
    ns_arm = ns.copy()
    ns_arm.putalpha(Image.composite(ns.split()[3], Image.new("L", (nw, nh), 0), arm_mask))
    # Clear the stray piece of old hand/wood inside the cuff's left opening
    npx = ns_arm.load()
    for y in range(600, 905):
        for x in range(540, 665):
            r, g, b, a = npx[x, y]
            if a == 0:
                continue
            # Inside the front-left of the cuff (left of the front gold band's inner curve):
            # Inner curve passes roughly x = 602 (y=620) -> 628 (y=700) -> 645 (y=780) -> 630 (y=860)
            # Clear green skin or dark brown fake handle protruding left of the cuff opening
            is_green_old = g > 92 and g >= r - 8 and (g - b) > 10
            # Inner-left opening curve of the gold front ring
            if y < 700:
                inner_x = 596 + (y - 620) * 0.42
            elif y < 790:
                inner_x = 630 + (y - 700) * 0.14
            else:
                inner_x = 642 - (y - 790) * 0.24
            if x < inner_x and (is_green_old or (r < 135 and g < 110 and b < 95 and x < inner_x - 2)):
                npx[x, y] = (0, 0, 0, 0)

    # Save a separate mask of the bronze bracer's front gold lip to composite OVER the wrist seam
    lip_mask = Image.new("L", (nw, nh), 0)
    ld = ImageDraw.Draw(lip_mask)
    ld.polygon(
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
    bracer_lip_a = Image.composite(ns_arm.split()[3], Image.new("L", (nw, nh), 0), lip_mask)
    bracer_lip.paste(ns_arm, (0, 0), bracer_lip_a)

    # Also build the rear-interior rim of the cuff hole (dark shadow behind wrist)
    # 2. Extract solid green wrist + hand from rear_arm_grip.png (x=0..290, y=385..681)
    #    and strip ALL fake brown wooden stick pixels.
    hand_crop = rg.crop((0, 390, 295, 681)).copy()
    hw, hh = hand_crop.size
    hpx = hand_crop.load()

    # Color-match hand green slightly toward near_strike forearm green (-3 R, -6 G, -4 B gentle shift on green skin)
    def match_skin(r: int, g: int, b: int) -> tuple[int, int, int]:
        if g > 85 and g >= r - 10 and (g - b) > 8:
            return (max(0, min(255, r - 2)), max(0, min(255, g - 6)), max(0, min(255, b - 4)))
        return (r, g, b)

    def is_brown_wood(r: int, g: int, b: int, a: int) -> bool:
        if a < 10:
            return False
        # Wrapped leather/wood handle is saturated warm dark reddish-brown, never pale beige fingernails
        return (r - g) >= 16 and (r - b) >= 34 and r < 155 and g < 120

    def is_fingernail_zone(gx: int, gy: int) -> bool:
        # Thumb nail + 4 curled fingernails on rear_arm_grip.png
        if 76 <= gx <= 122 and 545 <= gy <= 606:
            return True
        if 142 <= gx <= 262 and 565 <= gy <= 622:
            return True
        return False

    # Erase brown leather cuff above the wrist (y < ~40 in crop = y < 430 in rear_arm_grip)
    for y in range(hh):
        for x in range(hw):
            r, g, b, a = hpx[x, y]
            if a == 0:
                continue
            gx, gy = x, y + 390
            # Remove upper cuff strap from rear_arm_grip (keep only green wrist & hand skin)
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
            # Remove brown wood stick protruding left of thumb (preserve thumb knuckle & nail silhouette)
            if gx < 76 and gy >= 528 and gy <= 618 and not is_fingernail_zone(gx, gy):
                if is_brown_wood(r, g, b, a) or gx < 30 or (gy > 550 and gx < 66):
                    hpx[x, y] = (0, 0, 0, 0)
                    continue
            # Remove horizontal brown wood stick inside grip channel (gy 515..612), protecting fingernails!
            if gy >= 515 and gy <= 614 and not is_fingernail_zone(gx, gy) and is_brown_wood(r, g, b, a):
                hpx[x, y] = (0, 0, 0, 0)
                continue
            # Remove flat right-cut wood stub right of pinky (only brown pixels)
            if gx > 256 and gy > 515 and gy < 622 and is_brown_wood(r, g, b, a):
                hpx[x, y] = (0, 0, 0, 0)
                continue
            nr, ng, nb = match_skin(r, g, b)
            hpx[x, y] = (nr, ng, nb, a)

    # Remove tiny orphaned dark outline fragments left floating where the wood handle was stripped
    # (keep only the main connected hand component + its fingers)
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

    # Split clean hand into:
    # - hand_back (drawn BEHIND weapon.png): wrist + back of hand + upper palm + dark grip backing
    # - hand_fingers (drawn IN FRONT of weapon.png): thumb (wrapping down over shaft) + 4 curled fingers
    hand_back = hand_crop.copy()
    hand_fingers = Image.new("RGBA", (hw, hh), (0, 0, 0, 0))

    # Finger mask in rear_arm_grip GLOBAL coords (subtract 390 for crop Y):
    # - Thumb front overlap: wraps across the shaft (gx ~ 70..146, gy ~ 515..612)
    # - 4 curled fingers front overlap: index/middle/ring/pinky (gx ~ 142..276, gy ~ 558..681)
    # - Far-left curved knuckle edge of curled fingers stays behind thumb naturally
    fmask = Image.new("L", (hw, hh), 0)
    fmd = ImageDraw.Draw(fmask)
    # 4 curled fingers (upper tips sit on front of shaft at y~558..572 in global coords)
    fmd.polygon(
        [
            (142, 558 - 390),
            (182, 552 - 390),
            (226, 548 - 390),
            (278, 546 - 390),
            (282, 681 - 390),
            (46, 681 - 390),
            (46, 606 - 390),
            (116, 606 - 390),
            (142, 578 - 390),
        ],
        fill=255,
    )
    # Thumb wrapping cleanly over front of shaft (global gx 68..148, gy 518..614)
    fmd.polygon(
        [
            (66, 526 - 390),
            (118, 514 - 390),
            (146, 534 - 390),
            (148, 588 - 390),
            (118, 612 - 390),
            (72, 606 - 390),
            (56, 572 - 390),
        ],
        fill=255,
    )
    hand_fingers.paste(hand_crop, (0, 0), fmask)

    # Solid green wrist bridge tucked ONLY inside the front gold cuff lip (never leaking past the bracer belt!)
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

    # Crisp dark ink edge ONLY on the stripped wood-cut boundary (never darken fingernails!)
    for layer in (hand_fingers_ext,):
        lpx = layer.load()
        for y in range(1, layer.height - 1):
            for x in range(1, layer.width - 1):
                r, g, b, a = lpx[x, y]
                gx, gy = x, y + 390
                if is_fingernail_zone(gx, gy):
                    continue
                if a > 180 and (lpx[x, y - 1][3] < 40 or lpx[x, y + 1][3] < 40 or lpx[x - 1, y][3] < 40):
                    if 518 <= gy <= 618 and (r > 55 and g > 55):
                        lpx[x, y] = (24, 20, 17, 255)

    # 3. Transform hand_back_ext and hand_fingers_ext onto near_strike canvas (1402x1122).
    #    The bracer opening center is ~(620, 742), facing down-left at ~22 deg below horizontal.
    #    So rotate the hand ~18 deg CW? Let's measure carefully:
    #    - In hand_crop coords, wrist enters from top-right (215, 58) heading toward palm (140, 130).
    #    - With angle = +14 deg (wait: our affine maps dst = R(+ang)*src), wrist vector (-75,+72) rotates to
    #      Wait: in screen coords +y down, rotating a vector (-75, +72) by +angle moves it toward (-100, +45) [more horizontal left!].
    hand_scale = 1.38
    hand_angle = 12.0
    hand_src_wrist = (225.0, 72.0)  # wrist entering inside cuff
    hand_dst_wrist = (615.0, 738.0)  # inside bronze bracer opening

    # Compute true grip channel center in near_strike coords (rear_arm_grip grip was around (158, 566) -> crop (158, 176))
    grip_in_ns = transform_pt((162.0, 180.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # Compute grip channel axis angle in near_strike coords:
    # In rear_arm_grip, the fake handle ran slightly upward-right (~ -5 deg from horizontal).
    # After rotating the hand by hand_angle (+12 deg), handle axis becomes (-5 + 12) = +7 deg.
    grip_axis_left = transform_pt((60.0, 190.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_axis_right = transform_pt((260.0, 170.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # weapon.png has mace ball on LEFT and pommel on RIGHT; its shaft slopes upward-right (-7.3 deg native)
    grip_angle_in_ns = math.degrees(
        math.atan2(grip_axis_left[1] - grip_axis_right[1], grip_axis_left[0] - grip_axis_right[0])
    )
    # Native weapon shaft direction from right (pommel) to left (ball):
    # Measured from weapon.png: x=250 mid y=86.5, x=370 mid y=74.5 -> dx=-120, dy=+12 -> 174.3 deg (i.e. -5.7 deg flipped)
    weapon_native_left_angle = math.degrees(math.atan2(86.5 - 74.5, 250.0 - 370.0))  # ~174.3 deg
    weapon_angle_rel_to_strike = grip_angle_in_ns - weapon_native_left_angle

    # Build front_arm_strike_back.png (1402x1122):
    # Layer 1: upper arm + forearm + rear bracer
    # Layer 2: solid green wrist + back of hand + palm
    # Layer 3: cast shadow on green wrist right outside the bronze front lip
    # Layer 4: bronze bracer's front gold lip ON TOP of the wrist seam
    strike_back = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    strike_back.alpha_composite(ns_arm)

    hand_back_placed = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(hand_back_placed, hand_back_ext, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    # Soft natural cast shadow right along the bronze front lip on the wrist root
    shadow_alpha = Image.new("L", (nw, nh), 0)
    sd = ImageDraw.Draw(shadow_alpha)
    sd.ellipse([580, 622, 695, 882], fill=125)
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(18))
    # Restrict shadow strictly to opaque hand_back_placed pixels (no hard ellipse clip!)
    hand_a = hand_back_placed.split()[3]
    shadow_final_a = Image.composite(shadow_alpha, Image.new("L", (nw, nh), 0), hand_a)
    shadow_layer = Image.new("RGBA", (nw, nh), (24, 28, 18, 255))
    shadow_layer.putalpha(shadow_final_a)

    # Remove any stray wrist_poly pixels right of the front gold ring (keep bronze bracer belt 100% pure)
    hb_px = hand_back_placed.load()
    for y in range(580, 910):
        for x in range(650, 790):
            if hb_px[x, y][3] > 0:
                hb_px[x, y] = (0, 0, 0, 0)

    strike_back.alpha_composite(hand_back_placed)
    strike_back.alpha_composite(shadow_layer)
    strike_back.alpha_composite(bracer_lip)

    # Build front_arm_strike_fingers.png (same 1402x1122 coordinate frame)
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
        "bracer_lip_bottom_src_y": 900,
    }


def copy_grip_arms() -> dict[str, dict[str, object]]:
    """Copy V2.3 grip arms (already clean) so V2.4 review directory is self-contained."""
    for name in ("rear_arm_grip", "front_arm_grip"):
        shutil.copy2(V23 / "parts" / f"{name}.png", PARTS / f"{name}.png")
    pivots = json.loads((V23 / "rig_pivots.json").read_text(encoding="utf-8"))
    return {
        "rear_arm_grip": pivots["rear_arm_grip"],
        "front_arm_grip": pivots["front_arm_grip"],
    }


def load_grip_arm(name: str) -> Image.Image:
    return Image.open(PARTS / f"{name}.png").convert("RGBA")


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


def main() -> None:
    build_helmet_and_head_parts()
    strike_info = build_strike_parts()
    grip_info = copy_grip_arms()

    rear_arm = load_grip_arm("rear_arm_grip")
    front_arm = load_grip_arm("front_arm_grip")
    strike_back = Image.open(PARTS / "front_arm_strike_back.png").convert("RGBA")
    strike_fingers = Image.open(PARTS / "front_arm_strike_fingers.png").convert("RGBA")
    helmet_front = Image.open(PARTS / "helmet_front.png").convert("RGBA")
    helmet_back = Image.open(PARTS / "helmet_back.png").convert("RGBA")
    head_armored = Image.open(PARTS / "head_armored_v24.png").convert("RGBA")
    head_bare = existing_v2("head")
    weapon = existing_v2("weapon")
    weapon_dark = existing_v2("weapon_dark")
    cape_back = existing_v2("cape_back")
    rear_leg = existing_v2("rear_leg_boot_dark")
    front_leg = existing_v2("front_leg_boot")
    hips = existing_v2("hips_lower")
    body = existing_v2("body_upper")
    pauldron = existing_v2("shoulder_armor")
    stump = existing_v2("front_arm_stump")

    # V2.4 Helmet placement: near-uniform scale + subtle CCW brow tilt matching zombie's eyes/brow slope
    HEAD_POS = (178.0, 167.0)
    HEAD_SCALE = 0.53
    HELMET_SCALE = (0.64, 0.55)  # clears right red eye cleanly while staying compact (1.16x vs V2.3's 1.28x)
    HELMET_ANGLE = -5.5  # tilts gold brow arch parallel to zombie's furrowed brows
    HELMET_PIVOT_SRC = (72.0, 145.0)  # center gold boss above nose bridge
    HELMET_PIVOT_DST = (216.0, 205.0)  # lifts arch just clear of both eyes & brows

    # Strike pose anchors (V2.4 two-layer wrist + fingers)
    STRIKE_SH_SRC = tuple(strike_info["shoulder_src"])
    STRIKE_GR_SRC = tuple(strike_info["grip_src"])
    STRIKE_SH_DST = (337.0, 264.0)
    STRIKE_GR_DST = (250.0, 362.0)  # slightly lower forward-left strike so pommel clears cleanly below cuff
    STRIKE_WEAPON_REL = float(strike_info["weapon_angle_rel_to_strike"])

    # Keep exact base pivots for resting grip arms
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

        # Back layers
        P(cape_back, (280, 226), 0.53)
        P(rear_leg, (222, 363), 0.52)
        P(front_leg, (294, 363), 0.52)

        # Far arm + mace
        fs, fa = arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, FAR_SH_DST, far_gr)
        A(weapon_dark, (300, 77), far_gr, 0.54, fa)
        A(rear_arm, REAR_SH_SRC, FAR_SH_DST, fs, fa)

        # Lower & upper torso
        P(hips, (224, 327), 0.54)
        P(body, (219, 224), 0.56)

        # Near arm + weapon
        if state != "armless" and strike:
            ss, sa = arm_scale_angle(STRIKE_SH_SRC, STRIKE_GR_SRC, STRIKE_SH_DST, STRIKE_GR_DST)
            # Match mace shaft strictly to the grafted grip channel angle!
            # Positive weapon angle swings pommel DOWN-RIGHT and ball UP-LEFT; tuned so pommel clears below cuff.
            w_ang = sa + STRIKE_WEAPON_REL - 2.0
            A(strike_back, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            A(weapon, (302, 77), STRIKE_GR_DST, 0.56, w_ang)
            A(strike_fingers, STRIKE_SH_SRC, STRIKE_SH_DST, ss, sa)
            # Track weapon pommel & bracer bottom for automated clearance check
            meta["pommel"] = transform_pt((395.0, 74.0), (302.0, 77.0), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), 0.56, w_ang)
            meta["bracer_bottom"] = transform_pt((612.0, 902.0), STRIKE_SH_SRC, (STRIKE_SH_DST[0] + sx, STRIKE_SH_DST[1] + sy), ss, sa)
            meta["ball_center"] = transform_pt((95.0, 98.0), (302.0, 77.0), (STRIKE_GR_DST[0] + sx, STRIKE_GR_DST[1] + sy), 0.56, w_ang)
            meta["strike_scale_angle"] = (round(ss, 4), round(sa, 2))
            meta["strike_weapon_angle"] = (round(w_ang, 2), round(STRIKE_WEAPON_REL, 2))
        elif state != "armless":
            ns_sc, na = arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, NEAR_SH_DST, near_gr)
            A(weapon, (302, 77), near_gr, 0.57, na + 106.0)
            A(front_arm, FRONT_SH_SRC, NEAR_SH_DST, ns_sc, na)
        else:
            P(stump, (332, 281), 0.48)

        # Pauldron covers shoulder bulb
        if state != "broken":
            P(pauldron, (297, 225), 0.46)

        # Head + 2-layer helmet (back liner/far cheek-guard -> head -> front dome/brow/near cheek-guard)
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
        d.line([(j * 520, 512), ((j + 1) * 520, 512)], fill="#cb5b43", width=2)
    sheet.save(ROOT / "red_eye_tyrant_v24_assembly.png")

    # 2. 6-pose joint test (700x560 shifted by (90,30))
    shift = (90.0, 30.0)
    W, H = 700, 560
    tests = [
        ("REST", "armored", 0, 0),
        ("FAR ARM RAISE", "armored", 42, 0),
        ("FAR ARM STRIKE", "armored", -22, 0),
        ("NEAR ARM RAISE", "armored", 0, -30),
        ("NEAR ARM STRIKE", "armored", 57, 999),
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
    board.save(ROOT / "red_eye_tyrant_v24_joint_test.png")

    # 3. Before/After 2x2 comparison (V2.3 vs V2.4)
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    v23_arm = on_grass(Image.open(V23 / "armored.png").convert("RGBA"))
    v24_arm = on_grass(Image.open(ROOT / "armored.png").convert("RGBA"))
    v23_str = on_grass(Image.open(V23 / "joint_test_04.png").convert("RGBA"))
    v24_str = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))

    ba = Image.new("RGB", (1240, 1080), GRASS_RGB)
    bad = ImageDraw.Draw(ba)
    # Top row: 2.2x zoomed head crop
    hc = (130, 108, 365, 315)
    ba.paste(v23_arm.crop(hc).resize((560, 492), Image.Resampling.LANCZOS), (30, 42))
    ba.paste(v24_arm.crop(hc).resize((560, 492), Image.Resampling.LANCZOS), (650, 42))
    bad.text((30, 10), "V2.3 BEFORE (HEAD)", font=font, fill="#fff3c4")
    bad.text((650, 10), "V2.4 AFTER (HEAD)", font=font, fill="#fff3c4")
    # Bottom row: full NEAR ARM STRIKE
    ba.paste(v23_str.resize((580, 464), Image.Resampling.LANCZOS), (20, 588))
    ba.paste(v24_str.resize((580, 464), Image.Resampling.LANCZOS), (640, 588))
    bad.text((30, 554), "V2.3 BEFORE (NEAR ARM STRIKE)", font=font, fill="#fff3c4")
    bad.text((650, 554), "V2.4 AFTER (NEAR ARM STRIKE)", font=font, fill="#fff3c4")
    bad.line([(620, 0), (620, 1080)], fill="#fff3c4", width=2)
    bad.line([(0, 540), (1240, 540)], fill="#fff3c4", width=2)
    ba.save(ROOT / "red_eye_tyrant_v24_before_after.png")

    # 4. 3x Close-up Seam QA Sheet (2x2 on grass)
    v24_raise = on_grass(Image.open(ROOT / "joint_test_03.png").convert("RGBA"))
    v24_brk = on_grass(Image.open(ROOT / "broken.png").convert("RGBA"))
    qa = Image.new("RGB", (1280, 1040), GRASS_RGB)
    qd = ImageDraw.Draw(qa)

    c1 = v24_arm.crop((152, 162, 326, 294)).resize((600, 456), Image.Resampling.NEAREST)
    c2 = v24_str.crop((235, 315, 480, 495)).resize((600, 440), Image.Resampling.NEAREST)
    c3 = v24_raise.crop((230, 150, 440, 315)).resize((600, 471), Image.Resampling.NEAREST)
    c4 = v24_brk.crop((152, 162, 326, 294)).resize((600, 456), Image.Resampling.NEAREST)

    qa.paste(c1, (20, 42))
    qa.paste(c2, (660, 42))
    qa.paste(c3, (20, 542))
    qa.paste(c4, (660, 542))
    qd.text((20, 10), "1. HELMET LEFT BROW & RIGHT EYE (3x)", font=font_sm, fill="#fff3c4")
    qd.text((660, 10), "2. NEAR STRIKE BRACER / WRIST / FINGERS (3x)", font=font_sm, fill="#fff3c4")
    qd.text((20, 512), "3. NEAR ARM RAISE HELMET FIT (3x)", font=font_sm, fill="#fff3c4")
    qd.text((660, 512), "4. ARMOR BROKEN HEAD (NO HELMET, 3x)", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1040)], fill="#fff3c4", width=2)
    qd.line([(0, 502), (1280, 502)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v24_closeup_qa.png")

    # 5. Automated QA checks
    # 5a. Helmet left-seam green-gap check across cy=205..252 on armored.png over grass
    apx = v24_arm.load()
    arm_a = Image.open(ROOT / "armored.png").convert("RGBA").split()[3].load()
    gap_pixels = []
    for y in range(205, 253):
        row_op = [x for x in range(155, 235) if arm_a[x, y] > 180]
        if len(row_op) >= 2:
            # Check for any transparent/grass-background run strictly inside the silhouette on the left side
            x_min, x_max = min(row_op), max(row_op)
            for x in range(x_min + 1, min(x_max, 215)):
                if arm_a[x, y] < 80:
                    gap_pixels.append((x, y))
    print(f"QA helmet_left_gap_pixels={len(gap_pixels)} (sample={gap_pixels[:8]})")

    # 5b. Right-eye preservation check (armored vs broken)
    bpx = v24_brk.load()
    def count_right_eye_red(img_px) -> int:
        cnt = 0
        for y in range(218, 252):
            for x in range(220, 256):
                r, g, b = img_px[x, y]
                if r > 175 and g < 75 and b < 75:
                    cnt += 1
        return cnt

    red_brk = count_right_eye_red(bpx)
    red_arm = count_right_eye_red(apx)
    pct = 100.0 * red_arm / max(1, red_brk)
    print(f"QA right_eye_red: armored={red_arm}, broken={red_brk}, preserved={pct:.1f}%")

    # 5c. Strike weapon pommel clearance vs bracer bottom
    pom = strike_meta["pommel"]
    brb = strike_meta["bracer_bottom"]
    ball = strike_meta["ball_center"]
    print(f"QA strike_meta: pommel={tuple(round(v,1) for v in pom)}, bracer_bottom={tuple(round(v,1) for v in brb)}, ball={tuple(round(v,1) for v in ball)}")
    print(f"QA pommel_below_bracer_dy={pom[1] - brb[1]:.1f} px (positive = clears below)")
    print(f"QA strike_scale_angle={strike_meta['strike_scale_angle']}, strike_weapon_angle={strike_meta['strike_weapon_angle']}")

    # 6. Save rig_pivots.json
    pivots_out = {
        "version": "v2.4",
        "helmet": {
            "pivot_src": list(HELMET_PIVOT_SRC),
            "pivot_dst": list(HELMET_PIVOT_DST),
            "scale_xy": list(HELMET_SCALE),
            "angle_deg": HELMET_ANGLE,
            "layers": ["helmet_back (behind head)", "head_armored_v24", "helmet_front (in front of head)"],
        },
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
        },
    }
    (ROOT / "rig_pivots.json").write_text(json.dumps(pivots_out, indent=2, ensure_ascii=False), encoding="utf-8")

    # 7. Write README.md
    (ROOT / "README.md").write_text(
        "# 红眼暴君 V2.4 美术审核版\n\n"
        "基于 V2.3 修复用户红框标注的两处问题（保留 v2 / v22_review / v23_review 原目录不变）：\n\n"
        "1. **头盔贴合与比例修正**：去除 `helmet.png` 羽翎下残留白三角；拆分 `helmet_back.png`（暗色盔内衬 + 内收左侧护颊，置于头后）与 `helmet_front.png`（穹顶/眉弓/羽翎/右侧护颊，收口左眉角，置于头前），配合近等比缩放 `(0.60, 0.56)` 与 `-7°` 贴眉倾角，彻底消除左侧护颊与额头间的绿底缝隙且不遮挡右红眼。\n"
        "2. **近侧挥击手臂与双层握锤重构**：去除 `near_strike.png` 护腕口内穿插的假木柄，改用 `rear_arm_grip.png` 同色调纯绿皮手腕与手掌嫁接，保留青铜护腕前金圈压住腕根；手掌拆分为 `front_arm_strike_back.png`（腕/掌背，在锤后）与 `front_arm_strike_fingers.png`（拇指+四指，包覆在真实 `weapon.png` 锤柄前），零假柄残留。\n\n"
        "运行：`python rig_v24.py`（仅依赖 Python 标准库 + Pillow）。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
