extends RefCounted
class_name RunSettlementSnapshot

## 终局统一数据快照构建器（供结算首屏、结算战报与 RunHistoryService 共用，零 Autoload 静态引用）


static func build_from_run_data(rd: Node, victory: bool, survival_info: Dictionary = {}) -> Dictionary:
	if rd == null:
		return {}
	var is_travel: bool = TravelRunService.is_active(rd)
	var raw_mode: String = RunMetaHelper.get_mode_id(rd)
	var mode: String = "travel" if is_travel else (raw_mode if raw_mode in ["daily", "challenge"] else "main")
	var surv: Dictionary = survival_info.duplicate(true)
	if surv.is_empty() and not victory:
		var ui_s: Variant = rd.get_meta("_ui_survival_ending_info", {}) if rd.has_meta("_ui_survival_ending_info") else {}
		if ui_s is Dictionary and not (ui_s as Dictionary).is_empty():
			surv = (ui_s as Dictionary).duplicate(true)
		elif BossEscapeSettlementHelper.is_survival_ending(rd):
			surv = BossEscapeSettlementHelper.get_survival_ending_info(rd)
	var is_survival: bool = (not victory) and (not surv.is_empty()) and mode != "travel"
	var won: bool = victory and mode != "travel"
	var outcome: String = "travel_end" if mode == "travel" else ("victory" if won else ("survival" if is_survival else "defeat"))

	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var cid: String = RunMetaHelper.get_challenge_id(rd) if mode in ["daily", "challenge"] else ""
	var mode_label: String = "无尽旅行" if mode == "travel" else ("每日挑战" if mode == "daily" else ("挑战·" + str(ChallengeCatalog.get_challenge(cid).get("name", cid)) if mode == "challenge" else "植物爬塔"))

	var b_log: Array[Dictionary] = _extract_battle_log(rd)
	var totals_p: Dictionary = BattleMetricsService.get_persistent_totals(rd)
	var battles_fought: int = int(totals_p.get("battles", 0))
	var sum_dur: float = float(totals_p.get("dur_sec", 0.0))
	var sum_dmg: float = float(totals_p.get("dmg", 0.0))
	var avg_dps: float = float(totals_p.get("avg_dps", 0.0))

	var dctx_raw: Variant = rd.get("last_defeat_context")
	var dctx: Dictionary = (dctx_raw as Dictionary).duplicate(true) if dctx_raw is Dictionary else {}
	var t_floor: int = int(rd.call("get_total_floors")) if rd.has_method("get_total_floors") else int(rd.get("max_waves"))
	var g_floor: int = int(rd.call("get_global_floor")) if rd.has_method("get_global_floor") else int(rd.get("current_wave"))
	if outcome == "defeat" and not dctx.is_empty():
		g_floor = maxi(1, int(dctx.get("global_floor", g_floor)))
		t_floor = maxi(1, int(dctx.get("total_floors", t_floor)))
	elif is_survival and int(surv.get("global_floor", 0)) > 0:
		g_floor = int(surv.get("global_floor", g_floor))
		t_floor = maxi(1, int(surv.get("total_floors", t_floor)))

	var max_lives: int = maxi(1, RunModifierHelper.get_max_lives(rd))
	var lives_left: int = int(rd.get("run_lives"))
	if is_survival and surv.has("lives_left"):
		lives_left = int(surv.get("lives_left", lives_left))

	var grade: String = "C"; var grade_label: String = ""; var show_rating: bool = false
	var ending_title: String = ""; var ending_route: String = ""; var epilogue: String = ""
	var is_special_ending: bool = false; var is_true_ending: bool = false
	var bg_path: String = "res://assets/backgrounds/lawn_night.jpg"
	var defeat_node: String = ""
	var tr_round: int = 0; var tr_cleared: int = 0; var tr_best: int = 0; var tr_scene: String = ""

	if mode == "travel":
		var tr_st: Dictionary = TravelRunService.get_state(rd)
		tr_round = maxi(1, int(tr_st.get("round", 1)))
		tr_cleared = int(tr_st.get("max_cleared_round", 0))
		tr_best = maxi(tr_cleared, TravelRecordService.get_best_round())
		tr_scene = str(tr_st.get("scene_id", ""))
		grade = "R%d" % tr_round; grade_label = "已通 %d 轮" % tr_cleared
		ending_title = "旅行终结"
	elif won:
		var end_info: Dictionary = EndingRouteService.resolve_victory_ending(rd)
		var rat_w: Dictionary = TowerActConfig.compute_run_rating(rd, true)
		grade = str(rat_w.get("grade", "S")); grade_label = str(rat_w.get("label", "凯旋")); show_rating = true
		ending_title = str(end_info.get("title", "胜利 · 三幕家园远征"))
		ending_route = str(end_info.get("route_id", ""))
		is_special_ending = bool(end_info.get("is_special", false))
		is_true_ending = bool(end_info.get("is_true_ending", false))
		epilogue = str(end_info.get("epilogue", ""))
		bg_path = str(end_info.get("bg_path", "res://assets/backgrounds/lawn_day.jpg"))
	elif is_survival:
		grade = "逃"; grade_label = "绝境脱身"; show_rating = false
		var pen: int = int(surv.get("escape_penalty", 0))
		var bname: String = str(surv.get("boss_name", "终局首领"))
		ending_title = "绝境脱身"
		defeat_node = "消耗 %d♥，从%s手中逃生 · 本局未计通关" % [pen, bname]
	else:
		var rat_l: Dictionary = TowerActConfig.compute_run_rating(rd, false)
		grade = str(rat_l.get("grade", "C")); grade_label = str(rat_l.get("label", "初探迷雾")); show_rating = false
		if not dctx.is_empty():
			defeat_node = "%s · 第 %d/%d 层（%s · %s）" % [
				str(dctx.get("act_name", "")), g_floor, t_floor,
				str(dctx.get("node_name", "防线失守")), str(dctx.get("hazard_name", "晴朗草坪")),
			]
		ending_title = "防线失守 · 第 %d/%d 层" % [g_floor, t_floor]

	var bid: String = str(rd.get("selected_brain_id")); var hid: String = str(rd.get("selected_hero_id"))
	var diff_id: String = str(rd.get("difficulty_id")); var seed_val: int = int(rd.get("run_seed"))
	var arch: Dictionary = BuildArchetypeService.detect_archetype(rd)
	var deck_bundle: Dictionary = _build_deck_bundle(rd)
	var owned_items: Array[String] = _str_arr(rd.get("owned_items"))
	var syn_deck_raw: Array = deck_bundle["raw_battle_slots"] as Array
	var syn_dict: Dictionary = StatPipeline.get_tag_synergy_bonuses(syn_deck_raw, owned_items)
	var syn_labels: Array[String] = []
	for sv: Variant in (syn_dict.get("labels", []) as Array):
		syn_labels.append(str(sv))
	var tot_stats: Dictionary = StatPipeline.get_total_stats()
	var act_outcomes: Array[Dictionary] = _build_act_boss_outcomes(rd, outcome, surv, dctx)
	var tips: Array[String] = TowerActConfig.build_defeat_tips(rd) if (not won and mode != "travel") else ([] as Array[String])

	var buff_log: Array[Dictionary] = []
	if rd.get("acquired_buff_log") is Array:
		var raw_b: Array = rd.get("acquired_buff_log") as Array
		for i: int in range(maxi(0, raw_b.size() - 24), raw_b.size()):
			if raw_b[i] is Dictionary:
				var bd: Dictionary = raw_b[i] as Dictionary
				buff_log.append({"floor": int(bd.get("floor", 1)), "title": str(bd.get("title", "")), "detail": str(bd.get("detail", ""))})
	var cleared_acts: Array[int] = []
	if rd.get("cleared_acts") is Array:
		for av: Variant in (rd.get("cleared_acts") as Array): cleared_acts.append(int(av))
	var ts_now: float = Time.get_unix_time_from_system()
	var tele_v: Variant = rd.get("telemetry_state")
	var tele_id: String = str((tele_v as Dictionary).get("run_id", "")) if tele_v is Dictionary else ""

	return {
		"id": "", "timestamp": int(ts_now), "date_str": _format_now(ts_now),
		"mode": mode, "mode_label": mode_label, "challenge_id": cid, "outcome": outcome, "victory": won,
		"grade": grade, "grade_label": grade_label, "show_rating": show_rating,
		"ending_title": ending_title, "ending_route": ending_route,
		"is_special_ending": is_special_ending, "is_true_ending": is_true_ending,
		"epilogue": epilogue, "bg_path": bg_path, "defeat_node": defeat_node, "defeat_context": dctx,
		"survival_info": surv, "defeat_tips": tips,
		"brain_id": bid, "hero_id": hid, "brain_name": BrainTraitCatalog.resolve_display_name(bid, hid, dr),
		"difficulty_id": diff_id, "difficulty_name": DifficultyConfig.get_tier_name(diff_id), "ascension": RunMetaHelper.get_ascension(rd),
		"theme_id": str(rd.get("selected_theme_id")), "run_seed": seed_val, "seed_str": RunRngService.format_seed(seed_val),
		"archetype_id": str(arch.get("primary_id", "")), "archetype_name": str(arch.get("primary_name", "")), "archetype_short": str(arch.get("short_name", "")),
		"act": int(rd.get("current_act")), "global_floor": g_floor, "total_floors": t_floor, "cleared_acts": cleared_acts,
		"travel_round": tr_round, "travel_cleared_round": tr_cleared, "travel_best_round": tr_best, "travel_scene_id": tr_scene,
		"player_level": int(rd.get("player_level")), "lives_left": lives_left, "max_lives": max_lives, "gold": int(rd.get("gold")),
		"total_gold_earned": int(rd.get("total_gold_earned")), "total_zombies_killed": int(rd.get("total_zombies_killed")),
		"total_plants_placed": int(rd.get("total_plants_placed")), "total_sun_collected": int(rd.get("total_sun_collected")), "total_brain_cells": int(rd.get("total_brain_cells")),
		"battles_fought": battles_fought, "total_duration_sec": sum_dur, "total_damage": sum_dmg, "avg_dps": avg_dps,
		"deck": deck_bundle["all_snap"], "battle_deck": deck_bundle["battle_snap"], "bench_deck": deck_bundle["bench_snap"],
		"owned_items": owned_items, "boss_relics": _str_arr(rd.get("boss_relics")),
		"active_synergies": syn_labels, "total_stats": tot_stats, "act_boss_outcomes": act_outcomes,
		"newly_earned_unlocks": RunMetaHelper.get_settlement_unlocks(rd),
		"brain_traits": _str_arr(rd.get("brain_traits")), "buff_log": buff_log, "battle_log": b_log,
		"telemetry_run_id": tele_id, "has_snapshot_v2": true,
	}


static func _build_deck_bundle(rd: Node) -> Dictionary:
	var raw_deck: Array = rd.get("deck") as Array if rd.get("deck") is Array else []
	var raw_loadout: Array = rd.get("battle_loadout") as Array if rd.get("battle_loadout") is Array else []
	var card_slots: int = maxi(1, int(rd.get("card_slots")))
	var active_ids: Array[String] = LoadoutService.sanitize_loadout(raw_deck, raw_loadout, card_slots)
	var by_raw_id: Dictionary = {}
	var all_snap: Array[Dictionary] = []
	for i: int in range(raw_deck.size()):
		var raw_s: Dictionary = PlantGrowthService.normalize_slot(raw_deck[i] as Dictionary)
		var rpid: String = str(raw_s["plant_id"])
		var eff: Dictionary = PlantGrowthService.resolve_slot_effective(raw_deck, i)
		var snap: Dictionary = {
			"raw_plant_id": rpid,
			"plant_id": str(eff.get("plant_id", rpid)),
			"star": int(eff.get("star", raw_s["star"])),
			"is_imitater": bool(eff.get("is_imitater", false)),
			"imitater_tier": int(eff.get("imitater_tier", 0)),
			"inscription": str(eff.get("inscription", raw_s["inscription"])),
		}
		all_snap.append(snap)
		if not by_raw_id.has(rpid):
			by_raw_id[rpid] = {"snap": snap, "raw": raw_s}

	var battle_snap: Array[Dictionary] = []
	var raw_battle_slots: Array[Dictionary] = []
	var used_raw: Dictionary = {}
	for aid: String in active_ids:
		if by_raw_id.has(aid):
			var entry: Dictionary = by_raw_id[aid] as Dictionary
			battle_snap.append((entry["snap"] as Dictionary).duplicate(true))
			raw_battle_slots.append((entry["raw"] as Dictionary).duplicate(true))
			used_raw[aid] = true

	var bench_snap: Array[Dictionary] = []
	for s: Dictionary in all_snap:
		if not used_raw.has(str(s["raw_plant_id"])):
			bench_snap.append(s.duplicate(true))
	return {"all_snap": all_snap, "battle_snap": battle_snap, "bench_snap": bench_snap, "raw_battle_slots": raw_battle_slots}


static func _build_act_boss_outcomes(rd: Node, outcome: String, surv: Dictionary, dctx: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var max_acts: int = maxi(TowerActConfig.TOTAL_ACTS, int(rd.get("max_acts")))
	var cur_act: int = clampi(int(rd.get("current_act")), 1, max_acts)
	var recorded: Dictionary = RunMetaHelper.get_act_boss_outcomes(rd)
	var bmap: Dictionary = RunMetaHelper.get_act_boss_map(rd)
	var cleared: Array = rd.get("cleared_acts") as Array if rd.get("cleared_acts") is Array else []
	for a: int in range(1, max_acts + 1):
		var act_cfg: Dictionary = EndingRouteService.resolve_act_override(a, TowerActConfig.get_act(a), rd)
		var bvid: String = str(bmap.get(str(a), ""))
		var bdef: Dictionary = BossRosterCatalog.get_boss_by_id(bvid) if bvid != "" else {}
		var bname: String = str(bdef.get("boss_name", act_cfg.get("boss_name", "首领")))
		var status: String = "unreached"; var pen: int = 0
		if recorded.has(str(a)) and recorded[str(a)] is Dictionary:
			var r_e: Dictionary = recorded[str(a)] as Dictionary
			status = str(r_e.get("status", "unreached"))
			if str(r_e.get("boss_name", "")) != "": bname = str(r_e.get("boss_name", bname))
			pen = int(r_e.get("escape_penalty", 0))
		elif outcome == "survival" and a == int(surv.get("act_index", cur_act)):
			status = "escaped"; bname = str(surv.get("boss_name", bname)); pen = int(surv.get("escape_penalty", 0))
		elif outcome == "victory" and a <= cur_act:
			status = "killed"
		elif a in cleared:
			status = "killed"
		elif outcome == "defeat" and a == int(dctx.get("act_index", cur_act)):
			status = "failed"
		out.append({"act": a, "act_name": str(act_cfg.get("short", "第%d幕" % a)), "boss_name": bname, "status": status, "escape_penalty": pen})
	return out


static func ensure_compat_fields(rec: Dictionary) -> Dictionary:
	var out: Dictionary = rec.duplicate(true)
	out["_has_split_deck"] = out.has("battle_deck") and out["battle_deck"] is Array
	out["_has_boss_outcomes"] = out.has("act_boss_outcomes") and out["act_boss_outcomes"] is Array and not (out["act_boss_outcomes"] as Array).is_empty()
	out["_has_total_stats"] = out.has("total_stats") and out["total_stats"] is Dictionary and not (out["total_stats"] as Dictionary).is_empty()
	out["_has_max_lives"] = out.has("max_lives") and int(out.get("max_lives", 0)) > 0
	return out


static func _extract_battle_log(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var raw_v: Variant = RunModifierHelper.get_mods(rd).get("battle_log", [])
	if raw_v is Array and not (raw_v as Array).is_empty():
		for item_v: Variant in (raw_v as Array):
			if item_v is Dictionary: out.append((item_v as Dictionary).duplicate(true))
		return out
	for h: Dictionary in BattleMetricsService.get_run_history():
		out.append({
			"act": int(h.get("act", 1)), "floor": int(h.get("global_floor", 1)), "node_type": str(h.get("node_type", "")),
			"victory": bool(h.get("victory", false)), "dur_sec": float(h.get("duration_game_sec", 0.0)), "dps": float(h.get("avg_dps", 0.0)),
			"dmg": float(h.get("total_damage", 0.0)), "kills": int(h.get("zombies_killed", 0)), "boss_id": str(h.get("boss_id", "")),
			"lives": int(h.get("lives_left", 0)), "mowers": int(h.get("mowers_used", 0)), "wave_mod": str(h.get("wave_mod_id", "calm")),
		})
	return out


static func _str_arr(raw_v: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw_v is Array:
		for v: Variant in (raw_v as Array): out.append(str(v))
	return out


static func _format_now(ts_unix: float) -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(ts_unix))
	return "%04d-%02d-%02d %02d:%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1)), int(dt.get("hour", 0)), int(dt.get("minute", 0))]
