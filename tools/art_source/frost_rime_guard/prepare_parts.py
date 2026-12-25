#!/usr/bin/env python3
"""Cut out the 4x3 (12-piece) Horned Frost-Viking frost_rime_guard parts sheet and derive dmg1/broken helmets."""
from __future__ import annotations

import shutil
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import remake_common as rc

HERE = Path(__file__).resolve().parent
COLS = 4
ROWS = 3
ORDER = (
    "head_bare", "torso", "far_arm", "near_arm",
    "hips", "far_leg_boot", "near_leg_boot", "fur_mantle",
    "helmet_intact", "helmet_dmg2", "frost_horn", "near_arm_stump",
)
ARTIFACT_DIR = Path(r"C:\Users\乖奇熊\.gemini\antigravity\brain\6c8eaaab-382d-48f1-a792-1d3b1fa1dbd6")
ARTIFACT_OVERVIEW = ARTIFACT_DIR / "frost_rime_guard_components.png"
ARTIFACT_HELMETS = ARTIFACT_DIR / "frost_rime_guard_helmets.png"


def _check_border_clip(img: Image.Image, key: str) -> None:
    alpha = img.getchannel("A")
    w, h = img.size
    hits: list[str] = []
    if any(alpha.getpixel((x, 0)) > 20 for x in range(w)):
        hits.append("top")
    if any(alpha.getpixel((x, h - 1)) > 20 for x in range(w)):
        hits.append("bottom")
    if any(alpha.getpixel((0, y)) > 20 for y in range(h)):
        hits.append("left")
    if any(alpha.getpixel((w - 1, y)) > 20 for y in range(h)):
        hits.append("right")
    if hits:
        print(f"[WARN] {key} touches cell border: {', '.join(hits)}")


def _punch_viking_face_opening(im: Image.Image, is_dmg2: bool = False) -> Image.Image:
    """Open the painted back-wall inside the Viking helm while keeping dome, horns, brow band, nose-guard & cheek guards."""
    out = im.copy()
    w, h = out.size
    a = out.getchannel("A")
    hole = Image.new("L", (w, h), 255)
    dr = ImageDraw.Draw(hole)

    if not is_dmg2:
        # Left eye opening (between left cheek guard outer x~60 and bronze nose-guard x~82)
        dr.polygon([(60, 152), (83, 152), (83, 198), (74, 200), (62, 184)], fill=0)
        # Right eye opening (between bronze nose-guard x~99 and right cheek guard inner x~160)
        dr.polygon([(99, 152), (160, 152), (162, 198), (99, 198)], fill=0)
        # Lower chin/beard opening strictly beneath the bronze nose-guard & inside cheek guards
        dr.polygon([(70, 180), (162, 180), (162, 212), (70, 212)], fill=0)
        # Clear thin horizontal brow lining right below bronze band inside face span (leave nose-guard intact)
        dr.polygon([(60, 149), (83, 149), (83, 156), (60, 156)], fill=0)
        dr.polygon([(99, 148), (159, 148), (159, 156), (99, 156)], fill=0)
    else:
        # Slightly wider shattered face cavity for helmet_dmg2 while preserving jagged ice rims & nose-guard
        dr.polygon([(61, 152), (83, 152), (83, 196), (72, 196), (62, 182)], fill=0)
        dr.polygon([(100, 152), (160, 152), (162, 196), (100, 196)], fill=0)
        dr.polygon([(70, 180), (162, 180), (162, 214), (70, 214)], fill=0)
        dr.polygon([(99, 148), (159, 148), (159, 156), (99, 156)], fill=0)

    out.putalpha(ImageChops.multiply(a, hole))

    # Re-stroke clean thin inner ink rim only along the newly opened upper brow overhang? Keep subtle & clean.
    return out


def _make_helmet_dmg1(intact_raw: Image.Image) -> Image.Image:
    """Derive Tier-1 cracked glacier-ice Viking helm on the EXACT same canvas as helmet_intact."""
    w, h = intact_raw.size
    a_mask = intact_raw.getchannel("A")
    out = ImageEnhance.Brightness(intact_raw.convert("RGB")).enhance(0.95).convert("RGBA")
    out.putalpha(a_mask)

    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay)

    # 1) Jagged glacier ice fracture cracks across upper cyan dome panels
    dome_cracks = (
        [(0.48, 0.30), (0.54, 0.38), (0.49, 0.46), (0.56, 0.54)],
        [(0.54, 0.38), (0.63, 0.41), (0.68, 0.35)],
        [(0.28, 0.40), (0.34, 0.46), (0.31, 0.53)],
        [(0.64, 0.45), (0.69, 0.51), (0.65, 0.56)],
    )
    for seg in dome_cracks:
        pts = [(x * w, y * h) for x, y in seg]
        dr.line([(x + 1.4, y + 1.1) for x, y in pts], fill=(226, 248, 255, 210), width=3, joint="curve")
        dr.line(pts, fill=(22, 34, 48, 250), width=3, joint="curve")

    # 2) Crisp crack cutting across the sweeping left & right ice horns (hints at dmg2 snapped left horn)
    horn_cracks = (
        [(0.09, 0.25), (0.16, 0.29), (0.19, 0.23)],
        [(0.14, 0.36), (0.21, 0.40), (0.24, 0.36)],
        [(0.78, 0.26), (0.83, 0.31), (0.88, 0.27)],
    )
    for seg in horn_cracks:
        pts = [(x * w, y * h) for x, y in seg]
        dr.line([(x + 1.0, y + 1.0) for x, y in pts], fill=(232, 250, 255, 210), width=2, joint="curve")
        dr.line(pts, fill=(24, 42, 60, 245), width=2, joint="curve")

    # 3) Bronze battle dents & scuff notches along the riveted brow band & nose-guard
    dent = [(w * 0.44, h * 0.53), (w * 0.52, h * 0.55), (w * 0.50, h * 0.60), (w * 0.42, h * 0.58)]
    dr.polygon(dent, fill=(68, 48, 30, 145))
    dr.line([(w * 0.44, h * 0.53), (w * 0.52, h * 0.55), (w * 0.50, h * 0.60)], fill=(26, 20, 16, 245), width=2)
    for cx, cy, rx, ry in [(0.34, 0.57, 0.022, 0.011), (0.62, 0.56, 0.020, 0.011)]:
        dr.ellipse(
            (w * (cx - rx), h * (cy - ry), w * (cx + rx), h * (cy + ry)),
            fill=(58, 42, 26, 195), outline=(24, 20, 16, 210), width=2,
        )

    # 4) Small glowing-white chipped ice facets on dome
    dr.polygon([(w * 0.53, h * 0.34), (w * 0.58, h * 0.37), (w * 0.55, h * 0.43)], fill=(224, 248, 255, 130))

    masked = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    masked.paste(overlay, (0, 0), a_mask)
    out.alpha_composite(masked)
    return out


def _cut_polygon_shard(src: Image.Image, poly_norm: list[tuple[float, float]], border_seg: list[tuple[float, float]]) -> Image.Image:
    w, h = src.size
    mask = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(mask)
    pts = [(x * w, y * h) for x, y in poly_norm]
    dr.polygon(pts, fill=255)
    shard = src.copy()
    shard.putalpha(ImageChops.multiply(src.getchannel("A"), mask))
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    bpts = [(x * w, y * h) for x, y in border_seg]
    od.line([(x + 1.5, y + 1.0) for x, y in bpts], fill=(224, 248, 255, 220), width=3, joint="curve")
    od.line(bpts, fill=(22, 34, 48, 255), width=4, joint="curve")
    masked = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    masked.paste(ov, (0, 0), shard.getchannel("A"))
    shard.alpha_composite(masked)
    bb = rc.alpha_bbox(shard)
    if bb:
        pad = 3
        shard = shard.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(w, bb[2] + pad), min(h, bb[3] + pad)))
    return shard


def _make_helmet_broken(dmg2_opened: Image.Image) -> Image.Image:
    """Split helmet_dmg2 into 3 exploding horned glacier-ice chunks + flying ice splinters."""
    s_left = _cut_polygon_shard(
        dmg2_opened,
        [(0.0, 0.14), (0.48, 0.24), (0.50, 0.56), (0.40, 0.72), (0.38, 1.0), (0.0, 1.0)],
        [(0.48, 0.24), (0.50, 0.56), (0.40, 0.72), (0.38, 1.0)],
    ).rotate(16, resample=rc.B, expand=True)

    s_right = _cut_polygon_shard(
        dmg2_opened,
        [(0.52, 0.0), (1.0, 0.0), (1.0, 1.0), (0.54, 1.0), (0.58, 0.62), (0.48, 0.42)],
        [(0.52, 0.0), (0.48, 0.42), (0.58, 0.62), (0.54, 1.0)],
    ).rotate(-14, resample=rc.B, expand=True)

    s_crown = _cut_polygon_shard(
        dmg2_opened,
        [(0.22, 0.18), (0.74, 0.16), (0.72, 0.48), (0.50, 0.52), (0.28, 0.46)],
        [(0.28, 0.46), (0.50, 0.52), (0.72, 0.48)],
    ).rotate(-8, resample=rc.B, expand=True)

    cw, ch = 264, 260
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    for shard, pos, scale in (
        (s_left, (14, 72), 0.74),
        (s_right, (112, 48), 0.74),
        (s_crown, (76, 12), 0.74),
    ):
        sw = max(1, int(round(shard.width * scale)))
        sh = max(1, int(round(shard.height * scale)))
        rs = shard.resize((sw, sh), rc.L)
        canvas.alpha_composite(rs, pos)

    dr = ImageDraw.Draw(canvas)
    chips = [
        ([(62, 48), (82, 34), (78, 56)], (152, 228, 252, 255)),
        ([(178, 34), (198, 46), (174, 58)], (196, 242, 255, 255)),
        ([(106, 196), (128, 206), (110, 222)], (118, 204, 240, 255)),
        ([(146, 212), (166, 196), (160, 220)], (196, 134, 62, 255)),
    ]
    for pts, col in chips:
        dr.polygon(pts, fill=col, outline=(22, 34, 48, 255), width=2)

    bb = rc.alpha_bbox(canvas)
    assert bb is not None
    pad = 6
    return canvas.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cw, bb[2] + pad), min(ch, bb[3] + pad)))


def _render_helmet_strip(parts: dict[str, Image.Image], out_path: Path) -> None:
    keys = ("helmet_intact", "helmet_dmg1", "helmet_dmg2", "helmet_broken")
    labels = ("完好双角冰盔 (intact)", "一阶冰裂 (dmg1)", "二阶断角 (dmg2)", "碎冰飞溅 (broken)")
    tw, th = 240, 270
    ov = Image.new("RGBA", (tw * 4, th + 48), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((14, 10), "冰甲守卫 · 新版维京双角冰盔 4 档损伤演进质检", font=rc.sys_font(20), fill=(235, 248, 240))
    for i, (k, lbl) in enumerate(zip(keys, labels)):
        x0, y0 = i * tw + 8, 46
        cw_t, ch_t = tw - 16, th - 36
        bg = Image.new("RGBA", (cw_t, ch_t), (68, 108, 62, 255))
        bd = ImageDraw.Draw(bg)
        for yy in range(0, ch_t, 16):
            for xx in range(0, cw_t, 16):
                if (xx // 16 + yy // 16) % 2 == 0:
                    bd.rectangle((xx, yy, min(cw_t - 1, xx + 15), min(ch_t - 1, yy + 15)), fill=(82, 124, 74, 255))
        sub = parts[k].copy()
        sub.thumbnail((cw_t - 12, ch_t - 12), rc.L)
        bg.alpha_composite(sub, ((cw_t - sub.width) // 2, (ch_t - sub.height) // 2))
        ov.alpha_composite(bg, (x0, y0))
        dr.text((x0 + 4, y0 + ch_t + 5), lbl, font=rc.sys_font(13), fill=(224, 246, 232))
    ov.convert("RGB").save(out_path, "PNG")


def main() -> int:
    ingest, bake12, _rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "frost_rime_guard_parts_source.png").convert("RGB")
    w, h = im.size
    row_splits = (0, 300, 576, h)
    col_splits = (0, 286, 572, 866, w)
    parts: dict[str, Image.Image] = {}

    for i, key in enumerate(ORDER):
        row, col = divmod(i, COLS)
        cell = im.crop((col_splits[col], row_splits[row], col_splits[col + 1], row_splits[row + 1]))
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = bake12.keep_main_component(cut)
        _check_border_clip(cut, key)

        cw, ch = cut.size
        if key == "frost_horn":
            n1 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.36), int(ch * 0.34), int(cw * 0.66), int(ch * 0.72),
                thr=236, sat_max=16, min_px=12, max_px=12000,
            )
            print(f"[HOLE] {key} bronze handle loop cleared={n1}")

        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((
            max(0, bb[0] - pad),
            max(0, bb[1] - pad),
            min(cw, bb[2] + pad),
            min(ch, bb[3] + pad),
        ))
        if key == "far_arm":
            cropped = rc.make_far_depth(cropped, brightness=0.86, contrast=0.94)
        elif key == "far_leg_boot":
            cropped = rc.make_far_depth(cropped, brightness=0.82, contrast=0.92)
        parts[key] = cropped

    # Derive dmg1 on exact intact canvas BEFORE opening face cavity so edges align 1:1
    dmg1_raw = _make_helmet_dmg1(parts["helmet_intact"])
    parts["helmet_intact"] = _punch_viking_face_opening(parts["helmet_intact"], is_dmg2=False)
    parts["helmet_dmg1"] = _punch_viking_face_opening(dmg1_raw, is_dmg2=False)
    parts["helmet_dmg2"] = _punch_viking_face_opening(parts["helmet_dmg2"], is_dmg2=True)
    parts["helmet_broken"] = _make_helmet_broken(parts["helmet_dmg2"])

    # Keep existing frost_breath.png for the warhorn frost blast!
    breath_path = pdir / "frost_breath.png"
    assert breath_path.exists(), f"Missing preserved VFX: {breath_path}"
    parts["frost_breath"] = Image.open(breath_path).convert("RGBA")

    stale_shield = pdir / "ice_shield.png"
    if stale_shield.exists():
        stale_shield.unlink()

    for k, img in parts.items():
        if k != "frost_breath":
            img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    overview_path = HERE / "frost_rime_guard_components.png"
    rc.render_components_overview(
        f"冰甲守卫 (frost_rime_guard) · 维京双角号角 Boss · {len(parts)} 件组件",
        parts,
        overview_path,
    )
    helmet_strip_path = HERE / "frost_rime_guard_helmets.png"
    _render_helmet_strip(parts, helmet_strip_path)
    if ARTIFACT_DIR.exists():
        shutil.copy2(overview_path, ARTIFACT_OVERVIEW)
        shutil.copy2(helmet_strip_path, ARTIFACT_HELMETS)
        print(f"[COPY] {ARTIFACT_OVERVIEW}")
        print(f"[COPY] {ARTIFACT_HELMETS}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
