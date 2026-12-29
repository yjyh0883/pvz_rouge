extends RefCounted
class_name BloodEventHelper

## 血祭交易事件群（6 类生命战略交易）与旧卖血事件自适应缩放（零 Autoload 静态引用）

const CLAIM_MOD_KEY: String = "blood_event_claims"
const HANDLED_TYPES: Array[String] = [
	"blood_evolve_plant",
	"blood_epic_item",
	"blood_war_buff",
	"blood_pawn_gold",
	"blood_purify_curse",
	"blood_mad_experiment",
]
const LEGACY_LIFE_TYPES: Array[String] = [
	"grave_gamble",
	"life_for_gold",
	"add_card_slots_risk",
	"blood_stat_pact",
	"blood_wait_pact",
]

const EVENTS: Array[Dictionary] = [
	{
		"id": "blood_altar_covenant",
		"title": "猩红血契祭坛",
		"min_act": 1, "max_act": 3,
		"teaser": "以生命为筹码换取植物升阶、史诗饰品或下战爆发",
		"desc": "祭坛铭刻着古老血契：献祭后至少保留 1♥，不触发战斗免伤与复活。",
		"icon_path": "res://assets/items/generated/blood_petal_brooch.png",
		"choices": [
			{"label": "血契进化", "risk_tag": "血祭进阶", "effect_type": "blood_evolve_plant", "life_cost": 4, "claim_key": "blood_evolve", "max_claims": 2, "effect_desc": "消耗 4♥，指定 1 张植物升 1 阶（全满则全队伤害 +20%）。", "requires": {"min_lives": 5, "hint": "需至少 5♥（献祭后至少保留 1♥）"}},
			{"label": "禁忌移植", "risk_tag": "上限献祭", "effect_type": "blood_epic_item", "max_life_cost": 3, "claim_key": "blood_transplant", "max_claims": 2, "effect_desc": "生命上限 -3♥，获得 1 件史诗以上核心饰品。", "requires": {"min_max_lives": 4, "min_lives": 2, "hint": "需生命上限≥4♥ 且当前生命≥2♥"}},
			{"label": "战争献祭", "risk_tag": "决战增益", "effect_type": "blood_war_buff", "life_cost": 3, "dmg_bonus": 0.25, "claim_key": "blood_war", "max_claims": 3, "effect_desc": "消耗 3♥，下一场战斗全队伤害 +25%。", "requires": {"min_lives": 4, "hint": "需至少 4♥（献祭后至少保留 1♥）"}},
			{"label": "转身离开", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 25, "effect_desc": "拒绝血契，拾取祭坛碎金 +25G。"},
		],
	},
	{
		"id": "crimson_black_market",
		"title": "血色禁忌黑市",
		"min_act": 1, "max_act": 3,
		"teaser": "以当前生命或上限典当巨金、洗除诅咒或进行疯狂实验",
		"desc": "黑市医师静候交易：献祭生命不计入防线受损，可为 M大脑积攒血怒战意。",
		"icon_path": "res://assets/items/generated/collector_crown.png",
		"choices": [
			{"label": "生命典当", "risk_tag": "血换重金", "effect_type": "blood_pawn_gold", "life_cost": 4, "gold": 120, "claim_key": "blood_pawn", "max_claims": 2, "effect_desc": "消耗 4♥，立刻获得 +120G。", "requires": {"min_lives": 5, "hint": "需至少 5♥（献祭后至少保留 1♥）"}},
			{"label": "黑市洗罪", "risk_tag": "净化诅咒", "effect_type": "blood_purify_curse", "life_cost": 6, "claim_key": "blood_purify", "max_claims": 2, "effect_desc": "消耗 6♥，移除 1 道已持有诅咒。", "requires": {"min_lives": 7, "requires_curse": true, "hint": "需至少 7♥ 且持有可净化诅咒"}},
			{"label": "疯狂实验", "risk_tag": "高阶改造", "effect_type": "blood_mad_experiment", "max_life_cost": 5, "stats": {"damage_pct": 0.18, "attack_speed_pct": 0.12, "crit_chance": 0.08}, "claim_key": "blood_experiment", "max_claims": 1, "effect_desc": "生命上限 -5♥，永久获得伤害 +18%、攻速 +12%、暴击 +8%。", "requires": {"min_max_lives": 6, "min_lives": 2, "hint": "需生命上限≥6♥ 且当前生命≥2♥"}},
			{"label": "收手观望", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 35, "effect_desc": "保持健康，获得 +35G。"},
		],
	},
]


static func handles(etype: String) -> bool:
	return etype in HANDLED_TYPES


static func get_claim_count(rd: Node, key: String) -> int:
	if rd == null or key == "":
		return 0
	var raw: Variant = RunModifierHelper.get_mods(rd).get(CLAIM_MOD_KEY, {})
	return maxi(0, int((raw as Dictionary).get(key, 0))) if raw is Dictionary else 0


static func _inc_claim(rd: Node, key: String) -> void:
	if rd == null or key == "":
		return
	var raw: Variant = RunModifierHelper.get_mods(rd).get(CLAIM_MOD_KEY, {})
	var map: Dictionary = (raw as Dictionary).duplicate() if raw is Dictionary else {}
	map[key] = maxi(0, int(map.get(key, 0))) + 1
	RunModifierHelper.set_mod(rd, CLAIM_MOD_KEY, map)


static func get_scaled_legacy_life_cost(rd: Node, base_cost: int = 1) -> int:
	var max_hp: int = RunModifierHelper.get_max_lives(rd) if rd != null else 5
	if max_hp <= 10:
		return maxi(1, base_cost)
	if max_hp <= 20:
		return maxi(base_cost, 2)
	if max_hp <= 35:
		return maxi(base_cost, 3)
	return maxi(base_cost, 4)


static func decorate_event_for_run(ev: Dictionary, rd: Node) -> void:
	if rd == null or not ev.has("choices"):
		return
	var choices: Array = ev.get("choices", []) as Array
	var max_hp: int = RunModifierHelper.get_max_lives(rd)
	var cur_hp: int = int(rd.get("run_lives"))
	var has_curse: bool = not BossCurseService.get_owned_curses(rd).is_empty()
	for i: int in range(choices.size()):
		if not (choices[i] is Dictionary):
			continue
		var ch: Dictionary = choices[i] as Dictionary
		var etype: String = str(ch.get("effect_type", ""))
		if etype in LEGACY_LIFE_TYPES:
			var base_lc: int = maxi(1, int(ch.get("life_cost", 1)))
			var scaled: int = get_scaled_legacy_life_cost(rd, base_lc)
			if scaled != base_lc:
				ch["life_cost"] = scaled
				var req_v: Variant = ch.get("requires", {})
				var req: Dictionary = (req_v as Dictionary).duplicate() if req_v is Dictionary else {}
				req["min_lives"] = scaled + 1
				req["hint"] = "需至少 %d♥（高生命自适应献祭）" % (scaled + 1)
				ch["requires"] = req
				var desc: String = str(ch.get("effect_desc", ""))
				desc = desc.replace("生命 -%d" % base_lc, "生命 -%d" % scaled).replace("消耗 %d 点生命" % base_lc, "消耗 %d 点生命" % scaled).replace("消耗 %d♥" % base_lc, "消耗 %d♥" % scaled)
				ch["effect_desc"] = desc
				if cur_hp < scaled + 1:
					ch["disabled"] = true
					ch["disabled_reason"] = str(req["hint"])
		var ck: String = str(ch.get("claim_key", ""))
		var max_c: int = int(ch.get("max_claims", 0))
		if ck != "" and max_c > 0 and get_claim_count(rd, ck) >= max_c:
			ch["disabled"] = true
			ch["disabled_reason"] = "本局该血祭已达领取上限"
		var r_dict: Dictionary = ch.get("requires", {}) as Dictionary if ch.get("requires", null) is Dictionary else {}
		if r_dict.has("min_max_lives") and max_hp < int(r_dict["min_max_lives"]):
			ch["disabled"] = true
			ch["disabled_reason"] = str(r_dict.get("hint", "生命上限不足"))
		if bool(r_dict.get("requires_curse", false)) and not has_curse:
			ch["disabled"] = true
			ch["disabled_reason"] = str(r_dict.get("hint", "当前无可净化诅咒"))
		choices[i] = ch


static func pay_current_lives(rd: Node, cost: int) -> bool:
	if rd == null or cost <= 0:
		return false
	var cur: int = int(rd.get("run_lives"))
	if cur - cost < 1:
		return false
	rd.set("run_lives", cur - cost)
	MasochistBloodHelper.on_non_combat_life_cost(rd, cost)
	return true


static func pay_max_lives(rd: Node, cost: int) -> bool:
	if rd == null or cost <= 0:
		return false
	var max_hp: int = RunModifierHelper.get_max_lives(rd)
	var cur: int = int(rd.get("run_lives"))
	if max_hp - cost < 1 or cur < 1:
		return false
	RunModifierHelper.add_max_lives_penalty(rd, cost)
	MasochistBloodHelper.on_non_combat_life_cost(rd, cost)
	return true


static func apply_choice(rd: Node, ch: Dictionary, rng: RandomNumberGenerator, slot_idx: int = -1) -> Dictionary:
	if rd == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0, "ok": false}
	var ck: String = str(ch.get("claim_key", ""))
	var max_c: int = int(ch.get("max_claims", 0))
	if ck != "" and max_c > 0 and get_claim_count(rd, ck) >= max_c:
		return {"summary": "本局该血祭已达领取上限。", "gained_levels": 0, "ok": false}
	var etype: String = str(ch.get("effect_type", ""))
	var maso_note: String = "（M大脑血怒战意蓄能！）" if BrainTraitService.get_active_brain_id(rd) == "masochist" else ""
	var use_rng: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "blood_event")
	match etype:
		"blood_evolve_plant":
			var lc: int = maxi(1, int(ch.get("life_cost", 4)))
			if not pay_current_lives(rd, lc):
				return {"summary": "生命不足，至少需保留 1♥。", "gained_levels": 0, "ok": false}
			var res: Dictionary = MapEventRewardHelper.apply_plant_pick(rd, "upgrade_plant_tier_pick", slot_idx, 1, 0, use_rng)
			_inc_claim(rd, ck)
			return {"summary": "血契进化完成！-%d♥，%s%s" % [lc, str(res.get("summary", "")), maso_note], "gained_levels": 0, "ok": true}
		"blood_epic_item":
			var mlc: int = maxi(1, int(ch.get("max_life_cost", 3)))
			if int(rd.get("run_lives")) < 2 or not pay_max_lives(rd, mlc):
				return {"summary": "生命上限或当前生命不足，交易取消。", "gained_levels": 0, "ok": false}
			var it_txt: String = MapEventChainHelper.grant_item_prefer_rarity(rd, "epic", use_rng)
			_inc_claim(rd, ck)
			return {"summary": "禁忌移植完成！生命上限 -%d♥，%s%s" % [mlc, it_txt, maso_note], "gained_levels": 0, "ok": true}
		"blood_war_buff":
			var wlc: int = maxi(1, int(ch.get("life_cost", 3)))
			if not pay_current_lives(rd, wlc):
				return {"summary": "生命不足，至少需保留 1♥。", "gained_levels": 0, "ok": false}
			var bonus: float = float(ch.get("dmg_bonus", 0.25))
			var prev_b: float = float(RunModifierHelper.get_mods(rd).get(VitalityCombatEffects.WAR_SACRIFICE_MOD, 0.0))
			RunModifierHelper.set_mod(rd, VitalityCombatEffects.WAR_SACRIFICE_MOD, prev_b + bonus)
			_inc_claim(rd, ck)
			return {"summary": "战争献祭完成！-%d♥，下场战斗全队伤害 +%d%%！%s" % [wlc, int(round(bonus * 100.0)), maso_note], "gained_levels": 0, "ok": true}
		"blood_pawn_gold":
			var plc: int = maxi(1, int(ch.get("life_cost", 4)))
			if not pay_current_lives(rd, plc):
				return {"summary": "生命不足，至少需保留 1♥。", "gained_levels": 0, "ok": false}
			var g_amt: int = int(ch.get("gold", 120))
			rd.call("add_gold", g_amt)
			_inc_claim(rd, ck)
			return {"summary": "生命典当完成！-%d♥，获得 +%dG！%s" % [plc, g_amt, maso_note], "gained_levels": 0, "ok": true}
		"blood_purify_curse":
			if BossCurseService.get_owned_curses(rd).is_empty():
				return {"summary": "当前无可净化诅咒。", "gained_levels": 0, "ok": false}
			var clc: int = maxi(1, int(ch.get("life_cost", 6)))
			if not pay_current_lives(rd, clc):
				return {"summary": "生命不足，至少需保留 1♥。", "gained_levels": 0, "ok": false}
			var pcid: String = BossCurseService.purify_curse(rd, "")
			_inc_claim(rd, ck)
			return {"summary": "黑市洗罪完成！-%d♥，已移除诅咒【%s】！%s" % [clc, pcid, maso_note], "gained_levels": 0, "ok": true}
		"blood_mad_experiment":
			var elc: int = maxi(1, int(ch.get("max_life_cost", 5)))
			if int(rd.get("run_lives")) < 2 or not pay_max_lives(rd, elc):
				return {"summary": "生命上限或当前生命不足，交易取消。", "gained_levels": 0, "ok": false}
			var stats: Dictionary = ch.get("stats", {}) as Dictionary
			if not stats.is_empty():
				rd.call("apply_stat_deltas", stats)
			_inc_claim(rd, ck)
			return {"summary": "疯狂实验成功！生命上限 -%d♥，获得永久高阶强化！%s" % [elc, maso_note], "gained_levels": 0, "ok": true}
	return {"summary": "未产生任何变化。", "gained_levels": 0, "ok": false}
