#!/usr/bin/env python3
"""Cut out the 3x3 lightning_rod parts sheet + user's hand-drawn broken bare-rib umbrella."""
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
    "umbrella_intact", "umbrella_dmg1", "lightning_arc",
)


def _build_tall_upright_umbrella(im: Image.Image, extra_ratio: float = 0.34, band_y0: float = 0.67, band_y1: float = 0.76) -> Image.Image:
    """Pre-straighten umbrella (+27.5 deg) and extend the bare vertical steel shaft seamlessly."""
    rot = im.rotate(27.5, resample=rc.B, expand=True)
    bb = rc.alpha_bbox(rot)
    assert bb is not None, "Empty rotated umbrella"
    pad = 6
    cr = rot.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(rot.width, bb[2] + pad), min(rot.height, bb[3] + pad)))
    w, h = cr.size
    y0 = int(round(h * band_y0))
    y1 = int(round(h * band_y1))
    band = cr.crop((0, y0, w, y1))
    extra_h = int(round(h * extra_ratio))
    new_band_h = (y1 - y0) + extra_h
    stretched = band.resize((w, new_band_h), rc.L)
    out = Image.new("RGBA", (w, h + extra_h), (0, 0, 0, 0))
    out.paste(cr.crop((0, 0, w, y0)), (0, 0))
    out.paste(stretched, (0, y0))
    out.paste(cr.crop((0, y1, w, h)), (0, y0 + new_band_h))
    return out


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "lightning_rod_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    far_arm_bright: Image.Image | None = None
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "lightning_arc":
            cut = rig.remove_white_bg(cell, thr=242, sat_max=12, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=12)
        else:
            cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
            cut = bake12.keep_main_component(cut)
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            far_arm_bright = cropped.copy()
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    # User-supplied hand-drawn bare-rib broken umbrella (for both dmg2 and broken debris)
    ub_src = Image.open(HERE / "umbrella_broken_source.png").convert("RGB")
    ub_cut = ingest.remove_white_background(ub_src, max_work_dim=900, punch_ring_holes=False)
    cleared = rc.punch_white_holes_in_region(
        ub_cut,
        0, 0, ub_cut.width, int(ub_cut.height * 0.78),
        thr=236, sat_max=16, min_px=8, max_px=120000,
    )
    print(f"[HOLE] umbrella_broken interior gaps cleared={cleared}")
    ub_cut = bake12.keep_main_component(ub_cut)
    ubb = rc.alpha_bbox(ub_cut)
    assert ubb is not None, "Empty umbrella_broken_source"
    pad = 8
    ub_crop = ub_cut.crop((max(0, ubb[0] - pad), max(0, ubb[1] - pad), min(ub_cut.width, ubb[2] + pad), min(ub_cut.height, ubb[3] + pad)))

    parts["umbrella_dmg2"] = ub_crop
    parts["umbrella_broken"] = ub_crop.copy()
    parts["near_leg_boot"] = parts.pop("leg_boot")
    parts["far_leg_boot"] = rc.make_far_depth(parts["near_leg_boot"], brightness=0.80, contrast=0.90)
    assert far_arm_bright is not None
    parts["near_arm_open"] = far_arm_bright.copy()
    parts["near_arm_stump"] = rig.build_arm_stump(far_arm_bright, cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(28, 32, 42))
    # Build foreground curled-fingers overlay from near_arm fist so the wooden handle passes visibly THROUGH the fist
    na = parts["near_arm"]
    nw, nh = na.size
    fingers = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = na.getpixel((x, y))
            if a == 0:
                continue
            ny = y / nh
            x_limit = nw * (0.205 + 0.028 * max(0.0, 1.0 - abs(ny - 0.44) / 0.24))
            if x < x_limit and 0.21 <= ny <= 0.69:
                fade = 1.0 if x < x_limit - 3.0 else max(0.0, (x_limit - x) / 3.0)
                fingers.putpixel((x, y), (r, g, b, int(a * fade)))
    parts["near_arm_fingers"] = fingers
    # Darkened far-side holding arm + fingers overlay for swapped left/right hand layout
    parts["far_arm_hold"] = rc.make_far_depth(parts["near_arm"], brightness=0.84, contrast=0.92)
    parts["far_arm_hold_fingers"] = rc.make_far_depth(fingers, brightness=0.84, contrast=0.92)

    # Build pre-straightened tall-shaft umbrella variants so the holding arm sits naturally at chest height
    for uk in ("umbrella_intact", "umbrella_dmg1", "umbrella_dmg2"):
        by0 = 0.705 if uk == "umbrella_dmg1" else 0.67
        parts[f"{uk}_tall"] = _build_tall_upright_umbrella(parts[uk], extra_ratio=0.34, band_y0=by0, band_y1=0.76)

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:22s} {img.size}")

    rc.render_components_overview(f"避雷伞僵尸 (lightning_rod) · {len(parts)} 件手绘组件", parts, HERE / "lightning_rod_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
