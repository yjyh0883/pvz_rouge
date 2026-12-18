#!/usr/bin/env python3
"""Batch-process Gemini web image downloads (cutout/resize/frames) and optionally wire .tres/.gd + run QA."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from collections import deque
from pathlib import Path
from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
MANIFEST_PATH = SCRIPT_DIR / "asset_groups.json"
ROOT = SCRIPT_DIR.parents[3]
INBOX_ROOT = ROOT / "tmp" / "素材合集" / "gemini" / "inbox"
RAW_ARCHIVE_ROOT = ROOT / "assets" / "generated_raw" / "gemini_batches"
QA_SCRIPT = ROOT / ".agents" / "skills" / "godot-headless-qa" / "scripts" / "qa_check.ps1"

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}


def _safe_print(text: str) -> None:
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode("utf-8", errors="replace").decode("ascii", errors="replace"))


def load_manifest() -> dict:
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))


def remove_white_background(
    im: Image.Image,
    threshold: int = 236,
    sat_max: int = 28,
    max_work_dim: int = 640,
    punch_ring_holes: bool = False,
    soft_beam_left: list[float] | None = None,
) -> Image.Image:
    """Edge-seeded BFS flood-fill removes outer white background while preserving inner whites."""
    rgba = im.convert("RGBA")
    if max_work_dim > 0 and max(rgba.width, rgba.height) > max_work_dim:
        sc = float(max_work_dim) / float(max(rgba.width, rgba.height))
        rgba = rgba.resize(
            (max(1, int(round(rgba.width * sc))), max(1, int(round(rgba.height * sc)))),
            Image.Resampling.LANCZOS,
        )
    w, h = rgba.size
    orig_px = rgba.copy().load() if soft_beam_left else None
    px = rgba.load()

    corners = [
        px[min(2, w - 1), min(2, h - 1)][:3],
        px[max(0, w - 3), min(2, h - 1)][:3],
        px[min(2, w - 1), max(0, h - 3)][:3],
        px[max(0, w - 3), max(0, h - 3)][:3],
    ]
    bg_r = sorted(c[0] for c in corners)[1]
    bg_g = sorted(c[1] for c in corners)[1]
    bg_b = sorted(c[2] for c in corners)[1]
    eff_thresh = min(threshold, min(bg_r, bg_g, bg_b) - 24)

    def is_bg_candidate(x: int, y: int) -> bool:
        r, g, b, a = px[x, y]
        if a < 10:
            return True
        mx = max(r, g, b)
        mn = min(r, g, b)
        dist = max(abs(r - bg_r), abs(g - bg_g), abs(b - bg_b))
        return dist <= 28 and mn >= eff_thresh and (mx - mn) <= sat_max

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_bg_candidate(x, y):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if is_bg_candidate(x, y):
                idx = y * w + x
                if not visited[idx]:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx] and is_bg_candidate(nx, ny):
                    visited[nidx] = 1
                    q.append((nx, ny))

    if punch_ring_holes:
        hole_vis = bytearray(w * h)
        max_hole_area = int(w * h * 0.16)

        def is_exact_bg(x: int, y: int) -> bool:
            r, g, b, a = px[x, y]
            if a < 200:
                return False
            dist = max(abs(r - bg_r), abs(g - bg_g), abs(b - bg_b))
            return dist <= 24 and (max(r, g, b) - min(r, g, b)) <= 20

        for sy in range(1, h - 1):
            for sx in range(1, w - 1):
                sidx = sy * w + sx
                if hole_vis[sidx] or not is_exact_bg(sx, sy):
                    continue
                comp: list[tuple[int, int]] = []
                hq: deque[tuple[int, int]] = deque([(sx, sy)])
                hole_vis[sidx] = 1
                dark_neighbors = 0
                total_neighbors = 0
                while hq:
                    cx, cy = hq.popleft()
                    comp.append((cx, cy))
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        nx, ny = cx + dx, cy + dy
                        if not (0 <= nx < w and 0 <= ny < h):
                            continue
                        nidx = ny * w + nx
                        if is_exact_bg(nx, ny):
                            if not hole_vis[nidx]:
                                hole_vis[nidx] = 1
                                hq.append((nx, ny))
                        else:
                            nr, ng, nb, na = px[nx, ny]
                            if na > 0:
                                best = max(nr, ng, nb)
                                for step in (2, 3):
                                    ox, oy = cx + dx * step, cy + dy * step
                                    if 0 <= ox < w and 0 <= oy < h and px[ox, oy][3] > 0:
                                        orr, ogg, obb, _ = px[ox, oy]
                                        best = min(best, max(orr, ogg, obb))
                                total_neighbors += 1
                                if best < 130:
                                    dark_neighbors += 1
                if 16 <= len(comp) <= max_hole_area and total_neighbors > 0 and (dark_neighbors / float(total_neighbors)) >= 0.72:
                    mean_sat = sum(max(px[hx, hy][:3]) - min(px[hx, hy][:3]) for hx, hy in comp) / float(len(comp))
                    mean_dist = sum(
                        max(abs(px[hx, hy][0] - bg_r), abs(px[hx, hy][1] - bg_g), abs(px[hx, hy][2] - bg_b))
                        for hx, hy in comp
                    ) / float(len(comp))
                    if mean_sat <= 6.0 and mean_dist <= 12.0:
                        for hx, hy in comp:
                            px[hx, hy] = (0, 0, 0, 0)

    # Soft 1-pixel anti-halo cleanup along outer & punched hole boundaries
    halo_pixels: list[tuple[int, int, int, int, int, int]] = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            has_empty_neighbor = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                    has_empty_neighbor = True
                    break
            if not has_empty_neighbor:
                continue
            mn = min(r, g, b)
            mx = max(r, g, b)
            if mn >= 210 and (mx - mn) <= 32:
                alpha_scale = max(0, int((240 - mn) * 5.0))
                halo_pixels.append((x, y, r, g, b, min(a, alpha_scale)))
    for x, y, r, g, b, na in halo_pixels:
        px[x, y] = (0, 0, 0, 0) if na < 24 else (r, g, b, na)

    if soft_beam_left and orig_px is not None:
        x0, y0, slope, y_min, y_max, x_fade0, x_fade1 = soft_beam_left
        for y in range(max(0, int(y_min)), min(h, int(y_max) + 1)):
            x_edge = int(round(x0 + (y - y0) * slope))
            for x in range(0, min(w, x_edge)):
                r, g, b, _ = orig_px[x, y]
                mn = min(r, g, b)
                alpha_col = min(1.0, max(0.0, (255.0 - mn) / 95.0))
                t_fade = min(1.0, max(0.0, (x - x_fade0) / max(1.0, x_fade1 - x_fade0)))
                a = alpha_col * t_fade
                if a < 0.03:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    denom = max(alpha_col, 0.08)
                    fg_r = int(min(255, max(0, round((r - (1.0 - alpha_col) * 255.0) / denom))))
                    fg_g = int(min(255, max(0, round((g - (1.0 - alpha_col) * 255.0) / denom))))
                    fg_b = int(min(255, max(0, round((b - (1.0 - alpha_col) * 255.0) / denom))))
                    px[x, y] = (fg_r, fg_g, fg_b, int(round(a * 255.0)))

    return rgba


def process_item_128(
    src: Path,
    dst: Path,
    soft_beam_left: list[float] | None = None,
) -> None:
    with Image.open(src) as im:
        cutout = remove_white_background(
            im,
            punch_ring_holes=True,
            soft_beam_left=soft_beam_left,
        )
    bbox = cutout.getbbox()
    if bbox is None:
        raise ValueError(f"Empty cutout after white background removal: {src}")
    cropped = cutout.crop(bbox)
    max_inner = 112
    scale = min(float(max_inner) / cropped.width, float(max_inner) / cropped.height)
    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    canvas.alpha_composite(resized, ((128 - nw) // 2, (128 - nh) // 2))
    dst.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(dst, "PNG")


def process_lawn_1400x600(
    src: Path,
    dst: Path,
    crop_y0: int | None = None,
) -> None:
    target_w, target_h = 1400, 600
    target_ratio = float(target_w) / float(target_h)
    with Image.open(src) as im:
        rgb = im.convert("RGB")
        cur_ratio = float(rgb.width) / float(rgb.height)
        if abs(cur_ratio - target_ratio) / target_ratio > 0.015:
            if cur_ratio > target_ratio:
                new_w = int(round(rgb.height * target_ratio))
                x0 = (rgb.width - new_w) // 2
                rgb = rgb.crop((x0, 0, x0 + new_w, rgb.height))
            else:
                new_h = int(round(rgb.width / target_ratio))
                if crop_y0 is not None:
                    y0 = max(0, min(rgb.height - new_h, int(crop_y0)))
                else:
                    y0 = (rgb.height - new_h) // 2
                rgb = rgb.crop((0, y0, rgb.width, y0 + new_h))
        resized = rgb.resize((target_w, target_h), Image.Resampling.LANCZOS)
    dst.parent.mkdir(parents=True, exist_ok=True)
    resized.save(dst, "JPEG", quality=94, optimize=True)


def process_zombie_sprite(src: Path, zombie_out_dir: Path) -> None:
    with Image.open(src) as im:
        cutout = remove_white_background(im)
    bbox = cutout.getbbox()
    if bbox is None:
        raise ValueError(f"Empty zombie cutout: {src}")
    cropped = cutout.crop(bbox)
    scale = min(136.0 / cropped.height, 140.0 / cropped.width)
    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    base_sprite = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas_sz = 160
    walk_specs = [(0, 0.0), (-3, 1.5), (0, 0.0), (-2, -1.5)]
    eat_specs = [(0, -1.0), (-2, -4.0), (-1, -5.5), (0, -2.5)]

    for anim_name, specs in [("walk", walk_specs), ("eat", eat_specs)]:
        anim_dir = zombie_out_dir / anim_name
        anim_dir.mkdir(parents=True, exist_ok=True)
        for old in anim_dir.glob("*.png"):
            old.unlink()
        for idx, (dy, rot_deg) in enumerate(specs):
            frame = Image.new("RGBA", (canvas_sz, canvas_sz), (0, 0, 0, 0))
            spr = base_sprite.rotate(rot_deg, resample=Image.Resampling.BICUBIC, expand=True)
            px_x = (canvas_sz - spr.width) // 2
            px_y = max(0, canvas_sz - spr.height - 6 + dy)
            frame.alpha_composite(spr, (px_x, px_y))
            frame.save(anim_dir / f"frame_{idx:02d}.png", "PNG")


def resolve_mapping(inbox_dir: Path, items: list[dict], by_order: bool) -> list[tuple[dict, Path]]:
    files = [p for p in inbox_dir.iterdir() if p.is_file() and p.suffix.lower() in IMAGE_EXTS]
    by_stem = {p.stem.lower(): p for p in files}

    mapped: list[tuple[dict, Path]] = []
    used: set[Path] = set()
    unmatched_items: list[dict] = []

    for it in items:
        hit = by_stem.get(it["id"].lower())
        if hit is not None:
            mapped.append((it, hit))
            used.add(hit)
        else:
            unmatched_items.append(it)

    if by_order and unmatched_items:
        remaining = sorted([p for p in files if p not in used], key=lambda p: (p.stat().st_mtime, p.name))
        for it, src in zip(unmatched_items, remaining):
            mapped.append((it, src))

    return mapped


def wire_item_tres(item_id: str, res_icon_path: str) -> bool:
    tres_path = ROOT / "resources" / "items" / f"{item_id}.tres"
    if not tres_path.exists():
        _safe_print(f"  [WARN] Missing item .tres: {tres_path}")
        return False
    text = tres_path.read_text(encoding="utf-8")
    if re.search(r'(?m)^icon_path\s*=\s*"[^"]*"', text):
        new_text = re.sub(r'(?m)^icon_path\s*=\s*"[^"]*"', f'icon_path = "{res_icon_path}"', text, count=1)
    else:
        new_text = text.rstrip() + f'\nicon_path = "{res_icon_path}"\n'
    if new_text != text:
        tres_path.write_text(new_text, encoding="utf-8", newline="\n")
    return True


def wire_boss_relic_gd(relic_id: str, res_icon_path: str) -> bool:
    gd_path = ROOT / "scripts" / "roguelike" / "tower_act_config.gd"
    lines = gd_path.read_text(encoding="utf-8").splitlines(keepends=True)
    matched = 0
    for i, line in enumerate(lines):
        if f'"id": "{relic_id}"' in line and '"icon_path":' in line:
            lines[i] = re.sub(r'"icon_path":\s*"[^"]*"', f'"icon_path": "{res_icon_path}"', line, count=1)
            matched += 1
    if matched != 1:
        _safe_print(f"  [WARN] Expected 1 line for relic '{relic_id}' in tower_act_config.gd, found {matched}")
        return False
    gd_path.write_text("".join(lines), encoding="utf-8", newline="\n")
    return True


def append_sources_entry(rel_dst: str, label: str, group_name: str) -> None:
    sources_path = ROOT / "assets" / "SOURCES.md"
    if not sources_path.exists():
        return
    text = sources_path.read_text(encoding="utf-8")
    if rel_dst in text:
        return
    header = "## 13. Gemini 参考图风格锁定扩充素材"
    bullet = f"- `{rel_dst}` <- Gemini 网页端参考图风格锁定生成并批处理入库（{label}, group=`{group_name}`）"
    if header not in text:
        text = text.rstrip() + f"\n\n{header}\n{bullet}\n"
    else:
        text = text.rstrip() + f"\n{bullet}\n"
    sources_path.write_text(text, encoding="utf-8", newline="\n")


def main() -> int:
    parser = argparse.ArgumentParser(description="Process & wire Gemini web batch downloads.")
    parser.add_argument("--group", required=True, type=str, help="Group name in asset_groups.json")
    parser.add_argument("--inbox", type=str, default="", help="Override inbox directory")
    parser.add_argument("--ids", type=str, default="", help="Optional comma-separated item IDs filter")
    parser.add_argument("--by-order", action="store_true", help="Map unnamed files chronologically to ordered manifest items")
    parser.add_argument("--dry-run", action="store_true", help="Show mapping only; do not write files")
    parser.add_argument("--wire", action="store_true", help="Update .tres / tower_act_config.gd / SOURCES.md")
    parser.add_argument("--run-qa", action="store_true", help="Run qa_check.ps1 after ingest")
    parser.add_argument("--out-dir", type=str, default="", help="Isolated output directory for self-testing")
    args = parser.parse_args()

    manifest = load_manifest()
    groups = manifest.get("groups", {})
    if args.group not in groups:
        _safe_print(f"[ERROR] Unknown group '{args.group}'. Valid: {', '.join(groups.keys())}")
        return 1

    g_cfg = groups[args.group]
    filter_ids = {x.strip() for x in args.ids.split(",") if x.strip()} if args.ids else None
    items = [it for it in g_cfg["items"] if filter_ids is None or it["id"] in filter_ids]

    inbox_dir = Path(args.inbox) if args.inbox else (INBOX_ROOT / args.group)
    if not inbox_dir.exists():
        _safe_print(f"[INFO] Inbox directory does not exist yet: {inbox_dir}")
        return 0

    mapped = resolve_mapping(inbox_dir, items, args.by_order)
    if not mapped:
        _safe_print(
            f"[INFO] No matched images found in {inbox_dir}. Name files <id>.<ext> or pass --by-order."
        )
        return 0

    out_base = Path(args.out_dir) if args.out_dir else (ROOT / g_cfg["output_dir"])
    kind = g_cfg["kind"]
    wire_type = g_cfg["wire_type"]

    _safe_print(f"=== Ingest Group: {args.group} ({len(mapped)}/{len(items)} matched) ===")
    for it, src in mapped:
        iid = it["id"]
        if kind == "item_128":
            dst_rel_disp = f"{g_cfg['output_dir']}/{iid}.png"
            dst_path = out_base / f"{iid}.png"
        elif kind == "lawn_1400x600":
            dst_rel_disp = f"{g_cfg['output_dir']}/{iid}.jpg"
            dst_path = out_base / f"{iid}.jpg"
        else:
            dst_rel_disp = f"{g_cfg['output_dir']}/{iid}/{{walk,eat}}/frame_00..03.png"
            dst_path = out_base / iid

        _safe_print(f"  {src.name} -> {iid} -> {dst_path}")
        if args.dry_run:
            continue

        # Archive raw file if running against live workspace
        if not args.out_dir:
            raw_dir = RAW_ARCHIVE_ROOT / args.group
            raw_dir.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, raw_dir / f"{iid}{src.suffix.lower()}")

        if kind == "item_128":
            process_item_128(src, dst_path, soft_beam_left=it.get("soft_beam_left"))
        elif kind == "lawn_1400x600":
            process_lawn_1400x600(src, dst_path, crop_y0=it.get("crop_y0"))
        elif kind == "zombie_sprite":
            process_zombie_sprite(src, dst_path)

        if args.wire and not args.out_dir:
            if wire_type == "item_tres":
                wire_item_tres(iid, f"res://{dst_rel_disp}")
            elif wire_type == "boss_relic_gd":
                wire_boss_relic_gd(iid, f"res://{dst_rel_disp}")
            append_sources_entry(dst_rel_disp, it["label"], args.group)

    if args.dry_run:
        _safe_print("[DRY-RUN] No files written.")
        return 0

    _safe_print(f"[DONE] Processed {len(mapped)} item(s) for group '{args.group}'.")
    if args.run_qa and not args.out_dir:
        _safe_print("[QA] Running qa_check.ps1...")
        proc = subprocess.run(
            ["powershell", "-ExecutionPolicy", "Bypass", "-File", str(QA_SCRIPT)],
            cwd=str(ROOT),
        )
        return proc.returncode

    return 0


if __name__ == "__main__":
    sys.exit(main())
