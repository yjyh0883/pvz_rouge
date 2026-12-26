extends CanvasLayer
class_name SaveManagerOverlay

## 手机端与桌面端通用存档管理界面：羊皮纸摘要、分组迁移、高对比禁用态与清空二次确认

var _on_restored: Callable = Callable()
var _in_battle: bool = false
var _pending_delete_slot: int = 0
var _summary_lbl: Label = null
var _status_lbl: Label = null
var _undo_btn: Button = null
var _slot_lbls: Array[Label] = []
var _slot_load_btns: Array[Button] = []
var _slot_del_btns: Array[Button] = []


static func open(parent: Node, on_restored: Callable = Callable(), in_battle: bool = false) -> SaveManagerOverlay:
	if parent == null: return null
	var existing := parent.get_node_or_null("SaveManagerOverlay") as SaveManagerOverlay
	if existing != null and is_instance_valid(existing):
		existing._on_restored = on_restored; existing._in_battle = in_battle; existing.refresh_ui()
		return existing
	var ov := SaveManagerOverlay.new()
	ov._on_restored = on_restored; ov._in_battle = in_battle; parent.add_child(ov)
	return ov


static func ensure_settings_button(side_buttons: VBoxContainer, on_pressed: Callable) -> Button:
	if side_buttons == null: return null
	var existing := side_buttons.get_node_or_null("SaveManagerButton") as Button
	if existing != null: return existing
	side_buttons.offset_top = 244.0; side_buttons.offset_bottom = 556.0
	var btn := Button.new()
	btn.name = "SaveManagerButton"; btn.text = "存档管理"; btn.custom_minimum_size = Vector2(182.0, 44.0)
	btn.add_theme_font_size_override("font_size", 18); btn.focus_mode = Control.FOCUS_NONE
	PauseMenu.apply_pvz_stone_button(btn, Color(1.0, 0.90, 0.54), Color(1.0, 0.99, 0.78))
	btn.pressed.connect(on_pressed); side_buttons.add_child(btn)
	return btn


func _init() -> void: name = "SaveManagerOverlay"; layer = 108; process_mode = Node.PROCESS_MODE_ALWAYS
func _ready() -> void: _build_ui(); refresh_ui(); MobileViewportHelper.attach_centered_layout(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled(); _handle_close_or_back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame():
		MobileViewportHelper.mark_back_consumed(); _handle_close_or_back()


func _handle_close_or_back() -> void:
	var code_modal := get_node_or_null("SaveCodeImportModal")
	if code_modal != null and is_instance_valid(code_modal): code_modal.queue_free(); return
	queue_free()


func _make_lbl(parent: Control, pos: Vector2, sz: Vector2, text: String, fsz: int, col: Color, center: bool = false) -> Label:
	var l := Label.new(); l.position = pos; l.size = sz; l.text = text
	l.add_theme_font_size_override("font_size", FontStyles.sz(fsz, 18)); l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 1)
	if center: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontStyles.apply_body(l); parent.add_child(l); return l


func _build_ui() -> void:
	var dim := ColorRect.new(); dim.name = "DimOverlay"; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.72); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_handle_close_or_back()
	)
	add_child(dim)

	var panel := Panel.new(); panel.name = "SavePanel"; panel.position = Vector2(180.0, 42.0); panel.size = Vector2(920.0, 636.0)
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(AlmanacBookHelper.WOOD_OUTER_BG, AlmanacBookHelper.WOOD_OUTER_BD))
	add_child(panel)
	var title := _make_lbl(panel, Vector2(68, 12), Vector2(784, 38), "存档管理 · 手机备份与跨端迁移", 25, Color(1.0, 0.94, 0.52), true)
	title.add_theme_constant_override("outline_size", 3); FontStyles.apply_title(title)
	AlmanacBookHelper.make_close_button(panel, Vector2(858, 10), _handle_close_or_back, 44.0)

	var info_bg := Panel.new(); info_bg.position = Vector2(24, 60); info_bg.size = Vector2(872, 82)
	info_bg.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style()); panel.add_child(info_bg)
	_summary_lbl = AlmanacBookHelper.make_paper_lbl(info_bg, Vector2(16, 8), Vector2(840, 30), "", 16, AlmanacBookHelper.INK_PAPER, true)
	var tip_strip := Panel.new(); tip_strip.position = Vector2(12, 42); tip_strip.size = Vector2(848, 30); tip_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_strip.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.99, 0.90, 0.56, 0.96), Color(0.76, 0.54, 0.16, 0.95), 1, 6))
	info_bg.add_child(tip_strip)
	var tip_txt := "安卓受系统限制无法直读 Android/data，请使用下方文件备份或存档码迁移。" if PlatformProfile.is_mobile() else "安卓版无法直接访问 Android/data，请使用下方「文件备份」或「存档码迁移」。"
	AlmanacBookHelper.make_paper_lbl(tip_strip, Vector2(10, 2), Vector2(828, 26), tip_txt, 13, Color(0.36, 0.20, 0.04), false)

	var row_l := _make_group_row(panel, Vector2(24, 152), Vector2(428, 86), "文件备份")
	_add_action_btn(row_l, "导出文件", "cta", _on_export_file)
	_add_action_btn(row_l, "导入文件", "stone", _on_import_file)
	var row_r := _make_group_row(panel, Vector2(468, 152), Vector2(428, 86), "存档码迁移")
	_add_action_btn(row_r, "复制存档码", "stone", _on_copy_code)
	_add_action_btn(row_r, "导入存档码", "stone", _on_open_code_import)

	_make_lbl(panel, Vector2(26, 248), Vector2(868, 24), "本地手动存档槽位（应用内部安全沙盒 · 清空需二次确认）", 15, Color(1.0, 0.88, 0.46))
	_slot_lbls.clear(); _slot_load_btns.clear(); _slot_del_btns.clear()
	for idx in range(1, MobileSaveBundleService.SLOT_COUNT + 1):
		_build_slot_row(panel, idx)

	_status_lbl = _make_lbl(panel, Vector2(24, 524), Vector2(872, 30), "", 14, Color(0.84, 0.97, 0.78), true)
	var foot := HBoxContainer.new(); foot.position = Vector2(24, 560); foot.size = Vector2(872, 50)
	foot.add_theme_constant_override("separation", 18); panel.add_child(foot)
	_undo_btn = _add_action_btn(foot, "撤销上次导入", "stone", _on_undo_import)
	_add_action_btn(foot, "关闭", "stone", _handle_close_or_back)


func _make_group_row(parent: Control, pos: Vector2, sz: Vector2, title_txt: String) -> HBoxContainer:
	var box := Panel.new(); box.position = pos; box.size = sz
	box.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.16, 0.08, 0.95), Color(0.64, 0.46, 0.22, 0.92)))
	parent.add_child(box)
	_make_lbl(box, Vector2(14, 4), Vector2(sz.x - 28.0, 22), title_txt, 14, Color(1.0, 0.88, 0.48))
	var row := HBoxContainer.new(); row.position = Vector2(12, 30); row.size = Vector2(sz.x - 24.0, 46)
	row.add_theme_constant_override("separation", 10); box.add_child(row)
	return row


func _build_slot_row(panel: Panel, slot_i: int) -> void:
	var sbox := Panel.new(); sbox.position = Vector2(24, 278 + float(slot_i - 1) * 80.0); sbox.size = Vector2(872, 70)
	sbox.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.14, 0.08, 0.96), Color(0.62, 0.45, 0.22, 0.94)))
	panel.add_child(sbox)
	var slbl := _make_lbl(sbox, Vector2(16, 8), Vector2(452, 54), "", 14, Color(0.97, 0.95, 0.86))
	slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _slot_lbls.append(slbl)
	var main_btns := HBoxContainer.new(); main_btns.position = Vector2(482, 12); main_btns.size = Vector2(246, 46)
	main_btns.add_theme_constant_override("separation", 10); sbox.add_child(main_btns)
	_add_action_btn(main_btns, "存入", "cta", func() -> void: _on_save_slot(slot_i))
	_slot_load_btns.append(_add_action_btn(main_btns, "读档", "stone", func() -> void: _on_load_slot(slot_i)))
	var del_btn := Button.new(); del_btn.position = Vector2(744, 12); del_btn.size = Vector2(114, 46); del_btn.text = "清空"
	del_btn.focus_mode = Control.FOCUS_NONE; del_btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	AlmanacBookHelper.apply_danger_button_style(del_btn)
	del_btn.pressed.connect(func() -> void: _on_delete_slot(slot_i))
	sbox.add_child(del_btn); _slot_del_btns.append(del_btn)


func _add_action_btn(parent: HBoxContainer, txt: String, style_kind: String, cb: Callable) -> Button:
	var btn := Button.new(); btn.text = txt; btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20)); btn.focus_mode = Control.FOCUS_NONE
	if style_kind == "cta": VisualAssets.apply_cta_button_style(btn)
	else: AlmanacBookHelper.apply_disabled_stone_contrast(btn)
	btn.pressed.connect(cb); parent.add_child(btn); return btn


func _set_status(msg: String, is_err: bool = false) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.56, 0.46) if is_err else Color(0.84, 0.97, 0.78))


func _reset_pending_delete() -> void:
	_pending_delete_slot = 0
	for b in _slot_del_btns: b.text = "清空"


func refresh_ui() -> void:
	_reset_pending_delete()
	var sm := MobileSaveBundleService.build_live_summary()
	if _summary_lbl != null:
		var tr_txt := (" · 旅行 R%d" % int(sm["travel_round"])) if bool(sm["has_travel"]) else ""
		_summary_lbl.text = "通关 %d 次 · 最高第 %d 层 · 进阶 A%d · %s%s" % [int(sm["clears"]), int(sm["best_floor"]), int(sm["ascension"]), str(sm["active_desc"]), tr_txt]
	for i in range(MobileSaveBundleService.SLOT_COUNT):
		var info := MobileSaveBundleService.get_slot_summary(i + 1)
		var exists := bool(info.get("exists", false))
		if exists:
			var ss := info.get("summary", {}) as Dictionary
			_slot_lbls[i].text = "槽位 %d · %s\n通关 %d 次 · 最高第 %d 层 · %s" % [i + 1, str(info.get("saved_at", "")), int(ss.get("clears", 0)), int(ss.get("best_floor", 0)), str(ss.get("active_desc", ""))]
		else: _slot_lbls[i].text = "槽位 %d · 空槽位" % (i + 1)
		_slot_load_btns[i].disabled = not exists; _slot_del_btns[i].disabled = not exists
	if _undo_btn != null: _undo_btn.disabled = not MobileSaveBundleService.has_pre_import_backup()


func _on_export_file() -> void:
	_reset_pending_delete()
	var fname := MobileSaveBundleService.get_default_export_filename()
	if DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var filters := PackedStringArray(["application/json"]) if OS.has_feature("android") else PackedStringArray(["*.json;存档文件;application/json"])
		DisplayServer.file_dialog_show("导出存档文件", "", fname, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, filters, _on_export_dialog_selected)
		return
	var res := MobileSaveBundleService.export_to_path(SaveStorageHelper.get_fallback_export_dir() + "/" + fname)
	_set_status(("已导出至内部备份: " + fname) if bool(res["ok"]) else str(res.get("error", "导出失败")), not bool(res["ok"]))


func _on_export_dialog_selected(status: bool, selected_paths: PackedStringArray, _filter_idx: int) -> void:
	if not status or selected_paths.is_empty(): _set_status("已取消导出"); return
	var res := MobileSaveBundleService.export_to_path(str(selected_paths[0]))
	Sfx.play("ui_click" if bool(res["ok"]) else "ui_error", 0.03)
	_set_status(("导出成功（%.1f KB）" % (float(res.get("bytes", 0)) / 1024.0)) if bool(res["ok"]) else str(res.get("error", "导出失败")), not bool(res["ok"]))


func _on_import_file() -> void:
	_reset_pending_delete()
	if DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var filters := PackedStringArray(["*/*"]) if OS.has_feature("android") else PackedStringArray(["*.json,*.txt;存档文件"])
		DisplayServer.file_dialog_show("选择存档文件导入", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters, _on_import_dialog_selected)
		return
	_set_status("当前环境不支持系统文件弹窗，请使用「导入存档码」", true)


func _on_import_dialog_selected(status: bool, selected_paths: PackedStringArray, _filter_idx: int) -> void:
	if not status or selected_paths.is_empty(): _set_status("已取消导入"); return
	var res := MobileSaveBundleService.import_from_path(str(selected_paths[0]), get_tree())
	if bool(res["ok"]): _handle_restored("导入文件成功（已自动备份导入前存档）")
	else: Sfx.play("ui_error", 0.03); _set_status(str(res.get("error", "导入失败")), true)


func _on_copy_code() -> void:
	_reset_pending_delete()
	var code := MobileSaveBundleService.encode_save_code(MobileSaveBundleService.capture_bundle("存档码导出"))
	DisplayServer.clipboard_set(code); Sfx.play("ui_click", 0.03)
	_set_status("已复制存档码（%.1f KB），可粘贴至备忘录或另一台设备" % (float(code.length()) / 1024.0))


func _on_open_code_import() -> void:
	_reset_pending_delete()
	SaveCodeDialogHelper.open(self, get_tree(), func(_res: Dictionary) -> void: _handle_restored("存档码导入成功（已自动备份导入前存档）"))


func _on_save_slot(slot_idx: int) -> void:
	_reset_pending_delete()
	var res := MobileSaveBundleService.save_to_slot(slot_idx)
	Sfx.play("ui_click" if bool(res["ok"]) else "ui_error", 0.03); refresh_ui()
	_set_status(("已保存至槽位 %d" % slot_idx) if bool(res["ok"]) else str(res.get("error", "保存失败")), not bool(res["ok"]))


func _on_load_slot(slot_idx: int) -> void:
	_reset_pending_delete()
	var res := MobileSaveBundleService.load_from_slot(slot_idx, get_tree())
	if bool(res["ok"]): _handle_restored("已读取槽位 %d（已自动备份覆盖前存档）" % slot_idx)
	else: Sfx.play("ui_error", 0.03); _set_status(str(res.get("error", "读档失败")), true)


func _on_delete_slot(slot_idx: int) -> void:
	if _pending_delete_slot != slot_idx:
		_reset_pending_delete(); _pending_delete_slot = slot_idx
		_slot_del_btns[slot_idx - 1].text = "确认清空?"; Sfx.play("ui_click", 0.03)
		_set_status("再次点击「确认清空?」以永久删除槽位 %d" % slot_idx, true); return
	MobileSaveBundleService.delete_slot(slot_idx); Sfx.play("ui_click", 0.03)
	refresh_ui(); _set_status("已清空槽位 %d" % slot_idx)


func _on_undo_import() -> void:
	_reset_pending_delete()
	var res := MobileSaveBundleService.restore_pre_import_backup(get_tree())
	if bool(res["ok"]): _handle_restored("已撤销上次导入并恢复备份")
	else: Sfx.play("ui_error", 0.03); _set_status(str(res.get("error", "撤销失败")), true)


func _handle_restored(msg: String) -> void:
	Sfx.play("ui_click", 0.03); refresh_ui(); _set_status(msg)
	if _in_battle:
		FactorComposer.clear_all_time_scale_factors(); FactorComposer.clear_all_pause_factors(get_tree())
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	elif _on_restored.is_valid(): _on_restored.call()
