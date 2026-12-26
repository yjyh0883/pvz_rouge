extends RefCounted
class_name DifficultySelectHelper

## 难度选择独立页的数据汇总、PvZ 羊皮纸战前入口条与左栏图鉴书页渲染器

const ROMANS: Dictionary = {"casual": "Ⅰ", "normal": "Ⅱ", "hard": "Ⅲ", "nightmare": "Ⅳ"}
const TIER_STYLE: Dictionary = {
	"casual": {"badge_bg": Color(0.16, 0.56, 0.22), "parchment_ink": Color(0.09, 0.38, 0.12), "rim": Color(0.28, 0.68, 0.30)},
	"normal": {"badge_bg": Color(0.24, 0.60, 0.16), "parchment_ink": Color(0.14, 0.42, 0.10), "rim": Color(0.42, 0.78, 0.24)},
	"hard": {"badge_bg": Color(0.78, 0.40, 0.06), "parchment_ink": Color(0.60, 0.28, 0.02), "rim": Color(0.88, 0.54, 0.14)},
	"nightmare": {"badge_bg": Color(0.74, 0.14, 0.16), "parchment_ink": Color(0.62, 0.09, 0.10), "rim": Color(0.84, 0.22, 0.24)},
}


static func _pct_delta(mult: float) -> String:
	var d: int = int(round((mult - 1.0) * 100.0))
	return "+%d%%" % d if d > 0 else ("%d%%" % d)


static func get_tier_style(diff_id: String) -> Dictionary:
	return (TIER_STYLE.get(diff_id, TIER_STYLE["normal"]) as Dictionary)


static func get_tier_view(diff_id: String, brain_id: String) -> Dictionary:
	var t: Dictionary = DifficultyConfig.get_tier(diff_id)
	var did: String = str(t.get("id", diff_id))
	var st: Dictionary = get_tier_style(did)
	var hp_m: float = float(t.get("hp_mult", 1.0))
	var bgt_m: float = float(t.get("budget_mult", 1.0))
	var spd_m: float = float(t.get("speed_mult", 1.0))
	var iv_m: float = float(t.get("interval_mult", 1.0))
	var sun_b: int = int(t.get("sun_bonus", 0))
	var gold_b: int = int(t.get("gold_bonus", 0))
	var exp_m: float = float(t.get("exp_mult", 1.0))
	var g_mult: float = float(t.get("gold_mult", 1.0))
	var lives: int = int(t.get("starting_lives", 4))
	var starter_b: int = StarterShopService.get_starter_budget(brain_id, did)

	var hp_pct: int = int(round(hp_m * 100.0))
	var bgt_pct: int = int(round(bgt_m * 100.0))
	var pace_txt: String = ("移速 " + _pct_delta(spd_m)) if not is_equal_approx(spd_m, 1.0) else "标准移速"
	var iv_txt: String = ("刷怪间隔 " + _pct_delta(iv_m)) if not is_equal_approx(iv_m, 1.0) else "标准刷怪间隔"
	var res_parts: Array[String] = []
	if sun_b != 0: res_parts.append("%+d☀" % sun_b)
	if gold_b != 0: res_parts.append("%+dG" % gold_b)
	var start_res_txt: String = " / ".join(res_parts) if not res_parts.is_empty() else "标准无偏移"
	var exp_txt: String = ("经验 " + _pct_delta(exp_m)) if not is_equal_approx(exp_m, 1.0) else "经验标准"
	var gm_txt: String = ("金币 " + _pct_delta(g_mult)) if not is_equal_approx(g_mult, 1.0) else "金币标准"

	var short_sum: String = "敌血 %d%% · ♥ %d 命 · 标准平衡" % [hp_pct, lives]
	if did == "casual":
		short_sum = "敌血 %d%% · ♥ %d 命 · 开局 %s" % [hp_pct, lives, start_res_txt.replace(" ", "")]
	elif not is_equal_approx(exp_m, 1.0) or not is_equal_approx(g_mult, 1.0):
		short_sum = "敌血 %d%% · ♥ %d 命 · 经验%s 金%s" % [hp_pct, lives, _pct_delta(exp_m), _pct_delta(g_mult)]

	return {
		"id": did, "roman": str(ROMANS.get(did, "·")),
		"name": str(t.get("name", "标准")), "tag": str(t.get("tag", "")),
		"badge_bg": st["badge_bg"] as Color,
		"parchment_ink": st["parchment_ink"] as Color,
		"rim": st["rim"] as Color,
		"short_summary": short_sum,
		"focus_sub": "战前军费 %dG · 开局 %s" % [starter_b, start_res_txt],
		"enemy_hp_line": "血量 %d%%  ·  出怪预算 %d%%" % [hp_pct, bgt_pct],
		"enemy_pace_line": "%s  ·  %s" % [pace_txt, iv_txt],
		"defense_line": "♥ %d 命  ·  战前军费 %dG" % [lives, starter_b],
		"start_res_line": "开局：%s" % start_res_txt,
		"reward_line": "%s  ·  %s" % [exp_txt, gm_txt],
		"entry_summary": "敌血 %d%% · ♥ %d · 军费 %dG" % [hp_pct, lives, starter_b],
	}


static func make_solid_badge(txt: String, bg: Color, fsz: int, lbl_name: String = "", pad_x: int = 12, pad_y: int = 4) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new(); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(bg, bg.darkened(0.32), 1, 7)
	sb.content_margin_left = pad_x; sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y; sb.content_margin_bottom = pad_y
	pc.add_theme_stylebox_override("panel", sb)
	var l: Label = PvzSeedPacketHelper.make_ink_lbl(txt, fsz, Color(1.0, 0.99, 0.95), HORIZONTAL_ALIGNMENT_CENTER, false, true)
	if lbl_name != "": l.name = lbl_name
	pc.add_child(l); return pc


static func sync_entry_bar(ui: HeroSelectUI, panel_w: float = -1.0) -> void:
	if ui == null or ui.difficulty_panel == null:
		return
	var dp: Panel = ui.difficulty_panel
	var pw: float = panel_w if panel_w > 0.0 else maxf(480.0, dp.size.x)
	for nm: String in ["DiffTitle", "DiffButtons", "DiffDesc"]:
		var old_n: Control = dp.get_node_or_null(nm) as Control
		if old_n != null: old_n.visible = false

	var btn: Button = dp.get_node_or_null("DifficultyEntryButton") as Button
	if btn == null:
		btn = Button.new(); btn.name = "DifficultyEntryButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.open_difficulty_select())
		dp.add_child(btn)
	btn.position = Vector2(6.0, 6.0); btn.size = Vector2(pw - 12.0, 50.0)
	for c: Node in btn.get_children():
		btn.remove_child(c); c.queue_free()

	var v: Dictionary = get_tier_view(ui.selected_difficulty_id, ui.selected_brain_id)
	var badge_bg: Color = v["badge_bg"] as Color
	var n_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.PARCHMENT_BG, Color(0.56, 0.34, 0.16), 2, 8)
	n_sb.border_width_bottom = 4
	var h_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.95, 0.85, 1.0), Color(0.96, 0.72, 0.14), 3, 8)
	btn.add_theme_stylebox_override("normal", n_sb)
	for st: String in ["hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, h_sb)

	var row: HBoxContainer = HBoxContainer.new(); row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10.0; row.offset_right = -10.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(row)

	var m_ico: TextureRect = VisualAssets.make_icon(BrainMedalHelper.get_medal_path(ui.selected_difficulty_id), 34.0)
	row.add_child(m_ico)

	var d_name: String = DifficultyConfig.get_tier_name(ui.selected_difficulty_id)
	var sum_l: Label = PvzSeedPacketHelper.make_ink_lbl("当前难度：%s · %s" % [d_name, str(v["entry_summary"])], FontStyles.sz(16, 18), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	sum_l.name = "EntryDiffSummary"
	sum_l.custom_minimum_size = Vector2(0.0, 34.0)
	sum_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	sum_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sum_l.clip_text = true; sum_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if PlatformProfile.is_mobile():
		sum_l.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	row.add_child(sum_l)

	var cta_p: PanelContainer = PanelContainer.new(); cta_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.72, 0.48, 1.0), Color(0.42, 0.24, 0.08), 2, 7)
	c_sb.content_margin_left = 12; c_sb.content_margin_right = 12; c_sb.content_margin_top = 4; c_sb.content_margin_bottom = 4
	cta_p.add_theme_stylebox_override("panel", c_sb)
	cta_p.add_child(PvzSeedPacketHelper.make_ink_lbl("换难度 ▸", FontStyles.sz(15, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(15, 17), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, false, true))
	row.add_child(cta_p)


static func render_left_dashboard(host: Control, diff_id: String, brain_id: String) -> void:
	for c: Node in host.get_children():
		host.remove_child(c); c.queue_free()
	var v: Dictionary = get_tier_view(diff_id, brain_id)
	var badge_bg: Color = v["badge_bg"] as Color
	var p_ink: Color = v["parchment_ink"] as Color
	var eff_m: String = BrainMedalHelper.get_effective_diff_medal(brain_id, diff_id)

	var hdr_row: HBoxContainer = HBoxContainer.new(); hdr_row.add_theme_constant_override("separation", 12)
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER; hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(hdr_row)
	var big_ico: TextureRect = VisualAssets.make_icon(BrainMedalHelper.get_medal_path(eff_m if eff_m != "" else diff_id), 64.0)
	if eff_m == "": big_ico.modulate = Color(0.78, 0.76, 0.72, 0.90)
	hdr_row.add_child(big_ico)
	var h_vb: VBoxContainer = VBoxContainer.new(); h_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	h_vb.add_theme_constant_override("separation", 4); h_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h_vb.add_child(PvzSeedPacketHelper.make_ink_lbl(str(v["name"]), FontStyles.sz(26, 28), p_ink, HORIZONTAL_ALIGNMENT_LEFT, false, true))
	hdr_row.add_child(h_vb)

	var div: ColorRect = ColorRect.new(); div.custom_minimum_size = Vector2(0.0, 2.0)
	div.color = Color(0.68, 0.56, 0.38, 0.72); div.mouse_filter = Control.MOUSE_FILTER_IGNORE; host.add_child(div)

	host.add_child(_make_info_block("⚔ 敌军强度", p_ink, [str(v["enemy_hp_line"]), str(v["enemy_pace_line"])]))
	host.add_child(_make_info_block("🛡 开局与防线", Color(0.46, 0.28, 0.08), [str(v["defense_line"]), str(v["start_res_line"])]))
	host.add_child(_make_info_block("💰 战局收益", Color(0.10, 0.42, 0.14), [str(v["reward_line"])]))

	var spacer: Control = Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; host.add_child(spacer)
	var medal_card: PanelContainer = _make_card(Color(0.99, 0.96, 0.89, 0.98), Color(0.70, 0.58, 0.40, 0.92), 10, 8)
	var mvb: VBoxContainer = VBoxContainer.new(); mvb.alignment = BoxContainer.ALIGNMENT_CENTER
	mvb.add_theme_constant_override("separation", 6); mvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal_card.add_child(mvb)
	var b_short: String = str(BrainTraitCatalog.get_trait(brain_id).get("name", "")).replace("大脑", "")
	mvb.add_child(PvzSeedPacketHelper.make_ink_lbl("%s · 勋章" % b_short, FontStyles.sz(16, 17), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, false, true))
	var m_row: HBoxContainer = HBoxContainer.new(); m_row.alignment = BoxContainer.ALIGNMENT_CENTER
	m_row.add_theme_constant_override("separation", 10); m_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for did: String in BrainMedalHelper.DIFF_ORDER:
		var cleared_m: String = BrainMedalHelper.get_effective_diff_medal(brain_id, did)
		var slot: VBoxContainer = VBoxContainer.new(); slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 3); slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var disc: Panel = Panel.new(); disc.custom_minimum_size = Vector2(58.0, 58.0); disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.77, 0.64, 0.96) if cleared_m == "" else Color(0.98, 0.92, 0.74, 1.0), Color(0.56, 0.44, 0.28, 0.88) if cleared_m == "" else Color(0.84, 0.62, 0.16, 1.0), 2, 29))
		var m_ico: TextureRect = VisualAssets.make_icon(BrainMedalHelper.get_medal_path(cleared_m if cleared_m != "" else did), 48.0)
		m_ico.position = Vector2(5.0, 5.0)
		if cleared_m == "": m_ico.modulate = Color(0.68, 0.66, 0.62, 0.82)
		disc.add_child(m_ico)
		if cleared_m == "":
			var lock_l: Label = PvzSeedPacketHelper.make_ink_lbl("未", FontStyles.sz(10, 11), Color(1.0, 0.98, 0.92), HORIZONTAL_ALIGNMENT_CENTER, false, true)
			var lock_p: Panel = Panel.new()
			lock_p.position = Vector2(38.0, 38.0); lock_p.size = Vector2(20.0, 18.0); lock_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lock_p.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.36, 0.28, 0.20, 0.96), Color(0.76, 0.66, 0.48, 0.90), 1, 5))
			lock_l.set_anchors_preset(Control.PRESET_FULL_RECT); lock_p.add_child(lock_l); disc.add_child(lock_p)
		slot.add_child(disc)
		slot.add_child(PvzSeedPacketHelper.make_ink_lbl(DifficultyConfig.get_tier_name(did), FontStyles.sz(13, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(13, 15), FontStyles.INK_PARCHMENT_PRIMARY if cleared_m != "" else FontStyles.INK_PARCHMENT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, false, cleared_m != ""))
		m_row.add_child(slot)
	mvb.add_child(m_row)
	var highest: String = BrainTraitUiCatalog.get_highest_cleared_diff(brain_id)
	var h_txt: String = ("最高：%s · %s" % [DifficultyConfig.get_tier_name(highest), str(BrainMedalHelper.get_medal_meta(highest).get("title", ""))]) if highest != "" else "尚未通关"
	mvb.add_child(PvzSeedPacketHelper.make_ink_lbl(h_txt, FontStyles.sz(14, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(14, 16), FontStyles.INK_PARCHMENT_MUTED if highest == "" else Color(0.14, 0.40, 0.14), HORIZONTAL_ALIGNMENT_CENTER, false, false))
	host.add_child(medal_card)


static func _make_info_block(heading: String, head_col: Color, lines: Array[String]) -> PanelContainer:
	var pc: PanelContainer = _make_card(Color(0.99, 0.96, 0.89, 0.98), Color(0.72, 0.60, 0.42, 0.92), 14, 10)
	var vb: VBoxContainer = VBoxContainer.new(); vb.add_theme_constant_override("separation", 5)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.add_child(vb)
	vb.add_child(PvzSeedPacketHelper.make_ink_lbl(heading, FontStyles.sz(16, 18), head_col, HORIZONTAL_ALIGNMENT_LEFT, false, true))
	for ln: String in lines:
		vb.add_child(PvzSeedPacketHelper.make_ink_lbl(ln, FontStyles.sz(17, 19), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true, false))
	return pc


static func _make_card(bg: Color, rim: Color, pad_x: int, pad_y: int) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new(); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(bg, rim, 2, 8)
	sb.content_margin_left = pad_x; sb.content_margin_right = pad_x; sb.content_margin_top = pad_y; sb.content_margin_bottom = pad_y
	pc.add_theme_stylebox_override("panel", sb); return pc
