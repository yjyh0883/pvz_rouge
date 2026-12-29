extends Control
class_name BattleSettlementOverlay


signal settlement_closed()
signal act_advance_requested()

var is_act_boss_mode: bool = false; var _is_elite_loot: bool = false
var _selected_relic_id: String = ""
var _relic_buttons: Array[Button] = []
var _loot_buttons: Array[Button] = []
var _picked_loot_pid: String = ""
var _panel: Panel
var _stamp_lbl: Label
var _title_lbl: Label
var _sub_lbl: Label
var _status_pills_row: HBoxContainer
var _gold_total_lbl: Label
var _exp_card: Panel
var _exp_total_lbl: Label
var _bottom_title_lbl: Label
var _bottom_row: HBoxContainer
var _continue_btn: Button
var _last_st: Dictionary = {}
var _ui_built: bool = false


func _ready() -> void :
	visible = false
	_ensure_ui()


func _ensure_ui() -> void :
	if _ui_built: return
	_ui_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60

	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.03, 0.82)
	add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(100, 90); _panel.size = Vector2(1080, 540)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(_panel)
	MobileViewportHelper.attach_centered_layout(self)

	var stamp_box: = Panel.new()
	stamp_box.position = Vector2(24, 14); stamp_box.size = Vector2(74, 72)
	stamp_box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.28, 0.18, 0.06, 0.98), Color(1.0, 0.88, 0.28, 1.0), 8, 0, 0))
	_panel.add_child(stamp_box)
	_stamp_lbl = _make_lbl("S", 38, Color(1.0, 0.9, 0.26), HORIZONTAL_ALIGNMENT_CENTER)
	_stamp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT); _stamp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp_lbl.pivot_offset = Vector2(37, 36)
	stamp_box.add_child(_stamp_lbl)

	_title_lbl = _make_lbl("战斗胜利", 28, Color(1.0, 0.95, 0.48))
	_title_lbl.position = Vector2(112, 12); _title_lbl.size = Vector2(944, 38)
	_title_lbl.add_theme_constant_override("outline_size", 3)
	_panel.add_child(_title_lbl)

	_sub_lbl = _make_lbl("", 17, Color(0.96, 0.92, 0.80))
	_sub_lbl.position = Vector2(112, 54); _sub_lbl.size = Vector2(480, 32)
	_sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_lbl.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 21))
	_panel.add_child(_sub_lbl)

	_status_pills_row = HBoxContainer.new()
	_status_pills_row.position = Vector2(600, 52); _status_pills_row.size = Vector2(456, 34)
	_status_pills_row.alignment = BoxContainer.ALIGNMENT_END
	_status_pills_row.add_theme_constant_override("separation", 10)
	_status_pills_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_status_pills_row)

	var gold_card: = _make_card_box(Vector2(24, 98), Vector2(510, 56), "金币收获", Color(0.92, 0.72, 0.16), false)
	_gold_total_lbl = _make_lbl("+0 G", 30, Color(0.68, 0.42, 0.04))
	gold_card.add_child(_gold_total_lbl)
	SettlementStyleHelper.style_summary_box(gold_card, gold_card.get_node("Heading") as Label, _gold_total_lbl, null, Color(0.86, 0.62, 0.12), "res://assets/ui/coin_gold.png")

	_exp_card = _make_card_box(Vector2(546, 98), Vector2(510, 56), "脑细胞", Color(0.82, 0.42, 0.66), false)
	_exp_total_lbl = _make_lbl("+0 脑细胞", 30, Color(0.62, 0.20, 0.44))
	_exp_card.add_child(_exp_total_lbl)
	SettlementStyleHelper.style_summary_box(_exp_card, _exp_card.get_node("Heading") as Label, _exp_total_lbl, null, Color(0.76, 0.34, 0.58), "res://assets/ui/icon_brain.png")

	var bottom_box: = _make_card_box(Vector2(24, 166), Vector2(1032, 300), "圣物 / 饰品 / 羁绊", Color(1.0, 0.94, 0.54), true)
	_bottom_title_lbl = bottom_box.get_node("Heading") as Label
	_bottom_title_lbl.position = Vector2(16, 8); _bottom_title_lbl.size = Vector2(540, 30)
	_bottom_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bottom_title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22))
	_bottom_row = HBoxContainer.new()
	_bottom_row.position = Vector2(14, 48); _bottom_row.size = Vector2(1004, 242)
	_bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_row.add_theme_constant_override("separation", 16)
	bottom_box.add_child(_bottom_row)

	_continue_btn = Button.new()
	_continue_btn.position = Vector2(350, 476); _continue_btn.size = Vector2(380, 52)
	_continue_btn.text = "前往整备 →"
	_continue_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
	VisualAssets.apply_cta_button_style(_continue_btn)
	VisualAssets.add_hover_pop(_continue_btn, 1.04)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_panel.add_child(_continue_btn)


func open_settlement(st: Dictionary) -> void :
	_ensure_ui()
	visible = true
	_selected_relic_id = ""
	_relic_buttons.clear()
	_loot_buttons.clear()
	_picked_loot_pid = ""
	_is_elite_loot = false
	var is_esc: bool = bool(st.get("act_boss_escaped", false))
	is_act_boss_mode = bool(st.get("act_boss_cleared", false)) or is_esc or RunData.act_boss_pending_advance
	var gs: Dictionary = st.get("gold_settlement", {})
	var grade: = str(gs.get("grade", "逃" if is_esc else ("S" if bool(st.get("is_perfect", false)) else "B")))
	_stamp_lbl.text = grade
	var grade_col: = Color(1.0, 0.42, 0.32) if is_esc else (Color(1.0, 0.88, 0.24) if grade == "S" else (Color(0.48, 0.94, 0.65) if grade == "A" else Color(0.68, 0.82, 0.98)))
	_stamp_lbl.add_theme_color_override("font_color", grade_col)
	var act_name: = str(st.get("act_name", TowerActConfig.get_act(RunData.current_act)["name"]))
	var node_name: = str(st.get("node_name", "第 %d 波" % int(st.get("wave", 1))))
	_title_lbl.text = ("首领逃生 · %s" if is_esc else ("首领击破 · %s" if is_act_boss_mode else "战斗胜利 · %s")) % node_name
	var voucher_txt: = "  · 5折券" if (not is_esc and bool(gs.get("recovery_voucher", false))) else ""
	_sub_lbl.text = "%s%s" % [act_name, voucher_txt]

	var total_g: = int(gs.get("total_gold", 0))
	var total_exp: = int(st.get("total_exp", 0))

	_last_st = st
	_refresh_gold_balance_line()
	_populate_bottom_section(st)
	_play_entrance_rhythm(total_g, total_exp)


func _refresh_gold_balance_line() -> void :
	if _last_st.is_empty(): return
	SettlementStyleHelper.refresh_status_pills(_status_pills_row, RunData.run_lives, RunModifierHelper.get_max_lives(RunData), RunData.carryover_sun, RunData.gold)


func _populate_bottom_section(st: Dictionary) -> void :
	for c in _bottom_row.get_children(): _bottom_row.remove_child(c); c.queue_free()
	SettlementLootHelper.clear_plant_reroll_button(_bottom_row)
	if is_act_boss_mode:
		var next_name: = str(st.get("next_act_name", "下一幕"))
		if bool(st.get("act_boss_escaped", false)):
			_bottom_title_lbl.text = "重罚逃生（无奖励）"
			var esc_l: = _make_lbl(BossEscapeSettlementHelper.format_escape_settlement_note(st), 17, Color(1.0, 0.72, 0.62), HORIZONTAL_ALIGNMENT_CENTER, true)
			esc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; esc_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _bottom_row.add_child(esc_l)
			_continue_btn.disabled = false; SettlementStyleHelper.sync_bottom_action_layout(_panel, _continue_btn, true, false, "踏入【%s】→" % next_name)
		else:
			_bottom_title_lbl.text = "传奇圣物 · 三选一"; _continue_btn.disabled = true; _continue_btn.text = "选择圣物"
			SettlementLootCardHelper.set_sub_hint(_bottom_row, "选择 1 件圣物带入下一幕")
			var choices: = TowerActConfig.roll_boss_relic_choices(RunData.boss_relics, 3, RunRngService.next_for_run(RunData, "boss_relic", RunData.current_act))
			RunTelemetryService.present(RunData, "boss_relic", choices)
			for rc in choices:
				var btn := SettlementLootCardHelper.build_relic_choice_card(rc, func() -> void: pass)
				var rid := str(rc["id"])
				btn.pressed.connect(func() -> void: _on_pick_relic(rid, btn, rc, next_name))
				_relic_buttons.append(btn)
				_bottom_row.add_child(btn)
	elif not RunData.current_map.is_empty():
		var is_elite: bool = int(st.get("node_type", 0)) == MapNode.NodeType.ELITE or str(st.get("early_reward_stage", "")) == "item" or str(st.get("waterpark_reward_stage", "")) == "item"
		_is_elite_loot = is_elite
		if is_elite: SettlementLootHelper.populate_elite_loot(self, _bottom_row, _bottom_title_lbl, _continue_btn)
		else: SettlementLootHelper.populate_plant_loot(self, _bottom_row, _bottom_title_lbl, _continue_btn, false)
	else:
		_bottom_title_lbl.text = "已获圣物 / 饰品 / 羁绊"
		_continue_btn.disabled = false
		SettlementStyleHelper.sync_bottom_action_layout(_panel, _continue_btn, true, false, "领取大脑芯片 →" if RunData.pending_level_ups > 0 else "前往整备 →")
		var n: = TowerProgressBar.build_relic_and_buff_strip(_bottom_row, RunData, 8)
		if n == 0:
			var empty_lbl: = _make_lbl("暂无圣物或饰品", 15, Color(0.8, 0.78, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
			empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bottom_row.add_child(empty_lbl)


func _get_map_continue_text(picked: bool) -> String:
	var water_stage := str(RunData.last_wave_settlement.get("waterpark_reward_stage", ""))
	if water_stage == "plant":
		return "领取额外水系奖励 →" if picked else "跳过，领水系饰品 →"
	if picked:
		if RunData.pending_level_ups > 0:
			return "领取大脑芯片 (×%d) →" % RunData.pending_level_ups
		return "返回路线图 →"
	if _is_elite_loot and water_stage != "item":
		return "跳过饰品 (+%dG)" % PostBattleLootHelper.ELITE_SKIP_GOLD
	return "跳过战利品"


func _on_pick_relic(rid: String, picked_btn: Button, relic: Dictionary, next_act_name: String) -> void :
	if _selected_relic_id != "": return
	_selected_relic_id = rid
	RunData.apply_boss_relic(rid)
	RunTelemetryService.choose(RunData, "boss_relic", "pick", relic)
	SettlementLootCardHelper.mark_card_picked(picked_btn, _relic_buttons)
	SettlementLootCardHelper.set_sub_hint(_bottom_row, "")
	FeedbackFX.spawn_buff_banner(self, "获得传奇圣物：%s" % str(relic["name"]), str(relic["desc"]), relic["accent"] as Color, VisualAssets.get_texture(str(relic["icon_path"])))
	Sfx.play("relic_gain", 0.03)
	_continue_btn.disabled = false
	SettlementStyleHelper.sync_bottom_action_layout(_panel, _continue_btn, true, false, "踏入【%s】→" % next_act_name)


func _play_entrance_rhythm(target_g: int, target_exp: int) -> void :
	_panel.scale = Vector2(0.92, 0.92); _panel.modulate.a = 0.0; _stamp_lbl.scale = Vector2(1.85, 1.85)
	var tw: = create_tween().set_ignore_time_scale(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stamp_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: _gold_total_lbl.text = "+%d G" % int(round(v)), 0.0, float(target_g), 0.42)
	tw.parallel().tween_method(func(v: float) -> void: _exp_total_lbl.text = "+%d 脑细胞" % int(round(v)), 0.0, float(target_exp), 0.42)


func _on_continue_pressed() -> void :
	if EarlyBossRewards.move_to_item(RunData): _picked_loot_pid = ""; _loot_buttons.clear(); _populate_bottom_section(RunData.last_wave_settlement); return
	if WaterparkRewardService.move_to_item(RunData):
		if _picked_loot_pid == "": RunTelemetryService.choose(RunData, "plant_loot", "skip")
		_picked_loot_pid = ""; _loot_buttons.clear(); _populate_bottom_section(RunData.last_wave_settlement); return
	var is_water_bonus := str(RunData.last_wave_settlement.get("waterpark_reward_stage", "")) == "item"
	if not is_act_boss_mode and _picked_loot_pid == "" and not RunData.current_map.is_empty():
		RunTelemetryService.choose(RunData, "waterpark_loot" if is_water_bonus else ("elite_loot" if _is_elite_loot else "plant_loot"), "skip")
	if not is_act_boss_mode and _is_elite_loot and not is_water_bonus and _picked_loot_pid == "":
		_picked_loot_pid = "_skipped"
		RunData.add_gold(PostBattleLootHelper.ELITE_SKIP_GOLD)
	if not RunData.last_wave_settlement.is_empty():
		RunData.last_wave_settlement["overlay_dismissed"] = true
		if RunData.last_wave_settlement.has("early_boss_tier"): RunData.last_wave_settlement["early_reward_stage"] = "done"; RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	WaterparkRewardService.finish(RunData)
	visible = false
	if is_act_boss_mode:
		act_advance_requested.emit()
	else:
		settlement_closed.emit()


func _make_card_box(pos: Vector2, sz: Vector2, heading: String, ac: Color, is_well: bool) -> Panel:
	var box: = Panel.new(); box.position = pos; box.size = sz
	if is_well:
		box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Pvz1UiStyle.WELL_BG, Pvz1UiStyle.WOOD_RIM, 10))
	var h: = _make_lbl(heading, 17, ac); h.name = "Heading"; h.position = Vector2(14, 6); h.size = Vector2(sz.x - 28, 28)
	box.add_child(h); _panel.add_child(box); return box


func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: = Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 2), maxi(22, sz + 6))); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
