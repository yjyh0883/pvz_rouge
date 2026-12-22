#!/usr/bin/env python3
"""将 4 列 × 3 行 12 帧行走序列网格抠图、对齐并烘焙进 zombie 的 sheet.png + sheet.json。

保留未指定动画行（如 eat / eat_alt / walk_alt）和 die/parts 原样；支持：
- 白缝自适应切图（失败回退均分）
- 保留最大主体及未触边内部合法小组件
- 对称扩容 cell_w 并居中补齐其它行，避免宽道具被裁切
- align="top_rope" 顶部悬绳对齐（供 pansidong_rappler 使用）
- 相邻帧像素差异自检（< 2.0% 输出明显警告）
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import math
import statistics
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
ZOMBIE_DIR = ROOT / "assets" / "zombies"
GRID_COLS, GRID_ROWS = 4, 3
ANCHOR_TOP_FRAC = 0.45


def load_ingest():
    spec = importlib.util.spec_from_file_location("pvz_ingest_gemini_batch", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _find_gutters(gray: Image.Image, axis: str, count: int) -> list[int]:
    w, h = gray.size
    size = w if axis == "x" else h
    other = h if axis == "x" else w
    px = gray.load()
    step = max(1, other // 320)
    margin = int(round(size * 0.08))
    cuts = [0]
    for i in range(1, count):
        ideal = int(round(size * i / count))
        lo = max(cuts[-1] + 16, ideal - margin)
        hi = min(size - 16, ideal + margin)
        best_pos = ideal
        best_ink = 10**12
        for pos in range(lo, hi + 1):
            ink = 0
            if axis == "x":
                for y in range(0, h, step):
                    if px[pos, y] < 238:
                        ink += 1
            else:
                for x in range(0, w, step):
                    if px[x, pos] < 238:
                        ink += 1
            if ink < best_ink or (ink == best_ink and abs(pos - ideal) < abs(best_pos - ideal)):
                best_ink = ink
                best_pos = pos
        samples = len(range(0, other, step))
        # 若最佳候选几乎整列/整行被墨迹填满，则说明无明显白缝，回退均分
        if best_ink > samples * 0.25:
            cuts.append(ideal)
        else:
            cuts.append(best_pos)
    cuts.append(size)
    return cuts


def keep_main_component(img: Image.Image) -> Image.Image:
    w, h = img.size
    alpha = img.getchannel("A")
    ap = alpha.load()
    seen = bytearray(w * h)
    comps: list[tuple[list[tuple[int, int]], bool]] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or ap[x, y] <= 16:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            comp: list[tuple[int, int]] = []
            touches_edge = False
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cx < 3 or cy < 3 or cx >= w - 3 or cy >= h - 3:
                    touches_edge = True
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            nidx = ny * w + nx
                            if not seen[nidx] and ap[nx, ny] > 16:
                                seen[nidx] = 1
                                q.append((nx, ny))
            comps.append((comp, touches_edge))
    if not comps:
        return Image.new("RGBA", (w, h), (0, 0, 0, 0))
    main_comp, _ = max(comps, key=lambda item: len(item[0]))
    min_keep = max(12, int(len(main_comp) * 0.0035))
    kept: list[tuple[int, int]] = list(main_comp)
    for comp, touches_edge in comps:
        if comp is main_comp:
            continue
        if (not touches_edge) and len(comp) >= min_keep:
            kept.extend(comp)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src_px = img.load()
    dst_px = out.load()
    for x, y in kept:
        dst_px[x, y] = src_px[x, y]
    return out


def slice_strip_nx1(
    path: Path,
    ingest,
    count: int = 12,
    punch_holes: bool = True,
    crop_top: int = 0,
) -> tuple[list[Image.Image], dict]:
    with Image.open(path) as raw:
        im = raw.convert("RGBA")
    amin, _ = im.getchannel("A").getextrema()
    if amin >= 250:
        im = ingest.remove_white_background(im, max_work_dim=2400, punch_ring_holes=punch_holes)
    if crop_top > 0:
        im = im.crop((0, crop_top, im.width, im.height))
    w, h = im.size
    ap = im.getchannel("A").load()
    col_counts = [sum(1 for y in range(0, h, 2) if ap[x, y] > 16) for x in range(w)]
    spans: list[tuple[int, int]] = []
    in_seg = False
    start = 0
    for x, cnt in enumerate(col_counts):
        if cnt > 0 and not in_seg:
            in_seg, start = True, x
        elif cnt == 0 and in_seg:
            if x - start > 8:
                spans.append((start, x))
            in_seg = False
    if in_seg and w - start > 8:
        spans.append((start, w))
    # 过滤高度极小的边缘噪点段，避免杂点抢占帧槽
    filtered: list[tuple[int, int]] = []
    for x0, x1 in spans:
        ys = [y for y in range(h) if any(ap[x, y] > 16 for x in range(x0, x1, 2))]
        if ys and (ys[-1] - ys[0] + 1) > 16:
            filtered.append((x0, x1))
    if len(filtered) >= count:
        spans = filtered
    elif filtered:
        spans = filtered
    while len(spans) < count and spans:
        idx = max(range(len(spans)), key=lambda i: spans[i][1] - spans[i][0])
        x0, x1 = spans[idx]
        if x1 - x0 <= 24:
            break
        lo = x0 + int((x1 - x0) * 0.30)
        hi = x0 + int((x1 - x0) * 0.70)
        split_x = min(range(lo, hi + 1), key=lambda x: col_counts[x])
        spans[idx:idx + 1] = [(x0, split_x), (split_x, x1)]
    if len(spans) > count:
        # 合并间隙最小的相邻段，直至恰为 count 段
        while len(spans) > count:
            gap_idx = min(range(len(spans) - 1), key=lambda i: spans[i + 1][0] - spans[i][1])
            spans[gap_idx:gap_idx + 2] = [(spans[gap_idx][0], spans[gap_idx + 1][1])]
    assert len(spans) == count, f"{count}x1 strip expected {count} spans, got {len(spans)} for {path}"
    cells = [keep_main_component(im.crop((x0, 0, x1, h))) for x0, x1 in spans]
    return cells, {"layout": f"{count}x1", "spans": spans, "alpha_src": amin < 250}


def slice_strip_12x1(
    path: Path,
    ingest,
    punch_holes: bool = True,
    crop_top: int = 0,
) -> tuple[list[Image.Image], dict]:
    return slice_strip_nx1(path, ingest, count=12, punch_holes=punch_holes, crop_top=crop_top)


def slice_grid(
    path: Path,
    ingest,
    punch_holes: bool = True,
    layout: str = "auto",
    crop_top: int = 0,
) -> tuple[list[Image.Image], dict]:
    with Image.open(path) as raw:
        w, h = raw.size
        ratio = float(w) / max(1.0, float(h))
        eff = layout
        if eff == "auto":
            if ratio >= 3.5:
                eff = "12x1"
            elif ratio >= 2.2:
                eff = "6x2"
            else:
                eff = "4x3"
        if eff == "8x1":
            return slice_strip_nx1(path, ingest, count=8, punch_holes=punch_holes, crop_top=crop_top)
        if eff == "12x1":
            return slice_strip_nx1(path, ingest, count=12, punch_holes=punch_holes, crop_top=crop_top)
        if eff == "4x2":
            cols, rows = 4, 2
        elif eff == "6x2":
            cols, rows = 6, 2
        else:
            cols, rows = GRID_COLS, GRID_ROWS
        im = raw.convert("RGB")
    gray = im.convert("L")
    xs = _find_gutters(gray, "x", cols)
    ys = _find_gutters(gray, "y", rows)
    cells: list[Image.Image] = []
    for r in range(rows):
        for c in range(cols):
            cell = im.crop((xs[c], ys[r], xs[c + 1], ys[r + 1]))
            cut = ingest.remove_white_background(cell, max_work_dim=800, punch_ring_holes=punch_holes)
            cells.append(keep_main_component(cut))
    return cells, {"layout": eff, "xs": xs, "ys": ys}


def region_anchor_x(img: Image.Image, top_frac: float = ANCHOR_TOP_FRAC, top_px: int = 0) -> float:
    bb = img.getbbox()
    if bb is None:
        return img.width / 2.0
    alpha = img.getchannel("A")
    ap = alpha.load()
    y0 = bb[1]
    span = top_px if top_px > 0 else max(1, int(round((bb[3] - bb[1]) * top_frac)))
    y1 = bb[1] + max(1, span)
    sx = sw = 0.0
    for y in range(y0, min(bb[3], y1), 2 if top_px <= 0 else 1):
        for x in range(bb[0], bb[2], 2 if top_px <= 0 else 1):
            av = ap[x, y]
            if av > 60:
                sx += x * av
                sw += av
    return (sx / sw) if sw > 0 else (bb[0] + bb[2]) / 2.0


def center_pad_x(img: Image.Image, target_w: int) -> Image.Image:
    if img.width == target_w:
        return img
    out = Image.new("RGBA", (target_w, img.height), (0, 0, 0, 0))
    out.alpha_composite(img, ((target_w - img.width) // 2, 0))
    return out


def compute_adj_diffs(frames: list[Image.Image]) -> tuple[float, float, list[float]]:
    if len(frames) < 2:
        return 0.0, 0.0, []
    w, h = frames[0].size
    total = float(w * h)
    raws = [f.tobytes() for f in frames]
    diffs: list[float] = []
    for i in range(len(raws)):
        a = raws[i]
        b = raws[(i + 1) % len(raws)]
        chg = sum(1 for k in range(0, len(a), 4) if a[k:k + 4] != b[k:k + 4])
        diffs.append(round((chg / total) * 100.0, 2))
    return round(sum(diffs) / len(diffs), 2), min(diffs), diffs


def build_frames(
    cells: list[Image.Image],
    ref_frames: list[Image.Image],
    orig_cw: int,
    cell_h: int,
    align_mode: str = "bottom_head",
) -> tuple[list[Image.Image], int, dict]:
    ref_bbs = [fr.getbbox() for fr in ref_frames if fr.getbbox() is not None]
    assert ref_bbs, "reference row has no opaque pixels"
    ref_h = statistics.median([bb[3] - bb[1] for bb in ref_bbs])
    target_bottom = int(round(statistics.median([bb[3] for bb in ref_bbs])))
    ref_top = int(round(statistics.median([bb[1] for bb in ref_bbs])))
    is_rope = align_mode in ("top_rope", "top_rope_pivot")
    top_frac = 0.30 if is_rope else ANCHOR_TOP_FRAC
    top_px = 12 if align_mode == "top_rope_pivot" else 0
    ref_x = statistics.median([region_anchor_x(fr, top_frac, top_px) for fr in ref_frames if fr.getbbox() is not None])

    raw_h = [c.getbbox()[3] - c.getbbox()[1] for c in cells if c.getbbox() is not None]
    assert len(raw_h) == len(cells), "empty cutout in grid"
    scale = float(ref_h) / float(statistics.median(raw_h))

    placed: list[tuple[Image.Image, int, int]] = []
    clamped_y = 0
    max_half_span = orig_cw / 2.0
    center_x = orig_cw / 2.0

    for cell in cells:
        bb = cell.getbbox()
        cut = cell.crop(bb)
        nw = max(1, int(round(cut.width * scale)))
        nh = max(1, int(round(cut.height * scale)))
        rf = cut.resize((nw, nh), Image.Resampling.LANCZOS)
        rb = rf.getbbox()
        if rb is not None:
            rf = rf.crop(rb)
        anchor = region_anchor_x(rf, top_frac, top_px)
        px = int(round(ref_x - anchor))
        py = ref_top if is_rope else (target_bottom - rf.height)
        if py < 0 or py + rf.height > cell_h:
            clamped_y += 1
            py = max(0, min(cell_h - rf.height, py))
        placed.append((rf, px, py))
        max_half_span = max(max_half_span, center_x - px + 2.0, (px + rf.width) - center_x + 2.0)

    new_cw = int(math.ceil(max_half_span * 2.0))
    if new_cw % 2 == 1:
        new_cw += 1
    new_cw = max(orig_cw, new_cw)
    shift_x = (new_cw - orig_cw) // 2

    frames: list[Image.Image] = []
    for rf, px, py in placed:
        canvas = Image.new("RGBA", (new_cw, cell_h), (0, 0, 0, 0))
        canvas.alpha_composite(rf, (px + shift_x, py))
        frames.append(canvas)

    avg_d, min_d, _ = compute_adj_diffs(frames)
    stats = {
        "scale": round(scale, 4),
        "align": align_mode,
        "ref_h": ref_h,
        "ref_x": round(ref_x, 2),
        "orig_cw": orig_cw,
        "new_cw": new_cw,
        "clamped_y": clamped_y,
        "avg_adj_diff_pct": avg_d,
        "min_adj_diff_pct": min_d,
    }
    return frames, new_cw, stats


def bake_entry(entry: dict, ingest) -> dict:
    zdir = ZOMBIE_DIR / entry["zombie_id"]
    meta_path = zdir / "sheet.json"
    sheet_path = zdir / "sheet.png"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    cw, ch = int(meta["cell_w"]), int(meta["cell_h"])
    old_sheet = Image.open(sheet_path).convert("RGBA")
    anims: list[dict] = meta["animations"]
    rows: dict[str, list[Image.Image]] = {}
    for a in anims:
        r, cnt = int(a["row"]), int(a["count"])
        rows[str(a["name"])] = [old_sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for c in range(cnt)]

    anim_name = str(entry["anim"])
    assert anim_name in rows, f"unknown animation {anim_name} for {entry['zombie_id']}"
    ref_anim = str(entry.get("ref_anim", anim_name))
    grid_path = Path(entry["grid"])
    if not grid_path.is_absolute():
        grid_path = ROOT / grid_path
    cells, grid_info = slice_grid(
        grid_path,
        ingest,
        punch_holes=bool(entry.get("punch_holes", True)),
        layout=str(entry.get("layout", "auto")),
        crop_top=int(entry.get("crop_top", 0)),
    )
    align_mode = str(entry.get("align", "bottom_head"))
    frames, new_cw, stats = build_frames(cells, rows[ref_anim], cw, ch, align_mode=align_mode)
    rows[anim_name] = frames
    for a in anims:
        if str(a["name"]) == anim_name:
            a["count"] = len(frames)
            a["fps"] = float(entry.get("fps", a.get("fps", 10.0)))

    if new_cw > cw:
        for k in list(rows.keys()):
            if k != anim_name:
                rows[k] = [center_pad_x(fr, new_cw) for fr in rows[k]]
        meta["cell_w"] = new_cw
        cw = new_cw

    max_cols = max(len(v) for v in rows.values())
    out_sheet = Image.new("RGBA", (cw * max_cols, ch * len(anims)), (0, 0, 0, 0))
    for a in anims:
        r = int(a["row"])
        for c, fr in enumerate(rows[str(a["name"])]):
            out_sheet.alpha_composite(fr, (c * cw, r * ch))
    out_sheet.save(sheet_path, "PNG")
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    if bool(entry.get("write_frames", False)):
        fdir = zdir / anim_name
        fdir.mkdir(parents=True, exist_ok=True)
        for old in fdir.glob("frame_*.png"):
            old.unlink()
        for idx, fr in enumerate(frames):
            fr.save(fdir / f"frame_{idx:02d}.png", "PNG")

    info = {
        "zombie_id": entry["zombie_id"],
        "anim": anim_name,
        "frames": len(frames),
        "fps": float(entry.get("fps", 0.0)),
        "sheet": [out_sheet.width, out_sheet.height],
        "gutters": grid_info,
        **stats,
    }
    print("[BAKED]", json.dumps(info, ensure_ascii=False))
    if stats["min_adj_diff_pct"] < 2.0:
        print(f"[WARN] {entry['zombie_id']}:{anim_name} min_adj_diff_pct={stats['min_adj_diff_pct']}% < 2.0% (可能存在重复/静止帧)")
    return {"info": info, "rows": rows, "anims": anims, "cw": cw, "ch": ch}


def render_preview(results: list[dict], preview_path: Path) -> None:
    tw, th = 220, 210
    rows_out: list[tuple[str, list[Image.Image]]] = []
    for res in results:
        for a in res["anims"]:
            rows_out.append((f"{res['info']['zombie_id']}:{a['name']} ({a['count']}f@{a['fps']})", res["rows"][str(a["name"])]))
    cols = max(len(fr) for _, fr in rows_out)
    canvas = Image.new("RGBA", (tw * cols, th * len(rows_out)), (74, 132, 56, 255))
    draw = ImageDraw.Draw(canvas)
    for r, (label, frames) in enumerate(rows_out):
        y = r * th
        for c, fr in enumerate(frames):
            x = c * tw
            copy = fr.copy()
            copy.thumbnail((tw - 12, th - 28), Image.Resampling.LANCZOS)
            canvas.alpha_composite(copy, (x + (tw - copy.width) // 2, y + 20 + (th - 28 - copy.height)))
            draw.rectangle([x, y, x + tw - 1, y + th - 1], outline=(56, 102, 42, 160))
            if c == 0:
                draw.text((x + 6, y + 4), label, fill=(255, 250, 220))
            draw.text((x + 6, y + th - 14), f"{c}", fill=(230, 255, 220))
    preview_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(preview_path, "PNG")
    print("[PREVIEW]", preview_path)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--preview", default="")
    args = parser.parse_args()
    ingest = load_ingest()
    manifest = json.loads(Path(args.manifest).read_text(encoding="utf-8-sig"))
    results = [bake_entry(e, ingest) for e in manifest["entries"]]
    if args.preview:
        unique: dict[str, dict] = {}
        for res in results:
            unique[res["info"]["zombie_id"]] = res
        render_preview(list(unique.values()), Path(args.preview))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
