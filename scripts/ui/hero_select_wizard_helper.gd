extends RefCounted
class_name HeroSelectWizardHelper

const GOLD_SEL: = Color(1.0, 0.86, 0.28, 1.0)


static func build_chrome(ui: HeroSelectUI) -> Dictionary:
	ui.header_panel.position = Vector2(348, 8)
	ui.header_panel.size = Vector2(682, 50)
	var title_lbl: = ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.position = Vector2(12, 4); title_lbl.size = Vector2(658, 42)
		title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(22, 26))
	ui.header_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.difficulty_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())

	var s1_bar: = Control.new(); s1_bar.name = "Step1GridHeader"
	s1_bar.position = Vector2(28, 66); s1_bar.size = Vector2(540, 40)
	s1_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	BrainMedalHelper.build_progress_bar(s1_bar)
	ui.add_child(s1_bar)

	# 左栏：2 列 × 5 行流派选择网格（无需滚动）
	ui.heroes_container.columns = 2
	ui.heroes_container.position = Vector2(28, 112)
	ui.heroes_container.size = Vector2(540, 486)
	ui.heroes_container.add_theme_constant_override("h_separation", 12)
	ui.heroes_container.add_theme_constant_override("v_separation", 10)

	# 右栏上方：大字羊皮纸详情
	var detail: = Panel.new(); detail.name = "Step1DetailPanel"
	detail.position = Vector2(584, 66); detail.size = Vector2(668, 460)
	detail.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	ui.add_child(detail)

	# 右栏下方：难度条
	ui.difficulty_panel.position = Vector2(584, 536)
	ui.difficulty_panel.size = Vector2(668, 62)
	_layout_diff_panel(ui, 668.0)

	var s1_btn: = Button.new()
	s1_btn.name = "Step1Pill"; s1_btn.position = Vector2(28, 11); s1_btn.size = Vector2(146, 44)
	s1_btn.text = "一、选大脑"; s1_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	s1_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_button_icon(s1_btn, "res://assets/ui/icon_brain.png", 18)
	s1_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.set_step(1))
	ui.add_child(s1_btn)

	var arrow: = Label.new()
	arrow.text = "→"; arrow.position = Vector2(174, 11); arrow.size = Vector2(22, 44)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 21))
	arrow.add_theme_color_override("font_color", Color(0.95, 0.90, 0.72, 0.95))
	ui.add_child(arrow)

	var s2_btn: = Button.new()
	s2_btn.name = "Step2Pill"; s2_btn.position = Vector2(196, 11); s2_btn.size = Vector2(146, 44)
	s2_btn.text = "二、选植物"; s2_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	s2_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_button_icon(s2_btn, "res://assets/ui/icon_shop.png", 18)
	s2_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.set_step(2))
	ui.add_child(s2_btn)

	var slots: = Panel.new(); slots.name = "StarterSlotsPanel"
	slots.position = Vector2(28, 66); slots.size = Vector2(528, 114)
	slots.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ui.add_child(slots)

	var s2_bar: = Panel.new(); s2_bar.name = "Step2SummaryBar"
	s2_bar.position = Vector2(568, 66); s2_bar.size = Vector2(684, 114)
	s2_bar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(s2_bar)

	var pool: = Panel.new(); pool.name = "StarterPoolPanel"
	pool.position = Vector2(28, 190); pool.size = Vector2(818, 418)
	pool.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(pool)

	var r_bar: = HBoxContainer.new()
	r_bar.position = Vector2(16, 10); r_bar.size = Vector2(786, 32)
	r_bar.add_theme_constant_override("separation", 6)
	pool.add_child(r_bar)

	var scroll: = ScrollContainer.new()
	scroll.position = Vector2(20, 46); scroll.size = Vector2(782, 366)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pool.add_child(scroll)
	if PlatformProfile.is_touch_ui():
		pool.size.y = 430; r_bar.position = Vector2(20, 10); r_bar.size = Vector2(778, 40)
		scroll.position = Vector2(20, 58); scroll.size = Vector2(782, 362)

	var p_grid: = GridContainer.new()
	p_grid.columns = 5
	p_grid.add_theme_constant_override("h_separation", 28)
	p_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(p_grid)
	var gestures := StarterPoolGestureController.new()
	ui.add_child(gestures); gestures.configure(scroll, p_grid, ui._on_add_plant)

	var alm: = Panel.new(); alm.name = "AlmanacPreviewPanel"
	alm.position = Vector2(858, 190); alm.size = Vector2(394, 430 if PlatformProfile.is_touch_ui() else 418)
	alm.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	ui.add_child(alm)

	ui.back_button.position = Vector2(1098, 9)
	ui.back_button.size = Vector2(154, 48)
	ui.back_button.add_theme_font_size_override("font_size", FontStyles.sz(16, 18))
	ui.start_run_button.position = Vector2(974, 614)
	ui.start_run_button.size = Vector2(278, 66)

	return {
		"step1_btn": s1_btn, "step2_btn": s2_btn,
		"detail_panel": detail, "step2_bar": s2_bar,
		"pool_panel": pool, "rarity_bar": r_bar, "pool_grid": p_grid,
		"slots_panel": slots, "almanac_panel": alm,
	}


static func _layout_diff_panel(ui: HeroSelectUI, pw: float) -> void:
	DifficultySelectHelper.sync_entry_bar(ui, pw)


static func apply_responsive_layout(ui: HeroSelectUI) -> void:
	if ui == null or not is_instance_valid(ui):
		return
	var vp := ui.get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm := PlatformProfile.get_safe_margins_viewport(vp)
	var safe_w := vsz.x - float(sm["left"]) - float(sm["right"])
	var extra := clampf(safe_w - 1304.0, 0.0, 180.0) if safe_w > 1340.0 else 0.0
	var off := MobileViewportHelper.compute_centered_stage_offset(vp, 1280.0, 720.0)
	var half_e := roundf(extra * 0.5)
	var right_w := 668.0 + extra
	var s1_hdr := ui.get_node_or_null("Step1GridHeader") as Control
	if s1_hdr != null:
		s1_hdr.position = Vector2(28.0 - half_e, 66.0) + off
	ui.heroes_container.position = Vector2(28.0 - half_e, 112.0) + off
	if ui._detail_panel != null:
		ui._detail_panel.position = Vector2(584.0 - half_e, 66.0) + off
		ui._detail_panel.size = Vector2(right_w, 460.0)
	ui.difficulty_panel.position = Vector2(584.0 - half_e, 536.0) + off
	ui.difficulty_panel.size = Vector2(right_w, 62.0)
	_layout_diff_panel(ui, right_w)
	var mobile_step2 := PlatformProfile.is_touch_ui() and ui.current_step == 2
	var nav_extra := 0.0 if mobile_step2 else half_e
	var seed_btn := ui.get_node_or_null("SeedToggleButton") as Control
	if seed_btn != null:
		seed_btn.position = Vector2(1038.0 + nav_extra, 9.0) + off
	ui.back_button.position = Vector2(1098.0 + nav_extra, 9.0) + off
	ui.back_button.size = Vector2(154.0, 48.0)
	ui.start_run_button.position = (Vector2(858.0, 630.0) if mobile_step2 else Vector2(974.0 + half_e, 614.0)) + off
	ui.start_run_button.size = Vector2(394, 62) if mobile_step2 else Vector2(278, 66)
	var title_lbl := ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(22, 26))
	if ui._step1_btn != null:
		ui._step1_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	if ui._step2_btn != null:
		ui._step2_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	ui.back_button.add_theme_font_size_override("font_size", FontStyles.sz(16, 18))


static func render_step2_bar(bar: Panel, brain_id: String, diff_id: String, selected: Array[String], on_rec: Callable, on_rand_deck: Callable) -> void:
	for c in bar.get_children():
		bar.remove_child(c); c.queue_free()
	var t: = BrainTraitCatalog.get_trait(brain_id)
	var diff_t: = DifficultyConfig.get_tier(diff_id)
	var dr_ml: = Engine.get_main_loop() as SceneTree
	var dr: = dr_ml.root.get_node_or_null("DataRegistry") if dr_ml else null
	var budget: = StarterShopService.get_starter_budget(brain_id, diff_id)
	var spent: = StarterShopService.get_spent_gold(selected, dr)
	var rem: = maxi(0, budget - spent)
	var readiness: = StarterShopService.evaluate_starter_readiness(brain_id, selected, diff_id, dr)

	var ready_go := bool(readiness["can_start"])
	if PlatformProfile.is_touch_ui():
		_render_mobile_budget(bar, budget, rem, selected.size(), ready_go)
		return
	var coin: = TextureRect.new()
	coin.position = Vector2(18, 20 if ready_go else 14); coin.size = Vector2(36, 36)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
	bar.add_child(coin)

	var rem_lbl: = PvzSeedPacketHelper.make_dark_lbl("剩余军费：%dG" % rem, FontStyles.sz(26, 28), GOLD_SEL if rem > 0 else Color(0.76, 0.98, 0.64), HORIZONTAL_ALIGNMENT_LEFT, true)
	rem_lbl.position = Vector2(62, 16 if ready_go else 10); rem_lbl.size = Vector2(408, 38)
	bar.add_child(rem_lbl)

	var sub_l: = PvzSeedPacketHelper.make_dark_lbl(
		"预算 %dG · 已选 %d/%d" % [budget, selected.size(), StarterShopService.MAX_STARTER_PICKS],
		FontStyles.sz(16, 18, 20), FontStyles.INK_DARK_PRIMARY
	)
	sub_l.position = Vector2(62, 60 if ready_go else 50); sub_l.size = Vector2(400, 26); bar.add_child(sub_l)

	if not ready_go:
		var status_l: = PvzSeedPacketHelper.make_dark_lbl(
			"需补齐基础植物",
			FontStyles.sz(16, 18, 20), Color(1.0, 0.72, 0.36),
			HORIZONTAL_ALIGNMENT_LEFT, true
		)
		status_l.position = Vector2(62, 80); status_l.size = Vector2(380, 26); bar.add_child(status_l)

	var rec_btn: = Button.new()
	rec_btn.position = Vector2(486, 12); rec_btn.size = Vector2(182, 42); rec_btn.text = "✨ 推荐配卡"
	rec_btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 17)); rec_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_small_button_style(rec_btn)
	rec_btn.add_theme_color_override("font_color", Color(0.24, 0.13, 0.04))
	rec_btn.add_theme_constant_override("outline_size", 0)
	rec_btn.pressed.connect(on_rec); bar.add_child(rec_btn)

	var rand_btn: = Button.new()
	rand_btn.position = Vector2(486, 60); rand_btn.size = Vector2(182, 42); rand_btn.text = "🎲 随机配卡"
	rand_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16)); rand_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(rand_btn)
	rand_btn.pressed.connect(on_rand_deck); bar.add_child(rand_btn)


static func _render_mobile_budget(bar: Panel, budget: int, rem: int, selected_count: int, ready_go: bool) -> void:
	var coin := TextureRect.new()
	coin.position = Vector2(22, 36 if ready_go else 24); coin.size = Vector2(42, 42)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
	bar.add_child(coin)
	var amount := PvzSeedPacketHelper.make_dark_lbl("剩余军费：%dG" % rem, FontStyles.sz(26, 28), GOLD_SEL if rem > 0 else Color(0.76, 0.98, 0.64), HORIZONTAL_ALIGNMENT_LEFT, true)
	amount.position = Vector2(76, 32 if ready_go else 20); amount.size = Vector2(300, 42)
	bar.add_child(amount)
	if not ready_go:
		var warning := PvzSeedPacketHelper.make_dark_lbl("需补充基础植物", FontStyles.sz(16, 18), Color(1.0, 0.72, 0.36), HORIZONTAL_ALIGNMENT_LEFT, true)
		warning.position = Vector2(76, 65); warning.size = Vector2(300, 26)
		bar.add_child(warning)
	var divider := ColorRect.new()
	divider.color = Color(0.76, 0.54, 0.30, 0.6)
	divider.position = Vector2(390, 20); divider.size = Vector2(2, 74)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(divider)
	var budget_label := PvzSeedPacketHelper.make_dark_lbl("预算 %dG" % budget, FontStyles.sz(16, 18, 20), FontStyles.INK_DARK_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	budget_label.position = Vector2(402, 18); budget_label.size = Vector2(264, 36)
	bar.add_child(budget_label)
	var selected_label := PvzSeedPacketHelper.make_dark_lbl("已选 %d/%d" % [selected_count, StarterShopService.MAX_STARTER_PICKS], FontStyles.sz(16, 18, 20), FontStyles.INK_DARK_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	selected_label.position = Vector2(402, 60); selected_label.size = Vector2(264, 36)
	bar.add_child(selected_label)


static func apply_step_visibility(ui: HeroSelectUI, step: int, ready_go: bool) -> void:
	var is_s1: = (step == 1)
	var s1_hdr: = ui.get_node_or_null("Step1GridHeader") as Control
	if s1_hdr != null: s1_hdr.visible = is_s1
	ui.heroes_container.visible = is_s1
	ui.difficulty_panel.visible = is_s1
	if ui._detail_panel != null: ui._detail_panel.visible = is_s1
	if ui._step2_bar != null: ui._step2_bar.visible = not is_s1
	if ui._pool_panel != null: ui._pool_panel.visible = not is_s1
	if ui._slots_panel != null: ui._slots_panel.visible = not is_s1
	if ui._almanac_panel != null: ui._almanac_panel.visible = not is_s1

	var title_lbl: = ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.text = "战前筹备"

	_style_pill(ui._step1_btn, is_s1)
	_style_pill(ui._step2_btn, not is_s1)

	ui.back_button.text = "返回主菜单" if is_s1 else "← 重选大脑"
	if is_s1:
		ui.start_run_button.disabled = false
		ui.start_run_button.text = "下一步：选植物 →"
		ui.start_run_button.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
	else:
		ui.start_run_button.disabled = not ready_go
		ui.start_run_button.text = "摇滚吧！" if ready_go else "待补齐防线"
		ui.start_run_button.add_theme_font_size_override("font_size", FontStyles.sz(22, 24))
	if ui.is_in_group("mvh_centered"): apply_responsive_layout(ui)


static func _style_pill(btn: Button, active: bool) -> void:
	if btn == null:
		return
	if active:
		VisualAssets.apply_small_button_style(btn)
		btn.add_theme_color_override("font_color", Color(0.22, 0.12, 0.03))
		btn.add_theme_constant_override("outline_size", 0)
	else:
		VisualAssets.apply_stone_button_style(btn)
		btn.add_theme_color_override("font_color", Color(0.90, 0.88, 0.80))
		btn.add_theme_constant_override("outline_size", 2)
