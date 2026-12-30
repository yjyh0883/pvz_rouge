extends CanvasLayer
class_name SeedChooserOverlay

signal battle_confirmed(loadout: Array[String])
signal closed()

const BOARD_SIZE: Vector2 = Vector2(662.0, 594.0)

var _node: MapNode = null
var _configure_only: bool = false
var _selected: Array[String] = []
var _card_slots: int = LoadoutService.BASE_CARD_SLOTS
var _show_locked: bool = false

var _bank_panel: Panel = null
var _bank_box: HBoxContainer
var _board_bg: NinePatchRect = null
var _board_title: Label = null
var _board_scroll: ScrollContainer = null
var _board_grid: GridContainer
var _info_sheet: Panel = null
var _adv_scroll: ScrollContainer = null
var _advisor_lbl: Label
var _zombie_box: Control
var _back_btn: Button = null
var _clear_btn: Button = null
var _auto_btn: Button = null
var _rock_btn: Button
var _status_lbl: Label
var _right_panel: Panel
var _backdrop_root: Control = null
var _hover_pill: Panel = null
var _hover_lbl: Label = null


static func open_for_node(parent: Node, node: MapNode, on_confirm: Callable, configure_only: bool = false) -> SeedChooserOverlay:
	var ov: SeedChooserOverlay = SeedChooserOverlay.new()
	ov._node = node; ov._configure_only = configure_only
	if on_confirm.is_valid(): ov.battle_confirmed.connect(on_confirm)
	parent.add_child(ov)
	return ov


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("debug_seed_chooser")
	_card_slots = clampi(RunData.card_slots, LoadoutService.BASE_CARD_SLOTS, LoadoutService.MAX_CARD_SLOTS)
	if RunData.battle_loadout.is_empty():
		var remembered: Array[String] = LoadoutMemory.get_usable_last(CheatLoadoutTools.selection_deck(RunData), _card_slots)
		_selected = remembered if not remembered.is_empty() else LoadoutService.sanitize_loadout(CheatLoadoutTools.selection_deck(RunData), [], _card_slots)
	else:
		_selected = LoadoutService.sanitize_loadout(CheatLoadoutTools.selection_deck(RunData), RunData.battle_loadout, _card_slots)
	_build_ui()
	_refresh_all()
	_apply_layout()
	var vp: Viewport = get_viewport()
	if vp != null and not bool(get_meta("_street_vp_bound", false)):
		set_meta("_street_vp_bound", true)
		var ws: WeakRef = weakref(self)
		vp.size_changed.connect(func() -> void:
			var ov: SeedChooserOverlay = ws.get_ref() as SeedChooserOverlay
			if ov != null: ov._apply_layout())


func _apply_layout() -> void:
	SeedStreetStageHelper.apply_responsive_layout(_backdrop_root, _bank_panel, _board_bg, _right_panel, get_viewport())


func _build_ui() -> void:
	_backdrop_root = SeedStreetStageHelper.mount_lawn_backdrop(self, _node)
	var slot_w: float = SeedChooserRenderer.get_bank_slot_width(_card_slots)
	var content_w: float = float(_card_slots) * slot_w + float(maxi(0, _card_slots - 1)) * 6.0
	var bank_w: float = content_w + 20.0

	var bank: Panel = Panel.new()
	bank.name = "SeedBankBar"
	bank.position = Vector2(8, 8); bank.size = Vector2(bank_w, 102)
	bank.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	_bank_panel = bank; add_child(bank)

	_bank_box = HBoxContainer.new()
	_bank_box.position = Vector2(10, 9); _bank_box.size = Vector2(content_w, 84)
	_bank_box.add_theme_constant_override("separation", 6); bank.add_child(_bank_box)

	var board_bg := NinePatchRect.new()
	board_bg.name = "SeedChooserBoard"
	board_bg.position = Vector2(8, 114); board_bg.size = BOARD_SIZE
	board_bg.texture = VisualAssets.get_texture("res://assets/ui/seed_chooser/SeedChooser_Background.png")
	board_bg.patch_margin_left = 68; board_bg.patch_margin_right = 68
	board_bg.patch_margin_top = 42; board_bg.patch_margin_bottom = 16
	board_bg.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	board_bg.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
	board_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_board_bg = board_bg; add_child(board_bg)

	_board_title = SeedChooserRenderer.make_lbl("调整出战卡组" if _configure_only else "选择你的植物", 21, Color(1.0, 0.90, 0.44), HORIZONTAL_ALIGNMENT_CENTER)
	_board_title.add_theme_font_size_override("font_size", FontStyles.sz(21, 23, 25))
	_board_title.position = Vector2(96, 5); _board_title.size = Vector2(470, 32)
	SeedChooserRenderer.clean_lbl_style(_board_title, true, 3); board_bg.add_child(_board_title)

	_board_scroll = ScrollContainer.new()
	_board_scroll.position = Vector2(22, 48); _board_scroll.size = Vector2(618, 466)
	_board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board_bg.add_child(_board_scroll)
	TouchScrollGestureController.attach(_board_scroll)

	_board_grid = GridContainer.new(); _board_grid.columns = SeedChooserRenderer.BOARD_COLS
	_board_grid.add_theme_constant_override("h_separation", 6); _board_grid.add_theme_constant_override("v_separation", 6)
	_board_scroll.add_child(_board_grid)

	_info_sheet = Panel.new(); _info_sheet.name = "InfoSheet"
	_info_sheet.position = Vector2(22, 470); _info_sheet.size = Vector2(618, 48)
	_info_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE; _info_sheet.visible = false
	_info_sheet.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel(Color(0.98, 0.95, 0.86, 0.99), Color(0.64, 0.46, 0.22, 1.0)))
	board_bg.add_child(_info_sheet)

	_advisor_lbl = Pvz1UiStyle.make_ink_label("", 15, 18, Pvz1UiStyle.INK_GREEN, true, true)
	_adv_scroll = FontStyles.reading_scroll(board_bg, _advisor_lbl, Vector2(30, 474), Vector2(602, 40))
	_adv_scroll.visible = false

	_status_lbl = SeedChooserRenderer.make_lbl("", 15, Color(1.0, 0.88, 0.38), HORIZONTAL_ALIGNMENT_CENTER)
	_status_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 19))
	_status_lbl.position = Vector2(22, 494); _status_lbl.size = Vector2(618, 24); _status_lbl.visible = false; board_bg.add_child(_status_lbl)

	_back_btn = _make_chooser_btn("返回", Vector2(22, 530), Vector2(96, 44), true)
	_back_btn.pressed.connect(_close); board_bg.add_child(_back_btn)
	_clear_btn = _make_chooser_btn("清空", Vector2(126, 530), Vector2(96, 44), true)
	_clear_btn.pressed.connect(func() -> void: _selected.clear(); _status_lbl.text = ""; _refresh_all()); board_bg.add_child(_clear_btn)
	_auto_btn = _make_chooser_btn("智能补齐", Vector2(230, 530), Vector2(122, 44), true)
	_auto_btn.pressed.connect(func() -> void:
		_selected = LoadoutService.auto_fill_recommended(CheatLoadoutTools.selection_deck(RunData), _selected, _card_slots, _node); _status_lbl.text = ""; _refresh_all()
	); board_bg.add_child(_auto_btn)

	_rock_btn = _make_chooser_btn("保存阵容" if _configure_only else "一起摇滚吧！", Vector2(366, 527), Vector2(274, 50), false)
	_rock_btn.add_theme_font_size_override("font_size", FontStyles.sz(21, 23, 26))
	_rock_btn.pressed.connect(_on_confirm_pressed); board_bg.add_child(_rock_btn)

	var right_p: Panel = Panel.new(); right_p.position = Vector2(684, 0); right_p.size = Vector2(596, 720)
	right_p.mouse_filter = Control.MOUSE_FILTER_IGNORE; right_p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_right_panel = right_p; add_child(right_p)
	var hp_d: Dictionary = SeedStreetStageHelper.make_street_pill(right_p, "StreetHoverPill", "", Color(0.24, 0.14, 0.06, 0.94), Color(1.0, 0.86, 0.36, 0.96), Color(1.0, 0.96, 0.80), 14, false)
	_hover_pill = hp_d["panel"] as Panel; _hover_lbl = hp_d["label"] as Label
	_zombie_box = Control.new(); _zombie_box.name = "StreetZombieStage"
	_zombie_box.position = Vector2.ZERO; _zombie_box.size = right_p.size
	_zombie_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; right_p.add_child(_zombie_box)
	SeedStreetStageHelper.populate_street_zombies(_zombie_box, _node, _hover_pill, _hover_lbl, null, _open_zombie_intel)


func _refresh_all() -> void:
	SeedPlantDetailCard.hide_card(self)
	_rock_btn.disabled = _selected.is_empty()
	var by_id: Dictionary = _deck_map()
	SeedChooserRenderer.render_bank_slots(_bank_box, _selected, _card_slots, by_id, _on_remove_slot, _on_board_card_inspect)
	SeedChooserRenderer.render_board_plants(_board_grid, _selected, by_id, _toggle_plant, _show_locked, _on_board_card_inspect, _on_board_card_inspect)
	EnvAdaptUiHelper.sync_seed_chooser_graft_bar(self, _right_panel, _selected)
	_refresh_advisor()
	_sync_board_layout()


func _sync_board_layout() -> void:
	_board_bg.size = BOARD_SIZE
	_board_title.text = "调整出战卡组" if _configure_only else "选择你的植物"
	var bottom_y: float = 520.0
	var has_st: bool = _status_lbl.text.strip_edges() != ""
	_status_lbl.visible = has_st
	if has_st:
		_status_lbl.position = Vector2(22.0, bottom_y - 26.0); _status_lbl.size = Vector2(618.0, 24.0)
		bottom_y -= 28.0
	var has_adv: bool = _advisor_lbl.text.strip_edges() != ""
	_info_sheet.visible = has_adv; _adv_scroll.visible = has_adv
	if has_adv:
		_info_sheet.position = Vector2(22.0, bottom_y - 50.0); _info_sheet.size = Vector2(618.0, 48.0)
		_adv_scroll.position = Vector2(30.0, bottom_y - 46.0); _adv_scroll.size = Vector2(602.0, 40.0)
		bottom_y -= 54.0
	_board_scroll.visible = true
	_board_scroll.position = Vector2(22.0, 48.0)
	_board_scroll.size = Vector2(618.0, clampf(bottom_y - 54.0, 320.0, 466.0))


func _on_board_card_inspect(pid: String, card: Control, touch_modal: bool = false) -> void:
	if pid == "" or card == null or not is_instance_valid(card):
		if not touch_modal: SeedPlantDetailCard.hide_card(self)
		return
	var deck_src: Array = CheatLoadoutTools.selection_deck(RunData)
	var slot: Dictionary = _deck_map().get(pid, {}) as Dictionary
	SeedPlantDetailCard.show_for_plant(self, pid, slot, deck_src, RunData, _board_bg, _right_panel, touch_modal)


func _on_remove_slot(idx: int) -> void:
	if idx >= 0 and idx < _selected.size():
		Sfx.play("seed_lift", 0.04, -3.0); _selected.remove_at(idx); _status_lbl.text = ""; _refresh_all()


func _toggle_plant(pid: String) -> void:
	if pid in _selected:
		Sfx.play("seed_lift", 0.04, -3.0); _selected.erase(pid); _status_lbl.text = ""
	elif _selected.size() < _card_slots:
		Sfx.play("seed_lift", 0.04, -3.0); _selected.append(pid); _status_lbl.text = ""
	else:
		Sfx.play("ui_error", 0.03); _status_lbl.text = "卡槽已满 %d/%d" % [_selected.size(), _card_slots]; _sync_board_layout(); return
	_refresh_all()


func _refresh_advisor() -> void:
	var sim_deck: Array[Dictionary] = LoadoutService.resolve_battle_deck(CheatLoadoutTools.selection_deck(RunData), _selected, _card_slots, true)
	if _node != null and _node.is_combat_node():
		var adv: Dictionary = DeckAdvisor.analyze_node_warnings(sim_deck, _node, RunData.owned_items)
		var warn: bool = bool(adv.get("has_warning", false))
		_advisor_lbl.text = str(adv.get("summary", "")) if warn else ""
		_advisor_lbl.add_theme_color_override("font_color", Color(0.62, 0.12, 0.04, 1.0))
	else:
		_advisor_lbl.text = ""


func _on_confirm_pressed() -> void:
	if _selected.is_empty(): return
	Sfx.play("ui_click", 0.04)
	var out: Array[String] = _selected.duplicate()
	if CheatLoadoutTools.can_use_free_cards(): CheatLoadoutTools.commit_selected(RunData, out)
	else: LoadoutMemory.save_last(out)
	battle_confirmed.emit(out); queue_free()


func _open_zombie_intel(initial_zid: String = "") -> void:
	if _node != null and _node.is_combat_node():
		BattleZombieIntelOverlay.open(self, _node, initial_zid, _selected, 98)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) != null or MobileViewportHelper.is_back_consumed_this_frame():
			return
		if SeedPlantDetailCard.is_open(self):
			SeedPlantDetailCard.hide_card(self); MobileViewportHelper.mark_back_consumed(); return
		_close()


func _close() -> void: closed.emit(); queue_free()


func _deck_map() -> Dictionary:
	var out: Dictionary = {}
	for s in CheatLoadoutTools.selection_deck(RunData):
		var ns: Dictionary = PlantGrowthService.normalize_slot(s as Dictionary)
		out[str(ns["plant_id"])] = ns
	return out


func _make_chooser_btn(txt: String, pos: Vector2, sz: Vector2, small: bool) -> Button:
	var btn: Button = Button.new(); btn.position = pos; btn.size = sz; btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20) if small else FontStyles.sz(21, 23, 26))
	if small: AlmanacBookHelper.apply_disabled_stone_contrast(btn)
	else: VisualAssets.apply_cta_button_style(btn)
	return btn
