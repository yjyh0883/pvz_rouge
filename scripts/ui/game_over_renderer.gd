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
	var accent := Color(1.0, 0.84, 0.24, 1.0) if victory else Color(0.92, 0.42, 0.34, 1.0)
	summary.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.10, 0.06, 0.96), accent))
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
	var end_info := EndingRouteService.resolve_victory_ending(run_data) if victory else {}
	var win_line := ("%s！已征服 %d 个终局印记" % [str(end_info.get("title", "异界远征全破")), (end_info.get("owned_routes", []) as Array).size()]) if bool(end_info.get("is_special", false)) else "三幕远征全破！完美守护家园防线"
	var status_line := win_line if victory else ("止步于【%s】· 第 %d/%d 层（%s · %s）" % [
		str(defeat.get("act_name", TowerActConfig.get_act(int(run_data.get("current_act")))["name"])),
		int(defeat.get("global_floor", run_data.call("get_global_floor"))),
		int(defeat.get("total_floors", run_data.call("get_total_floors"))),
		str(defeat.get("node_name", "防线失守")), str(defeat.get("hazard_name", "晴朗草坪"))
	])

	var seed_val := int(run_data.get("run_seed"))
	var seed_str := RunRngService.format_seed(seed_val)
	var seed_suffix := (" · 种子 %s" % seed_str) if seed_str != "" else ""
	var sub_l := _make_lbl("【%s · %s难度】 · %s%s" % [h_name, d_name, status_line, seed_suffix], 14, Color(0.95, 0.94, 0.84))
	sub_l.position = Vector2(22, 16); sub_l.size = Vector2(708, 38); sub_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_l.clip_text = true; sub_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	summary.add_child(sub_l)

	if seed_str != "":
		var cbtn := Button.new()
		cbtn.name = "CopySeedButton"
		cbtn.position = Vector2(736, 18); cbtn.size = Vector2(110, 34)
		cbtn.text = "复制种子"; cbtn.process_mode = Node.PROCESS_MODE_ALWAYS
		cbtn.add_theme_font_size_override("font_size", 13)
		VisualAssets.apply_stone_button_style(cbtn); VisualAssets.add_hover_pop(cbtn, 1.04)
		cbtn.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(seed_str)
			cbtn.text = "已复制!"
		)
		summary.add_child(cbtn)

	var r_col: Color = rating["color"] as Color
	var badge := Panel.new(); badge.name = "RatingBadge"
	badge.position = Vector2(856, 10); badge.size = Vector2(214, 48); badge.pivot_offset = Vector2(107, 24)
	badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.15, 0.06, 0.98), r_col))
	summary.add_child(badge)
	var bl := _make_lbl("评级 %s · %s" % [str(rating["grade"]), str(rating["label"])], 18, r_col, HORIZONTAL_ALIGNMENT_CENTER)
	bl.set_anchors_preset(Control.PRESET_FULL_RECT); bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(bl)


static func _build_left_column(summary: Panel, run_data: Node) -> Array[Dictionary]:
	var kpi_box := _make_section(summary, Vector2(18, 144), Vector2(520, 178), "战局关键数据", Color(1.0, 0.88, 0.34))
	var grid := GridContainer.new(); grid.columns = 3
	grid.position = Vector2(12, 32); grid.size = Vector2(496, 136)
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8)
	kpi_box.add_child(grid)

	var g_floor := int(run_data.call("get_global_floor")) if run_data.has_method("get_global_floor") else int(run_data.get("current_wave"))
	var t_floor := int(run_data.call("get_total_floors")) if run_data.has_method("get_total_floors") else int(run_data.get("max_waves"))
	var kpi_defs := [
		{"title": "击杀僵尸", "val": int(run_data.get("total_zombies_killed")), "fmt": "%d 只", "col": Color(1.0, 0.54, 0.45)},
		{"title": "推进层数", "val": g_floor, "fmt": "%%d / %d 层" % t_floor, "col": Color(0.55, 0.95, 0.65)},
		{"title": "累计金币", "val": int(run_data.get("total_gold_earned")), "fmt": "%dG", "col": Color(1.0, 0.88, 0.30)},
		{"title": "大脑进化", "val": int(run_data.get("player_level")), "fmt": "Lv.%%d (%d脑)" % int(run_data.get("total_brain_cells")), "col": Color(0.96, 0.62, 0.86)},
		{"title": "种植次数", "val": int(run_data.get("total_plants_placed")), "fmt": "%d 株", "col": Color(0.58, 0.94, 0.54)},
		{"title": "收集阳光", "val": int(run_data.get("total_sun_collected")), "fmt": "%d ☀", "col": Color(1.0, 0.94, 0.42)},
	]
	var anim_items: Array[Dictionary] = []
	for kd in kpi_defs:
		var card := Panel.new(); card.custom_minimum_size = Vector2(158, 62)
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.09, 0.07, 0.04, 0.94), Color(0.42, 0.32, 0.16, 0.90)))
		var t := _make_lbl(str(kd["title"]), 11, Color(0.78, 0.78, 0.72)); t.position = Vector2(10, 6); t.size = Vector2(138, 18); card.add_child(t)
		var v := _make_lbl("0", 17, kd["col"] as Color); v.position = Vector2(10, 26); v.size = Vector2(138, 28); card.add_child(v)
		grid.add_child(card)
		anim_items.append({"lbl": v, "target": int(kd["val"]), "fmt": str(kd["fmt"])})

	var deck_box := _make_section(summary, Vector2(18, 330), Vector2(520, 162), "终局植物阵容", Color(0.58, 0.96, 0.54))
	deck_box.name = "DeckSummarySection"
	var deck_row := HBoxContainer.new(); deck_row.position = Vector2(12, 34); deck_row.size = Vector2(496, 118)
	deck_row.add_theme_constant_override("separation", 8)
	deck_box.add_child(deck_row)
	var loop := Engine.get_main_loop() as SceneTree
	var dr := loop.root.get_node_or_null("DataRegistry") if loop else null
	var deck: Array = run_data.get("deck") as Array if run_data.get("deck") is Array else []
	for i in range(deck.size()):
		var eff: Dictionary = run_data.call("resolve_deck_slot", i) if run_data.has_method("resolve_deck_slot") else (deck[i] as Dictionary)
		var pid := str(eff.get("plant_id", "peashooter")); var tier := int(eff.get("star", 1))
		var pd: Resource = dr.call("get_plant", pid) as Resource if dr else null
		var tc := StatPipeline.get_star_color(tier)
		var slot := Panel.new(); slot.custom_minimum_size = Vector2(76, 112)
		slot.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.16, 0.10, 0.95), tc))
		var ico := TextureRect.new(); ico.position = Vector2(12, 8); ico.size = Vector2(52, 54)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_plant_portrait(pid); slot.add_child(ico)
		var nl := _make_lbl(str(pd.get("plant_name")) if pd else pid, 11, Color(0.96, 0.96, 0.88), HORIZONTAL_ALIGNMENT_CENTER)
		nl.position = Vector2(4, 66); nl.size = Vector2(68, 20); slot.add_child(nl)
		var tl := _make_lbl(StatPipeline.get_star_text(tier), 11, tc, HORIZONTAL_ALIGNMENT_CENTER)
		tl.position = Vector2(4, 86); tl.size = Vector2(68, 20); slot.add_child(tl)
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
	var sl := _make_lbl(stat_txt, 12, Color(0.92, 0.96, 0.82))
	sl.position = Vector2(12, 30); sl.size = Vector2(496, 22); buff_box.add_child(sl)

	var strip := HBoxContainer.new(); strip.position = Vector2(12, 58); strip.size = Vector2(496, 62)
	strip.add_theme_constant_override("separation", 6); buff_box.add_child(strip)
	var strip_cnt := TowerProgressBar.build_relic_and_buff_strip(strip, run_data, 4)
	if strip_cnt == 0:
		strip.add_child(_make_lbl("本局尚未收集首领圣物或饰品", 13, Color(0.75, 0.72, 0.65)))

	if not victory:
		var rev_box := _make_section(summary, Vector2(550, 284), Vector2(520, 208), "战败复盘与构筑建议", Color(1.0, 0.54, 0.36))
		rev_box.name = "DefeatReviewSection"
		var tips := TowerActConfig.build_defeat_tips(run_data)
		var ctx: Dictionary = run_data.get("last_defeat_context") as Dictionary if run_data.get("last_defeat_context") is Dictionary else {}
		var head := "失守节点：%s · 词条【%s】· 气候【%s】" % [str(ctx.get("node_name", "战斗防线")), str(ctx.get("mod_name", "常规")), str(ctx.get("hazard_name", "晴朗"))]
		var txt := head + "\n\n"
		for tp in tips:
			txt += "• %s\n" % tp
		var rl := _make_lbl(txt.strip_edges(), 13, Color(0.98, 0.92, 0.84), HORIZONTAL_ALIGNMENT_LEFT, true)
		rl.position = Vector2(14, 34); rl.size = Vector2(492, 164); rev_box.add_child(rl)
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
		var ll := _make_lbl(log_txt, 12, Color(0.95, 0.94, 0.86), HORIZONTAL_ALIGNMENT_LEFT, true)
		ll.position = Vector2(14, 34); ll.size = Vector2(492, 120); log_box.add_child(ll)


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
	p.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.08, 0.05, 0.93), ac.darkened(0.22)))
	var h := _make_lbl(heading, 14, ac); h.position = Vector2(12, 6); h.size = Vector2(sz.x - 24, 24); p.add_child(h)
	parent.add_child(p); return p


static func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
