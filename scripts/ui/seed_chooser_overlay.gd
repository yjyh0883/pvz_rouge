extends CanvasLayer
class_name SeedChooserOverlay

signal battle_confirmed(loadout: Array[String])
signal closed()

var _node: MapNode = null
var _configure_only: bool = false
var _selected: Array[String] = []
var _card_slots: int = LoadoutService.BASE_CARD_SLOTS
var _show_locked: bool = false

var _slot_cap_lbl: Label
var _bank_box: HBoxContainer
var _board_grid: GridContainer
var _advisor_lbl: Label
var _synergy_lbl: Label
var _zombie_box: GridContainer
var _rock_btn: Button
var _last_btn: Button
var _intel_btn: Button
var _status_lbl: Label
var _right_panel: Panel


static func open_for_node(parent: Node, node: MapNode, on_confirm: Callable, configure_only: bool = false) -> SeedChooserOverlay:
	var ov: = SeedChooserOverlay.new()
	ov._node = node; ov._configure_only = configure_only
	if on_confirm.is_valid(): ov.battle_confirmed.connect(on_confirm)
	parent.add_child(ov)
	return ov


func _ready() -> void :
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("debug_seed_chooser")
	_card_slots = clampi(RunData.card_slots, LoadoutService.BASE_CARD_SLOTS, LoadoutService.MAX_CARD_SLOTS)
	if RunData.battle_loadout.is_empty():
		var remembered: = LoadoutMemory.get_usable_last(CheatLoadoutTools.selection_deck(RunData), _card_slots)
		_selected = remembered if not remembered.is_empty() else LoadoutService.sanitize_loadout(CheatLoadoutTools.selection_deck(RunData), [], _card_slots)
	else:
		_selected = LoadoutService.sanitize_loadout(CheatLoadoutTools.selection_deck(RunData), RunData.battle_loadout, _card_slots)
	_build_ui()
	_refresh_all()
	MobileViewportHelper.attach_centered_layout(self)


func _build_ui() -> void :
	var dim: = ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.03, 0.78); add_child(dim)

	var bank: = NinePatchRect.new()
	bank.position = Vector2(24, 10); bank.size = Vector2(1232, 96)
	bank.texture = VisualAssets.get_texture("res://assets/ui/seed_bank.png")
	bank.patch_margin_left = 80; bank.patch_margin_top = 9; bank.patch_margin_right = 12; bank.patch_margin_bottom = 9
	add_child(bank)

	var cap_box: = Panel.new()
	cap_box.position = Vector2(5, 8); cap_box.size = Vector2(76, 80); cap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Color(0.24, 0.15, 0.07, 0.96), Color(0.76, 0.56, 0.22, 1.0), 6))
	bank.add_child(cap_box)
	var cap_title: = SeedChooserRenderer.make_lbl("出战", 16, Color(1.0, 0.96, 0.82), HORIZONTAL_ALIGNMENT_CENTER)
	cap_title.position = Vector2(2, 8); cap_title.size = Vector2(72, 24)
	SeedChooserRenderer.clean_lbl_style(cap_title, false, 0); cap_box.add_child(cap_title)
	_slot_cap_lbl = SeedChooserRenderer.make_lbl("6/6", 23, Color(1.0, 0.94, 0.40), HORIZONTAL_ALIGNMENT_CENTER)
	_slot_cap_lbl.position = Vector2(2, 34); _slot_cap_lbl.size = Vector2(72, 38)
	SeedChooserRenderer.clean_lbl_style(_slot_cap_lbl, true, 0); cap_box.add_child(_slot_cap_lbl)

	_bank_box = HBoxContainer.new()
	_bank_box.position = Vector2(86, 8); _bank_box.size = Vector2(1134, 80)
	_bank_box.add_theme_constant_override("separation", 6); bank.add_child(_bank_box)

	var board_bg: = TextureRect.new()
	board_bg.position = Vector2(24, 114); board_bg.size = Vector2(786, 594)
	board_bg.texture = VisualAssets.get_texture("res://assets/ui/seed_chooser/SeedChooser_Background.png")
	board_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; board_bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(board_bg)

	var board_title: = SeedChooserRenderer.make_lbl("出战选择", 22, Color(1.0, 0.95, 0.50), HORIZONTAL_ALIGNMENT_CENTER)
	board_title.position = Vector2(150, 10); board_title.size = Vector2(486, 30)
	SeedChooserRenderer.clean_lbl_style(board_title, true, 3); board_bg.add_child(board_title)

	var board_scroll: = ScrollContainer.new()
	board_scroll.position = Vector2(26, 48); board_scroll.size = Vector2(734, 448)
	board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board_bg.add_child(board_scroll)
	TouchScrollGestureController.attach(board_scroll)

	_board_grid = GridContainer.new(); _board_grid.columns = 6
	_board_grid.add_theme_constant_override("h_separation", 10); _board_grid.add_theme_constant_override("v_separation", 10)
	board_scroll.add_child(_board_grid)

	_status_lbl = SeedChooserRenderer.make_lbl("", 14, Color(1.0, 0.88, 0.38), HORIZONTAL_ALIGNMENT_CENTER)
	_status_lbl.position = Vector2(26, 502); _status_lbl.size = Vector2(734, 22); board_bg.add_child(_status_lbl)

	var back_btn: = _make_chooser_btn("返回", Vector2(26, 530), Vector2(102, 46), true)
	back_btn.pressed.connect(_close); board_bg.add_child(back_btn)
	var clear_btn: = _make_chooser_btn("清空", Vector2(138, 530), Vector2(102, 46), true)
	clear_btn.pressed.connect(func() -> void: _selected.clear(); _status_lbl.text = ""; _refresh_all()); board_bg.add_child(clear_btn)
	var auto_btn: = _make_chooser_btn("智能补齐", Vector2(250, 530), Vector2(118, 46), true)
	auto_btn.pressed.connect(func() -> void:
		_selected = LoadoutService.auto_fill_recommended(CheatLoadoutTools.selection_deck(RunData), _selected, _card_slots, _node); _status_lbl.text = ""; _refresh_all()
	); board_bg.add_child(auto_btn)
	_last_btn = _make_chooser_btn("上次选卡", Vector2(378, 530), Vector2(124, 46), true)
	_last_btn.name = "LastLoadoutButton"
	_last_btn.pressed.connect(_on_load_last_pressed)
	board_bg.add_child(_last_btn)

	_rock_btn = _make_chooser_btn("保存阵容" if _configure_only else "一起摇滚吧！", Vector2(516, 526), Vector2(244, 54), false)
	_rock_btn.add_theme_font_size_override("font_size", FontStyles.sz(21, 23, 26))
	_rock_btn.pressed.connect(_on_confirm_pressed); board_bg.add_child(_rock_btn)

	var right_p: = Panel.new(); right_p.position = Vector2(822, 114); right_p.size = Vector2(434, 594)
	right_p.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	_right_panel = right_p; add_child(right_p)

	var rt: = SeedChooserRenderer.make_lbl(_node.node_name if _node != null else "当前出战阵容预览", 23, Color(1.0, 0.95, 0.54), HORIZONTAL_ALIGNMENT_LEFT, true)
	rt.name = "NodeTitleLbl"; rt.position = Vector2(16, 10); rt.size = Vector2(402, 34)
	SeedChooserRenderer.clean_lbl_style(rt, true, 2); right_p.add_child(rt)
	var env_txt: = ("%s · %s · %s" % [_node.get_time_label(), _node.get_terrain_label(), str(_node.env_hazard.get("name", "晴朗"))]) if (_node != null and _node.is_combat_node()) else ""
	var re: = SeedChooserRenderer.make_lbl(env_txt, 17, Color(0.99, 0.97, 0.90), HORIZONTAL_ALIGNMENT_LEFT, true)
	re.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 21))
	re.position = Vector2(16, 44); re.size = Vector2(402, 30); right_p.add_child(re)

	var info_sheet: = Panel.new(); info_sheet.name = "InfoSheet"
	info_sheet.position = Vector2(14, 78); info_sheet.size = Vector2(406, 128)
	info_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_sheet.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel(Color(0.98, 0.95, 0.86, 0.99), Color(0.64, 0.46, 0.22, 1.0)))
	right_p.add_child(info_sheet)

	_advisor_lbl = Pvz1UiStyle.make_ink_label("", 17, 20, Pvz1UiStyle.INK_GREEN, true, true)
	FontStyles.reading_scroll(right_p, _advisor_lbl, Vector2(26, 86), Vector2(382, 56))
	_synergy_lbl = Pvz1UiStyle.make_ink_label("", 17, 20, Color(0.32, 0.16, 0.02, 1.0), true, true)
	FontStyles.reading_scroll(right_p, _synergy_lbl, Vector2(26, 144), Vector2(382, 54))

	var zh_txt: = ("本关出没僵尸 (%d种)" % _node.zombie_preview.size()) if (_node != null and _node.is_combat_node() and not _node.zombie_preview.is_empty()) else "本关出没僵尸"
	var zh: = SeedChooserRenderer.make_lbl(zh_txt, 18, Color(1.0, 0.94, 0.54))
	zh.position = Vector2(16, 214); zh.size = Vector2(280, 30); right_p.add_child(zh)
	_intel_btn = Button.new(); _intel_btn.name = "SeedZombieIntelBtn"
	_intel_btn.text = "查看详情"; _intel_btn.position = Vector2(298, 212); _intel_btn.size = Vector2(120, 36)
	_intel_btn.focus_mode = Control.FOCUS_NONE
	_intel_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	PauseMenu.apply_pvz_stone_button(_intel_btn, Color(0.96, 0.92, 0.74), Color(1.0, 0.98, 0.82), true)
	_intel_btn.visible = _node != null and _node.is_combat_node() and not _node.zombie_preview.is_empty()
	_intel_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); _open_zombie_intel(""))
	right_p.add_child(_intel_btn)

	var z_scroll: = ScrollContainer.new()
	z_scroll.position = Vector2(16, 254); z_scroll.size = Vector2(402, 326)
	z_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_p.add_child(z_scroll)
	TouchScrollGestureController.attach(z_scroll)

	_zombie_box = GridContainer.new(); _zombie_box.columns = 2
	_zombie_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zombie_box.add_theme_constant_override("h_separation", 8); _zombie_box.add_theme_constant_override("v_separation", 8)
	z_scroll.add_child(_zombie_box)
	SeedChooserRenderer.populate_zombie_preview(_zombie_box, _node, _open_zombie_intel)


func _refresh_all() -> void :
	_slot_cap_lbl.text = "%d/%d" % [_selected.size(), _card_slots]
	_rock_btn.disabled = _selected.is_empty()
	if _last_btn != null:
		var usable: = LoadoutMemory.get_usable_last(CheatLoadoutTools.selection_deck(RunData), _card_slots)
		_last_btn.disabled = usable.is_empty()
		_last_btn.tooltip_text = ""
	var by_id: = _deck_map()
	SeedChooserRenderer.render_bank_slots(_bank_box, _selected, _card_slots, by_id, _on_remove_slot)
	SeedChooserRenderer.render_board_plants(_board_grid, _selected, by_id, _toggle_plant, _show_locked)
	EnvAdaptUiHelper.sync_seed_chooser_graft_bar(self, _right_panel, _selected)
	_refresh_advisor()


func _on_load_last_pressed() -> void :
	var raw_last: = LoadoutMemory.get_raw_last()
	var usable: = LoadoutMemory.get_usable_last(CheatLoadoutTools.selection_deck(RunData), _card_slots)
	if usable.is_empty():
		Sfx.play("ui_error", 0.03); _status_lbl.text = "暂无匹配当前卡库的上次选卡"; return
	Sfx.play("seed_lift", 0.04, -3.0); _selected = usable
	var missed: = maxi(0, raw_last.size() - usable.size())
	_status_lbl.text = ("已载入 %d/%d" % [usable.size(), _card_slots]) if missed == 0 else ("已载入 %d 张" % usable.size())
	_refresh_all()


func _on_remove_slot(idx: int) -> void :
	if idx >= 0 and idx < _selected.size():
		Sfx.play("seed_lift", 0.04, -3.0); _selected.remove_at(idx); _status_lbl.text = ""; _refresh_all()


func _toggle_plant(pid: String) -> void :
	if pid in _selected:
		Sfx.play("seed_lift", 0.04, -3.0); _selected.erase(pid); _status_lbl.text = ""
	elif _selected.size() < _card_slots:
		Sfx.play("seed_lift", 0.04, -3.0); _selected.append(pid); _status_lbl.text = ""
	else:
		Sfx.play("ui_error", 0.03); _status_lbl.text = "卡槽已满 %d/%d" % [_selected.size(), _card_slots]; return
	_refresh_all()


func _refresh_advisor() -> void :
	var sim_deck: = LoadoutService.resolve_battle_deck(CheatLoadoutTools.selection_deck(RunData), _selected, _card_slots, true)
	if _node != null and _node.is_combat_node():
		var adv: = DeckAdvisor.analyze_node_warnings(sim_deck, _node)
		var warn: = bool(adv.get("has_warning", false))
		_advisor_lbl.text = str(adv.get("summary", ""))
		_advisor_lbl.add_theme_color_override("font_color", Color(0.62, 0.12, 0.04, 1.0) if warn else Pvz1UiStyle.INK_GREEN)
	else:
		_advisor_lbl.text = "已选 %d / %d" % [_selected.size(), _card_slots]
		_advisor_lbl.add_theme_color_override("font_color", Pvz1UiStyle.INK_GREEN)
	var syn: = StatPipeline.get_tag_synergy_bonuses(sim_deck, RunData.owned_items)
	var labels: Array = syn.get("labels", [])
	_synergy_lbl.text = "激活羁绊：" + " | ".join(labels) if not labels.is_empty() else "未激活羁绊"
	var adv_sc: ScrollContainer = _advisor_lbl.get_parent() as ScrollContainer
	var syn_sc: ScrollContainer = _synergy_lbl.get_parent() as ScrollContainer
	if adv_sc != null and syn_sc != null:
		if _advisor_lbl.text.strip_edges() == "":
			adv_sc.visible = false
			syn_sc.position = Vector2(26, 88); syn_sc.size = Vector2(382, 108)
		else:
			adv_sc.visible = true
			adv_sc.position = Vector2(26, 86); adv_sc.size = Vector2(382, 56)
			syn_sc.position = Vector2(26, 144); syn_sc.size = Vector2(382, 54)


func _on_confirm_pressed() -> void :
	if _selected.is_empty(): return
	Sfx.play("ui_click", 0.04)
	var out: Array[String] = _selected.duplicate()
	if CheatLoadoutTools.can_use_free_cards(): CheatLoadoutTools.commit_selected(RunData, out)
	else: LoadoutMemory.save_last(out)
	battle_confirmed.emit(out); queue_free()


func _open_zombie_intel(initial_zid: String = "") -> void :
	if _node != null and _node.is_combat_node():
		BattleZombieIntelOverlay.open(self, _node, initial_zid, _selected, 98)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) != null or MobileViewportHelper.is_back_consumed_this_frame():
			return
		_close()


func _close() -> void : closed.emit(); queue_free()


func _deck_map() -> Dictionary:
	var out: Dictionary = {}
	for s in CheatLoadoutTools.selection_deck(RunData):
		var ns: = PlantGrowthService.normalize_slot(s as Dictionary)
		out[str(ns["plant_id"])] = ns
	return out


func _make_chooser_btn(txt: String, pos: Vector2, sz: Vector2, small: bool) -> Button:
	var btn: = Button.new(); btn.position = pos; btn.size = sz; btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20) if small else FontStyles.sz(21, 23, 26))
	if small:
		AlmanacBookHelper.apply_disabled_stone_contrast(btn)
	else:
		VisualAssets.apply_cta_button_style(btn)
	return btn
