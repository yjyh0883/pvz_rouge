extends RefCounted
class_name TimeEventHelper



const EFFECT_TYPES: Array[String] = ["time_shift_sun", "time_shift_cells", "blood_stat_pact", "blood_wait_pact"]


static func handles(effect_type: String) -> bool:
	return effect_type in EFFECT_TYPES


static func apply_choice(run_data: Node, ch: Dictionary) -> Dictionary:
	var etype: = str(ch.get("effect_type", ""))
	var gained_levels: = 0
	var summary: = ""
	match etype:
		"time_shift_sun":
			var dh: = _advance_to_target_hour(run_data, int(ch.get("target_hour", 12)))
			var sun_b: = int(ch.get("sun_bonus", 45))
			_add_next_battle_sun(run_data, sun_b)
			summary = "日晷拨转 +%dh（%s），下战初阳 +%d☀。" % [dh, RunTimeService.format_clock_compact(run_data), sun_b]
		"time_shift_cells":
			var dh2: = _advance_to_target_hour(run_data, int(ch.get("target_hour", 22)))
			var cells: = int(ch.get("cells", 110))
			gained_levels = int(run_data.call("add_brain_cells", cells).get("gained_levels", 0))
			summary = "日晷拨转 +%dh（%s），收获 +%d 脑细胞。" % [dh2, RunTimeService.format_clock_compact(run_data), cells]
		"blood_stat_pact":
			var cost: = maxi(1, int(ch.get("life_cost", 1)))
			var cur: = int(run_data.get("run_lives"))
			if cur - cost < 1:
				return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
			run_data.set("run_lives", cur - cost); MasochistBloodHelper.on_non_combat_life_cost(run_data, cost)
			var st: Dictionary = ch.get("stats", {}) as Dictionary
			run_data.call("apply_stat_deltas", st)
			var ls_note: = "，已重伤" if LastStandService.is_active(run_data) else ""
			summary = "献血铸锋：-%d♥%s，%s" % [cost, ls_note, str(ch.get("effect_desc", ""))]
		"blood_wait_pact":
			var cost2: = maxi(1, int(ch.get("life_cost", 1)))
			var cur2: = int(run_data.get("run_lives"))
			if cur2 - cost2 < 1:
				return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
			run_data.set("run_lives", cur2 - cost2); MasochistBloodHelper.on_non_combat_life_cost(run_data, cost2)
			var wait_h: = maxi(1, int(ch.get("hours_delta", 6)))
			RunTimeService.advance_hours(run_data, wait_h)
			var g: = int(ch.get("gold", 95))
			var sb: = int(ch.get("sun_bonus", 50))
			run_data.call("add_gold", g)
			_add_next_battle_sun(run_data, sb)
			var ls_note2: = "，已重伤" if LastStandService.is_active(run_data) else ""
			summary = "守夜契约：-%d♥%s，推进 +%dh（%s），+%dG 且下战初阳 +%d☀。" % [cost2, ls_note2, wait_h, RunTimeService.format_clock_compact(run_data), g, sb]
	return {"summary": summary, "gained_levels": gained_levels}


static func _advance_to_target_hour(rd: Node, target_h: int) -> int:
	var state: = RunTimeService.get_state(rd)
	var now_h: = int(state.get("total_hours", RunTimeService.START_HOUR))
	var cur_tod_h: = posmod(now_h, RunTimeService.DAY_HOURS)
	var tgt: = posmod(target_h, RunTimeService.DAY_HOURS)
	var delta: = posmod(tgt - cur_tod_h, RunTimeService.DAY_HOURS)
	if delta == 0:
		delta = RunTimeService.DAY_HOURS
	RunTimeService.advance_hours(rd, delta)
	return delta


static func _add_next_battle_sun(rd: Node, bonus: int) -> void :
	var cur: = int(RunModifierHelper.get_mods(rd).get(CampRestService.SUN_KEY, 0))
	RunModifierHelper.set_mod(rd, CampRestService.SUN_KEY, maxi(cur, bonus))
