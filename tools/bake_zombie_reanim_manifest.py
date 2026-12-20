#!/usr/bin/env python3
"""Parse PopCap .reanim.compiled skeletons and emit a Godot spritesheet baking manifest."""

import json
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REANIM_DIR = os.path.join(ROOT, "素材", "zombie_extracted", "05_动画定义")
IMG_DIR = os.path.join(ROOT, "素材", "pvz1.0汉化", "reanim")
ASSETS_ZOMBIES = os.path.join(ROOT, "assets", "zombies")
OUT_MANIFEST = os.path.join(ROOT, "tools", "_reanim_bake_manifest.json")

AVAIL_IMGS = {fn.lower(): fn for fn in os.listdir(IMG_DIR) if fn.lower().endswith(".png")}
PNG_SIZE_CACHE = {}


def get_png_size(filename: str):
    key = filename.lower()
    if key in PNG_SIZE_CACHE:
        return PNG_SIZE_CACHE[key]
    real = AVAIL_IMGS.get(key)
    if not real:
        raise FileNotFoundError(f"Missing reanim PNG: {filename}")
    with open(os.path.join(IMG_DIR, real), "rb") as f:
        hdr = f.read(24)
    w, h = struct.unpack(">II", hdr[16:24])
    PNG_SIZE_CACHE[key] = (w, h, os.path.join(IMG_DIR, real).replace("\\", "/"))
    return PNG_SIZE_CACHE[key]


def img_id_to_file(img_id: str) -> str:
    if not img_id:
        return ""
    name = img_id
    if name.startswith("IMAGE_REANIM_"):
        name = name[len("IMAGE_REANIM_"):]
    fn = name.lower() + ".png"
    return AVAIL_IMGS.get(fn, "")


def parse_reanim(reanim_name: str):
    path = os.path.join(REANIM_DIR, reanim_name)
    with open(path, "rb") as f:
        dec = zlib.decompress(f.read()[8:])
    _, _, num_tracks, fps, _, _ = struct.unpack_from("<IIIfII", dec, 0)
    counts = [struct.unpack_from("<III", dec, 24 + i * 12)[2] for i in range(num_tracks)]
    off = 24 + num_tracks * 12
    tracks = []
    for i in range(num_tracks):
        nlen = struct.unpack_from("<I", dec, off)[0]
        off += 4
        tname = dec[off:off + nlen].decode("ascii", "replace")
        off += nlen
        xsz = struct.unpack_from("<I", dec, off)[0]
        off += 4
        nt = counts[i]
        raw_xf = [struct.unpack_from("<8f", dec, off + j * xsz) for j in range(nt)]
        off += nt * xsz
        raw_im = []
        for j in range(nt):
            im = ""
            for k in range(3):
                slen = struct.unpack_from("<I", dec, off)[0]
                off += 4
                if slen:
                    s = dec[off:off + slen].decode("ascii", "replace")
                    off += slen
                    if k == 0:
                        im = s
            raw_im.append(im)
        cur = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0]
        cur_im = ""
        frames = []
        for j in range(nt):
            v = raw_xf[j]
            for k in range(8):
                if v[k] != -10000.0:
                    cur[k] = v[k]
            if raw_im[j]:
                cur_im = raw_im[j]
            frames.append({
                "x": cur[0], "y": cur[1],
                "kx": cur[2], "ky": cur[3],
                "sx": cur[4], "sy": cur[5],
                "f": cur[6], "a": cur[7],
                "img": img_id_to_file(cur_im),
            })
        tracks.append((tname, frames))
    return fps, tracks


def transform_corners(xf, w, h):
    kx = math.radians(xf["kx"])
    ky = math.radians(xf["ky"])
    sx = xf["sx"]
    sy = xf["sy"]
    ax, ay = math.cos(kx) * sx, math.sin(kx) * sx
    bx, by = -math.sin(ky) * sy, math.cos(ky) * sy
    tx, ty = xf["x"], xf["y"]
    pts = []
    for px, py in ((0.0, 0.0), (float(w), 0.0), (0.0, float(h)), (float(w), float(h))):
        pts.append((tx + ax * px + bx * py, ty + ay * px + by * py))
    return pts


def eval_frame_layers(tracks, frame_idx, hidden_tracks, swap_imgs, extra_fn=None):
    layers = []
    for tname, frames in tracks:
        if tname in hidden_tracks or frame_idx >= len(frames):
            continue
        fr = dict(frames[frame_idx])
        if tname in swap_imgs:
            fr["img"] = AVAIL_IMGS.get(swap_imgs[tname].lower(), fr["img"])
        if fr["f"] < 0.0 or fr["a"] <= 0.0 or not fr["img"]:
            continue
        w, h, fpath = get_png_size(fr["img"])
        fr["w"] = w
        fr["h"] = h
        fr["path"] = fpath
        fr["track"] = tname
        layers.append(fr)
    if extra_fn is not None:
        extra_fn(tracks, frame_idx, layers)
    return layers


def _xf_to_mat(xf):
    kx = math.radians(xf["kx"])
    ky = math.radians(xf["ky"])
    sx, sy = xf["sx"], xf["sy"]
    return (math.cos(kx) * sx, math.sin(kx) * sx, -math.sin(ky) * sy, math.cos(ky) * sy, xf["x"], xf["y"])


def _mat_inv(m):
    a1, a2, b1, b2, tx, ty = m
    det = a1 * b2 - a2 * b1
    if abs(det) < 1e-8:
        return (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
    ia1, ia2, ib1, ib2 = b2 / det, -a2 / det, -b1 / det, a1 / det
    return (ia1, ia2, ib1, ib2, -(ia1 * tx + ib1 * ty), -(ia2 * tx + ib2 * ty))


def _mat_mul(a, b):
    a1, a2, b1, b2, tx, ty = a
    c1, c2, d1, d2, ux, uy = b
    return (
        a1 * c1 + b1 * c2, a2 * c1 + b2 * c2,
        a1 * d1 + b1 * d2, a2 * d1 + b2 * d2,
        a1 * ux + b1 * uy + tx, a2 * ux + b2 * uy + ty,
    )


def _mat_to_xf(m):
    a1, a2, b1, b2, tx, ty = m
    return {
        "x": tx, "y": ty,
        "kx": math.degrees(math.atan2(a2, a1)),
        "ky": math.degrees(math.atan2(-b1, b2)),
        "sx": math.hypot(a1, a2),
        "sy": math.hypot(b1, b2),
    }


def make_flag_injector(flagpole_tracks):
    fp_dict = dict(flagpole_tracks)
    pole_frames = fp_dict["Zombie_flagpole"]
    flag_frames = fp_dict["Zombie_flag"]

    def inject(tracks, frame_idx, layers):
        td = dict(tracks)
        if "Zombie_flaghand" not in td:
            return
        hand_now = td["Zombie_flaghand"][frame_idx]
        hand_ref = td["Zombie_flaghand"][44]
        m_delta = _mat_mul(_xf_to_mat(hand_now), _mat_inv(_xf_to_mat(hand_ref)))
        fp_idx = frame_idx % len(pole_frames)
        # Insert flagpole behind hand/head (before Zombie_flaghand)
        insert_at = len(layers)
        for idx, ly in enumerate(layers):
            if ly.get("track") == "Zombie_flaghand":
                insert_at = idx
                break
        extra = []
        for src_fr in (pole_frames[fp_idx], flag_frames[fp_idx]):
            fr = dict(src_fr)
            fr.update(_mat_to_xf(_mat_mul(m_delta, _xf_to_mat(src_fr))))
            w, h, fpath = get_png_size(fr["img"])
            fr["w"] = w
            fr["h"] = h
            fr["path"] = fpath
            fr["track"] = "flag_attach"
            extra.append(fr)
        for off_i, e in enumerate(extra):
            layers.insert(insert_at + off_i, e)

    return inject


def compute_bounds(all_row_frames, foot_tracks, tracks_ref):
    min_x, min_y = 1e9, 1e9
    max_x, max_y = -1e9, -1e9
    for layers in all_row_frames:
        for ly in layers:
            for cx, cy in transform_corners(ly, ly["w"], ly["h"]):
                min_x = min(min_x, cx)
                min_y = min(min_y, cy)
                max_x = max(max_x, cx)
                max_y = max(max_y, cy)
    pad = 6.0
    ox = math.floor(-min_x + pad)
    oy = math.floor(-min_y + pad)
    cell_w = int(math.ceil(max_x - min_x + pad * 2.0))
    cell_h = int(math.ceil(max_y - min_y + pad * 2.0))

    # Estimate foot bottom center in cell coordinates for shadow alignment
    foot_xs, foot_ys = [], []
    for layers in all_row_frames:
        for ly in layers:
            if ly.get("track") in foot_tracks:
                for cx, cy in transform_corners(ly, ly["w"], ly["h"]):
                    foot_xs.append(cx + ox)
                    foot_ys.append(cy + oy)
    if foot_xs:
        fx = (min(foot_xs) + max(foot_xs)) * 0.5
        fy = max(foot_ys) - 3.0
    else:
        fx, fy = cell_w * 0.5, cell_h - 6.0
    return cell_w, cell_h, ox, oy, fx, fy


def sample_indices(start, end, step=2):
    return list(range(start, end + 1, step))


def build_jobs():
    z_fps, z_tracks = parse_reanim("Zombie.reanim.compiled")
    _, fp_tracks = parse_reanim("Zombie_FlagPole.reanim.compiled")
    _, fb_tracks = parse_reanim("Zombie_football.reanim.compiled")
    _, pp_tracks = parse_reanim("Zombie_paper.reanim.compiled")
    _, pv_tracks = parse_reanim("Zombie_polevaulter.reanim.compiled")
    _, jb_tracks = parse_reanim("Zombie_jackbox.reanim.compiled")
    _, jk_tracks = parse_reanim("Zombie_Jackson.reanim.compiled")
    _, dc_tracks = parse_reanim("Zombie_dancer.reanim.compiled")
    _, im_tracks = parse_reanim("Zombie_imp.reanim.compiled")
    _, yt_tracks = parse_reanim("Zombie_yeti.reanim.compiled")

    z_walk = sample_indices(44, 90, 2)
    z_eat = sample_indices(138, 177, 2)
    z_base_hide = {
        "Zombie_duckytube", "Zombie_whitewater", "Zombie_whitewater2",
        "Zombie_mustache", "anim_tongue", "Zombie_flaghand",
        "Zombie_innerarm_screendoor", "Zombie_innerarm_screendoor_hand",
        "Zombie_outerarm_screendoor", "anim_screendoor", "anim_cone", "anim_bucket",
    }
    z_arm_hide = {"Zombie_outerarm_lower", "Zombie_outerarm_hand"}
    z_arm_swap = {"Zombie_outerarm_upper": "Zombie_outerarm_upper2.png"}
    z_feet = {"Zombie_innerleg_foot", "Zombie_outerleg_foot"}

    # Build Zombie.reanim family rows first so basic/cone/bucket/screendoor/flag share uniform bounds
    flag_inj = make_flag_injector(fp_tracks)
    sd_hide = set(z_base_hide) - {"Zombie_innerarm_screendoor", "Zombie_innerarm_screendoor_hand", "Zombie_outerarm_screendoor", "anim_screendoor"}
    sd_hide |= {"anim_innerarm1", "anim_innerarm2", "anim_innerarm3", "Zombie_outerarm_upper", "Zombie_outerarm_lower", "Zombie_outerarm_hand"}
    sd_eat_hide = set(z_base_hide) - {"Zombie_innerarm_screendoor", "anim_screendoor"}
    sd_eat_hide |= {"anim_innerarm1", "anim_innerarm2", "anim_innerarm3"}

    flag_hide = set(z_base_hide) - {"Zombie_flaghand", "Zombie_innerarm_screendoor"}
    flag_hide |= {"anim_innerarm1", "anim_innerarm2", "anim_innerarm3"}

    flag_walk = sample_indices(44, 90, 3)
    flag_eat = sample_indices(138, 177, 3)
    flag_rows = [
        ("walk", flag_walk, flag_hide, {}, flag_inj),
        ("eat", flag_eat, flag_hide, {}, flag_inj),
        ("walk_armless", flag_walk, flag_hide | z_arm_hide, z_arm_swap, flag_inj),
        ("eat_armless", flag_eat, flag_hide | z_arm_hide, z_arm_swap, flag_inj),
    ]
    family_specs = {
        "basic": [
            ("walk", z_walk, z_base_hide, {}, None),
            ("eat", z_eat, z_base_hide, {}, None),
            ("walk_armless", z_walk, z_base_hide | z_arm_hide, z_arm_swap, None),
            ("eat_armless", z_eat, z_base_hide | z_arm_hide, z_arm_swap, None),
        ],
        "cone": [
            ("walk", z_walk, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone1.png"}, None),
            ("walk_dmg1", z_walk, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone2.png"}, None),
            ("walk_dmg2", z_walk, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone3.png"}, None),
            ("eat", z_eat, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone1.png"}, None),
            ("eat_dmg1", z_eat, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone2.png"}, None),
            ("eat_dmg2", z_eat, z_base_hide - {"anim_cone"}, {"anim_cone": "Zombie_cone3.png"}, None),
        ],
        "bucket": [
            ("walk", z_walk, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket1.png"}, None),
            ("walk_dmg1", z_walk, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket2.png"}, None),
            ("walk_dmg2", z_walk, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket3.png"}, None),
            ("eat", z_eat, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket1.png"}, None),
            ("eat_dmg1", z_eat, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket2.png"}, None),
            ("eat_dmg2", z_eat, z_base_hide - {"anim_bucket"}, {"anim_bucket": "Zombie_bucket3.png"}, None),
        ],
        "screendoor": [
            ("walk", z_walk, sd_hide, {"anim_screendoor": "Zombie_screendoor1.png"}, None),
            ("walk_dmg1", z_walk, sd_hide, {"anim_screendoor": "Zombie_screendoor2.png"}, None),
            ("walk_dmg2", z_walk, sd_hide, {"anim_screendoor": "Zombie_screendoor3.png"}, None),
            ("eat", z_eat, sd_eat_hide, {"anim_screendoor": "Zombie_screendoor1.png"}, None),
            ("eat_dmg1", z_eat, sd_eat_hide, {"anim_screendoor": "Zombie_screendoor2.png"}, None),
            ("eat_dmg2", z_eat, sd_eat_hide, {"anim_screendoor": "Zombie_screendoor3.png"}, None),
        ],
    }

    jobs = []

    # Shared bounds for basic/cone/bucket/screendoor so armor->basic transitions have 0px jump
    core_frames = []
    for zid in ("basic", "cone", "bucket", "screendoor"):
        for _, idxs, hset, sw, inj in family_specs[zid]:
            for fi in idxs:
                core_frames.append(eval_frame_layers(z_tracks, fi, hset, sw, inj))
    cw, ch, ox, oy, fx, fy = compute_bounds(core_frames, z_feet, z_tracks)
    for zid in ("basic", "cone", "bucket", "screendoor"):
        jobs.append(_build_job(zid, z_tracks, family_specs[zid], 12.0, cw, ch, ox, oy, fx, fy, 0.78))

    # Flag gets its own tight bounds (with taller flagpole headroom)
    flag_frames = []
    for _, idxs, hset, sw, inj in flag_rows:
        for fi in idxs:
            flag_frames.append(eval_frame_layers(z_tracks, fi, hset, sw, inj))
    fw, fh, fox, foy, ffx, ffy = compute_bounds(flag_frames, z_feet, z_tracks)
    jobs.append(_build_job("flag", z_tracks, flag_rows, 10.0, fw, fh, fox, foy, ffx, ffy, 0.78))

    # Football
    fb_walk = sample_indices(21, 50, 2)
    fb_eat = sample_indices(51, 86, 2)
    fb_arm_hide = {"zombie_football_leftarm_lower", "zombie_football_leftarm_hand"}
    fb_arm_swap = {"zombie_football_leftarm_upper": "zombie_football_leftarm_upper2.png"}
    fb_rows = [
        ("walk", fb_walk, set(), {"zombie_football_helmet": "Zombie_football_helmet.png"}, None),
        ("walk_dmg1", fb_walk, set(), {"zombie_football_helmet": "Zombie_football_helmet2.png"}, None),
        ("walk_dmg2", fb_walk, set(), {"zombie_football_helmet": "Zombie_football_helmet3.png"}, None),
        ("walk_alt", fb_walk, {"zombie_football_helmet"}, {}, None),
        ("walk_alt_armless", fb_walk, {"zombie_football_helmet"} | fb_arm_hide, fb_arm_swap, None),
        ("eat", fb_eat, set(), {"zombie_football_helmet": "Zombie_football_helmet.png"}, None),
        ("eat_dmg1", fb_eat, set(), {"zombie_football_helmet": "Zombie_football_helmet2.png"}, None),
        ("eat_dmg2", fb_eat, set(), {"zombie_football_helmet": "Zombie_football_helmet3.png"}, None),
        ("eat_alt", fb_eat, {"zombie_football_helmet"}, {}, None),
        ("eat_alt_armless", fb_eat, {"zombie_football_helmet"} | fb_arm_hide, fb_arm_swap, None),
    ]
    jobs.append(_auto_job("football", fb_tracks, fb_rows, 12.0, {"zombie_football_leftleg_foot", "zombie_football_rightleg_foot"}, 0.78))

    # Newspaper & Newspaper Angry (shared bounds)
    pp_w = sample_indices(25, 71, 2)
    pp_e = sample_indices(72, 95, 2)
    pp_nw = sample_indices(145, 191, 2)
    pp_ne = sample_indices(192, 215, 2)
    pp_arm_hide = {"Zombie_paper_leftarm_lower", "Zombie_paper_hands", "Zombie_paper_hands2"}
    pp_arm_swap = {"Zombie_paper_leftarm_upper": "Zombie_paper_leftarm_upper2.png"}
    pp_rows_1 = [
        ("walk", pp_w, set(), {"Zombie_paper_paper": "Zombie_paper_paper1.png"}, None),
        ("walk_dmg1", pp_w, set(), {"Zombie_paper_paper": "Zombie_paper_paper2.png"}, None),
        ("walk_dmg2", pp_w, set(), {"Zombie_paper_paper": "Zombie_paper_paper3.png"}, None),
        ("eat", pp_e, set(), {"Zombie_paper_paper": "Zombie_paper_paper1.png"}, None),
        ("eat_dmg1", pp_e, set(), {"Zombie_paper_paper": "Zombie_paper_paper2.png"}, None),
        ("eat_dmg2", pp_e, set(), {"Zombie_paper_paper": "Zombie_paper_paper3.png"}, None),
    ]
    pp_rows_2 = [
        ("walk", pp_nw, set(), {}, None),
        ("eat", pp_ne, set(), {}, None),
        ("walk_armless", pp_nw, pp_arm_hide, pp_arm_swap, None),
        ("eat_armless", pp_ne, pp_arm_hide, pp_arm_swap, None),
    ]
    pp_all = [eval_frame_layers(pp_tracks, fi, h, sw) for _, idxs, h, sw, _ in (pp_rows_1 + pp_rows_2) for fi in idxs]
    pw, ph, pox, poy, pfx, pfy = compute_bounds(pp_all, {"Zombie_paper_leftfoot", "Zombie_paper_rightfoot"}, pp_tracks)
    jobs.append(_build_job("newspaper", pp_tracks, pp_rows_1, 12.0, pw, ph, pox, poy, pfx, pfy, 0.76))
    jobs.append(_build_job("newspaper_angry", pp_tracks, pp_rows_2, 12.0, pw, ph, pox, poy, pfx, pfy, 0.76))

    # Polevault (stride 3 keeps sheet <= 4096 px)
    pv_arm_hide = {"Zombie_polevaulter_outerarm_lower", "Zombie_outerarm_hand"}
    pv_arm_swap = {"Zombie_polevaulter_outerarm_upper": "Zombie_polevaulter_outerarm_upper2.png"}
    pv_rows = [
        ("walk", sample_indices(13, 49, 3), set(), {}, None),
        ("walk_alt", sample_indices(93, 137, 3), set(), {}, None),
        ("walk_alt_armless", sample_indices(93, 137, 3), pv_arm_hide, pv_arm_swap, None),
        ("eat", sample_indices(165, 192, 2), set(), {}, None),
        ("eat_armless", sample_indices(165, 192, 2), pv_arm_hide, pv_arm_swap, None),
    ]
    jobs.append(_auto_job("polevault", pv_tracks, pv_rows, 10.0, {"Zombie_polevaulter_innerleg_foot", "Zombie_polevaulter_outerleg_foot"}, 0.76))

    # Jack-in-the-Box
    jb_arm_swap = {"Zombie_jackbox_outerarm_lower": "Zombie_jackbox_outerarm_lower2.png"}
    jb_head_hide = {"anim_head1", "anim_head2"}
    jb_rows = [
        ("walk", sample_indices(30, 48, 1), set(), {}, None),
        ("eat", sample_indices(49, 63, 1), set(), {}, None),
        ("walk_armless", sample_indices(30, 48, 1), set(), jb_arm_swap, None),
        ("eat_armless", sample_indices(49, 63, 1), set(), jb_arm_swap, None),
        ("lost_head_walk", sample_indices(30, 48, 1), jb_head_hide, jb_arm_swap, None),
        ("lost_head_eat", sample_indices(49, 63, 1), jb_head_hide, jb_arm_swap, None),
        ("die", sample_indices(80, 102, 2), jb_head_hide, jb_arm_swap, None),
    ]
    jobs.append(_auto_job("jackinthebox", jb_tracks, jb_rows, 12.0, {"zombie_jackbox_innerleg_foot", "zombie_jackbox_outerleg_foot"}, 0.76))

    # Dancing (Jackson) & Backup Dancer
    jk_arm_hide = {"Zombie_outerarm_lower", "Zombie_outerarm_hand"}
    jk_head_hide = {"anim_head1", "anim_head2", "anim_hair"}
    dc_head_hide = jk_head_hide | {"anim_earing"}
    jk_arm_swap = {"Zombie_Jackson_outerarm_upper": "Zombie_Jackson_outerarm_upper2.png"}
    jk_rows = [
        ("walk", sample_indices(46, 66, 1), set(), {}, None),
        ("eat", sample_indices(78, 111, 2), set(), {}, None),
        ("walk_armless", sample_indices(46, 66, 1), jk_arm_hide, jk_arm_swap, None),
        ("eat_armless", sample_indices(78, 111, 2), jk_arm_hide, jk_arm_swap, None),
        ("summon", sample_indices(67, 77, 1), set(), {}, None),
        ("lost_head_walk", sample_indices(46, 66, 1), jk_head_hide | jk_arm_hide, jk_arm_swap, None),
        ("lost_head_eat", sample_indices(78, 111, 2), jk_head_hide | jk_arm_hide, jk_arm_swap, None),
        ("die", sample_indices(112, 146, 2), jk_head_hide | jk_arm_hide, jk_arm_swap, None),
    ]
    jobs.append(_auto_job("dancing", jk_tracks, jk_rows, 12.0, {"Zombie_Jackson_innerleg_foot", "Zombie_Jackson_outerleg_foot"}, 0.78))

    dc_rows = [
        ("walk", sample_indices(0, 20, 1), set(), {}, None),
        ("eat", sample_indices(32, 64, 2), set(), {}, None),
        ("walk_armless", sample_indices(0, 20, 1), jk_arm_hide, {}, None),
        ("eat_armless", sample_indices(32, 64, 2), jk_arm_hide, {}, None),
        ("lost_head_walk", sample_indices(0, 20, 1), dc_head_hide | jk_arm_hide, {}, None),
        ("lost_head_eat", sample_indices(32, 64, 2), dc_head_hide | jk_arm_hide, {}, None),
        ("die", sample_indices(65, 99, 2), dc_head_hide | jk_arm_hide, {}, None),
    ]
    jobs.append(_auto_job("backup_dancer", dc_tracks, dc_rows, 12.0, {"Zombie_Jackson_innerleg_foot", "Zombie_Jackson_outerleg_foot"}, 0.76))

    # Imp
    im_rows = [
        ("walk", sample_indices(0, 32, 2), set(), {}, None),
        ("eat", sample_indices(33, 59, 2), set(), {}, None),
        ("walk_armless", sample_indices(0, 32, 2), {"Zombie_outerarm_lower"}, {"Zombie_imp_outerarm_upper": "Zombie_imp_arm1_bone.png"}, None),
        ("eat_armless", sample_indices(33, 59, 2), {"Zombie_outerarm_lower"}, {"Zombie_imp_outerarm_upper": "Zombie_imp_arm1_bone.png"}, None),
    ]
    jobs.append(_auto_job("imp", im_tracks, im_rows, 12.0, {"Zombie_imp_innerleg_foot", "Zombie_imp_outerleg_foot"}, 0.74))

    # Yeti Treasure
    yt_arm_hide = {"Zombie_outerarm_lower", "Zombie_outerarm_hand"}
    yt_rows = [
        ("walk", sample_indices(15, 48, 2), set(), {}, None),
        ("eat", sample_indices(49, 77, 2), set(), {}, None),
        ("walk_armless", sample_indices(15, 48, 2), yt_arm_hide, {"Zombie_yeti_outerarm_upper": "Zombie_yeti_outerarm_upper2.png"}, None),
        ("eat_armless", sample_indices(49, 77, 2), yt_arm_hide, {"Zombie_yeti_outerarm_upper": "Zombie_yeti_outerarm_upper2.png"}, None),
    ]
    jobs.append(_auto_job("yeti_treasure", yt_tracks, yt_rows, 12.0, {"Zombie_yeti_innerleg_foot", "Zombie_yeti_outerleg_foot"}, 0.76))

    return jobs


def _auto_job(zid, tracks, rows_spec, fps, foot_tracks, scale):
    all_fr = [eval_frame_layers(tracks, fi, h, sw, inj) for _, idxs, h, sw, inj in rows_spec for fi in idxs]
    cw, ch, ox, oy, fx, fy = compute_bounds(all_fr, foot_tracks, tracks)
    return _build_job(zid, tracks, rows_spec, fps, cw, ch, ox, oy, fx, fy, scale)


def _build_job(zid, tracks, rows_spec, fps, cw, ch, ox, oy, fx, fy, scale):
    # Shadow sits at (4, 38) on ZombieBase. Position AnimatedSprite2D so foot sits at (4, 38).
    pos_x = round(4.0 - (fx - cw * 0.5) * scale, 1)
    pos_y = round(38.0 - (fy - ch * 0.5) * scale, 1)
    max_cols = max(len(idxs) for _, idxs, _, _, _ in rows_spec)
    rows = []
    for r_idx, (anim_name, idxs, hset, sw, inj) in enumerate(rows_spec):
        frames_layers = [eval_frame_layers(tracks, fi, hset, sw, inj) for fi in idxs]
        rows.append({
            "name": anim_name,
            "row": r_idx,
            "fps": fps,
            "loop": anim_name not in ("die", "summon"),
            "frames": frames_layers,
        })
    return {
        "zombie_id": zid,
        "out_dir": os.path.join(ASSETS_ZOMBIES, zid).replace("\\", "/"),
        "cell_w": cw,
        "cell_h": ch,
        "ox": ox,
        "oy": oy,
        "cols": max_cols,
        "rows_count": len(rows),
        "pos": [pos_x, pos_y],
        "scale": [scale, scale],
        "animations": rows,
    }


def main():
    import sys
    only = set(a.strip() for a in sys.argv[1:] if a.strip())
    jobs = build_jobs()
    if only:
        jobs = [j for j in jobs if j["zombie_id"] in only]
    with open(OUT_MANIFEST, "w", encoding="utf-8") as f:
        json.dump(jobs, f)
    print(f"Wrote {len(jobs)} zombie baking jobs -> {OUT_MANIFEST}")
    for j in jobs:
        w = j["cell_w"] * j["cols"]
        h = j["cell_h"] * j["rows_count"]
        print(f"  {j['zombie_id']:16s}: sheet={w}x{h} cell={j['cell_w']}x{j['cell_h']} rows={j['rows_count']} pos={j['pos']}")


if __name__ == "__main__":
    main()
