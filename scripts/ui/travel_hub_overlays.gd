extends RefCounted
class_name TravelHubOverlays




static func _make_overlay(parent: Control, title_txt: String, panel_sz: Vector2) -> Dictionary:
	var old: = parent.get_node_or_null("TravelModalOverlay")
	if old != null:
		old.queue_free()
	var root: = Control.new()
	root.name = "TravelModalOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 80
	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.8)
	root.add_child(dim)
	var panel: = Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -panel_sz.x * 0.5;panel.offset_top = -panel_sz.y * 0.5
	panel.offset_right = panel_sz.x * 0.5;panel.offset_bottom = panel_sz.y * 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = panel_sz
	panel.size = panel_sz
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	root.add_child(panel)
	var title: = _lbl(title_txt, 22, Pvz1UiStyle.GOLD_TEXT, true)
	title.position = Vector2(20, 14)
	title.size = Vector2(panel_sz.x - 40.0, 40)
	panel.add_child(title)
	parent.add_child(root)
	return {"root": root, "panel": panel}


static func open_contract_modal(parent: Control, rd: Node, dr: Node, on_done: Callable) -> void :
	var choices: = TravelEnemyContracts.roll_choices(rd, 3)
	RunTelemetryService.present(rd, "travel_contract", choices)
	var ui: = _make_overlay(parent, "危险契约", Vector2(960, 430))
	var root: = ui["root"] as Control
	var panel: = ui["panel"] as Panel
	var row: = HBoxContainer.new()
	row.position = Vector2(24, 68)
	row.size = Vector2(912, 276)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	for c_d in choices:
		var cid: = str(c_d["id"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(286, 266)
		btn.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(Color(0.82, 0.30, 0.22), 14, 14, Pvz1UiStyle.PAPER_BG))
		btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(Color(0.95, 0.72, 0.14), 14, 14, Color(0.98, 0.94, 0.84)))
		var vb: = VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14;vb.offset_top = 18;vb.offset_right = -14;vb.offset_bottom = -14
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 12)
		btn.add_child(vb)
		vb.add_child(_lbl(str(c_d["name"]), 21, Pvz1UiStyle.INK_DARK))
		vb.add_child(_lbl("敌方强化：\n" + str(c_d["threat"]), 14, Pvz1UiStyle.INK_RED))
		vb.add_child(_lbl("你的收益：\n" + str(c_d["reward"]), 14, Pvz1UiStyle.INK_GREEN))
		btn.pressed.connect( func() -> void :
			TravelEnemyContracts.apply_contract(rd, cid, dr)
			RunTelemetryService.choose(rd, "travel_contract", "pick", c_d)
			root.queue_free()
			Sfx.play("shop_buy", 0.05)
			on_done.call()
		)
		row.add_child(btn)
	var skip: = Button.new()
	skip.position = Vector2(360, 362)
	skip.size = Vector2(240, 46)
	skip.text = "放弃契约"
	skip.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	VisualAssets.apply_stone_button_style(skip)
	skip.pressed.connect( func() -> void :
		RunTelemetryService.choose(rd, "travel_contract", "skip")
		var st: = TravelRunService.get_state(rd)
		st["pending_contract"] = false
		TravelRunService.set_state(rd, st)
		root.queue_free()
		on_done.call()
	)
	panel.add_child(skip)


static func open_migration_modal(parent: Control, rd: Node, dr: Node, on_done: Callable) -> void :
	var st: = TravelRunService.get_state(rd)
	var cur_id: = str(st.get("scene_id", "sun_frontyard"))
	var choices: = TravelSceneCatalog.roll_migration_choices(cur_id, rd, 2)
	RunTelemetryService.present(rd, "travel_migration", choices)
	var ui: = _make_overlay(parent, "世界迁移", Vector2(880, 420))
	var root: = ui["root"] as Control
	var panel: = ui["panel"] as Panel
	var row: = HBoxContainer.new()
	row.position = Vector2(24, 70)
	row.size = Vector2(832, 316)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	for sc in choices:
		var sid: = str(sc["id"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(380, 296)
		btn.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(Pvz1UiStyle.INK_BLUE, 16, 16, Pvz1UiStyle.PAPER_BG))
		btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(Color(0.95, 0.72, 0.14), 16, 16, Color(0.98, 0.94, 0.84)))
		var vb: = VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 18;vb.offset_top = 20;vb.offset_right = -18;vb.offset_bottom = -16
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 14)
		btn.add_child(vb)
		vb.add_child(_lbl(str(sc["name"]), 24, Pvz1UiStyle.INK_DARK))
		vb.add_child(_lbl(str(sc["desc"]), 15, Pvz1UiStyle.INK_MUTED))
		vb.add_child(_lbl("抵达奖励：" + str(sc["reward_hint"]), 15, Pvz1UiStyle.INK_GREEN))
		btn.pressed.connect( func() -> void :
			_apply_migration_pick(rd, sid, dr)
			RunTelemetryService.choose(rd, "travel_migration", "pick", sc)
			root.queue_free()
			Sfx.play("ui_click", 0.04)
			on_done.call()
		)
		row.add_child(btn)


static func _apply_migration_pick(rd: Node, scene_id: String, dr: Node) -> void :
	TravelMigrationService.apply_migration(rd, scene_id, dr)


static func open_relic_modal(parent: Control, rd: Node, on_done: Callable) -> void :
	var owned: Array = rd.get("boss_relics") as Array
	var picks: = TowerActConfig.roll_boss_relic_choices(owned, 3, RunRngService.next_for_run(rd, "travel_relic"))
	RunTelemetryService.present(rd, "boss_relic", picks)
	var ui: = _make_overlay(parent, "首领圣物", Vector2(960, 410))
	var root: = ui["root"] as Control
	var panel: = ui["panel"] as Panel
	var row: = HBoxContainer.new()
	row.position = Vector2(24, 70)
	row.size = Vector2(912, 310)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	for r_d in picks:
		var rid: = str(r_d["id"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(286, 286)
		var acc: = r_d.get("accent", Color(1.0, 0.85, 0.25)) as Color
		btn.add_theme_stylebox_override("normal", Pvz1UiStyle.make_paper_card(acc.darkened(0.22), 14, 14, Pvz1UiStyle.PAPER_BG))
		btn.add_theme_stylebox_override("hover", Pvz1UiStyle.make_paper_card(Color(0.95, 0.72, 0.14), 14, 14, Color(0.98, 0.94, 0.84)))
		var vb: = VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 14;vb.offset_top = 20;vb.offset_right = -14;vb.offset_bottom = -14
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 14)
		btn.add_child(vb)
		vb.add_child(_lbl(str(r_d["name"]), 21, Pvz1UiStyle.INK_DARK))
		vb.add_child(_lbl(str(r_d["desc"]), 15, Pvz1UiStyle.INK_MUTED))
		btn.pressed.connect( func() -> void :
			rd.call("apply_boss_relic", rid)
			RunTelemetryService.choose(rd, "boss_relic", "pick", r_d)
			var st: = TravelRunService.get_state(rd)
			st["pending_boss_relic"] = false
			TravelRunService.set_state(rd, st)
			root.queue_free()
			Sfx.play("shop_buy", 0.05)
			on_done.call()
		)
		row.add_child(btn)


static func open_chip_modal(parent: Control, rd: Node, on_done: Callable) -> void :
	var ui: = _make_overlay(parent, "大脑进化 Lv.%d · 选 1 项 (%d)" % [int(rd.get("player_level")), int(rd.get("pending_level_ups"))], Vector2(1020, 488))
	var root: = ui["root"] as Control
	var panel: = ui["panel"] as Panel
	var cards: = HBoxContainer.new()
	cards.position = Vector2(30, 76)
	cards.size = Vector2(960, 330)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 16)
	panel.add_child(cards)
	ShopUIRenderer.render_level_up_cards(parent, cards, func(ch: Dictionary, _col: Color) -> void :
		LevelUpChipHelper.apply_picked_chip(rd, ch)
		root.queue_free()
		Sfx.play("shop_buy", 0.04)
		on_done.call()
		if int(rd.get("pending_level_ups")) > 0:
			open_chip_modal(parent, rd, on_done)
	)
	LevelUpChipHelper.ensure_action_bar(panel, Vector2(260, 424), 500.0, 
		func() -> void :
			if LevelUpChipHelper.try_reroll(rd):
				Sfx.play("shop_reroll", 0.04)
				open_chip_modal(parent, rd, on_done)
				on_done.call(), 
		func() -> void :
			LevelUpChipHelper.skip_chip(rd)
			root.queue_free()
			on_done.call()
			if int(rd.get("pending_level_ups")) > 0:
				open_chip_modal(parent, rd, on_done), 
		true
	)


static func _lbl(txt: String, sz: int, col: Color, on_wood: bool = false) -> Label:
	var l: = Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz), maxi(22, sz + 4)))
	l.add_theme_color_override("font_color", col)
	if on_wood:
		l.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)
		l.add_theme_constant_override("outline_size", 2)
	else:
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 0)
	return l
