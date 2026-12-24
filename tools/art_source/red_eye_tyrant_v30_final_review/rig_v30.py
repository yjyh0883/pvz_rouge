"""Red-Eye Tyrant V3.0 FINAL — Locked 6-Pose Sheet & Dual-Mace Alternating Slam Preview.

Locks all approved V2.8/V2.9/V3.0 decisions:
- 5 poses (REST, FAR ARM RAISE, FAR ARM STRIKE, NEAR ARM RAISE, ARM LOSS) are STRICTLY
  LOCKED and verified pixel-for-pixel identical to V2.8/V2.9 via ImageChops.difference.
- NEAR ARM STRIKE uses the repaired dorsal left fist (front_arm_strike_dorsal.png) with
  twin-rivet flat copper bracer, rigid local_grip_socket=(395.0, 740.0), forehand grip:
    arm_ccw_deg = 20.0, hammer_ang_deg = -12.0, shaft_x = 355.0, w_sc = 0.53
  Verified: dy = 0px (kissing GROUND LINE y=540), true_boot_gap = +63px, crisp shaft AO.
- Generates:
  1. joint_test_00..05.png
  2. rig_config.json (locked parameters & QA metrics)
  3. red_eye_tyrant_v30_joint_test.png (6-pose sheet)
  4. red_eye_tyrant_v30_closeup_qa.png (2x2 QA with cyan anchor & red dashed axis)
  5. red_eye_tyrant_v30_dual_slam.gif (smooth alternating left/right mace slam cycle)
  6. README.md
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
V28 = ROOT.parent / "red_eye_tyrant_v28_review"
V29 = ROOT.parent / "red_eye_tyrant_v29_review"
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

# === LOCKED V3.0 FINAL NEAR ARM STRIKE PARAMETERS ===
SLAM_SH_SRC = (1170.0, 195.0)
SLAM_BASELINE_GR_SRC = (410.0, 885.0)
SLAM_LOCAL_GRIP_SOCKET = (395.0, 740.0)
SLAM_ARM_CCW_DEG = 20.0
SLAM_HAMMER_ANG_DEG = -12.0
SLAM_SHAFT_X = 355.0
SLAM_W_SC = 0.53


def shaft_y(x: float) -> float:
    return 85.0 + (x - 235.0) * ((66.0 - 85.0) / (395.0 - 235.0))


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


def build_weapon_with_ao(arm_layer: Image.Image, weapon_layer: Image.Image) -> Image.Image:
    """Add crisp dark ambient-occlusion contact shadow on the shaft where it enters/exits the fist."""
    arm_alpha = arm_layer.split()[3]
    ao_mask = arm_alpha.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(3.5))
    w_alpha = weapon_layer.split()[3]
    ao_final = Image.new("L", weapon_layer.size, 0)
    ap = ao_mask.load()
    wp = w_alpha.load()
    op = ao_final.load()
    for y in range(weapon_layer.height):
        for x in range(weapon_layer.width):
            if wp[x, y] > 10 and ap[x, y] > 15:
                op[x, y] = min(165, round(ap[x, y] * 0.60 * (wp[x, y] / 255.0)))
    sh = Image.new("RGBA", weapon_layer.size, (14, 12, 8, 255))
    sh.putalpha(ao_final)
    out = weapon_layer.copy()
    out.alpha_composite(sh)
    return out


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


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def ease_in_out(t: float) -> float:
    return t * t * (3.0 - 2.0 * t)


def ease_in_cubic(t: float) -> float:
    return t * t * t


def main() -> None:
    for name in (
        "helmet_back", "helmet_dome_front", "helmet_plume", "head_armored_v26",
        "front_arm_stump_v27", "rear_arm_grip", "front_arm_grip",
        "rear_leg_grounded", "front_leg_grounded", "front_arm_strike_dorsal",
    ):
        shutil.copy2(V29 / "parts" / f"{name}.png", PARTS / f"{name}.png")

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
    strike_dorsal = Image.open(PARTS / "front_arm_strike_dorsal.png").convert("RGBA")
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
        slam_arm_ccw: float = SLAM_ARM_CCW_DEG,
        slam_hammer_ang: float = SLAM_HAMMER_ANG_DEG,
        slam_shaft_x: float = SLAM_SHAFT_X,
        slam_w_sc: float = SLAM_W_SC,
    ) -> tuple[Image.Image, dict[str, object]]:
        canvas = Image.new("RGBA", size, (0, 0, 0, 0))
        sx, sy = shift
        pdx, pdy = pelvis
        spine = (SPINE_BASE[0] + pdx, SPINE_BASE[1] + pdy)
        meta: dict[str, object] = {}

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
            # Rigidly lock near hammer to dorsal left fist's local_grip_socket=(395.0, 740.0)
            base_ss, base_sa = arm_scale_angle(SLAM_SH_SRC, SLAM_BASELINE_GR_SRC, near_sh_w, (194.0 + sx, 386.0 + sy))
            sa = base_sa - slam_arm_ccw
            grip_w = transform_pt(SLAM_LOCAL_GRIP_SOCKET, SLAM_SH_SRC, near_sh_w, base_ss, sa)
            shaft_pt = (slam_shaft_x, shaft_y(slam_shaft_x))

            arm_layer = Image.new("RGBA", size, (0, 0, 0, 0))
            affine_paste(arm_layer, strike_dorsal, SLAM_SH_SRC, near_sh_w, base_ss, sa)

            w_layer = Image.new("RGBA", size, (0, 0, 0, 0))
            affine_paste(w_layer, weapon, shaft_pt, grip_w, slam_w_sc, slam_hammer_ang)
            w_ao = build_weapon_with_ao(arm_layer, w_layer)

            canvas.alpha_composite(w_ao)
            canvas.alpha_composite(arm_layer)

            wb = w_layer.getbbox()
            ball_c = transform_pt((95.0, 98.0), shaft_pt, grip_w, slam_w_sc, slam_hammer_ang)
            pommel = transform_pt((395.0, 66.0), shaft_pt, grip_w, slam_w_sc, slam_hammer_ang)
            collar = transform_pt((215.0, 88.0), shaft_pt, grip_w, slam_w_sc, slam_hammer_ang)
            wpx = w_layer.load()
            bxs = [x for y in range(445, wb[3]) for x in range(wb[0], min(size[0], int(collar[0]))) if wpx[x, y][3] > 20]
            ball_right_x = max(bxs) if bxs else wb[0]

            meta["near_hand"] = grip_w
            meta["near_ball"] = ball_c
            meta["pommel"] = pommel
            meta["collar"] = collar
            meta["weapon_bottom_y"] = wb[3] - 1
            meta["ball_right_x"] = ball_right_x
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

    POSES = [
        ("REST", dict(state="armored", pelvis=(0, 0), torso_deg=-2, head_extra=2, pauldron_extra=0, cape_deg=-6, plume_deg=0, far_ang=-4, near_ang=8, near_w_extra=18)),
        ("FAR ARM RAISE", dict(state="armored", pelvis=(6, 4), torso_deg=10, head_extra=4, pauldron_extra=5, cape_deg=-18, plume_deg=11, far_ang=74, far_w_extra=6, near_ang=16, near_w_extra=20)),
        ("FAR ARM STRIKE", dict(state="armored", pelvis=(-11, 6), torso_deg=-15, head_extra=-5, pauldron_extra=10, cape_deg=-30, plume_deg=-14, far_ang=-4, far_w_extra=-2, near_ang=22, near_w_extra=22)),
        ("NEAR ARM RAISE", dict(state="armored", pelvis=(6, 5), torso_deg=11, head_extra=4, pauldron_extra=-17, pauldron_off=(-2, -9), cape_deg=-20, plume_deg=13, far_ang=-14, near_ang=-58, near_w_extra=-8)),
        ("NEAR ARM STRIKE", dict(state="armored", pelvis=(-12, 6), torso_deg=-16, head_extra=-4, pauldron_extra=8, cape_deg=-32, plume_deg=-16, far_ang=84, far_w_extra=6, near_slam=True)),
        ("ARM LOSS", dict(state="armless", pelvis=(-4, 4), torso_deg=-9, head_extra=-5, pauldron_extra=7, cape_deg=5, plume_deg=7, far_ang=-12, far_w_extra=-4)),
    ]

    font = load_font(22)
    font_sm = load_font(16)
    W, H = 740, 592
    shift = (115.0, 52.0)

    # Measure exact leftmost boot pixel x for honest gap reporting
    leg_probe = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    render_flexed_grounded_leg(leg_probe, front_leg, front_leg_base, front_leg_info["scale"], shift, -12.0, 6.0, 0.54)
    render_flexed_grounded_leg(leg_probe, rear_leg, rear_leg_base, rear_leg_info["scale"], shift, -12.0 * 0.85, 6.0, 0.54)
    front_boot_left_x = leg_probe.getbbox()[0]

    board = Image.new("RGB", (1500, 840), GRASS_RGB)
    bd = ImageDraw.Draw(board)
    ns_meta: dict[str, object] = {}

    for i, (title, kw) in enumerate(POSES):
        img, meta = render_dynamic_pose((W, H), shift, **kw)
        box = img.getbbox()
        print(f"  bbox {title:16s}: {box}")
        img.save(ROOT / f"joint_test_{i:02}.png")
        if i != 4:
            v28_img = Image.open(V28 / f"joint_test_{i:02}.png").convert("RGBA")
            diff = ImageChops.difference(img, v28_img).getbbox()
            print(f"    LOCK CHECK vs V2.8: {'PIXEL-IDENTICAL!' if diff is None else f'DIFF={diff}'}")
            assert diff is None, f"{title} drifted from V2.8: {diff}"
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
    board.save(ROOT / "red_eye_tyrant_v30_joint_test.png")

    # QA Assertions for NEAR ARM STRIKE
    ground_canvas_y = round(GROUND_Y + shift[1])  # 540
    ball_dy = int(ns_meta["weapon_bottom_y"]) - ground_canvas_y
    true_boot_gap = front_boot_left_x - int(ns_meta["ball_right_x"])
    nh, fh = ns_meta["near_hand"], ns_meta["far_hand"]
    nb, fb = ns_meta["near_ball"], ns_meta["far_ball"]
    hand_sep = math.hypot(nh[0] - fh[0], nh[1] - fh[1])
    ball_sep = math.hypot(nb[0] - fb[0], nb[1] - fb[1])
    print("=== V3.0 FINAL SELF-CHECK (NEAR ARM STRIKE) ===")
    print(f"  params: arm_ccw=-{SLAM_ARM_CCW_DEG}°, hammer_ang={SLAM_HAMMER_ANG_DEG}°, shaft_x={SLAM_SHAFT_X}, w_sc={SLAM_W_SC}, local_grip={SLAM_LOCAL_GRIP_SOCKET}")
    print(f"  weapon_bottom_y={ns_meta['weapon_bottom_y']} (GROUND={ground_canvas_y}, dy={ball_dy:+d}px)")
    print(f"  ball_right_x={ns_meta['ball_right_x']}, front_boot_left_x={front_boot_left_x}, true_boot_gap={true_boot_gap:+d}px")
    print(f"  hand_sep={hand_sep:.1f}px, ball_sep={ball_sep:.1f}px")
    assert -4 <= ball_dy <= 2, f"ball_dy out of range: {ball_dy}"
    assert true_boot_gap >= 0, f"ball overlaps boot: {true_boot_gap}"

    # 2x2 Close-up QA sheet
    def on_grass(im: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", im.size, (*GRASS_RGB, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB")

    ns30_full = on_grass(Image.open(ROOT / "joint_test_04.png").convert("RGBA"))
    ns28_full = on_grass(Image.open(V28 / "joint_test_04.png").convert("RGBA"))
    sc_grass = on_grass(Image.open(PARTS / "front_arm_strike_dorsal.png").convert("RGBA"))

    # Anchor zoom panel with bright cyan dot + red dashed shaft axis
    crop_box = (115, 340, 465, 560)  # 350x220
    az = ns30_full.crop(crop_box).resize((600, 380), Image.Resampling.NEAREST).convert("RGBA")
    ov = Image.new("RGBA", az.size, (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    sx_z, sy_z = 600.0 / 350.0, 380.0 / 220.0
    def tz(pt: tuple[float, float]) -> tuple[float, float]:
        return ((pt[0] - crop_box[0]) * sx_z, (pt[1] - crop_box[1]) * sy_z)
    p0, p1 = tz(nb), tz(ns_meta["pommel"])
    dx, dy_v = p1[0] - p0[0], p1[1] - p0[1]
    ln = math.hypot(dx, dy_v)
    ux, uy = dx / ln, dy_v / ln
    t = 0.0
    while t < ln + 60.0:
        t2 = min(ln + 60.0, t + 12.0)
        od.line([(p0[0] + ux * t, p0[1] + uy * t), (p0[0] + ux * t2, p0[1] + uy * t2)], fill=(255, 40, 40, 235), width=3)
        t += 20.0
    gy_az = (ground_canvas_y - crop_box[1]) * sy_z
    od.line([(0, gy_az), (600, gy_az)], fill=(255, 240, 130, 215), width=3)
    gx, gy_p = tz(nh)
    od.ellipse([gx - 9, gy_p - 9, gx + 9, gy_p + 9], fill=(0, 255, 255, 235), outline=(0, 35, 45, 255), width=2)
    od.ellipse([gx - 3, gy_p - 3, gx + 3, gy_p + 3], fill=(255, 255, 255, 255))
    anchor_panel = Image.alpha_composite(az, ov).convert("RGB")

    qa = Image.new("RGB", (1280, 1000), GRASS_RGB)
    qa.paste(ns30_full.resize((600, 460), Image.Resampling.LANCZOS), (20, 30))
    qa.paste(anchor_panel, (660, 56))
    qa.paste(ns28_full.crop((145, 310, 465, 555)).resize((600, 450), Image.Resampling.NEAREST), (20, 530))
    qa.paste(sc_grass.crop((140, 500, 860, 1060)).resize((600, 450), Image.Resampling.LANCZOS), (660, 530))
    gy_p1 = 30 + round(ground_canvas_y * (460.0 / H))
    ov1 = Image.new("RGBA", qa.size, (0, 0, 0, 0))
    ImageDraw.Draw(ov1).line([(20, gy_p1), (620, gy_p1)], fill=(255, 240, 130, 200), width=2)
    qa = Image.alpha_composite(qa.convert("RGBA"), ov1).convert("RGB")
    qd = ImageDraw.Draw(qa)
    qd.text((20, 8), f"1. V3.0 FINAL NEAR ARM STRIKE (sc={SLAM_W_SC}, dy={ball_dy:+d}px, gap={true_boot_gap:+d}px)", font=font_sm, fill="#fff3c4")
    qd.text((660, 8), f"2. V3.0 ANCHOR CHECK: CYAN=local_grip_socket {SLAM_LOCAL_GRIP_SOCKET}", font=font_sm, fill="#fff3c4")
    qd.text((660, 28), f"   RED DASH=shaft axis | arm=-{SLAM_ARM_CCW_DEG:.0f}° hammer={SLAM_HAMMER_ANG_DEG:.0f}° shaft={SLAM_SHAFT_X:.0f}", font=font_sm, fill="#d9ffbf")
    qd.text((20, 506), "3. V2.8 BEFORE (INVERTED HAND + WOOD PATCH)", font=font_sm, fill="#fff3c4")
    qd.text((660, 506), "4. ISOLATED front_arm_strike_dorsal.png", font=font_sm, fill="#fff3c4")
    qd.line([(640, 0), (640, 1000)], fill="#fff3c4", width=2)
    qd.line([(0, 496), (1280, 496)], fill="#fff3c4", width=2)
    qa.save(ROOT / "red_eye_tyrant_v30_closeup_qa.png")

    # Save locked rig_config.json
    config = {
        "version": "V3.0_FINAL",
        "locked_poses_identical_to_v28": ["REST", "FAR ARM RAISE", "FAR ARM STRIKE", "NEAR ARM RAISE", "ARM LOSS"],
        "near_arm_strike": {
            "sprite": "parts/front_arm_strike_dorsal.png",
            "shoulder_src": list(SLAM_SH_SRC),
            "baseline_grip_src": list(SLAM_BASELINE_GR_SRC),
            "local_grip_socket": list(SLAM_LOCAL_GRIP_SOCKET),
            "arm_ccw_deg": SLAM_ARM_CCW_DEG,
            "hammer_ang_deg": SLAM_HAMMER_ANG_DEG,
            "shaft_x": SLAM_SHAFT_X,
            "shaft_y": round(shaft_y(SLAM_SHAFT_X), 3),
            "w_sc": SLAM_W_SC,
            "weapon_z_order": "strictly_behind_arm_with_contact_ao",
            "verified_metrics": {
                "ground_canvas_y": ground_canvas_y,
                "weapon_bottom_y": int(ns_meta["weapon_bottom_y"]),
                "ground_dy_px": ball_dy,
                "ball_right_x": int(ns_meta["ball_right_x"]),
                "front_boot_left_x": front_boot_left_x,
                "true_boot_gap_px": true_boot_gap,
                "hand_sep_px": round(hand_sep, 1),
                "ball_sep_px": round(ball_sep, 1),
            },
        },
    }
    (ROOT / "rig_config.json").write_text(json.dumps(config, indent=2, ensure_ascii=False), encoding="utf-8")

    # === 12-BOOT CHECK ===
    jpx = board.load()
    def is_boot_rgb(rgb: tuple[int, int, int]) -> bool:
        r_c, g_c, b_c = rgb
        return g_c < 118 and abs(r_c - 111) + abs(g_c - 155) + abs(b_c - 75) > 55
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

    # === ALTERNATING LEFT/RIGHT MACE SLAM ANIMATED GIF PREVIEW ===
    # Keyframe dictionaries (matching exact POSES)
    REST_KW = POSES[0][1]
    FAR_RAISE_KW = POSES[1][1]
    FAR_STRIKE_KW = POSES[2][1]
    NEAR_RAISE_KW = POSES[3][1]
    NEAR_STRIKE_KW = POSES[4][1]

    def interp_kw(k0: dict, k1: dict, t: float) -> dict:
        def lv(key: str, default=0.0):
            return lerp(k0.get(key, default), k1.get(key, default), t)
        p0, p1 = k0.get("pelvis", (0, 0)), k1.get("pelvis", (0, 0))
        po0, po1 = k0.get("pauldron_off", (0, 0)), k1.get("pauldron_off", (0, 0))
        return dict(
            state="armored",
            pelvis=(lerp(p0[0], p1[0], t), lerp(p0[1], p1[1], t)),
            torso_deg=lv("torso_deg"),
            head_extra=lv("head_extra"),
            pauldron_extra=lv("pauldron_extra"),
            pauldron_off=(lerp(po0[0], po1[0], t), lerp(po0[1], po1[1], t)),
            cape_deg=lv("cape_deg"),
            plume_deg=lv("plume_deg"),
            far_ang=lv("far_ang"),
            far_w_extra=lv("far_w_extra"),
            near_ang=lv("near_ang"),
            near_w_extra=lv("near_w_extra"),
            near_slam=False,
        )

    # Sequence of (label, kwargs, duration_ms)
    gif_spec: list[tuple[str, dict, int]] = []
    # Hold REST
    gif_spec.append(("REST", REST_KW, 220))
    # REST -> FAR ARM RAISE (4 smooth ease-in-out frames)
    for k in range(1, 5):
        gif_spec.append(("FAR ARM RAISE", interp_kw(REST_KW, FAR_RAISE_KW, ease_in_out(k / 4.0)), 75))
    gif_spec.append(("FAR ARM RAISE", FAR_RAISE_KW, 160))
    # FAR ARM RAISE -> FAR ARM STRIKE (fast accelerating smash!)
    for k in range(1, 4):
        gif_spec.append(("FAR ARM STRIKE", interp_kw(FAR_RAISE_KW, FAR_STRIKE_KW, ease_in_cubic(k / 3.0)), 55))
    gif_spec.append(("FAR ARM STRIKE", FAR_STRIKE_KW, 280))
    # FAR ARM STRIKE -> REST
    for k in range(1, 5):
        gif_spec.append(("RECOVER", interp_kw(FAR_STRIKE_KW, REST_KW, ease_in_out(k / 4.0)), 75))
    gif_spec.append(("REST", REST_KW, 140))
    # REST -> NEAR ARM RAISE
    for k in range(1, 5):
        gif_spec.append(("NEAR ARM RAISE", interp_kw(REST_KW, NEAR_RAISE_KW, ease_in_out(k / 4.0)), 75))
    gif_spec.append(("NEAR ARM RAISE", NEAR_RAISE_KW, 160))
    # NEAR ARM RAISE -> NEAR ARM STRIKE (swap to dorsal left fist slam at impact momentum!)
    mid_near = interp_kw(NEAR_RAISE_KW, dict(
        pelvis=(-8, 4), torso_deg=-10, head_extra=-2, pauldron_extra=4, cape_deg=-24, plume_deg=-10,
        far_ang=56, far_w_extra=4, near_ang=-22, near_w_extra=8,
    ), 1.0)
    gif_spec.append(("NEAR ARM STRIKE", mid_near, 55))
    # Wind-down into locked dorsal left fist slamming down onto GROUND LINE
    slam_in = dict(
        pelvis=(-11, 5), torso_deg=-14, head_extra=-3, pauldron_extra=7, cape_deg=-29, plume_deg=-14,
        far_ang=76, far_w_extra=5, near_slam=True, slam_arm_ccw=10.0, slam_hammer_ang=-30.0,
        slam_shaft_x=SLAM_SHAFT_X, slam_w_sc=SLAM_W_SC,
    )
    gif_spec.append(("NEAR ARM STRIKE", slam_in, 55))
    gif_spec.append(("NEAR ARM STRIKE", NEAR_STRIKE_KW, 320))
    # NEAR ARM STRIKE -> slight follow-through rebound -> REST
    gif_spec.append(("RECOVER", slam_in, 70))
    for k in range(1, 5):
        gif_spec.append(("RECOVER", interp_kw(dict(
            pelvis=(-10, 5), torso_deg=-12, head_extra=-2, pauldron_extra=6, cape_deg=-24, plume_deg=-10,
            far_ang=54, far_w_extra=4, near_ang=0, near_w_extra=12,
        ), REST_KW, ease_in_out(k / 4.0)), 75))

    frames_rgb: list[Image.Image] = []
    durations: list[int] = []
    gif_size = (520, 420)
    gif_font = load_font(18)
    gif_gy = round(ground_canvas_y * (420.0 / H))
    for label, kw, dur in gif_spec:
        raw_im, _ = render_dynamic_pose((W, H), shift, **kw)
        frame = Image.new("RGBA", (W, H), (*GRASS_RGB, 255))
        frame.alpha_composite(raw_im)
        fr = frame.resize(gif_size, Image.Resampling.LANCZOS).convert("RGB")
        draw_ground_line(fr, gif_gy, "GROUND LINE")
        fd = ImageDraw.Draw(fr)
        fd.text((14, 10), f"V3.0 DUAL SLAM  —  {label}", font=gif_font, fill="#fff3c4")
        frames_rgb.append(fr)
        durations.append(dur)

    gif_path = ROOT / "red_eye_tyrant_v30_dual_slam.gif"
    # Quantize consistently using adaptive palette for crisp clean output
    frames_p = [f.convert("P", palette=Image.Palette.ADAPTIVE, colors=128) for f in frames_rgb]
    frames_p[0].save(
        gif_path,
        save_all=True,
        append_images=frames_p[1:],
        duration=durations,
        loop=0,
        optimize=True,
    )
    print(f"Saved {gif_path} ({len(frames_p)} frames, {gif_path.stat().st_size // 1024} KB)")

    (ROOT / "README.md").write_text(
        "# 红眼暴君 V3.0 定稿验收版（Dual-Mace Final Lock）\n\n"
        "- 其余 5 个姿态（`REST`、`FAR ARM RAISE`、`FAR ARM STRIKE`、`NEAR ARM RAISE`、`ARM LOSS`）与 V2.8 **逐像素 100% 一致**。\n"
        f"- `NEAR ARM STRIKE` 使用修正后的手背朝外左手（`parts/front_arm_strike_dorsal.png`）与双铆钉平口皮护腕，锁定刚性虎口锚点 `local_grip_socket={list(SLAM_LOCAL_GRIP_SOCKET)}`。\n"
        f"- 锁定参数：`arm_ccw=-{SLAM_ARM_CCW_DEG}°`, `hammer_ang={SLAM_HAMMER_ANG_DEG}°`, `shaft_x={SLAM_SHAFT_X}`, `w_sc={SLAM_W_SC}`。\n"
        f"- 实测验收：`ground_dy={ball_dy:+d}px`（紧贴 `GROUND LINE`），`true_boot_gap={true_boot_gap:+d}px`（与前靴留有充裕空隙），`hand_sep={hand_sep:.1f}px`，`ball_sep={ball_sep:.1f}px`。\n"
        "- 已输出完整 6 姿态合集图 [red_eye_tyrant_v30_joint_test.png](red_eye_tyrant_v30_joint_test.png)、特写锚点校验图 [red_eye_tyrant_v30_closeup_qa.png](red_eye_tyrant_v30_closeup_qa.png)、配置 [rig_config.json](rig_config.json) 及左右锤交替砸击动态预览 [red_eye_tyrant_v30_dual_slam.gif](red_eye_tyrant_v30_dual_slam.gif)。\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
