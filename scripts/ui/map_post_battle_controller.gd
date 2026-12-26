extends Node
class_name MapPostBattleController



var _owner_ui: LevelSelectUI = null
var settlement_overlay: BattleSettlementOverlay = null
var level_up_overlay: Control = null
var _lv_title: Label = null
var _lv_cards: HBoxContainer = null


func setup(owner_ui: LevelSelectUI) -> void :
	_owner_ui = owner_ui
	if _owner_ui == null:
		return
	settlement_overlay = BattleSettlementOverlay.new()
	settlement_overlay.settlement_closed.connect(_on_settlement_closed)
	settlement_overlay.act_advance_requested.connect(_on_act_advance_requested)
	_owner_ui.add_child(settlement_overlay)
	_build_level_up_overlay()


func _build_level_up_overlay() -> void :
	level_up_overlay = Control.new()
	level_up_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	level_up_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	level_up_overlay.z_index = 65
	level_up_overlay.visible = false

	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.8)
	level_up_overlay.add_child(dim)

	var panel: = Panel.new()
	panel.position = Vector2(130, 120)
	panel.size = Vector2(1020, 480)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.86, 0.66, 0.24, 1.0)))
	level_up_overlay.add_child(panel)

	_lv_title = Label.new()
	_lv_title.position = Vector2(20, 18)
	_lv_title.size = Vector2(980, 44)
	_lv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lv_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lv_title.add_theme_font_size_override("font_size", 24)
	_lv_title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	panel.add_child(_lv_title)

	_lv_cards = HBoxContainer.new()
	_lv_cards.position = Vector2(30, 76)
	_lv_cards.size = Vector2(960, 326)
	_lv_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_lv_cards.add_theme_constant_override("separation", 18)
	panel.add_child(_lv_cards)

	_owner_ui.add_child(level_up_overlay)


func check_and_open() -> void :
	var st: Dictionary = RunData.last_wave_settlement
	if not st.is_empty() and not bool(st.get("overlay_dismissed", false)) and settlement_overlay != null:
		settlement_overlay.open_settlement(st)
		return
	_check_level_up_popup()


func _on_settlement_closed() -> void :
	Sfx.bgm("map", 0.65, true)
	_refresh_owner_ui()
	_check_level_up_popup()


func _on_act_advance_requested() -> void :
	var prev_act: = RunData.current_act
	EndingRouteService.sync_max_acts(RunData)
	if EndingRouteService.needs_act_choice(prev_act, RunData):
		var slot: = "act3_replace" if prev_act == 2 else "act4_append"
		var chosen: = await EndingCompassOverlay.pick_route(_owner_ui, EndingRouteService.get_pending_choices(prev_act, RunData))
		if chosen != "":
			EndingRouteService.set_chosen_route(RunData, slot, chosen)
	var next_act: = mini(RunData.max_acts, prev_act + 1)
	await SecretSeedChoiceOverlay.try_open_act_upgrade(_owner_ui, RunData)
	await ActTransitionOverlay.play_transition(_owner_ui, prev_act, next_act, func() -> void :
		if RunData.advance_to_next_act():
			RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
		if _owner_ui != null and is_instance_valid(_owner_ui):
			_owner_ui._reload_map_and_ui()
	)


func _check_level_up_popup() -> void :
	if level_up_overlay == null:
		return
	if RunData.pending_level_ups <= 0:
		level_up_overlay.visible = false
		if not RunData.act_boss_pending_advance:
			if SecretSeedVampire.needs_opening_tool_pick(RunData):
				SecretSeedChoiceOverlay.try_open_vampire_tool_pick(_owner_ui, RunData)
			else:
				SpecialtyAwakenHelper.try_open(_owner_ui, func(_sid: String) -> void : _refresh_owner_ui())
		return
	level_up_overlay.visible = true
	_lv_title.text = "大脑进化 Lv.%d ×%d" % [RunData.player_level, RunData.pending_level_ups]
	ShopUIRenderer.render_level_up_cards(self, _lv_cards, _on_chip_picked)
	LevelUpChipHelper.ensure_action_bar(_lv_cards.get_parent(), Vector2(260, 418), 500.0, _on_chip_reroll, _on_chip_skip, true)


func _on_chip_picked(choice: Dictionary, bd_c: Color) -> void :
	LevelUpChipHelper.apply_picked_chip(RunData, choice)
	if _owner_ui != null and is_instance_valid(_owner_ui):
		FeedbackFX.spawn_buff_banner(_owner_ui, "大脑芯片：%s" % str(choice["title"]), str(choice["stat_label"]), bd_c, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
	Sfx.play("shop_buy", 0.04)
	_refresh_owner_ui()
	_check_level_up_popup()


func _on_chip_reroll() -> void :
	if LevelUpChipHelper.try_reroll(RunData):
		Sfx.play("shop_reroll", 0.04);_refresh_owner_ui();_check_level_up_popup()


func _on_chip_skip() -> void :
	var g: = LevelUpChipHelper.skip_chip(RunData)
	if _owner_ui != null and is_instance_valid(_owner_ui):
		FeedbackFX.spawn_buff_banner(_owner_ui, "跳过芯片", "+%dG 补偿" % g, Color(1.0, 0.86, 0.34), VisualAssets.get_texture("res://assets/ui/icon_shop.png"))
	Sfx.play("ui_click", 0.04);_refresh_owner_ui();_check_level_up_popup()


func _refresh_owner_ui() -> void :
	if _owner_ui != null and is_instance_valid(_owner_ui):
		_owner_ui._refresh_status_and_save()
