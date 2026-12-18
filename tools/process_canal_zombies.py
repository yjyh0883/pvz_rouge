#!/usr/bin/env python3
"""运河泳池（pool_canal）新僵尸立绘批处理脚本。

输入（不入库，位于 tmp/ 下）：
  tmp/素材合集/gemini/inbox/canal_zombies/<id>.png        白底立绘（含护甲原态）
  tmp/素材合集/gemini/inbox/canal_zombies/<id>_bare.png   去甲态立绘（仅护甲僵尸可选）
输出（入库）：
  assets/zombies/<id>/sheet.png + sheet.json               walk/eat（护甲僵尸另含 walk_alt/eat_alt）
  assets/zombies/<id>/die/frame_00..07.png                 倒地渐隐序列（供 ZombieDeathFX 的 die 动画）
  assets/zombies/parts/<id>_head.png / <id>_arm.png        掉头/掉臂部件
  assets/zombies/parts/<armor>_{dmg1,dmg2,broken}.png      护甲受损/破碎部件（仅护甲僵尸）

用法：
  D:/dev_sofeware/tools/python314/python.exe tools/process_canal_zombies.py
"""
from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path
from PIL import Image, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
INBOX = ROOT / "tmp" / "素材合集" / "gemini" / "inbox" / "canal_zombies"
ZOMBIE_OUT = ROOT / "assets" / "zombies"
PARTS_OUT = ZOMBIE_OUT / "parts"

CELL_H = 208
BOTTOM_PAD = 4
MAX_H = 190
CELL_W_MIN = 200
SCRIPT_BASE_POS = [-12.1, -26.0]
SCRIPT_SCALE = [0.78, 0.78]

# body_frac: 角色躯干在抠图 bbox 宽度中的归一化位置（用于把身体对准动画格中心）
# head/arm/armor: 归一化裁剪框 (x0, y0, x1, y1)
SPECS = {
    "canal_netter": {
        "body_frac": 0.32,
        "head": (0.07, 0.00, 0.43, 0.45),
        "arm": (0.12, 0.62, 0.27, 0.86),
        "bare": False,
        "armor": None,
    },
    "canal_sailor": {
        "body_frac": 0.37,
        "head": (0.00, 0.20, 0.31, 0.58),
        "arm": (0.00, 0.56, 0.20, 0.80),
        "bare": True,
        "armor": {"crop": (0.32, 0.00, 1.00, 0.90), "base": "canal_sailor"},
    },
    "canal_lifeguard": {
        "body_frac": 0.46,
        "head": (0.00, 0.00, 0.76, 0.36),
        "arm": (0.03, 0.31, 0.26, 0.53),
        "bare": True,
        "armor": {"crop": (0.27, 0.36, 1.00, 0.65), "base": "canal_lifeguard"},
    },
    "canal_diver": {
        "body_frac": 0.44,
        "head": (0.00, 0.00, 0.78, 0.52),
        "arm": (0.16, 0.68, 0.35, 0.87),
        "bare": False,
        "armor": None,
    },
    "canal_harpooner": {
        "body_frac": 0.56,
        "head": (0.36, 0.00, 0.69, 0.40),
        "arm": (0.33, 0.44, 0.50, 0.63),
        "bare": False,
        "armor": None,
    },
}

WALK_MOTION = [(0, 0, 0.0), (-3, 1.2, 1.5), (0, 0, 0.0), (-2, -1.0, -1.2)]
EAT_MOTION = [(-2, -1.0, 2.2), (-5, -3.0, 4.0), (-4, -4.0, 5.2), (-1, -2.0, 2.8)]


def load_ingest_module():
    spec = importlib.util.spec_from_file_location("pvz_ingest_gemini_batch", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def cutout_figure(path: Path, ingest) -> Image.Image:
    with Image.open(path) as im:
        cut = ingest.remove_white_background(im, max_work_dim=0)
    bbox = cut.getbbox()
    if bbox is None:
        raise ValueError(f"Empty cutout: {path}")
    return cut.crop(bbox)


def layout_cell(fig: Image.Image, body_frac: float) -> tuple[Image.Image, int, float]:
    w, h = fig.size
    scale = min(MAX_H / float(h), MAX_H / float(w))
    nw = max(1, int(round(w * scale)))
    nh = max(1, int(round(h * scale)))
    resized = fig.resize((nw, nh), Image.Resampling.LANCZOS)
    left = body_frac * nw
    right = (1.0 - body_frac) * nw
    cell_w = max(CELL_W_MIN, int(round(2.0 * max(left, right))) + 4)
    if cell_w % 2 == 1:
        cell_w += 1
    cell = Image.new("RGBA", (cell_w, CELL_H), (0, 0, 0, 0))
    px = int(round(cell_w / 2.0 - left))
    py = CELL_H - BOTTOM_PAD - nh
    cell.alpha_composite(resized, (px, py))
    return cell, cell_w, float(scale)


def make_frame(cell: Image.Image, dx: float, dy: float, rot_deg: float) -> Image.Image:
    if dx == 0 and dy == 0 and abs(rot_deg) < 0.01:
        return cell
    pivot = (cell.width / 2.0, CELL_H - BOTTOM_PAD - 2.0)
    frame = cell.rotate(rot_deg, resample=Image.Resampling.BICUBIC, center=pivot)
    if dx != 0 or dy != 0:
        shifted = Image.new("RGBA", cell.size, (0, 0, 0, 0))
        shifted.alpha_composite(frame, (int(round(dx)), int(round(dy))))
        frame = shifted
    return frame


def make_die_frames(cell: Image.Image) -> list[Image.Image]:
    angles = [0.0, -14.0, -30.0, -46.0, -62.0, -76.0, -86.0, -92.0]
    frames: list[Image.Image] = []
    pivot = (cell.width / 2.0, CELL_H - BOTTOM_PAD - 2.0)
    for i, ang in enumerate(angles):
        img = cell.rotate(ang, resample=Image.Resampling.BICUBIC, center=pivot)
        if i >= len(angles) - 2:
            fade = 0.86 if i == len(angles) - 2 else 0.66
            alpha = img.getchannel("A").point(lambda a: int(a * fade))
            img.putalpha(alpha)
        frames.append(img)
    return frames


def crop_part(fig: Image.Image, roi: tuple[float, float, float, float], target_w: int, target_h: int, pad: int = 2) -> Image.Image:
    w, h = fig.size
    x0 = max(0, int(round(roi[0] * w)))
    y0 = max(0, int(round(roi[1] * h)))
    x1 = min(w, int(round(roi[2] * w)))
    y1 = min(h, int(round(roi[3] * h)))
    piece = fig.crop((x0, y0, x1, y1))
    bb = piece.getbbox()
    if bb is not None:
        piece = piece.crop(bb)
    pw, ph = piece.size
    sc = min((target_w - pad * 2) / float(pw), (target_h - pad * 2) / float(ph))
    nw = max(1, int(round(pw * sc)))
    nh = max(1, int(round(ph * sc)))
    piece = piece.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    canvas.alpha_composite(piece, ((target_w - nw) // 2, (target_h - nh) // 2))
    return canvas


def tint_damage(img: Image.Image, brightness: float, desat: float, alpha: float = 1.0) -> Image.Image:
    rgb = img.convert("RGB")
    rgb = ImageEnhance.Color(rgb).enhance(desat)
    rgb = ImageEnhance.Brightness(rgb).enhance(brightness)
    out = rgb.convert("RGBA")
    out.putalpha(img.getchannel("A"))
    if alpha < 1.0:
        out.putalpha(img.getchannel("A").point(lambda a: int(a * alpha)))
    return out


def process_zombie(zid: str, spec: dict, ingest) -> None:
    src = INBOX / f"{zid}.png"
    if not src.exists():
        print(f"[SKIP] missing raw art: {src}")
        return
    fig = cutout_figure(src, ingest)
    cell, cell_w, _ = layout_cell(fig, float(spec["body_frac"]))

    rows: list[tuple[str, list[Image.Image]]] = [
        ("walk", [make_frame(cell, dx, dy, rot) for dx, dy, rot in WALK_MOTION]),
        ("eat", [make_frame(cell, dx, dy, rot) for dx, dy, rot in EAT_MOTION]),
    ]
    bare_src = INBOX / f"{zid}_bare.png"
    bare_cell: Image.Image | None = None
    if spec["bare"] and bare_src.exists():
        bare_fig = cutout_figure(bare_src, ingest)
        bare_cell, bare_w, _ = layout_cell(bare_fig, float(spec["body_frac"]))
        if bare_w != cell_w:
            padded = Image.new("RGBA", (cell_w, CELL_H), (0, 0, 0, 0))
            padded.alpha_composite(bare_cell, ((cell_w - bare_w) // 2, 0))
            bare_cell = padded
        rows.append(("walk_alt", [make_frame(bare_cell, dx, dy, rot) for dx, dy, rot in WALK_MOTION]))
        rows.append(("eat_alt", [make_frame(bare_cell, dx, dy, rot) for dx, dy, rot in EAT_MOTION]))

    out_dir = ZOMBIE_OUT / zid
    out_dir.mkdir(parents=True, exist_ok=True)
    max_cols = max(len(frames) for _, frames in rows)
    sheet = Image.new("RGBA", (cell_w * max_cols, CELL_H * len(rows)), (0, 0, 0, 0))
    anims = []
    for r_idx, (aname, frames) in enumerate(rows):
        for c_idx, fr in enumerate(frames):
            sheet.alpha_composite(fr, (c_idx * cell_w, r_idx * CELL_H))
        anims.append({
            "name": aname,
            "row": r_idx,
            "count": len(frames),
            "fps": 8.0 if aname.startswith("walk") else 9.0,
            "loop": True,
        })
    sheet.save(out_dir / "sheet.png", "PNG")
    meta = {
        "cell_w": cell_w,
        "cell_h": CELL_H,
        "pos": SCRIPT_BASE_POS,
        "scale": SCRIPT_SCALE,
        "animations": anims,
    }
    (out_dir / "sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    die_dir = out_dir / "die"
    die_dir.mkdir(parents=True, exist_ok=True)
    for old in die_dir.glob("*.png"):
        old.unlink()
    for i, fr in enumerate(make_die_frames(cell)):
        fr.save(die_dir / f"frame_{i:02d}.png", "PNG")

    PARTS_OUT.mkdir(parents=True, exist_ok=True)
    crop_part(fig, spec["head"], 56, 56).save(PARTS_OUT / f"{zid}_head.png", "PNG")
    crop_part(fig, spec["arm"], 28, 52).save(PARTS_OUT / f"{zid}_arm.png", "PNG")

    armor = spec.get("armor")
    if armor:
        base = str(armor["base"])
        piece = crop_part(fig, armor["crop"], 68, 82)
        tint_damage(piece, 0.94, 0.88).save(PARTS_OUT / f"{base}_dmg1.png", "PNG")
        tint_damage(piece, 0.84, 0.72).save(PARTS_OUT / f"{base}_dmg2.png", "PNG")
        tint_damage(piece, 0.72, 0.55, 0.94).save(PARTS_OUT / f"{base}_broken.png", "PNG")
    print(f"[OK] {zid}: sheet {sheet.size} ({len(rows)} rows, cell {cell_w}x{CELL_H})")


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    ingest = load_ingest_module()
    for zid, spec in SPECS.items():
        process_zombie(zid, spec, ingest)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())