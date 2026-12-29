"""Process PvZ1-style grave damage, rubble, and debris shard sprites into dirt-mound-locked PNGs.

Modes:
  1. Export 3x-upscaled white-background reference strips for generation:
       python tools/process_grave_damage.py --make-refs

  2. Cutout, decontaminate, align to intact grave dirt mounds, save runtime PNGs & QA sheet:
       python tools/process_grave_damage.py --sheet-012 <p> --sheet-345 <p> --sheet-rubble <p>
     (Individual overrides supported: --dmg1-0..5, --dmg2-0..5, --rubble, --chip-0..2)

Outputs:
  - assets/tiles/grave_var_{0..5}_dmg1.png (96x104 RGBA)
  - assets/tiles/grave_var_{0..5}_dmg2.png (96x104 RGBA)
  - assets/tiles/grave_rubble.png          (96x104 RGBA)
  - assets/tiles/grave_chip_{0..2}.png     (24x24 RGBA)
  - tmp/grave_damage_preview/preview_grave_progression.png
"""
from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

PROJECT = Path(__file__).resolve().parent.parent
TILES_DIR = PROJECT / "assets" / "tiles"
PREVIEW_DIR = PROJECT / "tmp" / "grave_damage_preview"

GRAVE_SIZE = (96, 104)
CHIP_SIZE = (24, 24)


def _load_font(size: int = 14) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for p in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arial.ttf"):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def _ensure_preview_dir() -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    gdign = PROJECT / "tmp" / ".gdignore"
    if not gdign.exists():
        gdign.write_text("", encoding="utf-8")


def _is_near_white(r: int, g: int, b: int, thr: int = 232, sat: int = 24) -> bool:
    return r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat


def remove_outer_white_and_decontaminate(im: Image.Image, thr: int = 232, sat: int = 24, min_comp: int = 20) -> Image.Image:
    """Border-seeded 4-connected BFS flood fill + 1..3px white-matte decontamination.

    Preserves interior white wildflowers and pale stone specular highlights.
    """
    src = im.convert("RGBA")
    w, h = src.size
    px = src.load()

    corners = [px[0, 0][:3], px[w - 1, 0][:3], px[0, h - 1][:3], px[w - 1, h - 1][:3]]
    bg_r = sorted(c[0] for c in corners)[1]
    bg_g = sorted(c[1] for c in corners)[1]
    bg_b = sorted(c[2] for c in corners)[1]
    eff_thr = min(thr, min(bg_r, bg_g, bg_b) - 18)

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 10:
            return True
        if _is_near_white(r, g, b, eff_thr, sat):
            return True
        dist = max(abs(r - bg_r), abs(g - bg_g), abs(b - bg_b))
        return dist <= 16 and min(r, g, b) >= 218 and (max(r, g, b) - min(r, g, b)) <= 18

    alpha = Image.new("L", (w, h), 255)
    apx = alpha.load()
    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        apx[cx, cy] = 0
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx] and is_bg(nx, ny):
                    visited[nidx] = 1
                    q.append((nx, ny))

    # Distance ring (1..3px) for outer edge decontamination
    bg_dist = [99] * (w * h)
    dq: deque[tuple[int, int]] = deque()
    for y in range(h):
        for x in range(w):
            if apx[x, y] == 0:
                bg_dist[y * w + x] = 0
                dq.append((x, y))
    while dq:
        cx, cy = dq.popleft()
        cd = bg_dist[cy * w + cx]
        if cd >= 3:
            continue
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if bg_dist[nidx] > cd + 1:
                    bg_dist[nidx] = cd + 1
                    dq.append((nx, ny))

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    opx = out.load()
    for y in range(h):
        for x in range(w):
            a0 = apx[x, y]
            if a0 == 0:
                continue
            r, g, b, _ = px[x, y]
            d_ring = bg_dist[y * w + x]
            if 1 <= d_ring <= 3:
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                px_sat = max(r, g, b) - min(r, g, b)
                if d_ring <= 2 and lum > 150 and px_sat < 46:
                    dist_w = max(255 - r, 255 - g, 255 - b)
                    a = max(0.0, min(1.0, (dist_w - 10.0) / 155.0))
                    if a < 0.08:
                        continue
                    denom = max(a, 0.12)
                    nr = max(0, min(255, round((r - (1.0 - a) * 255.0) / denom)))
                    ng = max(0, min(255, round((g - (1.0 - a) * 255.0) / denom)))
                    nb = max(0, min(255, round((b - (1.0 - a) * 255.0) / denom)))
                    opx[x, y] = (nr, ng, nb, round(a * 255.0))
                    continue
                if d_ring == 3 and lum > 188 and px_sat < 30:
                    dist_w = max(255 - r, 255 - g, 255 - b)
                    a = max(0.0, min(1.0, (dist_w - 8.0) / 140.0))
                    if a < 0.12:
                        continue
                    denom = max(a, 0.15)
                    nr = max(0, min(255, round((r - (1.0 - a) * 255.0) / denom)))
                    ng = max(0, min(255, round((g - (1.0 - a) * 255.0) / denom)))
                    nb = max(0, min(255, round((b - (1.0 - a) * 255.0) / denom)))
                    opx[x, y] = (nr, ng, nb, round(a * 255.0))
                    continue
                if d_ring == 1 and lum > 125 and px_sat < 62:
                    dist_w = max(255 - r, 255 - g, 255 - b)
                    a = max(0.25, min(1.0, dist_w / 155.0))
                    nr = max(0, min(255, round((r - (1.0 - a) * 255.0) / max(a, 0.25))))
                    ng = max(0, min(255, round((g - (1.0 - a) * 255.0) / max(a, 0.25))))
                    nb = max(0, min(255, round((b - (1.0 - a) * 255.0) / max(a, 0.25))))
                    opx[x, y] = (nr, ng, nb, round(a * 255.0))
                    continue
            opx[x, y] = (r, g, b, a0)

    # Drop tiny disconnected orphan dust specks (< min_comp px)
    opa_px = out.getchannel("A").load()
    seen = bytearray(w * h)
    keep = Image.new("L", (w, h), 0)
    kpx = keep.load()
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or opa_px[x, y] < 24:
                continue
            stack = [(x, y)]
            seen[idx] = 1
            comp: list[tuple[int, int]] = []
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not seen[nidx] and opa_px[nx, ny] >= 24:
                            seen[nidx] = 1
                            stack.append((nx, ny))
            if len(comp) >= min_comp:
                for cx, cy in comp:
                    kpx[cx, cy] = 255
    cleaned = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cleaned.paste(out, (0, 0), keep)
    return cleaned


def _find_components(cut_rgba: Image.Image, min_area: int) -> list[tuple[int, int, int, int, int]]:
    w, h = cut_rgba.size
    opa_px = cut_rgba.getchannel("A").load()
    seen = bytearray(w * h)
    comps: list[tuple[int, int, int, int, int]] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or opa_px[x, y] < 32:
                continue
            stack = [(x, y)]
            seen[idx] = 1
            area = 0
            x0 = x1 = x
            y0 = y1 = y
            while stack:
                cx, cy = stack.pop()
                area += 1
                if cx < x0:
                    x0 = cx
                elif cx > x1:
                    x1 = cx
                if cy < y0:
                    y0 = cy
                elif cy > y1:
                    y1 = cy
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not seen[nidx] and opa_px[nx, ny] >= 32:
                            seen[nidx] = 1
                            stack.append((nx, ny))
            if area >= min_area:
                comps.append((area, x0, y0, x1 + 1, y1 + 1))
    return comps


def split_3x2_sheet(sheet: Image.Image, var_ids: tuple[int, int, int]) -> dict[str, Image.Image]:
    """Split a 3-row x 2-col white-background sheet into {dmg1_{i}, dmg2_{i}}."""
    rgba = sheet.convert("RGBA")
    w, h = rgba.size
    cut = remove_outer_white_and_decontaminate(rgba)
    comps = _find_components(cut, min_area=1500)
    out: dict[str, Image.Image] = {}
    if len(comps) >= 6:
        top6 = sorted(comps, key=lambda c: c[0], reverse=True)[:6]
        by_y = sorted(top6, key=lambda c: (c[2] + c[4]) * 0.5)
        pad = 10
        print(f"[SPLIT 3x2] Detected 6 major components for variants {var_ids} on {w}x{h} sheet.")
        for row_idx, vid in enumerate(var_ids):
            row_pair = sorted(by_y[row_idx * 2 : row_idx * 2 + 2], key=lambda c: (c[1] + c[3]) * 0.5)
            for col_idx, tag in enumerate(("dmg1", "dmg2")):
                _, x0, y0, x1, y1 = row_pair[col_idx]
                out[f"{tag}_{vid}"] = rgba.crop((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)))
        return out

    print(f"[SPLIT 3x2] Found {len(comps)} large components; falling back to exact 3x2 slicing on {w}x{h} sheet.")
    cw, ch = w / 2.0, h / 3.0
    for row_idx, vid in enumerate(var_ids):
        for col_idx, tag in enumerate(("dmg1", "dmg2")):
            bx0, by0 = int(round(col_idx * cw)), int(round(row_idx * ch))
            bx1, by1 = int(round((col_idx + 1) * cw)), int(round((row_idx + 1) * ch))
            out[f"{tag}_{vid}"] = rgba.crop((bx0, by0, bx1, by1))
    return out


def split_2x2_rubble(sheet: Image.Image) -> dict[str, Image.Image]:
    """Split a 2x2 sheet into rubble, chip_0, chip_1, chip_2."""
    rgba = sheet.convert("RGBA")
    w, h = rgba.size
    cut = remove_outer_white_and_decontaminate(rgba)
    comps = _find_components(cut, min_area=400)
    if len(comps) >= 4:
        top4 = sorted(comps, key=lambda c: c[0], reverse=True)[:4]
        by_y = sorted(top4, key=lambda c: (c[2] + c[4]) * 0.5)
        top_row = sorted(by_y[:2], key=lambda c: (c[1] + c[3]) * 0.5)
        bot_row = sorted(by_y[2:], key=lambda c: (c[1] + c[3]) * 0.5)
        pad = 10
        mapping = {
            "rubble": top_row[0],
            "chip_0": top_row[1],
            "chip_1": bot_row[0],
            "chip_2": bot_row[1],
        }
        out: dict[str, Image.Image] = {}
        for k, (_, x0, y0, x1, y1) in mapping.items():
            out[k] = rgba.crop((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)))
        print(f"[SPLIT 2x2] Detected 4 major components for rubble/chips on {w}x{h} sheet.")
        return out

    print(f"[SPLIT 2x2] Found {len(comps)} large components; falling back to exact 2x2 slicing on {w}x{h} sheet.")
    mx, my = w // 2, h // 2
    return {
        "rubble": rgba.crop((0, 0, mx, my)),
        "chip_0": rgba.crop((mx, 0, w, my)),
        "chip_1": rgba.crop((0, my, mx, h)),
        "chip_2": rgba.crop((mx, my, w, h)),
    }


def measure_dirt_mound_span(rgba: Image.Image, strip_frac: float = 0.22) -> tuple[int, int, int, int, int]:
    """Return (base_x0, base_x1, bbox_y0, bbox_y1, bbox_h) for an RGBA sprite."""
    opa = rgba.getchannel("A").point(lambda a: 255 if a >= 20 else 0)
    bb = opa.getbbox()
    if bb is None:
        raise RuntimeError("Sprite is empty after cutout")
    _, y0, _, y1 = bb
    bh = max(1, y1 - y0)
    strip_y0 = max(y0, y1 - max(4, int(round(bh * strip_frac))))
    px = opa.load()
    w = rgba.width
    best_x0, best_x1, best_span = 0, 0, -1
    for y in range(strip_y0, y1):
        rx0 = -1
        rx1 = -1
        for x in range(w):
            if px[x, y] > 0:
                if rx0 < 0:
                    rx0 = x
                rx1 = x
        if rx0 >= 0:
            span = rx1 - rx0 + 1
            if span > best_span:
                best_span = span
                best_x0, best_x1 = rx0, rx1 + 1
    if best_span <= 0:
        return bb[0], bb[2], y0, y1, bh
    return best_x0, best_x1, y0, y1, bh


def fit_to_mound_locked_canvas(
    cut_rgba: Image.Image,
    orig_base_w: float,
    orig_base_cx: float,
    orig_y_bot: int,
    strip_frac: float,
    max_h_cap: int,
) -> Image.Image:
    """Scale uniformly by dirt-mound horizontal width and anchor base strictly at orig_y_bot."""
    bb = cut_rgba.getchannel("A").point(lambda a: 255 if a >= 20 else 0).getbbox()
    if bb is None:
        raise RuntimeError("Empty grave damage sprite")
    cropped = cut_rgba.crop(bb)
    gbx0, gbx1, _, _, ch = measure_dirt_mound_span(cropped, strip_frac=strip_frac)
    gen_base_w = max(1.0, float(gbx1 - gbx0))
    gen_base_cx = (gbx0 + gbx1) * 0.5

    scale = orig_base_w / gen_base_w
    # Safety clamps so nothing clips outside the 96x104 canvas or balloons taller than allowed
    scale = min(scale, 92.0 / max(1.0, float(cropped.width)))
    scale = min(scale, float(orig_y_bot - 4) / max(1.0, float(ch)))
    scale = min(scale, float(max_h_cap) / max(1.0, float(ch)))

    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    # Align the scaled dirt-mound center directly over the original dirt-mound center
    scaled_base_cx = gen_base_cx * scale
    paste_x = int(round(orig_base_cx - scaled_base_cx))
    paste_x = max(2, min(GRAVE_SIZE[0] - nw - 2, paste_x))
    paste_y = max(2, min(GRAVE_SIZE[1] - nh - 2, orig_y_bot - nh))

    canvas = Image.new("RGBA", GRAVE_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(resized, (paste_x, paste_y))
    return canvas


def fit_chip(cut_rgba: Image.Image) -> Image.Image:
    bb = cut_rgba.getchannel("A").point(lambda a: 255 if a >= 20 else 0).getbbox()
    if bb is None:
        raise RuntimeError("Empty grave chip sprite")
    cropped = cut_rgba.crop(bb)
    inner = (CHIP_SIZE[0] - 4, CHIP_SIZE[1] - 4)
    fitted = ImageOps.contain(cropped, inner, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", CHIP_SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(fitted, ((CHIP_SIZE[0] - fitted.width) // 2, (CHIP_SIZE[1] - fitted.height) // 2))
    return canvas


def make_reference_sheets() -> None:
    _ensure_preview_dir()
    font = _load_font(20)
    for out_name, ids in (("ref_012.png", (0, 1, 2)), ("ref_345.png", (3, 4, 5))):
        cell_w, cell_h = 288, 312
        pad_x, pad_y = 48, 40
        canvas = Image.new("RGB", (cell_w * 3 + pad_x * 4, cell_h + pad_y * 2 + 28), (255, 255, 255))
        dr = ImageDraw.Draw(canvas)
        for col, vid in enumerate(ids):
            src = Image.open(TILES_DIR / f"grave_var_{vid}.png").convert("RGBA")
            up = src.resize((cell_w, cell_h), Image.Resampling.LANCZOS)
            bg = Image.new("RGBA", up.size, (255, 255, 255, 255))
            bg.alpha_composite(up)
            x0 = pad_x + col * (cell_w + pad_x)
            y0 = pad_y
            canvas.paste(bg.convert("RGB"), (x0, y0))
            dr.text((x0 + 82, y0 + cell_h + 6), f"grave_var_{vid}", font=font, fill=(60, 60, 60))
        dest = PREVIEW_DIR / out_name
        canvas.save(dest)
        print(f"[REF] Saved {dest} ({canvas.size})")


def _checker(w: int, h: int, tile: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (52, 56, 62, 255))
    dr = ImageDraw.Draw(bg)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            if ((x // tile) + (y // tile)) % 2 == 0:
                dr.rectangle((x, y, x + tile - 1, y + tile - 1), fill=(78, 84, 92, 255))
    return bg


def build_preview(
    intact: list[Image.Image],
    dmg1: list[Image.Image],
    dmg2: list[Image.Image],
    rubble: Image.Image,
    chips: list[Image.Image],
    out_path: Path,
) -> None:
    font = _load_font(15)
    small = _load_font(12)
    # Section A: 6 rows x 4 cols at 2x scale over dark checkerboard
    cw, ch = GRAVE_SIZE[0] * 2, GRAVE_SIZE[1] * 2
    gap = 12
    left_lbl = 100
    sec_a_w = left_lbl + 4 * (cw + gap) + 16
    sec_a_h = 34 + 6 * (ch + 8)
    sec_b_h = 320
    board = Image.new("RGB", (max(sec_a_w, 1080), sec_a_h + sec_b_h), (24, 26, 30))
    dr = ImageDraw.Draw(board)

    dr.text((14, 8), "SECTION A: 6 VARIANTS x 4 STAGES (2x OVER CHECKERBOARD, RED LINE = BASELINE y=100)", font=font, fill=(255, 240, 175))
    col_titles = ("INTACT (Stage 0)", "CRACKED (dmg1)", "STUMP (dmg2)", "RUBBLE (Destroyed)")
    for c, ct in enumerate(col_titles):
        dr.text((left_lbl + c * (cw + gap) + 28, 30), ct, font=small, fill=(220, 230, 245))

    for r in range(6):
        y0 = 48 + r * (ch + 8)
        dr.text((12, y0 + ch // 2 - 8), f"grave_var_{r}", font=font, fill=(255, 255, 255))
        stages = (intact[r], dmg1[r], dmg2[r], rubble)
        for c, spr in enumerate(stages):
            x0 = left_lbl + c * (cw + gap)
            bg = _checker(cw, ch, 16)
            sub = spr.resize((cw, ch), Image.Resampling.NEAREST)
            bg.alpha_composite(sub)
            bdr = ImageDraw.Draw(bg)
            bdr.line((0, 200, cw, 200), fill=(255, 80, 80, 180), width=1)
            board.paste(bg.convert("RGB"), (x0, y0))

    # Section B: Real in-game scale (72x84) on night & day lawns + chips strip
    by0 = sec_a_h + 26
    dr.text((14, by0 - 20), "SECTION B: IN-GAME SCALE (72x84) ON REAL NIGHT / DAY LAWN + STONE CHIPS", font=font, fill=(255, 240, 175))
    for label, bg_file, py, tint_txt in (
        ("NIGHT", "lawn_night.jpg", by0, (230, 220, 255)),
        ("DAY", "lawn_day.jpg", by0 + 136, (255, 255, 220)),
    ):
        lawn = Image.open(PROJECT / "assets" / "backgrounds" / bg_file).convert("RGBA")
        patch = lawn.crop((460, 190, 1140, 320)).resize((880, 126), Image.Resampling.LANCZOS)
        sample_seq = [
            (intact[0], "v0 intact"), (dmg1[0], "v0 dmg1"), (dmg2[0], "v0 dmg2"),
            (intact[2], "v2 intact"), (dmg1[2], "v2 dmg1"), (dmg2[2], "v2 dmg2"),
            (intact[5], "v5 intact"), (dmg1[5], "v5 dmg1"), (dmg2[5], "v5 dmg2"),
            (rubble, "rubble"),
        ]
        for idx, (spr, cap) in enumerate(sample_seq):
            sx = 12 + idx * 86
            sub = spr.resize((72, 78), Image.Resampling.LANCZOS)
            patch.alpha_composite(sub, (sx, 22))
            pdr = ImageDraw.Draw(patch)
            pdr.text((sx + 6, 102), cap, font=small, fill=tint_txt)
        board.paste(patch.convert("RGB"), (14, py))
        dr.text((22, py + 4), label, font=small, fill=(255, 240, 150))

    # Stone chips preview box on right
    chip_bg = Image.new("RGBA", (156, 262), (40, 48, 42, 255))
    cdr = ImageDraw.Draw(chip_bg)
    cdr.rectangle((1, 1, 154, 260), outline=(140, 150, 140, 255), width=2)
    cdr.text((16, 10), "CHIPS (24x24 / 2x)", font=small, fill=(255, 240, 175))
    for i, ch_im in enumerate(chips):
        yy = 44 + i * 70
        chip_bg.alpha_composite(ch_im, (24, yy + 12))
        chip_bg.alpha_composite(ch_im.resize((48, 48), Image.Resampling.LANCZOS), (78, yy))
        cdr.text((16, yy + 50), f"chip_{i}", font=small, fill=(230, 235, 230))
    board.paste(chip_bg.convert("RGB"), (910, by0))

    board.save(out_path)
    print(f"[PREVIEW] Saved {out_path} ({board.size})")


def main() -> None:
    parser = argparse.ArgumentParser(description="Process PvZ1 grave damage/rubble/chip sprites.")
    parser.add_argument("--make-refs", action="store_true", help="Export 3x white-bg ref sheets for generation")
    parser.add_argument("--sheet-012", type=str, default="")
    parser.add_argument("--sheet-345", type=str, default="")
    parser.add_argument("--sheet-rubble", type=str, default="")
    parser.add_argument("--rubble", type=str, default="")
    for i in range(6):
        parser.add_argument(f"--dmg1-{i}", type=str, default="")
        parser.add_argument(f"--dmg2-{i}", type=str, default="")
    for i in range(3):
        parser.add_argument(f"--chip-{i}", type=str, default="")
    parser.add_argument("--thr", type=int, default=232)
    parser.add_argument("--sat", type=int, default=24)
    args = parser.parse_args()

    if args.make_refs:
        make_reference_sheets()
        return

    _ensure_preview_dir()
    sources: dict[str, Image.Image] = {}
    if args.sheet_012:
        sources.update(split_3x2_sheet(Image.open(args.sheet_012), (0, 1, 2)))
    if args.sheet_345:
        sources.update(split_3x2_sheet(Image.open(args.sheet_345), (3, 4, 5)))
    if args.sheet_rubble:
        sources.update(split_2x2_rubble(Image.open(args.sheet_rubble)))

    if args.rubble:
        sources["rubble"] = Image.open(args.rubble)
    for i in range(6):
        p1 = getattr(args, f"dmg1_{i}")
        p2 = getattr(args, f"dmg2_{i}")
        if p1:
            sources[f"dmg1_{i}"] = Image.open(p1)
        if p2:
            sources[f"dmg2_{i}"] = Image.open(p2)
    for i in range(3):
        pc = getattr(args, f"chip_{i}")
        if pc:
            sources[f"chip_{i}"] = Image.open(pc)

    required = [f"dmg1_{i}" for i in range(6)] + [f"dmg2_{i}" for i in range(6)] + ["rubble", "chip_0", "chip_1", "chip_2"]
    missing = [k for k in required if k not in sources]
    if missing:
        raise SystemExit(f"Missing grave source(s): {', '.join(missing)}")

    intact_imgs: list[Image.Image] = []
    dmg1_imgs: list[Image.Image] = []
    dmg2_imgs: list[Image.Image] = []
    base_ws: list[float] = []
    base_cxs: list[float] = []
    y_bots: list[int] = []

    for i in range(6):
        ref = Image.open(TILES_DIR / f"grave_var_{i}.png").convert("RGBA")
        intact_imgs.append(ref)
        bx0, bx1, by0, by1, bh = measure_dirt_mound_span(ref, strip_frac=0.22)
        orig_w = float(bx1 - bx0)
        orig_cx = (bx0 + bx1) * 0.5
        base_ws.append(orig_w)
        base_cxs.append(orig_cx)
        y_bots.append(by1)

        cut1 = remove_outer_white_and_decontaminate(sources[f"dmg1_{i}"], thr=args.thr, sat=args.sat)
        out1 = fit_to_mound_locked_canvas(cut1, orig_w, orig_cx, by1, strip_frac=0.20, max_h_cap=min(96, bh + 3))
        out1.save(TILES_DIR / f"grave_var_{i}_dmg1.png", optimize=True)
        dmg1_imgs.append(out1)

        cut2 = remove_outer_white_and_decontaminate(sources[f"dmg2_{i}"], thr=args.thr, sat=args.sat)
        out2 = fit_to_mound_locked_canvas(cut2, orig_w, orig_cx, by1, strip_frac=0.28, max_h_cap=max(42, int(round(bh * 0.72))))
        out2.save(TILES_DIR / f"grave_var_{i}_dmg2.png", optimize=True)
        dmg2_imgs.append(out2)

        print(f"[OUT] grave_var_{i}: ref_base_w={orig_w:.1f} cx={orig_cx:.1f} y_bot={by1} | dmg1_bb={out1.getchannel('A').getbbox()} dmg2_bb={out2.getchannel('A').getbbox()}")

    med_w = sorted(base_ws)[len(base_ws) // 2]
    med_cx = sorted(base_cxs)[len(base_cxs) // 2]
    med_yb = sorted(y_bots)[len(y_bots) // 2]
    cut_rub = remove_outer_white_and_decontaminate(sources["rubble"], thr=args.thr, sat=args.sat)
    rubble_out = fit_to_mound_locked_canvas(cut_rub, med_w, med_cx, med_yb, strip_frac=0.38, max_h_cap=46)
    rubble_out.save(TILES_DIR / "grave_rubble.png", optimize=True)
    print(f"[OUT] grave_rubble.png bb={rubble_out.getchannel('A').getbbox()}")

    chip_outs: list[Image.Image] = []
    for i in range(3):
        cut_c = remove_outer_white_and_decontaminate(sources[f"chip_{i}"], thr=args.thr, sat=args.sat, min_comp=12)
        c_out = fit_chip(cut_c)
        c_out.save(TILES_DIR / f"grave_chip_{i}.png", optimize=True)
        chip_outs.append(c_out)
        print(f"[OUT] grave_chip_{i}.png bb={c_out.getchannel('A').getbbox()}")

    build_preview(intact_imgs, dmg1_imgs, dmg2_imgs, rubble_out, chip_outs, PREVIEW_DIR / "preview_grave_progression.png")


if __name__ == "__main__":
    main()
