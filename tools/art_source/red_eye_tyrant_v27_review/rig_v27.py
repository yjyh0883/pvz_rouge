"""Red-Eye Tyrant V2.7 Full-Body Dynamic Hierarchical Rig (pure Python + Pillow).

Upgrades V2.6's approved base anatomy into dynamic, weighty PvZ1 Gargantuar keyframes:
1. Full-body hierarchical articulation: Pelvis -> Torso -> (Head/Helmet/Plume, Pauldron, Cape, Arms)
   with sole-locked flexing knees keeping all 12 boots planted flat on GROUND LINE.
2. Rebuilt NEAR ARM STRIKE: genuine LEFT hand + twin-rivet flat copper bracer slams forward-down-left
   onto GROUND LINE left of the front boot; far RIGHT arm pulls back-down behind torso as counterweight
   (zero dual-mace clash, zero face obstruction).
3. Heavyweight arcs: idle left mace leans back-right ~18-22 deg toward shoulder; raises hoist high past
   head/helmet; both strikes slam mace balls down to touch/graze GROUND LINE.
4. Secondary follow-through: split helmet_plume.png + billowing cape_back; weathered ARM LOSS hunched
   wounded stance with aged gray-yellow bone, deep root AO under pauldron, and torn cloth sleeve rags.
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
V26 = ROOT.parent / "red_eye_tyrant_v26_review"
PARTS = ROOT / "parts"
PARTS.mkdir(parents=True, exist_ok=True)
(ROOT / ".gdignore").write_text("", encoding="utf-8")

GRASS_RGB = (111, 155, 75)
GROUND_Y = 488.0  # rear/far boot sole in 520x520 base coords
FRONT_BOOT_PERSP_DY = 1.5  # foreground boot sits 1.5px lower for 2.5D depth

# Head / helmet base alignment (matches approved V2.5/V2.6 0-clip, 0-gap, 100%-eye fit)
HEAD_POS = (178.0, 167.0)
HEAD_SCALE = 0.53
HELMET_SCALE = (0.70, 0.61)
HELMET_ANGLE = -5.0
HELMET_PIVOT_SRC = (72.0, 145.0)
HELMET_PIVOT_DST = (221.0, 204.0)
PLUME_COLLAR_SRC = (92.0, 82.0)

# Spine & neck hierarchical pivots in base 520x520 canvas coords
SPINE_BASE = (292.0, 344.0)
NECK_BASE = (256.0, 250.0)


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


def rot_pt(pt: tuple[float, float], pivot: tuple[float, float], angle_deg: float) -> tuple[float, float]:
    dx = pt[0] - pivot[0]
    dy = pt[1] - pivot[1]
    c = math.cos(math.radians(angle_deg))
    s = math.sin(math.radians(angle_deg))
    return (pivot[0] + c * dx - s * dy, pivot[1] + s * dx + c * dy)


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


def build_split_helmet_parts() -> None:
    """Split V2.6 helmet_front.png at gold finial collar into dome + dynamic plume/feathers."""
    for name in ("helmet_back", "head_armored_v26"):
        shutil.copy2(V26 / "parts" / f"{name}.png", PARTS / f"{name}.png")
    hf = Image.open(V26 / "parts" / "helmet_front.png").convert("RGBA")
    w, h = hf.size
    # Plume & twin pheasant feathers sit above the gold finial collar line:
    # sloping slightly down-right from (76, 86) through (108, 88) to feather tips (305, 130)
    plume_mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(plume_mask).polygon(
        [
            (0, 0),
            (w, 0),
            (w, 134),
            (168, 128),
            (132, 108),
            (114, 88),
            (72, 84),
            (0, 74),
        ],
        fill=255,
    )
    plume = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    plume.paste(hf, (0, 0), plume_mask)
    # Give slight overlap on dome under finial collar so rotating plume ±15 deg never shows a seam!
    dome_mask = Image.new("L", (w, h), 255)
    ImageDraw.Draw(dome_mask).polygon(
        [
            (0, 0),
            (w, 0),
            (w, 128),
            (172, 122),
            (138, 102),
            (116, 80),
            (72, 76),
            (0, 68),
        ],
        fill=0,
    )
    dome = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dome.paste(hf, (0, 0), dome_mask)
    dome.save(PARTS / "helmet_dome_front.png")
    plume.save(PARTS / "helmet_plume.png")


def build_weathered_stump() -> None:
    """Rebuild front_arm_stump with aged warm gray-yellow bone, deep root AO, and torn crimson cloth rags."""
    src = existing_v2("front_arm_stump")
    w, h = src.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = src.load()
    opx = out.load()

    # Step 1: Recolor bright pure-white bone pixels into weathered warm gray-yellow aged bone
    #         with gentle mottled bone grain & deeper shadow near upper root (y < 120)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            is_bright_bone = r > 170 and g > 165 and b > 140 and (r - b) < 55
            if is_bright_bone:
                # Aged warm gray-yellow bone tone
                grain = ((x * 13 + y * 29) % 17 - 8) * 0.8
                nr = r * 0.80 + grain
                ng = g * 0.75 + grain * 0.9
                nb = b * 0.62 + grain * 0.6
                # Deep ambient-occlusion shadow near bone socket root under pauldron (y < 128)
                if y < 128:
                    ao = 0.50 + 0.50 * max(0.0, (y - 84.0) / 44.0)
                    nr *= ao
                    ng *= ao
                    nb *= ao
                # Subtle lower-right curvature darkening
                if x > 130 and y > 136:
                    nr *= 0.88
                    ng *= 0.86
                    nb *= 0.84
                opx[x, y] = (max(0, min(255, int(nr))), max(0, min(255, int(ng))), max(0, min(255, int(nb))), a)
            else:
                opx[x, y] = (r, g, b, a)

    # Step 2: Paint dark ragged cloth sleeve cuff & shadowed shoulder cavity around bone root
    #         so the bone emerges cleanly from torn crimson/leather rags beneath the lion pauldron!
    rag = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rag)
    # Deep dark hollow socket right behind bone exit
    rd.ellipse([78, 72, 134, 120], fill=(32, 14, 12, 245))
    # Torn crimson-brown cloth rags (matches cape_back tones!) with jagged hanging points
    rag_outer = [
        (16, 62),
        (54, 48),
        (134, 52),
        (146, 86),
        (130, 108),
        (114, 96),
        (98, 122),
        (82, 102),
        (60, 126),
        (46, 104),
        (20, 114),
    ]
    rd.polygon(rag_outer, fill=(96, 30, 28, 255))
    rd.polygon(
        [(24, 66), (56, 54), (128, 58), (138, 82), (118, 92), (96, 110), (78, 92), (58, 112), (34, 96)],
        fill=(128, 42, 38, 255),
    )
    # Crisp dark ink outline along jagged bottom tear
    rd.line(
        [(20, 114), (46, 104), (60, 126), (82, 102), (98, 122), (114, 96), (130, 108), (146, 86)],
        fill=(24, 16, 14, 255),
        width=4,
    )
    # Soft drop shadow cast down onto upper bone shaft right below cloth edge
    shadow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shadow).ellipse([72, 86, 136, 134], fill=140)
    shadow = shadow.filter(ImageFilter.GaussianBlur(7))
    sh_layer = Image.new("RGBA", (w, h), (28, 16, 14, 255))
    sh_layer.putalpha(Image.composite(shadow, Image.new("L", (w, h), 0), out.split()[3]))

    out.alpha_composite(sh_layer)
    out.alpha_composite(rag)
    # Re-ensure bone shaft exits slightly in FRONT of bottom cavity shadow while tucked under front cloth lip
    bone_tip_mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(bone_tip_mask).polygon([(94, 108), (166, 108), (166, 178), (94, 178)], fill=255)
    # Copy bone pixels below y=110 cleanly above rear cavity
    tip = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tip_px = tip.load()
    for y in range(106, h):
        for x in range(86, w):
            r, g, b, a = px[x, y]
            if a > 0 and r > 170 and g > 165 and b > 140 and (r - b) < 55:
                grain = ((x * 13 + y * 29) % 17 - 8) * 0.8
                ao = 0.62 + 0.38 * max(0.0, min(1.0, (y - 106.0) / 28.0))
                tip_px[x, y] = (
                    max(0, min(255, int((r * 0.80 + grain) * ao))),
                    max(0, min(255, int((g * 0.75 + grain * 0.9) * ao))),
                    max(0, min(255, int((b * 0.62 + grain * 0.6) * ao))),
                    a,
                )
            elif a > 120 and r < 50 and g < 45 and b < 40 and y > 112:
                tip_px[x, y] = (r, g, b, a)
    out.alpha_composite(tip)
    # Small crisp red cloth fold right across the top-front of the bone root
    front_lip = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(front_lip)
    fd.polygon([(78, 92), (104, 114), (122, 92), (138, 102), (126, 76), (82, 76)], fill=(116, 36, 32, 255))
    fd.line([(78, 92), (104, 114), (122, 92), (138, 102)], fill=(24, 16, 14, 255), width=4)
    out.alpha_composite(front_lip)
    out.save(PARTS / "front_arm_stump_v27.png")


def build_slam_left_hand_parts() -> dict[str, object]:
    """Build dedicated forward-down-left ground-slam LEFT HAND (true concept left fist + twin-rivet bracer)."""
    ns = Image.open(V23 / "near_strike.png").convert("RGBA")
    nw, nh = ns.size

    arm_mask = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(arm_mask).polygon(
        [
            (665, 0), (nw, 0), (nw, nh), (590, nh), (580, 920), (596, 875),
            (582, 830), (558, 775), (545, 720), (542, 668), (562, 622), (612, 578), (675, 540),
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

    lip_mask = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(lip_mask).polygon(
        [
            (612, 588), (668, 624), (694, 686), (698, 760), (680, 838), (642, 898),
            (596, 912), (576, 868), (596, 818), (612, 748), (602, 668), (580, 620),
        ],
        fill=255,
    )
    bracer_lip = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    bracer_lip.paste(ns_arm, (0, 0), Image.composite(ns_arm.split()[3], Image.new("L", (nw, nh), 0), lip_mask))

    # Extract genuine LEFT FIST from concept_portrait.jpg (ZERO right-hand reuse!)
    cp = Image.open(V2 / "concept_portrait.jpg").convert("RGBA")
    cw, ch = cp.size
    clh = cp.crop((int(cw * 0.72), int(ch * 0.36), int(cw * 0.92), int(ch * 0.66))).copy()
    fw, fh = clh.size

    def clean_skin(im: Image.Image) -> Image.Image:
        out = im.copy()
        px = out.load()
        for y in range(fh):
            for x in range(fw):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                if r > 188 and g > 182 and b > 170 and max(r, g, b) - min(r, g, b) < 28:
                    px[x, y] = (0, 0, 0, 0)
                    continue
                is_dark_ink = r < 52 and g < 48 and b < 45
                is_nail = 48 <= x <= 74 and 92 <= y <= 120 and r > 105 and g > 102
                if not is_dark_ink and not is_nail and (r - g) >= 16 and (r - b) >= 28:
                    px[x, y] = (0, 0, 0, 0)
                    continue
                if g > 85 and g >= r - 8 and (g - b) > 8:
                    px[x, y] = (max(0, r - 5), max(0, g - 12), max(0, b - 7), a)
        return out

    thumb_mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(thumb_mask).polygon([(72, 66), (96, 66), (98, 92), (86, 112), (74, 126), (50, 122), (48, 104), (58, 80)], fill=255)
    thumb_layer = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    thumb_layer.paste(clh, (0, 0), thumb_mask)
    thumb_layer = clean_skin(thumb_layer)

    back_hand = Image.new("RGBA", (fw + 70, fh), (0, 0, 0, 0))
    wd = ImageDraw.Draw(back_hand)
    wrist_pts = [(66, 98), (150, 96), (222, 104), (226, 178), (154, 186), (78, 172)]
    wd.polygon(wrist_pts, fill=(104, 105, 86, 255))
    wd.polygon([(78, 104), (154, 102), (218, 112), (218, 160), (104, 166)], fill=(125, 125, 103, 255))
    wd.polygon([(118, 112), (160, 108), (206, 116), (204, 140), (130, 146)], fill=(140, 139, 116, 255))
    wd.line([(66, 98), (150, 96), (222, 104)], fill=(22, 18, 16, 255), width=5)
    wd.line([(78, 172), (154, 186), (226, 178)], fill=(22, 18, 16, 255), width=5)
    back_hand.alpha_composite(thumb_layer, (0, 0))

    fingers_mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(fingers_mask).polygon(
        [(84, 92), (108, 86), (136, 90), (155, 104), (162, 130), (158, 158), (148, 182), (126, 200), (92, 202), (72, 188), (64, 168), (68, 146), (74, 124), (80, 106)],
        fill=255,
    )
    fingers_raw = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    fingers_raw.paste(clh, (0, 0), fingers_mask)
    ff_ext = Image.new("RGBA", (fw + 70, fh), (0, 0, 0, 0))
    ff_ext.alpha_composite(clean_skin(fingers_raw), (0, 0))

    # Orient hand for powerful FORWARD-DOWN-LEFT slam!
    # At hand_angle = -78 deg CCW inside near_strike, when the arm extends down-left (~sa = +12 deg),
    # the mace shaft drives forward-down-left at ~165 deg (ball smashing onto GROUND LINE left of front boot!).
    hand_scale = 2.02
    hand_angle = -80.0
    hand_src_wrist = (158.0, 140.0)
    hand_dst_wrist = (615.0, 738.0)

    grip_in_ns = transform_pt((100.0, 140.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    axis_ball = transform_pt((114.0, 72.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    axis_pommel = transform_pt((86.0, 206.0), hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    grip_angle_in_ns = math.degrees(math.atan2(axis_ball[1] - axis_pommel[1], axis_ball[0] - axis_pommel[0]))
    weapon_native_left_angle = math.degrees(math.atan2(86.5 - 74.5, 250.0 - 370.0))
    weapon_angle_rel = grip_angle_in_ns - weapon_native_left_angle

    strike_back = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    strike_back.alpha_composite(ns_arm)
    back_placed = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(back_placed, back_hand, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    bpx = back_placed.load()
    for y in range(580, 920):
        for x in range(650, 820):
            if bpx[x, y][3] > 0:
                bpx[x, y] = (0, 0, 0, 0)

    shadow_alpha = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(shadow_alpha).ellipse([580, 622, 695, 882], fill=120)
    shadow_alpha = shadow_alpha.filter(ImageFilter.GaussianBlur(18))
    shadow_layer = Image.new("RGBA", (nw, nh), (24, 28, 18, 255))
    shadow_layer.putalpha(Image.composite(shadow_alpha, Image.new("L", (nw, nh), 0), back_placed.split()[3]))

    strike_back.alpha_composite(back_placed)
    strike_back.alpha_composite(shadow_layer)
    strike_back.alpha_composite(bracer_lip)

    strike_fingers = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    affine_paste(strike_fingers, ff_ext, hand_src_wrist, hand_dst_wrist, hand_scale, hand_angle)
    fpx = strike_fingers.load()
    for y in range(580, 920):
        for x in range(650, 820):
            if fpx[x, y][3] > 0:
                fpx[x, y] = (0, 0, 0, 0)

    strike_back.save(PARTS / "front_arm_strike_slam_back.png")
    strike_fingers.save(PARTS / "front_arm_strike_slam_fingers.png")
    return {
        "shoulder_src": [1170, 195],
        "grip_src": [round(grip_in_ns[0], 1), round(grip_in_ns[1], 1)],
        "weapon_angle_rel": round(weapon_angle_rel, 2),
    }


def render_flexed_grounded_leg(
    canvas: Image.Image,
    leg_im: Image.Image,
    base_pos: tuple[float, float],
    scale: float,
    shift: tuple[float, float],
    pelvis_dx: float,
    pelvis_dy: float,
    cuff_ratio: float = 0.54,
) -> None:
    """Lock armored boot (y >= cuff_y) flat on GROUND LINE while crouching/shearing trouser thigh to follow pelvis."""
    scaled = leg_im.resize(
        (max(1, round(leg_im.width * scale)), max(1, round(leg_im.height * scale))),
        Image.Resampling.LANCZOS,
    )
    sw, sh = scaled.size
    cuff_y = round(sh * cuff_ratio)
    pad_x = 40
    pad_y = 14
    out_w = sw + pad_x * 2
    out_h = sh + pad_y
    warped = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
    # Boot stays 100% locked at y=pad_y+cuff_y .. pad_y+sh, x=pad_x .. pad_x+sw
    warped.alpha_composite(scaled.crop((0, cuff_y, sw, sh)), (pad_x, pad_y + cuff_y))
    # Upper thigh smoothly compresses down by pelvis_dy and shears horizontally to pelvis_dx!
    new_thigh_h = max(16, cuff_y - round(pelvis_dy))
    thigh_src = scaled.crop((0, 0, sw, cuff_y))
    thigh_comp = thigh_src.resize((sw, new_thigh_h), Image.Resampling.LANCZOS)
    top_dst_y = pad_y + cuff_y - new_thigh_h
    for y in range(new_thigh_h):
        t = (new_thigh_h - y) / new_thigh_h
        dx = pelvis_dx * (t * t * (3.0 - 2.0 * t))
        row = thigh_comp.crop((0, y, sw, y + 1)).transform(
            (out_w, 1),
            Image.Transform.AFFINE,
            (1.0, 0.0, -(pad_x + dx), 0.0, 1.0, 0.0),
            Image.Resampling.BILINEAR,
        )
        warped.paste(row, (0, top_dst_y + y), row)
    canvas.alpha_composite(warped, (round(base_pos[0] + shift[0] - pad_x), round(base_pos[1] + shift[1] - pad_y)))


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
    build_split_helmet_parts()
    build_weathered_stump()
    slam_info = build_slam_left_hand_parts()
    for name in ("rear_arm_grip", "front_arm_grip", "rear_leg_grounded", "front_leg_grounded"):
        shutil.copy2(V26 / "parts" / f"{name}.png", PARTS / f"{name}.png")

    v26_piv = json.loads((V26 / "rig_pivots.json").read_text(encoding="utf-8"))
    rear_leg_info = v26_piv["boots"]["rear_leg_grounded"]
    front_leg_info = v26_piv["boots"]["front_leg_grounded"]

    rear_leg = Image.open(PARTS / "rear_leg_grounded.png").convert("RGBA")
    front_leg = Image.open(PARTS / "front_leg_grounded.png").convert("RGBA")
    rear_arm = Image.open(PARTS / "rear_arm_grip.png").convert("RGBA")
    front_arm = Image.open(PARTS / "front_arm_grip.png").convert("RGBA")
    slam_back = Image.open(PARTS / "front_arm_strike_slam_back.png").convert("RGBA")
    slam_fingers = Image.open(PARTS / "front_arm_strike_slam_fingers.png").convert("RGBA")
    helmet_back = Image.open(PARTS / "helmet_back.png").convert("RGBA")
    helmet_dome = Image.open(PARTS / "helmet_dome_front.png").convert("RGBA")
    helmet_plume = Image.open(PARTS / "helmet_plume.png").convert("RGBA")
    head_armored = Image.open(PARTS / "head_armored_v26.png").convert("RGBA")
    head_bare = existing_v2("head")
    weapon = existing_v2("weapon")
    weapon_dark = existing_v2("weapon_dark")
    cape_back = existing_v2("cape_back")
    hips = existing_v2("hips_lower")
    body = existing_v2("body_upper")
    pauldron = existing_v2("shoulder_armor")
    stump = Image.open(PARTS / "front_arm_stump_v27.png").convert("RGBA")

    rear_leg_base = (rear_leg_info["pos_x"], rear_leg_info["pos_y"])
    front_leg_base = (front_leg_info["pos_x"], front_leg_info["pos_y"])
    v23_piv = json.loads((V23 / "rig_pivots.json").read_text(encoding="utf-8"))
    REAR_SH_SRC = tuple(v23_piv["rear_arm_grip"]["shoulder"])
    REAR_GR_SRC = tuple(v23_piv["rear_arm_grip"]["grip"])
    FRONT_SH_SRC = tuple(v23_piv["front_arm_grip"]["shoulder"])
    FRONT_GR_SRC = tuple(v23_piv["front_arm_grip"]["grip"])
    SLAM_SH_SRC = tuple(slam_info["shoulder_src"])
    SLAM_GR_SRC = tuple(slam_info["grip_src"])
    SLAM_W_REL = float(slam_info["weapon_angle_rel"])

    # Torso-local reference anchor positions (in 520x520 base coords when pelvis=(0,0), torso=0)
    BODY_POS = (219.0, 224.0)
    BODY_SC = 0.56
    HIPS_POS = (224.0, 327.0)
    HIPS_SC = 0.54
    CAPE_ANCHOR_BASE = (306.0, 240.0)
    FAR_SH_BASE = (240.0, 270.0)
    FAR_GR_BASE = (178.0, 373.0)
    NEAR_SH_BASE = (337.0, 264.0)
    NEAR_GR_BASE = (428.0, 337.0)
    PAULDRON_PIVOT_SRC = (56.0, 62.0)  # upper inner rim sitting on left shoulder
    PAULDRON_ANCHOR_BASE = (323.0, 254.0)
    PAULDRON_SC = 0.46
    STUMP_BASE = (356.0, 304.0)

    def render_dynamic_pose(
        size: tuple[int, int],
        shift: tuple[float, float],
        *,
        state: str = "armored",
        pelvis: tuple[float, float] = (0.0, 0.0),
        torso_deg: float = 0.0,
        head_extra: float = 0.0,
        pauldron_extra: float = 0.0,
        pauldron_off: tuple[float, float] = (0.0, 0.0),
        cape_deg: float = 0.0,
        plume_deg: float = 0.0,
        far_ang: float = 0.0,
        far_w_extra: float = 0.0,
        near_ang: float = 0.0,
        near_w_extra: float = 0.0,
        near_slam: bool = False,
    ) -> tuple[Image.Image, dict[str, tuple[float, float]]]:
        canvas = Image.new("RGBA", size, (0, 0, 0, 0))
        sx, sy = shift
        pdx, pdy = pelvis
        spine = (SPINE_BASE[0] + pdx, SPINE_BASE[1] + pdy)
        meta: dict[str, tuple[float, float]] = {}

        def t_world(pt: tuple[float, float]) -> tuple[float, float]:
            rp = rot_pt((pt[0] + pdx, pt[1] + pdy), spine, torso_deg)
            return (rp[0] + sx, rp[1] + sy)

        # 1. Dynamic billowing cape behind torso & legs
        cape_w = t_world(CAPE_ANCHOR_BASE)
        affine_paste(canvas, cape_back, (58.0, 24.0), cape_w, 0.58, torso_deg + cape_deg)

        # 2. Sole-locked flexing legs (armored boots stay 100% locked on GROUND LINE!)
        render_flexed_grounded_leg(canvas, rear_leg, rear_leg_base, rear_leg_info["scale"], shift, pdx * 0.85, pdy, 0.54)
        render_flexed_grounded_leg(canvas, front_leg, front_leg_base, front_leg_info["scale"], shift, pdx, pdy, 0.54)

        # 3. Far (RIGHT) arm + mace attached hierarchically to torso!
        far_sh_w = t_world(FAR_SH_BASE)
        far_len_scale = 1.0
        far_gr_rel = rot_delta(FAR_SH_BASE, FAR_GR_BASE, far_ang)
        far_gr_base = (FAR_GR_BASE[0] + far_gr_rel[0], FAR_GR_BASE[1] + far_gr_rel[1])
        far_gr_w = (
            far_sh_w[0] + (far_gr_base[0] - FAR_SH_BASE[0]) * far_len_scale,
            far_sh_w[1] + (far_gr_base[1] - FAR_SH_BASE[1]) * far_len_scale,
        )
        # Rotate far arm & mace slightly with torso for natural weight coupling
        fs, fa = arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, far_sh_w, far_gr_w)
        affine_paste(canvas, weapon_dark, (300, 77), far_gr_w, 0.54, fa + far_w_extra)
        affine_paste(canvas, rear_arm, REAR_SH_SRC, far_sh_w, fs, fa)
        meta["far_ball"] = transform_pt((95.0, 98.0), (300, 77), far_gr_w, 0.54, fa + far_w_extra)

        # 4. Pelvis skirt (hips_lower) follows pelvis crouch/lunge + subtle half torso lean
        hips_pivot_dst = (292.0 + pdx + sx, 360.0 + pdy + sy)
        affine_paste(canvas, hips, ((292.0 - HIPS_POS[0]) / HIPS_SC, (360.0 - HIPS_POS[1]) / HIPS_SC), hips_pivot_dst, HIPS_SC, torso_deg * 0.25)

        # 5. Upper armored torso (body_upper) rotates solidly around spine pivot
        body_src_pivot = ((SPINE_BASE[0] - BODY_POS[0]) / BODY_SC, (SPINE_BASE[1] - BODY_POS[1]) / BODY_SC)
        affine_paste(canvas, body, body_src_pivot, (spine[0] + sx, spine[1] + sy), BODY_SC, torso_deg)

        # 6. Near (LEFT) arm + mace OR weathered bone stump
        near_sh_w = t_world(NEAR_SH_BASE)
        if state != "armless" and near_slam:
            # Powerful forward-down-left ground slam kissing GROUND LINE left of front boot!
            slam_gr_w = (208.0 + sx, 442.0 + sy)
            ss, sa = arm_scale_angle(SLAM_SH_SRC, SLAM_GR_SRC, near_sh_w, slam_gr_w)
            w_ang = sa + SLAM_W_REL + 14.0
            w_sc = 0.54
            affine_paste(canvas, slam_back, SLAM_SH_SRC, near_sh_w, ss, sa)
            affine_paste(canvas, weapon, (302, 77), slam_gr_w, w_sc, w_ang)
            affine_paste(canvas, slam_fingers, SLAM_SH_SRC, near_sh_w, ss, sa)
            meta["near_ball"] = transform_pt((95.0, 98.0), (302, 77), slam_gr_w, w_sc, w_ang)
            meta["pommel"] = transform_pt((395.0, 74.0), (302, 77), slam_gr_w, w_sc, w_ang)
        elif state != "armless":
            near_gr_rel = rot_delta(NEAR_SH_BASE, NEAR_GR_BASE, near_ang)
            near_gr_local = (NEAR_GR_BASE[0] + near_gr_rel[0], NEAR_GR_BASE[1] + near_gr_rel[1])
            near_gr_w = (
                near_sh_w[0] + (near_gr_local[0] - NEAR_SH_BASE[0]),
                near_sh_w[1] + (near_gr_local[1] - NEAR_SH_BASE[1]),
            )
            ns_sc, na = arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, near_sh_w, near_gr_w)
            # Default idle left mace leans back-right (+18..22 deg extra CW!) for heavy bronze weight!
            affine_paste(canvas, weapon, (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
            affine_paste(canvas, front_arm, FRONT_SH_SRC, near_sh_w, ns_sc, na)
            meta["near_ball"] = transform_pt((95.0, 98.0), (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
        else:
            stump_w = t_world(STUMP_BASE)
            affine_paste(canvas, stump, (62.0, 56.0), stump_w, 0.49, torso_deg + 8.0)

        # 7. Golden lion pauldron follows torso & lifts on NEAR ARM RAISE!
        if state != "broken":
            paul_w = t_world((PAULDRON_ANCHOR_BASE[0] + pauldron_off[0], PAULDRON_ANCHOR_BASE[1] + pauldron_off[1]))
            affine_paste(canvas, pauldron, PAULDRON_PIVOT_SRC, paul_w, PAULDRON_SC, torso_deg + pauldron_extra)

        # 8. Head + 2-layer helmet + independent swaying red plume/feathers!
        neck_w = t_world(NECK_BASE)
        head_ang = torso_deg + head_extra
        head_src_neck = ((NECK_BASE[0] - HEAD_POS[0]) / HEAD_SCALE, (NECK_BASE[1] - HEAD_POS[1]) / HEAD_SCALE)

        # Map helmet brow pivot rigidly into head-local space rotated around neck_w
        hel_dst_offset = (HELMET_PIVOT_DST[0] - NECK_BASE[0], HELMET_PIVOT_DST[1] - NECK_BASE[1])
        c, s = math.cos(math.radians(head_ang)), math.sin(math.radians(head_ang))
        hel_pivot_w = (neck_w[0] + c * hel_dst_offset[0] - s * hel_dst_offset[1], neck_w[1] + s * hel_dst_offset[0] + c * hel_dst_offset[1])
        hel_ang_w = HELMET_ANGLE + head_ang

        if state != "broken":
            affine_paste(canvas, helmet_back, HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
        affine_paste(canvas, head_armored if state != "broken" else head_bare, head_src_neck, neck_w, HEAD_SCALE, head_ang)
        if state != "broken":
            affine_paste(canvas, helmet_dome, HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
            plume_w = transform_pt(PLUME_COLLAR_SRC, HELMET_PIVOT_SRC, hel_pivot_w, HELMET_SCALE, hel_ang_w)
            affine_paste(canvas, helmet_plume, PLUME_COLLAR_SRC, plume_w, HELMET_SCALE, hel_ang_w + plume_deg)

        return canvas, meta

    # 6 Dynamic Keyframe Recipes (zero rigid puppet reuse!)
    POSES = [
        (
            "REST",
            dict(state="armored", pelvis=(0, 0), torso_deg=-2, head_extra=2, pauldron_extra=0, cape_deg=-6, plume_deg=0, far_ang=-4, near_ang=8, near_w_extra=18),
        ),
        (
            "FAR ARM RAISE",
            dict(state="armored", pelvis=(6, 4), torso_deg=10, head_extra=4, pauldron_extra=5, cape_deg=-18, plume_deg=11, far_ang=74, far_w_extra=6, near_ang=16, near_w_extra=20),
        ),
        (
            "FAR ARM STRIKE",
            dict(state="armored", pelvis=(-11, 6), torso_deg=-15, head_extra=-5, pauldron_extra=10, cape_deg=-30, plume_deg=-14, far_ang=-4, far_w_extra=-2, near_ang=22, near_w_extra=22),
        ),
        (
            "NEAR ARM RAISE",
            dict(state="armored", pelvis=(6, 5), torso_deg=11, head_extra=4, pauldron_extra=-17, pauldron_off=(-2, -9), cape_deg=-20, plume_deg=13, far_ang=-14, near_ang=-58, near_w_extra=-8),
        ),
        (
            "NEAR ARM STRIKE",
            dict(state="armored", pelvis=(-12, 6), torso_deg=-16, head_extra=-4, pauldron_extra=8, cape_deg=-32, plume_deg=-16, far_ang=-108, far_w_extra=6, near_slam=True),
        ),
        (
            "ARM LOSS",
            dict(state="armless", pelvis=(-4, 4), torso_deg=-9, head_extra=-5, pauldron_extra=7, cape_deg=5, plume_deg=7, far_ang=-12, far_w_extra=-4),
        ),
    ]

    font = load_font(22)
    font_sm = load_font(18)

    # 1. Static 3-state assembly (520x520)
    for st, kw in [
        ("armored", dict(state="armored", torso_deg=-2, head_extra=2, cape_deg=-6, far_ang=-4, near_ang=8, near_w_extra=18)),
        ("broken", dict(state="broken", torso_deg=-2, head_extra=2, cape_deg=-6, far_ang=-4, near_ang=8, near_w_extra=18)),
        ("armless", dict(state="armless", pelvis=(-4, 4), torso_deg=-9, head_extra=-5, pauldron_extra=7, cape_deg=5, plume_deg=7, far_ang=-12)),
    ]:
        im, _ = render_dynamic_pose((520, 520), (0, 0), **kw)
        im.save(ROOT / f"{st}.png")

    sheet = Image.new("RGB", (1560, 560), GRASS_RGB)
    d = ImageDraw.Draw(sheet)
    for j, (st, title) in enumerate([("armored", "FULL ARMOR / DUAL MACE"), ("broken", "ARMOR BROKEN / DUAL MACE"), ("armless", "ARM LOSS / WOUNDED STANCE")]):
        p = Image.open(ROOT / f"{st}.png").convert("RGBA")
        sheet.paste(p, (j * 520, 25), p)
        d.text((j * 520 + 16, 10), title, font=font, fill="#fff3c4")
    draw_ground_line(sheet, round(25 + GROUND_Y), "GROUND LINE")
    sheet.save(ROOT / "red_eye_tyrant_v27_assembly.png")

    # 2. 6-pose dynamic joint test (740x592, exact 5:4 ratio matching 500x400 thumb!)
    W, H = 740, 592
    shift = (115.0, 52.0)
    board = Image.new("RGB", (1500, 840), GRASS_RGB)
    bd = ImageDraw.Draw(board)
    pose_metas: dict[str, dict[str, tuple[float, float]]] = {}
    for i, (title, kw) in enumerate(POSES):
        img, meta = render_dynamic_pose((W, H), shift, **kw)
        box = img.getbbox()
        print(f"  bbox {title:16s}: {box}")
        img.save(ROOT / f"joint_test_{i:02}.png")
        pose_metas[title] = meta
        thumb = img.resize((500, 400), Image.Resampling.LANCZOS)
        x = (i % 3) * 500
        y = (i // 3) * 420
        board.paste(thumb, (x, y + 18), thumb)
        bd.text((x + 12, y + 4), title, font=font, fill="#fff3c4")

    ground_thumb_y = round((GROUND_Y + shift[1]) * (400.0 / H) + 18.0)
    draw_ground_line(board, ground_thumb_y, "GROUND LINE")
    draw_ground_line(board, 420 + ground_thumb_y, "GROUND LINE")
    board.save(ROOT / "red_eye_tyrant_v27_joint_test.png")

    # 3. Before/After Comparison (V2.6 stiff puppet vs V2.7 dynamic full-body!)
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    ba = Image.new("RGB", (1500, 840), GRASS_RGB)
    bad = ImageDraw.Draw(ba)
    for col, (idx, label) in enumerate([(2, "FAR ARM STRIKE"), (4, "NEAR ARM STRIKE"), (5, "ARM LOSS")]):
        p26 = on_grass(Image.open(V26 / f"joint_test_{idx:02}.png").convert("RGBA")).resize((500, 400), Image.Resampling.LANCZOS)
        p27 = on_grass(Image.open(ROOT / f"joint_test_{idx:02}.png").convert("RGBA")).resize((500, 400), Image.Resampling.LANCZOS)
        ba.paste(p26, (col * 500, 18))
        ba.paste(p27, (col * 500, 438))
        bad.text((col * 500 + 12, 4), f"V2.6 {label}", font=font_sm, fill="#fff3c4")
        bad.text((col * 500 + 12, 424), f"V2.7 {label}", font=font_sm, fill="#fff3c4")
    gy_v26 = round((GROUND_Y + 30.0) * (400.0 / 560.0) + 18.0)
    draw_ground_line(ba, gy_v26, "GROUND LINE")
    draw_ground_line(ba, 420 + ground_thumb_y, "GROUND LINE")
    bad = ImageDraw.Draw(ba)
    bad.line([(0, 420), (1500, 420)], fill="#fff3c4", width=2)
    ba.save(ROOT / "red_eye_tyrant_v27_before_after.png")

    # 4. 2x2 Close-up QA Sheet
    qa = Image.new("RGB", (1280, 1040), GRASS_RGB)
    t_fs = on_grass(Image.open(ROOT / "joint_test_02.png").convert("RGBA"))
    t_nr = on_grass(Image.open(ROOT / "joint_test_03.png").convert("RGBA"))
    t_ns = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))
    t_al = on_grass(Image.open(ROOT / "joint_test_05.png").convert("RGBA"))
    qa.paste(t_ns.crop((95, 295, 535, 565)).resize((600, 368), Image.Resampling.LANCZOS), (20, 74))
    qa.paste(t_fs.crop((115, 210, 565, 565)).resize((600, 473), Image.Resampling.LANCZOS), (660, 34))
    qa.paste(t_nr.crop((160, 80, 660, 560)).resize((600, 470), Image.Resampling.LANCZOS), (20, 540))
    qa.paste(t_al.crop((290, 220, 560, 470)).resize((600, 470), Image.Resampling.NEAREST), (660, 540))
    qd = ImageDraw.Draw(qa)
    qd.text((20, 10), "1. NEAR ARM STRIKE - SLAM + LEFT FIST + COUNTERWEIGHT", font=font_sm, fill="#fff3c4")
    qd.text((660, 10), "2. FAR ARM STRIKE - FORWARD LUNGE + GROUND IMPACT", font=font_sm, fill="#fff3c4")
    qd.text((20, 512), "3. NEAR ARM RAISE - LEAN BACK + LIFTED PAULDRON", font=font_sm, fill="#fff3c4")
    qd.text((660, 512), "4. ARM LOSS - HUNCHED + WEATHERED STUMP (3x)", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1040)], fill="#fff3c4", width=2)
    qd.line([(0, 504), (1280, 504)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v27_closeup_qa.png")

    # 5. Automated QA checks
    print("=== V2.7 DYNAMIC POSE METRICS (GROUND_CANVAS_Y = 540.0, mace radius ~52 px) ===")
    for title in ("FAR ARM STRIKE", "NEAR ARM STRIKE"):
        m = pose_metas[title]
        nb = m.get("near_ball")
        fb = m.get("far_ball")
        print(f"  {title:16s}: far_ball={tuple(round(v,1) for v in fb) if fb else None}, near_ball={tuple(round(v,1) for v in nb) if nb else None}")
        if nb and fb:
            print(f"    ball_separation={math.hypot(nb[0]-fb[0], nb[1]-fb[1]):.1f} px")
    # Strict non-overlapping boot check on the 6-pose board (shift=(115,52), W=740, H=592 -> 500x400)
    jpx = board.load()
    def is_boot_rgb(rgb: tuple[int, int, int]) -> bool:
        r, g, b = rgb
        return g < 118 and abs(r - 111) + abs(g - 155) + abs(b - 75) > 55
    sx_map = 500.0 / W
    l0, l1 = round((rear_leg_info["isolated_x_min"] + 115 + 6) * sx_map), round((rear_leg_info["isolated_x_max"] + 115 - 24) * sx_map)
    r0, r1 = round((front_leg_info["isolated_x_min"] + 115 + 14) * sx_map), round((front_leg_info["isolated_x_max"] + 115 - 12) * sx_map)
    print(f"=== FINAL BOARD 12-BOOT CHECK (left x=[{l0}..{l1}], right x=[{r0}..{r1}]) ===")
    for i, (title, _) in enumerate(POSES):
        ox = (i % 3) * 500
        oy = (i // 3) * 420
        yl = ground_thumb_y if i < 3 else 420 + ground_thumb_y
        ly = max((y for y in range(oy + 340, yl + 8) for x in range(ox + l0, ox + l1) if is_boot_rgb(jpx[x, y])), default=0)
        ry = max((y for y in range(oy + 340, yl + 8) for x in range(ox + r0, ox + r1) if is_boot_rgb(jpx[x, y])), default=0)
        print(f"  {title:16s}: GROUND_Y={yl}, left={ly} (dy={ly-yl:+d}), right={ry} (dy={ry-yl:+d})")

    (ROOT / "README.md").write_text(
        "# 红眼暴君 V2.7 动态全身层级骨骼审核版\n\n"
        "基于 V2.6 基础装配全面重构为全身联动重型打击感 6 姿态（保留 v2..v26 原目录不变）：\n\n"
        "1. **全身层级联动**：骨盆→躯干→头/头盔/羽翎/肩甲/披风/双臂耦合运动，双脚靴底通过曲膝剪切锁死 `GROUND LINE`。\n"
        "2. **重构 `NEAR ARM STRIKE`**：左手重锤斜向左前砸地，远景右臂向后下回撤配重，彻底拉开双锤剪影。\n"
        "3. **强化重量感与次级跟随**：闲置左锤后倾 `18°~22°`，双锤高举蓄力与触地砸击幅度拉满；拆出独立 `helmet_plume.png` 与动态披风。\n"
        "4. **重制 `ARM LOSS`**：负伤微驼背前倾，做旧暖灰黄断骨 + 骨根深影 + 暗红碎布袖口。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
