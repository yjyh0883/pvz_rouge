#!/usr/bin/env python3
"""Cut out the 3x3 leaf_blower modular parts sheet."""
from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import remake_common as rc

HERE = Path(__file__).resolve().parent
ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "leg_boot",
    "blower_pack", "blower_nozzle", "wind_blast",
)


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "leaf_blower_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "wind_blast":
            # Tighter threshold preserves pale cyan-white wind streaks despite open tail tip
            cut = rig.remove_white_bg(cell, thr=245, sat_max=10, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=16)
        else:
            cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
            cut = bake12.keep_main_component(cut)
        if key == "blower_pack":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.25), int(cut.height * 0.02), int(cut.width * 0.65), int(cut.height * 0.28))
        elif key == "blower_nozzle":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.42), int(cut.height * 0.12), int(cut.width * 0.72), int(cut.height * 0.42))
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    parts["near_leg_boot"] = parts.pop("leg_boot")
    # Build distinct patch-free far leg: remove yellow knee patch & stitch marks, darken 18-20%, soften highlights
    fl = parts["near_leg_boot"].copy()
    fw, fh = fl.size
    base_light = (162, 156, 23)
    base_mid = (138, 134, 20)
    # Cleanly repaint the entire knee-patch bounding zone (preserve outer dark silhouette + lower ripped hem)
    for y in range(int(fh * 0.295), int(fh * 0.525)):
        for x in range(int(fw * 0.22), int(fw * 0.585)):
            r, g, b, a = fl.getpixel((x, y))
            if a < 120:
                continue
            # Preserve only the left outer contour edge of the knee
            left_edge = next((lx for lx in range(int(fw * 0.18), int(fw * 0.45)) if fl.getpixel((lx, y))[3] > 120), int(fw * 0.22))
            if x < left_edge + 5:
                continue
            # Skip ripped lower hem tip near y > 0.495 if already dark hem line
            if y > int(fh * 0.495) and max(r, g, b) < 55:
                continue
            t = max(0.0, min(1.0, (x - left_edge - 5) / max(1.0, fw * 0.30)))
            nr = int(base_light[0] * (1.0 - t) + base_mid[0] * t)
            ng = int(base_light[1] * (1.0 - t) + base_mid[1] * t)
            nb = int(base_light[2] * (1.0 - t) + base_mid[2] * t)
            fl.putpixel((x, y), (nr, ng, nb, a))
    # Subtle shifted crease mark slightly lower on far knee so folds don't mirror near leg
    from PIL import ImageDraw
    fd = ImageDraw.Draw(fl)
    fd.line([(fw * 0.32, fh * 0.44), (fw * 0.45, fh * 0.47)], fill=(72, 68, 14, 235), width=2)
    parts["far_leg_boot"] = rc.make_far_depth(fl, brightness=0.80, contrast=0.88)
    parts["blower_pack_charred"] = rc.char_scorch(parts["blower_pack"], darkness=0.38, tint=(38, 30, 26))
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(36, 30, 22))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:20s} {img.size}")

    rc.render_components_overview("鼓风吹叶僵尸 (leaf_blower) · 12 件组件", parts, HERE / "leaf_blower_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
