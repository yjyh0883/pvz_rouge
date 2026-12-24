#!/usr/bin/env python3
"""Fetch original PvZ1 Dr. Zomboss (Zombot) parts & .reanim XMLs from
ruslan831/PlantsVsZombies-decompilation (same source as assets/SOURCES.md §1/7/12),
composite RGB+Alpha JPEG pairs into RGBA PNGs, compile compact JSON animation clips,
and render the 256x256 portrait + almanac sheet PNG.

Intermediate raw downloads are stored under tmp/zomboss_raw/ (ignored by tmp/.gdignore).
"""

import json
import math
import os
import urllib.request
import xml.etree.ElementTree as ET
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "tmp", "zomboss_raw")
OUT_DIR = os.path.join(ROOT, "assets", "zombies", "dr_zomboss")
PARTS_DIR = os.path.join(OUT_DIR, "parts")
FX_DIR = os.path.join(OUT_DIR, "fx")
PORTRAIT_PATH = os.path.join(ROOT, "assets", "ui", "bosses", "a4_dr_zomboss.png")

FX_PARTICLE_FILES = {
    "fireball_particles.png": "particles/Zombie_boss_fireball_particles.png",
    "fireball_ground.png": "particles/Zombie_boss_fireball_groundparticles.png",
    "fireball_ember.png": "particles/Zombie_boss_fireball_additiveparticle.png",
    "iceball_particles.png": "particles/Zombie_boss_iceball_particles.png",
    "iceball_ground.png": "particles/Zombie_boss_iceball_groundparticles.png",
    "snowflakes.png": "particles/SnowFlakes.png",
    "snow_splats.png": "particles/SnowPea_splats.png",
    "snow_particles.png": "particles/SnowPea_particles.png",
    "zomboss_debris.png": "particles/Zomboss_particles.png",
    "boss_explosion_1.png": "particles/BossExplosion1.png",
    "boss_explosion_2.png": "particles/BossExplosion2.png",
    "boss_explosion_3.png": "particles/BossExplosion3.png",
    "blast_mark.png": "particles/BlastMark.png",
    "dust_puffs.png": "particles/Dust_puffs.png",
    "explosion_cloud.png": "particles/ExplosionCloud.png",
    "zamboni_smoke.png": "particles/ZamboniSmoke.png",
}

GH_API_TREE = "https://api.github.com/repos/ruslan831/PlantsVsZombies-decompilation/git/trees/master?recursive=1"
GH_RAW_BASE = "https://raw.githubusercontent.com/ruslan831/PlantsVsZombies-decompilation/master/SexyAppFramework/DebugVS2005/"

REANIM_FILES = {
    "reanim_boss.json": "Zombie_boss.reanim",
    "reanim_driver.json": "Zombie_Boss_driver.reanim",
    "reanim_fireball.json": "Zombie_boss_fireball.reanim",
    "reanim_iceball.json": "Zombie_boss_iceball.reanim",
}

EXTRA_PARTS = [
    "Zombie_boss_head_damage1.png",
    "Zombie_boss_head_damage2.png",
    "Zombie_boss_jaw_damage1.png",
    "Zombie_boss_jaw_damage2.png",
    "Zombie_boss_foot_damage1.png",
    "Zombie_boss_foot_damage2.png",
    "Zombie_boss_outerarm_hand_damage1.png",
    "Zombie_boss_outerarm_hand_damage2.png",
    "Zombie_boss_outerarm_thumb_damage1.png",
    "Zombie_boss_outerarm_thumb_damage2.png",
    "Zombie_boss_eyeglow_blue.png",
    "Zombie_boss_mouthglow_blue.png",
    "Zombie_boss_rv2.png",
]

ALPHA_PAIRS = {
    "zombie_boss_neck": ("Zombie_boss_neck.jpg", "Zombie_boss_neck_.png"),
    "zombie_boss_upperbody": ("Zombie_boss_upperbody.jpg", "Zombie_boss_upperbody_.png"),
}

IMAGE_FILES = {
    "bungee_cord.png": "images/BungeeCord.png",
    "bungee_target.png": "images/BungeeTarget.png",
}

KEEP_ALWAYS_IF_VISIBLE = {
    "Boss_head2", "Boss_head", "Boss_jaw", "Boss_eyeglow", "Boss_eyeglow_red",
    "Boss_mouthglow", "Boss_mouthglow_red", "Boss_RV",
    "Boss_outerleg_foot", "Boss_innerleg_foot", "Boss_outerarm_hand",
}


def download_bytes(url: str, cache_name: str = "") -> bytes:
    if cache_name:
        cp = os.path.join(RAW_DIR, cache_name)
        if os.path.exists(cp) and os.path.getsize(cp) > 0:
            with open(cp, "rb") as f:
                return f.read()
    req = urllib.request.Request(url, headers={"User-Agent": "pvz_rouge-asset-fetch"})
    with urllib.request.urlopen(req, timeout=25) as resp:
        data = resp.read()
    if cache_name:
        os.makedirs(RAW_DIR, exist_ok=True)
        with open(os.path.join(RAW_DIR, cache_name), "wb") as f:
            f.write(data)
    return data


def get_reanim_dir_map():
    cache_file = os.path.join(RAW_DIR, "_reanim_tree_listing.json")
    if os.path.exists(cache_file):
        with open(cache_file, "r", encoding="utf-8") as f:
            names = json.load(f)
    else:
        raw = download_bytes(GH_API_TREE)
        tree = json.loads(raw.decode("utf-8")).get("tree", [])
        prefix = "SexyAppFramework/DebugVS2005/reanim/"
        names = [it["path"][len(prefix):] for it in tree if isinstance(it, dict) and it.get("path", "").startswith(prefix) and "/" not in it["path"][len(prefix):]]
        os.makedirs(RAW_DIR, exist_ok=True)
        with open(cache_file, "w", encoding="utf-8") as f:
            json.dump(names, f)
    return {n.lower(): n for n in names}


def img_id_to_stem(img_id: str) -> str:
    if not img_id:
        return ""
    s = img_id
    if s.startswith("IMAGE_REANIM_"):
        s = s[len("IMAGE_REANIM_"):]
    return s.lower()


def parse_reanim_xml(raw_xml: str):
    root = ET.fromstring("<reanim>" + raw_xml + "</reanim>")
    fps = float(root.findtext("fps") or "12")
    tracks = []
    anim_spans = []
    img_stems = set()
    for tr in root.findall("track"):
        name = tr.findtext("name") or ""
        cur = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0, 1.0, ""]
        frames = []
        for t in tr.findall("t"):
            for idx, tag in enumerate(("x", "y", "kx", "ky", "sx", "sy")):
                v = t.findtext(tag)
                if v is not None:
                    cur[idx] = float(v)
            fv = t.findtext("f")
            if fv is not None:
                cur[6] = int(round(float(fv)))
            av = t.findtext("a")
            if av is not None:
                cur[7] = float(av)
            iv = t.findtext("i")
            if iv is not None and iv.strip():
                cur[8] = img_id_to_stem(iv.strip())
                img_stems.add(cur[8])
            frames.append([
                round(cur[0], 2),
                round(cur[1], 2),
                round(cur[2], 2),
                round(cur[3], 2),
                round(cur[4], 3),
                round(cur[5], 3),
                cur[6],
                round(cur[7], 3),
                cur[8],
            ])
        if name.startswith("anim_"):
            start = None
            end = None
            for i, fr in enumerate(frames):
                if fr[6] >= 0:
                    if start is None:
                        start = i
                    end = i
            if start is not None and end is not None:
                anim_spans.append((name, start, end))
        else:
            tracks.append((name, frames))
    return fps, tracks, anim_spans, img_stems


def compile_reanim_json(fps: float, tracks, anim_spans):
    out_anims = {}
    for aname, start, end in anim_spans:
        length = end - start + 1
        head_visible = False
        for tname, frames in tracks:
            if tname == "Boss_head":
                for i in range(start, min(end + 1, len(frames))):
                    if frames[i][6] >= 0 and frames[i][7] > 0.001 and frames[i][8]:
                        head_visible = True
                        break
        kept = []
        for tname, frames in tracks:
            sliced = []
            any_vis = False
            for i in range(start, end + 1):
                if i < len(frames):
                    fr = frames[i]
                else:
                    fr = [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, -1, 0.0, ""]
                if fr[6] >= 0 and fr[7] > 0.001 and fr[8]:
                    any_vis = True
                sliced.append(fr)
            if not any_vis and not (tname == "Boss_head2" and head_visible):
                continue
            kept.append({"name": tname, "frames": sliced})
        out_anims[aname] = {"len": length, "tracks": kept}
    return {"fps": round(fps, 2), "animations": out_anims}


def save_part_png(src_name: str, out_name: str):
    data = download_bytes(GH_RAW_BASE + "reanim/" + src_name, "part_" + src_name)
    out_path = os.path.join(PARTS_DIR, out_name)
    # Normalize to RGBA PNG
    raw_path = os.path.join(RAW_DIR, "part_" + src_name)
    with Image.open(raw_path) as im:
        im.convert("RGBA").save(out_path, "PNG")


def composite_pair(stem: str, rgb_file: str, mask_file: str):
    download_bytes(GH_RAW_BASE + "reanim/" + rgb_file, "pair_" + rgb_file)
    download_bytes(GH_RAW_BASE + "reanim/" + mask_file, "pair_" + mask_file)
    rgb = Image.open(os.path.join(RAW_DIR, "pair_" + rgb_file)).convert("RGB")
    mask = Image.open(os.path.join(RAW_DIR, "pair_" + mask_file)).convert("L")
    if mask.size != rgb.size:
        mask = mask.resize(rgb.size, Image.Resampling.BILINEAR)
    rgb.putalpha(mask)
    out_path = os.path.join(PARTS_DIR, stem + ".png")
    rgb.save(out_path, "PNG")


def affine_pil_paste(canvas: Image.Image, part_im: Image.Image, fr, ox: float, oy: float, scale: float):
    x, y, kx_d, ky_d, sx, sy, f_val, alpha, _ = fr
    if f_val < 0 or alpha <= 0.001:
        return
    kx = math.radians(kx_d)
    ky = math.radians(ky_d)
    a = math.cos(kx) * sx * scale
    b = -math.sin(ky) * sy * scale
    c = (x + ox) * scale
    d = math.sin(kx) * sx * scale
    e = math.cos(ky) * sy * scale
    f = (y + oy) * scale
    det = a * e - b * d
    if abs(det) < 1e-6:
        return
    # Inverse transform for PIL.Image.transform (maps dest -> src)
    ia = e / det
    ib = -b / det
    ic = (b * f - c * e) / det
    id_ = -d / det
    ie = a / det
    if_ = (c * d - a * f) / det
    src = part_im
    if alpha < 0.999:
        r, g, bl, al = src.split()
        al = al.point(lambda px: int(px * alpha))
        src = Image.merge("RGBA", (r, g, bl, al))
    warped = src.transform(canvas.size, Image.Transform.AFFINE, (ia, ib, ic, id_, ie, if_), resample=Image.Resampling.BICUBIC)
    canvas.alpha_composite(warped)


def mul_mat(m1, m2):
    # 2D affine [a, b, c, d, e, f] representing [[a, b, c], [d, e, f], [0,0,1]]
    a1, b1, c1, d1, e1, f1 = m1
    a2, b2, c2, d2, e2, f2 = m2
    return (
        a1 * a2 + b1 * d2, a1 * b2 + b1 * e2, a1 * c2 + b1 * f2 + c1,
        d1 * a2 + e1 * d2, d1 * b2 + e1 * e2, d1 * c2 + e1 * f2 + f1,
    )


def frame_mat(fr):
    x, y, kx_d, ky_d, sx, sy = fr[:6]
    kx = math.radians(kx_d)
    ky = math.radians(ky_d)
    return (math.cos(kx) * sx, -math.sin(ky) * sy, x, math.sin(kx) * sx, math.cos(ky) * sy, y)


def affine_mat_paste(canvas: Image.Image, part_im: Image.Image, mat, alpha: float):
    a, b, c, d, e, f = mat
    det = a * e - b * d
    if abs(det) < 1e-6 or alpha <= 0.001:
        return
    ia = e / det
    ib = -b / det
    ic = (b * f - c * e) / det
    id_ = -d / det
    ie = a / det
    if_ = (c * d - a * f) / det
    src = part_im
    if alpha < 0.999:
        r, g, bl, al = src.split()
        al = al.point(lambda px: int(px * alpha))
        src = Image.merge("RGBA", (r, g, bl, al))
    warped = src.transform(canvas.size, Image.Transform.AFFINE, (ia, ib, ic, id_, ie, if_), resample=Image.Resampling.BICUBIC)
    canvas.alpha_composite(warped)


def render_portrait(boss_json, driver_json):
    anim = boss_json["animations"].get("anim_head_idle")
    drv_anim = driver_json["animations"].get("anim_idle")
    if not anim:
        return
    canvas = Image.new("RGBA", (700, 700), (0, 0, 0, 0))
    head_tracks = {
        "boss_body1", "Boss_neck", "Boss_innerjaw", "Boss_jaw",
        "Boss_head2", "Boss_eyeglow_black", "boss_antenna2",
        "Boss_head", "boss_antenna",
    }
    base_mat = (1.5, 0.0, -560.0, 0.0, 1.5, -140.0)
    # Approximate cockpit driver placement inside Boss_head2
    for tr in anim["tracks"]:
        tname = tr["name"]
        if tname not in head_tracks:
            continue
        fr = tr["frames"][0]
        if fr[6] < 0 or fr[7] <= 0.001 or not fr[8]:
            continue
        pp = os.path.join(PARTS_DIR, fr[8] + ".png")
        if not os.path.exists(pp):
            continue
        im = Image.open(pp).convert("RGBA")
        m = mul_mat(base_mat, frame_mat(fr))
        affine_mat_paste(canvas, im, m, fr[7])
        if tname == "Boss_head2" and drv_anim:
            drv_local = (0.78, 0.0, 62.0, 0.0, 0.78, -6.0)
            dm_base = mul_mat(m, drv_local)
            for dtr in drv_anim["tracks"]:
                if dtr["name"] in ("flag", "flagpole"):
                    continue
                dfr = dtr["frames"][0]
                if dfr[6] < 0 or dfr[7] <= 0.001 or not dfr[8]:
                    continue
                dpp = os.path.join(PARTS_DIR, dfr[8] + ".png")
                if not os.path.exists(dpp):
                    continue
                dim = Image.open(dpp).convert("RGBA")
                affine_mat_paste(canvas, dim, mul_mat(dm_base, frame_mat(dfr)), dfr[7])

    bbox = canvas.getbbox()
    if bbox:
        cropped = canvas.crop(bbox)
        side = max(cropped.width, cropped.height)
        pad = int(side * 0.08)
        sq = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
        sq.alpha_composite(cropped, ((sq.width - cropped.width) // 2, (sq.height - cropped.height) // 2))
        out = sq.resize((256, 256), Image.Resampling.LANCZOS)
    else:
        out = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    os.makedirs(os.path.dirname(PORTRAIT_PATH), exist_ok=True)
    out.save(PORTRAIT_PATH, "PNG")
    out.save(os.path.join(OUT_DIR, "sheet.png"), "PNG")
    sheet_meta = {
        "zombie_id": "dr_zomboss",
        "cell_w": 256,
        "cell_h": 256,
        "pos": [-28.0, -34.0],
        "scale": [0.76, 0.76],
        "animations": [
            {"name": "walk", "row": 0, "count": 1, "fps": 1.0, "loop": True},
            {"name": "eat", "row": 0, "count": 1, "fps": 1.0, "loop": True},
        ],
    }
    with open(os.path.join(OUT_DIR, "sheet.json"), "w", encoding="utf-8") as f:
        json.dump(sheet_meta, f, indent=2)


def fetch_fx_particles():
    os.makedirs(RAW_DIR, exist_ok=True)
    os.makedirs(FX_DIR, exist_ok=True)
    saved = 0
    missing = []
    for out_name, rel_path in FX_PARTICLE_FILES.items():
        try:
            cache_name = "fx_" + out_name
            download_bytes(GH_RAW_BASE + rel_path, cache_name)
            raw_p = os.path.join(RAW_DIR, cache_name)
            with Image.open(raw_p) as im:
                im.convert("RGBA").save(os.path.join(FX_DIR, out_name), "PNG")
            saved += 1
        except Exception as exc:
            missing.append(f"{out_name} ({exc})")
    print(f"[FX] saved {saved}/{len(FX_PARTICLE_FILES)} PNGs to {FX_DIR}, missing={missing}")


def main():
    import sys
    if "--fx-only" in sys.argv[1:]:
        fetch_fx_particles()
        return
    os.makedirs(RAW_DIR, exist_ok=True)
    os.makedirs(PARTS_DIR, exist_ok=True)
    dir_map = get_reanim_dir_map()

    all_stems = set()
    compiled = {}
    for out_name, xml_name in REANIM_FILES.items():
        real_xml = dir_map.get(xml_name.lower(), xml_name)
        raw = download_bytes(GH_RAW_BASE + "reanim/" + real_xml, "xml_" + real_xml).decode("utf-8", "replace")
        fps, tracks, anim_spans, stems = parse_reanim_xml(raw)
        all_stems |= stems
        data = compile_reanim_json(fps, tracks, anim_spans)
        compiled[out_name] = data
        out_path = os.path.join(OUT_DIR, out_name)
        with open(out_path, "w", encoding="utf-8") as f:
            json.dump(data, f, separators=(",", ":"))
        print(f"[JSON] {out_name}: {len(data['animations'])} anims, {os.path.getsize(out_path)//1024} KB")

    # Add explicit extra variants
    for ep in EXTRA_PARTS:
        all_stems.add(ep[:-4].lower())

    # Composite RGB+Alpha pairs
    for stem, (rgb_f, mask_f) in ALPHA_PAIRS.items():
        composite_pair(stem, dir_map.get(rgb_f.lower(), rgb_f), dir_map.get(mask_f.lower(), mask_f))
        print(f"[PAIR] {stem}.png")

    # Download regular PNG parts
    fetched = 0
    missing = []
    for stem in sorted(all_stems):
        if stem in ALPHA_PAIRS:
            continue
        png_key = stem + ".png"
        real_name = dir_map.get(png_key)
        if not real_name:
            missing.append(stem)
            continue
        save_part_png(real_name, png_key)
        fetched += 1

    # Download bungee cord & target
    for out_name, rel_path in IMAGE_FILES.items():
        data = download_bytes(GH_RAW_BASE + rel_path, "img_" + out_name)
        raw_p = os.path.join(RAW_DIR, "img_" + out_name)
        with Image.open(raw_p) as im:
            im.convert("RGBA").save(os.path.join(PARTS_DIR, out_name), "PNG")
        fetched += 1

    print(f"[PARTS] saved {fetched} PNGs (+{len(ALPHA_PAIRS)} composited pairs), missing={missing}")
    fetch_fx_particles()
    render_portrait(compiled["reanim_boss.json"], compiled["reanim_driver.json"])
    print(f"[PORTRAIT] saved {PORTRAIT_PATH} and sheet.png/sheet.json")


if __name__ == "__main__":
    main()
