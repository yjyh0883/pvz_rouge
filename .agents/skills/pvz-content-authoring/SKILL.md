---
name: pvz-content-authoring
description: >-
  Use when adding or modifying data-driven gameplay content in pvz_rouge, including
  new plants (standard, carrier, protective shell, lobbed catapult, purple-card upgrade),
  zombies (land/water affinity, traits, sprite sheets), items, battle maps, themes,
  boss skill configs, or World DLC packages.
---

# PvZ Content Authoring

Follow these exact resource, scene, and validation workflows when expanding content in `pvz_rouge`.

## 1. Add a Plant

1. Create `resources/plants/<plant_id>.tres` (`PlantData`, read-only defaults — copy from [references/templates.md](./references/templates.md)).
   - Configure `cell_slot` (`"main"` / `"carrier"` / `"shell"` / `"overlay"`), optional `upgrade_from` (purple-card upgrade prerequisite `plant_id`), `terrain_mask`, and `lobbed_projectile`.
2. Create `scenes/plants/<plant_id>.tscn` — **filename stem MUST equal `plant_id`**.
   - Reuse an existing script (`peashooter.gd`, `lob_pult.gd`, `pumpkin.gd`, `wallnut.gd`, `sunflower.gd`, `plant_base.gd`) whenever possible, or create a new `scripts/plants/<plant_id>.gd` (`<= 300` lines).
3. Optional visuals: place frames under `assets/plants/<plant_id>/`; headless tests still work via `SpriteRect` fallback. `DataRegistry` auto-discovers `resources/plants/*.tres`.

## 2. Add a Zombie

1. Create `resources/zombies/<zombie_id>_zombie.tres` (`ZombieData`, `threat_cost > 0`, `lane_affinity` `"land"` / `"water"` / `"both"`, optional `trait_id`).
2. Create `scenes/zombies/<zombie_id>.tscn` — **CRITICAL: scene basename MUST equal `zombie_id`, NOT `<zombie_id>_zombie.tscn`** (required by `validate_data.gd` and `ZombieSpawner._build_zombie_scene_cache()`).
3. If adding custom behavior, dispatch via `trait_id` in `scripts/zombies/zombie_traits.gd` and implement details in a focused helper so no file exceeds 300 lines.
4. Optional visuals: add `assets/zombies/<id>/sheet.png` + `sheet.json`, `die/` frames, `assets/zombies/parts/`, and register layout/alias in `scripts/zombies/zombie_visual_assets.gd`.

## 3. Add an Item

1. Create `resources/items/<item_id>.tres` (`ItemData`) with non-empty `item_id`, `price > 0`, `stat_mods`, `theme_tags`, and `synergy_tags`. `DataRegistry` auto-loads `resources/items/*.tres`.

## 4. Add a Theme / Boss Profile / World DLC Pack

1. Create `BattleMapData` at `resources/maps/<map_id>.tres` (terrain array length MUST equal `rows * cols`).
2. Create `ThemeData` (`resources/themes/<theme_id>.tres` or inside DLC directory) pointing `battle_map_id` to an existing map.
3. Optional Boss FSM profile: create `BossSkillConfig` `.tres` and set `boss_skill_config_path` on `ThemeData` / `WorldDLCPackage`.
4. Optional BGM stems: set `bgm_id` / `boss_bgm_id` matching `assets/audio/bgm/<bgm_id>.ogg` (adding `<bgm_id>_bass.ogg` enables automatic flag/final-wave stem layering).
5. For hot-pluggable worlds, package `WorldDLCPackage` `.tres` in `res://dlc/worlds/` (or `user://dlc/worlds/`), following [docs/specs/WORLD_DLC_INTERFACE.md](../../../docs/specs/WORLD_DLC_INTERFACE.md).

## 5. Mandatory Verification

- `tools/tests/test_runner.gd` (`_suite_data()`) automatically validates all `.tres` resources and matching `.tscn` files. Add targeted assertions in `test_runner.gd` if introducing new traits, slots, or upgrade rules.
- Run the full headless QA check (do NOT pass `-SkipImport` after adding `.tres` or `.tscn` files):
  ```powershell
  powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1
  ```

## References

- Copy-paste `.tres` / `.tscn` templates: [references/templates.md](./references/templates.md)
- Field schemas & validation rules: [references/field_reference.md](./references/field_reference.md)
