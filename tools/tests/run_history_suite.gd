extends RefCounted

## 对局记录（Run History）数据采集、去重、筛选、生涯统计与 UI 交互回归测试（RH-1 ~ RH-4）


static func run(r: Node) -> void:
	print("\n---------- RH. 对局记录回归 ----------")
	var rd: Node = r.get_node("/root/RunData")
	var old_path: String = RunHistoryService.history_path
	var old_enabled: bool = RunHistoryService.enabled
	var test_path: String = "user://run_history_test_%d.json" % Time.get_ticks_usec()
	RunHistoryService.history_path = test_path
	RunHistoryService.enabled = true
	RunHistoryService.clear_records()
	RunHistoryService.consume_pending_replay()

	await _test_rh1_main_victory_and_idempotency(r, rd)
	_test_rh2_travel_continuation_separate_record(r, rd)
	_test_rh3_modes_filter_stats_cap_delete(r, rd)
	await _test_rh4_overlay_and_replay_flow(r, rd)

	RunHistoryService.clear_records()
	RunHistoryService.history_path = old_path
	RunHistoryService.enabled = old_enabled
	RunHistoryService.consume_pending_replay()
	PlatformProfile.reset_override()
	BattleMetricsService.reset_run_history()
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _test_rh1_main_victory_and_idempotency(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "snow_pea"], "day_frontyard", "normal", 77889)
	rd.call("ensure_map_initialized")
	rd.set("total_zombies_killed", 64)
	rd.set("total_plants_placed", 22)
	rd.set("total_sun_collected", 1850)
	rd.set("player_level", 4)
	rd.call("add_item", "butter_jar")
	rd.call("apply_boss_relic", "relic_butter_crown")
	rd.call("record_buff_acquired", "寒冰强化", "减速 +10%", "chip")
	BattleMetricsService.begin_battle(rd, null, {"id": "calm"}, 2)
	BattleMetricsService.tick(18.0)
	BattleMetricsService.record_damage(null, 0.0, 900.0, "direct", false)
	BattleMetricsService.record_zombie_died(null)
	BattleMetricsService.finish_battle(true, 5, 0)

	var rec: Dictionary = RunHistoryService.record_from_run_data(rd, true)
	var dup: Dictionary = RunHistoryService.record_from_run_data(rd, true)
	var loaded: Array[Dictionary] = RunHistoryService.load_records()
	var b_log: Array = rec.get("battle_log", []) as Array
	var deck: Array = rec.get("deck", []) as Array
	var ok_all: bool = (not rec.is_empty()) and dup.is_empty() and loaded.size() == 1 \
		and str(loaded[0].get("mode", "")) == "main" \
		and bool(loaded[0].get("victory", false)) \
		and str(loaded[0].get("seed_str", "")) == "77889" \
		and int(loaded[0].get("total_zombies_killed", 0)) == 64 \
		and b_log.size() == 1 and int(b_log[0].get("kills", 0)) == 1 \
		and deck.size() >= 3 \
		and ("butter_jar" in (loaded[0].get("owned_items", []) as Array)) \
		and ("relic_butter_crown" in (loaded[0].get("boss_relics", []) as Array))
	_ok(r, ok_all, "RH-1: 主线胜利完整落盘（含战报明细/卡组/饰品/圣物/种子）且同局幂等去重",
		"cnt=%d b_log=%d deck=%d seed=%s" % [loaded.size(), b_log.size(), deck.size(), str(rec.get("seed_str", ""))])
	await r.get_tree().process_frame


static func _test_rh2_travel_continuation_separate_record(r: Node, rd: Node) -> void:
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	var entered: bool = TravelRunService.enter_from_victory(rd)
	var tr_st: Dictionary = TravelRunService.get_state(rd)
	tr_st["round"] = 7
	tr_st["max_cleared_round"] = 6
	TravelRunService.set_state(rd, tr_st)
	var tr_rec: Dictionary = RunHistoryService.record_from_run_data(rd, false)
	var loaded: Array[Dictionary] = RunHistoryService.load_records()
	var ok_all: bool = entered and (not tr_rec.is_empty()) and loaded.size() == 2 \
		and str(loaded[0].get("mode", "")) == "travel" \
		and str(loaded[0].get("outcome", "")) == "travel_end" \
		and int(loaded[0].get("travel_round", 0)) == 7 \
		and int(loaded[0].get("travel_cleared_round", 0)) == 6 \
		and str(loaded[1].get("mode", "")) == "main" \
		and bool(loaded[1].get("victory", false))
	_ok(r, ok_all, "RH-2: 主线通关继续旅行后结算产出独立旅行战报且不覆盖主线胜场",
		"cnt=%d m0=%s m1=%s" % [loaded.size(), str(loaded[0].get("mode", "")) if loaded.size() > 0 else "", str(loaded[1].get("mode", "")) if loaded.size() > 1 else ""])
	TravelSaveService.clear_save()


static func _test_rh3_modes_filter_stats_cap_delete(r: Node, rd: Node) -> void:
	ChallengeCatalog.start_challenge_run(rd, "ch_minimal_deck", r.get_node("/root/DataRegistry"))
	RunHistoryService.record_from_run_data(rd, false)
	ChallengeCatalog.start_daily_run(rd, {"year": 2026, "month": 12, "day": 25}, r.get_node("/root/DataRegistry"))
	RunHistoryService.record_from_run_data(rd, true)
	RunHistoryService.record_izombie_run(true, 10, 320, ["basic", "cone"], 55667, 50, 480, 35)

	var all_recs: Array[Dictionary] = RunHistoryService.load_records()
	var f_ch: Array[Dictionary] = RunHistoryService.filter_records(all_recs, "challenge", "all", "")
	var f_iz: Array[Dictionary] = RunHistoryService.filter_records(all_recs, "izombie", "victory", "")
	var f_q: Array[Dictionary] = RunHistoryService.filter_records(all_recs, "all", "all", "77889")
	var st: Dictionary = RunHistoryService.compute_career_stats(all_recs)
	var filter_ok: bool = all_recs.size() == 5 and f_ch.size() == 2 and f_iz.size() == 1 and f_q.size() == 2 \
		and int(st["total"]) == 5 and int(st["victories"]) == 3 and int(st["defeats"]) == 2 \
		and int(st["best_travel_round"]) == 6 and int(st["total_kills"]) >= 64

	var target_id: String = str(f_iz[0].get("id", "")) if not f_iz.is_empty() else ""
	var del_ok: bool = target_id != "" and RunHistoryService.delete_record(target_id) and RunHistoryService.load_records().size() == 4

	var bulk: Array[Dictionary] = []
	for i: int in range(RunHistoryService.MAX_RECORDS + 15):
		bulk.append({"id": "b_%d" % i, "mode": "main", "victory": i % 2 == 0})
	RunHistoryService.save_records(bulk)
	var cap_ok: bool = RunHistoryService.load_records().size() == RunHistoryService.MAX_RECORDS
	RunHistoryService.clear_records()
	var clr_ok: bool = RunHistoryService.load_records().is_empty()
	_ok(r, filter_ok and del_ok and cap_ok and clr_ok,
		"RH-3: 挑战/每日/我是僵尸记录、筛选搜索、生涯统计、单删、上限裁剪与清空全部正确",
		"flt=%s(all=%d ch=%d iz=%d q=%d tot=%d w=%d l=%d tr=%d k=%d) del=%s cap=%s clr=%s" % [
			str(filter_ok), all_recs.size(), f_ch.size(), f_iz.size(), f_q.size(),
			int(st["total"]), int(st["victories"]), int(st["defeats"]), int(st["best_travel_round"]), int(st["total_kills"]),
			str(del_ok), str(cap_ok), str(clr_ok),
		])


static func _test_rh4_overlay_and_replay_flow(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "minimalist", ["peashooter", "sunflower"], "day_frontyard", "hard", 91234)
	rd.call("ensure_map_initialized")
	var saved: Dictionary = RunHistoryService.record_from_run_data(rd, true)
	var saved_id: String = str(saved.get("id", ""))

	PlatformProfile.set_mobile_preview(false)
	var mm: MainMenu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var log_btn: Button = mm.get_node_or_null("OpenTelemetryButton") as Button
	var lbl_n: Label = log_btn.get_node_or_null("WoodLabel") as Label if log_btn != null else null
	var btn_ok: bool = log_btn != null and log_btn.visible and lbl_n != null and lbl_n.text == "对局记录"
	log_btn.pressed.emit()
	await r.get_tree().process_frame
	var ov: RunHistoryOverlay = mm.get_node_or_null("RunHistoryOverlay") as RunHistoryOverlay
	var desk_dir: Control = ov.find_child("OpenDirButton", true, false) as Control if ov != null else null
	var card: Control = ov.find_child("RecordCard_" + saved_id, true, false) as Control if ov != null else null
	var copy_b: Control = ov.find_child("CopySeedButton", true, false) as Control if ov != null else null
	var replay_b: Control = ov.find_child("ReplaySeedButton", true, false) as Control if ov != null else null
	var del_b: Control = ov.find_child("DeleteRecordButton", true, false) as Control if ov != null else null
	var ov_ok: bool = ov != null and desk_dir != null and desk_dir.visible \
		and card != null and copy_b != null and replay_b != null and del_b != null
	var ov_dbg: String = "ov=%s dir=%s card=%s copy=%s replay=%s del=%s" % [
		str(ov != null), str(desk_dir != null and desk_dir.visible),
		str(card != null), str(copy_b != null), str(replay_b != null), str(del_b != null),
	]
	if ov != null:
		ov.set_filters("main", "victory", "91234")
		await r.get_tree().process_frame
		var found_after: bool = ov.find_child("RecordCard_" + saved_id, true, false) != null
		ov_ok = ov_ok and found_after
		ov_dbg += " after=" + str(found_after)
		ov.queue_free()
	mm.queue_free()
	await r.get_tree().process_frame

	PlatformProfile.set_mobile_preview(true)
	var mobile_ov := RunHistoryOverlay.open(r.get_tree().root)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var kpis_ok := mobile_ov._career_box.get_child_count() == 5
	for card_v in mobile_ov._career_box.get_children():
		var labels := card_v.find_children("*", "Label", true, false)
		kpis_ok = kpis_ok and labels.size() == 2 and (labels[1] as Label).size.y >= 24.0 and not (labels[1] as Label).text.is_empty()
	_ok(r,kpis_ok,"RH-5: all mobile career KPI values have visible height")
	mobile_ov.queue_free()
	await r.get_tree().process_frame
	PlatformProfile.set_mobile_preview(false)

	RunHistoryService.queue_replay("91234", "minimalist", "hard")
	var hs: HeroSelectUI = (load("res://scenes/hero_select.tscn") as PackedScene).instantiate() as HeroSelectUI
	r.get_tree().root.add_child(hs)
	await r.get_tree().process_frame
	var replay_ok: bool = hs._seed_input != null and hs._seed_input.text == "91234" \
		and hs.selected_brain_id == "minimalist" and hs.selected_difficulty_id == "hard"
	hs.queue_free()
	await r.get_tree().process_frame

	_ok(r, btn_ok and ov_ok and replay_ok,
		"RH-4: 主菜单「对局记录」打开浮层、筛选渲染详情按钮并支持种子复刻自动回填选人页",
		"btn=%s %s replay=%s" % [str(btn_ok), ov_dbg, str(replay_ok)])


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)
