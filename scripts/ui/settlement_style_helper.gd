extends RefCounted
class_name SettlementStyleHelper

## 波次胜利结算弹窗的高反差羊皮纸样式、非零明细排版与主次按钮反转助手（1280x720 基准）


static func format_gold_breakdown(gs: Dictionary, cor: Dictionary, tax_g: int, gold_balance: int) -> String:
	var parts: Array[String] = []
	var defs := [
		["基础", int(gs.get("base_gold", 0))],
		["评级", int(gs.get("perf_gold", 0))],
		["气候", int(gs.get("hazard_gold", 0))],
		["利息", int(gs.get("interest_gold", 0))],
		["余阳", int(gs.get("sun_gold", 0))],
		["雪人", int(gs.get("yeti_gold", 0))],
	]
	for d in defs:
		var v := int(d[1])
		if v > 0:
			parts.append("%s +%dG" % [str(d[0]), v])
	if bool(cor.get("active", false)) and int(cor.get("gold", 0)) > 0:
		parts.append("加冕 +%dG" % int(cor.get("gold", 0)))
	if tax_g > 0:
		parts.append("扣税 -%dG" % tax_g)
	var lines: Array[String] = []
	var i := 0
	while i < parts.size():
		var chunk: Array[String] = []
		for j in range(3):
			if i + j < parts.size():
				chunk.append(parts[i + j])
		lines.append("  |  ".join(chunk))
		i += 3
	if lines.is_empty():
		lines.append("基础 +%dG" % int(gs.get("total_gold", 0)))
	lines.append("当前余额 %dG" % gold_balance)
	return "\n".join(lines)


static func format_exp_breakdown(st: Dictionary, lv_up_txt: String) -> String:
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
			parts.append("%s +%d" % [str(d[0]), v])
	var total_exp := int(st.get("total_exp", 0))
	var lines: Array[String] = []
	if parts.is_empty():
		if total_exp > 0:
			lines.append("战斗结算 +%d 脑细胞" % total_exp)
	else:
		var i := 0
		while i < parts.size():
			var chunk: Array[String] = []
			for j in range(2):
				if i + j < parts.size():
					chunk.append(parts[i + j])
			lines.append("  |  ".join(chunk))
			i += 2
	if lv_up_txt != "":
		lines.append(lv_up_txt)
	return "\n".join(lines)


static func style_summary_box(box: Panel, heading_lbl: Label, total_lbl: Label, detail_lbl: Label, accent: Color) -> void:
	var sb := PvzSeedPacketHelper.make_parchment_style()
	sb.border_color = Color(0.56, 0.36, 0.16, 1.0)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	box.add_theme_stylebox_override("panel", sb)
	if heading_lbl != null:
		heading_lbl.add_theme_color_override("font_color", accent.darkened(0.32))
		heading_lbl.add_theme_constant_override("outline_size", 0)
		FontStyles.apply_title(heading_lbl)
	if total_lbl != null:
		total_lbl.add_theme_color_override("font_color", accent.darkened(0.38))
		total_lbl.add_theme_constant_override("outline_size", 0)
		FontStyles.apply_title(total_lbl)
	if detail_lbl != null:
		detail_lbl.add_theme_color_override("font_color", FontStyles.INK_PARCHMENT_PRIMARY)
		detail_lbl.add_theme_constant_override("outline_size", 0)
		detail_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 18))


static func sync_bottom_action_layout(panel: Panel, cont_btn: Button, picked: bool, is_loot_phase: bool, continue_text: String) -> void:
	if panel == null or cont_btn == null:
		return
	var hint := panel.get_node_or_null("LootPickHintLabel") as Label
	if is_loot_phase and not picked:
		if hint == null:
			hint = PvzSeedPacketHelper.make_dark_lbl("", FontStyles.sz(16, 18), Color(1.0, 0.94, 0.72), HORIZONTAL_ALIGNMENT_LEFT, true)
			hint.name = "LootPickHintLabel"
			panel.add_child(hint)
		hint.visible = true
		hint.text = "👆 请点选上方 1 张战利品，或点右侧跳过"
		hint.position = Vector2(30, 592)
		hint.size = Vector2(680, 42)
		cont_btn.position = Vector2(730, 588)
		cont_btn.size = Vector2(284, 46)
		cont_btn.text = continue_text
		cont_btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 17, 19))
		VisualAssets.apply_stone_button_style(cont_btn)
	else:
		if hint != null:
			hint.visible = false
		cont_btn.position = Vector2(340, 584)
		cont_btn.size = Vector2(360, 52)
		cont_btn.text = continue_text
		cont_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
		VisualAssets.apply_cta_button_style(cont_btn)
