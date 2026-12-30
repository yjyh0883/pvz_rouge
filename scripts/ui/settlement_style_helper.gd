extends RefCounted
class_name SettlementStyleHelper

## 波次胜利结算弹窗的高反差羊皮纸样式、状态胶囊、进化条与主次按钮助手（1080x620 基准）


static func format_gold_breakdown(gs: Dictionary, cor: Dictionary, tax_g: int, gold_balance: int) -> String:
	var parts: Array[String] = []
	var defs := [
		["基础", int(gs.get("base_gold", 0))],
		["评级", int(gs.get("perf_gold", 0))],
		["气候", int(gs.get("hazard_gold", 0))],
		["利息", int(gs.get("interest_gold", 0))],
		["守财息", int(gs.get("miser_interest_gold", 0))],
		["余阳", int(gs.get("sun_gold", 0))],
		["雪人", int(gs.get("yeti_gold", 0))],
	]
	for d in defs:
		var v := int(d[1])
		if v > 0:
			parts.append("%s+%dG" % [str(d[0]), v])
	if bool(cor.get("active", false)) and int(cor.get("gold", 0)) > 0:
		parts.append("加冕+%dG" % int(cor.get("gold", 0)))
	if tax_g > 0:
		parts.append("扣税-%dG" % tax_g)
	var lines: Array[String] = []
	var i := 0
	while i < parts.size():
		var chunk: Array[String] = []
		for j in range(4):
			if i + j < parts.size():
				chunk.append(parts[i + j])
		lines.append(" · ".join(chunk))
		i += 4
	if lines.is_empty():
		lines.append("基础+%dG" % int(gs.get("total_gold", 0)))
	var bal_txt := "余额 %dG" % gold_balance
	if lines.size() == 1 and parts.size() <= 2:
		lines[0] += " · " + bal_txt
	else:
		lines.append(bal_txt)
	return "\n".join(lines)


static func format_exp_breakdown(st: Dictionary, _lv_up_txt: String = "") -> String:
	var parts: Array[String] = []
	var defs := [
		["基础", int(st.get("base_exp", 0))],
		["气候", int(st.get("env_bonus", 0))],
		["无伤", int(st.get("perfect_bonus", 0))],
		["收获", int(st.get("harvest_bonus", 0))],
	]
	for d in defs:
		var v := int(d[1])
		if v > 0:
			parts.append("%s+%d" % [str(d[0]), v])
	if parts.is_empty():
		var total_exp := int(st.get("total_exp", 0))
		return "战斗结算+%d" % total_exp if total_exp > 0 else "暂无经验加成"
	return " · ".join(parts)


static func refresh_status_pills(row: HBoxContainer, lives: int, max_lives: int, carry_sun: int, gold: int) -> void:
	if row == null:
		return
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	var specs: Array = [
		["res://assets/ui/icon_heart.png", "%d/%d" % [lives, max_lives], Color(1.0, 0.72, 0.72)],
		["res://assets/effects/sun/frame_00.png", "+%d" % carry_sun, Color(1.0, 0.92, 0.42)],
		["res://assets/ui/coin_gold.png", "%dG" % gold, Color(1.0, 0.88, 0.34)],
	]
	for sp in specs:
		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(0, 32)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.22, 0.14, 0.06, 0.96), Color(0.68, 0.48, 0.22, 0.92), 8, 10, 2))
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 5)
		pill.add_child(hb)
		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(20, 20)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = VisualAssets.get_texture(str(sp[0]))
		hb.add_child(ico)
		var lbl := Pvz1UiStyle.make_wood_label(str(sp[1]), 16, 18, sp[2] as Color, true, false, HORIZONTAL_ALIGNMENT_CENTER)
		hb.add_child(lbl)
		row.add_child(pill)


static func style_summary_box(box: Panel, heading_lbl: Label, total_lbl: Label, detail_lbl: Label, accent: Color, icon_path: String = "") -> void:
	var sb := PvzSeedPacketHelper.make_parchment_style()
	sb.bg_color = Color(0.98, 0.95, 0.86, 0.99)
	sb.border_color = Color(0.54, 0.34, 0.14, 1.0)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	box.add_theme_stylebox_override("panel", sb)

	if icon_path != "" and box.get_node_or_null("HeadingIcon") == null:
		var ico := TextureRect.new()
		ico.name = "HeadingIcon"
		ico.position = Vector2(14, 14)
		ico.size = Vector2(26, 26)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = VisualAssets.get_texture(icon_path)
		box.add_child(ico)

	if heading_lbl != null:
		heading_lbl.visible = heading_lbl.text != ""
		heading_lbl.position = Vector2(46 if icon_path != "" else 14, 11)
		heading_lbl.size = Vector2(150, 32)
		heading_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading_lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22))
		FontStyles.apply_clean_ink(heading_lbl, accent.darkened(0.54), -1, true)
	if total_lbl != null:
		var left_x := 52.0 if (heading_lbl == null or not heading_lbl.visible) else 196.0
		total_lbl.position = Vector2(left_x, 8)
		total_lbl.size = Vector2(box.size.x - left_x - 14.0, 38)
		total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		total_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		total_lbl.add_theme_font_size_override("font_size", FontStyles.sz(30, 32, 34))
		FontStyles.apply_clean_ink(total_lbl, accent.darkened(0.48), -1, true)
	if detail_lbl != null:
		detail_lbl.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 19))
		FontStyles.apply_clean_ink(detail_lbl, Pvz1UiStyle.INK_DARK, -1, false)


static func refresh_exp_status_strip(exp_card: Panel, lv: int, pending_ups: int, cur_cells: int, next_need: int) -> void:
	if exp_card == null:
		return
	var strip := exp_card.get_node_or_null("ExpStatusStrip") as Panel
	if strip == null:
		strip = Panel.new()
		strip.name = "ExpStatusStrip"
		strip.position = Vector2(14, 92)
		strip.size = Vector2(exp_card.size.x - 28.0, 30)
		strip.clip_contents = true
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		exp_card.add_child(strip)
		var fill := ColorRect.new()
		fill.name = "FillBar"
		fill.position = Vector2(2, 2)
		fill.size = Vector2(0, 26)
		fill.color = Color(0.84, 0.56, 0.72, 0.42)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(fill)
		var lbl := Label.new()
		lbl.name = "StatusLbl"
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(lbl)

	var fill_bar := strip.get_node_or_null("FillBar") as ColorRect
	var lbl_n := strip.get_node_or_null("StatusLbl") as Label
	if pending_ups > 0:
		strip.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.96, 0.86, 0.56, 0.98), Color(0.76, 0.48, 0.08, 1.0), 2, 7))
		if fill_bar != null:
			fill_bar.visible = false
		if lbl_n != null:
			lbl_n.text = "↑ 进化至 Lv.%d · 待选大脑芯片 ×%d" % [lv, pending_ups]
			lbl_n.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 19))
			FontStyles.apply_clean_ink(lbl_n, Color(0.36, 0.14, 0.02), -1, true)
	else:
		strip.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.91, 0.86, 0.74, 0.98), Color(0.68, 0.56, 0.38, 0.92), 1, 7))
		var safe_need := maxi(1, next_need)
		var ratio := clampf(float(cur_cells) / float(safe_need), 0.0, 1.0)
		if fill_bar != null:
			fill_bar.visible = ratio > 0.01
			fill_bar.size = Vector2((strip.size.x - 4.0) * ratio, 26.0)
		if lbl_n != null:
			lbl_n.text = "Lv.%d · 距 Lv.%d 还差 %d 脑细胞" % [lv, lv + 1, maxi(0, next_need - cur_cells)]
			lbl_n.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
			FontStyles.apply_clean_ink(lbl_n, Pvz1UiStyle.INK_MUTED, -1, false)


static func sync_bottom_action_layout(panel: Panel, cont_btn: Button, picked: bool, is_loot_phase: bool, continue_text: String) -> void:
	if panel == null or cont_btn == null:
		return
	var old_hint := panel.get_node_or_null("LootPickHintLabel") as Control
	if old_hint != null:
		old_hint.visible = false
	cont_btn.size = Vector2(380, 52)
	cont_btn.position = Vector2((panel.size.x - 380.0) * 0.5, panel.size.y - 64.0)
	cont_btn.text = continue_text
	if is_loot_phase and not picked:
		cont_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 21))
		VisualAssets.apply_stone_button_style(cont_btn)
	else:
		cont_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
		VisualAssets.apply_cta_button_style(cont_btn)
