#!/usr/bin/env python3
"""2 株特色植物（sundial_bloom / tidal_snapper）高质量去白底抠图、待机帧与种子卡图入库脚本。

输入（不入 Git，位于 tmp/ 下）：
  tmp/素材合集/gemini/inbox/plants_featured/{sundial_bloom,tidal_snapper}.jpg
输出：
  assets/generated_raw/plants_featured_batch/*         原始图归档（不入 Git）
  assets/plants/<plant_id>/frame_00.png..frame_07.png  80x80 RGBA 待机动画帧
  assets/cards/card_<plant_id>.png                     100x140 RGBA PvZ1 种子卡图
  <scratch>/featured_plants_cutout_qa.png              边缘/尺寸/卡图视觉验收拼图
"""
from __future__ import annotations

import math
import shutil
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
INBOX = ROOT / "tmp" / "素材合集" / "gemini" / "inbox" / "plants_featured"
RAW_ARCHIVE = ROOT / "assets" / "generated_raw" / "plants_featured_batch"
OUT_PLANTS = ROOT / "assets" / "plants"
OUT_CARDS = ROOT / "assets" / "cards"
CARD_TEMPLATE = OUT_CARDS / "card_explode_o_nut.png"
QA_PREVIEW = Path(
    r"C:\Users\乖奇熊\.gemini\antigravity\brain\82da1579-8c3e-4e52-84b0-dcd77fd6ad59\scratch\featured_plants_cutout_qa.png"
)

# (plant_id, max_w, max_h, bottom_pad, sway_px, squash_amp, card_pad)
PLANTS = [
    ("sundial_bloom", 72, 76, 2, 2.2, 0.032, 3),
    ("tidal_snapper", 74, 62, 4, 1.4, 0.028, 3),
]

NUM_IDLE_FRAMES = 8


def remove_white_bg_hires(
    im: Image.Image,
    threshold: int = 224,
    sat_max: int = 30,
    clean_enclosed_white: bool = False,
) -> tuple[Image.Image, list[tuple[int, int, int, int]]]:
    """Full-res edge-seeded BFS white removal + optional enclosed white pocket cleanup + de-fringe."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    corners = [
        px[min(4, w - 1), min(4, h - 1)][:3],
        px[max(0, w - 5), min(4, h - 1)][:3],
        px[min(4, w - 1), max(0, h - 5)][:3],
        px[max(0, w - 5), max(0, h - 5)][:3],
    ]
    bg_r = sorted(c[0] for c in corners)[1]
    bg_g = sorted(c[1] for c in corners)[1]
    bg_b = sorted(c[2] for c in corners)[1]
    eff_thresh = min(threshold, min(bg_r, bg_g, bg_b) - 24)

    def is_bg_candidate(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 10:
            return True
        mx = max(r, g, b)
        mn = min(r, g, b)
        dist = max(abs(r - bg_r), abs(g - bg_g), abs(b - bg_b))
        return dist <= 34 and mn >= eff_thresh and (mx - mn) <= sat_max

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_candidate(x, y):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if is_bg_candidate(x, y):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx] and is_bg_candidate(nx, ny):
                    visited[nidx] = 1
                    q.append((nx, ny))

    removed_pockets: list[tuple[int, int, int, int]] = []
    if clean_enclosed_white:
        # Remove enclosed pure-white background gaps (e.g., between petals/leaves),
        # while strictly protecting the face/eyes central box.
        hole_vis = bytearray(w * h)
        face_x0, face_x1 = int(w * 0.25), int(w * 0.78)
        face_y0, face_y1 = int(h * 0.22), int(h * 0.62)

        def is_pure_bg_white(x: int, y: int) -> bool:
            r, g, b, a = px[x, y]
            if a < 200:
                return False
            return min(r, g, b) >= 242 and (max(r, g, b) - min(r, g, b)) <= 12

        for sy in range(1, h - 1):
            for sx in range(1, w - 1):
                sidx = sy * w + sx
                if hole_vis[sidx] or not is_pure_bg_white(sx, sy):
                    continue
                hq: deque[tuple[int, int]] = deque([(sx, sy)])
                hole_vis[sidx] = 1
                comp: list[tuple[int, int]] = []
                min_x, max_x, min_y, max_y = sx, sx, sy, sy
                while hq:
                    cx, cy = hq.popleft()
                    comp.append((cx, cy))
                    if cx < min_x:
                        min_x = cx
                    if cx > max_x:
                        max_x = cx
                    if cy < min_y:
                        min_y = cy
                    if cy > max_y:
                        max_y = cy
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h:
                            nidx = ny * w + nx
                            if not hole_vis[nidx] and is_pure_bg_white(nx, ny):
                                hole_vis[nidx] = 1
                                hq.append((nx, ny))
                area = len(comp)
                cx_avg = (min_x + max_x) * 0.5
                cy_avg = (min_y + max_y) * 0.5
                in_face = (face_x0 <= cx_avg <= face_x1) and (face_y0 <= cy_avg <= face_y1)
                if (not in_face) and (250 <= area <= 12000):
                    for px_x, px_y in comp:
                        px[px_x, px_y] = (0, 0, 0, 0)
                    removed_pockets.append((min_x, min_y, max_x, max_y))

    # 2 passes of conservative outer-edge de-fringe to remove white halo on dark lawns.
    for _pass in range(2):
        to_clear: list[tuple[int, int]] = []
        to_soften: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                touches_transparent = (
                    px[x - 1, y][3] == 0
                    or px[x + 1, y][3] == 0
                    or px[x, y - 1][3] == 0
                    or px[x, y + 1][3] == 0
                )
                if not touches_transparent:
                    continue
                mx = max(r, g, b)
                mn = min(r, g, b)
                sat = mx - mn
                if mn >= 205 and sat <= 28:
                    to_clear.append((x, y))
                elif mn >= 170 and sat <= 30:
                    # Darken/attenuate outer light anti-alias fringe so it blends cleanly on night lawns.
                    factor = 0.45
                    to_soften.append((x, y, (int(r * factor), int(g * factor), int(b * factor), int(a * 0.55))))
        for x, y in to_clear:
            px[x, y] = (0, 0, 0, 0)
        for x, y, col in to_soften:
            px[x, y] = col

    return rgba, removed_pockets


def make_idle_frame(
    cropped: Image.Image,
    canvas_size: tuple[int, int],
    max_w: int,
    max_h: int,
    bottom_pad: int,
    sx: float,
    sy: float,
    shear_x: float,
) -> Image.Image:
    """Place a cropped high-res RGBA cutout onto an 80x80 frame with subtle bottom-anchored squash/sway."""
    cw, ch = cropped.size
    base_sc = min(max_w / float(cw), max_h / float(ch))
    tw, th = canvas_size

    if abs(sx - 1.0) < 1e-6 and abs(sy - 1.0) < 1e-6 and abs(shear_x) < 1e-6:
        nw = max(1, int(round(cw * base_sc)))
        nh = max(1, int(round(ch * base_sc)))
        resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
        out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        ox = (tw - nw) // 2
        oy = th - bottom_pad - nh
        out.alpha_composite(resized, (ox, oy))
        return out

    # Supersample at 4x (320x320) for crisp vector-like affine animation resampling.
    ss = 4
    sw, sh = tw * ss, th * ss
    nw = max(1, int(round(cw * base_sc * ss)))
    nh = max(1, int(round(ch * base_sc * ss)))
    pad_b = bottom_pad * ss
    base_layer = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    hi = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    base_layer.alpha_composite(hi, ((sw - nw) // 2, sh - pad_b - nh))

    # Bottom-anchor coordinates: (ax, ay) = bottom-center of plant sprite.
    ax = sw * 0.5
    ay = float(sh - pad_b)
    # Inverse affine matrix mapping output (x, y) -> input (ix, iy):
    # Forward: x' = ax + sx * (x - ax) + shear_x * (y - ay)
    #          y' = ay + sy * (y - ay)
    inv_sy = 1.0 / sy
    inv_sx = 1.0 / sx
    a_coef = inv_sx
    b_coef = -shear_x * inv_sx * inv_sy
    c_coef = ax - a_coef * ax - b_coef * ay
    d_coef = 0.0
    e_coef = inv_sy
    f_coef = ay - e_coef * ay
    warped = base_layer.transform(
        (sw, sh),
        Image.Transform.AFFINE,
        (a_coef, b_coef, c_coef, d_coef, e_coef, f_coef),
        resample=Image.Resampling.BICUBIC,
    )
    return warped.resize((tw, th), Image.Resampling.LANCZOS)


def build_card_texture(cropped: Image.Image, template_path: Path, pad: int) -> Image.Image:
    """Build a 100x140 PvZ1 seed packet card reusing the exact border/header/sun-box from card_explode_o_nut."""
    base = Image.open(template_path).convert("RGBA")
    if base.size != (100, 140):
        base = base.resize((100, 140), Image.Resampling.LANCZOS)

    # Inner illustration window inside the green frame of card_explode_o_nut.png (100x140).
    # Verified from template pixels: y=17..102 is the window (y=103 starts the clean green border).
    x0, y0, x1, y1 = 8, 17, 92, 103
    win_w = x1 - x0
    win_h = y1 - y0
    draw = ImageDraw.Draw(base)
    # Repaint a clean PvZ1 daytime sky-to-lawn soft vertical gradient inside the window.
    for row in range(win_h):
        t = row / float(max(1, win_h - 1))
        if t < 0.35:
            u = t / 0.35
            r = int(round(170 + (226 - 170) * u))
            g = int(round(226 + (242 - 226) * u))
            b = int(round(240 + (214 - 240) * u))
        elif t < 0.72:
            u = (t - 0.35) / 0.37
            r = int(round(226 + (176 - 226) * u))
            g = int(round(242 + (216 - 242) * u))
            b = int(round(214 + (146 - 214) * u))
        else:
            u = (t - 0.72) / 0.28
            r = int(round(176 + (136 - 176) * u))
            g = int(round(216 + (192 - 216) * u))
            b = int(round(146 + (98 - 146) * u))
        draw.line([(x0, y0 + row), (x1 - 1, y0 + row)], fill=(r, g, b, 255))

    # Subtle diagonal sun ray accent matching original seed packet cards.
    ray = Image.new("RGBA", (win_w, win_h), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ray)
    rd.polygon([(0, 0), (34, 0), (14, win_h), (0, win_h)], fill=(255, 250, 200, 38))
    rd.polygon([(46, 0), (64, 0), (36, win_h), (18, win_h)], fill=(255, 250, 200, 24))
    base.alpha_composite(ray, (x0, y0))

    # Fit plant cutout cleanly inside window.
    cw, ch = cropped.size
    inner_w = max(1, win_w - pad * 2)
    inner_h = max(1, win_h - pad * 2)
    sc = min(inner_w / float(cw), inner_h / float(ch))
    nw = max(1, int(round(cw * sc)))
    nh = max(1, int(round(ch * sc)))
    art = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    px_x = x0 + (win_w - nw) // 2
    px_y = y0 + (win_h - nh) // 2 + 1
    base.alpha_composite(art, (px_x, px_y))

    # Subtle inner green bezel stroke to keep crisp separation from card border.
    draw.rectangle([x0, y0, x1 - 1, y1 - 1], outline=(82, 146, 72, 255), width=1)
    return base


def make_checkerboard(w: int, h: int, cell: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (72, 76, 84, 255))
    d = ImageDraw.Draw(bg)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 0:
                d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(116, 122, 134, 255))
    return bg


def build_qa_sheet(
    portraits: dict[str, Image.Image],
    cards: dict[str, Image.Image],
) -> None:
    """Build a visual QA contact sheet: 4x checkerboard edges, 2x dark-lawn lineup vs PvZ1 refs, and cards."""
    QA_PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    sheet_w, sheet_h = 1040, 820
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (28, 32, 38, 255))
    draw = ImageDraw.Draw(sheet)

    # Row 1: 4x zoomed cutouts on checkerboard (320x320 each)
    draw.text((24, 14), "Row 1: 4x Cutout Edge QA (80x80 -> 320x320 on checkerboard)", fill=(240, 244, 250, 255))
    for i, pid in enumerate(["sundial_bloom", "tidal_snapper"]):
        ox = 24 + i * 356
        oy = 40
        ck = make_checkerboard(320, 320, 16)
        zoom = portraits[pid].resize((320, 320), Image.Resampling.NEAREST)
        ck.alpha_composite(zoom, (0, 0))
        sheet.alpha_composite(ck, (ox, oy))
        draw.rectangle([ox, oy, ox + 319, oy + 319], outline=(160, 175, 195, 255), width=2)
        draw.text((ox + 8, oy + 324), pid, fill=(220, 232, 245, 255))

    # Cards on right side of Row 1
    draw.text((740, 14), "Seed Packets (100x140)", fill=(240, 244, 250, 255))
    card_refs = [
        ("card_sundial_bloom", cards["sundial_bloom"]),
        ("card_tidal_snapper", cards["tidal_snapper"]),
        ("ref_explode_o_nut", Image.open(CARD_TEMPLATE).convert("RGBA")),
    ]
    for i, (label, cim) in enumerate(card_refs):
        cx = 740 + (i % 2) * 124
        cy = 42 + (i // 2) * 168
        sheet.alpha_composite(cim, (cx, cy))
        draw.text((cx, cy + 144), label, fill=(210, 224, 238, 255))

    # Row 2: 2x Scale & White-Halo QA on dark night lawn band vs original PvZ1 plants
    draw.text((24, 412), "Row 2: 2x Scale & Halo Check on Dark Night Lawn vs Authentic PvZ1 Sprites", fill=(240, 244, 250, 255))
    band_w, band_h = 992, 180
    lawn_dark = Image.new("RGBA", (band_w, band_h), (24, 38, 28, 255))
    ld = ImageDraw.Draw(lawn_dark)
    ld.line([(0, 152), (band_w, 152)], fill=(255, 92, 92, 220), width=2)
    lineup = [
        ("sunflower", Image.open(OUT_PLANTS / "sunflower" / "frame_00.png").convert("RGBA")),
        ("sundial_bloom", portraits["sundial_bloom"]),
        ("peashooter", Image.open(OUT_PLANTS / "peashooter" / "frame_00.png").convert("RGBA")),
        ("lily_pad", Image.open(OUT_PLANTS / "lily_pad" / "frame_00.png").convert("RGBA")),
        ("tidal_snapper", portraits["tidal_snapper"]),
        ("cattail", Image.open(OUT_PLANTS / "cattail" / "frame_00.png").convert("RGBA")),
    ]
    for i, (name, im) in enumerate(lineup):
        zw, zh = im.width * 2, im.height * 2
        z = im.resize((zw, zh), Image.Resampling.NEAREST)
        x = 20 + i * 162 + (140 - zw) // 2
        y = 156 - zh
        lawn_dark.alpha_composite(z, (x, y))
        ld.text((28 + i * 162, 158), f"{name} {im.width}x{im.height}", fill=(220, 236, 220, 255))
    sheet.alpha_composite(lawn_dark, (24, 438))

    # Row 3: 2x Scale & Contrast Check on Day Lawn Green
    draw.text((24, 628), "Row 3: 2x Scale Check on Bright Day Lawn Green", fill=(240, 244, 250, 255))
    lawn_day = Image.new("RGBA", (band_w, 170), (104, 166, 62, 255))
    ld2 = ImageDraw.Draw(lawn_day)
    ld2.line([(0, 146), (band_w, 146)], fill=(255, 220, 110, 220), width=1)
    for i, (name, im) in enumerate(lineup):
        zw, zh = im.width * 2, im.height * 2
        z = im.resize((zw, zh), Image.Resampling.NEAREST)
        x = 20 + i * 162 + (140 - zw) // 2
        y = 150 - zh
        lawn_day.alpha_composite(z, (x, y))
    sheet.alpha_composite(lawn_day, (24, 648))

    sheet.save(QA_PREVIEW, "PNG")


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass

    RAW_ARCHIVE.mkdir(parents=True, exist_ok=True)
    OUT_CARDS.mkdir(parents=True, exist_ok=True)

    portraits: dict[str, Image.Image] = {}
    cards: dict[str, Image.Image] = {}

    for plant_id, max_w, max_h, bottom_pad, sway_px, squash_amp, card_pad in PLANTS:
        src = INBOX / f"{plant_id}.jpg"
        if not src.exists():
            raise FileNotFoundError(f"Missing source image: {src}")
        shutil.copy2(src, RAW_ARCHIVE / f"{plant_id}.jpg")

        raw_im = Image.open(src)
        cut, pockets = remove_white_bg_hires(
            raw_im,
            threshold=224,
            sat_max=30,
            clean_enclosed_white=(plant_id == "sundial_bloom"),
        )
        bb = cut.getbbox()
        if bb is None:
            raise ValueError(f"Empty cutout bbox for {plant_id}")
        cropped = cut.crop(bb)

        pdir = OUT_PLANTS / plant_id
        pdir.mkdir(parents=True, exist_ok=True)
        for old_png in pdir.glob("frame_*.png"):
            old_png.unlink()

        for fi in range(NUM_IDLE_FRAMES):
            if fi == 0:
                sx, sy, shear = 1.0, 1.0, 0.0
            else:
                phase = (fi / float(NUM_IDLE_FRAMES)) * math.tau
                wave = math.sin(phase)
                sy = 1.0 + squash_amp * wave
                sx = 1.0 - (squash_amp * 0.65) * wave
                # shear_x in supersampled space maps small pixel sway at top edge
                shear = (sway_px * 4.0 / float(max(1, max_h * 4))) * math.sin(phase - 0.35)
            frame = make_idle_frame(cropped, (80, 80), max_w, max_h, bottom_pad, sx, sy, shear)
            frame.save(pdir / f"frame_{fi:02d}.png", "PNG")
            if fi == 0:
                portraits[plant_id] = frame

        card = build_card_texture(cropped, CARD_TEMPLATE, card_pad)
        card.save(OUT_CARDS / f"card_{plant_id}.png", "PNG")
        cards[plant_id] = card

        f0_bb = portraits[plant_id].getbbox()
        print(
            f"[OK] {plant_id}: raw={raw_im.size} crop={cropped.size} pockets_removed={len(pockets)} "
            f"frame0_bbox={f0_bb} frames={NUM_IDLE_FRAMES} card={card.size}"
        )

    build_qa_sheet(portraits, cards)
    print(f"[QA] Saved preview sheet: {QA_PREVIEW}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
