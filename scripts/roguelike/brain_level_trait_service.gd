extends RefCounted
class_name BrainLevelTraitService

## 各大倾向大脑升级专属特性：随大脑等级解锁、可在升级 4 选 1 中获取，永久生效

const TRAITS_BY_BRAIN := {
	"ocd": [
		{"id": "ocd_t1", "title": "镜面护盾", "desc": "对称植物受啃伤 -15%", "min_level": 2, "stat_mods": {"plant_hp_pct": 0.12}, "special": "ocd_mirror_shield"},
		{"id": "ocd_t2", "title": "宽限延展", "desc": "单边罚降半且宽限 +4s", "min_level": 3, "stat_mods": {"attack_speed_pct": 0.10}, "special": "ocd_grace_plus"},
		{"id": "ocd_t3", "title": "完美执念", "desc": "永久层上限15，每波免1次超时", "min_level": 5, "stat_mods": {"damage_pct": 0.16, "crit_chance": 0.05}, "special": "ocd_perm_cap"},
	],
	"minimalist": [
		{"id": "mini_t1", "title": "精炼扩容", "desc": "植物上限 +2 株", "min_level": 2, "stat_mods": {"plant_hp_pct": 0.12}, "special": "minimalist_cap"},
		{"id": "mini_t2", "title": "精兵叠种", "desc": "同名叠种至✦3(不占上限)，每层伤+28%/速+15%/血+35%并回满", "min_level": 3, "stat_mods": {"damage_pct": 0.08}, "special": "minimalist_stack"},
		{"id": "mini_t3", "title": "极致单株", "desc": "上限再+2、叠种至✦5，暴击阈值放宽至<=10株", "min_level": 5, "stat_mods": {"damage_pct": 0.16, "attack_speed_pct": 0.10}, "special": "minimalist_cap_plus"},
	],
	"monochrome": [
		{"id": "mono_t1", "title": "宽容谱系", "desc": "免罚家族上限 2->3 族", "min_level": 2, "stat_mods": {"damage_pct": 0.12}, "special": "mono_kind_cap"},
		{"id": "mono_t2", "title": "八向族脉", "desc": "斜角8邻接也可触发同族共鸣", "min_level": 3, "stat_mods": {"sun_efficiency": 0.12}, "special": "mono_diag"},
		{"id": "mono_t3", "title": "纯粹族长", "desc": "场上任一家族满4株全队暴击+12%", "min_level": 5, "stat_mods": {"attack_speed_pct": 0.12, "plant_hp_pct": 0.12}, "special": "mono_cluster_crit"},
	],
	"miser": [
		{"id": "miser_t1", "title": "金库扩容", "desc": "结转上限+25、转金上限+10", "min_level": 2, "stat_mods": {"sun_efficiency": 0.10}, "special": "miser_carry_cap"},
		{"id": "miser_t2", "title": "蓄阳复利", "desc": "种植萎靡减半(0.6s)，囤阳增伤上限54%", "min_level": 3, "stat_mods": {"harvesting": 12.0}, "special": "miser_hoard_plus"},
		{"id": "miser_t3", "title": "守财霸主", "desc": "移除商店+10%加价，波末返5%利息(上限15G)", "min_level": 5, "stat_mods": {"damage_pct": 0.16, "crit_chance": 0.05}, "special": "miser_interest_plus"},
	],
	"hyperactive": [
		{"id": "hyper_t1", "title": "铲除专家", "desc": "铲除返还阳光 +10% (至80%)", "min_level": 2, "stat_mods": {"attack_speed_pct": 0.10}, "special": "hyper_refund"},
		{"id": "hyper_t2", "title": "双联孢子", "desc": "连击孢子双发并附带 15% 减速", "min_level": 3, "stat_mods": {"damage_pct": 0.06}, "special": "hyper_double_spore"},
		{"id": "hyper_t3", "title": "多动风暴", "desc": "走神惩罚减半且连击上限升至12层", "min_level": 5, "stat_mods": {"damage_pct": 0.12, "attack_speed_pct": 0.08}, "special": "hyper_stack_cap"},
	],
	"warlord": [
		{"id": "warlord_t1", "title": "战利扩容", "desc": "阳光上限+301(至1300)，攻击汲阳升至+3☀(18/s)、击杀爆球+20%", "min_level": 2, "stat_mods": {"harvesting": 15.0}, "special": "warlord_sun_plus"},
		{"id": "warlord_t2", "title": "擒王悬赏", "desc": "阳光上限+350(至1650)，精英/首领汲阳上限翻倍且双倍爆球+6G", "min_level": 3, "stat_mods": {"damage_pct": 0.08, "crit_chance": 0.05}, "special": "warlord_elite_bounty"},
		{"id": "warlord_t3", "title": "战火铸金", "desc": "阳光上限+350(至2000，汲阳22/s)，满槽每溢25☀铸+1G(限25G)，击杀3s攻速+12%", "min_level": 5, "stat_mods": {"damage_pct": 0.10, "plant_hp_pct": 0.12}, "special": "warlord_frenzy"},
	],
	"masochist": [
		{"id": "maso_t1", "title": "刺棘寒甲", "desc": "受啃反伤附带 0.8s 25% 减速", "min_level": 2, "stat_mods": {"plant_hp_pct": 0.14}, "special": "maso_thorns_slow"},
		{"id": "maso_t2", "title": "铁壁回生", "desc": "防御株每受击8次回12%已损生命", "min_level": 3, "stat_mods": {"damage_pct": 0.10}, "special": "maso_def_regen"},
		{"id": "maso_t3", "title": "痛觉狂潮", "desc": "痛觉充能上限升至12层", "min_level": 5, "stat_mods": {"plant_hp_pct": 0.16, "attack_speed_pct": 0.08}, "special": "maso_stack_cap"},
	],
	"gambler": [
		{"id": "gambler_t1", "title": "千术骰子", "desc": "走火率减半(5%)且每波+1免费刷新", "min_level": 2, "stat_mods": {"crit_chance": 0.06}, "special": "gambler_loaded_dice"},
		{"id": "gambler_t2", "title": "赌徒上限", "desc": "暴击上限95%且暴击掉金/阳翻倍", "min_level": 3, "stat_mods": {"damage_pct": 0.08}, "special": "gambler_crit_cap"},
		{"id": "gambler_t3", "title": "豪赌之神", "desc": "暴击倍率+0.35x并解锁商店锁定", "min_level": 5, "stat_mods": {"crit_chance": 0.10, "damage_pct": 0.10}, "special": "gambler_crit_dmg"},
	],
	"bipolar": [
		{"id": "bipolar_t1", "title": "极速切态", "desc": "[R]切换冷却降至 2.8s", "min_level": 2, "stat_mods": {"sun_efficiency": 0.12}, "special": "bipolar_fast_cd"},
		{"id": "bipolar_t2", "title": "双相脉冲", "desc": "切态释放全屏击退脉冲并 +15☀", "min_level": 3, "stat_mods": {"damage_pct": 0.12}, "special": "bipolar_pulse"},
		{"id": "bipolar_t3", "title": "情绪主宰", "desc": "蓝态不降伤，红态保留50%产阳", "min_level": 5, "stat_mods": {"attack_speed_pct": 0.10, "plant_hp_pct": 0.10}, "special": "bipolar_mastery"},
	],
	"tactician": [
		{"id": "tactician_t1", "title": "战术手腕", "desc": "手套冷却 -1.5 秒", "min_level": 2, "stat_mods": {"attack_speed_pct": 0.06}, "special": "tactician_glove_cd"},
		{"id": "tactician_t2", "title": "机动整备", "desc": "手套移位回血30%且超频延至5s", "min_level": 3, "stat_mods": {"damage_pct": 0.12}, "special": "tactician_glove_heal"},
		{"id": "tactician_t3", "title": "全局集火", "desc": "集火无视距离转跳最高血僵尸，静止阈值55s", "min_level": 5, "stat_mods": {"crit_chance": 0.06, "plant_hp_pct": 0.10}, "special": "tactician_global_focus"},
	],
}


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func get_traits_for_brain(brain_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t_v in TRAITS_BY_BRAIN.get(brain_id, []):
		out.append((t_v as Dictionary).duplicate(true))
	return out


static func get_trait(brain_id: String, trait_id: String) -> Dictionary:
	for t_v in TRAITS_BY_BRAIN.get(brain_id, []):
		var t: Dictionary = t_v
		if str(t.get("id", "")) == trait_id:
			return t.duplicate(true)
	return {}


static func get_owned_traits(run_data: Node = null) -> Array[String]:
	var rd := _rd(run_data)
	var out: Array[String] = []
	if rd == null:
		return out
	for tid_v in (rd.get("brain_traits") as Array if rd.get("brain_traits") is Array else []):
		out.append(str(tid_v))
	return out


static func has_trait(run_data: Node, trait_id: String) -> bool:
	return trait_id in get_owned_traits(run_data)


static func has_special(run_data: Node, special_id: String) -> bool:
	var rd := _rd(run_data)
	if rd == null:
		return false
	var bid := str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t := get_trait(bid, tid)
		if str(t.get("special", "")) == special_id:
			return true
	return false


static func is_trait_owned(run_data: Node, trait_id: String) -> bool:
	return trait_id in get_owned_traits(run_data)


static func roll_available_trait(run_data: Node, player_level: int) -> Dictionary:
	var rd := _rd(run_data)
	if rd == null:
		return {}
	var bid := str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	if bid == "":
		return {}
	for t in get_traits_for_brain(bid):
		if is_trait_owned(rd, str(t["id"])):
			continue
		if player_level >= int(t.get("min_level", 2)):
			return t
	return {}


static func make_choice_card(trait_data: Dictionary, brain_name: String) -> Dictionary:
	var stat_parts: Array[String] = []
	var mods: Dictionary = trait_data.get("stat_mods", {}) as Dictionary
	for k in StatPipeline.STAT_KEYS:
		if mods.has(k):
			stat_parts.append("%s %s" % [StatPipeline.STAT_NAMES.get(k, k), StatPipeline.format_stat_value(k, float(mods[k]))])
	var desc := str(trait_data.get("desc", ""))
	if desc != "":
		stat_parts.append(desc)
	var label := "，".join(stat_parts) if not stat_parts.is_empty() else "大脑特性觉醒"
	return {
		"kind": "brain_trait", "stat": "brain_trait", "val": 1.0,
		"trait_id": str(trait_data["id"]), "title": str(trait_data["title"]),
		"stat_label": label, "rarity": "rare", "arch_name": brain_name,
		"slot_role": "pivot",
	}


static func apply_trait(run_data: Node, trait_data: Dictionary) -> bool:
	if run_data == null or trait_data.is_empty():
		return false
	var tid := str(trait_data.get("trait_id", trait_data.get("id", "")))
	if tid == "":
		return false
	var arr: Array[String] = []
	for v in (run_data.get("brain_traits") as Array if run_data.get("brain_traits") is Array else []):
		arr.append(str(v))
	if tid in arr:
		return false
	arr.append(tid)
	run_data.set("brain_traits", arr)
	return true


static func get_stat_bonuses(run_data: Node = null) -> Dictionary:
	var out: Dictionary = {}
	var rd := _rd(run_data)
	if rd == null:
		return out
	var bid := str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t := get_trait(bid, tid)
		var mods: Dictionary = t.get("stat_mods", {}) as Dictionary
		for k in mods:
			out[k] = float(out.get(k, 0.0)) + float(mods[k])
	return out


static func get_owned_trait_names(run_data: Node = null) -> Array[String]:
	var out: Array[String] = []
	var rd := _rd(run_data)
	if rd == null:
		return out
	var bid := str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t := get_trait(bid, tid)
		if not t.is_empty():
			out.append(str(t.get("title", tid)))
	return out


static func format_trait_summary(run_data: Node = null) -> String:
	var names := get_owned_trait_names(run_data)
	return "大脑特性：" + "、".join(names) if not names.is_empty() else "大脑特性：升级后解锁"


static func get_minimalist_plant_cap(run_data: Node = null) -> int:
	var rd := _rd(run_data)
	return 12 + (2 if has_special(rd, "minimalist_cap") else 0) + (2 if has_special(rd, "minimalist_cap_plus") else 0)


static func get_minimalist_stack_cap(run_data: Node = null) -> int:
	var rd := _rd(run_data)
	if has_special(rd, "minimalist_cap_plus"):
		return 5
	if has_special(rd, "minimalist_stack"):
		return 3
	return 0
