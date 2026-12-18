#!/usr/bin/env python3
"""6 件 DLC 饰品图标批处理入库脚本。

输入（不入库，位于 tmp/ 下）：
  tmp/素材合集/gemini/inbox/items_dlc/*.png   6 张白底原图
输出：
  assets/generated_raw/items_dlc_batch/*      原始图归档（不入 Git）
  assets/items/generated/<id>.png             128x128 RGBA 透明图标
"""
from __future__ import annotations

import importlib.util
import shutil
import sys
from pathlib import Path
from PIL import Image, ImageDraw

sys.dont_write_bytecode = True

ROOT = Path(__file__).resolve().parents[1]
INGEST_PATH = ROOT / ".agents" / "skills" / "pvz-gemini-art-pipeline" / "scripts" / "ingest_gemini_batch.py"
INBOX = ROOT / "tmp" / "素材合集" / "gemini" / "inbox" / "items_dlc"
RAW_ARCHIVE = ROOT / "assets" / "generated_raw" / "items_dlc_batch"
OUT_DIR = ROOT / "assets" / "items" / "generated"
PREVIEW_PATH = Path(
    r"C:\Users\乖奇熊\.gemini\antigravity\brain\7567965e-1fe0-4f68-90e6-d4357c35ff12\scratch\items_dlc_ingested_preview.png"
)

# (item_id, punch_ring_holes)
ITEMS: list[tuple[str, bool]] = [
    ("anchor_amulet", True),   # 抠透顶部圆环与缠绳白洞；蓝宝石由饱和度保护
    ("spore_bell", False),     # 封闭铃铛无贯穿孔；关闭以保护荧光紫孢子高光与圆斑
    ("lotus_cradle", False),   # 实体莲盘无贯穿孔；关闭以保护玉叶反光与金色晨露高光
    ("amber_lure", True),      # 抠透顶部黄铜口哨吊环与红绳结白洞；琥珀与小蜂由饱和度保护
    ("lucky_dice", False),     # 实心六面体无内孔；关闭以保护暖奶黄骰面与补丁高光
    ("hail_anvil", False),     # 铸铁铁砧与冰晶无贯穿孔；关闭以保护寒霜结晶与冰晶高光
]


def load_ingest_module():
    spec = importlib.util.spec_from_file_location("pvz_ingest_gemini_batch", str(INGEST_PATH))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def fit_canvas(cut: Image.Image, size: tuple[int, int], pad: int) -> Image.Image:
    bb = cut.getbbox()
    if bb is None:
        raise ValueError("Empty cutout bbox")
    crop = cut.crop(bb)
    tw, th = size
    inner_w = max(1, tw - pad * 2)
    inner_h = max(1, th - pad * 2)
    sc = min(inner_w / float(crop.width), inner_h / float(crop.height))
    nw = max(1, int(round(crop.width * sc)))
    nh = max(1, int(round(crop.height * sc)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    out.alpha_composite(resized, ((tw - nw) // 2, (th - nh) // 2))
    return out


def make_checkerboard(w: int, h: int, cell: int = 16) -> Image.Image:
    bg = Image.new("RGBA", (w, h), (70, 74, 82, 255))
    draw = ImageDraw.Draw(bg)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            if ((x // cell) + (y // cell)) % 2 == 0:
                draw.rectangle([x, y, x + cell - 1, y + cell - 1], fill=(108, 114, 126, 255))
    return bg


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass
    ingest = load_ingest_module()
    RAW_ARCHIVE.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    outputs: list[tuple[str, Image.Image]] = []
    for item_id, punch in ITEMS:
        fn = f"{item_id}.png"
        src = INBOX / fn
        if not src.exists():
            raise FileNotFoundError(f"Missing inbox asset: {src}")
        shutil.copy2(src, RAW_ARCHIVE / fn)
        with Image.open(src) as im:
            cut = ingest.remove_white_background(
                im,
                threshold=236,
                sat_max=28,
                max_work_dim=800,
                punch_ring_holes=punch,
            )
        out = fit_canvas(cut, (128, 128), 8)
        out.save(OUT_DIR / fn, "PNG")
        outputs.append((item_id, out))
        print(f"[OK] {fn:20s} punch={str(punch):5s} -> {out.size}")

    cols = 3
    rows = 2
    tile = 192
    margin = 16
    sheet_w = cols * tile + (cols + 1) * margin
    sheet_h = rows * tile + (rows + 1) * margin
    sheet = make_checkerboard(sheet_w, sheet_h, 16)
    draw = ImageDraw.Draw(sheet)
    for idx, (item_id, img) in enumerate(outputs):
        r = idx // cols
        c = idx % cols
        ox = margin + c * (tile + margin)
        oy = margin + r * (tile + margin)
        scaled = img.resize((160, 160), Image.Resampling.NEAREST)
        sheet.alpha_composite(scaled, (ox + 16, oy + 8))
        draw.text((ox + 12, oy + 172), item_id, fill=(255, 255, 255, 255))

    PREVIEW_PATH.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(PREVIEW_PATH, "PNG")
    print(f"[OK] Preview saved to {PREVIEW_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
