extends Resource
class_name BossSkillConfig

## Boss 只读技能配置资源：一套 Boss FSM 控制器通过配置适应不同世界主题与 DLC 包

const ACT2_PLUS_MIN_PREPARE_DURATION := 1.5

const BOSS_CONFIG_PATHS := {
	"football": "res://resources/boss/a1_football_captain.tres",
	"catapult": "res://resources/boss/a1_catapult_siege.tres",
	"disco_dancing": "res://resources/boss/a1_disco_duke.tres",
	"zomboni": "res://resources/boss/a2_zomboni_emperor.tres",
	"pansidong_queen": "res://resources/boss/a2_spider_queen.tres",
	"jackinthebox": "res://resources/boss/a2_jack_overlord.tres",
	"gargantuar": "res://resources/boss/a3_gargantuar_king.tres",
	"baiguling_banner": "res://resources/boss/a3_baiguling_marshal.tres",
	"baiguling_lord": "res://resources/boss/a3_baiguling_lord.tres",
	"dancing": "res://resources/boss/a3_dancing_duke.tres",
}

@export var profile_id: String = "lawn_overlord"
@export var boss_title: String = ""
@export var phase2_hp_ratio: float = 0.65
@export var phase3_hp_ratio: float = 0.30
@export var skill_cooldown: float = 6.5
@export var prepare_duration: float = 0.75
@export var recover_duration: float = 0.65
@export var summon_zombie_ids: Array[String] = ["imp", "cone"]
@export var skill_rotation: Array[String] = ["summon_squad", "shockwave_stomp", "elemental_barrage"]
@export var stomp_damage: float = 120.0
@export var element_mode: String = "fire"
@export var phase2_speed_mult: float = 1.18
@export var phase3_speed_mult: float = 1.38
@export var crown_style: String = "gold"
@export var accent_color: Color = Color(1.0, 0.84, 0.24, 1.0)
@export var phase2_color: Color = Color(1.15, 0.90, 0.78, 1.0)
@export var phase3_color: Color = Color(1.22, 0.72, 0.72, 1.0)
@export var boss_portrait_path: String = ""


static func get_config_path_for_boss(boss_id: String) -> String:
	return str(BOSS_CONFIG_PATHS.get(boss_id, ""))


static func build_for_theme(theme: ThemeData) -> BossSkillConfig:
	if theme != null and theme.boss_skill_config_path != "" and ResourceLoader.exists(theme.boss_skill_config_path):
		var loaded := load(theme.boss_skill_config_path) as BossSkillConfig
		if loaded != null:
			return loaded
	return _build_by_theme_id(theme.theme_id if theme != null else "day_frontyard")


static func resolve_debug_boss(act_index: int, boss_id: String, theme: ThemeData) -> BossSkillConfig:
	# Explicit F8 boss ID must not inherit the map's unrelated boss profile.
	var cfg := _build_by_boss_id(act_index, boss_id, theme)
	if act_index >= 2:
		cfg.prepare_duration = maxf(cfg.prepare_duration, ACT2_PLUS_MIN_PREPARE_DURATION)
	return cfg


static func resolve_for_spawn(is_map_mode: bool, act_index: int, boss_id: String, theme: ThemeData) -> BossSkillConfig:
	if not is_map_mode:
		return _build_by_boss_id(act_index, boss_id, theme) if boss_id == "baiguling_lord" else build_for_theme(theme)
	var cfg := _resolve_wave_mod_override() if ZombieNaturalPool.expanded() else null
	if cfg == null:
		cfg = _build_by_boss_id(act_index, boss_id, theme)
	if act_index >= 2:
		cfg.prepare_duration = maxf(cfg.prepare_duration, ACT2_PLUS_MIN_PREPARE_DURATION)
	return cfg


static func _resolve_wave_mod_override() -> BossSkillConfig:
	var ml := Engine.get_main_loop() as SceneTree
	var rd := ml.root.get_node_or_null("RunData") if ml != null else null
	if rd == null:
		return null
	var wm_v: Variant = rd.get("next_wave_mod")
	if not (wm_v is Dictionary):
		return null
	var cfg_path := str((wm_v as Dictionary).get("boss_skill_config_path", ""))
	if cfg_path != "" and ResourceLoader.exists(cfg_path):
		var loaded := load(cfg_path) as BossSkillConfig
		if loaded != null:
			return loaded.duplicate(true) as BossSkillConfig
	return null


static func _build_by_boss_id(act_index: int, boss_id: String, theme: ThemeData) -> BossSkillConfig:
	var cfg_path := get_config_path_for_boss(boss_id)
	if cfg_path != "" and ResourceLoader.exists(cfg_path):
		var loaded := load(cfg_path) as BossSkillConfig
		if loaded != null:
			return loaded.duplicate(true) as BossSkillConfig
	var tid := "mist_night" if act_index >= 3 else ("frostbite_cave" if act_index == 2 else "day_frontyard")
	var base := load(theme.boss_skill_config_path) as BossSkillConfig if (theme != null and theme.theme_id == tid and theme.boss_skill_config_path != "" and ResourceLoader.exists(theme.boss_skill_config_path)) else _build_by_theme_id(tid)
	return base.duplicate(true) as BossSkillConfig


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
