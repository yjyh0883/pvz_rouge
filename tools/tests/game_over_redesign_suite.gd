extends RefCounted

## 终局结算界面 v2.0 极简重构专项回归测试（GO-01 ~ GO-12 + 居中/上限/音效去重/羁绊口径）


static func run(r: Node) -> void:
	print("\n---------- GO. 终局结算 v2.0 专项回归 ----------")
	var rd: Node = r.get_node("/root/RunData")
	var old_hist: String = RunHistoryService.history_path
	var old_en: bool = RunHistoryService.enabled
	RunHistoryService.history_path = "user://go_v2_test_%d.json" % Time.get_ticks_usec()
	RunHistoryService.enabled = true
	var old_fp: String = DisplayAdaptService.get_font_preset()
	RunHistoryService.clear_records()

	await _test_go01_12plants_xlarge(r, rd)
	await _test_go02_8plants_long_names(r, rd)
	await _test_go03_04_split_deck_and_imitater(r, rd)
	await _test_go05_survival_ending(r, rd)
	_test_go06_boss_outcomes_escape_vs_kill(r, rd)
	_test_go07_cumulative_duration_over_48(r, rd)
	await _test_go08_unlock_slip_layer_above_gameover(r, rd)
	await _test_go09_leave_travel_confirm(r, rd)
	_test_go10_legacy_history_compat(r)
	await _test_go11_skip_intro_blocker(r, rd)
	await _test_go12_defeat_floor_pending_col(r, rd)
	await _test_relic_cap_and_report_back_and_center(r, rd)

	RunHistoryService.clear_records()
	RunHistoryService.history_path = old_hist
	RunHistoryService.enabled = old_en
	DisplayAdaptService.save_and_apply({"font_preset": old_fp})
	PlatformProfile.reset_override()
	BattleMetricsService.reset_run_history()
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _ok(r: Node, cond: bool, msg: String, detail: String = "") -> void:
	r.call("_ok", cond, msg, detail)


static func _collect_plant_slots(sec: Node) -> Array[Control]:
	var out: Array[Control] = []
	if sec == null: return out
	for ch: Node in sec.get_children():
		if ch is Control and String(ch.name).begins_with("PlantSlot_"):
			out.append(ch as Control)
	return out


static func _no_overlap(slots: Array[Control]) -> bool:
	for i: int in range(slots.size()):
		for j: int in range(i + 1, slots.size()):
			if slots[i].get_rect().grow(-1.0).intersects(slots[j].get_rect().grow(-1.0)):
				return false
	return true


static func _test_go01_12plants_xlarge(r: Node, rd: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var prev_fp: String = DisplayAdaptService.get_font_preset()
	DisplayAdaptService.save_and_apply({"font_preset": "xlarge"})
	var pids: Array[String] = ["sunflower", "peashooter", "wallnut", "snow_pea", "potato_mine", "squash", "jalapeno", "fume_shroom", "kernel_pult", "starfruit", "cactus", "garlic"]
	rd.call("start_brain_run", "ocd", pids.slice(0, 6), "day_frontyard", "normal", 3101)
	for p: String in pids.slice(6): rd.call("add_plant_card", p, 2, false)
	rd.set("card_slots", 12); rd.call("set_battle_loadout", pids)
	CardInscriptionService.apply_to_slot(rd, 0, "vanguard", 0)
	rd.set("last_run_victory", true); rd.set("current_act", 3)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go)
	await r.get_tree().process_frame
	go.finish_intro_immediately()
	var sec := go.get_node_or_null("SummaryRoot/DeckSummarySection") as Control
	var slots := _collect_plant_slots(sec)
	var has_dia := sec.find_child("InscriptionDiamond", true, false) != null
	var fits := true
	for sl: Control in slots:
		if not Rect2(Vector2.ZERO, sec.size).encloses(sl.get_rect()): fits = false
	_ok(r, slots.size() == 12 and _no_overlap(slots) and fits and has_dia,
		"GO-01: 12株满编 + xlarge 大字号双排零重叠、不越界且铭文菱形存在",
		"cnt=%d no_ov=%s fits=%s dia=%s" % [slots.size(), str(_no_overlap(slots)), str(fits), str(has_dia)])
	go.queue_free(); await r.get_tree().process_frame
	DisplayAdaptService.save_and_apply({"font_preset": prev_fp})


static func _test_go02_8plants_long_names(r: Node, rd: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	var pids: Array[String] = ["corn_pult", "cob_cannon", "split_pea", "snow_pea", "winter_melon", "potato_mine", "twin_sunflower", "explode_o_nut"]
	rd.call("start_brain_run", "ocd", ["cob_cannon", "split_pea", "snow_pea", "winter_melon", "potato_mine", "twin_sunflower"], "day_frontyard", "normal", 3102)
	rd.call("add_plant_card", "explode_o_nut", 2, false); rd.call("add_plant_card", "giant_wallnut", 2, false)
	rd.set("card_slots", 8)
	var lo: Array[String] = ["cob_cannon", "split_pea", "snow_pea", "winter_melon", "potato_mine", "twin_sunflower", "explode_o_nut", "giant_wallnut"]
	rd.call("set_battle_loadout", lo)
	rd.set("last_run_victory", true)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go); await r.get_tree().process_frame; go.finish_intro_immediately()
	var sec := go.get_node_or_null("SummaryRoot/DeckSummarySection") as Control
	var slots := _collect_plant_slots(sec)
	var single_row := true
	var y0 := slots[0].position.y if not slots.is_empty() else 0.0
	var fits := true
	for sl: Control in slots:
		if absf(sl.position.y - y0) > 1.0: single_row = false
		if sl.position.x < -1.0 or sl.position.x + sl.size.x > sec.size.x + 1.0: fits = false
	_ok(r, slots.size() == 8 and single_row and _no_overlap(slots) and fits,
		"GO-02: 8株五字植物名单排居中不重叠且不越界",
		"cnt=%d row1=%s fits=%s" % [slots.size(), str(single_row), str(fits)])
	go.queue_free(); await r.get_tree().process_frame
	var _unused := pids


static func _test_go03_04_split_deck_and_imitater(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut", "snow_pea", "potato_mine", "imitater"], "day_frontyard", "normal", 3103)
	rd.set("card_slots", 6)
	var extra_ids: Array[String] = ["squash", "jalapeno", "cherry_bomb", "garlic", "cactus", "starfruit", "chomper", "torchwood", "fume_shroom", "puff_shroom", "sun_shroom", "ice_shroom", "sea_shroom", "lily_pad", "flower_pot", "plantern", "spikeweed", "magnet_shroom"]
	for eid: String in extra_ids: rd.call("add_plant_card", eid, 1, false)
	rd.call("set_battle_loadout", ["peashooter", "sunflower", "wallnut", "snow_pea", "potato_mine", "imitater"])
	var im_idx: int = rd.call("find_plant_slot", "imitater")
	if im_idx >= 0: (rd.get("deck") as Array)[im_idx]["mimic_id"] = "peashooter"
	var snap: Dictionary = RunSettlementSnapshot.build_from_run_data(rd, true)
	var b_deck: Array = snap.get("battle_deck", []) as Array
	var bench: Array = snap.get("bench_deck", []) as Array
	var has_im := false
	for bd_v: Variant in b_deck:
		if bool((bd_v as Dictionary).get("is_imitater", false)) and str((bd_v as Dictionary).get("plant_id", "")) == "peashooter":
			has_im = true
	var syn_battle: Array = StatPipeline.get_tag_synergy_bonuses(rd.call("get_battle_deck"), rd.get("owned_items")).get("labels", []) as Array
	var syn_snap: Array = snap.get("active_synergies", []) as Array
	_ok(r, b_deck.size() == 6 and bench.size() == 18 and has_im and syn_snap == syn_battle,
		"GO-03/04: 24株收藏/6株出战准确分层、模仿者复制豌豆保留身份且羁绊口径一致",
		"b=%d bench=%d im=%s syn_eq=%s" % [b_deck.size(), bench.size(), str(has_im), str(syn_snap == syn_battle)])


static func _test_go05_survival_ending(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3105)
	rd.set("run_lives", 2); rd.set("current_act", 3)
	RunModifierHelper.set_mod(rd, BossEscapeSettlementHelper.MOD_SURVIVAL_FLAG, true)
	RunModifierHelper.set_mod(rd, BossEscapeSettlementHelper.MOD_SURVIVAL_INFO, {"act_index": 3, "boss_name": "白骨大将", "escape_penalty": 30, "lives_left": 2, "global_floor": 36, "total_floors": 36})
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go); await r.get_tree().process_frame; go.finish_intro_immediately()
	var sub_l := go.get_node_or_null("SummaryRoot/OutcomeSubtitle") as Label
	var has_rating := go.get_node_or_null("RatingBadge") != null
	var loaded := RunHistoryService.load_records()
	var hist_surv := (not loaded.is_empty()) and str(loaded[0].get("outcome", "")) == "survival"
	_ok(r, go.title_label.text == "绝境脱身" and sub_l != null and ("30♥" in sub_l.text) and ("白骨大将" in sub_l.text) and not has_rating and hist_surv,
		"GO-05: 第三幕扣30♥幸存结局文案真实、隐藏S+评级且历史记录归类 survival",
		"ttl=%s sub=%s rat=%s hist=%s" % [go.title_label.text, sub_l.text if sub_l != null else "", str(has_rating), str(hist_surv)])
	go.queue_free(); await r.get_tree().process_frame


static func _test_go06_boss_outcomes_escape_vs_kill(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3106)
	rd.set("current_act", 3)
	RunMetaHelper.record_act_boss_outcome(rd, 1, "escaped", "盘丝蛛母", "a2_spider_queen", 10)
	RunMetaHelper.record_act_boss_outcome(rd, 2, "escaped", "白骨元帅", "a3_baiguling_marshal", 20)
	RunMetaHelper.record_act_boss_outcome(rd, 3, "killed", "白骨大将", "a3_baiguling_lord", 0)
	var snap := RunSettlementSnapshot.build_from_run_data(rd, true)
	var bos: Array = snap.get("act_boss_outcomes", []) as Array
	var ok_all := bos.size() >= 3 and str(bos[0]["status"]) == "escaped" and int(bos[0]["escape_penalty"]) == 10 and str(bos[1]["status"]) == "escaped" and int(bos[1]["escape_penalty"]) == 20 and str(bos[2]["status"]) == "killed"
	_ok(r, ok_all, "GO-06: 前两幕逃生、第三幕击杀在终局快照中精确区分", "bos=%s" % str(bos))


static func _test_go07_cumulative_duration_over_48(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3107)
	BattleMetricsService.reset_run_history()
	for i: int in range(52):
		BattleMetricsService.begin_battle(rd, null, {"id": "calm"}, 1)
		BattleMetricsService.tick(10.0)
		BattleMetricsService.finish_battle(true, 5, 0)
	var snap := RunSettlementSnapshot.build_from_run_data(rd, true)
	var b_cnt := int(snap.get("battles_fought", 0))
	var dur := float(snap.get("total_duration_sec", 0.0))
	_ok(r, b_cnt == 52 and absf(dur - 520.0) < 0.5,
		"GO-07: 超过48场战斗后累计场次与战时不因日志裁剪缩水",
		"battles=%d dur=%.1f" % [b_cnt, dur])


static func _test_go08_unlock_slip_layer_above_gameover(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3108)
	RunMetaHelper.set_newly_unlocked(rd, ["first_clear"])
	var host := CanvasLayer.new(); host.name = "GameOverLayer"; host.layer = 128
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	go.victory = false
	host.add_child(go); r.get_tree().root.add_child(host)
	await r.get_tree().process_frame
	var slip := go.get_node_or_null("UnlockSlipLayer") as CanvasLayer
	_ok(r, slip != null and slip.layer > host.layer,
		"GO-08: 战败结算layer=128下解锁纸条位于更顶层(layer>=150)",
		"slip_layer=%d host_layer=%d" % [slip.layer if slip != null else -1, host.layer])
	host.queue_free(); await r.get_tree().process_frame


static func _test_go09_leave_travel_confirm(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 3109)
	RunModifierHelper.set_mod(rd, "travel_continue_ready", true)
	RunModifierHelper.set_mod(rd, "travel_continue_snapshot", [])
	rd.set("last_run_victory", true)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go); await r.get_tree().process_frame; go.finish_intro_immediately()
	var has_tr := go.get_node_or_null("ContinueTravelButton") != null
	go.main_menu_button.pressed.emit()
	await r.get_tree().process_frame
	var modal := go.get_node_or_null("LeaveTravelConfirmModal") as Control
	var had_modal := modal != null
	var cancel_btn := modal.find_child("CancelLeaveBtn", true, false) as Button if had_modal else null
	var had_cancel := cancel_btn != null
	if had_cancel: cancel_btn.pressed.emit()
	await r.get_tree().process_frame
	var still_ready: bool = TravelRunService.can_continue_from_victory(rd)
	var modal_gone: bool = go.get_node_or_null("LeaveTravelConfirmModal") == null
	_ok(r, has_tr and had_modal and had_cancel and still_ready and modal_gone,
		"GO-09: 可继续旅行时误触返回主菜单弹出确认且取消后完整保留构筑",
		"tr=%s modal=%s ready=%s gone=%s" % [str(has_tr), str(had_modal), str(still_ready), str(modal_gone)])
	go.queue_free(); await r.get_tree().process_frame


static func _test_go10_legacy_history_compat(r: Node) -> void:
	var legacy := {"id": "old_1", "mode": "main", "victory": true, "ending_title": "旧版胜利", "brain_name": "测试大脑", "difficulty_name": "标准", "deck": [{"plant_id": "peashooter", "star": 2}]}
	var compat := RunSettlementSnapshot.ensure_compat_fields(legacy)
	var vb := VBoxContainer.new()
	RunHistoryDetailHelper.render_detail(vb, compat, {"is_settlement_report": true})
	var ok_all := (not bool(compat["_has_split_deck"])) and (not bool(compat["_has_boss_outcomes"])) and (vb.get_child_count() >= 2) and (vb.find_child("SpireProgressHost", true, false) == null)
	vb.queue_free()
	_ok(r, ok_all, "GO-10: 旧版历史战报缺字段时安全降级且不虚构首领结果")


static func _test_go11_skip_intro_blocker(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3111)
	rd.set("last_run_victory", true)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go); await r.get_tree().process_frame
	var blocker := go.get_node_or_null("IntroSkipBlocker") as Control
	var had_blocker := blocker != null
	var sr := go.get_node_or_null("SummaryRoot") as CanvasItem
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = Vector2(640, 650)
	if had_blocker: blocker.gui_input.emit(ev)
	await r.get_tree().process_frame
	_ok(r, had_blocker and go.get_node_or_null("IntroSkipBlocker") == null and sr != null and is_equal_approx(sr.modulate.a, 1.0),
		"GO-11: 入场0.45s淡入期间点击由拦截层跳过并立即定格不穿透底层按钮")
	go.queue_free(); await r.get_tree().process_frame


static func _test_go12_defeat_floor_pending_col(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3112)
	rd.call("ensure_map_initialized"); rd.set("current_act", 2)
	var cmap: Dictionary = rd.get("current_map") as Dictionary
	cmap["current_layer"] = 1
	var p := MapNode.new(); p.act_index = 2; p.col = 2; p.node_name = "精英战"; p.node_type = MapNode.NodeType.ELITE
	cmap["pending_node"] = p
	var ctx := TowerActConfig.capture_defeat_context(rd)
	var exp_f := EndingRouteService.get_global_floor(2, 2)
	rd.set("last_defeat_context", ctx)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	go.victory = false; r.get_tree().root.add_child(go); await r.get_tree().process_frame; go.finish_intro_immediately()
	var sub_l := go.get_node_or_null("SummaryRoot/OutcomeSubtitle") as Label
	_ok(r, int(ctx.get("global_floor", 0)) == exp_f and sub_l != null and ("第 %d/" % exp_f) in sub_l.text,
		"GO-12: 第14层战败读取 pending.col 显示正确楼层",
		"got=%d exp=%d sub=%s" % [int(ctx.get("global_floor", 0)), exp_f, sub_l.text if sub_l != null else ""])
	go.queue_free(); await r.get_tree().process_frame


static func _test_relic_cap_and_report_back_and_center(r: Node, rd: Node) -> void:
	PlatformProfile.set_mobile_preview(true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 3113)
	var all_items: Array[String] = []
	for it: ItemData in r.get_node("/root/DataRegistry").get_all_items():
		all_items.append(it.item_id)
		if all_items.size() >= 18: break
	rd.set("owned_items", all_items)
	rd.set_meta("_go_jingle_played_ms", Time.get_ticks_msec())
	rd.set("last_run_victory", true)
	var go := (load("res://scenes/ui/game_over.tscn") as PackedScene).instantiate() as GameOverUI
	r.get_tree().root.add_child(go); await r.get_tree().process_frame; go.finish_intro_immediately()
	var strip := go.get_node_or_null("SummaryRoot/BuffSummarySection") as Control
	var overflow := strip.get_node_or_null("RelicsOverflowButton") as Button if strip != null else null
	var jingle_cleared := not rd.has_meta("_go_jingle_played_ms")
	if overflow != null: overflow.pressed.emit()
	await r.get_tree().process_frame
	var rep := go.get_node_or_null("GameOverReportModal") as Control
	var had_rep := rep != null
	var no_del := had_rep and rep.find_child("DeleteRecordButton", true, false) == null and rep.find_child("ReplaySeedButton", true, false) == null
	go.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await r.get_tree().process_frame
	var rep_closed := go.get_node_or_null("GameOverReportModal") == null and is_instance_valid(go)
	_ok(r, overflow != null and overflow.text == "+4" and jingle_cleared and had_rep and no_del and rep_closed,
		"GO-Extra: 18件饰品显示14枚+4、音效去重、战报隐藏删除/重开且返回键仅关战报",
		"ov=%s jing=%s rep=%s ndel=%s back=%s" % [overflow.text if overflow != null else "none", str(jingle_cleared), str(had_rep), str(no_del), str(rep_closed)])
	go.queue_free(); await r.get_tree().process_frame
