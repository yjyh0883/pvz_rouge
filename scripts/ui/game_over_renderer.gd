extends RefCounted
class_name GameOverRenderer

## 终局胜利/失败分层总结面板渲染器（暂停态兼容动画、爬塔轨迹、终局阵容/圣物墙与战败复盘）


static func build_summary(root: Control, victory: bool, run_data: Node) -> Panel:
	var old := root.get_node_or_null("SummaryRoot")
	if old: old.queue_free()

	var summary := Panel.new()
	summary.name = "SummaryRoot"
	summary.position = Vector2(96, 118); summary.size = Vector2(1088, 506)
	summary.process_mode = Node.PROCESS_MODE_ALWAYS
	var accent := Color(1.0, 0.84, 0.24, 1.0) if victory else Color(0.72, 0.52, 0.28, 1.0)
	summary.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, accent, 10))
	root.add_child(summary)

	var rating := TowerActConfig.compute_run_rating(run_data, victory)
	_build_top_badge(summary, victory, run_data, rating)

	var spire_host := Control.new(); spire_host.name = "SpireProgressHost"
	spire_host.position = Vector2(18, 66); spire_host.size = Vector2(1052, 68)
	summary.add_child(spire_host)
	TowerProgressBar.build_spire_progress(spire_host, {
		"compact": false, "position": Vector2.ZERO, "size": Vector2(1052, 68),
		"current_act": int(run_data.get("current_act")),
		"current_layer": int(run_data.call("get_current_layer")) if run_data.has_method("get_current_layer") else 1,
		"cleared_acts": run_data.get("cleared_acts") as Array,
		"victory": victory, "failed": not victory,
		"global_floor": int(run_data.call("get_global_floor")) if run_data.has_method("get_global_floor") else int(run_data.get("current_wave")),
		"total_floors": int(run_data.call("get_total_floors")) if run_data.has_method("get_total_floors") else int(run_data.get("max_waves")),
	})

	var kpi_labels := _build_left_column(summary, run_data)
	_build_right_column(summary, victory, run_data)
	_animate_entry(summary, kpi_labels, run_data)
	return summary


static func _build_top_badge(summary: Panel, victory: bool, run_data: Node, rating: Dictionary) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var dr := loop.root.get_node_or_null("DataRegistry") if loop else null
	var d_name := DifficultyConfig.get_tier_name(str(run_data.get("difficulty_id")))
	var h_name := BrainTraitCatalog.resolve_display_name(str(run_data.get("selected_brain_id")), str(run_data.get("selected_hero_id")), dr)
	var defeat: Dictionary = run_data.get("last_defeat_context") as Dictionary if run_data.get("last_defeat_context") is Dictionary else {}
	var surv_info: Dictionary = run_data.get_meta("_ui_survival_ending_info", {}) as Dictionary if (not victory and run_data.has_meta("_ui_survival_ending_info")) else {}
	var end_info := EndingRouteService.resolve_victory_ending(run_data) if victory else {}
	var win_line := ("%s！已征服 %d 个终局印记" % [str(end_info.get("title", "异界远征全破")), (end_info.get("owned_routes", []) as Array).size()]) if bool(end_info.get("is_special", false)) else "三幕远征全破！完美守护家园防线"
	var status_line := win_line if victory else (("付 %d♥ 逃离【%s】· 幸存结局（无真胜利与结局解锁）" % [int(surv_info.get("escape_penalty", 0)), str(surv_info.get("boss_name", "终局首领"))]) if not surv_info.is_empty() else ("止步于【%s】· 第 %d/%d 层（%s · %s）" % [
		str(defeat.get("act_name", TowerActConfig.get_act(int(run_data.get("current_act")))["name"])),
		int(defeat.get("global_floor", run_data.call("get_global_floor"))),
		int(defeat.get("total_floors", run_data.call("get_total_floors"))),
		str(defeat.get("node_name", "防线失守")), str(defeat.get("hazard_name", "晴朗草坪"))
	]))

	var seed_val := int(run_data.get("run_seed"))
	var seed_str := RunRngService.format_seed(seed_val)
	var top_row := HBoxContainer.new()
	top_row.position = Vector2(20, 8); top_row.size = Vector2(1048, 52)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 12)
	summary.add_child(top_row)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	left_vb.add_theme_constant_override("separation", 2)
	top_row.add_child(left_vb)

	var seed_tag := ("  ·  种子 %s" % seed_str) if seed_str != "" else ""
	var l1 := _make_lbl("【%s · %s难度】%s" % [h_name, d_name, seed_tag], 17, Color(1.0, 0.94, 0.48))
	l1.clip_text = true; l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	FontStyles.apply_title(l1); left_vb.add_child(l1)

	var l2 := _make_lbl(status_line, 16, Color(0.99, 0.98, 0.92))
	l2.clip_text = true; l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left_vb.add_child(l2)

	if seed_str != "":
		var cbtn := Button.new()
		cbtn.name = "CopySeedButton"
		cbtn.custom_minimum_size = Vector2(118, 42)
		cbtn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cbtn.text = "复制种子"; cbtn.process_mode = Node.PROCESS_MODE_ALWAYS
		cbtn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		VisualAssets.apply_stone_button_style(cbtn); VisualAssets.add_hover_pop(cbtn, 1.04)
		cbtn.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(seed_str)
			cbtn.text = "已复制!"
		)
		top_row.add_child(cbtn)

	var r_col: Color = rating["color"] as Color
	var badge := Panel.new(); badge.name = "RatingBadge"
	badge.custom_minimum_size = Vector2(236, 48)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.pivot_offset = Vector2(118, 24)
	badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.16, 0.08, 0.98), r_col))
	top_row.add_child(badge)
	var bl := _make_lbl("评级 %s · %s" % [str(rating["grade"]), str(rating["label"])], 20, r_col, HORIZONTAL_ALIGNMENT_CENTER)
	bl.set_anchors_preset(Control.PRESET_FULL_RECT); bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FontStyles.apply_title(bl); badge.add_child(bl)


static func _build_left_column(summary: Panel, run_data: Node) -> Array[Dictionary]:
	var kpi_box := _make_section(summary, Vector2(18, 144), Vector2(520, 178), "战局关键数据", Color(1.0, 0.88, 0.34))
	var grid := GridContainer.new(); grid.columns = 3
	grid.position = Vector2(12, 32); grid.size = Vector2(496, 136)
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8)
	kpi_box.add_child(grid)

	var g_floor := int(run_data.call("get_global_floor")) if run_data.has_method("get_global_floor") else int(run_data.get("current_wave"))
	var t_floor := int(run_data.call("get_total_floors")) if run_data.has_method("get_total_floors") else int(run_data.get("max_waves"))
	var kpi_defs := [
		{"title": "击杀僵尸", "val": int(run_data.get("total_zombies_killed")), "fmt": "%d 只", "col": Color(0.62, 0.08, 0.06)},
		{"title": "推进层数", "val": g_floor, "fmt": "%%d / %d 层" % t_floor, "col": Color(0.06, 0.38, 0.12)},
		{"title": "累计金币", "val": int(run_data.get("total_gold_earned")), "fmt": "%dG", "col": Color(0.56, 0.28, 0.00)},
		{"title": "大脑进化", "val": int(run_data.get("player_level")), "fmt": "Lv.%%d·%d脑" % int(run_data.get("total_brain_cells")), "col": Color(0.46, 0.08, 0.42)},
		{"title": "种植次数", "val": int(run_data.get("total_plants_placed")), "fmt": "%d 株", "col": Color(0.05, 0.38, 0.22)},
		{"title": "收集阳光", "val": int(run_data.get("total_sun_collected")), "fmt": "%d ☀", "col": Color(0.58, 0.26, 0.00)},
	]
	var anim_items: Array[Dictionary] = []
	for kd in kpi_defs:
		var card := Panel.new(); card.custom_minimum_size = Vector2(158, 62)
		card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Color(0.56, 0.38, 0.18, 1.0), 0, 0, Color(0.98, 0.95, 0.86, 0.99)))
		var t := Pvz1UiStyle.make_ink_label(str(kd["title"]), 14, 18, Color(0.24, 0.14, 0.05), true, false, HORIZONTAL_ALIGNMENT_LEFT)
		t.position = Vector2(10, 4); t.size = Vector2(138, 22); card.add_child(t)
		var v := Pvz1UiStyle.make_ink_label("0", 20, 22, kd["col"] as Color, true, false, HORIZONTAL_ALIGNMENT_LEFT)
		v.position = Vector2(10, 26); v.size = Vector2(142, 32); v.clip_text = true; v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; card.add_child(v)
		grid.add_child(card)
		anim_items.append({"lbl": v, "target": int(kd["val"]), "fmt": str(kd["fmt"])})

	var deck_box := _make_section(summary, Vector2(18, 330), Vector2(520, 162), "终局植物阵容", Color(0.58, 0.96, 0.54))
	deck_box.name = "DeckSummarySection"
	var deck_scroll := ScrollContainer.new(); deck_scroll.name = "DeckSummaryScroll"
	deck_scroll.position = Vector2(12, 32); deck_scroll.size = Vector2(496, 124)
	deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_box.add_child(deck_scroll)
	TouchScrollGestureController.attach(deck_scroll, "horizontal")
	var deck_row := HBoxContainer.new(); deck_row.name = "DeckSummaryCards"
	deck_row.add_theme_constant_override("separation", 8)
	deck_scroll.add_child(deck_row)
	var loop := Engine.get_main_loop() as SceneTree
	var dr := loop.root.get_node_or_null("DataRegistry") if loop else null
	var deck: Array = run_data.get("deck") as Array if run_data.get("deck") is Array else []
	for i in range(deck.size()):
		var eff: Dictionary = run_data.call("resolve_deck_slot", i) if run_data.has_method("resolve_deck_slot") else (deck[i] as Dictionary)
		var pid := str(eff.get("plant_id", "peashooter")); var tier := int(eff.get("star", 1))
		var pd: Resource = dr.call("get_plant", pid) as Resource if dr else null
		var tc := StatPipeline.get_star_color(tier)
		var slot := Panel.new(); slot.custom_minimum_size = Vector2(102, 118)
		slot.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.98, 0.95, 0.86, 0.99), tc, 2, 7))
		slot.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(5, 4), Vector2(92, 58)))
		var ico := TextureRect.new(); ico.position = Vector2(17, 6); ico.size = Vector2(68, 54)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_plant_portrait(pid); slot.add_child(ico)
		var nl := Pvz1UiStyle.make_ink_label(str(pd.get("plant_name")) if pd else pid, 15, 18, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		nl.position = Vector2(4, 64); nl.size = Vector2(94, 24); nl.clip_text = true; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; slot.add_child(nl)
		var tl := Pvz1UiStyle.make_ink_label("★" + StatPipeline.get_star_text(tier), 14, 17, tc.darkened(0.45) if tier >= 2 else Color(0.46, 0.24, 0.02), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		tl.position = Vector2(4, 90); tl.size = Vector2(94, 22); slot.add_child(tl)
		deck_row.add_child(slot)
	return anim_items


static func _build_right_column(summary: Panel, victory: bool, run_data: Node) -> void:
	var buff_h := 178.0 if victory else 132.0
	var buff_box := _make_section(summary, Vector2(550, 144), Vector2(520, buff_h), "圣物 / 饰品 / 属性加成总览", Color(0.46, 0.88, 1.0))
	buff_box.name = "BuffSummarySection"
	var totals := StatPipeline.get_total_stats()
	var agg := BattleMetricsService.get_run_aggregate()
	var dps_suffix := (" · 均时%.0fs/DPS %.0f" % [float(agg["avg_duration_sec"]), float(agg["avg_dps"])]) if int(agg.get("battles", 0)) > 0 else ""
	var stat_txt := "伤 %s · 速 %s · 暴 %s · 血 %s · 阳 %s%s" % [
		StatPipeline.format_stat_value("damage_pct", float(totals["damage_pct"])),
		StatPipeline.format_stat_value("attack_speed_pct", float(totals["attack_speed_pct"])),
		StatPipeline.format_stat_value("crit_chance", float(totals["crit_chance"])),
		StatPipeline.format_stat_value("plant_hp_pct", float(totals["plant_hp_pct"])),
		StatPipeline.format_stat_value("sun_efficiency", float(totals["sun_efficiency"])),
		dps_suffix,
	]
	var sl := _make_lbl(stat_txt, 15, Color(1.0, 0.98, 0.90))
	sl.add_theme_font_size_override("font_size", FontStyles.sz(15, 17, 18))
	FontStyles.reading_scroll(buff_box, sl, Vector2(12, 32), Vector2(496, 30))

	var strip := HBoxContainer.new(); strip.position = Vector2(12, 64); strip.size = Vector2(496, 66)
	strip.add_theme_constant_override("separation", 6); buff_box.add_child(strip)
	var strip_cnt := TowerProgressBar.build_relic_and_buff_strip(strip, run_data, 4)
	if strip_cnt == 0:
		strip.add_child(_make_lbl("本局尚未收集首领圣物或饰品", 13, Color(0.75, 0.72, 0.65)))

	if not victory:
		var rev_box := Panel.new(); rev_box.name = "DefeatReviewSection"
		rev_box.position = Vector2(550, 284); rev_box.size = Vector2(520, 208)
		var p_sb := PvzSeedPacketHelper.make_parchment_style()
		p_sb.border_color = Color(0.56, 0.36, 0.16, 1.0)
		p_sb.set_border_width_all(3); p_sb.border_width_bottom = 5
		rev_box.add_theme_stylebox_override("panel", p_sb)
		summary.add_child(rev_box)
		var rh := PvzSeedPacketHelper.make_ink_lbl("战败复盘与构筑建议", FontStyles.sz(16, 18), Color(0.56, 0.16, 0.08), HORIZONTAL_ALIGNMENT_LEFT, false, true)
		rh.position = Vector2(14, 8); rh.size = Vector2(492, 26); rev_box.add_child(rh)
		var tips := TowerActConfig.build_defeat_tips(run_data)
		var ctx: Dictionary = run_data.get("last_defeat_context") as Dictionary if run_data.get("last_defeat_context") is Dictionary else {}
		var head := "失守节点：%s · 词条【%s】· 气候【%s】" % [str(ctx.get("node_name", "战斗防线")), str(ctx.get("mod_name", "常规")), str(ctx.get("hazard_name", "晴朗"))]
		var txt := head + "\n\n"
		for tp in tips:
			txt += "• %s\n" % tp
		var rl := PvzSeedPacketHelper.make_ink_lbl(txt.strip_edges(), FontStyles.sz(16, 18, 20), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true, false)
		FontStyles.reading_scroll(rev_box, rl, Vector2(14, 38), Vector2(492, 160))
	else:
		var log_box := _make_section(summary, Vector2(550, 330), Vector2(520, 162), "远征重要增益轨迹", Color(1.0, 0.88, 0.38))
		var logs: Array = run_data.get("acquired_buff_log") as Array if run_data.get("acquired_buff_log") is Array else []
		var lines: Array[String] = []
		var start_i := maxi(0, logs.size() - 5)
		for i in range(start_i, logs.size()):
			var entry: Dictionary = logs[i]
			lines.append("• [第%d层] %s：%s" % [int(entry.get("floor", 1)), str(entry.get("title", "")), str(entry.get("detail", ""))])
		var epilogue := str(EndingRouteService.resolve_victory_ending(run_data).get("epilogue", ""))
		var log_txt := "\n".join(lines) if not lines.is_empty() else "• 稳健发育通过防线，荣获家园守护奖杯！"
		if epilogue != "":
			log_txt = "「%s」\n%s" % [epilogue, log_txt]
		var ll := _make_lbl(log_txt, 16, Color(0.99, 0.97, 0.90), HORIZONTAL_ALIGNMENT_LEFT, true)
		FontStyles.reading_scroll(log_box, ll, Vector2(14, 34), Vector2(492, 120))


static func _animate_entry(summary: Panel, kpis: Array[Dictionary], run_data: Node) -> void:
	summary.modulate.a = 0.0
	var tw := summary.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS); tw.set_ignore_time_scale(true)
	tw.tween_property(summary, "modulate:a", 1.0, 0.24)
	for item in kpis:
		var lbl: Label = item["lbl"]; var tgt: int = int(item["target"]); var fmt: String = str(item["fmt"])
		tw.parallel().tween_method(func(v: float) -> void: lbl.text = fmt % int(round(v)), 0.0, float(tgt), 0.45)
	var badge := summary.get_node_or_null("RatingBadge") as Control
	if badge:
		badge.scale = Vector2(1.5, 1.5)
		tw.parallel().tween_property(badge, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var _unused := run_data


static func _make_section(parent: Control, pos: Vector2, sz: Vector2, heading: String, ac: Color) -> Panel:
	var p := Panel.new(); p.position = pos; p.size = sz
	p.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	var h := _make_lbl(heading, 17, ac); FontStyles.apply_title(h); h.position = Vector2(12, 5); h.size = Vector2(sz.x - 24, 26); p.add_child(h)
	parent.add_child(p); return p


static func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 2), maxi(24, sz + 6))); l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)
	l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
