#!/usr/bin/env python3
"""天气 HUD 图标与气候特效批处理入库脚本（21 张）。

输入（不入库，位于 tmp/ 下）：
  tmp/素材合集/gemini/inbox/weather/*.png   21 张均匀实底原图（白底 / 品红底 / 纯青底 / 纯黑底）
输出：
  assets/generated_raw/weather_batch/*      原始图归档（不入 Git）
  assets/weather/*.png                      标准尺寸 RGBA 透明成品图
"""
from __future__ import annotations

import importlib.util
import math
import shutil
import sys
from collections import deque
from pathlib import Path
from PIL import Image

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
INBOX = ROOT / "tmp" / "素材合集" / "gemini" / "inbox" / "weather"
RAW_ARCHIVE = ROOT / "assets" / "generated_raw" / "weather_batch"
OUT_DIR = ROOT / "assets" / "weather"

# (filename, mode, size, pad, kwargs)
SPECS: list[tuple[str, str, tuple[int, int], int, dict]] = [
    # 11 HUD icons -> 64x64 (pad=4)
    ("icon_clear.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_heatwave.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_overcast.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_rain.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_thunder.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_snow.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_blizzard.png", "white", (64, 64), 4, {"punch": True}),
    ("icon_hail.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_haze_fog.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_dense_fog.png", "white", (64, 64), 4, {"punch": False}),
    ("icon_wind.png", "white", (64, 64), 4, {"punch": True}),
    # 10 VFX / clouds / ground / particles
    ("cloud_overcast.png", "white", (380, 140), 4, {"punch": False}),
    ("cloud_storm.png", "white", (380, 140), 4, {"punch": False}),
    ("puddle_var.png", "white", (176, 88), 4, {"punch": False}),
    ("frost_patch.png", "white", (140, 100), 4, {"punch": False, "thresh": 244, "sat_max": 16}),
    ("wind_leaf.png", "white", (64, 60), 4, {"punch": False}),
    ("hailstone.png", "chroma", (36, 36), 2, {"kind": "magenta"}),
    ("petal_flake.png", "chroma", (48, 48), 4, {"kind": "cyan"}),
    ("fog_puff.png", "black_alpha", (208, 176), 8, {}),
    ("hail_impact.png", "black_alpha", (96, 64), 4, {}),
    ("lightning_bolt.png", "black_alpha", (128, 256), 4, {}),
]


def load_ingest_module():
    spec = importlib.util.spec_from_file_location("pvz_ingest_gemini_batch", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _resize_max(im: Image.Image, max_dim: int = 800) -> Image.Image:
    rgba = im.convert("RGBA")
    if max_dim > 0 and max(rgba.width, rgba.height) > max_dim:
        sc = float(max_dim) / float(max(rgba.width, rgba.height))
        rgba = rgba.resize(
            (max(1, int(round(rgba.width * sc))), max(1, int(round(rgba.height * sc)))),
            Image.Resampling.LANCZOS,
        )
    return rgba


def _median_corners(px, w: int, h: int) -> tuple[int, int, int]:
    pts = [(4, 4), (max(0, w - 5), 4), (4, max(0, h - 5)), (max(0, w - 5), max(0, h - 5))]
    cs = [px[x, y][:3] for x, y in pts]
    return (
        sorted(c[0] for c in cs)[1],
        sorted(c[1] for c in cs)[1],
        sorted(c[2] for c in cs)[1],
    )


def remove_chroma_bg(im: Image.Image, kind: str) -> Image.Image:
    rgba = _resize_max(im, 800)
    w, h = rgba.size
    px = rgba.load()
    br, bg, bb = _median_corners(px, w, h)

    def color_dist(r: int, g: int, b: int) -> float:
        return math.sqrt((r - br) ** 2 + (g - bg) ** 2 + (b - bb) ** 2)

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if color_dist(r, g, b) <= 85.0:
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            r, g, b, _ = px[x, y]
            if color_dist(r, g, b) <= 85.0:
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
                if not visited[nidx]:
                    r, g, b, _ = px[nx, ny]
                    if color_dist(r, g, b) <= 85.0:
                        visited[nidx] = 1
                        q.append((nx, ny))

    # Smooth 1-2px edge feathering + spill suppression adjacent to transparent pixels
    updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            adj_zero = any(
                px[x + ox, y + oy][3] == 0
                for ox in (-2, -1, 0, 1, 2)
                for oy in (-2, -1, 0, 1, 2)
                if (ox != 0 or oy != 0) and 0 <= x + ox < w and 0 <= y + oy < h
            )
            if not adj_zero:
                continue
            d = color_dist(r, g, b)
            na = a
            if d <= 85.0:
                na = 0
            elif d < 145.0:
                na = min(a, int(round((d - 85.0) / 60.0 * 255.0)))
            nr, ng, nb = r, g, b
            if d < 160.0 and na > 0:
                if kind == "magenta":
                    excess = (r + b) * 0.5 - g
                    if excess > 50.0:
                        cap = int(round(g + 35.0))
                        nr = min(r, cap)
                        nb = min(b, cap)
                elif kind == "cyan":
                    excess = (g + b) * 0.5 - r
                    if excess > 50.0:
                        cap = int(round(r + 35.0))
                        ng = min(g, cap)
                        nb = min(b, cap)
            updates.append((x, y, (0, 0, 0, 0) if na < 16 else (nr, ng, nb, na)))
    for x, y, col in updates:
        px[x, y] = col
    return rgba


def remove_black_alpha(im: Image.Image) -> Image.Image:
    rgba = _resize_max(im, 800)
    w, h = rgba.size
    px = rgba.load()
    br, bg, bb = _median_corners(px, w, h)
    floor = max(br, bg, bb) + 6
    denom = max(1.0, 255.0 - float(floor))
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            rr = max(0, r - floor)
            gg = max(0, g - floor)
            bb2 = max(0, b - floor)
            m = max(rr, gg, bb2)
            if m <= 0:
                px[x, y] = (0, 0, 0, 0)
            else:
                a = min(255, int(round(m * 255.0 / denom)))
                if a < 3:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    out_r = min(255, int(round(rr * 255.0 / float(m))))
                    out_g = min(255, int(round(gg * 255.0 / float(m))))
                    out_b = min(255, int(round(bb2 * 255.0 / float(m))))
                    px[x, y] = (out_r, out_g, out_b, a)
    return rgba


def fit_canvas(cut: Image.Image, size: tuple[int, int], pad: int) -> Image.Image:
    bb = cut.getbbox()
    if bb is None:
        raise ValueError("Empty cutout bbox")
    crop = cut.crop(bb)
    tw, th = size
    inner_w = max(1, tw - pad * 2)
    inner_h = max(1, th - pad * 2)
    sc = min(inner_w / float(crop.width), inner_h / float(crop.height))
    nw = max(1, int(round(crop.width * sc)))
    nh = max(1, int(round(crop.height * sc)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    out.alpha_composite(resized, ((tw - nw) // 2, (th - nh) // 2))
    return out


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    ingest = load_ingest_module()
    RAW_ARCHIVE.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for fn, mode, size, pad, kw in SPECS:
        src = INBOX / fn
        if not src.exists():
            raise FileNotFoundError(f"Missing inbox asset: {src}")
        shutil.copy2(src, RAW_ARCHIVE / fn)
        with Image.open(src) as im:
            if mode == "white":
                cut = ingest.remove_white_background(
                    im,
                    threshold=int(kw.get("thresh", 236)),
                    sat_max=int(kw.get("sat_max", 28)),
                    max_work_dim=800,
                    punch_ring_holes=bool(kw.get("punch", False)),
                )
            elif mode == "chroma":
                cut = remove_chroma_bg(im, str(kw["kind"]))
            elif mode == "black_alpha":
                cut = remove_black_alpha(im)
            else:
                raise ValueError(f"Unknown mode: {mode}")
        out = fit_canvas(cut, size, pad)
        out.save(OUT_DIR / fn, "PNG")
        print(f"[OK] {fn:22s} mode={mode:11s} -> {out.size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
