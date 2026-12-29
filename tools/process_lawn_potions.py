"""Process 4 white-background PvZ1-style potion sprites into halo-free 128x152 RGBA PNGs.

Usage:
  python tools/process_lawn_potions.py --sheet <path_to_2x2_sheet>
  python tools/process_lawn_potions.py --rage <p> --gel <p> --cloak <p> --catalyst <p>
  (Overrides can be combined with --sheet.)

Outputs:
  - assets/effects/lawn_potions/rage_serum.png    (128x152)
  - assets/effects/lawn_potions/bone_gel.png      (128x152)
  - assets/effects/lawn_potions/mist_cloak.png    (128x152)
  - assets/effects/lawn_potions/catalyst_vial.png (128x152)
  - tmp/lawn_potions_preview/preview_on_lawn.png
"""
from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

PROJECT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT / "assets" / "effects" / "lawn_potions"
PREVIEW_DIR = PROJECT / "tmp" / "lawn_potions_preview"

CANVAS_SIZE = (128, 152)
BOTTOM_MARGIN = 6
TOP_MARGIN = 6
SIDE_MARGIN = 6

# Per-bottle relative height scale inside max inner box (116x140) so chunky jar sits sturdily
# beside taller witch bottle while keeping all 4 bottles crisp and readable.
BOTTLE_SPECS = [
    ("rage", "rage_serum.png", 0.96, "rage_serum"),
    ("gel", "bone_gel.png", 0.92, "bone_gel"),
    ("cloak", "mist_cloak.png", 1.00, "mist_cloak"),
    ("catalyst", "catalyst_vial.png", 0.97, "catalyst_vial"),
]


def _load_font(size: int = 15) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for p in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arial.ttf"):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def _is_near_white(r: int, g: int, b: int, thr: int = 232, sat: int = 24) -> bool:
    return r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat


def remove_outer_white_and_decontaminate(im: Image.Image, thr: int = 232, sat: int = 24) -> Image.Image:
    """Remove ONLY exterior white background via border-seeded 4-connected BFS flood-fill.

    Interior white specular highlights and pale emblems enclosed by dark outlines are preserved.
    """
    src = im.convert("RGBA")
    w, h = src.size
    px = src.load()

    # Estimate background RGB from corners (median of 4 corner pixels)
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
        # Also accept very close to corner tone if slightly off-white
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

    # Distance-to-exterior-transparent ring (1..3px) for white-matte decontamination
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

    # Drop tiny disconnected orphan dust specks (< 24 px)
    opa = out.getchannel("A")
    opa_px = opa.load()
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
            if len(comp) >= 24:
                for cx, cy in comp:
                    kpx[cx, cy] = 255
    cleaned = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cleaned.paste(out, (0, 0), keep)
    return cleaned


def split_2x2_sheet(sheet: Image.Image) -> dict[str, Image.Image]:
    """Split a 2x2 white-background sheet into 4 crops: rage, gel, cloak, catalyst.

    Uses connected components on the full sheet cutout first (handles slightly off-center bottles),
    falling back to clean quadrant slicing if fewer/more than 4 major components exist.
    """
    rgba = sheet.convert("RGBA")
    w, h = rgba.size
    cut_all = remove_outer_white_and_decontaminate(rgba)
    opa = cut_all.getchannel("A")
    opa_px = opa.load()
    seen = bytearray(w * h)
    comps: list[tuple[int, int, int, int, int]] = []  # (area, x0, y0, x1, y1)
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
            if area >= 2000:
                comps.append((area, x0, y0, x1 + 1, y1 + 1))

    if len(comps) == 4:
        # Assign to TL/TR/BL/BR by centroid
        cx_sorted = sorted(comps, key=lambda c: ((c[2] + c[4]) * 0.5))
        top_row = sorted(cx_sorted[:2], key=lambda c: ((c[1] + c[3]) * 0.5))
        bot_row = sorted(cx_sorted[2:], key=lambda c: ((c[1] + c[3]) * 0.5))
        pad = 12
        mapping = {
            "rage": top_row[0],
            "gel": top_row[1],
            "cloak": bot_row[0],
            "catalyst": bot_row[1],
        }
        crops: dict[str, Image.Image] = {}
        for key, (_, x0, y0, x1, y1) in mapping.items():
            bx0 = max(0, x0 - pad)
            by0 = max(0, y0 - pad)
            bx1 = min(w, x1 + pad)
            by1 = min(h, y1 + pad)
            crops[key] = rgba.crop((bx0, by0, bx1, by1))
        print(f"[SPLIT] Detected 4 connected components cleanly from {w}x{h} sheet.")
        return crops

    print(f"[SPLIT] Found {len(comps)} large components; using 2x2 quadrant slicing on {w}x{h} sheet.")
    mx, my = w // 2, h // 2
    return {
        "rage": rgba.crop((0, 0, mx, my)),
        "gel": rgba.crop((mx, 0, w, my)),
        "cloak": rgba.crop((0, my, mx, h)),
        "catalyst": rgba.crop((mx, my, w, h)),
    }


def trim_and_fit_bottom(im: Image.Image, target_size: tuple[int, int], height_scale: float = 1.0) -> Image.Image:
    bb = im.getchannel("A").point(lambda a: 255 if a >= 20 else 0).getbbox()
    if bb is None:
        raise RuntimeError("Potion image is empty after cutout")
    cropped = im.crop(bb)
    tw, th = target_size
    max_w = max(1, tw - SIDE_MARGIN * 2)
    max_h = max(1, round((th - TOP_MARGIN - BOTTOM_MARGIN) * height_scale))
    fitted = ImageOps.contain(cropped, (max_w, max_h), Image.Resampling.LANCZOS)
    # Trim any nearly-transparent padding added by Lanczos? Keep canvas crisp.
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    px = (tw - fitted.width) // 2
    py = th - BOTTOM_MARGIN - fitted.height
    canvas.alpha_composite(fitted, (px, py))
    return canvas


def _checker(w: int, h: int, tile: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (52, 58, 56, 255))
    dr = ImageDraw.Draw(bg)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            if ((x // tile) + (y // tile)) % 2 == 0:
                dr.rectangle((x, y, x + tile - 1, y + tile - 1), fill=(84, 92, 88, 255))
    return bg


def _load_lawn_crop(path: Path, box: tuple[int, int, int, int], size: tuple[int, int]) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    return im.crop(box).resize(size, Image.Resampling.LANCZOS)


def _trim_alpha(im: Image.Image) -> Image.Image:
    rgba = im.convert("RGBA")
    bb = rgba.getchannel("A").point(lambda a: 255 if a >= 20 else 0).getbbox()
    return rgba.crop(bb) if bb else rgba


def build_preview(outputs: dict[str, Image.Image], out_path: Path) -> None:
    font = _load_font(15)
    small_font = _load_font(13)
    w_sheet, h_sheet = 1220, 880
    board = Image.new("RGB", (w_sheet, h_sheet), (26, 30, 26))
    dr = ImageDraw.Draw(board)

    # Row 1: 2x scale over mid-dark checkerboard (alpha cutout & halo inspection)
    dr.text((16, 10), "ROW 1: 2x PROCESSED RGBA OVER DARK CHECKERBOARD (HALO & HIGHLIGHT CHECK)", font=font, fill=(255, 240, 170))
    cell_w, cell_h = 285, 326
    for idx, (key, _, _, label) in enumerate(BOTTLE_SPECS):
        x0 = 16 + idx * (cell_w + 16)
        y0 = 36
        bg = _checker(cell_w, cell_h, 16)
        sub = outputs[key].resize((CANVAS_SIZE[0] * 2, CANVAS_SIZE[1] * 2), Image.Resampling.LANCZOS)
        bg.alpha_composite(sub, ((cell_w - sub.width) // 2, (cell_h - sub.height) // 2))
        board.paste(bg.convert("RGB"), (x0, y0))
        dr.text((x0 + 6, y0 + cell_h - 22), f"{label} ({CANVAS_SIZE[0]}x{CANVAS_SIZE[1]})", font=small_font, fill=(255, 255, 255))

    # Row 2: Real in-game scale (58x69) on real lawn_day.jpg beside Peashooter, Wall-nut, Grave
    dr.text((16, 380), "ROW 2: IN-GAME SCALE (58x69) ON REAL DAY LAWN BESIDE PEASHOOTER, WALL-NUT & GRAVE", font=font, fill=(255, 240, 170))
    day_bg = _load_lawn_crop(PROJECT / "assets" / "backgrounds" / "lawn_day.jpg", (480, 180, 1080, 390), (1188, 200))
    pea = _trim_alpha(Image.open(PROJECT / "assets" / "plants" / "peashooter" / "frame_00.png"))
    pea = ImageOps.contain(pea, (78, 86), Image.Resampling.LANCZOS)
    nut = _trim_alpha(Image.open(PROJECT / "assets" / "plants" / "wallnut" / "idle" / "frame_00.png"))
    nut = ImageOps.contain(nut, (76, 86), Image.Resampling.LANCZOS)
    grave = _trim_alpha(Image.open(PROJECT / "assets" / "ui" / "grave.png"))
    grave = ImageOps.contain(grave, (84, 92), Image.Resampling.LANCZOS)

    baseline = 160
    shadow_layer = Image.new("RGBA", day_bg.size, (0, 0, 0, 0))
    sdr = ImageDraw.Draw(shadow_layer)

    def place_sprite(canvas: Image.Image, spr: Image.Image, cx: int, by: int, shadow_rx: int, mire: bool = False) -> None:
        if mire:
            sdr.ellipse((cx - 32, by - 11, cx + 32, by + 13), fill=(74, 28, 84, 118))
            sdr.ellipse((cx - 21, by - 7, cx + 21, by + 9), fill=(36, 12, 46, 150))
        else:
            sdr.ellipse((cx - shadow_rx, by - 9, cx + shadow_rx, by + 10), fill=(18, 28, 10, 115))
        canvas.alpha_composite(spr, (cx - spr.width // 2, by - spr.height))

    day_sprites = [
        (pea, 110, 28, False, "peashooter"),
        (nut, 240, 28, False, "wallnut"),
        (grave, 385, 36, False, "grave"),
        (outputs["rage"].resize((58, 69), Image.Resampling.LANCZOS), 545, 24, True, "rage_serum"),
        (outputs["gel"].resize((58, 69), Image.Resampling.LANCZOS), 705, 24, True, "bone_gel"),
        (outputs["cloak"].resize((58, 69), Image.Resampling.LANCZOS), 865, 24, True, "mist_cloak"),
        (outputs["catalyst"].resize((58, 69), Image.Resampling.LANCZOS), 1025, 24, True, "catalyst_vial"),
    ]
    for spr, cx, srx, mire, _ in day_sprites:
        place_sprite(Image.new("RGBA", day_bg.size), spr, cx, baseline, srx, mire)
    day_bg.alpha_composite(shadow_layer)
    for spr, cx, _, _, _ in day_sprites:
        day_bg.alpha_composite(spr, (cx - spr.width // 2, baseline - spr.height + (4 if spr.size == (58, 69) else 0)))
    board.paste(day_bg.convert("RGB"), (16, 406))
    for _, cx, _, _, lbl in day_sprites:
        dr.text((16 + cx - 34, 406 + 174), lbl, font=small_font, fill=(255, 255, 230))

    # Row 3: Real night lawn scale (58x69) + 28x32 UI lab-note mini thumbnails
    dr.text((16, 624), "ROW 3: REAL NIGHT LAWN (58x69, ZERO WHITE HALO CHECK)  +  UI NOTE THUMBNAILS (28x32)", font=font, fill=(255, 240, 170))
    night_bg = _load_lawn_crop(PROJECT / "assets" / "backgrounds" / "lawn_night.jpg", (480, 180, 1080, 390), (880, 200))
    n_shadow = Image.new("RGBA", night_bg.size, (0, 0, 0, 0))
    nsdr = ImageDraw.Draw(n_shadow)
    night_items = [
        (grave, 120, False, "grave"),
        (outputs["rage"].resize((58, 69), Image.Resampling.LANCZOS), 285, True, "rage_serum"),
        (outputs["gel"].resize((58, 69), Image.Resampling.LANCZOS), 450, True, "bone_gel"),
        (outputs["cloak"].resize((58, 69), Image.Resampling.LANCZOS), 615, True, "mist_cloak"),
        (outputs["catalyst"].resize((58, 69), Image.Resampling.LANCZOS), 775, True, "catalyst_vial"),
    ]
    for spr, cx, mire, _ in night_items:
        if mire:
            nsdr.ellipse((cx - 32, baseline - 11, cx + 32, baseline + 13), fill=(74, 28, 84, 125))
            nsdr.ellipse((cx - 21, baseline - 7, cx + 21, baseline + 9), fill=(26, 8, 36, 165))
        else:
            nsdr.ellipse((cx - 36, baseline - 9, cx + 36, baseline + 10), fill=(8, 8, 18, 140))
    night_bg.alpha_composite(n_shadow)
    for spr, cx, mire, _ in night_items:
        night_bg.alpha_composite(spr, (cx - spr.width // 2, baseline - spr.height + (4 if mire else 0)))
    board.paste(night_bg.convert("RGB"), (16, 650))
    for _, cx, _, lbl in night_items:
        dr.text((16 + cx - 34, 650 + 174), lbl, font=small_font, fill=(235, 225, 255))

    # Mini 28x32 note icons on dark purple header strip (matching LawnPotionUiHelper)
    ui_box = Image.new("RGBA", (292, 200), (61, 23, 71, 255))
    udr = ImageDraw.Draw(ui_box)
    udr.rectangle((2, 2, 289, 197), outline=(158, 74, 184, 255), width=3)
    udr.text((14, 12), "LAB NOTE HEADER (28x32)", font=small_font, fill=(245, 214, 255))
    for idx, (key, _, _, lbl) in enumerate(BOTTLE_SPECS):
        yy = 48 + idx * 36
        udr.rounded_rectangle((12, yy - 2, 276, yy + 30), radius=6, fill=(44, 16, 54, 255))
        mini = ImageOps.contain(outputs[key], (28, 32), Image.Resampling.LANCZOS)
        ui_box.alpha_composite(mini, (18 + (28 - mini.width) // 2, yy + (30 - mini.height) // 2))
        udr.text((54, yy + 7), lbl, font=small_font, fill=(250, 238, 255))
    board.paste(ui_box.convert("RGB"), (912, 650))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_path)
    print(f"[PREVIEW] Saved {out_path} ({board.size})")


def main() -> None:
    parser = argparse.ArgumentParser(description="Process PvZ1-style potion bottles into 128x152 RGBA PNGs.")
    parser.add_argument("--sheet", type=str, default="", help="Path to 2x2 white-background sheet image")
    parser.add_argument("--rage", type=str, default="", help="Override path for rage_serum")
    parser.add_argument("--gel", type=str, default="", help="Override path for bone_gel")
    parser.add_argument("--cloak", type=str, default="", help="Override path for mist_cloak")
    parser.add_argument("--catalyst", type=str, default="", help="Override path for catalyst_vial")
    parser.add_argument("--thr", type=int, default=232, help="Near-white background luminance threshold")
    parser.add_argument("--sat", type=int, default=24, help="Near-white background saturation max")
    args = parser.parse_args()

    sources: dict[str, Image.Image] = {}
    if args.sheet:
        sheet_im = Image.open(args.sheet)
        sources.update(split_2x2_sheet(sheet_im))
    for key in ("rage", "gel", "cloak", "catalyst"):
        p = getattr(args, key)
        if p:
            sources[key] = Image.open(p)

    missing = [k for k, _, _, _ in BOTTLE_SPECS if k not in sources]
    if missing:
        raise SystemExit(f"Missing potion source(s): {', '.join(missing)}. Pass --sheet or individual flags.")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    gdign = PROJECT / "tmp" / ".gdignore"
    if not gdign.exists():
        gdign.write_text("", encoding="utf-8")

    outputs: dict[str, Image.Image] = {}
    for key, out_name, h_scale, label in BOTTLE_SPECS:
        cut = remove_outer_white_and_decontaminate(sources[key], thr=args.thr, sat=args.sat)
        final = trim_and_fit_bottom(cut, CANVAS_SIZE, height_scale=h_scale)
        dest = OUT_DIR / out_name
        final.save(dest, optimize=True)
        outputs[key] = final
        bb = final.getchannel("A").getbbox()
        print(f"[OUT] {dest} size={final.size} bbox={bb} label={label}")

    build_preview(outputs, PREVIEW_DIR / "preview_on_lawn.png")


if __name__ == "__main__":
    main()
