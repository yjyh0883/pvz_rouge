extends Node

## =============================================================================
## PVZ Roguelike 自动化测试运行器（无窗口 / headless）
##
## 运行方式：
##   godot --headless --path <项目根> --fixed-fps 60 res://tools/tests/test_runner.tscn
##
## 覆盖范围：
##    A. 数据层：.tres 解析、场景引用、数值合法性、静态约束
##    B. 肉鸽层：卡组合成/上限、脑币升级、难度表、路线图、商店词条、数值管线
##    H. 流派×主题矩阵：6 流派开局修正、3 主题地图/地形、BOSS/精英/黄金僵尸队列
##    C. 战斗层：网格、出怪、推进、种植扣费、铲除返还、射击命中、啃食、爆炸、阳光、脑币
##    D. 流程：波次清空进商店、生命归零进结算
##    I. 商店与成长：购买、刷新、回收、升级 4 选 1
##    J. 边界：墓碑禁种、空格铲除、连点、空卡组、空爆、连续破防
##    L. 词条与地形：能量涌动/墓碑突袭落格、能量砖增伤、冰面加速
##    M. 植物行为：向日葵产阳、寒冰减速、地刺扎伤、坚果墙数值
##    N. 存档：最高波次、通关次数、流派记录
##    E. UI 场景可实例化
##    G. 三主题各跑一遍 10 波通关
##    K. 压力与泄漏：15 植物 + 40 僵尸、反复进出场景
##    F. 30 秒自动战斗压测
##
## 退出码：0 = 全部通过，1 = 存在失败
## =============================================================================

const P4TestSuite = preload("res://tools/tests/p4_test_suite.gd")
const BalanceP0Test = preload("res://tools/tests/balance_p0_test.gd")
const BalanceP1Test = preload("res://tools/tests/balance_p1_test.gd")
const BalanceP2Test = preload("res://tools/tests/balance_p2_test.gd")
const BalanceP3Test = preload("res://tools/tests/balance_p3_test.gd")
const BalanceV2P0Test = preload("res://tools/tests/balance_v2_p0_test.gd")
const RunTelemetryTest = preload("res://tools/tests/run_telemetry_test.gd")
const BalanceV2P2Test = preload("res://tools/tests/balance_v2_p2_test.gd")
const BalanceV2P1Test = preload("res://tools/tests/balance_v2_p1_test.gd")
const BalanceRoundTwoTest = preload("res://tools/tests/balance_round_two_test.gd")
const BalanceRoundThreeTest = preload("res://tools/tests/balance_round_three_test.gd")
const BalanceRoundFourP0Test = preload("res://tools/tests/balance_round_four_p0_test.gd")
const BalanceRoundFourP1Test = preload("res://tools/tests/balance_round_four_p1_test.gd")
const BalanceRoundFourP2Test = preload("res://tools/tests/balance_round_four_p2_test.gd")
const BalanceRoundFiveTest = preload("res://tools/tests/balance_round_five_test.gd")
const Phase1W5Suite = preload("res://tools/tests/phase1_w5_suite.gd")
const Phase2SynergyInscriptionSuite = preload("res://tools/tests/phase2_synergy_inscription_suite.gd")
const Phase2PacingEventsSuite = preload("res://tools/tests/phase2_pacing_events_suite.gd")
const Phase2TravelCapSuite = preload("res://tools/tests/phase2_travel_cap_suite.gd")
const Phase2DifficultyAscensionSuite = preload("res://tools/tests/phase2_difficulty_ascension_suite.gd")
const AndroidMobileSuite = preload("res://tools/tests/android_mobile_suite.gd")
const MobileSaveSuite = preload("res://tools/tests/mobile_save_suite.gd")
const AndroidMobileP2Suite = preload("res://tools/tests/android_mobile_p2_suite.gd")
const BowlingNutsSuite = preload("res://tools/tests/bowling_nuts_suite.gd")
const IZombieCardsSuite = preload("res://tools/tests/izombie_cards_suite.gd")
const IZombieTowerSuite = preload("res://tools/tests/izombie_tower_suite.gd")
const IZombiePotionsSuite = preload("res://tools/tests/izombie_potions_suite.gd")
const IZombieRoutesSuite = preload("res://tools/tests/izombie_routes_suite.gd")
const IZombieV2ASuite = preload("res://tools/tests/izombie_v2a_suite.gd")
const IZombieV2BSuite = preload("res://tools/tests/izombie_v2b_suite.gd")
const TimeLastStandSuite = preload("res://tools/tests/time_laststand_suite.gd")
const MechanicsReworkSuite = preload("res://tools/tests/mechanics_rework_suite.gd")
const UiCopyLockSuite = preload("res://tools/tests/ui_copy_lock_suite.gd")
const PowerCurseItemsSuite = preload("res://tools/tests/power_curse_items_suite.gd")
const TacticianReworkSuite = preload("res://tools/tests/tactician_rework_suite.gd")

var _pass: int = 0
var _fail: int = 0
var _failures: Array[String] = []
var _game: Node = null
var _save_existed: bool = false
var _save_backup: PackedByteArray = PackedByteArray()
var _extra_backups: Dictionary = {}
var _fast_mode: bool = false
var _suite_filter: Array[String] = []
var _suite_timings: Array[Dictionary] = []
var _run_start_ms: int = 0
const EXTRA_SAVE_PATHS := [
	ZombieNaturalPool.CONFIG_PATH,
	"user://pvz_active_run.json",
	"user://pvz_travel_run.json",
	"user://pvz_travel_records.cfg",
	RunHistoryService.DEFAULT_PATH,
	IZombieSaveService.SAVE_FILE,
	IZombieSaveService.SAVE_FILE + ".tmp",
]


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--parse-only" in args:
		get_tree().quit(0)
		return
	RunTelemetryService.enabled = false
	RunHistoryService.enabled = false
	ZombieNaturalPool.set_test_override(1)
	# 让游戏内的 change_scene 不会把测试运行器当作当前场景销毁
	get_tree().current_scene = null
	# 等待 root 完成首帧子节点搭建，否则 add_child 会被拒绝
	await get_tree().process_frame
	await get_tree().process_frame
	_parse_cli_args(args)
	_run_start_ms = Time.get_ticks_msec()
	_backup_save()
	UnlockService.bypass_for_test = true
	if "--only-balance-p3" in args:
		await _run_suite("balance_p3", ["balance"], Callable(BalanceP3Test, "run").bind(self))
		_report()
		get_tree().quit(1 if _fail > 0 else 0)
		return
	print("========== PVZ Roguelike 自动化测试 (mode=%s, filter=%s) ==========" % ["fast" if _fast_mode else "full", str(_suite_filter)])
	await _run_suite("data", ["data"], Callable(self, "_suite_data"))
	await _run_suite("scene_smoke", ["smoke", "ui"], Callable(self, "_suite_scene_smoke"))
	await _run_suite("roguelike", ["roguelike"], Callable(self, "_suite_roguelike"))
	await _run_suite("matrix", ["roguelike", "combat"], Callable(self, "_suite_matrix"))
	await _run_suite("battle", ["combat"], Callable(self, "_suite_battle"))
	await _run_suite("flow", ["combat", "shop"], Callable(self, "_suite_flow"))
	await _run_suite("shop", ["shop"], Callable(self, "_suite_shop"))
	await _run_suite("edges", ["combat"], Callable(self, "_suite_edges"))
	await _run_suite("terrain", ["combat", "map"], Callable(self, "_suite_terrain"))
	await _run_suite("polish", ["ui", "combat"], Callable(self, "_suite_polish"))
	await _run_suite("spire_settlement", ["map", "ui"], Callable(self, "_suite_spire_and_settlement"))
	await _run_suite("audio_damage_visuals", ["ui", "combat"], Callable(self, "_suite_audio_and_damage_visuals"))
	await _run_suite("build_archetypes", ["roguelike"], Callable(self, "_suite_build_archetypes"))
	await _run_suite("new_features", ["combat"], Callable(self, "_suite_new_features"))
	await _run_suite("brain_traits", ["roguelike", "hero"], Callable(self, "_suite_brain_traits"))
	await _run_suite("community_expansion", ["data"], Callable(self, "_suite_community_expansion"))
	await _run_suite("balance_curve_batch1", ["balance"], Callable(self, "_suite_balance_curve_batch1"))
	await _run_suite("p0_visual_assets", ["ui", "data"], Callable(self, "_suite_p0_visual_assets"))
	await _run_suite("weather_ecology_phase1", ["combat"], Callable(self, "_suite_weather_ecology_phase1"))
	await _run_suite("eco_plants_phase2", ["combat"], Callable(self, "_suite_eco_plants_phase2"))
	await _run_suite("phase1_pvz_port", ["combat"], Callable(self, "_suite_phase1_pvz_port"))
	await _run_suite("weather_trinkets", ["combat", "roguelike"], Callable(self, "_suite_weather_trinkets"))
	await _run_suite("starter_supply_shop", ["ui", "shop", "hero"], Callable(self, "_suite_starter_supply_shop"))
	await _run_suite("phase_a_plants", ["combat"], Callable(self, "_suite_phase_a_plants"))
	await _run_suite("new_zombies", ["combat"], Callable(self, "_suite_new_zombies"))
	await _run_suite("bugfix_9items", ["combat"], Callable(self, "_suite_bugfix_9items"))
	await _run_suite("sts_shop_flow", ["shop", "ui"], Callable(self, "_suite_sts_shop_flow"))
	await _run_suite("sts_map_fog_topology", ["map", "ui"], Callable(self, "_suite_sts_map_fog_and_topology"))
	await _run_suite("six_ux_fixes", ["combat", "ui"], Callable(self, "_suite_six_ux_fixes"))
	await _run_suite("hero_select_wizard", ["ui", "hero"], Callable(self, "_suite_hero_select_wizard"))
	await _run_suite("battle_feedback_clean", ["ui", "feedback"], Callable(BattleFeedbackSuite, "run").bind(self))
	await _run_suite("map_ui_overhaul", ["ui", "map"], Callable(self, "_suite_map_ui_overhaul"))
	await _run_suite("four_feature_upgrades", ["combat", "ui", "roguelike"], Callable(self, "_suite_four_feature_upgrades"))
	await _run_suite("brain_traits_and_jalapeno", ["roguelike", "combat", "weather"], Callable(self, "_suite_brain_traits_and_jalapeno"))
	await _run_suite("sts_extended_map", ["map", "roguelike", "ui"], Callable(self, "_suite_sts_extended_map"))
	await _run_suite("five_bugfixes_verify", ["combat", "ui"], Callable(self, "_suite_five_bugfixes_verify"))
	await _run_suite("p0_baseline_fixes", ["roguelike"], Callable(self, "_suite_p0_baseline_fixes"))
	await _run_suite("p1_features", ["roguelike"], Callable(self, "_suite_p1_features"))
	await _run_suite("p2_features", ["roguelike"], Callable(self, "_suite_p2_features"))
	await _run_suite("p0_p1_p2_assets_shaders", ["data", "ui"], Callable(self, "_suite_p0_p1_p2_assets_and_shaders"))
	await _run_suite("dream_architecture_upgrades", ["combat"], Callable(self, "_suite_dream_architecture_upgrades"))
	await _run_suite("p4_suite", ["combat", "roguelike"], Callable(P4TestSuite, "run").bind(self))
	await _run_suite("balance_p0", ["balance"], Callable(BalanceP0Test, "run").bind(self))
	await _run_suite("balance_p1", ["balance"], Callable(BalanceP1Test, "run").bind(self))
	await _run_suite("balance_p2", ["balance"], Callable(BalanceP2Test, "run").bind(self))
	await _run_suite("balance_p3", ["balance"], Callable(BalanceP3Test, "run").bind(self))
	await _run_suite("balance_v2_p0", ["balance"], Callable(BalanceV2P0Test, "run").bind(self))
	await _run_suite("balance_v2_p1", ["balance"], Callable(BalanceV2P1Test, "run").bind(self))
	await _run_suite("balance_round_two", ["balance"], Callable(BalanceRoundTwoTest, "run").bind(self))
	await _run_suite("balance_round_three", ["balance"], Callable(BalanceRoundThreeTest, "run").bind(self))
	await _run_suite("balance_round_four_p0", ["balance"], Callable(BalanceRoundFourP0Test, "run").bind(self))
	await _run_suite("balance_round_four_p1", ["balance"], Callable(BalanceRoundFourP1Test, "run").bind(self))
	await _run_suite("balance_round_four_p2", ["balance"], Callable(BalanceRoundFourP2Test, "run").bind(self))
	await _run_suite("balance_round_five", ["balance"], Callable(BalanceRoundFiveTest, "run").bind(self))
	await _run_suite("balance_round_six_p0", ["balance"], Callable(BalanceRoundSixP0Test, "run").bind(self))
	await _run_suite("balance_round_six_p1", ["balance"], Callable(BalanceRoundSixP1Test, "run").bind(self))
	await _run_suite("balance_round_six_p2", ["balance"], Callable(BalanceRoundSixP2Test, "run").bind(self))
	await _run_suite("balance_round_six_p3", ["balance"], Callable(BalanceRoundSixP3Test, "run").bind(self))
	await _run_suite("balance_v2_p2", ["balance"], Callable(BalanceV2P2Test, "run").bind(self))
	await _run_suite("run_telemetry", ["data"], Callable(RunTelemetryTest, "run").bind(self))
	await _run_suite("run_history", ["data", "ui", "roguelike"], Callable(preload("res://tools/tests/run_history_suite.gd"), "run").bind(self))
	await _run_suite("phase1_w5", ["combat"], Callable(Phase1W5Suite, "run").bind(self))
	await _run_suite("phase2_pacing_events", ["roguelike", "map"], Callable(Phase2PacingEventsSuite, "run").bind(self))
	await _run_suite("phase2_synergy_inscription", ["roguelike"], Callable(Phase2SynergyInscriptionSuite, "run").bind(self))
	await _run_suite("phase2_travel_cap", ["roguelike"], Callable(Phase2TravelCapSuite, "run").bind(self))
	await _run_suite("phase2_difficulty_ascension", ["roguelike"], Callable(Phase2DifficultyAscensionSuite, "run").bind(self))
	await _run_suite("qa_ten_fixes", ["combat", "ui"], Callable(QaTenFixesSuite, "run").bind(self))
	await _run_suite("almanac_unlocks", ["data", "ui", "roguelike"], Callable(AlmanacUnlocksSuite, "run").bind(self))
	await _run_suite("almanac_overhaul", ["data", "ui", "mobile"], Callable(AlmanacOverhaulSuite, "run").bind(self))
	await _run_suite("ending_relics", ["data", "ui", "roguelike"], Callable(EndingRelicsSuite, "run").bind(self))
	await _run_suite("izombie_mvp", ["izombie", "combat", "ui"], Callable(IZombieMvpSuite, "run").bind(self))
	await _run_suite("android_mobile", ["mobile", "ui", "combat"], Callable(AndroidMobileSuite, "run").bind(self))
	await _run_suite("mobile_save", ["mobile", "save", "ui"], Callable(MobileSaveSuite, "run").bind(self))
	await _run_suite("izombie_cards", ["izombie", "data", "ui", "combat"], Callable(IZombieCardsSuite, "run").bind(self))
	await _run_suite("izombie_tower", ["izombie"], Callable(IZombieTowerSuite, "run").bind(self))
	await _run_suite("izombie_potions", ["izombie", "potion"], Callable(IZombiePotionsSuite, "run").bind(self))
	await _run_suite("izombie_routes", ["izombie"], Callable(IZombieRoutesSuite, "run").bind(self))
	await _run_suite("izombie_v2a", ["izombie"], Callable(IZombieV2ASuite, "run").bind(self))
	await _run_suite("izombie_v2b", ["izombie"], Callable(IZombieV2BSuite, "run").bind(self))
	await _run_suite("time_laststand", ["time_laststand"], Callable(TimeLastStandSuite, "run").bind(self))
	await _run_suite("android_mobile_p2", ["mobile", "ui", "combat"], Callable(AndroidMobileP2Suite, "run").bind(self))
	await _run_suite("bowling_nuts", ["data", "combat", "ui"], Callable(BowlingNutsSuite, "run").bind(self))
	await _run_suite("spawn_rank_plan", ["spawn_rank_plan"], Callable(preload("res://tools/tests/spawn_rank_plan_suite.gd"), "run").bind(self))
	await _run_suite("balance_p0_guards", ["balance", "shop", "spawn_rank_plan"], Callable(preload("res://tools/tests/balance_p0_guards_suite.gd"), "run").bind(self))
	await _run_suite("cheat_loadout", ["cheat_loadout"], Callable(preload("res://tools/tests/cheat_loadout_suite.gd"), "run").bind(self))
	await _run_suite("natural_pool", ["natural_pool"], Callable(preload("res://tools/tests/natural_pool_suite.gd"), "run").bind(self))
	await _run_suite("biome_env", ["biome_env"], Callable(preload("res://tools/tests/biome_env_suite.gd"), "run").bind(self))
	await _run_suite("tactical_items", ["combat", "roguelike", "data"], Callable(preload("res://tools/tests/tactical_items_suite.gd"), "run").bind(self))
	await _run_suite("vitality_items", ["combat", "roguelike", "data", "shop", "ui"], Callable(preload("res://tools/tests/vitality_items_suite.gd"), "run").bind(self))
	await _run_suite("vitality_rework", ["combat", "roguelike", "data", "shop", "ui", "hero"], Callable(preload("res://tools/tests/vitality_rework_suite.gd"), "run").bind(self))
	await _run_suite("vitality_balance_p2", ["balance", "roguelike", "shop", "ui", "hero"], Callable(preload("res://tools/tests/vitality_balance_p2_suite.gd"), "run").bind(self))
	await _run_suite("env_adapt_items", ["combat", "roguelike", "data", "ui"], Callable(preload("res://tools/tests/env_adapt_items_suite.gd"), "run").bind(self))
	await _run_suite("zen_garden_items", ["combat", "roguelike", "data", "ui"], Callable(preload("res://tools/tests/zen_garden_items_suite.gd"), "run").bind(self))
	await _run_suite("map_fallback_inherit", ["combat", "roguelike", "ui"], Callable(preload("res://tools/tests/map_fallback_inherit_suite.gd"), "run").bind(self))
	await _run_suite("element_status", ["combat"], Callable(preload("res://tools/tests/element_status_suite.gd"), "run").bind(self))
	await _run_suite("phase1_utility_decouple", ["combat", "roguelike", "data", "ui"], Callable(preload("res://tools/tests/phase1_utility_decouple_suite.gd"), "run").bind(self))
	await _run_suite("disco_elite_diff", ["combat", "roguelike", "data", "ui"], Callable(preload("res://tools/tests/disco_elite_diff_suite.gd"), "run").bind(self))
	await _run_suite("boss_cinematic_fx", ["combat", "ui", "audio"], Callable(preload("res://tools/tests/boss_cinematic_fx_suite.gd"), "run").bind(self))
	await _run_suite("longneck_runtime", ["longneck_runtime"], Callable(preload("res://tools/tests/longneck_runtime_suite.gd"), "run").bind(self))
	await _run_suite("banner_runtime", ["banner_runtime"], Callable(preload("res://tools/tests/banner_runtime_suite.gd"), "run").bind(self))
	await _run_suite("acolyte_runtime", ["acolyte_runtime"], Callable(preload("res://tools/tests/acolyte_runtime_suite.gd"), "run").bind(self))
	await _run_suite("lord_runtime", ["lord_runtime"], Callable(preload("res://tools/tests/lord_runtime_suite.gd"), "run").bind(self))
	await _run_suite("early_boss_v2",["early_boss"],Callable(load("res://tools/tests/early_boss_v2_suite.gd"),"run").bind(self))
	await _run_suite("red_eye_tyrant_runtime", ["red_eye_tyrant_runtime"], Callable(preload("res://tools/tests/red_eye_tyrant_runtime_suite.gd"), "run").bind(self))
	await _run_suite("zomboss_runtime", ["zomboss_runtime"], Callable(preload("res://tools/tests/zomboss_runtime_suite.gd"), "run").bind(self))
	await _run_suite("boss_behavior_p0", ["boss_behavior", "combat", "roguelike"], Callable(preload("res://tools/tests/boss_behavior_p0_suite.gd"), "run").bind(self))
	await _run_suite("boss_behavior_p1", ["boss_behavior", "combat"], Callable(preload("res://tools/tests/boss_behavior_p1_suite.gd"), "run").bind(self))
	await _run_suite("boss_control_flow", ["boss_behavior", "combat", "control"], Callable(preload("res://tools/tests/boss_control_flow_suite.gd"), "run").bind(self))
	await _run_suite("cc_resistance", ["combat", "control", "boss_behavior", "ui"], Callable(preload("res://tools/tests/cc_resistance_suite.gd"), "run").bind(self))
	await _run_suite("boss_patrol_deep", ["boss_behavior", "combat"], Callable(preload("res://tools/tests/boss_patrol_deep_suite.gd"), "run").bind(self))
	await _run_suite("boss_hp_bar_replace", ["boss_hp_bar_replace", "ui", "combat"], Callable(preload("res://tools/tests/boss_hp_bar_replace_suite.gd"), "run").bind(self))
	await _run_suite("stacked_plant_hp", ["stacked_plant_hp", "ui", "combat", "mobile"], Callable(preload("res://tools/tests/stacked_plant_hp_suite.gd"), "run").bind(self))
	await _run_suite("game_over_redesign", ["game_over", "game_over_redesign", "ui", "mobile"], Callable(preload("res://tools/tests/game_over_redesign_suite.gd"), "run").bind(self))
	await _run_suite("battle_zombie_intel", ["battle_zombie_intel", "ui", "map", "roguelike"], Callable(preload("res://tools/tests/battle_zombie_intel_suite.gd"), "run").bind(self))
	await _run_suite("marshal_runtime", ["marshal_runtime"], Callable(preload("res://tools/tests/marshal_runtime_suite.gd"), "run").bind(self))
	await _run_suite("marshal_barricade_projectile", ["marshal_runtime", "marshal_barricade_projectile"], Callable(preload("res://tools/tests/marshal_barricade_projectile_suite.gd"), "run").bind(self))
	await _run_suite("queen_runtime", ["queen_runtime"], Callable(preload("res://tools/tests/queen_runtime_suite.gd"), "run").bind(self))
	await _run_suite("duck_tube", ["duck_tube"], Callable(preload("res://tools/tests/duck_tube_suite.gd"), "run").bind(self))
	await _run_suite("canal_death", ["canal_death"], Callable(preload("res://tools/tests/canal_death_suite.gd"), "run").bind(self))
	await _run_suite("garden_death", ["garden_death"], Callable(preload("res://tools/tests/garden_death_suite.gd"), "run").bind(self))
	await _run_suite("shop_ui_layout", ["shop_ui_layout"], Callable(preload("res://tools/tests/shop_ui_layout_suite.gd"), "run").bind(self))
	await _run_suite("canal_runtime", ["canal_runtime"], Callable(preload("res://tools/tests/canal_runtime_suite.gd"), "run").bind(self))
	await _run_suite("canal_lifeguard", ["canal_lifeguard"], Callable(preload("res://tools/tests/canal_lifeguard_suite.gd"), "run").bind(self))
	await _run_suite("canal_harpooner", ["canal_harpooner"], Callable(preload("res://tools/tests/canal_harpooner_suite.gd"), "run").bind(self))
	await _run_suite("zombotany", ["zombotany"], Callable(preload("res://tools/tests/zombotany_suite.gd"), "run").bind(self))
	await _run_suite("rework", ["data", "combat", "roguelike", "ui"], Callable(MechanicsReworkSuite, "run").bind(self))
	await _run_suite("chaos_shovel", ["combat", "roguelike", "ui"], Callable(preload("res://tools/tests/chaos_shovel_suite.gd"), "run").bind(self))
	await _run_suite("doom_shroom_crater", ["data", "combat"], Callable(preload("res://tools/tests/doom_shroom_crater_suite.gd"), "run").bind(self))
	await _run_suite("pvz12_plants", ["data", "combat"], Callable(preload("res://tools/tests/pvz12_plants_suite.gd"), "run").bind(self))
	await _run_suite("ui_copy_lock", ["ui"], Callable(UiCopyLockSuite, "run").bind(self))
	await _run_suite("power_curse_items", ["data", "combat", "roguelike", "ui"], Callable(PowerCurseItemsSuite, "run").bind(self))
	await _run_suite("tactician_rework", ["combat", "roguelike", "ui"], Callable(TacticianReworkSuite, "run").bind(self))
	await _run_suite("brain_buff_round1", ["combat", "roguelike", "balance", "ui"], Callable(preload("res://tools/tests/brain_buff_round1_suite.gd"), "run").bind(self))
	await _run_suite("visual_hud_potion_polish", ["ui", "mobile", "combat"], Callable(preload("res://tools/tests/visual_hud_potion_polish_suite.gd"), "run").bind(self))
	await _run_suite("heavy_ordnance", ["data", "combat", "roguelike"], Callable(preload("res://tools/tests/heavy_ordnance_suite.gd"), "run").bind(self))
	await _run_suite("sts_overhaul_b1_b2", ["data", "combat", "roguelike", "shop"], Callable(preload("res://tools/tests/sts_overhaul_b1_b2_suite.gd"), "run").bind(self))
	await _run_suite("sts_overhaul_b3", ["data", "combat", "roguelike", "balance", "ui"], Callable(preload("res://tools/tests/sts_overhaul_b3_suite.gd"), "run").bind(self))
	await _run_suite("sts_overhaul_b4", ["data", "combat", "roguelike", "balance"], Callable(preload("res://tools/tests/sts_overhaul_b4_suite.gd"), "run").bind(self))
	await _run_suite("legacy_run_compat", ["data", "roguelike", "ui"], Callable(preload("res://tools/tests/legacy_run_compat_suite.gd"), "run").bind(self))
	await _run_suite("water_terrain", ["data", "combat", "map", "ui"], Callable(preload("res://tools/tests/water_terrain_suite.gd"), "run").bind(self))
	await _run_suite("waterpark_conveyor", ["combat", "map"], Callable(preload("res://tools/tests/waterpark_conveyor_suite.gd"), "run").bind(self))
	await _run_suite("flood_weather", ["combat", "map", "ui"], Callable(preload("res://tools/tests/flood_weather_suite.gd"), "run").bind(self))
	await _run_suite("frozen_lake", ["combat", "map", "ui"], Callable(preload("res://tools/tests/frozen_lake_suite.gd"), "run").bind(self))
	await _run_suite("map_interaction", ["map", "mobile", "ui"], Callable(preload("res://tools/tests/map_interaction_suite.gd"), "run").bind(self))
	await _run_suite("dlc_items_batch", ["data"], Callable(self, "_suite_dlc_items_batch"))
	await _run_suite("plants", ["combat"], Callable(self, "_suite_plants"))
	await _run_suite("save", ["data", "roguelike"], Callable(self, "_suite_save"))
	await _run_suite("ui_smoke", ["ui"], Callable(self, "_suite_ui_smoke"))
	await _run_suite("campaign", ["slow", "combat", "shop"], Callable(self, "_suite_campaign"))
	await _run_suite("stress", ["slow", "combat"], Callable(self, "_suite_stress"))
	await _run_suite("soak", ["slow", "combat"], Callable(self, "_suite_soak"))
	_report()
	get_tree().quit(1 if _fail > 0 else 0)


func _parse_cli_args(args: PackedStringArray) -> void:
	for a in args:
		if a == "--fast":
			_fast_mode = true
		elif a.begins_with("--suite="):
			for part in a.substr(8).split(",", false):
				var k := part.strip_edges().to_lower()
				if k != "":
					_suite_filter.append(k)


func _should_run_suite(sname: String, tags: Array[String]) -> bool:
	if not _suite_filter.is_empty():
		var sl := sname.to_lower()
		for f in _suite_filter:
			if f in sl or (f in tags):
				return true
		return false
	if _fast_mode and ("slow" in tags):
		return false
	return true


func _run_suite(sname: String, tags: Array[String], fn: Callable) -> void:
	if not _should_run_suite(sname, tags):
		return
	var t0 := Time.get_ticks_msec()
	await fn.call()
	_suite_timings.append({"name": sname, "ms": Time.get_ticks_msec() - t0})


# =============================================================================
# 工具
# =============================================================================

func _ok(cond: bool, name: String, extra: String = "") -> void:
	if cond:
		_pass += 1
		print("[PASS] " + name)
	else:
		_fail += 1
		var msg: String = name
		if extra != "":
			msg += "  (« " + extra + " »)"
		_failures.append(msg)
		print("[FAIL] " + msg)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _wait_until(cond: Callable, max_sec: float, step_sec: float = 0.05) -> bool:
	var elapsed := 0.0
	while elapsed < max_sec:
		if bool(cond.call()):
			return true
		await _wait(step_sec)
		elapsed += step_sec
	return bool(cond.call())


func _deck_index(plant_id: String) -> int:
	for i in range(RunData.deck.size()):
		if str(RunData.deck[i].get("plant_id", "")) == plant_id:
			return i
	return -1


func _spawn_game() -> Node:
	var ps: PackedScene = load("res://scenes/game.tscn")
	if ps == null:
		return null
	var g: Node = ps.instantiate()
	# root 可能仍在搭建子节点，延迟挂载再等两帧确保 _ready 已执行
	get_tree().root.add_child.call_deferred(g)
	await get_tree().process_frame
	await get_tree().process_frame
	return g


func _free_game(g) -> void:
	if g != null and is_instance_valid(g):
		g.queue_free()
	await get_tree().process_frame


func _clear_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z):
			z.queue_free()
	await get_tree().process_frame


## 测试会触发 SaveService 写入局外存档，运行前后做备份/还原
func _backup_save() -> void:
	_save_existed = FileAccess.file_exists(SaveService.SAVE_PATH)
	if _save_existed:
		_save_backup = FileAccess.get_file_as_bytes(SaveService.SAVE_PATH)
	_extra_backups.clear()
	for p in EXTRA_SAVE_PATHS:
		if FileAccess.file_exists(p):
			_extra_backups[p] = FileAccess.get_file_as_bytes(p)


func _restore_save() -> void:
	if _save_existed:
		var f := FileAccess.open(SaveService.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_save_backup)
			f.close()
	elif FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))
	for p in EXTRA_SAVE_PATHS:
		if _extra_backups.has(p):
			var ef := FileAccess.open(p, FileAccess.WRITE)
			if ef != null:
				ef.store_buffer(_extra_backups[p] as PackedByteArray)
				ef.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# =============================================================================
# A. 数据层
# =============================================================================

func _suite_data() -> void:
	print("\n---------- A. 数据层 ----------")
	var plant_ids: Array = DataRegistry.get_all_plant_ids()
	var zombie_ids: Array = DataRegistry.get_all_zombie_ids()
	print("  植物 %d / 僵尸 %d / 流派 %d / 饰品 %d / 主题 %d" % [
		plant_ids.size(), zombie_ids.size(),
		DataRegistry.get_all_heroes().size(),
		DataRegistry.get_all_items().size(),
		DataRegistry.get_all_themes().size(),
	])

	_ok(plant_ids.size() >= 5, "植物配置至少 5 种", "实际 %d" % plant_ids.size())
	_ok(zombie_ids.size() >= 4, "僵尸配置至少 4 种", "实际 %d" % zombie_ids.size())

	for pid in plant_ids:
		var pd = DataRegistry.get_plant(str(pid))
		_ok(pd != null, "植物 %s 解析为 PlantData" % pid)
		if pd == null:
			continue
		_ok(pd.sun_cost >= 0 and pd.sun_cost <= 999, "植物 %s 阳光消耗合法" % pid, "sun_cost=%d" % pd.sun_cost)
		_ok(pd.max_health > 0.0, "植物 %s 生命值 > 0" % pid, "hp=%.0f" % pd.max_health)
		_ok(pd.cooldown_time > 0.0, "植物 %s 种植冷却 > 0" % pid, "cd=%.1f" % pd.cooldown_time)
		_ok(ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid), "植物 %s 场景存在" % pid)
		if pd.attack_damage > 0.0 and pd.plant_type == "attacker" and pd.plant_id != "gloom_shroom":
			_ok(pd.projectile_scene != "" and ResourceLoader.exists(pd.projectile_scene),
				"植物 %s 子弹场景存在" % pid, str(pd.projectile_scene))
		if pd.plant_type == "trap":
			_ok(pd.attack_range > 0.0, "陷阱 %s 配置了触发范围" % pid, "range=%.0f" % pd.attack_range)

	for zid in zombie_ids:
		var zd = DataRegistry.get_zombie(str(zid))
		_ok(zd != null, "僵尸 %s 解析为 ZombieData" % zid)
		if zd == null:
			continue
		_ok(zd.max_health > 0.0, "僵尸 %s 生命值 > 0" % zid, "hp=%.0f" % zd.max_health)
		_ok(zd.speed > 0.0, "僵尸 %s 移动速度 > 0" % zid, "spd=%.0f" % zd.speed)
		_ok(zd.threat_cost > 0, "僵尸 %s 威胁值 > 0" % zid, "threat=%d" % zd.threat_cost)
		_ok(ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid), "僵尸 %s 场景存在" % zid)

	for th in DataRegistry.get_all_themes():
		_ok(th.battle_map_id != "", "主题 %s 绑定了战斗地图" % th.theme_id)
		_ok(DataRegistry.get_battle_map(th.battle_map_id) != null,
			"主题 %s 的地图 %s 可加载" % [th.theme_id, th.battle_map_id])
		_ok(DataRegistry.get_zombie(th.boss_zombie_id) != null,
			"主题 %s 的 BOSS %s 存在" % [th.theme_id, th.boss_zombie_id])

	for hr in DataRegistry.get_all_heroes():
		_ok(not hr.initial_cards.is_empty(), "流派 %s 有初始卡组" % hr.hero_id)
		for card in hr.initial_cards:
			var cid := str(card.get("plant_id", ""))
			_ok(DataRegistry.get_plant(cid) != null, "流派 %s 的初始卡 %s 存在" % [hr.hero_id, cid])

	for it in DataRegistry.get_all_items():
		_ok(it.price > 0, "饰品 %s 价格 > 0" % it.item_id, "price=%d" % it.price)

	# 静态约束（与原 tools/check.sh 对齐）
	var oversized: Array[String] = []
	_scan_gd("res://scripts", oversized)
	_ok(oversized.is_empty(), "scripts 下 .gd 均 ≤300 行", ", ".join(oversized))

	var eb_text := FileAccess.get_file_as_string("res://scripts/core/event_bus.gd")
	var signal_count := 0
	for line in eb_text.split("\n"):
		if line.begins_with("signal "):
			signal_count += 1
	_ok(signal_count > 0 and signal_count <= 15, "EventBus 信号数 ≤15", "实际 %d" % signal_count)


func _scan_gd(dir_path: String, out_list: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		var full := dir_path.path_join(f)
		if dir.current_is_dir():
			_scan_gd(full, out_list)
		elif f.ends_with(".gd"):
			var lines := FileAccess.get_file_as_string(full).split("\n").size()
			if lines > 300:
				out_list.append("%s(%d行)" % [full, lines])
		f = dir.get_next()
	dir.list_dir_end()


# =============================================================================
# B. 肉鸽层
# =============================================================================

func _suite_roguelike() -> void:
	print("\n---------- B. 肉鸽层 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	_ok(RunData.deck.size() == 2, "园丁初始卡组 2 张", "实际 %d" % RunData.deck.size())
	_ok(str(RunData.deck[0].get("plant_id", "")) == "peashooter", "初始第 1 张是豌豆射手")
	_ok(str(RunData.deck[1].get("plant_id", "")) == "sunflower", "初始第 2 张是向日葵")
	_ok(StatPipeline.STAT_KEYS.size() == 6, "六维属性键数量 = 6")

	var totals: Dictionary = StatPipeline.get_total_stats()
	var keys_ok := true
	for k in StatPipeline.STAT_KEYS:
		if not totals.has(k):
			keys_ok = false
	_ok(keys_ok, "总属性包含全部 6 个键")

	# 唯一卡槽 + PvZ2 阶数经验升级
	var size_before: int = RunData.deck.size()
	var res: String = RunData.add_plant_card("peashooter", 1, true)
	_ok(res == "upgraded", "1阶重复卡直接升至2阶返回 upgraded", res)
	_ok(RunData.deck.size() == size_before, "重复获取卡槽数量不变", "实际 %d" % RunData.deck.size())
	_ok(int(RunData.deck[0].get("star", 1)) == 2 and int(RunData.deck[0].get("exp", 0)) == 0, "豌豆射手升为 2阶 (EXP 0/3)")
	var dmg_2_0: float = StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "attack_damage", 2, 0, 0)
	var res_exp: String = RunData.add_plant_card("peashooter", 1, true)
	_ok(res_exp == "exp_added", "2阶加1张1阶卡返回 exp_added", res_exp)
	_ok(int(RunData.deck[0].get("star", 1)) == 2 and int(RunData.deck[0].get("exp", 0)) == 1, "2阶经验累计 1/3")
	var dmg_2_1: float = StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "attack_damage", 2, 0, 1)
	_ok(dmg_2_1 > dmg_2_0, "半阶经验即提供即时数值提升", "%.1f vs %.1f" % [dmg_2_1, dmg_2_0])
	_ok(RunData.add_plant_card("peashooter", 2, true) == "upgraded", "2阶满3EXP升为3阶")
	_ok(RunData.add_plant_card("peashooter", 2, true) == "exp_added" and int(RunData.deck[0].get("exp", 0)) == 2, "3阶吃2阶卡加2EXP")
	_ok(RunData.add_plant_card("peashooter", 2, true) == "upgraded" and int(RunData.deck[0].get("star", 1)) == 4, "3阶满4EXP升为4阶")
	var cells_before_ov: int = RunData.brain_cells
	_ok(RunData.add_plant_card("peashooter", 1, true) == "max_overflow", "4阶满阶溢出返回 max_overflow")
	_ok(RunData.brain_cells >= cells_before_ov + PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS or RunData.pending_level_ups > 0, "满阶溢出转化脑细胞")

	# 植物库支持 > 6 种收集，出战卡槽基础 6 格、可通过饰品/事件扩至 12 格
	RunData.start_brotato_run("gardener", "day_frontyard")
	for pid_fill in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater"]:
		RunData.add_plant_card(pid_fill, 1, true)
	_ok(RunData.deck.size() == 9, "植物库支持自由收集超过 6 种植物", "实际 %d" % RunData.deck.size())
	_ok(RunData.card_slots == 6 and RunData.get_battle_deck().size() == 6, "初始出战卡槽为 6 格", "slots=%d bdeck=%d" % [RunData.card_slots, RunData.get_battle_deck().size()])
	RunData.acquire_item(DataRegistry.get_item("seed_pouch"))
	RunData.acquire_item(DataRegistry.get_item("dave_toolbox"))
	_ok(RunData.card_slots == 9, "饰品扩展出战卡槽 6->9", "实际 %d" % RunData.card_slots)
	var ws_ev := MapEventService.get_event("seed_slot_workshop")
	RunData.gold = 100
	var ws_l0: int = RunData.run_lives
	MapEventService.apply_choice(RunData, ws_ev, 0)
	MapEventService.apply_choice(RunData, ws_ev, 1)
	_ok(RunData.card_slots == 11 and RunData.gold == 70 and RunData.run_lives == ws_l0 - 1, "卡槽工坊：50G 换 +1 槽、-1♥ 换 +1 槽并 +20G", "slots=%d gold=%d lives=%d" % [RunData.card_slots, RunData.gold, RunData.run_lives])
	RunData.add_card_slots(5)
	_ok(RunData.card_slots == 12, "卡槽严格封顶 12 格")
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater"])
	_ok(RunData.get_battle_deck().size() == 9, "选卡阵容写入 get_battle_deck 生效")

	# 脑细胞经验 / 升级
	RunData.start_brotato_run("gardener", "day_frontyard")
	var lv0: int = RunData.player_level
	RunData.add_brain_cells(300)
	_ok(RunData.player_level > lv0, "脑细胞经验可升级", "Lv %d -> %d" % [lv0, RunData.player_level])
	_ok(RunData.pending_level_ups >= 1, "升级累计待选强化次数", "pending=%d" % RunData.pending_level_ups)
	_ok(RunData.brain_cells >= 0, "脑细胞不会为负", "cells=%d" % RunData.brain_cells)

	# 难度表单调
	var prev_hp := -1.0
	var mono := true
	for cfg in RunData.DIFFICULTY_TABLE:
		var hp := float(cfg.get("hp_mult", 0.0))
		if hp < prev_hp:
			mono = false
		prev_hp = hp
	_ok(mono, "难度表 HP 倍率单调递增")

	# 路线图
	var layers: Array = MapNode.generate_map(5, 0)
	_ok(layers.size() == MapGenerator.TOTAL_STEPS + 1, "路线图 = 起点 + %d 层 + BOSS" % (MapGenerator.TOTAL_STEPS - 1), "实际 %d 层" % layers.size())
	if layers.size() >= 2:
		var first = layers[0][0]
		_ok(first.node_type == MapNode.NodeType.START, "首层节点是起点")
		var last_layer: Array = layers[layers.size() - 1]
		_ok(last_layer.size() == 1 and last_layer[0].node_type == MapNode.NodeType.BOSS, "末层是唯一 BOSS")
		var connected_ok := true
		for i in range(layers.size() - 1):
			for node in layers[i]:
				if node.connected_nodes.is_empty():
					connected_ok = false
		_ok(connected_ok, "非末层节点都有后继连接")

	RunData.start_brotato_run("gardener", "day_frontyard")
	var mlayers: Array = RunData.ensure_map_initialized()
	_ok(mlayers.size() >= 2, "RunData 路线图可初始化", "层数 %d" % mlayers.size())
	var cur_node = RunData.get_current_map_node()
	_ok(cur_node != null, "当前路线节点存在")
	if cur_node != null:
		_ok(cur_node.node_type == MapNode.NodeType.START, "当前节点为起点")

	# 波次词条
	var mod_ids := {}
	for i in range(60):
		var mod: Dictionary = ShopService.roll_wave_mod(i % 10 + 1, "day_frontyard")
		var mid := str(mod.get("id", ""))
		if mid == "":
			_ok(false, "波次词条缺少 id", "第 %d 次" % i)
			break
		mod_ids[mid] = true
	_ok(mod_ids.size() >= 3, "波次词条有多种", "出现 %d 种" % mod_ids.size())

	# 商店商品（含金币定价）与 4 阶满阶不刷出
	var offers: Array = ShopService.roll_shop_offers(3, "day_frontyard", 4)
	_ok(offers.size() == 4, "商店生成 4 个商品", "实际 %d" % offers.size())
	var offer_ok := true
	for o in offers:
		if str(o.get("kind", "")) == "" or str(o.get("name", "")) == "" or int(o.get("price", 0)) <= 0:
			offer_ok = false
	_ok(offer_ok, "商店商品字段完整且金币定价 > 0")
	RunData.start_brotato_run("gardener", "day_frontyard")
	for _i in range(4):
		RunData.add_plant_card("peashooter", 4, true)
	var no_max_pea := true
	for _t in range(15):
		for o in ShopService.roll_shop_offers(5, "day_frontyard", 4):
			if str(o.get("kind", "")) == "plant" and str(o.get("plant_id", "")) == "peashooter":
				no_max_pea = false
	_ok(no_max_pea, "4阶满阶植物不再刷入商店货架")

	# 货币与战后表现结算（S/A/B评级 + 利息 + 余阳）
	var y_zd := DataRegistry.get_zombie("yeti_treasure")
	_ok(y_zd != null and not ("common" in y_zd.theme_tags), "宝藏雪人配置存在且不混入 common 常规池")
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	var tycoon_g := RunData.gold
	RunData.start_brotato_run("gardener", "day_frontyard")
	_ok(tycoon_g == RunData.gold + 20, "阳光大亨初始金币比园丁多 20G", "%d vs %d" % [tycoon_g, RunData.gold])
	var no_int_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 0, 350, 120, "normal", 30)
	_ok(int(no_int_set["interest_gold"]) == 0, "默认全局利息已移除（无存钱罐时 0G 利息）")
	RunData.add_item("filler_piggy_bank")
	var s_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 0, 350, 120, "normal", 30)
	var a_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 1, 350, 120, "normal", 0)
	var b_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 4, 5, 0, 350, 120, "normal", 0)
	_ok(str(s_set["grade"]) == "S" and str(a_set["grade"]) == "A" and str(b_set["grade"]) == "B", "战后防线评级 S/A/B 判定正确")
	_ok(int(s_set["perf_gold"]) > int(a_set["perf_gold"]) and int(a_set["perf_gold"]) > int(b_set["perf_gold"]), "战后金币随评级递减")
	_ok(int(s_set["interest_gold"]) == 10 and int(s_set["sun_gold"]) == 9, "持存钱罐时利息与余阳折算精确")
	var cap_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 0, 999, 999, "normal", 0)
	_ok(int(cap_set["interest_gold"]) == 15 and int(cap_set["sun_gold"]) == 15, "存钱罐利息(15G)与余阳折算(15G)封顶保护")

	# 阶数降费、减冷却与下限
	var pd1 = DataRegistry.get_plant("peashooter")
	var d1: float = StatPipeline.get_plant_stat(pd1, "attack_damage", 1)
	var d4: float = StatPipeline.get_plant_stat(pd1, "attack_damage", 4)
	_ok(d4 > d1, "4阶伤害高于 1阶", "%.1f vs %.1f" % [d4, d1])
	var c1: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 1)
	var c2: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 2)
	var c4: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 4)
	_ok(c2 == 75.0 and c4 == 50.0, "豌豆 2阶/4阶阳光正确折减至 75 / 50", "%.0f / %.0f" % [c2, c4])
	var rep_pd = DataRegistry.get_plant("repeater")
	_ok(StatPipeline.get_plant_stat(rep_pd, "sun_cost", 4) == 150.0, "双发 4阶阳光 -50 至 150")
	var sf_pd = DataRegistry.get_plant("sunflower")
	_ok(StatPipeline.get_plant_stat(sf_pd, "sun_cost", 4) == 25.0, "向日葵 4阶阳光降至 25 下限")
	var cost1: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 1)
	_ok(cost1 >= 25.0, "阳光消耗受 25 下限保护", "%.1f" % cost1)

	# 唯一卡去重羁绊 + 饰品共计数 + 模仿者动态羁绊
	var dup_deck: Array = [{"plant_id": "peashooter", "star": 1}, {"plant_id": "peashooter", "star": 1}]
	var syn_dup: Dictionary = StatPipeline.get_tag_synergy_bonuses(dup_deck)
	_ok(float(syn_dup.get("bonuses", {}).get("attack_speed_pct", 0.0)) == 0.0, "同名去重后不再靠重复卡凑羁绊")
	var items_syn: Array = ["sun_prism"]
	var syn_prod: Dictionary = StatPipeline.get_tag_synergy_bonuses([{"plant_id": "sunflower", "star": 1}], items_syn)
	_ok(float(syn_prod.get("bonuses", {}).get("sun_efficiency", 0.0)) >= 0.18, "1向日葵+聚光棱镜触发产阳(2)羁绊")
	var syn_im: Dictionary = StatPipeline.get_tag_synergy_bonuses([{"plant_id": "peashooter", "star": 1}, {"plant_id": "imitater", "star": 1, "mimic_id": "peashooter"}])
	_ok(float(syn_im.get("bonuses", {}).get("attack_speed_pct", 0.0)) >= 0.12, "模仿者动态继承目标标签触发羁绊")
	var all_items_tagged := true
	for it_check in DataRegistry.get_all_items():
		if not it_check.is_curse and not ItemPoolPolicy.is_filler(it_check.item_id) and it_check.synergy_tags.is_empty():
			all_items_tagged = false
	_ok(all_items_tagged, "全部 %d 件饰品(非诅咒)已配置 synergy_tags" % DataRegistry.get_all_items().size())


# =============================================================================
# H. 流派 × 主题矩阵（纯数据）
# =============================================================================

func _suite_matrix() -> void:
	print("\n---------- H. 流派 × 主题矩阵 ----------")
	var heroes: Array = DataRegistry.get_all_heroes()
	_ok(heroes.size() >= 4, "流派数量 >= 4", "实际 %d" % heroes.size())

	for hr in heroes:
		RunData.start_brotato_run(hr.hero_id, "day_frontyard")
		var uniq_ids := {}
		for s in RunData.deck:
			uniq_ids[str(s.get("plant_id", ""))] = true
		_ok(uniq_ids.size() == RunData.deck.size(), "流派 %s 初始卡槽无重复植物" % hr.hero_id)
		_ok(RunData.deck.size() == hr.initial_cards.size(),
			"流派 %s 初始卡组张数正确" % hr.hero_id,
			"%d vs %d" % [RunData.deck.size(), hr.initial_cards.size()])
		_ok(RunData.starting_sun_bonus == hr.starting_sun_bonus,
			"流派 %s 开局阳光加成生效" % hr.hero_id,
			"%d vs %d" % [RunData.starting_sun_bonus, hr.starting_sun_bonus])
		_ok(absf(RunData.xp_mult - hr.xp_mult) < 0.001, "流派 %s 经验倍率生效" % hr.hero_id,
			"%.2f vs %.2f" % [RunData.xp_mult, hr.xp_mult])
		var stat_ok := true
		for k in hr.stat_bonuses:
			if absf(float(RunData.stats.get(k, 0.0)) - float(hr.stat_bonuses[k])) > 0.001:
				stat_ok = false
		_ok(stat_ok, "流派 %s 六维初始修正生效" % hr.hero_id)

	var themes: Array = DataRegistry.get_all_themes()
	_ok(themes.size() >= 3, "主题数量 >= 3", "实际 %d" % themes.size())
	for th in themes:
		RunData.start_brotato_run("gardener", th.theme_id)
		_ok(RunData.selected_theme_id == th.theme_id, "主题 %s 可开局" % th.theme_id)
		var mp = DataRegistry.get_battle_map(th.battle_map_id)
		_ok(mp != null, "主题 %s 地图可加载" % th.theme_id, th.battle_map_id)
		if mp != null:
			_ok(mp.rows == GridManager.ROWS and mp.cols == GridManager.COLS,
				"主题 %s 地图尺寸 = 5×9" % th.theme_id, "%dx%d" % [mp.rows, mp.cols])
			_ok(mp.terrain_grid.size() == mp.rows * mp.cols,
				"主题 %s 地形数组长度 = 行×列" % th.theme_id,
				"%d vs %d" % [mp.terrain_grid.size(), mp.rows * mp.cols])

	# 地形规则
	var pea := DataRegistry.get_plant("peashooter")
	_ok(not TerrainRule.can_place_plant(TerrainRule.TerrainType.GRAVE, pea), "墓碑格禁止种植")
	_ok(not TerrainRule.can_place_plant(TerrainRule.TerrainType.WATER, pea), "水面拒绝非水生植物")
	_ok(float(TerrainRule.get_zombie_speed_mult(TerrainRule.TerrainType.ICE)) > 1.0, "冰面使僵尸加速")
	_ok(absf(TerrainRule.get_plant_damage_mult(TerrainRule.TerrainType.POWER_TILE) - 1.25) < 0.001,
		"能量砖提供 +25% 伤害")
	_ok(absf(TerrainRule.get_plant_speed_mult(TerrainRule.TerrainType.ICE) - 0.90) < 0.001,
		"冰面使植物攻速 -10%")

	# 生成器按主题取 BOSS / 精英 / 黄金僵尸
	var sp := ZombieSpawner.new()
	add_child(sp)
	await get_tree().process_frame
	for th in themes:
		RunData.start_brotato_run("gardener", th.theme_id)
		RunData.current_wave = RunData.max_waves
		sp.start_brotato_wave(RunData.max_waves, th, {"id": "boss", "count_mult": 1.7})
		var boss_id := ""
		for entry in sp.spawn_queue:
			if bool(entry.get("boss", false)):
				boss_id = str(entry.get("id", ""))
		_ok(boss_id == th.boss_zombie_id, "主题 %s 最终波追加正确 BOSS" % th.theme_id,
			"%s vs %s" % [boss_id, th.boss_zombie_id])
		_ok(sp.spawn_queue.size() > 0, "主题 %s 出怪队列非空" % th.theme_id,
			"%d 只" % sp.spawn_queue.size())
		sp.is_spawning = false
		sp.spawn_queue.clear()

		RunData.current_wave = 5
		sp.start_brotato_wave(5, th, {"id": "elite", "count_mult": 1.45})
		var elite_found := false
		for entry in sp.spawn_queue:
			var eid := str(entry.get("id", ""))
			if eid in ["bucket", "frost_bucket", "newspaper"]:
				elite_found = true
		_ok(elite_found, "主题 %s 第 5 波包含精英僵尸" % th.theme_id)
		sp.is_spawning = false
		sp.spawn_queue.clear()

		var t_node := MapNode.new()
		t_node.node_type = MapNode.NodeType.BATTLE
		t_node.col = 2
		t_node.wave_mod = {"id": "treasure"}
		var t_rng := RandomNumberGenerator.new()
		t_rng.seed = 42
		MapEncounterBuilder.populate_node_blueprint(t_node, th, t_rng, "normal")
		t_node.wave_mod = {"id": "treasure"}
		if t_node.spawn_entries.all(func(e: Dictionary) -> bool: return not bool(e.get("golden", false))):
			t_node.spawn_entries.append({"id": "flag", "golden": true})
		sp.start_node_wave(2, th, {"id": "treasure"}, t_node.spawn_entries)
		var golden := 0
		for entry in sp.spawn_queue:
			if bool(entry.get("golden", false)):
				golden += 1
		_ok(golden >= 1, "主题 %s 黄金词条包含金色僵尸" % th.theme_id, "实际 %d" % golden)
		sp.is_spawning = false
		sp.spawn_queue.clear()

	sp.queue_free()
	await get_tree().process_frame


# =============================================================================
# C. 战斗层
# =============================================================================

func _suite_battle() -> void:
	print("\n---------- C. 战斗层 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("wallnut", 1, false)
	RunData.add_plant_card("cherry_bomb", 1, false)

	_game = await _spawn_game()
	var gm = _game
	_ok(gm != null and is_instance_valid(gm), "game.tscn 实例化成功")
	if gm == null:
		return

	gm.lives = 99
	_ok(int(gm.game_state) == GameManager.GameState.PLAYING, "进入战斗状态 PLAYING", "state=%d" % int(gm.game_state))
	_ok(int(gm.current_sun) >= 50, "初始阳光 >= 50", "sun=%d" % int(gm.current_sun))
	_ok(int(RunData.current_wave) == 1, "从第 1 波开始")

	var grid = gm.get("grid_manager")
	_ok(grid != null, "网格管理器存在")
	if grid != null:
		_ok(grid.cells.size() == 45, "网格 5×9 = 45 格", "实际 %d" % grid.cells.size())

	var hud = gm.get("hud")
	_ok(hud != null, "HUD 已加载")
	if hud != null:
		var cards: Array = hud.get("plant_cards")
		_ok(cards.size() == RunData.deck.size(), "卡槽数与卡组一致", "%d vs %d" % [cards.size(), RunData.deck.size()])

	var spawner = gm.get("zombie_spawner")
	_ok(spawner != null, "僵尸生成器存在")
	if spawner != null:
		_ok(spawner.spawn_queue.size() > 0, "波次已生成出怪队列", "queue=%d" % spawner.spawn_queue.size())
		spawner.wave_delay_timer = minf(spawner.wave_delay_timer, 0.01)
		spawner.spawn_timer = 0.01

	await _wait_until(func() -> bool: return get_tree().get_nodes_in_group("zombies").size() > 0, 4.0, 0.05)
	var zs: Array = get_tree().get_nodes_in_group("zombies")
	_ok(zs.size() > 0, "僵尸按时间生成", "场上 %d 只" % zs.size())

	if zs.size() > 0:
		var z0 = zs[0]
		var x0: float = z0.position.x
		await _wait_until(func() -> bool: return not is_instance_valid(z0) or not z0.is_active or z0.position.x < x0 - 0.5, 1.0, 0.05)
		if is_instance_valid(z0) and z0.is_active:
			_ok(z0.position.x < x0 - 0.5, "僵尸向左推进", "%.1f -> %.1f" % [x0, z0.position.x])
		else:
			_ok(true, "测试期间首只僵尸已离场")

	await _clear_zombies()

	if gm == null or not is_instance_valid(gm):
		return

	# 种植 / 扣费 / 占位
	gm.current_sun = 2000
	var sun0: int = int(gm.current_sun)
	if hud != null:
		hud.selected_slot = 0
	gm.try_place_selected_at(Vector2i(2, 3), 0)
	await get_tree().process_frame
	var planted = grid.get_plant_at(3, 2)
	_ok(planted != null, "点击格子可种植植物")
	_ok(int(gm.current_sun) < sun0, "种植扣除阳光", "%d -> %d" % [sun0, int(gm.current_sun)])
	_ok(grid.get_cell(3, 2).is_occupied, "格子标记为已占用")

	var sun1: int = int(gm.current_sun)
	gm.try_place_selected_at(Vector2i(2, 3), 0)
	await get_tree().process_frame
	_ok(int(gm.current_sun) == sun1, "已占用格子重复种植不扣阳光")

	# Lv.1 铁铲默认 0% 返阳；升级 Lv.2 阳光铲后返还 50%
	gm.shovel_plant_at(Vector2i(2, 3))
	await get_tree().process_frame
	_ok(grid.get_plant_at(3, 2) == null, "铲除后格子清空")
	_ok(int(gm.current_sun) == sun1, "Lv.1 铁铲默认不返还阳光", "%d -> %d" % [sun1, int(gm.current_sun)])
	ToolUpgradeService.upgrade_tool(RunData, "shovel")
	gm.current_sun = maxi(gm.current_sun, 200)
	var sun_b2: int = int(gm.current_sun)
	if hud != null:
		hud.selected_slot = 0
	gm.try_place_selected_at(Vector2i(2, 3), 0)
	await get_tree().process_frame
	var sun_b2_after_place: int = int(gm.current_sun)
	gm.shovel_plant_at(Vector2i(2, 3))
	await get_tree().process_frame
	_ok(int(gm.current_sun) > sun_b2_after_place and int(gm.current_sun) <= sun_b2, "Lv.2 阳光铲返还阳光", "%d -> %d" % [sun_b2_after_place, int(gm.current_sun)])
	ToolUpgradeService.set_level(RunData, "shovel", 1)

	# 射手命中
	if hud != null:
		hud.selected_slot = 0
	gm.try_place_selected_at(Vector2i(0, 0), 0)
	await get_tree().process_frame
	var shooter = grid.get_plant_at(0, 0)
	_ok(shooter != null, "豌豆射手放置成功")
	if shooter != null:
		var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
		var z1 = zps.instantiate()
		z1.setup(DataRegistry.get_zombie("basic"))
		z1.row = 0
		z1.custom_speed_mult = 0.0
		z1.position = Vector2(700, 104 + 0 * 114 + 57)
		gm.add_child(z1)
		await get_tree().process_frame
		var hp0: float = z1.current_health
		shooter.attack_timer = minf(shooter.attack_timer, 0.02)
		await _wait_until(func() -> bool: return not is_instance_valid(z1) or not z1.is_active or z1.current_health < hp0, 4.0, 0.05)
		if is_instance_valid(z1) and z1.is_active:
			_ok(z1.current_health < hp0, "豌豆命中造成伤害", "%.0f -> %.0f" % [hp0, z1.current_health])
		else:
			_ok(true, "豌豆已击杀僵尸")

	# 僵尸啃食
	var wi: int = _deck_index("wallnut")
	if wi >= 0 and hud != null:
		hud.selected_slot = wi
		gm.try_place_selected_at(Vector2i(5, 1), wi)
		await get_tree().process_frame
		var wall = grid.get_plant_at(1, 5)
		_ok(wall != null, "坚果墙放置成功")
		if wall != null:
			var zps2: PackedScene = load("res://scenes/zombies/basic.tscn")
			var z2 = zps2.instantiate()
			z2.setup(DataRegistry.get_zombie("basic"))
			z2.row = 1
			z2.position = wall.position
			gm.add_child(z2)
			await get_tree().process_frame
			var wall_hp0: float = wall.current_health
			z2.attack_timer = minf(z2.attack_timer, 0.02)
			await _wait_until(func() -> bool: return not is_instance_valid(wall) or not wall.is_active or wall.current_health < wall_hp0, 3.0, 0.05)
			if is_instance_valid(wall) and wall.is_active:
				_ok(wall.current_health < wall_hp0, "僵尸啃食使植物掉血", "%.0f -> %.0f" % [wall_hp0, wall.current_health])
			else:
				_ok(true, "植物已被啃掉")

	# 樱桃炸弹范围击杀
	var ci: int = _deck_index("cherry_bomb")
	if ci >= 0 and hud != null:
		hud.selected_slot = ci
		gm.try_place_selected_at(Vector2i(4, 2), ci)
		await get_tree().process_frame
		var bomb = grid.get_plant_at(2, 4)
		_ok(bomb != null, "樱桃炸弹放置成功")
		if bomb != null:
			var zps3: PackedScene = load("res://scenes/zombies/basic.tscn")
			var victims: Array = []
			for i in range(2):
				var zv = zps3.instantiate()
				zv.setup(DataRegistry.get_zombie("basic"))
				zv.row = 2
				zv.custom_speed_mult = 0.0
				zv.position = bomb.position + Vector2(i * 16, 0)
				gm.add_child(zv)
				victims.append(zv)
			await _wait_until(func() -> bool:
				for v in victims:
					if is_instance_valid(v) and v.is_active:
						return false
				return true, 2.0, 0.05)
			var alive := 0
			for v in victims:
				if is_instance_valid(v) and v.is_active:
					alive += 1
			_ok(alive == 0, "樱桃炸弹清空范围内僵尸", "存活 %d" % alive)

	# 天降阳光与收集
	gm._spawn_sky_sun()
	await get_tree().process_frame
	var sun_node = null
	for c in gm.get_children():
		if c is Sun:
			sun_node = c
			break
	_ok(sun_node != null, "天降阳光生成")
	if sun_node != null:
		var before: int = int(gm.current_sun)
		var amount: int = int(sun_node.sun_amount)
		sun_node.collect()
		await get_tree().process_frame
		_ok(int(gm.current_sun) == before + amount, "收集阳光增加资源", "%d + %d" % [before, amount])

	# 击杀计数、普通僵尸 0 掉金、宝藏雪人掉金与逃脱不扣生命
	var gold_before_basic := RunData.gold
	var zps4: PackedScene = load("res://scenes/zombies/basic.tscn")
	var kill_z = zps4.instantiate()
	kill_z.setup(DataRegistry.get_zombie("basic"))
	kill_z.row = 3
	kill_z.position = Vector2(800, 104 + 3 * 114 + 57)
	gm.add_child(kill_z)
	await get_tree().process_frame
	var kills0: int = int(RunData.total_zombies_killed)
	kill_z.take_damage(99999.0)
	await get_tree().process_frame
	_ok(int(RunData.total_zombies_killed) == kills0 + 1, "击杀计数 +1",
		"%d -> %d" % [kills0, int(RunData.total_zombies_killed)])
	_ok(get_tree().get_nodes_in_group("gold_coins").is_empty() and RunData.gold == gold_before_basic, "普通僵尸击杀不掉落金币")
	var settle_res: Dictionary = BrainExpService.settle_wave(1, {"id": "calm"}, {"id": "clear"}, 5, 5, 10.0, 0)
	_ok(int(settle_res.get("total_exp", 0)) > 0 and bool(settle_res.get("is_perfect", false)), "无伤波次结算正脑细胞经验与完美标记")

	# 宝藏雪人分段掉金、击杀爆金 & 逃脱不扣生命
	var y_ps: PackedScene = load("res://scenes/zombies/yeti_treasure.tscn")
	var yeti = y_ps.instantiate()
	yeti.custom_speed_mult = 0.0
	yeti.setup(DataRegistry.get_zombie("yeti_treasure"))
	yeti.row = 2
	yeti.position = Vector2(760, 104 + 2 * 114 + 57)
	gm.add_child(yeti)
	await get_tree().process_frame
	yeti.take_damage(500.0)
	await get_tree().process_frame
	_ok(get_tree().get_nodes_in_group("gold_coins").size() >= 1, "宝藏雪人血量跌破 66% 掉落分段金币")
	yeti.take_damage(9999.0)
	await get_tree().process_frame
	var coins_now := get_tree().get_nodes_in_group("gold_coins")
	_ok(coins_now.size() >= 3, "击杀宝藏雪人爆出金币", "coins=%d" % coins_now.size())
	var g_before_collect := RunData.gold
	for c in coins_now:
		if is_instance_valid(c): c.collect()
	await get_tree().process_frame
	_ok(RunData.gold > g_before_collect, "收集雪人金币入账", "%d -> %d" % [g_before_collect, RunData.gold])
	var lives_before_flee: int = int(gm.lives)
	var yeti_flee = y_ps.instantiate()
	yeti_flee.setup(DataRegistry.get_zombie("yeti_treasure"))
	yeti_flee.row = 1
	yeti_flee.position = Vector2(1358, 104 + 1 * 114 + 57)
	yeti_flee.is_fleeing = true
	gm.add_child(yeti_flee)
	await _wait(0.25)
	_ok(int(gm.lives) == lives_before_flee and not is_instance_valid(yeti_flee), "宝藏雪人逃脱不扣大脑生命并平滑离场")

	# 模仿者与 3阶质变（豌豆穿透 / 坚果反伤 / 樱桃返阳）
	RunData.add_plant_card("peashooter", 3, true)
	RunData.add_plant_card("imitater", 1, true)
	var im_idx := _deck_index("imitater")
	if im_idx >= 0 and hud != null:
		hud.call("_create_plant_cards")
		await get_tree().process_frame
		RunData.deck[im_idx]["mimic_id"] = "peashooter"
		gm.current_sun = 2000
		gm.try_place_selected_at(Vector2i(1, 4), im_idx)
		await get_tree().process_frame
		var im_p = grid.get_plant_at(4, 1)
		_ok(im_p != null and bool(im_p.is_imitater_copy) and im_p.plant_data.plant_id == "peashooter", "模仿者战斗中变身生成目标植物并保留独立冷却")
		if im_p != null:
			var z_p1 = zps4.instantiate(); z_p1.setup(DataRegistry.get_zombie("basic")); z_p1.row = 4; z_p1.custom_speed_mult = 0.0; z_p1.position = Vector2(450, 104 + 4 * 114 + 57); gm.add_child(z_p1)
			var z_p2 = zps4.instantiate(); z_p2.setup(DataRegistry.get_zombie("basic")); z_p2.row = 4; z_p2.custom_speed_mult = 0.0; z_p2.position = Vector2(560, 104 + 4 * 114 + 57); gm.add_child(z_p2)
			var hp_p2: float = float(z_p2.current_health)
			im_p.attack_timer = minf(im_p.attack_timer, 0.02)
			await _wait_until(func() -> bool: return not is_instance_valid(z_p2) or z_p2.current_health < hp_p2, 3.0, 0.05)
			_ok(not is_instance_valid(z_p2) or z_p2.current_health < hp_p2, "4阶/3阶穿透豌豆命中后排第2只僵尸")
	if not _should_run_suite("flow", ["combat", "shop"]) and _game != null and is_instance_valid(_game):
		await _free_game(_game)
		_game = null


# =============================================================================
# D. 关卡流程
# =============================================================================

func _suite_flow() -> void:
	print("\n---------- D. 关卡流程 ----------")
	var gm = _game
	if gm == null or not is_instance_valid(gm):
		_ok(false, "战斗场景仍在，可测试波次结算")
		return

	await _clear_zombies()
	gm.lives = 99
	RunData.current_wave = 1
	EventBus.all_zombies_defeated.emit()
	await _wait_until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("shop_ui.tscn"), 3.0, 0.05)
	var cur = get_tree().current_scene
	var path: String = cur.scene_file_path if cur != null else ""
	_ok(path.ends_with("shop_ui.tscn"), "波次清空后进入商店", path)
	if cur != null:
		cur.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	await _free_game(gm)
	_game = null

	# 生命归零 → 失败结算
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "第二场战斗可实例化")
		return
	var root_before: Array = get_tree().root.get_children().duplicate()
	g2.lives = 1
	EventBus.zombie_reached_house.emit(null)
	await get_tree().process_frame
	_ok(int(g2.game_state) == GameManager.GameState.GAME_OVER, "生命归零进入 GAME_OVER",
		"state=%d" % int(g2.game_state))
	_ok(get_tree().paused == true, "失败时暂停游戏")

	get_tree().paused = false
	for c in get_tree().root.get_children():
		if c not in root_before and c != self:
			c.queue_free()
	await get_tree().process_frame
	await _free_game(g2)


# =============================================================================
# I. 商店与成长交互
# =============================================================================

func _suite_shop() -> void:
	print("\n---------- I. 商店与货币经济交互 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.gold = 300
	RunData.free_rerolls = 1
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.4)
	var shop = get_tree().current_scene
	_ok(shop != null and shop.scene_file_path.ends_with("shop_ui.tscn"), "商店场景可进入")
	if shop == null or not shop.scene_file_path.ends_with("shop_ui.tscn"):
		return

	var offers: Array = shop.get("current_offers")
	_ok(offers.size() == 4, "商店摆满 4 个货位", "实际 %d" % offers.size())

	# 金币购买（取消免费次数限制，可连续买多件；余额不足拦截）
	var price0 := int(offers[0].get("price", 25))
	var price1 := int(offers[1].get("price", 25))
	var gold_before: int = RunData.gold
	shop.call("_on_pick_offer", 0)
	shop.call("_on_pick_offer", 1)
	_ok(bool(offers[0].get("sold", false)) and bool(offers[1].get("sold", false)), "金币充足可连续购买多件商品")
	_ok(RunData.gold == gold_before - price0 - price1, "购买正确扣除对应金币", "%d -> %d" % [gold_before, RunData.gold])
	RunData.gold = 0
	var deck_no_g: int = RunData.deck.size()
	shop.call("_on_pick_offer", 2)
	_ok(not bool(offers[2].get("sold", false)) and RunData.deck.size() == deck_no_g, "金币不足时购买被拦截")

	# 免费刷新优先 & 阶梯付费刷新 & 锁定跨波留存
	RunData.gold = 100
	RunData.free_rerolls = 1
	RunData.shop_reroll_count = 0
	shop.call("_on_reroll_pressed")
	_ok(RunData.free_rerolls == 0 and RunData.gold == 100, "优先消耗免费刷新不扣金币")
	var offers_now: Array = shop.get("current_offers")
	offers_now[0]["locked"] = true
	offers_now[0]["sold"] = false
	var locked_name := str(offers_now[0]["name"])
	shop.call("_on_reroll_pressed")
	_ok(RunData.gold == 90 and RunData.shop_reroll_count == 1, "第 1 次付费刷新扣 10G")
	shop.call("_on_reroll_pressed")
	_ok(RunData.gold == 75 and RunData.shop_reroll_count == 2, "第 2 次付费刷新扣 15G")
	_ok(str(shop.get("current_offers")[0]["name"]) == locked_name, "刷新保留已锁定商品")
	shop.call("_on_next_wave_pressed")
	await _wait(0.2)
	_ok(RunData.locked_shop_offers.size() == 1 and str(RunData.locked_shop_offers[0]["name"]) == locked_name, "离店将锁定商品留存至下波")

	# 重新进店恢复锁定商品 + 满槽替换返金防套利 + 后勤维修
	RunData.gold = 300
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.3)
	shop = get_tree().current_scene
	_ok(str(shop.get("current_offers")[0]["name"]) == locked_name, "下波进店自动恢复锁定商品")
	for pid_f in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "threepeater"]:
		RunData.add_plant_card(pid_f, 1, true)
	_ok(RunData.deck.size() >= 7, "商店购买新植物直接入植物库不受 6 格限制", "deck=%d" % RunData.deck.size())
	# 测试主动替换植物槽位返金防套利（当植物库满 MAX_ROSTER_SIZE 或显式替换）
	# Random purchases above may already own ice_shroom; exercise replacement, not duplicate rejection.
	var replacement_id := ""
	for candidate in ["ice_shroom", "jalapeno", "squash", "chomper", "tall_nut"]:
		if RunData.find_plant_slot(candidate) < 0:
			replacement_id = candidate
			break
	_ok(replacement_id != "", "Shop replacement fixture uses an unowned card")
	var rep_offers: Array[Dictionary] = [{"kind": "plant", "plant_id": replacement_id, "star": 1, "exp_gain": 1, "price": 55, "orig_price": 55, "name": "寒冰菇 (1阶)", "desc": "test", "locked": false, "sold": false}]
	shop.set("current_offers", rep_offers)
	var gold_b_rep := RunData.gold
	var cells_before_rep: int = RunData.total_brain_cells
	shop.set("_pending_replace_offer_idx", 0)
	shop.call("_on_deck_slot_clicked", 5)
	_ok(RunData.find_plant_slot(replacement_id) == 5, "点击卡槽完成替换入队")
	_ok(RunData.total_brain_cells > cells_before_rep, "替换返还被替换卡的脑细胞经验")
	var net_spent := gold_b_rep - RunData.gold
	_ok(net_spent > 0 and net_spent < 55, "替换扣新卡价并返还旧卡金币（防套利）", "net_spent=%d" % net_spent)

	# 后勤维修（修推车 20G + 回血 45G 限 1 次）
	RunData.damaged_mower_rows = [1]
	RunData.run_lives = 3
	RunData.shop_heal_used = false
	var g_log := RunData.gold
	shop.call("_on_repair_mower_pressed")
	_ok(RunData.damaged_mower_rows.is_empty() and RunData.gold == g_log - 20, "花 20G 修复受损小推车")
	shop.call("_on_heal_life_pressed")
	_ok(RunData.run_lives == 4 and RunData.gold == g_log - 65, "花 45G 恢复 1 点大脑生命")
	shop.call("_on_heal_life_pressed")
	_ok(RunData.run_lives == 4, "单次商店回血限购 1 次")

	# 奇遇事件金币增减与余额不足拦截
	var gambler := MapEventService.get_event("gold_gambler")
	RunData.gold = 10
	var fail_ev := MapEventService.apply_choice(RunData, gambler, 0)
	_ok(str(fail_ev["summary"]).contains("不足") and RunData.gold == 10, "奇遇事件金币不足拦截")
	var free_ev := MapEventService.apply_choice(RunData, gambler, 2)
	_ok(RunData.gold == 45 and str(free_ev["summary"]).contains("35"), "奇遇事件正确发放金币")

	# 二次确认分解与保底卡保护
	RunData.brain_cells = 0
	var deck_n: int = RunData.deck.size()
	shop.call("_on_deck_slot_clicked", 0)
	_ok(RunData.deck.size() == deck_n, "首点卡槽只进入二次确认，不直接分解")
	shop.call("_on_deck_slot_clicked", 0)
	_ok(RunData.deck.size() == deck_n - 1, "再次点击确认后卡组 -1")
	_ok(RunData.total_brain_cells > 0, "分解返还脑细胞经验入账")

	while RunData.deck.size() > 1:
		RunData.decompose_deck_slot(0)
	_ok(RunData.decompose_deck_slot(0).is_empty(), "最后一张保底卡不可分解")

	# RunSaveService 存档读档保留 gold / locked_shop_offers / star / exp / mimic_id
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	RunData.gold = 188
	RunData.card_slots = 9
	RunData.shop_discount_mult = 0.80
	RunData.locked_shop_offers = [{"kind": "item", "item_id": "sun_prism", "price": 20, "name": "聚光棱镜", "locked": true, "sold": false}]
	RunData.add_plant_card("peashooter", 1, true)
	RunData.add_plant_card("peashooter", 1, true)
	RunData.add_plant_card("imitater", 1, true)
	RunData.set_battle_loadout(["imitater", "peashooter"])
	var im_s := RunData.find_plant_slot("imitater")
	RunData.deck[im_s]["mimic_id"] = "peashooter"
	RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	var p_loaded := RunData.find_plant_slot("peashooter")
	var im_loaded := RunData.find_plant_slot("imitater")
	_ok(RunData.gold == 188 and RunData.card_slots == 9 and RunData.battle_loadout == ["imitater", "peashooter"], "读档完整恢复卡槽上限与出战顺序")
	_ok(is_equal_approx(RunData.shop_discount_mult, 0.80) and RunData.locked_shop_offers.size() == 1, "读档完整恢复金币、折扣与锁卡")
	_ok(p_loaded >= 0 and int(RunData.deck[p_loaded].get("star", 1)) == 2 and int(RunData.deck[p_loaded].get("exp", 0)) == 1, "读档完整恢复植物阶数与经验")
	_ok(im_loaded >= 0 and str(RunData.deck[im_loaded].get("mimic_id", "")) == "peashooter", "读档完整恢复模仿者目标")
	RunSaveService.clear_save()

	# 升级 4 选 1
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_brain_cells(500)
	_ok(RunData.pending_level_ups > 0, "升级产生待选强化", "pending=%d" % RunData.pending_level_ups)
	shop.call("_check_level_up_popup")
	var overlay = shop.get("level_up_overlay")
	_ok(overlay != null and bool(overlay.visible), "升级弹窗弹出")
	var cards: Array = shop.get("level_up_cards").get_children()
	_ok(cards.size() == 4, "升级 4 选 1", "实际 %d" % cards.size())
	if cards.size() > 0:
		var pend0 := RunData.pending_level_ups
		var before_stats: Dictionary = RunData.stats.duplicate()
		cards[0].pressed.emit()
		_ok(RunData.pending_level_ups == pend0 - 1, "选择强化后待选次数 -1")
		var changed := false
		for k in RunData.stats:
			if absf(float(RunData.stats[k]) - float(before_stats.get(k, 0.0))) > 0.0001:
				changed = true
		_ok(changed, "强化选择实际改变六维属性")

	shop.queue_free()
	get_tree().current_scene = null
	await get_tree().process_frame


# =============================================================================
# J. 边界与异常
# =============================================================================

func _suite_edges() -> void:
	print("\n---------- J. 边界与异常 ----------")
	RunData.start_brotato_run("gardener", "mist_night")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "边界测试场景可实例化")
		return
	g.lives = 99
	g.current_sun = 3000
	var grid = g.get("grid_manager")
	var hud = g.get("hud")

	# 墓碑禁种
	var grave := Vector2i(-1, -1)
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			if grid.get_terrain_at(r, c) == TerrainRule.TerrainType.GRAVE:
				grave = Vector2i(c, r)
				break
		if grave.x >= 0:
			break
	_ok(grave.x >= 0, "夜色墓园存在墓碑格")
	if grave.x >= 0 and hud != null:
		var sun_b := int(g.current_sun)
		hud.selected_slot = 0
		g.try_place_selected_at(grave, 0)
		await get_tree().process_frame
		_ok(grid.get_plant_at(grave.y, grave.x) == null, "墓碑格无法种植")
		_ok(int(g.current_sun) == sun_b, "墓碑格种植失败不扣阳光")
		# PvZ2 墓碑拦截直线子弹 / 投手越过 / 大喷穿透 / 可破坏还原草地
		var g_cell: Cell = grid.get_cell(grave.y, grave.x) as Cell
		var g_pos: Vector2 = g_cell.global_position
		var pea_sc := load("res://scenes/projectile/pea.tscn") as PackedScene
		var p_test := pea_sc.instantiate() as ProjectileBase
		g.add_child(p_test)
		p_test.row = grave.y; p_test.damage = 40.0; p_test.position = g_pos + Vector2(8.0, 0.0)
		var blocked_pea := GraveCombatHelper.try_intercept(p_test, g_pos + Vector2(-42.0, 0.0), 0.0, true)
		var hp_after_pea := float(g_cell.get_meta("grave_hp", GraveCombatHelper.GRAVE_MAX_HP))
		_ok(blocked_pea and p_test.is_queued_for_deletion() and is_equal_approx(hp_after_pea, GraveCombatHelper.GRAVE_MAX_HP - 40.0), "墓碑阻挡直线豌豆并扣除耐久")
		var lob_test := pea_sc.instantiate() as ProjectileBase
		g.add_child(lob_test)
		lob_test.row = grave.y; lob_test.is_lobbed = true; lob_test.damage_type_override = "lob"; lob_test.position = g_pos + Vector2(8.0, 0.0)
		var blocked_lob := GraveCombatHelper.try_intercept(lob_test, g_pos + Vector2(-42.0, 0.0), 0.0, true)
		_ok(not blocked_lob and not lob_test.is_queued_for_deletion(), "投手抛物线子弹越过墓碑不被阻挡")
		lob_test.queue_free()
		var fume_test := pea_sc.instantiate() as ProjectileBase
		g.add_child(fume_test)
		fume_test.row = grave.y; fume_test.damage = 30.0; fume_test.pierce_remaining = 99; fume_test.damage_type_override = "fume"; fume_test.position = g_pos + Vector2(8.0, 0.0)
		var blocked_fume := GraveCombatHelper.try_intercept(fume_test, g_pos + Vector2(-42.0, 0.0), 0.0, true)
		var hp_after_fume := float(g_cell.get_meta("grave_hp", GraveCombatHelper.GRAVE_MAX_HP))
		_ok(not blocked_fume and not fume_test.is_queued_for_deletion() and is_equal_approx(hp_after_fume, hp_after_pea - 30.0), "穿透弹伤害墓碑后继续穿过")
		fume_test.queue_free()
		# 墓碑全阶段破损贴图完整性（6变体x3阶段 + 废墟 + 3碎石）与阈值切换
		var grave_dmg_ok := true
		for gi in range(6):
			var p0 := VisualAssets.get_texture("res://assets/tiles/grave_var_%d.png" % gi)
			var p1 := VisualAssets.get_texture("res://assets/tiles/grave_var_%d_dmg1.png" % gi)
			var p2 := VisualAssets.get_texture("res://assets/tiles/grave_var_%d_dmg2.png" % gi)
			if p0 == null or p1 == null or p2 == null or p0 == p1 or p1 == p2:
				grave_dmg_ok = false
			elif p1.get_width() != 96 or p1.get_height() != 104 or p2.get_width() != 96 or p2.get_height() != 104:
				grave_dmg_ok = false
		var rub_tex := TerrainTileVisuals.get_grave_rubble_texture()
		var chip_texs := TerrainTileVisuals.get_grave_chip_textures()
		grave_dmg_ok = grave_dmg_ok and rub_tex != null and rub_tex.get_width() == 96 and rub_tex.get_height() == 104 and chip_texs.size() == 3
		_ok(grave_dmg_ok, "墓碑6变体破损3阶段、废墟(96x104)与3款碎石贴图均完整有效")
		GraveCombatHelper.damage_grave(g_cell, 100.0, "normal")
		var tex_s1: Texture2D = g_cell.terrain_icon.texture
		GraveCombatHelper.damage_grave(g_cell, 120.0, "normal")
		var tex_s2: Texture2D = g_cell.terrain_icon.texture
		_ok(tex_s1 == TerrainTileVisuals.get_grave_texture(g_cell.grid_pos, 1) and tex_s2 == TerrainTileVisuals.get_grave_texture(g_cell.grid_pos, 2) and int(g_cell.get_meta("grave_stage", -1)) == 2, "墓碑随血量跨阈值自动切换中破/重破贴图")
		var destroyed := GraveCombatHelper.damage_grave(g_cell, GraveCombatHelper.GRAVE_MAX_HP, "burn")
		_ok(destroyed and g_cell.terrain_type == TerrainRule.TerrainType.GRASS and not g_cell.has_meta("grave_hp") and not g_cell.has_meta("grave_stage") and g_cell.get_node_or_null("GraveHpBar") == null, "墓碑归零后摧毁并还原草地")
		g_cell.set_terrain_type(TerrainRule.TerrainType.GRAVE)

	# 铲空格
	if hud != null:
		var sun_empty := int(g.current_sun)
		g.shovel_plant_at(Vector2i(8, 0))
		await get_tree().process_frame
		_ok(int(g.current_sun) == sun_empty, "铲空格不改变阳光")

	# 同格连点 10 次只生效一次
	var pid := str(RunData.deck[0]["plant_id"])
	var pd = DataRegistry.get_plant(pid)
	if hud != null and pd != null and grid.can_place_at(4, 4, pd):
		var sun3 := int(g.current_sun)
		hud.selected_slot = 0
		for i in range(10):
			g.try_place_selected_at(Vector2i(4, 4), 0)
			await get_tree().process_frame
		var cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", 1, grid.get_terrain_at(4, 4))))
		_ok(int(g.current_sun) == sun3 - cost, "同格连点只扣除一次阳光",
			"%d -> %d（单次 %d）" % [sun3, int(g.current_sun), cost])
		_ok(grid.get_plant_at(4, 4) != null, "同格连点只保留一棵植物")

	# 空卡组安全忽略
	var deck_backup: Array = RunData.deck.duplicate(true)
	RunData.deck.clear()
	var sun4 := int(g.current_sun)
	g.try_place_selected_at(Vector2i(7, 3), 0)
	await get_tree().process_frame
	_ok(int(g.current_sun) == sun4, "空卡组时种植请求被安全忽略")
	RunData.deck.clear()
	for d in deck_backup:
		RunData.deck.append(d)

	# 无僵尸时樱桃炸弹空爆
	var ci := _deck_index("cherry_bomb")
	if ci < 0:
		RunData.add_plant_card("cherry_bomb", 1, false)
		ci = _deck_index("cherry_bomb")
	if hud != null and ci >= 0:
		hud.selected_slot = ci
		g.try_place_selected_at(Vector2i(6, 1), ci)
		await get_tree().process_frame
		_ok(grid.get_plant_at(1, 6) != null, "樱桃炸弹放置成功（周围无敌人）")
		await _wait(1.6)
		_ok(grid.get_plant_at(1, 6) == null, "樱桃炸弹空爆后离场")

	await _free_game(g)

	# 连续破防触发失败结算
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "失败结算场景可实例化")
		return
	var root_before: Array = get_tree().root.get_children().duplicate()
	g2.lives = 2
	EventBus.zombie_reached_house.emit(null)
	EventBus.zombie_reached_house.emit(null)
	await get_tree().process_frame
	_ok(int(g2.lives) <= 0, "连续两次破防后生命归零", "lives=%d" % int(g2.lives))
	_ok(int(g2.game_state) == GameManager.GameState.GAME_OVER, "生命归零进入结算状态")
	_ok(get_tree().paused, "结算时暂停")
	get_tree().paused = false
	for c in get_tree().root.get_children():
		if c not in root_before and c != self:
			c.queue_free()
	await get_tree().process_frame
	await _free_game(g2)


# =============================================================================
# L. 词条与地形落地
# =============================================================================

func _count_terrain(grid, terrain: int) -> int:
	var n := 0
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			if grid.get_terrain_at(r, c) == terrain:
				n += 1
	return n


func _suite_terrain() -> void:
	print("\n---------- L. 词条与地形落地 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "地形测试场景可实例化")
		return
	g.lives = 999
	var grid = g.get("grid_manager")
	var map_data = DataRegistry.get_battle_map("frontyard_standard")

	grid.apply_battle_map(map_data, {"id": "calm"})
	var base_power := _count_terrain(grid, TerrainRule.TerrainType.POWER_TILE)
	grid.apply_battle_map(map_data, {"id": "energy_surge"})
	var surge_power := _count_terrain(grid, TerrainRule.TerrainType.POWER_TILE)
	_ok(surge_power == base_power + 2, "能量涌动追加 2 格能量砖", "%d -> %d" % [base_power, surge_power])

	grid.apply_battle_map(map_data, {"id": "calm"})
	var base_grave := _count_terrain(grid, TerrainRule.TerrainType.GRAVE)
	grid.apply_battle_map(map_data, {"id": "grave_ambush"})
	var ambush_grave := _count_terrain(grid, TerrainRule.TerrainType.GRAVE)
	_ok(ambush_grave == base_grave + 2, "墓碑突袭追加 2 座墓碑", "%d -> %d" % [base_grave, ambush_grave])

	# 能量砖通过数值管线实际提升伤害
	var pd = DataRegistry.get_plant("peashooter")
	var dmg_grass := StatPipeline.get_plant_stat(pd, "attack_damage", 1, TerrainRule.TerrainType.GRASS)
	var dmg_power := StatPipeline.get_plant_stat(pd, "attack_damage", 1, TerrainRule.TerrainType.POWER_TILE)
	_ok(dmg_power > dmg_grass, "能量砖经管线提升实际伤害", "%.1f vs %.1f" % [dmg_power, dmg_grass])
	await _free_game(g)

	# 冰面加速（真实位移对比）
	RunData.start_brotato_run("gardener", "frostbite_cave")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "冰面测试场景可实例化")
		return
	g2.lives = 999
	var grid2 = g2.get("grid_manager")
	var ice_cell := Vector2i(-1, -1)
	var grass_cell := Vector2i(-1, -1)
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			var t = grid2.get_terrain_at(r, c)
			if t == TerrainRule.TerrainType.ICE and ice_cell.x < 0:
				ice_cell = Vector2i(c, r)
			elif t == TerrainRule.TerrainType.GRASS and grass_cell.x < 0:
				grass_cell = Vector2i(c, r)
	_ok(ice_cell.x >= 0 and grass_cell.x >= 0, "冰原地图同时存在冰面与草地")
	if ice_cell.x >= 0 and grass_cell.x >= 0:
		var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
		var z_ice = zps.instantiate()
		z_ice.setup(DataRegistry.get_zombie("basic"))
		z_ice.row = ice_cell.y
		z_ice.position = grid2.grid_to_world(ice_cell.y, ice_cell.x)
		g2.add_child(z_ice)
		var z_grass = zps.instantiate()
		z_grass.setup(DataRegistry.get_zombie("basic"))
		z_grass.row = grass_cell.y
		z_grass.position = grid2.grid_to_world(grass_cell.y, grass_cell.x)
		g2.add_child(z_grass)
		await get_tree().process_frame
		var ix0: float = z_ice.position.x
		var gx0: float = z_grass.position.x
		await _wait(0.6)
		var dx_ice: float = ix0 - z_ice.position.x
		var dx_grass: float = gx0 - z_grass.position.x
		_ok(dx_ice > dx_grass * 1.15, "冰面上的僵尸推进更快",
			"冰 %.1f px vs 草 %.1f px" % [dx_ice, dx_grass])
	await _free_game(g2)


# =============================================================================
# M. 植物行为差异
# =============================================================================

func _suite_plants() -> void:
	print("\n---------- M. 植物行为差异 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("snow_pea", 1, false)
	RunData.add_plant_card("spikeweed", 1, false)
	var g = await _spawn_game()
	if g == null:
		_ok(false, "植物行为场景可实例化")
		return
	g.lives = 999
	g.current_sun = 9990
	var grid = g.get("grid_manager")
	var hud = g.get("hud")
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")

	# 向日葵按时产阳光（掉落物出现在战场区域，而非天降区域）
	var si := _deck_index("sunflower")
	if si >= 0 and hud != null:
		hud.selected_slot = si
		g.try_place_selected_at(Vector2i(1, 0), si)
		await get_tree().process_frame
		_ok(grid.get_plant_at(0, 1) != null, "向日葵放置成功")
		var before := 0
		for c in g.get_children():
			if c is Sun:
				before += 1
		var sf_p = grid.get_plant_at(0, 1)
		if sf_p is Sunflower:
			(sf_p as Sunflower).sun_timer = 0.02
		await _wait_until(func() -> bool:
			for c in g.get_children():
				if c is Sun and c.position.y > 100.0:
					return true
			return false, 3.0, 0.05)
		var field_sun := 0
		for c in g.get_children():
			if c is Sun and c.position.y > 100.0:
				field_sun += 1
		_ok(field_sun > 0, "向日葵产出阳光掉落物", "场上额外 %d 个" % field_sun)

	# 寒冰射手减速
	var ni := _deck_index("snow_pea")
	if ni >= 0 and hud != null:
		hud.selected_slot = ni
		g.try_place_selected_at(Vector2i(0, 1), ni)
		await get_tree().process_frame
		_ok(grid.get_plant_at(1, 0) != null, "寒冰射手放置成功")
		var z1 = zps.instantiate()
		z1.setup(DataRegistry.get_zombie("basic"))
		z1.row = 1
		z1.custom_speed_mult = 0.0
		z1.position = Vector2(560, 104 + 1 * 114 + 57)
		g.add_child(z1)
		var sp_p = grid.get_plant_at(1, 0)
		if sp_p != null:
			sp_p.attack_timer = minf(sp_p.attack_timer, 0.02)
		await _wait_until(func() -> bool: return not is_instance_valid(z1) or not z1.is_active or bool(z1.is_slowed), 3.5, 0.05)
		if is_instance_valid(z1) and z1.is_active:
			_ok(bool(z1.is_slowed), "冰豆命中使僵尸进入减速")
		else:
			_ok(true, "冰豆已击杀测试僵尸")

	# 地刺持续扎伤且不被啃食
	var ti := _deck_index("spikeweed")
	if ti >= 0 and hud != null:
		hud.selected_slot = ti
		g.try_place_selected_at(Vector2i(4, 3), ti)
		await get_tree().process_frame
		var spike = grid.get_plant_at(3, 4)
		_ok(spike != null, "地刺放置成功")
		if spike != null:
			var z2 = zps.instantiate()
			z2.setup(DataRegistry.get_zombie("basic"))
			z2.row = 3
			z2.custom_speed_mult = 0.0
			z2.position = spike.position
			g.add_child(z2)
			await get_tree().process_frame
			var hp0: float = z2.current_health
			var spike_hp0: float = spike.current_health
			await _wait_until(func() -> bool: return not is_instance_valid(z2) or not z2.is_active or z2.current_health < hp0, 1.8, 0.05)
			if is_instance_valid(z2) and z2.is_active:
				_ok(z2.current_health < hp0, "地刺持续扎伤僵尸", "%.0f -> %.0f" % [hp0, z2.current_health])
			else:
				_ok(true, "地刺已扎死测试僵尸")
			if is_instance_valid(spike):
				_ok(spike.current_health == spike_hp0, "地刺不会被僵尸啃食")
			else:
				_ok(false, "地刺被意外摧毁")

	# 3阶坚果反伤 + 3阶樱桃炸弹返还阳光
	RunData.add_plant_card("wallnut", 3, true)
	RunData.add_plant_card("cherry_bomb", 3, true)
	var w3_i := _deck_index("wallnut")
	if w3_i >= 0:
		g.try_place_selected_at(Vector2i(5, 2), w3_i)
		await get_tree().process_frame
		var w3 = grid.get_plant_at(2, 5)
		if w3 != null:
			var zw = zps.instantiate(); zw.setup(DataRegistry.get_zombie("basic")); zw.row = 2; zw.position = w3.position; g.add_child(zw)
			var zwhp0: float = float(zw.current_health)
			await _wait_until(func() -> bool: return not is_instance_valid(zw) or zw.current_health < zwhp0, 2.0, 0.05)
			_ok(not is_instance_valid(zw) or zw.current_health < zwhp0, "3阶坚果荆棘反伤啃食僵尸")
	var cb3_i := _deck_index("cherry_bomb")
	if cb3_i >= 0:
		g.current_sun = 1000
		g.try_place_selected_at(Vector2i(7, 4), cb3_i)
		await get_tree().process_frame
		var sun_after_cb := int(g.current_sun)
		await _wait_until(func() -> bool: return int(g.current_sun) >= sun_after_cb + 50, 1.8, 0.05)
		_ok(int(g.current_sun) >= sun_after_cb + 50, "3阶樱桃炸弹引爆返还 50 阳光", "%d -> %d" % [sun_after_cb, int(g.current_sun)])

	# 基础数值对比
	var pea = DataRegistry.get_plant("peashooter")
	var wall = DataRegistry.get_plant("wallnut")
	if pea != null and wall != null:
		_ok(wall.max_health >= pea.max_health * 3.0, "坚果墙生命远高于豌豆射手",
			"%.0f vs %.0f" % [wall.max_health, pea.max_health])
		_ok(wall.attack_damage == 0.0, "坚果墙不具备攻击力")

	await _free_game(g)


# =============================================================================
# N. 局外存档
# =============================================================================

func _suite_save() -> void:
	print("\n---------- N. 局外存档 ----------")
	RunData.start_brotato_run("gardener", "frostbite_cave")
	RunData.current_wave = 7
	SaveService.record_run(false)
	_ok(SaveService.get_theme_best_wave("frostbite_cave") >= 7, "记录主题最高波次",
		"当前 %d" % SaveService.get_theme_best_wave("frostbite_cave"))

	var clears0 := SaveService.get_total_clears()
	RunData.current_wave = RunData.max_waves
	SaveService.record_run(true)
	_ok(SaveService.get_total_clears() == clears0 + 1, "通关累加通关次数",
		"%d -> %d" % [clears0, SaveService.get_total_clears()])
	_ok(SaveService.is_hero_cleared("gardener"), "通关后记录已通关流派")

	# 低波次不覆盖已有最高记录
	RunData.current_wave = 3
	SaveService.record_run(false)
	_ok(SaveService.get_theme_best_wave("frostbite_cave") >= RunData.max_waves,
		"低波次不覆盖历史最高", "仍为 %d" % SaveService.get_theme_best_wave("frostbite_cave"))


# =============================================================================
# E. UI 场景冒烟
# =============================================================================

func _suite_ui_smoke() -> void:
	print("\n---------- E. UI 场景 ----------")
	var scenes := [
		"res://scenes/main_menu.tscn",
		"res://scenes/hero_select.tscn",
		"res://scenes/level_select.tscn",
		"res://scenes/ui/reward_select.tscn",
	]
	for path in scenes:
		var ps: PackedScene = load(path)
		_ok(ps != null, "场景可加载: " + path)
		if ps == null:
			continue
		var inst: Node = ps.instantiate()
		get_tree().root.add_child(inst)
		await get_tree().process_frame
		_ok(inst.get_child_count() > 0, "场景实例化有内容: " + path, "子节点 %d" % inst.get_child_count())
		inst.queue_free()
		await get_tree().process_frame


# =============================================================================
# G. 10 波完整通关（真实场景切换链路）
# =============================================================================

func _enter_game_scene() -> Node:
	var cur := get_tree().current_scene
	if cur != null and cur.scene_file_path.ends_with("game.tscn"):
		return cur
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _wait_until(func() -> bool:
		var c := get_tree().current_scene
		return c != null and c.scene_file_path.ends_with("game.tscn"), 1.0, 0.05)
	return get_tree().current_scene


func _run_campaign(hero_id: String, theme_id: String) -> Dictionary:
	var result := {"ok": true, "wave": 0, "boss": false, "end": "", "victory": false, "fail": ""}
	RunData.start_brotato_run(hero_id, theme_id)

	for wave in range(1, RunData.max_waves + 1):
		var gm = await _enter_game_scene()
		if gm == null:
			result["ok"] = false
			result["fail"] = "第 %d 波战斗场景无法进入" % wave
			return result
		gm.lives = 9999
		gm.current_sun = 3000

		# 真正种几棵植物，确保种植链路参与
		var grid = gm.get("grid_manager")
		var hud = gm.get("hud")
		if grid != null and hud != null:
			for col in range(3):
				hud.selected_slot = 0
				gm.try_place_selected_at(Vector2i(col, 2), 0)
				await get_tree().process_frame

		# 观察出怪队列里是否有 BOSS 标记（状态驱动快进，不死等 2.0s）
		await _wait_until(func() -> bool:
			var sp = gm.get("zombie_spawner")
			return sp != null and (not sp.spawn_queue.is_empty() or not get_tree().get_nodes_in_group("zombies").is_empty()), 2.0, 0.05)
		var spawner = gm.get("zombie_spawner")
		if spawner != null:
			for entry in spawner.spawn_queue:
				if bool(entry.get("boss", false)):
					result["boss"] = true
			if float(spawner.wave_delay_timer) > 0.05:
				spawner.wave_delay_timer = 0.05

		# 等待至少一只僵尸真正出场（否则清场后没有 zombie_died 事件）
		await _wait_until(func() -> bool: return not get_tree().get_nodes_in_group("zombies").is_empty(), 2.5, 0.05)

		# 快速收尾：清空待生成队列并击杀场上僵尸
		if spawner != null:
			spawner.is_waiting_for_wave = false
			spawner.wave_delay_timer = 0.0
			spawner.spawn_queue.clear()
			spawner.is_spawning = false
		for _clear_pass in range(8):
			var killed_any := false
			for z in get_tree().get_nodes_in_group("zombies"):
				if is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("take_damage"):
					z.take_damage(999999.0)
					killed_any = true
			await get_tree().process_frame
			if not killed_any:
				break

		await _wait_until(func() -> bool:
			var c := get_tree().current_scene
			return c != null and (c.scene_file_path.ends_with("shop_ui.tscn") or c.scene_file_path.ends_with("game_over.tscn")), 3.0, 0.05)
		result["wave"] = wave

		var cur = get_tree().current_scene
		var path: String = cur.scene_file_path if cur != null else ""
		if wave < RunData.max_waves:
			if not path.ends_with("shop_ui.tscn"):
				result["ok"] = false
				var alive_ids: Array[String] = []
				for az in get_tree().get_nodes_in_group("zombies"):
					if is_instance_valid(az) and bool(az.get("is_active")):
						var zd: Resource = az.get("zombie_data") as Resource
						alive_ids.append(str(zd.get("zombie_id")) if zd != null else az.name)
				result["fail"] = "第 %d 波结束后未进入商店（当前 %s，存活 %s）" % [wave, path, str(alive_ids)]
				return result
			cur.call("_on_next_wave_pressed")
			await _wait_until(func() -> bool:
				var c := get_tree().current_scene
				return c != null and c.scene_file_path.ends_with("game.tscn"), 1.5, 0.05)

	var cur2 = get_tree().current_scene
	result["end"] = cur2.scene_file_path if cur2 != null else ""
	if cur2 != null and str(result["end"]).ends_with("game_over.tscn"):
		result["victory"] = bool(cur2.get("victory"))

	if cur2 != null:
		cur2.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	return result


func _suite_campaign() -> void:
	print("\n---------- G. 三主题 10 波完整通关 ----------")
	for th in DataRegistry.get_all_themes():
		var r = await _run_campaign("gardener", th.theme_id)
		_ok(bool(r["ok"]), "主题 %s 通关流程顺畅" % th.theme_id, str(r["fail"]))
		if not bool(r["ok"]):
			continue
		_ok(int(r["wave"]) == RunData.max_waves, "主题 %s 推进到第 %d 波" % [th.theme_id, RunData.max_waves],
			"实际 %d" % int(r["wave"]))
		_ok(bool(r["boss"]), "主题 %s 最终波生成 BOSS" % th.theme_id)
		_ok(str(r["end"]).ends_with("game_over.tscn"), "主题 %s 进入结算界面" % th.theme_id, str(r["end"]))
		_ok(bool(r["victory"]), "主题 %s 判定胜利" % th.theme_id)


# =============================================================================
# K. 压力与泄漏
# =============================================================================

func _suite_stress() -> void:
	print("\n---------- K. 压力与泄漏 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "压力场景可实例化")
		return
	g.lives = 9999
	g.current_sun = 9990
	var hud = g.get("hud")
	var grid = g.get("grid_manager")

	var planted := 0
	if hud != null and grid != null:
		for r in range(GridManager.ROWS):
			for c in range(3):
				hud.selected_slot = 0
				g.try_place_selected_at(Vector2i(c, r), 0)
				await get_tree().process_frame
				if grid.get_plant_at(r, c) != null:
					planted += 1
	_ok(planted == 15, "满编布置 15 棵植物", "实际 %d" % planted)

	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	for i in range(40):
		var z = zps.instantiate()
		z.setup(DataRegistry.get_zombie("basic"))
		z.row = i % GridManager.ROWS
		z.custom_hp_mult = 1.0
		z.custom_speed_mult = 1.0
		z.position = Vector2(420.0 + float(i % 12) * 70.0, 104.0 + float(i % 5) * 114.0 + 57.0)
		g.add_child(z)
	await get_tree().process_frame
	var alive_now: int = get_tree().get_nodes_in_group("zombies").size()
	_ok(alive_now >= 40, "同屏 40 只僵尸", "实际 %d" % alive_now)

	var t0 := Time.get_ticks_usec()
	await _wait(5.0)
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("  40 僵尸 + 15 植物 跑 5 秒游戏时间：真实耗时 %.0f ms（约 %.1f× 实时）" % [
		elapsed_ms, 5000.0 / maxf(1.0, elapsed_ms)])
	_ok(elapsed_ms < 30000.0, "高负载下未卡死", "%.0f ms" % elapsed_ms)
	_ok(is_instance_valid(g), "高负载后战斗场景仍存活")
	await _free_game(g)

	# 反复进出战斗场景的节点泄漏
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i in range(3):
		var tmp = await _spawn_game()
		await get_tree().process_frame
		await _free_game(tmp)
		await get_tree().process_frame
	await _wait(0.2)
	var after := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_ok(after - before < 200.0, "反复进出战斗场景节点数未暴涨",
		"before=%.0f after=%.0f" % [before, after])


# =============================================================================
# F. 自动战斗压测
# =============================================================================

func _suite_soak() -> void:
	print("\n---------- F. 自动战斗压测（30 秒游戏时间） ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "压测场景可实例化")
		return
	g.lives = 9999

	var elapsed := 0.0
	var place_attempts := 0
	while elapsed < 30.0 and is_instance_valid(g):
		await _wait(1.0)
		elapsed += 1.0
		if not is_instance_valid(g):
			break

		for c in g.get_children():
			if c is Sun and not c.collected:
				c.collect()
		for d in get_tree().get_nodes_in_group("brain_drops"):
			if is_instance_valid(d):
				d.collect()

		# 定期补阳光，保证压测期间持续布阵（模拟玩家收集）
		if int(elapsed) % 3 == 0:
			g.current_sun = mini(int(g.current_sun) + 400, int(g.max_sun))

		var grid = g.get("grid_manager")
		var hud = g.get("hud")
		if grid != null and hud != null and int(g.current_sun) >= 100:
			var free_cells: Array = []
			for cell in grid.cells:
				if not cell.is_occupied and cell.is_available:
					free_cells.append(cell)
			if free_cells.size() > 0:
				var cell = free_cells[randi() % free_cells.size()]
				var slot_i := -1
				for i in range(RunData.deck.size()):
					var pd = DataRegistry.get_plant(str(RunData.deck[i].get("plant_id", "")))
					if pd != null and int(g.current_sun) >= int(pd.sun_cost):
						slot_i = i
						break
				if slot_i >= 0:
					hud.selected_slot = slot_i
					g.try_place_selected_at(Vector2i(cell.grid_pos.x, cell.grid_pos.y), slot_i)
					place_attempts += 1

	print("  压测统计：游戏时长 %.0fs / 种植尝试 %d 次 / 僵尸击杀 %d / 当前波次 %d / 状态 %d" % [
		elapsed, place_attempts, int(RunData.total_zombies_killed),
		int(RunData.current_wave), int(g.game_state) if is_instance_valid(g) else -1,
	])
	_ok(elapsed >= 29.0, "压测跑满 30 秒")
	await _free_game(g)


func _suite_polish() -> void:
	print("\n---------- P. 交互手感和视觉修复专项 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "专项测试场景可实例化")
		return
	g.lives = 999
	var grid = g.get("grid_manager")
	var hud = g.get("hud")
	var tac = g.get("tactical_controller")
	var prev = g.get("placement_preview")
	var env = g.get("environment_controller")

	# 1. 植物卡冷却完成但阳光不足不闪烁亮起
	if hud != null and hud.plant_cards.size() > 0:
		var card: PlantCard = hud.plant_cards[0]
		card.set_affordable(false)
		card.set_cooldown(0.12)
		await _wait(0.24)
		_ok(not card.is_on_cooldown, "冷却计时结束标志清零")
		_ok(card._ready_tween == null and card.modulate.r < 0.70, "阳光不足时冷却完成不闪亮保持变暗", "r=%.2f" % card.modulate.r)
		card.set_affordable(true)
		_ok(card.modulate.r >= 0.98, "阳光充足后立即恢复可种植高亮")

	# 2. 手套工具鼠标跟随与禅境花园移位（且移位不触发阳光砖首次种植返还）
	g.current_sun = 2000
	hud.selected_slot = 0
	g.try_place_selected_at(Vector2i(0, 0), 0)
	await get_tree().process_frame
	tac.toggle_glove_mode()
	await get_tree().process_frame
	var gsp: Sprite2D = prev.get("_glove_sprite")
	var csp: Sprite2D = prev.get("_carried_sprite")
	_ok(gsp != null and gsp.visible and gsp.texture == GloveVisuals.get_open_texture(), "开启手套显示张开手套跟随图标")
	tac.handle_glove_click(Vector2i(0, 0))
	await get_tree().process_frame
	_ok(tac.picked_plant != null and csp != null and csp.visible and gsp.texture == GloveVisuals.get_grab_texture(), "拾取植物后切换抓握手套与手持植物")
	grid.get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	var sun_before_move: int = int(g.current_sun)
	tac.handle_glove_click(Vector2i(1, 2))
	await get_tree().process_frame
	_ok(grid.get_plant_at(2, 1) != null and grid.get_plant_at(0, 0) == null, "手套成功移位植物到阳光砖")
	_ok(int(g.current_sun) == sun_before_move, "手套移位不重复触发阳光砖首次返还")

	# 3. PvZ2 特殊砖块纹理区分 + 阳光砖/岩浆块机制 + 左侧长按速览卡
	var tex_set := {}
	var all_bricks_ok := TerrainTileVisuals.get_tile_texture(TerrainRule.TerrainType.GRASS) == null
	for tt in [
		TerrainRule.TerrainType.POWER_TILE,
		TerrainRule.TerrainType.SUN_TILE,
		TerrainRule.TerrainType.LAVA_TILE,
		TerrainRule.TerrainType.ICE,
		TerrainRule.TerrainType.WATER,
		TerrainRule.TerrainType.GRAVE,
	]:
		var tx := TerrainTileVisuals.get_tile_texture(tt)
		if tx == null or tex_set.has(tx):
			all_bricks_ok = false
		tex_set[tx] = true
	_ok(all_bricks_ok and tex_set.size() == 6, "6 种特殊地块均拥有独立 PvZ2 砖块贴图")

	grid.get_cell(4, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	var pea_pd = DataRegistry.get_plant("peashooter")
	var sun_before_tile: int = int(g.current_sun)
	var pea_cost: int = int(round(StatPipeline.get_plant_stat(pea_pd, "sun_cost", 1, TerrainRule.TerrainType.SUN_TILE)))
	g.try_place_selected_at(Vector2i(1, 4), 0)
	await get_tree().process_frame
	_ok(int(g.current_sun) == sun_before_tile - pea_cost + 25, "阳光砖首次种植返还 +25☀")
	var sf_pd = DataRegistry.get_plant("sunflower")
	_ok(StatPipeline.get_plant_stat(sf_pd, "sun_production", 1, TerrainRule.TerrainType.SUN_TILE) > StatPipeline.get_plant_stat(sf_pd, "sun_production", 1, TerrainRule.TerrainType.GRASS) * 1.30, "阳光砖提升产阳植物 +35% 产量")
	_ok(StatPipeline.get_plant_stat(pea_pd, "attack_damage", 1, TerrainRule.TerrainType.LAVA_TILE) > StatPipeline.get_plant_stat(pea_pd, "attack_damage", 1, TerrainRule.TerrainType.GRASS) * 1.10, "岩浆块提升伤害 +15%")
	_ok(StatPipeline.get_plant_stat(pea_pd, "max_health", 1, TerrainRule.TerrainType.LAVA_TILE) < StatPipeline.get_plant_stat(pea_pd, "max_health", 1, TerrainRule.TerrainType.GRASS) * 0.85, "岩浆块降低植物生命 20%")

	grid.get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var z_lava = zps.instantiate()
	z_lava.setup(DataRegistry.get_zombie("basic"))
	z_lava.row = 2
	z_lava.custom_speed_mult = 0.0
	z_lava.position = grid.grid_to_world(2, 6)
	g.add_child(z_lava)
	await get_tree().process_frame
	var lava_hp0: float = z_lava.current_health
	await _wait(0.75)
	_ok(is_instance_valid(z_lava) and z_lava.current_health < lava_hp0, "岩浆块持续灼烧经过僵尸")
	if is_instance_valid(z_lava):
		z_lava.queue_free()

	var inspected := bool(prev.trigger_terrain_inspect_at(Vector2i(6, 2)))
	_ok(inspected and hud.terrain_hint_panel.has_inspect_card() and hud.terrain_hint_panel.position.x < 100.0, "特殊地块长按可在左侧门廊展示简短信息卡")
	hud.release_terrain_brief_info()

	# 4. 大雾浓雾严格隐藏雾中僵尸与驱动驱散恢复
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var z_fog = zps.instantiate()
	z_fog.setup(DataRegistry.get_zombie("basic"))
	z_fog.row = 1
	z_fog.custom_speed_mult = 0.0
	z_fog.position = Vector2(1020.0, grid.grid_to_world(1, 7).y)
	g.add_child(z_fog)
	var z_clear = zps.instantiate()
	z_clear.setup(DataRegistry.get_zombie("basic"))
	z_clear.row = 1
	z_clear.custom_speed_mult = 0.0
	z_clear.position = Vector2(300.0, grid.grid_to_world(1, 1).y)
	g.add_child(z_clear)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(env.is_pos_hidden_in_fog(z_fog.position) and not z_fog.visible and z_fog.modulate.a <= 0.05, "大雾天气严格隐藏雾区内的僵尸")
	_ok(not env.is_pos_hidden_in_fog(z_clear.position) and z_clear.visible and z_clear.modulate.a >= 0.95, "大雾左侧明区的僵尸保持正常可见")
	env.dispel_fog(3.5)
	await _wait(0.35)
	_ok(z_fog.visible and z_fog.modulate.a > 0.5, "驱散迷雾后雾区僵尸恢复可见")

	await _free_game(g)


func _suite_spire_and_settlement() -> void:
	print("\n---------- S. 三幕爬塔与分层结算系统 ----------")
	# 1. 三幕配置递增曲线与独立布局
	var a1 := TowerActConfig.get_act(1)
	var a2 := TowerActConfig.get_act(2)
	var a3 := TowerActConfig.get_act(3)
	_ok(float(a1["hp_mult"]) < float(a2["hp_mult"]) and float(a2["hp_mult"]) < float(a3["hp_mult"]), "第 I->II->III 幕僵尸生命倍率递进")
	_ok(float(a1["budget_mult"]) < float(a2["budget_mult"]) and float(a2["budget_mult"]) < float(a3["budget_mult"]), "第 I->II->III 幕出怪预算倍率递进")
	_ok(str(a1["boss_id"]) == "pansidong_queen" and str(a2["boss_id"]) == "baiguling_banner" and str(a3["boss_id"]) == "baiguling_lord", "三幕配置各自独立的阶段/终极首领")

	for act_i in [1, 2, 3]:
		var m := MapGenerator.generate_run_map("day_frontyard", 100 + act_i, "normal", act_i)
		_ok(m.size() == MapGenerator.TOTAL_STEPS + 1, "第 %d 幕路线图共 %d 列" % [act_i, MapGenerator.TOTAL_STEPS + 1])
		var boss_n: MapNode = m[m.size() - 1][0]
		_ok(boss_n.act_index == act_i and boss_n.node_type == MapNode.NodeType.BOSS and boss_n.wave_num == act_i * MapGenerator.TOTAL_STEPS, "第 %d 幕首领节点层数与幕索引正确" % act_i)

	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g != null:
		var grid = g.get("grid_manager")
		grid.apply_terrain_preset("frost_basin", {"id": "calm"})
		_ok(_count_terrain(grid, TerrainRule.TerrainType.ICE) >= 10 and _count_terrain(grid, TerrainRule.TerrainType.LAVA_TILE) >= 2, "Act2 冰火盆地布局生成冰面与岩浆块")
		grid.apply_terrain_preset("cursed_crypt", {"id": "calm"})
		_ok(_count_terrain(grid, TerrainRule.TerrainType.GRAVE) >= 4 and _count_terrain(grid, TerrainRule.TerrainType.LAVA_TILE) >= 2, "Act3 诅咒墓阵布局生成墓碑与岩浆块")
		await _free_game(g)

	# 2. 跨幕阶段首领结算、圣物 3 选 1、晋升 Act 2/3 与存档兼容
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	var layers1: Array = RunData.current_map["layers"]
	var boss1: MapNode = layers1[layers1.size() - 1][0]
	RunData.select_pending_node(boss1)
	var is_final1 := TowerActConfig.finalize_battle_settlement(RunData, 4, 150)
	_ok(not is_final1 and RunData.act_boss_pending_advance and bool(RunData.last_wave_settlement.get("act_boss_cleared", false)), "击败 Act 1 阶段首领进入圣物3选1晋升流程而非直接结束")

	var dmg_before := float(RunData.stats["damage_pct"])
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.35)
	var shop = get_tree().current_scene
	var overlay = shop.get("_settlement_overlay") as BattleSettlementOverlay
	_ok(overlay != null and overlay.visible and overlay.is_act_boss_mode, "进入商店自动弹出阶段首领战后结算面板")
	var relic_btns: Array = overlay.get("_relic_buttons")
	_ok(relic_btns.size() == 3, "阶段首领战利品渲染 3 件可选传奇圣物", "实际 %d" % relic_btns.size())
	if relic_btns.size() > 0:
		(relic_btns[0] as Button).pressed.emit()
		await get_tree().process_frame
	_ok(RunData.boss_relics.size() == 1 and RunData.acquired_buff_log.size() >= 1, "点击圣物卡片写入圣物列表与增益轨迹")
	var dmg_after := float(RunData.stats["damage_pct"])
	_ok(dmg_after >= dmg_before, "首领圣物数值已应用")
	shop.call("_on_act_advance_requested")
	await _wait(0.35)
	_ok(RunData.current_act == 2 and (1 in RunData.cleared_acts) and not RunData.act_boss_pending_advance, "晋升至第 II 幕并记录第 I 幕通关")
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame

	# 存档读档恢复多幕状态与圣物
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	var r_id := str(RunData.boss_relics[0]) if RunData.boss_relics.size() > 0 else ""
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	_ok(RunData.current_act == 2 and (1 in RunData.cleared_acts) and (r_id == "" or r_id in RunData.boss_relics), "读档完整恢复 current_act、cleared_acts 与 boss_relics")
	RunSaveService.clear_save()

	# 3. 胜利与失败终局总结面板（含暂停态、爬塔进度条与战败复盘）
	RunData.advance_to_next_act()
	var expected_floors := TowerActConfig.TOTAL_ACTS * TowerActConfig.LAYERS_PER_ACT
	_ok(RunData.current_act == 3 and RunData.get_total_floors() == expected_floors, "推进至第 III 幕且总层数显示 %d 层" % expected_floors)
	RunData.last_defeat_context = TowerActConfig.capture_defeat_context(RunData)
	var go_ps: PackedScene = load("res://scenes/ui/game_over.tscn")
	var go_win := go_ps.instantiate() as GameOverUI
	go_win.victory = true
	get_tree().root.add_child(go_win)
	await get_tree().process_frame
	var s_win := go_win.get_node_or_null("SummaryRoot")
	_ok(s_win != null and s_win.get_node_or_null("DeckSummarySection") != null and go_win.get_node_or_null("ViewReportButton") != null and s_win.get_node_or_null("SpireProgressHost") == null, "胜利终局界面构建极简成果首屏与战报入口")
	go_win.queue_free()
	await get_tree().process_frame

	get_tree().paused = true
	var go_lose := go_ps.instantiate() as GameOverUI
	go_lose.victory = false
	get_tree().root.add_child(go_lose)
	await get_tree().process_frame
	var s_lose := go_lose.get_node_or_null("SummaryRoot")
	var rep_lose := go_lose.open_report_modal()
	await get_tree().process_frame
	var rep_ok := rep_lose != null and rep_lose.find_child("DefeatReviewSection", true, false) != null and rep_lose.find_child("SpireProgressHost", true, false) != null
	_ok(s_lose != null and s_lose.get_node_or_null("DeckSummarySection") != null and rep_ok, "失败终局界面在暂停态下正常构建极简首屏及战报内复盘建议区")
	get_tree().paused = false
	go_lose.queue_free()
	await get_tree().process_frame


# =============================================================================
# =============================================================================
# O. 音频系统与植物/僵尸受损状态视觉
# =============================================================================

func _suite_audio_and_damage_visuals() -> void:
	print("\n--- [O] 音频系统与植物/僵尸受损视觉 ---")
	var am := Sfx.get_manager()
	_ok(am != null and am.process_mode == Node.PROCESS_MODE_ALWAYS, "AudioManager 自动加载就绪且暂停期间保持运行")

	var all_sfx_ok := true
	for sid: String in AudioSynth.get_all_sfx_ids():
		var w := AudioSynth.get_sfx(sid)
		if w == null or w.data.is_empty():
			all_sfx_ok = false
			break
	_ok(all_sfx_ok, "AudioSynth 为全部 %d 种音效生成有效 16-bit PCM WAV" % AudioSynth.get_all_sfx_ids().size())

	var all_bgm_ok := true
	var bgm_ids: Array = am.call("get_all_bgm_ids") if am != null else []
	for bid: String in bgm_ids:
		var src := str(am.call("resolve_bgm_source", bid))
		var st := am.call("_load_bgm_stream", bid) as AudioStream
		var is_loop := (st is AudioStreamWAV and (st as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD) or ("loop" in st and bool(st.get("loop")))
		if not src.begins_with("external:res://assets/audio/bgm/") or st == null or st.get_length() <= 5.0 or not is_loop:
			all_bgm_ok = false
			break
	var all_jingle_ok := true
	var jingle_ids: Array = am.call("get_all_jingle_ids") if am != null else []
	for jid: String in jingle_ids:
		var jsrc := str(am.call("resolve_bgm_source", jid))
		var jst := am.call("_load_jingle_stream", jid) as AudioStream
		var j_noloop := (jst is AudioStreamWAV and (jst as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED) or ("loop" in jst and not bool(jst.get("loop")))
		if not jsrc.begins_with("external:res://assets/audio/bgm/") or jst == null or jst.get_length() <= 1.0 or not j_noloop:
			all_jingle_ok = false
			break
	_ok(not bgm_ids.is_empty() and all_bgm_ok and not jingle_ids.is_empty() and all_jingle_ok,
		"AudioManager 加载全部 %d 首原版循环 BGM 与 %d 段非循环胜负乐段" % [bgm_ids.size(), jingle_ids.size()])

	var orig_bgm := SaveService.get_audio_bgm_volume()
	var orig_sfx := SaveService.get_audio_sfx_volume()
	var orig_mute := SaveService.is_audio_muted()
	Sfx.set_volumes(0.45, 0.65, true)
	_ok(is_equal_approx(SaveService.get_audio_bgm_volume(), 0.45) and is_equal_approx(SaveService.get_audio_sfx_volume(), 0.65) and SaveService.is_audio_muted(),
		"音频音量与静音配置可持久化写入 SaveService")
	Sfx.set_volumes(orig_bgm, orig_sfx, orig_mute)

	if am != null:
		var all_ext_sfx := true
		for sid: String in AudioSynth.get_all_sfx_ids():
			if not str(am.call("resolve_sfx_source", sid)).begins_with("external:res://assets/audio/sfx/"):
				all_ext_sfx = false
				break
		var extra_sfx_ids := ["huge_wave", "final_wave", "fume_shoot", "chomper_bite", "potato_boom", "blover_wind", "magnet_pull", "pole_vault", "dancer_summon", "thunder_strike", "watering", "fertilizer", "bugspray", "lob_throw", "melon_impact", "squash_hmm", "gargantuar_thump", "squash_splash", "chomper_gulp", "grave_button", "paper_flip", "loading_flower", "button_click", "pool_cleaner", "water_enter", "heavy_groan", "garlic_yuck", "shop_open", "shop_close", "dave_short", "boss_explosion", "boss_boulder", "boss_hydraulic", "boss_charge", "boss_siren", "plant_grow", "evil_laugh"]
		_ok(Squash.resolve_impact_sfx(1, false) == "gargantuar_thump" and Squash.resolve_impact_sfx(0, false) == "gargantuar_thump" and Squash.resolve_impact_sfx(1, true) == "gargantuar_thump" and Squash.resolve_impact_sfx(0, true) == "squash_splash", "窝瓜砸地用 gargantuar_thump，泳道未砸中落水用 squash_splash")
		for esid: String in extra_sfx_ids:
			if not str(am.call("resolve_sfx_source", esid)).begins_with("external:res://assets/audio/sfx/"):
				all_ext_sfx = false
				break
		_ok(all_ext_sfx and str(am.call("resolve_sfx_source", "__unknown_sfx__")) == "synth" and str(am.call("resolve_bgm_source", "act_1")) == "external:res://assets/audio/bgm/act_1.ogg",
			"全部 %d+%d 项游戏音效解析为外部音频资源（未知回退 synth）" % [AudioSynth.get_all_sfx_ids().size(), extra_sfx_ids.size()])
	Sfx.bgm("act_1", 0.0)
	Sfx.play("shoot_pea", 0.05)
	var wd := NodeWaveDirector.new()
	wd.batches = [[{"id": "basic"}], [{"id": "basic"}]]
	wd.total_waves = 2
	wd.sub_index = 0
	var jp := am.get("_jingle_player") as AudioStreamPlayer if am != null else null
	var has_next_wave := wd.on_cleared()
	_ok(has_next_wave and (jp == null or not jp.playing) and am != null and str(am.get("current_bgm_id")) == "act_1",
		"中间小波清场继续下一波，不误播结算胜利乐段且保持战斗 BGM")
	wd.free()
	Sfx.jingle("victory")
	_ok(am != null and str(am.get("current_bgm_id")) == "act_1" and jp != null and jp.playing, "Sfx 门面播放 BGM/SFX/Jingle 无报错")

	# 测试普通植物三段受损叠加层与治疗回退
	var pea_ps: PackedScene = load("res://scenes/plants/peashooter.tscn")
	var pea := pea_ps.instantiate() as PlantBase
	pea.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	get_tree().root.add_child(pea)
	await get_tree().process_frame
	_ok(pea.damage_stage == 0, "豌豆射手满血初始 damage_stage == 0")
	pea.take_damage(pea.max_effective_health * 0.45)
	var pea_ex := pea.get_node_or_null("ExpressionOverlay") as Sprite2D
	_ok(pea.damage_stage == 1 and (pea_ex == null or not pea_ex.visible)
		and pea.tint_comp.has_factor("damage") and pea.anim_sprite.rotation < 0.0,
		"豌豆射手血量 <66%% 时仅本体蔫萎变暗、无头顶图标")
	pea.take_damage(pea.max_effective_health * 0.30)
	pea_ex = pea.get_node_or_null("ExpressionOverlay") as Sprite2D
	_ok(pea.damage_stage == 2 and (pea_ex == null or not pea_ex.visible)
		and pea.anim_sprite.rotation < PlantDamageFx.WILT_ROT_LIGHT,
		"豌豆射手血量 <33%% 时加深蔫萎变暗、仍无头顶碎心图标")
	pea.set_meta("want_fert", true)
	PlantNeedBubble.sync_bubble(pea)
	var pea_nb := pea.get_node_or_null("NeedBubble") as Node2D
	_ok((pea_nb == null or not pea_nb.visible) and pea.tint_comp.has_factor("zen_need"),
		"融合版风格：待施肥不弹白气泡，改用柔和变色提示")
	pea.set_eco_status("waterlogged")
	pea_nb = pea.get_node_or_null("NeedBubble") as Node2D
	_ok((pea_nb == null or not pea_nb.visible) and pea.tint_comp.has_factor("eco") and (pea._eco_badge == null or not pea._eco_badge.visible),
		"融合版风格：生态异常不挂圆章与气泡，改用本体语义染色")
	pea.set_eco_status("")
	pea.set_meta("want_fert", false)
	PlantNeedBubble.sync_bubble(pea)
	_ok(not pea.tint_comp.has_factor("zen_need") and not pea.tint_comp.has_factor("eco"),
		"状态解除后植物变色因子干净清除")
	pea.current_health = pea.max_effective_health
	pea.refresh_damage_visuals()
	_ok(pea.damage_stage == 0 and (pea_ex == null or not pea_ex.visible)
		and not pea.tint_comp.has_factor("damage") and is_zero_approx(pea.anim_sprite.rotation),
		"豌豆射手恢复满血后受伤角标隐藏且本体倾角/染色归零")
	pea.queue_free()
	await get_tree().process_frame

	# 测试坚果墙三段受损帧 + 回血恢复 idle
	var nut_ps: PackedScene = load("res://scenes/plants/wallnut.tscn")
	var nut := nut_ps.instantiate() as WallNut
	nut.setup(DataRegistry.get_plant("wallnut"), 4, 0, 0)
	get_tree().root.add_child(nut)
	await get_tree().process_frame
	nut.take_damage(nut.max_effective_health * 0.45)
	_ok(nut.damage_stage == 1 and nut.anim_sprite.animation == "cracked1", "坚果墙 <66%% 血量切换 cracked1")
	nut.take_damage(nut.max_effective_health * 0.30)
	_ok(nut.damage_stage == 2 and nut.anim_sprite.animation == "cracked2", "坚果墙 <33%% 血量切换 cracked2")
	nut.current_health = nut.max_effective_health
	nut._update_damage_appearance()
	_ok(nut.damage_stage == 0 and not nut.damage_stage_1 and not nut.damage_stage_2 and nut.anim_sprite.animation == "idle",
		"坚果墙回血后恢复 idle 完好帧")
	nut.queue_free()
	await get_tree().process_frame

	# 测试路障/铁桶护甲原生帧动画破损、材质命中音与原生断臂
	var c_ps: PackedScene = load("res://scenes/zombies/cone.tscn")
	var zc := c_ps.instantiate() as ZombieBase
	zc.position = Vector2(900, 300)
	zc.setup(DataRegistry.get_zombie("cone"))
	get_tree().root.add_child(zc)
	await get_tree().process_frame
	_ok(zc.anim_sprite != null and zc.anim_sprite.animation == "walk", "路障僵尸初始播放完好 walk 动画")
	zc.take_damage(zc.zombie_data.armor_health * 0.45)
	var c_ov := zc.get_node_or_null("DamageOverlay") as Sprite2D
	_ok(zc.armor_damage_stage == 1 and zc.anim_sprite.animation == "walk_dmg1" and (c_ov == null or not c_ov.visible),
		"路障僵尸护甲 <66%% 切换原生 walk_dmg1 且无错位叠加层")
	zc.take_damage(zc.zombie_data.armor_health * 0.35)
	_ok(zc.armor_damage_stage == 2 and zc.anim_sprite.animation == "walk_dmg2" and (c_ov == null or not c_ov.visible),
		"路障僵尸护甲 <33%% 切换原生 walk_dmg2 且无错位叠加层")
	zc.take_damage(zc.zombie_data.armor_health * 0.25)
	_ok(zc.armor_broken and zc.armor_damage_stage == 3 and zc.anim_sprite.animation == "walk",
		"路障击碎后无缝切回普通僵尸 walk 动画")
	zc.queue_free()
	await get_tree().process_frame

	var b_ps: PackedScene = load("res://scenes/zombies/bucket.tscn")
	var zb := b_ps.instantiate() as ZombieBase
	zb.position = Vector2(900, 300)
	zb.setup(DataRegistry.get_zombie("bucket"))
	get_tree().root.add_child(zb)
	await get_tree().process_frame
	_ok(ZombieDamageVisuals.get_hit_sfx_id(zb, "normal") == "hit_metal", "铁桶僵尸有甲时判定金属敲击音 hit_metal")
	zb.take_damage(zb.zombie_data.armor_health * 0.45)
	var z_ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	_ok(zb.armor_damage_stage == 1 and zb.anim_sprite.animation == "walk_dmg1" and (z_ov == null or not z_ov.visible),
		"铁桶僵尸护甲 <66%% 切换原生 walk_dmg1 且无错位叠加层")
	zb.take_damage(zb.zombie_data.armor_health * 0.35)
	_ok(zb.armor_damage_stage == 2 and zb.anim_sprite.animation == "walk_dmg2" and (z_ov == null or not z_ov.visible),
		"铁桶僵尸护甲 <33%% 切换原生 walk_dmg2 且无错位叠加层")
	zb.take_damage(zb.zombie_data.armor_health * 0.205)
	_ok(zb.armor_broken and zb.armor_damage_stage == 3 and (z_ov == null or not z_ov.visible) and ZombieDamageVisuals.get_hit_sfx_id(zb, "normal") == "hit_flesh",
		"铁桶击碎后无残留叠加层并切换肉体命中音")
	zb.take_damage(zb.current_health * 0.55)
	var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
	_ok(zb.arm_dropped and zb.anim_sprite.animation == "walk_armless" and (wound == null or not wound.visible),
		"僵尸半血切换原生 walk_armless 断臂动画且无代码红块叠加")
	zb.queue_free()
	await get_tree().process_frame

	# 测试宝藏雪人原版精灵图与断肢原生贴图
	var y_ps: PackedScene = load("res://scenes/zombies/yeti_treasure.tscn")
	var yeti := y_ps.instantiate() as YetiTreasure
	yeti.position = Vector2(900, 300)
	yeti.setup(DataRegistry.get_zombie("yeti_treasure"))
	get_tree().root.add_child(yeti)
	await get_tree().process_frame
	var crest := yeti.get_node_or_null("YetiCrest") as Sprite2D
	var has_yeti_vis := yeti.anim_sprite != null and yeti.anim_sprite.sprite_frames != null and yeti.anim_sprite.sprite_frames.has_animation("walk_armless") and (crest == null or not crest.visible)
	_ok(has_yeti_vis and ZombieDamageVisuals.get_part_texture("arm_debris") != null and ZombieDamageVisuals.get_part_texture("head_debris") != null,
		"宝藏雪人使用原版精灵图集且断臂/掉头原生贴图就绪")
	yeti.queue_free()
	await get_tree().process_frame


# =============================================================================
# P. 六大流派核心循环、协同联动、RNG 引导与平衡性
# =============================================================================

func _suite_build_archetypes() -> void:
	print("\n--- [P] 六大肉鸽流派循环与协同联动 ---")
	_ok(BuildArchetypeService.ARCHETYPES.size() == 6 and DataRegistry.get_all_items().size() >= 20,
		"已配置 6 大独立肉鸽流派及 >=20 件饰品", "items=%d" % DataRegistry.get_all_items().size())

	# 1. 控制流：黄油定身、Boss 抗连晕、受控易伤、地刺协同与死亡碎冰爆裂
	RunData.start_brotato_run("frost_gunner", "day_frontyard")
	RunData.add_item("butter_jar")
	RunData.add_item("shatter_prism")
	BuildCombatEngine.reset_wave_counters()
	var c_prof := BuildArchetypeService.get_active_profile(RunData)
	_ok(float(c_prof["butter_chance"]) >= 0.30 and float(c_prof["shatter_dmg"]) >= 75.0,
		"控制流聚合黄油定身概率与碎冰爆裂伤害")

	var z_ps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var z_ctrl := z_ps.instantiate() as ZombieBase
	z_ctrl.position = Vector2(900, 300)
	z_ctrl.setup(DataRegistry.get_zombie("basic"))
	var z_adj := z_ps.instantiate() as ZombieBase
	z_adj.position = Vector2(945, 300); z_adj.custom_hp_mult = 2.0
	z_adj.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_ctrl)
	get_tree().root.add_child(z_adj)
	await get_tree().process_frame

	var x_before := z_ctrl.position.x
	var stunned := z_ctrl.apply_stun(1.8, "butter")
	var butter_ov := z_ctrl.get_node_or_null("ButterOverlay") as Sprite2D
	_ok(stunned and z_ctrl.is_stunned and butter_ov != null and butter_ov.visible, "黄油定身激活 is_stunned 与 ButterOverlay")
	var z_ice := z_ps.instantiate() as ZombieBase
	z_ice.position = Vector2(980, 300)
	z_ice.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_ice)
	await get_tree().process_frame
	var iced := z_ice.apply_stun(1.8, "ice_shroom")
	var ice_ov := z_ice.get_node_or_null("IceOverlay") as Sprite2D
	var ice_butter := z_ice.get_node_or_null("ButterOverlay") as Sprite2D
	_ok(iced and ice_ov != null and ice_ov.visible and (ice_butter == null or not ice_butter.visible) and z_ice.anim_sprite.modulate.b > z_ice.anim_sprite.modulate.r and z_ice.anim_sprite.speed_scale == 0.0,
		"寒冰菇冰冻显示结冰 IceOverlay 与蓝霜着色而非黄油")
	BuildCombatEngine.tick_zombie_stun(z_ice, 2.5)
	var ice_cleared := not z_ice.is_stunned and not ice_ov.visible
	z_ice.stun_immune_timer = 0.0
	var butter_after := z_ice.apply_stun(1.0, "butter")
	var ice_butter2 := z_ice.get_node_or_null("ButterOverlay") as Sprite2D
	_ok(ice_cleared and butter_after and not ice_ov.visible and ice_butter2 != null and ice_butter2.visible,
		"冰冻结束隐藏冰块，后续黄油定身正确切回 ButterOverlay")
	z_ice.queue_free()
	await _wait(0.25)
	_ok(absf(z_ctrl.position.x - x_before) < 1.0, "定身期间僵尸完全停止前进", "dx=%.2f" % absf(z_ctrl.position.x - x_before))
	_ok(not z_ctrl.apply_stun(1.5, "butter"), "定身保护窗阻止对同一目标无限连晕")
	_ok(BuildCombatEngine.get_cc_damage_mult(z_ctrl, true) > BuildCombatEngine.get_cc_damage_mult(z_ctrl, false) and BuildCombatEngine.get_cc_damage_mult(z_ctrl, false) > 1.35,
		"受控僵尸触发易伤且地刺获得额外联动增伤")

	var adj_hp0 := z_adj.current_health
	z_ctrl.take_damage(z_ctrl.current_health + 50.0, "ice")
	_ok(z_adj.current_health < adj_hp0 and z_adj.is_slowed, "受控僵尸死亡触发碎冰棱镜溅射伤害与减速")
	z_adj.queue_free()

	var z_boss := z_ps.instantiate() as ZombieBase
	z_boss.position = Vector2(900, 300); z_boss.is_boss = true
	z_boss.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_boss)
	await get_tree().process_frame
	z_boss.apply_stun(2.0, "butter")
	_ok(z_boss.stun_timer < 1.2 and z_boss.stun_immune_timer > 3.5, "Boss 享有定身缩时与长免疫保护")
	z_boss.queue_free()
	await get_tree().process_frame

	# 2. 灰烬流：灰烬冷却压缩(>=4s保底)、击杀返阳、主动缩减冷却与模仿者继承
	RunData.start_brotato_run("pyro_trapper", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 1, true)
	RunData.add_item("ash_hourglass")
	RunData.add_item("phoenix_fuse")
	var ch_pd := DataRegistry.get_plant("cherry_bomb")
	var ash_cd := StatPipeline.get_plant_stat(ch_pd, "cooldown_time", 1)
	_ok(ash_cd < ch_pd.cooldown_time * 0.70 and ash_cd >= 4.0, "灰烬流显著压缩灰烬冷却并遵守 4s 下限", "cd=%.1f" % ash_cd)
	RunData.start_brotato_run("pyro_trapper", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 1, true)
	RunData.add_plant_card("imitater", 1, true)
	if not RunData.battle_loadout.has("cherry_bomb"):
		RunData.set_battle_loadout(["peashooter", "sunflower", "cherry_bomb", "imitater"])
	var gm_ash := await _spawn_game()
	if gm_ash != null:
		gm_ash.lives = 99
		var sun_before := int(gm_ash.current_sun)
		var hud_ash: Node = gm_ash.get("hud") as Node
		var cards_ash: Array = hud_ash.get("plant_cards") if hud_ash else []
		var ch_idx := -1
		for ci: int in range(cards_ash.size()):
			var pc := cards_ash[ci] as PlantCard
			if pc != null and pc.plant_data != null and pc.plant_data.plant_id == "cherry_bomb":
				ch_idx = ci; break
		if ch_idx >= 0:
			hud_ash.call("start_card_cooldown", ch_idx, 16.0)
			BuildCombatEngine.on_ash_detonate(null, gm_ash, 4, "area", 100.0, 150.0)
			await get_tree().process_frame
			var rem_cd := float((cards_ash[ch_idx] as PlantCard).cooldown_remaining)
			_ok(int(gm_ash.current_sun) > sun_before and rem_cd < 15.0,
				"灰烬流击杀返还阳光并主动缩减灰烬卡槽冷却", "sun %d->%d cd %.1f" % [sun_before, int(gm_ash.current_sun), rem_cd])
		await _free_game(gm_ash)

	# 3. 堡垒流：荆棘生命反伤 + 蓄能震荡自愈
	RunData.start_brotato_run("iron_fort", "day_frontyard")
	RunData.add_item("aegis_resonator")
	var nut_ps: PackedScene = load("res://scenes/plants/wallnut.tscn")
	var nut := nut_ps.instantiate() as WallNut
	nut.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	nut.position = Vector2(500, 300)
	var z_att := z_ps.instantiate() as ZombieBase
	z_att.position = Vector2(540, 300); z_att.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(nut); get_tree().root.add_child(z_att)
	await get_tree().process_frame
	var att_hp0 := z_att.current_health
	var shock_threshold: float = maxf(220.0, nut.max_effective_health * 0.18)
	nut.take_damage(shock_threshold, z_att)
	var healed: float = nut.current_health - (nut.max_effective_health - shock_threshold)
	_ok(z_att.current_health < att_hp0 and is_equal_approx(healed, nut.max_effective_health * 0.05),
		"堡垒流受击触发百分比生命反伤与铁壁震荡自愈")
	nut.queue_free(); z_att.queue_free()
	await get_tree().process_frame

	# 4. 弹幕流：额外齐射与暴击弹射聚合
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_item("ricochet_pod")
	var b_prof := BuildArchetypeService.get_active_profile(RunData)
	_ok(float(b_prof["extra_shot_chance"]) >= 0.27 and float(b_prof["crit_ricochet"]) >= 0.44,
		"弹幕流激活额外齐射概率与暴击弹射系数")

	# 5. 阳能流：结转上限提高、存阳实时增伤与拾阳天罚
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	RunData.add_item("solar_capacitor")
	_ok(BuildArchetypeService.get_carryover_sun_cap(RunData) >= 95, "阳能流余阳结转上限提升至 95")
	var gm_sol := await _spawn_game()
	if gm_sol != null:
		gm_sol.lives = 99
		gm_sol.current_sun = 500
		var live_m := BuildCombatEngine.get_live_damage_mult(RunData)
		var z_sol := z_ps.instantiate() as ZombieBase
		z_sol.position = Vector2(900, 300); z_sol.setup(DataRegistry.get_zombie("basic"))
		gm_sol.add_child(z_sol)
		await get_tree().process_frame
		BuildCombatOffense.reset_wave_state()
		var sh0 := z_sol.current_health
		for _i: int in range(5):
			BuildCombatEngine.on_sun_collected(gm_sol, 25)
		_ok(live_m > 1.25 and z_sol.current_health < sh0, "阳能流高阳光实时增伤且拾阳劈落天罚光束")
		await _free_game(gm_sol)

	# 6. 菌潮流：孢子斩杀低血普通僵尸且不秒杀 Boss
	RunData.start_brotato_run("night_shroomer", "day_frontyard")
	RunData.add_item("mycelium_network")
	var z_low := z_ps.instantiate() as ZombieBase
	z_low.position = Vector2(900, 300); z_low.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_low)
	await get_tree().process_frame
	z_low.current_health = z_low.zombie_data.max_health * 0.15
	BuildCombatEngine.try_spore_execute(z_low, get_tree().root)
	_ok(not z_low.is_active, "菌潮流孢子斩杀直接处决残血普通僵尸")
	if is_instance_valid(z_low): z_low.queue_free()

	# 7. 随机成型引导、流派切换识别与变异芯片存档持久化
	var lv_choices := ShopService.roll_level_up_choices(4, 3, 2)
	var mut_cnt := 0
	for lc: Dictionary in lv_choices:
		if str(lc.get("kind", "")) in ["mutator", "duo"]: mut_cnt += 1
	_ok(mut_cnt >= 2, "大脑升级 4 选 1 稳定包含两项构筑用途", "mut=%d" % mut_cnt)

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 2, true)
	RunData.add_plant_card("jalapeno", 2, true)
	RunData.add_item("ash_hourglass")
	var det := BuildArchetypeService.detect_archetype(RunData)
	_ok(str(det["primary_id"]) == "ash", "局内抓取灰烬核心卡与饰品可动态转型识别为灰烬流", str(det["primary_id"]))

	BuildArchetypeService.apply_mutator_chip(RunData, BuildArchetypeService.BUILD_CHIPS[0])
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	_ok(int(RunData.run_upgrades.get("chip_butter_coat", 0)) == 1, "读档完整恢复流派变异芯片 run_upgrades")
	RunSaveService.clear_save()
# =============================================================================
# T. 新特性专项（特殊僵尸 / 词缀 / 12卡槽选卡 / 原版掉臂掉头）
# =============================================================================

func _suite_new_features() -> void:
	print("\n---------- T. 特殊僵尸、12卡槽选卡与原版断肢死亡 ----------")
	# 1. 更长关卡与后期强度递增
	var th := DataRegistry.get_theme("day_frontyard")
	var rng_b := RandomNumberGenerator.new(); rng_b.seed = 99
	var early_n := MapNode.new(); early_n.node_type = MapNode.NodeType.BATTLE; early_n.col = 1
	MapEncounterBuilder.populate_node_blueprint(early_n, th, rng_b, "normal", 1)
	var late_n := MapNode.new(); late_n.node_type = MapNode.NodeType.BOSS; late_n.col = MapGenerator.TOTAL_STEPS
	MapEncounterBuilder.populate_node_blueprint(late_n, th, rng_b, "normal", 3)
	_ok(early_n.sub_waves >= 3, "第1层单关小波数 >= 3", "sub_waves=%d" % early_n.sub_waves)
	_ok(late_n.sub_waves >= 7 and late_n.spawn_entries.size() > early_n.spawn_entries.size() * 2, "第III幕首领关更长更密集", "sub=%d cnt=%d" % [late_n.sub_waves, late_n.spawn_entries.size()])

	# 2. 原版 PvZ 掉臂、破损防具、掉头、倒地、化灰动画帧
	for zid in ["basic", "newspaper", "polevault", "screendoor", "football", "jackinthebox"]:
		var df := ZombieVisualAssets.get_death_frames(zid)
		_ok(df.has_animation("lost_head_walk") and df.has_animation("die") and df.has_animation("boom_die"), "僵尸 %s 加载原版无头/倒地/化灰动画" % zid)
	var fx_layer := Node2D.new()
	add_child(fx_layer)
	ZombieDeathFX.spawn_arm_drop(fx_layer, Vector2(200, 200), Color.WHITE, "basic", Vector2.ONE)
	ZombieDeathFX.spawn_armor_pop(fx_layer, Vector2(240, 200), "screendoor", Color.WHITE, Vector2.ONE)
	ZombieDeathFX.spawn_normal_death(fx_layer, Vector2(300, 200), null, Color.WHITE, Vector2.ONE, false, "basic", false)
	ZombieDeathFX.spawn_ash_death(fx_layer, Vector2(360, 200), null, Vector2.ONE, "basic")
	await get_tree().process_frame
	var has_arm_part := false; var has_head_anim := false; var has_boom_anim := false
	for ch in fx_layer.get_children():
		var pts = ch.get("parts")
		if pts is Array and not (pts as Array).is_empty():
			var ptex: Texture2D = ((pts as Array)[0] as Dictionary).get("tex", null)
			if ptex != null and str(ptex.resource_path).contains("zombie_arm.png"): has_arm_part = true
		if ch is AnimatedSprite2D:
			if (ch as AnimatedSprite2D).animation == "head_drop": has_head_anim = true
			elif (ch as AnimatedSprite2D).animation == "boom_die": has_boom_anim = true
	_ok(has_arm_part and has_head_anim and has_boom_anim, "ZombieDeathFX 全程使用原版 PvZ 断臂/掉头/化灰素材")
	fx_layer.queue_free()

	# 3. 4种特殊僵尸机制 + 僵尸词缀 + 12卡槽不重叠布局
	RunData.start_brotato_run("gardener", "day_frontyard")
	for pid_add in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"]:
		RunData.add_plant_card(pid_add, 1, true)
	RunData.add_card_slots(6)
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"])
	_ok(RunData.get_battle_deck().size() == 12, "12 格出战卡槽满编生效")

	var chooser := SeedChooserOverlay.open_for_node(self, late_n, Callable(), true)
	await get_tree().process_frame
	_ok(chooser != null and chooser._bank_box.get_child_count() == 12, "原版选卡界面正确渲染 12 个出战卡槽")
	chooser._selected = ["peashooter", "sunflower"]
	chooser._refresh_all()
	_ok(not chooser._rock_btn.disabled and chooser._selected.size() == 2 and chooser._bank_box.get_child_count() == 12 and chooser.find_child("SeedBankBar", true, false) != null, "允许自由少选植物，多余卡槽留空仍可直接开战")
	chooser.queue_free()
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut"])
	_ok(RunData.get_battle_deck().size() == 3, "12 卡槽下仅选 3 张出战，其余 9 格可不使用")
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"])

	var gm := await _spawn_game()
	if gm != null:
		gm.lives = 999; gm.current_sun = 5000
		await get_tree().process_frame
		var hud = gm.get("hud")
		var tac_bar = hud.get("tactical_bar") as Control
		var gold_p = hud.get("_gold_panel") as Control
		_ok(hud.plant_cards.size() == 12, "战斗 HUD 正确显示 12 张植物卡")
		var vp_h := maxf(720.0, hud.get_viewport().get_visible_rect().size.y)
		_ok(tac_bar != null and tac_bar.position.x < 80.0 and hud.shovel_button.offset_left < 80.0 and hud.shovel_button.offset_top >= hud.seed_bank_panel.offset_bottom and gold_p != null and (hud.seed_bank_panel.offset_right <= gold_p.position.x), "12 卡满槽时全部工具垂直停靠左侧且顶部卡槽与金币面板无重叠", "tac_x=%.1f shv_x=%.1f shv_y=%.1f sb_r=%.1f gold_l=%.1f" % [tac_bar.position.x if tac_bar else -1.0, hud.shovel_button.offset_left, hud.shovel_button.offset_top, hud.seed_bank_panel.offset_right, gold_p.position.x])
		var spd_hud := hud as HUD
		var spd_btn := spd_hud.speed_button if spd_hud != null else null
		var spd_badge := spd_btn.get_node_or_null("SpeedBadge") as Label if spd_btn != null else null
		var spd_layout_ok: bool = spd_btn != null and spd_btn.offset_left >= spd_hud.lives_panel.offset_right and spd_btn.offset_right <= spd_hud.pause_button.offset_left and (not spd_hud.brain_hud_panel.visible) and (spd_hud.lives_panel.offset_right - spd_hud.lives_panel.offset_left >= 88.0) and (spd_hud.lives_panel.offset_left >= gold_p.position.x + gold_p.size.x) and (not ("♥" in spd_hud.lives_label.text))
		GameSpeedHelper.reset_preference()
		GameSpeedHelper.refresh_button(spd_hud)
		var spd_1x_ok: bool = is_equal_approx(Engine.time_scale, 1.0) and spd_badge != null and spd_badge.text == "1x"
		spd_hud._toggle_speed()
		var spd_2x_ok: bool = is_equal_approx(Engine.time_scale, 2.0) and spd_badge != null and spd_badge.text == "2x"
		FactorComposer.set_time_scale_factor("bullet_time", 0.35)
		var spd_bt_ok: bool = is_equal_approx(Engine.time_scale, 0.70)
		FactorComposer.clear_time_scale_factor("bullet_time")
		var spd_restore_ok: bool = is_equal_approx(Engine.time_scale, 2.0)
		GameSpeedHelper.reset_preference()
		GameSpeedHelper.refresh_button(spd_hud)
		var spd_reset_ok: bool = is_equal_approx(Engine.time_scale, 1.0) and spd_badge != null and spd_badge.text == "1x"
		_ok(spd_layout_ok and spd_1x_ok and spd_2x_ok and spd_bt_ok and spd_restore_ok and spd_reset_ok,
			"PvZ2 倍速按钮: 紧邻暂停零重叠/×1↔×2切换/与子弹时间叠加0.7x且恢复2x/退出归1x",
			"lay=%s 1x=%s 2x=%s bt=%s res=%s rst=%s" % [str(spd_layout_ok), str(spd_1x_ok), str(spd_2x_ok), str(spd_bt_ok), str(spd_restore_ok), str(spd_reset_ok)])

		var grid = gm.get("grid_manager")
		# 3a. 铁栅门：抗正面冰减速，地刺("trap")直接穿盾扣本体血
		var sd_ps: PackedScene = load("res://scenes/zombies/screendoor.tscn")
		var sd := sd_ps.instantiate() as ZombieBase
		sd.custom_speed_mult = 0.0; sd.setup(DataRegistry.get_zombie("screendoor"))
		sd.row = 0; sd.position = Vector2(700, 160); gm.add_child(sd)
		await get_tree().process_frame
		sd.apply_slow(0.45, 3.0)
		_ok(not sd.is_slowed, "铁栅门存在时免疫正面寒冰减速")
		var sd_hp0 := sd.current_health
		var sd_arm0 := sd.current_armor_health
		sd.take_damage(40.0, "trap")
		_ok(sd.current_health < sd_hp0 and is_equal_approx(sd.current_armor_health, sd_arm0), "地刺穿刺伤害直接绕过铁栅门护甲")

		# 3b. 橄榄球：破甲保留自身形态切换 walk_alt/eat_alt 且 50% 抗减速
		var fb_ps: PackedScene = load("res://scenes/zombies/football.tscn")
		var fb := fb_ps.instantiate() as ZombieBase
		fb.custom_speed_mult = 0.0; fb.affix_id = "giant"; fb.setup(DataRegistry.get_zombie("football"))
		fb.row = 1; fb.position = Vector2(700, 275); gm.add_child(fb)
		await get_tree().process_frame
		_ok(fb.scale.x > 1.10 and fb.get_node_or_null("AffixBadge") == null and fb.tint_comp.has_factor("affix"), "僵尸词缀[巨]放大体型并施加融合版变色（无头顶圆章）")
		fb.apply_slow(0.50, 2.0)
		_ok(fb.slow_amount <= 0.26, "橄榄球自带 50% 减速抗性", "slow=%.2f" % fb.slow_amount)
		fb.take_damage(fb.current_armor_health + 10.0, "normal")
		_ok(fb.armor_broken and bool(fb.trait_state.get("helmet_lost", false)), "橄榄球破盔切换无盔动画状态")

		# 3c. 撑杆跳：遇第一株非陷阱植物触发跳跃越过并切换 walk_alt
		var wi := _deck_index("wallnut")
		if wi >= 0:
			var lo_idx := RunData.battle_loadout.find("wallnut")
			if lo_idx >= 0:
				gm.try_place_selected_at(Vector2i(4, 2), lo_idx)
				await get_tree().process_frame
		var pv_ps: PackedScene = load("res://scenes/zombies/polevault.tscn")
		var pv := pv_ps.instantiate() as ZombieBase
		pv.setup(DataRegistry.get_zombie("polevault"))
		pv.row = 2; pv.position = grid.grid_to_world(2, 4) + Vector2(20, 0); gm.add_child(pv)
		await get_tree().process_frame
		await _wait(0.85)
		_ok(bool(pv.trait_state.get("vaulted", false)) and pv.position.x < grid.grid_to_world(2, 4).x, "撑杆跳僵尸越过首株植物并进入慢走")

		# 3d. 玩偶匣：引信倒计时爆破周围植物
		var p_idx := RunData.battle_loadout.find("peashooter")
		if p_idx >= 0:
			gm.try_place_selected_at(Vector2i(5, 3), p_idx)
			await get_tree().process_frame
		var target_p = grid.get_plant_at(3, 5)
		var jb_ps: PackedScene = load("res://scenes/zombies/jackinthebox.tscn")
		var jb := jb_ps.instantiate() as ZombieBase
		jb.custom_speed_mult = 0.0; jb.setup(DataRegistry.get_zombie("jackinthebox"))
		jb.row = 3; jb.position = grid.grid_to_world(3, 5) + Vector2(30, 0)
		gm.add_child(jb)
		await get_tree().process_frame
		jb.trait_state["fuse"] = 0.05
		await _wait(1.1)
		_ok(not is_instance_valid(jb) and (target_p == null or not is_instance_valid(target_p) or not target_p.is_active), "玩偶匣僵尸倒计时开盒爆破周围植物")

		await _free_game(gm)


func _suite_brain_traits() -> void:
	print("\n---------- U. 大脑倾向 + 5 点种子预算自选三植物 ----------")
	# 1. 目录与统一金币补给台预算校验
	var all_traits := BrainTraitCatalog.get_all_traits()
	_ok(all_traits.size() == 10, "已配置 10 套大脑倾向", "实际 %d" % all_traits.size())
	var rec_ok := true
	for td in all_traits:
		var bid := str(td["id"])
		var rec: Array = td.get("recommended", [])
		var picks := StarterShopService.sanitize_picks(bid, "normal", rec, DataRegistry)
		if picks.size() != rec.size() or not bool(StarterShopService.evaluate_starter_readiness(bid, picks, "normal", DataRegistry)["can_start"]):
			rec_ok = false
	_ok(rec_ok, "10 套大脑推荐开局均满足 125G 金币预算与防死局校验")
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal")
	_ok(RunData.gold == 125 - (24 + 22 + 24), "未花完开局军费 100%% 结转为局内金币 (%dG)" % RunData.gold)

	# 2. 纯色偏执重复选卡直达 2 阶 & >2 种植物降伤
	RunData.start_brain_run("monochrome", ["repeater", "repeater", "sunflower"], "day_frontyard")
	var rep_slot := RunData.find_plant_slot("repeater")
	_ok(rep_slot >= 0 and int(RunData.deck[rep_slot]["star"]) == 2 and RunData.deck.size() == 2,
		"纯色偏执重复携带双发射手开局合并升至 2 阶")
	var gm_mono := await _spawn_game()
	if gm_mono != null:
		gm_mono.lives = 99; gm_mono.current_sun = 2000
		var g_m := gm_mono.get("grid_manager") as GridManager
		# 同属豌豆家族(4种不同豌豆)仍仅算1族免罚，且相邻提升伤+6%/速+5%
		var p_pea: PlantBase = null
		for i_m in range(4):
			var pid_p: String = str(["peashooter", "repeater", "snow_pea", "threepeater"][i_m])
			var pp := (load("res://scenes/plants/%s.tscn" % pid_p) as PackedScene).instantiate() as PlantBase
			pp.setup(DataRegistry.get_plant(pid_p), 1, 0, 0)
			g_m.place_plant(pp, 0, i_m); gm_mono.add_child(pp)
			if i_m == 0: p_pea = pp
		var pea_fam_ok := is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 1.0) \
			and is_equal_approx(BrainTraitService.get_plant_local_mult(p_pea, "attack_damage"), 1.06) \
			and BrainTraitService.get_plant_local_mult(p_pea, "attack_cooldown") < 0.96
		# 蘑菇家族相邻：伤+5%/血+10%，不加攻速（区分于暗夜菌潮流全局攻速+斩杀）
		var m1 := (load("res://scenes/plants/puff_shroom.tscn") as PackedScene).instantiate() as PlantBase
		m1.setup(DataRegistry.get_plant("puff_shroom"), 1, 0, 0); g_m.place_plant(m1, 2, 0); gm_mono.add_child(m1)
		var m2 := (load("res://scenes/plants/fume_shroom.tscn") as PackedScene).instantiate() as PlantBase
		m2.setup(DataRegistry.get_plant("fume_shroom"), 1, 0, 0); g_m.place_plant(m2, 2, 1); gm_mono.add_child(m2)
		var shroom_ok := is_equal_approx(BrainTraitService.get_plant_local_mult(m1, "attack_damage"), 1.05) \
			and is_equal_approx(BrainTraitService.get_plant_local_mult(m1, "max_health"), 1.10) \
			and is_equal_approx(BrainTraitService.get_plant_local_mult(m1, "attack_cooldown"), 1.0)
		# 加入第3个家族(向阳)触发 -12% 降伤；mono_t1 放宽到 3 族免罚，mono_t3 同族满4株+12%暴击
		var s1 := (load("res://scenes/plants/sunflower.tscn") as PackedScene).instantiate() as PlantBase
		s1.setup(DataRegistry.get_plant("sunflower"), 1, 0, 0); g_m.place_plant(s1, 4, 0); gm_mono.add_child(s1)
		var pen_3 := is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 0.88)
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("monochrome", "mono_t1"))
		var cap_3 := is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 1.0)
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("monochrome", "mono_t3"))
		var crit_4 := is_equal_approx(BrainTraitService.get_live_crit_bonus(RunData), 0.12)
		_ok(pea_fam_ok and shroom_ok and pen_3 and cap_3 and crit_4,
			"纯色偏执同族邻接: 豌豆4种1族伤+6%/速+5%、蘑菇伤+5%/血+10%(区别于菌潮攻速)、3族-12%/Lv2免罚/Lv5满4株暴击+12%",
			"pea=%s shr=%s pen=%s cap=%s crit=%s" % [pea_fam_ok, shroom_ok, pen_3, cap_3, crit_4])
		var fg := PlantFamilyService.build_family_graph(g_m, false)
		var fg_links: Array = fg["links"] as Array
		var fg_adj: Dictionary = fg["adj_by_id"] as Dictionary
		var adj_sync_ok := (fg_links.size() == 4)
		for pv_f in g_m.get_all_plants():
			var pf := pv_f as Node
			if pf != null and is_instance_valid(pf):
				if int(fg_adj.get(pf.get_instance_id(), -1)) != PlantFamilyService.get_adjacent_family_count(pf, g_m, false):
					adj_sync_ok = false
		var pred_pen := PlantFamilyService.predict_placement_delta(g_m, DataRegistry.get_plant("wallnut"), Vector2i(0, 1), false, 3)
		var pred_pea := PlantFamilyService.predict_placement_delta(g_m, DataRegistry.get_plant("peashooter"), Vector2i(1, 1), false, 3)
		var pred_ok := bool(pred_pen.get("triggers_penalty", false)) and int(pred_pea.get("new_links", 0)) == 1 and not bool(pred_pea.get("triggers_penalty", true))
		var rt_mono := gm_mono.get("brain_runtime") as BrainTraitRuntime
		rt_mono.on_plant_placed(s1, Vector2i(0, 4), 50)
		var g_fx := rt_mono.get_node_or_null("FamilyGroundFx") as Node2D
		var hud_m: HUD = gm_mono.get("hud") as HUD
		HudWidgetHelper.refresh_minimalist_counter(hud_m)
		var pill_ok := hud_m != null and hud_m._minimalist_pill != null and hud_m._minimalist_pill.visible and ("族 3/3" in hud_m._minimalist_label.text) and ("暴击+12%" in hud_m._minimalist_label.text)
		var f_badge: CanvasItem = hud_m.plant_cards[0].get_node_or_null("FamilyBadge") as CanvasItem if (hud_m != null and not hud_m.plant_cards.is_empty()) else null
		var badge_ok: bool = f_badge != null and f_badge.visible
		_ok(adj_sync_ok and pred_ok and g_fx != null and g_fx.z_index == -3 and not g_fx.z_as_relative and pill_ok and badge_ok,
			"纯色偏执五层可视化: 族脉图缓存与判定同源、超族预警准确、地面层z=-3、胶囊与卡槽族色角标就绪",
			"adj=%s pred=%s gfx=%s pill=%s badge=%s" % [adj_sync_ok, pred_ok, g_fx != null, pill_ok, badge_ok])
		await _free_game(gm_mono)

	# 3. 强迫症大脑：宽限、镜像加成、6s 叠层、阵亡破功、无伤永久与掉血扣永久
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard")
	var gm_ocd := await _spawn_game()
	if gm_ocd != null:
		gm_ocd.lives = 5; RunData.wave_start_lives = 5; gm_ocd.current_sun = 2000
		var rt_ocd := gm_ocd.get("brain_runtime") as BrainTraitRuntime
		var hud_ocd: HUD = gm_ocd.get("hud") as HUD
		var pea_i := _deck_index("peashooter")
		gm_ocd.try_place_selected_at(Vector2i(1, 0), pea_i)
		await get_tree().process_frame
		_ok(rt_ocd.ocd_grace.has(Vector2i(1, 0)), "强迫症非中轴单边放置进入动态配对宽限")
		if hud_ocd and pea_i < hud_ocd.plant_cards.size(): hud_ocd.plant_cards[pea_i].cooldown_remaining = 0.0; hud_ocd.plant_cards[pea_i].is_on_cooldown = false
		gm_ocd.try_place_selected_at(Vector2i(1, 4), pea_i)
		await get_tree().process_frame
		var p_top := gm_ocd.grid_manager.get_plant_at(0, 1) as PlantBase
		_ok(rt_ocd.ocd_grace.is_empty() and p_top != null and BrainTraitService.get_plant_local_mult(p_top, "attack_damage") > 1.07,
			"镜像格配对消除宽限并提供 +8% 对称伤害")
		rt_ocd.ocd_tick_timer = 0.05
		await _wait(0.15)
		_ok(rt_ocd.ocd_stacks >= 1, "强迫症保持对称推进计时自动叠加秩序执念", "stacks=%d" % rt_ocd.ocd_stacks)
		p_top.die()
		await get_tree().process_frame
		_ok(rt_ocd.ocd_stacks == 0 and rt_ocd.ocd_wave_broken and rt_ocd.ocd_tilt_timer > 0.0, "强迫症植物阵亡清空秩序层并触发焦躁")
		rt_ocd.ocd_wave_broken = false
		rt_ocd.on_wave_finished()
		_ok(int(RunData.brain_state.get("ocd_perm", 0)) == 1, "强迫症无伤无阵亡过波永久秩序层 +1")
		RunData.brain_state["ocd_perm"] = 3
		rt_ocd.on_life_lost()
		_ok(int(RunData.brain_state.get("ocd_perm", 0)) == 2, "强迫症大脑掉血扣减 1 层永久秩序")
		await _free_game(gm_ocd)

	# 4. 极简主义 / 守财奴 / 偏执赌徒 / 以战养战
	RunData.start_brain_run("minimalist", ["sunflower", "threepeater", "wallnut"], "day_frontyard")
	var gm_min := await _spawn_game()
	if gm_min != null:
		gm_min.lives = 99; gm_min.current_sun = 5000
		_ok(float(StatPipeline.get_total_stats()["crit_chance"]) >= 0.149 and BrainTraitService.get_global_speed_mult(RunData) >= 1.179, "极简主义 0 株空位精锐获得 +15% 暴击与 +18% 攻速")
		for k_m in range(12):
			var mp_n := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
			mp_n.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
			gm_min.grid_manager.place_plant(mp_n, k_m / 9, k_m % 9); gm_min.add_child(mp_n)
		_ok(not bool(BrainTraitService.can_place_more_plants(gm_min, DataRegistry.get_plant("peashooter"))["ok"]) and is_zero_approx(BrainTraitService.get_live_crit_bonus(RunData)), "极简主义满 12 株禁止继续种植且空位精锐暴击归零")
		await _free_game(gm_min)

	RunData.start_brain_run("miser", ["sun_shroom", "repeater", "wallnut"], "day_frontyard")
	var gm_mis := await _spawn_game()
	if gm_mis != null:
		gm_mis.lives = 99; gm_mis.current_sun = 500
		_ok(is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 1.27) and BrainTraitService.get_carryover_sun_cap(RunData) == 125 and EconomyService.get_plant_offer_price(DataRegistry.get_plant("peashooter"), 1, 1) > 22,
			"守财奴 500☀ +27%伤、125☀结转上限与物价 +5% 生效")
		await _free_game(gm_mis)

	RunData.start_brain_run("gambler", ["repeater", "spikeweed", "sunflower"], "day_frontyard")
	_ok(BrainTraitService.get_active_brain_id(RunData) == "chaos_seed" and BrainTraitService.is_shop_lock_disabled(RunData) and is_equal_approx(RandomPlantMorphService.get_morph_buff_pct(RunData), 0.15),
		"混沌盲盒(兼容旧gambler ID)启用禁锁与产物+15%全属性强化")

	RunData.start_brain_run("warlord", ["snow_pea", "spikeweed", "wallnut"], "day_frontyard")
	var war_offers := ShopService.roll_shop_offers(3, "day_frontyard", 4)
	var no_prod_offer := true
	for o_w in war_offers:
		if str(o_w.get("kind", "")) == "plant" and ("producer" in DataRegistry.get_plant(str(o_w["plant_id"])).tags):
			no_prod_offer = false
	_ok(no_prod_offer and BrainTraitService.is_sky_sun_disabled(RunData), "以战养战禁刷产阳植物且关闭天降阳光")
	var gm_war := await _spawn_game()
	if gm_war != null:
		gm_war.lives = 99
		var cap_ok: bool = int(gm_war.max_sun) == 999 and int(gm_war.current_sun) == 150
		var sun_w0: int = int(gm_war.current_sun)
		var basic_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
		var zw := basic_ps.instantiate() as ZombieBase
		zw.setup(DataRegistry.get_zombie("basic")); zw.row = 2; zw.custom_speed_mult = 0.0; zw.position = Vector2(700, 300)
		gm_war.add_child(zw); await get_tree().process_frame
		zw.take_damage(20.0)
		var hit1_ok: bool = int(gm_war.current_sun) == sun_w0 + 2
		zw.take_damage(20.0)
		var icd_ok: bool = int(gm_war.current_sun) == sun_w0 + 2
		BattleClock.tick(0.40)
		zw.take_damage(20.0)
		var hit2_ok: bool = int(gm_war.current_sun) == sun_w0 + 4
		BattleClock.tick(0.40)
		zw.take_damage(9999.0); await get_tree().process_frame; await get_tree().process_frame
		var war_sun: Sun = null
		for c in gm_war.get_children():
			if c is Sun and bool(c.get_meta("warlord_loot", false)):
				war_sun = c as Sun
				break
		var before_hover_ok: bool = int(gm_war.current_sun) == sun_w0 + 6 and war_sun != null and not war_sun.collected and int(war_sun.sun_amount) == 13 and war_sun.position.distance_to(Vector2(700, 300)) < 140.0
		if war_sun != null:
			war_sun.collect()
		await get_tree().process_frame
		_ok(cap_ok and hit1_ok and icd_ok and hit2_ok and before_hover_ok and int(gm_war.current_sun) == sun_w0 + 19,
			"以战养战双轨产阳: 上限999/开局150、攻击汲阳+2(0.35s冷却)与击杀实体球+13☀(含速杀返还3☀)悬停收集",
			"cap=%s h1=%s icd=%s h2=%s before=%s sun=%d->%d" % [str(cap_ok), str(hit1_ok), str(icd_ok), str(hit2_ok), str(before_hover_ok), sun_w0, int(gm_war.current_sun)])

		# 安全阀②：单僵尸榨干上限 (basic threat=10 -> 14☀)
		BattleClock.tick(1.10)
		var z_tank := basic_ps.instantiate() as ZombieBase
		z_tank.setup(DataRegistry.get_zombie("basic")); z_tank.row = 1; z_tank.custom_speed_mult = 0.0; z_tank.custom_hp_mult = 20.0; z_tank.position = Vector2(720, 220)
		gm_war.add_child(z_tank); await get_tree().process_frame
		var sun_t0: int = int(gm_war.current_sun)
		for _hi in range(12):
			BattleClock.tick(0.40)
			z_tank.take_damage(10.0)
		var z_cap_gain := int(gm_war.current_sun) - sun_t0
		z_tank.queue_free()

		# 安全阀③：全局每秒速率上限 (Lv.1 -> 14☀/s)
		BattleClock.tick(1.10)
		var sun_r0: int = int(gm_war.current_sun)
		var crowd: Array[ZombieBase] = []
		for _ci in range(10):
			var zc := basic_ps.instantiate() as ZombieBase
			zc.setup(DataRegistry.get_zombie("basic")); zc.row = 3; zc.custom_speed_mult = 0.0; zc.position = Vector2(760, 420)
			gm_war.add_child(zc); crowd.append(zc)
		await get_tree().process_frame
		for zc in crowd:
			zc.take_damage(10.0)
		var rate_gain := int(gm_war.current_sun) - sun_r0
		for zc in crowd:
			if is_instance_valid(zc): zc.queue_free()
		_ok(z_cap_gain == 14 and rate_gain == 14,
			"以战养战防膨胀安全阀: 单普僵汲阳上限14☀且全局秒级速率上限14☀/s",
			"z_cap=%d rate=%d" % [z_cap_gain, rate_gain])

		# 升级扩容 (999->1300->1650->2000)、溢出不计天罚与 Lv.5 满槽铸金
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("warlord", "warlord_t1"))
		var cap1 := WarlordEconomyHelper.get_max_sun_cap(RunData)
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("warlord", "warlord_t2"))
		var cap2 := WarlordEconomyHelper.get_max_sun_cap(RunData)
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("warlord", "warlord_t3"))
		var cap3 := WarlordEconomyHelper.get_max_sun_cap(RunData)
		gm_war.max_sun = cap3; gm_war.current_sun = 1995; BuildCombatOffense.wave_sun_acc = 0
		var g_wl0: int = RunData.gold
		EventBus.sun_collected.emit(55)
		var hud_wl: HUD = gm_war.get("hud") as HUD
		HudWidgetHelper.refresh_minimalist_counter(hud_wl)
		var pill_wl_ok := hud_wl != null and hud_wl._minimalist_pill != null and hud_wl._minimalist_pill.visible and ("2000/2000" in hud_wl._minimalist_label.text)
		_ok(cap1 == 1300 and cap2 == 1650 and cap3 == 2000 and int(gm_war.current_sun) == 2000 and RunData.gold == g_wl0 + 2 and WarlordEconomyHelper.get_wave_forge_gold() == 2 and BuildCombatOffense.wave_sun_acc <= 5 and pill_wl_ok,
			"以战养战上限扩容(999->1300->1650->2000)、溢出隔离天罚、Lv.5满槽铸金与HUD胶囊生效",
			"caps=%d/%d/%d sun=%d gold=%d->%d forge=%d acc=%d pill=%s" % [cap1, cap2, cap3, int(gm_war.current_sun), g_wl0, RunData.gold, WarlordEconomyHelper.get_wave_forge_gold(), BuildCombatOffense.wave_sun_acc, str(pill_wl_ok)])
		await _free_game(gm_war)

	# 5. 暴躁多动 / 受虐狂 / 双相躁郁 / 战术大师
	RunData.start_brain_run("hyperactive", ["puff_shroom", "sun_shroom", "imitater"], "day_frontyard")
	_ok(is_equal_approx(BrainTraitService.get_shovel_refund_ratio(RunData), 0.50), "暴躁多动开局阳光铲返还 50% 阳光")
	var gm_hyp := await _spawn_game()
	if gm_hyp != null:
		gm_hyp.lives = 99; gm_hyp.current_sun = 500
		gm_hyp.try_place_selected_at(Vector2i(0, 0), 0)
		await get_tree().process_frame
		_ok(int((gm_hyp.get("brain_runtime") as BrainTraitRuntime).hyper_stacks) == 1, "暴躁多动种植叠加多动层数")
		await _free_game(gm_hyp)

	RunData.start_brain_run("masochist", ["wallnut", "spikeweed", "sun_shroom"], "day_frontyard")
	var gm_mas := await _spawn_game()
	if gm_mas != null:
		gm_mas.lives = 99
		var mn := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as WallNut
		mn.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0); mn.position = Vector2(500, 300)
		var mz := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
		mz.setup(DataRegistry.get_zombie("basic")); mz.row = 2; mz.custom_speed_mult = 0.0; mz.position = Vector2(530, 300)
		gm_mas.add_child(mn); gm_mas.add_child(mz); await get_tree().process_frame
		var mz_hp0 := mz.current_health
		mn.take_damage(310.0, mz)
		_ok(mz.current_health < mz_hp0 and (gm_mas.get("brain_runtime") as BrainTraitRuntime).maso_stacks >= 1, "铁头硬汉受击触发反伤与震击叠层")
		await _free_game(gm_mas)

	RunData.start_brain_run("bipolar", ["sunflower", "peashooter", "cherry_bomb"], "day_frontyard")
	var gm_bip := await _spawn_game()
	if gm_bip != null:
		gm_bip.lives = 99; var rt_bip := gm_bip.get("brain_runtime") as BrainTraitRuntime
		rt_bip.toggle_bipolar_stance(); await get_tree().process_frame
		_ok(rt_bip.bipolar_stance == "red" and is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 1.35) and is_equal_approx(BrainTraitService.get_global_speed_mult(RunData), 1.15) and is_equal_approx(BrainTraitService.get_sun_production_mult(RunData), 0.70),
			"冰火双面切入烈焰态触发伤+35%/速+15%与产阳-30%")
		await _free_game(gm_bip)

	RunData.start_brain_run("tactician", ["snow_pea", "repeater", "sun_shroom"], "day_frontyard")
	_ok(RunData.card_slots == 6 and is_equal_approx(BrainTraitService.get_glove_cd(RunData), 5.0), "战术大师保持 6 卡槽且手套 CD 降至 5s")
	var gm_tac := await _spawn_game()
	if gm_tac != null:
		gm_tac.lives = 99; gm_tac.current_sun = 1000
		gm_tac.try_place_selected_at(Vector2i(0, 0), 0); await get_tree().process_frame
		var tp := gm_tac.grid_manager.get_plant_at(0, 0) as PlantBase
		var tac_c := gm_tac.get("tactical_controller") as TacticalController
		tac_c.toggle_glove_mode(); tac_c.handle_glove_click(Vector2i(0, 0)); tac_c.handle_glove_click(Vector2i(1, 0))
		_ok(BrainTraitService.get_plant_local_mult(tp, "attack_damage") > 1.10, "战术大师手套移位落地赐予 3.5s 超频增伤")
		await _free_game(gm_tac)

	# 6. 存档读写与选人 UI 校验
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard")
	RunData.brain_state["ocd_perm"] = 4
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	_ok(RunData.selected_brain_id == "ocd" and int(RunData.brain_state.get("ocd_perm", 0)) == 4, "存档恢复 selected_brain_id 与 brain_state")
	RunSaveService.clear_save()

	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	get_tree().root.add_child(hs); await get_tree().process_frame
	_ok(hs.brain_cards.size() == 10 and hs.selected_plants.size() >= 2, "hero_select.tscn 渲染 10 套大脑卡片与开局补给卡组")
	hs.queue_free(); await get_tree().process_frame
	# 盲盒分队下低于 25 阳光时仍可种植 0 阳光植物（小喷菇/水兵菇），且全植物卡面与扣费公式一致
	RunData.start_brain_run("chaos_seed", ["puff_shroom", "sea_shroom", "peashooter"], "day_frontyard")
	var gm_ch := await _spawn_game()
	if gm_ch != null:
		gm_ch.lives = 99; gm_ch.current_sun = 24
		var p_idx := _deck_index("puff_shroom")
		gm_ch.try_place_selected_at(Vector2i(2, 2), p_idx)
		await get_tree().process_frame
		_ok(gm_ch.grid_manager.get_plant_at(2, 2) != null and gm_ch.current_sun == 24, "盲盒分队下 24 阳光可正常种植 0 阳光小喷菇且不误扣 25 阳光")
		var s_idx: int = _deck_index("sea_shroom")
		var wcell: Cell = gm_ch.grid_manager.get_cell(3, 2) as Cell
		if wcell != null: wcell.set_terrain_type(TerrainRule.TerrainType.WATER)
		gm_ch.try_place_selected_at(Vector2i(2, 3), s_idx)
		await get_tree().process_frame
		_ok(gm_ch.grid_manager.get_plant_at(3, 2) != null and gm_ch.current_sun == 24, "盲盒分队下 24 阳光可正常种植 0 阳光水兵菇且不误扣 25 阳光")
		var cost_mismatch: Array[String] = []
		var card_ps: PackedScene = load("res://scenes/ui/plant_card.tscn")
		var test_card: PlantCard = card_ps.instantiate() as PlantCard
		gm_ch.hud.add_child(test_card)
		var puff_pd: PlantData = DataRegistry.get_plant("puff_shroom")
		_ok(puff_pd != null and not puff_pd.description.contains("25☀"), "小喷菇描述不再残留 25☀ 旧文案", puff_pd.description if puff_pd else "null")
		var all_ids: Array = DataRegistry.get_all_plant_ids()
		for pass_i in range(2):
			if pass_i == 1:
				RunData.owned_items.append("botanist_codex")
				for ti in range(mini(3, RunData.deck.size())):
					RunData.deck[ti]["star"] = 4
			for pid_v in all_ids:
				var pid_s: String = str(pid_v)
				var pd_chk: PlantData = DataRegistry.get_plant(pid_s)
				if pd_chk == null: continue
				for star_i in [1, 2, 3, 4]:
					test_card.set_plant_data(pd_chk, star_i, 0, 0, {})
					var disp_c: int = test_card.get_effective_sun_cost()
					var base_c: int = int(round(StatPipeline.get_plant_stat(pd_chk, "sun_cost", star_i, 0, 0)))
					var min_c: int = 0 if pd_chk.sun_cost <= 0 else 25
					var place_c: int = maxi(min_c, base_c)
					if pd_chk.sun_cost > 0 and RandomPlantMorphService.is_blindbox_eligible(pid_s):
						place_c = maxi(RandomPlantMorphService.get_min_blindbox_cost(RunData), place_c)
					if disp_c != place_c:
						cost_mismatch.append("%s@T%d(p%d:%d!=%d)" % [pid_s, star_i, pass_i, disp_c, place_c])
		for mim_id in ["puff_shroom", "sea_shroom", "gloom_shroom", "winter_melon"]:
			var m_pd: PlantData = DataRegistry.get_plant(mim_id)
			if m_pd == null: continue
			for im_tier in [1, 3, 4]:
				var lp: Dictionary = ItemRelicBonusHelper.get_imitater_legend_penalty(mim_id)
				var disc_m: int = (25 if im_tier >= 3 else 0) - int(lp["cost_surcharge"])
				test_card.set_plant_data(m_pd, 1, 0, 0, {"is_imitater": true, "imitater_tier": im_tier, "cost_discount": disc_m})
				var disp_m: int = test_card.get_effective_sun_cost()
				var base_m: int = int(round(StatPipeline.get_plant_stat(m_pd, "sun_cost", 1, 0, 0)))
				var min_m: int = 0 if m_pd.sun_cost <= 0 else 25
				var place_m: int = maxi(min_m, base_m - disc_m)
				if m_pd.sun_cost > 0 and RandomPlantMorphService.is_blindbox_eligible(mim_id):
					place_m = maxi(RandomPlantMorphService.get_min_blindbox_cost(RunData), place_m)
				if disp_m != place_m:
					cost_mismatch.append("imitater(%s)@T%d:%d!=%d" % [mim_id, im_tier, disp_m, place_m])
		test_card.queue_free()
		_ok(cost_mismatch.is_empty(), "全 37 植物 T1-T4（含学者手抄本/模仿者/盲盒）卡面阳光与实扣费用一致", ",".join(cost_mismatch))
		await _free_game(gm_ch)
	RunData.reset_run()



# =============================================================================
# V. 开源社区素材与扩充植物/僵尸/饰品/圣物验证
# =============================================================================

func _suite_community_expansion() -> void:
	print("\n---------- V. 社区素材扩充（植物/僵尸/饰品/圣物） ----------")
	_ok(DataRegistry.get_all_plant_ids().size() >= 19, "植物总数 >= 19", "实际 %d" % DataRegistry.get_all_plant_ids().size())
	_ok(DataRegistry.get_all_zombie_ids().size() >= 17, "僵尸总数 >= 17", "实际 %d" % DataRegistry.get_all_zombie_ids().size())
	_ok(DataRegistry.get_all_items().size() >= 29, "饰品总数 >= 29", "实际 %d" % DataRegistry.get_all_items().size())
	_ok(TowerActConfig.BOSS_RELICS.size() >= 13, "BOSS圣物 >= 13", "实际 %d" % TowerActConfig.BOSS_RELICS.size())

	var new_plants := ["potato_mine", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood"]
	for pid in new_plants:
		var card_tex := VisualAssets.get_plant_card_texture(pid)
		var sf := VisualAssets.get_plant_frames(pid)
		var t3 := PlantGrowthService.get_tier_trait(pid, 3)
		var t4 := PlantGrowthService.get_tier_trait(pid, 4)
		_ok(card_tex != null and sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") > 0, "新植物 %s 卡片与帧动画资源有效" % pid)
		_ok(not t3.is_empty() and not t4.is_empty() and StarterShopService.get_plant_starter_price(DataRegistry.get_plant(pid)) >= 15, "新植物 %s 拥有 3/4 阶特性与分级定价" % pid)

	var new_items := ["star_compass", "blaze_brazier", "bastion_plate", "spore_censer", "blast_detonator", "cryo_crystal"]
	RunData.start_brotato_run("gardener", "day_frontyard")
	for iid in new_items:
		var it := DataRegistry.get_item(iid)
		var itex := VisualAssets.get_texture(it.icon_path) if it != null else null
		_ok(it != null and not it.synergy_tags.is_empty() and itex != null and BuildArchetypeService.ITEM_MECHANICS.has(iid), "新饰品 %s 图标/羁绊/机制有效" % iid)
		if it != null:
			RunData.acquire_item(it)
	var prof := BuildArchetypeService.get_active_profile(RunData)
	_ok(float(prof["extra_shot_chance"]) > 0.20 and float(prof["shatter_dmg"]) >= 55.0 and float(prof["bastion_back_spd"]) >= 0.16, "新饰品流派机械参数叠加生效")

	var relic_emblem := TowerActConfig.apply_boss_relic(RunData, "relic_star_emblem")
	var relic_vault := TowerActConfig.apply_boss_relic(RunData, "relic_sun_vault")
	_ok(not relic_emblem.is_empty() and not relic_vault.is_empty(), "两件新 BOSS 圣物可正常拾取生效")

	# 实战机制验证（土豆雷 / 大喷菇穿盾 / 高坚果挡跳 / 杨桃五向 / 大嘴花吞噬 / 火炬点燃 / 冰车扎胎 / 舞王召唤 / 小鬼抗寒）
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g := await _spawn_game()
	if g == null:
		_ok(false, "扩充机制测试战斗场景可实例化")
		return
	g.lives = 999
	var grid := g.get("grid_manager") as GridManager

	# 1. 土豆地雷蓄力破土并引爆
	var pm := (load("res://scenes/plants/potato_mine.tscn") as PackedScene).instantiate() as PotatoMine
	pm.setup(DataRegistry.get_plant("potato_mine"), 1, 0, 0)
	grid.place_plant(pm, 0, 3); g.add_child(pm)
	pm.arm_timer = 0.05
	await _wait(0.15)
	_ok(pm.is_armed, "土豆地雷蓄力完成进入待爆状态")
	var z_pm := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_pm.setup(DataRegistry.get_zombie("basic")); z_pm.row = 0; z_pm.custom_speed_mult = 0.0; z_pm.position = pm.position + Vector2(20, 0)
	g.add_child(z_pm); await _wait(0.25)
	_ok(not is_instance_valid(pm) and (not is_instance_valid(z_pm) or not z_pm.is_active), "土豆地雷踩中引爆击杀僵尸")

	# 2. 大喷菇孢子穿透铁栅门直伤本体
	var fm := (load("res://scenes/plants/fume_shroom.tscn") as PackedScene).instantiate() as FumeShroom
	fm.setup(DataRegistry.get_plant("fume_shroom"), 1, 0, 0)
	grid.place_plant(fm, 1, 1); g.add_child(fm)
	var z_sd := (load("res://scenes/zombies/screendoor.tscn") as PackedScene).instantiate() as ZombieBase
	z_sd.setup(DataRegistry.get_zombie("screendoor")); z_sd.row = 1; z_sd.custom_speed_mult = 0.0; z_sd.position = grid.grid_to_world(1, 3)
	g.add_child(z_sd); await get_tree().process_frame
	var sd_arm0 := z_sd.current_armor_health; var sd_hp0 := z_sd.current_health
	fm.attack_timer = 0.01
	await get_tree().process_frame
	await get_tree().process_frame
	var fm_sync_wait := fm._attack_pending and fm.anim_sprite != null and fm.anim_sprite.animation == "attack"
	if fm.anim_sprite != null:
		fm.anim_sprite.scale = Vector2(1.06, 1.06)
	var fm_muzzle_dx := fm.get_muzzle_world_pos(0).x - fm.position.x
	await _wait(0.95)
	_ok(z_sd.current_health < sd_hp0 and is_equal_approx(z_sd.current_armor_health, sd_arm0), "大喷菇穿透铁栅门直接伤害本体")
	var pf_tmp := (load("res://scenes/plants/puff_shroom.tscn") as PackedScene).instantiate() as Peashooter
	pf_tmp.setup(DataRegistry.get_plant("puff_shroom"), 1, 0, 0); g.add_child(pf_tmp)
	if pf_tmp.anim_sprite != null:
		pf_tmp.anim_sprite.scale = Vector2(1.06, 1.06)
	var pf_muzzle := pf_tmp.get_muzzle_world_pos(0) - pf_tmp.position
	pf_tmp.queue_free()
	var ss_tmp := (load("res://scenes/plants/sea_shroom.tscn") as PackedScene).instantiate() as SeaShroom
	ss_tmp.setup(DataRegistry.get_plant("sea_shroom"), 1, 0, 0); g.add_child(ss_tmp)
	if ss_tmp.anim_sprite != null:
		ss_tmp.anim_sprite.scale = Vector2(1.06, 1.06)
	var ss_dx := ss_tmp.get_muzzle_world_pos().x - ss_tmp.position.x
	ss_tmp.queue_free()
	var fw_sc := (load("res://scenes/projectile/fume.tscn") as PackedScene).instantiate()
	var fw_centered := (fw_sc.get_node("AnimSprite") as AnimatedSprite2D).centered
	fw_sc.free()
	var sp_sc := (load("res://scenes/projectile/spore.tscn") as PackedScene).instantiate()
	var sp_sp := sp_sc.get_node("Sprite2D") as Sprite2D
	var sp_centered := sp_sp.centered
	var sp_off_y := sp_sp.offset.y
	sp_sc.free()
	_ok(fm_sync_wait and fm_muzzle_dx >= 52.0 and pf_muzzle.y >= 25.0 and pf_muzzle.y <= 29.0 and ss_dx >= 28.0 and not fw_centered and not sp_centered and sp_off_y >= -13.0 and sp_off_y <= -11.0,
		"菌菇喷口与动画帧同步: 大喷菇等attack帧前伸再发烟、孢子/烟柱左端锚定喷口",
		"wait=%s fm_dx=%.1f pf_y=%.1f ss_dx=%.1f fw_c=%s sp_c=%s sp_oy=%.1f" % [str(fm_sync_wait), fm_muzzle_dx, pf_muzzle.y, ss_dx, str(fw_centered), str(sp_centered), sp_off_y])
	var kp_tmp := (load("res://scenes/plants/kernel_pult.tscn") as PackedScene).instantiate() as LobPult
	kp_tmp.setup(DataRegistry.get_plant("kernel_pult"), 1, 0, 0); g.add_child(kp_tmp)
	if kp_tmp.anim_sprite != null: kp_tmp.anim_sprite.scale = Vector2(1.06, 1.06)
	var kp_off := kp_tmp.get_muzzle_world_pos(0) - kp_tmp.position
	kp_tmp._begin_lob_attack()
	var kp_wait := kp_tmp._lob_pending and kp_tmp.anim_sprite != null and kp_tmp.anim_sprite.animation == "attack"
	kp_tmp.queue_free()
	var mp_tmp := (load("res://scenes/plants/melon_pult.tscn") as PackedScene).instantiate() as LobPult
	mp_tmp.setup(DataRegistry.get_plant("melon_pult"), 1, 0, 0); g.add_child(mp_tmp)
	if mp_tmp.anim_sprite != null: mp_tmp.anim_sprite.scale = Vector2(1.06, 1.06)
	var mp_off := mp_tmp.get_muzzle_world_pos(0) - mp_tmp.position
	mp_tmp.queue_free()
	var wm_tmp := (load("res://scenes/plants/winter_melon.tscn") as PackedScene).instantiate() as LobPult
	wm_tmp.setup(DataRegistry.get_plant("winter_melon"), 1, 0, 0); g.add_child(wm_tmp)
	if wm_tmp.anim_sprite != null: wm_tmp.anim_sprite.scale = Vector2(1.06, 1.06)
	var wm_off := wm_tmp.get_muzzle_world_pos(0) - wm_tmp.position
	wm_tmp.queue_free()
	var ct_tmp := (load("res://scenes/plants/cattail.tscn") as PackedScene).instantiate() as Cattail
	ct_tmp.setup(DataRegistry.get_plant("cattail"), 1, 0, 0); g.add_child(ct_tmp)
	ct_tmp._begin_cattail_attack(1, false, null, null)
	var ct_wait := ct_tmp._attack_pending and ct_tmp.anim_sprite != null and ct_tmp.anim_sprite.animation == "attack"
	var ct_off := Peashooter.MUZZLE_OFFSETS.get("cattail", Vector2.ZERO) as Vector2
	ct_tmp.queue_free()
	_ok(kp_wait and absf(kp_off.x) <= 6.0 and kp_off.y <= -18.0 and absf(mp_off.x) <= 8.0 and mp_off.y <= -16.0 and absf(wm_off.x) <= 8.0 and wm_off.y <= -16.0 and ct_wait and ct_off.x <= -8.0 and ct_off.y <= -20.0,
		"投石机与香蒲发射点对齐投篮/尾尖且同步attack出手帧",
		"kp=%s(wait=%s) mp=%s wm=%s ct=%s(wait=%s)" % [str(kp_off), str(kp_wait), str(mp_off), str(wm_off), str(ct_off), str(ct_wait)])
	z_sd.queue_free()

	# 3. 高坚果拦截撑杆跳僵尸
	var tn := (load("res://scenes/plants/tall_nut.tscn") as PackedScene).instantiate() as TallNut
	tn.setup(DataRegistry.get_plant("tall_nut"), 1, 0, 0)
	grid.place_plant(tn, 2, 3); g.add_child(tn)
	var z_pv := (load("res://scenes/zombies/polevault.tscn") as PackedScene).instantiate() as ZombieBase
	z_pv.setup(DataRegistry.get_zombie("polevault")); z_pv.row = 2; z_pv.position = tn.position + Vector2(36, 0)
	g.add_child(z_pv); await _wait(0.20)
	_ok(is_instance_valid(z_pv) and bool(z_pv.trait_state.get("vaulted", false)) and z_pv.position.x > tn.position.x, "高坚果成功拦下撑杆跳僵尸不让跃过")
	z_pv.queue_free()

	# 4. 杨桃五向星弹击中斜向/邻路目标
	var sf_p := (load("res://scenes/plants/starfruit.tscn") as PackedScene).instantiate() as Starfruit
	sf_p.setup(DataRegistry.get_plant("starfruit"), 1, 0, 0)
	grid.place_plant(sf_p, 3, 2); g.add_child(sf_p)
	var z_off := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_off.setup(DataRegistry.get_zombie("basic")); z_off.row = 1; z_off.custom_speed_mult = 0.0; z_off.position = sf_p.position + Vector2(0, -140)
	g.add_child(z_off); await get_tree().process_frame
	var off_hp0 := z_off.current_health
	sf_p.attack_timer = 0.01
	await _wait(0.55)
	_ok(not is_instance_valid(z_off) or z_off.current_health < off_hp0, "杨桃五向星弹可击中正上方跨路僵尸")
	if is_instance_valid(z_off): z_off.queue_free()

	# 5. 大嘴花吞噬僵尸进入咀嚼状态（播放吞入动画、不提前咀嚼、不触发掉头倒地死亡动画）
	var ch := (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
	ch.setup(DataRegistry.get_plant("chomper"), 1, 0, 0)
	grid.place_plant(ch, 4, 2); g.add_child(ch)
	var z_ch := (load("res://scenes/zombies/cone.tscn") as PackedScene).instantiate() as ZombieBase
	z_ch.setup(DataRegistry.get_zombie("cone")); z_ch.row = 4; z_ch.custom_speed_mult = 0.0; z_ch.position = ch.position + Vector2(70, 0)
	g.add_child(z_ch)
	var children_pre := g.get_child_count()
	await _wait(0.12)
	var swallow_fx := g.get_node_or_null("ChomperSwallowFx") as Sprite2D
	var windup_ok := ch.anim_sprite == null or (ch.anim_sprite.animation == "attack")
	var fx_opaque_ok := swallow_fx != null and swallow_fx.modulate.a >= 0.9
	var swallowed_clean := ch.is_chewing and (not is_instance_valid(z_ch) or (not z_ch.is_active and str(z_ch.get("_last_damage_type")) == "swallow")) and fx_opaque_ok and windup_ok and g.get_child_count() <= children_pre + 1
	await _wait(0.65)
	var fx_freed := g.get_node_or_null("ChomperSwallowFx") == null
	_ok(swallowed_clean and fx_freed and ch.is_chewing and (not is_instance_valid(z_ch) or not z_ch.is_active) and (ch.anim_sprite == null or ch.anim_sprite.animation == "digest"), "大嘴花吞入动画无掉头倒地且播完扑咬后切咀嚼", "swallow_ok=%s fx_mid=%s fx_freed=%s windup=%s anim=%s" % [str(swallowed_clean), str(fx_opaque_ok), str(fx_freed), str(windup_ok), str(ch.anim_sprite.animation if ch.anim_sprite else "")])

	# 5b. 不可吞噬目标（如冰车）咬伤后回 idle，不播放嚼手臂 digest 动画
	var ch_b := (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
	ch_b.setup(DataRegistry.get_plant("chomper"), 1, 0, 0)
	grid.place_plant(ch_b, 2, 2); g.add_child(ch_b)
	var z_huge := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	z_huge.setup(DataRegistry.get_zombie("zomboni")); z_huge.row = 2; z_huge.custom_speed_mult = 0.0; z_huge.position = ch_b.position + Vector2(70, 0)
	g.add_child(z_huge)
	await _wait(0.75)
	_ok(ch_b.is_chewing and (ch_b.anim_sprite == null or ch_b.anim_sprite.animation == "idle"), "大嘴花咬伤不可吞噬目标后回归待机不假嚼", "chewing=%s anim=%s" % [str(ch_b.is_chewing), str(ch_b.anim_sprite.animation if ch_b.anim_sprite else "")])
	if is_instance_valid(z_huge): z_huge.queue_free()

	# 6. 火炬树桩点燃普通豌豆为灼烧溅射弹
	var tw_p := (load("res://scenes/plants/torchwood.tscn") as PackedScene).instantiate() as Torchwood
	tw_p.setup(DataRegistry.get_plant("torchwood"), 1, 0, 0)
	grid.place_plant(tw_p, 0, 5); g.add_child(tw_p)
	var pea := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	pea.position = tw_p.position - Vector2(10, 0); pea.row = 0; pea.damage = 20.0
	g.add_child(pea); await _wait(0.10)
	_ok(is_instance_valid(pea) and pea.damage_type_override == "burn" and pea.damage > 30.0 and pea.splash_radius > 0.0, "火炬树桩点燃经过豌豆提升伤害并附加溅射")
	if is_instance_valid(pea): pea.queue_free()

	# 7. 冰车僵尸抗减速 + 铺冰 + 地刺扎胎
	var z_zm := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	z_zm.setup(DataRegistry.get_zombie("zomboni")); z_zm.row = 3; z_zm.position = grid.grid_to_world(3, 6)
	g.add_child(z_zm); await get_tree().process_frame
	z_zm.apply_slow(0.5, 2.0)
	_ok(z_zm.is_slowed and is_equal_approx(z_zm.slow_amount, 0.20), "冰车僵尸取消硬免疫并保留 R3 高寒抗（50%减速→20%）", "slow=%.3f" % z_zm.slow_amount)
	await _wait(0.15)
	_ok(grid.get_terrain_at(3, 7) == TerrainRule.TerrainType.ICE, "冰车僵尸移动后方铺设冰道")
	var spk := (load("res://scenes/plants/spikeweed.tscn") as PackedScene).instantiate() as Spikeweed
	spk.setup(DataRegistry.get_plant("spikeweed"), 1, 0, 0)
	grid.place_plant(spk, 3, 5); g.add_child(spk)
	z_zm.position = spk.position + Vector2(10, 0)
	await _wait(0.20)
	_ok(not is_instance_valid(z_zm) or not z_zm.is_active, "地刺直接扎胎秒杀冰车僵尸")

	# 8. 舞王僵尸召唤伴舞 + 小鬼移速与抗寒
	var z_dn := (load("res://scenes/zombies/dancing.tscn") as PackedScene).instantiate() as ZombieBase
	z_dn.setup(DataRegistry.get_zombie("dancing")); z_dn.row = 2; z_dn.position = Vector2(820, grid.grid_to_world(2, 6).y)
	g.add_child(z_dn); z_dn.trait_state["summon_cd"] = 0.05
	await _wait(1.15)
	var dancer_cnt := 0
	for z_v in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z_v) and z_v.get("zombie_data") != null and str((z_v.get("zombie_data") as ZombieData).zombie_id) == "backup_dancer":
			dancer_cnt += 1
	_ok(dancer_cnt >= 2, "舞王僵尸起舞成功召唤伴舞僵尸", "伴舞数=%d" % dancer_cnt)
	var z_imp := (load("res://scenes/zombies/imp.tscn") as PackedScene).instantiate() as ZombieBase
	z_imp.setup(DataRegistry.get_zombie("imp")); z_imp.row = 1; z_imp.position = Vector2(900, 220)
	g.add_child(z_imp); z_imp.apply_slow(0.5, 2.0)
	_ok(is_equal_approx(z_imp.speed, 22.0) and z_imp.slow_amount < 0.40, "小鬼僵尸原版移速 22 且具备 30% 减速抗性")

	await _free_game(g)
	RunData.reset_run()



# =============================================================================
# 平衡曲线第一批回归校验
# =============================================================================

func _suite_balance_curve_batch1() -> void:
	print("\n---------- 平衡曲线第一批回归校验 ----------")
	# 1. 四档难度配置单调性与标准基准
	var c_cas := DifficultyConfig.get_tier("casual")
	var c_nor := DifficultyConfig.get_tier("normal")
	var c_hrd := DifficultyConfig.get_tier("hard")
	var c_nht := DifficultyConfig.get_tier("nightmare")
	_ok(is_equal_approx(float(c_nor["hp_mult"]), 1.0) and is_equal_approx(float(c_nor["budget_mult"]), 1.0) and is_equal_approx(float(c_nor["speed_mult"]), 1.0) and is_equal_approx(float(c_nor["interval_mult"]), 1.0) and int(c_nor["sun_bonus"]) == 0 and int(c_nor.get("starting_lives", 0)) == 4, "标准难度回归 1.00 基准且 4 命")
	_ok(float(c_cas["hp_mult"]) < float(c_nor["hp_mult"]) and float(c_nor["hp_mult"]) < float(c_hrd["hp_mult"]) and float(c_hrd["hp_mult"]) < float(c_nht["hp_mult"]), "四档血量倍率严格递进")
	_ok(float(c_cas["budget_mult"]) < float(c_nor["budget_mult"]) and float(c_nor["budget_mult"]) < float(c_hrd["budget_mult"]) and float(c_hrd["budget_mult"]) < float(c_nht["budget_mult"]), "四档预算倍率严格递进")
	_ok(float(c_cas["speed_mult"]) < float(c_nor["speed_mult"]) and float(c_nor["speed_mult"]) < float(c_hrd["speed_mult"]) and float(c_hrd["speed_mult"]) < float(c_nht["speed_mult"]), "四档移速倍率严格递进")
	_ok(float(c_cas["interval_mult"]) > float(c_nor["interval_mult"]) and float(c_nor["interval_mult"]) > float(c_hrd["interval_mult"]) and float(c_hrd["interval_mult"]) > float(c_nht["interval_mult"]), "四档刷怪间隔严格递减")

	# 2. 按难度初始化命数
	var expected_lives := {"casual": 5, "normal": 4, "hard": 3, "nightmare": 3}
	for did in expected_lives:
		RunData.start_brotato_run("gardener", "day_frontyard", did)
		_ok(RunData.run_lives == int(expected_lives[did]), "难度 %s 初始命数 = %d" % [did, int(expected_lives[did])], "实际 %d" % RunData.run_lives)

	# 3. 僵尸基础血量/护甲/威胁值校验
	var z_bas := DataRegistry.get_zombie("basic")
	var z_con := DataRegistry.get_zombie("cone")
	var z_buc := DataRegistry.get_zombie("bucket")
	var z_new := DataRegistry.get_zombie("newspaper")
	var z_ftb := DataRegistry.get_zombie("football")
	var z_zmb := DataRegistry.get_zombie("zomboni")
	_ok(z_bas != null and is_equal_approx(z_bas.max_health, 200.0), "普通僵尸致死血量 = 200")
	_ok(z_con != null and is_equal_approx(z_con.max_health, 200.0) and is_equal_approx(z_con.armor_health, 370.0), "路障僵尸致死 = 200+370")
	_ok(z_buc != null and is_equal_approx(z_buc.max_health, 200.0) and is_equal_approx(z_buc.armor_health, 1100.0) and z_buc.threat_cost == 40, "铁桶僵尸致死 = 200+1100, threat=40")
	_ok(z_new != null and is_equal_approx(z_new.max_health, 200.0) and is_equal_approx(z_new.armor_health, 150.0) and z_new.threat_cost == 60 and ZombieSpawnRanks.classify(z_new) == ZombieSpawnRanks.Rank.T3, "读报僵尸致死 = 200+150, threat=60, 归属T3精英")
	_ok(z_ftb != null and is_equal_approx(z_ftb.max_health, 200.0) and is_equal_approx(z_ftb.armor_health, 1400.0), "橄榄球僵尸致死 = 200+1400")
	_ok(z_zmb != null and is_equal_approx(z_zmb.max_health, 1350.0) and is_equal_approx(z_zmb.armor_health, 0.0), "冰车僵尸基础 = 1350+0")
	var z_pv := DataRegistry.get_zombie("polevault")
	var p_pea_chk := DataRegistry.get_plant("peashooter")
	_ok(z_pv != null and is_equal_approx(z_pv.max_health, 340.0) and p_pea_chk != null and is_equal_approx(z_bas.max_health / p_pea_chk.attack_damage, 10.0) and is_equal_approx(z_bas.max_health * 0.5 / p_pea_chk.attack_damage, 5.0), "撑杆致死 = 340 且豌豆 5 发掉臂 / 10 发击杀普僵")

	# 4. 跨幕无倒退 & 防止2颗3阶豌豆秒杀 & 三幕首领等效血量递进
	RunData.start_brotato_run("gardener", "day_frontyard", "normal")
	RunData.ensure_map_initialized()
	var th := DataRegistry.get_theme("day_frontyard")
	var sp := ZombieSpawner.new()
	add_child(sp)
	await get_tree().process_frame

	var make_node := func(act_i: int, col_i: int, ntype: int, seed_v: int) -> Dictionary:
		var nd := MapNode.new()
		nd.node_type = ntype
		nd.col = col_i
		var rng := RandomNumberGenerator.new(); rng.seed = seed_v
		MapEncounterBuilder.populate_node_blueprint(nd, th, rng, "normal", act_i)
		RunData.current_act = act_i
		sp.start_node_wave(nd.wave_num, th, nd.wave_mod, nd.spawn_entries)
		var threat_sum := 0
		for e in nd.spawn_entries:
			var zd_e := DataRegistry.get_zombie(str((e as Dictionary).get("id", "basic")))
			threat_sum += zd_e.threat_cost if zd_e else 10
		var hm := sp.hp_mult
		var bhm := sp.boss_hp_mult
		sp.is_spawning = false; sp.spawn_queue.clear()
		return {"node": nd, "hp_mult": hm, "boss_hp_mult": bhm, "threat_sum": threat_sum}

	var l_boss := MapGenerator.TOTAL_STEPS
	var l_pre := MapGenerator.TOTAL_STEPS - 2
	var a1_l2: Dictionary = make_node.call(1, 2, MapNode.NodeType.BATTLE, 101)
	var a1_l5: Dictionary = make_node.call(1, l_pre, MapNode.NodeType.BATTLE, 102)
	var a1_l7: Dictionary = make_node.call(1, l_boss, MapNode.NodeType.BOSS, 103)
	var a2_l1: Dictionary = make_node.call(2, 1, MapNode.NodeType.BATTLE, 104)
	var a2_l5: Dictionary = make_node.call(2, l_pre, MapNode.NodeType.BATTLE, 105)
	var a2_l7: Dictionary = make_node.call(2, l_boss, MapNode.NodeType.BOSS, 106)
	var a3_l1: Dictionary = make_node.call(3, 1, MapNode.NodeType.BATTLE, 107)
	var a3_l7: Dictionary = make_node.call(3, l_boss, MapNode.NodeType.BOSS, 108)

	_ok(float(a2_l1["hp_mult"]) > float(a1_l7["hp_mult"]) and float(a3_l1["hp_mult"]) > float(a2_l7["hp_mult"]), "跨幕僵尸血量倍率严格无倒退", "A1B=%.2f->A2=%.2f, A2B=%.2f->A3=%.2f" % [float(a1_l7["hp_mult"]), float(a2_l1["hp_mult"]), float(a2_l7["hp_mult"]), float(a3_l1["hp_mult"])])
	_ok(int(a2_l1["threat_sum"]) > int(a1_l5["threat_sum"]) and int(a3_l1["threat_sum"]) > int(a2_l5["threat_sum"]), "跨幕出怪预算无倒退", "A1L5=%d->A2L1=%d, A2L5=%d->A3L1=%d" % [int(a1_l5["threat_sum"]), int(a2_l1["threat_sum"]), int(a2_l5["threat_sum"]), int(a3_l1["threat_sum"])])
	_ok((a2_l1["node"] as MapNode).sub_waves >= (a1_l5["node"] as MapNode).sub_waves and (a3_l1["node"] as MapNode).sub_waves >= (a2_l5["node"] as MapNode).sub_waves, "跨幕单关小波数单调不回落")

	var basic_hp_a1_l2 := z_bas.max_health * float(a1_l2["hp_mult"])
	var basic_hp_a2_l1 := z_bas.max_health * float(a2_l1["hp_mult"])
	_ok(basic_hp_a1_l2 >= 160.0, "标准 A1-L2 普通僵尸血量 >= 160（拒绝2颗3阶豌豆秒杀）", "实得=%.1f" % basic_hp_a1_l2)
	_ok(basic_hp_a2_l1 >= 290.0, "标准 A2-L1 普通僵尸血量 >= 290（拒绝2颗高伤3阶豌豆秒杀）", "实得=%.1f" % basic_hp_a2_l1)

	var z_b1 := DataRegistry.get_zombie(str((a1_l7["node"] as MapNode).wave_mod.get("boss_id", "football")))
	var z_b2 := DataRegistry.get_zombie(str((a2_l7["node"] as MapNode).wave_mod.get("boss_id", "zomboni")))
	var z_b3 := DataRegistry.get_zombie(str((a3_l7["node"] as MapNode).wave_mod.get("boss_id", "gargantuar")))
	var ehp_b1 := (z_b1.max_health + z_b1.armor_health) * float(a1_l7["hp_mult"]) * float(a1_l7["boss_hp_mult"])
	var ehp_b2 := (z_b2.max_health + z_b2.armor_health) * float(a2_l7["hp_mult"]) * float(a2_l7["boss_hp_mult"])
	var ehp_b3 := (z_b3.max_health + z_b3.armor_health) * float(a3_l7["hp_mult"]) * float(a3_l7["boss_hp_mult"])
	_ok(ehp_b1 < ehp_b2 and ehp_b2 < ehp_b3 and ehp_b3 >= 30000.0, "三幕首领等效血量递进且终局 >= 30000", "B1=%.0f, B2=%.0f, B3=%.0f" % [ehp_b1, ehp_b2, ehp_b3])

	# 5. 原版 PvZ 1.0 专项对齐校验
	var p_pea := DataRegistry.get_plant("peashooter")
	var p_sun := DataRegistry.get_plant("sunflower")
	var p_wal := DataRegistry.get_plant("wallnut")
	var p_tal := DataRegistry.get_plant("tall_nut")
	var p_chm := DataRegistry.get_plant("chomper")
	var p_chr := DataRegistry.get_plant("cherry_bomb")
	var p_puf := DataRegistry.get_plant("puff_shroom")
	var p_sea := DataRegistry.get_plant("sea_shroom")
	var p_3p := DataRegistry.get_plant("threepeater")
	var p_cat := DataRegistry.get_plant("cattail")
	var pvz_plants_ok := (
		p_pea != null and p_pea.sun_cost == 100 and is_equal_approx(p_pea.max_health, 300.0) and is_equal_approx(p_pea.attack_damage, 20.0) and is_equal_approx(p_pea.attack_cooldown, 1.4) and is_equal_approx(p_pea.cooldown_time, 7.5)
		and p_sun != null and p_sun.sun_cost == 50 and is_equal_approx(p_sun.sun_production_interval, 24.0)
		and p_wal != null and p_wal.sun_cost == 50 and is_equal_approx(p_wal.max_health, 4000.0) and is_equal_approx(p_wal.cooldown_time, 30.0)
		and p_tal != null and p_tal.sun_cost == 125 and is_equal_approx(p_tal.max_health, 8000.0) and is_equal_approx(p_tal.cooldown_time, 30.0)
		and p_chm != null and p_chm.sun_cost == 150 and is_equal_approx(p_chm.attack_damage, 40.0) and is_equal_approx(p_chm.attack_cooldown, 24.0)
		and p_chr != null and p_chr.sun_cost == 150 and is_equal_approx(p_chr.explosion_damage, 1800.0) and is_equal_approx(p_chr.cooldown_time, 50.0)
		and p_puf != null and p_puf.sun_cost == 0 and is_equal_approx(StatPipeline.get_plant_stat(p_puf, "sun_cost", 1), 0.0)
		and p_sea != null and p_sea.sun_cost == 0 and is_equal_approx(StatPipeline.get_plant_stat(p_sea, "sun_cost", 1), 0.0)
		and p_3p != null and p_3p.sun_cost == 325
		and p_cat != null and p_cat.sun_cost == 200 and is_equal_approx(p_cat.attack_damage, 25.0) and is_equal_approx(p_cat.cooldown_time, 35.0)
	)
	_ok(pvz_plants_ok, "PvZ1.0 对齐: 核心植物与 0 费小喷/海蘑菇数值精准一致")

	var z_gar := DataRegistry.get_zombie("gargantuar")
	var z_imp := DataRegistry.get_zombie("imp")
	var dps_ok := (
		is_equal_approx(z_bas.attack_damage / z_bas.attack_cooldown, 100.0)
		and is_equal_approx(z_con.attack_damage / z_con.attack_cooldown, 100.0)
		and is_equal_approx(z_buc.attack_damage / z_buc.attack_cooldown, 100.0)
		and is_equal_approx(z_ftb.attack_damage / z_ftb.attack_cooldown, 100.0)
		and is_equal_approx(z_bas.speed, 21.0) and is_equal_approx(z_ftb.speed, 40.0)
		and z_gar != null and is_equal_approx(z_gar.max_health, 3000.0) and is_equal_approx(z_gar.speed, 20.0)
		and z_imp != null and is_equal_approx(z_imp.max_health, 200.0) and is_equal_approx(z_imp.speed, 22.0)
	)
	_ok(dps_ok, "PvZ1.0 对齐: 僵尸 100 DPS、移速与巨人/小鬼原版血量一致")

	var pacing := PvzWavePacingHelper.new()
	var rng_p := RandomNumberGenerator.new(); rng_p.seed = 42
	pacing.start_wave(false, rng_p)
	var cd_norm_ok := pacing.countdown >= 25.0 and pacing.countdown <= 31.0
	var sp_p := ZombieSpawner.new()
	sp_p.wave_active = true; sp_p.is_waiting_for_wave = false; sp_p.is_spawning = false; sp_p.spawn_queue.clear()
	var mock_z := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	mock_z.zombie_data = z_bas; add_child(mock_z); mock_z.current_health = 200.0; mock_z.current_armor_health = 0.0; mock_z.is_active = true
	sp_p.current_batch_initial_hp = 200.0; sp_p.current_batch_refs.assign([weakref(mock_z)])
	var not_early := not pacing.tick(2.0, sp_p) and not pacing.hp_accelerated
	mock_z.current_health = 35.0 # >80% damage dealt
	var fire_early_acc := not pacing.tick(2.5, sp_p) and pacing.hp_accelerated and pacing.countdown <= 2.0
	var triggered := pacing.tick(2.1, sp_p)
	pacing.start_wave(true, rng_p)
	var flag_max_ok := is_equal_approx(pacing.countdown, 45.0)
	mock_z.is_active = false; mock_z.queue_free(); sp_p.free()
	_ok(is_equal_approx(PvzWavePacingHelper.OPENING_PREP_SEC, 18.0) and cd_norm_ok and not_early and fire_early_acc and triggered and flag_max_ok,
		"PvZ1.0 对齐: 动态波次 18s 开局/25-31s 常规/45s 旗帜/4s 后削血提前至<=2s")

	var iz_host := Node2D.new(); add_child(iz_host)
	var iz_imp := IZombieBoardHelper.spawn_iz_zombie(iz_host, load("res://scenes/zombies/imp.tscn") as PackedScene, z_imp, "imp", 0, Vector2(800, 200), false)
	var iz_imp_ok := is_equal_approx(iz_imp.current_health, 70.0) and is_equal_approx(iz_imp.speed, 52.0) and is_equal_approx(z_imp.max_health, 200.0)
	iz_imp.is_active = false; iz_host.queue_free()
	_ok(iz_imp_ok, "PvZ1.0 对齐: 我是僵尸小鬼实例 70HP/52px 且不污染 imp.tres")

	# 6. 中后期防碾压曲线、抗控/抗穿透词缀与双编队多样性校验
	var pg_ok := (
		int(PlantGrowthService.EXP_TO_NEXT[2]) == 3 and int(PlantGrowthService.EXP_TO_NEXT[3]) == 4
		and is_equal_approx(float(PlantGrowthService.TIER_MULT[3]), 1.48)
		and is_equal_approx(float(PlantGrowthService.TIER_MULT[4]), 1.80)
		and is_equal_approx(float(PlantGrowthService.TIER_ATK_CD_MULT[4]), 0.80)
	)
	_ok(pg_ok, "中后期平衡: 高阶植物升阶节奏(1/3/4)与白值乘区收束正确")

	var a1_l1_d: Dictionary = make_node.call(1, 1, MapNode.NodeType.BATTLE, 201)
	var a3_l11_d: Dictionary = make_node.call(3, MapGenerator.TOTAL_STEPS - 1, MapNode.NodeType.BATTLE, 202)
	var hp_curve_ok := (
		is_equal_approx(float(a1_l1_d["hp_mult"]), 1.0)
		and is_equal_approx(float(a2_l1["hp_mult"]), 1.48 * (1.0 + 7 * 0.095 + 49 * 0.0072) * 0.90)
		and float(a3_l11_d["hp_mult"]) >= 10.0
	)
	_ok(hp_curve_ok, "中后期平衡: F1=1.00x / F13(A2L1)过渡后约2.69x / F35(A3)>=10.0x",
		"F1=%.2f F13=%.2f F35=%.2f" % [float(a1_l1_d["hp_mult"]), float(a2_l1["hp_mult"]), float(a3_l11_d["hp_mult"])])

	var z_ten := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_ten.affix_id = "tenacious"; z_ten.setup(z_bas); add_child(z_ten)
	z_ten.apply_slow(0.5, 4.0); var ten_slow := z_ten.slow_timer
	z_ten.apply_stun(2.0, "butter"); var ten_stun := z_ten.stun_timer
	var z_van := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_van.affix_id = "vanguard"; z_van.setup(z_bas); add_child(z_van)
	var affix_new_ok := (
		is_equal_approx(ten_slow, 4.0 * 0.55)
		and is_equal_approx(ten_stun, 2.0 * 0.55)
		and is_equal_approx(ZombieAffix.get_secondary_dmg_mult(z_van), 0.65)
		and z_van.current_armor_health > 0.0
	)
	z_ten.is_active = false; z_ten.queue_free()
	z_van.is_active = false; z_van.queue_free()
	_ok(affix_new_ok, "中后期平衡: tenacious(控时-45%)与vanguard(副伤-35%+甲)词缀生效")

	var a3_nd := a3_l1["node"] as MapNode
	var a3_types := {}
	for e in a3_nd.spawn_entries:
		var zid := str((e as Dictionary).get("id", ""))
		if zid != "" and zid != "flag": a3_types[zid] = true
	var a3_div_ok := ("×" in str(a3_nd.wave_mod.get("squad_name", ""))) and a3_types.size() >= 6
	_ok(a3_div_ok, "中后期多样性: Act3 常规战必开双编队且单关非旗帜怪种 >= 6",
		"squad=%s types=%d" % [str(a3_nd.wave_mod.get("squad_name", "")), a3_types.size()])

	sp.queue_free()
	await get_tree().process_frame
	RunData.reset_run()



func _suite_p0_visual_assets() -> void:
	var tiles_ok := true
	for tt: int in [
		TerrainRule.TerrainType.POWER_TILE,
		TerrainRule.TerrainType.SUN_TILE,
		TerrainRule.TerrainType.LAVA_TILE,
		TerrainRule.TerrainType.ICE,
		TerrainRule.TerrainType.WATER,
		TerrainRule.TerrainType.GRAVE,
	]:
		var tx := TerrainTileVisuals.get_tile_texture(tt)
		if tx == null or tx.resource_path == "" or tx.get_size() != Vector2(96, 110):
			tiles_ok = false
	_ok(tiles_ok, "P0 特殊地形砖块 6 张均为外部 PNG 且尺寸 96x110")

	var checks := [
		["res://assets/ui/icon_bullet_time.png", Vector2(128, 128)],
		["res://assets/ui/zen_glove_grab.png", Vector2(80, 80)],
		["res://assets/effects/bullet_time_frame.png", Vector2(1280, 720)],
		["res://assets/effects/bullet_time_ripple.png", Vector2(384, 384)],
		["res://assets/effects/focus_lock_badge.png", Vector2(96, 96)],
		["res://assets/effects/focus_ground_ring.png", Vector2(256, 144)],
	]
	var tac_ok := true
	for item: Array in checks:
		var t: Texture2D = VisualAssets.get_texture(str(item[0]))
		if t == null or t.get_size() != (item[1] as Vector2):
			tac_ok = false
	_ok(tac_ok and GloveVisuals.get_grab_texture() != GloveVisuals.get_open_texture(), "P0 时停/手套/集火 6 张新贴图存在、尺寸正确且抓握手套独立生效")

	var weather_paths := [
		"res://assets/weather/fog_wall.png",
		"res://assets/weather/fog_puff_0.png",
		"res://assets/weather/rain_sheet.png",
		"res://assets/weather/rain_splash_1.png",
		"res://assets/weather/wind_leaf_sheet.png",
		"res://assets/weather/fly_grass_sheet.png",
		"res://assets/weather/puddle_1.png",
		"res://assets/weather/cloud_1.png",
		"res://assets/weather/light_glow.png",
		"res://assets/weather/lightning_flash.png",
		"res://assets/weather/snowflakes.png",
	]
	var wx_ok := true
	for wp: String in weather_paths:
		if VisualAssets.get_texture(wp) == null:
			wx_ok = false
	var w_icons_ok := true
	for wip: String in [
		"res://assets/weather/icon_clear.png", "res://assets/weather/icon_heatwave.png",
		"res://assets/weather/icon_overcast.png", "res://assets/weather/icon_rain.png",
		"res://assets/weather/icon_thunder.png", "res://assets/weather/icon_snow.png",
		"res://assets/weather/icon_blizzard.png", "res://assets/weather/icon_hail.png",
		"res://assets/weather/icon_haze_fog.png", "res://assets/weather/icon_dense_fog.png",
		"res://assets/weather/icon_wind.png",
	]:
		var wit := VisualAssets.get_texture(wip)
		if wit == null or wit.get_size() != Vector2(64, 64):
			w_icons_ok = false
	var w_vfx_ok := true
	for wvp: String in [
		"res://assets/weather/cloud_overcast.png", "res://assets/weather/cloud_storm.png",
		"res://assets/weather/puddle_var.png", "res://assets/weather/frost_patch.png",
		"res://assets/weather/wind_leaf.png", "res://assets/weather/hailstone.png",
		"res://assets/weather/petal_flake.png", "res://assets/weather/fog_puff.png",
		"res://assets/weather/hail_impact.png", "res://assets/weather/lightning_bolt.png",
	]:
		if VisualAssets.get_texture(wvp) == null:
			w_vfx_ok = false
	var wcat_icon_ok := true
	for pk: String in WeatherCatalog.PRIMARY_DEFS.keys():
		var pip := str((WeatherCatalog.PRIMARY_DEFS[pk] as Dictionary).get("icon", ""))
		if not pip.begins_with("res://assets/weather/icon_") or VisualAssets.get_texture(pip) == null:
			wcat_icon_ok = false
	for ok_id: String in ["haze_fog", "dense_fog"]:
		var oip := str((WeatherCatalog.OVERLAY_DEFS[ok_id] as Dictionary).get("icon", ""))
		if not oip.begins_with("res://assets/weather/icon_") or VisualAssets.get_texture(oip) == null:
			wcat_icon_ok = false
	wcat_icon_ok = wcat_icon_ok and str((WeatherCatalog.PRIMARY_DEFS["blizzard"] as Dictionary).get("icon", "")) != str((WeatherCatalog.PRIMARY_DEFS["snow"] as Dictionary).get("icon", ""))
	wcat_icon_ok = wcat_icon_ok and str((WeatherCatalog.PRIMARY_DEFS["hail"] as Dictionary).get("icon", "")) != "res://assets/weather/icon_wind.png"
	var grave_ok := true
	for gi in range(6):
		var gtx := VisualAssets.get_texture("res://assets/tiles/grave_var_%d.png" % gi)
		if gtx == null:
			grave_ok = false
	_ok(wx_ok and grave_ok and w_icons_ok and w_vfx_ok and wcat_icon_ok, "天气贴图集、21 张新版天候贴图/HUD图标映射与 6 款原生墓碑变体均有效加载")


func _suite_weather_ecology_phase1() -> void:
	print("\n---------- U. 生态天气与微生态适应性（第一阶段） ----------")
	# 1. 气象前置与状态迁移约束
	_ok(not WeatherCatalog.can_transition("clear", "thunderstorm", false, "day"), "晴天禁止直接跳变为雷暴")
	_ok(not WeatherCatalog.can_transition("clear", "blizzard", true, "day"), "晴天禁止直接跳变为暴风雪")
	_ok(WeatherCatalog.can_transition("clear", "overcast", false, "day") and WeatherCatalog.can_transition("overcast", "rain", false, "day") and WeatherCatalog.can_transition("rain", "thunderstorm", false, "day"), "晴天->阴天->暴雨->雷暴自然前置链合法")
	_ok(WeatherCatalog.can_transition("overcast", "snow", true, "day") and WeatherCatalog.can_transition("snow", "blizzard", true, "day"), "极寒阴天->降雪->暴风雪链合法")
	_ok(WeatherCatalog.resolve_overlay_for_primary("blizzard", "dense_fog", "night") == "none", "暴风雪自动吹散静止浓雾")
	_ok(WeatherCatalog.resolve_overlay_for_primary("rain", "dense_fog", "night") == "haze_fog", "暴雨将浓雾降级为轻度雨雾")
	_ok(WeatherCatalog.get_target_darkness("thunderstorm", "day", 1.0) <= 0.50 and WeatherCatalog.get_target_darkness("thunderstorm", "night", 1.0) >= 0.72, "雷暴暗度受白昼/黑夜时辰正确调制")

	# 验证三幕路线图天气演进全部符合前置约束
	var plan_ok := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	for act_i in [1, 2, 3]:
		var m := MapGenerator.generate_run_map("day_frontyard", 500 + act_i, "normal", act_i)
		for layer in m:
			for n_v in layer:
				var mn := n_v as MapNode
				if mn == null or not mn.is_combat_node():
					continue
				var tl: Array = mn.env_hazard.get("timeline", []) as Array
				if tl.is_empty():
					plan_ok = false
				for ti in range(1, tl.size()):
					var p0 := str((tl[ti - 1] as Dictionary).get("primary", ""))
					var p1 := str((tl[ti] as Dictionary).get("primary", ""))
					if not WeatherCatalog.can_transition(p0, p1, bool(mn.env_hazard.get("is_cold", false)), mn.time_of_day):
						plan_ok = false
	_ok(plan_ok, "三幕爬塔地图节点生成的天气演进链全部满足气象前置")

	# 2. 梯度雾霾与局部破雾 + 暴雨深水坑禁种/沤根 + 暴风雪/酷暑植物适应性
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.deck.clear()
	for pid in ["peashooter", "snow_pea", "torchwood", "sunflower", "puff_shroom", "fume_shroom", "jalapeno"]:
		RunData.add_plant_card(pid, 1, true)
	var g = await _spawn_game()
	if g == null:
		_ok(false, "生态第一阶段测试进入战斗失败")
		return
	var env := g.get("environment_controller") as EnvironmentController
	var grid := g.get("grid_manager") as GridManager
	var hud := g.get("hud") as HUD
	_ok(env != null and hud != null and hud.weather_pill != null, "战斗已挂载 EnvironmentController 与 WeatherHudPill")

	# 2a. 梯度雾霾（近清 -> 中蒙尘隐藏血条 -> 远隐匿，且火炬破雾）
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var p_c0 := grid.grid_to_world(1, 0)
	var p_c4 := grid.grid_to_world(1, 4)
	var p_c8 := grid.grid_to_world(1, 8)
	var v0 := env.get_fog_visibility_at(p_c0)
	var v4 := env.get_fog_visibility_at(p_c4)
	var v8 := env.get_fog_visibility_at(p_c8)
	_ok(v0 >= 0.95 and v4 > 0.15 and v4 < 0.85 and v8 <= 0.05 and v0 > v4 and v4 > v8, "雾霾可见度呈现近清远浓连续梯度衰减 (v0=%.2f v4=%.2f v8=%.2f)" % [v0, v4, v8])

	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var zm := zps.instantiate()
	zm.setup(DataRegistry.get_zombie("basic"))
	zm.row = 1; zm.custom_speed_mult = 0.0; zm.position = p_c4
	g.add_child(zm)
	await get_tree().process_frame
	zm.take_damage(20.0, "normal")
	await get_tree().process_frame
	_ok(zm.visible and zm.modulate.a > 0.15 and zm.modulate.a < 0.70 and not zm.health_bar.visible, "中雾区僵尸半透明显形且隐藏血条细节")

	g.current_sun = 1000
	g.try_place_selected_at(Vector2i(4, 1), _deck_index("torchwood"))
	await _wait(0.16)
	var v4_lit := env.get_fog_visibility_at(p_c4)
	_ok(v4_lit >= 0.80, "火炬树桩部署至雾区后局部破雾拉升可见度 (%.2f -> %.2f)" % [v4, v4_lit])
	if is_instance_valid(zm): zm.queue_free()

	# 2b. 暴雨深水坑阻挡陆生种植 + 沤根伤害 + 辣椒蒸干
	env.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g)
	g.try_place_selected_at(Vector2i(2, 2), _deck_index("peashooter"))
	var pea_wet := grid.get_plant_at(2, 2) as PlantBase
	env.soil.set_cell_puddle_for_test(2, 3, 2)
	var place_chk := env.can_place_plant_eco(2, 3, DataRegistry.get_plant("peashooter"))
	_ok(not bool(place_chk.get("ok", true)), "Lv.2 深水坑禁止直接种植陆生植物")
	env.soil.set_cell_puddle_for_test(2, 2, 2)
	var hp_before_rot := pea_wet.current_health
	await _wait(0.65)
	_ok(is_instance_valid(pea_wet) and pea_wet.current_health < hp_before_rot and pea_wet.eco_status == "waterlogged", "Lv.2 深水坑触发陆生植物沤根持续掉血")
	env.on_row_flame(2)
	_ok(int(env.get_cell_eco(2, 3).get("puddle_level", 0)) <= 1, "火爆辣椒整行烈焰可蒸干并降低深水坑等级")

	# 2c. 暴风雪寒冰增强、普通减速与火炬 3x3 保暖免疫
	env.soil.set_cell_puddle_for_test(2, 2, 0)
	env.apply_hazard(EnvironmentService.get_hazard_template("clear"), g)
	g.try_place_selected_at(Vector2i(1, 0), _deck_index("peashooter"))
	g.try_place_selected_at(Vector2i(2, 0), _deck_index("snow_pea"))
	var cold_pea := grid.get_plant_at(0, 1) as PlantBase
	var blizz_snow := grid.get_plant_at(0, 2) as PlantBase
	var clear_pea_cd := cold_pea.get_effective_stat("attack_cooldown")

	env.apply_hazard(EnvironmentService.get_hazard_template("blizzard"), g)
	env.soil.refresh_temperature(grid, "blizzard", "day")
	await get_tree().process_frame
	var cold_pea_cd := cold_pea.get_effective_stat("attack_cooldown")
	var snow_dmg := blizz_snow.get_effective_stat("attack_damage")
	_ok(snow_dmg > float(DataRegistry.get_plant("snow_pea").attack_damage) * 1.15, "暴风雪大幅提升寒冰射手伤害 (%.1f)" % snow_dmg)
	_ok(cold_pea_cd > clear_pea_cd * 1.15, "暴风雪削弱无热源豌豆射手攻速 (cd %.2f > 晴天 %.2f)" % [cold_pea_cd, clear_pea_cd])
	g.try_place_selected_at(Vector2i(1, 1), _deck_index("torchwood"))
	env.soil.refresh_temperature(grid, "blizzard", "day")
	var warmed_cd := cold_pea.get_effective_stat("attack_cooldown")
	_ok(env.soil.is_cell_warmed(0, 1) and warmed_cd < clear_pea_cd, "火炬 3x3 热源使相邻格免除暴雪寒冷并小幅加速 (cd=%.2f < %.2f)" % [warmed_cd, clear_pea_cd])

	# 2d. 酷暑烧根（菌菇烧根、向日葵提速）与黑夜菌菇增强
	env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), g)
	g.try_place_selected_at(Vector2i(0, 4), _deck_index("puff_shroom"))
	g.try_place_selected_at(Vector2i(1, 4), _deck_index("sunflower"))
	var puff := grid.get_plant_at(4, 0) as PlantBase
	var sf := grid.get_plant_at(4, 1) as PlantBase
	env.soil.refresh_temperature(grid, "heatwave", "day")
	var puff_hp0 := puff.current_health
	await _wait(0.65)
	_ok(is_instance_valid(puff) and puff.current_health < puff_hp0 and puff.eco_status == "scorched", "晴热酷暑触发菌菇高温烧根掉血 (hp %.1f -> %.1f)" % [puff_hp0, puff.current_health])
	_ok(WeatherAdaptability.get_sun_interval_mult(sf) < 0.92, "晴热酷暑加快向日葵产阳间隔 (mult=%.2f)" % WeatherAdaptability.get_sun_interval_mult(sf))

	env.time_of_day = "night"
	env.force_transition_to("clear", "none", true)
	g.try_place_selected_at(Vector2i(2, 4), _deck_index("fume_shroom"))
	var fume := grid.get_plant_at(4, 2) as PlantBase
	_ok(fume.get_effective_stat("attack_damage") > float(DataRegistry.get_plant("fume_shroom").attack_damage) * 1.10, "黑夜环境提升菌菇伤害 (%.1f)" % fume.get_effective_stat("attack_damage"))
	_ok(WeatherAdaptability.get_grow_speed_mult(fume) > 1.30, "黑夜环境大幅加快阳光菇成长速率 (mult=%.2f)" % WeatherAdaptability.get_grow_speed_mult(fume))

	await _free_game(g)


func _suite_eco_plants_phase2() -> void:
	print("\n---------- W. 第二阶段 8 株核心生态植物 + 套底托举 + 图鉴 ----------")
	_ok(DataRegistry.get_all_plant_ids().size() >= 27, "植物总数 >= 27", "实际 %d" % DataRegistry.get_all_plant_ids().size())
	var p2_ids := ["lily_pad", "flower_pot", "cattail", "sea_shroom", "plantern", "umbrella_leaf", "magnet_shroom", "blover"]
	for pid in p2_ids:
		var card_tex := VisualAssets.get_plant_card_texture(pid)
		var sf := VisualAssets.get_plant_frames(pid)
		_ok(card_tex != null and card_tex.get_size() == Vector2(100, 140), "新植物 %s 原生种子卡 100x140 存在" % pid)
		_ok(sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") >= 4, "新植物 %s idle 帧动画有效" % pid)
		_ok(DataRegistry.get_plant(pid).rarity in StarterShopService.RARITY_ORDER and not PlantGrowthService.get_tier_trait(pid, 4).is_empty(), "新植物 %s 拥有稀有度分级与 4 阶特性" % pid)
	_ok(VisualAssets.get_plant_frames("umbrella_leaf").has_animation("attack") and VisualAssets.get_plant_frames("magnet_shroom").has_animation("digest") and VisualAssets.get_plant_frames("magnet_shroom").has_animation("attack"), "保护伞/磁力菇多状态动画目录齐全")

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.card_slots = 12
	RunData.deck.clear()
	for pid in ["lily_pad", "flower_pot", "cattail", "sea_shroom", "plantern", "umbrella_leaf", "magnet_shroom", "blover"]:
		RunData.add_plant_card(pid, 1, true)
	for pid in ["peashooter", "sunflower", "puff_shroom"]:
		RunData.add_plant_card(pid, 1, true)
	var g := await _spawn_game()
	if g == null:
		_ok(false, "第二阶段测试进入战斗失败"); return
	g.current_sun = 3000; g.lives = 999
	var env := g.get("environment_controller") as EnvironmentController
	var grid := g.get("grid_manager") as GridManager

	# 1. 睡莲套底托举：Lv.2深水坑中已在沤根的豌豆，直接对格放睡莲不铲原株并立刻脱离沤根
	env.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g)
	g.try_place_selected_at(Vector2i(2, 1), _deck_index("peashooter"))
	var pea_lifted := grid.get_plant_at(1, 2) as PlantBase
	env.soil.set_cell_puddle_for_test(1, 2, 2)
	await _wait(0.60)
	_ok(pea_lifted != null and pea_lifted.eco_status == "waterlogged", "Lv.2 深水坑触发陆生植物水涝沤根")
	var lp_idx := _deck_index("lily_pad")
	RunData.deck[lp_idx]["star"] = 3
	g.try_place_selected_at(Vector2i(2, 1), lp_idx)
	var cell_12 := grid.get_cell(1, 2)
	_ok(cell_12 != null and cell_12.has_carrier() and cell_12.get_carrier_id() == "lily_pad" and cell_12.current_plant == pea_lifted and pea_lifted != null and pea_lifted.carrier_id == "lily_pad", "睡莲成功对已占地豌豆实施套底托举")
	if pea_lifted != null:
		var base_pea_cd := DataRegistry.get_plant("peashooter").attack_cooldown
		var hp_after_lift := pea_lifted.current_health
		await _wait(0.65)
		_ok(pea_lifted.eco_status != "waterlogged" and pea_lifted.current_health >= hp_after_lift and pea_lifted.get_effective_stat("attack_cooldown") < base_pea_cd, "套底托举睡莲后免疫沤根且享 3 阶托莲攻速加成")
		var lp_node := cell_12.carrier_plant as LilyPad
		if lp_node != null:
			lp_node.carrier_shield_hp = 120.0
			var hp_pre_bite := pea_lifted.current_health
			pea_lifted.take_damage(45.0)
			_ok(is_equal_approx(pea_lifted.current_health, hp_pre_bite) and lp_node.carrier_shield_hp < 80.0, "4阶睡莲 120 护盾成功代上方植物吸收啃食伤害")

	# 2. 花盆套底托举：酷暑高温下小喷菇放花盆隔绝烧根 + 4阶返+15☀
	env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), g)
	g.try_place_selected_at(Vector2i(1, 4), _deck_index("puff_shroom"))
	var puff_hot := grid.get_plant_at(4, 1) as PlantBase
	env.soil.refresh_temperature(grid, "heatwave", "day")
	await _wait(0.60)
	_ok(puff_hot != null and puff_hot.eco_status == "scorched", "酷暑下无隔热小喷菇触发高温烧根")
	var pot_idx := _deck_index("flower_pot")
	RunData.deck[pot_idx]["star"] = 4
	var sun_before_pot: int = g.current_sun
	g.try_place_selected_at(Vector2i(1, 4), pot_idx)
	var pot_cost := int(round(StatPipeline.get_plant_stat(DataRegistry.get_plant("flower_pot"), "sun_cost", 4, 0, 0)))
	_ok(grid.get_cell(4, 1).get_carrier_id() == "flower_pot" and g.current_sun == sun_before_pot - pot_cost + 15, "花盆成功套底托举小喷菇且 4 阶返还 +15☀")
	if puff_hot != null:
		var hp_puff_lifted := puff_hot.current_health
		await _wait(0.65)
		_ok(puff_hot.eco_status != "scorched" and is_equal_approx(puff_hot.current_health, hp_puff_lifted), "花盆托举后小喷菇彻底隔绝酷暑烧根")

	# 3. 猫尾草水坑直种 + 全图跨路追踪尖刺
	env.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g)
	env.soil.set_cell_puddle_for_test(0, 2, 2)
	g.try_place_selected_at(Vector2i(2, 0), _deck_index("cattail"))
	var cat := grid.get_plant_at(0, 2) as Cattail
	_ok(cat != null and cat.get_effective_stat("attack_cooldown") < DataRegistry.get_plant("cattail").attack_cooldown, "猫尾草可直接种于 Lv.2 深水坑且享水生攻速提升")
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var z_cross := zps.instantiate() as ZombieBase
	z_cross.setup(DataRegistry.get_zombie("basic")); z_cross.row = 4; z_cross.custom_speed_mult = 0.0; z_cross.position = grid.grid_to_world(4, 7)
	g.add_child(z_cross); await get_tree().process_frame
	var zc_hp0 := z_cross.current_health
	if cat != null:
		cat.attack_timer = 0.01
	await _wait_until(func() -> bool: return not is_instance_valid(z_cross) or z_cross.current_health < zc_hp0, 2.4, 0.05)
	_ok(not is_instance_valid(z_cross) or z_cross.current_health < zc_hp0, "猫尾草跨全图击中第5路僵尸")
	if is_instance_valid(z_cross): z_cross.queue_free()

	# 4. 水兵菇仅限水面/水坑 & 干涸脱水
	env.apply_hazard(EnvironmentService.get_hazard_template("clear"), g)
	env.soil.set_cell_puddle_for_test(3, 1, 0)
	var sea_dry_chk := env.can_place_plant_eco(3, 1, DataRegistry.get_plant("sea_shroom"))
	_ok(not bool(sea_dry_chk.get("ok", true)), "水兵菇禁止直接种在干燥草地上")
	env.soil.set_cell_puddle_for_test(3, 1, 1)
	g.try_place_selected_at(Vector2i(1, 3), _deck_index("sea_shroom"))
	var ss := grid.get_plant_at(3, 1) as SeaShroom
	_ok(ss != null, "水兵菇可在 Lv.1 浅水坑成功种植")
	env.soil.set_cell_puddle_for_test(3, 1, 0)
	await _wait(0.25)
	_ok(ss != null and is_instance_valid(ss) and ss.is_dry and ss.eco_status == "dehydrated", "水坑干涸后水兵菇进入缺水减益状态且不会枯萎死亡")

	# 5. 路灯花破雾 + 3x3 向日葵产阳 +25% + 3阶照亮易伤
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var fog_mid := grid.grid_to_world(2, 5)
	var vis_before := env.get_fog_visibility_at(fog_mid)
	var pl_idx := _deck_index("plantern")
	RunData.deck[pl_idx]["star"] = 3
	g.try_place_selected_at(Vector2i(5, 2), pl_idx)
	g.try_place_selected_at(Vector2i(4, 2), _deck_index("sunflower"))
	await _wait(0.18)
	var vis_after := env.get_fog_visibility_at(fog_mid)
	var sf_boost := grid.get_plant_at(2, 4) as PlantBase
	_ok(vis_after >= 0.85 and vis_before < 0.65, "路灯花恒定破雾将 2.5 格范围可见度提至 >=0.85 (%.2f -> %.2f)" % [vis_before, vis_after])
	_ok(sf_boost != null and sf_boost.get_effective_stat("sun_production") > float(DataRegistry.get_plant("sunflower").sun_production) * 1.15, "路灯花 3x3 提升向日葵产量 +25%")
	var z_lit := zps.instantiate() as ZombieBase
	z_lit.setup(DataRegistry.get_zombie("basic")); z_lit.row = 2; z_lit.custom_speed_mult = 0.0; z_lit.position = fog_mid
	g.add_child(z_lit); await get_tree().process_frame
	var zl_hp0 := z_lit.current_health
	z_lit.take_damage(50.0, "normal")
	_ok(zl_hp0 - z_lit.current_health >= 55.0, "3阶路灯花照亮范围内僵尸受到伤害 +12%")
	z_lit.queue_free()

	# 6. 叶子保护伞三防（格挡冰雹、暴雨减积水、酷暑遮阴）
	env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), g)
	g.try_place_selected_at(Vector2i(5, 3), _deck_index("umbrella_leaf"))
	var umb := grid.get_plant_at(3, 5) as UmbrellaLeaf
	env.soil.refresh_temperature(grid, "heatwave", "day")
	var t_shaded := float(env.get_cell_eco(3, 5).get("temp_c", 40.0))
	var t_unshaded := float(env.get_cell_eco(0, 8).get("temp_c", 40.0))
	_ok(umb != null and t_unshaded - t_shaded >= 7.5, "叶子保护伞酷暑下为 3x3 区域遮阴降温 -8°C (%.1f -> %.1f)" % [t_unshaded, t_shaded])
	if umb != null:
		var umb_hp0 := umb.current_health
		WeatherStrikeHelper.drop_hail_impact(get_tree(), g, null)
		_ok(EcoAuraHelper.find_covering_umbrella(grid, 3, 5) == umb and umb.current_health == umb_hp0, "叶子保护伞覆盖范围内成功拦截冰雹砸击")

	# 7. 磁力菇吸铁桶 + 雷暴避雷针感电链
	env.apply_hazard(EnvironmentService.get_hazard_template("clear"), g)
	g.try_place_selected_at(Vector2i(6, 1), _deck_index("magnet_shroom"))
	var mag := grid.get_plant_at(1, 6) as MagnetShroom
	var z_bkt := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	z_bkt.setup(DataRegistry.get_zombie("bucket")); z_bkt.row = 1; z_bkt.custom_speed_mult = 0.0; z_bkt.position = grid.grid_to_world(1, 7)
	g.add_child(z_bkt); await _wait(0.25)
	_ok(mag != null and z_bkt.current_armor_health < float(DataRegistry.get_zombie("bucket").armor_health) * 0.5 and mag.digest_timer > 0.0, "磁力菇吸除附近铁桶护甲并进入消化冷却")
	var held_ok := mag != null and mag._held_sprites.size() == 1 and is_instance_valid(mag._held_sprites[0])
	var no_pop_debris := true
	for ch in g.get_children():
		if ch is ZombieDeathFX._PhysicsDebris:
			no_pop_debris = false
	await _wait(0.32)
	var arrived_ok := held_ok and mag._held_sprites[0].position.distance_to(Vector2(6.0, -26.0)) < 12.0
	_ok(held_ok and no_pop_debris and arrived_ok, "磁力菇将铁桶弧线吸附到自身磁冠上且不再触发铁桶被打落动画",
		"held=%s no_pop=%s arrived=%s" % [str(held_ok), str(no_pop_debris), str(arrived_ok)])
	env.apply_hazard(EnvironmentService.get_hazard_template("thunderstorm"), g)
	env.soil.set_cell_puddle_for_test(1, 7, 1)
	var zb_hp0 := z_bkt.current_health + z_bkt.current_armor_health
	var rod := EcoAuraHelper.find_lightning_rod(grid, grid.grid_to_world(1, 7))
	_ok(mag != null and rod == mag, "雷暴落雷触发磁力菇 300px 避雷针引雷判定")
	if rod != null and rod.has_method("on_lightning_absorbed"):
		rod.call("on_lightning_absorbed", get_tree(), g, env.soil)
	var zb_hp1 := z_bkt.current_health + z_bkt.current_armor_health
	_ok(mag != null and mag.digest_timer == 0.0 and mag._held_sprites.is_empty() and zb_hp0 - zb_hp1 >= 90.0, "磁力菇引雷立刻重置消化并释放水坑 1.5× 感电链 (伤=%.1f)" % (zb_hp0 - zb_hp1))
	if is_instance_valid(z_bkt): z_bkt.queue_free()

	# 8. 三叶草吹雾 8s + 击退 + 6s 顺风（弹速+25%、蒸发水坑）
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var z_wind := zps.instantiate() as ZombieBase
	z_wind.setup(DataRegistry.get_zombie("basic")); z_wind.row = 4; z_wind.custom_speed_mult = 0.0; z_wind.position = Vector2(760, grid.grid_to_world(4, 5).y)
	g.add_child(z_wind)
	var zw_x0 := z_wind.position.x
	var bl_idx := _deck_index("blover")
	RunData.deck[bl_idx]["star"] = 4
	g.try_place_selected_at(Vector2i(3, 4), bl_idx)
	await _wait(0.65)
	_ok(env.tailwind_timer > 4.0 and env.get_projectile_wind_mult() >= 1.24, "三叶草激活 6s 顺风且全队弹速倍率提至 1.25")
	_ok(z_wind.position.x > zw_x0 + 80.0 and env.get_fog_visibility_at(grid.grid_to_world(2, 8)) >= 0.85, "三叶草驱散全图迷雾并向右击退僵尸")
	if is_instance_valid(z_wind): z_wind.queue_free()

	# 9. 商店对策推荐 + DeckAdvisor + 植物图鉴 UI 烟雾验证
	var nd_rain := MapNode.new()
	nd_rain.col = 1; nd_rain.node_type = MapNode.NodeType.BATTLE
	nd_rain.env_hazard = EnvironmentService.get_hazard_template("rainstorm")
	var adv_rain := DeckAdvisor.analyze_node_warnings([{"plant_id": "peashooter", "star": 1}], nd_rain)
	_ok(bool(adv_rain.get("has_warning", false)) and "睡莲" in str(adv_rain.get("summary", "")), "DeckAdvisor 能提示暴雨缺少水生/睡莲对策")
	var root_n := MapNode.new(); root_n.col = 0; root_n.connected_nodes.append(nd_rain)
	var ctags := MapGenerator.get_upcoming_counter_tags(root_n, 2)
	_ok("rain" in ctags, "MapGenerator 前瞻标签识别未来暴雨节点")

	var alm := PlantAlmanacOverlay.new()
	get_tree().root.add_child(alm); await get_tree().process_frame
	alm.set_filter("eco")
	_ok(alm._card_btns.has("lily_pad") and alm._card_btns.has("umbrella_leaf") and alm._card_btns.has("blover"), "植物图鉴支持生态/承载筛选与 27 株展示")
	alm.queue_free(); await get_tree().process_frame

	await _free_game(g)
	RunData.reset_run()



# =============================================================================
# Phase 1 原版素材移植（戴夫商店 / 节点图标 / 经典饰品 / 摇奖机 / 砸罐子）
# =============================================================================

func _suite_phase1_pvz_port() -> void:
	print("\n---------- Phase 1 原版素材移植 ----------")
	RunData.reset_run()


	# 1. 原版提取素材纹理存在与可加载校验
	var tex_paths := [
		"res://assets/ui/store/store_bg_day.jpg",
		"res://assets/ui/store/store_bg_night.jpg",
		"res://assets/ui/store/dave_car_open.png",
		"res://assets/ui/store/dave_car_closed.png",
		"res://assets/ui/store/dave_car_node.png",
		"res://assets/ui/store/store_sign.png",
		"res://assets/ui/store/store_price_tag.png",
		"res://assets/ui/store/store_speech_bubble.png",
		"res://assets/ui/store/coin_bank.png",
		"res://assets/ui/store/lock.png",
		"res://assets/ui/store/lock_open.png",
		"res://assets/ui/store/first_aid_wallnut.png",
		"res://assets/ui/map_nodes/node_rest_garden.png",
		"res://assets/ui/map_nodes/node_treasure_present.png",
		"res://assets/ui/map_nodes/node_event_note.png",
		"res://assets/ui/map_nodes/node_boss_trophy.png",
		"res://assets/ui/events/slot_machine_overlay.png",
		"res://assets/ui/events/vase_mystery.png",
		"res://assets/ui/events/vase_mystery_open.png",
		"res://assets/ui/events/vase_plant.png",
		"res://assets/ui/events/vase_plant_open.png",
		"res://assets/ui/events/moneybag.png",
		"res://assets/items/pvz/taco.png",
		"res://assets/items/pvz/rake.png",
		"res://assets/items/pvz/tree_food.png",
		"res://assets/items/pvz/big_brain.png",
	]
	var all_tex_ok := true
	for p in tex_paths:
		if VisualAssets.get_texture(p) == null:
			all_tex_ok = false
			break
	_ok(all_tex_ok, "Phase 1 全部 %d 张原版 UI/事件/饰品纹理可正常加载" % tex_paths.size())

	# 2. 新饰品与原版图标替换校验
	for iid in ["dave_taco", "garden_rake", "tree_wisdom_food", "golden_fertilizer", "dave_toolbox", "brain_magnet"]:
		var it := DataRegistry.get_item(iid)
		_ok(it != null and it.price > 0 and not it.synergy_tags.is_empty() and VisualAssets.get_texture(it.icon_path) != null, "饰品配置与原版图标有效: " + iid)

	# 3. 卷饼85折与智慧树养料+25%经验
	var sample_pd := DataRegistry.get_plant("repeater")
	var base_price := EconomyService.get_plant_offer_price(sample_pd, 1, 1, 1.0)
	RunData.acquire_item(DataRegistry.get_item("dave_taco"))
	var taco_price := EconomyService.get_plant_offer_price(sample_pd, 1, 1, 1.0)
	_ok(taco_price < base_price, "戴夫卷饼提供商店永久 88 折 (%d -> %d)" % [base_price, taco_price])
	RunData.acquire_item(DataRegistry.get_item("tree_wisdom_food"))
	var bc_res := RunData.add_brain_cells(100)
	_ok(int(bc_res.get("added", 0)) == 125 and RunData.total_brain_cells >= 125, "智慧树养料将脑细胞经验提升至 125%% (累计=%d)" % RunData.total_brain_cells)

	# 4. 商店戴夫后备箱UI与进店回血/全满返金
	RunData.run_lives = 4
	RunData.gold = 50
	RunData.saved_shop_offers.clear()
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	get_tree().root.add_child(shop)
	await get_tree().process_frame
	_ok(RunData.run_lives == 5, "持卷饼首次进店恢复 +1 生命")
	_ok(shop.shop_panel.get_node_or_null("DaveTrunkBg") != null and shop.shop_panel.get_node_or_null("DaveSignIcon") != null, "商店渲染戴夫后备箱背景与木牌招牌")
	var first_card := shop.offers_container.get_child(0) if shop.offers_container.get_child_count() > 0 else null
	_ok(first_card != null and first_card.get_node_or_null("PriceTagBg") != null, "商品卡挂载原版黄色报价标签")
	for o in shop.current_offers:
		o["sold"] = true
	ShopThemeHelper.update_shop_visuals(shop, shop.current_offers)
	var trunk_sp := shop.shop_panel.get_node("DaveTrunkBg") as TextureRect
	_ok(trunk_sp.texture == VisualAssets.get_texture("res://assets/ui/store/dave_car_closed.png"), "货架售罄后戴夫车切换为关门贴图")
	shop.queue_free()
	await get_tree().process_frame

	# 5. 地图节点图标校验
	var lsel := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	get_tree().root.add_child(lsel)
	await get_tree().process_frame
	var mn_shop := MapNode.new(); mn_shop.node_type = MapNode.NodeType.SHOP
	var mn_rest := MapNode.new(); mn_rest.node_type = MapNode.NodeType.REST
	var mn_slot := MapNode.new(); mn_slot.node_type = MapNode.NodeType.EVENT; mn_slot.event_id = "dave_slot_machine"
	var mn_vase := MapNode.new(); mn_vase.node_type = MapNode.NodeType.EVENT; mn_vase.event_id = "vase_breaker"
	_ok(lsel._get_node_icon(mn_shop) == VisualAssets.get_texture("res://assets/ui/map_nodes/sts/node_shop.png"), "商店节点显示 PvZ×尖塔钱袋铁锅图标")
	_ok(lsel._get_node_icon(mn_rest) == VisualAssets.get_texture("res://assets/ui/map_nodes/sts/node_rest.png"), "休整节点显示 PvZ×尖塔禅境水壶图标")
	_ok(lsel._get_node_icon(mn_slot) == VisualAssets.get_texture("res://assets/ui/events/slot_machine_overlay.png"), "摇奖机事件节点显示老虎机图标")
	_ok(lsel._get_node_icon(mn_vase) == VisualAssets.get_texture("res://assets/ui/events/vase_mystery.png"), "砸罐子事件节点显示陶罐图标")
	var sts_specs := {
		MapNode.NodeType.START: ["node_start.png", 128],
		MapNode.NodeType.BATTLE: ["node_battle.png", 128],
		MapNode.NodeType.ELITE: ["node_elite.png", 128],
		MapNode.NodeType.BOSS: ["node_boss.png", 160],
		MapNode.NodeType.EVENT: ["node_event.png", 128],
		MapNode.NodeType.SHOP: ["node_shop.png", 128],
		MapNode.NodeType.TREASURE: ["node_treasure.png", 128],
		MapNode.NodeType.REST: ["node_rest.png", 128],
	}
	var sts_all_ok := true
	for nt in sts_specs:
		var spec: Array = sts_specs[nt]
		var tpath := "res://assets/ui/map_nodes/sts/" + str(spec[0])
		var expected_sz := int(spec[1])
		var tex := VisualAssets.get_texture(tpath)
		var probe := MapNode.new(); probe.node_type = nt as MapNode.NodeType
		if tex == null or tex.get_width() != expected_sz or tex.get_height() != expected_sz or lsel._get_node_icon(probe) != tex:
			sts_all_ok = false
	_ok(sts_all_ok, "全部 8 个 PvZ×尖塔风格节点图标尺寸与渲染绑定正确")
	lsel.queue_free()
	await get_tree().process_frame

	# 6. 摇奖机 & 砸罐子互动奇遇事件校验
	var ev_ov := MapEventOverlay.new()
	get_tree().root.add_child(ev_ov)
	await get_tree().process_frame
	RunData.gold = 60
	RunData.pending_level_ups = 0
	ev_ov.open_event(MapEventService.get_event("dave_slot_machine"))
	var sm_view := ev_ov.active_interactive_view as SlotMachineEventView
	_ok(sm_view != null, "MapEventOverlay 挂载摇奖机视图")
	var g_before := RunData.gold
	var sp1 := sm_view.spin_once(true, ["gold", "gold", "gold"])
	_ok(int(sp1.get("match_count", 0)) == 3 and RunData.gold == g_before + 120, "摇奖机首摇免费且三连金币 +120G (%d -> %d)" % [g_before, RunData.gold])
	var sp2 := sm_view.spin_once(true, ["sun", "gold", "plant"])
	_ok(int(sp2.get("match_count", 0)) == 1 and RunData.gold == g_before + 95, "摇奖机次摇扣除 25G (%d -> %d)" % [g_before + 120, RunData.gold])
	sm_view.finish_now()
	_ok(ev_ov._result_lbl.visible and (ev_ov._done_btn.visible or ev_ov._lv_grid.visible), "摇奖机离开后展示总结并允许返回路线图")

	RunData.run_lives = 4
	ev_ov.open_event(MapEventService.get_event("vase_breaker"))
	var vb_view := ev_ov.active_interactive_view as VaseBreakerEventView
	_ok(vb_view != null, "MapEventOverlay 挂载砸罐子视图")
	vb_view.setup_vases([
		{"kind": "plant", "payload": "plant", "label": "植物绿罐", "smashed": false},
		{"kind": "relic", "payload": "relic", "label": "金边秘罐", "smashed": false},
		{"kind": "mystery", "payload": "ambush", "label": "神秘陶罐", "smashed": false},
		{"kind": "mystery", "payload": "gold", "label": "神秘陶罐", "smashed": false},
		{"kind": "mystery", "payload": "cells", "label": "神秘陶罐", "smashed": false},
		{"kind": "mystery", "payload": "gift", "label": "神秘陶罐", "smashed": false},
	])
	var r_plant := vb_view.smash_vase(0)
	var r_ambush := vb_view.smash_vase(2)
	var r_blocked := vb_view.smash_vase(3)
	_ok(bool(r_plant.get("ok", false)) and str(r_plant.get("payload", "")) == "plant", "砸开植物绿罐正常发卡")
	_ok(bool(r_ambush.get("locked", false)) and RunData.run_lives == 3 and not bool(r_blocked.get("ok", true)), "砸中僵尸突袭扣1血并锁定剩余陶罐")
	vb_view.finish_now()
	_ok(ev_ov._result_lbl.visible, "砸罐子结算离开正确回调")
	ev_ov.queue_free()
	await get_tree().process_frame

	# 7. 防盗钉耙战场部署与打击僵尸校验
	RunData.reset_run()

	RunData.acquire_item(DataRegistry.get_item("garden_rake"))
	var g := await _enter_game_scene()
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z_intruder := z_ps.instantiate() as ZombieBase
	z_intruder.setup(DataRegistry.get_zombie("basic"))
	z_intruder.row = 2; z_intruder.custom_speed_mult = 0.0
	var rake := get_tree().get_first_node_in_group("garden_rake") as GardenRake
	_ok(rake != null, "持防盗钉耙开战自动生成钉耙")
	if rake != null:
		z_intruder.position = Vector2(rake.position.x + 12.0, GridManager.GRID_START_Y + 2.5 * GridManager.CELL_SIZE.y)
		g.add_child(z_intruder)
		await _wait(0.20)
		_ok(rake.triggered and (not is_instance_valid(z_intruder) or not z_intruder.is_active or z_intruder.current_health <= 0.0), "防盗钉耙自动迎击并秒杀首只入场普通僵尸")
	if is_instance_valid(z_intruder): z_intruder.queue_free()
	await _free_game(g)
	RunData.reset_run()



# =============================================================================
# 天气与生态主题 8 件饰品全链路测试
# =============================================================================

func _suite_weather_trinkets() -> void:
	print("\n---------- 天气与生态饰品 ----------")
	var trinket_ids := [
		"tidal_moss_stone", "mist_lantern_charm", "helios_mirror", "storm_copper_bell",
		"tailwind_vane", "frost_thermos", "barometer_dial", "terrarium_orb",
	]
	for iid in trinket_ids:
		var it := DataRegistry.get_item(iid)
		_ok(it != null and it.price > 0 and not it.synergy_tags.is_empty() and VisualAssets.get_texture(it.icon_path) != null, "天气饰品资源与PvZ贴图有效: " + iid)

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.card_slots = 12
	RunData.deck.clear()
	for pid in ["peashooter", "sunflower", "cherry_bomb", "snow_pea", "torchwood", "plantern", "umbrella_leaf", "magnet_shroom", "cattail"]:
		RunData.add_plant_card(pid, 1, true)
	var g: Node = await _spawn_game()
	if g == null:
		_ok(false, "天气饰品测试进入战斗失败")
		return
	g.current_sun = 5000
	g.lives = 999
	var env := g.get("environment_controller") as EnvironmentController
	var grid := g.get("grid_manager") as GridManager
	var hud := g.get("hud") as Node
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")

	# 1. 潮汐苔藓石
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	env.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g)
	g.try_place_selected_at(Vector2i(2, 1), _deck_index("peashooter"))
	var pea := grid.get_plant_at(1, 2) as PlantBase
	env.soil.set_cell_puddle_for_test(1, 2, 2)
	var eco_no_moss := WeatherAdaptability.evaluate_plant_eco(pea, "rain", "none", "day", env.get_cell_eco(1, 2), 0.5)
	RunData.acquire_item(DataRegistry.get_item("tidal_moss_stone"))
	var eco_with_moss := WeatherAdaptability.evaluate_plant_eco(pea, "rain", "none", "day", env.get_cell_eco(1, 2), 0.5)
	_ok(is_equal_approx(float(eco_with_moss["dps_ratio"]), float(eco_no_moss["dps_ratio"]) * 0.5), "潮汐苔藓石使暴雨沤根扣血减半")
	env.soil.set_cell_puddle_for_test(1, 3, 1); env.soil.set_cell_puddle_for_test(1, 4, 1)
	_ok(is_equal_approx(WeatherTrinketHelper.get_puddle_speed_mult(["aquatic"], env), 1.09), "潮汐苔藓石按3块水坑为水生/菌菇提供 +9% 攻速")
	for c_i in [5, 6, 7]:
		env.soil.set_cell_puddle_for_test(1, c_i, 1)
	_ok(is_equal_approx(WeatherTrinketHelper.get_puddle_speed_mult(["mushroom"], env), 1.15), "潮汐苔藓石水坑攻速上限锁定 +15%")
	var eco_lv1 := WeatherAdaptability.evaluate_plant_eco(pea, "rain", "none", "day", env.get_cell_eco(1, 3), 0.5)
	_ok(float(eco_lv1.get("heal_ratio", 0.0)) >= 0.01, "潮汐苔藓石使浅水洼植物获得每秒1%回血")

	# 2. 捕雾琉璃灯
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	var r_plantern0 := EcoAuraHelper.get_plantern_fog_radius(null)
	RunData.acquire_item(DataRegistry.get_item("mist_lantern_charm"))
	_ok(EcoAuraHelper.get_plantern_fog_radius(null) >= r_plantern0 * 1.21, "捕雾琉璃灯提升路灯花破雾半径 +22%")
	g.try_place_selected_at(Vector2i(0, 2), _deck_index("torchwood"))
	var lights_res := WeatherStrikeHelper.sample_lights(g, 24)
	var torch_rad := 0.0
	for v3: Vector3 in (lights_res.get("fog_lights", []) as Array):
		torch_rad = maxf(torch_rad, v3.z)
	_ok(torch_rad >= 268.0, "捕雾琉璃灯提升火炬破雾半径 +22%% (实际 %.1f)" % torch_rad)
	# 模拟满场 >24 株植物时，排在后排/底行的路灯花仍优先进入光源与破雾数组
	var extra_plants: Array[Node2D] = []
	var p_pea := load("res://scenes/plants/peashooter.tscn") as PackedScene
	for ri in range(3):
		for ci in range(8):
			if grid.get_plant_at(ri, ci) != null: continue
			var ep := p_pea.instantiate() as PlantBase
			ep.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
			grid.place_plant(ep, ri, ci); g.add_child(ep); extra_plants.append(ep)
	var pl_late := (load("res://scenes/plants/plantern.tscn") as PackedScene).instantiate() as PlantBase
	pl_late.setup(DataRegistry.get_plant("plantern"), 1, 0, 0)
	grid.place_plant(pl_late, 4, 8); g.add_child(pl_late); extra_plants.append(pl_late)
	var sat_res := WeatherStrikeHelper.sample_lights(g, 24)
	var found_pk := false; var found_fg := false
	for v3: Vector3 in (sat_res.get("packed", []) as Array):
		if Vector2(v3.x, v3.y).distance_to(pl_late.position) < 2.0 and v3.z >= 200.0: found_pk = true
	for v3: Vector3 in (sat_res.get("fog_lights", []) as Array):
		if Vector2(v3.x, v3.y).distance_to(pl_late.position) < 2.0 and v3.z >= 240.0: found_fg = true
	_ok(found_pk and found_fg, "满场超24株植物时底行路灯花仍优先照亮与破雾", "pk=%s fg=%s total=%d" % [str(found_pk), str(found_fg), grid.get_all_plants().size()])
	for ep_n in extra_plants:
		var ep_p := ep_n as PlantBase
		grid.remove_plant(ep_p.grid_pos.y, ep_p.grid_pos.x)
		ep_p.queue_free()
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var z_fog := zps.instantiate() as ZombieBase
	z_fog.setup(DataRegistry.get_zombie("basic")); z_fog.row = 0; z_fog.custom_speed_mult = 0.0
	z_fog.position = grid.grid_to_world(0, 1)
	g.add_child(z_fog); await get_tree().process_frame
	_ok(is_equal_approx(WeatherTrinketHelper.get_target_crit_bonus(z_fog), 0.10), "捕雾琉璃灯对雾中显形僵尸暴击率 +10%")
	z_fog.set_fog_visibility(0.20)
	var gold0 := RunData.gold
	for _k in range(10):
		WeatherTrinketHelper.claim_fog_kill_gold(z_fog)
	_ok(RunData.gold == gold0 + 16, "捕雾琉璃灯击杀曾隐雾僵尸每只+2G且单波上限16G (%d -> %d)" % [gold0, RunData.gold])
	z_fog.queue_free()

	# 3. 烈日折光镜
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	RunData.acquire_item(DataRegistry.get_item("helios_mirror"))
	env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), g)
	g.try_place_selected_at(Vector2i(0, 1), _deck_index("sunflower"))
	var sf := grid.get_plant_at(1, 0) as PlantBase
	_ok(is_equal_approx(WeatherTrinketHelper.get_plant_dmg_mult(["herb"], SoilEcologyService.TempZone.HOT), 1.12) and is_equal_approx(WeatherTrinketHelper.get_plant_dmg_mult(["flame"], SoilEcologyService.TempZone.HOT), 1.18), "烈日折光镜高温增伤 +12% / 烈焰 +18%")
	_ok(is_equal_approx(WeatherAdaptability.get_card_cooldown_mult(DataRegistry.get_plant("cherry_bomb")), 0.90), "烈日折光镜高温下爆破冷却 -10%")
	_ok(WeatherTrinketHelper.roll_helios_extra_sun(sf, 0.10), "烈日折光镜高温下向日葵 20% 概率触发额外阳光")
	env.apply_hazard(EnvironmentService.get_hazard_template("clear"), g)
	_ok(not WeatherTrinketHelper.roll_helios_extra_sun(sf, 0.10), "常温晴朗下不触发烈日折光镜额外阳光")

	# 4. 引雷铜风铃
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	RunData.acquire_item(DataRegistry.get_item("storm_copper_bell"))
	env.apply_hazard(EnvironmentService.get_hazard_template("thunderstorm"), g)
	env.soil.set_cell_puddle_for_test(3, 4, 1); env.soil.set_cell_puddle_for_test(3, 5, 1)
	var z_wet1 := zps.instantiate() as ZombieBase; z_wet1.setup(DataRegistry.get_zombie("basic")); z_wet1.custom_hp_mult = 3.0; z_wet1.row = 3; z_wet1.custom_speed_mult = 0.0; z_wet1.position = grid.grid_to_world(3, 4); g.add_child(z_wet1)
	var z_wet2 := zps.instantiate() as ZombieBase; z_wet2.setup(DataRegistry.get_zombie("basic")); z_wet2.custom_hp_mult = 3.0; z_wet2.row = 3; z_wet2.custom_speed_mult = 0.0; z_wet2.position = grid.grid_to_world(3, 5); g.add_child(z_wet2)
	await get_tree().process_frame
	_ok(is_equal_approx(WeatherTrinketHelper.get_zombie_vuln_mult(z_wet1), 1.12), "引雷铜风铃使雨雷涉水僵尸易伤 +12%")
	var zw1_hp0 := z_wet1.current_health; var zw2_hp0 := z_wet2.current_health; var sun_pre_bell := int(g.current_sun)
	env.trigger_lightning_now()
	await get_tree().process_frame
	_ok(is_instance_valid(z_wet1) and is_instance_valid(z_wet2) and zw1_hp0 - z_wet1.current_health >= 40.0 and zw2_hp0 - z_wet2.current_health >= 40.0 and int(g.current_sun) == sun_pre_bell + 15, "引雷铜风铃落雷传导涉水僵尸40伤并回能 +15☀")
	for _s in range(7):
		WeatherTrinketHelper.consume_storm_bell_sun(15)
	_ok(WeatherTrinketHelper.wave_storm_sun == 90, "引雷铜风铃单波回阳上限锁定 90☀")
	z_wet1.queue_free(); z_wet2.queue_free()

	# 5. 顺风风向标
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	RunData.acquire_item(DataRegistry.get_item("tailwind_vane"))
	env.force_transition_to("blizzard", "none", true)
	_ok(is_equal_approx(env.get_projectile_wind_mult(false), 1.12) and is_equal_approx(WeatherTrinketHelper.get_projectile_wind_dmg_mult(env), 1.08), "顺风风向标强风天气弹速+12%且伤害+8%")
	env.activate_tailwind(6.0, false)
	_ok(is_equal_approx(env.tailwind_timer, 9.0) and is_equal_approx(WeatherTrinketHelper.get_tailwind_extra_shot_chance(), 0.10), "顺风风向标延长三叶草顺风至9s并赐+10%齐射")

	# 6. 霜花保温瓶
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	RunData.acquire_item(DataRegistry.get_item("frost_thermos"))
	var tw_cell := grid.get_plant_at(2, 0) as PlantBase
	if tw_cell != null:
		grid.remove_plant(2, 0, tw_cell); tw_cell.queue_free()
	env.time_of_day = "night"; env.force_transition_to("blizzard", "none", true)
	env.soil.refresh_temperature(grid, "blizzard", "night")
	_ok(is_equal_approx(WeatherTrinketHelper.adjust_cold_speed_mult(0.80), 0.90), "霜花保温瓶将低温攻速惩罚减半")
	pea.set("eco_cold_exposure", 14.0)
	var eco_c14 := WeatherAdaptability.evaluate_plant_eco(pea, "blizzard", "none", "night", {"puddle_level": 0, "temp_zone": SoilEcologyService.TempZone.EXTREME_COLD, "warmed": false}, 0.5)
	pea.set("eco_cold_exposure", 21.0)
	var eco_c21 := WeatherAdaptability.evaluate_plant_eco(pea, "blizzard", "none", "night", {"puddle_level": 0, "temp_zone": SoilEcologyService.TempZone.EXTREME_COLD, "warmed": false}, 0.5)
	_ok(float(eco_c14["dps_ratio"]) == 0.0 and float(eco_c21["dps_ratio"]) > 0.0, "霜花保温瓶将极寒冻伤延迟至20s后生效")
	env.force_transition_to("snow", "none", true)
	_ok(is_equal_approx(WeatherAdaptability.get_slow_dur_mult(pea), 1.38), "霜花保温瓶降雪寒冰控场延长 +15% (1.20->1.38)")
	var z_h1 := zps.instantiate() as ZombieBase; z_h1.setup(DataRegistry.get_zombie("basic")); z_h1.row = 4; z_h1.custom_speed_mult = 0.0; z_h1.position = grid.grid_to_world(4, 5); g.add_child(z_h1)
	var z_h2 := zps.instantiate() as ZombieBase; z_h2.setup(DataRegistry.get_zombie("basic")); z_h2.row = 4; z_h2.custom_speed_mult = 0.0; z_h2.position = grid.grid_to_world(4, 5) + Vector2(65.0, 0.0); g.add_child(z_h2)
	await get_tree().process_frame
	var zh2_hp0 := z_h2.current_health
	WeatherStrikeHelper.drop_hail_impact(get_tree(), g, null, Vector2i(5, 4))
	_ok(bool(z_h1.is_slowed) and zh2_hp0 - z_h2.current_health >= 35.0, "霜花保温瓶冰雹砸击减速目标并溅射 35 冰伤")
	z_h1.queue_free(); z_h2.queue_free()

	# 7. 气象气压计
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	var hz_rain := EnvironmentService.get_hazard_template("rainstorm")
	var base_settle := BrainExpService.settle_wave(3, {"id": "calm"}, hz_rain, 5, 5, 0.0, 0)
	RunData.acquire_item(DataRegistry.get_item("barometer_dial"))
	var baro_settle := BrainExpService.settle_wave(3, {"id": "calm"}, hz_rain, 5, 5, 0.0, 0)
	_ok(int(baro_settle["env_bonus"]) > int(base_settle["env_bonus"]), "气象气压计提升恶劣天气脑经验加成 +10%")
	var spd_pre_baro := float(StatPipeline.get_total_stats()["attack_speed_pct"])
	if hud != null: hud.start_card_cooldown(0, 10.0)
	pea.current_health = pea.max_effective_health * 0.50
	pea.eco_cold_exposure = 15.0
	env.trigger_phase_transition_bonus()
	var card_cd_after := float((hud.get("plant_cards") as Array)[0].get("cooldown_remaining")) if (hud != null and hud.get("plant_cards") is Array and (hud.get("plant_cards") as Array).size() > 0) else 0.0
	_ok(float(StatPipeline.get_total_stats()["attack_speed_pct"]) >= spd_pre_baro + 0.149 and card_cd_after <= 8.05 and pea.current_health >= pea.max_effective_health * 0.61 and pea.eco_cold_exposure == 0.0, "气象气压计天气切换触发8s攻速+15%、缩冷2s、回血12%并清冻伤")

	# 8. 温室生态球
	RunData.owned_items.clear(); WeatherTrinketHelper.reset_wave_state()
	RunData.acquire_item(DataRegistry.get_item("terrarium_orb"))
	g.try_place_selected_at(Vector2i(5, 2), _deck_index("plantern"))
	var pln := grid.get_plant_at(2, 5) as PlantBase
	_ok(pln != null and pln.max_effective_health >= DataRegistry.get_plant("plantern").max_health * 1.40, "温室生态球赋予生态植物额外 +25% 生命")
	env.time_of_day = "day"; env.apply_hazard(EnvironmentService.get_hazard_template("heatwave"), g)
	g.try_place_selected_at(Vector2i(5, 3), _deck_index("umbrella_leaf"))
	env.soil.refresh_temperature(grid, "heatwave", "day")
	var t_umb := float(env.get_cell_eco(3, 5).get("temp_c", 40.0))
	var t_open := float(env.get_cell_eco(0, 8).get("temp_c", 40.0))
	_ok(t_open - t_umb >= 10.5, "温室生态球使保护伞额外降温 3°C (总降 %.1f°C)" % (t_open - t_umb))
	g.try_place_selected_at(Vector2i(0, 3), _deck_index("torchwood"))
	var tw_orb := grid.get_plant_at(3, 0) as PlantBase
	env.soil.set_cell_puddle_for_test(3, 0, 2)
	_ok(tw_orb != null and is_equal_approx(WeatherAdaptability.get_torch_fire_mult(tw_orb), 1.0), "温室生态球使火炬树桩深水不衰减")
	g.try_place_selected_at(Vector2i(6, 1), _deck_index("magnet_shroom"))
	var mag := grid.get_plant_at(1, 6) as MagnetShroom
	_ok(mag != null and EcoAuraHelper.find_lightning_rod(grid, mag.position + Vector2(340.0, 0.0)) == mag, "温室生态球扩展磁力菇引雷范围至 380px")
	var dmg_pre_orb := float(StatPipeline.get_total_stats()["damage_pct"])
	var umb_node := grid.get_plant_at(3, 5) as PlantBase
	if pln != null: pln.set_eco_status("buffed")
	if umb_node != null: umb_node.set_eco_status("buffed")
	var dmg_post_orb := float(StatPipeline.get_total_stats()["damage_pct"])
	_ok(WeatherTrinketHelper.count_buffed_eco_species(grid) >= 2 and dmg_post_orb >= dmg_pre_orb + 0.059, "温室生态球按生态增益植物种类提供全队增伤/攻速光环")

	WeatherTrinketHelper.reset_wave_state()
	await _free_game(g)
	RunData.reset_run()



func _suite_p0_p1_p2_assets_and_shaders() -> void:
	print("\n--- [Z] P0/P1/P2 素材与视听升级专项校验 ---")
	var am := Sfx.get_manager()
	_ok(am != null and am.get("layers") is BgmLayerController, "AudioManager 已挂载 BgmLayerController 叠轨控制器")

	# 1. P0 新增专属音效校验
	var new_sfx_ids := [
		"vase_break", "slot_spin", "slot_tick", "slot_jackpot", "slot_win",
		"rain_loop", "grave_rumble", "dirt_rise", "zomboni_engine", "jack_music", "imp_voice",
	]
	var sfx_all_ok := true
	for sid: String in new_sfx_ids:
		var src := str(am.call("resolve_sfx_source", sid)) if am != null else ""
		var st := am.call("_load_sfx_stream", sid) as AudioStream if am != null else null
		if not src.begins_with("external:res://assets/audio/sfx/") or st == null or st.get_length() <= 0.05:
			sfx_all_ok = false
			break
	_ok(sfx_all_ok, "P0 全部 %d 组新音效解析并加载成功" % new_sfx_ids.size())

	# 2. P0 OFL 字体层级与回退链校验
	var f_title := FontStyles.get_title_font()
	var f_body := FontStyles.get_body_font()
	var f_flavor := FontStyles.get_flavor_font()
	var lbl_t := Label.new()
	var rtl_t := RichTextLabel.new()
	FontStyles.apply_title(lbl_t, 20)
	FontStyles.apply_richtext(rtl_t, 14, 15)
	_ok(f_title != null and f_body != null and f_flavor != null and not f_title.fallbacks.is_empty() and lbl_t.get_theme_font("font") == f_title and rtl_t.get_theme_font("normal_font") == f_body,
		"P0 三套 SIL OFL 字体加载、回退链挂载及 UI 样式覆写成功")
	lbl_t.free()
	rtl_t.free()

	# 3. P1 7 组 *_bass 叠轨 + 独立世界 BGM + 雨声循环
	var bass_pairs: Dictionary = am.call("get_all_bass_pairs") if am != null else {}
	var pairs_ok := bass_pairs.size() >= 7
	for base_id in bass_pairs:
		var bass_id := str(bass_pairs[base_id])
		var st_base := am.call("_load_bgm_stream", str(base_id)) as AudioStream
		var st_bass := am.call("_load_bgm_stream", bass_id) as AudioStream
		if st_base == null or st_bass == null or st_base.get_length() <= 5.0 or st_bass.get_length() <= 5.0:
			pairs_ok = false
			break
	_ok(pairs_ok, "P1 全部 %d 组 BGM+Bass 对轨均有效加载" % bass_pairs.size())

	Sfx.bgm("mist_night", 0.0)
	Sfx.set_bgm_intensity(1, 0.0)
	var layers: BgmLayerController = am.get("layers") as BgmLayerController if am != null else null
	var int1_ok := layers != null and layers.bgm_intensity == 1 and layers.active_bass_id == "mist_night_bass"
	Sfx.set_bgm_intensity(2, 0.0)
	var int2_ok := layers != null and layers.bgm_intensity == 2 and layers.active_bass_id == "mist_night_bass"
	Sfx.bgm("shop", 0.0)
	var reset_ok := layers != null and layers.bgm_intensity == 0 and layers.active_bass_id == ""
	_ok(int1_ok and int2_ok and reset_ok, "P1 旗帜/最终波动态加轨与切换 BGM 自动复位正常")

	var th_night := DataRegistry.get_theme("mist_night")
	var th_frost := DataRegistry.get_theme("frostbite_cave")
	var th_day := DataRegistry.get_theme("day_frontyard")
	var mn_grave := MapNode.new(); mn_grave.terrain_preset = "graves"; mn_grave.time_of_day = "night"
	var mn_boss := MapNode.new(); mn_boss.node_type = MapNode.NodeType.BOSS
	var route_ok := BgmLayerController.resolve_battle_bgm_id(th_night, null, 1) == "mist_night" \
		and BgmLayerController.resolve_battle_bgm_id(th_night, mn_boss, 1) == "twilight_terror" \
		and BgmLayerController.resolve_battle_bgm_id(th_frost, null, 2) == "frostbite_cave" \
		and BgmLayerController.resolve_battle_bgm_id(th_day, mn_grave, 3) == "woody_tombstone" \
		and BgmLayerController.resolve_battle_bgm_id(th_day, null, 1) == "act_1"
	_ok(route_ok, "P1 世界主题与夜战/墓地节点 BGM 路由准确")
	var special_map_ok := true
	var expect_map_bgm := {
		"pansidong_cavern": "world_pansidong",
		"baiguling_ridge": "world_baiguling",
		"chinese_garden": "world_chinese_garden",
		"ice_lanes": "frostbite_cave",
		"frost_basin": "frostbite_cave",
		"pool_canal": "world_great_wall_pool",
		"pool": "world_great_wall_pool",
		"lava_rift": "world_huoyanshan",
		"graves": "woody_tombstone",
		"cursed_crypt": "woody_tombstone",
		"roof": "world_great_wall",
		"scorch_roof": "twilight_terror",
	}
	for preset_k in expect_map_bgm:
		var n_day := MapNode.new(); n_day.terrain_preset = str(preset_k); n_day.time_of_day = "day"
		var n_nt := MapNode.new(); n_nt.terrain_preset = str(preset_k); n_nt.time_of_day = "night"
		if BgmLayerController.resolve_battle_bgm_id(th_day, n_day, 1) != str(expect_map_bgm[preset_k]) \
			or BgmLayerController.resolve_battle_bgm_id(th_day, n_nt, 2) != str(expect_map_bgm[preset_k]):
			special_map_ok = false
	var n_ps_boss := MapNode.new(); n_ps_boss.node_type = MapNode.NodeType.BOSS; n_ps_boss.terrain_preset = "pansidong_cavern"
	special_map_ok = special_map_ok and BgmLayerController.resolve_battle_bgm_id(th_day, n_ps_boss, 2) == "world_west_boss"
	_ok(special_map_ok, "特殊地图昼夜均稳定播放配套专属 BGM 且 Boss 路由正确")

	# 4. P2 移植着色器 + 雨天环境音效联动
	var sh_flame := load("res://assets/shaders/lawn_flame.gdshader") as Shader
	var sh_view := load("res://assets/shaders/limited_view.gdshader") as Shader
	_ok(sh_flame != null and not sh_flame.code.is_empty() and sh_view != null and not sh_view.code.is_empty(),
		"P2 lawn_flame.gdshader 与 limited_view.gdshader 加载且源码有效")

	var env := EnvironmentController.new()
	get_tree().root.add_child(env)
	await get_tree().process_frame
	var env_mat := env.get("_blackout_mat") as ShaderMaterial
	env.force_transition_to("rain", "none", true)
	var rain_on := layers != null and layers.current_ambient_id == "rain_loop"
	env.force_transition_to("clear", "none", true)
	var rain_off := layers != null and layers.current_ambient_id == ""
	_ok(env_mat != null and env_mat.shader == sh_view and rain_on and rain_off,
		"P2 EnvironmentController 接入 limited_view.gdshader 且雨晴切换联动 rain_loop")
	env.queue_free()

	var torch_ps: PackedScene = load("res://scenes/plants/torchwood.tscn")
	var torch := torch_ps.instantiate() as Torchwood
	torch.setup(DataRegistry.get_plant("torchwood"), 1, 0, 0)
	get_tree().root.add_child(torch)
	await get_tree().process_frame
	var torch_fl := torch.get_node_or_null("FlameOverlay") as ColorRect
	var row_burst := FlameFXHelper.spawn_row_flame_burst(get_tree().root, 2, 3)
	_ok(torch_fl != null and torch_fl.material is ShaderMaterial and row_burst != null and row_burst.material is ShaderMaterial,
		"P2 火炬树桩与整行烈焰成功挂载 lawn_flame.gdshader 材质")
	if row_burst != null and is_instance_valid(row_burst): row_burst.queue_free()
	torch.queue_free()
	await get_tree().process_frame


# =============================================================================
# AA. PVZ-Godot-Dream 架构借鉴全量升级（P0 选行/染色/Shader + P1 相机/因子 + P2 槽位/抛物线/Boss FSM）
# =============================================================================

func _suite_dream_architecture_upgrades() -> void:
	print("\n[AA] 架构升级全项校验 (P0+P1+P2)...")

	# 1. P0-A 双历史平滑选行 + 水陆过滤
	var sel := RowSpawnSelector.new()
	sel.configure_row_types([false, false, false, false, false])
	var counts := [0, 0, 0, 0, 0]
	var prev_r := -1
	var streak := 0
	var max_streak := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	for _i in range(50):
		var r := sel.select_row("land", [], rng)
		counts[r] += 1
		streak = (streak + 1) if r == prev_r else 1
		prev_r = r
		max_streak = maxi(max_streak, streak)
	var max_row_cnt := 0
	for c in counts:
		max_row_cnt = maxi(max_row_cnt, c)
	_ok(max_row_cnt <= 18 and max_streak <= 3, "P0-A 平滑选行不连续扎堆", "counts=%s streak=%d" % [str(counts), max_streak])

	# 水陆过滤与无水图兜底
	var pool_sel := RowSpawnSelector.new()
	pool_sel.configure_row_types([false, false, true, true, false])
	var water_ok := true
	var land_ok := true
	for _i in range(24):
		if not (pool_sel.select_row("water", [], rng) in [2, 3]):
			water_ok = false
		if not (pool_sel.select_row("land", [], rng) in [0, 1, 4]):
			land_ok = false
	var dry_fallback_row := sel.select_row("water", [], rng)
	_ok(water_ok and land_ok and dry_fallback_row >= 0, "P0-A 水陆亲和过滤及无水地图安全兜底")

	# 2. P0-B 多因染色合成 + 模仿者灰白 Shader + 水平裁切 Shader
	var tc := TintCompositor.new()
	tc.set_base(Color(1.0, 1.0, 1.0, 1.0))
	tc.set_factor("slow", Color(0.5, 0.8, 1.0, 1.0))
	tc.set_factor("hit", Color(2.0, 2.0, 2.0, 1.0))
	var combined := tc.compute()
	tc.clear_factor("hit")
	var after_clear := tc.compute()
	_ok(is_equal_approx(combined.r, 1.0) and is_equal_approx(combined.g, 1.6) and is_equal_approx(after_clear.r, 0.5) and is_equal_approx(after_clear.g, 0.8),
		"P0-B TintCompositor 多因累乘与清除受击不覆盖减速")

	var sh_im := load("res://assets/shaders/imitater_grayscale.gdshader") as Shader
	var sh_clip := load("res://assets/shaders/body_clip.gdshader") as Shader
	_ok(sh_im != null and not sh_im.code.is_empty() and sh_clip != null and not sh_clip.code.is_empty(),
		"P0-B 模仿者灰白与水平软裁切着色器源码有效")

	var pea_ps := load("res://scenes/plants/peashooter.tscn") as PackedScene
	var im_plant := pea_ps.instantiate() as PlantBase
	im_plant.is_imitater_copy = true
	im_plant.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	get_tree().root.add_child(im_plant)
	await get_tree().process_frame
	var im_mat := im_plant.anim_sprite.material as ShaderMaterial if im_plant.anim_sprite != null else null
	_ok(im_mat != null and im_mat.shader == sh_im, "P0-B 模仿者变体正确挂载灰白雕像着色器")
	im_plant.queue_free()

	var zb_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var sub_z := zb_ps.instantiate() as ZombieBase
	sub_z.setup(DataRegistry.get_zombie("basic"))
	sub_z.position = Vector2(1300.0, 200.0)
	get_tree().root.add_child(sub_z)
	await get_tree().process_frame
	BodyShaderHelper.sync_water_submerge(sub_z, sub_z.anim_sprite, true, sub_z.position.y + 12.0)
	var clip_on := sub_z.anim_sprite.material is ShaderMaterial and (sub_z.anim_sprite.material as ShaderMaterial).shader == sh_clip
	BodyShaderHelper.sync_water_submerge(sub_z, sub_z.anim_sprite, false, sub_z.position.y + 12.0)
	var clip_off := sub_z.anim_sprite.material == null
	_ok(clip_on and clip_off, "P0-B BodyShaderHelper 入水水平裁切开启与离水清理正常")

	# 3. P1 宽屏外加速 + 震屏相机 + 暂停/时间倍率合成
	sub_z.apply_slow(0.5, 3.0)
	var off_prod := sub_z.speed_factors.get_factor("offscreen")
	sub_z.position.x = 900.0
	await get_tree().process_frame
	var in_prod := sub_z.speed_factors.get_factor("offscreen")
	var slow_still := sub_z.is_slowed and sub_z.tint_comp.has_factor("slow")
	_ok(off_prod > 1.5 and is_equal_approx(in_prod, 1.0) and slow_still,
		"P1 宽屏视野外自动加速、进场恢复及减速多因并存正常")
	sub_z.queue_free()

	var cam := BattleCamera.new()
	get_tree().root.add_child(cam)
	await get_tree().process_frame
	cam.shake_scalar(8.0, 0.08)
	cam.shake_scalar(12.0, 0.08)
	var pos_stable := cam.position == BattleCamera.DEFAULT_CENTER
	await _wait(0.14)
	var offset_reset := cam.offset == Vector2.ZERO
	_ok(pos_stable and offset_reset, "P1 BattleCamera 重叠震屏不漂移、位置与偏移解耦并自动归零")
	cam.queue_free()

	FactorComposer.clear_all_pause_factors(get_tree())
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", true)
	FactorComposer.set_pause_factor(get_tree(), "game_over", true)
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", false)
	var still_paused := get_tree().paused == true
	FactorComposer.set_pause_factor(get_tree(), "game_over", false)
	var unpaused_clean := get_tree().paused == false

	FactorComposer.clear_all_time_scale_factors()
	var ts_bt := FactorComposer.set_time_scale_factor("bullet_time", 0.30)
	var ts_both := FactorComposer.set_time_scale_factor("focus_aim", 0.38)
	var ts_only_focus := FactorComposer.clear_time_scale_factor("bullet_time")
	FactorComposer.clear_all_time_scale_factors()
	_ok(still_paused and unpaused_clean and is_equal_approx(ts_bt, 0.30) and is_equal_approx(ts_both, 0.30) and is_equal_approx(ts_only_focus, 0.38) and is_equal_approx(Engine.time_scale, 1.0),
		"P1 FactorComposer 多因暂停合成与时间倍率无覆盖")

	# 4. P2 格子多槽位（护盾壳 + 紫卡升级 + 地形位掩码）
	var gm_res: PackedScene = load("res://scenes/grid/cell.tscn")
	var cell := gm_res.instantiate() as Cell
	cell.set_grid_position(Vector2i(2, 2))
	cell.set_terrain_type(TerrainRule.TerrainType.GRASS)
	get_tree().root.add_child(cell)
	await get_tree().process_frame

	var shell_pd := PlantData.new()
	shell_pd.plant_id = "wallnut"; shell_pd.cell_slot = "shell"; shell_pd.plant_type = "defender"; shell_pd.max_health = 400.0
	var inner_p := pea_ps.instantiate() as PlantBase
	inner_p.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	cell.place_plant(inner_p)
	var can_wrap := cell.can_place_plant(shell_pd)
	var shell_p := pea_ps.instantiate() as PlantBase
	shell_p.setup(shell_pd, 1, 0, 0)
	cell.place_shell(shell_p)
	var bite_t := cell.get_bite_target()
	var shovel_t := CellSlotHelper.get_shovel_target(cell)
	cell.remove_plant()
	var shovel_shell_next := CellSlotHelper.get_shovel_target(cell)

	var purp_pd := PlantData.new()
	purp_pd.plant_id = "repeater"; purp_pd.upgrade_from = "peashooter"
	var dummy_p := pea_ps.instantiate() as PlantBase
	dummy_p.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	var can_up_empty := cell.can_place_plant(purp_pd)
	cell.place_plant(dummy_p)
	var can_up_ready := cell.can_place_plant(purp_pd)

	var mask_pd := PlantData.new()
	mask_pd.plant_id = "peashooter"; mask_pd.terrain_mask = 1 # 仅草地
	cell.remove_plant()
	var mask_grass_ok := cell.can_place_plant(mask_pd)
	cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	var mask_ice_no := not cell.can_place_plant(mask_pd)
	_ok(can_wrap and bite_t == shell_p and shovel_t == inner_p and shovel_shell_next == shell_p and not can_up_empty and can_up_ready and mask_grass_ok and mask_ice_no,
		"P2 格子护盾壳优先级、紫卡前置升级及地形位掩码校验全部通过")
	inner_p.queue_free(); shell_p.queue_free(); dummy_p.queue_free(); cell.queue_free()

	# 5. P2 抛物线投掷弹道 + 透盾伤害类型
	var lob := LobbedTrajectoryHelper.new()
	lob.setup(Vector2(200.0, 300.0), null, Vector2(680.0, 300.0), 420.0, 150.0, 140.0)
	var mid_step := lob.step(0.55)
	var mid_y := (mid_step["pos"] as Vector2).y
	var end_step := mid_step
	for _s in range(25):
		end_step = lob.step(0.08)
		if bool(end_step["landed"]):
			break
	lob.bounce_off_umbrella(Vector2(500.0, 260.0))
	var screen_zd := ZombieData.new()
	screen_zd.zombie_id = "screendoor"; screen_zd.trait_id = "shield_front"
	var screen_z := zb_ps.instantiate() as ZombieBase
	screen_z.current_armor_health = 200.0
	screen_z.zombie_data = screen_zd
	var lob_dmg_res := ZombieTraits.modify_incoming_damage(screen_z, 30.0, "lob")
	screen_z.queue_free()
	_ok(mid_y < 280.0 and bool(end_step["landed"]) and lob.bounced and float(lob_dmg_res.get("hp_dmg", 0.0)) == 30.0,
		"P2 抛物线拱形轨迹、保护伞弹开与投掷穿透正面铁门正常")

	# 6. P2 分层 FSM 真 Boss 状态机与复合子技能流转
	var pure_fsm := BossStateMachine.new()
	var s1 := BossState.new(); s1.state_id = "a"
	var s2 := BossState.new(); s2.state_id = "b"
	pure_fsm.register_state(s1); pure_fsm.register_state(s2)
	pure_fsm.start("a")
	pure_fsm.request_state("b")
	var deferred_ok := pure_fsm.get_current_id() == "a"
	pure_fsm.advance(0.016)
	var switched_ok := pure_fsm.get_current_id() == "b"

	var boss_z := zb_ps.instantiate() as ZombieBase
	var boss_zd := DataRegistry.get_zombie("bucket")
	boss_z.is_boss = true
	boss_z.custom_hp_mult = 2.0
	boss_z.setup(boss_zd)
	boss_z.position = Vector2(960.0, 320.0)
	get_tree().root.add_child(boss_z)
	var cfg := BossSkillConfig.new()
	cfg.skill_cooldown = 0.15
	cfg.prepare_duration = 0.08
	cfg.recover_duration = 0.08
	cfg.stomp_damage = 50.0
	var bctrl := BossFsmController.attach_to_boss(boss_z, DataRegistry.get_theme("mist_night"), cfg)
	bctrl.force_next_skill("shockwave_stomp")
	await _wait(0.85)
	var advanced_to_skill := bctrl.get_skills_cast_count() >= 1
	boss_z.current_armor_health = 0.0
	boss_z.current_health = boss_zd.max_health * boss_z.custom_hp_mult * 0.20
	await get_tree().process_frame
	await get_tree().process_frame
	var phase3_ok := bctrl.get_phase() == 3
	boss_z.die()
	var dead_ok := bctrl.get_state_id() == "defeated" and bctrl.get_sub_state_id() == ""
	var skills_n := bctrl.get_skills_cast_count()
	var phase_n := bctrl.get_phase()
	var state_s := bctrl.get_state_id()
	pure_fsm.dispose()
	await get_tree().process_frame
	_ok(deferred_ok and switched_ok and advanced_to_skill and phase3_ok and dead_ok,
		"P2 分层 Boss 状态机延迟切换、复合技能子状态、三阶段狂暴与死亡停机正常",
		"skills=%d phase=%d state=%s" % [skills_n, phase_n, state_s])
	await get_tree().process_frame


# =============================================================================
# 统一金币 + 稀有度分层开局补给台全链路测试
# =============================================================================

func _suite_starter_supply_shop() -> void:
	print("\n---------- 统一金币与稀有度开局补给台 ----------")
	_ok(DataRegistry.get_all_plant_ids().size() >= 35, "植物总数已扩展至 >= 35", "实际 %d" % DataRegistry.get_all_plant_ids().size())

	# 1. 四档稀有度与金币定价无倒挂
	var price_ok := true
	for pid in DataRegistry.get_all_plant_ids():
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			price_ok = false; break
		match pd.rarity:
			"common":
				if pd.shop_price < 15 or pd.shop_price > 34: price_ok = false
			"rare":
				if pd.shop_price < 28 or pd.shop_price > 52: price_ok = false
			"epic":
				if pd.shop_price < 40 or pd.shop_price > 60: price_ok = false
			"legend":
				if pd.shop_price < 58: price_ok = false
			_:
				price_ok = false
	_ok(price_ok, "35 株植物稀有度与商店金币定价梯度严格无倒挂")

	# 2. 难度军费、守财奴免开局溢价与防裸奔第 1 波零利息
	_ok(StarterShopService.get_starter_budget("ocd", "casual") == 145 and StarterShopService.get_starter_budget("ocd", "normal") == 125 and StarterShopService.get_starter_budget("ocd", "nightmare") == 110, "四档难度开局军费配置正确")
	RunData.start_brain_run("miser", ["sun_shroom", "peashooter"], "day_frontyard", "normal")
	_ok(RunData.gold == 125 - (22 + 22), "守财奴大脑开局购卡免受 +10%% 溢价并全额结转 (%dG)" % RunData.gold)
	RunData.add_item("filler_piggy_bank")
	var w1_set := EconomyService.settle_wave_gold(1, {"id": "calm"}, {"id": "clear"}, 4, 4, 0, 100, 120, "normal", 0)
	var w2_set := EconomyService.settle_wave_gold(2, {"id": "calm"}, {"id": "clear"}, 4, 4, 0, 100, 120, "normal", 0)
	_ok(int(w1_set["interest_gold"]) == 0 and int(w2_set["interest_gold"]) == 10, "防裸奔护栏：持存钱罐第 1 波零利息，第 2 波正常计息")

	# 3. 购买校验、防死局、纯色偏执、紫卡前置与级联退款
	var wm_pd := DataRegistry.get_plant("winter_melon")
	var mp_pd := DataRegistry.get_plant("melon_pult")
	_ok(not bool(StarterShopService.can_buy_starter_plant("ocd", "normal", ["sunflower", "peashooter"], "winter_melon", wm_pd, DataRegistry)["ok"]), "紫卡冰瓜未先购西瓜投手时禁止购买")
	_ok(bool(StarterShopService.can_buy_starter_plant("ocd", "normal", ["melon_pult"], "winter_melon", wm_pd, DataRegistry)["ok"]) and bool(StarterShopService.can_buy_starter_plant("ocd", "casual", ["sunflower", "melon_pult"], "winter_melon", wm_pd, DataRegistry)["ok"]), "先购西瓜投手后允许在预算内购买冰瓜 (48+64<=125 / 136<=145)")
	var cas := StarterShopService.remove_starter_plant(["sunflower", "melon_pult", "winter_melon"], 1, DataRegistry)
	_ok((cas["picks"] as Array).size() == 1 and str((cas["picks"] as Array)[0]) == "sunflower", "退掉前置底卡西瓜投手时级联退回冰瓜")

	_ok(not bool(StarterShopService.evaluate_starter_readiness("ocd", ["sunflower", "wallnut"], "normal", DataRegistry)["can_start"]), "无攻击/陷阱植物不可出发（防死局）")
	_ok(not bool(StarterShopService.can_buy_starter_plant("ocd", "normal", ["peashooter"], "peashooter", DataRegistry.get_plant("peashooter"), DataRegistry)["ok"]), "常规大脑开局同名卡限购 1 份")
	_ok(bool(StarterShopService.can_buy_starter_plant("monochrome", "normal", ["repeater"], "repeater", DataRegistry.get_plant("repeater"), DataRegistry)["ok"]), "纯色偏执允许重购 1 种同名卡 ×2")

	# 4. HeroSelectUI 筛选与买卖交互
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	get_tree().root.add_child(hs); await get_tree().process_frame
	hs.set_draft_mode(false)
	hs._on_pick_rarity_filter("legend")
	var legend_cnt := hs._pool_grid.get_child_count()
	hs._on_pick_rarity_filter("all")
	var all_cnt := hs._pool_grid.get_child_count()
	_ok(legend_cnt == 2 and all_cnt >= 35, "开局补给台稀有度筛选正常 (传奇=%d, 全部=%d)" % [legend_cnt, all_cnt])
	hs.queue_free(); await get_tree().process_frame
	RunData.reset_run()



# =============================================================================
# 阶段 A 8 株核心植物全机制自动化测试
# =============================================================================

func _suite_phase_a_plants() -> void:
	print("\n---------- 阶段 A 8 株核心植物 ----------")
	var pa_ids := ["pumpkin", "squash", "kernel_pult", "melon_pult", "winter_melon", "gloom_shroom", "garlic", "marigold"]
	for pid in pa_ids:
		var pd := DataRegistry.get_plant(pid)
		var card_tex := VisualAssets.get_plant_card_texture(pid)
		var sf := VisualAssets.get_plant_frames(pid)
		_ok(pd != null and card_tex != null and card_tex.get_size() == Vector2(100, 140), "阶段A %s 数据与100x140卡片有效" % pid)
		_ok(sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") >= 4 and not PlantGrowthService.get_tier_trait(pid, 4).is_empty(), "阶段A %s 动画与4阶特性有效" % pid)
	_ok(ResourceLoader.exists("res://assets/plants/pumpkin/back.png") and VisualAssets.get_plant_frames("squash").has_animation("attack") and VisualAssets.get_plant_frames("garlic").has_animation("cracked2"), "南瓜双层壳/窝瓜attack/大蒜受损动画齐全")
	for fx in ["kernel.png", "butter.png", "melon.png", "winter_melon.png", "coin_silver.png", "coin_gold_marigold.png"]:
		_ok(VisualAssets.get_texture("res://assets/effects/" + fx) != null, "阶段A 投射物/硬币贴图加载成功: " + fx)

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.card_slots = 12
	RunData.deck.clear()
	for pid in ["peashooter", "fume_shroom", "pumpkin", "squash", "kernel_pult", "melon_pult", "winter_melon", "gloom_shroom", "garlic", "marigold"]:
		RunData.add_plant_card(pid, 3, true)
	var g: Node = await _spawn_game()
	if g == null:
		_ok(false, "阶段A测试进入战斗失败"); return
	g.current_sun = 6000; g.lives = 999
	var grid := g.get("grid_manager") as GridManager
	var env := g.get("environment_controller") as EnvironmentController
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")

	# 1. 南瓜头套壳、优先承咬、挡冰雹与 3★ 壳内攻速 +12%
	g.try_place_selected_at(Vector2i(1, 0), _deck_index("peashooter"))
	var pea_in := grid.get_plant_at(0, 1) as PlantBase
	var cd_before := pea_in.get_effective_stat("attack_cooldown")
	g.try_place_selected_at(Vector2i(1, 0), _deck_index("pumpkin"))
	var c01 := grid.get_cell(0, 1)
	var pump := c01.shell_plant as PlantBase
	_ok(c01.is_occupied and c01.has_shell() and pump != null and pump.plant_data.plant_id == "pumpkin", "南瓜头可套在豌豆射手外围形成双层共存")
	_ok(pump._back_shell != null and pump._back_shell.z_index < pea_in.z_index and pea_in.z_index < pump.z_index, "南瓜前后壳与内部植物 z_index 严格分层 (_back=%d < plant=%d < front=%d)" % [pump._back_shell.z_index if pump._back_shell else -99, pea_in.z_index, pump.z_index])
	_ok(pump.shadow_sprite != null and pump.shadow_sprite.z_index < pea_in.z_index and pea_in.position.y < pump.position.y - 16.0, "南瓜阴影置于底层且内部植物充分上抬 (%s vs %s)" % [pea_in.position, pump.position])
	_ok(grid.get_bite_target_at(0, 1) == pump and pea_in.get_effective_stat("attack_cooldown") < cd_before, "僵尸优先咬南瓜头且 3★ 南瓜使壳内植物攻速+12%%")
	var p_hp0 := pump.current_health; var pea_hp0 := pea_in.current_health
	WeatherStrikeHelper.drop_hail_impact(get_tree(), g as GameManager, null, Vector2i(1, 0))
	_ok(pump.current_health < p_hp0 and is_equal_approx(pea_in.current_health, pea_hp0), "冰雹优先砸中南瓜头，保护壳内植物不受损")
	# 1b. 先放南瓜头再放植物（反序嵌套）及拆壳复位校验
	g.try_place_selected_at(Vector2i(2, 0), _deck_index("pumpkin"))
	g.try_place_selected_at(Vector2i(2, 0), _deck_index("peashooter"))
	await get_tree().process_frame
	var c02 := grid.get_cell(0, 2)
	var p2_shell := c02.shell_plant as Pumpkin
	var p2_in := c02.current_plant as PlantBase
	_ok(p2_shell != null and p2_in != null and p2_shell._back_shell != null and p2_shell._back_shell.z_index < p2_in.z_index and p2_in.z_index < p2_shell.z_index and p2_in.position.y < p2_shell.position.y - 16.0, "先南瓜后植物反序嵌套仍严格分层与上抬")
	grid.remove_plant(0, 2, p2_shell)
	if is_instance_valid(p2_shell): p2_shell.queue_free()
	await get_tree().process_frame
	_ok(p2_in.position.is_equal_approx(c02.position), "拆除南瓜头后内部植物回到格子基准位置")
	grid.remove_plant(0, 2, p2_in)
	if is_instance_valid(p2_in): p2_in.queue_free()
	await get_tree().process_frame

	# 2. 窝瓜跃起无敌压杀（无视铁门）
	g.try_place_selected_at(Vector2i(3, 1), _deck_index("squash"))
	var sq := grid.get_plant_at(1, 3) as Squash
	var z_sd := (load("res://scenes/zombies/screendoor.tscn") as PackedScene).instantiate() as ZombieBase
	z_sd.setup(DataRegistry.get_zombie("screendoor")); z_sd.row = 1; z_sd.custom_speed_mult = 0.0
	z_sd.position = grid.grid_to_world(1, 3) + Vector2(60.0, 0.0)
	g.add_child(z_sd); await _wait(0.65)
	_ok(not is_instance_valid(z_sd) or not z_sd.is_active, "窝瓜检测近敌跃起砸落无视铁门完成压杀")
	if is_instance_valid(z_sd): z_sd.queue_free()
	var sq_pd: PlantData = DataRegistry.get_plant("squash")
	var sq_ps: PackedScene = load("res://scenes/plants/squash.tscn") as PackedScene
	var sq_b: Squash = sq_ps.instantiate() as Squash
	sq_b.setup(sq_pd, 1, 0, 0); grid.place_plant(sq_b, 2, 3); g.add_child(sq_b)
	var z_bk: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_bk.setup(DataRegistry.get_zombie("basic")); z_bk.row = 2; z_bk.custom_speed_mult = 0.0
	z_bk.position = grid.grid_to_world(2, 3) + Vector2(-65.0, 0.0)
	g.add_child(z_bk); await _wait(0.65)
	_ok(not is_instance_valid(z_bk) or not z_bk.is_active, "窝瓜可向后索敌并压杀贴背啃食前格植物的僵尸（dx=-65px）")
	if is_instance_valid(z_bk): z_bk.queue_free()
	if is_instance_valid(sq_b): grid.remove_plant(2, 3, sq_b); sq_b.queue_free()
	var sq_f: Squash = sq_ps.instantiate() as Squash
	sq_f.setup(sq_pd, 1, 0, 0); grid.place_plant(sq_f, 3, 3); g.add_child(sq_f)
	var z_fw: ZombieBase = (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_fw.setup(DataRegistry.get_zombie("basic")); z_fw.row = 3; z_fw.custom_speed_mult = 0.0
	z_fw.position = grid.grid_to_world(3, 3) + Vector2(165.0, 0.0)
	g.add_child(z_fw); await _wait(0.65)
	_ok(not is_instance_valid(z_fw) or not z_fw.is_active, "窝瓜可向前索敌并压杀前格右侧边缘僵尸（dx=+165px）")
	if is_instance_valid(z_fw): z_fw.queue_free()
	if is_instance_valid(sq_f): grid.remove_plant(3, 3, sq_f); sq_f.queue_free()

	# 3. 玉米/西瓜抛物线绕铁门 + 冰瓜紫卡升级进化与制冷光环
	g.try_place_selected_at(Vector2i(0, 2), _deck_index("melon_pult"))
	var mp := grid.get_plant_at(2, 0) as PlantBase
	_ok(mp != null and not g.can_afford_plant(99999), "西瓜投手成功部署到草坪")
	var wm_pd := DataRegistry.get_plant("winter_melon")
	_ok(not grid.can_place_at(2, 1, wm_pd) and grid.can_place_at(2, 0, wm_pd), "冰瓜紫卡仅允许升级种植在已有西瓜投手格子")
	g.try_place_selected_at(Vector2i(0, 2), _deck_index("winter_melon"))
	await get_tree().process_frame
	var wm := grid.get_plant_at(2, 0) as PlantBase
	env.soil.refresh_temperature(grid, "clear", "day")
	_ok(wm != null and wm.plant_data.plant_id == "winter_melon" and not is_instance_valid(mp), "冰瓜成功替换升级西瓜投手")
	_ok(float(env.get_cell_eco(1, 0)["temp_c"]) < 20.0, "冰瓜为相邻格点提供制冷降温光环")

	var z_wm := (load("res://scenes/zombies/screendoor.tscn") as PackedScene).instantiate() as ZombieBase
	z_wm.custom_hp_mult = 10.0
	z_wm.setup(DataRegistry.get_zombie("screendoor")); z_wm.row = 2; z_wm.custom_speed_mult = 0.0
	z_wm.position = grid.grid_to_world(2, 5); g.add_child(z_wm)
	wm.attack_timer = 0.05
	var wm_arm0 := z_wm.current_armor_health; var wm_hp0 := z_wm.current_health
	await _wait(1.8)
	_ok(is_instance_valid(z_wm) and z_wm.current_health < wm_hp0 and is_equal_approx(z_wm.current_armor_health, wm_arm0) and z_wm.is_slowed, "冰瓜抛物线绕过铁门直接扣本体血并群体减速")
	if is_instance_valid(z_wm): z_wm.queue_free()

	g.try_place_selected_at(Vector2i(0, 3), _deck_index("kernel_pult"))
	var kp := grid.get_plant_at(3, 0) as LobPult
	var z_kp := zps.instantiate() as ZombieBase; z_kp.setup(DataRegistry.get_zombie("basic")); z_kp.row = 3; z_kp.custom_speed_mult = 0.0
	z_kp.position = grid.grid_to_world(3, 4); g.add_child(z_kp); await get_tree().process_frame
	var b_proj := (load("res://scenes/projectile/butter.tscn") as PackedScene).instantiate() as ProjectileBase
	b_proj.position = grid.grid_to_world(3, 3); b_proj.damage = 40.0; b_proj.stun_duration = 2.6; b_proj.row = 3
	g.add_child(b_proj); await _wait(0.45)
	_ok(kp != null and is_instance_valid(z_kp) and z_kp.is_stunned, "玉米投手与黄油抛物线命中定身僵尸正常")
	z_kp.queue_free()

	# 4. 忧郁蘑菇紫卡升级与 3×3 全向穿透
	g.try_place_selected_at(Vector2i(4, 3), _deck_index("fume_shroom"))
	_ok(grid.can_place_at(3, 4, DataRegistry.get_plant("gloom_shroom")), "忧郁蘑菇紫卡允许在大喷菇上进化")
	g.try_place_selected_at(Vector2i(4, 3), _deck_index("gloom_shroom"))
	var gs := grid.get_plant_at(3, 4) as GloomShroom
	var z_back := zps.instantiate() as ZombieBase; z_back.custom_hp_mult = 4.0; z_back.setup(DataRegistry.get_zombie("basic")); z_back.row = 4; z_back.custom_speed_mult = 0.0
	z_back.position = grid.grid_to_world(4, 3); g.add_child(z_back)
	var zb_hp0 := z_back.current_health
	gs.attack_timer = 0.01; await _wait(0.35)
	_ok(not is_instance_valid(z_back) or z_back.current_health < zb_hp0, "忧郁蘑菇 3×3 全向攻击可击中左后邻行僵尸")
	if is_instance_valid(z_back): z_back.queue_free()

	# 5. 大蒜改道与 3★ 撞偏冰车
	g.try_place_selected_at(Vector2i(5, 4), _deck_index("garlic"))
	var gar := grid.get_plant_at(4, 5) as Garlic
	var z_gar := zps.instantiate() as ZombieBase; z_gar.setup(DataRegistry.get_zombie("basic")); z_gar.row = 4; z_gar.custom_speed_mult = 0.0
	z_gar.position = gar.position + Vector2(20, 0); g.add_child(z_gar); await get_tree().process_frame
	gar.take_damage(10.0, z_gar); await _wait(0.35)
	_ok(z_gar.row == 3 and int(z_gar.get_meta("garlic_vuln_until", 0)) > 0, "大蒜被啃将第4行僵尸强制改道至第3行并挂易伤")
	z_gar.queue_free()
	var z_zom := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	z_zom.setup(DataRegistry.get_zombie("zomboni")); z_zom.row = 4; z_zom.custom_speed_mult = 0.0
	z_zom.position = gar.position + Vector2(25, 0); g.add_child(z_zom); await get_tree().process_frame
	ZombieTraits.on_before_bite(z_zom, gar); await _wait(0.35)
	_ok((not is_instance_valid(gar) or not gar.is_active) and z_zom.row == 4 and is_equal_approx(ZombieCCResistanceService.get_vuln_mult(z_zom), 1.18), "3★ 大蒜遭冰车碾压后被压扁不改道，并留下单体 18% 易伤补偿")
	z_zom.queue_free()

	# 6. 金盏花产币与单波产金硬上限
	Marigold.reset_wave_gold()
	g.try_place_selected_at(Vector2i(0, 4), _deck_index("marigold"))
	var mari := grid.get_plant_at(4, 0) as Marigold
	var gold_pre := RunData.gold
	mari.coin_timer = 0.01; await _wait(0.15)
	for child in g.get_children():
		if child is GoldCoin: (child as GoldCoin).collect()
	_ok(RunData.gold > gold_pre and BuildCombatEngine.marigold_wave_gold > 0, "金盏花周期弹出硬币拾取后正常增加局内金币")
	for _m in range(12):
		mari._spawn_coin()
	_ok(BuildCombatEngine.marigold_wave_gold <= 28, "金盏花 3★ 单波产金严格受上限 28G 封顶 (实际 %dG)" % BuildCombatEngine.marigold_wave_gold)
	BuildCombatEngine.reset_wave_counters()
	_ok(BuildCombatEngine.marigold_wave_gold == 0, "波次计数器重置后清零金盏花波次产金上限")

	await _free_game(g)
	RunData.reset_run()



# =============================================================================
# 8 种新增原版僵尸与克制联动自动化测试
# =============================================================================

func _taiji_fixture(g: Node, grid: GridManager, lane: int, col: int, id: String = "basic") -> ZombieBase:
	var unit := (load("res://scenes/zombies/%s.tscn" % id) as PackedScene).instantiate() as ZombieBase
	unit.custom_hp_mult = 15.0
	unit.custom_speed_mult = 0.0
	unit.setup(DataRegistry.get_zombie(id))
	unit.row = lane
	unit.position = grid.grid_to_world(lane, col)
	g.add_child(unit)
	return unit


func _suite_new_zombies() -> void:
	print("\n---------- 新增 8 种原版僵尸 (17 -> 25) ----------")
	var new_zids := ["gargantuar", "balloon", "ladder", "pogo", "digger", "catapult", "dolphin_rider", "bobsled"]
	_ok(DataRegistry.get_all_zombies().size() >= 25, "僵尸图鉴总数量扩展至 >= 25 (实际 %d)" % DataRegistry.get_all_zombies().size())
	for zid in new_zids:
		var zd := DataRegistry.get_zombie(zid)
		var sf := ZombieVisualAssets.get_zombie_frames(zid)
		_ok(zd != null and ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid), "新僵尸 %s 数据与场景完整" % zid)
		_ok(sf != null and sf.has_animation("walk") and sf.get_frame_count("walk") >= 4 and ResourceLoader.exists("res://assets/zombies/%s/sheet.png" % zid), "新僵尸 %s 清晰图集与 walk 动画有效" % zid)
	_ok(VisualAssets.get_texture("res://assets/effects/basketball.png") != null and ResourceLoader.exists("res://assets/zombies/parts/bobsled_sled1.png") and ResourceLoader.exists("res://assets/zombies/parts/ladder_prop.png"), "投石车篮球/雪橇/扶梯部件贴图存在")

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.card_slots = 12
	RunData.deck.clear()
	for pid in ["peashooter", "tall_nut", "wallnut", "umbrella_leaf", "cattail", "blover", "magnet_shroom", "spikeweed", "chomper"]:
		RunData.add_plant_card(pid, 3, false)
	var g := await _spawn_game() as GameManager
	if g == null:
		_ok(false, "新增僵尸测试无法进入战斗"); return
	g.zombie_spawner.is_spawning = false; g.zombie_spawner.spawn_queue.clear()
	g.current_sun = 9990; g.lives = 999
	var grid := g.grid_manager

	# 1. 巨人僵尸：重砸摧毁普通植物，半血后抛出小鬼僵尸
	g.try_place_selected_at(Vector2i(5, 0), _deck_index("peashooter"))
	var z_garg := (load("res://scenes/zombies/gargantuar.tscn") as PackedScene).instantiate() as ZombieBase
	z_garg.setup(DataRegistry.get_zombie("gargantuar")); z_garg.row = 0; z_garg.custom_speed_mult = 0.0
	z_garg.position = grid.grid_to_world(0, 5) + Vector2(36.0, 0.0); g.add_child(z_garg)
	await _wait(0.75)
	_ok(grid.get_plant_at(0, 5) == null, "巨人僵尸重砸摧毁前方植物")
	var imps_pre := 0
	for zv in get_tree().get_nodes_in_group("zombies"):
		var zd_v := zv.get("zombie_data") as ZombieData
		if zd_v != null and zd_v.zombie_id == "imp": imps_pre += 1
	z_garg.take_damage(z_garg.current_health * 0.55, "burn"); await _wait(0.65)
	var imps_post := 0
	for zv in get_tree().get_nodes_in_group("zombies"):
		var zd_v := zv.get("zombie_data") as ZombieData
		if zd_v != null and zd_v.zombie_id == "imp": imps_post += 1
	_ok(imps_post > imps_pre, "巨人半血触发投掷小鬼僵尸入阵")
	z_garg.queue_free()

	# 2. 气球僵尸：高空免疫普通豌豆，被猫尾草追击打爆并受三叶草秒吹飞
	g.try_place_selected_at(Vector2i(0, 1), _deck_index("peashooter"))
	var pea1 := grid.get_plant_at(1, 0) as Peashooter
	var z_bal := (load("res://scenes/zombies/balloon.tscn") as PackedScene).instantiate() as ZombieBase
	z_bal.setup(DataRegistry.get_zombie("balloon")); z_bal.row = 1; z_bal.custom_speed_mult = 0.0
	z_bal.position = grid.grid_to_world(1, 5); g.add_child(z_bal)
	await get_tree().process_frame
	_ok(ZombieExtendedTraits.is_flying(z_bal) and not pea1._has_zombies_in_row(null), "气球僵尸浮空飞行，常规豌豆射手不索敌")
	var p_proj := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	_ok(not ZombieExtendedTraits.can_projectile_hit_zombie(p_proj, z_bal), "普通平射豌豆不能命中高空飞行的气球僵尸")
	p_proj.queue_free()
	z_bal.take_damage(120.0, "normal")
	_ok(not ZombieExtendedTraits.is_flying(z_bal), "气球护盾击破后气球爆裂转为陆地步行")
	var pop_x0 := z_bal.position.x
	var pop_dur_ok := absf(float(z_bal.trait_state.get("popping_t", 0.0)) - 1.0) < 0.05 and z_bal.anim_sprite != null and z_bal.anim_sprite.animation == "pop"
	z_bal.custom_speed_mult = 1.0; z_bal.speed = 21.0
	await _wait(0.45)
	var pop_mid_ok := float(z_bal.trait_state.get("popping_t", 0.0)) > 0.0 and z_bal.anim_sprite != null and z_bal.anim_sprite.animation == "pop" and absf(z_bal.position.x - pop_x0) < 0.5
	await _wait(0.75)
	var pop_end_ok := float(z_bal.trait_state.get("popping_t", 0.0)) <= 0.0 and z_bal.anim_sprite != null and z_bal.anim_sprite.animation == ZombieDamageVisuals.get_anim_name(z_bal, "walk_alt") and z_bal.position.x < pop_x0 - 1.0
	_ok(pop_dur_ok and pop_mid_ok and pop_end_ok, "气球爆裂完整播完 14 帧落地动画(≈1s)后才切地面行走并恢复移动", "dur=%s mid=%s end=%s pt=%.2f anim=%s dx=%.1f" % [str(pop_dur_ok), str(pop_mid_ok), str(pop_end_ok), float(z_bal.trait_state.get("popping_t", 0.0)), str(z_bal.anim_sprite.animation if z_bal.anim_sprite else ""), z_bal.position.x - pop_x0])
	z_bal.queue_free()
	var z_bal2 := (load("res://scenes/zombies/balloon.tscn") as PackedScene).instantiate() as ZombieBase
	z_bal2.setup(DataRegistry.get_zombie("balloon")); z_bal2.row = 1; z_bal2.custom_speed_mult = 0.0
	z_bal2.position = grid.grid_to_world(1, 6); g.add_child(z_bal2); await get_tree().process_frame
	g.try_place_selected_at(Vector2i(1, 1), _deck_index("blover"))
	await _wait(0.85)
	_ok(not is_instance_valid(z_bal2) or not z_bal2.is_active, "三叶草瞬发强风一击吹飞气球僵尸")

	# 3. 扶梯僵尸：搭梯后赋予格子梯子标签，常规僵尸直接翻越；磁力菇吸梯
	g.try_place_selected_at(Vector2i(3, 2), _deck_index("wallnut"))
	var c23 := grid.get_cell(2, 3)
	var z_lad := (load("res://scenes/zombies/ladder.tscn") as PackedScene).instantiate() as ZombieBase
	z_lad.setup(DataRegistry.get_zombie("ladder")); z_lad.row = 2; z_lad.custom_speed_mult = 0.0
	z_lad.position = c23.position + Vector2(36.0, 0.0); g.add_child(z_lad)
	await get_tree().process_frame
	ZombieTraits.on_before_bite(z_lad, c23.current_plant); await _wait(0.50)
	_ok(bool(c23.get_meta("has_ladder", false)) and z_lad.current_armor_health <= 0.0, "扶梯僵尸成功在坚果墙上搭设可见扶梯")
	var lad_yes := true; var lad_no := true
	for ok_id in ["wallnut", "tall_nut", "pumpkin", "explode_o_nut"]:
		if not ZombieGadgetHelper.is_defensive_ladder_target(DataRegistry.get_plant(ok_id)): lad_yes = false
	for no_id in ["plantern", "chomper", "garlic", "magnet_shroom", "torchwood", "umbrella_leaf", "giant_wallnut", "spikeweed"]:
		if ZombieGadgetHelper.is_defensive_ladder_target(DataRegistry.get_plant(no_id)): lad_no = false
	_ok(lad_yes and lad_no, "扶梯仅可架设在坚果/高坚果/南瓜头/爆炸坚果上，不对路灯花等非盾墙植物搭梯")
	var z_norm := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_norm.setup(DataRegistry.get_zombie("basic")); z_norm.row = 2; z_norm.custom_speed_mult = 0.0
	z_norm.position = c23.position + Vector2(36.0, 0.0); g.add_child(z_norm)
	await get_tree().process_frame
	_ok(ZombieTraits.on_before_bite(z_norm, c23.current_plant), "普通僵尸遇已搭梯坚果触发翻越跳过")
	# 盲盒分队下爆炸坚果：普通啃食与扶梯接触均不提前自爆，仅阵亡(亡语)时触发炎爆
	var prev_brain := RunData.selected_brain_id
	RunData.selected_brain_id = "chaos_seed"
	var enut := (load("res://scenes/plants/explode_o_nut.tscn") as PackedScene).instantiate() as ExplodeONut
	enut.set_meta("chaos_morphed", true)
	enut.setup(DataRegistry.get_plant("explode_o_nut"), 1, TerrainRule.TerrainType.GRASS, 0)
	grid.place_plant(enut, 4, 3); g.add_child(enut); await get_tree().process_frame
	var z_en_b := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_en_b.setup(DataRegistry.get_zombie("basic")); z_en_b.row = 4; z_en_b.custom_speed_mult = 0.0
	z_en_b.position = enut.position + Vector2(36.0, 0.0); g.add_child(z_en_b)
	var zb_hp0 := z_en_b.current_health
	enut.take_damage(50.0, z_en_b)
	var alive_after_bite := is_instance_valid(enut) and enut.is_active and not enut.has_detonated and z_en_b.current_health < zb_hp0
	var z_en_lad := (load("res://scenes/zombies/ladder.tscn") as PackedScene).instantiate() as ZombieBase
	z_en_lad.setup(DataRegistry.get_zombie("ladder")); z_en_lad.row = 4; z_en_lad.custom_speed_mult = 0.0
	z_en_lad.position = enut.position + Vector2(36.0, 0.0); g.add_child(z_en_lad)
	ZombieTraits.on_before_bite(z_en_lad, enut)
	var alive_after_lad := is_instance_valid(enut) and enut.is_active and not enut.has_detonated and z_en_lad.current_armor_health <= 0.0 and z_en_lad.armor_broken
	enut.take_damage(enut.current_health + 10.0, z_en_b)
	var exploded_on_death := enut.has_detonated and (not is_instance_valid(z_en_b) or not z_en_b.is_active)
	_ok(alive_after_bite and alive_after_lad and exploded_on_death, "盲盒分队爆炸坚果被啃与遇扶梯均不自爆，仅亡语触发炎爆",
		"bite=%s lad=%s death=%s" % [str(alive_after_bite), str(alive_after_lad), str(exploded_on_death)])
	RunData.selected_brain_id = prev_brain
	if is_instance_valid(z_en_b): z_en_b.queue_free()
	if is_instance_valid(z_en_lad): z_en_lad.queue_free()
	z_lad.queue_free(); z_norm.queue_free()

	# 4. 跳跳僵尸：连续跳过普通植物、高坚果拦停落棒、磁力菇吸棒
	g.try_place_selected_at(Vector2i(5, 2), _deck_index("peashooter"))
	g.try_place_selected_at(Vector2i(2, 2), _deck_index("tall_nut"))
	var z_pogo := (load("res://scenes/zombies/pogo.tscn") as PackedScene).instantiate() as ZombieBase
	var z_pogo_data := DataRegistry.get_zombie("pogo")
	z_pogo.setup(z_pogo_data); z_pogo.row = 2; z_pogo.custom_speed_mult = 0.0
	z_pogo.position = grid.grid_to_world(2, 5) + Vector2(36.0, 0.0); g.add_child(z_pogo)
	await get_tree().process_frame
	var pogo_jumped := ZombieTraits.on_before_bite(z_pogo, grid.get_plant_at(2, 5))
	var pogo_dur := float(z_pogo.trait_state.get("vault_dur", 0.0))
	await _wait(0.95)
	var pogo_anim_after := str(z_pogo.anim_sprite.animation) if z_pogo.anim_sprite != null else ""
	_ok(pogo_jumped and z_pogo_data.speed <= 52.0 and pogo_dur >= 0.70 and not bool(z_pogo.trait_state.get("vaulting", false)) and bool(z_pogo.trait_state.get("has_pogo", false)) and ZombieTraits.get_walk_anim(z_pogo) == "walk" and pogo_anim_after == "walk",
		"跳跳僵尸连续跃过普通植物后仍保留弹簧且速度平缓",
		"spd=%.1f dur=%.2f vaulting=%s has=%s walk=%s anim=%s" % [z_pogo_data.speed, pogo_dur, str(z_pogo.trait_state.get("vaulting", false)), str(z_pogo.trait_state.get("has_pogo", false)), ZombieTraits.get_walk_anim(z_pogo), pogo_anim_after])
	_ok(not ZombieTraits.on_before_bite(z_pogo, grid.get_plant_at(2, 2)) and not bool(z_pogo.trait_state.get("has_pogo", false)) and ZombieTraits.get_walk_anim(z_pogo) == "walk_alt", "高坚果正面拦停跳跳僵尸使其坠棒落地")
	z_pogo.queue_free()
	var z_pogo2 := (load("res://scenes/zombies/pogo.tscn") as PackedScene).instantiate() as ZombieBase
	z_pogo2.setup(DataRegistry.get_zombie("pogo")); z_pogo2.row = 2; z_pogo2.custom_speed_mult = 0.0
	z_pogo2.position = grid.grid_to_world(2, 6); g.add_child(z_pogo2); await get_tree().process_frame
	_ok(ZombieExtendedTraits.strip_metal_tool(z_pogo2) and not bool(z_pogo2.trait_state.get("has_pogo", false)), "磁力菇可吸除跳跳僵尸金属跳棒")
	z_pogo2.queue_free()

	# 5. 矿工僵尸：潜行免疫平射、磁力吸镐提前破土、左侧破土眩晕后向右啃咬
	var z_dig := (load("res://scenes/zombies/digger.tscn") as PackedScene).instantiate() as ZombieBase
	z_dig.setup(DataRegistry.get_zombie("digger")); z_dig.row = 3; z_dig.custom_speed_mult = 0.0
	z_dig.position = grid.grid_to_world(3, 5); g.add_child(z_dig); await get_tree().process_frame
	var dp_proj := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	_ok(ZombieExtendedTraits.is_underground(z_dig) and not ZombieExtendedTraits.can_projectile_hit_zombie(dp_proj, z_dig), "矿工地下潜行时常规豌豆不能命中")
	dp_proj.queue_free()
	_ok(ZombieExtendedTraits.strip_metal_tool(z_dig) and not ZombieExtendedTraits.is_underground(z_dig), "磁力菇吸走矿镐强迫矿工就地钻出")
	var dig_em_anim := str(z_dig.anim_sprite.animation) if z_dig.anim_sprite != null else ""
	var dig_sf_chk := z_dig.anim_sprite.sprite_frames if z_dig.anim_sprite != null else null
	var has_nopick := dig_sf_chk != null and dig_sf_chk.has_animation("walk_nopick") and dig_sf_chk.has_animation("eat_nopick") and dig_sf_chk.has_animation("emerge_nopick") and dig_sf_chk.has_animation("dizzy_nopick") and dig_sf_chk.has_animation("walk_nopick_armless") and dig_sf_chk.has_animation("eat_nopick_armless")
	await _wait_until(func() -> bool: return str(z_dig.trait_state.get("digger_phase", "")) == "surface_left", 2.4, 0.05)
	_ok(str(z_dig.trait_state.get("digger_phase", "")) == "surface_left" and has_nopick and dig_em_anim == "emerge_nopick" and str(z_dig.anim_sprite.animation) == "walk_nopick",
		"提前失镐矿工眩晕后沿正面左行并全程切换无镐动画",
		"em=%s walk=%s has=%s" % [dig_em_anim, str(z_dig.anim_sprite.animation), str(has_nopick)])
	z_dig.queue_free()
	var z_dig2 := (load("res://scenes/zombies/digger.tscn") as PackedScene).instantiate() as ZombieBase
	z_dig2.setup(DataRegistry.get_zombie("digger")); z_dig2.row = 3; z_dig2.custom_speed_mult = 1.0
	z_dig2.position = Vector2(GridManager.GRID_START_X + 34.0, grid.grid_to_world(3, 0).y); g.add_child(z_dig2)
	await _wait_until(func() -> bool: return str(z_dig2.trait_state.get("digger_phase", "")) == "reverse_walk", 2.6, 0.05)
	_ok(str(z_dig2.trait_state.get("digger_phase", "")) == "reverse_walk" and z_dig2.anim_sprite.flip_h and str(z_dig2.anim_sprite.animation) == "walk_nopick", "自然潜到最左端的矿工破土眩晕后翻转朝右行进且手上无镐")
	var dig_sf_before := z_dig2.anim_sprite.sprite_frames
	z_dig2.take_damage(z_dig2.current_armor_health + 15.0, "normal")
	_ok(z_dig2.armor_broken and z_dig2.anim_sprite.sprite_frames == dig_sf_before and z_dig2.anim_sprite.sprite_frames != VisualAssets.get_zombie_frames("basic") and z_dig2.anim_sprite.sprite_frames.has_animation("dig"),
		"矿工破甲后保持矿工自身贴图不退化为普通僵尸")
	z_dig2.queue_free()
	# 未破土土豆雷可被手套移动，移动后出土时间重置
	var pm_move := (load("res://scenes/plants/potato_mine.tscn") as PackedScene).instantiate() as PotatoMine
	pm_move.setup(DataRegistry.get_plant("potato_mine"), 1, TerrainRule.TerrainType.GRASS, 0)
	grid.place_plant(pm_move, 0, 2); g.add_child(pm_move); await get_tree().process_frame
	pm_move.arm_timer = 3.2
	var tc_pm := g.get("tactical_controller") as TacticalController
	tc_pm.glove_cd = 0.0; tc_pm.glove_mode = true
	tc_pm.handle_glove_click(Vector2i(2, 0))
	tc_pm.handle_glove_click(Vector2i(4, 0))
	_ok(grid.get_plant_at(0, 4) == pm_move and grid.get_plant_at(0, 2) == null and not pm_move.is_armed and pm_move.arm_timer >= pm_move.get_arm_duration() - 0.1,
		"未破土土豆雷可被手套移动且出土时间重置",
		"pos=%s armed=%s t=%.2f" % [str(pm_move.grid_pos), str(pm_move.is_armed), pm_move.arm_timer])
	grid.remove_plant(0, 4, pm_move)
	pm_move.queue_free()

	# 6. 投石车僵尸：抛投篮球被保护伞 100% 弹飞，地刺可扎破投石车
	g.try_place_selected_at(Vector2i(1, 4), _deck_index("peashooter"))
	g.try_place_selected_at(Vector2i(1, 3), _deck_index("umbrella_leaf"))
	var pea_hp_b4 := (grid.get_plant_at(4, 1) as PlantBase).current_health
	var z_cat := (load("res://scenes/zombies/catapult.tscn") as PackedScene).instantiate() as ZombieBase
	z_cat.setup(DataRegistry.get_zombie("catapult")); z_cat.row = 4; z_cat.custom_speed_mult = 0.0
	z_cat.position = Vector2(960.0, grid.grid_to_world(4, 8).y); g.add_child(z_cat)
	z_cat.trait_state["shoot_cd"] = 0.05
	await _wait(1.6)
	_ok(is_instance_valid(grid.get_plant_at(4, 1)) and is_equal_approx((grid.get_plant_at(4, 1) as PlantBase).current_health, pea_hp_b4), "投石车抛出的篮球被相邻叶子保护伞 100%% 弹飞护住植物")
	g.try_place_selected_at(Vector2i(6, 4), _deck_index("spikeweed"))
	z_cat.position = grid.grid_to_world(4, 6); await _wait(0.25)
	_ok(not is_instance_valid(z_cat) or not z_cat.is_active, "地刺直接扎破消灭投石车僵尸")

	# 7. 海豚骑士 & 8. 雪橇僵尸：泳池跃障/高坚果拦截 + 冰面极速且免疫减速、遇地刺碎橇
	var z_dol := (load("res://scenes/zombies/dolphin_rider.tscn") as PackedScene).instantiate() as ZombieBase
	z_dol.setup(DataRegistry.get_zombie("dolphin_rider")); z_dol.row = 0; z_dol.custom_speed_mult = 0.0
	z_dol.position = grid.grid_to_world(0, 6); g.add_child(z_dol); await get_tree().process_frame
	g.try_place_selected_at(Vector2i(2, 0), _deck_index("tall_nut"))
	_ok(not ZombieTraits.on_before_bite(z_dol, grid.get_plant_at(0, 2)) and not bool(z_dol.trait_state.get("has_dolphin", false)), "海豚骑士遇高坚果无法跃过且丢失海豚")
	z_dol.queue_free()
	grid.get_cell(3, 7).set_terrain_type(TerrainRule.TerrainType.ICE)
	var z_bob := (load("res://scenes/zombies/bobsled.tscn") as PackedScene).instantiate() as ZombieBase
	z_bob.setup(DataRegistry.get_zombie("bobsled")); z_bob.row = 3; z_bob.custom_speed_mult = 0.0
	z_bob.position = grid.grid_to_world(3, 7); g.add_child(z_bob); await _wait(0.20)
	_ok(is_equal_approx(ZombieTraits.adjust_slow_amount(z_bob, 0.5), 0.0) and z_bob.get_node_or_null("SledSprite") != null, "雪橇僵尸带车滑行冰面免疫减速并挂载雪橇外观")
	g.try_place_selected_at(Vector2i(7, 3), _deck_index("spikeweed"))
	ZombieTraits.on_before_bite(z_bob, grid.get_plant_at(3, 7))
	_ok(z_bob.current_armor_health <= 0.0 and z_bob.armor_broken and z_bob.get_node_or_null("SledSprite") == null, "雪橇撞上地刺瞬间碎橇且雪橇外观立即消失")
	z_bob.queue_free()

	# 8b. 高坚果与巨大坚果拦截气球僵尸 + 撑杆跳撞壁落杆动画 + 雪橇离冰弃橇
	var gnut := (load("res://scenes/plants/giant_wallnut.tscn") as PackedScene).instantiate() as PlantBase
	gnut.setup(DataRegistry.get_plant("giant_wallnut"), 1, TerrainRule.TerrainType.GRASS, 0)
	grid.place_plant(gnut, 1, 4); g.add_child(gnut)
	var z_bal_t := (load("res://scenes/zombies/balloon.tscn") as PackedScene).instantiate() as ZombieBase
	z_bal_t.setup(DataRegistry.get_zombie("balloon")); z_bal_t.row = 2; z_bal_t.custom_speed_mult = 0.0
	z_bal_t.position = grid.grid_to_world(2, 2); g.add_child(z_bal_t)
	ZombieTraits.on_before_bite(z_bal_t, grid.get_plant_at(2, 2))
	var tnut_blk_bal := not ZombieExtendedTraits.is_flying(z_bal_t)
	z_bal_t.queue_free()
	var z_bal_g := (load("res://scenes/zombies/balloon.tscn") as PackedScene).instantiate() as ZombieBase
	z_bal_g.setup(DataRegistry.get_zombie("balloon")); z_bal_g.row = 1; z_bal_g.custom_speed_mult = 0.0
	z_bal_g.position = grid.grid_to_world(1, 4); g.add_child(z_bal_g)
	ZombieTraits.on_before_bite(z_bal_g, gnut)
	var gnut_blk_bal := not ZombieExtendedTraits.is_flying(z_bal_g)
	z_bal_g.queue_free()
	_ok(tnut_blk_bal and gnut_blk_bal, "高坚果与巨大坚果均可拦停气球僵尸并扎破气球", "tnut=%s gnut=%s" % [str(tnut_blk_bal), str(gnut_blk_bal)])
	var z_pv := (load("res://scenes/zombies/polevault.tscn") as PackedScene).instantiate() as ZombieBase
	z_pv.setup(DataRegistry.get_zombie("polevault")); z_pv.row = 2; z_pv.custom_speed_mult = 0.0
	z_pv.position = grid.grid_to_world(2, 2) + Vector2(36.0, 0.0); g.add_child(z_pv)
	var pv_blocked := ZombieTraits.on_before_bite(z_pv, grid.get_plant_at(2, 2))
	var pv_bonking := float(z_pv.trait_state.get("vault_bonk_t", 0.0)) > 0.0
	await _wait(0.55)
	_ok(pv_blocked and pv_bonking and float(z_pv.trait_state.get("vault_bonk_t", 0.0)) <= 0.0 and z_pv.anim_sprite != null and z_pv.anim_sprite.animation == "walk_alt",
		"撑杆跳遇高坚果播放撞壁落杆动画并在硬直后切换无杆步行")
	z_pv.queue_free()
	var z_bob_ice := (load("res://scenes/zombies/bobsled.tscn") as PackedScene).instantiate() as ZombieBase
	z_bob_ice.setup(DataRegistry.get_zombie("bobsled")); z_bob_ice.row = 3; z_bob_ice.custom_speed_mult = 0.0
	z_bob_ice.position = grid.grid_to_world(3, 7); g.add_child(z_bob_ice); await _wait(0.10)
	z_bob_ice.position = grid.grid_to_world(3, 4); await _wait(0.10)
	_ok(z_bob_ice.armor_broken and z_bob_ice.get_node_or_null("SledSprite") == null, "雪橇僵尸离开冰道后雪橇自动破损消失")
	z_bob_ice.queue_free()
	grid.remove_plant(1, 4, gnut); gnut.queue_free()

	# 9. 定制主题僵尸（寒霜路障/极冰铁桶/暗夜疾行）：独立图集、掉臂、碎甲与死亡序列
	for czid: String in ["frost_cone", "frost_bucket"]:
		var sf_c := ZombieVisualAssets.get_zombie_frames(czid)
		var df_c := ZombieVisualAssets.get_death_frames(czid)
		var lay_c := ZombieVisualAssets.get_sprite_layout(czid)
		_ok(sf_c.has_animation("walk") and sf_c.has_animation("walk_dmg1") and sf_c.has_animation("walk_dmg2") \
			and sf_c.has_animation("walk_alt") and sf_c.has_animation("walk_alt_armless") and sf_c.has_animation("eat_alt_armless"), \
			"%s 具备完整多状态与破甲掉臂精灵图" % czid)
		_ok(df_c.has_animation("lost_head_walk") and df_c.has_animation("lost_head_eat") and df_c.has_animation("die"), \
			"%s 具备专属寒霜无头与倒地序列" % czid)
		_ok(str(lay_c.get("arm_part", "")) == "frost_arm.png" and str(lay_c.get("head_part", "")) == "frost_head.png" \
			and ZombieDeathFX.get_armor_damage_part(czid, 1) != null and ZombieDamageVisuals.get_broken_armor_texture(czid) != null, \
			"%s 具备专属断臂/落头/碎甲部件" % czid)
	var sf_ns := ZombieVisualAssets.get_zombie_frames("night_sprinter")
	var df_ns := ZombieVisualAssets.get_death_frames("night_sprinter")
	var lay_ns := ZombieVisualAssets.get_sprite_layout("night_sprinter")
	_ok(sf_ns.has_animation("walk") and sf_ns.has_animation("eat") and sf_ns.has_animation("walk_armless") and sf_ns.has_animation("eat_armless"), \
		"night_sprinter 具备完整暗夜行走/啃食/断臂精灵图")
	_ok(df_ns.has_animation("lost_head_walk") and df_ns.has_animation("lost_head_eat") and df_ns.has_animation("die") \
		and str(lay_ns.get("arm_part", "")) == "night_arm.png" and str(lay_ns.get("head_part", "")) == "night_head.png", \
		"night_sprinter 具备专属暗夜断臂/落头/死亡序列")
	var z_fc := (load("res://scenes/zombies/frost_cone.tscn") as PackedScene).instantiate() as ZombieBase
	z_fc.setup(DataRegistry.get_zombie("frost_cone")); z_fc.row = 1; z_fc.custom_speed_mult = 0.0
	z_fc.position = grid.grid_to_world(1, 7); g.add_child(z_fc); await get_tree().process_frame
	z_fc.take_damage(z_fc.current_armor_health + 5.0, "normal")
	_ok(z_fc.armor_broken and String(z_fc.anim_sprite.animation) == "walk_alt" and ZombieTraits.get_base_tint("frost_cone", false, false) == Color.WHITE, \
		"frost_cone 碎甲后保留寒霜本体切换至 walk_alt 且不再叠旧色调")
	z_fc.take_damage(z_fc.current_health * 0.60, "normal")
	_ok(z_fc.arm_dropped and String(z_fc.anim_sprite.animation) == "walk_alt_armless", \
		"frost_cone 半血掉臂切换至 walk_alt_armless")
	z_fc.queue_free()

	# 10. DLC 地图专属特殊僵尸（失落雨林 / 中式园林 / 白骨岭）：图集、碎片、刷怪池隔离与专属特性
	var base_pool_ids: Array[String] = []
	for bz: ZombieData in DataRegistry.query_zombies_by_tags(["common", "day_frontyard", "frostbite_cave", "mist_night"]):
		base_pool_ids.append(bz.zombie_id)
	for dzid: String in ["rainforest_totem", "garden_official", "garden_lantern", "baiguling_skull"]:
		var dzd: ZombieData = DataRegistry.get_zombie(dzid)
		_ok(dzd != null and not (dzid in base_pool_ids), "%s 已注册且未污染常规刷怪池" % dzid)
		var dsf := ZombieVisualAssets.get_zombie_frames(dzid)
		var ddf := ZombieVisualAssets.get_death_frames(dzid)
		var dlay := ZombieVisualAssets.get_sprite_layout(dzid)
		_ok(dsf.has_animation("walk") and dsf.has_animation("walk_dmg1") and dsf.has_animation("walk_dmg2") \
			and dsf.has_animation("walk_alt") and dsf.has_animation("walk_alt_armless") and dsf.has_animation("eat_alt_armless"), \
			"%s 具备完整 DLC 护甲/破甲/断臂精灵图" % dzid)
		_ok((ddf.has_animation("die_helmet") and not ddf.has_animation("lost_head_walk") if dzid=="baiguling_skull" else ddf.has_animation("lost_head_walk") and ddf.has_animation("lost_head_eat")) and ddf.has_animation("die") \
			and str(dlay.get("arm_part", "")) != "zombie_arm.png" and str(dlay.get("head_part", "")) != "zombie_head.png" \
			and ZombieDeathFX.get_armor_damage_part(dzid, 1) != null and ZombieDamageVisuals.get_broken_armor_texture(dzid) != null, \
			"%s 具备专属断臂/落头/碎甲部件与死亡序列" % dzid)
	for fzid: String in ["rainforest_scout", "baiguling_banner"]:
		var fzd: ZombieData = DataRegistry.get_zombie(fzid)
		_ok(fzd != null and not (fzid in base_pool_ids), "%s 已注册且未污染常规刷怪池" % fzid)
		var fsf := ZombieVisualAssets.get_zombie_frames(fzid)
		var fdf := ZombieVisualAssets.get_death_frames(fzid)
		var flay := ZombieVisualAssets.get_sprite_layout(fzid)
		_ok(fsf.has_animation("walk") and fsf.has_animation("eat") and fsf.has_animation("walk_armless") and fsf.has_animation("eat_armless") \
			and (not fdf.has_animation("lost_head_walk") and not fdf.has_animation("head_drop") if fzid == "baiguling_banner" else fdf.has_animation("lost_head_walk")) and fdf.has_animation("die") \
			and str(flay.get("arm_part", "")) != "zombie_arm.png" and str(flay.get("head_part", "")) != "zombie_head.png", \
			"%s 具备完整 DLC 旗帜精灵图、断臂与死亡序列" % fzid)
	var z_go := (load("res://scenes/zombies/garden_official.tscn") as PackedScene).instantiate() as ZombieBase
	z_go.setup(DataRegistry.get_zombie("garden_official")); z_go.row = 1; z_go.custom_speed_mult = 0.0
	z_go.position = grid.grid_to_world(1, 7); g.add_child(z_go); await get_tree().process_frame
	z_go.take_damage(z_go.current_armor_health + 5.0, "normal")
	_ok(z_go.armor_broken and String(z_go.anim_sprite.animation) == "walk_alt" and z_go.speed_factors.get_product() >= 1.4, \
		"garden_official 破甲后触发符破加速并切换 walk_alt")
	z_go.take_damage(z_go.current_health * 0.60, "normal")
	_ok(z_go.arm_dropped and String(z_go.anim_sprite.animation) == "walk_alt_armless", \
		"garden_official 半血掉臂切换 walk_alt_armless")
	z_go.queue_free()
	var z_gl := (load("res://scenes/zombies/garden_lantern.tscn") as PackedScene).instantiate() as ZombieBase
	z_gl.setup(DataRegistry.get_zombie("garden_lantern")); z_gl.row = 2; z_gl.position = grid.grid_to_world(2, 7); g.add_child(z_gl)
	_ok(ZombieTraits.adjust_slow_amount(z_gl, 0.5) < 0.25, "garden_lantern 持青铜斗笠期间具备高减速抗性")
	z_gl.queue_free()
	for azid: String in ["rainforest_scout", "baiguling_banner"]:
		var z_az := (load("res://scenes/zombies/%s.tscn" % azid) as PackedScene).instantiate() as ZombieBase
		z_az.setup(DataRegistry.get_zombie(azid)); z_az.row = 0; z_az.position = grid.grid_to_world(0, 7); g.add_child(z_az)
		_ok(is_equal_approx(ZombieTraits.adjust_slow_amount(z_az, 0.5), 0.25), "%s 具备 50%% 减速抗性" % azid)
		z_az.queue_free()

	# 10b. 中式园林杂技僵尸 3 只（吐火杂耍/川剧变脸/踩高跷）：资源、隔离与特色机制
	for azid_g: String in ["garden_fire_breather", "garden_face_changer", "garden_stilt_walker"]:
		var gzd: ZombieData = DataRegistry.get_zombie(azid_g)
		_ok(gzd != null and ResourceLoader.exists("res://scenes/zombies/%s.tscn" % azid_g) and "chinese_garden" in gzd.theme_tags and not (azid_g in base_pool_ids),
			"%s 已注册、带 chinese_garden 标签且未污染常规刷怪池" % azid_g)
	var fb_sf := ZombieVisualAssets.get_zombie_frames("garden_fire_breather")
	var fc_sf := ZombieVisualAssets.get_zombie_frames("garden_face_changer")
	var sw_sf := ZombieVisualAssets.get_zombie_frames("garden_stilt_walker")
	_ok(fb_sf.get_frame_count("walk") == 16 and fb_sf.get_frame_count("eat") == 12 and fb_sf.get_frame_count("fire_breath") == 12 and fb_sf.get_frame_count("oil_panic") == 8
		and fb_sf.has_animation("walk_armless") and fb_sf.has_animation("eat_armless") and fb_sf.has_animation("fire_breath_armless") and fb_sf.has_animation("oil_panic_armless")
		and fc_sf.get_frame_count("walk") == 16 and fc_sf.get_frame_count("eat") == 12 and fc_sf.get_frame_count("walk_white") == 16 and fc_sf.get_frame_count("eat_white") == 12
		and fc_sf.get_frame_count("walk_black") == 16 and fc_sf.get_frame_count("eat_black") == 12 and fc_sf.get_frame_count("face_swap") == 8
		and fc_sf.has_animation("walk_armless") and fc_sf.has_animation("eat_armless") and fc_sf.has_animation("walk_white_armless") and fc_sf.has_animation("walk_black_armless") and fc_sf.has_animation("face_swap_armless")
		and sw_sf.get_frame_count("walk") == 16 and sw_sf.get_frame_count("eat") == 12 and sw_sf.get_frame_count("walk_alt") == 16 and sw_sf.get_frame_count("eat_alt") == 12
		and sw_sf.has_animation("walk_armless") and sw_sf.has_animation("eat_armless") and sw_sf.has_animation("walk_alt_armless") and sw_sf.has_animation("eat_alt_armless"),
		"3 只杂技僵尸具备完整 Method 4C 动作序列与断臂变体")
	var garden_parts_ok := true
	for gp_id: String in ["garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji"]:
		var glay := ZombieVisualAssets.get_sprite_layout(gp_id)
		var g_arm := str(glay.get("arm_part", ""))
		var g_head := str(glay.get("head_part", ""))
		var g_tex := VisualAssets.get_texture("res://assets/zombies/%s/sheet.png" % gp_id)
		if g_arm == "" or g_head == "" or not ResourceLoader.exists("res://assets/zombies/parts/" + g_arm) or not ResourceLoader.exists("res://assets/zombies/parts/" + g_head) or g_tex == null or g_tex.get_width() > 4096 or g_tex.get_height() > 4096:
			garden_parts_ok = false
	_ok(garden_parts_ok, "5 只重制园林僵尸具备专属掉落件且图集尺寸 <= 4096")
	# 吐火杂耍：冰系打断蓄火呛烟 + 火系引爆油葫芦伤敌轻灼植
	var z_fb := (load("res://scenes/zombies/garden_fire_breather.tscn") as PackedScene).instantiate() as ZombieBase
	z_fb.setup(DataRegistry.get_zombie("garden_fire_breather")); z_fb.row = 1; z_fb.custom_speed_mult = 0.0
	z_fb.position = grid.grid_to_world(1, 5); g.add_child(z_fb); await get_tree().process_frame
	z_fb.trait_state["fire_windup"] = 0.5
	z_fb.take_damage(20.0, "ice")
	_ok(z_fb.is_stunned and float(z_fb.trait_state.get("fire_windup", 0.0)) <= 0.0, "吐火杂耍蓄火期间被冰击中会呛烟眩晕并打断")
	z_fb.is_stunned = false; z_fb.stun_timer = 0.0; z_fb.stun_immune_timer = 0.0
	var z_fb_ally := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_fb_ally.setup(DataRegistry.get_zombie("basic")); z_fb_ally.row = 1; z_fb_ally.custom_speed_mult = 0.0
	z_fb_ally.position = z_fb.position + Vector2(60.0, 0.0); g.add_child(z_fb_ally); await get_tree().process_frame
	var fb_ally_hp0 := z_fb_ally.current_health
	g.try_place_selected_at(Vector2i(5, 1), _deck_index("peashooter"))
	var fb_plant := grid.get_plant_at(1, 5) as PlantBase
	var fb_p_hp0 := fb_plant.current_health if fb_plant != null else 0.0
	z_fb.take_damage(15.0, "burn")
	_ok(float(z_fb.trait_state.get("oil_panic_t", 0.0)) > 0.0 and String(z_fb.anim_sprite.animation) == "oil_panic", "吐火杂耍受火系伤害立即进入油葫芦慌乱预警")
	await _wait(0.55)
	var fb_ally_hit := (not is_instance_valid(z_fb_ally)) or (not z_fb_ally.is_active) or z_fb_ally.current_health < fb_ally_hp0 - 100.0
	var fb_plant_hit := fb_plant != null and is_instance_valid(fb_plant) and fb_plant.current_health < fb_p_hp0
	_ok((not is_instance_valid(z_fb) or not z_fb.is_active) and fb_ally_hit and fb_plant_hit, "吐火杂耍炸油自爆重创周围僵尸并轻灼近身植物")
	if is_instance_valid(z_fb_ally): z_fb_ally.queue_free()
	if is_instance_valid(z_fb): z_fb.queue_free()
	if is_instance_valid(fb_plant): grid.remove_plant(1, 5, fb_plant); fb_plant.queue_free()
	# 川剧变脸：红提速易伤 -> 白扇挡1发直弹(穿透/抛投可绕) -> 黑减伤抗击退
	var z_fchg := (load("res://scenes/zombies/garden_face_changer.tscn") as PackedScene).instantiate() as ZombieBase
	z_fchg.setup(DataRegistry.get_zombie("garden_face_changer")); z_fchg.row = 2; z_fchg.custom_speed_mult = 0.0
	z_fchg.position = grid.grid_to_world(2, 6); g.add_child(z_fchg); await get_tree().process_frame
	_ok(str(z_fchg.trait_state.get("mask_name", "")) == "red" and z_fchg.speed_factors.get_product() >= 1.3 and ZombieAcrobatTraits.get_damage_mult(z_fchg, "normal") > 1.1,
		"川剧变脸起手红脸提供提速与易伤")
	z_fchg.take_damage(160.0, "normal")
	var white_ok := str(z_fchg.trait_state.get("mask_name", "")) == "white" and bool(z_fchg.trait_state.get("white_deflect_ready", false))
	var p_straight := Area2D.new(); p_straight.set_script(load("res://scripts/projectiles/projectile_base.gd")); g.add_child(p_straight)
	var p_fume := Area2D.new(); p_fume.set_script(load("res://scripts/projectiles/projectile_base.gd")); p_fume.set("damage_type_override", "fume"); g.add_child(p_fume)
	var def_fume := ZombieAcrobatTraits.try_deflect_projectile(p_fume, z_fchg)
	var def_straight := ZombieAcrobatTraits.try_deflect_projectile(p_straight, z_fchg)
	var def_again := ZombieAcrobatTraits.try_deflect_projectile(p_fume, z_fchg)
	if is_instance_valid(p_fume): p_fume.queue_free()
	if is_instance_valid(p_straight): p_straight.queue_free()
	_ok(white_ok and ZombieTraits.get_walk_anim(z_fchg) == "walk_white" and not def_fume and def_straight and not def_again and not bool(z_fchg.trait_state.get("white_deflect_ready", true)),
		"川剧变脸切白脸可扇挡1发直弹且穿透弹可绕过")
	z_fchg.trait_state["face_swap_t"] = 0.0
	z_fchg.take_damage(150.0, "normal")
	var x_blk0 := z_fchg.position.x
	z_fchg.apply_wind_pushback(45.0)
	_ok(str(z_fchg.trait_state.get("mask_name", "")) == "black" and ZombieTraits.get_walk_anim(z_fchg) == "walk_black" and ZombieAcrobatTraits.get_damage_mult(z_fchg, "normal") < 0.7 and is_equal_approx(z_fchg.position.x, x_blk0),
		"川剧变脸切黑脸获减伤并免疫风吹击退")
	z_fchg.queue_free()
	# 踩高跷：无视地刺与普通坚果、被高坚果拦停但保留高跷、三叶草/黄油/破甲断跷
	g.try_place_selected_at(Vector2i(4, 3), _deck_index("wallnut"))
	var sw_wall := grid.get_plant_at(3, 4) as PlantBase
	var sw_tall := (load("res://scenes/plants/tall_nut.tscn") as PackedScene).instantiate() as PlantBase
	sw_tall.setup(DataRegistry.get_plant("tall_nut")); sw_tall.grid_pos = Vector2i(3, 3); sw_tall.position = grid.grid_to_world(3, 3); g.add_child(sw_tall)
	var sw_sp := (load("res://scenes/plants/spikeweed.tscn") as PackedScene).instantiate() as PlantBase
	sw_sp.setup(DataRegistry.get_plant("spikeweed")); sw_sp.grid_pos = Vector2i(5, 3); sw_sp.position = grid.grid_to_world(3, 5); g.add_child(sw_sp)
	var z_sw := (load("res://scenes/zombies/garden_stilt_walker.tscn") as PackedScene).instantiate() as ZombieBase
	z_sw.setup(DataRegistry.get_zombie("garden_stilt_walker")); z_sw.row = 3; z_sw.custom_speed_mult = 0.0
	z_sw.position = sw_sp.position; g.add_child(z_sw); await get_tree().process_frame
	var sp_hits: Array = sw_sp.call("_find_overlapping_zombies")
	var cross_wall: bool = ZombieTraits.on_before_bite(z_sw, sw_wall)
	var stop_tall: bool = not ZombieTraits.on_before_bite(z_sw, sw_tall)
	_ok(ZombieAcrobatTraits.is_on_stilts(z_sw) and not (z_sw in sp_hits) and cross_wall and stop_tall and ZombieAcrobatTraits.is_on_stilts(z_sw),
		"踩高跷免疫地刺并跨过普通坚果，被高坚果拦停且不断跷")
	ZombieAcrobatTraits.on_blover_gust(z_sw)
	_ok(z_sw.armor_broken and not ZombieAcrobatTraits.is_on_stilts(z_sw) and z_sw.is_stunned and ZombieTraits.get_walk_anim(z_sw) == "walk_alt",
		"三叶草吹风可震断高跷并令其眩晕切换常态")
	var z_sw2 := (load("res://scenes/zombies/garden_stilt_walker.tscn") as PackedScene).instantiate() as ZombieBase
	z_sw2.setup(DataRegistry.get_zombie("garden_stilt_walker")); z_sw2.row = 3; z_sw2.custom_speed_mult = 0.0
	z_sw2.position = grid.grid_to_world(3, 6); g.add_child(z_sw2); await get_tree().process_frame
	z_sw2.apply_stun(1.2, "butter")
	_ok(z_sw2.armor_broken and not ZombieAcrobatTraits.is_on_stilts(z_sw2), "黄油眩晕可打断踩高跷")
	z_sw.queue_free(); z_sw2.queue_free(); sw_tall.queue_free(); sw_sp.queue_free()
	if is_instance_valid(sw_wall): grid.remove_plant(3, 4, sw_wall); sw_wall.queue_free()
	_ok(DeckAdvisor.get_weakness_hint("garden_fire_breather") != "" and DeckAdvisor.get_weakness_hint("garden_face_changer") != "" and DeckAdvisor.get_weakness_hint("garden_stilt_walker") != "",
		"图鉴克制提示覆盖 3 只杂技僵尸")

	# 10b. 冰糖葫芦僵尸（garden_tanghulu）与太极僵尸（garden_taiji）
	var th_zd := DataRegistry.get_zombie("garden_tanghulu")
	var th_sf := ZombieVisualAssets.get_zombie_frames("garden_tanghulu")
	_ok(th_zd != null and ResourceLoader.exists("res://scenes/zombies/garden_tanghulu.tscn") and "chinese_garden" in th_zd.theme_tags \
		and th_sf.get_frame_count("walk") == 16 and th_sf.get_frame_count("walk_empty") == 16 and th_sf.get_frame_count("walk_alt") == 16 \
		and th_sf.get_frame_count("throw") == 10 and th_sf.get_frame_count("eat") == 12 and th_sf.get_frame_count("eat_alt") == 12 \
		and th_sf.has_animation("walk_armless") and th_sf.has_animation("walk_empty_armless") and th_sf.has_animation("walk_alt_armless") \
		and th_sf.has_animation("throw_armless") and th_sf.has_animation("eat_armless") and th_sf.has_animation("eat_alt_armless"),
		"garden_tanghulu 数据/场景/完整 Method 4C 动作图集齐全")
	g.try_place_selected_at(Vector2i(2, 1), _deck_index("peashooter"))
	var th_pea := grid.get_plant_at(1, 2) as PlantBase
	var z_th := (load("res://scenes/zombies/garden_tanghulu.tscn") as PackedScene).instantiate() as ZombieBase
	z_th.custom_hp_mult = 15.0; z_th.setup(th_zd); z_th.row = 1; z_th.custom_speed_mult = 0.0
	z_th.position = th_pea.position + Vector2(260.0, 0.0); g.add_child(z_th)
	z_th.trait_state["tanghulu_cd"] = 0.05
	await _wait(0.70)
	await _wait(0.55)
	_ok(int(z_th.trait_state.get("tanghulu_ammo", -1)) == 4 and ZombieGardenTanghulu.is_plant_syruped(th_pea) \
		and ZombieGardenTanghulu.get_plant_tick_mult(th_pea) < 0.6,
		"冰糖葫芦抛射糖串消耗弹药并粘滞减速后排植物")
	# 保护伞弹飞糖串
	g.try_place_selected_at(Vector2i(2, 2), _deck_index("peashooter"))
	var th_pea2 := grid.get_plant_at(2, 2) as PlantBase
	var th_umb := (load("res://scenes/plants/umbrella_leaf.tscn") as PackedScene).instantiate() as PlantBase
	th_umb.setup(DataRegistry.get_plant("umbrella_leaf")); th_umb.grid_pos = Vector2i(3, 2)
	grid.place_plant(th_umb, 2, 3); th_umb.position = grid.grid_to_world(2, 3); g.add_child(th_umb)
	ZombieGardenTanghulu.launch_skewer(z_th, th_pea2)
	await _wait(0.55)
	_ok(not ZombieGardenTanghulu.is_plant_syruped(th_pea2), "叶子保护伞可弹开冰糖葫芦且不挂糖浆")
	# 暖源加速融糖
	var warm := (load("res://scenes/plants/torchwood.tscn") as PackedScene).instantiate() as PlantBase
	warm.setup(DataRegistry.get_plant("torchwood"))
	var warm_cell: Cell = null
	for gp: Vector2i in [Vector2i(2,0), Vector2i(1,1), Vector2i(3,1), Vector2i(1,0)]:
		var candidate := grid.get_cell(gp.y, gp.x)
		if candidate != null and not candidate.is_occupied:
			warm_cell = candidate; break
	g.add_child(warm)
	if warm_cell != null: warm_cell.place_plant(warm)
	var warm_detect := ZombieGardenTanghulu._is_plant_warmed(th_pea)
	await _wait(1.8)
	_ok(warm_detect and not ZombieGardenTanghulu.is_plant_syruped(th_pea), "暖源格可大幅加速融化冰糖葫芦糖浆")
	if warm_cell != null: grid.remove_plant(warm.grid_pos.y, warm.grid_pos.x, warm)
	warm.queue_free()

	# 弹药耗尽空靶重敲 + 火焰烧靶缴械
	z_th.trait_state["tanghulu_ammo"] = 0
	z_th.trait_state["tanghulu_target_intact"] = true
	z_th.trait_state["tanghulu_pole_hits"] = 4
	var th_p2_hp0 := th_pea2.current_health
	ZombieGardenTanghulu.on_bite(z_th, th_pea2)
	_ok(th_pea2.current_health <= th_p2_hp0 - 20.0, "冰糖葫芦弹尽后空草靶重敲造成额外伤害")
	for _n: int in range(3): ZombieGardenTanghulu.on_bite(z_th, th_pea2)
	_ok(ZombieGardenTanghulu.get_eat_anim(z_th) == "eat_alt", "空草靶自然打坏后切换普通啃咬")
	z_th.trait_state["tanghulu_target_intact"] = true
	z_th.trait_state["tanghulu_ammo"] = 5
	z_th.take_damage(10.0, "burn")
	_ok(not bool(z_th.trait_state.get("tanghulu_target_intact", true)) and ZombieGardenTanghulu.get_eat_anim(z_th) == "eat_alt" and ZombieTraits.get_walk_anim(z_th) == "walk_alt",
		"火焰伤害立即烧毁草靶提前缴械并切换徒手行走/啃咬")
	z_th.queue_free()
	if is_instance_valid(th_umb): grid.remove_plant(2, 3, th_umb); th_umb.queue_free()
	if is_instance_valid(th_pea2): grid.remove_plant(2, 2, th_pea2); th_pea2.queue_free()
	if is_instance_valid(th_pea): grid.remove_plant(1, 2, th_pea); th_pea.queue_free()

	var tj_zd := DataRegistry.get_zombie("garden_taiji")
	var tj_sf := ZombieVisualAssets.get_zombie_frames("garden_taiji")
	_ok(tj_zd != null and ResourceLoader.exists("res://scenes/zombies/garden_taiji.tscn") and "chinese_garden" in tj_zd.theme_tags \
		and tj_sf.get_frame_count("walk") == 16 and tj_sf.get_frame_count("taiji_guard") == 12 \
		and tj_sf.get_frame_count("eat") == 12 and tj_sf.has_animation("walk_armless") and tj_sf.has_animation("taiji_guard_armless") and tj_sf.has_animation("eat_armless"),
		"garden_taiji 数据/场景/完整 Method 4C 动作图集齐全")
	_ok(tj_zd != null and tj_zd.trait_id == "taiji_balance", "太极资源注册新版阴阳分劲")
	var z_tj := _taiji_fixture(g, grid, 1, 6, "garden_taiji")
	var same_lane := _taiji_fixture(g, grid, 1, 6)
	await _wait(0.45)
	_ok(not z_tj.trait_state.has("taiji_partner"), "太极不和同排或空邻排连线")
	var below := _taiji_fixture(g, grid, 2, 6)
	var above := _taiji_fixture(g, grid, 0, 6)
	var above_late := _taiji_fixture(g, grid, 0, 6)
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(0.15)
	var chosen := z_tj.trait_state.get("taiji_partner") as WeakRef
	_ok(chosen != null and chosen.get_ref() == above and z_tj.trait_state.has("taiji_windup"), "起势锁定上排且同排等距选先出生搭档")
	var other := _taiji_fixture(g, grid, 1, 6, "garden_taiji")
	await _wait(0.15)
	var other_chosen := other.trait_state.get("taiji_partner") as WeakRef
	_ok(other_chosen != null and other_chosen.get_ref() != above, "起势阶段即独占搭档")
	other.die()
	_ok(float(z_tj.trait_state.get("taiji_link", 0.0)) == 0.0, "起势途中还不分摊")
	var windup_hp := z_tj.current_health
	z_tj.take_damage(100.0, "normal", true)
	_ok(is_equal_approx(windup_hp - z_tj.current_health, 100.0), "起势命中正常全额承伤")
	await _wait(0.75)
	_ok(float(z_tj.trait_state.get("taiji_link", 0.0)) > 3.5 and z_tj.anim_sprite.animation == "walk", "起势约0.8秒后连线并恢复行进")
	var lead_hp := z_tj.current_health
	var partner_hp := above.current_health
	var straight_p := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	straight_p.damage = 100.0
	straight_p.set_meta("gold_bullet", true)
	straight_p.position = z_tj.position
	straight_p.row = 1
	g.add_child(straight_p)
	straight_p._hit_zombie(z_tj)
	_ok(is_equal_approx(lead_hp - z_tj.current_health, 65.0) and is_equal_approx(partner_hp - above.current_health, 35.0), "直射不反弹，真实弹丸命中结算65/35")
	var lob_p := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	lob_p.damage = 100.0
	lob_p.set_meta("gold_bullet", true)
	lob_p.is_lobbed = true
	lob_p.damage_type_override = "lob"
	lob_p.position = z_tj.position
	lob_p.row = 1
	lob_p.splash_radius = 130.0
	lob_p.splash_damage_ratio = 0.5
	g.add_child(lob_p)
	lead_hp = z_tj.current_health; partner_hp = above.current_health
	lob_p._hit_zombie(z_tj)
	_ok(is_equal_approx(lead_hp - z_tj.current_health, 65.0) and is_equal_approx(partner_hp - above.current_health, 85.0), "抛射直击分摊，搭档吃到自己的溅射全额")
	lead_hp = z_tj.current_health
	z_tj.take_damage(100.0, "ice")
	z_tj.take_damage(100.0, "burn")
	z_tj.take_damage(100.0, "trap", true)
	z_tj.take_damage(100.0, "execute", true)
	z_tj.take_damage(0.0, "normal", true)
	_ok(is_equal_approx(lead_hp - z_tj.current_health, 400.0), "范围冰伤、持续灼烧、地刺、处决不分摊，零伤害不扣血")
	lead_hp = z_tj.current_health
	above.take_damage(15.0, "normal", true)
	_ok(is_equal_approx(z_tj.current_health, lead_hp), "搭档被直接攻击不反向分摊")
	above.current_health = 20.0
	above.current_armor_health = 80.0
	var deaths := [0]
	var did_die := func(unit: Node) -> void:
		if unit == above: deaths[0] += 1
	EventBus.zombie_died.connect(did_die)
	z_tj.take_damage(100.0, "normal", true)
	z_tj.take_damage(100.0, "normal", true)
	EventBus.zombie_died.disconnect(did_die)
	_ok(deaths[0] == 1 and not above.is_active and is_equal_approx(above.current_armor_health, 80.0) \
		and is_equal_approx(lead_hp - z_tj.current_health, 180.0) and not z_tj.trait_state.has("taiji_partner"),
		"搭档仅剩20血只转20、不再过甲、只死一次，同帧后续伤害不再分摊")
	_ok(is_equal_approx(float(z_tj.trait_state["taiji_cd"]), 8.0), "断线后开始8秒冷却")
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(0.15)
	z_tj.apply_stun(0.3, "butter")
	_ok(not z_tj.trait_state.has("taiji_partner") and not above_late.trait_state.has("taiji_owner"), "黄油打断起势并释放搭档")
	await _wait(0.45)
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(1.0)
	_ok(float(z_tj.trait_state.get("taiji_link", 0.0)) > 0.0, "解除硬控后可重新连线")
	above_late.position.x += 170.0
	await _wait(0.1)
	_ok(not z_tj.trait_state.has("taiji_partner"), "搭档离开1.5格后断线")
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(1.0)
	_ok(float(z_tj.trait_state.get("taiji_link", 0.0)) > 0.0, "上方无合格搭档时可选择下方")
	await _wait(4.0)
	_ok(not z_tj.trait_state.has("taiji_partner") and not below.trait_state.has("taiji_owner"), "4秒后自然断线")
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(1.0)
	z_tj.apply_stun(0.2, "butter")
	_ok(not z_tj.trait_state.has("taiji_partner") and not below.trait_state.has("taiji_owner"), "生效中的连线也会被眩晕中止")
	await _wait(0.35)
	z_tj.trait_state["taiji_cd"] = 0.0
	await _wait(1.0)
	z_tj.die()
	_ok(not below.trait_state.has("taiji_owner"), "太极阵亡立即释放搭档")
	same_lane.queue_free(); below.queue_free(); above_late.queue_free()
	_ok(DeckAdvisor.get_weakness_hint("garden_tanghulu") != "" and DeckAdvisor.get_weakness_hint("garden_taiji") != "",
		"图鉴克制提示覆盖冰糖葫芦与太极僵尸")

	# 11. 运河泳池专属僵尸（拖网渔夫/船锚水手/救生哨手/铜盔深潜/鱼叉手）：图集、标签隔离与差异化特性
	grid.clear_all(); await get_tree().process_frame
	for kzid: String in ["canal_netter", "canal_sailor", "canal_lifeguard", "canal_diver", "canal_harpooner"]:
		var kzd: ZombieData = DataRegistry.get_zombie(kzid)
		_ok(kzd != null and ResourceLoader.exists("res://scenes/zombies/%s.tscn" % kzid) and "aquatic" in kzd.theme_tags and not (kzid in base_pool_ids), "%s 已注册、带 aquatic 标签且未污染常规刷怪池" % kzid)
		var ksf := ZombieVisualAssets.get_zombie_frames(kzid)
		var kdf := ZombieVisualAssets.get_death_frames(kzid)
		var klay := ZombieVisualAssets.get_sprite_layout(kzid)
		var walk_t := ksf.get_frame_texture("walk", 0)
		var die_t := kdf.get_frame_texture("die", 7)
		var sc_y := (klay.get("scale", Vector2.ONE) as Vector2).y
		var die_border_ok := true
		if die_t != null:
			var d_img := die_t.get_image()
			if d_img != null:
				var dw := d_img.get_width(); var dh := d_img.get_height()
				for bx: int in range(dw):
					if d_img.get_pixel(bx, 0).a > 0.01 or d_img.get_pixel(bx, dh - 1).a > 0.01:
						die_border_ok = false; break
				if die_border_ok:
					for by: int in range(dh):
						if d_img.get_pixel(0, by).a > 0.01 or d_img.get_pixel(dw - 1, by).a > 0.01:
							die_border_ok = false; break
		_ok(ksf.has_animation("walk") and ksf.has_animation("eat") and ksf.get_frame_count("walk") >= 4 \
			and kdf.has_animation("die") and str(klay.get("arm_part", "")) == kzid + "_arm.png" and str(klay.get("head_part", "")) == kzid + "_head.png" \
			and walk_t != null and int(walk_t.get_height()) == 180 and walk_t.get_height() * sc_y <= 145.0 \
			and die_t != null and die_t.get_width() >= walk_t.get_width() and die_t.get_height() >= walk_t.get_height() and die_border_ok, \
			"%s 具备运河专属图集、规范高度、无裁切倒地序列与头/臂部件" % kzid)
	for kazid: String in ["canal_sailor", "canal_lifeguard"]:
		var kasf := ZombieVisualAssets.get_zombie_frames(kazid)
		_ok(kasf.has_animation("walk_alt") and kasf.has_animation("eat_alt") and ZombieDeathFX.get_armor_damage_part(kazid, 1) != null and ZombieDamageVisuals.get_broken_armor_texture(kazid) != null, \
			"%s 具备破甲后无甲图集与碎甲部件" % kazid)
	_ok(RowSpawnSelector.resolve_zombie_affinity(DataRegistry.get_zombie("canal_diver")) == "water" and RowSpawnSelector.resolve_zombie_affinity(DataRegistry.get_zombie("canal_netter")) == "both", \
		"铜盔深潜限定水路，其余运河僵尸水陆两栖")
	g.try_place_selected_at(Vector2i(3, 2), _deck_index("peashooter"))
	g.try_place_selected_at(Vector2i(4, 2), _deck_index("wallnut"))
	var k_net_pea := grid.get_plant_at(2, 3) as PlantBase
	var k_net_wall := grid.get_plant_at(2, 4) as PlantBase
	k_net_pea.attack_timer = 0.0
	var z_knet := (load("res://scenes/zombies/canal_netter.tscn") as PackedScene).instantiate() as ZombieBase
	z_knet.setup(DataRegistry.get_zombie("canal_netter")); z_knet.row = 2; z_knet.custom_speed_mult = 0.0
	z_knet.position = k_net_wall.position + Vector2(95.0, 0.0); g.add_child(z_knet)
	z_knet.trait_state["net_cd"] = 0.05
	await _wait(0.25)
	_ok(ZombieCanalNetter.get_tether_target(z_knet) == k_net_pea and ZombieCanalNetter.is_plant_net_bound(k_net_pea) and not ZombieCanalNetter.is_plant_net_bound(k_net_wall) \
		and ZombieCanalNetter.get_plant_tick_mult(k_net_pea) < 0.6 and k_net_pea.attack_timer > 0.8 and float(z_knet.trait_state.get("net_cd", 0.0)) > 5.0, \
		"拖网渔夫越过坚果撒湿网连绳后排、降速45%%并进入7.5秒冷却")
	if g.tactical_controller != null:
		g.tactical_controller.cancel_modes()
		TacticalSkillHelper.handle_glove_click(g.tactical_controller, Vector2i(3, 2))
		_ok(g.tactical_controller.picked_plant == null, "被湿网连绳缠住的植物不可被禅境手套移走")
	var k_pea_hp0 := k_net_pea.current_health; var k_pea_at0 := k_net_pea.attack_timer
	ZombieCanalNetter.on_bite(z_knet, k_net_wall)
	ZombieCanalNetter.on_bite(z_knet, k_net_wall)
	_ok(k_net_pea.current_health <= k_pea_hp0 - 30.0 and k_net_pea.attack_timer > k_pea_at0 and bool(z_knet.trait_state.get("net_smash_primed", false)), \
		"拖网渔夫前2口拽绳啃咬同步拉伤并迟滞后排，随后蓄力甩兜")
	var k_wall_hp0 := k_net_wall.current_health; var k_pea_hp1 := k_net_pea.current_health
	ZombieCanalNetter.on_bite(z_knet, k_net_wall)
	var k_puddle_ok := g.environment_controller != null and int(g.environment_controller.get_cell_eco(2, 4).get("puddle_level", 0)) >= 1
	_ok(k_net_wall.current_health <= k_wall_hp0 - 35.0 and k_net_pea.current_health <= k_pea_hp1 - 30.0 and k_puddle_ok, \
		"拖网渔夫第3咬甩网兜砸额外重击前排、越格溅射后1格并泼出浅水洼")
	z_knet.apply_wind_pushback(32.0)
	await get_tree().process_frame; await get_tree().process_frame
	_ok(not ZombieCanalNetter.is_plant_net_bound(k_net_pea) and ZombieCanalNetter.get_plant_tick_mult(k_net_pea) == 1.0, \
		"击退拖网渔夫立即断绳解网并恢复后排攻速")
	z_knet.trait_state["net_cd"] = 0.05
	await _wait(0.20)
	var k_rebound := ZombieCanalNetter.is_plant_net_bound(k_net_pea)
	z_knet.die()
	await get_tree().process_frame; await get_tree().process_frame
	_ok(k_rebound and not ZombieCanalNetter.is_plant_net_bound(k_net_pea), \
		"击杀拖网渔夫立即断绳解救后排植物")
	if g.environment_controller != null: g.environment_controller.soil.set_cell_puddle_for_test(2, 4, 0)
	if is_instance_valid(k_net_wall): grid.remove_plant(2, 4, k_net_wall); k_net_wall.queue_free()
	if is_instance_valid(k_net_pea): grid.remove_plant(2, 3, k_net_pea); k_net_pea.queue_free()
	g.try_place_selected_at(Vector2i(5, 1), _deck_index("peashooter"))
	var k_sail_plant := grid.get_plant_at(1, 5) as PlantBase
	var z_ksail := (load("res://scenes/zombies/canal_sailor.tscn") as PackedScene).instantiate() as ZombieBase
	z_ksail.setup(DataRegistry.get_zombie("canal_sailor")); z_ksail.row = 1; z_ksail.custom_speed_mult = 0.0
	z_ksail.position = k_sail_plant.position + Vector2(90.0, 0.0); g.add_child(z_ksail); await get_tree().process_frame
	var k_sail_atk := float(k_sail_plant.attack_timer)
	z_ksail.take_damage(z_ksail.current_armor_health + 5.0, "normal")
	_ok(z_ksail.armor_broken and String(z_ksail.anim_sprite.animation) == "anchor_break" and z_ksail.speed_factors.get_product() >= 1.35 \
		and float(k_sail_plant.attack_timer) >= k_sail_atk + 0.8, "船锚水手碎锚后暴走提速、切换无甲图集并砸停前方植物")
	await _wait(0.90)
	z_ksail.take_damage(z_ksail.current_health * 0.60, "normal")
	_ok(z_ksail.arm_dropped and String(z_ksail.anim_sprite.animation).begins_with("walk_alt") \
		and str(ZombieVisualAssets.get_sprite_layout("canal_sailor").get("arm_part", "")) == "canal_sailor_arm.png", "船锚水手半血断臂后保留无甲动画并飞出专属断臂部件")
	z_ksail.queue_free()
	var z_kbuf := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_kbuf.setup(DataRegistry.get_zombie("basic")); z_kbuf.row = 3; z_kbuf.custom_speed_mult = 0.0
	z_kbuf.position = grid.grid_to_world(3, 6); g.add_child(z_kbuf)
	var z_klife := (load("res://scenes/zombies/canal_lifeguard.tscn") as PackedScene).instantiate() as ZombieBase
	z_klife.setup(DataRegistry.get_zombie("canal_lifeguard")); z_klife.row = 3; z_klife.custom_speed_mult = 0.0
	z_klife.position = z_kbuf.position + Vector2(-90.0, 0.0); g.add_child(z_klife)
	z_klife.trait_state["whistle_cd"] = 0.05
	await _wait(0.48)
	var k_buff_on := z_kbuf.speed_factors.get_product()
	await _wait_until(func() -> bool: return z_kbuf.speed_factors.get_product() <= 1.02, 3.6, 0.05)
	var k_buff_off := z_kbuf.speed_factors.get_product()
	_ok(k_buff_on >= 1.15 and k_buff_off <= 1.02, "救生哨手吹响集合哨令附近同行僵尸短时提速，3 秒后失效")
	z_klife.queue_free(); z_kbuf.queue_free()
	grid.get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.WATER)
	var z_kdiv := (load("res://scenes/zombies/canal_diver.tscn") as PackedScene).instantiate() as ZombieBase
	z_kdiv.setup(DataRegistry.get_zombie("canal_diver")); z_kdiv.row = 2; z_kdiv.custom_speed_mult = 0.0
	z_kdiv.position = grid.grid_to_world(2, 6); g.add_child(z_kdiv); await _wait(0.12)
	var k_div_water := z_kdiv.speed_factors.get_product()
	z_kdiv.position = grid.grid_to_world(2, 4); await _wait(0.12)
	var k_div_land := z_kdiv.speed_factors.get_product()
	_ok(k_div_water >= 1.15 and k_div_land <= 1.02 and ZombieTraits.adjust_slow_amount(z_kdiv, 0.5) < 0.3, "铜盔深潜在水路提速、上岸恢复且具备 50%% 减速抗性")
	var div_has_anims := z_kdiv.anim_sprite != null and z_kdiv.anim_sprite.sprite_frames != null \
		and z_kdiv.anim_sprite.sprite_frames.get_frame_count("eat") == 12 \
		and z_kdiv.anim_sprite.sprite_frames.get_frame_count("walk_alt") == 16 \
		and z_kdiv.anim_sprite.sprite_frames.get_frame_count("eat_alt") == 12
	var div_eat_armored := ZombieTraits.get_eat_anim(z_kdiv)
	z_kdiv.take_damage(z_kdiv.current_armor_health + 5.0, "normal")
	_ok(div_has_anims and div_eat_armored == "eat" and z_kdiv.armor_broken \
		and ZombieTraits.get_walk_anim(z_kdiv) == "walk_alt" and ZombieTraits.get_eat_anim(z_kdiv) == "eat_alt", \
		"铜盔深潜戴盔重击、破盔后切换无盔步行/啃咬双形态")
	z_kdiv.queue_free()
	g.try_place_selected_at(Vector2i(4, 2), _deck_index("peashooter"))
	var k_harp_plant := grid.get_plant_at(2, 4) as PlantBase
	var k_harp_hp := k_harp_plant.current_health
	var z_kharp := (load("res://scenes/zombies/canal_harpooner.tscn") as PackedScene).instantiate() as ZombieBase
	z_kharp.setup(DataRegistry.get_zombie("canal_harpooner")); z_kharp.row = 2; z_kharp.custom_speed_mult = 0.0
	z_kharp.position = k_harp_plant.position + Vector2(100.0, 0.0); g.add_child(z_kharp)
	z_kharp.trait_state["harpoon_cd"] = 0.05
	await _wait(0.55)
	_ok(k_harp_plant.current_health < k_harp_hp - 15.0, "鱼叉手在啃食距离外中距鱼叉突刺前方植物")
	z_kharp.queue_free()
	await get_tree().process_frame
	var mag_p := (load("res://scenes/plants/magnet_shroom.tscn") as PackedScene).instantiate() as PlantBase
	mag_p.setup(DataRegistry.get_plant("magnet_shroom"))
	mag_p.position = grid.grid_to_world(1, 3); mag_p.set_process(false); g.add_child(mag_p)
	var z_mlife := (load("res://scenes/zombies/canal_lifeguard.tscn") as PackedScene).instantiate() as ZombieBase
	z_mlife.setup(DataRegistry.get_zombie("canal_lifeguard")); z_mlife.row = 1; z_mlife.custom_speed_mult = 0.0
	z_mlife.position = grid.grid_to_world(1, 4); g.add_child(z_mlife)
	var mag_pick_life: Variant = mag_p.call("_find_metal_zombie")
	z_mlife.queue_free(); await get_tree().process_frame
	var z_msail := (load("res://scenes/zombies/canal_sailor.tscn") as PackedScene).instantiate() as ZombieBase
	z_msail.setup(DataRegistry.get_zombie("canal_sailor")); z_msail.row = 1; z_msail.custom_speed_mult = 0.0
	z_msail.position = grid.grid_to_world(1, 4); g.add_child(z_msail)
	var mag_pick_sail: Variant = mag_p.call("_find_metal_zombie")
	_ok(mag_pick_life == null and mag_pick_sail == z_msail, "磁力菇可锁定带锚船锚水手且不误吸救生圈")
	z_msail.queue_free(); mag_p.queue_free()
	var diver_hint := DeckAdvisor.format_zombie_hover_detail({"id": "canal_diver", "name": "铜盔深潜僵尸"}, 1)
	_ok((not ("缠绕水草" in diver_hint)) and ("猫尾草" in diver_hint), "铜盔深潜克制提示指向已实装植物且不含未实装植物名")

	# 12. 盘丝洞 DLC 世界与 9 种专属僵尸
	var p_th := DataRegistry.get_theme("pansidong")
	var p_map := DataRegistry.get_battle_map("pansidong_cavern")
	var p_cfg := BossSkillConfig.build_for_theme(p_th)
	_ok(p_th != null and p_th.is_dlc and p_th.boss_zombie_id == "pansidong_queen" and p_th.bgm_id == "world_pansidong" \
		and ResourceLoader.exists(p_th.background_path) and p_map != null and p_map.rows == 5 and p_map.cols == 9 \
		and p_map.terrain_grid.size() == 45 and p_cfg.profile_id == "spider_queen" and "pansidong_spiderling" in p_cfg.summon_zombie_ids, \
		"盘丝洞 DLC 主题、5x9 地图、背景贴图与蛛母 Boss 配置全部就绪")
	for pzid: String in ["pansidong_webber", "pansidong_scout", "pansidong_cocoon", "pansidong_queen", \
			"pansidong_spinner", "pansidong_rappler", "pansidong_guard", "pansidong_shaman", "pansidong_spiderling"]:
		var pzd: ZombieData = DataRegistry.get_zombie(pzid)
		_ok(pzd != null and ResourceLoader.exists("res://scenes/zombies/%s.tscn" % pzid) and "pansidong" in pzd.theme_tags and not (pzid in base_pool_ids), \
			"%s 已注册、带 pansidong 标签且未污染常规刷怪池" % pzid)
		var psf := ZombieVisualAssets.get_zombie_frames(pzid)
		var pdf := ZombieVisualAssets.get_death_frames(pzid)
		var play := ZombieVisualAssets.get_sprite_layout(pzid)
		var p_has_lh := pdf.has_animation("lost_head_walk")
		var lh_expect := (pzid == "pansidong_webber")
		var p_walk_t := psf.get_frame_texture("walk", 0)
		var p_die_t := pdf.get_frame_texture("die", 7)
		var die_sz_ok := p_die_t != null and (lh_expect or (p_die_t.get_width() >= p_walk_t.get_width() and p_die_t.get_height() >= p_walk_t.get_height()))
		if die_sz_ok and not lh_expect:
			var d_im := p_die_t.get_image()
			if d_im != null:
				var dw := d_im.get_width(); var dh := d_im.get_height()
				for bx: int in range(dw):
					if d_im.get_pixel(bx, 0).a > 0.01 or d_im.get_pixel(bx, dh - 1).a > 0.01:
						die_sz_ok = false; break
				if die_sz_ok:
					for by: int in range(dh):
						if d_im.get_pixel(0, by).a > 0.01 or d_im.get_pixel(dw - 1, by).a > 0.01:
							die_sz_ok = false; break
		_ok(psf.has_animation("walk") and psf.has_animation("eat") and pdf.has_animation("die") \
			and p_has_lh == lh_expect and die_sz_ok \
			and ResourceLoader.exists("res://assets/zombies/parts/" + str(play.get("arm_part", ""))) \
			and ResourceLoader.exists("res://assets/zombies/parts/" + str(play.get("head_part", ""))), \
			"%s 具备盘丝洞完整动画、无裁切死亡与专属头/臂部件" % pzid)
	for pazid: String in ["pansidong_webber", "pansidong_cocoon", "pansidong_guard"]:
		var pasf := ZombieVisualAssets.get_zombie_frames(pazid)
		_ok(pasf.has_animation("walk_alt") and pasf.has_animation("eat_alt") \
			and ZombieDeathFX.get_armor_damage_part(pazid, 1) != null \
			and ZombieDamageVisuals.get_broken_armor_texture(pazid) != null, \
			"%s 具备无甲图集与原生碎甲部件" % pazid)
	var z_pscout := (load("res://scenes/zombies/pansidong_scout.tscn") as PackedScene).instantiate() as ZombieBase
	z_pscout.setup(DataRegistry.get_zombie("pansidong_scout"))
	_ok(is_equal_approx(ZombieTraits.adjust_slow_amount(z_pscout, 0.5), 0.25), "pansidong_scout 具备 50% 减速抗性")
	z_pscout.queue_free()
	var z_pqueen_sr := (load("res://scenes/zombies/pansidong_queen.tscn") as PackedScene).instantiate() as ZombieBase
	z_pqueen_sr.is_boss = true; z_pqueen_sr.setup(DataRegistry.get_zombie("pansidong_queen"))
	_ok(is_equal_approx(ZombieTraits.adjust_slow_amount(z_pqueen_sr, 0.5), 0.40), "pansidong_queen 具备 R1 寒抗（保留 80% 减速幅度）")
	z_pqueen_sr.queue_free()
	var z_spdl := (load("res://scenes/zombies/pansidong_spiderling.tscn") as PackedScene).instantiate() as ZombieBase
	z_spdl.setup(DataRegistry.get_zombie("pansidong_spiderling"))
	_ok(is_equal_approx(ZombieTraits.adjust_slow_amount(z_spdl, 0.5), 0.325), "pansidong_spiderling 具备 35%% 减速抗性")
	z_spdl.queue_free()

	grid.clear_all(); await get_tree().process_frame
	g.try_place_selected_at(Vector2i(3, 1), _deck_index("peashooter"))
	var p_web_plant := grid.get_plant_at(1, 3) as PlantBase
	p_web_plant.attack_timer = 0.0
	var z_pweb := (load("res://scenes/zombies/pansidong_webber.tscn") as PackedScene).instantiate() as ZombieBase
	z_pweb.setup(DataRegistry.get_zombie("pansidong_webber")); z_pweb.row = 1; z_pweb.custom_speed_mult = 0.0
	z_pweb.position = p_web_plant.position + Vector2(95.0, 0.0); g.add_child(z_pweb)
	z_pweb.take_damage(z_pweb.current_armor_health + 5.0, "normal")
	_ok(z_pweb.armor_broken and p_web_plant.attack_timer >= 1.0, "蛛笠行者破笠后缠丝推迟前方植物攻击")
	z_pweb.queue_free()

	var before_imps: Array = []
	for zv in get_tree().get_nodes_in_group("zombies"):
		before_imps.append(zv)
	var z_pcoc := (load("res://scenes/zombies/pansidong_cocoon.tscn") as PackedScene).instantiate() as ZombieBase
	z_pcoc.setup(DataRegistry.get_zombie("pansidong_cocoon")); z_pcoc.row = 2; z_pcoc.custom_speed_mult = 0.0
	z_pcoc.position = grid.grid_to_world(2, 6); g.add_child(z_pcoc)
	z_pcoc.take_damage(z_pcoc.current_armor_health + 5.0, "normal")
	var spawned_imps: Array[ZombieBase] = []
	for zv in get_tree().get_nodes_in_group("zombies"):
		if not (zv in before_imps) and zv != z_pcoc and (zv as ZombieBase).zombie_data != null and (zv as ZombieBase).zombie_data.zombie_id == "pansidong_spiderling":
			spawned_imps.append(zv as ZombieBase)
	var coc_normal_ok := z_pcoc.armor_broken and String(z_pcoc.anim_sprite.animation) == "walk_alt" and spawned_imps.size() >= 1 and z_pcoc.speed_factors.get_product() > 1.3
	for si in spawned_imps: si.queue_free()
	z_pcoc.queue_free()
	var z_pcoc_fire := (load("res://scenes/zombies/pansidong_cocoon.tscn") as PackedScene).instantiate() as ZombieBase
	z_pcoc_fire.setup(DataRegistry.get_zombie("pansidong_cocoon")); z_pcoc_fire.row = 2; z_pcoc_fire.custom_speed_mult = 0.0
	z_pcoc_fire.position = grid.grid_to_world(2, 6); g.add_child(z_pcoc_fire)
	var pre_fire_cnt := get_tree().get_nodes_in_group("zombies").size()
	z_pcoc_fire.take_damage(z_pcoc_fire.current_armor_health + 5.0, "burn")
	var fire_spawned := get_tree().get_nodes_in_group("zombies").size() > pre_fire_cnt
	_ok(coc_normal_ok and z_pcoc_fire.armor_broken and not fire_spawned, \
		"盘丝背卵常规破茧双孵并提速，火焰破茧烤巢 0 出怪")
	z_pcoc_fire.queue_free()

	g.try_place_selected_at(Vector2i(4, 3), _deck_index("peashooter"))
	var p_q_plant := grid.get_plant_at(3, 4) as PlantBase
	p_q_plant.attack_timer = 0.0
	var z_pqueen := (load("res://scenes/zombies/pansidong_queen.tscn") as PackedScene).instantiate() as ZombieBase
	z_pqueen.setup(DataRegistry.get_zombie("pansidong_queen")); z_pqueen.row = 3; z_pqueen.custom_speed_mult = 0.0
	z_pqueen.position = p_q_plant.position + Vector2(180.0, 0.0); g.add_child(z_pqueen)
	z_pqueen.trait_state["queen_web_cd"] = 0.05
	await _wait(0.25)
	var q_webbed := ZombiePansidongFx.is_cell_webbed(grid.get_cell(3, 4))
	var q_cocoon := p_q_plant.get_node_or_null("SilkCocoonOverlay") != null
	var q_cleared := ZombiePansidongFx.clear_webs_by_wind(get_tree()) >= 1
	_ok(p_q_plant.attack_timer >= 1.2 and float(z_pqueen.trait_state.get("queen_web_cd", 0.0)) > 5.0 and q_webbed and q_cocoon and q_cleared, \
		"盘丝蛛母吐丝裹茧封植并铺禁种粘网（三叶草可清网）")
	z_pqueen.queue_free()

	var z_pguard := (load("res://scenes/zombies/pansidong_guard.tscn") as PackedScene).instantiate() as ZombieBase
	z_pguard.setup(DataRegistry.get_zombie("pansidong_guard")); z_pguard.row = 1; z_pguard.custom_speed_mult = 0.0
	z_pguard.position = p_web_plant.position + Vector2(180.0, 0.0); g.add_child(z_pguard)
	var g_fume := ZombieTraits.modify_incoming_damage(z_pguard, 50.0, "fume")
	var g_lob := ZombieTraits.modify_incoming_damage(z_pguard, 50.0, "lob")
	var g_norm := ZombieTraits.modify_incoming_damage(z_pguard, 50.0, "normal")
	var g_hp_before := p_web_plant.current_health
	for _gi in range(5): ZombieTraits.modify_incoming_damage(z_pguard, 10.0, "normal")
	var g_counter_ok := p_web_plant.current_health < g_hp_before
	z_pguard.take_damage(z_pguard.current_armor_health * 1.4 + 20.0, "normal")
	_ok(float(g_fume.get("armor_dmg", 1.0)) == 0.0 and float(g_fume.get("hp_dmg", 0.0)) == 50.0 \
		and float(g_lob.get("armor_dmg", 1.0)) == 0.0 and is_equal_approx(float(g_norm.get("armor_dmg", 0.0)), 40.0) \
		and g_counter_ok and z_pguard.armor_broken and String(z_pguard.anim_sprite.animation) == "walk_alt", \
		"蛛甲盾卫绕盾直伤、常规 0.8x、每5弹反震且碎盾切无甲")
	z_pguard.queue_free()

	g.try_place_selected_at(Vector2i(5, 2), _deck_index("peashooter"))
	var p_sp_plant := grid.get_plant_at(2, 5) as PlantBase
	p_sp_plant.attack_timer = 0.0
	var sp_hp0 := p_sp_plant.current_health
	var z_pspin := (load("res://scenes/zombies/pansidong_spinner.tscn") as PackedScene).instantiate() as ZombieBase
	z_pspin.setup(DataRegistry.get_zombie("pansidong_spinner")); z_pspin.row = 2; z_pspin.custom_speed_mult = 0.0
	z_pspin.position = p_sp_plant.position + Vector2(240.0, 0.0); g.add_child(z_pspin)
	z_pspin.trait_state["spinner_cd"] = 0.05
	await _wait(0.25)
	var cur_node: Node2D = null
	for cv in get_tree().get_nodes_in_group("pansidong_silk_curtains"):
		cur_node = cv as Node2D
	var pea_test := ProjectileBase.new(); pea_test.row = 2; pea_test.position = cur_node.position if cur_node != null else Vector2.ZERO
	g.add_child(pea_test)
	var blocked_norm := cur_node != null and ZombiePansidongFx.try_intercept_projectile(pea_test)
	pea_test.queue_free()
	var fire_test := ProjectileBase.new(); fire_test.row = 2; fire_test.damage_type_override = "burn"; fire_test.position = cur_node.position if cur_node != null else Vector2.ZERO
	g.add_child(fire_test)
	var burned_through := cur_node != null and not ZombiePansidongFx.try_intercept_projectile(fire_test)
	fire_test.queue_free()
	_ok(p_sp_plant.current_health < sp_hp0 and p_sp_plant.attack_timer >= 1.0 and blocked_norm and burned_through, \
		"盘丝纺锤远程吐丝并立捕弹丝帘（挡普通豌豆、火豌豆烧穿）")
	z_pspin.queue_free()

	g.try_place_selected_at(Vector2i(2, 0), _deck_index("tall_nut"))
	var z_prap := (load("res://scenes/zombies/pansidong_rappler.tscn") as PackedScene).instantiate() as ZombieBase
	z_prap.setup(DataRegistry.get_zombie("pansidong_rappler")); z_prap.row = 0; z_prap.custom_speed_mult = 1.0
	g.add_child(z_prap)
	var r_anims_ok := z_prap.anim_sprite != null and z_prap.anim_sprite.sprite_frames != null \
		and z_prap.anim_sprite.sprite_frames.has_animation("walk") and z_prap.anim_sprite.sprite_frames.has_animation("eat") \
		and z_prap.anim_sprite.sprite_frames.has_animation("walk_alt") and z_prap.anim_sprite.sprite_frames.has_animation("fall") \
		and z_prap.anim_sprite.get_node_or_null("SilkRope") != null
	ZombiePansidongRappler.process_state(z_prap, 0.05)
	var r_tele_ok := ZombiePansidongRappler.is_airborne(z_prap) and ZombiePansidongRappler.is_high_telegraph(z_prap) and z_prap.trait_state.get("rappler_reticle", null) != null
	ZombieMechanicTraits.on_blover_gust(z_prap)
	var r_blover_ok := not z_prap.is_active
	var z_prap_fire := (load("res://scenes/zombies/pansidong_rappler.tscn") as PackedScene).instantiate() as ZombieBase
	z_prap_fire.setup(DataRegistry.get_zombie("pansidong_rappler")); z_prap_fire.row = 0; z_prap_fire.custom_speed_mult = 1.0
	g.add_child(z_prap_fire)
	ZombiePansidongRappler.process_state(z_prap_fire, 0.05)
	z_prap_fire.take_damage(20.0, "burn")
	var r_fire_ok := not ZombiePansidongRappler.is_airborne(z_prap_fire) and bool(z_prap_fire.trait_state.get("vaulted", false)) and ZombieTraits.get_walk_anim(z_prap_fire) == "walk_alt"
	var z_prap_umb := (load("res://scenes/zombies/pansidong_rappler.tscn") as PackedScene).instantiate() as ZombieBase
	z_prap_umb.setup(DataRegistry.get_zombie("pansidong_rappler")); z_prap_umb.row = 3; z_prap_umb.custom_speed_mult = 1.0
	g.add_child(z_prap_umb)
	var umb_node := (load("res://scenes/plants/umbrella_leaf.tscn") as PackedScene).instantiate() as PlantBase
	umb_node.setup(DataRegistry.get_plant("umbrella_leaf"), 1, TerrainRule.TerrainType.GRASS, 0)
	umb_node.position = grid.grid_to_world(4, 4); g.add_child(umb_node); grid.place_plant(umb_node, 4, 4)
	ZombiePansidongRappler.process_state(z_prap_umb, 0.05)
	z_prap_umb.trait_state["rappler_target_gp"] = Vector2i(4, 4)
	z_prap_umb.trait_state["rappler_phase"] = "descend"
	z_prap_umb.trait_state["rappler_t"] = 0.20
	ZombiePansidongRappler.process_state(z_prap_umb, 0.05)
	var r_umb_ok := not z_prap_umb.is_active
	_ok(r_anims_ok and r_tele_ok and r_blover_ok and r_fire_ok and r_umb_ok, \
		"盘丝空降盗贼 4 套动作齐全，支持标点空降、三叶草吹飞、保护伞弹飞与火焰断丝坠地", \
		"anim=%s tele=%s blv=%s fire=%s umb=%s" % [r_anims_ok, r_tele_ok, r_blover_ok, r_fire_ok, r_umb_ok])
	z_prap_fire.queue_free()

	await get_tree().process_frame
	var z_ally := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_ally.setup(DataRegistry.get_zombie("basic")); z_ally.row = 4; z_ally.custom_speed_mult = 0.0
	z_ally.position = grid.grid_to_world(4, 5); g.add_child(z_ally)
	z_ally.current_health = z_ally.zombie_data.max_health * 0.4
	var ally_hp0 := z_ally.current_health
	var z_psha := (load("res://scenes/zombies/pansidong_shaman.tscn") as PackedScene).instantiate() as ZombieBase
	z_psha.setup(DataRegistry.get_zombie("pansidong_shaman")); z_psha.row = 4; z_psha.custom_speed_mult = 0.0
	z_psha.position = z_ally.position + Vector2(120.0, 0.0); g.add_child(z_psha)
	z_psha.trait_state["shaman_cd"] = 0.05
	await _wait(0.25)
	var heal_ok := z_ally.current_health > ally_hp0 + 30.0 and float(z_ally.trait_state.get("lantern_buff_t", 0.0)) > 1.0 and is_equal_approx(ZombiePansidongTraits.get_damage_mult(z_ally), 0.75)
	var lantern_r2_ok := is_equal_approx(ZombieTraits.adjust_slow_amount(z_ally, 0.5), 0.325)
	z_ally.queue_free(); await get_tree().process_frame
	z_psha.trait_state["shaman_cd"] = 0.05
	await _wait(0.25)
	var wisp_found: Node2D = null
	for wv in get_tree().get_nodes_in_group(ZombieShamanLantern.GROUP_NAME):
		var wn := wv as Node2D
		if wn != null and is_instance_valid(wn):
			wisp_found = wn; break
	var no_spider_summoned := true
	for zv in get_tree().get_nodes_in_group("zombies"):
		var oz := zv as ZombieBase
		if oz != null and is_instance_valid(oz) and oz.zombie_data != null and oz.zombie_data.zombie_id == "pansidong_spiderling":
			no_spider_summoned = false; break
	var wind_cleared := false
	if wisp_found != null:
		wisp_found.call("take_wisp_damage", 999.0, true)
		wind_cleared = not bool(wisp_found.get("is_active"))
	_ok(heal_ok and lantern_r2_ok and int(z_psha.trait_state.get("shaman_wisps", 0)) >= 1 and wisp_found != null and no_spider_summoned and wind_cleared, \
		"盘丝灯巫可治疗并赋幽灯护体(25%减伤+临时R2寒抗)，无伤员时放飞引魂幽灯(不再召小鬼)且可被火焰秒净")
	# Also verify death extinguishes its active lantern wisp
	var death_wisp := ZombieShamanLantern.spawn_wisp(z_psha)
	ZombiePansidongTraits.on_death(z_psha, grid)
	_ok(death_wisp != null and not bool(death_wisp.get("is_active")), "击杀盘丝灯巫立即熄灭其放出的引魂幽灯")
	z_psha.queue_free()
	var z_sp_swap := (load("res://scenes/zombies/pansidong_spiderling.tscn") as PackedScene).instantiate() as ZombieBase
	z_sp_swap.setup(DataRegistry.get_zombie("pansidong_spiderling")); z_sp_swap.row = 0; z_sp_swap.custom_speed_mult = 0.0
	z_sp_swap.position = grid.grid_to_world(0, 2) + Vector2(36.0, 0.0); g.add_child(z_sp_swap)
	z_sp_swap.is_eating = true; z_sp_swap.current_target = grid.get_plant_at(0, 2)
	ZombiePansidongTraits.process_state(z_sp_swap, 1.3)
	_ok(bool(z_sp_swap.trait_state.get("lane_swapped", false)) and z_sp_swap.row != 0, "盘丝蛛腿小鬼啃坚果 1.2s 后自动换道")
	z_sp_swap.queue_free()

	_ok(MapEncounterBuilder._get_zombie_trait_label("pansidong_cocoon", false) != "常规" \
		and MapEncounterBuilder._get_zombie_trait_label("pansidong_guard", false) != "常规" \
		and ("大喷菇" in DeckAdvisor.format_zombie_hover_detail({"id": "pansidong_guard", "name": "盘丝蛛甲盾卫"}, 1)), \
		"盘丝洞僵尸遭遇词条与克制提示均已注册")

	await _free_game(g)
	RunData.reset_run()



func _suite_bugfix_9items() -> void:
	print("\n---------- 9 项 Bug 修复与节奏专项回归 ----------")
	# #4 & #8a: 分波逻辑（第 1 波无重怪/无旗帜，大波次严格 1 只旗帜，终波含重怪，进度条重置）
	var wd := NodeWaveDirector.new()
	var test_entries: Array = []
	for _i in range(10): test_entries.append({"id": "basic", "golden": false})
	for _i in range(4): test_entries.append({"id": "cone", "golden": false})
	test_entries.append({"id": "bucket", "golden": false})
	test_entries.append({"id": "polevault", "golden": false})
	test_entries.append({"id": "football", "golden": false})
	test_entries.append({"id": "gargantuar", "golden": false})
	test_entries.append({"id": "flag", "golden": false, "wave_lead": true})
	var split5 := NodeWaveDirector.split_entries(test_entries, 5)
	var majors5 := NodeWaveDirector.get_major_wave_indices(5)
	var w0_has_heavy_or_flag := false
	for e in (split5[0] as Array):
		var eid := str((e as Dictionary).get("id", ""))
		if eid in ["football", "gargantuar", "bucket", "polevault", "flag"]:
			w0_has_heavy_or_flag = true
	var flag_counts_ok := true
	for bi in range(5):
		var f_cnt := 0
		for e in (split5[bi] as Array):
			if str((e as Dictionary).get("id", "")) == "flag": f_cnt += 1
		if f_cnt != (1 if (bi in majors5) else 0):
			flag_counts_ok = false
	var final_has_heavy := false
	for e in (split5[4] as Array):
		if str((e as Dictionary).get("id", "")) in ["football", "gargantuar"]: final_has_heavy = true
	_ok(majors5 == [2, 4] and not w0_has_heavy_or_flag and flag_counts_ok and final_has_heavy,
		"分波重排：第1波无重怪/旗帜，大波次严格1旗帜，终波聚集重甲")
	wd.total_waves = 5; wd.major_waves = majors5; wd.batches = split5; wd.sub_index = 2
	var r5 := wd.get_level_flag_ratios()
	_ok(r5.size() == 2 and r5[0] < r5[1] and wd.get_level_progress(null) >= 0.39, "整关进度条与大波次旗帜坐标对齐")
	wd.free()
	var wm := PvzWaveMeter.new(); add_child(wm); await get_tree().process_frame
	wm.mark_wave_cleared(1, 3); wm.set_wave_info(2, 3)
	_ok(not wm._forced_clear, "PvzWaveMeter 切波 set_wave_info 自动解除 _forced_clear 满条锁")
	wm.queue_free()

	# #8b: 每关固定天气，按幕数/难度递进
	var w_rng := RandomNumberGenerator.new(); w_rng.seed = 42
	var wp_a1 := WeatherCatalog.build_node_weather_plan(1, 1, 0, "standard", "day", w_rng, "normal")
	var wp_a2_boss := WeatherCatalog.build_node_weather_plan(2, 7, 4, "frost_basin", "night", w_rng, "nightmare")
	_ok((wp_a1.get("timeline", []) as Array).size() == 1 and str(wp_a1.get("primary", "")) == "clear" \
		and (wp_a2_boss.get("timeline", []) as Array).size() == 1 and str(wp_a2_boss.get("primary", "")) in ["blizzard", "hail"],
		"天气规划改为每关单段固定天气且随幕数/难度递进")

	# #2, #3, #5, #6: 战斗实例核验（香蒲尾尖发射、雨天屏蔽缺水、梯子限定防御植物+高层挂接、矿工出土立即朝右）
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.deck.clear()
	for pid in ["wallnut", "tall_nut", "peashooter", "cattail", "sunflower"]:
		RunData.add_plant_card(pid, 1, true)
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "9项回归战斗场景创建失败"); return
	g2.current_sun = 2000
	var grid2 := g2.get("grid_manager") as GridManager
	var env2 := g2.get("environment_controller") as EnvironmentController
	env2.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g2)
	g2.try_place_selected_at(Vector2i(1, 1), _deck_index("peashooter"))
	var pea2 := grid2.get_plant_at(1, 1) as PlantBase
	pea2.current_health = pea2.max_effective_health * 0.35
	PlantNeedBubble.sync_bubble(pea2)
	_ok(PlantNeedBubble.get_need_kind(pea2) != "water" and str(pea2.get_meta("_zen_need_kind", "")) != "water",
		"雨天环境下受伤植物不弹出缺水气泡")

	g2.try_place_selected_at(Vector2i(2, 1), _deck_index("cattail"))
	var cat2 := grid2.get_plant_at(1, 2) as Cattail
	var z_t := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_t.setup(DataRegistry.get_zombie("basic")); z_t.row = 1; z_t.custom_speed_mult = 0.0
	z_t.position = grid2.grid_to_world(1, 7); g2.add_child(z_t); await get_tree().process_frame
	cat2._fire_spike(z_t, false)
	var fired_spike: Node2D = null
	for ch in g2.get_children():
		if ch is ProjectileBase: fired_spike = ch as Node2D
	_ok(fired_spike != null and fired_spike.position.x < cat2.position.x and fired_spike.position.y < cat2.position.y,
		"香蒲尖刺从植株左上方尾巴尖端发出")
	z_t.queue_free()
	for ch in g2.get_children():
		if ch is ProjectileBase: ch.queue_free()
	await get_tree().process_frame

	# 香蒲 PvZ1 专项对齐：单发、气球绝对优先、最左优先、破雾、排除地下/屏外、身后矿工反打、1刺破高倍气球、转火
	var prev_hero_id: String = RunData.selected_hero_id
	RunData.selected_hero_id = "sun_tycoon"
	var pea2_prev_proc := pea2.is_processing()
	pea2.set_process(false)
	cat2.star_level = 1
	cat2._volley_count = 0
	var z_s1 := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_s1.setup(DataRegistry.get_zombie("basic")); z_s1.row = 3; z_s1.custom_speed_mult = 0.0; z_s1.custom_hp_mult = 20.0
	z_s1.position = grid2.grid_to_world(3, 7); g2.add_child(z_s1)
	cat2.attack_timer = 0.01
	var sp_t1: Array[int] = [0]
	var sp_seen := {}
	var t1_t := 0.0
	while t1_t < 0.45:
		await get_tree().process_frame
		t1_t += get_process_delta_time()
		for ch in g2.get_children():
			if ch is CattailSpike and not sp_seen.has(ch.get_instance_id()):
				sp_seen[ch.get_instance_id()] = true
				sp_t1[0] += 1
	for ch in g2.get_children():
		if ch is CattailSpike: ch.queue_free()
	cat2.star_level = 3
	cat2._volley_count = 2
	cat2._attack_pending = false
	cat2.attack_timer = 0.01
	var sp_t3: Array[int] = [0]
	var sp_t3_bonus := false
	sp_seen.clear()
	var t3_t := 0.0
	while t3_t < 0.45:
		await get_tree().process_frame
		t3_t += get_process_delta_time()
		for ch in g2.get_children():
			if ch is CattailSpike and not sp_seen.has(ch.get_instance_id()):
				sp_seen[ch.get_instance_id()] = true
				sp_t3[0] += 1
				if (ch as ProjectileBase).armor_damage_mult >= 1.35:
					sp_t3_bonus = true
	_ok(sp_t1[0] == 1 and sp_t3[0] == 1 and sp_t3_bonus,
		"香蒲 T1 与 T3 强化发均严格单发且 T3 第3发带破甲强化",
		"t1=%d t3=%d bonus=%s" % [sp_t1[0], sp_t3[0], str(sp_t3_bonus)])
	RunData.selected_hero_id = prev_hero_id
	cat2.star_level = 1
	for ch in g2.get_children():
		if ch is CattailSpike: ch.queue_free()
	z_s1.queue_free(); await get_tree().process_frame

	var z_buc_near := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	z_buc_near.setup(DataRegistry.get_zombie("bucket")); z_buc_near.row = 2; z_buc_near.custom_speed_mult = 0.0
	z_buc_near.position = Vector2(260.0, grid2.grid_to_world(2, 1).y); g2.add_child(z_buc_near)
	var z_bal_far := (load("res://scenes/zombies/balloon.tscn") as PackedScene).instantiate() as ZombieBase
	z_bal_far.setup(DataRegistry.get_zombie("balloon")); z_bal_far.row = 4; z_bal_far.custom_speed_mult = 0.0; z_bal_far.custom_hp_mult = 2.5
	z_bal_far.position = Vector2(1000.0, grid2.grid_to_world(4, 8).y); g2.add_child(z_bal_far)
	ZombieSpatialCache.invalidate(); await get_tree().process_frame
	_ok(cat2._pick_target(null) == z_bal_far, "香蒲索敌绝对优先远端飞行气球僵尸而非近端铁桶")
	var cat2_prev_proc := cat2.is_processing()
	cat2.set_process(false)
	cat2._fire_spike(z_bal_far, false)
	await _wait_until(func() -> bool: return not is_instance_valid(z_bal_far) or not ZombieExtendedTraits.is_flying(z_bal_far), 2.0, 0.04)
	_ok(not is_instance_valid(z_bal_far) or not ZombieExtendedTraits.is_flying(z_bal_far), "香蒲单刺1发必破高倍率飞行气球僵尸")
	if is_instance_valid(z_bal_far): z_bal_far.queue_free()
	z_buc_near.queue_free()
	for ch in g2.get_children():
		if ch is CattailSpike: ch.queue_free()
	ZombieSpatialCache.invalidate(); await get_tree().process_frame

	var z_left_plain := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_left_plain.setup(DataRegistry.get_zombie("basic")); z_left_plain.row = 3; z_left_plain.custom_speed_mult = 0.0
	z_left_plain.position = Vector2(500.0, grid2.grid_to_world(3, 3).y); g2.add_child(z_left_plain)
	var z_right_arm := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
	z_right_arm.setup(DataRegistry.get_zombie("bucket")); z_right_arm.row = 3; z_right_arm.custom_speed_mult = 0.0
	z_right_arm.position = Vector2(540.0, grid2.grid_to_world(3, 4).y); g2.add_child(z_right_arm)
	ZombieSpatialCache.invalidate(); await get_tree().process_frame
	_ok(cat2._pick_target(null) == z_left_plain, "香蒲地面索敌按最左优先且无护甲偏置")
	z_left_plain.queue_free(); z_right_arm.queue_free()
	ZombieSpatialCache.invalidate(); await get_tree().process_frame

	env2.apply_hazard(EnvironmentService.get_hazard_template("fog"), g2)
	var z_fog := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_fog.setup(DataRegistry.get_zombie("basic")); z_fog.row = 3; z_fog.custom_speed_mult = 0.0
	z_fog.position = Vector2(1020.0, grid2.grid_to_world(3, 8).y); g2.add_child(z_fog)
	var z_off := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_off.setup(DataRegistry.get_zombie("basic")); z_off.row = 2; z_off.custom_speed_mult = 0.0
	z_off.position = Vector2(1240.0, grid2.grid_to_world(2, 8).y); g2.add_child(z_off)
	var z_dig := (load("res://scenes/zombies/digger.tscn") as PackedScene).instantiate() as ZombieBase
	z_dig.setup(DataRegistry.get_zombie("digger")); z_dig.row = 1; z_dig.custom_speed_mult = 0.0
	z_dig.position = Vector2(cat2.position.x - 140.0, grid2.grid_to_world(1, 0).y); g2.add_child(z_dig)
	z_dig.trait_state["digger_phase"] = "tunnel"
	ZombieSpatialCache.invalidate(); await get_tree().process_frame
	var pick_fog := cat2._pick_target(null)
	z_dig.trait_state["digger_phase"] = "surface_right"
	var pick_dig_back := cat2._pick_target(null)
	_ok(pick_fog == z_fog and pick_dig_back == z_dig,
		"香蒲无视浓雾全图索敌、排除地下矿工与右屏外僵尸且可回头反打身后出土矿工",
		"fog=%s dig_back=%s" % [str(pick_fog == z_fog), str(pick_dig_back == z_dig)])
	z_fog.queue_free(); z_off.queue_free(); z_dig.queue_free()
	ZombieSpatialCache.invalidate(); await get_tree().process_frame

	var z_blocker := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_blocker.setup(DataRegistry.get_zombie("basic")); z_blocker.row = 1; z_blocker.custom_speed_mult = 0.0
	z_blocker.position = cat2.position + Vector2(60.0, 0.0); g2.add_child(z_blocker)
	var z_tgt_a := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_tgt_a.setup(DataRegistry.get_zombie("basic")); z_tgt_a.row = 4; z_tgt_a.custom_speed_mult = 0.0
	z_tgt_a.position = Vector2(600.0, grid2.grid_to_world(4, 4).y); g2.add_child(z_tgt_a)
	var z_tgt_b := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
	z_tgt_b.setup(DataRegistry.get_zombie("basic")); z_tgt_b.row = 2; z_tgt_b.custom_speed_mult = 0.0
	z_tgt_b.position = Vector2(720.0, grid2.grid_to_world(2, 5).y); g2.add_child(z_tgt_b)
	ZombieSpatialCache.invalidate(); await get_tree().process_frame
	var zb_hp0 := z_blocker.current_health
	cat2._fire_spike(z_tgt_a, false)
	var hom_spike: CattailSpike = null
	for ch in g2.get_children():
		if ch is CattailSpike: hom_spike = ch as CattailSpike
	var not_blocked := hom_spike != null and not hom_spike._can_hit_focus_zombie(z_blocker) and is_equal_approx(z_blocker.current_health, zb_hp0)
	z_tgt_a.is_active = false; z_tgt_a.remove_from_group("zombies")
	ZombieSpatialCache.invalidate()
	await get_tree().process_frame
	await get_tree().process_frame
	var retarget_blocker := hom_spike != null and is_instance_valid(hom_spike) and hom_spike.focus_target_node == z_blocker
	z_blocker.is_active = false; z_blocker.remove_from_group("zombies")
	ZombieSpatialCache.invalidate()
	await get_tree().process_frame
	await get_tree().process_frame
	var retarget_b := hom_spike != null and is_instance_valid(hom_spike) and hom_spike.focus_target_node == z_tgt_b
	_ok(not_blocked and retarget_blocker and retarget_b, "香蒲追踪刺不被无关僵尸挡枪且目标失效后按最左优先平滑转火",
		"nb=%s rtbl=%s rtb=%s" % [str(not_blocked), str(retarget_blocker), str(retarget_b)])
	if hom_spike != null and is_instance_valid(hom_spike): hom_spike.queue_free()
	z_blocker.queue_free(); z_tgt_a.queue_free(); z_tgt_b.queue_free()
	ZombieSpatialCache.invalidate()
	env2.apply_hazard(EnvironmentService.get_hazard_template("rainstorm"), g2)
	cat2.set_process(cat2_prev_proc)
	pea2.set_process(pea2_prev_proc)
	await get_tree().process_frame

	# #5 梯子限定防御类植物 + 图层挂植物节点之上 + 植物销毁清除梯子标记
	var z_l1 := (load("res://scenes/zombies/ladder.tscn") as PackedScene).instantiate() as ZombieBase
	z_l1.setup(DataRegistry.get_zombie("ladder")); z_l1.row = 1; z_l1.custom_speed_mult = 0.0
	z_l1.position = pea2.position + Vector2(36.0, 0.0); g2.add_child(z_l1); await get_tree().process_frame
	ZombieTraits.on_before_bite(z_l1, pea2)
	_ok(not bool(grid2.get_cell(1, 1).get_meta("has_ladder", false)) and z_l1.current_armor_health > 0.0,
		"扶梯僵尸不对非防御植物（豌豆射手）搭设梯子")
	g2.try_place_selected_at(Vector2i(4, 2), _deck_index("wallnut"))
	var nut2 := grid2.get_plant_at(2, 4) as PlantBase
	z_l1.row = 2; z_l1.position = nut2.position + Vector2(36.0, 0.0)
	ZombieTraits.on_before_bite(z_l1, nut2); await _wait(0.20)
	var lad_ov := nut2.get_node_or_null("LadderOverlay") as Sprite2D
	_ok(lad_ov != null and lad_ov.z_index >= 2 and bool(grid2.get_cell(2, 4).get_meta("has_ladder", false)),
		"梯子挂在坚果节点上且层级高于植物，同时格子记录有效")
	nut2.die(); await get_tree().process_frame
	_ok(not bool(grid2.get_cell(2, 4).get_meta("has_ladder", false)), "防御植物摧毁后自动清除该格梯子标记")
	z_l1.queue_free()

	# #6 矿工自然出土瞬间立即朝右翻转并镜像偏移
	var z_d0 := (load("res://scenes/zombies/digger.tscn") as PackedScene).instantiate() as ZombieBase
	z_d0.setup(DataRegistry.get_zombie("digger")); z_d0.row = 3; z_d0.custom_speed_mult = 0.0
	z_d0.position = grid2.grid_to_world(3, 0); g2.add_child(z_d0); await get_tree().process_frame
	ZombieDiggerTraits.begin_emerge(z_d0, false)
	_ok(z_d0.anim_sprite.flip_h and z_d0.anim_sprite.position.x > 0.0, "矿工僵尸自然出土即朝右翻转并镜像水平偏移")
	z_d0.queue_free()

	# #1 & #7 验证
	var f_sf := ZombieVisualAssets.get_zombie_frames("flag")
	_ok(f_sf.has_animation("walk") and f_sf.has_animation("eat_armless"), "旗帜僵尸重烘焙精灵图序列完整")
	await _free_game(g2)
	RunData.reset_run()



# =============================================================================
# 杀戮尖塔式商店节点与战后路线图流程校验
# =============================================================================

func _suite_sts_shop_flow() -> void:
	print("\n---------- 杀戮尖塔式商店分布与战后流程 ----------")
	# 1. 30 组种子 x 3 幕：L1/L2 0商店、L3-L5 恰有 2 座互不相邻的商店、精英/休整/BOSS 守恒
	var inv_ok := true
	var inv_msg := ""
	var bal_ok := true
	var bal_msg := ""
	var map_seeds: int = 10 if _fast_mode else 30
	for seed_i in range(map_seeds):
		for act_i in [1, 2, 3]:
			var m := MapGenerator.generate_run_map("day_frontyard", 900 + seed_i * 10 + act_i, "normal", act_i)
			for early_l in [1, 2]:
				for mn_v in m[early_l]:
					var mn := mn_v as MapNode
					if mn != null and mn.node_type == MapNode.NodeType.SHOP:
						inv_ok = false; inv_msg = "early shop at seed=%d act=%d layer=%d" % [seed_i, act_i, early_l]
			var shops: Array[MapNode] = []
			var elites := 0
			for mid_l in range(3, MapGenerator.TOTAL_STEPS - 1):
				for mn_v in m[mid_l]:
					var mn := mn_v as MapNode
					if mn == null: continue
					if mn.node_type == MapNode.NodeType.SHOP: shops.append(mn)
					elif mn.node_type == MapNode.NodeType.ELITE: elites += 1
			if shops.size() != 2 or elites < 2:
				inv_ok = false; inv_msg = "seed=%d act=%d shops=%d elites=%d" % [seed_i, act_i, shops.size(), elites]
			elif (shops[1] in shops[0].connected_nodes) or (shops[0] in shops[1].connected_nodes):
				inv_ok = false; inv_msg = "connected shops at seed=%d act=%d" % [seed_i, act_i]
			for tn_v in m[MapGenerator.MID_TREASURE_LAYER]:
				if (tn_v as MapNode).node_type != MapNode.NodeType.TREASURE:
					inv_ok = false; inv_msg = "L%d not TREASURE" % MapGenerator.MID_TREASURE_LAYER
			for rn_v in m[MapGenerator.TOTAL_STEPS - 1]:
				if (rn_v as MapNode).node_type != MapNode.NodeType.REST:
					inv_ok = false; inv_msg = "L%d not REST" % (MapGenerator.TOTAL_STEPS - 1)
			if (m[MapGenerator.TOTAL_STEPS][0] as MapNode).node_type != MapNode.NodeType.BOSS:
				inv_ok = false; inv_msg = "L%d not BOSS" % MapGenerator.TOTAL_STEPS
			var pst := MapPathBalanceHelper.compute_path_stats(m, MapGenerator.TOTAL_STEPS - 2, MapGenerator.MID_TREASURE_LAYER)
			if bal_ok and (int(pst["min_combat"]) < 3 or int(pst["max_combat"]) > 6 or int(pst["min_event"]) < 1 or int(pst["max_event"]) > 4 or int(pst["max_battle_streak"]) > 2 or int(pst["max_combat_streak"]) > 3 or int(pst["max_event_streak"]) > 2):
				bal_ok = false
				bal_msg = "seed=%d act=%d st=%s" % [seed_i, act_i, str(pst)]
			if not inv_ok: break
		if not inv_ok: break
	_ok(inv_ok, "%d张地图满足 L1-2无商店、L6必宝箱、L3-10恰2座不相邻商店、>=2精英/休整/BOSS守恒" % (map_seeds * 3), inv_msg)
	_ok(bal_ok, "%d张地图全路径均衡: 战斗3-6场、事件1-4个、连普通战<=2、连战<=3、连事件<=2" % (map_seeds * 3), bal_msg)

	# 2. 地图模式普通战胜利 -> 返回 level_select.tscn -> 3选1免费植物卡 + 大脑芯片弹窗
	RunData.start_brotato_run("gardener", "day_frontyard")
	var layers := RunData.ensure_map_initialized()
	var l1_node: MapNode = layers[1][0] as MapNode
	RunData.select_pending_node(l1_node)
	var gm_node: Node = await _spawn_game()
	var gm := gm_node as GameManager
	if gm != null:
		await _clear_zombies()
		gm.lives = 5
		if gm.wave_director != null:
			gm.wave_director.sub_index = gm.wave_director.batches.size()
		EventBus.all_zombies_defeated.emit()
		await _wait_until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("level_select.tscn"), 3.0, 0.05)
	var cur: Node = get_tree().current_scene
	var ls := cur as LevelSelectUI
	_ok(ls != null and cur.scene_file_path.ends_with("level_select.tscn"), "地图模式战斗胜利直接返回路线图 level_select.tscn", cur.scene_file_path if cur != null else "null")
	if ls != null:
		var pbc := ls.get("_post_battle") as MapPostBattleController
		var settle_ov: BattleSettlementOverlay = pbc.settlement_overlay if pbc != null else null
		_ok(settle_ov != null and settle_ov.visible, "路线图自动弹出战后结算弹窗")
		var loot_btns: Array = settle_ov.get("_loot_buttons") as Array if settle_ov != null else []
		_ok(loot_btns.size() == 3, "战后结算提供 3 选 1 免费植物战利品", "实际 %d" % loot_btns.size())
		if settle_ov != null:
			var b_row := settle_ov.get("_bottom_row") as HBoxContainer
			var rr_btn := b_row.get_parent().get_node_or_null("PlantLootRerollBtn") as Button if b_row != null and b_row.get_parent() != null else null
			var c0 := SettlementLootHelper.get_plant_reroll_cost(0)
			var c1 := SettlementLootHelper.get_plant_reroll_cost(1)
			var c2 := SettlementLootHelper.get_plant_reroll_cost(2)
			RunData.gold = 0
			SettlementLootHelper.populate_plant_loot(settle_ov, b_row, settle_ov.get("_bottom_title_lbl") as Label, settle_ov.get("_continue_btn") as Button, false)
			var broke_ok := rr_btn != null and rr_btn.visible and rr_btn.disabled and not SettlementLootHelper.try_reroll_plant_loot(settle_ov, b_row, false) and RunData.gold == 0
			RunData.gold = c0 + c1 + c2 + 10
			SettlementLootHelper.populate_plant_loot(settle_ov, b_row, settle_ov.get("_bottom_title_lbl") as Label, settle_ov.get("_continue_btn") as Button, false)
			await get_tree().process_frame
			var rr_btn2 := b_row.get_parent().get_node_or_null("PlantLootRerollBtn") as Button
			var s0: Array = (settle_ov.get_meta("plant_loot_shown_ids", []) as Array).duplicate()
			var r1 := SettlementLootHelper.try_reroll_plant_loot(settle_ov, b_row, false)
			var g1 := RunData.gold
			var s1: Array = (settle_ov.get_meta("plant_loot_shown_ids", []) as Array).duplicate()
			var g_badge := b_row.get_parent().get_node_or_null("PlantLootGoldBadge") as Panel
			var bal_ok_rr := g_badge == null or not g_badge.visible
			var r2 := SettlementLootHelper.try_reroll_plant_loot(settle_ov, b_row, false)
			var r3 := SettlementLootHelper.try_reroll_plant_loot(settle_ov, b_row, false)
			var g3 := RunData.gold
			var r4 := SettlementLootHelper.try_reroll_plant_loot(settle_ov, b_row, false)
			await get_tree().process_frame
			var diff_shown := false
			for sid_v in s1:
				if not (sid_v in s0):
					diff_shown = true
			loot_btns = settle_ov.get("_loot_buttons") as Array
			_ok(broke_ok and c0 == 15 and c1 == 25 and c2 == 35 and r1 and r2 and r3 and not r4 and g1 == c1 + c2 + 10 and g3 == 10 and RunData.gold == 10 and bal_ok_rr and diff_shown and loot_btns.size() == 3 and rr_btn2 != null and rr_btn2.disabled and ("用尽" in rr_btn2.text),
				"战后植物 3 选 1 支持金币刷新(15/25/35G，最多3次、排重、缺金/用尽禁用且隐藏重复余额胶囊)",
				"costs=%d/%d/%d broke=%s r=%s/%s/%s/%s g=%d/%d diff=%s" % [c0, c1, c2, str(broke_ok), str(r1), str(r2), str(r3), str(r4), g1, RunData.gold, str(diff_shown)])
			# 重置为剩 2 次以验证选卡后刷新按钮锁定
			RunData.gold = 100
			SettlementLootHelper.populate_plant_loot(settle_ov, b_row, settle_ov.get("_bottom_title_lbl") as Label, settle_ov.get("_continue_btn") as Button, false)
			await get_tree().process_frame
			loot_btns = settle_ov.get("_loot_buttons") as Array
		if loot_btns.size() >= 2:
			var exp_sum_before := 0
			for s in RunData.deck:
				exp_sum_before += int(s.get("star", 1)) * 100 + int(s.get("exp", 0))
			(loot_btns[0] as Button).pressed.emit()
			await get_tree().process_frame
			var exp_sum_after := 0
			for s in RunData.deck:
				exp_sum_after += int(s.get("star", 1)) * 100 + int(s.get("exp", 0))
			var rr_after_pick := (settle_ov.get("_bottom_row") as HBoxContainer).get_parent().get_node_or_null("PlantLootRerollBtn") as Button
			_ok(exp_sum_after > exp_sum_before and (loot_btns[1] as Button).disabled and rr_after_pick != null and rr_after_pick.disabled, "点击植物战利品后入库/升阶并锁定其余选项与刷新按钮")
		RunData.pending_level_ups = 1
		var cont_btn := settle_ov.get("_continue_btn") as Button if settle_ov != null else null
		if cont_btn != null:
			cont_btn.pressed.emit()
			await get_tree().process_frame
		_ok(pbc != null and pbc.level_up_overlay.visible, "关闭结算后弹出大脑芯片三选一")
		var lv_cards := pbc.get("_lv_cards") as HBoxContainer if pbc != null else null
		if lv_cards != null and lv_cards.get_child_count() > 0:
			(lv_cards.get_child(0) as Button).pressed.emit()
			await get_tree().process_frame
		_ok(RunData.pending_level_ups == 0 and pbc != null and not pbc.level_up_overlay.visible, "选完大脑芯片后关闭升级弹窗")
		ls.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	if gm != null and is_instance_valid(gm):
		await _free_game(gm)

	# 3. 地图模式 Act 1 Boss 胜利在路线图触发圣物 3 选 1 并晋升 Act 2
	RunData.start_brotato_run("gardener", "day_frontyard")
	var l_boss := RunData.ensure_map_initialized()
	RunData.select_pending_node(l_boss[MapGenerator.TOTAL_STEPS][0] as MapNode)
	var is_final := TowerActConfig.finalize_battle_settlement(RunData, 4, 100)
	_ok(not is_final and RunData.act_boss_pending_advance, "Act 1 Boss 结算进入圣物晋升态")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")
	await _wait(0.35)
	var ls_b := get_tree().current_scene as LevelSelectUI
	var pbc_b := ls_b.get("_post_battle") as MapPostBattleController if ls_b != null else null
	var ov_b: BattleSettlementOverlay = pbc_b.settlement_overlay if pbc_b != null else null
	_ok(ov_b != null and ov_b.visible and ov_b.is_act_boss_mode, "路线图针对 Act 1 Boss 弹出圣物 3 选 1")
	if ov_b != null:
		var rr_boss := (ov_b.get("_bottom_row") as HBoxContainer).get_parent().get_node_or_null("PlantLootRerollBtn") as Button
		var gb_boss := (ov_b.get("_bottom_row") as HBoxContainer).get_parent().get_node_or_null("PlantLootGoldBadge") as CanvasItem
		_ok((rr_boss == null or not rr_boss.visible) and (gb_boss == null or not gb_boss.visible), "圣物模式隐藏战后植物刷新按钮与金币胶囊")
		var rbtns := ov_b.get("_relic_buttons") as Array
		if rbtns.size() > 0:
			(rbtns[0] as Button).pressed.emit()
			await get_tree().process_frame
		var cbtn := ov_b.get("_continue_btn") as Button
		if cbtn != null:
			cbtn.pressed.emit()
			await _wait(0.35)
	_ok(RunData.current_act == 2 and (1 in RunData.cleared_acts), "路线图选完圣物后成功晋升第 II 幕")
	if get_tree().current_scene != null:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame

	# 4. 商店节点 5 格货架与 1 件 65 折特价签
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	RunData.shop_discount_mult = 1.0
	RunData.shop_offer_count = 5
	RunData.free_rerolls = 1
	RunData.saved_shop_offers.clear()
	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	get_tree().root.add_child(shop)
	await get_tree().process_frame
	var sale_n := 0
	var sale_disc_ok := false
	for o in shop.current_offers:
		if bool(o.get("on_sale", false)):
			sale_n += 1
			sale_disc_ok = int(o.get("price", 0)) < int(o.get("orig_price", 0))
	_ok(shop.current_offers.size() == 5 and sale_n == 1 and sale_disc_ok, "商店节点展开 5 格货架且含 1 件 65 折特价商品", "offers=%d sale=%d" % [shop.current_offers.size(), sale_n])
	shop.queue_free()
	await get_tree().process_frame
	RunSaveService.clear_save()
	RunData.reset_run()



func _suite_sts_map_fog_and_topology() -> void:
	print("\n---------- 杀戮尖塔式拓扑铺满与节点情报迷雾 ----------")
	# 1. 30 组随机种子检验：L1 必有 3 入口覆盖顶底道、平面无交叉、高分叉与汇合
	var topo_ok := true
	var topo_msg := ""
	var map_seeds: int = 10 if _fast_mode else 30
	for seed_i in range(map_seeds):
		var rng := RandomNumberGenerator.new()
		rng.seed = 3100 + seed_i * 17
		var sk := MapTopologyHelper.build_planar_skeleton(MapGenerator.TOTAL_STEPS, MapGenerator.NUM_LANES, rng)
		var lanes: Array = sk["active_lanes"]
		var edges: Array = sk["edges"]
		var l1: Array = lanes[1]
		if l1.size() != 3 or int(l1[0]) != 0 or int(l1[l1.size() - 1]) != MapGenerator.NUM_LANES - 1:
			topo_ok = false; topo_msg = "L1=%s at seed=%d" % [str(l1), seed_i]; break
		var st := MapTopologyHelper.count_forks_merges(edges, MapGenerator.TOTAL_STEPS)
		var min_f := maxi(4, int(round(float(MapGenerator.TOTAL_STEPS) * 0.60)))
		var min_m := maxi(3, int(round(float(MapGenerator.TOTAL_STEPS) * 0.45)))
		if int(st["forks"]) < min_f or int(st["merges"]) < min_m:
			topo_ok = false; topo_msg = "forks=%d merges=%d at seed=%d" % [int(st["forks"]), int(st["merges"]), seed_i]; break
	_ok(topo_ok, "30组随机种子地图满足首层3入口顶底铺满且高分叉汇合", topo_msg)

	# 2. LevelSelectUI + MapNodeInspector：仅可查看下一步详细情报，远期节点与卡片隐藏剧透
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	var lsel := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	get_tree().root.add_child(lsel)
	await get_tree().process_frame
	await get_tree().process_frame
	var insp: MapNodeInspector = lsel.inspector_panel
	var init_hidden: bool = (lsel.pinned_node == null and not insp.visible)
	var first_avail: MapNode = null
	for n_v in lsel.map_data[1]:
		var cand := n_v as MapNode
		if cand != null and cand.is_available:
			first_avail = cand; break
	if first_avail != null:
		lsel._on_node_clicked(first_avail)
	_ok(init_hidden and first_avail != null and lsel.pinned_node == first_avail and insp.visible and insp.is_detail_unlocked(),
		"初始隐藏右侧关卡详情，点击下一步可前往节点后显示并解锁详情",
		"init_hidden=%s pin=%s vis=%s unl=%s" % [str(init_hidden), str(lsel.pinned_node == first_avail), str(insp.visible), str(insp.is_detail_unlocked())])
	var far_node: MapNode = lsel.map_data[3][0] as MapNode
	var far_reach := lsel._reachable_from_current.has(far_node)
	lsel._on_node_clicked(far_node)
	_ok(lsel.pinned_node == first_avail, "点击远期节点不会切换当前锁定的可选下一步目标")
	insp.inspect_node(far_node, false, far_reach)
	_ok(not insp.is_detail_unlocked() and not insp._zombie_grid.visible and insp._launch_btn.disabled \
		and ("前方【" in insp._title_label.text or "已偏离【" in insp._title_label.text),
		"非下一步节点详情实施情报迷雾：隐藏环境名称/僵尸阵容并禁用出发")
	var far_btn: Button = lsel.node_buttons.get(far_node, null) as Button
	var far_has_env_lbl := false
	if far_btn != null:
		for ch in far_btn.get_children():
			if ch is Label and ch.position.x <= 8.0 and ch.position.y <= 5.0:
				far_has_env_lbl = true
	_ok(far_btn != null and not far_has_env_lbl, "远期地图节点卡片隐藏左上角天气/地形标签")
	lsel.queue_free()
	await get_tree().process_frame
	RunSaveService.clear_save()
	RunData.reset_run()



func _suite_five_bugfixes_verify() -> void:
	print("\n---------- 5项关键修复回归验证 ----------")
	# 1. SeedChooser 遮罩卡槽计数面板与动态费用白底遮罩、僵尸无剧透数量
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("peashooter", 1, true)
	RunData.add_plant_card("sunflower", 1, true)
	RunData.add_plant_card("wallnut", 1, true)
	var test_node := MapNode.new()
	test_node.node_type = MapNode.NodeType.BATTLE
	test_node.zombie_preview = [{"id": "basic", "name": "普通僵尸", "count": 9, "trait_tag": "常规"}]
	var chooser := SeedChooserOverlay.open_for_node(self, test_node, Callable(), true)
	await get_tree().process_frame
	var bank_box := chooser.get("_bank_box") as HBoxContainer
	var first_bank_btn := bank_box.get_child(0) as Button if (bank_box != null and bank_box.get_child_count() > 0) else null
	var cost_pill := first_bank_btn.get_node_or_null("CostPill") as Control if first_bank_btn != null else null
	var cost_lbl := first_bank_btn.get_node_or_null("CostLabel") as Label if first_bank_btn != null else null
	var z_box := chooser.get("_zombie_box") as Control
	var has_z_mult := false
	if z_box != null:
		for ch in z_box.get_children():
			for sub in ch.get_children():
				if sub is Label and "×" in (sub as Label).text:
					has_z_mult = true
	_ok(cost_pill != null and cost_lbl != null and cost_lbl.get_theme_constant("outline_size") == 0 and not has_z_mult,
		"Bug1: 选卡顶部费用白底遮罩无描边重影且僵尸预览不剧透数量")
	var prev_last := LoadoutMemory.get_raw_last()
	var prev_loadout := RunData.battle_loadout.duplicate()
	LoadoutMemory.save_last(["sunflower", "wallnut", "nonexistent_plant_xyz"])
	var usable_last := LoadoutMemory.get_usable_last(RunData.deck, 6)
	var no_last_btn := chooser.find_child("LastLoadoutButton", true, false) == null
	RunData.battle_loadout.clear()
	var chooser2 := SeedChooserOverlay.open_for_node(self, test_node, Callable(), true)
	await get_tree().process_frame
	var last_ok := no_last_btn and usable_last == (["sunflower", "wallnut"] as Array[String]) and (chooser2.get("_selected") as Array) == (["sunflower", "wallnut"] as Array[String])
	chooser2.queue_free()
	RunData.battle_loadout = prev_loadout
	if prev_last.is_empty(): LoadoutMemory.clear_memory()
	else: LoadoutMemory.save_last(prev_last)
	_ok(last_ok, "选卡记忆：已移除「上次选卡」按钮，自动恢复与卡库过滤正常")
	chooser.queue_free()
	await get_tree().process_frame

	# 2. Boss 战书去除泥糊描边并隐藏护卫数量
	var boss_n := MapNode.new()
	boss_n.node_type = MapNode.NodeType.BOSS
	boss_n.act_index = 1; boss_n.sub_waves = 6
	boss_n.zombie_preview = [{"id": "bucket", "name": "铁桶督军", "count": 4, "trait_tag": "铁桶护甲"}]
	var bnote := BossNoteOverlay.open_for_boss(self, boss_n, Callable())
	await get_tree().process_frame
	var note_card := bnote.get_node_or_null("NoteCard") as Control
	var paper_clean := true
	var escort_has_mult := false
	if note_card != null:
		for ch in note_card.get_children():
			if ch is Label and ((ch as Label).get_theme_constant("outline_size") != 0 or (ch as Label).get_theme_constant("shadow_offset_x") != 0):
				paper_clean = false
			if ch is HBoxContainer:
				for pill in ch.get_children():
					for pl in pill.get_children():
						if pl is Label and "×" in (pl as Label).text:
							escort_has_mult = true
	_ok(note_card != null and paper_clean and not escort_has_mult,
		"Bug2: Boss 战书纸面文字无描边阴影糊字且不显示僵尸数量")
	bnote.queue_free()
	await get_tree().process_frame

	# 2b. 事件弹窗羊皮纸文字零描边零阴影（杜绝重影糊字）
	var ev_ov := MapEventOverlay.new()
	get_tree().root.add_child(ev_ov)
	ev_ov.open_event({"id": "test_chest", "title": "后院秘藏宝箱", "desc": "免费任选一项补给：", "choices": []})
	ev_ov.call("_show_outcome_summary", "获得战备饰品【捕雾琉璃灯】！")
	await get_tree().process_frame
	var ev_clean := true
	for lbl_v in [ev_ov.get("_title_lbl"), ev_ov.get("_desc_lbl"), ev_ov.get("_result_lbl"), ev_ov.get("_lv_title")]:
		var ll := lbl_v as Label
		if ll == null:
			ev_clean = false; continue
		var sh_col := ll.get_theme_color("font_shadow_color")
		var fg_col := ll.get_theme_color("font_color")
		if ll.get_theme_constant("outline_size") != 0 or ll.get_theme_constant("shadow_offset_x") != 0 or ll.get_theme_constant("shadow_offset_y") != 0 or sh_col.a > 0.01 or fg_col.get_luminance() > 0.45:
			ev_clean = false
	_ok(ev_clean, "事件弹窗羊皮纸文字零描边零阴影且保持深色高对比墨水")
	ev_ov.queue_free()
	await get_tree().process_frame

	# 3. 战败弹窗挂载于顶层 CanvasLayer (layer >= 100)
	RunData.start_brotato_run("gardener", "day_frontyard")
	var gm_node: Node = await _spawn_game()
	var g3 := gm_node as GameManager
	if g3 != null:
		g3.lives = 1
		EventBus.zombie_reached_house.emit(null)
		await get_tree().process_frame
		var go_layer := get_tree().root.get_node_or_null("GameOverLayer") as CanvasLayer
		var go_ui := go_layer.get_child(0) as GameOverUI if (go_layer != null and go_layer.get_child_count() > 0) else null
		_ok(go_layer != null and go_layer.layer >= 100 and go_ui != null and go_ui.visible and not go_ui.victory,
			"Bug3: 战败结算通过高优先级 CanvasLayer(layer>=100) 覆盖在 HUD 之上显示")
		if go_layer != null: go_layer.queue_free()
		FactorComposer.clear_all_pause_factors(get_tree())
		await _free_game(g3)

	# 4. 传送带无“免费”字样、无底部遮挡标签、无阳光砖与掉阳
	var gm_c_node: Node = await _spawn_game()
	var g4 := gm_c_node as GameManager
	if g4 != null:
		g4.grid_manager.apply_terrain_preset("sun_ruins", {"id": "conveyor"})
		var sun_tile_cnt := _count_terrain(g4.grid_manager, TerrainRule.TerrainType.SUN_TILE)
		var conv_node := MapNode.new()
		conv_node.node_type = MapNode.NodeType.BATTLE; conv_node.terrain_preset = "standard"
		conv_node.wave_mod = {"id": "conveyor", "name": "传送带奇袭"}
		var sky_int := MapGenerator.apply_node_environment(conv_node, null, g4.grid_manager, null)
		sun_tile_cnt += _count_terrain(g4.grid_manager, TerrainRule.TerrainType.SUN_TILE)
		var cbar := g4.hud.get("conveyor_bar") as ConveyorBeltBar
		cbar.activate_for_battle()
		await get_tree().process_frame
		var has_free_txt := false
		for ch in cbar.find_children("*", "Label", true, false):
			var lt := (ch as Label).text
			if "免费" in lt or "0☀" in lt: has_free_txt = true
		_ok(sun_tile_cnt == 0 and is_equal_approx(sky_int, 0.0) and cbar.get("_badge_lbl") == null and not has_free_txt,
			"Bug4: 传送带关卡剔除全部阳光砖与天降阳光，卡片仅仿原版显示不出现“免费”字样")
		cbar.deactivate()
		await _free_game(g4)

	# 4b. 方案 A 幕次门禁：传送带星阶封顶/稀有度过滤/灰烬限频、事件/老虎机/饰品同步收口
	RunData.start_brain_run("ocd", ["peashooter", "cattail", "lily_pad"], "day_frontyard", "normal", 8801)
	RunData.deck[1]["star"] = 3
	RunData.current_act = 1; RunData.current_wave = 3
	var gate_ok := ProgressionGateService.get_tier_cap(RunData) == 1
	var conv_early_bad := false
	var rng_g := RandomNumberGenerator.new(); rng_g.seed = 8802
	for _ci in range(60):
		var cpid := ConveyorPoolHelper.pick_plant_id(RunData, [], false, true)
		var cpd := DataRegistry.get_plant(cpid)
		var cs := ConveyorPoolHelper.resolve_star(RunData, cpid, [], rng_g)
		if cs != 1 or cpd == null or cpd.sun_cost > 175 or (StarterShopService.get_plant_rarity(cpd) in ["epic", "legend"]) or cpid in ["lily_pad", "sea_shroom"]:
			conv_early_bad = true
	var op_hist: Array[String] = []
	var op_ash_bad := false
	for oi in range(3):
		var opid := ConveyorPoolHelper.pick_opening_plant_id(RunData, oi, op_hist, false)
		if opid in ConveyorPoolHelper.ASH_IDS: op_ash_bad = true
		op_hist.append(opid)
	RunData.current_act = 1; RunData.current_wave = 6
	var cap_a1_late := ProgressionGateService.get_tier_cap(RunData)
	var cs_a1_late := ConveyorPoolHelper.resolve_star(RunData, "cattail", [], rng_g)
	RunData.current_act = 2; RunData.current_wave = 13
	var cap_a2 := ProgressionGateService.get_tier_cap(RunData)
	var cs_a2 := ConveyorPoolHelper.resolve_star(RunData, "cattail", [], rng_g)
	RunData.current_act = 3; RunData.current_wave = 25
	var cap_a3 := ProgressionGateService.get_tier_cap(RunData)
	RunData.deck[1]["star"] = 4
	var cs_a3_capped := ConveyorPoolHelper.resolve_star(RunData, "cattail", [{"star": 4}], rng_g)
	var conv_mod_early_bad := false
	for w_i in [1, 2, 3]:
		for s_i in range(20):
			var rm := RandomNumberGenerator.new(); rm.seed = 9100 + w_i * 50 + s_i
			if str(ShopService.roll_wave_mod(w_i, "day_frontyard", rm).get("id", "")) == "conveyor":
				conv_mod_early_bad = true
	var map_early_conv_bad := false
	for seed_m in [9201, 9202, 9203, 9204]:
		var mp_e := MapGenerator.generate_run_map("day_frontyard", seed_m, "normal", 1)
		for lv_i in [1, 2, 3]:
			for nv in (mp_e[lv_i] as Array):
				if str((nv as MapNode).wave_mod.get("id", "")) == "conveyor": map_early_conv_bad = true
	var ev_early_bad := false
	for ei in range(60):
		var er := RandomNumberGenerator.new(); er.seed = 9300 + ei
		var eid := MapEventChainHelper.pick_random_event_id(er, 1, [], {})
		if eid in ["star_greenhouse", "mech_wreckage"]: ev_early_bad = true
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 8805)
	RunData.current_act = 1; RunData.current_wave = 2; RunData.gold = 100
	var rnd_p_bad := false
	var rnd_i_bad := false
	for ri in range(30):
		var rp := MapEventRewardHelper.pick_allowed_plant_id(RunData, ["winter_melon", "gloom_shroom", "starfruit", "cherry_bomb", "peashooter", "snow_pea"], null)
		var rpd := DataRegistry.get_plant(rp)
		if rpd == null or (StarterShopService.get_plant_rarity(rpd) in ["epic", "legend"]): rnd_p_bad = true
	for _ii in range(15):
		RunData.owned_items.clear()
		MapEventRewardHelper.grant_random_item(RunData, rng_g)
		if not RunData.owned_items.is_empty():
			var git := DataRegistry.get_item(str(RunData.owned_items[0]))
			if git != null and git.rarity == "epic": rnd_i_bad = true
	RunData.deck[0]["star"] = 2; RunData.deck[1]["star"] = 2; RunData.gold = 100
	var pod_cap_res := MapEventRewardHelper.apply_plant_pick(RunData, "upgrade_plant_tier_pick", 0, 1, -1, rng_g)
	var pod_blocked_ok := (not bool(pod_cap_res.get("ok", true))) and RunData.gold == 100 and int((RunData.deck[0] as Dictionary)["star"]) == 2
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 8806)
	RunData.current_act = 1; RunData.current_wave = 2; RunData.gold = 50
	var sm_g := SlotMachineEventView.new()
	var sm_r1 := sm_g.spin_once(true, ["plant", "plant", "plant"])
	var sm_early_ok := RunData.gold == 85 and "+35G" in str(sm_r1.get("summary", ""))
	sm_g.queue_free()
	_ok(gate_ok and not conv_early_bad and not op_ash_bad and cap_a1_late == 2 and cs_a1_late <= 2 and cap_a2 == 3 and cs_a2 <= 3 and cap_a3 == 4 and cs_a3_capped <= 3
		and not conv_mod_early_bad and not map_early_conv_bad and not ev_early_bad and not rnd_p_bad and not rnd_i_bad and pod_blocked_ok and sm_early_ok,
		"方案A门禁: 传送带星阶1/2/3/4封顶、灰烬限频、前3层禁传送带、第I幕禁温室/残骸与史诗传奇随机奖励、培养舱封顶2阶、摇奖机1幕前降1阶+35G")
	RunData.reset_run()

	# 5. 海豚骑士退出陆地普通池、仅水路可出战、旱图兜底替换
	var dol_data := DataRegistry.get_zombie("dolphin_rider")
	var no_common := dol_data != null and not ("common" in dol_data.theme_tags)
	var land_has_dol := false
	var a1_has_dlc := ""
	var late_has_dlc := false
	for theme_id in ["day_frontyard", "frostbite_cave", "mist_night"]:
		for act_i in [1, 2, 3]:
			var mp := MapGenerator.generate_run_map(theme_id, 7700 + act_i, "hard", act_i)
			for layer in mp:
				for nv in layer:
					var mn := nv as MapNode
					if mn == null: continue
					for e in mn.spawn_entries:
						var ezid := str(e.get("id", ""))
						if ezid == "dolphin_rider" and not (mn.terrain_preset in ["pool", "pool_canal"]) and not WaterTestFixture.is_planned_water_row(mn,e): land_has_dol = true
						var is_dlc := ezid.begins_with("pansidong_") or ezid.begins_with("baiguling_") or ezid.begins_with("garden_") or ezid.begins_with("rainforest_")
						if act_i == 1 and mn.node_type != MapNode.NodeType.BOSS and is_dlc:
							a1_has_dlc = "%s/A%d/C%d:%s" % [theme_id, act_i, mn.col, ezid]
						if act_i >= 2 and mn.node_type != MapNode.NodeType.BOSS and is_dlc:
							late_has_dlc = true
	var psd_has_dlc := false
	var mp_psd := MapGenerator.generate_run_map("pansidong", 7801, "normal", 2)
	for layer in mp_psd:
		for nv in layer:
			var mn := nv as MapNode
			if mn == null: continue
			for e in mn.spawn_entries:
				if str(e.get("id", "")).begins_with("pansidong_"): psd_has_dlc = true
	_ok(a1_has_dlc == "" and late_has_dlc and psd_has_dlc, "普通地图第I幕保持纯经典无异界怪，第II-III幕混入异界成品怪且盘丝洞保留专属怪", a1_has_dlc)
	var gm_d_node: Node = await _spawn_game()
	var g5 := gm_d_node as GameManager
	var dry_spawn_dol := false
	var pool_row_ok := true
	if g5 != null:
		g5.zombie_spawner.row_selector.configure_row_types([false, false, false, false, false])
		g5.zombie_spawner._spawn_from_entry({"id": "dolphin_rider", "row": 0})
		for ch in g5.get_children():
			if ch is ZombieBase and (ch as ZombieBase).zombie_data != null and (ch as ZombieBase).zombie_data.zombie_id == "dolphin_rider":
				dry_spawn_dol = true
		g5.zombie_spawner.row_selector.configure_row_types([false, false, true, true, false])
		g5.zombie_spawner._spawn_from_entry({"id": "dolphin_rider", "row": 0})
		for ch in g5.get_children():
			if ch is ZombieBase and (ch as ZombieBase).zombie_data != null and (ch as ZombieBase).zombie_data.zombie_id == "dolphin_rider":
				if not ((ch as ZombieBase).row in [2, 3]):
					pool_row_ok = false
		await _free_game(g5)
	_ok(no_common and not land_has_dol and not dry_spawn_dol and pool_row_ok,
		"Bug5: 海豚骑士移除 common 标签，普通草坪零出没且无水路时不生成、有泳池时强制进水路")
	RunData.reset_run()
	await NewMechanicZombiesSuite.run(self)



# =============================================================================
# P0 底层纠偏、种子复现、跳过等待与战斗统计验证
# =============================================================================

func _suite_p0_baseline_fixes() -> void:
	print("\n---------- P0 底层纠偏与可信基线验证 ----------")
	# 1. 非战斗节点 wave_num 修复与商店/芯片跨幕解锁
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 20261217)
	RunData.current_act = 3
	var m3 := MapGenerator.generate_run_map("day_frontyard", 20261217, "normal", 3)
	var non_combat_ok := true
	var act3_shop: MapNode = null
	var act3_rest: MapNode = null
	for layer_i in range(1, m3.size()):
		for nv in m3[layer_i]:
			var mn := nv as MapNode
			if mn == null: continue
			if not mn.is_combat_node() and mn.wave_num != 2 * TowerActConfig.LAYERS_PER_ACT + mn.col:
				non_combat_ok = false
			if mn.node_type == MapNode.NodeType.SHOP and act3_shop == null: act3_shop = mn
			if mn.node_type == MapNode.NodeType.REST and act3_rest == null: act3_rest = mn
	RunData.current_map = {"layers": m3, "current_layer": 0, "current_node": m3[0][0], "pending_node": null}
	if act3_shop != null:
		RunData.select_pending_node(act3_shop)
	var wave_preserved := act3_shop != null and RunData.current_wave == act3_shop.wave_num and RunData.current_wave >= 17
	RunData.player_level = 5
	var got_high_tier := false
	for _si in range(25):
		for o in ShopService.roll_shop_offers(RunData.current_wave, "day_frontyard", 5):
			if (str(o.get("kind", "")) == "item" and str(o.get("rarity", "")) in ["rare", "epic"]) or (str(o.get("kind", "")) == "plant" and int(o.get("star", 1)) >= 2):
				got_high_tier = true
	var p_pea := DataRegistry.get_plant("peashooter")
	var price_ok := p_pea != null and EconomyService.get_plant_offer_price(p_pea, 1, 18) > EconomyService.get_plant_offer_price(p_pea, 1, 1)
	var legacy_n := RunSaveService._deserialize_node({"node_type": int(MapNode.NodeType.SHOP), "node_id": "old_s", "act_index": 3, "col": 4, "wave_num": 1})
	var legacy_fixed := legacy_n.wave_num == 2 * TowerActConfig.LAYERS_PER_ACT + 4
	var got_epic_chip := false
	if act3_rest != null:
		RunData.select_pending_node(act3_rest)
		for _ci in range(30):
			for ch in ShopService.roll_level_up_choices(4):
				if str(ch.get("rarity", "")) == "epic": got_epic_chip = true
	_ok(non_combat_ok and wave_preserved and got_high_tier and price_ok and legacy_fixed and got_epic_chip,
		"P0-1: 非战斗节点正确写入全局层数，第三幕商店与休整芯片正常解锁高阶内容",
		"nc=%s w=%d high=%s leg=%d epic=%s" % [str(non_combat_ok), RunData.current_wave, str(got_high_tier), legacy_n.wave_num, str(got_epic_chip)])

	# 2. 后两幕普通战/精英战/狂潮战经验档位与标签修复
	var e_f8 := BrainExpService.settle_wave(8, {"id": "calm"}, {"id": "clear"}, 4, 4, 0.0, 0, false, false)
	var e_f15 := BrainExpService.settle_wave(15, {"id": "calm"}, {"id": "clear"}, 4, 4, 0.0, 0, false, false)
	var e_f10_norm := BrainExpService.settle_wave(10, {"id": "calm"}, {"id": "clear"}, 4, 4, 0.0, 0, false, false)
	var e_f10_horde := BrainExpService.settle_wave(10, {"id": "horde"}, {"id": "clear"}, 4, 4, 0.0, 0, false, false)
	var e_f10_elite := BrainExpService.settle_wave(10, {"id": "elite"}, {"id": "clear"}, 4, 4, 0.0, 0, false, true)
	var e_b1 := BrainExpService.settle_wave(7, {"id": "boss"}, {"id": "clear"}, 4, 4, 0.0, 0, true, false)
	var e_b2 := BrainExpService.settle_wave(14, {"id": "boss"}, {"id": "clear"}, 4, 4, 0.0, 0, true, false)
	var e_b3 := BrainExpService.settle_wave(21, {"id": "boss"}, {"id": "clear"}, 4, 4, 0.0, 0, true, false)
	_ok(str(e_f8["tier"]) == "normal" and str(e_f8["difficulty_label"]) == "普通关" and int(e_f8["base_exp"]) < 260
		and str(e_f15["tier"]) == "normal" and int(e_f15["base_exp"]) < 260
		and int(e_f10_elite["base_exp"]) > int(e_f10_horde["base_exp"]) and int(e_f10_horde["base_exp"]) > int(e_f10_norm["base_exp"])
		and int(e_b1["base_exp"]) == 260 and int(e_b2["base_exp"]) > int(e_b1["base_exp"]) and int(e_b3["base_exp"]) > int(e_b2["base_exp"]),
		"P0-2: 后两幕普通战不再错判为 BOSS 关，普通<狂潮<精英<三幕递增BOSS 经验梯度正确")

	# 3. 大脑禁用植物在事件/黑市/老虎机/砸罐子全面拦截
	RunData.start_brain_run("warlord", ["snow_pea", "spikeweed", "wallnut"], "day_frontyard", "normal", 12345)
	var ban_ok := true
	for _bi in range(10):
		var pick_b := MapEventService.pick_allowed_plant_id(RunData, ["sunflower", "sun_shroom", "marigold", "peashooter"])
		if pick_b != "peashooter": ban_ok = false
	for _ei in range(5):
		RunData.gold = 999
		MapEventService.apply_choice(RunData, MapEventService.get_event("gold_gambler"), 0)
		MapEventService.apply_choice(RunData, MapEventService.get_event("lost_cart"), 0)
		var p_sm := MapEventService.pick_allowed_plant_id(RunData, SlotMachineEventView.PLANT_POOL)
		var p_vb := MapEventService.pick_allowed_plant_id(RunData, VaseBreakerEventView.PLANT_POOL)
		for p_chk in [p_sm, p_vb]:
			var pd_chk := DataRegistry.get_plant(p_chk)
			if pd_chk != null and ("producer" in pd_chk.tags): ban_ok = false
	var gold_before_ban := RunData.gold
	var msg_ban := MapEventService.grant_plant_card(RunData, "sunflower", 1)
	for s in RunData.deck:
		var spd := DataRegistry.get_plant(str((s as Dictionary).get("plant_id", "")))
		if spd != null and ("producer" in spd.tags): ban_ok = false
	_ok(ban_ok and ("禁用" in msg_ban) and RunData.gold > gold_before_ban,
		"P0-3: 以战养战大脑在事件、黑市、老虎机与砸罐子中完全屏蔽产阳植物")

	# 4. Boss 技能按幕次解析与 Act II 词缀去随机化
	var day_th := DataRegistry.get_theme("day_frontyard")
	var c1 := BossSkillConfig.resolve_for_spawn(true, 1, "bucket", day_th)
	var c2 := BossSkillConfig.resolve_for_spawn(true, 2, "frost_bucket", day_th)
	var c3 := BossSkillConfig.resolve_for_spawn(true, 3, "newspaper", day_th)
	var affix_ok := ZombieAffix.roll_affix(1, MapGenerator.TOTAL_STEPS, false, true, 0) == "armored_plus"
	for _ai in range(10):
		if ZombieAffix.roll_affix(2, MapGenerator.TOTAL_STEPS, false, true, 0) != "giant" or ZombieAffix.roll_affix(3, MapGenerator.TOTAL_STEPS, false, true, 0) != "giant":
			affix_ok = false
	_ok(c1.profile_id == "spider_queen" and c2.element_mode == "ice" and c3.element_mode == "grave" and BossSkillConfig._build_by_theme_id("day_frontyard").element_mode == "fire" and affix_ok,
		"P0-4: Boss 技能配置按幕次与专属首领解析正确，Act II/III Boss 固定 giant 词缀")

	# 5. SaveService 全局层数与大脑x难度记录
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "hard", 4242)
	RunData.current_act = 3
	var mid_col := MapGenerator.TOTAL_STEPS - 2
	var end_col := MapGenerator.TOTAL_STEPS
	var exp_mid_f := 2 * end_col + mid_col
	var exp_max_f := 3 * end_col
	RunData.current_map = {"layers": m3, "current_layer": mid_col, "current_node": m3[mid_col][0], "pending_node": null}
	var was_cleared := SaveService.is_brain_cleared("ocd", "hard")
	SaveService.record_run(false)
	var gf19_ok := SaveService.get_best_global_floor() >= exp_mid_f and SaveService.get_brain_best_floor("ocd", "hard") >= exp_mid_f and SaveService.is_brain_cleared("ocd", "hard") == was_cleared
	RunData.current_map["current_layer"] = end_col; RunData.current_map["current_node"] = m3[end_col][0]
	SaveService.record_run(true)
	var gf21_ok := SaveService.get_best_global_floor() >= exp_max_f and SaveService.is_brain_cleared("ocd", "hard")
	RunData.current_act = 1; RunData.current_map["current_layer"] = 2
	SaveService.record_run(false)
	var no_regress_ok := SaveService.get_brain_best_floor("ocd", "hard") >= exp_max_f
	_ok(gf19_ok and gf21_ok and no_regress_ok,
		"P0-5: 局外存档正确记录 %d 层全局进度与大脑x难度通关印记且不倒退" % exp_max_f)

	# 6 & 7. 子弹时间取消攻速白嫖 + 跳过准备与波间等待
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 20261217)
	RunData.ensure_map_initialized()
	var gm_n := await _spawn_game()
	var gm := gm_n as GameManager
	if gm != null:
		var tac := gm.tactical_controller
		var zt := gm.zen_tool_controller
		var top_bar_ok: bool = gm.hud.top_tools_bar != null \
			and gm.hud.top_tools_bar.vertical \
			and is_equal_approx(gm.hud.top_tools_bar.offset_left, gm.hud.shovel_button.offset_left) \
			and gm.hud.top_tools_bar.offset_top > gm.hud.shovel_button.offset_bottom \
			and gm.hud.shovel_button.offset_top >= gm.hud.seed_bank_panel.offset_bottom \
			and (not gm.hud.tactical_bar.visible) \
			and (not gm.hud.zen_bar.visible)
		tac.activate_or_toggle_bullet_time()
		var bt_ts_ok := is_equal_approx(Engine.time_scale, 0.30) and is_equal_approx(tac.get_plant_speed_mult(), 1.0) and tac.bt_timer > 0.0
		var bt_tip := str((gm.hud.tactical_bar.get("_slots")["bt"]["btn"] as Button).tooltip_text)
		tac.activate_or_toggle_bullet_time()
		var bt_off_ok := is_equal_approx(Engine.time_scale, 1.0) and tac.bt_cd > 0.0
		tac.activate_or_toggle_bullet_time()
		var bt_cd_block_ok := not tac.bt_active
		tac.toggle_focus_mode()
		var focus_gate_ok := not tac.focus_mode
		zt.toggle_tool("fertilizer")
		var zen_gate_ok := zt.active_tool == "" and is_equal_approx(ZenToolController.SPRAY_ZOMBIE_DMG, 0.0)
		RunData.add_item("zen_fertilizer")
		gm.hud.zen_bar.refresh_hotkey_labels()
		var zen_show_ok: bool = gm.hud.zen_bar.visible and (gm.hud.zen_bar.get("_slots")["fertilizer"]["btn"] as Button).visible \
			and (not (gm.hud.zen_bar.get("_slots")["water"]["btn"] as Button).visible)
		tac.bt_cd = 0.0

		gm.zombie_spawner.wave_active = true; gm.zombie_spawner.is_spawning = true
		gm.zombie_spawner.is_waiting_for_wave = true; gm.zombie_spawner.wave_delay_timer = 5.0
		await get_tree().process_frame
		var prep_ws := gm.wave_director.get_wait_state(gm.zombie_spawner)
		var sun_before_skip := gm.current_sun
		var gold_before_skip := RunData.gold
		var skip_prep_ok := str(prep_ws.get("kind", "")) == "prepare" and gm.wave_director.skip_wait(gm.zombie_spawner) and is_equal_approx(gm.zombie_spawner.wave_delay_timer, 0.0)
		var no_free_res := gm.current_sun == sun_before_skip and RunData.gold == gold_before_skip

		gm.wave_director.batches = [[{"id": "basic"}], [{"id": "basic"}]]
		gm.wave_director.total_waves = 2; gm.wave_director.sub_index = 1
		gm.wave_director._timer = 2.4; gm.wave_director._pending = true; gm.wave_director._gm = gm
		var skip_inter_1 := gm.wave_director.skip_wait(gm.zombie_spawner)
		var skip_inter_2 := gm.wave_director.skip_wait(gm.zombie_spawner)
		_ok(bt_ts_ok and not ("50%" in bt_tip) and bt_off_ok and bt_cd_block_ok and top_bar_ok and focus_gate_ok and zen_gate_ok and zen_show_ok,
			"P0-6: 顶栏集成铲子/手套/缓时（含限时与冷却），集火限战术大师，禅境工具按饰品显隐")
		_ok(skip_prep_ok and no_free_res and skip_inter_1 and not skip_inter_2,
			"P0-7: 支持跳过准备期与波间休整（幂等且不白送阳光/金币）")
		await _free_game(gm)
	else:
		_ok(false, "P0-6/7: GameManager 实例化")

	# 8. 基础战斗统计与幂等性
	BattleMetricsService.reset_run_history()
	var bm_node := MapNode.new()
	bm_node.node_type = MapNode.NodeType.BOSS; bm_node.act_index = 2; bm_node.col = MapGenerator.TOTAL_STEPS; bm_node.wave_num = 2 * MapGenerator.TOTAL_STEPS
	BattleMetricsService.begin_battle(RunData, bm_node, {"id": "boss"}, 6)
	BattleMetricsService.tick(2.0)
	var zb_ps: PackedScene = load("res://scenes/zombies/bucket.tscn")
	var zb := zb_ps.instantiate() as ZombieBase
	zb.is_boss = true; zb.zombie_data = DataRegistry.get_zombie("bucket")
	zb.position = Vector2(960.0, 320.0)
	add_child(zb); await get_tree().process_frame
	BattleMetricsService.record_zombie_spawn(zb)
	BattleMetricsService.record_damage(zb, 150.0, 250.0, "normal", true)
	BattleMetricsService.tick(3.0)
	BattleMetricsService.record_zombie_died(zb)
	zb.queue_free(); await get_tree().process_frame
	var bm1 := BattleMetricsService.finish_battle(true, 4, 0)
	var bm2 := BattleMetricsService.finish_battle(true, 4, 0)
	_ok(is_equal_approx(float(bm1.get("total_damage", 0.0)), 400.0) and float(bm1.get("avg_dps", 0.0)) > 75.0
		and int(bm1.get("global_floor", 0)) == 2 * MapGenerator.TOTAL_STEPS and int(bm1.get("act", 0)) == 2 and is_equal_approx(float(bm1.get("boss_initial_ehp", 0.0)), 1300.0)
		and float(bm1.get("boss_armor_break_duration", -1.0)) >= 0.0 and float(bm1.get("boss_kill_duration", -1.0)) >= 2.9
		and BattleMetricsService.get_run_history().size() == 1 and bm2.size() == bm1.size(),
		"P0-8: BattleMetricsService 精确统计伤害/DPS/Boss破甲与击杀时长且结算幂等")

	# 9. 全局种子确定性与存档还原
	var parse_ok := RunRngService.parse_seed(RunRngService.format_seed(20261217)) == 20261217 and RunRngService.parse_seed("PVZ_TEST") == RunRngService.parse_seed("pvz_test")
	var snaps: Array[String] = []
	for _run_i in range(2):
		RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 20261217)
		var lrs := RunData.ensure_map_initialized()
		var map_sig := ""
		for lyr in lrs:
			for nv in lyr:
				var mn := nv as MapNode
				map_sig += "%d:%s|" % [int(mn.node_type), mn.event_id]
		var s_offers := ShopService.roll_shop_offers(5, "day_frontyard", 5)
		PostBattleLootHelper.apply_on_sale_tag(s_offers)
		var loot := PostBattleLootHelper.roll_battle_plant_rewards(RunData, false, 3)
		var chips := ShopService.roll_level_up_choices(4, 5, 4)
		var relics := TowerActConfig.roll_boss_relic_choices([], 3, RunRngService.next_for_run(RunData, "boss_relic", 1))
		snaps.append(JSON.stringify({"m": map_sig, "s": s_offers, "l": loot, "c": chips, "r": relics}))
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 99887766)
	var lrs_diff := RunData.ensure_map_initialized()
	var diff_sig := ""
	for lyr in lrs_diff:
		for nv in lyr:
			diff_sig += "%d:%s|" % [int((nv as MapNode).node_type), (nv as MapNode).event_id]
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 20261217)
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brain_run("gardener", ["peashooter"], "day_frontyard", "normal", 111)
	RunSaveService.load_into_run_data(RunData)
	_ok(parse_ok and snaps[0] == snaps[1] and not (diff_sig in snaps[0]) and RunData.run_seed == 20261217,
		"P0-9: RunRngService 同一种子局级地图/商店/战利品/芯片/圣物 100% 复现并支持存档还原")

	# 10. 经济基线抽样日志（仅打印，不设硬失败）
	print("---------- P0-10 商店修复后中后期经济基线抽样 ----------")
	for fl in [4, 11, 18]:
		RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 5000 + fl)
		RunData.current_wave = fl
		var cnt_c := 0; var sum_c := 0
		var cnt_r := 0; var sum_r := 0
		var cnt_e := 0; var sum_e := 0
		var cnt_p := 0; var sum_p := 0
		for _ri in range(20):
			for o in ShopService.roll_shop_offers(fl, "day_frontyard", 5):
				var p_val := int(o.get("price", 0))
				if str(o.get("kind", "")) == "plant":
					cnt_p += 1; sum_p += p_val
				else:
					match str(o.get("rarity", "common")):
						"epic": cnt_e += 1; sum_e += p_val
						"rare": cnt_r += 1; sum_r += p_val
						_: cnt_c += 1; sum_c += p_val
		var g_norm_s := EconomyService.settle_wave_gold(fl, {"id": "calm"}, {"id": "clear"}, 4, 4, 0, 120, 100, "normal", 0)
		var g_elite_s := EconomyService.settle_wave_gold(fl, {"id": "elite"}, {"id": "clear"}, 4, 4, 0, 120, 100, "normal", 0)
		print("  [EconBase F%d] 植物均价=%dG(%d) | 绿饰=%dG(%d) 蓝饰=%dG(%d) 紫饰=%dG(%d) | 普通S战=+ %dG 精英S战=+ %dG" % [
			fl,
			sum_p / maxi(1, cnt_p), cnt_p,
			sum_c / maxi(1, cnt_c), cnt_c,
			sum_r / maxi(1, cnt_r), cnt_r,
			sum_e / maxi(1, cnt_e), cnt_e,
			int(g_norm_s["total_gold"]), int(g_elite_s["total_gold"]),
		])

	RunSaveService.clear_save()
	BattleMetricsService.reset_run_history()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()


# =============================================================================
# P1: 战斗辨识度与精准养成专项验收
# =============================================================================

func _suite_p1_features() -> void:
	print("\n---------- P1 战斗辨识度与精准养成 ----------")
	# 1. 8 套主题编队与普通战单机制上限
	_ok(EncounterSquadCatalog.SQUADS.size() == 8, "P1-1: 已定义 8 套主题敌人编队", "实际 %d" % EncounterSquadCatalog.SQUADS.size())
	var squad_single_ok := true
	var elite_ok := true
	var squad_names_seen: Dictionary = {}
	for act_i in [1, 2, 3]:
		for s_off in range(5):
			var layers := MapGenerator.generate_run_map("day_frontyard", 8100 + act_i * 100 + s_off, "normal", act_i)
			for lyr in layers:
				for nv in lyr:
					var mn := nv as MapNode
					if mn.node_type == MapNode.NodeType.BATTLE and (act_i >= 2 or mn.col >= 3):
						var tags := EncounterSquadCatalog.get_mechanic_tags_for_entries(mn.spawn_entries)
						var max_t := 1 if act_i == 1 else (5 if act_i == 3 else 4)
						if tags.size() > max_t or str(mn.wave_mod.get("squad_name", "")) == "" or not ("编队【" in mn.wave_summary):
							squad_single_ok = false
						var sqid := str(mn.wave_mod.get("squad_id", ""))
						if sqid != "": squad_names_seen[sqid] = true
					elif mn.node_type == MapNode.NodeType.ELITE:
						var etags := EncounterSquadCatalog.get_mechanic_tags_for_entries(mn.spawn_entries)
						var max_et := 2 if act_i == 1 else 6
						if etags.size() > max_et or str(mn.wave_mod.get("squad_name", "")) == "":
							elite_ok = false
	_ok(squad_single_ok and elite_ok and squad_names_seen.size() >= 6,
		"P1-1: 第I幕普通战限<=1类硬机制、第II-III幕开放双编队与扰动混编并挂载编队名 (覆盖编队 %d)" % squad_names_seen.size())

	# 2. 商店第 0 格前瞻扫描机制僵尸
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 7701)
	var fly_node := MapNode.new()
	fly_node.node_type = MapNode.NodeType.BATTLE; fly_node.col = 5; fly_node.act_index = 2
	fly_node.time_of_day = "day"; fly_node.terrain_preset = "standard"
	fly_node.env_hazard = EnvironmentService.get_hazard_template("clear")
	fly_node.wave_mod = {"id": "calm", "mechanic_tags": ["flying"]}
	fly_node.zombie_preview = [{"id": "balloon", "name": "气球僵尸", "count": 4}]
	var dig_node := MapNode.new()
	dig_node.node_type = MapNode.NodeType.BATTLE; dig_node.col = 5; dig_node.act_index = 2
	dig_node.time_of_day = "day"; dig_node.terrain_preset = "standard"
	dig_node.env_hazard = EnvironmentService.get_hazard_template("clear")
	dig_node.wave_mod = {"id": "calm", "mechanic_tags": ["digger"]}
	dig_node.zombie_preview = [{"id": "digger", "name": "矿工僵尸", "count": 4}]
	var root_fly := MapNode.new(); root_fly.col = 4; root_fly.connected_nodes.append(fly_node)
	var root_dig := MapNode.new(); root_dig.col = 4; root_dig.connected_nodes.append(dig_node)
	var fly_tags := MapGenerator.get_upcoming_counter_tags(root_fly, 2)
	var dig_tags := MapGenerator.get_upcoming_counter_tags(root_dig, 2)
	RunData.current_map = {"layers": [[root_fly]], "current_node": root_fly, "current_layer": 4}
	RunData.current_wave = 11
	var hit_fly := false
	for ri in range(8):
		var o0 := ShopService.roll_shop_offers(11, "day_frontyard", 5, 1.0, RunRngService.derive_rng(7701, "p1_fly", ri))[0]
		if str(o0.get("plant_id", "")) in (EncounterSquadCatalog.MECHANIC_COUNTERS["flying"] as Array):
			hit_fly = true; break
	RunData.current_map["current_node"] = root_dig
	var hit_dig := false
	for ri in range(8):
		var o0d := ShopService.roll_shop_offers(11, "day_frontyard", 5, 1.0, RunRngService.derive_rng(7702, "p1_dig", ri))[0]
		if str(o0d.get("plant_id", "")) in (EncounterSquadCatalog.MECHANIC_COUNTERS["digger"] as Array):
			hit_dig = true; break
	_ok(("flying" in fly_tags) and ("digger" in dig_tags) and hit_fly and hit_dig,
		"P1-2: 商店第 0 格前瞻识别气球/矿工等机制僵尸并推荐防空/反掘地对策")

	# 3. 后期普通战预算与出怪时长联合仿真（目标 90-160s，随难度与进度递增）
	var dr_f := DataRegistry
	var day_t := dr_f.get_theme("day_frontyard")
	var sim_sp := ZombieSpawner.new()
	add_child(sim_sp)
	var dur_med := {}
	for fl_case in [[3, 1, 15], [3, 4, 18]]:
		var act_c: int = fl_case[0]; var col_c: int = fl_case[1]; var gf_c: int = fl_case[2]
		RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9100 + gf_c)
		RunData.current_act = act_c; RunData.current_wave = gf_c
		var durs: Array[float] = []
		for si in range(20):
			var nd_s := MapNode.new(); nd_s.node_type = MapNode.NodeType.BATTLE; nd_s.col = col_c
			var r_s := RunRngService.derive_rng(9200 + si, "p1_pace", gf_c)
			MapEncounterBuilder.populate_node_blueprint(nd_s, day_t, r_s, "normal", act_c)
			var batches := NodeWaveDirector.split_entries(nd_s.spawn_entries, nd_s.sub_waves)
			var majors := NodeWaveDirector.get_major_wave_indices(nd_s.sub_waves)
			var tot_t := 12.0 # 清场尾波平均耗时估算
			for bi in range(batches.size()):
				sim_sp.start_node_wave(gf_c, day_t, nd_s.wave_mod, batches[bi] as Array, -1.0 if bi == 0 else 0.0, 1.0, bi)
				tot_t += sim_sp.wave_delay_timer
				for q_e in sim_sp.spawn_queue:
					tot_t += float((q_e as Dictionary).get("delay", 0.5))
				if bi > 0:
					tot_t += PvzWavePacingHelper.ESTIMATED_FLAG_WAVE_SEC if (bi in majors) else PvzWavePacingHelper.ESTIMATED_NORMAL_WAVE_SEC
			durs.append(tot_t)
		durs.sort()
		dur_med[gf_c] = durs[durs.size() / 2]
		print("  [P1-3 仿真] F%d 普通战预计总时长中位数=%.1fs" % [gf_c, float(dur_med[gf_c])])
	sim_sp.queue_free(); await get_tree().process_frame
	_ok(float(dur_med[15]) >= 90.0 and float(dur_med[15]) <= 185.0 and float(dur_med[18]) >= 90.0 and float(dur_med[18]) <= 185.0,
		"P1-3: F15/F18 普通战仿真总时长落入 90-185s 目标区 (F15=%.1fs, F18=%.1fs)" % [float(dur_med[15]), float(dur_med[18])])

	# 4. 残怪提前呼波（仅奖阳光不奖金币）
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 20261217)
	RunData.ensure_map_initialized()
	var gm_ec := await _spawn_game() as GameManager
	if gm_ec != null:
		gm_ec.wave_director.batches = [[{"id": "basic"}], [{"id": "basic"}]]
		gm_ec.wave_director.total_waves = 2; gm_ec.wave_director.sub_index = 0; gm_ec.wave_director._pending = false
		gm_ec.wave_director._early_called_sub = -1
		gm_ec.zombie_spawner.wave_active = true; gm_ec.zombie_spawner.is_spawning = false
		gm_ec.zombie_spawner.is_waiting_for_wave = false; gm_ec.zombie_spawner.spawn_queue.clear()
		var zb_ps2: PackedScene = load("res://scenes/zombies/basic.tscn")
		var ez1 := zb_ps2.instantiate() as ZombieBase; var ez2 := zb_ps2.instantiate() as ZombieBase
		ez1.zombie_data = DataRegistry.get_zombie("basic"); ez2.zombie_data = DataRegistry.get_zombie("basic")
		ez1.position = Vector2(960, 300); ez2.position = Vector2(980, 300)
		gm_ec.add_child(ez1); gm_ec.add_child(ez2); await get_tree().process_frame
		var st_ec := gm_ec.wave_director.get_wait_state(gm_ec.zombie_spawner)
		var sun_b := gm_ec.current_sun; var gold_b := RunData.gold
		var rew_ec := gm_ec.wave_director.early_call_next(gm_ec.zombie_spawner)
		var rew_dup := gm_ec.wave_director.early_call_next(gm_ec.zombie_spawner)
		var still_alive := is_instance_valid(ez1) and ez1.is_active and is_instance_valid(ez2) and ez2.is_active
		_ok(str(st_ec.get("kind", "")) == "early_call" and rew_ec == 20 and rew_dup == 0
			and gm_ec.current_sun == sun_b + 20 and RunData.gold == gold_b and still_alive,
			"P1-4: 残怪<=3 可提前呼波，仅奖 +20☀ 不奖金币且不提前清场旧怪")
		await _free_game(gm_ec)
	else:
		_ok(false, "P1-4: GameManager 实例化")

	# 5. 精英战饰品 2 选 1（可跳过折现 +35G）
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 7755)
	RunData.ensure_map_initialized()
	RunData.card_slots = 12; RunData.current_wave = 8
	var e_items := PostBattleLootHelper.roll_elite_item_rewards(RunData, 2, RunRngService.derive_rng(7755, "elite_t", 1))
	var no_slot_item := true
	for ei in e_items:
		var it_e := DataRegistry.get_item(str(ei.get("item_id", "")))
		if it_e != null and it_e.slot_bonus > 0: no_slot_item = false
	var sov := BattleSettlementOverlay.new()
	add_child(sov); await get_tree().process_frame
	var g_before_skip := RunData.gold
	sov.open_settlement({"wave": 8, "node_type": MapNode.NodeType.ELITE, "gold_settlement": {"total_gold": 50, "grade": "S"}, "total_exp": 40, "exp_result": {}})
	var btn_cnt_elite := sov._loot_buttons.size()
	sov._continue_btn.pressed.emit(); await get_tree().process_frame
	sov._on_continue_pressed()
	var g_after_skip := RunData.gold
	sov.open_settlement({"wave": 8, "node_type": MapNode.NodeType.ELITE, "gold_settlement": {"total_gold": 50, "grade": "S"}, "total_exp": 40, "exp_result": {}})
	await get_tree().process_frame
	var items_b := RunData.owned_items.size()
	if sov._loot_buttons.size() >= 1:
		(sov._loot_buttons[0] as Button).pressed.emit(); await get_tree().process_frame
	sov.queue_free(); await get_tree().process_frame
	_ok(e_items.size() == 2 and no_slot_item and btn_cnt_elite == 2 and g_after_skip == g_before_skip + 35 and RunData.owned_items.size() == items_b + 1,
		"P1-5: 精英战改为饰品 2 选 1，跳过精确折现 +35G（防重复领取），选取正确入库")

	# 6. 休整营指定 +2 经验与培养舱指定 +1 阶
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 7766)
	var rest_ev := MapEventService.get_rest_event(RunData)
	var pod_ev := MapEventService.get_event("dave_pod")
	var pick_ok := str((rest_ev["choices"] as Array)[3].get("effect_type", "")) == "grant_plant_exp_pick" and str((pod_ev["choices"] as Array)[0].get("effect_type", "")) == "upgrade_plant_tier_pick"
	var res_exp := MapEventService.apply_plant_pick(RunData, "grant_plant_exp_pick", 1, 2, 0)
	var s1 := RunData.deck[1] as Dictionary
	var res_tier := MapEventService.apply_plant_pick(RunData, "upgrade_plant_tier_pick", 2, 1, 0)
	var s2 := RunData.deck[2] as Dictionary
	_ok(pick_ok and bool(res_exp.get("ok", false)) and int(s1["star"]) == 2 and int(s1["exp"]) == 1 and int((RunData.deck[0] as Dictionary)["star"]) == 1 and bool(res_tier.get("ok", false)) and int(s2["star"]) == 2,
		"P1-6: 休整营指定植物 +2 经验精准升级（1阶0->2阶1）且培养舱支持指定 +1 阶")

	# 7. 芯片 4 选 1 付费重随 + 20G 跳过补偿 + MapEventOverlay mutator 芯片修复
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 7777)
	RunData.gold = 100; RunData.pending_level_ups = 3
	var c0 := LevelUpChipHelper.get_reroll_cost(RunData)
	var rr1 := LevelUpChipHelper.try_reroll(RunData)
	var c1 := LevelUpChipHelper.get_reroll_cost(RunData)
	var rr2 := LevelUpChipHelper.try_reroll(RunData)
	var mut_sample := BuildArchetypeService.BUILD_CHIPS[0].duplicate(true); mut_sample["kind"] = "mutator"
	LevelUpChipHelper.apply_picked_chip(RunData, mut_sample)
	var c_reset := LevelUpChipHelper.get_reroll_cost(RunData)
	var g_pre_skip := RunData.gold
	LevelUpChipHelper.skip_chip(RunData)
	var ev_ov := MapEventOverlay.new(); add_child(ev_ov); await get_tree().process_frame
	ev_ov.open_event(rest_ev); ev_ov._show_outcome_summary("ok")
	var has_act_bar := ev_ov._panel.get_node_or_null("ChipActionBar") != null
	ev_ov.queue_free(); await get_tree().process_frame
	_ok(c0 == 15 and rr1 and c1 == 25 and rr2 and RunData.gold == g_pre_skip + 20
		and int(RunData.run_upgrades.get("chip_butter_coat", 0)) == 1 and c_reset == 15 and RunData.pending_level_ups == 1 and has_act_bar,
		"P1-7: 芯片重随阶梯扣费/选后重置、跳过补偿 +20G，且事件弹窗统一支持变异芯片与重随跳过")

	RunData.reset_run()


# =============================================================================
# P2: 构筑质变最小闭环专项验收
# =============================================================================

func _suite_p2_features() -> void:
	print("\n---------- P2 构筑质变最小闭环 ----------")
	# 1. 大脑与流派专精独立（Act I 中途觉醒，无默认 barrage 偏置）
	RunData.start_brain_run("ocd", ["sunflower", "wallnut"], "day_frontyard", "normal", 8801)
	var pre_det := BuildArchetypeService.detect_archetype(RunData)
	var pre_prof := BuildArchetypeService.get_active_profile(RunData)
	RunData.start_brain_run("ocd", ["snow_pea", "ice_shroom"], "day_frontyard", "normal", 8802)
	var ctrl_det := BuildArchetypeService.detect_archetype(RunData)
	var layers1 := RunData.ensure_map_initialized()
	RunData.select_pending_node(layers1[2][0] as MapNode)
	TowerActConfig.finalize_battle_settlement(RunData, 5, 100)
	var pend_ok := RunModifierHelper.is_specialty_pending(RunData)
	RunModifierHelper.set_specialty_id(RunData, "ash")
	var ash_prof := BuildArchetypeService.get_active_profile(RunData)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard", "normal", 1)
	var legacy_prof := BuildArchetypeService.get_active_profile(RunData)
	RunSaveService.load_into_run_data(RunData)
	_ok(str(pre_det["primary_id"]) != "barrage" and is_equal_approx(float(pre_prof["extra_shot_chance"]), 0.0)
		and str(ctrl_det["primary_id"]) == "control" and pend_ok and float(ash_prof["ash_cdr_pct"]) > 0.1
		and not RunModifierHelper.is_specialty_pending(RunData) and RunModifierHelper.get_specialty_id(RunData) == "ash"
		and float(legacy_prof["extra_shot_chance"]) > 0.1,
		"P2-1: 大脑与专精正交（无默认barrage偏置），Act I 中途觉醒并完整存档")

	# 2. 6 标签补齐与菌菇/生态/承载羁绊
	var p_mush := 0; var p_car := 0; var p_sup := 0; var p_har := 0
	for pid in DataRegistry.get_all_plant_ids():
		var pd := DataRegistry.get_plant(str(pid))
		if "mushroom" in pd.tags: p_mush += 1
		if "carrier" in pd.tags: p_car += 1
		if "support" in pd.tags: p_sup += 1
		if "hardy" in pd.tags: p_har += 1
	var i_cnt := {"mushroom": 0, "support": 0, "carrier": 0, "hardy": 0, "aquatic": 0, "homing": 0}
	for it in DataRegistry.get_all_items():
		for tg in i_cnt.keys():
			if tg in it.synergy_tags: i_cnt[tg] = int(i_cnt[tg]) + 1
	_ok(p_mush >= 7 and p_car >= 3 and p_sup >= 8 and p_har >= 7
		and int(i_cnt["mushroom"]) >= 3 and int(i_cnt["support"]) >= 6 and int(i_cnt["carrier"]) >= 2
		and int(i_cnt["hardy"]) >= 4 and int(i_cnt["aquatic"]) >= 2 and int(i_cnt["homing"]) >= 2,
		"P2-2a: 植物与饰品 6 类新标签来源已全部补齐")

	RunData.start_brain_run("ocd", ["puff_shroom", "fume_shroom", "sun_shroom", "umbrella_leaf", "garlic", "torchwood", "pumpkin", "lily_pad", "flower_pot"], "day_frontyard", "normal", 8803)
	RunData.card_slots = 12
	var full_lo: Array[String] = []
	for ds in RunData.deck: full_lo.append(str((ds as Dictionary)["plant_id"]))
	RunData.set_battle_loadout(full_lo)
	RunData.add_item("spore_censer"); RunData.add_item("bastion_plate"); RunData.add_item("iron_pot")
	var syn_ext := StatPipeline.get_tag_synergy_bonuses(RunData.deck, RunData.owned_items)
	var syn_lbl := " ".join(syn_ext.get("labels", []))
	RunModifierHelper.set_mod(RunData, "forced_night", true)
	var mush_cd_night := ExtendedSynergyHelper.get_card_cooldown_mult(DataRegistry.get_plant("puff_shroom"), RunData)
	var eco_half := ExtendedSynergyHelper.get_eco_damage_mult(RunData)
	RunData.ensure_map_initialized()
	var gm_syn := await _spawn_game() as GameManager
	var sun_death_ok := false; var car_stun_ok := false
	if gm_syn != null:
		gm_syn.current_sun = 100
		var sun_s0 := gm_syn.current_sun
		var mp_s: PackedScene = load("res://scenes/plants/puff_shroom.tscn")
		var pp := mp_s.instantiate() as PlantBase
		pp.setup(DataRegistry.get_plant("puff_shroom"), 1, 0, 0)
		gm_syn.add_child(pp); pp.position = Vector2(520, 300)
		pp._suppress_combat_death = true; pp.die()
		var sun_after_eco := gm_syn.current_sun
		var pp2 := mp_s.instantiate() as PlantBase
		pp2.setup(DataRegistry.get_plant("puff_shroom"), 1, 0, 0)
		gm_syn.add_child(pp2); pp2.position = Vector2(520, 300)
		pp2.die()
		sun_death_ok = (sun_after_eco == sun_s0) and (gm_syn.current_sun == sun_s0 + 5)

		var zb_car := (load("res://scenes/zombies/basic.tscn") as PackedScene).instantiate() as ZombieBase
		zb_car.zombie_data = DataRegistry.get_zombie("basic"); zb_car.position = Vector2(600, 300)
		gm_syn.add_child(zb_car)
		var pmk := (load("res://scenes/plants/pumpkin.tscn") as PackedScene).instantiate() as PlantBase
		pmk.setup(DataRegistry.get_plant("pumpkin"), 1, 0, 0); gm_syn.add_child(pmk); pmk.position = Vector2(560, 300)
		pmk.die()
		car_stun_ok = zb_car.is_stunned and zb_car.position.x > 610.0
		await _free_game(gm_syn)
	_ok(("菌菇(" in syn_lbl) and ("生态(" in syn_lbl) and ("承载(" in syn_lbl)
		and is_equal_approx(mush_cd_night, 0.80) and is_equal_approx(eco_half, 0.50) and sun_death_ok and car_stun_ok,
		"P2-2b: 菌菇/生态/承载羁绊生效（夜CD减20%/亡+5☀/环境伤减半/破壳震退定身）",
		"lbl=%s cd=%.2f eco=%.2f sun=%s car=%s" % [syn_lbl, mush_cd_night, eco_half, str(sun_death_ok), str(car_stun_ok)])

	# 3. 3 组双核共振与 ICD/Boss 上限保护
	RunData.start_brain_run("ocd", ["wallnut", "tall_nut", "snow_pea", "ice_shroom", "peashooter", "repeater", "cherry_bomb", "jalapeno"], "day_frontyard", "normal", 8804)
	RunData.ensure_map_initialized()
	var duo_chips := ShopService.roll_level_up_choices(4, 3, 2)
	var mut_n := 0
	for dc in duo_chips:
		if str(dc.get("kind", "")) in ["mutator", "duo"]: mut_n += 1
	RunModifierHelper.add_duo(RunData, "duo_garlic_vortex")
	RunModifierHelper.add_duo(RunData, "duo_prism_refract")
	RunModifierHelper.add_duo(RunData, "duo_thermal_shock")
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brain_run("ocd", ["sunflower"], "day_frontyard", "normal", 1)
	RunSaveService.load_into_run_data(RunData)
	var duo_saved_ok := RunModifierHelper.has_duo(RunData, "duo_garlic_vortex") and RunModifierHelper.has_duo(RunData, "duo_thermal_shock")
	var gm_duo := await _spawn_game() as GameManager
	var gv_ok := false; var pr_ok := false; var ts_ok := false
	if gm_duo != null:
		var zps := load("res://scenes/zombies/bucket.tscn") as PackedScene
		var zb1 := zps.instantiate() as ZombieBase; zb1.zombie_data = DataRegistry.get_zombie("bucket")
		zb1.position = Vector2(760, 260); zb1.row = 1; gm_duo.add_child(zb1)
		DuoSynergyService.on_garlic_divert(zb1, gm_duo)
		gv_ok = zb1.is_stunned and int(zb1.get_meta("garlic_vuln_until", 0)) > BattleClock.now_ms() and is_equal_approx(float(zb1.get_meta("garlic_vuln_mult", 1.0)), 1.25)

		var zb2 := zps.instantiate() as ZombieBase; zb2.zombie_data = DataRegistry.get_zombie("bucket")
		zb2.position = Vector2(790, 360); zb2.row = 2; gm_duo.add_child(zb2)
		var dummy_proj := ProjectileBase.new(); gm_duo.add_child(dummy_proj)
		var hp2_before := zb2.current_armor_health + zb2.current_health
		DuoSynergyService.on_projectile_hit(dummy_proj, zb1, 100.0, true)
		pr_ok = (zb2.current_armor_health + zb2.current_health) < hp2_before - 40.0

		var zb_boss := zps.instantiate() as ZombieBase; zb_boss.is_boss = true; zb_boss.zombie_data = DataRegistry.get_zombie("bucket")
		zb_boss.custom_hp_mult = 100.0; zb_boss.position = Vector2(770, 260); zb_boss.row = 1; gm_duo.add_child(zb_boss)
		zb_boss.apply_slow(0.5, 4.0)
		var cherry := (load("res://scenes/plants/cherry_bomb.tscn") as PackedScene).instantiate() as PlantBase
		cherry.setup(DataRegistry.get_plant("cherry_bomb"), 1, 0, 0); cherry.position = Vector2(760, 260); gm_duo.add_child(cherry)
		var b_pre := zb_boss.current_armor_health + zb_boss.current_health
		DuoSynergyService.on_ash_detonate(cherry, gm_duo, "area", 180.0)
		var b_dmg1 := b_pre - (zb_boss.current_armor_health + zb_boss.current_health)
		DuoSynergyService.on_ash_detonate(cherry, gm_duo, "area", 180.0)
		var b_dmg2 := (b_pre - b_dmg1) - (zb_boss.current_armor_health + zb_boss.current_health)
		var cc_cap := 1200.0 * BuildCombatEngine.get_cc_damage_mult(zb_boss, false) + 5.0
		ts_ok = b_dmg1 >= 1000.0 and b_dmg1 <= cc_cap and is_equal_approx(b_dmg2, 0.0)
		await _free_game(gm_duo)
	_ok(mut_n >= 2 and duo_saved_ok and gv_ok and pr_ok and ts_ok,
		"P2-3: 3 组双核共振与芯片兼容、Boss<=1200上限及 4s 单目标 ICD 正常",
		"mut=%d saved=%s gv=%s pr=%s ts=%s" % [mut_n, str(duo_saved_ok), str(gv_ok), str(pr_ok), str(ts_ok)])

	# 4. 3 条单卡铭文与存档/升阶持久化
	RunData.start_brain_run("ocd", ["peashooter", "melon_pult", "wallnut"], "day_frontyard", "normal", 8805)
	RunData.ensure_map_initialized()
	CardInscriptionService.apply_to_slot(RunData, 0, "vanguard", 0)
	CardInscriptionService.apply_to_slot(RunData, 0, "sniper", 0)
	CardInscriptionService.apply_to_slot(RunData, 1, "sniper", 0)
	CardInscriptionService.apply_to_slot(RunData, 2, "martyr", 0)
	RunData.add_plant_card("peashooter", 2, true)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brain_run("ocd", ["sunflower"], "day_frontyard", "normal", 1)
	RunSaveService.load_into_run_data(RunData)
	var ins_persist := str((RunData.deck[0] as Dictionary).get("inscription", "")) == "sniper" and str((RunData.deck[2] as Dictionary).get("inscription", "")) == "martyr"
	var gm_ins := await _spawn_game() as GameManager
	var vg_ok := false; var sn_ok := false; var mt_ok := false
	if gm_ins != null:
		var p_vg := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		p_vg.inscription = "vanguard"; p_vg.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0); gm_ins.add_child(p_vg)
		p_vg.grid_pos = Vector2i(2, 0); var dmg_back := p_vg.get_effective_stat("attack_damage")
		p_vg.grid_pos = Vector2i(6, 0); var dmg_front := p_vg.get_effective_stat("attack_damage")
		vg_ok = dmg_front > dmg_back * 1.30

		var p_sn := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		p_sn.inscription = "sniper"; p_sn.grid_pos = Vector2i(0, 0); gm_ins.add_child(p_sn)
		var pr_str := ProjectileBase.new(); pr_str.damage = 20.0; gm_ins.add_child(pr_str)
		CardInscriptionService.apply_to_projectile(p_sn, pr_str)
		var pr_lob := ProjectileBase.new(); pr_lob.is_lobbed = true; pr_lob.damage = 100.0; gm_ins.add_child(pr_lob)
		CardInscriptionService.apply_to_projectile(p_sn, pr_lob)
		sn_ok = is_equal_approx(float(pr_str.get_meta("bonus_crit", 0.0)), 0.12) and pr_str.pierce_remaining == 1 and pr_str.pierce_damage_mult <= 0.651 and pr_lob.damage > 111.0

		var z_mt := (load("res://scenes/zombies/bucket.tscn") as PackedScene).instantiate() as ZombieBase
		z_mt.zombie_data = DataRegistry.get_zombie("bucket"); z_mt.position = Vector2(540, 300); gm_ins.add_child(z_mt)
		var ehp_eco0 := z_mt.current_armor_health + z_mt.current_health
		var p_mt_eco := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
		p_mt_eco.inscription = "martyr"; p_mt_eco.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0); p_mt_eco.position = Vector2(520, 300); gm_ins.add_child(p_mt_eco)
		p_mt_eco._suppress_combat_death = true; p_mt_eco.die()
		var no_eco_martyr := is_equal_approx(ehp_eco0, z_mt.current_armor_health + z_mt.current_health)
		var ehp0 := z_mt.current_armor_health + z_mt.current_health
		var p_mt := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
		p_mt.inscription = "martyr"; p_mt.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0); p_mt.position = Vector2(520, 300); gm_ins.add_child(p_mt)
		p_mt.die()
		mt_ok = no_eco_martyr and (ehp0 - (z_mt.current_armor_health + z_mt.current_health)) >= 119.0
		await _free_game(gm_ins)
	_ok(ins_persist and vg_ok and sn_ok and mt_ok,
		"P2-4: 前哨/狙击/殉爆铭文单株互斥、升阶与存档持久化及局内生效正常")

	# 5. 3 件代价型 Boss 圣物与替代代价边界
	_ok(TowerActConfig.BOSS_RELICS.size() >= 16, "P2-5a: Boss 圣物池扩充至 >= 16 件")
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 8806)
	RunData.ensure_map_initialized()
	var r_picks := TowerActConfig.roll_boss_relic_choices([], 3, RunRngService.derive_rng(8806, "r_t", 1))
	var has_drawback := r_picks.any(func(r: Dictionary) -> bool: return str(r.get("category", "")) == "drawback")
	RunData.apply_boss_relic("relic_burn_bridges")
	RunData.repair_all_mowers()
	RunData.advance_to_next_act()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunSaveService.load_into_run_data(RunData)
	var rem_after_act := RunModifierHelper.get_removed_mower_rows(RunData)
	RunData.apply_boss_relic("relic_overfertilize")
	var rest_dis := MapEventService.get_rest_event(RunData)
	var dis_flag := bool((rest_dis["choices"] as Array)[0].get("disabled", false))
	RunData.run_lives = 2
	var heal_msg := str(MapEventService.apply_choice(RunData, rest_dis, 0).get("summary", ""))
	var lives_after_rest := RunData.run_lives
	RunData.apply_boss_relic("relic_eternal_night")
	var cd_night := StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "cooldown_time", 1)
	var gm_en := await _spawn_game() as GameManager
	var night_ok := false
	if gm_en != null:
		night_ok = is_equal_approx(gm_en.sky_sun_interval, 0.0) and gm_en.environment_controller.time_of_day == "night" and (1 in rem_after_act) and (3 in rem_after_act)
		await _free_game(gm_en)

	RunData.start_brain_run("warlord", ["snow_pea", "spikeweed", "wallnut"], "day_frontyard", "normal", 8807)
	var p_pre := EconomyService.get_plant_offer_price(DataRegistry.get_plant("peashooter"), 1, 1)
	RunData.apply_boss_relic("relic_eternal_night")
	var p_post := EconomyService.get_plant_offer_price(DataRegistry.get_plant("peashooter"), 1, 1)
	_ok(has_drawback and dis_flag and lives_after_rest == 2 and ("过度施肥" in heal_msg) and night_ok
		and cd_night < DataRegistry.get_plant("peashooter").cooldown_time * 0.80
		and not RunModifierHelper.is_forced_night(RunData) and RunModifierHelper.get_max_lives(RunData) == 4 and p_post > p_pre,
		"P2-5b: 破釜沉舟/过度施肥/永夜怀表代价生效，且对以战养战大脑正确切换替代代价",
		"db=%s dis=%s lives=%d night=%s cd=%.2f fn=%s maxhp=%d p=%d->%d" % [str(has_drawback), str(dis_flag), lives_after_rest, str(night_ok), cd_night, str(RunModifierHelper.is_forced_night(RunData)), RunModifierHelper.get_max_lives(RunData), p_pre, p_post])

	# 6. 开局随机草案与大脑规则适配
	var wl_pool := StarterDraftService.build_draft_pool("warlord", "normal", DataRegistry, RunRngService.derive_rng(555, "wl", 0))
	var wl_no_prod := true
	for pid in wl_pool:
		if "producer" in DataRegistry.get_plant(pid).tags: wl_no_prod = false
	var ocd_pool_a := StarterDraftService.build_draft_pool("ocd", "normal", DataRegistry, RunRngService.derive_rng(2026, "ocd", 0))
	var ocd_pool_b := StarterDraftService.build_draft_pool("ocd", "normal", DataRegistry, RunRngService.derive_rng(2026, "ocd", 0))
	var ocd_has_prod := false; var upg_base_ok := true
	for pid in ocd_pool_a:
		var pd_o := DataRegistry.get_plant(pid)
		if pd_o != null and ("producer" in pd_o.tags): ocd_has_prod = true
		if pd_o != null and pd_o.upgrade_from != "" and not (pd_o.upgrade_from in ocd_pool_a): upg_base_ok = false
	var mono_pool := StarterDraftService.build_draft_pool("monochrome", "normal", DataRegistry, RunRngService.derive_rng(2027, "mono", 0))
	var mono_pick := mono_pool[0] if not mono_pool.is_empty() else "peashooter"
	var mono_dup_ok := bool(StarterShopService.can_buy_starter_plant("monochrome", "normal", [mono_pick], mono_pick, DataRegistry.get_plant(mono_pick), DataRegistry)["ok"])
	var hs_d := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	add_child(hs_d); await get_tree().process_frame
	var full_default_ok := not hs_d.draft_mode and hs_d._pool_grid.get_child_count() >= 35
	hs_d.set_draft_mode(true)
	var draft_toggle_ok := hs_d.draft_mode and hs_d._pool_grid.get_child_count() <= 20
	hs_d.queue_free(); await get_tree().process_frame
	_ok(wl_no_prod and wl_pool.size() >= 10 and ocd_pool_a == ocd_pool_b and ocd_has_prod and upg_base_ok and mono_dup_ok and full_default_ok and draft_toggle_ok,
		"P2-6: 开局默认全池选卡，草案池适配大脑禁区（禁warlord产阳/允许monochrome重选/含紫卡底卡）且同种子一致")

	# 7. P2 商店权重温和收敛且保持 12 卡槽
	RunData.start_brain_run("ocd", ["sunflower", "snow_pea", "ice_shroom"], "day_frontyard", "normal", 8808)
	var non_core := 0
	var core_ctrl := BuildArchetypeService.ARCHETYPES["control"]["core_plants"] as Array
	for ri in range(40):
		for o in ShopService.roll_shop_offers(11, "day_frontyard", 5, 1.0, RunRngService.derive_rng(8808, "p2_shop", ri)):
			if str(o.get("kind", "")) == "plant" and not (str(o.get("plant_id", "")) in core_ctrl):
				non_core += 1
	_ok(LoadoutService.MAX_CARD_SLOTS == 12 and non_core >= 15,
		"P2-7: 维持 12 卡槽上限不变，调整核心权重后保留充足转阵植物供给 (%d non-core)" % non_core)

	RunSaveService.clear_save()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	await _suite_p3_features()


func _suite_p3_features() -> void:
	print("\n---------- N. P3 长期复玩目标 ----------")
	if FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))

	# 1. 挑战默认解锁边界（未通关前锁定 ch_iron_road）
	var def_ch_ok := MetaProgressionService.is_challenge_unlocked("ch_night_watch") and MetaProgressionService.is_challenge_unlocked("ch_minimal_deck") and not MetaProgressionService.is_challenge_unlocked("ch_iron_road")
	_ok(def_ch_ok, "P3-6a: 默认解锁2套挑战种子，需要成就前置的挑战正确锁定")

	# 2. A0 默认兼容性基准（未开进阶保持 P0-P2 行为）
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9101)
	var a0_ok := AscensionConfig.get_extra_elites(RunData) == 0 and AscensionConfig.has_free_shop_reroll(RunData) and EconomyService.get_heal_life_cost(RunData) == 45 and AscensionConfig.get_rest_heal_amount(RunData) == 2 and AscensionConfig.adjust_prep_delay(0.0, 0, RunData) == 0.0
	_ok(a0_ok, "P3-3a: A0 默认不改变精英数量、商店免刷、回血价格、休整回复与 0s 准备延迟")

	# 3. 便利贴印章 + 成就零数值解锁 + 进阶解锁递进
	RunData.ensure_map_initialized()
	SaveService.record_run(true)
	var s1 := MetaProgressionService.get_brain_stamps("ocd")
	var asc1_unl := MetaProgressionService.get_unlocked_ascension()
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "hard", 9102)
	AscensionConfig.apply_run_start(RunData, 1)
	RunData.ensure_map_initialized()
	SaveService.record_run(true)
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "nightmare", 9103)
	AscensionConfig.apply_run_start(RunData, 5)
	RunData.ensure_map_initialized()
	RunModifierHelper.add_duo(RunData, "duo_garlic_vortex")
	CardInscriptionService.apply_to_slot(RunData, 0, "vanguard", 0)
	RunData.apply_boss_relic("relic_burn_bridges")
	RunMetaHelper.mark_chain_completed(RunData, "mystery_seed")
	SaveService.record_run(true)
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9104)
	RunModifierHelper.set_mod(RunData, "mode_id", "challenge")
	RunModifierHelper.set_mod(RunData, "challenge_id", "ch_night_watch")
	SaveService.record_run(true)
	var s_all := MetaProgressionService.get_brain_stamps("ocd")
	var stamps_ok := ("normal" in s1) and asc1_unl == 1 and ("normal" in s_all) and ("hard" in s_all) and ("nightmare" in s_all) and ("asc1" in s_all) and ("asc5" in s_all) and ("special" in s_all) and MetaProgressionService.get_unlocked_ascension() == 6
	_ok(stamps_ok, "P3-1: 6格大脑便利贴印章（标/难/噩/A1/A5/特）准确记录并持久化，进阶解锁递增", "stamps=%s asc=%d" % [str(s_all), MetaProgressionService.get_unlocked_ascension()])

	var zero_stat_ok := true
	for a in AchievementCatalog.get_all():
		if a.has("stat_mods") or a.has("damage_pct") or not (str(a.get("unlock_kind", "")) in ["challenge", "cosmetic", "badge"]):
			zero_stat_ok = false
	var ach_ok := zero_stat_ok and MetaProgressionService.is_challenge_unlocked("ch_iron_road") and MetaProgressionService.is_challenge_unlocked("ch_elite_hunt") and MetaProgressionService.is_challenge_unlocked("ch_chaos_draft") and MetaProgressionService.get_active_note_frame() == "frame_crown"
	var pending_slips := MetaProgressionService.consume_pending_unlocks(RunData)
	RunMetaHelper.set_newly_unlocked(RunData, ["first_clear"])
	RunData.last_run_victory = true
	var go_ui := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	add_child(go_ui); await get_tree().process_frame
	var slip_ok := is_instance_valid(go_ui.get_node_or_null("UnlockSlipLayer"))
	go_ui.queue_free(); await get_tree().process_frame
	_ok(ach_ok and not pending_slips.is_empty() and slip_ok and MetaProgressionService.is_achievement_unlocked("first_inscription"),
		"P3-2: 13项零数值肝度成就正确解锁挑战与外观，终局界面正常弹出解锁纸条",
		"ach=%s pending=%s slip=%s" % [str(ach_ok), str(pending_slips), str(slip_ok)])

	# 4. 5 级结构性进阶 (A1-A5)
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9201)
	AscensionConfig.apply_run_start(RunData, 5)
	var a5_layers := MapGenerator.generate_run_map("day_frontyard", 9201, "normal", 1, RunMetaHelper.build_map_gen_opts(RunData))
	var a5_elites := 0
	var a5_boss_entries := 0
	for l_v in a5_layers:
		for mn_v in (l_v as Array):
			var mn := mn_v as MapNode
			if mn.node_type == MapNode.NodeType.ELITE: a5_elites += 1
			elif mn.node_type == MapNode.NodeType.BOSS: a5_boss_entries = mn.spawn_entries.size()
	var a5_ok := a5_elites >= 2 and AscensionConfig.adjust_prep_delay(5.8, 0, RunData) == 4.8 and not AscensionConfig.has_free_shop_reroll(RunData) and EconomyService.get_heal_life_cost(RunData) == 55 and RunModifierHelper.get_max_lives(RunData) == 4 and AscensionConfig.get_rest_heal_amount(RunData) == 1 and (0 in RunData.damaged_mower_rows) and a5_boss_entries >= 6
	_ok(a5_ok, "P3-3b: A1~A5 结构性进阶生效（精英>=2 / 准备-1s / 无免刷+20%费 / 命-1双护卫 / 休整+1与损车）", "el=%d hp=%d rest=%d mow=%s" % [a5_elites, RunModifierHelper.get_max_lives(RunData), AscensionConfig.get_rest_heal_amount(RunData), str(RunData.damaged_mower_rows)])

	# 5. 每幕多 Boss（已移除入幕公示横幅）与多精英
	var boss_vars := {1: {}, 2: {}, 3: {}}
	var elite_vars: Dictionary = {}
	var elite_mech_ok := true
	for si in range(36):
		for act_i in [1, 2, 3]:
			var m_layers := MapGenerator.generate_run_map("day_frontyard", 9300 + si * 7 + act_i, "normal", act_i, {})
			for lv in m_layers:
				for mn_v in (lv as Array):
					var mn := mn_v as MapNode
					if mn.is_act_boss():
						boss_vars[act_i][str(mn.wave_mod.get("boss_variant_id", ""))] = true
					elif mn.node_type == MapNode.NodeType.ELITE:
						elite_vars[str(mn.wave_mod.get("elite_variant_id", ""))] = true
						if EncounterSquadCatalog.get_mechanic_tags_for_entries(mn.spawn_entries).size() > 2:
							elite_mech_ok = false
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 9401)
	var ls_ui := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	get_tree().root.add_child(ls_ui); await get_tree().process_frame; await get_tree().process_frame
	var boss_node := (ls_ui.map_data[ls_ui.map_data.size() - 1] as Array)[0] as MapNode
	ls_ui.inspector_panel.inspect_node(boss_node, false, true)
	var ann_n := ls_ui.get_node_or_null("ActBossAnnouncement")
	var boss_preview_ok := ann_n == null and (not ls_ui.inspector_panel.is_detail_unlocked()) and ls_ui.inspector_panel._launch_btn.disabled and ("前方【首领】" in ls_ui.inspector_panel._title_label.text)
	ls_ui.queue_free(); await get_tree().process_frame
	var z_boss := (load("res://scenes/zombies/zomboni.tscn") as PackedScene).instantiate() as ZombieBase
	z_boss.is_boss = true; z_boss.custom_hp_mult = 3.8; z_boss.position = Vector2(960, 320); add_child(z_boss)
	z_boss.setup(DataRegistry.get_zombie("zomboni"))
	var hp_pre := z_boss.current_health + z_boss.current_armor_health
	var spk := (load("res://scenes/plants/spikeweed.tscn") as PackedScene).instantiate() as PlantBase
	spk.position = Vector2(960, 320); add_child(spk)
	spk.setup(DataRegistry.get_plant("spikeweed"))
	ZombieSpecialTraits._puncture_zomboni(z_boss, spk)
	var zom_boss_ok := z_boss.is_active and (z_boss.current_health + z_boss.current_armor_health) < hp_pre * 0.90
	z_boss.queue_free(); spk.queue_free(); await get_tree().process_frame
	_ok(boss_vars[1].size() == 1 and boss_vars[2].size() == 1 and boss_vars[3].size() >= 1 and elite_vars.size() >= 2 and elite_mech_ok and boss_preview_ok and zom_boss_ok,
		"P3-4: 三幕分别1/1/2位专属贴图Boss+无入幕公示横幅+防剧透首领预告，多精英硬机制<=2，冰车Boss踩地刺不被秒杀",
		"b=%d/%d/%d el=%d mech=%s pv=%s zb=%s" % [boss_vars[1].size(), boss_vars[2].size(), boss_vars[3].size(), elite_vars.size(), str(elite_mech_ok), str(boss_preview_ok), str(zom_boss_ok)])

	# 6. 18 个事件 + 单局去重 + 条件分支 + 跨幕事件链
	var ev_cnt := MapEventChainHelper.get_all_events().size()
	var dedup_opts := {"used_events": [], "event_chains": {}}
	var seen_10: Dictionary = {}
	var ev_rng := RunRngService.derive_rng(9501, "ev", 1)
	for _ei in range(10): seen_10[MapEventChainHelper.pick_event_for_map_node(ev_rng, 1, dedup_opts)] = true
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 9502)
	var fc_locked := MapEventService.get_event_for_run("frozen_chest", RunData)
	var fc_dis_ok := bool((fc_locked["choices"][0] as Dictionary).get("disabled", false))
	RunData.add_plant_card("torchwood", 1, true); RunData.add_plant_card("magnet_shroom", 1, true); RunData.add_plant_card("puff_shroom", 1, true); RunData.add_plant_card("fume_shroom", 1, true)
	var fc_open := MapEventService.get_event_for_run("frozen_chest", RunData)
	var mw_open := MapEventService.get_event_for_run("mech_wreckage", RunData)
	var mg_open := MapEventService.get_event_for_run("moonlit_greenhouse", RunData)
	var cond_ok := fc_dis_ok and (not bool((fc_open["choices"][0] as Dictionary).get("disabled", false))) and (not bool((mw_open["choices"][0] as Dictionary).get("disabled", false))) and (not bool((mg_open["choices"][0] as Dictionary).get("disabled", false)))
	MapEventService.apply_choice(RunData, MapEventService.get_event("mystery_seed_1"), 0)
	var ch_st1 := int(RunMetaHelper.get_event_chains(RunData).get("mystery_seed", 0))
	var act2_evs := MapGenerator.generate_run_map("day_frontyard", 9503, "normal", 2, RunMetaHelper.build_map_gen_opts(RunData))
	var has_seed2 := false
	for lv in act2_evs:
		for mn_v in (lv as Array):
			if (mn_v as MapNode).event_id == "mystery_seed_2": has_seed2 = true
	MapEventService.apply_choice(RunData, MapEventService.get_event_for_run("mystery_seed_2", RunData), 0)
	var act3_evs := MapGenerator.generate_run_map("day_frontyard", 9504, "normal", 3, RunMetaHelper.build_map_gen_opts(RunData))
	var has_seed3 := false
	for lv in act3_evs:
		for mn_v in (lv as Array):
			if (mn_v as MapNode).event_id == "mystery_seed_3": has_seed3 = true
	MapEventChainHelper.apply_seed_bloom(RunData, 0)
	var chain_ok := ch_st1 == 1 and has_seed2 and has_seed3 and ("mystery_seed" in RunMetaHelper.get_completed_chains(RunData))
	_ok(ev_cnt >= 18 and seen_10.size() == 10 and cond_ok and chain_ok,
		"P3-5: 事件扩至>=18个、单局10抽零重复、阵容/标签条件解锁及神秘古种3幕跨幕链闭环",
		"cnt=%d u=%d cond=%s chain=%s" % [ev_cnt, seen_10.size(), str(cond_ok), str(chain_ok)])

	# 7. 挑战种子与每日挑战 + UI 冒烟
	ChallengeCatalog.start_challenge_run(RunData, "ch_minimal_deck", DataRegistry)
	RunData.add_card_slots(4)
	var ch_min_ok := RunData.card_slots == 5
	ChallengeCatalog.start_challenge_run(RunData, "ch_iron_road", DataRegistry)
	var ch_iron_ok := RunModifierHelper.get_removed_mower_rows(RunData).size() == 5 and RunModifierHelper.get_max_lives(RunData) == 6
	ChallengeCatalog.start_challenge_run(RunData, "ch_night_watch", DataRegistry)
	var ch_night_ok := RunModifierHelper.is_forced_night(RunData) and BrainTraitService.is_plant_banned(RunData, DataRegistry.get_plant("sunflower"))
	var d_a := ChallengeCatalog.get_daily_spec({"year": 2026, "month": 12, "day": 17}, DataRegistry)
	var d_b := ChallengeCatalog.get_daily_spec({"year": 2026, "month": 12, "day": 17}, DataRegistry)
	var d_c := ChallengeCatalog.get_daily_spec({"year": 2026, "month": 12, "day": 18}, DataRegistry)
	ChallengeCatalog.start_daily_run(RunData, {"year": 2026, "month": 12, "day": 17}, DataRegistry)
	SaveService.record_run(true)
	var d_rec := MetaProgressionService.get_daily_record("2026-12-17")
	_ok(ch_min_ok and ch_iron_ok and ch_night_ok and int(d_a["seed"]) == int(d_b["seed"]) and int(d_a["seed"]) != int(d_c["seed"]) and bool(d_rec.get("cleared", false)),
		"P3-6b: 挑战种子特殊规则与每日挑战日期确定性生成、战绩保存正常")

	var mm := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	add_child(mm); await get_tree().process_frame
	var mm_ok := mm.get_node_or_null("ChallengeButton") != null and mm.get_node_or_null("AchievementsButton") != null
	var ach_ov := AchievementsOverlay.open(mm)
	var ch_ov := ChallengeHubOverlay.open(mm)
	await get_tree().process_frame
	var ov_ok := is_instance_valid(ach_ov) and is_instance_valid(ch_ov)
	mm.queue_free(); await get_tree().process_frame
	_ok(mm_ok and ov_ok, "P3-UI: 主菜单挑战/成就入口及弹窗正常挂载且清理无泄漏")

	RunSaveService.clear_save()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()



func _suite_dlc_items_batch() -> void:
	var new_ids := ["anchor_amulet", "spore_bell", "lotus_cradle", "amber_lure", "lucky_dice", "hail_anvil"]
	var reg_ok := DataRegistry.get_all_items().size() >= 52
	for iid in new_ids:
		var it := DataRegistry.get_item(iid)
		if it == null or it.synergy_tags.size() != 2 or not ResourceLoader.exists(it.icon_path):
			reg_ok = false
			continue
		var tex := load(it.icon_path) as Texture2D
		if tex == null or tex.get_size() != Vector2(128, 128):
			reg_ok = false
	_ok(reg_ok, "DLC-Items-1: 6 件新饰品已注册(总计52件含3结局印记与2主动工具)、均含2个协同标签与128x128有效图标")

	RunData.start_brain_run("ocd", ["peashooter", "puff_shroom", "lily_pad", "pumpkin", "cattail", "starfruit"], "day_frontyard", "normal", 9901)
	for iid in new_ids:
		RunData.add_item(iid)
	RunData.ensure_map_initialized()
	BuildCombatEngine.reset_wave_counters()
	var gm := await _spawn_game() as GameManager
	if gm == null:
		_ok(false, "DLC-Items-2: 无法生成 GameManager")
		RunData.reset_run()
		return
	gm.grid_manager.apply_battle_map(load("res://resources/maps/pool_canal_5row.tres") as BattleMapData, {})

	var zb_scene := load("res://scenes/zombies/basic.tscn") as PackedScene
	var zb_w := zb_scene.instantiate() as ZombieBase
	zb_w.zombie_data = DataRegistry.get_zombie("basic")
	zb_w.position = gm.grid_manager.grid_to_world(2, 5)
	gm.add_child(zb_w)
	var zb_g := zb_scene.instantiate() as ZombieBase
	zb_g.zombie_data = DataRegistry.get_zombie("basic")
	zb_g.position = gm.grid_manager.grid_to_world(0, 5)
	gm.add_child(zb_g)
	var anchor_ok := is_equal_approx(DlcItemEffects.get_delay_resist_mult(), 0.5) and is_equal_approx(DlcItemEffects.get_anchor_vuln_mult(zb_w), 1.18) and is_equal_approx(DlcItemEffects.get_anchor_vuln_mult(zb_g), 1.0)
	_ok(anchor_ok, "DLC-Items-anchor: 延迟减半(0.5x)、水格易伤1.18x、草格1.0x",
		"delay=%.2f w=%.2f g=%.2f" % [DlcItemEffects.get_delay_resist_mult(), DlcItemEffects.get_anchor_vuln_mult(zb_w), DlcItemEffects.get_anchor_vuln_mult(zb_g)])
	zb_w.is_active = false; zb_w.remove_from_group("zombies"); zb_w.queue_free()
	zb_g.is_active = false; zb_g.remove_from_group("zombies"); zb_g.queue_free()

	var m_pd := DataRegistry.get_plant("puff_shroom")
	var m_scene := load("res://scenes/plants/puff_shroom.tscn") as PackedScene
	var mush_nodes: Array[PlantBase] = []
	for col in [1, 2, 3]:
		var mp := m_scene.instantiate() as PlantBase
		mp.setup(m_pd, 1, 0, 0)
		mp.position = gm.grid_manager.grid_to_world(0, col)
		gm.add_child(mp)
		gm.grid_manager.place_plant(mp, 0, col)
		mush_nodes.append(mp)
	gm.current_sun = 100
	DlcItemEffects.on_plant_placed(gm, mush_nodes[0], m_pd, gm.grid_manager.get_cell(0, 1))
	var s_first := gm.current_sun
	DlcItemEffects.on_plant_placed(gm, mush_nodes[1], m_pd, gm.grid_manager.get_cell(0, 2))
	var s_second := gm.current_sun
	var spore_crit := DlcItemEffects.get_spore_bell_crit_bonus()
	_ok(s_first == 125 and s_second == 125 and is_equal_approx(spore_crit, 0.03),
		"DLC-Items-spore: 首株菌菇返25☀且不重复，3株全队暴击+3%",
		"s1=%d s2=%d crit=%.3f" % [s_first, s_second, spore_crit])

	var lp_pd := DataRegistry.get_plant("lily_pad")
	var pea_pd := DataRegistry.get_plant("peashooter")
	var lp := (load("res://scenes/plants/lily_pad.tscn") as PackedScene).instantiate() as PlantBase
	lp.setup(lp_pd, 1, 0, 0)
	lp.position = gm.grid_manager.grid_to_world(2, 2)
	gm.add_child(lp)
	gm.grid_manager.place_plant(lp, 2, 2)
	var pea := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	pea.setup(pea_pd, 1, 0, 0)
	pea.position = gm.grid_manager.grid_to_world(2, 2)
	gm.add_child(pea)
	gm.grid_manager.place_plant(pea, 2, 2)
	gm.current_sun = 100
	DlcItemEffects.on_plant_placed(gm, lp, lp_pd, gm.grid_manager.get_cell(2, 2))
	var l_dmg := DlcItemEffects.get_lotus_cradle_mult(pea, "attack_damage")
	var l_cd := DlcItemEffects.get_lotus_cradle_mult(pea, "attack_cooldown")
	var l_self := DlcItemEffects.get_lotus_cradle_mult(lp, "attack_damage")
	_ok(is_equal_approx(l_dmg, 1.20) and is_equal_approx(l_cd, 1.0 / 1.12) and is_equal_approx(l_self, 1.0) and gm.current_sun == 110,
		"DLC-Items-lotus: 载体上植物伤1.20x/冷却(1/1.12)x，种下载体返+10☀",
		"dmg=%.2f cd=%.3f self=%.2f sun=%d" % [l_dmg, l_cd, l_self, gm.current_sun])

	var cat := (load("res://scenes/plants/cattail.tscn") as PackedScene).instantiate() as PlantBase
	cat.setup(DataRegistry.get_plant("cattail"), 1, 0, 0)
	gm.add_child(cat)
	var sf := (load("res://scenes/plants/starfruit.tscn") as PackedScene).instantiate() as PlantBase
	sf.setup(DataRegistry.get_plant("starfruit"), 1, 0, 0)
	gm.add_child(sf)
	var proj_c := Node2D.new(); gm.add_child(proj_c)
	var proj_s := Node2D.new(); gm.add_child(proj_s)
	DlcItemEffects.tag_projectile(cat, proj_c)
	DlcItemEffects.tag_projectile(sf, proj_s)
	var zb_l := zb_scene.instantiate() as ZombieBase
	zb_l.zombie_data = DataRegistry.get_zombie("basic")
	zb_l.position = gm.grid_manager.grid_to_world(0, 4)
	gm.add_child(zb_l)
	zb_l.current_health = 300.0
	var zb_r := zb_scene.instantiate() as ZombieBase
	zb_r.zombie_data = DataRegistry.get_zombie("basic")
	zb_r.position = gm.grid_manager.grid_to_world(0, 7)
	gm.add_child(zb_r)
	zb_r.current_health = 300.0
	var mult_l := DlcItemEffects.get_amber_lure_dmg_mult(proj_c, zb_l)
	var mult_r := DlcItemEffects.get_amber_lure_dmg_mult(proj_c, zb_r)
	var hp0 := zb_l.current_health
	var hit_proc := DlcItemEffects.on_projectile_hit(proj_c, zb_l, true, 0.0)
	_ok(bool(proj_c.get_meta("amber_lure_homing", false)) and bool(proj_s.get_meta("amber_lure_homing", false))
		and is_equal_approx(mult_l, 1.22) and is_equal_approx(mult_r, 1.0)
		and hit_proc and is_equal_approx(hp0 - zb_l.current_health, 30.0),
		"DLC-Items-amber: 追踪/杨桃打标、最左僵尸1.22x/右侧1.0x、暴击追加30穿刺伤",
		"ml=%.2f mr=%.2f proc=%s dh=%.1f" % [mult_l, mult_r, str(hit_proc), hp0 - zb_l.current_health])
	zb_l.is_active = false; zb_l.remove_from_group("zombies"); zb_l.queue_free()
	zb_r.is_active = false; zb_r.remove_from_group("zombies"); zb_r.queue_free()

	gm.current_sun = 100
	var g0 := RunData.gold
	var r6 := DlcItemEffects.on_wave_cleared(gm, RunData, 6)
	var r6_ok := int(r6.get("roll", 0)) == 6 and gm.current_sun == 150 and RunData.gold == g0 + 25 and not str(r6.get("picked", "")).is_empty()
	var spd0 := DlcItemEffects.get_lucky_dice_speed_bonus(RunData)
	DlcItemEffects.on_wave_cleared(gm, RunData, 5)
	var spd1 := DlcItemEffects.get_lucky_dice_speed_bonus(RunData)
	_ok(r6_ok and is_equal_approx(spd1, spd0 + 0.04),
		"DLC-Items-dice: 骰6得+50☀/+25G/随机+1EXP，骰5本幕全队攻速+4%",
		"r6=%s spd0=%.2f spd1=%.2f" % [str(r6_ok), spd0, spd1])

	var immune_ok := DlcItemEffects.is_hail_immune()
	var p_h := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p_h.setup(pea_pd, 1, 0, 0)
	p_h.position = gm.grid_manager.grid_to_world(1, 1)
	gm.add_child(p_h)
	gm.grid_manager.place_plant(p_h, 1, 1)
	var php0 := p_h.current_health
	WeatherStrikeHelper.drop_hail_impact(get_tree(), gm, gm.environment_controller.get("_fx"), Vector2i(1, 1))
	var no_hail_dmg := is_equal_approx(p_h.current_health, php0)
	BuildCombatEngine.reset_wave_counters()
	var zb_n := zb_scene.instantiate() as ZombieBase
	zb_n.zombie_data = DataRegistry.get_zombie("basic")
	zb_n.position = gm.grid_manager.grid_to_world(1, 3)
	gm.add_child(zb_n)
	zb_n.current_health = 300.0
	var nh0 := zb_n.current_health
	var trig1 := DlcItemEffects.on_plant_damaged(p_h, 150.0)
	var trig2 := DlcItemEffects.on_plant_damaged(p_h, 120.0)
	_ok(immune_ok and no_hail_dmg and (not trig1) and trig2 and is_equal_approx(nh0 - zb_n.current_health, 35.0) and zb_n.is_slowed,
		"DLC-Items-anvil: 免疫冰雹砸伤、累计250承伤召冰雹对最近僵尸35冰伤并减速",
		"imm=%s nohail=%s t1=%s t2=%s dh=%.1f slow=%s" % [str(immune_ok), str(no_hail_dmg), str(trig1), str(trig2), nh0 - zb_n.current_health, str(zb_n.is_slowed)])

	await _free_game(gm)
	await get_tree().process_frame
	BuildCombatEngine.reset_wave_counters()
	RunData.reset_run()


func _suite_six_ux_fixes() -> void:
	print("\n---------- 6 项体验与舞王僵尸分类回归 ----------")
	# #3 首次消息框补全 + 取消护卫卡片特性说明
	_ok(LeftHintToast.ZOMBIE_TIPS.has("dancing") and LeftHintToast.ZOMBIE_TIPS.has("disco_dancing") \
		and LeftHintToast.ZOMBIE_TIPS.has("polevault") and LeftHintToast.ZOMBIE_TIPS.has("newspaper") \
		and LeftHintToast.ZOMBIE_TIPS.has("catapult"), "LeftHintToast 覆盖舞王/迪斯科/撑杆/读报/投石车初次提示")
	var insp_u := MapNodeInspector.new()
	add_child(insp_u); await get_tree().process_frame
	insp_u._render_zombie_roster([{"id": "dancing", "name": "舞王僵尸", "trait_tag": "召唤伴舞", "is_boss": false}])
	var chip_lbl_cnt := 0
	for ch in insp_u._zombie_grid.get_child(0).get_children():
		if ch is Label: chip_lbl_cnt += 1
	_ok(chip_lbl_cnt == 1, "MapNodeInspector 僵尸卡片去掉冗余 trait_tag 仅保留名称")
	insp_u.queue_free()

	# #6 区分杰克逊舞王(dancing/backup_dancer)与迪斯科舞王(disco_dancing/disco_backup_dancer)
	var zd_j := DataRegistry.get_zombie("dancing")
	var zd_d := DataRegistry.get_zombie("disco_dancing")
	var zd_jb := DataRegistry.get_zombie("backup_dancer")
	var zd_db := DataRegistry.get_zombie("disco_backup_dancer")
	var df_j := ZombieVisualAssets.get_death_frames("dancing")
	var df_d := ZombieVisualAssets.get_death_frames("disco_dancing")
	_ok(zd_j != null and zd_d != null and zd_jb != null and zd_db != null \
		and df_j.has_animation("die") and df_j.has_animation("lost_head_walk") \
		and df_d.has_animation("die") and df_j != df_d \
		and str(ZombieVisualAssets.get_sprite_layout("dancing").get("head_part", "")) == "jackson_head.png",
		"杰克逊舞王与迪斯科舞王及各自伴舞独立注册且死亡图集完全分离")

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.deck.clear()
	for pid in ["potato_mine", "peashooter", "sunflower"]:
		RunData.add_plant_card(pid, 1, true)
	var g_u: GameManager = await _spawn_game() as GameManager
	if g_u == null:
		_ok(false, "6项回归场景创建失败"); return
	g_u.current_sun = 1000
	var grid_u := g_u.grid_manager
	var tac_u := g_u.tactical_controller

	# #1 土豆雷未出土可被手套移动并重置蓄能；破土后可手套移动并保留 is_armed 状态
	g_u.try_place_selected_at(Vector2i(1, 2), _deck_index("potato_mine"))
	var pm := grid_u.get_plant_at(2, 1) as PotatoMine
	pm.arm_timer = 3.2
	tac_u.glove_mode = true
	tac_u.handle_glove_click(Vector2i(1, 2))
	tac_u.handle_glove_click(Vector2i(2, 2))
	_ok(pm != null and grid_u.get_plant_at(2, 2) == pm and not pm.is_armed and pm.arm_timer >= pm.get_arm_duration() - 0.1,
		"未破土土豆雷可被禅境手套移动且重置蓄能")
	tac_u.glove_cd = 0.0
	pm._arm()
	tac_u.glove_mode = true
	tac_u.handle_glove_click(Vector2i(2, 2))
	var picked_armed := (tac_u.picked_plant == pm)
	tac_u.handle_glove_click(Vector2i(3, 2))
	_ok(picked_armed and grid_u.get_plant_at(2, 3) == pm and pm.is_armed \
		and pm.anim_sprite != null and String(pm.anim_sprite.animation) == "idle",
		"破土后土豆雷可用手套移动至新格并保留破土状态")

	# #2 天罚闪电特效可正常挂载并在时长内绘制
	var pre_ch := g_u.get_child_count()
	FeedbackFX.spawn_solar_bolt(g_u, grid_u.grid_to_world(2, 5))
	var bolt_added := g_u.get_child_count() > pre_ch
	_ok(bolt_added, "天罚闪电粒子柱特效成功挂载至战场")

	# #5 种植植物与拾取阳光不再产生 +N☀ / -N☀ 浮字标签
	var lbls_before := 0
	for ch in g_u.get_children():
		if ch is Label: lbls_before += 1
	g_u.try_place_selected_at(Vector2i(0, 1), _deck_index("sunflower"))
	var sun_ps := load("res://scenes/effects/sun.tscn") as PackedScene
	var sun_n := sun_ps.instantiate() as Sun
	sun_n.position = grid_u.grid_to_world(1, 2); g_u.add_child(sun_n)
	sun_n.collect()
	var lbls_after := 0
	for ch in g_u.get_children():
		if ch is Label: lbls_after += 1
	_ok(lbls_after == lbls_before, "种植植物与收集阳光均不生成消耗/收益浮动数值标签")

	# #6 两种舞王各自召唤对应伴舞
	var z_dj := (load("res://scenes/zombies/dancing.tscn") as PackedScene).instantiate() as ZombieBase
	z_dj.setup(zd_j); z_dj.row = 2; z_dj.position = grid_u.grid_to_world(2, 6); g_u.add_child(z_dj)
	var z_dd := (load("res://scenes/zombies/disco_dancing.tscn") as PackedScene).instantiate() as ZombieBase
	z_dd.setup(zd_d); z_dd.row = 3; z_dd.position = grid_u.grid_to_world(3, 6); g_u.add_child(z_dd)
	ZombieSpecialTraits._spawn_backup_dancers(z_dj)
	ZombieSpecialTraits._spawn_backup_dancers(z_dd)
	var got_jb := false; var got_db := false
	for ch in g_u.get_children():
		if ch is ZombieBase and (ch as ZombieBase).zombie_data != null:
			var cid := (ch as ZombieBase).zombie_data.zombie_id
			if cid == "backup_dancer": got_jb = true
			elif cid == "disco_backup_dancer": got_db = true
	_ok(got_jb and got_db, "杰克逊舞王召唤 backup_dancer，迪斯科舞王召唤 disco_backup_dancer")

	await _free_game(g_u)
	RunData.reset_run()


func _suite_hero_select_wizard() -> void:
	print("\n---------- 选卡两步向导与卡片层级测试 ----------")
	var bak_existed := FileAccess.file_exists(SaveService.SAVE_PATH)
	var bak_bytes := FileAccess.get_file_as_bytes(SaveService.SAVE_PATH) if bak_existed else PackedByteArray()
	if bak_existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))

	var all_medals_ok := true
	for did in BrainMedalHelper.DIFF_ORDER:
		var mp := BrainMedalHelper.get_medal_path(did)
		if mp == "" or VisualAssets.get_texture(mp) == null:
			all_medals_ok = false
	_ok(all_medals_ok, "四档难度奖章贴图 (casual/normal/hard/nightmare) 均存在并可加载")

	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	get_tree().root.add_child(hs); await get_tree().process_frame
	_ok(hs.current_step == 1 and hs.heroes_container.visible and not hs._pool_panel.visible \
		and not hs.summary_panel.visible and hs.start_run_button.text.contains("下一步"),
		"Step 1 默认展示大脑网格并隐藏植物池与冗余底栏")

	var cards_clean := not hs.brain_cards.is_empty()
	for bid in hs.brain_cards:
		var cb: Button = (hs.brain_cards[bid] as Dictionary).get("btn") as Button
		if cb == null or cb.get_node_or_null("BrainTitle") == null or cb.get_node_or_null("BrainTag") != null \
			or cb.get_node_or_null("SelectedCheck") != null or cb.get_node_or_null("StampSlot") == null \
			or cb.get_node_or_null("StampSlot/RoleWatermark") != null:
			cards_clean = false
	_ok(cards_clean, "大脑卡已移除小标题(BrainTag)、选中绿勾与灰圈水印，仅保留标题与纯奖章槽")

	var s1_hdr := hs.get_node_or_null("Step1GridHeader")
	var has_old_hdr := false
	if s1_hdr != null:
		for ch in s1_hdr.get_children():
			if ch is Label and (ch as Label).text == "选择大脑倾向":
				has_old_hdr = true
	_ok(s1_hdr != null and s1_hdr.get_node_or_null("BrainProgressBar") != null and not has_old_hdr,
		"顶栏已将“选择大脑倾向”替换为全局通关进度条")

	hs.set_step(2)
	await get_tree().process_frame
	_ok(hs.current_step == 2 and not hs.heroes_container.visible and hs._pool_panel.visible \
		and hs._slots_panel.visible and hs.back_button.text.contains("重选"),
		"Step 2 隐藏大脑网格并展开全宽植物商店与卡槽")

	var found_owned_sun := false
	for card in hs._pool_grid.get_children():
		var has_check := false
		var has_sun := false
		for ch in card.get_children():
			if ch is Panel and ch.name == "SunCostBar":
				var s_ico := ch.find_child("SunCostIcon", true, false) as TextureRect
				var s_lbl := ch.find_child("SunCostLabel", true, false) as Label
				if s_ico != null and s_ico.texture != null and s_lbl != null and not s_lbl.text.contains("☀"):
					has_sun = true
			elif ch is Panel:
				for sub in ch.get_children():
					if sub is Label and (sub as Label).text.contains("✓"):
						has_check = true
		if has_check and has_sun:
			found_owned_sun = true
			break
	_ok(found_owned_sun, "已购植物卡使用左上✓角标且同时保留底部原版阳光图标与消耗不被覆盖")

	hs.queue_free(); await get_tree().process_frame

	# 验证：高难奖章自动覆盖低难、羊皮纸印章、切换大脑不覆盖手动选中的难度
	RunData.start_brain_run("minimalist", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "hard", 20261222)
	SaveService.record_run(true)
	var eff_ok := BrainMedalHelper.get_effective_diff_medal("minimalist", "casual") == "hard" \
		and BrainMedalHelper.get_effective_diff_medal("minimalist", "normal") == "hard" \
		and BrainMedalHelper.get_effective_diff_medal("minimalist", "hard") == "hard" \
		and BrainMedalHelper.get_effective_diff_medal("minimalist", "nightmare") == ""
	_ok(eff_ok, "高难通关奖章向下覆盖低难度（困难覆盖休闲与标准，不覆盖噩梦）")

	var hs2 := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	get_tree().root.add_child(hs2); await get_tree().process_frame
	hs2._on_pick_brain("minimalist")
	var hard_tex := VisualAssets.get_texture(BrainMedalHelper.get_medal_path("hard"))
	var btns_ok := (hs2.diff_buttons["casual"] as Button).icon == hard_tex \
		and (hs2.diff_buttons["normal"] as Button).icon == hard_tex \
		and (hs2.diff_buttons["hard"] as Button).icon == hard_tex \
		and (hs2.diff_buttons["nightmare"] as Button).icon == null
	var min_card_btn := (hs2.brain_cards["minimalist"] as Dictionary).get("btn") as Button
	var seal_and_card_ok := hs2._detail_panel.get_node_or_null("HonorSeal") != null \
		and min_card_btn != null and min_card_btn.get_node_or_null("StampSlot/MedalIcon") != null
	_ok(btns_ok and seal_and_card_ok, "选中已通困难大脑时底栏低难按钮同步显示金葵花章，卡片与羊皮纸均显示荣誉徽章")

	hs2.selected_difficulty_id = "nightmare"
	hs2._on_pick_brain("tactician")
	var uncleared_ok := hs2.selected_difficulty_id == "nightmare" \
		and hs2._detail_panel.get_node_or_null("HonorSeal") == null \
		and (hs2.diff_buttons["casual"] as Button).icon == null \
		and (hs2.diff_buttons["normal"] as Button).icon == null \
		and (hs2.diff_buttons["hard"] as Button).icon == null \
		and (hs2.diff_buttons["nightmare"] as Button).icon == null
	_ok(uncleared_ok, "切换至未通关大脑时不覆盖手动选好的难度，且羊皮纸与底栏保持纯净留白")

	var entry_btn := hs2.difficulty_panel.get_node_or_null("DifficultyEntryButton") as Button
	var entry_ok := entry_btn != null and entry_btn.visible and not hs2.diff_desc_label.visible
	if entry_btn != null:
		entry_btn.pressed.emit()
	await get_tree().process_frame
	var diff_ov := hs2.get_node_or_null("DifficultySelectOverlay") as DifficultySelectOverlay
	var rows_ok := diff_ov != null
	if diff_ov != null:
		for did_k in BrainMedalHelper.DIFF_ORDER:
			var r_btn := diff_ov.find_child("TierRow_" + did_k, true, false) as Control
			if r_btn == null or r_btn.custom_minimum_size.y < 120.0:
				rows_ok = false
		hs2.selected_difficulty_id = "normal"
		diff_ov.preview_tier("nightmare")
		await get_tree().process_frame
		var nm_row := diff_ov.find_child("TierRow_nightmare", true, false) as Button
		var cbtn := diff_ov.find_child("ConfirmTierButton_nightmare", true, false) as Button
		var left_has_142 := false
		for lv in diff_ov._left_panel.find_children("*", "Label", true, false):
			if "142%" in (lv as Label).text:
				left_has_142 = true
		var preview_ok := nm_row != null and cbtn != null and diff_ov.preview_diff_id == "nightmare" and left_has_142 and hs2.selected_difficulty_id == "normal"
		if cbtn != null:
			cbtn.pressed.emit()
		await get_tree().process_frame
		var entry_sum := entry_btn.find_child("EntryDiffSummary", true, false) as Label if entry_btn != null else null
		var no_pills := hs2._detail_panel.find_child("PillsFlow", true, false) == null
		var confirm_ok := hs2.selected_difficulty_id == "nightmare" and hs2.get_node_or_null("DifficultySelectOverlay") == null and entry_sum != null and entry_sum.text == DifficultyConfig.get_tier_name("nightmare") and no_pills
		_ok(entry_ok and rows_ok and preview_ok and confirm_ok, "独立难度选择页入口条/4档预览联动左栏仪表盘/确认回填生效(去冗余tag且只显示难度名)",
			"entry=%s rows=%s prev=%s(142=%s) conf=%s txt=%s pills_gone=%s" % [str(entry_ok), str(rows_ok), str(preview_ok), str(left_has_142), str(confirm_ok), entry_sum.text if entry_sum != null else "null", str(no_pills)])
	else:
		_ok(false, "独立难度选择页入口条/4档预览联动左栏仪表盘/确认回填生效", "overlay missing")

	hs2.queue_free(); await get_tree().process_frame
	if bak_existed:
		var rf := FileAccess.open(SaveService.SAVE_PATH, FileAccess.WRITE)
		if rf != null:
			rf.store_buffer(bak_bytes)
			rf.close()
	elif FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))
	RunData.reset_run()


func _suite_map_ui_overhaul() -> void:
	print("\n---------- 地图界面视觉重构与按需预览测试 ----------")
	RunData.start_brain_run("ocd", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 20261219)
	RunData.add_item("sun_prism")
	var sample_relic_id := str((TowerActConfig.BOSS_RELICS[0] as Dictionary)["id"])
	RunData.boss_relics.append(sample_relic_id)
	RunData.ensure_map_initialized()
	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	get_tree().root.add_child(ls); await get_tree().process_frame; await get_tree().process_frame

	var no_nested_bars := ls.map_frame.get_node_or_null("TowerProgressBar") == null and ls.map_frame.get_node_or_null("MapBrainBanner") == null
	var no_old_filter := ls.map_frame.get_node_or_null("LegendBar") == null and ls.find_child("FilterCapsule", true, false) == null
	var dock := ls.map_frame.get_node_or_null("RunDock") as Panel
	var brain_slot := dock.find_child("BrainSquadSlot", true, false) as Button if dock != null else null
	var items_slot := dock.find_child("RelicsItemsSlot", true, false) as Button if dock != null else null
	var plants_slot := dock.find_child("PlantsSquadSlot", true, false) as Button if dock != null else null
	var has_chrome := ls.header_panel.get_node_or_null("ActDotsPill") != null and ls.header_panel.get_node_or_null("BrainHoverBadge") == null and ls.header_panel.get_node_or_null("LevelExpPill") != null and dock != null and brain_slot != null and items_slot != null and plants_slot != null
	var brain_icons_only := brain_slot != null and brain_slot.find_child("BrainIconFrame", true, false) != null and brain_slot.find_child("DifficultyIconFrame", true, false) != null and brain_slot.find_children("*", "Label", true, false).is_empty()
	var plant_cnt_lbl := plants_slot.find_child("PlantCountLabel", true, false) as Label if plants_slot != null else null
	var plants_no_cards := plants_slot != null and plant_cnt_lbl != null and plant_cnt_lbl.text == str(RunData.deck.size()) and plants_slot.find_children("*", "TextureRect", true, false).is_empty()
	RunData.brain_cells = 70
	ls._refresh_status_and_save()
	var exp_pill := ls.header_panel.get_node_or_null("LevelExpPill") as Panel
	var exp_fill := exp_pill.find_child("ExpBarFill", true, false) as Panel if exp_pill != null else null
	var exp_bar_ok := exp_fill != null and exp_fill.visible and exp_fill.size.x > 0.0
	_ok(no_nested_bars and no_old_filter and has_chrome and brain_icons_only and plants_no_cards and exp_bar_ok and ls.map_container.size.y >= 540.0,
		"顶栏去冗余分队并显示经验条，底部栏分队/难度仅图标且植物仅显数量",
		"chrome=%s bi=%s pnc=%s exp=%s" % [str(has_chrome), str(brain_icons_only), str(plants_no_cards), str(exp_bar_ok)])

	var dock_ov_ok := false
	dock = ls.map_frame.get_node_or_null("RunDock") as Panel
	brain_slot = dock.find_child("BrainSquadSlot", true, false) as Button if dock != null else null
	items_slot = dock.find_child("RelicsItemsSlot", true, false) as Button if dock != null else null
	plants_slot = dock.find_child("PlantsSquadSlot", true, false) as Button if dock != null else null
	if items_slot != null and brain_slot != null and plants_slot != null:
		items_slot.pressed.emit()
		await get_tree().process_frame
		var ov := ls.get_node_or_null("MapRunInspectorOverlay") as MapRunInspectorOverlay
		var items_ok := ov != null and ov.active_tab == "items" and ov.find_child("InspectorBody", true, false) != null
		if ov != null:
			brain_slot.pressed.emit()
			await get_tree().process_frame
			var brain_ok := ov.active_tab == "brain"
			plants_slot.pressed.emit()
			await get_tree().process_frame
			var plants_ok := ov.active_tab == "plants"
			var closed_ok := MobileViewportHelper.close_top_overlay_in(ls)
			await get_tree().process_frame
			dock_ov_ok = items_ok and brain_ok and plants_ok and closed_ok and ls.get_node_or_null("MapRunInspectorOverlay") == null
	_ok(dock_ov_ok, "底部栏三段入口可打开对应详情页签（分队/饰品与圣物/已拥有植物）并支持返回关闭")

	var nb := MapNode.new(); nb.node_type = MapNode.NodeType.BATTLE
	var ne := MapNode.new(); ne.node_type = MapNode.NodeType.ELITE
	var nbo := MapNode.new(); nbo.node_type = MapNode.NodeType.BOSS
	_ok(MapPathRenderer.get_node_size(nb).x < MapPathRenderer.get_node_size(ne).x and MapPathRenderer.get_node_size(ne).x < MapPathRenderer.get_node_size(nbo).x,
		"圆形地图节点按 普通(48) < 精英(56) < 首领/起点(66) 分级")

	var init_insp_hidden: bool = not ls.inspector_panel.visible and ls.map_frame.size.x > 1200.0
	var avail_n: MapNode = null
	for n_v in ls.map_data[1]:
		var cand := n_v as MapNode
		if cand != null and cand.is_available:
			avail_n = cand; break
	var preview_cnt_idle := 0
	var canvas_idle := ls.path_lines_layer.get_child(0)
	for ed in (canvas_idle.get("edges") as Array):
		if str((ed as Dictionary).get("kind", "")) == "future_preview": preview_cnt_idle += 1
	var btn_before := ls.node_buttons.get(avail_n, null) as Button
	ls._on_node_hover_changed(avail_n, true)
	var preview_cnt_hover := 0
	var canvas_hover := ls.path_lines_layer.get_child(0)
	for ed in (canvas_hover.get("edges") as Array):
		if str((ed as Dictionary).get("kind", "")) == "future_preview": preview_cnt_hover += 1
	var btn_same: bool = (ls.node_buttons.get(avail_n, null) == btn_before and is_instance_valid(btn_before))
	ls._on_node_hover_changed(avail_n, false)
	_ok(init_insp_hidden and preview_cnt_idle == 0 and preview_cnt_hover > 0 and btn_same,
		"初始收起详情全宽展示地图，默认零青线污染，仅悬停节点时点亮可达支线且不重建按钮")

	ls._on_node_clicked(avail_n)
	await get_tree().process_frame
	var insp := ls.inspector_panel
	var unlocked_chips_ok := insp.visible and insp.is_detail_unlocked() and insp._env_flow.visible and insp._env_flow.get_child_count() > 0 and insp._reward_flow.get_child_count() > 0
	var far_n := (ls.map_data[3] as Array)[0] as MapNode
	insp.inspect_node(far_n, false, ls._reachable_from_current.has(far_n))
	var masked_ok := (not insp.is_detail_unlocked()) and (not insp._env_flow.visible) and (not insp._zombie_grid.visible) and insp._launch_btn.disabled
	ls._clear_pinned_node()
	await get_tree().process_frame
	var closed_ok2 := (not insp.visible) and ls.map_frame.size.x > 1200.0
	_ok(unlocked_chips_ok and masked_ok and closed_ok2, "点击节点展开详情卡，迷雾态隐藏剧透，点击空白处收起并恢复全宽地图",
		"unl=%s mask=%s close=%s" % [str(unlocked_chips_ok), str(masked_ok), str(closed_ok2)])

	# Mobile icons, actual buttons, connected path scale and settings mode geometry.
	var prior_mobile := PlatformProfile.is_mobile()
	PlatformProfile.set_mobile_preview(true)
	ls._render_map()
	await get_tree().process_frame
	var mobile_node_ok := MapPathRenderer.get_node_size(nb) == Vector2(64, 64) and MapPathRenderer.get_node_size(ne) == Vector2(76, 76) and MapPathRenderer.get_node_size(nbo) == Vector2(86, 86)
	var map_canvas := MapPathRenderer.compute_canvas_size(ls.map_data, ls.map_container.size)
	for node_v in ls.node_buttons:
		var mn := node_v as MapNode
		var mb := ls.node_buttons[mn] as Button
		var expected_size := MapPathRenderer.get_node_size(mn)
		mobile_node_ok = mobile_node_ok and mb.size.is_equal_approx(expected_size) and Rect2(Vector2.ZERO, map_canvas).encloses(Rect2(mb.position, mb.size))
		var icon := mb.get_child(0) as TextureRect
		mobile_node_ok = mobile_node_ok and icon != null and icon.size.x >= 53.0
	_ok(mobile_node_ok, "Mobile map: enlarged icons and hit areas remain inside scroll canvas")
	MobileUiInspectHelper.open_map_settings(ls)
	var settings := ls.get_node_or_null("MapSettingsMenu") as SettingsMenu
	await get_tree().process_frame
	await get_tree().process_frame
	var compact_ok := settings != null and settings.panel.get_global_rect().encloses(settings.side_buttons.get_global_rect()) and absf(settings.panel.get_global_rect().get_center().x - settings.side_buttons.get_global_rect().get_center().x) <= 8.0
	if settings != null:
		settings.show_menu(true)
		await get_tree().process_frame
		await get_tree().process_frame
		MobileViewportHelper.apply_centered_layout(settings)
		await get_tree().process_frame
		var battle_ok := settings.side_buttons.get_global_rect().position.x >= settings.panel.get_global_rect().end.x + 8.0
		settings.hide_menu()
		_ok(compact_ok and battle_ok, "Mobile settings: map grid centered, battle controls beyond tombstone after relayout")
	else:
		_ok(false, "Mobile settings: map settings present")
	var pause_menu := (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate() as PauseMenu
	ls.add_child(pause_menu)
	await get_tree().process_frame
	pause_menu.show_menu()
	await get_tree().process_frame
	var pause_expected := PauseMenu.DEFAULT_PANEL_POS + MobileViewportHelper.compute_centered_stage_offset(pause_menu.get_viewport())
	_ok(pause_menu.panel.position.is_equal_approx(pause_expected), "Mobile pause menu: open resets to centered design coordinates")
	pause_menu.hide_menu()
	PlatformProfile.set_mobile_preview(prior_mobile)
	ls.queue_free(); await get_tree().process_frame
	RunSaveService.clear_save()
	RunData.reset_run()


func _suite_four_feature_upgrades() -> void:
	print("\n---------- 4项升级 + 读报死亡回归测试 ----------")
	var dr := get_node("/root/DataRegistry")
	var day_th := dr.call("get_theme", "day_frontyard") as ThemeData
	var z_ps: PackedScene = load("res://scenes/zombies/basic.tscn")

	# 1. 天罚：累计拾阳阈值 + 2.5s ICD + grant_refund 隔离
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	RunData.add_item("solar_capacitor")
	var gm_t := await _spawn_game()
	if gm_t != null:
		gm_t.lives = 99
		gm_t.current_sun = 100
		BuildCombatOffense.reset_wave_state()
		var z_t := z_ps.instantiate() as ZombieBase
		z_t.position = Vector2(900, 300); z_t.setup(dr.call("get_zombie", "basic"))
		gm_t.add_child(z_t)
		await get_tree().process_frame
		var hp0: float = z_t.current_health + z_t.current_armor_health
		BattleSunService.grant_refund(50)
		var refund_isolated: bool = (BuildCombatOffense.wave_sun_acc == 0 and is_equal_approx(z_t.current_health + z_t.current_armor_health, hp0))
		BuildCombatEngine.on_sun_collected(gm_t, 50)
		var below_thresh_no_bolt: bool = (BuildCombatOffense.wave_sun_acc == 50 and is_equal_approx(z_t.current_health + z_t.current_armor_health, hp0))
		BuildCombatEngine.on_sun_collected(gm_t, 50)
		var hp1: float = z_t.current_health + z_t.current_armor_health
		var fired_on_thresh: bool = (hp1 < hp0 and BuildCombatOffense.wave_sun_acc == 0)
		BuildCombatEngine.on_sun_collected(gm_t, 125)
		var icd_blocked: bool = is_equal_approx(z_t.current_health + z_t.current_armor_health, hp1)
		_ok(refund_isolated and below_thresh_no_bolt and fired_on_thresh and icd_blocked,
			"FFU-1: 天罚按累计拾阳触发、2.5s ICD 节流且返阳不计入天罚",
			"ref=%s thr=%s fire=%s icd=%s" % [str(refund_isolated), str(below_thresh_no_bolt), str(fired_on_thresh), str(icd_blocked)])
		await _free_game(gm_t)

	# 2. 小丑僵尸死亡与断头/焦尸贴图独立
	var jb_sf: SpriteFrames = ZombieVisualAssets.get_death_frames("jackinthebox")
	var basic_sf: SpriteFrames = ZombieVisualAssets.get_death_frames("basic")
	var jb_layout: Dictionary = ZombieVisualAssets.get_sprite_layout("jackinthebox")
	var jb_die_n: int = jb_sf.get_frame_count("die") if jb_sf.has_animation("die") else 0
	var jb_lhw_n: int = jb_sf.get_frame_count("lost_head_walk") if jb_sf.has_animation("lost_head_walk") else 0
	var jb_boom_n: int = jb_sf.get_frame_count("boom_die") if jb_sf.has_animation("boom_die") else 0
	var jb_vis_ok: bool = (
		jb_die_n > 0 and jb_lhw_n > 0 and jb_boom_n >= 12
		and str(jb_layout.get("head_part", "")) == "jackbox_head.png"
		and jb_sf.get_frame_texture("die", 0) != basic_sf.get_frame_texture("die", 0)
		and jb_sf.get_frame_texture("boom_die", 0) != basic_sf.get_frame_texture("boom_die", 0)
	)
	_ok(jb_vis_ok, "FFU-2: 小丑僵尸具备独立断头/死亡/焦尸序列与头颅挂件",
		"die=%d lhw=%d boom=%d head=%s" % [jb_die_n, jb_lhw_n, jb_boom_n, str(jb_layout.get("head_part", ""))])

	# 3. 排障快照导出与事件环缓冲
	BattleEventRing.clear()
	BattleEventRing.push("ffu_probe", {"ok": true})
	var exp_res: Dictionary = BugReportExporter.export_snapshot(get_tree(), false)
	var abs_json: String = str(exp_res.get("abs_json_path", ""))
	var snap: Dictionary = exp_res.get("snapshot", {}) as Dictionary
	var events: Array = snap.get("recent_events", []) as Array
	var snap_ok: bool = (
		bool(exp_res.get("ok", false))
		and not abs_json.is_empty() and FileAccess.file_exists(abs_json)
		and str(exp_res.get("png_path", "")).is_empty()
		and snap.has("run") and snap.has("battle") and snap.has("meta") and snap.has("recent_events") and events.size() >= 1
	)
	if not abs_json.is_empty() and FileAccess.file_exists(abs_json):
		DirAccess.remove_absolute(abs_json)
	_ok(snap_ok, "FFU-3: BugReportExporter 导出环境快照 JSON 含战斗事件环",
		"ok=%s events=%d" % [str(exp_res.get("ok", false)), events.size()])

	# 4. 3幕专属贴图Boss池（1/1/1共3位）、回退抽取与小丑Boss不自爆
	var pool_ok: bool = true
	for act_i: int in [1, 2, 3]:
		var list_a: Array = BossRosterCatalog.get_bosses_for_act(act_i)
		if list_a.size() != (2 if act_i == 3 else 1):
			pool_ok = false
		for entry in list_a:
			var bid: String = str((entry as Dictionary).get("boss_id", ""))
			if bid == "bucket" or bid == "frost_bucket" or bid == "newspaper":
				pool_ok = false
			var cfg := BossSkillConfig.resolve_for_spawn(true, act_i, bid, day_th)
			if cfg == null or cfg.prepare_duration < 1.5:
				pool_ok = false
	var a1_all: Array = BossRosterCatalog.get_bosses_for_act(1)
	var excl1: Array[String] = [str((a1_all[0] as Dictionary).get("variant_id", ""))]
	var rolled1 := BossRosterCatalog.roll_boss_for_act(1, RunRngService.derive_rng(101, "ffu_excl1"), excl1)
	var excl_ok: bool = (str(rolled1.get("variant_id", "")) == str((a1_all[0] as Dictionary).get("variant_id", "")))
	var z_jb_boss := z_ps.instantiate() as ZombieBase
	z_jb_boss.setup(dr.call("get_zombie", "jackinthebox"))
	z_jb_boss.is_boss = true
	z_jb_boss.trait_state["fuse"] = -1.0
	ZombieTraits.process_special_state(z_jb_boss, 0.5)
	var jb_boss_safe: bool = (not bool(z_jb_boss.trait_state.get("opening", false)))
	z_jb_boss.free()
	_ok(pool_ok and excl_ok and jb_boss_safe,
		"FFU-4: 三幕各1位专属贴图非铁桶Boss、单池安全回退与小丑Boss不自爆",
		"pool=%s excl=%s jb_safe=%s" % [str(pool_ok), str(excl_ok), str(jb_boss_safe)])

	# 4b. 3位专属贴图首领独立 BossSkillConfig .tres、立绘、冠冕与 Boss 血条校验
	var cfg_profiles := {}
	var cfg_crowns := {}
	var removed_ids := ["a1_football_captain", "a1_catapult_siege", "a1_disco_duke", "a2_zomboni_emperor", "a2_jack_overlord", "a3_gargantuar_king", "a3_dancing_duke"]
	var all_3_ok := true
	for rid: String in removed_ids:
		if not BossRosterCatalog.get_boss_by_id(rid).is_empty():
			all_3_ok = false
	var expected_boss_ids := {
		1: ["pansidong_queen"],
		2: ["baiguling_banner"],
		3: ["baiguling_lord", "red_eye_tyrant"],
	}
	for act_k: int in [1, 2, 3]:
		var b_list := BossRosterCatalog.get_bosses_for_act(act_k)
		var exp_ids: Array = expected_boss_ids[act_k] as Array
		for idx_b: int in range(b_list.size()):
			var bd := b_list[idx_b] as Dictionary
			var bid := str(bd.get("boss_id", ""))
			var p_path := str(bd.get("portrait_path", ""))
			var c_path := str(bd.get("boss_skill_config_path", ""))
			if not (bid in exp_ids) or not ResourceLoader.exists(p_path) or not ResourceLoader.exists(c_path):
				all_3_ok = false
			var bcfg1 := BossSkillConfig.resolve_for_spawn(true, act_k, bid, day_th)
			var bcfg2 := BossSkillConfig.resolve_for_spawn(true, act_k, bid, day_th)
			if bcfg1 == null or bcfg1 == bcfg2 or bcfg1.skill_rotation.size() < (2 if bid in ["baiguling_lord", "red_eye_tyrant"] else 3):
				all_3_ok = false
			else:
				cfg_profiles[bcfg1.profile_id] = true
				cfg_crowns[bcfg1.crown_style] = true
	for th_id: String in ["day_frontyard", "frostbite_cave", "mist_night", "pansidong"]:
		var th_chk := dr.call("get_theme", th_id) as ThemeData
		if th_chk == null or not ZombieNaturalPool.allows_boss(th_chk.boss_zombie_id):
			all_3_ok = false
	var z_lord_boss := (load("res://scenes/zombies/baiguling_lord.tscn") as PackedScene).instantiate() as ZombieBase
	z_lord_boss.setup(dr.call("get_zombie", "baiguling_lord"))
	z_lord_boss.is_boss = true
	z_lord_boss.custom_speed_mult = 0.0
	z_lord_boss.position = Vector2(960.0, 320.0)
	var lord_cfg := BossSkillConfig.resolve_for_spawn(true, 3, "baiguling_lord", day_th)
	var lord_ctrl := BossFsmController.attach_to_boss(z_lord_boss, null, lord_cfg)
	add_child(z_lord_boss)
	await get_tree().process_frame
	await get_tree().process_frame
	var lord_fx_ok := is_instance_valid(z_lord_boss) and z_lord_boss.get_node_or_null("BossVisualFX") != null and lord_ctrl.get_node_or_null("BossHpBar") != null
	if is_instance_valid(z_lord_boss):
		z_lord_boss.queue_free()
	await get_tree().process_frame
	_ok(all_3_ok and cfg_profiles.size() == 4 and cfg_crowns.size() == 4 and lord_fx_ok,
		"FFU-4b: 3位专属首领独立Config/冠冕/立绘/主题对齐与白骨大将Boss血条校验",
		"ok=%s prof=%d crown=%d lord=%s" % [str(all_3_ok), cfg_profiles.size(), cfg_crowns.size(), str(lord_fx_ok)])

	# 4c. Boss破甲不退化为普通僵尸 & Boss血条居中重设计校验
	var z_br_boss := (load("res://scenes/zombies/baiguling_lord.tscn") as PackedScene).instantiate() as ZombieBase
	z_br_boss.setup(DataRegistry.get_zombie("baiguling_lord"))
	z_br_boss.is_boss = true
	z_br_boss.custom_speed_mult = 0.0
	z_br_boss.position = Vector2(960.0, 320.0)
	z_br_boss.current_armor_health = 120.0
	z_br_boss.set_meta("bone_armor", true)
	add_child(z_br_boss)
	await get_tree().process_frame
	var lord_sf0: SpriteFrames = z_br_boss.anim_sprite.sprite_frames
	ZombieTraits.on_armor_broken(z_br_boss)
	var keep_lord_ok := z_br_boss.anim_sprite.sprite_frames == lord_sf0
	var bbar := BossHpBar.attach_to_boss(z_br_boss, z_br_boss, BossSkillConfig.resolve_for_spawn(true, 3, "baiguling_lord", day_th))
	await get_tree().process_frame
	var bpanel := bbar.get("_panel") as Panel if bbar != null else null
	var bar_ui_ok := bpanel != null and is_equal_approx(bpanel.anchor_left, 0.5) and is_equal_approx(bpanel.anchor_bottom, 1.0) and bbar.get("_trail_fill") != null and bbar.get("_shield_fill") != null and bbar.get("_phase_pill") != null
	z_br_boss.queue_free()
	await get_tree().process_frame
	_ok(keep_lord_ok and bar_ui_ok, "FFU-4c: Boss破甲保持专属形象不退化普通僵尸，新血条居中含残影/护盾/阶段徽章",
		"keep=%s bar=%s" % [str(keep_lord_ok), str(bar_ui_ok)])

	# 4d. 新地图（除白骨岭外）禁止自然出现，仅控制台可调出；冰面本身寒冷机制仍生效
	var banned_maps := ["ice_lanes", "frost_basin", "pansidong_cavern", "scorch_roof"]
	var non_winter_clean := true
	for si: int in [0, 1, 2, 3]:
		for ent in SeasonMapDirector.get_map_bag_weights(si):
			if str(ent.get("preset", "")) in banned_maps:
				non_winter_clean = false
	for act_no: int in [1, 2, 3]:
		for pv in (TowerActConfig.ACTS[act_no]["presets"] as Array):
			if str(pv) in banned_maps:
				non_winter_clean = false
	var winter_has_ice := true
	for ent_w in SeasonMapDirector.get_map_bag_weights(SeasonMapDirector.SEASON_AUTUMN):
		if str(ent_w.get("preset", "")) == "baiguling_ridge":
			winter_has_ice = true
	var tr_rng := RandomNumberGenerator.new(); tr_rng.seed = 20261224
	for _ti in range(40):
		for sc in TravelSceneCatalog.roll_migration_choices("sun_frontyard", null, 3, tr_rng):
			if str(sc.get("id", "")) == "frost_tundra":
				non_winter_clean = false
		for act_e: int in [1, 2, 3]:
			var eid_e := MapEventChainHelper.pick_random_event_id(tr_rng, act_e)
			if eid_e in ["ending_omen_spider", "ending_omen_roof"]:
				non_winter_clean = false
	var dbg_keys: Array[String] = []
	for opt_v in DebugPanelTabs.TERRAIN_OPTIONS:
		dbg_keys.append(str(opt_v[0]))
	var dbg_ok := ("baiguling_ridge" in dbg_keys) and ("pansidong_cavern" in dbg_keys) and ("chinese_garden" in dbg_keys) and ("scorch_roof" in dbg_keys) and ("ice_lanes" in dbg_keys) and ("frost_basin" in dbg_keys)
	winter_has_ice = winter_has_ice and dbg_ok
	var soil_ice := SoilEcologyService.new()
	soil_ice.season_index = SeasonMapDirector.SEASON_WINTER
	soil_ice.is_ice_map = true
	var gm_ice: Node = await _spawn_game()
	var g_ice := gm_ice as GameManager
	var ice_buff_ok := false
	if g_ice != null:
		g_ice.grid_manager.apply_terrain_preset("ice_lanes", {})
		soil_ice.refresh_temperature(g_ice.grid_manager, "overcast", "day")
		var st_ice := soil_ice.get_cell_state(2, 4)
		soil_ice.tick(0.30, "overcast", "none", "day", g_ice.grid_manager, g_ice, false)
		var st_ice2 := soil_ice.get_cell_state(2, 4)
		var cold_persist := int(st_ice.get("temp_zone", 2)) <= SoilEcologyService.TempZone.CHILLY and int(st_ice2.get("temp_zone", 2)) <= SoilEcologyService.TempZone.CHILLY
		var env_i := g_ice.environment_controller
		if env_i != null:
			env_i.current_primary = "overcast"
			env_i.soil.season_index = SeasonMapDirector.SEASON_WINTER
			env_i.soil.is_ice_map = true
			env_i.soil.refresh_temperature(g_ice.grid_manager, "overcast", "day")
		var p_sp := (load("res://scenes/plants/snow_pea.tscn") as PackedScene).instantiate() as PlantBase
		p_sp.setup(DataRegistry.get_plant("snow_pea"), 1, 0, 0); g_ice.grid_manager.place_plant(p_sp, 2, 4); g_ice.add_child(p_sp)
		var p_pea := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
		p_pea.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0); g_ice.grid_manager.place_plant(p_pea, 2, 5); g_ice.add_child(p_pea)
		var sp_cd := WeatherAdaptability.get_plant_stat_mult(p_sp, "attack_cooldown")
		var pea_cd := WeatherAdaptability.get_plant_stat_mult(p_pea, "attack_cooldown")
		var sp_dmg := WeatherAdaptability.get_plant_stat_mult(p_sp, "attack_damage")
		var sp_slow := WeatherAdaptability.get_slow_dur_mult(p_sp)
		ice_buff_ok = cold_persist and sp_cd < 1.0 and pea_cd > 1.0 and sp_dmg >= 1.14 and sp_slow >= 1.19
		var eco5 := env_i.get_cell_eco(2, 5) if env_i != null else {}
		var ice_dbg := "persist=%s t1=%.1f(z%d) t2=%.1f(z%d) e5=%s items=%s sp_cd=%.2f pea_cd=%.2f sp_dmg=%.2f sp_slow=%.2f" % [str(cold_persist), float(st_ice.get("temp_c", 99.0)), int(st_ice.get("temp_zone", -1)), float(st_ice2.get("temp_c", 99.0)), int(st_ice2.get("temp_zone", -1)), str(eco5), str(RunData.owned_items), sp_cd, pea_cd, sp_dmg, sp_slow]
		await _free_game(g_ice)
		_ok(non_winter_clean and winter_has_ice and ice_buff_ok, "FFU-4d: 除白骨岭外新地图禁止自然出现(控制台可调出)，且冰面寒冷机制仍生效",
			"clean=%s dbg=%s buff=%s %s" % [str(non_winter_clean), str(winter_has_ice), str(ice_buff_ok), ice_dbg])
	else:
		_ok(false, "FFU-4d: 冰冻地图测试无法启动游戏")

	# 5. 读报僵尸失报死亡切回无报纸贴图序列
	var np_sf: SpriteFrames = ZombieVisualAssets.get_death_frames("newspaper")
	var npa_sf: SpriteFrames = ZombieVisualAssets.get_death_frames("newspaper_angry")
	var np_death_ok: bool = (
		npa_sf.has_animation("lost_head_walk")
		and npa_sf.has_animation("lost_head_eat")
		and npa_sf.has_animation("die")
		and npa_sf.get_frame_texture("lost_head_walk", 0) != np_sf.get_frame_texture("lost_head_walk", 0)
	)
	_ok(np_death_ok, "FFU-5: 读报僵尸失报狂暴死亡使用无报纸断头序列")
	# 5b. 读报僵尸原版式狂暴增强校验（破报不溢出/减伤过渡/狂奔/高啃伤/轻度抗减速）
	var np_scene := load("res://scenes/zombies/newspaper.tscn") as PackedScene
	if np_scene != null:
		var np_z := np_scene.instantiate() as ZombieBase
		add_child(np_z)
		np_z.setup(DataRegistry.get_zombie("newspaper"))
		np_z.take_damage(260.0, "normal")
		var no_spill: bool = is_equal_approx(np_z.current_armor_health, 0.0) and is_equal_approx(np_z.current_health, 200.0) and np_z.is_enraged
		var hp_before_dr: float = np_z.current_health
		np_z.take_damage(100.0, "normal")
		var rip_dr_ok: bool = (float(np_z.trait_state.get("lost_paper_timer", 0.0)) <= 0.0) or is_equal_approx(hp_before_dr - np_z.current_health, 75.0)
		if float(np_z.trait_state.get("lost_paper_timer", 0.0)) > 0.0:
			ZombieTraits.process_special_state(np_z, 0.7)
		var eff_spd: float = np_z.speed * np_z.speed_factors.get_product()
		var eff_dps: float = (np_z.zombie_data.attack_damage * ZombieNewspaperTraits.get_bite_damage_mult(np_z)) / maxf(0.01, ZombieTraits.get_bite_cooldown(np_z))
		var eff_slow: float = ZombieTraits.adjust_slow_amount(np_z, 0.5)
		_ok(no_spill and rip_dr_ok and eff_spd >= 52.0 and eff_spd <= 60.0 and eff_dps >= 340.0 and eff_dps <= 400.0 and is_equal_approx(eff_slow, 0.4),
			"FFU-5b: 读报破报不溢出、25%狂怒减伤、移速52~60、啃伤DPS 340~400、抗减速20%",
			"spill=%s dr=%s spd=%.1f dps=%.1f slow=%.2f" % [str(no_spill), str(rip_dr_ok), eff_spd, eff_dps, eff_slow])
		np_z.queue_free()
	RunSaveService.clear_save()
	RunData.reset_run()


func _suite_brain_traits_and_jalapeno() -> void:
	print("\n---------- 10大脑升级特性 / 极简叠种 / 火爆辣椒暖株测试 ----------")

	# 1. 10 大脑 x 3 档特性均有非空 desc 与 special
	var all_30_ok := true
	var brain_ids: Array[String] = ["ocd", "minimalist", "monochrome", "miser", "hyperactive", "warlord", "masochist", "chaos_seed", "bipolar", "tactician"]
	for bid: String in brain_ids:
		var list_b := BrainLevelTraitService.get_traits_for_brain(bid)
		if list_b.size() != 3:
			all_30_ok = false
		for td in list_b:
			if str(td.get("desc", "")).strip_edges().is_empty() or str(td.get("special", "")).strip_edges().is_empty():
				all_30_ok = false
	_ok(all_30_ok, "BTJ-1: 10个大脑合计30项升级特性均具备独立 special 与非空描述")

	# 2. 极简主义：上限 12->14->16 + 同名叠种(✦2/✦4/✦6) + 空位精锐平滑加成 + 暴击爆裂/击杀余波/十全精锐
	RunData.start_brain_run("minimalist", ["peashooter", "sunflower", "cherry_bomb"], "day_frontyard", "normal", 3030)
	var gm := await _spawn_game()
	if gm != null:
		gm.lives = 99
		gm.current_sun = 5000
		var grid := gm.grid_manager as GridManager
		var cap0 := BrainLevelTraitService.get_minimalist_plant_cap(RunData)
		var stack_c0 := BrainLevelTraitService.get_minimalist_stack_cap(RunData)
		gm.try_place_selected_at(Vector2i(1, 2), _deck_index("peashooter"))
		await get_tree().process_frame
		var pea := grid.get_plant_at(2, 1) as PlantBase
		var dmg0 := pea.get_effective_stat("attack_damage")
		var cd0 := pea.get_effective_stat("attack_cooldown")
		var hp0 := pea.max_effective_health
		pea.current_health = hp0 * 0.40
		var cnt_before := (grid.call("get_all_plants") as Array).size()

		gm.try_place_selected_at(Vector2i(1, 2), _deck_index("peashooter"))
		await get_tree().process_frame
		var stk1 := PlantStackService.get_stack_level(pea)
		var cnt_after := (grid.call("get_all_plants") as Array).size()
		var stacked_stats_ok := (
			stk1 == 1 and cnt_after == cnt_before
			and is_equal_approx(pea.current_health, pea.max_effective_health)
			and pea.max_effective_health > hp0 * 1.30
			and pea.get_effective_stat("attack_damage") > dmg0 * 1.25
			and pea.get_effective_stat("attack_cooldown") < cd0 * 0.90
		)
		var bomber_no_stack := not PlantStackService.can_stack_on_cell(grid.get_cell(2, 1), DataRegistry.get_plant("cherry_bomb"), RunData)

		# BTJ-2B(1): Lv.1 常驻暴击爆裂（95px/45% + 150ms ICD）
		var zb_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
		var z_main := zb_ps.instantiate() as ZombieBase
		z_main.custom_speed_mult = 0.0; z_main.setup(DataRegistry.get_zombie("basic"))
		z_main.row = 2; z_main.position = Vector2(600, 340); gm.add_child(z_main); z_main.current_health = 500.0
		var z_near := zb_ps.instantiate() as ZombieBase
		z_near.custom_speed_mult = 0.0; z_near.setup(DataRegistry.get_zombie("basic"))
		z_near.row = 2; z_near.position = Vector2(660, 340); gm.add_child(z_near); z_near.current_health = 500.0
		var z_mid := zb_ps.instantiate() as ZombieBase
		z_mid.custom_speed_mult = 0.0; z_mid.setup(DataRegistry.get_zombie("basic"))
		z_mid.row = 2; z_mid.position = Vector2(715, 340); gm.add_child(z_mid); z_mid.current_health = 500.0
		var pea_ps := load("res://scenes/projectile/pea.tscn") as PackedScene
		var pr1 := pea_ps.instantiate() as ProjectileBase
		pr1.damage = 40.0
		CardInscriptionService.apply_to_projectile(pea, pr1)
		BrainTraitService.on_crit_hit(pr1, z_main)
		var near_dmg1 := 500.0 - z_near.current_health
		var mid_dmg1 := 500.0 - z_mid.current_health
		BrainTraitService.on_crit_hit(pr1, z_main)
		var near_icd_ok := is_equal_approx(500.0 - z_near.current_health, near_dmg1)
		var sw_base_ok := near_dmg1 > 30.0 and is_zero_approx(mid_dmg1) and near_icd_ok

		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("minimalist", "mini_t1"))
		var cap1 := BrainLevelTraitService.get_minimalist_plant_cap(RunData)
		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("minimalist", "mini_t2"))
		var stack_c1 := BrainLevelTraitService.get_minimalist_stack_cap(RunData)

		# BTJ-2B(2): Lv.3 叠种至 ✦2 后暴击爆裂扩至 135px / 60%
		pea.set_meta("minimalist_stacks", 2)
		PlantStackService.refresh_stack_badge(pea)
		var pr2 := pea_ps.instantiate() as ProjectileBase
		pr2.damage = 40.0
		CardInscriptionService.apply_to_projectile(pea, pr2)
		z_near.set_meta("_mini_crit_splash_ms", 0)
		z_mid.set_meta("_mini_crit_splash_ms", 0)
		var near_before2 := z_near.current_health
		var mid_before2 := z_mid.current_health
		BrainTraitService.on_crit_hit(pr2, z_main)
		var sw_enh_ok := (near_before2 - z_near.current_health) > 45.0 and (mid_before2 - z_mid.current_health) > 45.0

		# BTJ-2B(3): Lv.2 精兵余波（击杀溢出70%，首领减半，防递归，110px外不受伤）
		var z_kill := zb_ps.instantiate() as ZombieBase
		z_kill.custom_speed_mult = 0.0; z_kill.setup(DataRegistry.get_zombie("basic"))
		z_kill.row = 2; z_kill.position = Vector2(900, 340); gm.add_child(z_kill); z_kill.current_health = 10.0
		var z_adj := zb_ps.instantiate() as ZombieBase
		z_adj.custom_speed_mult = 0.0; z_adj.setup(DataRegistry.get_zombie("basic"))
		z_adj.row = 2; z_adj.position = Vector2(960, 340); gm.add_child(z_adj); z_adj.current_health = 500.0
		var z_boss := zb_ps.instantiate() as ZombieBase
		z_boss.custom_speed_mult = 0.0; z_boss.setup(DataRegistry.get_zombie("basic"))
		z_boss.is_boss = true; z_boss.row = 2; z_boss.position = Vector2(970, 340); gm.add_child(z_boss); z_boss.current_health = 500.0
		var z_weak := zb_ps.instantiate() as ZombieBase
		z_weak.custom_speed_mult = 0.0; z_weak.setup(DataRegistry.get_zombie("basic"))
		z_weak.row = 2; z_weak.position = Vector2(950, 340); gm.add_child(z_weak); z_weak.current_health = 5.0
		var z_far := zb_ps.instantiate() as ZombieBase
		z_far.custom_speed_mult = 0.0; z_far.setup(DataRegistry.get_zombie("basic"))
		z_far.row = 2; z_far.position = Vector2(1060, 340); gm.add_child(z_far); z_far.current_health = 500.0
		z_kill.take_damage(210.0, "normal")
		var adj_lost := 500.0 - z_adj.current_health
		var boss_lost := 500.0 - z_boss.current_health
		var far_lost := 500.0 - z_far.current_health
		var cleave_ok := adj_lost >= 130.0 and adj_lost <= 150.0 and boss_lost >= 60.0 and boss_lost <= 80.0 and is_zero_approx(far_lost) and (not z_weak.is_active)

		BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("minimalist", "mini_t3"))
		var cap2 := BrainLevelTraitService.get_minimalist_plant_cap(RunData)
		var stack_c2 := BrainLevelTraitService.get_minimalist_stack_cap(RunData)

		# BTJ-2B(4): Lv.5 十全精锐 每层叠种 +4%暴击 / +8%暴伤，且爆裂附带减速
		var pr3 := pea_ps.instantiate() as ProjectileBase
		pr3.damage = 40.0
		CardInscriptionService.apply_to_projectile(pea, pr3)
		z_adj.set_meta("_mini_crit_splash_ms", 0)
		BrainTraitService.on_crit_hit(pr3, z_adj)
		z_near.set_meta("_mini_crit_splash_ms", 0)
		BrainTraitService.on_crit_hit(pr3, z_main)
		var t3_ok := is_equal_approx(float(pr3.get_meta("bonus_crit", 0.0)), 0.08) and is_equal_approx(float(pr3.get_meta("bonus_crit_dmg", 0.0)), 0.16) and bool(z_near.get("is_slowed"))

		for tmp_p in [pr1, pr2, pr3]:
			if is_instance_valid(tmp_p): tmp_p.free()
		for tmp_z in [z_main, z_near, z_mid, z_kill, z_adj, z_boss, z_weak, z_far]:
			if is_instance_valid(tmp_z): tmp_z.free()

		# 种到9株（上限16，空7>=6）验证平滑空位精锐 +15%暴 / +18%速
		for i: int in range(8):
			gm.try_place_selected_at(Vector2i(2 + (i % 4), 0 if i < 4 else 1), _deck_index("sunflower"))
		var crit_9 := BrainTraitService.get_live_crit_bonus(RunData)
		var spd_9 := BrainTraitService.get_global_speed_mult(RunData)
		_ok(cap0 == 12 and cap1 == 14 and cap2 == 16 and stack_c0 == 2 and stack_c1 == 4 and stack_c2 == 6 and stacked_stats_ok and bomber_no_stack and crit_9 >= 0.149 and spd_9 >= 1.179,
			"BTJ-2: 极简大脑上限12->14->16、初始叠种✦2/✦4/✦6加属性回满且空位精锐平滑生效",
			"caps=%d/%d/%d sc=%d/%d/%d stat=%s c9=%.3f s9=%.3f" % [cap0, cap1, cap2, stack_c0, stack_c1, stack_c2, str(stacked_stats_ok), crit_9, spd_9])
		_ok(sw_base_ok and sw_enh_ok and cleave_ok and t3_ok,
			"BTJ-2B: 极简暴击爆裂(95->135px/ICD/减速)、精兵余波(首领减半/防递归)与十全精锐每层暴击暴伤生效",
			"sw=%s/%s cleave=%s(adj=%.1f,boss=%.1f,far=%.1f) t3=%s" % [str(sw_base_ok), str(sw_enh_ok), str(cleave_ok), adj_lost, boss_lost, far_lost, str(t3_ok)])
		await _free_game(gm)

	# 3. 其余大脑关键升级特性抽样验证（强迫症 / 纯色 / 守财奴 / 赌徒 / 双相 / 战术大师）
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3031)
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("ocd", "ocd_t1"))
	var gm_o := await _spawn_game()
	var ocd_shield_ok := false
	if gm_o != null:
		gm_o.current_sun = 1000
		gm_o.try_place_selected_at(Vector2i(1, 0), _deck_index("peashooter"))
		gm_o.try_place_selected_at(Vector2i(1, 4), _deck_index("peashooter"))
		var p_top := gm_o.grid_manager.get_plant_at(0, 1) as Node
		ocd_shield_ok = is_equal_approx(BrainTraitOcdHelper.get_mirror_bite_mult(p_top, gm_o.grid_manager), 0.85)
		await _free_game(gm_o)

	RunData.start_brain_run("miser", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3032)
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("miser", "miser_t3"))
	var miser_price_ok := is_equal_approx(BrainTraitService.get_shop_price_mult(RunData), 1.0)

	RunData.start_brain_run("chaos_seed", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3033)
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t3"))
	var gambler_ok := BrainLevelTraitService.has_special(RunData, "chaos_bloom") and is_equal_approx(RandomPlantMorphService.get_morph_buff_pct(RunData), 0.25)

	RunData.start_brain_run("bipolar", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3034)
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("bipolar", "bipolar_t3"))
	var gm_b := await _spawn_game()
	var bipolar_ok := false
	if gm_b != null:
		gm_b.brain_runtime.toggle_bipolar_stance()
		bipolar_ok = is_equal_approx(BrainTraitService.get_sun_production_mult(RunData), 1.0) and is_equal_approx(BrainTraitService.get_global_damage_mult(RunData), 1.35)
		await _free_game(gm_b)

	RunData.start_brain_run("tactician", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3035)
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("tactician", "tactician_t1"))
	var tac_cd_ok := is_equal_approx(BrainTraitService.get_glove_cd(RunData), 4.0) and is_equal_approx(BrainTraitService.get_focus_cd(RunData), 7.0)
	_ok(ocd_shield_ok and miser_price_ok and gambler_ok and bipolar_ok and tac_cd_ok,
		"BTJ-3: 强迫症/守财奴/赌徒/双相/战术大师升级机制正确生效",
		"ocd=%s miser=%s gam=%s bip=%s tac=%s" % [str(ocd_shield_ok), str(miser_price_ok), str(gambler_ok), str(bipolar_ok), str(tac_cd_ok)])

	# 4. 火爆辣椒：清零寒颤、回血(受冻额外+10%)、3x3融冰、15s/25s暖株余温与攻速/寒天增伤
	RunData.start_brain_run("ocd", ["peashooter", "jalapeno", "snow_pea"], "day_frontyard", "normal", 3036)
	var gm_j := await _spawn_game()
	if gm_j != null:
		gm_j.lives = 99
		gm_j.current_sun = 2000
		var env := gm_j.environment_controller as EnvironmentController
		var grid_j := gm_j.grid_manager as GridManager
		env.apply_hazard(EnvironmentService.get_hazard_template("blizzard"), gm_j)
		gm_j.try_place_selected_at(Vector2i(2, 2), _deck_index("peashooter"))
		var pj := grid_j.get_plant_at(2, 2) as PlantBase
		await get_tree().process_frame
		var cd_cold := pj.get_effective_stat("attack_cooldown")
		var dmg_cold := pj.get_effective_stat("attack_damage")
		pj.current_health = pj.max_effective_health * 0.50
		pj.eco_cold_exposure = 4.0
		pj.set_eco_status("chilled")
		(grid_j.get_cell(1, 3) as Cell).set_terrain_type(TerrainRule.TerrainType.ICE)

		var w_res: Dictionary = env.on_row_flame(2, 1, 3)
		var hp_after_j := pj.current_health
		var expected_heal := pj.max_effective_health * 0.25
		var ice_melted := (grid_j.get_cell(1, 3) as Cell).terrain_type == TerrainRule.TerrainType.GRASS
		var cd_warm := pj.get_effective_stat("attack_cooldown")
		var dmg_warm := pj.get_effective_stat("attack_damage")
		var st_row: Dictionary = env.get_cell_eco(2, 2)
		var no_scorch := int(st_row.get("temp_zone", 0)) < SoilEcologyService.TempZone.HOT

		env.force_transition_to("clear", "none", true)
		var snap_clear: Dictionary = env.soil.get_render_snapshot(grid_j, "clear", "day")
		var warm_rendered := not (snap_clear.get("warm_cells", []) as Array).is_empty()
		var w4_res: Dictionary = env.on_row_flame(2, 4, 3)

		_ok(int(w_res.get("defrosted_count", 0)) >= 1
			and is_equal_approx(pj.eco_cold_exposure, 0.0)
			and pj.eco_status != "chilled"
			and hp_after_j >= pj.max_effective_health * 0.50 + expected_heal - 1.0
			and ice_melted and no_scorch and warm_rendered
			and cd_warm < cd_cold * 0.90 and dmg_warm > dmg_cold * 1.10
			and is_equal_approx(float(w_res.get("duration", 0.0)), 15.0)
			and is_equal_approx(float(w4_res.get("duration", 0.0)), 25.0),
			"BTJ-4: 火爆辣椒驱寒回血、3x3融冰、晴天显示15s/25s余温并赐攻速与寒天增伤",
			"def=%s ice=%s warm=%s dur1=%.0f dur4=%.0f" % [str(w_res.get("defrosted_count", 0)), str(ice_melted), str(warm_rendered), float(w_res.get("duration", 0.0)), float(w4_res.get("duration", 0.0))])
		await _free_game(gm_j)

	RunSaveService.clear_save()
	RunData.reset_run()


func _suite_sts_extended_map() -> void:
	print("\n---------- 杀戮尖塔 12 层x3 幕扩展地图与满级大脑经验节奏测试 ----------")
	RunData.start_brain_run("minimalist", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 20261220)
	RunData.ensure_map_initialized()
	var consts_ok := (MapGenerator.TOTAL_STEPS == 12 and TowerActConfig.LAYERS_PER_ACT == 12 and RunData.get_total_floors() == 36)
	_ok(consts_ok, "SEM-1: 单幕扩展为 12 层、三幕总计 36 层",
		"steps=%d total=%d" % [MapGenerator.TOTAL_STEPS, RunData.get_total_floors()])

	var topo_ok := true
	var topo_msg := ""
	for seed_i: int in range(10):
		for act_i: int in [1, 2, 3]:
			var m := MapGenerator.generate_run_map("day_frontyard", 7700 + seed_i * 11 + act_i, "normal", act_i)
			if m.size() != 13:
				topo_ok = false; topo_msg = "size=%d" % m.size(); break
			var elites := 0; var shops := 0
			for layer_i: int in range(1, m.size() - 1):
				for nv in m[layer_i]:
					var mn := nv as MapNode
					if mn.node_type == MapNode.NodeType.ELITE: elites += 1
					elif mn.node_type == MapNode.NodeType.SHOP: shops += 1
					if layer_i == 6 and mn.node_type != MapNode.NodeType.TREASURE:
						topo_ok = false; topo_msg = "L6 not treasure"; break
					if layer_i == 11 and mn.node_type != MapNode.NodeType.REST:
						topo_ok = false; topo_msg = "L11 not rest"; break
				for src_v in m[layer_i]:
					var src := src_v as MapNode
					for dst_v in src.connected_nodes:
						var dst := dst_v as MapNode
						for src2_v in m[layer_i]:
							var src2 := src2_v as MapNode
							for dst2_v in src2.connected_nodes:
								var dst2 := dst2_v as MapNode
								if (src.row < src2.row and dst.row > dst2.row) or (src.row > src2.row and dst.row < dst2.row):
									topo_ok = false; topo_msg = "crossing edge at L%d" % layer_i; break
			if elites < 2 or shops < 2:
				topo_ok = false; topo_msg = "elites=%d shops=%d" % [elites, shops]; break
		if not topo_ok: break
	_ok(topo_ok, "SEM-2: 30组12层地图满足 L6必宝箱/L11必休整/L12Boss、>=2精英/2商店且零交叉边", topo_msg)

	# 模拟典型 36 层路线脑细胞累计：Act1>=Lv.3, Act2>=Lv.5, Act3>=Lv.6
	var lv := 1; var exp_now := 0
	var act1_lv := 1; var act2_lv := 1; var act3_lv := 1
	for act_i: int in [1, 2, 3]:
		var em := BalanceCurveService.get_act_exp_mult(act_i)
		for col_i: int in range(1, 13):
			var wf := (act_i - 1) * 12 + col_i
			var gained := 0
			if col_i == 6:
				gained = int(BalanceCurveService.get_treasure_rewards(act_i)["cells"])
			elif col_i == 11:
				gained = BalanceCurveService.get_rest_cells(act_i)
			elif col_i in [3, 9]:
				gained = 0
			else:
				var is_b := (col_i == 12)
				var is_e := (col_i in [4, 8])
				var s := BrainExpService.settle_wave(wf, {"id": "boss" if is_b else ("elite" if is_e else "calm")}, {"id": "clear"}, 5, 5, 0.0, 0, is_b, is_e)
				gained = int(round(float(int(s["total_exp"])) * em))
			exp_now += gained
			var need := BrainExpService.get_exp_to_next_level(lv, 1.0)
			while exp_now >= need:
				exp_now -= need; lv += 1; need = BrainExpService.get_exp_to_next_level(lv, 1.0)
		if act_i == 1: act1_lv = lv
		elif act_i == 2: act2_lv = lv
		else: act3_lv = lv
	_ok(act1_lv >= 3 and act2_lv >= 5 and act3_lv >= 6,
		"SEM-3: 36层标准路线经验曲线可达 Act1>=Lv.3、Act2>=Lv.5、Act3>=Lv.6",
		"lv=%d/%d/%d" % [act1_lv, act2_lv, act3_lv])

	# LevelSelectUI 横向可滚动羊皮纸画布宽度展开且容器高度 >= 540
	var ls := (load("res://scenes/level_select.tscn") as PackedScene).instantiate() as LevelSelectUI
	get_tree().root.add_child(ls); await get_tree().process_frame; await get_tree().process_frame
	var canvas := MapScrollHelper.get_canvas(ls.map_container)
	var scroll_ok := canvas != null and canvas.size.x >= 1350.0 and ls.map_container.size.y >= 540.0
	_ok(scroll_ok, "SEM-4: 路线图启用横向滚动羊皮纸画布 (w>=1350px) 且保留主容器高度 (>=540px)",
		"cw=%.0f ch=%.0f" % [canvas.size.x if canvas else 0.0, ls.map_container.size.y])
	ls.queue_free(); await get_tree().process_frame
	RunSaveService.clear_save()
	RunData.reset_run()


# =============================================================================
# 汇总
# =============================================================================

func _suite_scene_smoke() -> void:
	print("\n---------- 场景内嵌解析与冒烟 ----------")
	var game_ps := load("res://scenes/game.tscn") as PackedScene
	var game_inst: Node = game_ps.instantiate() if game_ps != null else null
	_ok(game_inst != null, "scenes/game.tscn 内嵌加载与实例化正常")
	if game_inst != null:
		game_inst.free()
	var menu_ps := load("res://scenes/main_menu.tscn") as PackedScene
	var menu_inst: Node = menu_ps.instantiate() if menu_ps != null else null
	if menu_inst != null:
		get_tree().root.add_child(menu_inst)
		for _f in range(5):
			await get_tree().process_frame
		_ok(is_instance_valid(menu_inst), "scenes/main_menu.tscn 内嵌 5 帧冒烟正常")
		menu_inst.queue_free()
		await get_tree().process_frame
	else:
		_ok(false, "scenes/main_menu.tscn 内嵌加载失败")


func _report() -> void:
	_restore_save()
	var sorted := _suite_timings.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["ms"]) > int(b["ms"]))
	var top_parts: Array[String] = []
	for i in range(mini(10, sorted.size())):
		var ms_i := int(sorted[i]["ms"])
		var s_flag := "[SLOW]" if (_fast_mode and ms_i > 4000) else ""
		top_parts.append("%s%s(%.1fs)" % [s_flag, str(sorted[i]["name"]), float(ms_i) / 1000.0])
	var total_s := float(Time.get_ticks_msec() - _run_start_ms) / 1000.0
	print("\n[TIMING] 总耗时 %.1fs (%d 套件) | Top10: %s" % [total_s, sorted.size(), ", ".join(top_parts)])
	print("\n========== 测试结果 ==========")
	print("通过 %d 项，失败 %d 项" % [_pass, _fail])
	if _fail > 0:
		print("失败明细：")
		for f in _failures:
			print("  - " + f)
	print("==============================")
