#!/usr/bin/env python3
"""Bake armless headless stagger frames (lost_head_walk / lost_head_eat) for Zombotany zombies.

Reuses assets/zombies/basic/sheet.png rows 2 (walk_armless) and 3 (eat_armless),
strips the head via bake_zombotany_sheets landmarks, adds a PvZ1 severed neck stump,
and aligns onto the exact 166x144 canvas / y=144 sole line of assets/zombies/basic/die/.
"""
from __future__ import annotations

import pathlib
import sys
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from bake_zombotany_sheets import measure_landmarks, erase_zombie_head  # noqa: E402

BASIC_SHEET = ROOT / "assets" / "zombies" / "basic" / "sheet.png"
SRC_CW, SRC_CH = 123, 187
OUT_W, OUT_H = 166, 144
GROUND = 144
# Center shift so standing torso X matches basic/die/frame_00.png (torso x=100..153, cx=126)
# In basic sheet (123x187), torso sits around x=58..105 (cx=82) -> dx = +44
# Align sole y=159 in 187 -> y=144 in 144 -> dy = -15
ALIGN_DX = 50
ALIGN_DY = -15
S = 3


def draw_neck_stump(can: Image.Image, nx: float, ny: float, rx: float = 5.4, ry: float = 3.8, tilt_deg: float = 24.0) -> None:
    cw = int((rx * 2 + 12) * S)
    ch = int((ry * 2 + 12) * S)
    ov = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    dr = ImageDraw.Draw(ov)
    cx, cy = cw * 0.5, ch * 0.5
    dr.ellipse((cx - (rx + 1.5) * S, cy - (ry + 1.5) * S, cx + (rx + 1.5) * S, cy + (ry + 1.5) * S), fill=(36, 22, 12, 255))
    dr.ellipse((cx - rx * S, cy - ry * S, cx + rx * S, cy + ry * S), fill=(138, 36, 30, 255))
    dr.ellipse((cx - rx * 0.7 * S, cy - ry * 0.65 * S, cx + rx * 0.7 * S, cy + ry * 0.65 * S), fill=(182, 56, 48, 255))
    dr.ellipse((cx - rx * 0.42 * S, cy - ry * 0.48 * S, cx + rx * 0.42 * S, cy + ry * 0.48 * S), fill=(40, 26, 14, 255))
    dr.ellipse((cx - rx * 0.30 * S, cy - ry * 0.34 * S, cx + rx * 0.30 * S, cy + ry * 0.34 * S), fill=(240, 233, 210, 255))
    ov = ov.rotate(tilt_deg, resample=Image.Resampling.BICUBIC, expand=True)
    ov_sm = ov.resize((max(1, ov.width // S), max(1, ov.height // S)), Image.Resampling.LANCZOS)
    can.alpha_composite(ov_sm, (int(round(nx - ov_sm.width * 0.5)), int(round(ny - ov_sm.height * 0.5))))


def strip_floating_bits(im: Image.Image, max_y: int) -> Image.Image:
    """Remove any tiny leftover hair/outline specks above max_y."""
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    from collections import deque
    for y in range(min(h, max_y)):
        for x in range(w):
            i = y * w + x
            if seen[i] or px[x, y][3] == 0:
                continue
            q = deque([(x, y)])
            seen[i] = 1
            comp = []
            touches_body = False
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cy >= max_y + 12:
                    touches_body = True
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not seen[ni] and px[nx, ny][3] > 20:
                            seen[ni] = 1
                            q.append((nx, ny))
            if not touches_body and len(comp) < 120:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)
    return im


def build_frame(src: Image.Image, protect_raised_arm: bool = False) -> Image.Image:
    lm = measure_landmarks(src)
    headless = erase_zombie_head(src, lm)
    if protect_raised_arm:
        w, h = src.size
        spx = src.load(); hpx = headless.load()
        hand_right_x = int(lm["tx"] - 22)
        hand_top_y = int(lm["ey"] + 16)
        for y in range(hand_top_y, h):
            for x in range(0, max(0, hand_right_x)):
                if hpx[x, y][3] == 0 and spx[x, y][3] > 20:
                    r, g, b, a = spx[x, y]
                    if not (r > 200 and g > 200 and b > 180):
                        hpx[x, y] = (r, g, b, a)
    headless = strip_floating_bits(headless, int(lm["sy"] + 10))
    nx = lm["tx"] * 0.42 + lm["sx"] * 0.58 + 1.0
    ny = lm["sy"] + 8.0
    draw_neck_stump(headless, nx, ny)
    out = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    out.alpha_composite(headless, (ALIGN_DX, ALIGN_DY))
    # Clamp strictly to bottom ground line y=144
    bb = out.getchannel("A").point(lambda a: 255 if a > 30 else 0).getbbox()
    if bb and bb[3] != GROUND:
        shifted = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
        shifted.alpha_composite(out, (0, GROUND - bb[3]))
        out = shifted
    return out


def make_strip(frames: list[Image.Image], title: str) -> Image.Image:
    cols = min(6, len(frames))
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * OUT_W, rows * OUT_H), (236, 240, 232, 255))
    dr = ImageDraw.Draw(sheet)
    for i, fr in enumerate(frames):
        r, c = divmod(i, cols)
        x0, y0 = c * OUT_W, r * OUT_H
        dr.line((x0, y0 + GROUND - 1, x0 + OUT_W, y0 + GROUND - 1), fill=(100, 145, 90, 255), width=2)
        sheet.alpha_composite(fr, (x0, y0))
        dr.text((x0 + 4, y0 + 4), f"{title} f{i:02d}", fill=(30, 30, 30, 255))
    return sheet


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else "preview"
    sh = Image.open(BASIC_SHEET).convert("RGBA")
    review = ROOT / "tmp" / "zbot_death_review"
    review.mkdir(parents=True, exist_ok=True)
    # Row 2 = walk_armless (24f), Row 3 = eat_armless (20f)
    jobs = [
        ("lost_head_walk", 2, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22]),
        ("lost_head_eat", 3, [0, 2, 4, 6, 8, 10, 12, 18]),
    ]
    for name, row, indices in jobs:
        frames = []
        for idx in indices:
            cell = sh.crop((idx * SRC_CW, row * SRC_CH, (idx + 1) * SRC_CW, (row + 1) * SRC_CH))
            frames.append(build_frame(cell, name == "lost_head_eat"))
        make_strip(frames, name).save(review / f"{name}.png")
        if mode == "apply":
            dst = ROOT / "assets" / "zombies" / "zbot_armless" / name
            dst.mkdir(parents=True, exist_ok=True)
            for old in dst.glob("frame_*.png"):
                old.unlink()
            for i, fr in enumerate(frames):
                fr.save(dst / f"frame_{i:02d}.png")
        print(f"zbot_armless/{name}: {len(frames)} frames")

    # Side-by-side seam check against basic/die/frame_00.png
    die0 = Image.open(ROOT / "assets" / "zombies" / "basic" / "die" / "frame_00.png").convert("RGBA")
    walk0 = Image.open(review / "lost_head_walk.png").crop((0, 0, OUT_W, OUT_H))
    comp = Image.new("RGBA", (OUT_W * 3, OUT_H), (236, 240, 232, 255))
    comp.alpha_composite(walk0, (0, 0))
    comp.alpha_composite(die0, (OUT_W, 0))
    ghost = walk0.copy()
    ghost.alpha_composite(die0.point(lambda a: a // 2 if a else 0), (0, 0))
    comp.alpha_composite(ghost, (OUT_W * 2, 0))
    dr = ImageDraw.Draw(comp)
    dr.text((6, 6), "lh_walk f0", fill=(20, 20, 20, 255))
    dr.text((OUT_W + 6, 6), "basic die f0", fill=(20, 20, 20, 255))
    dr.text((OUT_W * 2 + 6, 6), "overlay", fill=(20, 20, 20, 255))
    comp.save(review / "seam_compare.png")
    print(f"Done mode={mode}")


if __name__ == "__main__":
    main()
