#!/usr/bin/env python3
"""Cut out the 3x3 pansidong_spinner modular parts sheet into transparent PNGs + overview."""
from __future__ import annotations

import importlib.util
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFont

sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
BAKE_12F_PATH = ROOT / "tools" / "bake_12f_walk_sheets.py"
RIG_TOOLS_PATH = ROOT / ".agents" / "skills" / "pvz-zombie-animation" / "scripts" / "zombie_rig_tools.py"

ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "near_leg_boot",
    "far_leg_boot", "spool_pack", "silk_hank",
)
LABELS = (
    "头与颈", "封肩上衣", "近侧手臂",
    "远侧手臂", "腰绳下摆", "近侧腿鞋",
    "远侧腿鞋", "木质纺锤", "松散丝束",
    "断臂残肢",
)


def _load_mod(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _alpha_bbox(im: Image.Image, thr: int = 32):
    return im.getchannel("A").point(lambda x: 255 if x >= thr else 0).getbbox()


def _punch_pure_white_hole(im: Image.Image, seed_xy: tuple[int, int], thr: int = 232, sat_max: int = 22) -> int:
    """Flood-fill an enclosed pure-white gap inside a strap/loop (with 1px anti-halo trim)."""
    w, h = im.size
    px = im.load()
    sx, sy = seed_xy
    if not (0 <= sx < w and 0 <= sy < h):
        return 0
    def is_white(r: int, g: int, b: int, a: int) -> bool:
        return a > 0 and r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat_max
    if not is_white(*px[sx, sy]):
        return 0
    seen = bytearray(w * h)
    q: deque[tuple[int, int]] = deque([(sx, sy)])
    seen[sy * w + sx] = 1
    pts: list[tuple[int, int]] = []
    while q:
        cx, cy = q.popleft()
        pts.append((cx, cy))
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h:
                ni = ny * w + nx
                if not seen[ni] and is_white(*px[nx, ny]):
                    seen[ni] = 1
                    q.append((nx, ny))
    # Safety: never accidentally erase large regions
    if len(pts) > int(w * h * 0.12):
        return 0
    for x, y in pts:
        px[x, y] = (0, 0, 0, 0)
    # 1-pass soft anti-halo on border of punched hole
    pt_set = set(pts)
    adj: list[tuple[int, int]] = []
    for x, y in pts:
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in pt_set and px[nx, ny][3] > 0:
                r, g, b, a = px[nx, ny]
                lum = (r + g + b) / 3.0
                sat = max(r, g, b) - min(r, g, b)
                if lum >= 210 and sat <= 28:
                    adj.append((nx, ny))
    for x, y in adj:
        r, g, b, a = px[x, y]
        lum = (r + g + b) / 3.0
        if lum >= 232:
            px[x, y] = (0, 0, 0, 0)
        else:
            px[x, y] = (r, g, b, int(a * max(0.0, (240.0 - lum) / 32.0)))
    return len(pts)


def _find_enclosed_pure_white_gaps(im: Image.Image, min_px: int = 80, max_px: int = 9000, thr: int = 246, sat_max: int = 8) -> list[tuple[int, int, int, tuple[int, int]]]:
    """List enclosed near-pure-white regions (area, cx, cy, seed) so we can safely clear strap/loop holes."""
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    out = []
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i]:
                continue
            r, g, b, a = px[x, y]
            if a == 0 or not (r >= thr and g >= thr and b >= thr and (max(r, g, b) - min(r, g, b)) <= sat_max):
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            pts = []
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not seen[ni]:
                            nr, ng, nb, na = px[nx, ny]
                            if na > 0 and nr >= thr and ng >= thr and nb >= thr and (max(nr, ng, nb) - min(nr, ng, nb)) <= sat_max:
                                seen[ni] = 1
                                q.append((nx, ny))
            if min_px <= len(pts) <= max_px:
                mcx = sum(p[0] for p in pts) // len(pts)
                mcy = sum(p[1] for p in pts) // len(pts)
                out.append((len(pts), mcx, mcy, pts[0]))
    return out


def _font(size: int):
    for fp in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf"):
        if Path(fp).exists():
            return ImageFont.truetype(fp, size)
    return ImageFont.load_default(size=size)


def main() -> int:
    ingest = _load_mod("pvz_ingest_sp", INGEST_PATH)
    bake12 = _load_mod("pvz_bake12_sp", BAKE_12F_PATH)
    rig = _load_mod("pvz_rig_sp", RIG_TOOLS_PATH)

    src_path = HERE / "spinner_parts_source.png"
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    print(f"[SRC] {src_path.name} {w}x{h}")

    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        rect = (w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3)
        cell = im.crop(rect)
        # MUST keep punch_ring_holes=False so white silk thread & eye whites stay opaque!
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = bake12.keep_main_component(cut)
        if key == "spool_pack":
            gaps = _find_enclosed_pure_white_gaps(cut, min_px=120, max_px=10000, thr=245, sat_max=8)
            print("[SPOOL_WHITE_GAPS]", [(a, cx, cy) for a, cx, cy, _ in gaps])
            # Only punch strap gap (left side of spool center) and bottom string loop (bottom quarter)
            bb0 = _alpha_bbox(cut)
            if bb0:
                bx0, by0, bx1, by1 = bb0
                for area, cx, cy, seed in gaps:
                    rel_x = (cx - bx0) / max(1, bx1 - bx0)
                    rel_y = (cy - by0) / max(1, by1 - by0)
                    if (rel_x < 0.30 and 0.25 < rel_y < 0.85) or (rel_y > 0.78):
                        n = _punch_pure_white_hole(cut, seed, thr=236, sat_max=18)
                        print(f"  punched spool gap ({cx},{cy}) rel=({rel_x:.2f},{rel_y:.2f}) cleared={n}")
        elif key == "silk_hank":
            gaps = _find_enclosed_pure_white_gaps(cut, min_px=120, max_px=20000, thr=242, sat_max=12)
            print("[SILK_WHITE_GAPS]", [(a, cx, cy) for a, cx, cy, _ in gaps])
            for area, cx, cy, seed in gaps:
                n = _punch_pure_white_hole(cut, seed, thr=236, sat_max=18)
                print(f"  punched silk gap ({cx},{cy}) cleared={n}")
        bb = _alpha_bbox(cut)
        assert bb is not None, f"Empty cutout for {key}"
        assert min(bb[0], bb[1], cut.width - bb[2], cut.height - bb[3]) >= 2, f"{key} touches cell border: {bb} in {cut.size}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key.startswith("far_"):
            a = cropped.getchannel("A")
            rgb = ImageEnhance.Brightness(cropped.convert("RGB")).enhance(0.85).convert("RGBA")
            rgb.putalpha(a)
            cropped = rgb
        parts[key] = cropped

    # Build authentic PvZ1 torn sleeve stump + double-knobby bone on near_arm canvas
    parts["near_arm_stump"] = rig.build_arm_stump(
        parts["near_arm"],
        cut_ratio=0.33,
        bone_angle_deg=30.0,
        cavity_rgb=(36, 30, 38),
    )

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:15s} {img.size} bbox={_alpha_bbox(img)}")

    # Render checkerboard overview (5 cols x 2 rows)
    tw, th = 260, 290
    ov = Image.new("RGBA", (tw * 5, th * 2 + 52), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((16, 12), "盘丝纺锤僵尸 (pansidong_spinner) · 10 件独立透明组件", font=_font(24), fill=(235, 248, 240))
    for i, k in enumerate(list(ORDER) + ["near_arm_stump"]):
        c_idx = i % 5
        r_idx = i // 5
        x0 = c_idx * tw + 10
        y0 = 52 + r_idx * th + 8
        cw_t, ch_t = tw - 20, th - 40
        bg = Image.new("RGBA", (cw_t, ch_t), (68, 108, 62, 255))
        bd = ImageDraw.Draw(bg)
        for yy in range(0, ch_t, 16):
            for xx in range(0, cw_t, 16):
                if (xx // 16 + yy // 16) % 2 == 0:
                    bd.rectangle((xx, yy, min(cw_t - 1, xx + 15), min(ch_t - 1, yy + 15)), fill=(82, 124, 74, 255))
        sub = parts[k].copy()
        sub.thumbnail((cw_t - 16, ch_t - 16), Image.Resampling.LANCZOS)
        bg.alpha_composite(sub, ((cw_t - sub.width) // 2, (ch_t - sub.height) // 2))
        ov.alpha_composite(bg, (x0, y0))
        dr.text((x0 + 4, y0 + ch_t + 6), f"{LABELS[i]} ({k})", font=_font(13), fill=(224, 246, 232))
    out_ov = HERE / "spinner_components.png"
    ov.convert("RGB").save(out_ov, "PNG")
    print("[OVERVIEW]", out_ov)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
