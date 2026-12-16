# Resource & Scene Templates (`pvz_rouge`)

When creating new `.tres` / `.tscn` files manually, use a unique `uid://` slug (or omit `uid="..."` on the header line and let `godot --headless --import` generate a clean UID).

## 1. PlantData (`.tres`) & Plant Scene (`.tscn`)

### Standard / Lobbed Catapult Plant (`resources/plants/<plant_id>.tres`)
```ini
[gd_resource type="Resource" script_class="PlantData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/plant_data.gd" id="1_plant_data"]

[resource]
script = ExtResource("1_plant_data")
plant_id = "cabbage_pult"
plant_name = "卷心菜投手"
description = "抛物线投掷卷心菜，越过铁门与斜坡"
max_health = 110.0
attack_damage = 40.0
attack_cooldown = 2.6
attack_range = 960.0
sun_cost = 100
cooldown_time = 7.5
plant_type = "attacker"
projectile_scene = "res://scenes/projectile/pea.tscn"
color = Color(0.35, 0.8, 0.35, 1)
tags = Array[String](["shooter"])
theme_tags = Array[String](["common"])
shop_price = 30
rarity = "common"
cell_slot = "main"
upgrade_from = ""
terrain_mask = 0
lobbed_projectile = true
```

### Shell (`cell_slot = "shell"`) / Purple-Card Upgrade (`upgrade_from`) Overrides
- **Protective shell** (like `pumpkin.tres`): set `plant_type = "defender"`, `cell_slot = "shell"`, `upgrade_from = ""`, `max_health = 380.0`.
- **Purple-card upgrade**: set `upgrade_from = "<base_plant_id>"` (e.g. `"wallnut"`, `"sunflower"`, `"peashooter"`). Placement checks that `<base_plant_id>` already exists in that cell.

### Plant Scene (`scenes/plants/<plant_id>.tscn`)
Ensure filename stem matches `plant_id` (e.g. `scenes/plants/cabbage_pult.tscn`):
```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/plants/lob_pult.gd" id="1_script"]

[node name="CabbagePult" type="Node2D"]
script = ExtResource("1_script")

[node name="SpriteRect" type="ColorRect" parent="."]
size = Vector2(60, 80)
color = Color(0.35, 0.8, 0.35, 1)

[node name="Label" type="Label" parent="."]
size = Vector2(60, 80)
text = "卷心菜"
horizontal_alignment = 1
vertical_alignment = 1
theme_override_font_sizes/font_size = 10

[node name="HealthBar" type="ProgressBar" parent="."]
size = Vector2(60, 10)
value = 100.0
show_percentage = false
```

## 2. ZombieData (`.tres`) & Zombie Scene (`.tscn`)

### `resources/zombies/<zombie_id>_zombie.tres`
```ini
[gd_resource type="Resource" script_class="ZombieData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/zombie_data.gd" id="1_zombie_data"]

[resource]
script = ExtResource("1_zombie_data")
zombie_id = "snorkel"
zombie_name = "潜水僵尸"
max_health = 240.0
speed = 46.0
attack_damage = 12.0
attack_cooldown = 1.0
color = Color(0.25, 0.65, 0.85, 1)
min_difficulty = 2
is_armored = false
armor_health = 0.0
threat_cost = 24
brain_drop = 18
theme_tags = Array[String](["common", "aquatic"])
trait_id = ""
lane_affinity = "water"
```

### `scenes/zombies/<zombie_id>.tscn`
Filename stem MUST be `<zombie_id>` (e.g. `scenes/zombies/snorkel.tscn`, NOT `snorkel_zombie.tscn`):
```ini
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/zombies/zombie_base.gd" id="1_script"]

[node name="SnorkelZombie" type="Node2D"]
script = ExtResource("1_script")

[node name="SpriteRect" type="ColorRect" parent="."]
size = Vector2(50, 80)
color = Color(0.25, 0.65, 0.85, 1)

[node name="Label" type="Label" parent="."]
size = Vector2(50, 80)
text = "潜水"
horizontal_alignment = 1
vertical_alignment = 1
theme_override_font_sizes/font_size = 10

[node name="HealthBar" type="ProgressBar" parent="."]
size = Vector2(50, 10)
value = 100.0
show_percentage = false
```

## 3. ItemData (`resources/items/<item_id>.tres`)
```ini
[gd_resource type="Resource" script_class="ItemData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/item_data.gd" id="1_item"]

[resource]
script = ExtResource("1_item")
item_id = "example_charm"
item_name = "示例饰品"
description = "攻速+15% / 生命-8%"
price = 28
rarity = "common"
slot_bonus = 0
stat_mods = {"attack_speed_pct": 0.15, "plant_hp_pct": -0.08}
theme_tags = Array[String](["common"])
synergy_tags = Array[String](["shooter"])
icon_path = "res://assets/ui/icon_upgrade.png"
```

## 4. World DLC Pack (`BattleMapData` / `ThemeData` / `BossSkillConfig` / `WorldDLCPackage`)

### `BattleMapData` (`resources/maps/<map_id>.tres`)
```ini
[gd_resource type="Resource" script_class="BattleMapData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/battle_map_data.gd" id="1_map"]

[resource]
script = ExtResource("1_map")
map_id = "pool_backyard"
map_name = "后院泳池"
rows = 5
cols = 9
terrain_grid = PackedInt32Array(0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
sky_sun_interval = 11.0
brain_bonus_mult = 1.0
```

### `ThemeData` (`resources/themes/<theme_id>.tres` or DLC path)
```ini
[gd_resource type="Resource" script_class="ThemeData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/resources_data/theme_data.gd" id="1_theme"]

[resource]
script = ExtResource("1_theme")
theme_id = "my_dlc_world"
display_name = "自定义世界"
rule_summary = "一句话世界法则说明"
background_path = "res://assets/backgrounds/lawn_day.jpg"
ambient_tint = Color(1, 1, 1, 1)
bgm_id = "world_rainforest"
boss_bgm_id = "world_rainforest_boss"
boss_skill_config_path = ""
battle_map_id = "pool_backyard"
plant_pool_tags = Array[String](["common"])
zombie_pool_tags = Array[String](["common", "aquatic"])
boss_zombie_id = "gargantuar"
sky_sun_interval = 11.0
brain_bonus_mult = 1.0
difficulty_scale = 1.0
is_dlc = true
dlc_pack_id = "my_dlc_world"
dlc_version = "1.0.0"
unlock_condition_text = ""
env_hazard_weights = {}
```

### `BossSkillConfig` (`.tres`) & `WorldDLCPackage` (`res://dlc/worlds/<pack_id>.tres`)
```ini
[gd_resource type="Resource" script_class="BossSkillConfig" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/boss/boss_skill_config.gd" id="1_boss_cfg"]

[resource]
script = ExtResource("1_boss_cfg")
profile_id = "dlc_overlord"
phase2_hp_ratio = 0.65
phase3_hp_ratio = 0.30
skill_cooldown = 6.5
prepare_duration = 0.75
recover_duration = 0.65
summon_zombie_ids = Array[String](["imp", "cone"])
stomp_damage = 120.0
element_mode = "fire"
phase2_speed_mult = 1.18
phase3_speed_mult = 1.38
```
```ini
[gd_resource type="Resource" script_class="WorldDLCPackage" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/dlc/world_dlc_package.gd" id="1_dlc"]

[resource]
script = ExtResource("1_dlc")
pack_id = "my_dlc_world"
world_name = "自定义世界"
world_subtitle = "副标题"
version = "1.0.0"
required_base_version = "1.0.0"
theme_resource_path = "res://dlc/worlds/my_dlc_world_theme.tres"
bgm_id = "world_rainforest"
boss_bgm_id = "world_rainforest_boss"
boss_skill_config_path = "res://dlc/worlds/my_dlc_boss_cfg.tres"
battle_map_paths = Array[String](["res://dlc/worlds/my_dlc_map.tres"])
extra_plant_paths = Array[String]([])
extra_zombie_paths = Array[String]([])
extra_item_paths = Array[String]([])
custom_env_hazards = Array[Dictionary]([])
```
