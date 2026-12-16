#!/usr/bin/env python3
"""Prepare crisp PvZ1 style reference packs and print group prompt queues for Gemini web."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from pathlib import Path
from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
MANIFEST_PATH = SCRIPT_DIR / "asset_groups.json"
# .agents/skills/pvz-gemini-art-pipeline/scripts -> 4 parents up is repo root
ROOT = SCRIPT_DIR.parents[3]
GEMINI_DIR = ROOT / "tmp" / "素材合集" / "gemini"
STYLE_REFS_DIR = GEMINI_DIR / "style_refs"
INBOX_ROOT = GEMINI_DIR / "inbox"

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}


def load_manifest() -> dict:
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))


def _paste_centered_white(src_path: Path, dst_path: Path, box_size: int = 512, max_inner: int = 400) -> None:
    if not src_path.exists():
        raise FileNotFoundError(f"Missing reference source: {src_path}")
    with Image.open(src_path) as im:
        rgba = im.convert("RGBA")
        scale = min(float(max_inner) / rgba.width, float(max_inner) / rgba.height)
        nw = max(1, int(round(rgba.width * scale)))
        nh = max(1, int(round(rgba.height * scale)))
        resized = rgba.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (box_size, box_size), (255, 255, 255, 255))
        canvas.alpha_composite(resized, ((box_size - nw) // 2, (box_size - nh) // 2))
        canvas.convert("RGB").save(dst_path, "PNG")


def ensure_kit(manifest: dict) -> None:
    STYLE_REFS_DIR.mkdir(parents=True, exist_ok=True)
    INBOX_ROOT.mkdir(parents=True, exist_ok=True)

    # 1. Lawn reference
    lawn_src = ROOT / "assets" / "backgrounds" / "lawn_day.jpg"
    lawn_dst = STYLE_REFS_DIR / "01_lawn_day.jpg"
    if lawn_src.exists() and not lawn_dst.exists():
        shutil.copy2(lawn_src, lawn_dst)

    # 2. Zombie references (pure white 512x512 RGB so Gemini web shows crisp outlines)
    for z_id, out_name in [
        ("cone", "02_zombie_cone.png"),
        ("bucket", "02_zombie_bucket.png"),
        ("flag", "02_zombie_flag.png"),
    ]:
        z_src = ROOT / "assets" / "zombies" / z_id / "walk" / "frame_00.png"
        z_dst = STYLE_REFS_DIR / out_name
        if z_src.exists() and not z_dst.exists():
            _paste_centered_white(z_src, z_dst, 512, 420)

    # 3. Item references
    baro_src = ROOT / "assets" / "generated_raw" / "weather_items" / "barometer_dial.jpg"
    baro_dst = STYLE_REFS_DIR / "03_item_barometer.jpg"
    if baro_src.exists() and not baro_dst.exists():
        shutil.copy2(baro_src, baro_dst)

    taco_src = ROOT / "assets" / "items" / "pvz" / "taco.png"
    taco_dst = STYLE_REFS_DIR / "03_item_taco.png"
    if taco_src.exists() and not taco_dst.exists():
        _paste_centered_white(taco_src, taco_dst, 512, 380)

    for g_name in manifest.get("groups", {}):
        (INBOX_ROOT / g_name).mkdir(parents=True, exist_ok=True)


def build_prompt(manifest: dict, group_cfg: dict, item: dict) -> str:
    tpl = manifest["style_templates"][group_cfg["kind"]]
    return tpl.format(id=item["id"], label=item["label"], subject=item["subject"])


def _safe_print(text: str) -> None:
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode("utf-8", errors="replace").decode("ascii", errors="replace"))


def main() -> int:
    parser = argparse.ArgumentParser(description="Prepare PvZ1 style refs and print Gemini web prompt queues.")
    parser.add_argument("--list-groups", action="store_true", help="List all asset groups and inbox counts")
    parser.add_argument("--group", type=str, default="", help="Group name from asset_groups.json")
    parser.add_argument("--ids", type=str, default="", help="Optional comma-separated item IDs subset")
    parser.add_argument("--json", action="store_true", help="Emit JSON output")
    args = parser.parse_args()

    manifest = load_manifest()
    ensure_kit(manifest)
    groups: dict = manifest.get("groups", {})

    if args.list_groups or not args.group:
        summary = []
        for g_name, g_cfg in groups.items():
            inbox_dir = INBOX_ROOT / g_name
            inbox_cnt = len([p for p in inbox_dir.iterdir() if p.is_file() and p.suffix.lower() in IMAGE_EXTS])
            summary.append({
                "group": g_name,
                "label": g_cfg["label"],
                "kind": g_cfg["kind"],
                "count": len(g_cfg["items"]),
                "refs": g_cfg["refs"],
                "inbox_dir": str(inbox_dir),
                "inbox_images": inbox_cnt,
            })
        if args.json:
            _safe_print(json.dumps({"style_refs_dir": str(STYLE_REFS_DIR), "groups": summary}, ensure_ascii=False, indent=2))
        else:
            _safe_print(f"Style Refs Dir : {STYLE_REFS_DIR}")
            _safe_print(f"Inbox Root Dir : {INBOX_ROOT}\n")
            for row in summary:
                _safe_print(
                    f"- {row['group']:16s} | {row['count']:2d} items | inbox={row['inbox_images']:2d} | refs={', '.join(row['refs'])} | {row['label']}"
                )
        return 0

    if args.group not in groups:
        _safe_print(f"[ERROR] Unknown group '{args.group}'. Valid: {', '.join(groups.keys())}")
        return 1

    g_cfg = groups[args.group]
    filter_ids = {x.strip() for x in args.ids.split(",") if x.strip()} if args.ids else None
    items = [it for it in g_cfg["items"] if filter_ids is None or it["id"] in filter_ids]
    if filter_ids is not None:
        found = {it["id"] for it in items}
        missing = sorted(filter_ids - found)
        if missing:
            _safe_print(f"[ERROR] IDs not found in '{args.group}': {', '.join(missing)}")
            return 1

    payload = {
        "group": args.group,
        "label": g_cfg["label"],
        "kind": g_cfg["kind"],
        "inbox_dir": str(INBOX_ROOT / args.group),
        "style_refs": [str(STYLE_REFS_DIR / r) for r in g_cfg["refs"]],
        "items": [
            {
                "index": idx + 1,
                "id": it["id"],
                "label": it["label"],
                "ref": str(STYLE_REFS_DIR / it["ref"]) if "ref" in it else None,
                "prompt": build_prompt(manifest, g_cfg, it),
            }
            for idx, it in enumerate(items)
        ],
    }

    if args.json:
        _safe_print(json.dumps(payload, ensure_ascii=False, indent=2))
        return 0

    _safe_print(f"=== Group: {payload['group']} ({payload['label']}) ===")
    _safe_print(f"Save Gemini downloads to: {payload['inbox_dir']}")
    _safe_print("Drag these reference image(s) ONCE into Gemini composer:")
    for r in payload["style_refs"]:
        _safe_print(f"  * {r}")
    _safe_print("\n--- Prompt Queue ---")
    for entry in payload["items"]:
        ref_note = f" [Ref: {Path(entry['ref']).name}]" if entry["ref"] else ""
        _safe_print(f"\n[{entry['index']}/{len(payload['items'])}] {entry['id']} - {entry['label']}{ref_note}")
        _safe_print(entry["prompt"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
