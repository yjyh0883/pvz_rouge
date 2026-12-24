"""Bake Red-Eye Tyrant V3.0 FINAL into Android-safe (<=4096px) Godot spritesheets.

Outputs directly into:
  - assets/zombies/red_eye_tyrant/{sheet,attack_sheet,slam_sheet,break_sheet,death_sheet}.png
  - assets/zombies/red_eye_tyrant/sheet.json
  - assets/zombies/parts/red_eye_tyrant_{arm,head,helmet_broken,shoulder_broken}.png
  - assets/ui/bosses/a3_red_eye_tyrant.png (256x256 portrait)

All sheets share foot_center_offset_px = 103 (identical to baiguling_lord) so transitions
have 0.00px vertical foot jump. Every sheet uses columns=8 (max width 8*460 = 3680 <= 4096).
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
PROJECT = HERE.parent.parent.parent
OUT_DIR = PROJECT / "assets" / "zombies" / "red_eye_tyrant"
PARTS_OUT = PROJECT / "assets" / "zombies" / "parts"
PORTRAIT_OUT = PROJECT / "assets" / "ui" / "bosses" / "a3_red_eye_tyrant.png"

OUT_DIR.mkdir(parents=True, exist_ok=True)
PARTS_OUT.mkdir(parents=True, exist_ok=True)
PORTRAIT_OUT.parent.mkdir(parents=True, exist_ok=True)

sys.path.insert(0, str(HERE))
import rig_v30 as rv

# Exact shared geometry matching baiguling_lord
Z_SCALE = 0.78
SHEET_POS = (-23.0, -45.34)
FOOT_OFFSET = 103  # center-to-sole vertical offset in every baked cell

# Source rig canvas (matches rig_v30.py)
RIG_W, RIG_H = 740, 592
RIG_SHIFT = (115.0, 52.0)
RIG_GROUND_Y = 540.0  # rv.GROUND_Y + RIG_SHIFT[1]
RIG_SCALE = 0.50      # maps 740x592 rig (~370px tall) nicely into ~210px tall inside 250px cell!
RIG_PIVOT_X = 407.0   # horizontal center between both boots in rig coords


def _load_parts() -> dict[str, Image.Image]:
    p = HERE / "parts"
    return {
        "rear_leg": Image.open(p / "rear_leg_grounded.png").convert("RGBA"),
        "front_leg": Image.open(p / "front_leg_grounded.png").convert("RGBA"),
        "rear_arm": Image.open(p / "rear_arm_grip.png").convert("RGBA"),
        "front_arm": Image.open(p / "front_arm_grip.png").convert("RGBA"),
        "strike_dorsal": Image.open(p / "front_arm_strike_dorsal.png").convert("RGBA"),
        "helmet_back": Image.open(p / "helmet_back.png").convert("RGBA"),
        "helmet_dome": Image.open(p / "helmet_dome_front.png").convert("RGBA"),
        "helmet_plume": Image.open(p / "helmet_plume.png").convert("RGBA"),
        "head_armored": Image.open(p / "head_armored_v26.png").convert("RGBA"),
        "head_bare": rv.existing_v2("head"),
        "weapon": rv.existing_v2("weapon"),
        "weapon_dark": rv.existing_v2("weapon_dark"),
        "cape_back": rv.existing_v2("cape_back"),
        "hips": rv.existing_v2("hips_lower"),
        "body": rv.existing_v2("body_upper"),
        "pauldron": rv.existing_v2("shoulder_armor"),
        "stump": Image.open(p / "front_arm_stump_v27.png").convert("RGBA"),
    }


def _render_leg_walk(
    canvas: Image.Image,
    leg_im: Image.Image,
    base_pos: tuple[float, float],
    scale: float,
    shift: tuple[float, float],
    pelvis_dx: float,
    pelvis_dy: float,
    foot_dx: float,
    foot_lift: float,
    cuff_ratio: float = 0.54,
) -> None:
    """Walk-cycle version of grounded leg: thigh follows pelvis, boot slides/lifts smoothly on stance/swing."""
    scaled = leg_im.resize(
        (max(1, round(leg_im.width * scale)), max(1, round(leg_im.height * scale))),
        Image.Resampling.LANCZOS,
    )
    sw, sh = scaled.size
    cuff_y = round(sh * cuff_ratio)
    pad_x = 64
    pad_y = 24
    out_w = sw + pad_x * 2
    out_h = sh + pad_y
    warped = Image.new("RGBA", (out_w, out_h), (0, 0, 0, 0))
    # Lower boot + calf shifts by (foot_dx, -foot_lift)
    warped.alpha_composite(scaled.crop((0, cuff_y, sw, sh)), (round(pad_x + foot_dx), round(pad_y + cuff_y - foot_lift)))
    # Upper thigh stretches smoothly from hip (pelvis_dx, pelvis_dy) to knee/cuff (foot_dx, -foot_lift)
    new_thigh_h = max(16, cuff_y - round(pelvis_dy) - round(foot_lift))
    thigh_comp = scaled.crop((0, 0, sw, cuff_y)).resize((sw, new_thigh_h), Image.Resampling.LANCZOS)
    top_dst_y = pad_y + cuff_y - round(foot_lift) - new_thigh_h
    for y in range(new_thigh_h):
        t = (new_thigh_h - y) / new_thigh_h
        dx = foot_dx + (pelvis_dx - foot_dx) * (t * t * (3.0 - 2.0 * t))
        row = thigh_comp.crop((0, y, sw, y + 1)).transform(
            (out_w, 1),
            Image.Transform.AFFINE,
            (1.0, 0.0, -(pad_x + dx), 0.0, 1.0, 0.0),
            Image.Resampling.BILINEAR,
        )
        warped.paste(row, (0, top_dst_y + y), row)
    canvas.alpha_composite(warped, (round(base_pos[0] + shift[0] - pad_x), round(base_pos[1] + shift[1] - pad_y)))


def make_renderer(parts: dict[str, Image.Image]):
    v26_piv = json.loads((rv.V26 / "rig_pivots.json").read_text(encoding="utf-8"))
    v23_piv = json.loads((rv.V23 / "rig_pivots.json").read_text(encoding="utf-8"))
    rl_info = v26_piv["boots"]["rear_leg_grounded"]
    fl_info = v26_piv["boots"]["front_leg_grounded"]
    rl_base = (rl_info["pos_x"], rl_info["pos_y"])
    fl_base = (fl_info["pos_x"], fl_info["pos_y"])
    REAR_SH_SRC = tuple(v23_piv["rear_arm_grip"]["shoulder"])
    REAR_GR_SRC = tuple(v23_piv["rear_arm_grip"]["grip"])
    FRONT_SH_SRC = tuple(v23_piv["front_arm_grip"]["shoulder"])
    FRONT_GR_SRC = tuple(v23_piv["front_arm_grip"]["grip"])

    BODY_POS, BODY_SC = (219.0, 224.0), 0.56
    HIPS_POS, HIPS_SC = (224.0, 327.0), 0.54
    CAPE_ANCHOR_BASE = (306.0, 240.0)
    FAR_SH_BASE, FAR_GR_BASE = (240.0, 270.0), (178.0, 373.0)
    NEAR_SH_BASE, NEAR_GR_BASE = (337.0, 264.0), (428.0, 337.0)
    PAULDRON_PIVOT_SRC, PAULDRON_ANCHOR_BASE, PAULDRON_SC = (56.0, 62.0), (323.0, 254.0), 0.46
    STUMP_BASE = (356.0, 304.0)

    def render_rig(
        *,
        armored: bool = True,
        armless: bool = False,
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
        slam_arm_ccw: float = rv.SLAM_ARM_CCW_DEG,
        slam_hammer_ang: float = rv.SLAM_HAMMER_ANG_DEG,
        slam_shaft_x: float = rv.SLAM_SHAFT_X,
        slam_w_sc: float = rv.SLAM_W_SC,
        rear_foot: tuple[float, float] = (0.0, 0.0),   # (dx, lift)
        front_foot: tuple[float, float] = (0.0, 0.0),  # (dx, lift)
        show_head: bool = True,
        drop_weapons: bool = False,
    ) -> Image.Image:
        canvas = Image.new("RGBA", (RIG_W, RIG_H), (0, 0, 0, 0))
        sx, sy = RIG_SHIFT
        pdx, pdy = pelvis
        spine = (rv.SPINE_BASE[0] + pdx, rv.SPINE_BASE[1] + pdy)

        def t_world(pt: tuple[float, float]) -> tuple[float, float]:
            rp = rv.rot_pt((pt[0] + pdx, pt[1] + pdy), spine, torso_deg)
            return (rp[0] + sx, rp[1] + sy)

        rv.affine_paste(canvas, parts["cape_back"], (58.0, 24.0), t_world(CAPE_ANCHOR_BASE), 0.58, torso_deg + cape_deg)
        _render_leg_walk(canvas, parts["rear_leg"], rl_base, rl_info["scale"], RIG_SHIFT, pdx * 0.85, pdy, rear_foot[0], rear_foot[1])
        _render_leg_walk(canvas, parts["front_leg"], fl_base, fl_info["scale"], RIG_SHIFT, pdx, pdy, front_foot[0], front_foot[1])

        far_sh_w = t_world(FAR_SH_BASE)
        far_gr_rel = rv.rot_delta(FAR_SH_BASE, FAR_GR_BASE, far_ang)
        far_gr_base = (FAR_GR_BASE[0] + far_gr_rel[0], FAR_GR_BASE[1] + far_gr_rel[1])
        far_gr_w = (far_sh_w[0] + (far_gr_base[0] - FAR_SH_BASE[0]), far_sh_w[1] + (far_gr_base[1] - FAR_SH_BASE[1]))
        fs, fa = rv.arm_scale_angle(REAR_SH_SRC, REAR_GR_SRC, far_sh_w, far_gr_w)
        if not drop_weapons:
            rv.affine_paste(canvas, parts["weapon_dark"], (300, 77), far_gr_w, 0.54, fa + far_w_extra)
        rv.affine_paste(canvas, parts["rear_arm"], REAR_SH_SRC, far_sh_w, fs, fa)

        hips_pivot_dst = (292.0 + pdx + sx, 360.0 + pdy + sy)
        rv.affine_paste(canvas, parts["hips"], ((292.0 - HIPS_POS[0]) / HIPS_SC, (360.0 - HIPS_POS[1]) / HIPS_SC), hips_pivot_dst, HIPS_SC, torso_deg * 0.25)

        body_src_pivot = ((rv.SPINE_BASE[0] - BODY_POS[0]) / BODY_SC, (rv.SPINE_BASE[1] - BODY_POS[1]) / BODY_SC)
        rv.affine_paste(canvas, parts["body"], body_src_pivot, (spine[0] + sx, spine[1] + sy), BODY_SC, torso_deg)

        near_sh_w = t_world(NEAR_SH_BASE)
        if not armless and near_slam:
            base_ss, base_sa = rv.arm_scale_angle(rv.SLAM_SH_SRC, rv.SLAM_BASELINE_GR_SRC, near_sh_w, (194.0 + sx, 386.0 + sy))
            sa = base_sa - slam_arm_ccw
            grip_w = rv.transform_pt(rv.SLAM_LOCAL_GRIP_SOCKET, rv.SLAM_SH_SRC, near_sh_w, base_ss, sa)
            shaft_pt = (slam_shaft_x, rv.shaft_y(slam_shaft_x))
            arm_layer = Image.new("RGBA", (RIG_W, RIG_H), (0, 0, 0, 0))
            rv.affine_paste(arm_layer, parts["strike_dorsal"], rv.SLAM_SH_SRC, near_sh_w, base_ss, sa)
            if not drop_weapons:
                w_layer = Image.new("RGBA", (RIG_W, RIG_H), (0, 0, 0, 0))
                rv.affine_paste(w_layer, parts["weapon"], shaft_pt, grip_w, slam_w_sc, slam_hammer_ang)
                w_ao = rv.build_weapon_with_ao(arm_layer, w_layer)
                canvas.alpha_composite(w_ao)
            canvas.alpha_composite(arm_layer)
        elif not armless:
            near_gr_rel = rv.rot_delta(NEAR_SH_BASE, NEAR_GR_BASE, near_ang)
            near_gr_local = (NEAR_GR_BASE[0] + near_gr_rel[0], NEAR_GR_BASE[1] + near_gr_rel[1])
            near_gr_w = (near_sh_w[0] + (near_gr_local[0] - NEAR_SH_BASE[0]), near_sh_w[1] + (near_gr_local[1] - NEAR_SH_BASE[1]))
            ns_sc, na = rv.arm_scale_angle(FRONT_SH_SRC, FRONT_GR_SRC, near_sh_w, near_gr_w)
            if not drop_weapons:
                rv.affine_paste(canvas, parts["weapon"], (302, 77), near_gr_w, 0.56, na + 106.0 + near_w_extra)
            rv.affine_paste(canvas, parts["front_arm"], FRONT_SH_SRC, near_sh_w, ns_sc, na)
        else:
            stump_w = t_world(STUMP_BASE)
            rv.affine_paste(canvas, parts["stump"], (62.0, 56.0), stump_w, 0.49, torso_deg + 8.0)

        if armored:
            paul_w = t_world((PAULDRON_ANCHOR_BASE[0] + pauldron_off[0], PAULDRON_ANCHOR_BASE[1] + pauldron_off[1]))
            rv.affine_paste(canvas, parts["pauldron"], PAULDRON_PIVOT_SRC, paul_w, PAULDRON_SC, torso_deg + pauldron_extra)

        if show_head:
            neck_w = t_world(rv.NECK_BASE)
            head_ang = torso_deg + head_extra
            head_src_neck = ((rv.NECK_BASE[0] - rv.HEAD_POS[0]) / rv.HEAD_SCALE, (rv.NECK_BASE[1] - rv.HEAD_POS[1]) / rv.HEAD_SCALE)
            hel_dst_offset = (rv.HELMET_PIVOT_DST[0] - rv.NECK_BASE[0], rv.HELMET_PIVOT_DST[1] - rv.NECK_BASE[1])
            c, s = math.cos(math.radians(head_ang)), math.sin(math.radians(head_ang))
            hel_pivot_w = (neck_w[0] + c * hel_dst_offset[0] - s * hel_dst_offset[1], neck_w[1] + s * hel_dst_offset[0] + c * hel_dst_offset[1])
            hel_ang_w = rv.HELMET_ANGLE + head_ang
            if armored:
                rv.affine_paste(canvas, parts["helmet_back"], rv.HELMET_PIVOT_SRC, hel_pivot_w, rv.HELMET_SCALE, hel_ang_w)
            rv.affine_paste(canvas, parts["head_armored"] if armored else parts["head_bare"], head_src_neck, neck_w, rv.HEAD_SCALE, head_ang)
            if armored:
                rv.affine_paste(canvas, parts["helmet_dome"], rv.HELMET_PIVOT_SRC, hel_pivot_w, rv.HELMET_SCALE, hel_ang_w)
                plume_w = rv.transform_pt(rv.PLUME_COLLAR_SRC, rv.HELMET_PIVOT_SRC, hel_pivot_w, rv.HELMET_SCALE, hel_ang_w)
                rv.affine_paste(canvas, parts["helmet_plume"], rv.PLUME_COLLAR_SRC, plume_w, rv.HELMET_SCALE, hel_ang_w + plume_deg)
        return canvas

    return render_rig


def fit_to_cell(rig_im: Image.Image, cell_w: int, cell_h: int, extra_dx: float = 0.0, rot_deg: float = 0.0, drop_y: float = 0.0) -> Image.Image:
    """Scale rig into (cell_w, cell_h) locking rig ground (y=540) to cy + FOOT_OFFSET (foot_y)."""
    scaled = rig_im.resize((round(RIG_W * RIG_SCALE), round(RIG_H * RIG_SCALE)), Image.Resampling.LANCZOS)
    if abs(rot_deg) > 0.05:
        # Rotate around foot pivot on scaled image
        px = RIG_PIVOT_X * RIG_SCALE
        py = RIG_GROUND_Y * RIG_SCALE
        cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        foot_y = cell_h // 2 + FOOT_OFFSET + drop_y
        rv.affine_paste(cell, scaled, (px, py), (cell_w * 0.5 + extra_dx, foot_y), 1.0, rot_deg)
        return cell
    cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    foot_y = cell_h // 2 + FOOT_OFFSET + drop_y
    dst_x = round(cell_w * 0.5 - RIG_PIVOT_X * RIG_SCALE + extra_dx)
    dst_y = round(foot_y - RIG_GROUND_Y * RIG_SCALE)
    cell.alpha_composite(scaled, (dst_x, dst_y))
    return cell


def pack_atlas(rows_spec: list[tuple[str, list[Image.Image]]], cell_w: int, cell_h: int, columns: int = 8) -> tuple[Image.Image, dict[str, int]]:
    total_rows = 0
    row_map: dict[str, int] = {}
    for name, frames in rows_spec:
        row_map[name] = total_rows
        total_rows += math.ceil(len(frames) / columns)
    atlas_w = columns * cell_w
    atlas_h = total_rows * cell_h
    assert atlas_w <= 4096 and atlas_h <= 4096, f"Atlas exceeds 4096px limit: {atlas_w}x{atlas_h}"
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    for name, frames in rows_spec:
        r0 = row_map[name]
        for i, fr in enumerate(frames):
            atlas.alpha_composite(fr, ((i % columns) * cell_w, (r0 + i // columns) * cell_h))
    return atlas, row_map


def bake_walk_frames(render_rig, armored: bool, armless: bool, cell_w: int, cell_h: int) -> list[Image.Image]:
    frames: list[Image.Image] = []
    STRIDE = 18.0
    for i in range(16):
        ph = (i / 16.0) * math.tau
        s = math.sin(ph)
        # Staggered foot stride: front & rear alternate stance (lift=0) and swing (lift>0)
        f_dx = s * STRIDE
        f_lift = max(0.0, math.cos(ph)) * 9.0
        r_dx = -s * STRIDE
        r_lift = max(0.0, -math.cos(ph)) * 9.0
        # Heavy lumbering torso bob + forward lean
        pdy = 3.5 + abs(s) * -4.0
        pdx = -2.0 + math.sin(ph * 2.0) * 1.5
        torso = -3.0 + s * 4.5
        head_ex = 2.0 - math.sin(ph - 0.35) * 3.0
        cape = -8.0 - abs(s) * 8.0 + math.sin(ph - 0.5) * 5.0
        plume = math.sin(ph - 0.45) * 6.0
        far_a = -4.0 + s * 16.0
        near_a = 8.0 - s * 14.0
        rig_im = render_rig(
            armored=armored, armless=armless,
            pelvis=(pdx, pdy), torso_deg=torso, head_extra=head_ex,
            pauldron_extra=s * 3.5, cape_deg=cape, plume_deg=plume,
            far_ang=far_a, near_ang=near_a, near_w_extra=18.0,
            rear_foot=(r_dx, r_lift), front_foot=(f_dx, f_lift),
        )
        frames.append(fit_to_cell(rig_im, cell_w, cell_h))
    return frames


def bake_eat_frames(render_rig, armored: bool, armless: bool, cell_w: int, cell_h: int) -> list[Image.Image]:
    """10f melee attack (impact frame 5): armored uses V3.0 dorsal left fist slam; armless uses far mace slam."""
    frames: list[Image.Image] = []
    for i in range(10):
        t = i / 9.0
        if not armless:
            # Windup (0..4) -> IMPACT f5 (exact V3.0 locked pose!) -> recover (6..9)
            if i <= 3:
                k = i / 3.0
                rig_im = render_rig(
                    armored=armored, armless=False,
                    pelvis=(rv.lerp(0, 6, k), rv.lerp(0, 5, k)),
                    torso_deg=rv.lerp(-2, 10, k), head_extra=rv.lerp(2, 4, k),
                    pauldron_extra=rv.lerp(0, -14, k), pauldron_off=(0, -6 * k),
                    cape_deg=rv.lerp(-6, -20, k), plume_deg=rv.lerp(0, 12, k),
                    far_ang=[-4, -32, -60, -95][i], far_w_extra=[0, 35, 70, -30][i], near_ang=rv.lerp(8, -50, k), near_w_extra=rv.lerp(18, -6, k),
                )
            elif i == 4:
                rig_im = render_rig(
                    armored=armored, armless=False,
                    pelvis=(-8, 4), torso_deg=-10, head_extra=-2, pauldron_extra=4,
                    cape_deg=-26, plume_deg=-10, far_ang=-105, far_w_extra=-22,
                    near_slam=True, slam_arm_ccw=26.0, slam_hammer_ang=0.0,
                )
            elif i == 5:
                # EXACT V3.0 FINAL LOCKED IMPACT FRAME
                rig_im = render_rig(
                    armored=armored, armless=False,
                    pelvis=(-12, 6), torso_deg=-16, head_extra=-4, pauldron_extra=8,
                    cape_deg=-32, plume_deg=-16, far_ang=-110, far_w_extra=-25,
                    near_slam=True,
                )
            else:
                k = (i - 5) / 4.0
                k = k * k * (3.0 - 2.0 * k)
                rig_im = render_rig(
                    armored=armored, armless=False,
                    pelvis=(rv.lerp(-12, 0, k), rv.lerp(6, 0, k)),
                    torso_deg=rv.lerp(-16, -2, k), head_extra=rv.lerp(-4, 2, k),
                    pauldron_extra=rv.lerp(8, 0, k), cape_deg=rv.lerp(-32, -6, k),
                    plume_deg=rv.lerp(-16, 0, k), far_ang=[-100, -80, -46, -4][i - 6], far_w_extra=[-30, -55, 45, 0][i - 6],
                    near_ang=rv.lerp(-12, 8, k), near_w_extra=rv.lerp(12, 18, k),
                )
        else:
            # Armless: single far-arm slam (impact f5)
            if i <= 3:
                k = i / 3.0
                rig_im = render_rig(
                    armored=armored, armless=True,
                    pelvis=(rv.lerp(-4, 6, k), rv.lerp(4, 5, k)),
                    torso_deg=rv.lerp(-9, 10, k), head_extra=rv.lerp(-5, 4, k),
                    pauldron_extra=rv.lerp(7, 4, k), cape_deg=rv.lerp(5, -18, k),
                    plume_deg=rv.lerp(7, 12, k), far_ang=rv.lerp(-12, 74, k), far_w_extra=rv.lerp(-4, 6, k),
                )
            elif i == 4:
                rig_im = render_rig(
                    armored=armored, armless=True,
                    pelvis=(-6, 5), torso_deg=-10, head_extra=-4, pauldron_extra=8,
                    cape_deg=-22, plume_deg=-8, far_ang=28, far_w_extra=2,
                )
            elif i == 5:
                rig_im = render_rig(
                    armored=armored, armless=True,
                    pelvis=(-11, 6), torso_deg=-15, head_extra=-5, pauldron_extra=10,
                    cape_deg=-30, plume_deg=-14, far_ang=-4, far_w_extra=-2,
                )
            else:
                k = (i - 5) / 4.0
                rig_im = render_rig(
                    armored=armored, armless=True,
                    pelvis=(rv.lerp(-11, -4, k), rv.lerp(6, 4, k)),
                    torso_deg=rv.lerp(-15, -9, k), head_extra=-5,
                    pauldron_extra=rv.lerp(10, 7, k), cape_deg=rv.lerp(-30, 5, k),
                    plume_deg=rv.lerp(-14, 7, k), far_ang=rv.lerp(-4, -12, k), far_w_extra=-4,
                )
        frames.append(fit_to_cell(rig_im, cell_w, cell_h))
    return frames


def bake_dual_slam_frames(render_rig, armored: bool, armless: bool, cell_w: int, cell_h: int) -> list[Image.Image]:
    """12f alternating combo: F4 = far-arm slam, F8 = near-arm V3.0 dorsal slam (or second far slam if armless)."""
    frames: list[Image.Image] = []
    for i in range(12):
        if i <= 2:
            k = i / 2.0
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(6 * k, 4 * k), torso_deg=rv.lerp(-2, 11, k), head_extra=4 * k,
                pauldron_extra=5 * k, cape_deg=rv.lerp(-6, -20, k), plume_deg=12 * k,
                far_ang=rv.lerp(-4, 78, k), far_w_extra=6 * k,
                near_ang=18 * k, near_w_extra=20,
            )
        elif i == 3:
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-5, 5), torso_deg=-8, head_extra=-3, pauldron_extra=8,
                cape_deg=-24, plume_deg=-8, far_ang=32, far_w_extra=2, near_ang=20, near_w_extra=20,
            )
        elif i == 4:
            # Hit 1: FAR ARM STRIKE
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-11, 6), torso_deg=-15, head_extra=-5, pauldron_extra=10,
                cape_deg=-30, plume_deg=-14, far_ang=-4, far_w_extra=-2, near_ang=22, near_w_extra=22,
            )
        elif i in (5, 6):
            k = (i - 4) / 2.0
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(rv.lerp(-11, 6, k), 5), torso_deg=rv.lerp(-15, 11, k), head_extra=rv.lerp(-5, 4, k),
                pauldron_extra=rv.lerp(10, -17, k), pauldron_off=(0, -8 * k),
                cape_deg=-24, plume_deg=rv.lerp(-10, 13, k),
                far_ang=([-46, -95][i - 5] if not armless else rv.lerp(-4, 74, k)), far_w_extra=([65, -30][i - 5] if not armless else rv.lerp(-2, 6, k)),
                near_ang=rv.lerp(22, -58, k), near_w_extra=rv.lerp(22, -8, k),
            )
        elif i == 7:
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-9, 5), torso_deg=-12, head_extra=-3, pauldron_extra=6,
                cape_deg=-28, plume_deg=-12, far_ang=-105 if not armless else 26, far_w_extra=-22 if not armless else 6,
                near_slam=not armless, slam_arm_ccw=26.0, slam_hammer_ang=0.0,
            )
        elif i == 8:
            # Hit 2: V3.0 FINAL LOCKED NEAR ARM STRIKE
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-12, 6), torso_deg=-16, head_extra=-4, pauldron_extra=8,
                cape_deg=-32, plume_deg=-16, far_ang=-110 if not armless else -6, far_w_extra=-25 if not armless else -2,
                near_slam=not armless,
            )
        else:
            k = (i - 8) / 3.0
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(rv.lerp(-12, 0, k), rv.lerp(6, 0, k)),
                torso_deg=rv.lerp(-16, -2, k), head_extra=rv.lerp(-4, 2, k),
                pauldron_extra=rv.lerp(8, 0, k), cape_deg=rv.lerp(-32, -6, k),
                plume_deg=rv.lerp(-16, 0, k), far_ang=([-80, -46, -4][i - 9] if not armless else rv.lerp(-6, -4, k)), far_w_extra=([-55, 45, 0][i - 9] if not armless else rv.lerp(-2, 0, k)),
                near_ang=8, near_w_extra=18,
            )
        frames.append(fit_to_cell(rig_im, cell_w, cell_h))
    return frames


def bake_ground_quake_frames(render_rig, armored: bool, armless: bool, cell_w: int, cell_h: int) -> list[Image.Image]:
    """12f heavy ground quake: dramatic high double-raise windup -> earth-shattering F6 impact."""
    frames: list[Image.Image] = []
    for i in range(12):
        if i <= 4:
            k = i / 4.0
            e = k * k * (3.0 - 2.0 * k)
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(7 * e, 3 * e), torso_deg=rv.lerp(-2, 13, e), head_extra=rv.lerp(2, 6, e),
                pauldron_extra=rv.lerp(0, -18, e), pauldron_off=(0, -9 * e),
                cape_deg=rv.lerp(-6, -26, e), plume_deg=rv.lerp(0, 16, e),
                far_ang=rv.lerp(-4, 86, e), far_w_extra=6 * e,
                near_ang=rv.lerp(8, -62, e), near_w_extra=rv.lerp(18, -10, e),
            )
        elif i == 5:
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-8, 5), torso_deg=-10, head_extra=-2, pauldron_extra=6,
                cape_deg=-30, plume_deg=-12, far_ang=-105 if not armless else 30, far_w_extra=-22 if not armless else 6,
                near_slam=not armless, slam_arm_ccw=26.0, slam_hammer_ang=0.0,
            )
        elif i in (6, 7):
            # Hold heavy impact with slight bounce
            rebound = 0.0 if i == 6 else 1.5
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(-12, 6 - rebound), torso_deg=-16 + rebound, head_extra=-4, pauldron_extra=8,
                cape_deg=-32 + rebound * 2, plume_deg=-16 + rebound * 3,
                far_ang=-110 if not armless else -6, far_w_extra=-25 if not armless else -2,
                near_slam=not armless, slam_hammer_ang=rv.SLAM_HAMMER_ANG_DEG + rebound * 1.5,
            )
        else:
            k = (i - 7) / 4.0
            e = k * k * (3.0 - 2.0 * k)
            rig_im = render_rig(
                armored=armored, armless=armless,
                pelvis=(rv.lerp(-12, 0, e), rv.lerp(6, 0, e)),
                torso_deg=rv.lerp(-16, -2, e), head_extra=rv.lerp(-4, 2, e),
                pauldron_extra=rv.lerp(8, 0, e), cape_deg=rv.lerp(-32, -6, e),
                plume_deg=rv.lerp(-16, 0, e), far_ang=([-100, -80, -46, -4][i - 8] if not armless else rv.lerp(-6, -4, e)), far_w_extra=([-30, -55, 45, 0][i - 8] if not armless else rv.lerp(-2, 0, e)),
                near_ang=8, near_w_extra=18,
            )
        frames.append(fit_to_cell(rig_im, cell_w, cell_h))
    return frames


def bake_break_frames(render_rig, armored_end: bool, armless: bool, is_armor_break: bool, cell_w: int, cell_h: int) -> list[Image.Image]:
    frames: list[Image.Image] = []
    for i in range(8):
        k = i / 7.0
        recoil = math.sin(k * math.pi)
        arm = (i < 2) if is_armor_break else armored_end
        rig_im = render_rig(
            armored=arm, armless=armless,
            pelvis=(8 * recoil, 4 * recoil), torso_deg=rv.lerp(-2, 12, recoil),
            head_extra=8 * recoil, pauldron_extra=-6 * recoil,
            cape_deg=-10 - 16 * recoil, plume_deg=12 * recoil,
            far_ang=-6 - 10 * recoil, near_ang=10 + 16 * recoil, near_w_extra=20,
        )
        frames.append(fit_to_cell(rig_im, cell_w, cell_h))
    return frames


def bake_death_frames(render_rig, parts: dict[str, Image.Image], cell_w: int, cell_h: int) -> list[Image.Image]:
    """12f head detachment -> left-forward collapse. Floor-align complete uncut silhouette."""
    head_bare = parts["head_bare"]
    hd = head_bare.resize((round(head_bare.width * rv.HEAD_SCALE * RIG_SCALE), round(head_bare.height * rv.HEAD_SCALE * RIG_SCALE)), Image.Resampling.LANCZOS)
    ground = cell_h // 2 + FOOT_OFFSET
    pad = 240
    frames = []
    for i in range(12):
        k = min(1.0, max(0.0, (i - 2) / 9.0))
        e = k * k
        if i <= 2:
            recoil = i / 2.0
            rig_im = render_rig(armored=False, armless=True, show_head=(i == 0), drop_weapons=True, pelvis=(4 * recoil, 4 * recoil), torso_deg=10 * recoil, cape_deg=12 * recoil, far_ang=-14)
        else:
            rig_im = render_rig(armored=False, armless=True, show_head=False, drop_weapons=True, pelvis=(0, 8 * e), torso_deg=-10 * e, cape_deg=18 * e, far_ang=-20)
        # Do not rotate within the final atlas cell: the old frame was clipped at y=282.
        scaled = rig_im.resize((round(RIG_W * RIG_SCALE), round(RIG_H * RIG_SCALE)), Image.Resampling.LANCZOS)
        large = Image.new("RGBA", (cell_w + 2 * pad, cell_h + 2 * pad))
        rv.affine_paste(large, scaled, (RIG_PIVOT_X * RIG_SCALE, RIG_GROUND_Y * RIG_SCALE), (pad + cell_w / 2 - 16 * e, pad + ground), 1.0, -86.0 * e)
        box = large.getbbox()
        assert box is not None and box[0] > 0 and box[1] > 0 and box[2] < large.width and box[3] < large.height
        body = large.crop(box)
        bx = box[0] - pad
        by = round(ground + 2 - body.height)
        assert bx >= 4 and by >= 4 and bx + body.width <= cell_w - 4 and by + body.height <= cell_h - 4
        cell = Image.new("RGBA", (cell_w, cell_h))
        cell.alpha_composite(body, (bx, by))
        if i >= 1:
            # Separate head tracks continuously from the neck into a short forward tumble.
            t = (i - 1) / 10.0
            travel = t * (2.0 - t)
            hx = rv.lerp(cell_w / 2 - 20, cell_w / 2 - 188, travel)
            rot = min(105.0, 18.0 + 100.0 * t)
            head = hd.rotate(rot, expand=True, resample=Image.Resampling.BICUBIC)
            head = head.crop(head.getbbox())
            # Bottom is the contact anchor; head has no helmet and never sinks below the floor.
            hb = min(ground + 1, rv.lerp(ground - 92, ground + 1, min(1.0, t * 1.9)) - (abs(math.sin(t * math.pi * 2.0)) * 6.0 if t > 0.5 else 0.0))
            x = round(hx - head.width / 2)
            y = round(hb - head.height)
            assert x >= 4 and y >= 4 and x + head.width <= cell_w - 4 and y + head.height <= cell_h - 4
            cell.alpha_composite(head, (x, y))
        bb = cell.getbbox()
        assert bb[0] >= 4 and bb[1] >= 4 and bb[2] <= cell_w - 4 and bb[3] <= ground + 2, bb
        frames.append(cell)
    return frames


def bake_arm_drop(parts: dict[str, Image.Image]) -> Image.Image:
    """Normalize source-resolution arm to the exact runtime assembly scale."""
    piv = json.loads((HERE.parent / "red_eye_tyrant_v23_review" / "rig_pivots.json").read_text(encoding="utf-8"))["front_arm_grip"]
    sc = math.dist(piv["corrected_pose_shoulder"], piv["corrected_pose_grip"]) / math.dist(piv["shoulder"], piv["grip"])
    arm = parts["front_arm"]
    return arm.resize((round(arm.width * sc * RIG_SCALE), round(arm.height * sc * RIG_SCALE)), Image.Resampling.LANCZOS)


def main() -> None:
    parts = _load_parts()
    render_rig = make_renderer(parts)

    # 1. Main walk sheet (460x250, 8 cols = 3680 <= 4096)
    walk_rows = [
        ("walk", bake_walk_frames(render_rig, True, False, 460, 250)),
        ("walk_armless", bake_walk_frames(render_rig, True, True, 460, 250)),
        ("walk_alt", bake_walk_frames(render_rig, False, False, 460, 250)),
        ("walk_alt_armless", bake_walk_frames(render_rig, False, True, 460, 250)),
    ]
    walk_atlas, walk_r = pack_atlas(walk_rows, 460, 250, 8)
    walk_atlas.save(OUT_DIR / "sheet.png")
    print(f"sheet.png: {walk_atlas.size}")

    # 2. Attack/eat sheet (440x302, 8 cols = 3520 <= 4096)
    eat_rows = [
        ("eat", bake_eat_frames(render_rig, True, False, 440, 302)),
        ("eat_armless", bake_eat_frames(render_rig, True, True, 440, 302)),
        ("eat_alt", bake_eat_frames(render_rig, False, False, 440, 302)),
        ("eat_alt_armless", bake_eat_frames(render_rig, False, True, 440, 302)),
    ]
    eat_atlas, eat_r = pack_atlas(eat_rows, 440, 302, 8)
    eat_atlas.save(OUT_DIR / "attack_sheet.png")
    print(f"attack_sheet.png: {eat_atlas.size}")

    # 3a. Dual-slam sheet (440x302, 8 cols = 3520x2416 <= 4096)
    dual_rows = [
        ("dual_slam", bake_dual_slam_frames(render_rig, True, False, 440, 302)),
        ("dual_slam_armless", bake_dual_slam_frames(render_rig, True, True, 440, 302)),
        ("dual_slam_alt", bake_dual_slam_frames(render_rig, False, False, 440, 302)),
        ("dual_slam_alt_armless", bake_dual_slam_frames(render_rig, False, True, 440, 302)),
    ]
    dual_atlas, dual_r = pack_atlas(dual_rows, 440, 302, 8)
    dual_atlas.save(OUT_DIR / "dual_slam_sheet.png")
    print(f"dual_slam_sheet.png: {dual_atlas.size}")

    # 3b. Ground-quake sheet (440x302, 8 cols = 3520x2416 <= 4096)
    quake_rows = [
        ("ground_quake", bake_ground_quake_frames(render_rig, True, False, 440, 302)),
        ("ground_quake_armless", bake_ground_quake_frames(render_rig, True, True, 440, 302)),
        ("ground_quake_alt", bake_ground_quake_frames(render_rig, False, False, 440, 302)),
        ("ground_quake_alt_armless", bake_ground_quake_frames(render_rig, False, True, 440, 302)),
    ]
    quake_atlas, quake_r = pack_atlas(quake_rows, 440, 302, 8)
    quake_atlas.save(OUT_DIR / "quake_sheet.png")
    print(f"quake_sheet.png: {quake_atlas.size}")

    # 4. Break sheet (460x274, 8 cols = 3680 <= 4096)
    break_rows = [
        ("armor_break", bake_break_frames(render_rig, False, False, True, 460, 274)),
        ("armor_break_armless", bake_break_frames(render_rig, False, True, True, 460, 274)),
        ("stance_break", bake_break_frames(render_rig, True, False, False, 460, 274)),
        ("stance_break_armless", bake_break_frames(render_rig, True, True, False, 460, 274)),
        ("stance_break_alt", bake_break_frames(render_rig, False, False, False, 460, 274)),
        ("stance_break_alt_armless", bake_break_frames(render_rig, False, True, False, 460, 274)),
    ]
    break_atlas, break_r = pack_atlas(break_rows, 460, 274, 8)
    break_atlas.save(OUT_DIR / "break_sheet.png")
    print(f"break_sheet.png: {break_atlas.size}")

    # 5. Death sheet (480x360, 8 cols = 3840 <= 4096)
    death_rows = [("die", bake_death_frames(render_rig, parts, 480, 360))]
    death_atlas, death_r = pack_atlas(death_rows, 480, 360, 8)
    death_atlas.save(OUT_DIR / "death_sheet.png")
    print(f"death_sheet.png: {death_atlas.size}")

    # 6. Export sheet.json
    anims = []
    for n, row in walk_r.items():
        anims.append({"name": n, "row": row, "count": 16, "columns": 8, "fps": 11, "loop": True})
    for n, row in eat_r.items():
        anims.append({"name": n, "row": row, "count": 10, "columns": 8, "fps": 11, "loop": True, "sheet": "attack_sheet.png", "cell_w": 440, "cell_h": 302, "impact_frame": 5})
    for n, row in dual_r.items():
        anims.append({"name": n, "row": row, "count": 12, "columns": 8, "fps": 12, "loop": False, "sheet": "dual_slam_sheet.png", "cell_w": 440, "cell_h": 302, "impact_frame": 4})
    for n, row in quake_r.items():
        anims.append({"name": n, "row": row, "count": 12, "columns": 8, "fps": 12, "loop": False, "sheet": "quake_sheet.png", "cell_w": 440, "cell_h": 302, "impact_frame": 6})
    for n, row in break_r.items():
        imp = 2 if n.startswith("armor_break") else 1
        fps = 10 if n.startswith("armor_break") else 11
        anims.append({"name": n, "row": row, "count": 8, "columns": 8, "fps": fps, "loop": False, "sheet": "break_sheet.png", "cell_w": 460, "cell_h": 274, "impact_frame": imp})
    anims.append({"name": "die", "row": death_r["die"], "count": 12, "columns": 8, "fps": 12, "loop": False, "sheet": "death_sheet.png", "cell_w": 480, "cell_h": 360})

    manifest = {
        "zombie_id": "red_eye_tyrant",
        "candidate": False,
        "cell_w": 460,
        "cell_h": 250,
        "pos": list(SHEET_POS),
        "scale": [Z_SCALE, Z_SCALE],
        "foot_center_offset_px": FOOT_OFFSET,
        "animations": anims,
        "part_offsets": {
            "arm": [-16.0, -14.0],
            "head": [-8.0, -56.0],
            "helmet": [-6.0, -72.0],
            "shoulder": [18.0, -40.0],
        },
    }
    (OUT_DIR / "sheet.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")

    # 7. Export standalone drop parts (for arm drop & armor pop)
    bake_arm_drop(parts).save(PARTS_OUT / "red_eye_tyrant_arm.png")
    parts["head_bare"].save(PARTS_OUT / "red_eye_tyrant_head.png")
    parts["helmet_dome"].save(PARTS_OUT / "red_eye_tyrant_helmet_broken.png")
    parts["pauldron"].save(PARTS_OUT / "red_eye_tyrant_shoulder_broken.png")

    # 8. Export 256x256 Boss Portrait directly from armored REST pose
    rest_full = render_rig(
        armored=True, armless=False,
        pelvis=(0, 0), torso_deg=-2, head_extra=2, pauldron_extra=0, cape_deg=-6, plume_deg=0,
        far_ang=-4, near_ang=8, near_w_extra=18,
    )
    box = rest_full.getbbox()
    sq_side = max(box[2] - box[0], box[3] - box[1]) + 28
    cx = (box[0] + box[2]) / 2.0
    cy = (box[1] + box[3]) / 2.0
    portrait_sq = Image.new("RGBA", (round(sq_side), round(sq_side)), (0, 0, 0, 0))
    portrait_sq.alpha_composite(rest_full, (round(sq_side * 0.5 - cx), round(sq_side * 0.5 - cy)))
    portrait_sq.resize((256, 256), Image.Resampling.LANCZOS).save(PORTRAIT_OUT)
    print(f"Portrait saved: {PORTRAIT_OUT} (256x256)")
    print("DONE baking red_eye_tyrant runtime assets!")


if __name__ == "__main__":
    main()
