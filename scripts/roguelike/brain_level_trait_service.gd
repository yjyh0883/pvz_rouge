extends RefCounted
class_name BrainLevelTraitService



const TRAITS_BY_BRAIN: = {
	"ocd": [
		{"id": "ocd_t1", "title": "镜面护盾", "desc": "对称植物受啃伤 -15%", "min_level": 2, "stat_mods": {"plant_hp_pct": 0.12}, "special": "ocd_mirror_shield"}, 
		{"id": "ocd_t2", "title": "宽限延展", "desc": "单边罚降半且宽限 +4s", "min_level": 3, "stat_mods": {"attack_speed_pct": 0.1}, "special": "ocd_grace_plus"}, 
		{"id": "ocd_t3", "title": "完美执念", "desc": "永久层上限15，每波免1次超时", "min_level": 5, "stat_mods": {"damage_pct": 0.16, "crit_chance": 0.05}, "special": "ocd_perm_cap"}, 
	], 
	"minimalist": [
		{"id": "mini_t1", "title": "精兵余波", "desc": "上限+2株；击杀僵尸溢出伤害70%震荡110px内最多3敌(30~260，首领减半)", "min_level": 2, "stat_mods": {"crit_chance": 0.06}, "special": "minimalist_cap"}, 
		{"id": "mini_t2", "title": "叠种扩爆", "desc": "同名叠种上限提至✦4；✦2及以上植物暴击爆裂扩至135px/60%伤", "min_level": 3, "stat_mods": {"damage_pct": 0.1}, "special": "minimalist_stack"}, 
		{"id": "mini_t3", "title": "十全精锐", "desc": "上限再+2、叠种至✦6；每层叠种+4%暴击/+8%暴伤，暴击爆裂附0.6s 25%减速", "min_level": 5, "stat_mods": {"damage_pct": 0.14, "attack_speed_pct": 0.1}, "special": "minimalist_cap_plus"}, 
	], 
	"monochrome": [
		{"id": "mono_t1", "title": "宽容谱系", "desc": "免罚家族上限 2->3 族", "min_level": 2, "stat_mods": {"damage_pct": 0.12}, "special": "mono_kind_cap"}, 
		{"id": "mono_t2", "title": "八向族脉", "desc": "斜角8邻接也可触发同族共鸣", "min_level": 3, "stat_mods": {"sun_efficiency": 0.12}, "special": "mono_diag"}, 
		{"id": "mono_t3", "title": "纯粹族长", "desc": "场上任一家族满4株全队暴击+12%", "min_level": 5, "stat_mods": {"attack_speed_pct": 0.12, "plant_hp_pct": 0.12}, "special": "mono_cluster_crit"}, 
	], 
	"miser": [
		{"id": "miser_t1", "title": "金库扩容", "desc": "结转上限+25、转金上限+10(至35G)", "min_level": 2, "stat_mods": {"sun_efficiency": 0.1}, "special": "miser_carry_cap"}, 
		{"id": "miser_t2", "title": "蓄阳复利", "desc": "种植萎靡减半(0.4s)，囤阳增伤上限54%(900☀)", "min_level": 3, "stat_mods": {"harvesting": 12.0}, "special": "miser_hoard_plus"}, 
		{"id": "miser_t3", "title": "守财霸主", "desc": "移除商店+5%加价，波末利息升至5%(上限18G)", "min_level": 5, "stat_mods": {"damage_pct": 0.16, "crit_chance": 0.05}, "special": "miser_interest_plus"}, 
	], 
	"hyperactive": [
		{"id": "hyper_t1", "title": "铲除专家", "desc": "铲除返还阳光 +10% (封顶75%)", "min_level": 2, "stat_mods": {"attack_speed_pct": 0.1}, "special": "hyper_refund"}, 
		{"id": "hyper_t2", "title": "双联孢子", "desc": "连击孢子双发并附带 15% 减速", "min_level": 3, "stat_mods": {"damage_pct": 0.06}, "special": "hyper_double_spore"}, 
		{"id": "hyper_t3", "title": "多动风暴", "desc": "走神惩罚减半(-6%伤/-4%速)且连击上限升至12层", "min_level": 5, "stat_mods": {"damage_pct": 0.12, "attack_speed_pct": 0.08}, "special": "hyper_stack_cap"}, 
	], 
	"warlord": [
		{"id": "warlord_t1", "title": "战利扩容", "desc": "阳光上限+301(至1300)，攻击汲阳升至+3☀(18/s)、击杀爆球+20%", "min_level": 2, "stat_mods": {"harvesting": 15.0}, "special": "warlord_sun_plus"}, 
		{"id": "warlord_t2", "title": "擒王悬赏", "desc": "阳光上限+350(至1650)，精英/首领汲阳上限翻倍且双倍爆球+6G", "min_level": 3, "stat_mods": {"damage_pct": 0.08, "crit_chance": 0.05}, "special": "warlord_elite_bounty"}, 
		{"id": "warlord_t3", "title": "战火铸金", "desc": "阳光上限+350(至2000，汲阳22/s)，满槽每溢25☀铸+1G(限25G)，击杀3s攻速+12%", "min_level": 5, "stat_mods": {"damage_pct": 0.1, "plant_hp_pct": 0.12}, "special": "warlord_frenzy"}, 
	], 
	"masochist": [
		{"id": "maso_t1", "title": "倒刺铁板", "desc": "荆棘反伤提至1.8%最大生命(10~140)并附带1s 30%减速", "min_level": 2, "stat_mods": {"plant_hp_pct": 0.14}, "special": "maso_thorns_slow"}, 
		{"id": "maso_t2", "title": "创可贴急救", "desc": "任意植物首次血量低于50%时自动回复25%最大生命", "min_level": 3, "stat_mods": {"damage_pct": 0.1}, "special": "maso_def_regen"}, 
		{"id": "maso_t3", "title": "越战越勇", "desc": "硬汉战意上限升至10层，每次铁头震击全卡冷却-1.2s", "min_level": 5, "stat_mods": {"plant_hp_pct": 0.16, "attack_speed_pct": 0.08}, "special": "maso_stack_cap"}, 
	], 
	"chaos_seed": [
		{"id": "chaos_t1", "title": "定向育种", "desc": "盲盒产物费用不低于原卡且同职能权重提升", "min_level": 2, "stat_mods": {"attack_speed_pct": 0.08}, "special": "chaos_targeted"}, 
		{"id": "chaos_t2", "title": "跨阶奇迹", "desc": "盲盒产物25%临时+1阶且奇迹上限额外+50☀", "min_level": 3, "stat_mods": {"damage_pct": 0.08}, "special": "chaos_tier_jump"}, 
		{"id": "chaos_t3", "title": "混沌绽放", "desc": "盲盒强化升至+25%且奇迹概率翻倍(16%)", "min_level": 5, "stat_mods": {"damage_pct": 0.1, "plant_hp_pct": 0.1}, "special": "chaos_bloom"}, 
	], 
	"bipolar": [
		{"id": "bipolar_t1", "title": "冰火律动", "desc": "[R]切换冷却降至2.5s，每次切态返还+15☀", "min_level": 2, "stat_mods": {"sun_efficiency": 0.12}, "special": "bipolar_fast_cd"}, 
		{"id": "bipolar_t2", "title": "热胀冷缩", "desc": "切入烈焰引爆减速僵尸伤害升至90并击退35px", "min_level": 3, "stat_mods": {"damage_pct": 0.12}, "special": "bipolar_pulse"}, 
		{"id": "bipolar_t3", "title": "极寒炽阳", "desc": "寒冰态不降伤，烈焰态不降产阳", "min_level": 5, "stat_mods": {"attack_speed_pct": 0.1, "plant_hp_pct": 0.1}, "special": "bipolar_mastery"}, 
	], 
	"tactician": [
		{"id": "tactician_t1", "title": "快手调度", "desc": "手套冷却降至4.0s，集火冷却降至7.0s", "min_level": 2, "stat_mods": {"attack_speed_pct": 0.04}, "special": "tactician_glove_cd"}, 
		{"id": "tactician_t2", "title": "战地整备", "desc": "十字中心回血25%且超频延至6s", "min_level": 3, "stat_mods": {"damage_pct": 0.06}, "special": "tactician_glove_heal"}, 
		{"id": "tactician_t3", "title": "全域指令", "desc": "全图集火转移、爆破上限+1、解除生命惩罚", "min_level": 5, "stat_mods": {"crit_chance": 0.08, "plant_hp_pct": 0.12}, "special": "tactician_global_focus"}, 
	], 
}


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml: = Engine.get_main_loop() as SceneTree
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
	var rd: = _rd(run_data)
	var out: Array[String] = []
	if rd == null:
		return out
	for tid_v in (rd.get("brain_traits") as Array if rd.get("brain_traits") is Array else []):
		out.append(str(tid_v))
	return out


static func has_trait(run_data: Node, trait_id: String) -> bool:
	return trait_id in get_owned_traits(run_data)


static func has_special(run_data: Node, special_id: String) -> bool:
	var rd: = _rd(run_data)
	if rd == null:
		return false
	var bid: = str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t: = get_trait(bid, tid)
		if str(t.get("special", "")) == special_id:
			return true
	return false


static func is_trait_owned(run_data: Node, trait_id: String) -> bool:
	return trait_id in get_owned_traits(run_data)


static func roll_available_trait(run_data: Node, player_level: int) -> Dictionary:
	var rd: = _rd(run_data)
	if rd == null:
		return {}
	var bid: = str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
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
	var desc: = str(trait_data.get("desc", ""))
	if desc != "":
		stat_parts.append(desc)
	var label: = "，".join(stat_parts) if not stat_parts.is_empty() else "大脑特性觉醒"
	return {
		"kind": "brain_trait", "stat": "brain_trait", "val": 1.0, 
		"trait_id": str(trait_data["id"]), "title": str(trait_data["title"]), 
		"stat_label": label, "rarity": "rare", "arch_name": brain_name, 
		"slot_role": "pivot", 
	}


static func apply_trait(run_data: Node, trait_data: Dictionary) -> bool:
	if run_data == null or trait_data.is_empty():
		return false
	var tid: = str(trait_data.get("trait_id", trait_data.get("id", "")))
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
	var rd: = _rd(run_data)
	if rd == null:
		return out
	var bid: = str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t: = get_trait(bid, tid)
		var mods: Dictionary = t.get("stat_mods", {}) as Dictionary
		for k in mods:
			out[k] = float(out.get(k, 0.0)) + float(mods[k])
	return out


static func get_owned_trait_names(run_data: Node = null) -> Array[String]:
	var out: Array[String] = []
	var rd: = _rd(run_data)
	if rd == null:
		return out
	var bid: = str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	for tid in get_owned_traits(rd):
		var t: = get_trait(bid, tid)
		if not t.is_empty():
			out.append(str(t.get("title", tid)))
	return out


static func format_trait_summary(run_data: Node = null) -> String:
	var names: = get_owned_trait_names(run_data)
	return "大脑特性：" + "、".join(names) if not names.is_empty() else "大脑特性：升级后解锁"


static func get_minimalist_plant_cap(run_data: Node = null) -> int:
	var rd: = _rd(run_data)
	return 12 + (2 if has_special(rd, "minimalist_cap") else 0) + (2 if has_special(rd, "minimalist_cap_plus") else 0)


static func get_minimalist_stack_cap(run_data: Node = null) -> int:
	var rd: = _rd(run_data)
	if has_special(rd, "minimalist_cap_plus"):
		return 6
	if has_special(rd, "minimalist_stack"):
		return 4
	return 2
