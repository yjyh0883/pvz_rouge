"""Process 4 white-background Boss ground crack decals into crisp, halo-free PvZ1 PNGs.

Usage:
  python tools/process_boss_cracks.py --radial-a <path> --radial-b <path> --skid <path> --slash <path>

Outputs:
  - assets/effects/boss_cracks/boss_crack_radial_a.png (256x148)
  - assets/effects/boss_cracks/boss_crack_radial_b.png (256x148)
  - assets/effects/boss_cracks/boss_crack_skid.png     (280x104)
  - assets/effects/boss_cracks/boss_crack_slash.png    (180x220)
  - tmp/boss_cracks_preview/preview_on_lawn.png
"""
from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

PROJECT = Path(__file__).resolve().parent.parent
OUT_DIR = PROJECT / "assets" / "effects" / "boss_cracks"
PREVIEW_DIR = PROJECT / "tmp" / "boss_cracks_preview"


def _load_font(size: int = 16) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for p in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arial.ttf"):
        if Path(p).exists():
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def _is_near_white(r: int, g: int, b: int, thr: int = 232, sat: int = 22) -> bool:
    return r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat


def remove_white_and_decontaminate(im: Image.Image) -> Image.Image:
    src = im.convert("RGBA")
    w, h = src.size
    px = src.load()
    alpha = Image.new("L", (w, h), 255)
    apx = alpha.load()

    # 1. Outer flood fill from all 4 image edges for pure/near-white background
    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if _is_near_white(r, g, b, 232, 24):
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if _is_near_white(r, g, b, 232, 24):
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        apx[cx, cy] = 0
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx]:
                    r, g, b, _ = px[nx, ny]
                    if _is_near_white(r, g, b, 232, 22):
                        visited[nidx] = 1
                        q.append((nx, ny))

    # 2. Remove enclosed pure-white trapped holes inside fissure loops
    for y in range(h):
        for x in range(w):
            if apx[x, y] == 0:
                continue
            r, g, b, _ = px[x, y]
            if _is_near_white(r, g, b, 236, 18):
                apx[x, y] = 0

    # 3. Build distance-to-transparent boundary mask (3px ring) for white-matte decontamination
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
                # Bright gray/white anti-aliased fringe around dark umber outlines
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                sat = max(r, g, b) - min(r, g, b)
                if lum > 155 and sat < 48:
                    # Estimate matte alpha from distance to white (pure white -> 0, darker ink -> 1)
                    dist_w = max(255 - r, 255 - g, 255 - b)
                    a = max(0.0, min(1.0, (dist_w - 10.0) / 145.0))
                    if a < 0.08:
                        continue
                    denom = max(a, 0.12)
                    nr = max(0, min(255, round((r - (1.0 - a) * 255.0) / denom)))
                    ng = max(0, min(255, round((g - (1.0 - a) * 255.0) / denom)))
                    nb = max(0, min(255, round((b - (1.0 - a) * 255.0) / denom)))
                    opx[x, y] = (nr, ng, nb, round(a * 255.0))
                    continue
                if d_ring == 1 and lum > 125 and sat < 65:
                    # Mild edge softening & white decontamination on warm brown edge pixels
                    dist_w = max(255 - r, 255 - g, 255 - b)
                    a = max(0.25, min(1.0, dist_w / 150.0))
                    nr = max(0, min(255, round((r - (1.0 - a) * 255.0) / max(a, 0.25))))
                    ng = max(0, min(255, round((g - (1.0 - a) * 255.0) / max(a, 0.25))))
                    nb = max(0, min(255, round((b - (1.0 - a) * 255.0) / max(a, 0.25))))
                    opx[x, y] = (nr, ng, nb, round(a * 255.0))
                    continue
            opx[x, y] = (r, g, b, a0)

    # 4. Drop tiny orphan dust specks (< 16 px) that sometimes leak from JPEG noise
    opa = out.getchannel("A")
    seen = bytearray(w * h)
    opa_px = opa.load()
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
            if len(comp) >= 16:
                for cx, cy in comp:
                    kpx[cx, cy] = 255
    cleaned = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    cleaned.paste(out, (0, 0), keep)
    return cleaned


def trim_and_fit(im: Image.Image, target_size: tuple[int, int], margin: int = 6) -> Image.Image:
    bb = im.getchannel("A").point(lambda a: 255 if a >= 20 else 0).getbbox()
    if bb is None:
        raise RuntimeError("Crack image is empty after cutout")
    cropped = im.crop(bb)
    tw, th = target_size
    inner_w, inner_h = max(1, tw - margin * 2), max(1, th - margin * 2)
    fitted = ImageOps.contain(cropped, (inner_w, inner_h), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    canvas.alpha_composite(fitted, ((tw - fitted.width) // 2, (th - fitted.height) // 2))
    return canvas


def _checker(w: int, h: int, tile: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (64, 72, 68, 255))
    dr = ImageDraw.Draw(bg)
    for y in range(0, h, tile):
        for x in range(0, w, tile):
            if ((x // tile) + (y // tile)) % 2 == 0:
                dr.rectangle((x, y, x + tile - 1, y + tile - 1), fill=(96, 108, 100, 255))
    return bg


def build_preview(outputs: dict[str, Image.Image], out_path: Path) -> None:
    font = _load_font(16)
    lawn_src = Image.open(PROJECT / "assets" / "pvz" / "scene" / "lawn_bg.png").convert("RGBA")
    # Crop real green lawn tile patch
    lawn_patch = lawn_src.crop((320, 220, 320 + 300, 220 + 230))

    items = [
        ("radial_a (256x148)", outputs["radial_a"]),
        ("radial_b (256x148)", outputs["radial_b"]),
        ("skid (280x104)", outputs["skid"]),
        ("slash (180x220)", outputs["slash"]),
    ]
    pw, ph = 300, 230
    row_h = ph + 28
    board = Image.new("RGB", (pw * 4, row_h * 3), (30, 36, 30))
    dr = ImageDraw.Draw(board)

    # Row 0: Checkerboard cutout check
    for i, (label, im) in enumerate(items):
        bg = _checker(pw, ph)
        sub = ImageOps.contain(im, (pw - 16, ph - 16), Image.Resampling.LANCZOS)
        bg.alpha_composite(sub, ((pw - sub.width) // 2, (ph - sub.height) // 2))
        board.paste(bg.convert("RGB"), (i * pw, 28))
        dr.text((i * pw + 8, 6), f"CHECKER: {label}", font=font, fill=(255, 246, 195))

    # Row 1: Real green PvZ lawn check (white halo detector!)
    for i, (label, im) in enumerate(items):
        bg = lawn_patch.copy()
        sub = ImageOps.contain(im, (pw - 16, ph - 16), Image.Resampling.LANCZOS)
        bg.alpha_composite(sub, ((pw - sub.width) // 2, (ph - sub.height) // 2))
        board.paste(bg.convert("RGB"), (i * pw, row_h + 28))
        dr.text((i * pw + 8, row_h + 6), f"LAWN: {label}", font=font, fill=(255, 246, 195))

    # Row 2: Real in-game scale beneath Tyrant & Baiguling Lord boots
    tyrant_sh = Image.open(PROJECT / "assets" / "zombies" / "red_eye_tyrant" / "sheet.png").convert("RGBA")
    tyrant_f0 = tyrant_sh.crop((0, 0, 460, 250))
    tyrant_f0 = tyrant_f0.resize((round(460 * 0.78), round(250 * 0.78)), Image.Resampling.LANCZOS)
    lord_sh = Image.open(PROJECT / "assets" / "zombies" / "baiguling_lord" / "sheet.png").convert("RGBA")
    lord_f0 = lord_sh.crop((0, 0, 460, 250))
    lord_f0 = lord_f0.resize((round(460 * 0.78), round(250 * 0.78)), Image.Resampling.LANCZOS)

    combos = [
        ("TYRANT ENTER (156x90)", tyrant_f0, outputs["radial_a"], (156, 90), (-8, 0)),
        ("TYRANT STEP (86x50)", tyrant_f0, outputs["radial_b"], (86, 50), (-12, 0)),
        ("LORD ENTER (156x90)", lord_f0, outputs["radial_b"], (156, 90), (-6, 0)),
        ("LORD SLASH (128x156)", lord_f0, outputs["slash"], (128, 156), (-32, -22)),
    ]
    for i, (label, z_im, c_im, c_sz, c_off) in enumerate(combos):
        bg = lawn_patch.copy()
        foot_y = 192
        cx = pw // 2
        cr = c_im.resize(c_sz, Image.Resampling.LANCZOS)
        bg.alpha_composite(cr, (cx + c_off[0] - c_sz[0] // 2, foot_y + c_off[1] - c_sz[1] // 2))
        # Align zombie foot center offset (103 * 0.78 = 80.34 below frame center)
        zx = cx - z_im.width // 2
        zy = foot_y - (z_im.height // 2 + round(103 * 0.78))
        bg.alpha_composite(z_im, (zx, zy))
        board.paste(bg.convert("RGB"), (i * pw, row_h * 2 + 28))
        dr.text((i * pw + 8, row_h * 2 + 6), label, font=font, fill=(255, 246, 195))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    board.save(out_path)
    print(f"[PREVIEW] Saved {out_path} ({board.size})")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--radial-a", required=True)
    parser.add_argument("--radial-b", required=True)
    parser.add_argument("--skid", required=True)
    parser.add_argument("--slash", required=True)
    args = parser.parse_args()

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    gdign = PROJECT / "tmp" / ".gdignore"
    if not gdign.exists():
        gdign.write_text("", encoding="utf-8")

    specs = [
        ("radial_a", args.radial_a, (256, 148), "boss_crack_radial_a.png"),
        ("radial_b", args.radial_b, (256, 148), "boss_crack_radial_b.png"),
        ("skid", args.skid, (280, 104), "boss_crack_skid.png"),
        ("slash", args.slash, (180, 220), "boss_crack_slash.png"),
    ]
    outputs: dict[str, Image.Image] = {}
    for key, src_path, sz, out_name in specs:
        im = Image.open(src_path)
        cut = remove_white_and_decontaminate(im)
        final = trim_and_fit(cut, sz, margin=6)
        dest = OUT_DIR / out_name
        final.save(dest, optimize=True)
        outputs[key] = final
        print(f"[OUT] {dest} size={final.size} src={Path(src_path).name}")

    build_preview(outputs, PREVIEW_DIR / "preview_on_lawn.png")


if __name__ == "__main__":
    main()
