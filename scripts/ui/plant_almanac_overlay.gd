extends CanvasLayer
class_name PlantAlmanacOverlay

## 植物图鉴（安全区自适应书壳 + 连体书签 + 方案 A 满幅大头像卡 + 动态舞台窗 + 双页签详情）

const FILTERS := [
	{"id": "all", "label": "全部"},
	{"id": "attacker", "label": "攻击"},
	{"id": "producer", "label": "产阳"},
	{"id": "defender", "label": "防御"},
	{"id": "bomber", "label": "爆破"},
	{"id": "eco", "label": "生态"},
	{"id": "locked", "label": ""},
]

var _filter_id: String = "all"
var _selected_id: String = "peashooter"
var _detail_tab: String = "base"
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _scroll: ScrollContainer = null
var _card_btns: Dictionary = {}
var _right_bg: Panel = null
var _detail_ui: Dictionary = {}
var _detail_portrait: TextureRect = null
var _detail_name: Label = null
var _detail_eco: RichTextLabel = null


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()
	_refresh_filter_styles()
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty():
		select_plant(_selected_id if (_selected_id in ids) else ids[0])
	AlmanacLayoutHelper.attach_resize_listener(self, _rebuild_preserve_state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func on_display_adapt_changed() -> void:
	_rebuild_preserve_state()


func _rebuild_preserve_state() -> void:
	var saved_scroll := _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	_filter_btns.clear()
	_card_btns.clear()
	_detail_ui.clear()
	_build_ui()
	_refresh_filter_styles()
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty():
		select_plant(_selected_id if (_selected_id in ids) else ids[0])
	elif not _detail_ui.is_empty():
		PlantAlmanacDetailHelper.render_detail(_detail_ui, null, _detail_tab, get_tree())
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = saved_scroll


func set_filter(fid: String) -> void:
	if fid == "locked" and _count_locked_plants() <= 0:
		return
	_filter_id = fid
	_refresh_filter_styles()
	_refresh_grid()
	var ids := _get_filtered_ids()
	if not ids.is_empty():
		select_plant(_selected_id if (_selected_id in ids) else ids[0])
	else:
		PlantAlmanacDetailHelper.render_detail(_detail_ui, null, _detail_tab, get_tree())


func set_detail_tab(tab_id: String) -> void:
	_detail_tab = "growth" if tab_id == "growth" else "base"
	_render_detail(_selected_id)


func get_detail_tab() -> String:
	return _detail_tab


func select_plant(pid: String) -> void:
	_selected_id = pid
	for k: Variant in _card_btns:
		PlantAlmanacCardHelper.apply_card_selected_style(_card_btns[k] as Button, str(k) == pid)
	_render_detail(pid)


func _count_locked_plants() -> int:
	var cnt := 0
	for pid_v: Variant in DataRegistry.get_all_plant_ids():
		if not UnlockService.is_plant_unlocked(str(pid_v)):
			cnt += 1
	return cnt


func _refresh_filter_styles() -> void:
	var locked_cnt := _count_locked_plants()
	for k: Variant in _filter_btns:
		var fid := str(k)
		var btn := _filter_btns[k] as Button
		if fid == "locked":
			AlmanacStyleHelper.setup_locked_filter_btn(btn, locked_cnt, _filter_id == "locked")
		else:
			AlmanacStyleHelper.apply_filter_btn_style(btn, fid == _filter_id, false)


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.42)
	var win := shell["win"] as Panel
	_scroll = shell["scroll"] as ScrollContainer
	_right_bg = shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2
	AlmanacNavBar.attach(win, self, "plant", "res://assets/ui/ui_almanac.png", "郊区图鉴")

	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position
	fbar.size = fbar_rect.size
	fbar.add_theme_constant_override("separation", 6)
	win.add_child(fbar)
	var mob := PlatformProfile.is_mobile()
	for f_v: Variant in FILTERS:
		var f := f_v as Dictionary
		var fid := str(f["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(54.0 if fid == "locked" else (84.0 if mob else 76.0), fbar_rect.size.y)
		btn.focus_mode = Control.FOCUS_NONE
		if fid == "locked":
			UiLockIconHelper.apply_button_lock_icon(btn, 20, "")
		else:
			btn.text = str(f["label"])
			btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		UiLockIconHelper.tighten_button_margins(btn, 6, 4)
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn)
		_filter_btns[fid] = btn

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)

	_detail_ui = PlantAlmanacDetailHelper.build_detail_panel(
		_right_bg,
		func() -> void: PlantAlmanacStageHelper.trigger_click_action(_detail_ui.get("stage", {}) as Dictionary, DataRegistry.get_plant(_selected_id)),
		set_detail_tab
	)
	var stage_d := _detail_ui["stage"] as Dictionary
	_detail_portrait = stage_d["portrait"] as TextureRect
	_detail_name = _detail_ui["name_lbl"] as Label
	_detail_eco = _detail_ui["body_rtl"] as RichTextLabel


func _get_filtered_ids() -> Array[String]:
	var out: Array[String] = []
	for pid in BrainTraitCatalog.PLANT_POOL_ORDER:
		var pd := DataRegistry.get_plant(pid)
		if pd != null and _matches_filter(pd):
			out.append(pid)
	for pid in DataRegistry.get_all_plant_ids():
		if pid in out:
			continue
		var pd := DataRegistry.get_plant(pid)
		if pd != null and _matches_filter(pd):
			out.append(pid)
	return out


func _matches_filter(pd: PlantData) -> bool:
	match _filter_id:
		"eco":
			return pd.plant_type == "carrier" or ("aquatic" in pd.tags) or ("support" in pd.tags) or ("carrier" in pd.tags) or pd.plant_id in ["torchwood", "snow_pea", "ice_shroom"]
		"locked":
			return not UnlockService.is_plant_unlocked(pd.plant_id)
		"all":
			return true
		_:
			return pd.plant_type == _filter_id


func _refresh_grid() -> void:
	for c: Node in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var gm := AlmanacLayoutHelper.compute_grid_metrics(_scroll.size.x, mob, 130.0, 124.0, 8.0, 124.0)
	_grid.columns = int(gm["cols"])
	var cw := float(gm["card_w"])
	var ch := float(gm["card_h"])
	for pid: String in _get_filtered_ids():
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			continue
		var st := UnlockService.get_entry_state("plant", pid)
		var btn := PlantAlmanacCardHelper.build_plant_card(pd, st, cw, ch, mob, func() -> void: Sfx.play("ui_click", 0.04); select_plant(pid))
		_grid.add_child(btn)
		_card_btns[pid] = btn


func _render_detail(pid: String) -> void:
	var pd := DataRegistry.get_plant(pid)
	PlantAlmanacDetailHelper.render_detail(_detail_ui, pd, _detail_tab, get_tree())
