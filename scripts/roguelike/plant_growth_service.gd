extends RefCounted
class_name PlantGrowthService



const MAX_TIER: = 4
const EXP_TO_NEXT: = {1: 1, 2: 3, 3: 4}
const CARD_EXP_VALUE: = {1: 1, 2: 2, 3: 4, 4: 6}
const MAX_OVERFLOW_BRAIN_CELLS: = 80

const TIER_MULT: = {1: 1.0, 2: 1.22, 3: 1.48, 4: 1.80}
const TIER_CD_MULT: = {1: 1.0, 2: 0.85, 3: 0.75, 4: 0.65}
const TIER_ATK_CD_MULT: = {1: 1.0, 2: 0.93, 3: 0.86, 4: 0.80}
const TIER_COLORS: = {
	1: Color(0.86, 0.88, 0.84, 1.0), 
	2: Color(0.32, 0.72, 1.0, 1.0), 
	3: Color(0.76, 0.4, 1.0, 1.0), 
	4: Color(1.0, 0.82, 0.18, 1.0), 
}

const TIER_TRAITS: = {
	"peashooter": {3: {"title": "穿透豌豆", "desc": "3阶：豌豆穿透 1 敌(后续80%伤)"}, 4: {"title": "重型穿透", "desc": "4阶：豌豆穿透 2 敌，阳光-50"}}, 
	"sunflower": {3: {"title": "双生向阳", "desc": "3阶：产阳45%额外产出1颗"}, 4: {"title": "烈阳丰收", "desc": "4阶：80%双产阳光，消耗降至25☀"}}, 
	"wallnut": {3: {"title": "荆棘反伤", "desc": "3阶：被啃反伤28并减速30%"}, 4: {"title": "再生铁壁", "desc": "4阶：反伤48，每4s回血6%，消耗25☀"}}, 
	"snow_pea": {3: {"title": "寒霜溅射", "desc": "3阶：命中85px溅射40%伤并减速"}, 4: {"title": "极寒暴雪", "desc": "4阶：105px溅射55%伤且减速更久"}}, 
	"repeater": {3: {"title": "三连疾射", "desc": "3阶：固定3连发豌豆"}, 4: {"title": "狂风四连", "desc": "4阶：固定3连发，35%触发4连发"}}, 
	"threepeater": {3: {"title": "爆裂豆荚", "desc": "3阶：命中70px溅射45%伤"}, 4: {"title": "聚能散爆", "desc": "4阶：命中85px溅射65%伤"}}, 
	"puff_shroom": {3: {"title": "远程贯通", "desc": "3阶：射程×1.45，孢子穿透1敌"}, 4: {"title": "超距孢子", "desc": "4阶：射程×1.45，孢子穿透2敌"}}, 
	"sun_shroom": {3: {"title": "速熟双孢", "desc": "3阶：成熟时间减半，大号35%双产"}, 4: {"title": "瞬熟丰产", "desc": "4阶：3s极速成熟，大号65%双产"}}, 
	"spikeweed": {3: {"title": "倒刺破甲", "desc": "3阶：减速25%(1.5s)，对护甲×1.40"}, 4: {"title": "重型钢刺", "desc": "4阶：减速35%(2.0s)，对护甲×1.75"}}, 
	"cherry_bomb": {3: {"title": "扩爆回收", "desc": "3阶：范围×1.35，引爆返50☀"}, 4: {"title": "核能回收", "desc": "4阶：范围×1.55，引爆返50☀"}}, 
	"jalapeno": {3: {"title": "余烬回流", "desc": "3阶：伤×1.25，驱雾7s并返25☀"}, 4: {"title": "炼狱回流", "desc": "4阶：伤×1.50，驱雾7s并返50☀"}}, 
	"ice_shroom": {3: {"title": "深寒冻土", "desc": "3阶：冻结+2.0s，全屏伤×2.0"}, 4: {"title": "绝对零度", "desc": "4阶：冻结+3.2s，全屏伤×2.8"}}, 
	"imitater": {3: {"title": "匠心仿制", "desc": "3阶：冷却-25%，阳光-25☀"}, 4: {"title": "大师拟态", "desc": "4阶：冷-35%/阳-25☀，仿制阶数+1(满阶+12%属性)"}}, 
	"potato_mine": {3: {"title": "速熟爆雷", "desc": "3阶：蓄力3.6s，范围×1.35返20☀"}, 4: {"title": "震荡核雷", "desc": "4阶：2.0s破土，范围×1.50返35☀并定身"}}, 
	"fume_shroom": {3: {"title": "寒毒浓雾", "desc": "3阶：射程×1.25，附带20%减速"}, 4: {"title": "破甲腐蚀", "desc": "4阶：射程×1.35/减速30%，对甲×1.45"}}, 
	"tall_nut": {3: {"title": "震荡高壁", "desc": "3阶：反伤38减速35%，承伤180震退同路"}, 4: {"title": "不朽圣壁", "desc": "4阶：反伤60，每3.5s回血7%"}}, 
	"starfruit": {3: {"title": "星轨贯通", "desc": "3阶：星弹提速并穿透1敌"}, 4: {"title": "聚星爆裂", "desc": "4阶：65px溅射45%，30%双轮齐射"}}, 
	"chomper": {3: {"title": "速化消化", "desc": "3阶：消化缩35%，完食回血30%+25☀"}, 4: {"title": "狂噬盛宴", "desc": "4阶：消化缩半、95px溅射，完食回血45%+35☀"}}, 
	"torchwood": {3: {"title": "烈焰焚城", "desc": "3阶：火豆伤2.1×(78px溅射)，反灼42"}, 4: {"title": "幽冥冰焰", "desc": "4阶：普通豆2.4×，冰豆升级1.35×霜焰溅射"}}, 
	"lily_pad": {3: {"title": "生机托莲", "desc": "3阶：上方攻速+18%，每2s回血4%"}, 4: {"title": "碧波护盾", "desc": "4阶：为上方植物提供120点护盾"}}, 
	"flower_pot": {3: {"title": "沃土滋养", "desc": "3阶：盆栽直伤与爆破伤+12%"}, 4: {"title": "聚财盆栽", "desc": "4阶：种植/套底返15☀，全土质通吃"}}, 
	"cattail": {3: {"title": "三刺破盾", "desc": "3阶：每第3轮齐射附加第3刺，对护甲/飞行+35%"}, 4: {"title": "水泽猎手", "desc": "4阶：命中水上僵尸减速35%且伤+20%"}}, 
	"sea_shroom": {3: {"title": "海潮穿透", "desc": "3阶：射程+40%，孢子穿透1敌"}, 4: {"title": "蓄水耐旱", "desc": "4阶：缺水时不枯萎，射程与攻速受轻度减益"}}, 
	"plantern": {3: {"title": "灼目强光", "desc": "3阶：破雾320px，照亮僵尸易伤+12%"}, 4: {"title": "聚光生阳", "desc": "4阶：自身每18s额外产25☀"}}, 
	"umbrella_leaf": {3: {"title": "弹叶反击", "desc": "3阶：挡雹向140px内弹射45伤"}, 4: {"title": "巨伞穹顶", "desc": "4阶：庇护范围扩至3×5"}}, 
	"magnet_shroom": {3: {"title": "双极磁吸", "desc": "3阶：冷却前可连续吸除2件金属甲"}, 4: {"title": "雷暴超载", "desc": "4阶：完成消化时释放3目标感电链"}}, 
	"blover": {3: {"title": "飓风强推", "desc": "3阶：击退+40%，附带1.5s减速35%"}, 4: {"title": "瑞风赐福", "desc": "4阶：顺风期间全队暴击+12%"}}, 
	"pumpkin": {3: {"title": "棘壳护阵", "desc": "3阶：反伤32且壳内植物攻速+12%"}, 4: {"title": "再生震壳", "desc": "4阶：反伤55、每4s回血6%，碎裂震退定身1s"}}, 
	"squash": {3: {"title": "连环重压", "desc": "3阶：压杀后若140px有敌则连跳(伤75%)"}, 4: {"title": "狂震回收", "desc": "4阶：二连跳伤害130%，每击杀返20☀"}}, 
	"kernel_pult": {3: {"title": "重磅黄油", "desc": "3阶：黄油率35%且65px范围溅射定身1.6s"}, 4: {"title": "双粒黄油", "desc": "4阶：黄油率45%且每次额外追投1枚玉米粒"}}, 
	"melon_pult": {3: {"title": "碎甲巨瓜", "desc": "3阶：3×3大溅射65%伤，对护甲×1.25"}, 4: {"title": "双瓜齐落", "desc": "4阶：溅射升至75%，28%概率双连投"}}, 
	"winter_melon": {3: {"title": "凛冬碎冰", "desc": "3阶：溅射68%，命中已减速目标伤+20%"}, 4: {"title": "极冻寒瓜", "desc": "4阶：30%概率直接冻结主目标1.4s"}}, 
	"gloom_shroom": {3: {"title": "致残孢雾", "desc": "3阶：3×3范围+20%，减速25%且对护甲×1.20"}, 4: {"title": "五连绝杀", "desc": "4阶：每次5段连喷，对低血目标伤+30%"}}, 
	"garlic": {3: {"title": "破阵毒蒜", "desc": "3阶：附加4s易伤18%，可撞偏冰车"}, 4: {"title": "腐毒驱散", "desc": "4阶：被啃释放125px毒雾(45伤+30%减速)"}}, 
	"explode_o_nut": {3: {"title": "聚能红核", "desc": "3阶：每承伤150叠层(上限3:范围+10%/伤+12%)，亡语返25☀并定身1.2s"}, 4: {"title": "链式余烬", "desc": "4阶：范围×1.35、对甲×1.35，亡语返40☀并留4s灼烧区"}}, 
	"giant_wallnut": {3: {"title": "泰坦余震", "desc": "3阶：固定减伤15%，震荡扩至165px并对甲×1.40"}, 4: {"title": "不灭巨岩", "desc": "4阶：单次限伤20%，每4s回血5%，被啃反伤60并减速"}}, 
	"marigold": {3: {"title": "金辉聚宝", "desc": "3阶：55%金币，波上限升至28G"}, 4: {"title": "皇冠金盏", "desc": "4阶：80%大金币+25☀，波上限升至36G"}}, 
}


static func get_exp_to_next(tier: int) -> int:
	return int(EXP_TO_NEXT.get(clampi(tier, 1, MAX_TIER), 0))


static func get_card_exp_value(card_tier: int) -> int:
	return int(CARD_EXP_VALUE.get(clampi(card_tier, 1, MAX_TIER), 1))


static func get_tier_color(tier: int) -> Color:
	return TIER_COLORS.get(clampi(tier, 1, MAX_TIER), TIER_COLORS[1])


static func get_tier_stat_mult(tier: int, exp: int = 0) -> float:
	var t: = clampi(tier, 1, MAX_TIER)
	var base: = float(TIER_MULT.get(t, 1.0))
	if t >= MAX_TIER or exp <= 0:
		return base
	var need: = get_exp_to_next(t)
	if need <= 0:
		return base
	var nxt: = float(TIER_MULT.get(t + 1, base))
	var ratio: = clampf(float(exp) / float(need), 0.0, 1.0)
	return lerpf(base, nxt, ratio * 0.6)


static func get_tier_sun_discount(base_cost: int, tier: int, plant_id: String = "") -> int:
	var t: = clampi(tier, 1, MAX_TIER)
	var disc: = 0
	if t >= 2 and base_cost >= 75:
		disc += 25
	if t >= 4:
		if base_cost >= 150 or plant_id == "peashooter":
			disc += 25
		elif base_cost == 50:
			disc += 25
	return disc


static func get_pod_upgrade_cost(tier: int) -> int:
	return 35 if tier <= 1 else (60 if tier == 2 else (95 if tier == 3 else 40))


static func get_decompose_exp(tier: int, exp: int = 0) -> int:
	var t: = clampi(tier, 1, MAX_TIER)
	match t:
		2: return 75 + maxi(0, exp) * 20
		3: return 150 + maxi(0, exp) * 25
		4: return 260
		_: return 35 + maxi(0, exp) * 15


static func format_tier_text(tier: int) -> String:
	return "%d阶" % clampi(tier, 1, MAX_TIER)


static func format_exp_text(tier: int, exp: int) -> String:
	var t: = clampi(tier, 1, MAX_TIER)
	if t >= MAX_TIER:
		return "已满阶"
	return "EXP %d/%d" % [maxi(0, exp), get_exp_to_next(t)]


static func get_tier_trait(plant_id: String, tier: int) -> Dictionary:
	var t: = clampi(tier, 1, MAX_TIER)
	var entry: Dictionary = TIER_TRAITS.get(plant_id, {})
	if entry.has(t):
		return entry[t]
	if t >= 3 and entry.has(3):
		return entry[3]
	return {}


static func format_upgrade_preview(plant_id: String, cur_tier: int, cur_exp: int, add_exp: int) -> String:
	var sim: = simulate_exp_gain(cur_tier, cur_exp, add_exp)
	var nt: = int(sim["tier"])
	var ne: = int(sim["exp"])
	if nt > cur_tier:
		var tr: = get_tier_trait(plant_id, nt)
		var tr_str: = (" · 解锁【%s】" % str(tr["title"])) if not tr.is_empty() else ""
		return "进阶：%d阶→%d阶 (%s)%s" % [cur_tier, nt, format_exp_text(nt, ne), tr_str]
	return "进阶：%d阶 %s" % [nt, format_exp_text(nt, ne)]


static func simulate_exp_gain(cur_tier: int, cur_exp: int, add_exp: int) -> Dictionary:
	var t: = clampi(cur_tier, 1, MAX_TIER)
	var e: = maxi(0, cur_exp) + maxi(0, add_exp)
	while t < MAX_TIER:
		var need: = get_exp_to_next(t)
		if e < need:
			break
		e -= need
		t += 1
	if t >= MAX_TIER:
		e = 0
	return {"tier": t, "exp": e}


static func normalize_slot(slot: Dictionary) -> Dictionary:
	return {
		"plant_id": str(slot.get("plant_id", "peashooter")), 
		"star": clampi(int(slot.get("star", 1)), 1, MAX_TIER), 
		"exp": maxi(0, int(slot.get("exp", 0))), 
		"mimic_id": str(slot.get("mimic_id", "")), 
		"inscription": str(slot.get("inscription", "")), 
	}


static func find_plant_slot(deck: Array, plant_id: String) -> int:
	for i in range(deck.size()):
		if str((deck[i] as Dictionary).get("plant_id", "")) == plant_id:
			return i
	return -1


static func apply_card_to_deck(deck: Array, plant_id: String, card_tier: int, max_size: int) -> Dictionary:
	var idx: = find_plant_slot(deck, plant_id)
	if idx >= 0:
		var slot: Dictionary = normalize_slot(deck[idx])
		var old_tier: = int(slot["star"])
		if old_tier >= MAX_TIER:
			return {"status": "max_overflow", "slot_idx": idx, "old_tier": old_tier, "new_tier": old_tier, "exp": 0, "brain_cells": MAX_OVERFLOW_BRAIN_CELLS}
		var add_exp: = get_card_exp_value(card_tier)
		var sim: = simulate_exp_gain(old_tier, int(slot["exp"]), add_exp)
		var new_tier: = int(sim["tier"])
		var new_exp: = int(sim["exp"])
		slot["star"] = new_tier
		slot["exp"] = new_exp
		deck[idx] = slot
		return {
			"status": "upgraded" if new_tier > old_tier else "exp_added", 
			"slot_idx": idx, "old_tier": old_tier, "new_tier": new_tier, 
			"exp": new_exp, "added_exp": add_exp, "brain_cells": 0, 
		}
	if deck.size() >= max_size:
		return {"status": "full", "slot_idx": -1, "brain_cells": 0}
	var c_tier: = clampi(card_tier, 1, MAX_TIER)
	deck.append({"plant_id": plant_id, "star": c_tier, "exp": 0, "mimic_id": "", "inscription": ""})
	return {"status": "added", "slot_idx": deck.size() - 1, "new_tier": c_tier, "exp": 0, "brain_cells": 0}


static func replace_slot_in_deck(deck: Array, replace_idx: int, plant_id: String, card_tier: int) -> Dictionary:
	if replace_idx < 0 or replace_idx >= deck.size() or find_plant_slot(deck, plant_id) >= 0:
		return {"ok": false, "refund": 0, "removed_id": ""}
	var old_slot: = normalize_slot(deck[replace_idx])
	var refund: = get_decompose_exp(int(old_slot["star"]), int(old_slot["exp"]))
	var removed_id: = str(old_slot["plant_id"])
	deck[replace_idx] = {"plant_id": plant_id, "star": clampi(card_tier, 1, MAX_TIER), "exp": 0, "mimic_id": "", "inscription": ""}
	sanitize_imitater_targets(deck)
	return {"ok": true, "refund": refund, "removed_id": removed_id}


static func upgrade_slot_tier(slot: Dictionary, delta_tiers: int = 1) -> Dictionary:
	var s: = normalize_slot(slot)
	var old_t: = int(s["star"])
	var new_t: = clampi(old_t + delta_tiers, 1, MAX_TIER)
	s["star"] = new_t
	if new_t >= MAX_TIER:
		s["exp"] = 0
	return s


static func sanitize_imitater_targets(deck: Array) -> void :
	for i in range(deck.size()):
		var slot: Dictionary = deck[i]
		if str(slot.get("plant_id", "")) == "imitater":
			var mid: = str(slot.get("mimic_id", ""))
			if mid == "" or mid == "imitater" or find_plant_slot(deck, mid) < 0:
				slot["mimic_id"] = get_imitater_target_id(deck, i)


static func get_imitater_target_id(deck: Array, slot_idx: int) -> String:
	if slot_idx >= 0 and slot_idx < deck.size():
		var mid: = str((deck[slot_idx] as Dictionary).get("mimic_id", ""))
		if mid != "" and mid != "imitater" and find_plant_slot(deck, mid) >= 0:
			return mid
	if slot_idx > 0 and slot_idx - 1 < deck.size():
		var left_id: = str((deck[slot_idx - 1] as Dictionary).get("plant_id", ""))
		if left_id != "" and left_id != "imitater":
			return left_id
	for s in deck:
		var pid: = str((s as Dictionary).get("plant_id", ""))
		if pid != "" and pid != "imitater":
			return pid
	return "peashooter"


static func cycle_imitater_target(deck: Array, slot_idx: int) -> String:
	if slot_idx < 0 or slot_idx >= deck.size():
		return ""
	var candidates: Array[String] = []
	for s in deck:
		var pid: = str((s as Dictionary).get("plant_id", ""))
		if pid != "" and pid != "imitater" and pid not in candidates:
			candidates.append(pid)
	if candidates.is_empty():
		return ""
	var cur: = get_imitater_target_id(deck, slot_idx)
	var pos: = candidates.find(cur)
	var nxt: = candidates[(pos + 1) % candidates.size()]
	deck[slot_idx]["mimic_id"] = nxt
	return nxt


static func resolve_slot_effective(deck: Array, slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= deck.size():
		return {}
	var slot: = normalize_slot(deck[slot_idx])
	var pid: = str(slot["plant_id"])
	if pid != "imitater":
		return {
			"plant_id": pid, "star": int(slot["star"]), "exp": int(slot["exp"]), 
			"is_imitater": false, "imitater_tier": 0, 
			"cost_discount": 0, "cd_mult": 1.0, "bonus_mult": 1.0, "inscription": str(slot["inscription"]), 
		}
	var im_tier: = int(slot["star"])
	var target_id: = get_imitater_target_id(deck, slot_idx)
	var t_idx: = find_plant_slot(deck, target_id)
	var t_slot: = normalize_slot(deck[t_idx]) if t_idx >= 0 else {"plant_id": target_id, "star": 1, "exp": 0}
	var eff_star: = int(t_slot["star"])
	var eff_exp: = int(t_slot["exp"])
	var bonus_mult: = 1.0
	if im_tier >= 4:
		if eff_star < MAX_TIER:
			eff_star += 1
		else:
			bonus_mult = 1.12
	elif im_tier >= 2:
		bonus_mult = 1.1
	var cd_mult: = 1.0 if im_tier == 1 else (0.85 if im_tier == 2 else (0.75 if im_tier == 3 else 0.65))
	var cost_discount: = 25 if im_tier >= 3 else 0
	var lp: = ItemRelicBonusHelper.get_imitater_legend_penalty(target_id);cd_mult *= float(lp["cd_mult"]);cost_discount -= int(lp["cost_surcharge"])
	return {
		"plant_id": target_id, "star": eff_star, "exp": eff_exp, 
		"is_imitater": true, "imitater_tier": im_tier, 
		"cost_discount": cost_discount, "cd_mult": cd_mult, "bonus_mult": bonus_mult, 
		"inscription": str(slot["inscription"]) if str(slot["inscription"]) != "" else str(t_slot.get("inscription", "")), 
	}
