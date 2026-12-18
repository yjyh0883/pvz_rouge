extends RefCounted
class_name HeroSelectMetaHelper

## 选角界面 P3 扩展装配助手：图鉴/成就按钮、种子框、以及 5 级结构性进阶步进器（控制 hero_select_ui.gd <= 300 行）


static func setup(ui: HeroSelectUI) -> void:
	if ui == null:
		return
	ui.back_button.size.x = 128.0
	ui.summary_panel.position.x = 366.0
	ui.summary_panel.size.x = 620.0

	var alm := Button.new()
	alm.position = Vector2(164.0, 620.0); alm.size = Vector2(94.0, 64.0)
	alm.text = "📖 图鉴"; alm.add_theme_font_size_override("font_size", 17)
	alm.tooltip_text = "查看植物与僵尸图鉴及玩法速查"
	VisualAssets.apply_stone_button_style(alm); VisualAssets.add_hover_pop(alm, 1.05)
	alm.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.add_child(PlantAlmanacOverlay.new()))
	ui.add_child(alm)

	var guide_btn := Button.new()
	guide_btn.name = "CoreGuideButton"
	guide_btn.position = Vector2(264.0, 620.0); guide_btn.size = Vector2(94.0, 64.0)
	guide_btn.text = "❓ 速查"; guide_btn.add_theme_font_size_override("font_size", 17)
	guide_btn.tooltip_text = "打开 1 页核心玩法与快捷键速查卡"
	VisualAssets.apply_stone_button_style(guide_btn); VisualAssets.add_hover_pop(guide_btn, 1.05)
	guide_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); CoreGuideOverlay.open(ui))
	ui.add_child(guide_btn)

	var ach := Button.new()
	ach.name = "AchievementsButton"
	ach.position = Vector2(28.0, 14.0); ach.size = Vector2(182.0, 44.0)
	ach.text = "📋 成就 / 印章"; ach.add_theme_font_size_override("font_size", 15)
	VisualAssets.apply_stone_button_style(ach); VisualAssets.add_hover_pop(ach, 1.04)
	ach.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); AchievementsOverlay.open(ui))
	ui.add_child(ach)

	var si := LineEdit.new()
	si.name = "SeedInput"
	si.position = Vector2(1070.0, 14.0); si.size = Vector2(182.0, 44.0)
	si.placeholder_text = "种子(留空随机)"; si.max_length = 16; si.alignment = HORIZONTAL_ALIGNMENT_CENTER
	si.add_theme_font_size_override("font_size", 14)
	si.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68))
	si.add_theme_color_override("font_placeholder_color", Color(0.75, 0.72, 0.60, 0.85))
	si.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.05, 0.94), Color(0.68, 0.50, 0.22, 1.0)))
	si.add_theme_stylebox_override("focus", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.07, 0.98), Color(1.0, 0.88, 0.30, 1.0)))
	si.tooltip_text = "输入数字或字母指定本局随机种子（留空则自动生成）"
	si.text_changed.connect(func(_t: String) -> void:
		if ui.draft_mode:
			ui._draft_reroll_n = 0; ui._rebuild_draft(true); ui._refresh_selection()
	)
	ui.add_child(si)
	ui._seed_input = si

	_build_ascension_bar(ui)


static func _build_ascension_bar(ui: HeroSelectUI) -> void:
	ui.diff_desc_label.offset_left = 570.0
	ui.diff_desc_label.offset_right = 918.0
	ui.diff_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	var bar := HBoxContainer.new()
	bar.name = "AscensionBar"
	bar.position = Vector2(926.0, 7.0); bar.size = Vector2(286.0, 34.0)
	bar.add_theme_constant_override("separation", 4)
	ui.difficulty_panel.add_child(bar)

	var prev := Button.new(); prev.name = "AscPrevBtn"; prev.custom_minimum_size = Vector2(32, 34); prev.text = "◀"
	prev.add_theme_font_size_override("font_size", 14); VisualAssets.apply_stone_button_style(prev)
	prev.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_ascension(ui, ui.selected_ascension - 1, false))
	bar.add_child(prev)

	var mid := Button.new(); mid.name = "AscLevelBtn"; mid.custom_minimum_size = Vector2(212, 34); mid.text = "进阶 A0/5 · 标准"
	mid.add_theme_font_size_override("font_size", 13); VisualAssets.apply_stone_button_style(mid)
	bar.add_child(mid)

	var nxt := Button.new(); nxt.name = "AscNextBtn"; nxt.custom_minimum_size = Vector2(32, 34); nxt.text = "▶"
	nxt.add_theme_font_size_override("font_size", 14); VisualAssets.apply_stone_button_style(nxt)
	nxt.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_ascension(ui, ui.selected_ascension + 1, false))
	bar.add_child(nxt)

	ui.set_meta("_asc_prev", prev)
	ui.set_meta("_asc_mid", mid)
	ui.set_meta("_asc_next", nxt)
	refresh(ui)


static func set_ascension(ui: HeroSelectUI, lv: int, force: bool = false) -> void:
	if ui == null:
		return
	var cap := AscensionConfig.MAX_ASCENSION if force else MetaProgressionService.get_unlocked_ascension()
	ui.selected_ascension = clampi(lv, 0, cap)
	refresh(ui)


static func refresh(ui: HeroSelectUI) -> void:
	if ui == null or not ui.has_meta("_asc_mid"):
		return
	var max_unl := MetaProgressionService.get_unlocked_ascension()
	var prev := ui.get_meta("_asc_prev") as Button
	var mid := ui.get_meta("_asc_mid") as Button
	var nxt := ui.get_meta("_asc_next") as Button
	var lv := ui.selected_ascension
	var short_tag := "标准" if lv <= 0 else str(AscensionConfig.get_tier(lv).get("short", "进阶"))
	mid.text = "进阶 A%d/%d · %s" % [lv, AscensionConfig.MAX_ASCENSION, short_tag]
	var lock_tip := "\n（当前最高已解锁 A%d；通关当前最高进阶后解锁下一级）" % max_unl
	mid.tooltip_text = AscensionConfig.format_summary(lv) + lock_tip
	prev.disabled = (lv <= 0)
	nxt.disabled = (lv >= max_unl)
	nxt.tooltip_text = ("通关 A%d 后解锁 A%d" % [max_unl, max_unl + 1]) if max_unl < AscensionConfig.MAX_ASCENSION else "已解锁全部进阶"
