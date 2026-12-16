extends Resource
class_name ThemeData

## 世界主题配置（只读 .tres）
## 负责世界视觉氛围、地图关联、阵营词条池与 1 句话世界法则

@export var theme_id: String = "day_frontyard"
@export var display_name: String = "阳光前院"
@export_multiline var rule_summary: String = "标准阳光草坪，天降阳光充足。"

@export var background_path: String = "res://assets/backgrounds/lawn_day.jpg"
@export var ambient_tint: Color = Color.WHITE
@export var bgm_id: String = ""
@export var boss_bgm_id: String = ""
@export var boss_skill_config_path: String = ""

@export var battle_map_id: String = "frontyard_standard"
@export var plant_pool_tags: Array[String] = ["common"]
@export var zombie_pool_tags: Array[String] = ["common"]
@export var boss_zombie_id: String = "flag"

@export var sky_sun_interval: float = 11.0
@export var brain_bonus_mult: float = 1.0
@export var difficulty_scale: float = 1.0

## PvZ2 风格世界 DLC 扩展预留字段
@export var is_dlc: bool = false
@export var dlc_pack_id: String = ""
@export var dlc_version: String = "1.0.0"
@export var unlock_condition_text: String = ""
@export var env_hazard_weights: Dictionary = {}
