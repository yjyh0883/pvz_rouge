extends RefCounted
class_name PlantGrowthService

## PvZ2 式植物经验升阶、唯一卡槽管理与模仿者解析服务（无 Autoload 依赖）

const MAX_TIER := 4
const EXP_TO_NEXT := {1: 1, 2: 2, 3: 3}
const CARD_EXP_VALUE := {1: 1, 2: 2, 3: 4, 4: 6}
const MAX_OVERFLOW_BRAIN_CELLS := 80

const TIER_MULT := {1: 1.0, 2: 1.32, 3: 1.72, 4: 2.25}
const TIER_CD_MULT := {1: 1.0, 2: 0.85, 3: 0.75, 4: 0.65}
const TIER_ATK_CD_MULT := {1: 1.0, 2: 0.90, 3: 0.82, 4: 0.74}
const TIER_COLORS := {
	1: Color(0.86, 0.88, 0.84, 1.0),
	2: Color(0.32, 0.72, 1.00, 1.0),
	3: Color(0.76, 0.40, 1.00, 1.0),
	4: Color(1.00, 0.82, 0.18, 1.0),
}

const TIER_TRAITS := {
	"peashooter": {3: {"title": "穿透豌豆", "desc": "3阶：豌豆可穿透 1 名僵尸（后续伤害 75%）。"}, 4: {"title": "重型穿透", "desc": "4阶：豌豆可穿透 2 名僵尸，且阳光消耗 -50。"}},
	"sunflower": {3: {"title": "双生向阳", "desc": "3阶：产阳时 45% 概率额外产出一颗阳光。"}, 4: {"title": "烈阳丰收", "desc": "4阶：80% 概率双产阳光，且阳光消耗降至 25。"}},
	"wallnut": {3: {"title": "荆棘反伤", "desc": "3阶：被啃食时反弹 28 点伤害并减速攻击者 30%。"}, 4: {"title": "再生铁壁", "desc": "4阶：反伤提升至 48，每 4 秒恢复 6% 生命，消耗降至 25。"}},
	"snow_pea": {3: {"title": "寒霜溅射", "desc": "3阶：冰豆命中后对 85px 内敌人造成 40% 溅射伤害与减速。"}, 4: {"title": "极寒暴雪", "desc": "4阶：溅射扩大至 105px（55% 伤害）并减速更久。"}},
	"repeater": {3: {"title": "三连疾射", "desc": "3阶：每次固定发射 3 颗豌豆。"}, 4: {"title": "狂风四连", "desc": "4阶：固定 3 连发，且 35% 概率触发 4 连发。"}},
	"threepeater": {3: {"title": "爆裂豆荚", "desc": "3阶：三路豌豆命中产生 70px / 45% 范围溅射。"}, 4: {"title": "聚能散爆", "desc": "4阶：溅射范围 85px、伤害提升至 65%。"}},
	"puff_shroom": {3: {"title": "远程贯通", "desc": "3阶：射程 ×1.45，孢子可穿透 1 名僵尸。"}, 4: {"title": "超距孢子", "desc": "4阶：射程 ×1.45，孢子可穿透 2 名僵尸。"}},
	"sun_shroom": {3: {"title": "速熟双孢", "desc": "3阶：成熟时间减半，大号形态 35% 概率双产阳光。"}, 4: {"title": "瞬熟丰产", "desc": "4阶：3 秒极速成熟，大号形态 65% 概率双产阳光。"}},
	"spikeweed": {3: {"title": "倒刺破甲", "desc": "3阶：穿刺减速 25%(1.5s)，对护甲僵尸伤害 ×1.40。"}, 4: {"title": "重型钢刺", "desc": "4阶：减速 35%(2.0s)，对护甲僵尸伤害 ×1.75。"}},
	"cherry_bomb": {3: {"title": "扩爆回收", "desc": "3阶：爆炸范围 ×1.35，引爆后返还 50 阳光。"}, 4: {"title": "核能回收", "desc": "4阶：爆炸范围 ×1.55，引爆后返还 75 阳光。"}},
	"jalapeno": {3: {"title": "余烬回流", "desc": "3阶：烈焰伤害 ×1.25，驱散迷雾 7s 并返还 25 阳光。"}, 4: {"title": "炼狱回流", "desc": "4阶：烈焰伤害 ×1.50，驱散迷雾 7s 并返还 50 阳光。"}},
	"ice_shroom": {3: {"title": "深寒冻土", "desc": "3阶：冻结时间 +2.0s，全屏伤害 ×2.0。"}, 4: {"title": "绝对零度", "desc": "4阶：冻结时间 +3.2s，全屏伤害 ×2.8。"}},
	"imitater": {3: {"title": "匠心仿制", "desc": "3阶：冷却 -25%，复制植物阳光消耗 -25。"}, 4: {"title": "大师拟态", "desc": "4阶：冷却 -35%、阳光 -25，复制植物有效阶数 +1（满阶则属性+25%）。"}},
	"potato_mine": {3: {"title": "速熟爆雷", "desc": "3阶：蓄力降至 3.6s，爆炸范围 ×1.35 并返还 20☀。"}, 4: {"title": "震荡核雷", "desc": "4阶：2.0s 极速破土，爆炸范围 ×1.50、返 35☀ 并定身幸存者。"}},
	"fume_shroom": {3: {"title": "寒毒浓雾", "desc": "3阶：射程 ×1.25，穿透烟雾附带 20% 减速。"}, 4: {"title": "破甲腐蚀", "desc": "4阶：射程 ×1.35、减速 30%，对护甲僵尸伤害 ×1.45。"}},
	"tall_nut": {3: {"title": "震荡高壁", "desc": "3阶：被啃反伤 38 并减速 35%，每承伤 180 震退同路僵尸。"}, 4: {"title": "不朽圣壁", "desc": "4阶：反伤升至 60，每 3.5 秒自动恢复 7% 最大生命。"}},
	"starfruit": {3: {"title": "星轨贯通", "desc": "3阶：星弹飞行提速并可穿透 1 名僵尸。"}, 4: {"title": "聚星爆裂", "desc": "4阶：星弹命中产生 65px / 45% 溅射，并 30% 概率双轮齐射。"}},
	"chomper": {3: {"title": "速化消化", "desc": "3阶：咀嚼消化缩短 35%，消化完成恢复 30% 生命并产 +25☀。"}, 4: {"title": "狂噬盛宴", "desc": "4阶：消化缩半并附带 95px 撕咬溅射，消化完回血 45% +35☀。"}},
	"torchwood": {3: {"title": "烈焰焚城", "desc": "3阶：点燃豌豆伤害提升至 2.1×（78px 溅射），啃食反灼 42。"}, 4: {"title": "幽冥冰焰", "desc": "4阶：普通豆 2.4× 强火，寒冰豆不再融化反而升级为 1.35× 霜焰溅射！"}},
	"lily_pad": {3: {"title": "生机托莲", "desc": "3阶：上方承载植物攻速 +18%，且每 2 秒自动回复 4% 生命。"}, 4: {"title": "碧波护盾", "desc": "4阶：额外为上方植物提供 120 点睡莲护盾吸收啃食伤害。"}},
	"flower_pot": {3: {"title": "沃土滋养", "desc": "3阶：盆栽植物直接伤害与爆破伤害 +12%。"}, 4: {"title": "聚财盆栽", "desc": "4阶：每次种植或套底托举返还 +15☀，全土质通吃无损耗。"}},
	"cattail": {3: {"title": "双尾齐刺", "desc": "3阶：每次齐射连续发射 2 枚全图追踪尖刺。"}, 4: {"title": "水泽猎手", "desc": "4阶：尖刺命中水面或水坑上的僵尸造成 35% 减速与 +20% 增伤！"}},
	"sea_shroom": {3: {"title": "海潮穿透", "desc": "3阶：水兵菇射程 +40%，孢子可穿透 1 名僵尸。"}, 4: {"title": "蓄水耐旱", "desc": "4阶：水坑干涸后脱水枯萎倒计时由 15 秒延长至 30 秒。"}},
	"plantern": {3: {"title": "灼目强光", "desc": "3阶：照明破雾半径扩至 320px，范围内僵尸受到伤害 +12%。"}, 4: {"title": "聚光生阳", "desc": "4阶：除辅助 3×3 产阳外，自身每 18 秒额外产出 25 阳光。"}},
	"umbrella_leaf": {3: {"title": "弹叶反击", "desc": "3阶：每次格挡冰雹向周围 140px 僵尸弹射 45 点飞叶伤害。"}, 4: {"title": "巨伞穹顶", "desc": "4阶：三防庇护与遮阴范围从 3×3 扩张至 3×5 大区域！"}},
	"magnet_shroom": {3: {"title": "双极磁吸", "desc": "3阶：消化前可连续吸除 2 件金属防具再进入冷却。"}, 4: {"title": "雷暴超载", "desc": "4阶：除避雷引雷感电外，每次完成消化也会释放 3 目标感电链。"}},
	"blover": {3: {"title": "飓风强推", "desc": "3阶：全图击退距离 +40%，并附带 1.5 秒 35% 踉跄减速。"}, 4: {"title": "瑞风赐福", "desc": "4阶：顺风 6 秒期间全队额外获得 +12% 暴击率！"}},
}


static func get_exp_to_next(tier: int) -> int:
	return int(EXP_TO_NEXT.get(clampi(tier, 1, MAX_TIER), 0))


static func get_card_exp_value(card_tier: int) -> int:
	return int(CARD_EXP_VALUE.get(clampi(card_tier, 1, MAX_TIER), 1))


static func get_tier_color(tier: int) -> Color:
	return TIER_COLORS.get(clampi(tier, 1, MAX_TIER), TIER_COLORS[1])


static func get_tier_stat_mult(tier: int, exp: int = 0) -> float:
	var t := clampi(tier, 1, MAX_TIER)
	var base := float(TIER_MULT.get(t, 1.0))
	if t >= MAX_TIER or exp <= 0:
		return base
	var need := get_exp_to_next(t)
	if need <= 0:
		return base
	var nxt := float(TIER_MULT.get(t + 1, base))
	var ratio := clampf(float(exp) / float(need), 0.0, 1.0)
	return lerpf(base, nxt, ratio * 0.6)


static func get_tier_sun_discount(base_cost: int, tier: int) -> int:
	var t := clampi(tier, 1, MAX_TIER)
	var disc := 0
	if t >= 2 and base_cost >= 75:
		disc += 25
	if t >= 4:
		if base_cost >= 150:
			disc += 25
		elif base_cost == 50:
			disc += 25
	return disc


static func get_decompose_exp(tier: int, exp: int = 0) -> int:
	var t := clampi(tier, 1, MAX_TIER)
	match t:
		2: return 75 + maxi(0, exp) * 20
		3: return 150 + maxi(0, exp) * 25
		4: return 260
		_: return 35 + maxi(0, exp) * 15


static func format_tier_text(tier: int) -> String:
	return "%d阶" % clampi(tier, 1, MAX_TIER)


static func format_exp_text(tier: int, exp: int) -> String:
	var t := clampi(tier, 1, MAX_TIER)
	if t >= MAX_TIER:
		return "已满阶"
	return "EXP %d/%d" % [maxi(0, exp), get_exp_to_next(t)]


static func get_tier_trait(plant_id: String, tier: int) -> Dictionary:
	var t := clampi(tier, 1, MAX_TIER)
	var entry: Dictionary = TIER_TRAITS.get(plant_id, {})
	if entry.has(t):
		return entry[t]
	if t >= 3 and entry.has(3):
		return entry[3]
	return {}


static func format_upgrade_preview(plant_id: String, cur_tier: int, cur_exp: int, add_exp: int) -> String:
	var sim := simulate_exp_gain(cur_tier, cur_exp, add_exp)
	var nt := int(sim["tier"])
	var ne := int(sim["exp"])
	if nt > cur_tier:
		var tr := get_tier_trait(plant_id, nt)
		var tr_str := (" · 解锁【%s】" % str(tr["title"])) if not tr.is_empty() else ""
		return "获得后：%d阶 -> %d阶 (%s)%s" % [cur_tier, nt, format_exp_text(nt, ne), tr_str]
	return "获得后：%d阶 %s（半阶即享战力提升）" % [nt, format_exp_text(nt, ne)]


static func simulate_exp_gain(cur_tier: int, cur_exp: int, add_exp: int) -> Dictionary:
	var t := clampi(cur_tier, 1, MAX_TIER)
	var e := maxi(0, cur_exp) + maxi(0, add_exp)
	while t < MAX_TIER:
		var need := get_exp_to_next(t)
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
	}


static func find_plant_slot(deck: Array, plant_id: String) -> int:
	for i in range(deck.size()):
		if str((deck[i] as Dictionary).get("plant_id", "")) == plant_id:
			return i
	return -1


static func apply_card_to_deck(deck: Array, plant_id: String, card_tier: int, max_size: int) -> Dictionary:
	var idx := find_plant_slot(deck, plant_id)
	if idx >= 0:
		var slot: Dictionary = normalize_slot(deck[idx])
		var old_tier := int(slot["star"])
		if old_tier >= MAX_TIER:
			return {"status": "max_overflow", "slot_idx": idx, "old_tier": old_tier, "new_tier": old_tier, "exp": 0, "brain_cells": MAX_OVERFLOW_BRAIN_CELLS}
		var add_exp := get_card_exp_value(card_tier)
		var sim := simulate_exp_gain(old_tier, int(slot["exp"]), add_exp)
		var new_tier := int(sim["tier"])
		var new_exp := int(sim["exp"])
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
	var c_tier := clampi(card_tier, 1, MAX_TIER)
	deck.append({"plant_id": plant_id, "star": c_tier, "exp": 0, "mimic_id": ""})
	return {"status": "added", "slot_idx": deck.size() - 1, "new_tier": c_tier, "exp": 0, "brain_cells": 0}


static func replace_slot_in_deck(deck: Array, replace_idx: int, plant_id: String, card_tier: int) -> Dictionary:
	if replace_idx < 0 or replace_idx >= deck.size() or find_plant_slot(deck, plant_id) >= 0:
		return {"ok": false, "refund": 0, "removed_id": ""}
	var old_slot := normalize_slot(deck[replace_idx])
	var refund := get_decompose_exp(int(old_slot["star"]), int(old_slot["exp"]))
	var removed_id := str(old_slot["plant_id"])
	deck[replace_idx] = {"plant_id": plant_id, "star": clampi(card_tier, 1, MAX_TIER), "exp": 0, "mimic_id": ""}
	sanitize_imitater_targets(deck)
	return {"ok": true, "refund": refund, "removed_id": removed_id}


static func upgrade_slot_tier(slot: Dictionary, delta_tiers: int = 1) -> Dictionary:
	var s := normalize_slot(slot)
	var old_t := int(s["star"])
	var new_t := clampi(old_t + delta_tiers, 1, MAX_TIER)
	s["star"] = new_t
	if new_t >= MAX_TIER:
		s["exp"] = 0
	return s


static func sanitize_imitater_targets(deck: Array) -> void:
	for i in range(deck.size()):
		var slot: Dictionary = deck[i]
		if str(slot.get("plant_id", "")) == "imitater":
			var mid := str(slot.get("mimic_id", ""))
			if mid == "" or mid == "imitater" or find_plant_slot(deck, mid) < 0:
				slot["mimic_id"] = get_imitater_target_id(deck, i)


static func get_imitater_target_id(deck: Array, slot_idx: int) -> String:
	if slot_idx >= 0 and slot_idx < deck.size():
		var mid := str((deck[slot_idx] as Dictionary).get("mimic_id", ""))
		if mid != "" and mid != "imitater" and find_plant_slot(deck, mid) >= 0:
			return mid
	if slot_idx > 0 and slot_idx - 1 < deck.size():
		var left_id := str((deck[slot_idx - 1] as Dictionary).get("plant_id", ""))
		if left_id != "" and left_id != "imitater":
			return left_id
	for s in deck:
		var pid := str((s as Dictionary).get("plant_id", ""))
		if pid != "" and pid != "imitater":
			return pid
	return "peashooter"


static func cycle_imitater_target(deck: Array, slot_idx: int) -> String:
	if slot_idx < 0 or slot_idx >= deck.size():
		return ""
	var candidates: Array[String] = []
	for s in deck:
		var pid := str((s as Dictionary).get("plant_id", ""))
		if pid != "" and pid != "imitater" and pid not in candidates:
			candidates.append(pid)
	if candidates.is_empty():
		return ""
	var cur := get_imitater_target_id(deck, slot_idx)
	var pos := candidates.find(cur)
	var nxt := candidates[(pos + 1) % candidates.size()]
	deck[slot_idx]["mimic_id"] = nxt
	return nxt


static func resolve_slot_effective(deck: Array, slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= deck.size():
		return {}
	var slot := normalize_slot(deck[slot_idx])
	var pid := str(slot["plant_id"])
	if pid != "imitater":
		return {
			"plant_id": pid, "star": int(slot["star"]), "exp": int(slot["exp"]),
			"is_imitater": false, "imitater_tier": 0,
			"cost_discount": 0, "cd_mult": 1.0, "bonus_mult": 1.0,
		}
	var im_tier := int(slot["star"])
	var target_id := get_imitater_target_id(deck, slot_idx)
	var t_idx := find_plant_slot(deck, target_id)
	var t_slot := normalize_slot(deck[t_idx]) if t_idx >= 0 else {"plant_id": target_id, "star": 1, "exp": 0}
	var eff_star := int(t_slot["star"])
	var eff_exp := int(t_slot["exp"])
	var bonus_mult := 1.0
	if im_tier >= 4:
		if eff_star < MAX_TIER:
			eff_star += 1
		else:
			bonus_mult = 1.25
	elif im_tier >= 2:
		bonus_mult = 1.10
	var cd_mult := 1.0 if im_tier == 1 else (0.85 if im_tier == 2 else (0.75 if im_tier == 3 else 0.65))
	var cost_discount := 25 if im_tier >= 3 else 0
	return {
		"plant_id": target_id, "star": eff_star, "exp": eff_exp,
		"is_imitater": true, "imitater_tier": im_tier,
		"cost_discount": cost_discount, "cd_mult": cd_mult, "bonus_mult": bonus_mult,
	}
