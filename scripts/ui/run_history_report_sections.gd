extends RefCounted
class_name RunHistoryReportSections

## 战报详情扩展区块：各幕首领结果、出战/收集分层阵容、羁绊与属性、复盘建议与折叠区（零 Autoload 静态引用）


static func build_act_boss_section(rec: Dictionary) -> Control:
	var outcomes_v: Variant = rec.get("act_boss_outcomes", [])
	if not (outcomes_v is Array) or (outcomes_v as Array).is_empty():
		return null
	var sec: VBoxContainer = _make_section("各幕首领经历", Pvz1UiStyle.INK_DARK)
	sec.name = "SpireProgressHost"
	var row: HFlowContainer = HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	sec.add_child(row)
	for entry_v: Variant in (outcomes_v as Array):
		if not (entry_v is Dictionary): continue
		var e: Dictionary = entry_v as Dictionary
		var st: String = str(e.get("status", "unreached"))
		var pen: int = int(e.get("escape_penalty", 0))
		var badge_txt: String = "— 未抵达"
		var col: Color = Pvz1UiStyle.INK_MUTED
		var bg: Color = Color(0.92, 0.89, 0.80, 0.90)
		match st:
			"killed":
				badge_txt = "✓ 击杀"; col = Pvz1UiStyle.INK_GREEN; bg = Color(0.84, 0.94, 0.82, 0.96)
			"escaped":
				badge_txt = ("↷ 逃离(-%d♥)" % pen) if pen > 0 else "↷ 逃离"
				col = Color(0.68, 0.34, 0.04); bg = Color(0.98, 0.91, 0.78, 0.96)
			"failed":
				badge_txt = "✕ 失守"; col = Pvz1UiStyle.INK_RED; bg = Color(0.97, 0.84, 0.82, 0.96)
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(240.0 if PlatformProfile.is_mobile() else 210.0, 0.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(col.darkened(0.05), 10, 6, bg))
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.add_child(_lbl("%s · %s" % [str(e.get("act_name", "")), str(e.get("boss_name", "首领"))], 13, Pvz1UiStyle.INK_DARK, false, false))
		vb.add_child(_lbl(badge_txt, 13, col, false, false))
		card.add_child(vb)
		row.add_child(card)
	return sec


static func build_split_deck_section(rec: Dictionary, dr: Node, unit_card_fn: Callable) -> Control:
	var has_split: bool = rec.has("battle_deck") and (rec["battle_deck"] is Array)
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 10)
	if not has_split:
		var legacy_sec: VBoxContainer = _make_section("终局植物阵容", Pvz1UiStyle.INK_GREEN)
		_fill_plant_flow(legacy_sec, rec.get("deck", []) as Array, dr, unit_card_fn)
		wrap.add_child(legacy_sec)
		return wrap

	var b_deck: Array = rec["battle_deck"] as Array
	var sec_b: VBoxContainer = _make_section("出战植物 (%d)" % b_deck.size(), Pvz1UiStyle.INK_GREEN)
	_fill_plant_flow(sec_b, b_deck, dr, unit_card_fn)
	wrap.add_child(sec_b)

	var bench_v: Variant = rec.get("bench_deck", [])
	if bench_v is Array and not (bench_v as Array).is_empty():
		var bench: Array = bench_v as Array
		var sec_o: VBoxContainer = _make_section("其他已收集植物 (%d)" % bench.size(), Pvz1UiStyle.INK_MUTED)
		_fill_plant_flow(sec_o, bench, dr, unit_card_fn)
		wrap.add_child(sec_o)
	return wrap


static func _fill_plant_flow(sec: VBoxContainer, list: Array, dr: Node, unit_card_fn: Callable) -> void:
	if list.is_empty():
		sec.add_child(_lbl("暂无植物记录", 14, Pvz1UiStyle.INK_MUTED)); return
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	sec.add_child(flow)
	for s_v: Variant in list:
		if not (s_v is Dictionary): continue
		var s: Dictionary = s_v as Dictionary
		var pid: String = str(s.get("plant_id", "peashooter"))
		var tier: int = int(s.get("star", 1))
		var pd: Resource = dr.call("get_plant", pid) as Resource if dr != null else null
		var pname: String = ("仿·" if bool(s.get("is_imitater", false)) else "") + (str(pd.get("plant_name")) if pd != null else pid)
		var ins_id: String = str(s.get("inscription", ""))
		var sub: String = "★" + str(tier)
		if ins_id != "" and CardInscriptionService.is_valid(ins_id):
			sub += " · " + str(CardInscriptionService.get_def(ins_id).get("short", ""))
		var card: Panel = unit_card_fn.call(VisualAssets.get_plant_portrait(pid), pname, sub, StatPipeline.get_star_color(tier)) as Panel
		if card != null:
			flow.add_child(card)


static func build_synergy_and_stats_section(rec: Dictionary) -> Control:
	var syns_v: Variant = rec.get("active_synergies", [])
	var stats_v: Variant = rec.get("total_stats", {})
	var has_syn: bool = syns_v is Array and not (syns_v as Array).is_empty()
	var has_st: bool = stats_v is Dictionary and not (stats_v as Dictionary).is_empty()
	if not has_syn and not has_st:
		return null
	var sec: VBoxContainer = _make_section("激活羁绊与最终属性", Pvz1UiStyle.INK_BLUE)
	var box: PanelContainer = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Pvz1UiStyle.CARD_RIM, 10, 8, Pvz1UiStyle.CARD_BG))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	if has_syn:
		var s_lines: Array[String] = []
		for sv: Variant in (syns_v as Array):
			s_lines.append("• " + str(sv))
		vb.add_child(_lbl("出战羁绊：\n" + "\n".join(s_lines), 13, Pvz1UiStyle.INK_GREEN, true))
	if has_st:
		var st: Dictionary = stats_v as Dictionary
		var line: String = "最终面板：伤 %s · 速 %s · 暴 %s · 血 %s · 阳 %s · 收获 +%d" % [
			StatPipeline.format_stat_value("damage_pct", float(st.get("damage_pct", 0.0))),
			StatPipeline.format_stat_value("attack_speed_pct", float(st.get("attack_speed_pct", 0.0))),
			StatPipeline.format_stat_value("crit_chance", float(st.get("crit_chance", 0.0))),
			StatPipeline.format_stat_value("plant_hp_pct", float(st.get("plant_hp_pct", 0.0))),
			StatPipeline.format_stat_value("sun_efficiency", float(st.get("sun_efficiency", 0.0))),
			int(round(float(st.get("harvesting", 0.0)))),
		]
		vb.add_child(_lbl(line, 13, Pvz1UiStyle.INK_DARK, true))
	box.add_child(vb)
	sec.add_child(box)
	return sec


static func build_defeat_review_section(rec: Dictionary) -> Control:
	var outcome: String = str(rec.get("outcome", "victory" if bool(rec.get("victory", false)) else "defeat"))
	if outcome == "victory":
		return null
	var tips_v: Variant = rec.get("defeat_tips", [])
	var tips: Array = tips_v as Array if tips_v is Array else []
	var def_node: String = str(rec.get("defeat_node", ""))
	if tips.is_empty() and def_node == "":
		return null
	var heading: String = "脱身复盘与构筑建议" if outcome == "survival" else "战败复盘与构筑建议"
	var sec: VBoxContainer = _make_section(heading, Pvz1UiStyle.INK_RED if outcome != "survival" else Color(0.66, 0.34, 0.04))
	sec.name = "DefeatReviewSection"
	var box: PanelContainer = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rim: Color = Color(0.62, 0.38, 0.16) if outcome == "survival" else Pvz1UiStyle.INK_RED
	box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(rim, 10, 8, Color(0.98, 0.92, 0.84, 0.96)))
	var lines: Array[String] = []
	if def_node != "":
		lines.append(def_node)
	for tp_v: Variant in tips:
		lines.append("• " + str(tp_v))
	box.add_child(_lbl("\n".join(lines), 13, Pvz1UiStyle.INK_DARK, true))
	sec.add_child(box)
	return sec


static func build_collapsible_section(heading: String, col: Color, content_node: Control, initially_open: bool = false) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0, 44 if PlatformProfile.is_mobile() else 36)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = "%s  %s" % [heading, "▴ 收起" if initially_open else "▾ 展开"]
	btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	var sb: StyleBoxFlat = Pvz1UiStyle.make_paper_card(Pvz1UiStyle.CARD_RIM, 10, 4, Color(0.92, 0.86, 0.72, 0.96))
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(col, 10, 4, Color(0.96, 0.91, 0.79, 1.0)))
	btn.add_theme_stylebox_override("pressed", Pvz1UiStyle.make_paper_card(col, 10, 4, Color(0.88, 0.81, 0.66, 1.0)))
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_color_override("font_hover_color", col.darkened(0.1))
	btn.add_theme_color_override("font_pressed_color", col.darkened(0.15))
	btn.add_theme_constant_override("outline_size", 0)
	wrap.add_child(btn)
	content_node.visible = initially_open
	wrap.add_child(content_node)
	btn.pressed.connect(func() -> void:
		content_node.visible = not content_node.visible
		btn.text = "%s  %s" % [heading, "▴ 收起" if content_node.visible else "▾ 展开"]
	)
	return wrap


static func _make_section(heading: String, col: Color) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	var h: Label = _lbl(heading, 15, col)
	FontStyles.apply_title(h)
	vb.add_child(h)
	return vb


static func _lbl(txt: String, sz: int, col: Color, wrap: bool = false, allow_mobile_wrap: bool = true) -> Label:
	var l: Label = Label.new()
	l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	if PlatformProfile.is_mobile():
		sz = FontStyles.sz(sz, 18, 22)
		if allow_mobile_wrap: wrap = true
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
