#!/usr/bin/env python3
"""将 2x2 纯白底四帧迈腿行走图集切图、抠图、对齐并烘焙回 assets/zombies/<id>/sheet.png + sheet.json。

保留既有 eat / eat_alt / walk_alt（未指定时）与 die / parts 资源不变；若新帧宽度超出原 cell_w，
会自动对称扩容 cell_w 并居中既有行，同时更新 sheet.json。
"""
from __future__ import annotations

import argparse
import importlib.util
import json
import statistics
import sys
from pathlib import Path
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
ZOMBIE_DIR = ROOT / "assets" / "zombies"


def load_ingest():
    spec = importlib.util.spec_from_file_location("pvz_ingest_gemini_batch", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def find_white_gutter(gray: Image.Image, axis: str) -> int:
    w, h = gray.size
    px = gray.load()
    if axis == "x":
        lo, hi = int(w * 0.38), int(w * 0.62)
        best_pos, best_score = w // 2, 10**12
        for x in range(lo, hi):
            ink = 0
            for y in range(0, h, 2):
                if px[x, y] < 238:
                    ink += 1
            if ink < best_score or (ink == best_score and abs(x - w // 2) < abs(best_pos - w // 2)):
                best_score, best_pos = ink, x
        return best_pos
    lo, hi = int(h * 0.38), int(h * 0.62)
    best_pos, best_score = h // 2, 10**12
    for y in range(lo, hi):
        ink = 0
        for x in range(0, w, 2):
            if px[x, y] < 238:
                ink += 1
        if ink < best_score or (ink == best_score and abs(y - h // 2) < abs(best_pos - h // 2)):
            best_score, best_pos = ink, y
    return best_pos


def slice_2x2(src_path: Path) -> list[Image.Image]:
    im = Image.open(src_path).convert("RGBA")
    gray = im.convert("L")
    mx = find_white_gutter(gray, "x")
    my = find_white_gutter(gray, "y")
    boxes = [
        (0, 0, mx, my),
        (mx, 0, im.width, my),
        (0, my, mx, im.height),
        (mx, my, im.width, im.height),
    ]
    return [im.crop(b) for b in boxes]


def lower_body_cx(fig: Image.Image, top_frac: float = 0.0, bot_frac: float = 1.0) -> float:
    w, h = fig.size
    a = fig.getchannel("A")
    px = a.load()
    y0 = max(0, int(h * top_frac))
    y1 = min(h, int(h * bot_frac))
    sx = 0.0
    sw = 0.0
    for y in range(y0, y1, 2):
        for x in range(0, w, 2):
            av = px[x, y]
            if av > 40:
                sx += x * av
                sw += av
    return (sx / sw) if sw > 0 else (w / 2.0)


def center_pad_x(img: Image.Image, target_w: int) -> Image.Image:
    if img.width == target_w:
        return img
    out = Image.new("RGBA", (target_w, img.height), (0, 0, 0, 0))
    out.alpha_composite(img, ((target_w - img.width) // 2, 0))
    return out


def align_quads_to_ref(
    quads: list[Image.Image],
    ref_cell: Image.Image,
    ingest,
    align_mode: str = "bottom_center",
    punch_holes: bool = True,
    order: list[int] | None = None,
) -> tuple[list[Image.Image], int, int]:
    figs: list[Image.Image] = []
    for q in quads:
        cut = ingest.remove_white_background(q, max_work_dim=800, punch_ring_holes=punch_holes)
        bb = cut.getbbox()
        if bb is None:
            raise ValueError("Empty quadrant cutout")
        figs.append(cut.crop(bb))

    if order:
        figs = [figs[i] for i in order]

    ref_bb = ref_cell.getbbox()
    assert ref_bb is not None
    ref_w = ref_bb[2] - ref_bb[0]
    ref_h = ref_bb[3] - ref_bb[1]
    ref_cx = (ref_bb[0] + ref_bb[2]) / 2.0
    ref_bot = ref_bb[3]
    ref_top = ref_bb[1]
    cell_h = ref_cell.height
    orig_cell_w = ref_cell.width

    med_h = statistics.median([f.height for f in figs])
    scale = float(ref_h) / float(max(1, med_h))
    if align_mode == "bottom_ref_w":
        med_w = statistics.median([f.width for f in figs])
        scale = float(ref_w) / float(max(1, med_w))

    ref_crop = ref_cell.crop(ref_bb)
    ref_head_cx = ref_bb[0] + lower_body_cx(ref_crop, 0.0, 0.45)

    placed: list[tuple[Image.Image, int, int]] = []
    max_half_span = orig_cell_w / 2.0
    for f in figs:
        nw = max(1, int(round(f.width * scale)))
        nh = max(1, int(round(f.height * scale)))
        rf = f.resize((nw, nh), Image.Resampling.LANCZOS)
        if align_mode == "top_rope":
            py = ref_top
            anchor_x = lower_body_cx(rf, 0.0, 0.30)
            px = int(round(ref_bb[0] + lower_body_cx(ref_crop, 0.0, 0.30) - anchor_x))
        elif align_mode == "bottom_head":
            py = ref_bot - nh
            px = int(round(ref_head_cx - lower_body_cx(rf, 0.0, 0.45)))
        elif align_mode == "bottom_legs":
            py = ref_bot - nh
            px = int(round(ref_bb[0] + lower_body_cx(ref_crop, 0.60, 1.0) - lower_body_cx(rf, 0.60, 1.0)))
        else:
            py = ref_bot - nh
            px = int(round(ref_cx - nw / 2.0))
        if py < 0:
            py = 0
        if py + nh > cell_h:
            py = max(0, cell_h - nh)
        placed.append((rf, px, py))
        left_span = orig_cell_w / 2.0 - px
        right_span = (px + nw) - orig_cell_w / 2.0
        max_half_span = max(max_half_span, left_span + 2.0, right_span + 2.0)

    new_cell_w = int(round(max_half_span * 2.0))
    if new_cell_w % 2 == 1:
        new_cell_w += 1
    new_cell_w = max(orig_cell_w, new_cell_w)
    shift_x = (new_cell_w - orig_cell_w) // 2

    out_frames: list[Image.Image] = []
    for rf, px, py in placed:
        canvas = Image.new("RGBA", (new_cell_w, cell_h), (0, 0, 0, 0))
        canvas.alpha_composite(rf, (px + shift_x, py))
        out_frames.append(canvas)
    return out_frames, new_cell_w, cell_h


def apply_sheet_updates(manifest_path: Path, preview_path: Path | None = None) -> None:
    ingest = load_ingest()
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    by_zombie: dict[str, list[dict]] = {}
    for entry in manifest["entries"]:
        by_zombie.setdefault(entry["zombie_id"], []).append(entry)

    preview_rows: list[tuple[str, list[Image.Image]]] = []
    for zid, entries in by_zombie.items():
        zdir = ZOMBIE_DIR / zid
        meta_path = zdir / "sheet.json"
        sheet_path = zdir / "sheet.png"
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        sheet = Image.open(sheet_path).convert("RGBA")
        cw, ch = int(meta["cell_w"]), int(meta["cell_h"])
        anims = meta["animations"]

        rows_data: dict[str, list[Image.Image]] = {}
        for a in anims:
            r = int(a["row"])
            cnt = int(a["count"])
            rows_data[a["name"]] = [sheet.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for c in range(cnt)]

        new_cw = cw
        for e in entries:
            aname = e["anim"]
            src = Path(e["src"])
            if not src.exists():
                raise FileNotFoundError(f"Missing 2x2 sheet: {src}")
            ref_cell = rows_data[aname][0]
            quads = slice_2x2(src)
            frames, req_cw, _ = align_quads_to_ref(
                quads,
                ref_cell,
                ingest,
                align_mode=e.get("align", "bottom_center"),
                punch_holes=bool(e.get("punch_holes", True)),
                order=e.get("order"),
            )
            rows_data[aname] = frames
            new_cw = max(new_cw, req_cw)
            preview_rows.append((f"{zid}:{aname}", frames))
            print(f"[BAKED] {zid}:{aname} <- {src.name} (cell {req_cw}x{ch})")

        max_cols = max(len(rows_data[a["name"]]) for a in anims)
        out_sheet = Image.new("RGBA", (new_cw * max_cols, ch * len(anims)), (0, 0, 0, 0))
        for a in anims:
            r = int(a["row"])
            frames = [center_pad_x(fr, new_cw) for fr in rows_data[a["name"]]]
            for c, fr in enumerate(frames):
                out_sheet.alpha_composite(fr, (c * new_cw, r * ch))
        out_sheet.save(sheet_path, "PNG")
        meta["cell_w"] = new_cw
        meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"[SAVED] {zid}/sheet.png {out_sheet.size} cell_w={new_cw}")

    if preview_path and preview_rows:
        tw, th = 220, 196
        canvas = Image.new("RGBA", (4 * tw, len(preview_rows) * th), (74, 132, 56, 255))
        draw = ImageDraw.Draw(canvas)
        for r, (lbl, frames) in enumerate(preview_rows):
            y = r * th
            draw.line([(0, y + th - 10), (4 * tw, y + th - 10)], fill=(48, 92, 34, 255), width=2)
            for c, fr in enumerate(frames[:4]):
                x = c * tw
                copy = fr.copy()
                copy.thumbnail((tw - 10, th - 26), Image.Resampling.LANCZOS)
                canvas.alpha_composite(copy, (x + (tw - copy.width) // 2, y + 18 + (th - 28 - copy.height)))
                draw.rectangle([x, y, x + tw - 1, y + th - 1], outline=(56, 102, 42, 180))
                if c == 0:
                    draw.text((x + 6, y + 3), lbl, fill=(255, 250, 220))
                else:
                    draw.text((x + 6, y + 3), f"f{c}", fill=(220, 255, 210))
        preview_path.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(preview_path, "PNG")
        print(f"[PREVIEW] {preview_path}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--preview", default="")
    args = parser.parse_args()
    apply_sheet_updates(Path(args.manifest), Path(args.preview) if args.preview else None)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
