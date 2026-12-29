# Field & Validation Reference (`pvz_rouge`)

Derived from `scripts/resources_data/*.gd`, `scripts/maps/cell_slot_helper.gd`, `scripts/boss/boss_skill_config.gd`, and `tools/validate_data.gd`.

## 1. `PlantData` Key Fields (`scripts/resources_data/plant_data.gd`)

| Field | Allowed Values / Default | Notes |
|---|---|---|
| `plant_id` | non-empty `String` (snake_case) | MUST match `scenes/plants/<plant_id>.tscn`. |
| `plant_type` | `"attacker"` / `"defender"` / `"producer"` / `"bomber"` | Determines base behavior category. |
| `cell_slot` | `"main"` (default) / `"carrier"` / `"shell"` / `"overlay"` | Multi-slot cell rules via `CellSlotHelper`. |
| `upgrade_from` | `""` (default) or base `plant_id` | Non-empty marks a purple-card upgrade requiring the base plant already on that cell (`CellSlotHelper.get_upgrade_target`). |
| `terrain_mask` | `int = 0` (`@export_flags`) | `0` uses legacy `CarrierHelper` rules. Bit flags: `Grass=1`, `Water=2`, `Ice=4`, `Grave=8`, `Power=16`, `Sun=32`, `Lava=64`, `Carrier=128`. Bit `1 << clampi(terrain, 0, 6)` checked against mask. |
| `lobbed_projectile` | `bool = false` | Enables cubic Bezier lobbed arc (`"lob"` damage bypasses front shields like `screendoor`). |
| `rarity` | `"common"` / `"rare"` / `"epic"` | Shop pool weighting. |
| `tags` / `theme_tags` | `Array[String]` | Synergies (`"shooter"`, `"aquatic"`, `"defender"`, etc.) & theme pool filtering (`"common"` = all themes). |

### `CellSlotHelper` Behavioral Priorities (`scripts/maps/cell_slot_helper.gd`)
- **Bite target priority**: `shell_plant` -> `current_plant` -> `carrier_plant`.
- **Shovel priority**: removes `current_plant` first, then `shell_plant`, then `carrier_plant`.
- **Grave terrain**: blocks placement unless the card is a purple-card upgrade (`upgrade_from != ""`).
- **Water terrain for `shell`**: requires `lily_pad` carrier or `"aquatic"` in `pd.tags`.

## 2. `ZombieData` Key Fields (`scripts/resources_data/zombie_data.gd`)

| Field | Allowed Values / Default | Notes |
|---|---|---|
| `zombie_id` | non-empty `String` | MUST match `scenes/zombies/<zombie_id>.tscn` (e.g. `dolphin_rider` -> `dolphin_rider.tscn`). |
| `threat_cost` | `int > 0` (`10`) | Checked strictly (`<= 0` fails `validate_data.gd`). |
| `lane_affinity` | `"land"` (default) / `"water"` / `"both"` | Filtered by `RowSpawnSelector` using grid water-cell majority (`>= 5` water cells = water lane). |
| `trait_id` | `""` or trait key | Dispatched in `scripts/zombies/zombie_traits.gd`. |
| `is_armored` / `armor_health` | `bool = false`, `float = 0.0` | Armor absorbs damage before `max_health`. |
| `theme_tags` | `["common"]` | Pool query filter in `ZombieSpawner`. |

## 3. `ItemData` & `ThemeData` / `BossSkillConfig`

- **`ItemData` (`scripts/resources_data/item_data.gd`)**: requires `item_id != ""` and `price > 0`. `stat_mods` uses 6-stat percentage keys (e.g. `"attack_speed_pct"`, `"plant_hp_pct"`).
- **`ThemeData` (`scripts/resources_data/theme_data.gd`)**: requires `theme_id != ""` and `res://resources/maps/<battle_map_id>.tres` to exist. Supports `bgm_id`, `boss_bgm_id`, `boss_skill_config_path`, `is_dlc`, `env_hazard_weights`.
- **`BossSkillConfig` (`scripts/boss/boss_skill_config.gd`)**:
  - `phase2_hp_ratio` (`0.65`), `phase3_hp_ratio` (`0.30`), `phase2_speed_mult` (`1.18`), `phase3_speed_mult` (`1.38`)
  - `element_mode`: `"fire"` / `"ice"` / `"grave"`
  - `summon_zombie_ids`: `Array[String]` (each ID must have a valid zombie scene)

## 4. `validate_data.gd` & `DataRegistry` Invariants

| Resource Folder | Class | Mandatory Checks |
|---|---|---|
| `res://resources/plants/*.tres` | `PlantData` | `plant_id != ""` AND `res://scenes/plants/<plant_id>.tscn` exists |
| `res://resources/zombies/*.tres` | `ZombieData` | `zombie_id != ""` AND `threat_cost > 0` AND `res://scenes/zombies/<zombie_id>.tscn` exists |
| `res://resources/heroes/*.tres` | `HeroPresetData` | `hero_id != ""` AND `not initial_cards.is_empty()` |
| `res://resources/items/*.tres` | `ItemData` | `item_id != ""` AND `price > 0` |
| `res://resources/themes/*.tres` | `ThemeData` | `theme_id != ""` AND `res://resources/maps/<battle_map_id>.tres` exists |
| `res://resources/maps/*.tres` | `BattleMapData` | `map_id != ""`; `terrain_grid.size()` should equal `rows * cols` |

## 5. Audio & Damage Visual Asset Conventions

Migrated from the retired `assets/audio/README_ASSETS.md` (the built-in synth BGM fallback is archived in `docs/archive/audio_bgm_synth/`).

- **BGM (`assets/audio/bgm/`)**: Supports `.ogg` (preferred, auto-loop), `.mp3`, `.wav` (`LOOP_FORWARD` enabled automatically for BGM; `victory`/`defeat` jingles do not loop). Core names: `menu`, `map`, `act_1`, `act_2`, `act_3`, `boss`, `shop`, `victory`, `defeat`. Adding `<bgm_id>_bass.ogg` enables flag/final-wave stem layering via `BgmLayerController`.
- **SFX (`assets/audio/sfx/`)**: Supports `.wav` (preferred), `.ogg`, `.mp3`. Same-ID multi-variant randomization is supported by naming files `<sfx_id>_1.wav`, `<sfx_id>_2.wav`, `<sfx_id>_3.wav` (auto-selected randomly with slight pitch jitter).
- **Zombie state folders (`assets/zombies/<id>/`)**: Optional frame sequences under `walk/`, `eat/`, `walk_armless/`, `eat_armless/`, `die/`, `boom_die/`. Shared overlay/debris parts live under `assets/zombies/_parts/` (armor cracks `*_dmg1.png`/`*_dmg2.png`, `arm_debris.png`, `head_debris.png`, `arm_wound.png`).
- **Plant damage visuals (`assets/plants/`)**: Optional multi-stage sequences under `assets/plants/<id>/{idle,cracked1,cracked2}/` (auto-switched at `<66%` / `<33%` HP); shared overlays/debris live under `assets/plants/_damage/` (`bite_light.png`, `bite_heavy.png`, `spike_worn.png`, `leaf_debris.png`, `nut_debris.png`).
