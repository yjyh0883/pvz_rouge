#!/usr/bin/env python3
"""Cut out the 3x3 sun_thief modular parts sheet."""
from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import remake_common as rc

HERE = Path(__file__).resolve().parent
ROLLER_PART = HERE.parent / "paint_vandal" / "parts" / "paint_roller.png"
ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "leg_boot",
    "sun_sack", "siphon_horn", "sun_spark",
)


def _convert_horn_to_bottom_grip(horn: Image.Image, bake12) -> Image.Image:
    """Erase the top D-handle cleanly and graft paint_roller's hand-drawn wooden grip underneath."""
    h_im = horn.convert("RGBA").copy()
    w, h = h_im.size
    px = h_im.load()
    # Exact measured top brass tube line: (0.33*w, 44) -> (0.565*w, 33) on 292x147
    x0_l, y0_l = w * 0.33, h * (44.0 / 147.0)
    x1_l, y1_l = w * 0.565, h * (33.0 / 147.0)
    for x in range(int(w * 0.33), int(w * 0.575)):
        t = (x - x0_l) / max(1.0, x1_l - x0_l)
        y_top = int(round(y0_l + (y1_l - y0_l) * t))
        for y in range(0, max(0, y_top)):
            px[x, y] = (0, 0, 0, 0)
    # Paint smooth golden brass across the two tiny erased post sockets right under the ink line
    dr = ImageDraw.Draw(h_im)
    dr.line([(x0_l + 2.0, y0_l + 2.5), (x1_l - 2.0, y1_l + 2.5)], fill=(238, 198, 92, 255), width=4)
    dr.line([(x0_l, y0_l), (x1_l, y1_l)], fill=(26, 18, 10, 255), width=4)
    pr = Image.open(ROLLER_PART).convert("RGBA")
    pw, ph = pr.size
    grip_raw = pr.crop((int(pw * 0.62), int(ph * 0.61), pw, ph))
    grip_cut = bake12.keep_main_component(grip_raw)
    gbb = rc.alpha_bbox(grip_cut)
    assert gbb is not None, "Empty wooden grip crop from paint_roller"
    grip = ImageOps.contain(grip_cut.crop(gbb), (54, 72), rc.L)
    canvas = Image.new("RGBA", (w, h + 46), (0, 0, 0, 0))
    # Tuck wooden grip cleanly behind the middle brass barrel, well clear of rear hose
    canvas.alpha_composite(grip, (int(w * 0.37), int(h * 0.37)))
    canvas.alpha_composite(h_im, (0, 0))
    cbb = rc.alpha_bbox(canvas)
    assert cbb is not None, "Empty converted siphon_horn"
    pad = 6
    return canvas.crop((max(0, cbb[0] - pad), max(0, cbb[1] - pad), min(canvas.width, cbb[2] + pad), min(canvas.height, cbb[3] + pad)))


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "sun_thief_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=False)
        cut = rc.keep_near_components(cut, min_px=18) if key == "sun_spark" else bake12.keep_main_component(cut)
        if key == "siphon_horn":
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.35), int(cut.height * 0.10), int(cut.width * 0.65), int(cut.height * 0.48))
        bb = rc.alpha_bbox(cut)
        assert bb is not None, f"Empty {key}"
        pad = 6
        cropped = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))
        if key == "far_arm":
            cropped = rc.darken(cropped, 0.86)
        parts[key] = cropped

    # Override far_arm with paint_vandal-style upright gripping right arm when present
    far_src = HERE / "far_arm_source.png"
    if far_src.exists():
        fim = Image.open(far_src).convert("RGB")
        fcut = ingest.remove_white_background(fim, max_work_dim=800, punch_ring_holes=False)
        fcut = bake12.keep_main_component(fcut)
        fbb = rc.alpha_bbox(fcut)
        assert fbb is not None, "Empty far_arm_source"
        pad = 6
        fcrop = fcut.crop((max(0, fbb[0] - pad), max(0, fbb[1] - pad), min(fcut.width, fbb[2] + pad), min(fcut.height, fbb[3] + pad)))
        parts["far_arm"] = rc.make_far_depth(fcrop, brightness=0.86, contrast=0.92)
        # Extract foreground curled-fingers overlay so the wooden megaphone handle passes visibly THROUGH the fist
        fw, fh = parts["far_arm"].size
        fingers = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        for y in range(fh):
            for x in range(fw):
                r, g, b, a = parts["far_arm"].getpixel((x, y))
                if a == 0:
                    continue
                nx, ny = x / fw, y / fh
                # Curled fingers sit on left edge of upright fist (x < ~0.22..0.24*w, y in 0.20..0.78*h)
                x_lim = fw * (0.205 + 0.025 * max(0.0, 1.0 - abs(ny - 0.50) / 0.28))
                if x < x_lim and 0.22 <= ny <= 0.80:
                    fade = 1.0 if x < x_lim - 4.0 else max(0.0, (x_lim - x) / 4.0)
                    fingers.putpixel((x, y), (r, g, b, int(a * fade)))
        parts["far_arm_fingers"] = fingers

    # Convert siphon_horn from top D-handle to bottom wooden grip matching paint_vandal's roller grip
    parts["siphon_horn"] = _convert_horn_to_bottom_grip(parts["siphon_horn"], bake12)

    parts["near_leg_boot"] = parts.pop("leg_boot")
    parts["far_leg_boot"] = rc.make_far_depth(parts["near_leg_boot"], brightness=0.80, contrast=0.90)
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(30, 34, 24))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:18s} {img.size}")

    rc.render_components_overview(f"食阳邮差僵尸 (sun_thief) · {len(parts)} 件手绘组件", parts, HERE / "sun_thief_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
