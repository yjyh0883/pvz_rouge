#!/usr/bin/env python3
"""Cut out the 3x3 fog_sprayer modular parts sheet."""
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
    "fog_cart_body", "cart_wheel", "mist_puff",
)


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "fog_sprayer_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "mist_puff":
            cut = rig.remove_white_bg(cell, thr=245, sat_max=10, punch_enclosed=False)
        else:
            cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = bake12.keep_main_component(cut)
        if key == "fog_cart_body":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.68), int(cut.height * 0.14), cut.width, int(cut.height * 0.60))
        elif key == "cart_wheel":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.25), int(cut.height * 0.20), int(cut.width * 0.80), int(cut.height * 0.82), thr=236, sat_max=18)
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    parts["near_leg_boot"] = parts.pop("leg_boot")
    parts["far_leg_boot"] = rc.darken(parts["near_leg_boot"], 0.82)
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(32, 36, 30))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    rc.render_components_overview("喷雾雾霾僵尸 (fog_sprayer) · 11 件组件", parts, HERE / "fog_sprayer_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
