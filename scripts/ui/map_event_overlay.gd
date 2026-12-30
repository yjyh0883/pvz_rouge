extends Control
class_name MapEventOverlay
const EventTier2PickerHelper = preload("res://scripts/ui/event_tier2_picker_helper.gd")



signal event_resolved()

var _telemetry_choice: Dictionary = {}
var _current_event: Dictionary = {}
var _panel: Panel
var _title_lbl: Label
var _icon_rect: TextureRect
var _gold_lbl: Label
var _desc_lbl: Label
var _choices_box: VBoxContainer
var _result_lbl: Label
var _result_scroll: ScrollContainer
var _lv_title: Label
var _lv_grid: HBoxContainer
var _done_btn: Button
var _custom_host: Control
var active_interactive_view: Control = null
var _ui_built: bool = false


func _ready() -> void :
	visible = false
	_ensure_ui()


func _ensure_ui() -> void :
	if _ui_built:
		return
	_ui_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.025, 0.02, 0.86)
	add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(240, 84);_panel.size = Vector2(800, 552)
	add_child(_panel)
	MobileViewportHelper.attach_centered_layout(self)

	_icon_rect = TextureRect.new()
	_icon_rect.position = Vector2(28, 22);_icon_rect.size = Vector2(68, 68)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_panel.add_child(_icon_rect)

	_title_lbl = _make_lbl("", 26, Color(0.32, 0.16, 0.04))
	_title_lbl.position = Vector2(110, 20);_title_lbl.size = Vector2(430, 36)
	_panel.add_child(_title_lbl)

	_gold_lbl = _make_lbl("", 16, Color(1.0, 0.92, 0.34))
	_gold_lbl.visible = false
	_panel.add_child(_gold_lbl)

	_desc_lbl = _make_lbl("", 15, FontStyles.INK_PARCHMENT_MUTED, true)
	_desc_lbl.visible = false
	_panel.add_child(_desc_lbl)

	_choices_box = VBoxContainer.new()
	var cs := ScrollContainer.new();cs.position = Vector2(30, 140);cs.size = Vector2(740, 374);cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;_panel.add_child(cs);TouchScrollGestureController.attach(cs)
	_choices_box.add_theme_constant_override("separation", 14)
	_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL;cs.add_child(_choices_box); _choices_box.visibility_changed.connect(func() -> void: cs.visible = _choices_box.visible)

	_custom_host = Control.new()
	_custom_host.position = Vector2(30, 126);_custom_host.size = Vector2(740, 404)
	_custom_host.visible = false
	_panel.add_child(_custom_host)

	_result_lbl = _make_lbl("", 18, Color(0.75, 1.0, 0.68), true)
	_result_lbl.position = Vector2(36, 148);_result_lbl.size = Vector2(728, 92)
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_scroll = FontStyles.reading_scroll(_panel, _result_lbl, Vector2(36, 148), Vector2(728, 92));_result_lbl.visibility_changed.connect(func() -> void: _result_scroll.visible = _result_lbl.visible)

	_lv_title = _make_lbl("", 18, Color(1.0, 0.88, 0.3))
	_lv_title.position = Vector2(36, 240);_lv_title.size = Vector2(728, 30)
	_lv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_lv_title)

	_lv_grid = HBoxContainer.new()
	_lv_grid.position = Vector2(30, 276);_lv_grid.size = Vector2(740, 194)
	_lv_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	_lv_grid.add_theme_constant_override("separation", 12)
	_panel.add_child(_lv_grid)

	_done_btn = Button.new()
	_done_btn.position = Vector2(270, 482);_done_btn.size = Vector2(260, 48)
	_done_btn.text = "继续规划路线"
	_done_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
	VisualAssets.apply_cta_button_style(_done_btn)
	VisualAssets.add_hover_pop(_done_btn, 1.04)
	_done_btn.pressed.connect( func() -> void :
		visible = false
		event_resolved.emit()
	)
	_panel.add_child(_done_btn)
	MapEventStyleHelper.apply_event_panel_theme(_panel, _title_lbl, _desc_lbl, _gold_lbl, _result_lbl, _lv_title)
	MapEventStyleHelper.ensure_dave_and_deck_btn(_panel, self)


func open_event(event_data: Dictionary) -> void :
	_ensure_ui()
	_telemetry_choice = {}
	RunTelemetryService.present(RunData, "event", event_data.get("choices", []), {"event_id": event_data.get("id", "")})
	_current_event = event_data
	visible = true
	MapEventStyleHelper.set_header_title(_title_lbl, str(event_data.get("title", "神秘奇遇")), false)
	_desc_lbl.text = ""
	_desc_lbl.visible = false
	_icon_rect.texture = VisualAssets.get_texture(str(event_data.get("icon_path", "res://assets/ui/icon_gift.png")))

	_choices_box.visible = false
	_custom_host.visible = false
	active_interactive_view = null
	for cc in _custom_host.get_children():
		cc.queue_free()
	_result_lbl.visible = false
	MapEventStyleHelper.hide_outcome_card(_panel)
	_lv_title.visible = false
	_lv_grid.visible = false
	_done_btn.visible = false
	for c in _choices_box.get_children():
		c.queue_free()

	var ikind: = str(event_data.get("interactive_kind", ""))
	if ikind in ["slot_machine", "vase_breaker"]:
		_custom_host.visible = true
		var view: Control = SlotMachineEventView.new() if ikind == "slot_machine" else VaseBreakerEventView.new()
		view.size = _custom_host.size
		_custom_host.add_child(view)
		active_interactive_view = view
		view.connect("gold_updated", func() -> void :
			if _gold_lbl: _gold_lbl.text = "%dG" % RunData.gold
		)
		view.connect("finished", _on_interactive_finished)
		return
	_choices_box.visible = true

	var choices: Array = event_data.get("choices", [])
	var compact: bool = choices.size() >= 4
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var g_cost: = EventPlantPickerHelper.get_min_pod_upgrade_cost(RunData.deck) if bool(ch.get("tiered_cost", false)) else int(ch.get("gold_cost", 0))
		var can_pay: = g_cost <= 0 or RunData.can_afford_gold(g_cost)
		var is_dis: = bool(ch.get("disabled", false))
		var btn := MapEventStyleHelper.build_choice_card(ch, can_pay, is_dis, compact, _on_choice_picked.bind(i))
		_choices_box.add_child(btn)


func _on_choice_picked(idx: int) -> void :
	var choices: Array = _current_event.get("choices", [])
	if idx >= 0 and idx < choices.size():
		var ch: = choices[idx] as Dictionary
		_telemetry_choice = ch
		var c_desc := MapEventStyleHelper.get_choice_desc(ch)
		if c_desc != "": MapEventStyleHelper.set_header_title(_title_lbl, c_desc, true)
		var etype: = str(ch.get("effect_type", ""))
		if etype == "inherit_card":
			_choices_box.visible = false
			CardInheritModal.open(self, RunData, func(summary: String) -> void: RunTimeService.apply_rest(RunData, etype); _show_outcome_summary(summary), func() -> void: MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false); _choices_box.visible = true)
			return
		if etype == "launch_minigame":
			MinigameCatalog.set_active_minigame(RunData, str(ch.get("minigame_id", "wallnut_bowling")), RunData.current_act)
			RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
			get_tree().change_scene_to_file("res://scenes/game.tscn")
			return
		if etype == "launch_frozen_lake":
			FrozenLakeDirector.start_event_battle(RunData, RunData.current_act)
			RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
			get_tree().change_scene_to_file("res://scenes/game.tscn")
			return
		var is_tiered: = bool(ch.get("tiered_cost", false))
		var g_cost: = EventPlantPickerHelper.get_min_pod_upgrade_cost(RunData.deck) if is_tiered else int(ch.get("gold_cost", 0))
		if etype == "buy_tier2_card_pick" and RunData.can_afford_gold(g_cost):
			_choices_box.visible = false;_custom_host.visible = true
			var picks: = MapEventChainHelper.roll_tier2_card_choices(RunData, RunRngService.next_for_run(RunData, "event_black_market_pick"))
			EventTier2PickerHelper.show_picker(_custom_host, picks, g_cost, func(summary: String) -> void :
				_custom_host.visible = false;_show_outcome_summary(summary)
			, func() -> void :
				_custom_host.visible = false;MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false);_choices_box.visible = true
			)
			return
		if etype == "inscribe_plant_pick" and not RunData.deck.is_empty():
			_choices_box.visible = false;_custom_host.visible = true
			EventPlantPickerHelper.show_inscription_picker(_custom_host, "基因铭文铁砧 · 选择 1 条铭文", g_cost, func(sum_txt: String) -> void :
				_custom_host.visible = false;_show_outcome_summary(sum_txt)
			, func() -> void :
				_custom_host.visible = false;MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false);_choices_box.visible = true
			)
			return
		if etype == "blood_evolve_plant" and EventPlantPickerHelper.has_non_max_plant(RunData.deck) and RunData.run_lives >= int(ch.get("life_cost", 4)) + 1:
			_choices_box.visible = false;_custom_host.visible = true
			EventPlantPickerHelper.show_plant_picker(_custom_host, "血契进化 · 消耗 %d♥ 选择升 1 阶植物" % int(ch.get("life_cost", 4)), "upgrade_plant_tier_pick", 1, func(slot_idx: int) -> void :
				_custom_host.visible = false
				var b_res: Dictionary = BloodEventHelper.apply_choice(RunData, ch, null, slot_idx)
				Sfx.play("plant_grow", 0.04, -2.0)
				_show_outcome_summary(str(b_res.get("summary", "血契进化完成。")))
			, func() -> void :
				_custom_host.visible = false;MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false);_choices_box.visible = true
			)
			return
		if etype == "chain_seed_bloom" and EventPlantPickerHelper.has_non_max_plant(RunData.deck):
			_choices_box.visible = false;_custom_host.visible = true
			EventPlantPickerHelper.show_plant_picker(_custom_host, "传奇古种盛放 · 选择 +2 经验植物：", "grant_plant_exp_pick", 2, func(slot_idx: int) -> void :
				_custom_host.visible = false
				var res: = MapEventChainHelper.apply_seed_bloom(RunData, slot_idx)
				_show_outcome_summary(str(res.get("summary", "古种盛放！")))
			, func() -> void :
				_custom_host.visible = false;MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false);_choices_box.visible = true
			)
			return
		if etype in ["grant_plant_exp_pick", "upgrade_plant_tier_pick"] and EventPlantPickerHelper.has_non_max_plant(RunData.deck) and RunData.can_afford_gold(g_cost):
			var amt: = int(ch.get("exp_amount", 2))
			var hdr: = ("选择强化植物 · +%d 经验" % amt) if etype == "grant_plant_exp_pick" else ("选择升阶植物 · 35/60/95G" if is_tiered else ("选择升阶植物 · %dG" % g_cost))
			_choices_box.visible = false
			_custom_host.visible = true
			EventPlantPickerHelper.show_plant_picker(_custom_host, hdr, etype, amt, func(slot_idx: int) -> void :
				_custom_host.visible = false
				var pay: = -1 if is_tiered else g_cost
				var res: = MapEventService.apply_plant_pick(RunData, etype, slot_idx, amt, pay, null, bool(ch.get("rarity_exp_bonus", false)))
				if _current_event.get("id") == CampRestService.EVENT_ID and bool(res.get("ok", false)): RunTimeService.apply_rest(RunData, etype)
				Sfx.play("plant_grow", 0.04, -2.0)
				_show_outcome_summary(str(res.get("summary", "培养完成。")))
			, func() -> void :
				_custom_host.visible = false;MapEventStyleHelper.set_header_title(_title_lbl, str(_current_event.get("title", "神秘奇遇")), false);_choices_box.visible = true
			, is_tiered, bool(ch.get("rarity_exp_bonus", false)))
			return
	var res: = MapEventService.apply_choice(RunData, _current_event, idx)
	_show_outcome_summary(str(res.get("summary", "探索完成。")))


func _on_interactive_finished(sum_txt: String) -> void :
	_custom_host.visible = false
	active_interactive_view = null
	_show_outcome_summary(sum_txt)


func _show_outcome_summary(sum_txt: String) -> void :
	RunTelemetryService.choose(RunData, "event", "resolve", _telemetry_choice)
	RunTelemetryService.record(RunData, "event_outcome", {"event_id": _current_event.get("id", ""), "summary": sum_txt})
	if _gold_lbl: _gold_lbl.text = "%dG" % RunData.gold
	_choices_box.visible = false
	_result_lbl.visible = true
	_result_lbl.text = sum_txt
	RunData.record_buff_acquired(str(_current_event.get("title", "事件")), sum_txt.split("\n")[0], "event")
	if _current_event.get("id") == CampRestService.EVENT_ID: RunData.complete_pending_node()
	FeedbackFX.spawn_buff_banner(self, str(_current_event.get("title", "探索收获")), sum_txt.split("\n")[0].split("：")[0].split(":")[0], Color(0.86, 0.72, 1.0), VisualAssets.get_texture(str(_current_event.get("icon_path", "res://assets/ui/icon_gift.png"))))
	_render_pending_level_ups()


func _render_pending_level_ups() -> void :
	for c in _lv_grid.get_children():
		c.queue_free()
	var has_up: = RunData.pending_level_ups > 0
	if _result_scroll != null:
		MapEventStyleHelper.sync_outcome_card(_panel, _result_scroll, _result_lbl, has_up, str(_current_event.get("title", "探索收获")))
	LevelUpChipHelper.ensure_action_bar(_panel, Vector2(170, 484), 460.0, _on_lv_reroll, _on_lv_skip, has_up)
	if not has_up:
		_lv_title.visible = false;_lv_grid.visible = false;_done_btn.visible = true
		return
	_done_btn.visible = false;_lv_title.visible = true;_lv_grid.visible = true
	_lv_title.text = "大脑进化 Lv.%d ×%d" % [RunData.player_level, RunData.pending_level_ups]
	LevelUpChipHelper.render_compact_chips(_lv_grid, func(ch: Dictionary, bd_c: Color) -> void :
		LevelUpChipHelper.apply_picked_chip(RunData, ch)
		FeedbackFX.spawn_buff_banner(self, "大脑芯片：%s" % str(ch["title"]), str(ch["stat_label"]), bd_c, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
		Sfx.play("shop_buy", 0.04)
		_render_pending_level_ups()
	)


func _on_lv_reroll() -> void :
	if LevelUpChipHelper.try_reroll(RunData):
		if _gold_lbl: _gold_lbl.text = "%dG" % RunData.gold
		Sfx.play("shop_reroll", 0.04)
		_render_pending_level_ups()


func _on_lv_skip() -> void :
	var g: = LevelUpChipHelper.skip_chip(RunData)
	if _gold_lbl: _gold_lbl.text = "%dG" % RunData.gold
	FeedbackFX.spawn_buff_banner(self, "跳过芯片", "+%dG 补偿" % g, Color(1.0, 0.86, 0.34), VisualAssets.get_texture("res://assets/ui/icon_shop.png"))
	Sfx.play("ui_click", 0.04)
	_render_pending_level_ups()


func _make_lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new()
	l.text = txt;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 2), maxi(22, sz + 6)))
	l.add_theme_color_override("font_color", col);l.add_theme_constant_override("outline_size", 2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
