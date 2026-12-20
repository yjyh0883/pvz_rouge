extends RefCounted
class_name HeroSelectWizardHelper

## 选卡两步向导（第一步挑选大脑 / 第二步经典上卡槽+左木盘+右图鉴）装配助手

const GOLD_SEL := Color(1.0, 0.86, 0.28, 1.0)


static func build_chrome(ui: HeroSelectUI) -> Dictionary:
	# Recenter HeaderPanel cleanly between left step pills and right 4 icon buttons
	ui.header_panel.position = Vector2(340, 8)
	ui.header_panel.size = Vector2(600, 50)
	var title_lbl := ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.position = Vector2(12, 4); title_lbl.size = Vector2(576, 42)
	ui.header_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.difficulty_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())

	# Compact Step 1 grid & parchment detail panel
	ui.heroes_container.position = Vector2(28, 66)
	ui.heroes_container.size = Vector2(1224, 154)
	ui.difficulty_panel.position = Vector2(28, 528)
	ui.difficulty_panel.size = Vector2(1224, 66)

	var s1_btn := Button.new()
	s1_btn.name = "Step1Pill"; s1_btn.position = Vector2(28, 14); s1_btn.size = Vector2(134, 38)
	s1_btn.text = "一、选大脑"; s1_btn.add_theme_font_size_override("font_size", 14)
	s1_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_button_icon(s1_btn, "res://assets/ui/icon_brain.png", 18)
	s1_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.set_step(1))
	ui.add_child(s1_btn)

	var arrow := Label.new()
	arrow.text = "→"; arrow.position = Vector2(164, 14); arrow.size = Vector2(20, 38)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.add_theme_font_size_override("font_size", 16)
	arrow.add_theme_color_override("font_color", Color(0.92, 0.86, 0.68, 0.90))
	ui.add_child(arrow)

	var s2_btn := Button.new()
	s2_btn.name = "Step2Pill"; s2_btn.position = Vector2(186, 14); s2_btn.size = Vector2(134, 38)
	s2_btn.text = "二、选植物"; s2_btn.add_theme_font_size_override("font_size", 14)
	s2_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_button_icon(s2_btn, "res://assets/ui/icon_shop.png", 18)
	s2_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ui.set_step(2))
	ui.add_child(s2_btn)

	# Step 1 Almanac Parchment Detail Panel
	var detail := Panel.new(); detail.name = "Step1DetailPanel"
	detail.position = Vector2(28, 232); detail.size = Vector2(1224, 286)
	detail.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	ui.add_child(detail)

	# Step 2 TOP-LEFT: Classic PvZ1 Seed Bank (5 tight left-aligned slots)
	var slots := Panel.new(); slots.name = "StarterSlotsPanel"
	slots.position = Vector2(28, 66); slots.size = Vector2(528, 114)
	slots.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	ui.add_child(slots)

	# Step 2 TOP-RIGHT: Dave's Gold Purse summary panel
	var s2_bar := Panel.new(); s2_bar.name = "Step2SummaryBar"
	s2_bar.position = Vector2(568, 66); s2_bar.size = Vector2(684, 114)
	s2_bar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(s2_bar)

	# Step 2 BOTTOM-LEFT: Warm Oak 5×3 Vertical Seed Packet Chooser (ZERO scrollbar in draft mode!)
	var pool := Panel.new(); pool.name = "StarterPoolPanel"
	pool.position = Vector2(28, 190); pool.size = Vector2(818, 418)
	pool.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	ui.add_child(pool)

	var r_bar := HBoxContainer.new()
	r_bar.position = Vector2(16, 10); r_bar.size = Vector2(786, 30)
	r_bar.add_theme_constant_override("separation", 6)
	pool.add_child(r_bar)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 46); scroll.size = Vector2(776, 362)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pool.add_child(scroll)

	var p_grid := GridContainer.new()
	p_grid.columns = 5
	p_grid.add_theme_constant_override("h_separation", 64)
	p_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(p_grid)

	# Step 2 BOTTOM-RIGHT: Always-visible PvZ1 Almanac Parchment Detail Panel
	var alm := Panel.new(); alm.name = "AlmanacPreviewPanel"
	alm.position = Vector2(858, 190); alm.size = Vector2(394, 418)
	alm.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	ui.add_child(alm)

	var q_btn := Button.new(); q_btn.name = "QuickStartButton"
	q_btn.position = Vector2(796, 620); q_btn.size = Vector2(180, 62)
	q_btn.text = "快速出战"; q_btn.add_theme_font_size_override("font_size", 18)
	q_btn.tooltip_text = "沿用当前大脑与推荐/上次配置直接开局"
	q_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(q_btn); VisualAssets.add_hover_pop(q_btn, 1.04)
	q_btn.pressed.connect(ui._on_quick_start_pressed)
	ui.add_child(q_btn)

	return {
		"step1_btn": s1_btn, "step2_btn": s2_btn,
		"detail_panel": detail, "step2_bar": s2_bar,
		"pool_panel": pool, "rarity_bar": r_bar, "pool_grid": p_grid,
		"slots_panel": slots, "almanac_panel": alm, "quick_start_btn": q_btn,
	}


static func render_step2_bar(bar: Panel, brain_id: String, diff_id: String, selected: Array[String], on_rec: Callable, on_rand_deck: Callable) -> void:
	for c in bar.get_children():
		bar.remove_child(c); c.queue_free()
	var t := BrainTraitCatalog.get_trait(brain_id)
	var diff_t := DifficultyConfig.get_tier(diff_id)
	var dr_ml := Engine.get_main_loop() as SceneTree
	var dr := dr_ml.root.get_node_or_null("DataRegistry") if dr_ml else null
	var budget := StarterShopService.get_starter_budget(brain_id, diff_id)
	var spent := StarterShopService.get_spent_gold(selected, dr)
	var rem := maxi(0, budget - spent)
	var readiness := StarterShopService.evaluate_starter_readiness(brain_id, selected, diff_id, dr)

	# Dave's Gold Purse row
	var coin := TextureRect.new()
	coin.position = Vector2(16, 14); coin.size = Vector2(36, 36)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
	bar.add_child(coin)

	var rem_lbl := Label.new()
	rem_lbl.position = Vector2(58, 10); rem_lbl.size = Vector2(380, 32)
	rem_lbl.text = "剩余军费：%dG" % rem
	rem_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rem_lbl.add_theme_font_size_override("font_size", 20)
	rem_lbl.add_theme_color_override("font_color", GOLD_SEL if rem > 0 else Color(0.76, 0.98, 0.64))
	rem_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.02))
	rem_lbl.add_theme_constant_override("outline_size", 2)
	bar.add_child(rem_lbl)

	var b_name := str(t.get("name", "")).replace("大脑", "")
	var sub_l := PvzSeedPacketHelper.make_ink_lbl(
		"总额 %dG · %s · %s" % [budget, b_name, str(diff_t.get("name", "标准"))],
		13, Color(0.92, 0.86, 0.72)
	)
	sub_l.position = Vector2(58, 42); sub_l.size = Vector2(380, 20); bar.add_child(sub_l)

	var status_l := PvzSeedPacketHelper.make_ink_lbl(
		"%s · 余费 100%% 带入第1关" % ("已就绪" if bool(readiness["can_start"]) else "待补齐防线"),
		13, Color(0.68, 0.98, 0.58) if bool(readiness["can_start"]) else Color(1.0, 0.68, 0.44)
	)
	status_l.position = Vector2(18, 72); status_l.size = Vector2(420, 26); bar.add_child(status_l)

	var rec_btn := Button.new()
	rec_btn.position = Vector2(486, 14); rec_btn.size = Vector2(182, 40); rec_btn.text = "✨ 推荐配卡"
	rec_btn.add_theme_font_size_override("font_size", 14); rec_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_small_button_style(rec_btn)
	rec_btn.pressed.connect(on_rec); bar.add_child(rec_btn)

	var rand_btn := Button.new()
	rand_btn.position = Vector2(486, 60); rand_btn.size = Vector2(182, 40); rand_btn.text = "🎲 随机配卡"
	rand_btn.add_theme_font_size_override("font_size", 14); rand_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(rand_btn)
	rand_btn.pressed.connect(on_rand_deck); bar.add_child(rand_btn)


static func apply_step_visibility(ui: HeroSelectUI, step: int, ready_go: bool) -> void:
	var is_s1 := (step == 1)
	ui.heroes_container.visible = is_s1
	ui.difficulty_panel.visible = is_s1
	if ui._detail_panel != null: ui._detail_panel.visible = is_s1
	if ui._quick_start_btn != null:
		ui._quick_start_btn.visible = is_s1
		ui._quick_start_btn.disabled = not ready_go
	if ui._step2_bar != null: ui._step2_bar.visible = not is_s1
	if ui._pool_panel != null: ui._pool_panel.visible = not is_s1
	if ui._slots_panel != null: ui._slots_panel.visible = not is_s1
	if ui._almanac_panel != null: ui._almanac_panel.visible = not is_s1

	var title_lbl := ui.header_panel.get_node_or_null("TitleLabel") as Label
	if title_lbl != null:
		title_lbl.text = "第一步 · 挑选大脑" if is_s1 else "第二步 · 战前选种"

	_style_pill(ui._step1_btn, is_s1)
	_style_pill(ui._step2_btn, not is_s1)

	ui.back_button.text = "返回主菜单" if is_s1 else "← 重选大脑"
	if is_s1:
		ui.start_run_button.disabled = false
		ui.start_run_button.text = "下一步：选植物 →"
	else:
		ui.start_run_button.disabled = not ready_go
		ui.start_run_button.text = "摇滚吧！（开始出战）" if ready_go else "待补齐防线"


static func _style_pill(btn: Button, active: bool) -> void:
	if btn == null:
		return
	if active:
		VisualAssets.apply_small_button_style(btn)
		btn.add_theme_color_override("font_color", GOLD_SEL)
	else:
		VisualAssets.apply_stone_button_style(btn)
		btn.add_theme_color_override("font_color", Color(0.84, 0.84, 0.78))
