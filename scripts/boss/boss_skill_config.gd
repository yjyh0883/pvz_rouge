extends Resource
class_name BossSkillConfig

## Boss 只读技能配置资源：一套 Boss FSM 控制器通过配置适应不同世界主题与 DLC 包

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
	var cfg := BossSkillConfig.new()
	var tid := theme.theme_id if theme != null else "day_frontyard"
	match tid:
		"mist_night":
			cfg.profile_id = "grave_overlord"
			cfg.element_mode = "grave"
			cfg.summon_zombie_ids = ["imp", "night_sprinter"]
		"frostbite_cave":
			cfg.profile_id = "frost_overlord"
			cfg.element_mode = "ice"
			cfg.summon_zombie_ids = ["frost_cone", "imp"]
		_:
			cfg.profile_id = "lawn_overlord"
			cfg.element_mode = "fire"
			cfg.summon_zombie_ids = ["imp", "cone"]
	return cfg
