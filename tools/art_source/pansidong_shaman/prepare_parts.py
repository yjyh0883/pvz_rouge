#!/usr/bin/env python3
"""Cut out the 3x3 pansidong_shaman modular parts sheet into transparent PNGs + overview."""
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
    "head", "robe_upper", "near_arm",
    "far_arm", "robe_skirt", "leg_boot",
    "lantern_staff", "pouch",
)


def _load_mod(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, str(path))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _alpha_bbox(im: Image.Image, thr: int = 32):
    return im.getchannel("A").point(lambda x: 255 if x >= thr else 0).getbbox()


def _punch_white_holes_in_region(im: Image.Image, x0: int, y0: int, x1: int, y1: int, thr: int = 230, sat_max: int = 22, min_px: int = 25, max_px: int = 12000) -> int:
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


def _darken(im: Image.Image, factor: float) -> Image.Image:
    a = im.getchannel("A")
    rgb = ImageEnhance.Brightness(im.convert("RGB")).enhance(factor).convert("RGBA")
    rgb.putalpha(a)
    return rgb


def _font(size: int):
    for fp in ("C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/simhei.ttf"):
        if Path(fp).exists():
            return ImageFont.truetype(fp, size)
    return ImageFont.load_default(size=size)


def main() -> int:
    ingest = _load_mod("pvz_ingest_sh", INGEST_PATH)
    bake12 = _load_mod("pvz_bake12_sh", BAKE_12F_PATH)
    rig = _load_mod("pvz_rig_sh", RIG_TOOLS_PATH)

    src_path = HERE / "shaman_parts_source.png"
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
        if key == "head":
            # Punch ONLY white gaps inside spider-leg arches (above eye line and right side)
            c1 = _punch_white_holes_in_region(cut, 0, 0, cut.width, int(cut.height * 0.40), thr=228, sat_max=22)
            c2 = _punch_white_holes_in_region(cut, int(cut.width * 0.56), int(cut.height * 0.25), cut.width, int(cut.height * 0.72), thr=228, sat_max=22)
            print(f"[HOLE] head spider-arch gaps cleared={c1 + c2}")
        elif key == "lantern_staff":
            # Punch enclosed white gap in crook/cobweb between lantern cord & wood
            c = _punch_white_holes_in_region(cut, 0, 0, cut.width, int(cut.height * 0.36), thr=230, sat_max=20)
            print(f"[HOLE] lantern_staff crook gaps cleared={c}")
        elif key == "pouch":
            c = _punch_white_holes_in_region(cut, int(cut.width * 0.35), 0, cut.width, int(cut.height * 0.45), thr=232, sat_max=18)
            print(f"[HOLE] pouch string loop cleared={c}")
        bb = _alpha_bbox(cut)
        assert bb is not None, f"Empty cutout for {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = _darken(cropped, 0.88)
        parts[key] = cropped

    left_src = HERE / "near_arm_left_source.png"
    if left_src.exists():
        # Archive previous right-hand near_arm so only true LEFT arm participates in baking
        (pdir / "near_arm_right_unused.png").write_bytes((pdir / "near_arm.png").read_bytes()) if (pdir / "near_arm.png").exists() else None
        lim = Image.open(left_src).convert("RGB")
        lcut = ingest.remove_white_background(lim, max_work_dim=900, punch_ring_holes=False)
        lcut = bake12.keep_main_component(lcut)
        lbb = _alpha_bbox(lcut)
        assert lbb is not None, "Empty cutout for near_arm_left_source.png"
        pad = 6
        parts["near_arm"] = lcut.crop((max(0, lbb[0] - pad), max(0, lbb[1] - pad), min(lcut.width, lbb[2] + pad), min(lcut.height, lbb[3] + pad)))
        print(f"[LEFT_ARM] Replaced near_arm from {left_src.name} -> {parts['near_arm'].size}")

    parts["near_leg_boot"] = parts["leg_boot"]
    parts["far_leg_boot"] = _darken(parts["leg_boot"], 0.82)
    # Build stump from upper vertical sleeve only (exclude horizontal forearm/fist on the left)
    na = parts["near_arm"]
    upper = na.crop((int(na.width * 0.62), 0, na.width, int(na.height * 0.50)))
    upper_stump = rig.build_arm_stump(upper, cut_ratio=0.58, bone_angle_deg=28.0, cavity_rgb=(32, 22, 38))
    stump_full = Image.new("RGBA", na.size, (0, 0, 0, 0))
    stump_full.alpha_composite(upper_stump, (int(na.width * 0.62), 0))
    parts["near_arm_stump"] = stump_full
    del parts["leg_boot"]

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:15s} {img.size} bbox={_alpha_bbox(img)}")

    keys = list(parts.keys())
    tw, th = 220, 250
    cols = 5
    rows = (len(keys) + cols - 1) // cols
    ov = Image.new("RGBA", (tw * cols, th * rows + 46), (24, 34, 42, 255))
    dr = ImageDraw.Draw(ov)
    dr.text((14, 10), "盘丝灯巫 (pansidong_shaman) · 10 件组件", font=_font(22), fill=(235, 248, 240))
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
    ov.convert("RGB").save(HERE / "shaman_components.png", "PNG")
    print("[OVERVIEW]", HERE / "shaman_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
