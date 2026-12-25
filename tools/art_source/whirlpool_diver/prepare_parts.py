#!/usr/bin/env python3
"""Cut out the 3x3 whirlpool_diver parts sheet with clean swim ring split (back/front)."""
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
    "far_arm", "hips", "leg_flipper",
    "swim_ring", "scuba_tank", "water_splash",
)


def _punch_largest_white_hole(im: Image.Image, thr: int = 240, sat_max: int = 14, min_px: int = 3000, max_px: int = 40000) -> int:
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
    im = Image.open(HERE / "whirlpool_diver_parts_source.png").convert("RGB")
    w, h = im.size
    parts: dict[str, Image.Image] = {}
    for i, key in enumerate(ORDER):
        row, col = divmod(i, 3)
        cell = im.crop((w * col // 3, h * row // 3, w * (col + 1) // 3, h * (row + 1) // 3))
        if key == "water_splash":
            cut = rig.remove_white_bg(cell, thr=242, sat_max=12, punch_enclosed=False)
            cut = rc.keep_near_components(cut, min_px=14)
        elif key == "swim_ring":
            cut = rig.remove_white_bg(cell, thr=246, sat_max=10, punch_enclosed=False)
            cut = bake12.keep_main_component(cut)
            cleared = _punch_largest_white_hole(cut, thr=222, sat_max=20, min_px=1200, max_px=55000)
            print(f"[HOLE] swim_ring center cleared={cleared}")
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

    # Split swim ring into back/front halves with 2px overlap so diver wears it around waist
    ring = parts["swim_ring"]
    rw, rh = ring.size
    y_mid = int(rh * 0.44)
    back = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    front = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    back.paste(ring.crop((0, 0, rw, min(rh, y_mid + 2))), (0, 0))
    front.paste(ring.crop((0, max(0, y_mid - 2), rw, rh)), (0, max(0, y_mid - 2)))
    parts["swim_ring_back"] = back
    parts["swim_ring_front"] = front

    parts["near_leg_boot"] = parts.pop("leg_flipper")
    parts["far_leg_boot"] = rc.darken(parts["near_leg_boot"], 0.82)
    parts["near_arm_stump"] = rig.build_arm_stump(parts["near_arm"], cut_ratio=0.34, bone_angle_deg=26.0, cavity_rgb=(28, 30, 34))

    for k, img in parts.items():
        img.save(pdir / f"{k}.png", "PNG")
        print(f"[PART] {k:16s} {img.size}")

    rc.render_components_overview("漩涡蛙人僵尸 (whirlpool_diver) · 13 件组件", parts, HERE / "whirlpool_diver_components.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
