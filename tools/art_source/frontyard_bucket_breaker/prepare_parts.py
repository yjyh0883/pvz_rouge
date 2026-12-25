#!/usr/bin/env python3
"""Cut out the 4x3 (12-piece) frontyard_bucket_breaker Boss parts sheet and derive dmg1/broken helmet art."""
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
    "hips", "far_leg_boot", "near_leg_boot", "pauldron_near",
    "helmet_intact", "helmet_dmg2", "breach_door", "near_arm_stump",
)
ARTIFACT_DIR = Path(r"C:\Users\乖奇熊\.gemini\antigravity\brain\6c8eaaab-382d-48f1-a792-1d3b1fa1dbd6")
ARTIFACT_OVERVIEW = ARTIFACT_DIR / "frontyard_bucket_breaker_components.png"
ARTIFACT_HELMETS = ARTIFACT_DIR / "frontyard_bucket_breaker_helmets.png"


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


def _make_helmet_dmg1(intact: Image.Image) -> Image.Image:
    """Derive Tier-1 dented/cracked helmet on the EXACT same canvas as helmet_intact."""
    w, h = intact.size
    a_mask = intact.getchannel("A")
    out = ImageEnhance.Brightness(intact.convert("RGB")).enhance(0.95).convert("RGBA")
    out.putalpha(a_mask)

    overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(overlay)

    # 1) Localized dented steel impact crater on upper-left rim & hazard stripe
    crater = [
        (w * 0.25, h * 0.34), (w * 0.34, h * 0.39), (w * 0.42, h * 0.35),
        (w * 0.45, h * 0.42), (w * 0.36, h * 0.47), (w * 0.26, h * 0.43),
    ]
    dr.polygon(crater, fill=(44, 48, 56, 130))
    dr.line([(w * 0.25, h * 0.34), (w * 0.34, h * 0.39), (w * 0.42, h * 0.35)], fill=(22, 20, 18, 255), width=3, joint="curve")
    dr.line([(w * 0.27, h * 0.38), (w * 0.35, h * 0.42), (w * 0.41, h * 0.38)], fill=(198, 212, 226, 165), width=2, joint="curve")

    # 2) Subtle jagged steel fracture radiating from dent (clipped inside helmet body)
    for seg in (
        [(0.34, 0.39), (0.39, 0.47), (0.35, 0.54)],
        [(0.39, 0.47), (0.49, 0.50), (0.55, 0.45)],
        [(0.62, 0.39), (0.58, 0.47), (0.64, 0.53)],
    ):
        pts = [(x * w, y * h) for x, y in seg]
        dr.line([(x + 1.2, y + 1.0) for x, y in pts], fill=(210, 222, 234, 155), width=2, joint="curve")
        dr.line(pts, fill=(24, 22, 20, 245), width=3, joint="curve")

    # 3) Crisp spider cracks strictly inside front armored visor glass
    visor_segs = (
        [(0.22, 0.65), (0.31, 0.70), (0.40, 0.67), (0.47, 0.75)],
        [(0.31, 0.70), (0.28, 0.79)],
        [(0.40, 0.67), (0.44, 0.63)],
    )
    for seg in visor_segs:
        pts = [(x * w, y * h) for x, y in seg]
        dr.line([(x + 1.0, y + 1.0) for x, y in pts], fill=(224, 238, 250, 175), width=2, joint="curve")
        dr.line(pts, fill=(22, 20, 18, 250), width=2, joint="curve")

    # 4) Paint scuffs / chipped metal specks on yellow-black hazard stripe
    for cx, cy, rx, ry in [(0.49, 0.42, 0.030, 0.014), (0.60, 0.38, 0.024, 0.012), (0.43, 0.49, 0.019, 0.012)]:
        dr.ellipse(
            (w * (cx - rx), h * (cy - ry), w * (cx + rx), h * (cy + ry)),
            fill=(62, 66, 72, 210), outline=(26, 24, 22, 210), width=2,
        )

    # 5) Fine crack inside the glowing amber-red warning beacon glass
    dr.line([(w * 0.46, h * 0.10), (w * 0.50, h * 0.15), (w * 0.48, h * 0.21)], fill=(42, 18, 10, 225), width=2)

    # Strict alpha mask so strokes never bleed outside helmet silhouette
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
    # Paint crisp comic ink fracture edge clipped to original silhouette
    ov = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    bpts = [(x * w, y * h) for x, y in border_seg]
    od.line([(x + 1.5, y + 1.0) for x, y in bpts], fill=(205, 216, 228, 200), width=3, joint="curve")
    od.line(bpts, fill=(20, 18, 16, 255), width=4, joint="curve")
    masked = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    masked.paste(ov, (0, 0), shard.getchannel("A"))
    shard.alpha_composite(masked)
    bb = rc.alpha_bbox(shard)
    if bb:
        pad = 3
        shard = shard.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(w, bb[2] + pad), min(h, bb[3] + pad)))
    return shard


def _make_helmet_broken(dmg2: Image.Image) -> Image.Image:
    """Split helmet_dmg2 into 3 tighter exploding jagged shards + irregular flying chips."""
    s_left = _cut_polygon_shard(
        dmg2,
        [(0.0, 0.28), (0.52, 0.25), (0.56, 0.42), (0.44, 0.56), (0.50, 0.72), (0.36, 1.0), (0.0, 1.0)],
        [(0.52, 0.25), (0.56, 0.42), (0.44, 0.56), (0.50, 0.72), (0.36, 1.0)],
    ).rotate(14, resample=rc.B, expand=True)

    s_right = _cut_polygon_shard(
        dmg2,
        [(0.49, 0.24), (1.0, 0.24), (1.0, 1.0), (0.40, 1.0), (0.52, 0.72), (0.44, 0.56), (0.56, 0.42)],
        [(0.49, 0.24), (0.56, 0.42), (0.44, 0.56), (0.52, 0.72), (0.40, 1.0)],
    ).rotate(-15, resample=rc.B, expand=True)

    s_top = _cut_polygon_shard(
        dmg2,
        [(0.20, 0.0), (0.80, 0.0), (0.82, 0.31), (0.55, 0.36), (0.36, 0.29), (0.18, 0.32)],
        [(0.18, 0.32), (0.36, 0.29), (0.55, 0.36), (0.82, 0.31)],
    ).rotate(-10, resample=rc.B, expand=True)

    cw, ch = 260, 260
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    for shard, pos, scale in (
        (s_left, (24, 80), 0.78),
        (s_right, (108, 72), 0.76),
        (s_top, (86, 14), 0.78),
    ):
        sw = max(1, int(round(shard.width * scale)))
        sh = max(1, int(round(shard.height * scale)))
        rs = shard.resize((sw, sh), rc.L)
        canvas.alpha_composite(rs, pos)

    dr = ImageDraw.Draw(canvas)
    chips = [
        ([(74, 52), (88, 45), (90, 56), (80, 62)], (96, 108, 120, 255)),
        ([(176, 52), (190, 58), (186, 68), (173, 64)], (236, 188, 28, 255)),
        ([(116, 194), (132, 202), (126, 214), (112, 206)], (82, 92, 104, 255)),
        ([(148, 212), (160, 206), (162, 218), (150, 220)], (218, 168, 26, 255)),
    ]
    for pts, col in chips:
        dr.polygon(pts, fill=col, outline=(22, 20, 18, 255), width=2)

    bb = rc.alpha_bbox(canvas)
    assert bb is not None
    pad = 6
    return canvas.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cw, bb[2] + pad), min(ch, bb[3] + pad)))


def _render_helmet_strip(parts: dict[str, Image.Image], out_path: Path) -> None:
    keys = ("helmet_intact", "helmet_dmg1", "helmet_dmg2", "helmet_broken")
    labels = ("完好重桶盔 (intact)", "一阶裂凹 (dmg1)", "二阶重损 (dmg2)", "碎裂飞溅 (broken)")
    tw, th = 240, 270
    ov = Image.new("RGBA", (tw * 4, th + 48), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((14, 10), "铁桶破阵手 · 新版重桶盔 4 档损伤演进质检", font=rc.sys_font(20), fill=(235, 248, 240))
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


def _punch_intact_visor(im: Image.Image) -> Image.Image:
    """Cut out the recessed visor glass window (keeping thick steel frame intact) so eyes shine through."""
    out = im.copy()
    w, h = out.size
    a = out.getchannel("A")
    hole = Image.new("L", (w, h), 255)
    dr = ImageDraw.Draw(hole)
    # Tight polygon strictly inside the front recessed steel bezel (measured y=166..190, x=38..126)
    dr.polygon([(38, 165), (126, 168), (128, 190), (39, 187)], fill=0)
    out.putalpha(ImageChops.multiply(a, hole))
    return out


def _punch_dmg2_visor(im: Image.Image) -> Image.Image:
    """Punch dark interior shadow pixels inside the smashed visor cavity while keeping jagged rims."""
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(154, min(h, 190)):
        for x in range(42, min(w, 134)):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            # Only punch deep charcoal/slate interior cavity pixels, preserving bright torn steel edges
            if max(r, g, b) < 92:
                # Keep a 2px safety margin inside outer bevel on left/right edges
                if 44 <= x <= 130 and 157 <= y <= 185:
                    px[x, y] = (0, 0, 0, 0)
    return out


def _make_riot_baton() -> Image.Image:
    """Draw a 4x supersampled PvZ1-styled heavy tactical riot police baton pointing LEFT."""
    cw, ch = 512, 168
    im = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    ink = (22, 20, 18, 255)
    cy = ch // 2

    # 1) Tactical wrist lanyard loop behind butt pommel (closed clean strap loop)
    lanyard_pts = [(450, cy - 10), (478, cy - 12), (496, cy + 8), (492, cy + 32), (470, cy + 36), (450, cy + 14)]
    dr.line(lanyard_pts + [lanyard_pts[0]], fill=ink, width=14, joint="curve")
    dr.line(lanyard_pts + [lanyard_pts[0]], fill=(84, 68, 56, 255), width=6, joint="curve")

    # 2) Main heavy rubberized baton shaft (left u=0.05..0.60 -> x=28..308)
    shaft_pts = [(46, cy - 26), (308, cy - 22), (308, cy + 22), (46, cy + 26)]
    dr.polygon(shaft_pts, fill=(44, 50, 60, 255))
    # Lower shadow band & upper glossy cel-highlight
    dr.polygon([(46, cy + 6), (308, cy + 6), (308, cy + 22), (46, cy + 26)], fill=(28, 32, 39, 255))
    dr.polygon([(52, cy - 21), (300, cy - 18), (300, cy - 8), (52, cy - 9)], fill=(86, 98, 114, 255))
    dr.line([(68, cy - 15), (268, cy - 13)], fill=(140, 156, 176, 170), width=4)

    # Rounded gunmetal steel impact tip cap (smooth domed left tip)
    dr.ellipse((14, cy - 30, 82, cy + 30), fill=(92, 102, 116, 255))
    dr.ellipse((18, cy - 26, 78, cy + 10), fill=(132, 146, 162, 255))
    dr.ellipse((20, cy + 2, 76, cy + 26), fill=(58, 66, 76, 255))
    dr.arc((24, cy - 22, 62, cy + 16), start=190, end=310, fill=(214, 228, 242, 225), width=4)
    dr.ellipse((14, cy - 30, 82, cy + 30), outline=ink, width=7)
    dr.line([(66, cy - 24), (66, cy + 24)], fill=ink, width=6)

    # Steel reinforcing rings along barrel (gunmetal + rivet accents)
    for rx0, rx1 in ((98, 124), (214, 238)):
        dr.rounded_rectangle((rx0, cy - 29, rx1, cy + 29), radius=5, fill=(104, 116, 130, 255), outline=ink, width=6)
        dr.rectangle((rx0 + 5, cy - 22, rx1 - 5, cy - 8), fill=(154, 168, 184, 255))
        dr.rectangle((rx0 + 5, cy + 8, rx1 - 5, cy + 22), fill=(62, 70, 82, 255))
        dr.ellipse((rx0 + 9, cy - 4, rx0 + 17, cy + 4), fill=(198, 210, 222, 255), outline=ink, width=2)

    # Small yellow-black diagonal hazard stripe collar near guard (ties to Boss armor!)
    hz_x0, hz_x1 = 246, 294
    hz_box = Image.new("RGBA", (hz_x1 - hz_x0, 44), (242, 194, 26, 255))
    hd = ImageDraw.Draw(hz_box)
    for sx in range(-44, 60, 22):
        hd.polygon([(sx, 44), (sx + 10, 44), (sx + 28, 0), (sx + 18, 0)], fill=(28, 26, 24, 255))
    hd.rectangle((0, 28, hz_box.width, 44), fill=(0, 0, 0, 58))
    im.alpha_composite(hz_box, (hz_x0, cy - 22))
    dr.rectangle((hz_x0, cy - 22, hz_x1, cy + 22), outline=ink, width=5)

    # Outer barrel ink outline + battle scuff scratches
    dr.polygon(shaft_pts, outline=ink, width=7)
    dr.line([(146, cy - 10), (162, cy + 2)], fill=(142, 154, 168, 210), width=3)
    dr.line([(174, cy + 8), (186, cy + 14)], fill=(130, 140, 152, 190), width=3)

    # 3) Ribbed tactical grip (inside clenched fist behind near_arm)
    dr.rounded_rectangle((328, cy - 21, 434, cy + 21), radius=7, fill=(46, 48, 54, 255), outline=ink, width=6)
    dr.rectangle((334, cy - 15, 428, cy - 6), fill=(76, 82, 92, 255))
    for gx in range(344, 426, 16):
        dr.line([(gx, cy - 18), (gx, cy + 18)], fill=ink, width=5)
        dr.line([(gx + 4, cy - 14), (gx + 4, cy + 14)], fill=(90, 96, 108, 175), width=2)

    # 4) Heavy round-edged steel-and-rubber handguard flange (ahead of thumb/index)
    dr.rounded_rectangle((298, cy - 42, 332, cy + 42), radius=10, fill=(72, 80, 92, 255), outline=ink, width=7)
    dr.rounded_rectangle((306, cy - 35, 322, cy - 8), radius=4, fill=(132, 144, 158, 255))
    dr.rounded_rectangle((306, cy + 12, 324, cy + 35), radius=4, fill=(42, 48, 56, 255))

    # 5) Beveled gunmetal butt pommel cap (right end, exits pinky side)
    dr.rounded_rectangle((424, cy - 26, 458, cy + 26), radius=8, fill=(96, 108, 122, 255), outline=ink, width=7)
    dr.rectangle((431, cy - 19, 449, cy - 6), fill=(154, 168, 184, 255))
    dr.rectangle((431, cy + 8, 449, cy + 19), fill=(58, 66, 76, 255))

    bb = rc.alpha_bbox(im)
    assert bb is not None
    pad = 8
    im = im.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cw, bb[2] + pad), min(ch, bb[3] + pad)))
    return im.resize((max(1, im.width // 2), max(1, im.height // 2)), rc.L)


def main() -> int:
    ingest, bake12, _rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "frontyard_bucket_breaker_parts_source.png").convert("RGB")
    w, h = im.size
    row_splits = (0, 300, 576, h)
    parts: dict[str, Image.Image] = {}

    for i, key in enumerate(ORDER):
        row, col = divmod(i, COLS)
        cell = im.crop((w * col // COLS, row_splits[row], w * (col + 1) // COLS, row_splits[row + 1]))
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = bake12.keep_main_component(cut)
        _check_border_clip(cut, key)

        cw, ch = cut.size
        if key == "helmet_intact":
            n1 = rc.punch_white_holes_in_region(
                cut, 0, int(ch * 0.36), int(cw * 0.24), int(ch * 0.78),
                thr=236, sat_max=16, min_px=12, max_px=14000,
            )
            n2 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.72), int(ch * 0.34), cw, int(ch * 0.72),
                thr=236, sat_max=16, min_px=12, max_px=14000,
            )
            print(f"[HOLE] {key} bail loops cleared=({n1}, {n2})")
        elif key == "helmet_dmg2":
            n1 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.14), int(ch * 0.50), int(cw * 0.86), int(ch * 0.96),
                thr=236, sat_max=16, min_px=12, max_px=18000,
            )
            n2 = rc.punch_white_holes_in_region(
                cut, 0, int(ch * 0.42), int(cw * 0.28), int(ch * 0.90),
                thr=236, sat_max=16, min_px=12, max_px=14000,
            )
            n3 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.72), int(ch * 0.34), cw, int(ch * 0.82),
                thr=236, sat_max=16, min_px=12, max_px=14000,
            )
            print(f"[HOLE] {key} gaps cleared=({n1}, {n2}, {n3})")
        elif key == "breach_door":
            n1 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.68), int(ch * 0.30), int(cw * 0.96), int(ch * 0.68),
                thr=236, sat_max=16, min_px=10, max_px=8000,
            )
            print(f"[HOLE] {key} grab handle loop cleared={n1}")
        elif key == "far_arm":
            n1 = rc.punch_white_holes_in_region(
                cut, int(cw * 0.24), int(ch * 0.20), int(cw * 0.84), int(ch * 0.88),
                thr=236, sat_max=16, min_px=8, max_px=4000,
            )
            print(f"[HOLE] {key} chain gaps cleared={n1}")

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

    # Punch see-through armored visor openings so Boss eyes glare through all 3 armored stages
    parts["helmet_dmg1"] = _make_helmet_dmg1(parts["helmet_intact"])
    parts["helmet_broken"] = _make_helmet_broken(parts["helmet_dmg2"])
    parts["helmet_intact"] = _punch_intact_visor(parts["helmet_intact"])
    parts["helmet_dmg1"] = _punch_intact_visor(parts["helmet_dmg1"])
    parts["helmet_dmg2"] = _punch_dmg2_visor(parts["helmet_dmg2"])
    parts["riot_baton"] = _make_riot_baton()

    stale_strip_out = pdir / "helmet_dmg2_strip.png"
    if stale_strip_out.exists():
        stale_strip_out.unlink()

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    overview_path = HERE / "frontyard_bucket_breaker_components.png"
    rc.render_components_overview(
        f"铁桶破阵手 (frontyard_bucket_breaker) · 防盗门 Boss 版 · {len(parts)} 件组件",
        parts,
        overview_path,
    )
    helmet_strip_path = HERE / "frontyard_bucket_breaker_helmets.png"
    _render_helmet_strip(parts, helmet_strip_path)
    if ARTIFACT_DIR.exists():
        shutil.copy2(overview_path, ARTIFACT_OVERVIEW)
        shutil.copy2(helmet_strip_path, ARTIFACT_HELMETS)
        print(f"[COPY] {ARTIFACT_HELMETS}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
