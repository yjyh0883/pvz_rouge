---
name: pvz-gemini-art-pipeline
description: >-
  Use when generating or batch-ingesting pvz_rouge visual assets (items, boss relics,
  custom zombies, or DLC lawn backgrounds) via Gemini web UI with PvZ1 style-lock
  reference images, cutout/resizing into Godot assets, and wiring .tres/.gd files.
---

# PvZ Gemini Web Semi-Automated Art Pipeline

Streamlined **group-based** workflow for generating PvZ1-style original art via Gemini web UI (`https://gemini.google.com`) while respecting browser security boundaries (never attempt to bypass host `upload` or `download` prompts).

## Asset Groups (`scripts/asset_groups.json`)

| Group | Items | Output Spec | Reference Images (`tmp/素材合集/gemini/style_refs/`) |
|---|---|---|---|
| `items_svg` | 6 SVG placeholders (`cryo_crystal` etc.) | `128x128` transparent PNG -> `assets/items/generated/<id>.png` + `.tres` | `03_item_barometer.jpg`, `03_item_taco.png` |
| `items_borrowed` | 14 borrowed-icon items | `128x128` transparent PNG -> `assets/items/generated/<id>.png` + `.tres` | `03_item_barometer.jpg`, `03_item_taco.png` |
| `boss_relics` | 13 Act Boss relics | `128x128` transparent PNG -> `assets/items/relics/<id>.png` + `tower_act_config.gd` | `03_item_barometer.jpg`, `03_item_taco.png` |
| `zombies_custom` | `frost_cone`, `frost_bucket`, `night_sprinter` | `walk/` + `eat/` (`160x160` 4 frames) -> `assets/zombies/<id>/` | `02_zombie_cone.png` / `bucket` / `flag` |
| `themes_dlc` | `lawn_rainforest`, `lawn_chinese_garden`, `lawn_baiguling` | `1400x600` JPEG -> `assets/backgrounds/<id>.jpg` | `01_lawn_day.jpg` |

## 3-Step Workflow

1. **Prepare Refs & Print Prompt Queue**:
   ```powershell
   python .agents/skills/pvz-gemini-art-pipeline/scripts/prepare_gemini_kit.py --list-groups
   python .agents/skills/pvz-gemini-art-pipeline/scripts/prepare_gemini_kit.py --group items_svg
   ```
   Ask the user to drag the group's reference image(s) **once** from `tmp/素材合集/gemini/style_refs/` into the open Gemini web tab (`--ids a,b` filters a subset).
2. **Generate & Download in One Gemini Session**:
   - Resume the existing `browser` subagent (`Model: "flash"`) on `https://gemini.google.com/app` — do **not** call `setInputFiles`.
   - Submit prompts for that group sequentially in the same chat, trigger full-size downloads, and have the user save files into `tmp/素材合集/gemini/inbox/<group>/` (named `<id>.<ext>` or in chronological order).
3. **Preview, Cutout, Wire & QA**:
   ```powershell
   python .agents/skills/pvz-gemini-art-pipeline/scripts/ingest_gemini_batch.py --group items_svg --by-order --dry-run
   python .agents/skills/pvz-gemini-art-pipeline/scripts/ingest_gemini_batch.py --group items_svg --by-order --wire --run-qa
   ```
   Visually inspect key processed PNGs/JPGs with `read_file` to verify clean transparent edges and PvZ1 style consistency.

## Scripts & Manifest

- [scripts/asset_groups.json](./scripts/asset_groups.json)
- [scripts/prepare_gemini_kit.py](./scripts/prepare_gemini_kit.py)
- [scripts/ingest_gemini_batch.py](./scripts/ingest_gemini_batch.py)
