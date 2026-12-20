extends RefCounted
class_name HeroSelectMetaHelper

## 选角界面顶栏辅助：成就/图鉴/速查/折叠种子弹窗按钮（控制 hero_select_ui.gd <= 300 行）


static func setup(ui: HeroSelectUI) -> void:
	if ui == null:
		return

	var ach := _make_top_icon_btn("AchievementsButton", Vector2(1056.0, 14.0), "res://assets/ui/ui_achievements.png", "成就与印章")
	ach.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); AchievementsOverlay.open(ui))
	ui.add_child(ach)

	var alm := _make_top_icon_btn("AlmanacButton", Vector2(1106.0, 14.0), "res://assets/ui/ui_almanac.png", "图鉴")
	alm.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.add_child(PlantAlmanacOverlay.new()))
	ui.add_child(alm)

	var guide_btn := _make_top_icon_btn("CoreGuideButton", Vector2(1156.0, 14.0), "res://assets/ui/ui_guide.png", "核心玩法")
	guide_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); CoreGuideOverlay.open(ui))
	ui.add_child(guide_btn)

	var seed_btn := _make_top_icon_btn("SeedToggleButton", Vector2(1206.0, 14.0), "res://assets/ui/ui_challenge.png", "设置本局随机种子")
	ui.add_child(seed_btn)

	var pop := Panel.new()
	pop.name = "SeedPopover"
	pop.position = Vector2(968.0, 58.0); pop.size = Vector2(282.0, 92.0)
	pop.visible = false; pop.z_index = 40
	pop.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(pop)

	var pl := PvzSeedPacketHelper.make_ink_lbl("本局种子码（留空随机）", 12, Color(1.0, 0.94, 0.72))
	pl.position = Vector2(14, 8); pl.size = Vector2(254, 18); pop.add_child(pl)

	var si := LineEdit.new()
	si.name = "SeedInput"
	si.position = Vector2(14, 30); si.size = Vector2(254, 32)
	si.placeholder_text = "输入种子码..."; si.max_length = 16; si.alignment = HORIZONTAL_ALIGNMENT_CENTER
	si.add_theme_font_size_override("font_size", 14)
	si.add_theme_color_override("font_color", Color(0.23, 0.14, 0.07))
	si.add_theme_color_override("font_placeholder_color", Color(0.48, 0.38, 0.28, 0.85))
	si.add_theme_stylebox_override("normal", PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.PARCHMENT_BG, Color(0.56, 0.42, 0.24), 1, 5))
	si.add_theme_stylebox_override("focus", PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.98, 0.90), PvzSeedPacketHelper.GOLD_RIM, 2, 5))
	si.text_changed.connect(func(_t: String) -> void:
		if ui.draft_mode:
			ui._draft_reroll_n = 0; ui._rebuild_draft(true); ui._refresh_selection()
	)
	pop.add_child(si)
	ui._seed_input = si

	var clr_btn := Button.new()
	clr_btn.position = Vector2(14, 64); clr_btn.size = Vector2(118, 22); clr_btn.text = "清空"
	clr_btn.add_theme_font_size_override("font_size", 11); VisualAssets.apply_stone_button_style(clr_btn)
	clr_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); si.text = "")
	pop.add_child(clr_btn)

	var ok_btn := Button.new()
	ok_btn.position = Vector2(150, 64); ok_btn.size = Vector2(118, 22); ok_btn.text = "完成"
	ok_btn.add_theme_font_size_override("font_size", 11); VisualAssets.apply_small_button_style(ok_btn)
	ok_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); pop.visible = false)
	pop.add_child(ok_btn)

	seed_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		pop.visible = not pop.visible
	)

	ui.selected_ascension = 0
	ui.diff_desc_label.offset_left = 574.0
	ui.diff_desc_label.offset_right = 1200.0
	ui.diff_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func _make_top_icon_btn(n: String, pos: Vector2, icon_path: String, tip: String) -> Button:
	var btn := Button.new()
	btn.name = n; btn.position = pos; btn.size = Vector2(44.0, 38.0)
	btn.text = ""; btn.tooltip_text = tip; btn.focus_mode = Control.FOCUS_NONE
	PauseMenu.apply_pvz_stone_button(btn, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	VisualAssets.add_hover_pop(btn, 1.05)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VisualAssets.apply_button_icon(btn, icon_path, 24)
	return btn


static func set_ascension(ui: HeroSelectUI, _lv: int, _force: bool = false) -> void:
	if ui != null:
		ui.selected_ascension = 0


static func refresh(ui: HeroSelectUI) -> void:
	if ui != null:
		ui.selected_ascension = 0
