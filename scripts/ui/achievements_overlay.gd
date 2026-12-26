extends CanvasLayer
class_name AchievementsOverlay

## 成就与印章界面（羊皮纸荣誉卡 + 圆形底座 + 金色奖励条 + 真实进度胶囊）

var _active_tab: String = "achievements"
var _tab_btns: Dictionary = {}
var _body: Control = null
var _title_lbl: Label = null


static func open(parent: Node) -> AchievementsOverlay:
	var ov := AchievementsOverlay.new()
	parent.add_child(ov)
	return ov


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "AchievementsOverlay"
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
	panel.name = "AchievementsPanel"
	panel.position = Vector2(100, 42)
	panel.size = Vector2(1080, 636)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(AlmanacBookHelper.WOOD_OUTER_BG, AlmanacBookHelper.WOOD_OUTER_BD))
	add_child(panel)

	var unl := MetaProgressionService.get_unlocked_achievements()
	var total_st := MetaProgressionService.get_total_stamp_count()
	var head_ico := VisualAssets.make_icon("res://assets/ui/ui_achievements.png", 32.0)
	head_ico.position = Vector2(22, 13)
	panel.add_child(head_ico)
	_title_lbl = _dark_lbl("成就与印章  %d/60 · %d/%d" % [total_st, unl.size(), AchievementCatalog.ACHIEVEMENTS.size()], Vector2(62, 12), Vector2(880, 36), 24, Color(1.0, 0.94, 0.50))
	FontStyles.apply_title(_title_lbl)
	panel.add_child(_title_lbl)
	AlmanacBookHelper.make_close_button(panel, Vector2(1018, 10), queue_free, 44.0)

	var mob := PlatformProfile.is_mobile()
	var tab_h := 44.0 if mob else 38.0
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(22, 58); tabs.size = Vector2(1036, tab_h)
	tabs.add_theme_constant_override("separation", 12)
	panel.add_child(tabs)
	for tb_v: Variant in [
		["achievements", "成就 (%d/%d)" % [unl.size(), AchievementCatalog.ACHIEVEMENTS.size()]],
		["stamps", "大脑便利贴 (%d/60)" % total_st],
		["records", "每日与挑战战绩"],
		["stickers", "彩蛋贴纸 (%d/6)" % SecretSeedMetaService.get_core_clear_count()],
	]:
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
	_body.position = Vector2(22, 108 if not mob else 112)
	_body.size = Vector2(1036, 512 if not mob else 506)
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

	if _active_tab == "achievements":
		_render_achievements()
	elif _active_tab == "stamps":
		_render_stamps()
	elif _active_tab == "stickers":
		SecretSeedStickerTab.render(_body)
	else:
		_render_records()


func _get_progress_badge(ach_id: String, unlocked: bool) -> String:
	if unlocked:
		return "✓ 已达成"
	match ach_id:
		"clear_3_brains", "clear_6_brains":
			var target := 3 if ach_id == "clear_3_brains" else 6
			var cleared_cnt := 0
			for tr_v: Variant in BrainTraitCatalog.get_all_traits():
				if MetaProgressionService.get_brain_stamp_count(str((tr_v as Dictionary).get("id", ""))) > 0:
					cleared_cnt += 1
			return "%d / %d" % [mini(cleared_cnt, target), target]
		"clear_asc1":
			var ok1 := false
			for tr_v: Variant in BrainTraitCatalog.get_all_traits():
				if MetaProgressionService.get_brain_max_ascension(str((tr_v as Dictionary).get("id", ""))) >= 1:
					ok1 = true
			return "%d / 1" % (1 if ok1 else 0)
		"clear_asc5":
			var best_a := 0
			for tr_v: Variant in BrainTraitCatalog.get_all_traits():
				best_a = maxi(best_a, MetaProgressionService.get_brain_max_ascension(str((tr_v as Dictionary).get("id", ""))))
			return "A%d / A5" % mini(best_a, 5)
		"daily_clear":
			return "%d / 1" % mini(MetaProgressionService.get_daily_total_clears(), 1)
		_:
			return ""


func _render_achievements() -> void:
	var scr := ScrollContainer.new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scr)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	scr.add_child(grid)

	var unl := MetaProgressionService.get_unlocked_achievements()
	var mob := PlatformProfile.is_mobile()
	var cw := 502.0
	var ch := 134.0 if mob else 112.0
	for a in AchievementCatalog.get_all():
		var aid := str(a["id"])
		var ok := aid in unl
		var card := Panel.new()
		card.name = "AchCard_" + aid
		card.custom_minimum_size = Vector2(cw, ch)
		var card_bg := Color(0.95, 0.92, 0.78, 0.99) if ok else Color(0.91, 0.84, 0.69, 0.98)
		var card_bd := Color(0.32, 0.68, 0.24, 1.0) if ok else Color(0.64, 0.48, 0.26, 0.95)
		card.add_theme_stylebox_override("panel", AlmanacBookHelper.make_parchment_card_style(card_bg, card_bd, 3 if ok else 2))

		var ped_bg := Color(0.98, 0.86, 0.42, 0.98) if ok else Color(0.74, 0.76, 0.80, 0.95)
		var ped_bd := Color(0.72, 0.48, 0.08, 1.0) if ok else Color(0.46, 0.48, 0.54, 0.95)
		AlmanacBookHelper.make_backdrop_panel(card, Vector2(12, 18 if not mob else 28), Vector2(62, 62), ped_bg, ped_bd, 31)
		var ico := TextureRect.new()
		ico.position = Vector2(19, 25 if not mob else 35); ico.size = Vector2(48, 48)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_texture(str(a["icon_path"]))
		if not ok:
			ico.modulate = Color(0.70, 0.73, 0.80, 0.92)
		card.add_child(ico)
		if not ok:
			UiLockIconHelper.set_node_lock_icon(card, true, Vector2(54, 58 if not mob else 68), 22.0)

		var badge_txt := _get_progress_badge(aid, ok)
		var title_w := cw - (196.0 if badge_txt != "" else 98.0)
		AlmanacBookHelper.make_paper_lbl(card, Vector2(86, 10), Vector2(title_w, 28), str(a["name"]), 19, Color(0.20, 0.42, 0.12) if ok else AlmanacBookHelper.INK_PAPER, true)
		if badge_txt != "":
			var pill := Panel.new()
			pill.position = Vector2(cw - 104.0, 11.0); pill.size = Vector2(90.0, 26.0)
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.24, 0.62, 0.22) if ok else Color(0.82, 0.75, 0.60), Color(0.14, 0.40, 0.12) if ok else Color(0.58, 0.46, 0.28), 1, 10))
			var pl := PvzSeedPacketHelper.make_ink_lbl(badge_txt, FontStyles.sz(12, 14, 16), Color(1.0, 0.98, 0.90) if ok else AlmanacBookHelper.INK_PAPER, HORIZONTAL_ALIGNMENT_CENTER, false, ok)
			pl.set_anchors_preset(Control.PRESET_FULL_RECT)
			pill.add_child(pl)
			card.add_child(pill)

		AlmanacBookHelper.make_paper_lbl(card, Vector2(86, 38), Vector2(cw - 100.0, 38 if not mob else 48), str(a["desc"]), 14, AlmanacBookHelper.INK_PAPER_MUTED, false, true)

		var rew := Panel.new()
		rew.name = "RewardStrip"
		rew.position = Vector2(86, ch - 36.0); rew.size = Vector2(cw - 100.0, 28.0)
		rew.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rew.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.99, 0.89, 0.48) if ok else Color(0.94, 0.84, 0.56), Color(0.76, 0.54, 0.14), 1, 6))
		var rlbl := PvzSeedPacketHelper.make_ink_lbl("★ 奖励：" + str(a["unlock_label"]), FontStyles.sz(13, 15, 17), Color(0.36, 0.18, 0.02), HORIZONTAL_ALIGNMENT_LEFT, false, ok)
		rlbl.position = Vector2(10, 0); rlbl.size = Vector2(cw - 118.0, 28.0)
		rlbl.clip_text = true; rlbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rew.add_child(rlbl)
		card.add_child(rew)
		grid.add_child(card)


func _render_stamps() -> void:
	var grid := GridContainer.new()
	grid.columns = 5; grid.position = Vector2(22, 12)
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	_body.add_child(grid)
	for tr_v: Variant in BrainTraitCatalog.get_all_traits():
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(184, 184)
		StampNoteRenderer.build_note(holder, str((tr_v as Dictionary)["id"]), Vector2(8, 10), Vector2(168, 162), true)
		grid.add_child(holder)

	var max_asc := MetaProgressionService.get_unlocked_ascension()
	_body.add_child(_dark_lbl("最高进阶 A%d/%d · 便利贴：%s" % [max_asc, AscensionConfig.MAX_ASCENSION, str(MetaProgressionService.get_note_frame_style().get("name", ""))], Vector2(0, 448), Vector2(1036, 30), 16, Color(1.0, 0.92, 0.44), HORIZONTAL_ALIGNMENT_CENTER))


func _render_records() -> void:
	var left := Panel.new()
	left.position = Vector2(0, 6); left.size = Vector2(506, 488)
	left.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	_body.add_child(left)
	left.add_child(_paper_rec_lbl("每日挑战 · 通关 %d 次" % MetaProgressionService.get_daily_total_clears(), Vector2(16, 12), Vector2(474, 30), 20, AlmanacBookHelper.INK_PAPER, true))
	var recs := MetaProgressionService.get_recent_daily_records(8)
	if recs.is_empty():
		left.add_child(_paper_rec_lbl("暂无每日挑战游玩记录。", Vector2(16, 56), Vector2(474, 32), 18, AlmanacBookHelper.INK_PAPER_MUTED))
	else:
		for i in range(recs.size()):
			var r := recs[i]
			var clr := bool(r.get("cleared", false))
			var row_t := "%s · %s · 最高%d层 · %d分" % [str(r["date"]), "通关" if clr else "未通关", int(r.get("best_floor", 0)), int(r.get("best_score", 0))]
			left.add_child(_paper_rec_lbl(row_t, Vector2(16, 52 + i * 48), Vector2(474, 38), 18, Color(0.14, 0.46, 0.14) if clr else AlmanacBookHelper.INK_PAPER))

	var right := Panel.new()
	right.position = Vector2(524, 6); right.size = Vector2(512, 488)
	right.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	_body.add_child(right)
	right.add_child(_paper_rec_lbl("预设挑战种子通关记录", Vector2(16, 12), Vector2(480, 30), 20, AlmanacBookHelper.INK_PAPER, true))
	var chs := ChallengeCatalog.get_all_challenges()
	for i in range(chs.size()):
		var ch := chs[i]
		var cid := str(ch["id"])
		var unl := MetaProgressionService.is_challenge_unlocked(cid)
		var clr := MetaProgressionService.is_challenge_cleared(cid)
		var bf := MetaProgressionService.get_challenge_best_floor(cid)
		if unl:
			var st := "已通关" if clr else ("最佳第%d层" % bf if bf > 0 else "可挑战")
			right.add_child(_paper_rec_lbl("%s [%s] — %s" % [str(ch["name"]), str(ch["seed_text"]), st], Vector2(16, 56 + i * 78), Vector2(480, 28), 18, Color(0.14, 0.46, 0.14) if clr else AlmanacBookHelper.INK_PAPER, true))
		else:
			right.add_child(_paper_rec_lbl("%s [%s]" % [str(ch["name"]), str(ch["seed_text"])], Vector2(16, 56 + i * 78), Vector2(440, 28), 18, AlmanacBookHelper.INK_PAPER_MUTED))
			var lic := UiLockIconHelper.make_lock_icon(24.0)
			lic.position = Vector2(464, 58 + i * 78)
			right.add_child(lic)
		right.add_child(_paper_rec_lbl(str(ch["rules_tag"]), Vector2(16, 86 + i * 78), Vector2(480, 26), 18, AlmanacBookHelper.INK_PAPER_MUTED))


func _paper_rec_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, is_title: bool = false) -> Label:
	var l := PvzSeedPacketHelper.make_ink_lbl(txt, clampi(FontStyles.sz(fsz, 18, 28), 18, 28), col, HORIZONTAL_ALIGNMENT_LEFT, false, is_title)
	l.position = pos; l.size = sz
	l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _dark_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt; l.position = pos; l.size = sz
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", clampi(FontStyles.sz(fsz, 18, 28), 18, 28))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	l.add_theme_constant_override("outline_size", 2)
	return l
