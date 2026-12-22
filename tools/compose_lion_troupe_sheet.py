#!/usr/bin/env python3
"""纯 Pillow 离线错相合成舞狮队 (garden_lion_troupe) 及单体图集 (bare / leader)。

输出符合 ZombieVisualAssets._load_sheet_frames 契约的单行横向动画布局（row + count）：
- garden_lion_troupe: 316×192 单元格, row 0 = walk (12f@10.0), row 1 = eat (4f@8.5 占位律动)
- garden_lion_bare:   200×180 单元格, row 0 = walk (12f@9.0),  row 1 = eat (4f@8.5 占位律动)
- garden_lion_leader: 200×180 单元格, row 0 = walk (12f@10.0), row 1 = eat (4f@8.5 占位律动)
"""
from __future__ import annotations

import argparse
import json
import math
import statistics
import sys
from collections import deque
from pathlib import Path
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
ZOMBIE_DIR = ROOT / "assets" / "zombies"


def keep_main_component(img: Image.Image, alpha_thr: int = 16) -> Image.Image:
    w, h = img.size
    ap = img.getchannel("A").load()
    seen = bytearray(w * h)
    comps: list[tuple[list[tuple[int, int]], bool]] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or ap[x, y] <= alpha_thr:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            comp: list[tuple[int, int]] = []
            touches_edge = False
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                if cx < 2 or cy < 2 or cx >= w - 2 or cy >= h - 2:
                    touches_edge = True
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h:
                            nidx = ny * w + nx
                            if not seen[nidx] and ap[nx, ny] > alpha_thr:
                                seen[nidx] = 1
                                q.append((nx, ny))
            comps.append((comp, touches_edge))
    if not comps:
        return Image.new("RGBA", (w, h), (0, 0, 0, 0))
    main_comp, _ = max(comps, key=lambda item: len(item[0]))
    min_keep = max(14, int(len(main_comp) * 0.004))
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


def alpha_bbox(img: Image.Image, thr: int = 16) -> tuple[int, int, int, int]:
    ap = img.getchannel("A").load()
    w, h = img.size
    x0, y0, x1, y1 = w, h, -1, -1
    for y in range(h):
        for x in range(w):
            if ap[x, y] > thr:
                if x < x0:
                    x0 = x
                if y < y0:
                    y0 = y
                if x > x1:
                    x1 = x
                if y > y1:
                    y1 = y
    if x1 < 0:
        return (0, 0, w, h)
    return (x0, y0, x1 + 1, y1 + 1)


def extract_strip_12(path: Path, target_h: int) -> list[Image.Image]:
    with Image.open(path) as raw:
        im = raw.convert("RGBA")
    w, h = im.size
    ap = im.getchannel("A").load()
    col_fg = [any(ap[x, y] > 16 for y in range(h)) for x in range(w)]
    spans: list[tuple[int, int]] = []
    in_seg, start = False, 0
    for x, v in enumerate(col_fg):
        if v and not in_seg:
            in_seg, start = True, x
        elif not v and in_seg:
            if x - start > 8:
                spans.append((start, x))
            in_seg = False
    if in_seg and w - start > 8:
        spans.append((start, w))
    assert len(spans) == 12, f"{path.name}: expected 12 spans, got {len(spans)}"

    cleaned: list[Image.Image] = []
    heights: list[int] = []
    for x0, x1 in spans:
        crop = keep_main_component(im.crop((x0, 0, x1, h)))
        bb = alpha_bbox(crop, 16)
        tight = crop.crop(bb)
        cleaned.append(tight)
        heights.append(tight.height)

    scale = float(target_h) / float(statistics.median(heights))
    frames: list[Image.Image] = []
    for fr in cleaned:
        nw = max(1, int(round(fr.width * scale)))
        nh = max(1, int(round(fr.height * scale)))
        frames.append(fr.resize((nw, nh), Image.Resampling.LANCZOS))
    return frames


def upper_cx(frame: Image.Image, top_frac: float = 0.55) -> float:
    ap = frame.getchannel("A").load()
    w, h = frame.size
    y_end = max(1, int(round(h * top_frac)))
    sx = sw = 0.0
    for y in range(0, y_end, 2):
        for x in range(0, w, 2):
            av = ap[x, y]
            if av > 48:
                sx += x * av
                sw += av
    return (sx / sw) if sw > 0 else w / 2.0


def extract_bridge_patch(troupe_path: Path, target_w: int = 72) -> Image.Image:
    """从原 6x2 合体图第 2 帧中段提取红金锦缎狮被连接补丁并做软椭圆裁边。"""
    with Image.open(troupe_path) as raw:
        im = raw.convert("RGBA")
    row0 = im.crop((0, 0, im.width, im.height // 2))
    ap = row0.getchannel("A").load()
    w, h = row0.size
    col_fg = [any(ap[x, y] > 16 for y in range(h)) for x in range(w)]
    spans: list[tuple[int, int]] = []
    in_seg, start = False, 0
    for x, v in enumerate(col_fg):
        if v and not in_seg:
            in_seg, start = True, x
        elif not v and in_seg:
            if x - start > 8:
                spans.append((start, x))
            in_seg = False
    if in_seg and w - start > 8:
        spans.append((start, w))
    f2 = row0.crop((spans[2][0], 0, spans[2][1], h))
    bb = alpha_bbox(f2, 16)
    f2c = f2.crop(bb)
    # 对应网格中 x=178..252, gy=54..136（自底向上）
    px0 = 178
    px1 = 250
    py0 = max(0, f2c.height - 134)
    py1 = max(py0 + 1, f2c.height - 56)
    patch = f2c.crop((px0, py0, px1, py1)).copy()
    # 左右边缘轻微羽化避免生硬竖切口，保留上下金毛黑边轮廓
    ppx = patch.load()
    pw, ph = patch.size
    feather = 8
    for y in range(ph):
        for x in range(pw):
            r, g, b, a = ppx[x, y]
            if a == 0:
                continue
            factor = 1.0
            if x < feather:
                factor = min(factor, x / float(feather))
            if x >= pw - feather:
                factor = min(factor, (pw - 1 - x) / float(feather))
            if factor < 1.0:
                ppx[x, y] = (r, g, b, int(round(a * factor)))
    scale = float(target_w) / float(patch.width)
    return patch.resize((target_w, max(1, int(round(patch.height * scale)))), Image.Resampling.LANCZOS)


def make_placeholder_eat(walk_frames: list[Image.Image], cell_w: int, cell_h: int) -> list[Image.Image]:
    """用 walk 关键帧生成轻量前倾啃食占位（4 帧），待专绘 eat 到位后可直接替换 row 1。"""
    picks = [0, 3, 6, 9]
    shifts = [(-3, 1), (-6, 3), (-2, 0), (-5, 2)]
    out: list[Image.Image] = []
    for idx, (dx, dy) in zip(picks, shifts):
        fr = walk_frames[idx % len(walk_frames)]
        canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        canvas.alpha_composite(fr, (max(-cell_w, min(cell_w, dx)), max(-cell_h, min(cell_h, dy))))
        # 裁回原画布防止越界
        out.append(canvas.crop((0, 0, cell_w, cell_h)))
    return out


def compose_troupe_walk(
    leader_frames: list[Image.Image],
    head_frames: list[Image.Image],
    tail_frames: list[Image.Image],
    cell_w: int,
    cell_h: int,
    bottom_pad: int,
    anchors: tuple[int, int, int],
    bridge_patch: Image.Image | None,
    bridge_pos: tuple[int, int] = (170, 96),
) -> tuple[list[Image.Image], dict]:
    ax_leader, ax_head, ax_tail = anchors
    frames: list[Image.Image] = []
    clamped = 0
    for i in range(12):
        canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        base_y = cell_h - bottom_pad
        f_tail = tail_frames[(i + 6) % 12]
        f_head = head_frames[i]
        f_leader = leader_frames[(i + 2) % 12]

        # 1. 最底层：狮尾
        tx = int(round(ax_tail - upper_cx(f_tail, 0.55)))
        ty = base_y - f_tail.height
        canvas.alpha_composite(f_tail, (tx, ty))

        # 2. 中段连接层：可选红金锦缎狮被补丁，随步态做 ±2px 正弦浮动
        if bridge_patch is not None:
            bob = int(round(math.sin((i + 3) / 12.0 * math.tau) * 2.0))
            bx = bridge_pos[0] - bridge_patch.width // 2
            by = bridge_pos[1] - bridge_patch.height // 2 + bob
            canvas.alpha_composite(bridge_patch, (bx, by))

        # 3. 中层：狮头（压住补丁前缘 / 狮尾前襟）
        hx = int(round(ax_head - upper_cx(f_head, 0.55)))
        hy = base_y - f_head.height
        canvas.alpha_composite(f_head, (hx, hy))

        # 4. 前层：引狮员
        lx = int(round(ax_leader - upper_cx(f_leader, 0.55)))
        ly = base_y - f_leader.height
        canvas.alpha_composite(f_leader, (lx, ly))

        bb = alpha_bbox(canvas, 16)
        if bb[0] <= 0 or bb[1] <= 0 or bb[2] >= cell_w or bb[3] >= cell_h:
            clamped += 1
        frames.append(canvas)

    info = {"cell": [cell_w, cell_h], "anchors": list(anchors), "bridge": bridge_patch is not None, "clamped": clamped}
    return frames, info


def pack_single_walk(frames: list[Image.Image], cell_w: int, cell_h: int, bottom_pad: int = 4) -> list[Image.Image]:
    ref_cx = statistics.median([upper_cx(fr, 0.45) for fr in frames])
    target_cx = cell_w / 2.0
    out: list[Image.Image] = []
    for fr in frames:
        canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        px = int(round(target_cx - upper_cx(fr, 0.45)))
        py = cell_h - bottom_pad - fr.height
        px = max(0, min(cell_w - fr.width, px))
        py = max(0, min(cell_h - fr.height, py))
        canvas.alpha_composite(fr, (px, py))
        out.append(canvas)
    _ = ref_cx
    return out


def save_sheet(
    zombie_id: str,
    cell_w: int,
    cell_h: int,
    pos: list[float],
    scale: list[float],
    walk_frames: list[Image.Image],
    walk_fps: float,
    eat_frames: list[Image.Image],
    eat_fps: float,
) -> Path:
    zdir = ZOMBIE_DIR / zombie_id
    zdir.mkdir(parents=True, exist_ok=True)
    cols = max(len(walk_frames), len(eat_frames))
    sheet = Image.new("RGBA", (cell_w * cols, cell_h * 2), (0, 0, 0, 0))
    for c, fr in enumerate(walk_frames):
        sheet.alpha_composite(fr, (c * cell_w, 0))
    for c, fr in enumerate(eat_frames):
        sheet.alpha_composite(fr, (c * cell_w, cell_h))
    sheet_path = zdir / "sheet.png"
    sheet.save(sheet_path, "PNG")
    meta = {
        "zombie_id": zombie_id,
        "cell_w": cell_w,
        "cell_h": cell_h,
        "pos": pos,
        "scale": scale,
        "animations": [
            {"name": "walk", "row": 0, "count": len(walk_frames), "fps": walk_fps, "loop": True},
            {"name": "eat", "row": 1, "count": len(eat_frames), "fps": eat_fps, "loop": True},
        ],
    }
    (zdir / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return sheet_path


def render_preview(rows: list[tuple[str, list[Image.Image]]], out_path: Path, cell_w: int, cell_h: int) -> None:
    cols = max(len(frs) for _, frs in rows)
    pad_top = 20
    tw, th = cell_w, cell_h + pad_top
    canvas = Image.new("RGB", (tw * cols, th * len(rows)), (74, 132, 56))
    draw = ImageDraw.Draw(canvas)
    for r, (label, frs) in enumerate(rows):
        y = r * th
        for c, fr in enumerate(frs):
            x = c * tw
            paste_x = x + (tw - fr.width) // 2
            paste_y = y + pad_top + (cell_h - fr.height)
            canvas.paste(fr, (paste_x, paste_y), fr)
            draw.rectangle([x, y, x + tw - 1, y + th - 1], outline=(52, 98, 38))
            if c == 0:
                draw.text((x + 6, y + 4), label, fill=(255, 250, 210))
            draw.text((x + 6, y + th - 13), str(c), fill=(230, 255, 220))
        draw.line([(0, y + th - 8), (tw * cols, y + th - 8)], fill=(255, 225, 110))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, "PNG")
    print("[PREVIEW]", out_path)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--leader", required=True)
    parser.add_argument("--head", required=True)
    parser.add_argument("--tail", required=True)
    parser.add_argument("--bare", required=True)
    parser.add_argument("--troupe-ref", required=True)
    parser.add_argument("--preview", default="")
    parser.add_argument("--preview-only", action="store_true")
    parser.add_argument("--leader-h", type=int, default=120)
    parser.add_argument("--head-h", type=int, default=168)
    parser.add_argument("--tail-h", type=int, default=116)
    parser.add_argument("--cell-w", type=int, default=316)
    parser.add_argument("--anchors", default="56,140,240")
    parser.add_argument("--bridge-pos", default="190,126")
    parser.add_argument("--bridge-w", type=int, default=54)
    parser.add_argument("--with-bridge", action="store_true")
    args = parser.parse_args()

    anchors = tuple(int(v) for v in args.anchors.split(","))
    bridge_pos = tuple(int(v) for v in args.bridge_pos.split(","))
    assert len(anchors) == 3 and len(bridge_pos) == 2

    leader_src = extract_strip_12(Path(args.leader), target_h=args.leader_h)
    head_src = extract_strip_12(Path(args.head), target_h=args.head_h)
    tail_src = extract_strip_12(Path(args.tail), target_h=args.tail_h)
    bare_single = extract_strip_12(Path(args.bare), target_h=148)
    leader_single = extract_strip_12(Path(args.leader), target_h=146)

    patch = extract_bridge_patch(Path(args.troupe_ref), target_w=args.bridge_w) if args.with_bridge else None
    cell_w, cell_h, bottom_pad = args.cell_w, 192, 8

    chosen_walk, info_main = compose_troupe_walk(leader_src, head_src, tail_src, cell_w, cell_h, bottom_pad, anchors, patch, bridge_pos)
    print("[TROUPE]", json.dumps(info_main, ensure_ascii=False))
    assert info_main["clamped"] == 0, f"troupe frames touched cell edges: {info_main}"

    eat_troupe = make_placeholder_eat(chosen_walk, cell_w, cell_h)
    bare_walk = pack_single_walk(bare_single, 200, 180, 4)
    bare_eat = make_placeholder_eat(bare_walk, 200, 180)
    lead_walk = pack_single_walk(leader_single, 200, 180, 4)
    lead_eat = make_placeholder_eat(lead_walk, 200, 180)

    if args.preview:
        render_preview(
            [
                ("garden_lion_troupe: walk (12f@10.0)", chosen_walk),
                ("garden_lion_troupe: eat (4f@8.5 ph)", eat_troupe),
                ("garden_lion_bare: walk (12f@9.0)", bare_walk),
                ("garden_lion_leader: walk (12f@10.0)", lead_walk),
            ],
            Path(args.preview),
            cell_w,
            cell_h,
        )

    if not args.preview_only:
        p1 = save_sheet("garden_lion_troupe", cell_w, cell_h, [-4.0, -34.0], [0.78, 0.78], chosen_walk, 10.0, eat_troupe, 8.5)
        p2 = save_sheet("garden_lion_bare", 200, 180, [0.0, -29.6], [0.78, 0.78], bare_walk, 9.0, bare_eat, 8.5)
        p3 = save_sheet("garden_lion_leader", 200, 180, [0.0, -29.6], [0.78, 0.78], lead_walk, 10.0, lead_eat, 8.5)
        print("[SAVED]", p1, p2, p3)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
