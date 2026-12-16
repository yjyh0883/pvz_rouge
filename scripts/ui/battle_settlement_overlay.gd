extends Control
class_name BattleSettlementOverlay

## 战后分层奖励结算弹窗（含进度展示、金币/脑细胞跳字拆解、道具Buff反馈与阶段首领圣物 3 选 1）

signal settlement_closed()
signal act_advance_requested()

var is_act_boss_mode: bool = false
var _selected_relic_id: String = ""
var _relic_buttons: Array[Button] = []
var _loot_buttons: Array[Button] = []
var _picked_loot_pid: String = ""
var _panel: Panel
var _stamp_lbl: Label
var _title_lbl: Label
var _sub_lbl: Label
var _spire_host: Control
var _gold_total_lbl: Label
var _gold_detail_lbl: Label
var _exp_total_lbl: Label
var _exp_detail_lbl: Label
var _bottom_title_lbl: Label
var _bottom_row: HBoxContainer
var _continue_btn: Button
var _ui_built: bool = false


func _ready() -> void:
	visible = false
	_ensure_ui()


func _ensure_ui() -> void:
	if _ui_built: return
	_ui_built = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.03, 0.82)
	add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(120, 34); _panel.size = Vector2(1040, 652)
	_panel.pivot_offset = _panel.size * 0.5
	_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.10, 0.06, 0.98), Color(0.86, 0.66, 0.24, 1.0)))
	add_child(_panel)

	var stamp_box := Panel.new()
	stamp_box.position = Vector2(26, 18); stamp_box.size = Vector2(82, 74)
	stamp_box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.16, 0.05, 0.98), Color(1.0, 0.88, 0.28, 1.0)))
	_panel.add_child(stamp_box)
	_stamp_lbl = _make_lbl("S", 38, Color(1.0, 0.90, 0.26), HORIZONTAL_ALIGNMENT_CENTER)
	_stamp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT); _stamp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp_lbl.pivot_offset = Vector2(41, 37)
	stamp_box.add_child(_stamp_lbl)

	_title_lbl = _make_lbl("战斗胜利！", 28, Color(1.0, 0.92, 0.36))
	_title_lbl.position = Vector2(122, 18); _title_lbl.size = Vector2(886, 38)
	_title_lbl.add_theme_constant_override("outline_size", 4)
	_panel.add_child(_title_lbl)

	_sub_lbl = _make_lbl("", 14, Color(0.82, 0.96, 0.78))
	_sub_lbl.position = Vector2(122, 56); _sub_lbl.size = Vector2(886, 28)
	_panel.add_child(_sub_lbl)

	_spire_host = Control.new()
	_spire_host.position = Vector2(26, 102); _spire_host.size = Vector2(988, 70)
	_panel.add_child(_spire_host)

	var gold_card := _make_card_box(Vector2(26, 182), Vector2(484, 178), "💰 战利品金币结算", Color(1.0, 0.84, 0.24))
	_gold_total_lbl = _make_lbl("+0 G", 30, Color(1.0, 0.92, 0.34))
	_gold_total_lbl.position = Vector2(14, 34); _gold_total_lbl.size = Vector2(456, 40)
	gold_card.add_child(_gold_total_lbl)
	_gold_detail_lbl = _make_lbl("", 13, Color(0.95, 0.94, 0.86), HORIZONTAL_ALIGNMENT_LEFT, true)
	_gold_detail_lbl.position = Vector2(14, 78); _gold_detail_lbl.size = Vector2(456, 92)
	gold_card.add_child(_gold_detail_lbl)

	var exp_card := _make_card_box(Vector2(530, 182), Vector2(484, 178), "🧠 脑细胞成长与防线状态", Color(0.95, 0.56, 0.78))
	_exp_total_lbl = _make_lbl("+0 脑细胞", 28, Color(1.0, 0.74, 0.88))
	_exp_total_lbl.position = Vector2(14, 34); _exp_total_lbl.size = Vector2(456, 40)
	exp_card.add_child(_exp_total_lbl)
	_exp_detail_lbl = _make_lbl("", 13, Color(0.92, 0.95, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)
	_exp_detail_lbl.position = Vector2(14, 78); _exp_detail_lbl.size = Vector2(456, 92)
	exp_card.add_child(_exp_detail_lbl)

	var bottom_box := _make_card_box(Vector2(26, 370), Vector2(988, 200), "✨ 已获圣物 / 饰品 / 流派羁绊", Color(0.45, 0.88, 1.0))
	_bottom_title_lbl = bottom_box.get_node("Heading") as Label
	_bottom_row = HBoxContainer.new()
	_bottom_row.position = Vector2(14, 34); _bottom_row.size = Vector2(960, 156)
	_bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bottom_row.add_theme_constant_override("separation", 14)
	bottom_box.add_child(_bottom_row)

	_continue_btn = Button.new()
	_continue_btn.position = Vector2(360, 584); _continue_btn.size = Vector2(320, 52)
	_continue_btn.text = "前往波间整备商店 →"
	_continue_btn.add_theme_font_size_override("font_size", 20)
	VisualAssets.apply_cta_button_style(_continue_btn)
	VisualAssets.add_hover_pop(_continue_btn, 1.04)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_panel.add_child(_continue_btn)


func open_settlement(st: Dictionary) -> void:
	_ensure_ui()
	visible = true
	_selected_relic_id = ""
	_relic_buttons.clear()
	_loot_buttons.clear()
	_picked_loot_pid = ""
	is_act_boss_mode = bool(st.get("act_boss_cleared", false)) or RunData.act_boss_pending_advance

	var gs: Dictionary = st.get("gold_settlement", {})
	var grade := str(gs.get("grade", "S" if bool(st.get("is_perfect", false)) else "B"))
	var g_lbl := str(gs.get("grade_label", "完胜"))
	_stamp_lbl.text = grade
	var grade_col := Color(1.0, 0.88, 0.24) if grade == "S" else (Color(0.48, 0.94, 0.65) if grade == "A" else Color(0.68, 0.82, 0.98))
	_stamp_lbl.add_theme_color_override("font_color", grade_col)

	var act_name := str(st.get("act_name", TowerActConfig.get_act(RunData.current_act)["name"]))
	var node_name := str(st.get("node_name", "第 %d 波" % int(st.get("wave", 1))))
	_title_lbl.text = ("★ 阶段首领击破 · %s ★" if is_act_boss_mode else "★ 战斗胜利 · %s ★") % node_name
	_sub_lbl.text = "%s · 防线评级【%s级·%s】· 剩余生命 ♥ %d/%d · 结转余阳 +%d☀" % [
		act_name, grade, g_lbl, RunData.run_lives, RunData.MAX_RUN_LIVES, RunData.carryover_sun
	]

	for c in _spire_host.get_children(): c.queue_free()
	TowerProgressBar.build_spire_progress(_spire_host, {
		"compact": false, "position": Vector2.ZERO, "size": Vector2(988, 68),
		"current_act": int(st.get("act_index", RunData.current_act)),
		"current_layer": RunData.get_current_layer() if not RunData.current_map.is_empty() else int(st.get("wave", 1)),
		"cleared_acts": RunData.cleared_acts,
		"global_floor": int(st.get("global_floor", RunData.get_global_floor())),
		"total_floors": int(st.get("total_floors", RunData.get_total_floors())),
	})

	var total_g := int(gs.get("total_gold", 0))
	var yeti_g := int(gs.get("yeti_gold", 0))
	_gold_detail_lbl.text = "· 关卡基础 +%dG  |  评级奖励 +%dG\n· 气候险境 +%dG  |  银行利息 +%dG\n· 余阳折算 +%dG  |  宝藏雪人 +%dG\n· 当前金库余额：%dG" % [
		int(gs.get("base_gold", 0)), int(gs.get("perf_gold", 0)),
		int(gs.get("hazard_gold", 0)), int(gs.get("interest_gold", 0)),
		int(gs.get("sun_gold", 0)), yeti_g, RunData.gold
	]

	var total_exp := int(st.get("total_exp", 0))
	var exp_res: Dictionary = st.get("exp_result", {})
	var lv_up_txt := "★ 大脑进化至 Lv.%d！(待选强化 %d 次)" % [RunData.player_level, RunData.pending_level_ups] if int(exp_res.get("gained_levels", 0)) > 0 or RunData.pending_level_ups > 0 else "距离 Lv.%d 还差 %d 脑细胞" % [RunData.player_level + 1, maxi(0, RunData.get_xp_for_next_level() - RunData.brain_cells)]
	_exp_detail_lbl.text = "· 基础经验 +%d  |  气候险境 +%d\n· 无伤奖励 +%d  |  收获加成 +%d\n· %s" % [
		int(st.get("base_exp", 0)), int(st.get("env_bonus", 0)),
		int(st.get("perfect_bonus", 0)), int(st.get("harvest_bonus", 0)), lv_up_txt
	]

	_populate_bottom_section(st)
	_play_entrance_rhythm(total_g, total_exp)


func _populate_bottom_section(st: Dictionary) -> void:
	for c in _bottom_row.get_children(): c.queue_free()
	if is_act_boss_mode:
		var next_name := str(st.get("next_act_name", "下一幕"))
		_bottom_title_lbl.text = "👑 阶段首领战利品：任选 1 件传奇圣物带入【%s】（并恢复 ♥+1 / 修满推车）" % next_name
		_continue_btn.disabled = true
		_continue_btn.text = "请先选择 1 件传奇圣物"
		var choices := TowerActConfig.roll_boss_relic_choices(RunData.boss_relics, 3)
		for rc in choices:
			_bottom_row.add_child(_build_relic_choice_card(rc, next_name))
	elif not RunData.current_map.is_empty():
		var is_elite: bool = int(st.get("node_type", 0)) == MapNode.NodeType.ELITE
		_bottom_title_lbl.text = "🎁 战利品植物卡：免费任选 1 张加入卡组 / 同名升阶（也可跳过）"
		_continue_btn.disabled = false
		_continue_btn.text = _get_map_continue_text(false)
		var picks: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(RunData, is_elite, 3)
		for item in picks:
			_bottom_row.add_child(_build_loot_choice_card(item))
	else:
		_bottom_title_lbl.text = "✨ 当前已获圣物 / 饰品 / 流派羁绊一览"
		_continue_btn.disabled = false
		_continue_btn.text = ("领取大脑芯片并整备 →" if RunData.pending_level_ups > 0 else "进入波间整备商店 →")
		var n := TowerProgressBar.build_relic_and_buff_strip(_bottom_row, RunData, 8)
		if n == 0:
			var empty_lbl := _make_lbl("暂未获得圣物与饰品 — 在接下来的商店或奇遇节点中挑选强力增益吧！", 15, Color(0.80, 0.78, 0.70), HORIZONTAL_ALIGNMENT_CENTER)
			empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_bottom_row.add_child(empty_lbl)


func _get_map_continue_text(picked: bool) -> String:
	if RunData.pending_level_ups > 0:
		return "领取大脑芯片 →" if picked else "跳过战利品，领取大脑芯片 →"
	return "返回路线图 →" if picked else "跳过战利品，返回路线图 →"


func _build_loot_choice_card(item: Dictionary) -> Button:
	var pid := str(item["plant_id"]); var star := int(item.get("star", 1))
	var rar := str(item.get("rarity", "common"))
	var ac: Color = StarterShopService.get_rarity_meta(rar)["color"] as Color
	var btn := Button.new(); btn.custom_minimum_size = Vector2(304, 148); btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.20, 0.10, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.28, 0.14, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)
	var ico := TextureRect.new(); ico.position = Vector2(14, 40); ico.size = Vector2(58, 58)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
	btn.add_child(ico)
	var is_owned := bool(item.get("is_owned", false))
	var top_txt := ("★ %s" % PlantGrowthService.format_upgrade_preview(pid, int(item.get("owned_tier", 1)), int(item.get("owned_exp", 0)), int(item.get("exp_gain", 1)))) if is_owned else ("【免费植物 · ☀%d】" % int(item.get("sun_cost", 100)))
	var tag := _make_lbl(top_txt, 12, Color(1.0, 0.90, 0.28) if is_owned else ac); tag.position = Vector2(82, 12); tag.size = Vector2(210, 20); btn.add_child(tag)
	var name_l := _make_lbl("%s (%s)" % [str(item["name"]), StatPipeline.get_star_text(star)], 19, StatPipeline.get_star_color(star) if star >= 2 else Color(0.98, 0.96, 0.86))
	name_l.position = Vector2(82, 34); name_l.size = Vector2(210, 26); btn.add_child(name_l)
	var desc_l := _make_lbl(str(item.get("desc", "")), 12, Color(0.92, 0.94, 0.86), HORIZONTAL_ALIGNMENT_LEFT, true)
	desc_l.position = Vector2(82, 64); desc_l.size = Vector2(210, 74); btn.add_child(desc_l)
	btn.pressed.connect(func() -> void: _on_pick_loot(item, btn))
	_loot_buttons.append(btn)
	return btn


func _on_pick_loot(item: Dictionary, picked_btn: Button) -> void:
	if _picked_loot_pid != "": return
	_picked_loot_pid = str(item["plant_id"])
	RunData.add_plant_card(_picked_loot_pid, int(item.get("star", 1)), true)
	for b in _loot_buttons:
		b.disabled = true
		b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(self, "收获战利品：%s" % str(item["name"]), "已加入植物库 / 同名升阶", Color(0.55, 1.0, 0.45), VisualAssets.get_plant_card_texture(_picked_loot_pid))
	Sfx.play("shop_buy", 0.04)
	_continue_btn.text = _get_map_continue_text(true)


func _build_relic_choice_card(relic: Dictionary, next_act_name: String) -> Button:
	var rid := str(relic["id"]); var ac: Color = relic["accent"] as Color
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(304, 148); btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.20, 0.14, 0.08, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.28, 0.20, 0.10, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)
	var ico := TextureRect.new()
	ico.position = Vector2(14, 42); ico.size = Vector2(56, 56)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_texture(str(relic["icon_path"]))
	btn.add_child(ico)
	var tag := _make_lbl("【传奇圣物】", 12, ac); tag.position = Vector2(82, 14); tag.size = Vector2(208, 20); btn.add_child(tag)
	var name_l := _make_lbl(str(relic["name"]), 20, Color(1.0, 0.94, 0.42)); name_l.position = Vector2(82, 36); name_l.size = Vector2(208, 28); btn.add_child(name_l)
	var desc_l := _make_lbl(str(relic["desc"]), 13, Color(0.94, 0.94, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)
	desc_l.position = Vector2(82, 68); desc_l.size = Vector2(208, 66); btn.add_child(desc_l)
	btn.pressed.connect(func() -> void: _on_pick_relic(rid, btn, relic, next_act_name))
	_relic_buttons.append(btn)
	return btn


func _on_pick_relic(rid: String, picked_btn: Button, relic: Dictionary, next_act_name: String) -> void:
	if _selected_relic_id != "": return
	_selected_relic_id = rid
	RunData.apply_boss_relic(rid)
	for b in _relic_buttons:
		b.disabled = true
		b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(self, "获得传奇圣物：%s" % str(relic["name"]), str(relic["desc"]), relic["accent"] as Color, VisualAssets.get_texture(str(relic["icon_path"])))
	Sfx.play("relic_gain", 0.03)
	_continue_btn.disabled = false
	_continue_btn.text = "踏入【%s】→" % next_act_name


func _play_entrance_rhythm(target_g: int, target_exp: int) -> void:
	_panel.scale = Vector2(0.92, 0.92); _panel.modulate.a = 0.0; _stamp_lbl.scale = Vector2(1.85, 1.85)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stamp_lbl, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: _gold_total_lbl.text = "+%d G" % int(round(v)), 0.0, float(target_g), 0.42)
	tw.parallel().tween_method(func(v: float) -> void: _exp_total_lbl.text = "+%d 脑细胞" % int(round(v)), 0.0, float(target_exp), 0.42)


func _on_continue_pressed() -> void:
	if not RunData.last_wave_settlement.is_empty():
		RunData.last_wave_settlement["overlay_dismissed"] = true
	visible = false
	if is_act_boss_mode:
		act_advance_requested.emit()
	else:
		settlement_closed.emit()


func _make_card_box(pos: Vector2, sz: Vector2, heading: String, ac: Color) -> Panel:
	var box := Panel.new(); box.position = pos; box.size = sz
	box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.08, 0.05, 0.92), ac.darkened(0.20)))
	var h := _make_lbl(heading, 14, ac); h.name = "Heading"; h.position = Vector2(14, 8); h.size = Vector2(sz.x - 28, 24)
	box.add_child(h); _panel.add_child(box); return box


func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
