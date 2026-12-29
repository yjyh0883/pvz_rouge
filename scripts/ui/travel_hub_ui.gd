extends Control
class_name TravelHubUI



var _top_lbl: Label = null
var _next_title_lbl: Label = null
var _next_desc_lbl: Label = null
var _contracts_lbl: Label = null
var _board_grid: GridContainer = null
var _cycle_box: HBoxContainer = null
var _actions_box: HBoxContainer = null
var _hint_lbl: Label = null
var _next_node: MapNode = null
var _seed_chooser: SeedChooserOverlay = null


func _ready() -> void :
	Sfx.bgm("map")
	_build_layout()
	_refresh_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _build_layout() -> void :
	var bg: = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = VisualAssets.get_texture("res://assets/backgrounds/map_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.04, 0.05, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var top: = Panel.new()
	top.position = Vector2(24, 14);top.size = Vector2(1232, 68)
	top.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(top)
	_top_lbl = _make_lbl("", 18, Pvz1UiStyle.GOLD_TEXT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	_top_lbl.position = Vector2(20, 8);_top_lbl.size = Vector2(1192, 52);_top_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_top_lbl)

	var left: = Panel.new()
	left.position = Vector2(24, 96);left.size = Vector2(560, 488)
	left.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	add_child(left)
	_next_title_lbl = _make_lbl("下一轮远征", 21, Pvz1UiStyle.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.apply_title(_next_title_lbl)
	_next_title_lbl.position = Vector2(18, 14);_next_title_lbl.size = Vector2(524, 34)
	left.add_child(_next_title_lbl)
	var left_scr: ScrollContainer = ScrollContainer.new()
	left_scr.position = Vector2(16, 54);left_scr.size = Vector2(528, 420)
	left_scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(left_scr)
	TouchScrollGestureController.attach(left_scr)
	var left_vb: VBoxContainer = VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 12)
	left_scr.add_child(left_vb)
	_next_desc_lbl = _make_lbl("", 15, Pvz1UiStyle.INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	_next_desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_child(_next_desc_lbl)
	_contracts_lbl = _make_lbl("", 14, Pvz1UiStyle.INK_RED, HORIZONTAL_ALIGNMENT_LEFT, true)
	_contracts_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_child(_contracts_lbl)

	var right: = Panel.new()
	right.position = Vector2(604, 96);right.size = Vector2(652, 488)
	right.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	add_child(right)
	var cyc_hdr: = _make_lbl("6 轮旅行周期", 18, Pvz1UiStyle.INK_BLUE, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.apply_title(cyc_hdr)
	cyc_hdr.position = Vector2(18, 12);cyc_hdr.size = Vector2(616, 28)
	right.add_child(cyc_hdr)
	_cycle_box = HBoxContainer.new()
	_cycle_box.position = Vector2(18, 44);_cycle_box.size = Vector2(616, 58)
	_cycle_box.add_theme_constant_override("separation", 8)
	right.add_child(_cycle_box)

	var snap_hdr: = _make_lbl("继承防线", 16, Pvz1UiStyle.INK_GREEN, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.apply_title(snap_hdr)
	snap_hdr.position = Vector2(18, 114);snap_hdr.size = Vector2(616, 28)
	right.add_child(snap_hdr)
	_board_grid = GridContainer.new()
	_board_grid.columns = GridManager.COLS
	_board_grid.position = Vector2(18, 148);_board_grid.size = Vector2(616, 326)
	_board_grid.add_theme_constant_override("h_separation", 4)
	_board_grid.add_theme_constant_override("v_separation", 4)
	right.add_child(_board_grid)

	var bottom: = Panel.new()
	bottom.position = Vector2(24, 598);bottom.size = Vector2(1232, 108)
	bottom.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(bottom)
	_hint_lbl = _make_lbl("", 14, Pvz1UiStyle.WOOD_LIGHT_TEXT, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	_hint_lbl.position = Vector2(18, 8);_hint_lbl.size = Vector2(1196, 24)
	bottom.add_child(_hint_lbl)
	_actions_box = HBoxContainer.new()
	_actions_box.position = Vector2(18, 38);_actions_box.size = Vector2(1196, 56)
	_actions_box.add_theme_constant_override("separation", 10)
	bottom.add_child(_actions_box)


func _refresh_ui() -> void :
	if not TravelRunService.is_active(RunData):
		_top_lbl.text = "旅行无尽模式未激活"
		return
	var st: = TravelRunService.get_state(RunData)
	var r: = maxi(1, int(st.get("round", 1)))
	var scene: = TravelSceneCatalog.get_scene(str(st.get("scene_id", "sun_frontyard")))
	var snap: Array = st.get("board_snapshot", []) as Array if st.get("board_snapshot") is Array else []
	var max_hp: = RunModifierHelper.get_max_lives(RunData)
	var h_name: = BrainTraitCatalog.resolve_display_name(RunData.selected_brain_id, RunData.selected_hero_id, DataRegistry)
	var best_r: = maxi(int(st.get("max_cleared_round", 0)), TravelRecordService.get_best_round())
	var boss_pen: int = VitalityEconomyService.get_next_boss_penalty(RunData)
	_top_lbl.text = "R%d/%d  %s  %s  ♥%d/%d  首领-%d♥  %dG  Lv.%d  %d株" % [
		r, best_r, str(scene.get("name", "")), h_name, RunData.run_lives, max_hp, boss_pen, RunData.gold, RunData.player_level, snap.size()
	]
	_next_node = TravelRoundDirector.build_round_node(RunData, DataRegistry)
	_next_title_lbl.text = _next_node.node_name
	var prev_lines: Array[String] = [_next_node.wave_summary, _next_node.tactical_tip, "", "敌军预告："]
	for zp in _next_node.zombie_preview.slice(0, 7):
		var d: = zp as Dictionary
		prev_lines.append("  · %s%s" % [str(d.get("name", "")), " [首领]" if bool(d.get("is_boss", false)) else ""])
	_next_desc_lbl.text = "\n".join(prev_lines)

	var c_ids: = TravelEnemyContracts.get_active(RunData)
	var c_lines: Array[String] = ["危险契约 · %d" % c_ids.size()]
	if c_ids.is_empty():
		c_lines.append("  暂无")
	else:
		for cid in c_ids:
			var cd: = TravelEnemyContracts.get_contract_def(cid)
			c_lines.append("  · 【%s】%s" % [str(cd.get("name", cid)), str(cd.get("threat", ""))])
	_contracts_lbl.text = "\n".join(c_lines)

	_render_cycle_strip((r - 1) % 6 + 1)
	_render_board_preview(snap)
	_render_actions(st)
	TravelSaveService.save_travel(RunData)


func _render_cycle_strip(slot: int) -> void :
	for c in _cycle_box.get_children(): c.queue_free()
	var labels: = ["1 遭遇", "2 主题", "3 精英·迁移", "4 适应", "5 高危", "6 首领·圣物"]
	for i in range(6):
		var p: = Panel.new();p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cur: = (i + 1) == slot
		var done: = (i + 1) < slot
		var bd: = Color(0.86, 0.60, 0.10) if cur else (Pvz1UiStyle.INK_GREEN if done else Pvz1UiStyle.CARD_RIM)
		var bg: = Pvz1UiStyle.PAPER_BG if cur else (Color(0.84, 0.94, 0.80) if done else Pvz1UiStyle.CARD_BG)
		p.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(bd, 4, 4, bg))
		var l: = _make_lbl(labels[i], 14, Pvz1UiStyle.INK_DARK if cur else (Pvz1UiStyle.INK_GREEN if done else Pvz1UiStyle.INK_MUTED), HORIZONTAL_ALIGNMENT_CENTER)
		l.set_anchors_preset(Control.PRESET_FULL_RECT);l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l);_cycle_box.add_child(p)


func _render_board_preview(snap: Array) -> void :
	for c in _board_grid.get_children(): c.queue_free()
	var cell_map: Dictionary = {}
	for item in snap:
		if item is Dictionary:
			var d: = item as Dictionary
			var key: = "%d_%d" % [int(d.get("row", 0)), int(d.get("col", 0))]
			if not cell_map.has(key) or str(d.get("slot", "main")) == "main":
				cell_map[key] = d
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			var box: = Panel.new();box.custom_minimum_size = Vector2(64, 60)
			var key: = "%d_%d" % [r, c]
			if cell_map.has(key):
				var e: Dictionary = cell_map[key] as Dictionary
				var star: = int(e.get("star", 1))
				var scol: Color = StatPipeline.get_star_color(star)
				box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(scol.darkened(0.18), 2, 2, Pvz1UiStyle.PAPER_BG))
				var tex: = TextureRect.new();tex.position = Vector2(10, 3);tex.size = Vector2(44, 38)
				tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tex.texture = VisualAssets.get_plant_portrait(str(e.get("plant_id", "")));box.add_child(tex)
				var sl: = _make_lbl("%d★" % star, 13, scol.darkened(0.35), HORIZONTAL_ALIGNMENT_CENTER)
				sl.position = Vector2(2, 40);sl.size = Vector2(60, 18);box.add_child(sl)
			else:
				var is_canal: = str(TravelRunService.get_state(RunData).get("scene_id", "")) in ["pool_canal", "moonlit_pool"] and r == 2
				var bg_c: = Color(0.56, 0.84, 0.96, 0.88) if is_canal else Color(0.76, 0.86, 0.64, 0.84)
				var bd_c: = Color(0.26, 0.56, 0.78, 0.85) if is_canal else Color(0.46, 0.62, 0.34, 0.72)
				box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(bd_c, 2, 2, bg_c))
			_board_grid.add_child(box)


func _render_actions(st: Dictionary) -> void :
	for c in _actions_box.get_children(): c.queue_free()
	var pend_mig: = bool(st.get("pending_migration", false)) and TravelSceneCatalog.SCENES.size() >= 2
	var last_st: Dictionary = RunData.last_wave_settlement
	var hints: Array[String] = []
	if bool(last_st.get("travel_boss_escaped", false)):
		hints.append("上轮首领重罚逃生（-%d♥，当轮金币/经验/圣物已没收）" % int(last_st.get("escape_penalty", 0)))
	if pend_mig:
		hints.append("请先选择下一站")
	_hint_lbl.text = " · ".join(hints)
	if int(RunData.pending_level_ups) > 0:
		_add_btn("大脑进化(%d)" % int(RunData.pending_level_ups), false, func() -> void : TravelHubOverlays.open_chip_modal(self, RunData, _refresh_ui))
	if bool(st.get("pending_boss_relic", false)):
		_add_btn("领取圣物", true, func() -> void : TravelHubOverlays.open_relic_modal(self, RunData, _refresh_ui))
	if bool(st.get("pending_contract", false)):
		_add_btn("危险契约", false, func() -> void : TravelHubOverlays.open_contract_modal(self, RunData, DataRegistry, _refresh_ui))
	if pend_mig:
		_add_btn("选择下一站", true, func() -> void : TravelHubOverlays.open_migration_modal(self, RunData, DataRegistry, _refresh_ui))
	if bool(st.get("shop_open", false)):
		_add_btn("进入商店", false, _on_open_shop)
	var cur_r: int = maxi(1, int(st.get("round", 1)))
	if int(st.get("camp_used_round", 0)) != cur_r:
		_add_btn("营地工坊", false, func() -> void:
			CampRestOverlay.open(self, RunData, func() -> void:
				var cur_st: Dictionary = TravelRunService.get_state(RunData)
				cur_st["camp_used_round"] = cur_r
				TravelRunService.set_state(RunData, cur_st)
				_refresh_ui()
			, true)
		)
	if CampRestService.has_tier4_branch_plant(RunData):
		_add_btn("4阶改造", false, _on_open_tier4)
	var go_btn: = _add_btn("出战", true, _on_launch_battle)
	go_btn.disabled = pend_mig
	_add_btn("返回主菜单", false, func() -> void : TravelSaveService.save_travel(RunData);get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))


func _add_btn(txt: String, cta: bool, cb: Callable) -> Button:
	var b: = Button.new();b.text = txt;b.size_flags_horizontal = Control.SIZE_EXPAND_FILL;b.custom_minimum_size = Vector2(118, 50)
	b.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	if cta: VisualAssets.apply_cta_button_style(b)
	else: VisualAssets.apply_stone_button_style(b)
	VisualAssets.add_hover_pop(b, 1.03);b.pressed.connect(cb);_actions_box.add_child(b)
	return b


func _on_open_shop() -> void :
	var st: = TravelRunService.get_state(RunData); var r: = maxi(1, int(st.get("round", 1)))
	if int(st.get("shop_visited_round", 0)) != r:
		st["shop_visited_round"] = r;TravelRunService.set_state(RunData, st)
		RunData.shop_discount_mult = 1.0;RunData.shop_offer_count = 5;RunData.shop_heal_used = false
		RunData.free_rerolls = maxi(1, RunData.free_rerolls) if AscensionConfig.has_free_shop_reroll(RunData) else 0
	TravelSaveService.save_travel(RunData);get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")


func _on_open_tier4() -> void :
	Tier4BranchModal.open(self, RunData, _refresh_ui)


func _on_launch_battle() -> void :
	if _seed_chooser != null and is_instance_valid(_seed_chooser): return
	var node: = TravelRunService.prepare_next_battle(RunData, DataRegistry)
	_seed_chooser = SeedChooserOverlay.open_for_node(self, node, func(lo: Array[String]) -> void :
		RunData.set_battle_loadout(lo)
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		SaveLifecycleHelper.on_app_background(get_tree(), "travel")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.close_top_overlay_in(self):
		TravelSaveService.save_travel(RunData);get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = false, on_wood: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = align;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz), maxi(22, sz + 4)));l.add_theme_color_override("font_color", col)
	if on_wood:
		l.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)
		l.add_theme_constant_override("outline_size", 2)
	else:
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 0)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
