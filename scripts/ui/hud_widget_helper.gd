extends RefCounted
class_name HudWidgetHelper




static func setup_styles(hud: HUD) -> void :
	if hud == null:
		return
	hud.brain_hud_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.2, 0.12, 0.16, 0.88), Color(0.75, 0.44, 0.6, 1.0)))
	hud.lives_panel.add_theme_stylebox_override("panel", _make_lives_frame_style())

	var sh_sb: = StyleBoxFlat.new()
	sh_sb.bg_color = Color(1.0, 0.4, 0.2, 0.22)
	sh_sb.border_color = Color(1.0, 0.45, 0.2, 1.0)
	sh_sb.set_border_width_all(3);sh_sb.set_corner_radius_all(8)
	hud.shovel_border.add_theme_stylebox_override("panel", sh_sb)
	var empty_sb: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		hud.shovel_button.add_theme_stylebox_override(st, empty_sb)
	VisualAssets.add_hover_pop(hud.shovel_button, 1.06)
	PauseMenu.apply_pvz_stone_button(hud.pause_button, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74), true)
	VisualAssets.add_hover_pop(hud.pause_button, 1.05)
	if hud.menu_button != null:
		PauseMenu.apply_pvz_stone_button(hud.menu_button, Color(0.98, 0.96, 0.88), Color(1.0, 0.98, 0.72), true)
		VisualAssets.add_hover_pop(hud.menu_button, 1.05)


static func ensure_feedback_widgets(hud: HUD) -> void :
	if hud == null:
		return
	if hud._toast_label == null:
		hud._toast_label = FeedbackFX.create_toast_label(hud)
	if hud.lives_panel != null and hud.lives_panel.get_node_or_null("HeartIcon") == null:
		var h_ico: = TextureRect.new();h_ico.name = "HeartIcon"
		h_ico.position = Vector2(14, 17);h_ico.size = Vector2(28, 28)
		h_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h_ico.texture = VisualAssets.get_texture("res://assets/ui/icon_heart.png")
		h_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;h_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hud.lives_panel.add_child(h_ico)
	if hud.lives_label != null:
		hud.lives_label.add_theme_font_size_override("font_size", FontStyles.sz(19, 18, 22))
		hud.lives_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.72))
		hud.lives_label.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.06))
		hud.lives_label.add_theme_constant_override("outline_size", 4)
	if hud.lives_panel != null and hud.lives_panel.get_node_or_null("BossThresholdLabel") == null:
		var bt_lbl: Label = Label.new()
		bt_lbl.name = "BossThresholdLabel"
		bt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bt_lbl.position = Vector2(36.0, 38.0)
		bt_lbl.size = Vector2(82.0, 18.0)
		bt_lbl.add_theme_font_size_override("font_size", FontStyles.sz(10, 11, 12))
		bt_lbl.add_theme_color_override("font_outline_color", Color(0.1, 0.04, 0.04))
		bt_lbl.add_theme_constant_override("outline_size", 2)
		hud.lives_panel.add_child(bt_lbl)
	if hud._brain_exp_bar == null:
		hud._brain_exp_bar = ProgressBar.new()
		hud._brain_exp_bar.position = Vector2(10, 44);hud._brain_exp_bar.size = Vector2(138, 13)
		hud._brain_exp_bar.show_percentage = false;hud._brain_exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs: = VisualAssets.make_health_bar_styles(Color(0.95, 0.48, 0.72))
		hud._brain_exp_bar.add_theme_stylebox_override("background", bs["background"])
		hud._brain_exp_bar.add_theme_stylebox_override("fill", bs["fill"])
		hud.brain_hud_panel.add_child(hud._brain_exp_bar)
	if hud._gold_panel == null:
		hud._gold_panel = Panel.new()
		hud._gold_panel.position = Vector2(794, 10);hud._gold_panel.size = Vector2(106, 62)
		hud._gold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._gold_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.16, 0.06, 0.9), Color(0.92, 0.72, 0.18, 1.0)))
		var g_ico: = TextureRect.new();g_ico.position = Vector2(8, 16);g_ico.size = Vector2(28, 28)
		g_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE;g_ico.texture = GoldCoin.get_coin_texture()
		g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hud._gold_panel.add_child(g_ico)
		hud._gold_label = Label.new();hud._gold_label.position = Vector2(36, 12);hud._gold_label.size = Vector2(64, 38)
		hud._gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;hud._gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hud._gold_label.add_theme_font_size_override("font_size", FontStyles.sz(19, 20, 24));hud._gold_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.3))
		hud._gold_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.02, 0.95));hud._gold_label.add_theme_constant_override("outline_size", 3)
		hud._gold_panel.add_child(hud._gold_label);hud.add_child(hud._gold_panel)
		hud._gold_panel.visible = false
		hud._gold_label.text = str(RunData.gold)
	if hud.top_tools_bar == null:
		hud.top_tools_bar = BoxContainer.new()
		hud.top_tools_bar.name = "TopToolsBar"
		hud.top_tools_bar.vertical = not PlatformProfile.is_mobile()
		hud.top_tools_bar.offset_top = 104.0;hud.top_tools_bar.offset_bottom = 229.0
		hud.top_tools_bar.add_theme_constant_override("separation", int(HudLayoutHelper.DESKTOP_TOOL_GAP))
		hud.add_child(hud.top_tools_bar)
	if hud.tactical_bar == null:
		hud.tactical_bar = TacticalHudBar.new()
		hud.tactical_bar.attach_top_bar(hud.top_tools_bar)
		hud.tactical_bar.position = TacticalHudBar.DOCK_POS
		hud.add_child(hud.tactical_bar)
	if hud.terrain_hint_panel == null:
		hud.terrain_hint_panel = TerrainHintPanel.new()
		hud.add_child(hud.terrain_hint_panel)
	if hud.wave_meter == null:
		hud.wave_meter = PvzWaveMeter.new()
		hud.add_child(hud.wave_meter)
	if hud.weather_pill == null: hud.weather_pill = WeatherHudPill.new();hud.add_child(hud.weather_pill)
	if hud.zen_bar == null: hud.zen_bar = ZenToolHudBar.new();hud.add_child(hud.zen_bar)
	if hud.conveyor_bar == null: hud.conveyor_bar = ConveyorBeltBar.new();hud.add_child(hud.conveyor_bar)
	if hud.left_hint_toast == null: hud.left_hint_toast = LeftHintToast.new();hud.add_child(hud.left_hint_toast)
	if hud._minimalist_pill == null:
		hud._minimalist_pill = Panel.new()
		hud._minimalist_pill.name = "MinimalistCapPill"
		hud._minimalist_pill.position = Vector2(800, 10)
		hud._minimalist_pill.size = Vector2(158, 62)
		hud._minimalist_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._minimalist_pill.visible = BrainTraitService.get_active_brain_id() in ["minimalist", "monochrome", "warlord"]
		hud._minimalist_pill.add_theme_stylebox_override("panel", _make_plant_cap_style())
		hud._minimalist_label = Label.new()
		hud._minimalist_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud._minimalist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hud._minimalist_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hud._minimalist_label.add_theme_font_size_override("font_size", FontStyles.sz(13, 19, 22))
		hud._minimalist_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.65))
		hud._minimalist_label.add_theme_constant_override("outline_size", 2)
		hud._minimalist_pill.add_child(hud._minimalist_label)
		hud.add_child(hud._minimalist_pill)
	refresh_minimalist_counter(hud)
	GameSpeedHelper.ensure_speed_button(hud)
	FontStyles.apply_hud_fonts(hud)


static func refresh_minimalist_counter(hud: HUD) -> void :
	if hud == null or hud._minimalist_pill == null or hud._minimalist_label == null:
		return
	var bid: = BrainTraitService.get_active_brain_id()
	if bid == "monochrome":
		var st: = FamilySynergyFx.format_capsule_state(hud.game_manager)
		hud._minimalist_pill.visible = true
		hud._minimalist_pill.size = Vector2(204, 62)
		hud._minimalist_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		hud._minimalist_pill.tooltip_text = str(st["tooltip"])
		var bcol: = st["border"] as Color
		var bg: = Color(0.24, 0.1, 0.08, 0.94) if bool(st["over_limit"]) else Color(0.14, 0.16, 0.1, 0.92)
		hud._minimalist_pill.add_theme_stylebox_override("panel", _make_plant_cap_style(Color(1.08, 0.82, 0.80) if bool(st["over_limit"]) else Color.WHITE))
		hud._minimalist_label.text = str(st["text"])
		hud._minimalist_label.add_theme_font_size_override("font_size", FontStyles.sz(14, 19, 22))
		hud._minimalist_label.add_theme_color_override("font_color", st["color"] as Color)
		place_minimalist_pill(hud)
		return
	if bid == "warlord":
		var ws: = WarlordEconomyHelper.format_hud_capsule(hud.game_manager)
		hud._minimalist_pill.visible = true
		hud._minimalist_pill.size = Vector2(194, 62)
		hud._minimalist_pill.mouse_filter = Control.MOUSE_FILTER_PASS
		hud._minimalist_pill.tooltip_text = str(ws["tooltip"])
		hud._minimalist_pill.add_theme_stylebox_override("panel", _make_plant_cap_style())
		hud._minimalist_label.text = str(ws["text"])
		hud._minimalist_label.add_theme_font_size_override("font_size", FontStyles.sz(14, 19, 22))
		hud._minimalist_label.add_theme_color_override("font_color", ws["color"] as Color)
		place_minimalist_pill(hud)
		return
	var is_mini: = bid == "minimalist"
	hud._minimalist_pill.visible = is_mini
	hud._minimalist_pill.size = Vector2(158, 62)
	hud._minimalist_pill.mouse_filter = Control.MOUSE_FILTER_PASS if is_mini else Control.MOUSE_FILTER_IGNORE
	hud._minimalist_pill.tooltip_text = ""
	if not is_mini:
		return
	var gm: = hud.game_manager
	var count: = MinimalistCombatHelper.get_non_carrier_count(gm)
	var cap: = BrainLevelTraitService.get_minimalist_plant_cap()
	var emp: = MinimalistCombatHelper.get_empty_slots(gm)
	var s_cap: = BrainLevelTraitService.get_minimalist_stack_cap()
	hud._minimalist_label.text = "植物 %d / %d" % [count, cap]
	hud._minimalist_pill.tooltip_text = "空位精锐（%d/6）：暴击+%.1f%% · 攻速+%d%%\n同名叠种上限：✦%d（不占上限）\n暴击爆裂：95px 45%%溅射（最多4敌）" % [emp, float(emp) * 2.5, emp * 3, s_cap]
	var col: = Color(0.72, 1.0, 0.62) if count <= cap - 3 else (Color(1.0, 0.84, 0.34) if count < cap else Color(1.0, 0.4, 0.36))
	hud._minimalist_label.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 22))
	hud._minimalist_label.add_theme_color_override("font_color", col)
	var tint: = Color.WHITE if count <= cap - 3 else (Color(1.08, 0.96, 0.80) if count < cap else Color(1.10, 0.78, 0.76))
	hud._minimalist_pill.add_theme_stylebox_override("panel", _make_plant_cap_style(tint))
	place_minimalist_pill(hud)


static func _make_lives_frame_style() -> StyleBox:
	if ResourceLoader.exists("res://assets/ui/hud_lives_frame.png"):
		return VisualAssets.make_style_texture("res://assets/ui/hud_lives_frame.png", 22, 18, 22, 18, 0, 0, 0, 0)
	return VisualAssets.make_wood_panel_style(Color(0.24, 0.11, 0.11, 0.88), Color(0.66, 0.36, 0.3, 1.0))


static func _make_plant_cap_style(tint: Color = Color.WHITE) -> StyleBox:
	if ResourceLoader.exists("res://assets/ui/hud_plant_cap_frame.png"):
		var sb := VisualAssets.make_style_texture("res://assets/ui/hud_plant_cap_frame.png", 28, 14, 28, 14, 0, 0, 0, 0)
		sb.modulate_color = tint
		return sb
	return VisualAssets.make_wood_panel_style(Color(0.14, 0.16, 0.1, 0.92), Color(0.55, 0.88, 0.45))


static func place_minimalist_pill(hud: HUD) -> void:
	if hud == null or hud._minimalist_pill == null:
		return
	if PlatformProfile.is_mobile():
		apply_mobile_counter_layout(hud)
		return
	var pw: float = hud._minimalist_pill.size.x
	var right_edge: float = hud.weather_pill.position.x - 8.0 if (hud.weather_pill != null and hud.weather_pill.visible) else (hud.lives_panel.offset_left - 10.0 if (hud.lives_panel != null and hud.lives_panel.offset_right > hud.lives_panel.offset_left) else 958.0)
	if hud.lives_panel != null and hud.lives_panel.offset_right > hud.lives_panel.offset_left:
		var lh: float = hud.lives_panel.offset_bottom - hud.lives_panel.offset_top
		hud._minimalist_pill.size.y = lh
		hud._minimalist_pill.position = Vector2(right_edge - pw, hud.lives_panel.offset_top)
	else:
		hud._minimalist_pill.size.y = 62.0
		hud._minimalist_pill.position = Vector2(right_edge - pw, 10.0)


static func apply_mobile_counter_layout(hud: HUD) -> void:
	if not PlatformProfile.is_mobile() or hud._minimalist_pill == null:
		return
	var vp := hud.get_viewport()
	var safe := PlatformProfile.get_safe_margins_viewport(vp)
	var w := maxf(1280.0, vp.get_visible_rect().size.x)
	var ww := 300.0 if BrainTraitService.get_active_brain_id() != "minimalist" else 180.0
	hud._minimalist_pill.size = Vector2(ww, 36.0)
	hud._minimalist_pill.position = Vector2(w - float(safe["right"]) - ww - 8.0, float(safe["top"]) + 144.0)
	hud._minimalist_label.clip_text = true
	hud._minimalist_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	BattleHintLaneHelper.layout(hud)


static func create_plant_cards(hud: HUD, on_card_pressed: Callable) -> void :
	if hud == null:
		return
	for old_c in hud.plant_cards:
		if old_c != null and is_instance_valid(old_c):
			if old_c.get_parent() != null:
				old_c.get_parent().remove_child(old_c)
			old_c.queue_free()
	for box in [hud.plant_cards_container, hud.get_node_or_null("MobileSeedDock/Scroll/CardsVBox")]:
		if box == null:
			continue
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	hud.plant_cards.clear()
	var plant_card_scene: PackedScene = load("res://scenes/ui/plant_card.tscn")
	if plant_card_scene == null:
		return
	var deck_list: = RunData.get_battle_deck()
	if deck_list.is_empty():
		RunData.reset_run()
		deck_list = RunData.get_battle_deck()
	for i in range(deck_list.size()):
		var eff: = RunData.resolve_battle_slot(i)
		var pid: = str(eff.get("plant_id", "peashooter"))
		var card: = plant_card_scene.instantiate() as PlantCard
		card.plant_id = pid
		card.card_pressed.connect(on_card_pressed)
		hud.plant_cards_container.add_child(card)
		hud.plant_cards.append(card)
		var pd: = DataRegistry.get_plant(pid)
		if pd:
			card.set_plant_data(pd, int(eff.get("star", 1)), i, int(eff.get("exp", 0)), eff)
	HudLayoutHelper.apply_top_bar_layout(hud)


static func update_lives_display(hud: HUD, lives: int) -> void:
	if hud == null:
		return
	var rd: Node = hud.get_tree().root.get_node_or_null("RunData") if (hud.is_inside_tree() and hud.get_tree() != null) else null
	var max_hp: int = RunModifierHelper.get_max_lives(rd) if rd != null else maxi(lives, RunModifierHelper.MAX_BASE_LIVES)
	var txt: String = "%d/%d" % [lives, max_hp]
	if hud.lives_label != null:
		hud.lives_label.text = txt
		var fsz: int = FontStyles.sz(14, 16, 18) if txt.length() >= 7 else (FontStyles.sz(16, 19, 21) if txt.length() >= 5 else (FontStyles.sz(22, 25, 28) if PlatformProfile.is_mobile() else FontStyles.sz(19, 18, 22)))
		hud.lives_label.add_theme_font_size_override("font_size", fsz)
	var pen: int = VitalityEconomyService.get_next_boss_penalty(rd)
	var bt_lbl: Label = hud.lives_panel.get_node_or_null("BossThresholdLabel") as Label if hud.lives_panel != null else null
	if bt_lbl != null:
		bt_lbl.text = ("首领-%d可逃" % pen) if lives > pen else ("首领-%d♥" % pen)
		bt_lbl.add_theme_color_override("font_color", Color(0.55, 0.96, 0.62) if lives > pen else Color(1.0, 0.48, 0.46))
	if hud.lives_panel != null:
		hud.lives_panel.tooltip_text = "防线生命 %d/%d · 首领逃生门槛 >%d♥（扣%d♥）" % [lives, max_hp, pen, pen]
