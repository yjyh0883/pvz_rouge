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
	var iv_txt: String = ("刷怪 " + _pct_delta(iv_m)) if not is_equal_approx(iv_m, 1.0) else "标准刷怪"
	var res_parts: Array[String] = []
	if sun_b != 0: res_parts.append("%+d阳光" % sun_b)
	if gold_b != 0: res_parts.append("%+dG" % gold_b)
	var has_res_offset: bool = not res_parts.is_empty()
	var start_res_txt: String = "/".join(res_parts) if has_res_offset else ""
	var exp_txt: String = ("经验 " + _pct_delta(exp_m)) if not is_equal_approx(exp_m, 1.0) else "经验标准"
	var gm_txt: String = ("金币 " + _pct_delta(g_mult)) if not is_equal_approx(g_mult, 1.0) else "金币标准"

	var short_sum: String = "敌血 %d%%，♥ %d 命" % [hp_pct, lives]

	return {
		"id": did, "roman": str(ROMANS.get(did, "·")),
		"name": str(t.get("name", "标准")), "tag": str(t.get("tag", "")),
		"badge_bg": st["badge_bg"] as Color,
		"parchment_ink": st["parchment_ink"] as Color,
		"rim": st["rim"] as Color,
		"short_summary": short_sum,
		"focus_sub": "",
		"enemy_hp_line": "血量 %d%%，预算 %d%%" % [hp_pct, bgt_pct],
		"enemy_pace_line": "%s，%s" % [pace_txt, iv_txt],
		"defense_line": "♥ %d 命，军费 %dG" % [lives, starter_b],
		"start_res_line": ("开局 %s" % start_res_txt) if has_res_offset else "",
		"reward_line": "%s，%s" % [exp_txt, gm_txt],
		"entry_summary": "敌血 %d%%，%d命，%dG" % [hp_pct, lives, starter_b],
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

	var st: Dictionary = get_tier_style(ui.selected_difficulty_id)
	var badge_bg: Color = st["badge_bg"] as Color
	var p_ink: Color = st["parchment_ink"] as Color
	var rim_col: Color = st["rim"] as Color
	var n_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.PARCHMENT_BG, badge_bg, 3, 8)
	n_sb.border_width_bottom = 5
	var h_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.88, 1.0), rim_col, 3, 8)
	btn.add_theme_stylebox_override("normal", n_sb)
	for st_k: String in ["hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st_k, h_sb)

	var row: HBoxContainer = HBoxContainer.new(); row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14.0; row.offset_right = -14.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(row)

	btn.tooltip_text = ""
	var d_name: String = DifficultyConfig.get_tier_name(ui.selected_difficulty_id)
	var asc_tag: String = ("，A%d" % ui.selected_ascension) if (ui.selected_ascension > 0 and not DifficultyConfig.is_casual(ui.selected_difficulty_id)) else ""
	var sum_l: Label = PvzSeedPacketHelper.make_ink_lbl("%s%s" % [d_name, asc_tag], FontStyles.sz(19, 21), p_ink, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	sum_l.name = "EntryDiffSummary"
	sum_l.custom_minimum_size = Vector2(0.0, 34.0)
	sum_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	sum_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sum_l.clip_text = true; sum_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if PlatformProfile.is_mobile():
		sum_l.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	row.add_child(sum_l)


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
	var big_ico: TextureRect = VisualAssets.make_icon(BrainMedalHelper.get_medal_path(diff_id), 64.0)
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
	var def_lines: Array[String] = [str(v["defense_line"])]
	if str(v["start_res_line"]) != "": def_lines.append(str(v["start_res_line"]))
	host.add_child(_make_info_block("🛡 开局与防线", Color(0.46, 0.28, 0.08), def_lines))
	host.add_child(_make_info_block("💰 战局收益", Color(0.10, 0.42, 0.14), [str(v["reward_line"])]))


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
