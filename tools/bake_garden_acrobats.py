#!/usr/bin/env python3
"""将 3 只中国特色杂技僵尸合集图（吐火/川剧变脸/踩高跷）切行、去背、聚簇分离并烘焙为标准 sheet.{png,json}。

保护要点：
- 仅外缘泛洪去背（punch_ring_holes=False），严格保护川剧白脸谱、白眼珠、高跷白绑腿与火焰亮芯；
- 仅擦除踩高跷行底部的水平黑参考线（row_ink > 70% 宽度且位于带底端 6px 内）；
- 小组件（火苗、火星、呛咳烟点、汗滴）自动并入距离最近的躯干主组件，确保不丢道具且不串帧。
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


def load_ingest():
    spec = importlib.util.spec_from_file_location("pvz_ingest_acro", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def erase_bottom_guide_lines(band_rgb: Image.Image, max_lines: int = 6) -> Image.Image:
    out = band_rgb.copy()
    g = out.convert("L")
    gp = g.load()
    op = out.load()
    w, h = out.size
    for y in range(max(0, h - max_lines), h):
        ink = sum(1 for x in range(w) if gp[x, y] < 210)
        if ink > w * 0.65:
            for x in range(w):
                op[x, y] = (255, 255, 255)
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
    return (x0, y0, x1 + 1, y1 + 1) if x1 >= 0 else (0, 0, w, h)


def punch_enclosed_neutral_holes(img: Image.Image, skip_white_mask: bool = False, extra_stilt_clean: bool = False) -> None:
    """清理躯干/手臂/腿间被黑描边包围的纯白背景孔（严格跳过白脸谱/眼白区域）。"""
    iw, ih = img.size
    p = img.load()
    seen = bytearray(iw * ih)
    for y in range(ih):
        for x in range(iw):
            idx = y * iw + x
            if seen[idx]:
                continue
            r, g, b, a = p[x, y]
            if a < 200 or r < 236 or g < 236 or b < 236 or (max(r, g, b) - min(r, g, b)) > 14:
                continue
            if skip_white_mask and y < int(ih * 0.52):
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            pts: list[tuple[int, int]] = []
            touches_trans = False
            b_tot = b_dark = b_blue = b_red = 0
            x0 = x1 = x
            y0 = y1 = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                if cx < x0: x0 = cx
                if cx > x1: x1 = cx
                if cy < y0: y0 = cy
                if cy > y1: y1 = cy
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if nx < 0 or ny < 0 or nx >= iw or ny >= ih:
                        touches_trans = True
                        continue
                    nr, ng, nb, na = p[nx, ny]
                    if na < 60:
                        touches_trans = True
                        continue
                    if nr >= 236 and ng >= 236 and nb >= 236 and (max(nr, ng, nb) - min(nr, ng, nb)) <= 14:
                        nidx = ny * iw + nx
                        if not seen[nidx]:
                            seen[nidx] = 1
                            q.append((nx, ny))
                    else:
                        b_tot += 1
                        if (nr + ng + nb) < 280:
                            b_dark += 1
                        if nb > nr + 20 and nb > ng + 8:
                            b_blue += 1
                        if nr > ng + 35 and nr > nb + 35:
                            b_red += 1
            # 仅清除面积合理、无蓝边且至少 55% 邻接深黑描边的封闭背景孔（且排除头部眼白区域）
            cy_mid = (y0 + y1) / 2.0
            cx_mid = (x0 + x1) / 2.0
            dark_r = (b_dark / b_tot) if b_tot > 0 else 0.0
            lower_hole = (not touches_trans) and b_tot > 0 and b_blue == 0 and dark_r >= 0.55 and 12 <= len(pts) <= 1800 and cy_mid > ih * 0.36
            stilt_foot_hole = extra_stilt_clean and b_tot > 0 and 12 <= len(pts) <= 2200 and cy_mid > ih * 0.62 and (dark_r >= 0.25 or b_red > 0)
            stilt_ribbon_hole = extra_stilt_clean and (not touches_trans) and b_tot > 0 and b_red > 0 and b_blue == 0 and 12 <= len(pts) <= 1000 and cx_mid > iw * 0.58 and cy_mid < ih * 0.45
            if lower_hole or stilt_foot_hole or stilt_ribbon_hole:
                for hx, hy in pts:
                    p[hx, hy] = (0, 0, 0, 0)


def extract_band_frames(
    src_rgb: Image.Image,
    y0: int,
    y1: int,
    expected_count: int,
    ingest,
    strip_guide: bool = False,
    punch_lower_holes: bool = True,
    skip_white_mask: bool = False,
    extra_stilt_clean: bool = False,
) -> list[Image.Image]:
    band = src_rgb.crop((0, max(0, y0 - 4), src_rgb.width, min(src_rgb.height, y1 + 4))).convert("RGB")
    if strip_guide:
        band = erase_bottom_guide_lines(band, max_lines=10)
    cut = ingest.remove_white_background(band, max_work_dim=1600, punch_ring_holes=False)
    w, h = cut.size
    ap = cut.getchannel("A").load()
    px = cut.load()

    # 连通域提取
    seen = bytearray(w * h)
    comps: list[tuple[int, list[int], list[tuple[int, int]]]] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if seen[idx] or ap[x, y] <= 16:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[idx] = 1
            pts: list[tuple[int, int]] = []
            bx0 = bx1 = x
            by0 = by1 = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                if cx < bx0:
                    bx0 = cx
                if cx > bx1:
                    bx1 = cx
                if cy < by0:
                    by0 = cy
                if cy > by1:
                    by1 = cy
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        nidx = ny * w + nx
                        if not seen[nidx] and ap[nx, ny] > 16:
                            seen[nidx] = 1
                            q.append((nx, ny))
            comps.append((len(pts), [bx0, by0, bx1 + 1, by1 + 1], pts))

    comps.sort(key=lambda t: t[0], reverse=True)
    # 选取前 expected_count 个最大躯干组件（若个别帧被轻微粘连则按垂直谷底拆分）
    majors: list[dict] = [{"area": c[0], "bb": list(c[1]), "pts": list(c[2])} for c in comps[:expected_count] if c[0] > 400]
    if len(majors) < expected_count:
        while len(majors) < expected_count and majors:
            idx = max(range(len(majors)), key=lambda i: majors[i]["bb"][2] - majors[i]["bb"][0])
            mj = majors[idx]
            x0, _, x1, _ = mj["bb"]
            counts = [0] * (x1 - x0)
            for pxx, _ in mj["pts"]:
                counts[pxx - x0] += 1
            lo = int((x1 - x0) * 0.35)
            hi = int((x1 - x0) * 0.65)
            split_x = x0 + min(range(lo, hi + 1), key=lambda k: counts[k])
            left_pts = [pt for pt in mj["pts"] if pt[0] < split_x]
            right_pts = [pt for pt in mj["pts"] if pt[0] >= split_x]
            if not left_pts or not right_pts:
                break
            def _mk(pl: list[tuple[int, int]]) -> dict:
                xs = [pt[0] for pt in pl]
                ys = [pt[1] for pt in pl]
                return {"area": len(pl), "bb": [min(xs), min(ys), max(xs) + 1, max(ys) + 1], "pts": pl}
            majors[idx:idx + 1] = [_mk(left_pts), _mk(right_pts)]
    assert len(majors) == expected_count, f"expected {expected_count} frames in band [{y0},{y1}], got {len(majors)}"

    # 将剩余合法小组件（火苗/烟点/汗滴/火星等）归并到最近躯干组件
    used_set = set()
    for c in comps[:expected_count]:
        used_set.add(id(c))
    # 用面积过滤剩余未归并组件
    for n, bb, pts in comps[expected_count:]:
        if n < 8:
            continue
        mcx = (bb[0] + bb[2]) / 2.0
        mcy = (bb[1] + bb[3]) / 2.0
        best = None
        best_d = 1e9
        for mj in majors:
            b = mj["bb"]
            dx = max(0.0, b[0] - mcx, mcx - b[2])
            dy = max(0.0, b[1] - mcy, mcy - b[3])
            d = math.hypot(dx, dy)
            if d < best_d:
                best_d = d
                best = mj
        if best is not None and best_d <= 36.0:
            best["pts"].extend(pts)
            b = best["bb"]
            b[0] = min(b[0], bb[0])
            b[1] = min(b[1], bb[1])
            b[2] = max(b[2], bb[2])
            b[3] = max(b[3], bb[3])

    majors.sort(key=lambda mj: (mj["bb"][0] + mj["bb"][2]) / 2.0)
    out: list[Image.Image] = []
    for mj in majors:
        x0, y0b, x1, y1b = mj["bb"]
        fr = Image.new("RGBA", (x1 - x0, y1b - y0b), (0, 0, 0, 0))
        fp = fr.load()
        for px0, py0 in mj["pts"]:
            fp[px0 - x0, py0 - y0b] = px[px0, py0]
        # 裁去低 alpha 噪声边缘
        tb = alpha_bbox(fr, 16)
        tight = fr.crop(tb)
        if punch_lower_holes:
            punch_enclosed_neutral_holes(tight, skip_white_mask=skip_white_mask, extra_stilt_clean=extra_stilt_clean)
        out.append(tight)
    return out


def upper_cx(img: Image.Image, y_end_frac: float = 0.50) -> float:
    ap = img.getchannel("A").load()
    w, h = img.size
    ye = max(1, int(round(h * y_end_frac)))
    sx = sw = 0.0
    for y in range(0, ye, 2):
        for x in range(0, w, 2):
            av = ap[x, y]
            if av > 48:
                sx += x * av
                sw += av
    return (sx / sw) if sw > 0 else w / 2.0


def body_cx(img: Image.Image, y_lo_frac: float = 0.55, y_hi_frac: float = 0.96) -> float:
    ap = img.getchannel("A").load()
    w, h = img.size
    y0 = max(0, int(round(h * y_lo_frac)))
    y1 = min(h, int(round(h * y_hi_frac)))
    sx = sw = 0.0
    for y in range(y0, y1, 2):
        for x in range(0, w, 2):
            av = ap[x, y]
            if av > 48:
                sx += x * av
                sw += av
    return (sx / sw) if sw > 0 else w / 2.0


def pack_row(
    raws: list[Image.Image],
    scale: float,
    cw: int,
    ch: int,
    ref_bottom: int,
    cx_mode: str = "body",
    bias_x: int = 0,
) -> tuple[list[Image.Image], int]:
    frames: list[Image.Image] = []
    clamped = 0
    for fr in raws:
        nw = max(1, int(round(fr.width * scale)))
        nh = max(1, int(round(fr.height * scale)))
        rf = fr.resize((nw, nh), Image.Resampling.LANCZOS)
        bb = alpha_bbox(rf, 16)
        rf = rf.crop(bb)
        cx = body_cx(rf) if cx_mode == "body" else upper_cx(rf)
        px0 = int(round(cw / 2.0 - cx)) + bias_x
        py0 = ref_bottom - rf.height
        if px0 < 1 or px0 + rf.width > cw - 1 or py0 < 1 or py0 + rf.height > ch - 1:
            clamped += 1
            px0 = max(1, min(cw - 1 - rf.width, px0))
            py0 = max(1, min(ch - 1 - rf.height, py0))
        cv = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        cv.alpha_composite(rf, (px0, py0))
        frames.append(cv)
    return frames, clamped


def save_zombie_sheet(
    zombie_id: str,
    cw: int,
    ch: int,
    pos: list[float],
    scale: list[float],
    rows: list[tuple[str, float, bool, list[Image.Image]]],
) -> dict:
    zdir = ZOMBIE_DIR / zombie_id
    zdir.mkdir(parents=True, exist_ok=True)
    max_cols = max(len(r[3]) for r in rows)
    sheet = Image.new("RGBA", (cw * max_cols, ch * len(rows)), (0, 0, 0, 0))
    anims = []
    for ri, (name, fps, loop, frs) in enumerate(rows):
        for ci, fr in enumerate(frs):
            sheet.alpha_composite(fr, (ci * cw, ri * ch))
        anims.append({"name": name, "row": ri, "count": len(frs), "fps": fps, "loop": loop})
    sheet_path = zdir / "sheet.png"
    sheet.save(sheet_path, "PNG")
    meta = {"zombie_id": zombie_id, "cell_w": cw, "cell_h": ch, "pos": pos, "scale": scale, "animations": anims}
    (zdir / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return {"id": zombie_id, "sheet": list(sheet.size), "cell": [cw, ch], "anims": [(a["name"], a["count"]) for a in anims]}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--fire", required=True)
    parser.add_argument("--face", required=True)
    parser.add_argument("--stilt", required=True)
    parser.add_argument("--preview", required=True)
    args = parser.parse_args()
    ingest = load_ingest()

    all_preview_rows: list[tuple[str, int, int, int, list[Image.Image]]] = []

    # 1. garden_fire_breather (236x180, pos=[0.0, -29.6])
    fire_im = Image.open(args.fire).convert("RGB")
    fw = extract_band_frames(fire_im, 375, 500, 12, ingest)
    fe = extract_band_frames(fire_im, 529, 673, 8, ingest)
    fp = extract_band_frames(fire_im, 701, 845, 4, ingest)
    f_scale = 142.0 / float(statistics.median([fr.height for fr in fw]))
    fw_p, c1 = pack_row(fw, f_scale, 236, 180, 176, "body", bias_x=12)
    fe_p, c2 = pack_row(fe, f_scale, 236, 180, 176, "body", bias_x=34)
    fp_p, c3 = pack_row(fp, f_scale, 236, 180, 176, "body", bias_x=8)
    print("[FIRE]", save_zombie_sheet("garden_fire_breather", 236, 180, [0.0, -29.6], [0.78, 0.78], [
        ("walk", 9.5, True, fw_p),
        ("eat", 9.5, True, fe_p),
        ("oil_panic", 10.0, True, fp_p),
    ]), "clamped=", [c1, c2, c3])
    all_preview_rows += [
        ("fire:walk(12)", 236, 180, 176, fw_p),
        ("fire:eat(8)", 236, 180, 176, fe_p),
        ("fire:oil_panic(4)", 236, 180, 176, fp_p),
    ]

    # 2. garden_face_changer (200x180, pos=[0.0, -29.6])
    face_im = Image.open(args.face).convert("RGB")
    cw_raw = extract_band_frames(face_im, 377, 504, 12, ingest, skip_white_mask=True)
    cs_raw = extract_band_frames(face_im, 536, 674, 8, ingest, skip_white_mask=True)
    ce_raw = extract_band_frames(face_im, 704, 842, 8, ingest, skip_white_mask=True)
    c_scale = 148.0 / float(statistics.median([fr.height for fr in cw_raw]))
    cw_p, d1 = pack_row(cw_raw, c_scale, 200, 180, 176, "body")
    ce_p, d2 = pack_row(ce_raw, c_scale, 200, 180, 176, "body")
    cs_p, d3 = pack_row(cs_raw, c_scale, 200, 180, 176, "body")
    print("[FACE]", save_zombie_sheet("garden_face_changer", 200, 180, [0.0, -29.6], [0.78, 0.78], [
        ("walk", 9.5, True, cw_p),
        ("eat", 10.0, True, ce_p),
        ("face_swap", 9.0, True, cs_p),
    ]), "clamped=", [d1, d2, d3])
    all_preview_rows += [
        ("face:walk(12)", 200, 180, 176, cw_p),
        ("face:eat(8)", 200, 180, 176, ce_p),
        ("face:face_swap(8)", 200, 180, 176, cs_p),
    ]

    # 3. garden_stilt_walker (216x200, pos=[0.0, -35.8] -> stilt tips grounded cleanly!)
    stilt_im = Image.open(args.stilt).convert("RGB")
    sw_raw = extract_band_frames(stilt_im, 326, 460, 12, ingest, strip_guide=True, extra_stilt_clean=True)
    se_raw = extract_band_frames(stilt_im, 475, 615, 8, ingest, strip_guide=True, extra_stilt_clean=True)
    swa_raw = extract_band_frames(stilt_im, 636, 735, 8, ingest, strip_guide=True, extra_stilt_clean=True)
    sea_raw = extract_band_frames(stilt_im, 754, 855, 8, ingest, strip_guide=True, extra_stilt_clean=True)
    # 同一人体比例：踩高跷高 168px，断跷普通态按原比例约 124px
    s_scale = 168.0 / float(statistics.median([fr.height for fr in sw_raw]))
    sw_p, e1 = pack_row(sw_raw, s_scale, 216, 200, 194, "upper")
    se_p, e2 = pack_row(se_raw, s_scale, 216, 200, 194, "upper", bias_x=18)
    swa_p, e3 = pack_row(swa_raw, s_scale, 216, 200, 194, "body")
    sea_p, e4 = pack_row(sea_raw, s_scale, 216, 200, 194, "body")
    pos_y = round(-29.6 + (176 - 90) * 0.78 - (194 - 100) * 0.78, 1)
    print("[STILT]", save_zombie_sheet("garden_stilt_walker", 216, 200, [0.0, pos_y], [0.78, 0.78], [
        ("walk", 8.5, True, sw_p),
        ("eat", 9.5, True, se_p),
        ("walk_alt", 9.0, True, swa_p),
        ("eat_alt", 10.0, True, sea_p),
    ]), "clamped=", [e1, e2, e3, e4], "pos_y=", pos_y)
    all_preview_rows += [
        ("stilt:walk(12)", 216, 200, 194, sw_p),
        ("stilt:eat(8)", 216, 200, 194, se_p),
        ("stilt:walk_alt(8)", 216, 200, 194, swa_p),
        ("stilt:eat_alt(8)", 216, 200, 194, sea_p),
    ]

    # 汇总绿草地预览
    tw, th = 220, 218
    cols = max(len(r[4]) for r in all_preview_rows)
    prev = Image.new("RGB", (tw * cols, th * len(all_preview_rows)), (74, 132, 56))
    dp = ImageDraw.Draw(prev)
    for ri, (lbl, cw, ch, rb, frs) in enumerate(all_preview_rows):
        y = ri * th
        for ci, fr in enumerate(frs):
            x = ci * tw
            prev.paste(fr, (x, y + 18 + (200 - ch)), fr)
            dp.rectangle([x, y, x + tw - 1, y + th - 1], outline=(52, 98, 38))
            dp.text((x + 4, y + 3), lbl if ci == 0 else str(ci), fill=(255, 250, 200))
        by = y + 18 + (200 - ch) + rb
        dp.line([(0, by), (tw * cols, by)], fill=(255, 225, 110))
    out_p = Path(args.preview)
    out_p.parent.mkdir(parents=True, exist_ok=True)
    prev.save(out_p, "PNG")
    print("[PREVIEW]", out_p)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
