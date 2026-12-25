#!/usr/bin/env python3
"""Cut out the 3x3 mirror_magician parts sheet + 1x3 hand-drawn mirror damage strip."""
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
    "mirror_intact", "wand", "reflect_flash",
)


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "mirror_magician_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "reflect_flash":
            cut = rig.remove_white_bg(cell, thr=245, sat_max=10, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=16)
        else:
            cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
            cut = bake12.keep_main_component(cut)
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    # Hand-drawn 1x3 mirror damage strip (NO programmatic cracks/debris!)
    ds = Image.open(HERE / "mirror_damage_strip.png").convert("RGB")
    dw, dh = ds.size
    for j, dkey in enumerate(("mirror_dmg1", "mirror_dmg2", "mirror_broken")):
        cell = ds.crop((dw * j // 3, 0, dw * (j + 1) // 3, dh))
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        if dkey == "mirror_dmg2":
            # Punch missing triangular shard hole inside glass (pure white)
            c_n = rc.punch_white_holes_in_region(cut, int(cut.width * 0.14), int(cut.height * 0.10), int(cut.width * 0.72), int(cut.height * 0.52), thr=238, sat_max=14, min_px=60, max_px=20000)
            print(f"[HOLE] mirror_dmg2 shard cleared={c_n}")
        elif dkey == "mirror_broken":
            # Punch entire hollow oval center cleanly while preserving pale-cyan glass splinters
            c_n = rc.punch_white_holes_in_region(cut, int(cut.width * 0.12), int(cut.height * 0.06), int(cut.width * 0.82), int(cut.height * 0.62), thr=240, sat_max=12, min_px=100, max_px=120000)
            print(f"[HOLE] mirror_broken hollow cleared={c_n}")
        cut = bake12.keep_main_component(cut)
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {dkey}"
        pad = 6
        parts[dkey] = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))

    parts["near_leg_boot"] = parts.pop("leg_boot")
    far_src_path = HERE / "far_leg_boot_source.png"
    if far_src_path.exists():
        far_im = Image.open(far_src_path).convert("RGB")
        far_cut = ingest.remove_white_background(far_im, max_work_dim=800, punch_ring_holes=False)
        far_cut = bake12.keep_main_component(far_cut)
        fbb = rc.alpha_bbox(far_cut)
        assert fbb is not None, "Empty far_leg_boot_source"
        pad = 6
        far_tight = far_cut.crop(fbb)
        nh_in = parts["near_leg_boot"].height - 12
        nw_in = max(1, int(round(far_tight.width * nh_in / max(1, far_tight.height))))
        far_tight = far_tight.resize((nw_in, nh_in), rc.L)
        far_crop = Image.new("RGBA", (nw_in + 12, nh_in + 12), (0, 0, 0, 0))
        far_crop.alpha_composite(far_tight, (6, 6))
        parts["far_leg_boot"] = rc.make_far_depth(far_crop, brightness=0.80, contrast=0.88)
    else:
        parts["far_leg_boot"] = rc.make_far_depth(parts["near_leg_boot"], brightness=0.80, contrast=0.88)
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(36, 28, 36))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    rc.render_components_overview("镜盾魔术僵尸 (mirror_magician) · 14 件手绘组件", parts, HERE / "mirror_magician_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
