extends RefCounted
class_name CampRestService

const EVENT_ID: String = "garden_rest"
const SUN_KEY: String = "camp_next_sun_bonus"


static func build_event(rd: Node) -> Dictionary:
	var hp: int = int(rd.get("run_lives")) if rd != null else 5
	var max_hp: int = RunModifierHelper.get_max_lives(rd)
	var damaged: Array = rd.get("damaged_mower_rows") as Array if rd != null else []
	var max_mowers: int = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(rd).size())
	var heal_off: bool = RunModifierHelper.is_rest_heal_disabled(rd)
	var last_stand: bool = LastStandService.is_active(rd)
	var act: int = clampi(int(rd.get("current_act")) if rd != null else 1, 1, 3)
	var heal: int = mini(max_hp, BalanceCurveService.get_rest_heal(act, max_hp, AscensionConfig.get_level(rd)) + VitalityItemEffects.get_camp_rest_heal_bonus(rd))
	var cells: int = BalanceCurveService.get_rest_cells(act)
	if last_stand:
		cells = roundi(float(cells) * 1.3)
	var camp_cap: int = get_camp_mower_repair_cap(rd)
	var mower_txt: String = "修复全部可用推车。" if camp_cap >= 5 else ("修复至多 %d 辆推车。" % camp_cap)
	var repair_desc: String = "恢复最多 %d♥，%s" % [heal, mower_txt]
	if hp >= max_hp and damaged.is_empty():
		repair_desc = "防线完好，获得 25G。"
	elif last_stand and max_hp > 1:
		repair_desc += " 回血后脱离重伤。"
	var waiting_desc: String = "下战初阳 +%d☀，生命不变。" % (50 if heal_off else 40)
	if last_stand and not heal_off:
		waiting_desc += " 修复至多 2 辆推车。"
	if heal_off:
		waiting_desc += " 过度施肥禁修车。"
	var med_desc: String = ("重伤+30% " if last_stand else "") + "获得 %d 脑细胞经验。" % cells
	var train_desc: String = "指定植物获得 %d EXP，绿或蓝品质额外 +1 EXP。全满阶时植物伤害 +12%%。" % (2 if last_stand else 1)
	var choices: Array = [
		{"label": "修复防线", "effect_desc": _describe(rd, "heal_lives", "过度施肥禁回血与修车。" if heal_off else repair_desc), "effect_type": "heal_lives", "amount": heal, "disabled": heal_off, "disabled_reason": "过度施肥禁止营地回血与修车"}, 
		{"label": "扎营候时", "effect_desc": _describe(rd, "camp_wait", waiting_desc), "effect_type": "camp_wait"}, 
		{"label": "深度冥想", "effect_desc": _describe(rd, "add_cells", med_desc), "effect_type": "add_cells", "amount": cells}, 
		{"label": "园丁特训", "effect_desc": _describe(rd, "grant_plant_exp_pick", train_desc), "effect_type": "grant_plant_exp_pick", "exp_amount": 2 if last_stand else 1, "rarity_exp_bonus": true}, 
	]
	choices.append({"label": "移栽传功", "effect_desc": _describe(rd, "inherit_card", "分解功能卡，继承75%成长经验（每幕一次）"), "effect_type": "inherit_card", "disabled": not CardInheritService.has_pair(rd), "disabled_reason": "本幕已使用或无可传承组合"})
	var curses: = BossCurseService.get_owned_curses(rd)
	if not curses.is_empty():
		choices.append({"label": "净化诅咒", "effect_desc": _describe(rd, "camp_wait", "移除 1 道已持有诅咒。"), "effect_type": "purify_curse", "curse_id": curses[0]})
	return {
		"id": EVENT_ID, "title": "花园休整营地", "teaser": "休整营地", 
		"desc": "♥ %d/%d · 推车 %d/%d" % [hp, max_hp, maxi(0, max_mowers - damaged.size()), max_mowers], 
		"icon_path": "res://assets/ui/icon_brain.png", 
		"choices": choices, 
	}


static func wait_at_camp(rd: Node) -> String:
	var heal_off: bool = RunModifierHelper.is_rest_heal_disabled(rd)
	var bonus: int = 50 if heal_off else 40
	RunModifierHelper.set_mod(rd, SUN_KEY, maxi(bonus, int(RunModifierHelper.get_mods(rd).get(SUN_KEY, 0))))
	var summary: String = "下战初阳 +%d☀" % bonus
	if LastStandService.is_active(rd) and not heal_off:
		var repaired: int = _repair_damaged_mowers(rd)
		if repaired > 0:
			summary += " · 修复 %d 辆推车" % repaired
	return summary


static func consume_sun(rd: Node) -> int:
	if not RunTimeService.uses_mainline_clock(rd):
		return 0
	var bonus: int = int(RunModifierHelper.get_mods(rd).get(SUN_KEY, 0))
	if bonus > 0:
		RunModifierHelper.set_mod(rd, SUN_KEY, 0)
	return bonus


static func get_camp_mower_repair_cap(rd: Node) -> int:
	if AscensionConfig.get_level(rd) >= 5:
		return 1
	var diff: String = str(rd.get("difficulty_id")) if rd != null else "normal"
	if diff == "nightmare":
		return 2
	if diff == "hard":
		return 3
	return 5


static func repair_camp_mowers(rd: Node) -> int:
	if rd == null:
		return 0
	var cap: int = get_camp_mower_repair_cap(rd)
	var damaged: Array = rd.get("damaged_mower_rows") as Array
	var removed: Array = RunModifierHelper.get_removed_mower_rows(rd)
	var count: int = 0
	for row: int in range(5):
		if count >= cap:
			break
		if row in damaged and not (row in removed):
			damaged.erase(row)
			count += 1
	return count


static func _repair_damaged_mowers(rd: Node) -> int:
	var damaged: Array = rd.get("damaged_mower_rows") as Array
	var removed: Array = RunModifierHelper.get_removed_mower_rows(rd)
	var count: int = 0
	for row: int in range(5):
		if row in damaged and not row in removed:
			damaged.erase(row)
			count += 1
			if count == 2:
				break
	return count


static func _describe(rd: Node, action: String, reward: String) -> String:
	var state: Dictionary = RunTimeService.get_state(rd)
	var cost: int = RunTimeService.get_rest_hour_cost(action, str(state.get("mode", RunTimeService.WEIGHTED)))
	var end_hour: int = int(state.get("total_hours", RunTimeService.START_HOUR)) + cost
	return "+%dh · %s %s  %s" % [cost, RunTimeService.format_hour(end_hour), RunTimeService.get_time_label(RunTimeService.resolve_time_of_day(end_hour)), reward]
