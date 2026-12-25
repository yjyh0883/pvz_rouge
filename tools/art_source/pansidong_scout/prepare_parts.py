#!/usr/bin/env python3
"""Cut out the 3x3 pansidong_scout modular parts sheet into transparent PNGs + overview."""
from __future__ import annotations

import shutil
import sys
from pathlib import Path
from PIL import Image

sys.dont_write_bytecode = True

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(ROOT / "tools" / "art_source"))
import remake_common as rc

SRC = HERE / "scout_parts_source.png"
PDIR = HERE / "parts"
OVERVIEW = HERE / "scout_components.png"

ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "near_leg_boot",
    "far_leg_boot", "silk_scarf", "near_arm_stump",
)


def find_gutters_3(gray: Image.Image, axis: str) -> list[int]:
    """Find two cleanest white gutter lines splitting an image into 3 cells."""
    w, h = gray.size
    px = gray.load()
    size = w if axis == "x" else h
    other = h if axis == "x" else w
    cuts = []
    for frac in (1.0 / 3.0, 2.0 / 3.0):
        c0 = int(size * frac)
        lo, hi = max(1, int(size * (frac - 0.10))), min(size - 2, int(size * (frac + 0.10)))
        best_pos, best_score = c0, 10**12
        for pos in range(lo, hi):
            ink = 0
            for o in range(0, other, 2):
                val = px[pos, o] if axis == "x" else px[o, pos]
                if val < 240:
                    ink += 1
            if ink < best_score or (ink == best_score and abs(pos - c0) < abs(best_pos - c0)):
                best_score, best_pos = ink, pos
        cuts.append(best_pos)
    return cuts


def main() -> None:
    ingest, _, rig = rc.get_pipeline_mods()
    PDIR.mkdir(parents=True, exist_ok=True)

    im = Image.open(SRC).convert("RGBA")
    gray = im.convert("L")
    xs = [0, *find_gutters_3(gray, "x"), im.width]
    ys = [0, *find_gutters_3(gray, "y"), im.height]
    print(f"[GRID] size={im.size} xs={xs} ys={ys}")

    parts: dict[str, Image.Image] = {}
    for idx, name in enumerate(ORDER):
        r, c = divmod(idx, 3)
        cell = im.crop((xs[c], ys[r], xs[c + 1], ys[r + 1]))
        # punch_ring_holes=False protects white eyeballs, teeth, silk wraps, and bone stump
        cut = ingest.remove_white_background(cell, max_work_dim=900, punch_ring_holes=False)
        cut = rc.keep_near_components(cut, min_px=40)
        bb = rc.alpha_bbox(cut, thr=20)
        if bb is None:
            raise RuntimeError(f"Empty cutout for {name}")
        # Verify nothing clipped at cell edges
        assert bb[0] > 0 and bb[1] > 0 and bb[2] < cell.width and bb[3] < cell.height, (
            f"Part {name} touches gutter edge: bb={bb} cell={cell.size}"
        )
        pad = 6
        x0, y0 = max(0, bb[0] - pad), max(0, bb[1] - pad)
        x1, y1 = min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)
        part = cut.crop((x0, y0, x1, y1))

        # Check enclosed white holes only inside silk_scarf loop/curls (avoid touching eyes/teeth/wraps/bone)
        if name == "silk_scarf":
            n_cleared = rc.punch_white_holes_in_region(
                part, 0, 0, part.width, part.height, thr=236, sat_max=16, min_px=20, max_px=12000
            )
            if n_cleared:
                print(f"[HOLE] {name}: cleared {n_cleared} trapped white px")
        elif name == "torso":
            # Ensure dark sleeve collar interior stays opaque; check small holes between silk straps if any
            n_cleared = rc.punch_white_holes_in_region(
                part, int(part.width * 0.55), int(part.height * 0.10), part.width, int(part.height * 0.60),
                thr=242, sat_max=10, min_px=40, max_px=5000,
            )
            if n_cleared:
                print(f"[HOLE] {name}: cleared {n_cleared} trapped white px")

        if name == "far_arm":
            part = rc.make_far_depth(part, brightness=0.88, contrast=0.94)
        elif name == "far_leg_boot":
            part = rc.make_far_depth(part, brightness=0.86, contrast=0.93)

        parts[name] = part
        out_p = PDIR / f"{name}.png"
        part.save(out_p, "PNG", optimize=True)
        print(f"[PART] {name:16s} {part.size}")

    rc.render_components_overview("盘丝斥候 (pansidong_scout) · 9 件古风手绘组件", parts, OVERVIEW)
    print(f"[DONE] Saved overview -> {OVERVIEW}")


if __name__ == "__main__":
    main()
