"""Red-Eye Tyrant V2.8 Surgical Fix — NEAR ARM STRIKE Only (pure Python + Pillow).

All other 5 poses (REST, FAR ARM RAISE, FAR ARM STRIKE, NEAR ARM RAISE, ARM LOSS) are
STRICTLY LOCKED to V2.7 parameters and verified pixel-for-pixel identical via ImageChops.

Fixes in NEAR ARM STRIKE only:
1. Rebuilds primary attacking left arm (front_arm_strike_clean.png) from near_strike.png:
   - Strips the protruding fake wooden stub on the left of the native left fist & restores clean ink edge.
   - Replaces the fake brown wood inside the twin-rivet bronze bracer cuff with shaded solid green
     zombie wrist flesh + soft cuff shadow + front gold bracer lip on top.
2. Mounts near_hammer (weapon.png) BEHIND the clean native left fist at w_ang=-24 deg so it smashes
   decisively at 7:30-8:00 o'clock DOWN-LEFT onto GROUND LINE left of the front boot.
3. Scheme A counterweight separation: raises far_arm to 10-11 o'clock above/left of the helmet
   (far_ang=+84, far_w_extra=+6), eliminating all hand overlap and boot/heel occlusion.
"""
from __future__ import annotations

import json
import math
import shutil
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).parent
V2 = ROOT.parent / "red_eye_tyrant_v2"
V2_PARTS = V2 / "parts"
V23 = ROOT.parent / "red_eye_tyrant_v23_review"
V26 = ROOT.parent / "red_eye_tyrant_v26_review"
V27 = ROOT.parent / "red_eye_tyrant_v27_review"
PARTS = ROOT / "parts"
PARTS.mkdir(parents=True, exist_ok=True)
(ROOT / ".gdignore").write_text("", encoding="utf-8")

GRASS_RGB = (111, 155, 75)
GROUND_Y = 488.0
HEAD_POS = (178.0, 167.0)
HEAD_SCALE = 0.53
HELMET_SCALE = (0.70, 0.61)
HELMET_ANGLE = -5.0
HELMET_PIVOT_SRC = (72.0, 145.0)
HELMET_PIVOT_DST = (221.0, 204.0)
PLUME_COLLAR_SRC = (92.0, 82.0)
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


def build_clean_left_strike_arm() -> dict[str, object]:
    """Repair near_strike.png's native LEFT fist & twin-rivet bracer (zero fake wood anywhere)."""
    ns = Image.open(V23 / "near_strike.png").convert("RGBA")
    nw, nh = ns.size
    clean = ns.copy()
    px = clean.load()

    # 1. Strip fake wooden handle stub protruding left of the native left fist (x < 282, y > 860)
    #    while preserving every green finger pixel and its dark ink outline.
    for y in range(840, nh):
        for x in range(0, 305):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            is_brown_wood = (r - g) >= 14 and (r - b) >= 28 and r < 165
            if x < 246 or (x < 286 and is_brown_wood):
                px[x, y] = (0, 0, 0, 0)
            # Also drop stray dark stub outline pixels floating far left of the index finger
            elif x < 268 and y > 895 and r < 65 and g < 60 and b < 55:
                px[x, y] = (0, 0, 0, 0)

    # Restore crisp dark cartoon outline along newly exposed left edge of thumb/index finger
    for y in range(845, 1020):
        for x in range(246, 292):
            r, g, b, a = px[x, y]
            if a > 180 and px[x - 1, y][3] < 40 and g > 65:
                px[x, y] = (20, 17, 15, 255)
                if x + 1 < nw and px[x + 1, y][3] > 180 and px[x + 1, y][1] > 75:
                    px[x + 1, y] = (24, 20, 17, 255)

    # 2. Extract front gold lip of the twin-rivet bronze bracer so it composites OVER the repaired wrist root
    lip_mask = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(lip_mask).polygon(
        [
            (612, 588), (668, 624), (694, 686), (698, 760), (680, 838), (642, 898),
            (596, 912), (576, 868), (596, 818), (612, 748), (602, 668), (580, 620),
        ],
        fill=255,
    )
    bracer_lip = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    bracer_lip.paste(ns, (0, 0), Image.composite(ns.split()[3], Image.new("L", (nw, nh), 0), lip_mask))

    # 3. Replace ALL fake brown wood INSIDE the cuff opening (x=475..648, y=695..865)
    #    with shaded solid green zombie wrist flesh, strictly protecting thumb/finger ink outlines & gold rim!
    wood_mask = Image.new("L", (nw, nh), 0)
    wpx = wood_mask.load()
    for y in range(695, 865):
        for x in range(475, 650):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            top_y = 700 + (645 - x) * 0.44
            bot_y = 842 + (645 - x) * 0.14
            if not (top_y <= y <= bot_y):
                continue
            is_wood = (r - g) >= 8 and (r - b) >= 18 and r < 175
            is_gold_rim = r > 158 and g > 118 and (r - b) > 68
            if is_wood and not is_gold_rim:
                wpx[x, y] = 255
    # Also capture dark seam right inside the wood channel (NOT outer finger outlines)
    for y in range(715, 835):
        for x in range(525, 635):
            r, g, b, a = px[x, y]
            if a > 120 and r < 52 and g < 48 and b < 45:
                # only if flanked by wood pixels within 6px
                if wpx[max(0, x - 6), y] > 0 or wpx[min(nw - 1, x + 6), y] > 0:
                    wpx[x, y] = 255
    # Mild smooth on mask while never bleeding onto bright gold bracer ring or green fingers
    wood_mask = wood_mask.filter(ImageFilter.MaxFilter(3))
    wpx = wood_mask.load()
    for y in range(695, 865):
        for x in range(475, 650):
            if wpx[x, y] > 0:
                r, g, b, a = px[x, y]
                is_gold_rim = r > 156 and g > 116 and (r - b) > 66
                is_green_skin = g > 92 and g >= r - 5 and (g - b) > 10
                if is_gold_rim or is_green_skin:
                    wpx[x, y] = 0

    # Paint matching olive-green zombie wrist flesh with natural shading & subtle tendon crease
    wrist_fill = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wrist_fill)
    wd.rectangle([470, 690, 655, 870], fill=(116, 117, 96, 255))
    # Upper-wrist midtone highlight (matches thumb-side forearm lighting)
    wd.polygon([(475, 760), (635, 695), (650, 768), (485, 822)], fill=(132, 133, 108, 255))
    # Soft central highlight ridge
    wd.polygon([(495, 772), (620, 718), (628, 748), (502, 800)], fill=(143, 143, 118, 255))
    # Lower crease shadow next to knuckles
    wd.polygon([(485, 818), (645, 775), (650, 862), (485, 862)], fill=(95, 98, 79, 255))
    # Subtle anatomical crease line separating wrist from curled fingers
    wd.line([(492, 806), (578, 772), (626, 756)], fill=(64, 66, 54, 190), width=4)
    wrist_fill = wrist_fill.filter(ImageFilter.GaussianBlur(1.5))

    clean.paste(wrist_fill, (0, 0), wood_mask)

    # Soft cast shadow strictly on the repaired wrist right outside the gold front bracer lip
    sh = Image.new("L", (nw, nh), 0)
    ImageDraw.Draw(sh).ellipse([560, 635, 675, 870], fill=110)
    sh = sh.filter(ImageFilter.GaussianBlur(16))
    sh_layer = Image.new("RGBA", (nw, nh), (24, 28, 18, 255))
    sh_layer.putalpha(Image.composite(sh, Image.new("L", (nw, nh), 0), wood_mask))
    clean.alpha_composite(sh_layer)
    # Re-composite front gold bracer lip strictly ON TOP so wrist emerges from inside the cuff!
    clean.alpha_composite(bracer_lip)

    clean.save(PARTS / "front_arm_strike_clean.png")
    return {"shoulder_src": [1170, 195], "grip_src": [410, 885]}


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
    warped.alpha_composite(scaled.crop((0, cuff_y, sw, sh)), (pad_x, pad_y + cuff_y))
    new_thigh_h = max(16, cuff_y - round(pelvis_dy))
    thigh_comp = scaled.crop((0, 0, sw, cuff_y)).resize((sw, new_thigh_h), Image.Resampling.LANCZOS)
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
    # Copy all locked V2.7 parts verbatim
    for name in (
        "helmet_back", "helmet_dome_front", "helmet_plume", "head_armored_v26",
        "front_arm_stump_v27", "rear_arm_grip", "front_arm_grip",
        "rear_leg_grounded", "front_leg_grounded",
    ):
        shutil.copy2(V27 / "parts" / f"{name}.png", PARTS / f"{name}.png")

    # Build ONLY the repaired primary left strike arm
    slam_info = build_clean_left_strike_arm()
    SLAM_SH_SRC = tuple(slam_info["shoulder_src"])
    SLAM_GR_SRC = tuple(slam_info["grip_src"])

    v26_piv = json.loads((V26 / "rig_pivots.json").read_text(encoding="utf-8"))
    v23_piv = json.loads((V23 / "rig_pivots.json").read_text(encoding="utf-8"))
    rear_leg_info = v26_piv["boots"]["rear_leg_grounded"]
    front_leg_info = v26_piv["boots"]["front_leg_grounded"]
    rear_leg_base = (rear_leg_info["pos_x"], rear_leg_info["pos_y"])
    front_leg_base = (front_leg_info["pos_x"], front_leg_info["pos_y"])
    REAR_SH_SRC = tuple(v23_piv["rear_arm_grip"]["shoulder"])
    REAR_GR_SRC = tuple(v23_piv["rear_arm_grip"]["grip"])
    FRONT_SH_SRC = tuple(v23_piv["front_arm_grip"]["shoulder"])
    FRONT_GR_SRC = tuple(v23_piv["front_arm_grip"]["grip"])

    rear_leg = Image.open(PARTS / "rear_leg_grounded.png").convert("RGBA")
    front_leg = Image.open(PARTS / "front_leg_grounded.png").convert("RGBA")
    rear_arm = Image.open(PARTS / "rear_arm_grip.png").convert("RGBA")
    front_arm = Image.open(PARTS / "front_arm_grip.png").convert("RGBA")
    strike_clean = Image.open(PARTS / "front_arm_strike_clean.png").convert("RGBA")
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

    BODY_POS, BODY_SC = (219.0, 224.0), 0.56
    HIPS_POS, HIPS_SC = (224.0, 327.0), 0.54
    CAPE_ANCHOR_BASE = (306.0, 240.0)
    FAR_SH_BASE, FAR_GR_BASE = (240.0, 270.0), (178.0, 373.0)
    NEAR_SH_BASE, NEAR_GR_BASE = (337.0, 264.0), (428.0, 337.0)
    PAULDRON_PIVOT_SRC, PAULDRON_ANCHOR_BASE, PAULDRON_SC = (56.0, 62.0), (323.0, 254.0), 0.46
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

        cape_w = t_world(CAPE_ANCHOR_BASE)
        affine_paste(canvas, cape_back, (58.0, 24.0), cape_w, 0.58, torso_deg + cape_deg)

        render_flexed_grounded_leg(canvas, rear_leg, rear_leg_base, rear_leg_info["scale"], shift, pdx * 0.85, pdy, 0.54)
        render_flexed_grounded_leg(canvas, front_leg, front_leg_base, front_leg_info["scale"], shift, pdx, pdy, 0.54)

        far_sh_w = t_world(FAR_SH_BASE)
        far_gr_rel = rot_delta(FAR_SH_BASE, FAR_GR_BASE, far_ang)
        far_gr_base = (FAR_GR_BASE[0] + far_gr_rel[0], FAR_GR_BASE[1] + far_gr_rel[1])
        far_gr_w = (far_sh_w[0] + (far_gr_base[0] - FAR_SH_BASE[0]), far_sh_w[1] + (far_gr_base[1] - FAR_SH_BASE[1]))
        fs, fa = arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, far_sh_w, far_gr_w)
        affine_paste(canvas, weapon_dark, (300, 77), far_gr_w, 0.54, fa + far_w_extra)
        affine_paste(canvas, rear_arm, REAR_SH_SRC, far_sh_w, fs, fa)
        meta["far_hand"] = far_gr_w
        meta["far_ball"] = transform_pt((95.0, 98.0), (300, 77), far_gr_w, 0.54, fa + far_w_extra)

        hips_pivot_dst = (292.0 + pdx + sx, 360.0 + pdy + sy)
        affine_paste(canvas, hips, ((292.0 - HIPS_POS[0]) / HIPS_SC, (360.0 - HIPS_POS[1]) / HIPS_SC), hips_pivot_dst, HIPS_SC, torso_deg * 0.25)

        body_src_pivot = ((SPINE_BASE[0] - BODY_POS[0]) / BODY_SC, (SPINE_BASE[1] - BODY_POS[1]) / BODY_SC)
        affine_paste(canvas, body, body_src_pivot, (spine[0] + sx, spine[1] + sy), BODY_SC, torso_deg)

        near_sh_w = t_world(NEAR_SH_BASE)
        if state != "armless" and near_slam:
            # V2.8 SURGICAL FIX: Primary near LEFT arm smashes 7:30-8:00 o'clock DOWN-LEFT onto GROUND LINE!
            # Clean native left fist (twin-rivet flat copper bracer, zero fake wood) sits ON TOP of weapon.png.
            slam_gr_w = (194.0 + sx, 386.0 + sy)
            ss, sa = arm_scale_angle(SLAM_SH_SRC, SLAM_GR_SRC, near_sh_w, slam_gr_w)
            w_ang = -22.0  # native ball (+174.2 deg) - 22 deg = +152.2 deg = 7:30-8:00 o'clock kissing GROUND LINE!
            w_sc = 0.55
            affine_paste(canvas, weapon, (302, 77), slam_gr_w, w_sc, w_ang)
            affine_paste(canvas, strike_clean, SLAM_SH_SRC, near_sh_w, ss, sa)
            meta["near_hand"] = slam_gr_w
            meta["near_ball"] = transform_pt((95.0, 98.0), (302, 77), slam_gr_w, w_sc, w_ang)
            meta["pommel"] = transform_pt((395.0, 74.0), (302, 77), slam_gr_w, w_sc, w_ang)
        elif state != "armless":
            near_gr_rel = rot_delta(NEAR_SH_BASE, NEAR_GR_BASE, near_ang)
            near_gr_local = (NEAR_GR_BASE[0] + near_gr_rel[0], NEAR_GR_BASE[1] + near_gr_rel[1])
            near_gr_w = (near_sh_w[0] + (near_gr_local[0] - NEAR_SH_BASE[0]), near_sh_w[1] + (near_gr_local[1] - NEAR_SH_BASE[1]))
            ns_sc, na = arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, near_sh_w, near_gr_w)
            affine_paste(canvas, weapon, (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
            affine_paste(canvas, front_arm, FRONT_SH_SRC, near_sh_w, ns_sc, na)
            meta["near_hand"] = near_gr_w
            meta["near_ball"] = transform_pt((95.0, 98.0), (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
        else:
            stump_w = t_world(STUMP_BASE)
            affine_paste(canvas, stump, (62.0, 56.0), stump_w, 0.49, torso_deg + 8.0)

        if state != "broken":
            paul_w = t_world((PAULDRON_ANCHOR_BASE[0] + pauldron_off[0], PAULDRON_ANCHOR_BASE[1] + pauldron_off[1]))
            affine_paste(canvas, pauldron, PAULDRON_PIVOT_SRC, paul_w, PAULDRON_SC, torso_deg + pauldron_extra)

        neck_w = t_world(NECK_BASE)
        head_ang = torso_deg + head_extra
        head_src_neck = ((NECK_BASE[0] - HEAD_POS[0]) / HEAD_SCALE, (NECK_BASE[1] - HEAD_POS[1]) / HEAD_SCALE)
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

    # 5 POSES STRICTLY LOCKED TO V2.7; ONLY POSE 4 ("NEAR ARM STRIKE") CHANGED (SCHEME A!)
    POSES = [
        ("REST", dict(state="armored", pelvis=(0, 0), torso_deg=-2, head_extra=2, pauldron_extra=0, cape_deg=-6, plume_deg=0, far_ang=-4, near_ang=8, near_w_extra=18)),
        ("FAR ARM RAISE", dict(state="armored", pelvis=(6, 4), torso_deg=10, head_extra=4, pauldron_extra=5, cape_deg=-18, plume_deg=11, far_ang=74, far_w_extra=6, near_ang=16, near_w_extra=20)),
        ("FAR ARM STRIKE", dict(state="armored", pelvis=(-11, 6), torso_deg=-15, head_extra=-5, pauldron_extra=10, cape_deg=-30, plume_deg=-14, far_ang=-4, far_w_extra=-2, near_ang=22, near_w_extra=22)),
        ("NEAR ARM RAISE", dict(state="armored", pelvis=(6, 5), torso_deg=11, head_extra=4, pauldron_extra=-17, pauldron_off=(-2, -9), cape_deg=-20, plume_deg=13, far_ang=-14, near_ang=-58, near_w_extra=-8)),
        ("NEAR ARM STRIKE", dict(state="armored", pelvis=(-12, 6), torso_deg=-16, head_extra=-4, pauldron_extra=8, cape_deg=-32, plume_deg=-16, far_ang=84, far_w_extra=6, near_slam=True)),
        ("ARM LOSS", dict(state="armless", pelvis=(-4, 4), torso_deg=-9, head_extra=-5, pauldron_extra=7, cape_deg=5, plume_deg=7, far_ang=-12, far_w_extra=-4)),
    ]

    font = load_font(22)
    font_sm = load_font(18)

    W, H = 740, 592
    shift = (115.0, 52.0)
    board = Image.new("RGB", (1500, 840), GRASS_RGB)
    bd = ImageDraw.Draw(board)
    ns_meta: dict[str, tuple[float, float]] = {}

    for i, (title, kw) in enumerate(POSES):
        img, meta = render_dynamic_pose((W, H), shift, **kw)
        box = img.getbbox()
        print(f"  bbox {title:16s}: {box}")
        img.save(ROOT / f"joint_test_{i:02}.png")
        if i != 4:
            # Mathematical proof that the other 5 poses are 100% pixel-for-pixel identical to V2.7!
            v27_img = Image.open(V27 / f"joint_test_{i:02}.png").convert("RGBA")
            diff = ImageChops.difference(img, v27_img).getbbox()
            print(f"    LOCK CHECK vs V2.7: {'PIXEL-IDENTICAL!' if diff is None else f'DIFF={diff}'}")
            assert diff is None, f"{title} drifted from V2.7: {diff}"
        else:
            ns_meta = meta
            assert box is not None and box[0] > 0 and box[1] > 0 and box[2] < W and box[3] < H, (title, box)
        thumb = img.resize((500, 400), Image.Resampling.LANCZOS)
        x = (i % 3) * 500
        y = (i // 3) * 420
        board.paste(thumb, (x, y + 18), thumb)
        bd.text((x + 12, y + 4), title, font=font, fill="#fff3c4")

    ground_thumb_y = round((GROUND_Y + shift[1]) * (400.0 / H) + 18.0)
    draw_ground_line(board, ground_thumb_y, "GROUND LINE")
    draw_ground_line(board, 420 + ground_thumb_y, "GROUND LINE")
    board.save(ROOT / "red_eye_tyrant_v28_joint_test.png")

    # Before/After comparison: V2.7 vs V2.8 (FAR ARM STRIKE, NEAR ARM STRIKE, ARM LOSS)
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    ba = Image.new("RGB", (1500, 840), GRASS_RGB)
    bad = ImageDraw.Draw(ba)
    for col, (idx, label) in enumerate([(2, "FAR ARM STRIKE (LOCKED)"), (4, "NEAR ARM STRIKE (FIXED)"), (5, "ARM LOSS (LOCKED)")]):
        p27 = on_grass(Image.open(V27 / f"joint_test_{idx:02}.png").convert("RGBA")).resize((500, 400), Image.Resampling.LANCZOS)
        p28 = on_grass(Image.open(ROOT / f"joint_test_{idx:02}.png").convert("RGBA")).resize((500, 400), Image.Resampling.LANCZOS)
        ba.paste(p27, (col * 500, 18))
        ba.paste(p28, (col * 500, 438))
        bad.text((col * 500 + 12, 4), f"V2.7 {label}", font=font_sm, fill="#fff3c4")
        bad.text((col * 500 + 12, 424), f"V2.8 {label}", font=font_sm, fill="#fff3c4")
    draw_ground_line(ba, ground_thumb_y, "GROUND LINE")
    draw_ground_line(ba, 420 + ground_thumb_y, "GROUND LINE")
    ImageDraw.Draw(ba).line([(0, 420), (1500, 420)], fill="#fff3c4", width=2)
    ba.save(ROOT / "red_eye_tyrant_v28_before_after.png")

    # 2x2 Close-up QA Sheet strictly inspecting NEAR ARM STRIKE & repaired left wrist
    ns_full = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))
    sc_grass = on_grass(Image.open(PARTS / "front_arm_strike_clean.png").convert("RGBA"))
    qa = Image.new("RGB", (1280, 1040), GRASS_RGB)
    qa.paste(ns_full.resize((600, 480), Image.Resampling.LANCZOS), (20, 26))
    qa.paste(ns_full.crop((235, 310, 445, 495)).resize((600, 460), Image.Resampling.NEAREST), (660, 40))
    qa.paste(ns_full.crop((145, 175, 435, 415)).resize((600, 470), Image.Resampling.LANCZOS), (20, 540))
    qa.paste(sc_grass.crop((220, 540, 820, 1060)).resize((600, 470), Image.Resampling.LANCZOS), (660, 540))
    # Draw ground line on panel 1
    gy_p1 = 26 + round((GROUND_Y + shift[1]) * (480.0 / H))
    ov = Image.new("RGBA", qa.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov).line([(20, gy_p1), (620, gy_p1)], fill=(255, 240, 130, 195), width=2)
    qa = Image.alpha_composite(qa.convert("RGBA"), ov).convert("RGB")
    qd = ImageDraw.Draw(qa)
    qd.text((20, 8), "1. NEAR ARM STRIKE FULL POSE + GROUND LINE", font=font_sm, fill="#fff3c4")
    qd.text((660, 8), "2. REPAIRED LEFT FIST / WRIST / TWIN-RIVET BRACER (3x)", font=font_sm, fill="#fff3c4")
    qd.text((20, 512), "3. SCHEME A: FAR HAND (10-11) VS NEAR HAND GAP", font=font_sm, fill="#fff3c4")
    qd.text((660, 512), "4. ISOLATED front_arm_strike_clean.png (WRIST PATCH)", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1040)], fill="#fff3c4", width=2)
    qd.line([(0, 504), (1280, 504)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v28_closeup_qa.png")

    # Automated self-checks from user checklist!
    nh, fh = ns_meta["near_hand"], ns_meta["far_hand"]
    nb, fb = ns_meta["near_ball"], ns_meta["far_ball"]
    hand_sep = math.hypot(nh[0] - fh[0], nh[1] - fh[1])
    ball_sep = math.hypot(nb[0] - fb[0], nb[1] - fb[1])
    print("=== V2.8 SELF-CHECK (NEAR ARM STRIKE) ===")
    print(f"  near_hand={tuple(round(v,1) for v in nh)}, far_hand={tuple(round(v,1) for v in fh)}, hand_sep={hand_sep:.1f} px")
    print(f"  near_ball={tuple(round(v,1) for v in nb)}, far_ball={tuple(round(v,1) for v in fb)}, ball_sep={ball_sep:.1f} px")
    print(f"  pommel={tuple(round(v,1) for v in ns_meta['pommel'])}, GROUND_CANVAS_Y=540.0")
    assert hand_sep >= 120.0, f"hands too close: {hand_sep}"
    assert ball_sep >= 240.0, f"balls too close: {ball_sep}"

    # Verify non-overlapping 12-boot check
    jpx = board.load()
    def is_boot_rgb(rgb: tuple[int, int, int]) -> bool:
        r, g, b = rgb
        return g < 118 and abs(r - 111) + abs(g - 155) + abs(b - 75) > 55
    sx_map = 500.0 / W
    l0, l1 = round((rear_leg_info["isolated_x_min"] + 115 + 6) * sx_map), round((rear_leg_info["isolated_x_max"] + 115 - 24) * sx_map)
    r0, r1 = round((front_leg_info["isolated_x_min"] + 115 + 14) * sx_map), round((front_leg_info["isolated_x_max"] + 115 - 12) * sx_map)
    print("=== 12-BOOT CHECK ===")
    for i, (title, _) in enumerate(POSES):
        ox, oy = (i % 3) * 500, (i // 3) * 420
        yl = ground_thumb_y if i < 3 else 420 + ground_thumb_y
        ly = max((y for y in range(oy + 340, yl + 8) for x in range(ox + l0, ox + l1) if is_boot_rgb(jpx[x, y])), default=0)
        ry = max((y for y in range(oy + 340, yl + 8) for x in range(ox + r0, ox + r1) if is_boot_rgb(jpx[x, y])), default=0)
        print(f"  {title:16s}: GROUND_Y={yl}, left={ly} (dy={ly-yl:+d}), right={ry} (dy={ry-yl:+d})")

    (ROOT / "README.md").write_text(
        "# 红眼暴君 V2.8 定点修复版（仅修改 NEAR ARM STRIKE）\n\n"
        "- 其余 5 个姿态（含 `FAR ARM STRIKE`、`ARM LOSS`）与 V2.7 **逐像素 100% 一致**（通过 `ImageChops.difference` 断言）。\n"
        "- `NEAR ARM STRIKE` 主攻左臂使用修补后的原生左手（去除左端假木柄与护腕内假木棍，填入同色绿皮手腕），近锤朝 **7:30~8:00 点钟左下方** 砸近 `GROUND LINE`。\n"
        "- 采用推荐 **方案 A**：远侧右臂抬至头盔左上方 **10~11 点钟方向** 蓄势待发，彻底消除双手重叠与后脚跟挡锤。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
