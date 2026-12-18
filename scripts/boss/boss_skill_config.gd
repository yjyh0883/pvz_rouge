extends Resource
class_name BossSkillConfig

## Boss 只读技能配置资源：一套 Boss FSM 控制器通过配置适应不同世界主题与 DLC 包

const ACT2_PLUS_MIN_PREPARE_DURATION := 1.5

@export var profile_id: String = "lawn_overlord"
@export var phase2_hp_ratio: float = 0.65
@export var phase3_hp_ratio: float = 0.30
@export var skill_cooldown: float = 6.5
@export var prepare_duration: float = 0.75
@export var recover_duration: float = 0.65
@export var summon_zombie_ids: Array[String] = ["imp", "cone"]
@export var stomp_damage: float = 120.0
@export var element_mode: String = "fire"
@export var phase2_speed_mult: float = 1.18
@export var phase3_speed_mult: float = 1.38


static func build_for_theme(theme: ThemeData) -> BossSkillConfig:
	if theme != null and theme.boss_skill_config_path != "" and ResourceLoader.exists(theme.boss_skill_config_path):
		var loaded := load(theme.boss_skill_config_path) as BossSkillConfig
		if loaded != null:
			return loaded
	return _build_by_theme_id(theme.theme_id if theme != null else "day_frontyard")


static func resolve_for_spawn(is_map_mode: bool, act_index: int, boss_id: String, theme: ThemeData) -> BossSkillConfig:
	if not is_map_mode:
		return build_for_theme(theme)
	var tid := "day_frontyard"
	if act_index >= 3 or boss_id == "newspaper":
		tid = "mist_night"
	elif act_index == 2 or boss_id == "frost_bucket":
		tid = "frostbite_cave"
	var cfg: BossSkillConfig = null
	if theme != null and theme.theme_id == tid and theme.boss_skill_config_path != "" and ResourceLoader.exists(theme.boss_skill_config_path):
		cfg = load(theme.boss_skill_config_path) as BossSkillConfig
	if cfg == null:
		cfg = _build_by_theme_id(tid)
	if act_index >= 2 and cfg.prepare_duration < ACT2_PLUS_MIN_PREPARE_DURATION:
		var copy := cfg.duplicate(true) as BossSkillConfig
		copy.prepare_duration = ACT2_PLUS_MIN_PREPARE_DURATION
		return copy
	return cfg


static func _build_by_theme_id(tid: String) -> BossSkillConfig:
	var cfg := BossSkillConfig.new()
	match tid:
		"mist_night":
			cfg.profile_id = "grave_overlord"
			cfg.element_mode = "grave"
			cfg.summon_zombie_ids = ["imp", "night_sprinter"]
		"frostbite_cave":
			cfg.profile_id = "frost_overlord"
			cfg.element_mode = "ice"
			cfg.summon_zombie_ids = ["frost_cone", "imp"]
		"pansidong":
			cfg.profile_id = "spider_queen"
			cfg.element_mode = "grave"
			cfg.summon_zombie_ids = ["pansidong_spiderling", "pansidong_scout"]
		_:
			cfg.profile_id = "lawn_overlord"
			cfg.element_mode = "fire"
			cfg.summon_zombie_ids = ["imp", "cone"]
	return cfg
