from pathlib import Path
from math import sin, cos, pi, radians, hypot
from PIL import Image, ImageDraw
import sys

ROOT = Path(__file__).resolve().parent.parent
S = 3
GROUND = 174
L = Image.Resampling.LANCZOS
B = Image.Resampling.BICUBIC


def affine(can: Image.Image, im: Image.Image, src, dst, A) -> None:
    a, b, c, d = A
    det = a * d - b * c
    if abs(det) < 1e-8:
        return
    ia, ib, ic, id_ = d / det, -b / det, -c / det, a / det
    tx, ty = dst[0] * S, dst[1] * S
    sx, sy = src
    can.alpha_composite(
        im.transform(
            can.size,
            Image.Transform.AFFINE,
            (ia / S, ib / S, sx - (ia * tx + ib * ty) / S, ic / S, id_ / S, sy - (ic * tx + id_ * ty) / S),
            B,
        )
    )


def pose_layer(can: Image.Image, im: Image.Image, src_frac, dst, size, deg: float = 0.0, sx_mul: float = 1.0, sy_mul: float = 1.0) -> None:
    r = radians(deg)
    cs, sn = cos(r), sin(r)
    sx = (size[0] / im.width) * sx_mul
    sy = (size[1] / im.height) * sy_mul
    affine(can, im, (im.width * src_frac[0], im.height * src_frac[1]), dst, (cs * sx, -sn * sy, sn * sx, cs * sy))


def reach(can: Image.Image, im: Image.Image, s0, s1, t0, t1, width_mul: float = 1.0) -> None:
    q0 = (s0[0] * im.width, s0[1] * im.height)
    q1 = (s1[0] * im.width, s1[1] * im.height)
    vx, vy = q1[0] - q0[0], q1[1] - q0[1]
    ux, uy = t1[0] - t0[0], t1[1] - t0[1]
    l, m = hypot(vx, vy), hypot(ux, uy)
    if l < 1e-6 or m < 1e-6:
        return
    v0, v1 = vx / l, vy / l
    u0, u1 = ux / m, uy / m
    q = m / l
    n = (m / l) * width_mul
    A = (q * u0 * v0 + n * u1 * v1, q * u0 * v1 - n * u1 * v0, q * u1 * v0 - n * u0 * v1, q * u1 * v1 + n * u0 * v0)
    affine(can, im, q0, t0, A)


def rot_pt(p, deg: float):
    r = radians(deg)
    cs, sn = cos(r), sin(r)
    return (p[0] * cs - p[1] * sn, p[0] * sn + p[1] * cs)


def add_pt(a, b):
    return (a[0] + b[0], a[1] + b[1])


def draw_neck_stump(can: Image.Image, center, rx: float, ry: float, deg: float = 0.0) -> None:
    """Draw a PvZ1-style severed neck cross-section (dark outline, meat ring, ivory vertebra)."""
    pad = 8 * S
    cw = int(round((rx * 2 + 12) * S)) + pad
    ch = int(round((ry * 2 + 12) * S)) + pad
    ov = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ov)
    cx, cy = cw * 0.5, ch * 0.5
    # Outer dark outline
    ow, oh = (rx + 1.8) * S, (ry + 1.8) * S
    dr.ellipse((cx - ow, cy - oh, cx + ow, cy + oh), fill=(40, 26, 14, 255))
    # Dark crimson flesh
    fw, fh = rx * S, ry * S
    dr.ellipse((cx - fw, cy - fh, cx + fw, cy + fh), fill=(138, 42, 36, 255))
    # Inner lighter flesh highlight
    hw, hh = rx * 0.72 * S, ry * 0.68 * S
    dr.ellipse((cx - hw - 0.5 * S, cy - hh - 0.3 * S, cx + hw - 0.5 * S, cy + hh - 0.3 * S), fill=(178, 64, 52, 255))
    # Vertebra ivory bone disc
    bw, bh = rx * 0.38 * S, ry * 0.42 * S
    dr.ellipse((cx - bw - 0.7 * S, cy - bh - 0.7 * S, cx + bw + 0.7 * S, cy + bh + 0.7 * S), fill=(44, 30, 16, 255))
    dr.ellipse((cx - bw, cy - bh, cx + bw, cy + bh), fill=(238, 229, 200, 255))
    if abs(deg) > 0.1:
        ov = ov.rotate(-deg, resample=B, expand=True)
    x = int(round(center[0] * S - ov.width * 0.5))
    y = int(round(center[1] * S - ov.height * 0.5))
    can.alpha_composite(ov, (x, y))


def leg_skew(can: Image.Image, im: Image.Image, hip, toe, src_top_x: float, src_sole_x: float, width_px: float) -> None:
    px0 = src_top_x * im.width
    py0 = 6.0
    px1 = src_sole_x * im.width
    py1 = float(im.height - 1)
    x0, y0 = hip
    x1, y1 = toe
    dy = max(6.0, y1 - y0)
    sx = width_px / im.width
    sy = dy / (py1 - py0)
    sk = ((x1 - x0) - sx * (px1 - px0)) / (py1 - py0)
    affine(can, im, (px0, py0), hip, (sx, sk, 0.0, sy))


def leg_rot(can: Image.Image, im: Image.Image, hip, src_top_x: float, src_top_y: float, size, deg: float) -> None:
    pose_layer(can, im, (src_top_x, src_top_y), hip, size, deg)


def clamp_to_ground(im: Image.Image, ground_y: int = GROUND) -> Image.Image:
    bb = im.getchannel("A").point(lambda a: 255 if a > 30 else 0).getbbox()
    if not bb:
        return im
    dy = ground_y - bb[3]
    if dy == 0:
        return im
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(im, (0, dy))
    return out


def foot_step(p: float, cx: float, stride: float = 10.0):
    if p < 0.5:
        return cx + (-0.25 + p) * stride * 2.0, GROUND
    t = (p - 0.5) * 2.0
    return cx + cos(t * pi) * stride * 0.5, GROUND - 6.0 * sin(t * pi)


def smoothstep(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def ease_in(t: float) -> float:
    t = max(0.0, min(1.0, t))
    return t * t


def load_parts(zid: str) -> dict[str, Image.Image]:
    pdir = ROOT / "tools" / "art_source" / zid / "parts"
    return {p.stem: Image.open(p).convert("RGBA") for p in pdir.glob("*.png")}


# ==============================================================================
# CANAL HARPOONER (armless + headless + forward fall)
# ==============================================================================
def bake_harpooner_frame(C: dict[str, Image.Image], i: int, kind: str) -> Image.Image:
    W, H = 288, 180
    # Keep standing torso X offset IDENTICAL to walk sheet: 124 - 216/2 = +16 -> 144 + 16 = 160
    CX = 160.0
    can = Image.new("RGBA", (W * S, H * S))

    if kind in ("lost_head_walk", "lost_head_eat"):
        ph = i / 8.0
        sv = sin(2 * pi * ph)
        if kind == "lost_head_walk":
            lift = -1.8 * (1.0 - cos(4 * pi * ph)) * 0.5
            curl = -6.0 + 3.0 * sv
            shaft = 17.0 + 2.0 * sin(2 * pi * ph + 0.4)
            feet = (foot_step((ph + 0.5) % 1.0, CX - 14.0, 11.0), foot_step(ph, CX + 14.0, 11.0))
        else:
            lift = 1.6 * sin(2 * pi * ph)
            curl = -11.0 + 5.0 * sin(2 * pi * ph)
            shaft = 18.0 + 3.0 * sin(2 * pi * ph)
            feet = ((CX - 15.0, GROUND), (CX + 13.0, GROUND))
        torso_x = CX + sv * 1.4
        torso_y = 118.0 + lift
        shoulder = add_pt((torso_x, torso_y), rot_pt((13.0, -20.0), curl * 0.65))
        far_shoulder = add_pt((torso_x, torso_y), rot_pt((-11.0, -17.0), curl * 0.65))
        neck = add_pt((torso_x, torso_y), rot_pt((-4.0, -26.0), curl * 0.65))
        tip = (torso_x - 104.0 + sv * 1.6, torso_y - 22.0 + 4.0)
        theta = radians(shaft)
        cs, sn = cos(theta), sin(theta)
        far_grip = (tip[0] + 150.0 * 0.42 * cs, tip[1] + 150.0 * 0.42 * sn)

        leg_skew(can, C["rear_leg_boot"], (torso_x - 4.0, torso_y + 16.0), feet[0], 0.43, 0.46, 26.0)
        leg_skew(can, C["front_leg_boot"], (torso_x + 10.0, torso_y + 17.0), feet[1], 0.64, 0.48, 28.0)
        pose_layer(can, C["hips_lower"], (0.48, 0.30), (torso_x + 4.0, torso_y + 7.0), (40.0, 33.0), sv * 1.2 + curl * 0.2)
        reach(can, C["rear_arm"], (0.83, 0.20), (0.11, 0.75), far_shoulder, (far_grip[0] + 5.0, far_grip[1] + 1.0), 0.92)
        draw_neck_stump(can, neck, 6.2, 3.6, curl * 0.65 - 12.0)
        pose_layer(can, C["body_upper"], (0.46, 0.74), (torso_x, torso_y), (47.0, 48.0), curl * 0.65)
        draw_neck_stump(can, add_pt(neck, rot_pt((0.0, 0.5), curl * 0.65)), 5.8, 3.3, curl * 0.65 - 12.0)
        pose_layer(can, C["fist_far"], (0.52, 0.52), far_grip, (16.0, 17.0), shaft - 15.0)
        pose_layer(can, C["harpoon"], (0.0, 0.475), tip, (150.0, 24.0), shaft)
        pose_layer(can, C["arm_stump"], (0.20, 0.14), shoulder, (29.0, 43.0), 10.0 + 4.0 * sv + curl * 0.4)
        pose_layer(can, C["fist_far_front"], (0.52, 0.52), far_grip, (16.0, 17.0), shaft - 15.0)
        return can.resize((W, H), L)

    # Forward fall (die): 12 frames, body collapses LEFT (toward house / plants), ARMLESS!
    t = i / 11.0
    if t <= 0.22:
        k = smoothstep(t / 0.22)
        body_deg = -18.0 * k
        hip_x = CX + 4.0 + 2.0 * k
        hip_y = 126.0 + 7.0 * k
        r_leg_deg = -14.0 * k
        f_leg_deg = -10.0 * k
        squash_y = 1.0
        squash_x = 1.0
        stump_deg = 12.0 - 18.0 * k
        shaft_deg = 18.0 + 6.0 * k
    elif t <= 0.72:
        k = ease_in((t - 0.22) / 0.50)
        body_deg = -18.0 - 67.0 * k  # -> -85 deg (face down forward)
        hip_x = CX + 6.0 + 26.0 * k
        hip_y = 133.0 + 19.0 * k
        r_leg_deg = -14.0 - 68.0 * k  # legs sweep back-right horizontal
        f_leg_deg = -10.0 - 70.0 * k
        squash_y = 1.0
        squash_x = 1.0
        stump_deg = -6.0 - 44.0 * k
        shaft_deg = 24.0 - 24.0 * k  # harpoon tips down & flattens along ground
    elif t <= 0.86:
        k = (t - 0.72) / 0.14
        body_deg = -85.0 - 3.0 * k
        hip_x = CX + 32.0 + 2.0 * k
        hip_y = 152.0 + 2.5 * sin(k * pi)
        r_leg_deg = -82.0 - 6.0 * k
        f_leg_deg = -80.0 - 6.0 * k
        squash_y = 1.0 - 0.08 * sin(k * pi)
        squash_x = 1.0 + 0.05 * sin(k * pi)
        stump_deg = -50.0 - 8.0 * k
        shaft_deg = 0.0
    else:
        k = smoothstep((t - 0.86) / 0.14)
        body_deg = -88.0
        hip_x = CX + 34.0
        hip_y = 152.0
        r_leg_deg = -88.0 - 2.0 * k
        f_leg_deg = -86.0 - 2.0 * k
        squash_y = 1.0
        squash_x = 1.0
        stump_deg = -58.0
        shaft_deg = 0.0

    # Derive torso, shoulders, neck from hip pivot rotated by body_deg
    hips_pt = (hip_x, hip_y)
    torso_pt = add_pt(hips_pt, rot_pt((-4.0, -9.0), body_deg))
    shoulder = add_pt(torso_pt, rot_pt((13.0, -20.0), body_deg))
    far_shoulder = add_pt(torso_pt, rot_pt((-11.0, -17.0), body_deg))
    neck = add_pt(torso_pt, rot_pt((-4.0, -26.0), body_deg))
    r_hip = add_pt(hips_pt, rot_pt((-8.0, 9.0), body_deg))
    f_hip = add_pt(hips_pt, rot_pt((6.0, 10.0), body_deg))

    # Harpoon shaft rests on ground line slightly forward of chest so body doesn't obscure it
    if t <= 0.72:
        k = max(0.0, (t - 0.22) / 0.50)
        grip_target = add_pt(far_shoulder, rot_pt((-34.0, 14.0 - 4.0 * k), body_deg * 0.50))
        theta = radians(shaft_deg)
        tip = (grip_target[0] - 150.0 * 0.42 * cos(theta), grip_target[1] - 150.0 * 0.42 * sin(theta))
        tip = (max(8.0, tip[0]), min(GROUND - 10.0, tip[1]))
        far_grip = (tip[0] + 150.0 * 0.42 * cos(theta), tip[1] + 150.0 * 0.42 * sin(theta))
    else:
        tip = (max(10.0, torso_pt[0] - 140.0), GROUND - 10.0)
        far_grip = (tip[0] + 150.0 * 0.42, tip[1])

    # Layer order: rear leg -> front leg -> hips -> rear arm -> harpoon(ground) -> body -> neck -> stump -> fist front
    leg_rot(can, C["rear_leg_boot"], r_hip, 0.43, 0.04, (26.0, 40.0), r_leg_deg)
    leg_rot(can, C["front_leg_boot"], f_hip, 0.64, 0.04, (28.0, 40.0), f_leg_deg)
    pose_layer(can, C["hips_lower"], (0.48, 0.30), hips_pt, (40.0, 33.0), body_deg, squash_x, squash_y)
    reach(can, C["rear_arm"], (0.83, 0.20), (0.11, 0.75), far_shoulder, (far_grip[0] + 3.0, far_grip[1] + 1.0), 0.90)
    pose_layer(can, C["fist_far"], (0.52, 0.52), far_grip, (16.0, 17.0), shaft_deg - 15.0)
    pose_layer(can, C["harpoon"], (0.0, 0.475), tip, (150.0, 24.0), shaft_deg)
    pose_layer(can, C["fist_far_front"], (0.52, 0.52), far_grip, (16.0, 17.0), shaft_deg - 15.0)
    pose_layer(can, C["body_upper"], (0.46, 0.74), torso_pt, (47.0, 48.0), body_deg, squash_x, squash_y)
    draw_neck_stump(can, neck, 5.8, 3.3, body_deg - 12.0)
    pose_layer(can, C["arm_stump"], (0.20, 0.14), shoulder, (29.0, 43.0), stump_deg)

    out = can.resize((W, H), L)
    return clamp_to_ground(out, GROUND)


def draw_pvz_stump_bone(can: Image.Image, base_pt, deg: float, length: float = 16.0, width: float = 7.0) -> None:
    """Draw a chunky PvZ1 double-knobby ivory bone emerging from a torn sleeve."""
    cw, ch = int((width * 3.5 + 16) * S), int((length + width * 2.2 + 16) * S)
    ov = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ov)
    cx = cw * 0.5
    top_y = 6 * S
    bot_y = top_y + length * S
    hw = width * 0.5 * S
    kr = width * 0.50 * S
    koff = width * 0.36 * S
    out_px = 1.9 * S
    # Dark outline silhouette
    dr.rectangle((cx - hw - out_px, top_y - out_px, cx + hw + out_px, bot_y + out_px), fill=(40, 26, 14, 255))
    for dx in (-koff, koff):
        dr.ellipse((cx + dx - kr - out_px, bot_y - kr - out_px, cx + dx + kr + out_px, bot_y + kr + out_px), fill=(40, 26, 14, 255))
    # Ivory fill + subtle shadow
    dr.rectangle((cx - hw, top_y, cx + hw, bot_y), fill=(240, 234, 212, 255))
    dr.rectangle((cx + hw * 0.25, top_y, cx + hw, bot_y), fill=(208, 200, 174, 255))
    for dx in (-koff, koff):
        dr.ellipse((cx + dx - kr, bot_y - kr, cx + dx + kr, bot_y + kr), fill=(240, 234, 212, 255))
    dr.ellipse((cx + koff - kr * 0.55, bot_y - kr * 0.85, cx + koff + kr * 0.85, bot_y + kr * 0.85), fill=(208, 200, 174, 255))
    # Dark sleeve opening ellipse on top
    dr.ellipse((cx - hw * 1.45, top_y - 2.6 * S, cx + hw * 1.45, top_y + 2.8 * S), fill=(36, 26, 12, 255))
    if abs(deg) > 0.1:
        ov = ov.rotate(-deg, resample=B, expand=True)
    # Anchor roughly at top-center
    off = rot_pt((0.0, (ov.height * 0.5 - top_y) / S if abs(deg) < 0.1 else 0.0), deg)
    # Better: compute exact anchor offset via padding
    pad = Image.new("RGBA", (max(cw, ch) * 2, max(cw, ch) * 2), (0, 0, 0, 0))
    pcx, pcy = pad.width // 2, pad.height // 2
    dr2 = ImageDraw.Draw(pad)
    by = pcy
    b_end = pcy + length * S
    dr2.rectangle((pcx - hw - out_px, by - out_px, pcx + hw + out_px, b_end + out_px), fill=(40, 26, 14, 255))
    for dx in (-koff, koff):
        dr2.ellipse((pcx + dx - kr - out_px, b_end - kr - out_px, pcx + dx + kr + out_px, b_end + kr + out_px), fill=(40, 26, 14, 255))
    dr2.rectangle((pcx - hw, by, pcx + hw, b_end), fill=(240, 234, 212, 255))
    dr2.rectangle((pcx + hw * 0.25, by, pcx + hw, b_end), fill=(208, 200, 174, 255))
    for dx in (-koff, koff):
        dr2.ellipse((pcx + dx - kr, b_end - kr, pcx + dx + kr, b_end + kr), fill=(240, 234, 212, 255))
    dr2.ellipse((pcx + koff - kr * 0.45, b_end - kr * 0.75, pcx + koff + kr * 0.90, b_end + kr * 0.85), fill=(208, 200, 174, 255))
    dr2.ellipse((pcx - hw * 1.45, by - 2.6 * S, pcx + hw * 1.45, by + 2.8 * S), fill=(36, 26, 12, 255))
    if abs(deg) > 0.1:
        pad = pad.rotate(-deg, resample=B, expand=False)
    x = int(round(base_pt[0] * S - pad.width * 0.5))
    y = int(round(base_pt[1] * S - pad.height * 0.5))
    can.alpha_composite(pad, (x, y))


def crop_sleeve_only(im: Image.Image) -> Image.Image:
    """Keep only the yellow raincoat torn sleeve top (exclude thin placeholder bone)."""
    w, h = im.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # Visible sleeve is in y=0..162; bone starts below y=162
    out.alpha_composite(im.crop((0, 0, w, 158)), (0, 0))
    return out


# ==============================================================================
# CANAL NETTER (armless + headless + forward fall, trawl net on back)
# ==============================================================================
def bake_netter_frame(C: dict[str, Image.Image], i: int, kind: str) -> Image.Image:
    W, H = 288, 180
    # Match in-game standing body center from walk_armless_f0 (240x180, feet ~118)
    CX = 136.0
    can = Image.new("RGBA", (W * S, H * S))
    sleeve = C.setdefault("_sleeve_only", crop_sleeve_only(C["front_arm_stump"]))

    if kind in ("lost_head_walk", "lost_head_eat"):
        ph = i / 8.0
        sv = sin(2 * pi * ph)
        if kind == "lost_head_walk":
            lift = -1.8 * (1.0 - cos(4 * pi * ph)) * 0.5
            body_deg = -8.0 + 3.5 * sv
            feet = (foot_step((ph + 0.5) % 1.0, CX - 10.0, 10.0), foot_step(ph, CX + 10.0, 10.0))
        else:
            lift = 1.6 * sin(2 * pi * ph)
            body_deg = -14.0 + 5.5 * sin(2 * pi * ph)
            feet = ((CX - 11.0, GROUND), (CX + 9.0, GROUND))
        torso_x = CX + sv * 1.4
        torso_y = 112.0 + lift
        hips_pt = (torso_x, torso_y + 11.0)
        neck = add_pt((torso_x, torso_y), rot_pt((-3.0, -24.0), body_deg))
        shoulder_f = add_pt((torso_x, torso_y), rot_pt((8.0, -14.0), body_deg))
        shoulder_r = add_pt((torso_x, torso_y), rot_pt((-15.0, -12.0), body_deg))
        net_knot = add_pt((torso_x, torso_y), rot_pt((12.0, -18.0), body_deg))
        stump_deg = body_deg - 6.0 + 5.0 * sv
        cuff_pt = add_pt(shoulder_f, rot_pt((0.0, 20.0), stump_deg))

        pose_layer(can, C["rear_arm"], (0.64, 0.11), shoulder_r, (21.0, 50.0), body_deg + 16.0 + 8.0 * sv)
        leg_skew(can, C["rear_leg_boot"], (torso_x - 6.0, torso_y + 21.0), feet[0], 0.61, 0.49, 29.0)
        leg_skew(can, C["front_leg_boot"], (torso_x + 7.0, torso_y + 21.0), feet[1], 0.65, 0.49, 29.0)
        pose_layer(can, C["trawl_net"], (0.10, 0.07), net_knot, (78.0, 72.0), body_deg * 0.45 + 3.0 * sv)
        pose_layer(can, C["hips_lower"], (0.48, 0.09), hips_pt, (47.0, 34.0), body_deg * 0.4 + sv * 1.0)
        pose_layer(can, C["body_upper"], (0.53, 0.92), add_pt(hips_pt, (0.0, 5.0)), (51.0, 48.0), body_deg)
        draw_neck_stump(can, neck, 6.2, 3.6, body_deg - 10.0)
        draw_pvz_stump_bone(can, cuff_pt, stump_deg, 11.5, 7.6)
        pose_layer(can, sleeve, (0.66, 0.11), shoulder_f, (36.0, 72.0), stump_deg)
        return can.resize((W, H), L)

    # Forward fall (die): 12 frames, body collapses LEFT (toward house / plants), ARMLESS!
    t = i / 11.0
    if t <= 0.22:
        k = smoothstep(t / 0.22)
        body_deg = -8.0 - 18.0 * k
        hip_x = CX + 4.0 * k
        hip_y = 123.0 + 7.0 * k
        r_leg_deg = -14.0 * k
        f_leg_deg = -10.0 * k
        r_arm_deg = 12.0 - 30.0 * k
        stump_deg = -6.0 - 18.0 * k
        net_deg = 0.0 - 6.0 * k
        squash_x = 1.0; squash_y = 1.0
    elif t <= 0.72:
        k = ease_in((t - 0.22) / 0.50)
        body_deg = -26.0 - 62.0 * k  # -> -88 deg
        hip_x = CX + 4.0 + 26.0 * k
        hip_y = 130.0 + 22.0 * k
        r_leg_deg = -14.0 - 68.0 * k
        f_leg_deg = -10.0 - 70.0 * k
        r_arm_deg = -18.0 - 58.0 * k
        stump_deg = -24.0 - 44.0 * k
        net_deg = -6.0 - 30.0 * k
        squash_x = 1.0; squash_y = 1.0
    elif t <= 0.86:
        k = (t - 0.72) / 0.14
        body_deg = -88.0 - 2.0 * k
        hip_x = CX + 30.0 + 2.0 * k
        hip_y = 152.0 + 3.0 * sin(k * pi)
        r_leg_deg = -82.0 - 6.0 * k
        f_leg_deg = -80.0 - 6.0 * k
        r_arm_deg = -76.0 - 8.0 * k
        stump_deg = -68.0 - 6.0 * k
        net_deg = -36.0 - 6.0 * k
        squash_y = 1.0 - 0.07 * sin(k * pi)
        squash_x = 1.0 + 0.05 * sin(k * pi)
    else:
        k = smoothstep((t - 0.86) / 0.14)
        body_deg = -90.0
        hip_x = CX + 32.0
        hip_y = 152.0
        r_leg_deg = -88.0 - 2.0 * k
        f_leg_deg = -86.0 - 2.0 * k
        r_arm_deg = -84.0
        stump_deg = -74.0
        net_deg = -42.0
        squash_x = 1.0; squash_y = 1.0

    hips_pt = (hip_x, hip_y)
    body_base = add_pt(hips_pt, rot_pt((0.0, 5.0), body_deg))
    torso_mid = add_pt(hips_pt, rot_pt((0.0, -11.0), body_deg))
    neck = add_pt(torso_mid, rot_pt((-3.0, -24.0), body_deg))
    shoulder_f = add_pt(torso_mid, rot_pt((8.0, -14.0), body_deg))
    shoulder_r = add_pt(torso_mid, rot_pt((-15.0, -12.0), body_deg))
    net_knot = add_pt(torso_mid, rot_pt((12.0, -18.0), body_deg))
    r_hip = add_pt(hips_pt, rot_pt((-6.0, 12.0), body_deg))
    f_hip = add_pt(hips_pt, rot_pt((7.0, 12.0), body_deg))
    cuff_pt = add_pt(shoulder_f, rot_pt((0.0, 20.0), stump_deg))

    pose_layer(can, C["rear_arm"], (0.64, 0.11), shoulder_r, (21.0, 50.0), r_arm_deg)
    leg_rot(can, C["rear_leg_boot"], r_hip, 0.61, 0.11, (29.0, 39.0), r_leg_deg)
    leg_rot(can, C["front_leg_boot"], f_hip, 0.65, 0.11, (29.0, 39.0), f_leg_deg)
    pose_layer(can, C["trawl_net"], (0.10, 0.07), net_knot, (78.0, 72.0), net_deg)
    pose_layer(can, C["hips_lower"], (0.48, 0.09), hips_pt, (47.0, 34.0), body_deg, squash_x, squash_y)
    pose_layer(can, C["body_upper"], (0.53, 0.92), body_base, (51.0, 48.0), body_deg, squash_x, squash_y)
    draw_neck_stump(can, neck, 6.2, 3.6, body_deg - 10.0)
    draw_pvz_stump_bone(can, cuff_pt, stump_deg, 11.5, 7.6)
    pose_layer(can, sleeve, (0.66, 0.11), shoulder_f, (36.0, 72.0), stump_deg)

    out = can.resize((W, H), L)
    return clamp_to_ground(out, GROUND)


def fit_clean_head(src_path: Path, out_path: Path, dims=(56, 56), pad: int = 2) -> None:
    im = Image.open(src_path).convert("RGBA")
    bb = im.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox()
    im = im.crop(bb)
    im.thumbnail((dims[0] - 2 * pad, dims[1] - 2 * pad), L)
    canvas = Image.new("RGBA", dims)
    canvas.alpha_composite(im, ((dims[0] - im.width) // 2, (dims[1] - im.height) // 2))
    canvas.save(out_path)


def make_contact_sheet(frames: list[Image.Image], title: str, cols: int = 6) -> Image.Image:
    w, h = frames[0].size
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * w, rows * h), (236, 240, 232, 255))
    dr = ImageDraw.Draw(sheet)
    for idx, fr in enumerate(frames):
        r, c = divmod(idx, cols)
        x0, y0 = c * w, r * h
        # Ground line
        dr.line((x0, y0 + GROUND, x0 + w, y0 + GROUND), fill=(110, 145, 95, 255), width=2)
        sheet.alpha_composite(fr, (x0, y0))
        dr.text((x0 + 6, y0 + 6), f"{title} f{idx:02d}", fill=(30, 30, 30, 255))
    return sheet


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    review = ROOT / "tmp" / "death_review"
    review.mkdir(parents=True, exist_ok=True)

    for zid, baker in [("canal_harpooner", bake_harpooner_frame), ("canal_netter", bake_netter_frame)]:
        parts = load_parts(zid)
        for kind, count in [("lost_head_walk", 8), ("lost_head_eat", 8), ("die", 12)]:
            frames = [baker(parts, i, kind) for i in range(count)]
            if mode == "apply":
                dst = ROOT / "assets" / "zombies" / zid / kind
                dst.mkdir(parents=True, exist_ok=True)
                for old_png in dst.glob("frame_*.png"):
                    old_png.unlink()
                for idx, fr in enumerate(frames):
                    fr.save(dst / f"frame_{idx:02d}.png")
            make_contact_sheet(frames, f"{zid}:{kind}", 6 if count > 8 else 4).save(review / f"{zid}_{kind}.png")
            # Check clipping
            clipped = []
            for idx, fr in enumerate(frames):
                bb = fr.getchannel("A").point(lambda a: 255 if a > 30 else 0).getbbox()
                if not bb or bb[0] <= 0 or bb[1] <= 0 or bb[2] >= fr.width or bb[3] >= fr.height:
                    clipped.append((idx, bb))
            print(f"{zid}/{kind}: {count} frames, clipped={clipped}")

    clean_head = review / "canal_netter_head_clean.png"
    fit_clean_head(ROOT / "tools" / "art_source" / "canal_netter" / "parts" / "head.png", clean_head)
    if mode == "apply":
        clean_head.replace(ROOT / "assets" / "zombies" / "parts" / "canal_netter_head.png")
    print(f"Done mode={mode}")


if __name__ == "__main__":
    main()
