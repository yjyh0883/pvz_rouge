#!/usr/bin/env python3
"""Cut out the 3x3 paint_vandal modular parts sheet."""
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
    "paint_roller", "paint_bucket", "paint_splash",
)


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "paint_vandal_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = rc.keep_near_components(cut, min_px=16) if key == "paint_splash" else bake12.keep_main_component(cut)
        if key == "paint_bucket":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.25), int(cut.height * 0.04), int(cut.width * 0.78), int(cut.height * 0.36))
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    parts["near_leg_boot"] = parts.pop("leg_boot")
    # Build distinct clean-denim far leg: remove grey/taupe paint splats on thigh, dampen shoe-toe highlight, darken 20%
    fl = parts["near_leg_boot"].copy()
    fw, fh = fl.size
    for y in range(int(fh * 0.145), int(fh * 0.34)):
        # Sample clean blue denim left of splats on the same row
        rr, rg, rb, _ = fl.getpixel((int(fw * 0.46), y))
        for x in range(int(fw * 0.48), int(fw * 0.74)):
            r, g, b, a = fl.getpixel((x, y))
            if a < 120:
                continue
            # Grey/taupe paint splats have low blue-minus-red separation vs denim shorts
            if (b - r) < 20 and max(r, g, b) > 70 and not (x > fw * 0.70 and r < 40):
                t = (x - fw * 0.46) / max(1.0, fw * 0.28)
                mult = 1.0 - 0.18 * max(0.0, min(1.0, t))
                fl.putpixel((x, y), (int(rr * mult), int(rg * mult), int(rb * mult), a))
    # Dampen bright brown shoe-toe specular patch for background leg depth
    for y in range(int(fh * 0.76), int(fh * 0.90)):
        for x in range(int(fw * 0.10), int(fw * 0.36)):
            r, g, b, a = fl.getpixel((x, y))
            if a > 120 and r > 120 and g > 95:
                fl.putpixel((x, y), (int(r * 0.74), int(g * 0.72), int(b * 0.70), a))
    parts["far_leg_boot"] = rc.make_far_depth(fl, brightness=0.80, contrast=0.88)
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(36, 30, 22))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    rc.render_components_overview("涂鸦刷漆僵尸 (paint_vandal) · 11 件组件", parts, HERE / "paint_vandal_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
