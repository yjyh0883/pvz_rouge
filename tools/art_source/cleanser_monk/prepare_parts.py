#!/usr/bin/env python3
"""Cut out the 3x3 cleanser_monk modular parts sheet (+ optional hand-drawn censer damage strip)."""
from __future__ import annotations

import sys
from collections import deque
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import remake_common as rc

HERE = Path(__file__).resolve().parent
ORDER = (
    "head", "torso", "near_arm",
    "far_arm", "hips", "leg_boot",
    "censer_intact", "bell", "cleanse_wave",
)


def _punch_largest_white_hole(im: Image.Image, thr: int = 238, sat_max: int = 16, min_px: int = 4000, max_px: int = 60000) -> int:
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    best: list[tuple[int, int]] = []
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
            pts: list[tuple[int, int]] = []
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
            if min_px <= len(pts) <= max_px and len(pts) > len(best):
                best = pts
    for hx, hy in best:
        px[hx, hy] = (0, 0, 0, 0)
    return len(best)


def main() -> int:
    ingest, bake12, rig = rc.get_pipeline_mods()
    pdir = HERE / "parts"
    pdir.mkdir(parents=True, exist_ok=True)
    im = Image.open(HERE / "cleanser_monk_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    far_arm_bright: Image.Image | None = None
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "cleanse_wave":
            cut = rig.remove_white_bg(cell, thr=246, sat_max=10, punch_enclosed=False)
            cleared = _punch_largest_white_hole(cut, thr=238, sat_max=16, min_px=4000, max_px=60000)
            print(f"[HOLE] cleanse_wave center cleared={cleared}")
            cut = rc.keep_near_components(cut, min_px=10)
        elif key == "censer_intact":
            cut = rig.remove_white_bg(cell, thr=244, sat_max=12, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=16)
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.20), int(cut.height * 0.28), int(cut.width * 0.82), int(cut.height * 0.72), thr=238, sat_max=16, min_px=18, max_px=16000)
            # Punch handle gap under brass chain arch while preserving golden smoke
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.25), int(cut.height * 0.45), int(cut.width * 0.78), int(cut.height * 0.72), thr=240, sat_max=14, min_px=20, max_px=10000)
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

    # Hand-drawn censer damage strip (when present)
    dmg_strip_path = HERE / "censer_damage_strip.png"
    if dmg_strip_path.exists():
        ds = Image.open(dmg_strip_path).convert("RGB")
        dw, dh = ds.size
        for j, dkey in enumerate(("censer_dmg1", "censer_dmg2", "censer_broken")):
            cell = ds.crop((dw * j // 3, 0, dw * (j + 1) // 3, dh))
            cut = rig.remove_white_bg(cell, thr=244, sat_max=12, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=16)
            rc.punch_white_holes_in_region(cut, int(cut.width * 0.20), int(cut.height * 0.28), int(cut.width * 0.82), int(cut.height * 0.72), thr=238, sat_max=16, min_px=18, max_px=16000)
            bb = rc.alpha_bbox(cut)
            assert bb is not None, f"Empty {dkey}"
            pad = 6
            parts[dkey] = cut.crop((max(0, bb[0] - pad), max(0, bb[1] - pad), min(cut.width, bb[2] + pad), min(cut.height, bb[3] + pad)))

    parts["near_leg_boot"] = parts.pop("leg_boot")
    parts["far_leg_boot"] = rc.make_far_depth(parts["near_leg_boot"], brightness=0.80, contrast=0.90)
    assert far_arm_bright is not None
    parts["near_arm_stump"] = rig.build_arm_stump(far_arm_bright, cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(36, 28, 22))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    rc.render_components_overview(f"清音香炉僵尸 (cleanser_monk) · {len(parts)} 件手绘组件", parts, HERE / "cleanser_monk_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
