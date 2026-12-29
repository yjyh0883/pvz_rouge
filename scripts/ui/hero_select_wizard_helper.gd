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
	arrow.name = "StepArrow"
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
	slots.position = Vector2(28, 66); slots.size = Vector2(528, 106)
	slots.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ui.add_child(slots)

	var s2_bar: = Panel.new(); s2_bar.name = "Step2SummaryBar"
	s2_bar.position = Vector2(568, 66); s2_bar.size = Vector2(684, 106)
	s2_bar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(s2_bar)

	var pool: = Panel.new(); pool.name = "StarterPoolPanel"
	pool.position = Vector2(28, 180); pool.size = Vector2(816, 516)
	pool.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(pool)

	var r_bar: = HBoxContainer.new()
	r_bar.position = Vector2(18, 12); r_bar.size = Vector2(780, 40)
	r_bar.add_theme_constant_override("separation", 8)
	pool.add_child(r_bar)

	var scroll: = ScrollContainer.new()
	scroll.position = Vector2(18, 60); scroll.size = Vector2(780, 444)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pool.add_child(scroll)

	var p_grid: = GridContainer.new()
	p_grid.columns = 5
	p_grid.add_theme_constant_override("h_separation", 26)
	p_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(p_grid)
	var gestures := StarterPoolGestureController.new()
	ui.add_child(gestures); gestures.configure(scroll, p_grid, ui._on_add_plant)

	var alm: = Panel.new(); alm.name = "AlmanacPreviewPanel"
	alm.position = Vector2(858, 180); alm.size = Vector2(394, 442)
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
	var x_left := 28.0 - half_e + off.x
	var x_right := 1252.0 + half_e + off.x
	var stage_w := x_right - x_left
	var right_w := stage_w - 556.0
	var is_s1 := ui.current_step == 1

	# Row 1: Unified top navigation bar
	if ui._step1_btn != null:
		ui._step1_btn.position = Vector2(x_left, 11.0 + off.y)
		ui._step1_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	var arrow := ui.get_node_or_null("StepArrow") as Control
	if arrow != null:
		arrow.position = Vector2(x_left + 146.0, 11.0 + off.y)
	if ui._step2_btn != null:
		ui._step2_btn.position = Vector2(x_left + 168.0, 11.0 + off.y)
		ui._step2_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	var seed_btn := ui.get_node_or_null("SeedToggleButton") as Control
	if seed_btn != null:
		seed_btn.position = Vector2(x_right - 214.0, 9.0 + off.y)
	var seed_pop := ui.get_node_or_null("SeedPopover") as Control
	if seed_pop != null:
		seed_pop.position = Vector2(x_right - 338.0, 58.0 + off.y)
	ui.back_button.position = Vector2(x_right - 154.0, 9.0 + off.y)
	ui.back_button.size = Vector2(154.0, 48.0)
	ui.back_button.add_theme_font_size_override("font_size", FontStyles.sz(16, 18))
	var hx := x_left + 322.0
	var h_right := (x_right - 222.0) if is_s1 else (x_right - 162.0)
	ui.header_panel.position = Vector2(hx, 8.0 + off.y)
	ui.header_panel.size = Vector2(maxf(200.0, h_right - hx), 50.0)
	var title_lbl := ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.position = Vector2(12.0, 4.0)
		title_lbl.size = Vector2(ui.header_panel.size.x - 24.0, 42.0)
		title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(22, 26))

	# Step 1 panels
	var s1_hdr := ui.get_node_or_null("Step1GridHeader") as Control
	if s1_hdr != null:
		s1_hdr.position = Vector2(x_left, 66.0 + off.y)
	ui.heroes_container.position = Vector2(x_left, 112.0 + off.y)
	if ui._detail_panel != null:
		ui._detail_panel.position = Vector2(x_left + 556.0, 66.0 + off.y)
		ui._detail_panel.size = Vector2(right_w, 460.0)
	ui.difficulty_panel.position = Vector2(x_left + 556.0, 536.0 + off.y)
	ui.difficulty_panel.size = Vector2(right_w, 62.0)
	_layout_diff_panel(ui, right_w)

	# Step 2 panels (widescreen responsive, flush bottom edge)
	if ui._slots_panel != null:
		ui._slots_panel.position = Vector2(x_left, 66.0 + off.y)
		ui._slots_panel.size = Vector2(528.0, 106.0)
	if ui._step2_bar != null:
		ui._step2_bar.position = Vector2(x_left + 540.0, 66.0 + off.y)
		ui._step2_bar.size = Vector2(stage_w - 540.0, 106.0)
	var alm_w := 418.0 if extra >= 80.0 else 394.0
	var pool_w := stage_w - alm_w - 14.0
	if ui._pool_panel != null:
		ui._pool_panel.position = Vector2(x_left, 180.0 + off.y)
		ui._pool_panel.size = Vector2(pool_w, 516.0)
	if ui._rarity_bar != null:
		ui._rarity_bar.position = Vector2(18.0, 12.0)
		ui._rarity_bar.size = Vector2(pool_w - 36.0, 40.0)
	if ui._pool_grid != null:
		var scroll := ui._pool_grid.get_parent() as Control
		if scroll != null:
			scroll.position = Vector2(18.0, 60.0)
			scroll.size = Vector2(pool_w - 36.0, 444.0)
		var cols := 6 if pool_w >= 930.0 else 5
		ui._pool_grid.columns = cols
		ui._pool_grid.add_theme_constant_override("h_separation", 24 if cols == 6 else 26)
		ui._pool_grid.add_theme_constant_override("v_separation", 12)
	if ui._almanac_panel != null:
		ui._almanac_panel.position = Vector2(x_left + pool_w + 14.0, 180.0 + off.y)
		ui._almanac_panel.size = Vector2(alm_w, 442.0)
	if is_s1:
		ui.start_run_button.position = Vector2(x_right - 278.0, 614.0 + off.y)
		ui.start_run_button.size = Vector2(278.0, 66.0)
	else:
		ui.start_run_button.position = Vector2(x_left + pool_w + 14.0, 632.0 + off.y)
		ui.start_run_button.size = Vector2(alm_w, 64.0)


static func render_step2_bar(bar: Panel, brain_id: String, diff_id: String, selected: Array[String], _on_rec: Callable = Callable(), _on_rand_deck: Callable = Callable()) -> void :
	if bar == null:
		return
	for c in bar.get_children():
		bar.remove_child(c); c.queue_free()
	var dr_ml: = Engine.get_main_loop() as SceneTree
	var dr: = dr_ml.root.get_node_or_null("DataRegistry") if dr_ml else null
	var budget: = StarterShopService.get_starter_budget(brain_id, diff_id)
	var spent: = StarterShopService.get_spent_gold(selected, dr)
	var rem: = maxi(0, budget - spent)
	var ready_go: = bool(StarterShopService.evaluate_starter_readiness(brain_id, selected, diff_id, dr)["can_start"])
	var bw: = bar.size.x if bar.size.x > 400.0 else 684.0

	var coin: = TextureRect.new()
	coin.position = Vector2(20.0, 32.0 if ready_go else 18.0); coin.size = Vector2(42.0, 42.0)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
	bar.add_child(coin)

	var rem_lbl: = PvzSeedPacketHelper.make_dark_lbl("剩余军费：%dG" % rem, FontStyles.sz(26, 28), GOLD_SEL if rem > 0 else Color(0.76, 0.98, 0.64), HORIZONTAL_ALIGNMENT_LEFT, true)
	rem_lbl.position = Vector2(72.0, 30.0 if ready_go else 14.0); rem_lbl.size = Vector2(bw - 248.0, 44.0)
	bar.add_child(rem_lbl)

	if not ready_go:
		var warning: = PvzSeedPacketHelper.make_dark_lbl("需补齐基础植物", FontStyles.sz(16, 18), Color(1.0, 0.72, 0.36), HORIZONTAL_ALIGNMENT_LEFT, true)
		warning.position = Vector2(72.0, 62.0); warning.size = Vector2(bw - 248.0, 28.0)
		bar.add_child(warning)

	var pill: = Panel.new()
	pill.position = Vector2(bw - 160.0, 29.0); pill.size = Vector2(140.0, 48.0)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	var pl: = PvzSeedPacketHelper.make_dark_lbl("已选 %d/%d" % [selected.size(), StarterShopService.MAX_STARTER_PICKS], FontStyles.sz(16, 18, 20), FontStyles.INK_DARK_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER)
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pill.add_child(pl)
	bar.add_child(pill)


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

	var seed_btn: = ui.get_node_or_null("SeedToggleButton") as Control
	if seed_btn != null: seed_btn.visible = is_s1
	var seed_pop: = ui.get_node_or_null("SeedPopover") as Control
	if seed_pop != null and not is_s1: seed_pop.visible = false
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
	apply_responsive_layout(ui)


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
