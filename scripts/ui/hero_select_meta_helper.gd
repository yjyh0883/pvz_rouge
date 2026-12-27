extends RefCounted
class_name HeroSelectMetaHelper




static func setup(ui: HeroSelectUI) -> void :
	if ui == null:
		return

	var ach: = _make_top_icon_btn("AchievementsButton", Vector2(1026.0, 9.0), "res://assets/ui/ui_achievements.png", "成就与印章")
	ach.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);AchievementsOverlay.open(ui))
	ui.add_child(ach)

	var alm: = _make_top_icon_btn("AlmanacButton", Vector2(1084.0, 9.0), "res://assets/ui/ui_almanac.png", "图鉴")
	alm.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);ui.add_child(PlantAlmanacOverlay.new()))
	ui.add_child(alm)

	var guide_btn: = _make_top_icon_btn("CoreGuideButton", Vector2(1142.0, 9.0), "res://assets/ui/ui_guide.png", "核心玩法")
	guide_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);CoreGuideOverlay.open(ui))
	ui.add_child(guide_btn)

	var seed_btn: = _make_top_icon_btn("SeedToggleButton", Vector2(1200.0, 9.0), "res://assets/ui/ui_challenge.png", "设置本局随机种子")
	ui.add_child(seed_btn)

	var pop: = Panel.new()
	pop.name = "SeedPopover"
	pop.position = Vector2(968.0, 58.0);pop.size = Vector2(282.0, 108.0)
	pop.visible = false;pop.z_index = 40
	pop.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(pop)

	var pl: = PvzSeedPacketHelper.make_ink_lbl("本局种子码", FontStyles.sz(13, 15), Color(1.0, 0.94, 0.72))
	pl.position = Vector2(14, 8);pl.size = Vector2(254, 22);pop.add_child(pl)

	var si: = LineEdit.new()
	si.name = "SeedInput"
	si.position = Vector2(14, 32);si.size = Vector2(254, 36)
	si.placeholder_text = "留空随机";si.max_length = 16;si.alignment = HORIZONTAL_ALIGNMENT_CENTER
	si.add_theme_font_size_override("font_size", FontStyles.sz(14, 16))
	si.add_theme_color_override("font_color", Color(0.23, 0.14, 0.07))
	si.add_theme_color_override("font_placeholder_color", Color(0.48, 0.38, 0.28, 0.85))
	si.add_theme_stylebox_override("normal", PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.PARCHMENT_BG, Color(0.56, 0.42, 0.24), 1, 5))
	si.add_theme_stylebox_override("focus", PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.98, 0.9), PvzSeedPacketHelper.GOLD_RIM, 2, 5))
	si.text_changed.connect( func(_t: String) -> void :
		if ui.draft_mode:
			ui._draft_reroll_n = 0;ui._rebuild_draft(true);ui._refresh_selection()
	)
	pop.add_child(si)
	ui._seed_input = si

	var clr_btn: = Button.new()
	clr_btn.position = Vector2(14, 72);clr_btn.size = Vector2(118, 28);clr_btn.text = "清空"
	clr_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 14));VisualAssets.apply_stone_button_style(clr_btn)
	clr_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);si.text = "")
	pop.add_child(clr_btn)

	var ok_btn: = Button.new()
	ok_btn.position = Vector2(150, 72);ok_btn.size = Vector2(118, 28);ok_btn.text = "完成"
	ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 14));VisualAssets.apply_small_button_style(ok_btn)
	ok_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);pop.visible = false)
	pop.add_child(ok_btn)

	seed_btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		pop.visible = not pop.visible
	)

	ui.selected_ascension = 0
	ui.diff_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_pending_replay(ui, si, seed_btn)
	SecretSeedPopoverHelper.enhance_popover(ui, pop, si, seed_btn)


static func _apply_pending_replay(ui: HeroSelectUI, si: LineEdit, seed_btn: Button) -> void:
	var replay: Dictionary = RunHistoryService.consume_pending_replay()
	if replay.is_empty():
		return
	var s_str: String = str(replay.get("seed_str", "")).strip_edges()
	if s_str != "" and si != null:
		si.text = s_str
		if seed_btn != null:
			seed_btn.modulate = Color(1.0, 0.92, 0.45)
			seed_btn.tooltip_text = ""
	var bid: String = str(replay.get("brain_id", ""))
	if bid != "" and not BrainTraitCatalog.get_trait(bid).is_empty():
		ui.selected_brain_id = bid
	var did: String = str(replay.get("difficulty_id", ""))
	if did != "":
		for tier_v: Variant in DifficultyConfig.get_all_tiers():
			if str((tier_v as Dictionary).get("id", "")) == did:
				ui.selected_difficulty_id = did
				break


static func _make_top_icon_btn(n: String, pos: Vector2, icon_path: String, tip: String) -> Button:
	var btn: = Button.new()
	btn.name = n;btn.position = pos;btn.size = Vector2(52.0, 48.0)
	btn.text = "";btn.tooltip_text = tip;btn.focus_mode = Control.FOCUS_NONE
	PauseMenu.apply_pvz_stone_button(btn, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	VisualAssets.add_hover_pop(btn, 1.05)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VisualAssets.apply_button_icon(btn, icon_path, 32)
	return btn


static func set_ascension(ui: HeroSelectUI, lv: int, force: bool = false) -> void :
	if ui == null:
		return
	if DifficultyConfig.is_casual(ui.selected_difficulty_id):
		ui.selected_ascension = 0
		return
	var max_unl: int = AscensionConfig.MAX_ASCENSION if (force or UnlockService.bypass_for_test) else MetaProgressionService.get_unlocked_ascension()
	ui.selected_ascension = clampi(lv, 0, max_unl)


static func refresh(ui: HeroSelectUI) -> void :
	if ui != null and DifficultyConfig.is_casual(ui.selected_difficulty_id):
		ui.selected_ascension = 0
