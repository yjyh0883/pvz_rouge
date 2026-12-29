extends CanvasLayer
class_name ChallengeHubOverlay

## 每日挑战与预设挑战界面（双栏羊皮纸悬赏告示板 + 可复制种子徽章 + 标准植物种子包）

var _active_tab: String = "daily"
var _tab_btns: Dictionary = {}
var _body: Control = null


static func open(parent: Node) -> ChallengeHubOverlay:
	var ov := ChallengeHubOverlay.new()
	parent.add_child(ov)
	return ov


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "ChallengeHubOverlay"
	_build_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := Panel.new()
	panel.name = "ChallengePanel"
	panel.position = Vector2(110, 48)
	panel.size = Vector2(1060, 624)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(AlmanacBookHelper.WOOD_OUTER_BG, AlmanacBookHelper.WOOD_OUTER_BD))
	add_child(panel)

	var head_ico := VisualAssets.make_icon("res://assets/ui/ui_challenge.png", 32.0)
	head_ico.position = Vector2(22, 13)
	panel.add_child(head_ico)
	var title := _dark_lbl("每日悬赏与预设挑战", Vector2(62, 12), Vector2(880, 36), 24, Color(1.0, 0.94, 0.50))
	FontStyles.apply_title(title)
	panel.add_child(title)
	AlmanacBookHelper.make_close_button(panel, Vector2(998, 10), queue_free, 44.0)

	var mob := PlatformProfile.is_mobile()
	var tab_h := 44.0 if mob else 38.0
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(22, 58); tabs.size = Vector2(1016, tab_h)
	tabs.add_theme_constant_override("separation", 12)
	panel.add_child(tabs)
	for tb_v: Variant in [["daily", "每日挑战"], ["challenges", "预设挑战 (5)"]]:
		var tb := tb_v as Array
		var tid := str(tb[0])
		var b := Button.new()
		b.custom_minimum_size = Vector2(246, tab_h)
		b.text = str(tb[1])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
		b.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); _active_tab = tid; _render_tab())
		tabs.add_child(b)
		_tab_btns[tid] = b

	_body = Control.new()
	_body.position = Vector2(22, 110)
	_body.size = Vector2(1016, 496)
	panel.add_child(_body)
	_render_tab()


func _render_tab() -> void:
	for k: Variant in _tab_btns:
		var b := _tab_btns[k] as Button
		var active := (str(k) == _active_tab)
		var bg := Color(0.76, 0.56, 0.16, 0.99) if active else Color(0.28, 0.19, 0.10, 0.96)
		var bd := Color(1.0, 0.92, 0.44, 1.0) if active else Color(0.58, 0.42, 0.22, 0.92)
		var sb := AlmanacBookHelper.make_tile_style(bg, bd, 2, 8)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color(1.0, 0.99, 0.88) if active else Color(0.90, 0.86, 0.78))
		b.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.02))
		b.add_theme_constant_override("outline_size", 2)
		FontStyles.apply_title(b)
	for c in _body.get_children():
		c.queue_free()
	if _active_tab == "daily":
		_render_daily()
	else:
		_render_challenges()


func _format_modifier_bbcode(d_mod: Dictionary) -> String:
	match str(d_mod.get("id", "")):
		"daily_bounty":
			return "[color=#1B6E22]▲ 开局军费 +40G[/color]\n[color=#A6241C]▼ 商店物价 +15%[/color]"
		"daily_night":
			return "[color=#1B6E22]▲ 开局初阳 +60[/color]\n[color=#A6241C]▼ 全程黑夜无天阳[/color]"
		"daily_elite":
			return "[color=#1B6E22]▲ 局内植物伤害 +15%[/color]\n[color=#A6241C]▼ 每幕额外 +1 精英节点[/color]"
		"daily_iron":
			return "[color=#1B6E22]▲ 局内植物攻速 +15%[/color]\n[color=#A6241C]▼ 永久拆除第 1/5 行推车[/color]"
		"daily_asc1":
			return "[color=#A6241C]▼ 启用进阶 A1 规则（每幕 +1 保底精英）[/color]"
		_:
			return "[color=#3B2210]%s[/color]" % str(d_mod.get("desc", ""))


func _render_daily() -> void:
	var spec := ChallengeCatalog.get_daily_spec({}, DataRegistry)
	var date_str := str(spec["date"])
	var seed_str := str(spec["seed_str"])
	var d_mod := spec["modifier"] as Dictionary
	var rec := MetaProgressionService.get_daily_record(date_str)

	var poster := Panel.new()
	poster.name = "DailyBountyPoster"
	poster.position = Vector2(0, 6); poster.size = Vector2(1016, 408)
	poster.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	_body.add_child(poster)

	AlmanacBookHelper.make_paper_lbl(poster, Vector2(24, 16), Vector2(560, 34), "今日悬赏日程：%s" % date_str, 22, AlmanacBookHelper.INK_PAPER, true)

	var copy_btn := Button.new()
	copy_btn.name = "CopySeedBtn"
	copy_btn.position = Vector2(656, 14); copy_btn.size = Vector2(336, 38)
	copy_btn.text = "复制种子：%s" % seed_str
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 18))
	var cp_n := AlmanacBookHelper.make_tile_style(Color(0.99, 0.89, 0.44), Color(0.68, 0.46, 0.12), 2, 8)
	var cp_h := AlmanacBookHelper.make_tile_style(Color(1.0, 0.94, 0.60), Color(0.84, 0.58, 0.14), 2, 8)
	copy_btn.add_theme_stylebox_override("normal", cp_n)
	copy_btn.add_theme_stylebox_override("hover", cp_h)
	copy_btn.add_theme_stylebox_override("pressed", cp_n)
	copy_btn.add_theme_stylebox_override("focus", cp_h)
	copy_btn.add_theme_color_override("font_color", Color(0.28, 0.14, 0.02))
	FontStyles.apply_title(copy_btn)
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(seed_str)
		Sfx.play("ui_click", 0.04)
		copy_btn.text = "✓ 已复制：%s" % seed_str
	)
	poster.add_child(copy_btn)

	var sep_top := ColorRect.new()
	sep_top.position = Vector2(24, 62); sep_top.size = Vector2(968, 2); sep_top.color = AlmanacBookHelper.PAPER_CARD_BD
	poster.add_child(sep_top)

	var brain_card := AlmanacBookHelper.make_backdrop_panel(poster, Vector2(24, 80), Vector2(236, 74), Color(0.95, 0.86, 0.92), Color(0.68, 0.42, 0.58), 8)
	var b_ico := VisualAssets.make_icon("res://assets/ui/icon_brain.png", 38.0)
	b_ico.position = Vector2(12, 18); brain_card.add_child(b_ico)
	AlmanacBookHelper.make_paper_lbl(brain_card, Vector2(58, 10), Vector2(168, 20), "指定大脑", 13, AlmanacBookHelper.INK_PAPER_MUTED)
	AlmanacBookHelper.make_paper_lbl(brain_card, Vector2(58, 30), Vector2(168, 32), str(spec["brain_name"]), 18, Color(0.36, 0.10, 0.30), true)

	var diff_id := str(spec["difficulty_id"])
	var diff_card := AlmanacBookHelper.make_backdrop_panel(poster, Vector2(274, 80), Vector2(204, 74), Color(0.96, 0.92, 0.80) if diff_id == "normal" else Color(0.98, 0.86, 0.78), Color(0.62, 0.54, 0.34) if diff_id == "normal" else Color(0.76, 0.34, 0.22), 8)
	AlmanacBookHelper.make_paper_lbl(diff_card, Vector2(16, 10), Vector2(172, 20), "挑战难度", 13, AlmanacBookHelper.INK_PAPER_MUTED)
	AlmanacBookHelper.make_paper_lbl(diff_card, Vector2(16, 30), Vector2(172, 32), DifficultyConfig.get_tier_name(diff_id), 19, Color(0.28, 0.18, 0.04) if diff_id == "normal" else Color(0.66, 0.16, 0.10), true)

	var rule_box := Panel.new()
	rule_box.position = Vector2(24, 172); rule_box.size = Vector2(454, 212)
	rule_box.add_theme_stylebox_override("panel", AlmanacBookHelper.make_parchment_card_style())
	poster.add_child(rule_box)
	AlmanacBookHelper.make_paper_lbl(rule_box, Vector2(16, 12), Vector2(422, 32), "今日规则词条【%s】" % str(d_mod.get("name", "")), 20, AlmanacBookHelper.INK_PAPER, true)
	var rule_rtl := AlmanacBookHelper.make_paper_richtext(rule_box, Vector2(16, 56), Vector2(422, 138), 18, 19)
	rule_rtl.text = _format_modifier_bbcode(d_mod)

	var vsep := ColorRect.new()
	vsep.position = Vector2(502, 78); vsep.size = Vector2(2, 308); vsep.color = AlmanacBookHelper.PAPER_CARD_BD
	poster.add_child(vsep)

	AlmanacBookHelper.make_paper_lbl(poster, Vector2(526, 80), Vector2(460, 32), "开局初始植物阵容", 20, AlmanacBookHelper.INK_PAPER, true)
	var p_row := HBoxContainer.new()
	p_row.name = "StarterPacketsRow"
	p_row.position = Vector2(526, 126); p_row.size = Vector2(466, 152)
	p_row.add_theme_constant_override("separation", 18)
	poster.add_child(p_row)
	for pid_v: Variant in (spec["starters"] as Array):
		var pid := str(pid_v)
		var pd := DataRegistry.get_plant(pid)
		var slot := VBoxContainer.new()
		slot.add_theme_constant_override("separation", 6)
		var pkt := PvzSeedPacketHelper.build_recommended_vertical_packet(pid, DataRegistry)
		slot.add_child(pkt)
		var pname := PvzSeedPacketHelper.make_ink_lbl(pd.plant_name if pd != null else pid, FontStyles.sz(14, 15, 16), AlmanacBookHelper.INK_PAPER, HORIZONTAL_ALIGNMENT_CENTER, false, true)
		pname.custom_minimum_size = Vector2(90, 22)
		slot.add_child(pname)
		p_row.add_child(slot)

	var cleared := bool(rec.get("cleared", false))
	var rec_txt := ("今日已通关 · 最高第%d层 · %d分" % [int(rec.get("best_floor", 0)), int(rec.get("best_score", 0))]) if cleared else (("今日未通关 · 最高第%d层 · %d分" % [int(rec.get("best_floor", 0)), int(rec.get("best_score", 0))]) if not rec.is_empty() else "今日未出战")
	var stamp := Panel.new()
	stamp.position = Vector2(526, 326); stamp.size = Vector2(466, 54)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st_bg := Color(0.86, 0.95, 0.80) if cleared else Color(0.95, 0.86, 0.72)
	var st_bd := Color(0.24, 0.62, 0.20) if cleared else Color(0.68, 0.36, 0.24)
	stamp.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(st_bg, st_bd, 2, 10))
	var st_lbl := PvzSeedPacketHelper.make_ink_lbl(rec_txt, FontStyles.sz(16, 18, 20), Color(0.12, 0.44, 0.12) if cleared else Color(0.56, 0.22, 0.12), HORIZONTAL_ALIGNMENT_CENTER, false, true)
	st_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	stamp.add_child(st_lbl)
	poster.add_child(stamp)

	var go_btn := Button.new()
	go_btn.name = "LaunchDailyBtn"
	go_btn.position = Vector2(328, 428); go_btn.size = Vector2(360, 58)
	go_btn.text = "出战今日挑战"
	go_btn.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
	VisualAssets.apply_cta_button_style(go_btn)
	VisualAssets.add_hover_pop(go_btn, 1.04)
	go_btn.pressed.connect(_launch_daily)
	_body.add_child(go_btn)


func _render_challenges() -> void:
	var scr := ScrollContainer.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scr); TouchScrollGestureController.attach(scr)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	scr.add_child(list)

	for ch in ChallengeCatalog.get_all_challenges():
		var cid := str(ch["id"])
		var unl := MetaProgressionService.is_challenge_unlocked(cid)
		var clr := MetaProgressionService.is_challenge_cleared(cid)
		var req_id := AchievementCatalog.get_required_achievement_for_challenge(cid)
		var req_name := str(AchievementCatalog.get_by_id(req_id).get("name", req_id)) if req_id != "" else ""

		var row := Panel.new()
		row.custom_minimum_size = Vector2(996, 114 if PlatformProfile.is_mobile() else 92)
		var bg := Color(0.92, 0.96, 0.84) if clr else (Color(0.95, 0.90, 0.78) if unl else Color(0.84, 0.81, 0.74))
		var bd := Color(0.28, 0.66, 0.22) if clr else (Color(0.72, 0.56, 0.24) if unl else Color(0.56, 0.52, 0.46))
		row.add_theme_stylebox_override("panel", AlmanacBookHelper.make_parchment_card_style(bg, bd, 2))
		var badge := " · 已通关" if clr else (" · 需成就「%s」" % req_name if not unl else "")
		AlmanacBookHelper.make_paper_lbl(row, Vector2(18, 8), Vector2(760, 28), "%s [种子:%s]%s" % [str(ch["name"]), str(ch["seed_text"]), badge], 19, Color(0.16, 0.46, 0.14) if clr else AlmanacBookHelper.INK_PAPER, true)
		AlmanacBookHelper.make_paper_lbl(row, Vector2(18, 36), Vector2(760, 24), "规则：%s" % str(ch["rules_tag"]), 14, Color(0.62, 0.22, 0.14) if unl else AlmanacBookHelper.INK_PAPER_MUTED, false, true)
		AlmanacBookHelper.make_paper_lbl(row, Vector2(18, 60), Vector2(760, 44 if PlatformProfile.is_mobile() else 28), str(ch["desc"]), 14, AlmanacBookHelper.INK_PAPER_MUTED, false, true)

		var btn := Button.new()
		btn.position = Vector2(800, 32 if PlatformProfile.is_mobile() else 22); btn.size = Vector2(174, 48)
		btn.text = "再次挑战" if clr else ("开始挑战" if unl else "")
		btn.disabled = not unl
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 20))
		if unl:
			VisualAssets.apply_cta_button_style(btn)
		else:
			AlmanacBookHelper.apply_disabled_stone_contrast(btn)
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			VisualAssets.apply_button_icon(btn, "res://assets/ui/store/lock.png", 32 if PlatformProfile.is_mobile() else 24)
			btn.tooltip_text = "需成就「%s」" % req_name if req_name != "" else ""
		btn.pressed.connect(_launch_challenge.bind(cid))
		row.add_child(btn)
		list.add_child(row)


func _launch_daily() -> void:
	if LegacyRunNotice.show_if_legacy(self, _launch_daily): return
	Sfx.play("ui_click", 0.04)
	ChallengeCatalog.start_daily_run(RunData, {}, DataRegistry)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _launch_challenge(cid: String) -> void:
	if LegacyRunNotice.show_if_legacy(self, _launch_challenge.bind(cid)): return
	if not MetaProgressionService.is_challenge_unlocked(cid):
		Sfx.play("ui_error", 0.04)
		return
	Sfx.play("ui_click", 0.04)
	ChallengeCatalog.start_challenge_run(RunData, cid, DataRegistry)
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")


func _dark_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt; l.position = pos; l.size = sz
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(fsz, 18, 28))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	l.add_theme_constant_override("outline_size", 2)
	return l
