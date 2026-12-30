extends RefCounted
class_name LawnPotionScalingHelper

## 主线草坪魔药动态数值与卡片文案统一数据源（零 Autoload 静态引用）
## 单一四档查表：D0 休闲 / D1 标准 A0–6 / D2 困难或标准 A7–11 / D3 噩梦或标准 A12–15
## 不二次叠乘难度倍率；无尽旅行按轮数独立定档，不随循环幕号回退。

const RAGE_ZOMBIE_SPEED: Array[float] = [1.25, 1.30, 1.35, 1.40]
const RAGE_ZOMBIE_BITE: Array[float] = [1.30, 1.40, 1.45, 1.50]
const RAGE_PLANT_DOT_PCT: Array[float] = [0.02, 0.03, 0.04, 0.045]

const GEL_ZOMBIE_PCT: Array[float] = [0.20, 0.25, 0.28, 0.30]
const GEL_ZOMBIE_MIN: Array[float] = [80.0, 110.0, 130.0, 150.0]
const GEL_ZOMBIE_MAX: Array[float] = [1600.0, 2200.0, 2600.0, 3000.0]
const GEL_ARMOR_WEIGHT: float = 0.30
const GEL_BOSS_MULT: float = 0.50
const GEL_LOW_HP_CAP_RATIO: float = 0.50

const GEL_PLANT_NORMAL_PCT: float = 0.35
const GEL_PLANT_NORMAL_MIN: float = 160.0
const GEL_PLANT_NORMAL_MAX: float = 1200.0
const GEL_PLANT_DEFENDER_PCT: float = 0.30
const GEL_PLANT_DEFENDER_MIN: float = 160.0
const GEL_PLANT_DEFENDER_MAX: float = 4000.0

const CLOAK_STAGE_1: Array[float] = [1.8, 2.2, 2.5, 2.8]
const CLOAK_STAGE_2: Array[float] = [2.4, 2.8, 3.1, 3.4]
const CLOAK_STAGE_3: Array[float] = [3.0, 3.4, 3.7, 4.0]
const CLOAK_BOSS_MULT: float = 0.50
const CLOAK_BOSS_MAX_SEC: float = 2.0

const CATALYST_ZOMBIE_SPEED: Array[float] = [1.20, 1.25, 1.30, 1.35]
const CATALYST_ZOMBIE_BLAST_PCT: Array[float] = [0.15, 0.22, 0.27, 0.32]
const CATALYST_ZOMBIE_BLAST_MIN: Array[float] = [45.0, 65.0, 80.0, 95.0]
const CATALYST_ZOMBIE_DEFENDER_MULT: float = 0.50
const CATALYST_PLANT_SPLASH_PCT: Array[float] = [0.18, 0.25, 0.30, 0.35]

const PUDDLE_WEAKEN_MULT: float = 0.65
const POTION_SPEED_CAP_RATIO: float = 2.20
const DEFENDER_PLANT_IDS: Array[String] = ["wallnut", "tall_nut", "pumpkin", "giant_wallnut", "cob_cannon"]


static func _resolve_rd(rd: Node = null) -> Node:
	if rd != null and is_instance_valid(rd):
		return rd
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("RunData")


static func resolve_tier_index(rd: Node = null) -> int:
	var r: Node = _resolve_rd(rd)
	var diff_id: String = str(r.get("difficulty_id")) if r != null else "normal"
	match diff_id:
		"casual":
			return 0
		"nightmare":
			return 3
		"hard":
			return 2
		_:
			var asc: int = AscensionConfig.get_level(r)
			if asc >= 12:
				return 3
			if asc >= 7:
				return 2
			return 1


static func resolve_progress_stage(rd: Node = null) -> int:
	var r: Node = _resolve_rd(rd)
	if r == null:
		return 1
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	var travel_v: Variant = mods.get("travel", null)
	if travel_v is Dictionary and bool((travel_v as Dictionary).get("active", false)):
		return _travel_round_to_stage(int((travel_v as Dictionary).get("round", 1)))
	var wmod_v: Variant = r.get("next_wave_mod")
	if wmod_v is Dictionary:
		var wm: Dictionary = wmod_v as Dictionary
		if bool(wm.get("travel_mode", false)):
			return _travel_round_to_stage(int(wm.get("travel_round", 1)))
	if r.has_method("get_pending_map_node"):
		var pn: Variant = r.call("get_pending_map_node")
		if pn is MapNode and (pn as MapNode).wave_mod is Dictionary:
			var pwm: Dictionary = (pn as MapNode).wave_mod
			if bool(pwm.get("travel_mode", false)):
				return _travel_round_to_stage(int(pwm.get("travel_round", 1)))
	return clampi(int(r.get("current_act")), 1, 3)


static func _travel_round_to_stage(round_num: int) -> int:
	if round_num <= 6:
		return 1
	if round_num <= 12:
		return 2
	return 3


static func get_battle_params(rd: Node = null) -> Dictionary:
	var tier: int = clampi(resolve_tier_index(rd), 0, 3)
	var stage: int = clampi(resolve_progress_stage(rd), 1, 3)
	var cloak_tbl: Array[float] = CLOAK_STAGE_1 if stage == 1 else (CLOAK_STAGE_2 if stage == 2 else CLOAK_STAGE_3)
	return {
		"tier": tier,
		"stage": stage,
		"rage_spd": RAGE_ZOMBIE_SPEED[tier],
		"rage_bite": RAGE_ZOMBIE_BITE[tier],
		"rage_plant_dot": RAGE_PLANT_DOT_PCT[tier],
		"gel_pct": GEL_ZOMBIE_PCT[tier],
		"gel_min": GEL_ZOMBIE_MIN[tier],
		"gel_max": GEL_ZOMBIE_MAX[tier],
		"cloak_sec": cloak_tbl[tier],
		"catalyst_spd": CATALYST_ZOMBIE_SPEED[tier],
		"catalyst_blast_pct": CATALYST_ZOMBIE_BLAST_PCT[tier],
		"catalyst_blast_min": CATALYST_ZOMBIE_BLAST_MIN[tier],
		"catalyst_plant_splash": CATALYST_PLANT_SPLASH_PCT[tier],
	}


static func is_defender_or_large_plant(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd: PlantData = plant.get("plant_data") as PlantData
	if pd == null:
		return false
	if pd.plant_type == "defender" or (pd.plant_id in DEFENDER_PLANT_IDS):
		return true
	return PlantData.node_occupies_multiple_cells(plant)


static func is_boss_zombie(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	if bool(zb.get("is_boss")):
		return true
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	return zd != null and (zd.zombie_id in SquadPoolExtended.BOSS_ONLY_IDS)


static func compute_zombie_gel_shield(zb: Node, params: Dictionary, is_puddle: bool = false) -> float:
	if zb == null or not is_instance_valid(zb):
		return 0.0
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	if zd == null:
		return float(params.get("gel_min", 110.0))
	var hp_mult: float = maxf(0.1, float(zb.get("custom_hp_mult")))
	var max_body: float = float(zb.get_meta("affix_max_hp", zd.max_health * hp_mult))
	var base_armor: float = (zd.armor_health * hp_mult) if zd.is_armored else 0.0
	var max_armor: float = maxf(float(zb.get_meta("affix_max_armor", base_armor)), float(zb.get("current_armor_health")))
	var total_ehp: float = maxf(1.0, max_body + max_armor)
	var calc_hp: float = max_body + max_armor * GEL_ARMOR_WEIGHT
	var raw: float = clampf(calc_hp * float(params.get("gel_pct", 0.25)), float(params.get("gel_min", 110.0)), float(params.get("gel_max", 2200.0)))
	raw = minf(raw, total_ehp * GEL_LOW_HP_CAP_RATIO)
	if is_boss_zombie(zb):
		raw *= GEL_BOSS_MULT
	if is_puddle:
		raw *= PUDDLE_WEAKEN_MULT
	return maxf(1.0, roundf(raw))


static func compute_plant_gel_shield(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant):
		return GEL_PLANT_NORMAL_MIN
	var max_hp: float = maxf(1.0, float(plant.get("max_effective_health")))
	if is_defender_or_large_plant(plant):
		return roundf(clampf(max_hp * GEL_PLANT_DEFENDER_PCT, GEL_PLANT_DEFENDER_MIN, GEL_PLANT_DEFENDER_MAX))
	return roundf(clampf(max_hp * GEL_PLANT_NORMAL_PCT, GEL_PLANT_NORMAL_MIN, GEL_PLANT_NORMAL_MAX))


static func compute_cloak_duration(zb: Node, params: Dictionary, is_puddle: bool = false) -> float:
	var dur: float = float(params.get("cloak_sec", 2.8))
	if is_boss_zombie(zb):
		dur = minf(CLOAK_BOSS_MAX_SEC, dur * CLOAK_BOSS_MULT)
	if is_puddle:
		dur *= PUDDLE_WEAKEN_MULT
	return maxf(0.5, dur)


static func compute_catalyst_zombie_blast_damage(plant: Node, params: Dictionary, is_puddle: bool = false) -> float:
	if plant == null or not is_instance_valid(plant):
		return 0.0
	var max_hp: float = maxf(1.0, float(plant.get("max_effective_health")))
	var dmg: float = maxf(float(params.get("catalyst_blast_min", 65.0)), max_hp * float(params.get("catalyst_blast_pct", 0.22)))
	if is_defender_or_large_plant(plant):
		dmg *= CATALYST_ZOMBIE_DEFENDER_MULT
	if is_puddle:
		dmg *= PUDDLE_WEAKEN_MULT
	return maxf(1.0, roundf(dmg))


static func compute_plant_catalyst_refund(plant: Node) -> int:
	if plant == null or not is_instance_valid(plant):
		return 0
	var paid: int = 0
	if plant.has_meta("actual_sun_paid"):
		paid = int(plant.get_meta("actual_sun_paid", 0))
	elif bool(plant.get_meta("from_conveyor", false)):
		paid = 0
	else:
		var pd: PlantData = plant.get("plant_data") as PlantData
		paid = pd.sun_cost if pd != null else 0
	if paid <= 0:
		return 0
	var raw: int = int(round(float(paid) * 0.30 / 5.0)) * 5
	return clampi(maxi(5, raw), 5, mini(50, paid))


static func format_card_copy(pid: String, is_puddle: bool = false, rd: Node = null) -> Dictionary:
	var p: Dictionary = get_battle_params(rd)
	var wm: float = PUDDLE_WEAKEN_MULT if is_puddle else 1.0
	match pid:
		IZombiePotionCatalog.RAGE:
			var zs_pct: int = int(round((float(p["rage_spd"]) - 1.0) * wm * 100.0))
			var zb_pct: int = int(round((float(p["rage_bite"]) - 1.0) * wm * 100.0))
			var dot_str: String = _fmt_pct(float(p["rage_plant_dot"]) * 100.0)
			return {
				"zombie": "速+%d%% 咬+%d%%(5s)，后滞缓2s" % [zs_pct, zb_pct],
				"plant": "4s速+25%%，后-20%% 掉%s%%/s" % dot_str,
			}
		IZombiePotionCatalog.GEL:
			var gp_pct: int = int(round(float(p["gel_pct"]) * wm * 100.0))
			return {
				"zombie": "%d%%折算盾·清冰控·盾免磁" % gp_pct,
				"plant": "获血盾·速-30% 装+25% 禁移",
			}
		IZombiePotionCatalog.CLOAK:
			var c_sec: float = float(p["cloak_sec"]) * wm
			return {
				"zombie": "隐身%.1fs(Boss≤2s)·啃咬显形" % c_sec,
				"plant": "免远程4s·伤-20% 射程减半",
			}
		IZombiePotionCatalog.CATALYST:
			var cs_pct: int = int(round((float(p["catalyst_spd"]) - 1.0) * wm * 100.0))
			var cb_pct: int = int(round(float(p["catalyst_blast_pct"]) * wm * 100.0))
			var cp_pct: int = int(round(float(p["catalyst_plant_splash"]) * 100.0))
			return {
				"zombie": "速+%d%%(6s)·死炸上下%d%%血" % [cs_pct, cb_pct],
				"plant": "返30%%实付·5s爆伤邻%d%%血" % cp_pct,
			}
		_:
			return {"zombie": "", "plant": ""}


static func _fmt_pct(val: float) -> String:
	var r: float = roundf(val * 10.0) / 10.0
	if is_equal_approx(r, roundf(r)):
		return "%d" % int(roundf(r))
	return "%.1f" % r
