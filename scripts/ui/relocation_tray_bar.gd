extends CanvasLayer
class_name RelocationTrayBar



var entries: Array[Dictionary] = []
var selected_index: int = -1
var free_lily_grants: int = 0

var _gm: Node = null
var _rd: Node = null
var _panel: Panel = null
var _title_lbl: Label = null
var _cards_box: HBoxContainer = null
var _recycle_sel_btn: Button = null


func _init() -> void :
	name = "RelocationTray"
	layer = 55


func _node_autoload(aname: String) -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null(aname) if ml != null else null


func setup(gm: Node, rd: Node, relocated: Array) -> void :
	_gm = gm
	_rd = rd
	entries.clear()
	for raw in relocated:
		if raw is Dictionary:
			entries.append((raw as Dictionary).duplicate(true))
	selected_index = -1
	var scene_id: = str(TravelRunService.get_state(rd).get("scene_id", ""))
	free_lily_grants = 3 if scene_id in ["pool_canal", "moonlit_pool"] else 0
	if _panel == null:
		_build_ui()
	_refresh()


func _build_ui() -> void :
	_panel = Panel.new()
	_panel.position = Vector2(210, 588)
	_panel.size = Vector2(860, 152) if PlatformProfile.is_mobile() else Vector2(860, 120)
	if PlatformProfile.is_mobile():
		var safe := PlatformProfile.get_safe_margins_viewport(get_viewport())
		_panel.position.y = 720.0 - float(safe["bottom"]) - 82.0 - _panel.size.y
	_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.11, 0.06, 0.94), Color(0.86, 0.66, 0.24, 1.0)))
	add_child(_panel)
	MobileViewportHelper.attach_centered_layout(self)

	_title_lbl = Label.new()
	_title_lbl.position = Vector2(14, 8)
	_title_lbl.size = Vector2(540, 38) if PlatformProfile.is_mobile() else Vector2(540, 26)
	_title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 20))
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	_panel.add_child(_title_lbl)

	_recycle_sel_btn = Button.new()
	_recycle_sel_btn.text = "回收 +75%☀"
	_recycle_sel_btn.position = Vector2(574, 6)
	_recycle_sel_btn.size = Vector2(148, 40) if PlatformProfile.is_mobile() else Vector2(148, 28)
	_recycle_sel_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(12, 14, 16))
	VisualAssets.apply_stone_button_style(_recycle_sel_btn)
	_recycle_sel_btn.pressed.connect( func() -> void : recycle_selected(_gm))
	_panel.add_child(_recycle_sel_btn)

	var recycle_all_btn: = Button.new()
	recycle_all_btn.text = "全部回收"
	recycle_all_btn.position = Vector2(732, 6)
	recycle_all_btn.size = Vector2(114, 40) if PlatformProfile.is_mobile() else Vector2(114, 28)
	recycle_all_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(12, 14, 16))
	VisualAssets.apply_stone_button_style(recycle_all_btn)
	recycle_all_btn.pressed.connect( func() -> void : recycle_all(_gm))
	_panel.add_child(recycle_all_btn)

	var scroll: = ScrollContainer.new()
	scroll.position = Vector2(12, 50) if PlatformProfile.is_mobile() else Vector2(12, 38)
	scroll.size = Vector2(836, 96) if PlatformProfile.is_mobile() else Vector2(836, 76)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)

	_cards_box = HBoxContainer.new()
	_cards_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_cards_box)


func has_selection() -> bool:
	return visible and selected_index >= 0 and selected_index < entries.size()


func clear_selection() -> void :
	if selected_index != -1:
		selected_index = -1
		_refresh()


func try_place_selected(gm: Node, grid_pos: Vector2i) -> bool:
	if not has_selection():
		return false
	var use_gm: = gm if gm != null else _gm
	var grid: = use_gm.get("grid_manager") as Node if use_gm != null else null
	if grid == null or not grid.has_method("get_cell"):
		return false
	var cell: = grid.call("get_cell", grid_pos.y, grid_pos.x) as Node
	var dr: = _node_autoload("DataRegistry")
	if cell == null or dr == null:
		return false
	var entry: = entries[selected_index]
	var pd: = dr.call("get_plant", str(entry.get("plant_id", ""))) as PlantData
	if pd == null:
		return false

	var cap_chk: = BrainTraitService.can_place_more_plants(use_gm, pd)
	if not bool(cap_chk.get("ok", true)):
		_toast(use_gm, str(cap_chk.get("reason", "无法部署")), Color(1.0, 0.52, 0.36))
		return false

	var slot: = str(entry.get("slot", "main"))
	var is_carrier: = slot == "carrier" or CarrierHelper.is_carrier_data(pd)
	var is_shell: = slot == "shell" or CellSlotHelper.is_shell_data(pd)
	var is_aquatic: = ("aquatic" in pd.tags)
	if int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER and not is_carrier and not is_aquatic and not bool(cell.call("has_carrier")) and free_lily_grants > 0:
		var slot_busy: = bool(cell.call("has_shell")) if is_shell else bool(cell.get("is_occupied"))
		if not slot_busy:
			var lily_entry: = {"plant_id": "lily_pad", "slot": "carrier", "star": 1, "exp": 0, "hp_ratio": 1.0}
			if TravelBoardRestore.place_single_entry(use_gm, _rd, lily_entry, grid_pos.y, grid_pos.x, dr) != null:
				free_lily_grants -= 1

	if not TravelBoardRestore.can_place_restored(cell, pd, slot):
		_toast(use_gm, "该格无法部署", Color(1.0, 0.55, 0.38))
		return false
	var placed: = TravelBoardRestore.place_single_entry(use_gm, _rd, entry, grid_pos.y, grid_pos.x, dr)
	if placed == null:
		return false
	entries.remove_at(selected_index)
	selected_index = -1
	_sync_state()
	_refresh()
	return true


func _calc_refund(entry: Dictionary) -> int:
	var dr: = _node_autoload("DataRegistry")
	var pid: = str(entry.get("plant_id", ""))
	var pd: = dr.call("get_plant", pid) as PlantData if dr != null else null
	var base_sun: = pd.sun_cost if pd != null else 50
	return maxi(15, int(round(float(base_sun) * 0.75)))


func recycle_selected(gm: Node = null) -> int:
	if not has_selection():
		return 0
	var refund: = _calc_refund(entries[selected_index])
	entries.remove_at(selected_index)
	selected_index = -1
	_emit_sun(refund)
	_toast(gm if gm != null else _gm, "回收搬迁植物 +%d☀" % refund, Color(1.0, 0.9, 0.35))
	_sync_state()
	_refresh()
	return refund


func recycle_all(gm: Node = null) -> int:
	if entries.is_empty():
		return 0
	var total: = 0
	for e in entries:
		total += _calc_refund(e)
	entries.clear()
	selected_index = -1
	if total > 0:
		_emit_sun(total)
		_toast(gm if gm != null else _gm, "全部回收搬迁植物 +%d☀" % total, Color(1.0, 0.9, 0.35))
	_sync_state()
	_refresh()
	return total


func _emit_sun(amount: int) -> void :
	var eb: = _node_autoload("EventBus")
	if eb != null and eb.has_signal("sun_collected"):
		eb.emit_signal("sun_collected", amount)


func _toast(gm: Node, msg: String, col: Color) -> void :
	var hud: = gm.get("hud") as Node if gm != null else null
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)


func _sync_state() -> void :
	if _rd != null and TravelRunService.is_active(_rd):
		var st: = TravelRunService.get_state(_rd)
		var out: Array[Dictionary] = []
		for e in entries:
			out.append(e.duplicate(true))
		st["pending_relocation"] = out
		TravelRunService.set_state(_rd, st)


func _refresh() -> void :
	visible = not entries.is_empty()
	if _panel == null:
		return
	if not visible:
		return
	var lily_hint: = (" · 免费睡莲 ×%d" % free_lily_grants) if free_lily_grants > 0 else ""
	_title_lbl.text = "待部署 %d 株%s" % [entries.size(), lily_hint]
	_title_lbl.tooltip_text = "点击卡牌再点草坪免费重植"
	_recycle_sel_btn.disabled = selected_index < 0 or selected_index >= entries.size()
	for ch in _cards_box.get_children():
		ch.queue_free()
	var dr: = _node_autoload("DataRegistry")
	for idx in range(entries.size()):
		var e: = entries[idx]
		var pid: = str(e.get("plant_id", ""))
		var star: = int(e.get("star", 1))
		var pd: = dr.call("get_plant", pid) as PlantData if dr != null else null
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(120, 84) if PlatformProfile.is_mobile() else Vector2(96, 68)
		var is_sel: = idx == selected_index
		var bd: = Color(1.0, 0.88, 0.25) if is_sel else Color(0.55, 0.44, 0.24)
		var bg: = Color(0.28, 0.24, 0.12, 0.96) if is_sel else Color(0.16, 0.13, 0.08, 0.92)
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, bd))
		var tex: = TextureRect.new()
		tex.position = Vector2(30, 3) if PlatformProfile.is_mobile() else Vector2(26, 4);tex.size = Vector2(60, 53) if PlatformProfile.is_mobile() else Vector2(44, 38)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex.texture = VisualAssets.get_plant_portrait(pid)
		btn.add_child(tex)
		var lbl: = Label.new()
		lbl.text = "%s %d★" % [pd.plant_name.left(3) if pd != null else pid.left(4), star]
		lbl.position = Vector2(2, 57) if PlatformProfile.is_mobile() else Vector2(2, 44);lbl.size = Vector2(116, 26) if PlatformProfile.is_mobile() else Vector2(92, 20)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 18, 20) if PlatformProfile.is_mobile() else FontStyles.sz(11, 13, 15))
		lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
		btn.add_child(lbl)
		var pick_i: = idx
		btn.pressed.connect( func() -> void :
			if _gm != null and _gm.has_method("cancel_active_tool"):
				_gm.call("cancel_active_tool")
			selected_index = pick_i
			_refresh()
		)
		_cards_box.add_child(btn)
