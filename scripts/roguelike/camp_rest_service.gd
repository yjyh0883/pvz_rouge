extends RefCounted
class_name CampRestService

const EVENT_ID: String = "garden_rest"
const SUN_KEY: String = "camp_next_sun_bonus"


static func has_upgradable_tool(rd: Node) -> bool:
	if rd == null:
		return false
	for tid: String in ToolUpgradeService.TOOLS:
		if ToolUpgradeService.can_upgrade(tid, rd):
			return true
	return false


static func has_eligible_camp_duo(rd: Node) -> bool:
	if rd == null:
		return false
	var act: int = maxi(1, int(rd.get("current_act")))
	if int(RunModifierHelper.get_mods(rd).get("camp_duo_act", 0)) == act:
		return false
	for d: Dictionary in DuoSynergyService.get_lab_catalog(rd):
		if bool(d.get("eligible", false)):
			return true
	return false


static func has_tier4_branch_plant(rd: Node) -> bool:
	if rd == null or not (rd.get("deck") is Array):
		return false
	var supported: Array[String] = Tier4BranchService.get_supported_ids()
	for sv: Variant in (rd.get("deck") as Array):
		var ns: Dictionary = PlantGrowthService.normalize_slot(sv as Dictionary)
		if int(ns.get("star", 1)) >= 4 and str(ns.get("plant_id", "")) in supported:
			return true
	return false


static func build_event(rd: Node, travel_mode: bool = false) -> Dictionary:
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
	var dmg_cnt: int = damaged.size()
	var after_hp: int = mini(max_hp, hp + heal)
	var m_fix: int = mini(dmg_cnt, camp_cap)
	var repair_short: String = ""
	if heal_off: repair_short = "禁回血与修车"
	elif hp >= max_hp and dmg_cnt <= 0: repair_short = "满血满车 → +25G"
	elif hp < max_hp and dmg_cnt <= 0: repair_short = "生命 %d→%d · 推车已满" % [hp, after_hp]
	elif hp >= max_hp: repair_short = "满血 · 修%d辆推车" % m_fix
	else: repair_short = "生命 %d→%d · 修%d推车" % [hp, after_hp, m_fix]
	if hp >= max_hp and damaged.is_empty():
		repair_desc = "防线完好，获得 25G。"
	elif last_stand and max_hp > 1:
		repair_desc += " 回血后脱离重伤。"
	var wait_sun: int = 50 if heal_off else 40
	var waiting_desc: String = "下战初阳 +%d☀，生命不变。" % wait_sun
	if last_stand and not heal_off:
		waiting_desc += " 修复至多 2 辆推车。"
	if heal_off:
		waiting_desc += " 过度施肥禁修车。"
	var med_desc: String = ("重伤+30% " if last_stand else "") + "获得 %d 脑细胞经验。" % cells
	var train_exp: int = 2 if last_stand else 1
	var train_desc: String = "指定植物获得 %d EXP，绿或蓝品质额外 +1 EXP。全满阶时植物伤害 +12%%。" % train_exp
	var mode: String = str(RunTimeService.get_state(rd).get("mode", RunTimeService.WEIGHTED))
	var choices: Array = [
		{"label": "修复防线", "short_desc": repair_short, "is_workshop": false, "hour_badge": _badge(travel_mode, "heal_lives", mode), "effect_desc": _describe(rd, "heal_lives", "过度施肥禁回血与修车。" if heal_off else repair_desc), "effect_type": "heal_lives", "amount": heal, "disabled": heal_off, "disabled_reason": "过度施肥禁止营地回血与修车"},
	]
	if not travel_mode:
		choices.append({"label": "扎营候时", "short_desc": "下战初阳 +%d☀" % wait_sun, "is_workshop": false, "hour_badge": _badge(travel_mode, "camp_wait", mode), "effect_desc": _describe(rd, "camp_wait", waiting_desc), "effect_type": "camp_wait"})
	choices.append({"label": "深度冥想", "short_desc": "+%d 脑细胞经验" % cells, "is_workshop": false, "hour_badge": _badge(travel_mode, "add_cells", mode), "effect_desc": _describe(rd, "add_cells", med_desc), "effect_type": "add_cells", "amount": cells})
	choices.append({"label": "园丁特训", "short_desc": "选株 +%d EXP" % train_exp, "is_workshop": false, "hour_badge": _badge(travel_mode, "grant_plant_exp_pick", mode), "effect_desc": _describe(rd, "grant_plant_exp_pick", train_desc), "effect_type": "grant_plant_exp_pick", "exp_amount": train_exp, "rarity_exp_bonus": true})
	var deck_arr: Array = rd.get("deck") as Array if (rd != null and rd.get("deck") is Array) else []
	if not deck_arr.is_empty():
		var free_ins: int = ItemRelicBonusHelper.get_free_inscriptions(rd)
		var ins_short: String = "赠次刻录 · 不耗行动" if free_ins > 0 else "免费刻录或重铸铭文"
		choices.append({"label": "植物铭文", "short_desc": ins_short, "is_workshop": true, "hour_badge": "免费" if free_ins > 0 else _badge(travel_mode, "camp_inscription", mode), "effect_desc": _describe(rd, "camp_inscription", "免费刻录或覆盖单卡基因铭文。" if free_ins <= 0 else "使用圣物赠次免费刻录，不消耗营地行动。"), "effect_type": "camp_inscription", "free_action": free_ins > 0})
	if has_upgradable_tool(rd):
		choices.append({"label": "工具工坊", "short_desc": "免费升级 1 件工具", "is_workshop": true, "hour_badge": _badge(travel_mode, "camp_tool_upgrade", mode), "effect_desc": _describe(rd, "camp_tool_upgrade", "免费升级铲子/手套/怀表/推车。"), "effect_type": "camp_tool_upgrade"})
	if has_eligible_camp_duo(rd):
		choices.append({"label": "双核实验", "short_desc": "免费合成双核共振", "is_workshop": true, "hour_badge": _badge(travel_mode, "camp_duo_lab", mode), "effect_desc": _describe(rd, "camp_duo_lab", "免费解锁 1 组满足条件的双核共振（每幕限1次）。"), "effect_type": "camp_duo_lab"})
	if CardInheritService.has_pair(rd):
		choices.append({"label": "移栽传功", "short_desc": "继承 75% 成长经验", "is_workshop": true, "hour_badge": _badge(travel_mode, "inherit_card", mode), "effect_desc": _describe(rd, "inherit_card", "分解功能卡，继承75%成长经验（每幕一次）"), "effect_type": "inherit_card"})
	var curses: Array = BossCurseService.get_owned_curses(rd)
	if not curses.is_empty():
		choices.append({"label": "净化诅咒", "short_desc": "移除 1 道Boss诅咒", "is_workshop": true, "hour_badge": _badge(travel_mode, "camp_wait", mode), "effect_desc": _describe(rd, "camp_wait", "移除 1 道已持有诅咒。"), "effect_type": "purify_curse", "curse_id": curses[0]})
	if not travel_mode:
		var now_h: int = int(RunTimeService.get_state(rd).get("total_hours", RunTimeService.START_HOUR))
		var now_tod: String = RunTimeService.resolve_time_of_day(now_h)
		for cv: Variant in choices:
			var ch_d: Dictionary = cv as Dictionary
			if bool(ch_d.get("free_action", false)): continue
			var cost_k: String = "camp_wait" if str(ch_d.get("effect_type", "")) == "purify_curse" else str(ch_d.get("effect_type", ""))
			var end_tod: String = RunTimeService.resolve_time_of_day(now_h + RunTimeService.get_rest_hour_cost(cost_k, mode))
			if end_tod != now_tod:
				ch_d["tod_shift"] = "将入%s" % RunTimeService.get_time_label(end_tod)
				ch_d["end_tod"] = end_tod
	return {
		"id": EVENT_ID, "title": "花园休整营地", "teaser": "休整营地",
		"desc": "♥ %d/%d · 推车 %d/%d" % [hp, max_hp, maxi(0, max_mowers - damaged.size()), max_mowers],
		"icon_path": "res://assets/ui/icon_brain.png",
		"choices": choices,
	}


static func format_time_status(rd: Node) -> String:
	var ts: Dictionary = RunTimeService.get_state(rd)
	var th: int = int(ts.get("total_hours", RunTimeService.START_HOUR))
	var tod: String = RunTimeService.resolve_time_of_day(th)
	var h: int = posmod(th, RunTimeService.DAY_HOURS)
	var head: String = "%s %s" % [RunTimeService.format_hour(th), RunTimeService.get_time_label(tod)]
	match tod:
		"day": return "%s · 距黄昏 %dh / 入夜 %dh" % [head, 17 - h, 20 - h]
		"dusk": return "%s · 距入夜 %dh" % [head, 20 - h]
		"night": return "%s · 距黎明 %dh" % [head, (5 - h) if h < 5 else (29 - h)]
		_: return "%s · 距白昼 %dh" % [head, 8 - h]


static func _badge(travel_mode: bool, action: String, mode: String) -> String:
	return "营地" if travel_mode else ("+%dh" % RunTimeService.get_rest_hour_cost(action, mode))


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
