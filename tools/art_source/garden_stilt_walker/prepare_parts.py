#!/usr/bin/env python3
"""Cut out the 3x3 garden_stilt_walker modular parts sheet into transparent PNGs + overview."""
from __future__ import annotations

import importlib.util
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
BAKE_12F_PATH = ROOT / "tools" / "bake_12f_walk_sheets.py"
RIG_TOOLS_PATH = ROOT / ".agents" / "skills" / "pvz-zombie-animation" / "scripts" / "zombie_rig_tools.py"

ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "leg_boot",
    "stilt_leg", "ribbon_tail", "broken_stilt",
)


def _load_mod(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _alpha_bbox(im: Image.Image, thr: int = 32):
    return im.getchannel("A").point(lambda x: 255 if x >= thr else 0).getbbox()


def _darken(im: Image.Image, factor: float) -> Image.Image:
    a = im.getchannel("A")
    rgb = ImageEnhance.Brightness(im.convert("RGB")).enhance(factor).convert("RGBA")
    rgb.putalpha(a)
    return rgb


def _punch_white_holes_in_region(im: Image.Image, x0: int, y0: int, x1: int, y1: int, thr: int = 232, sat_max: int = 20, min_px: int = 12, max_px: int = 4000) -> int:
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    cleared = 0
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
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
                for hx, hy in pts:
                    px[hx, hy] = (0, 0, 0, 0)
                cleared += len(pts)
    return cleared


def _font(size: int):
    for fp in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf"):
        if Path(fp).exists():
            return ImageFont.truetype(fp, size)
    return ImageFont.load_default(size=size)


def main() -> int:
    ingest = _load_mod("pvz_ingest_sw", INGEST_PATH)
    bake12 = _load_mod("pvz_bake12_sw", BAKE_12F_PATH)
    rig = _load_mod("pvz_rig_sw", RIG_TOOLS_PATH)

    src_path = HERE / "stilt_walker_parts_source.png"
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        rect = (w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3)
        cell = im.crop(rect)
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = bake12.keep_main_component(cut)
        if key == "stilt_leg":
            # Punch enclosed white gaps between wooden pole and footrest/calf (preserve off-white leg bindings!)
            c1 = _punch_white_holes_in_region(cut, int(cut.width * 0.45), int(cut.height * 0.25), int(cut.width * 0.72), int(cut.height * 0.65), thr=240, sat_max=14, min_px=10, max_px=3000)
            c2 = _punch_white_holes_in_region(cut, int(cut.width * 0.20), int(cut.height * 0.56), int(cut.width * 0.68), int(cut.height * 0.80), thr=240, sat_max=14, min_px=10, max_px=3000)
            print(f"[HOLE] stilt_leg gaps cleared={c1 + c2}")
        elif key == "head":
            c = _punch_white_holes_in_region(cut, int(cut.width * 0.05), 0, int(cut.width * 0.85), int(cut.height * 0.26), thr=240, sat_max=14)
            print(f"[HOLE] head hair loops cleared={c}")
        bb = _alpha_bbox(cut)
        assert bb is not None, f"Empty cutout for {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = _darken(cropped, 0.86)
        parts[key] = cropped

    parts["near_leg_boot"] = parts["leg_boot"]
    parts["far_leg_boot"] = _darken(parts["leg_boot"], 0.82)
    parts["near_stilt_leg"] = parts["stilt_leg"]
    parts["far_stilt_leg"] = _darken(parts["stilt_leg"], 0.82)
    # near_arm is bent forward-left; build stump strictly from upper vertical sleeve segment on the right side
    na = parts["near_arm"]
    upper_x0 = int(na.width * 0.42)
    upper_y1 = int(na.height * 0.58)
    upper = na.crop((upper_x0, 0, na.width, upper_y1))
    upper_stump = rig.build_arm_stump(upper, cut_ratio=0.60, bone_angle_deg=26.0, cavity_rgb=(24, 38, 28))
    stump_full = Image.new("RGBA", na.size, (0, 0, 0, 0))
    stump_full.alpha_composite(upper_stump, (upper_x0, 0))
    parts["near_arm_stump"] = stump_full
    del parts["leg_boot"]
    del parts["stilt_leg"]

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:15s} {img.size} bbox={_alpha_bbox(img)}")

    keys = list(parts.keys())
    tw, th = 220, 250
    cols = 6
    rows = (len(keys) + cols - 1) // cols
    ov = Image.new("RGBA", (tw * cols, th * rows + 46), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((14, 10), "踩高跷僵尸 (garden_stilt_walker) · 12 件组件", font=_font(22), fill=(235, 248, 240))
    for i, k in enumerate(keys):
        c_idx, r_idx = i % cols, i // cols
        x0, y0 = c_idx * tw + 8, 46 + r_idx * th + 6
        cw_t, ch_t = tw - 16, th - 36
        bg = Image.new("RGBA", (cw_t, ch_t), (68, 108, 62, 255))
        bd = ImageDraw.Draw(bg)
        for yy in range(0, ch_t, 16):
            for xx in range(0, cw_t, 16):
                if (xx // 16 + yy // 16) % 2 == 0:
                    bd.rectangle((xx, yy, min(cw_t - 1, xx + 15), min(ch_t - 1, yy + 15)), fill=(82, 124, 74, 255))
        sub = parts[k].copy()
        sub.thumbnail((cw_t - 12, ch_t - 12), Image.Resampling.LANCZOS)
        bg.alpha_composite(sub, ((cw_t - sub.width) // 2, (ch_t - sub.height) // 2))
        ov.alpha_composite(bg, (x0, y0))
        dr.text((x0 + 2, y0 + ch_t + 4), k, font=_font(13), fill=(224, 246, 232))
    ov.convert("RGB").save(HERE / "stilt_walker_components.png", "PNG")
    print("[OVERVIEW]", HERE / "stilt_walker_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
