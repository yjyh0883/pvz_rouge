extends Control
class_name CardInheritModal

## PvZ1 暖橡木/羊皮纸双栏移栽传功弹窗（替代原生 ConfirmationDialog + OptionButton）

signal confirmed()

var _rd: Node = null
var _on_success: Callable = Callable()
var _on_cancel: Callable = Callable()
var _donor_idx: int = -1
var _target_idx: int = -1
var _donor_btns: Dictionary = {}
var _target_btns: Dictionary = {}
var _info_lbl: Label = null
var _ok_btn: Button = null
var _done: bool = false


func get_ok_button() -> Button:
	return _ok_btn


static func open(parent: Node, rd: Node, on_success: Callable, on_cancel: Callable = Callable()) -> CardInheritModal:
	if parent == null or rd == null:
		return null
	var old := parent.get_node_or_null("CardInheritDialog")
	if old != null:
		old.queue_free()
	var ov := CardInheritModal.new()
	ov.name = "CardInheritDialog"
	ov._rd = rd
	ov._on_success = on_success
	ov._on_cancel = on_cancel
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.z_index = 92
	parent.add_child(ov)
	ov._build_ui()
	ov.confirmed.connect(ov._do_confirm)
	Pvz1UiStyle.mark_dismissible_modal(ov)
	MobileViewportHelper.attach_centered_layout(ov)
	return ov


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.78)
	add_child(dim)

	var panel := Panel.new()
	panel.position = Vector2(230, 100); panel.size = Vector2(820, 520)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(panel)

	var hdr := Pvz1UiStyle.make_wood_label("移栽传功（每幕一次）", 22, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hdr.position = Vector2(22, 14); hdr.size = Vector2(720, 38)
	panel.add_child(hdr)

	Pvz1UiStyle.make_close_button(panel, Vector2(764, 10), _do_cancel, 44.0)

	var deck: Array = _rd.get("deck") as Array if _rd.get("deck") is Array else []
	var dr := get_tree().root.get_node_or_null("DataRegistry") if get_tree() != null else null
	var donors: Array[int] = []
	var targets: Array[int] = []
	for i: int in range(deck.size()):
		var slot := deck[i] as Dictionary
		if CardInheritService.donor_exp(slot) > 0:
			donors.append(i)
		if int(slot.get("star", 1)) < 4:
			targets.append(i)

	if not donors.is_empty():
		_donor_idx = donors[0]
	for t_i: int in targets:
		if t_i != _donor_idx:
			_target_idx = t_i
			break
	if _target_idx < 0 and not targets.is_empty():
		_target_idx = targets[0]

	var left_col := _build_list_column(panel, Vector2(20, 64), Vector2(382, 344), "选择供体（将分解）", donors, deck, dr, true)
	var right_col := _build_list_column(panel, Vector2(418, 64), Vector2(382, 344), "选择继承目标", targets, deck, dr, false)
	panel.add_child(left_col)
	panel.add_child(right_col)

	var foot := Panel.new()
	foot.position = Vector2(20, 420); foot.size = Vector2(780, 82)
	foot.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	panel.add_child(foot)

	_info_lbl = Pvz1UiStyle.make_ink_label("", 14, 18, Pvz1UiStyle.INK_DARK, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	_info_lbl.position = Vector2(16, 10); _info_lbl.size = Vector2(548, 62)
	foot.add_child(_info_lbl)

	_ok_btn = Button.new()
	_ok_btn.name = "InheritConfirmBtn"
	_ok_btn.text = "分解并传承"
	_ok_btn.position = Vector2(580, 18); _ok_btn.size = Vector2(182, 46)
	_ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	VisualAssets.apply_cta_button_style(_ok_btn)
	_ok_btn.pressed.connect(func() -> void: confirmed.emit())
	foot.add_child(_ok_btn)

	_refresh_selection()


func _build_list_column(_parent: Control, pos: Vector2, sz: Vector2, heading: String, indices: Array[int], deck: Array, dr: Node, is_donor: bool) -> Panel:
	var box := Panel.new()
	box.position = pos; box.size = sz
	box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())

	var hl := Pvz1UiStyle.make_ink_label(heading, 16, 18, Pvz1UiStyle.INK_RED if is_donor else Pvz1UiStyle.INK_GREEN, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hl.position = Vector2(14, 8); hl.size = Vector2(sz.x - 28, 28)
	box.add_child(hl)

	var sc := ScrollContainer.new()
	sc.position = Vector2(10, 40); sc.size = Vector2(sz.x - 20, sz.y - 50)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	TouchScrollGestureController.attach(sc)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)

	for idx: int in indices:
		var slot := deck[idx] as Dictionary
		var pid := str(slot.get("plant_id", ""))
		var star := int(slot.get("star", 1))
		var pd := dr.call("get_plant", pid) as PlantData if dr != null else null
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 56)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "%s  %d阶" % [pd.plant_name if pd != null else pid, star]
		btn.icon = VisualAssets.get_plant_portrait(pid)
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 38)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		btn.pressed.connect(func() -> void:
			if is_donor:
				_donor_idx = idx
			else:
				_target_idx = idx
			Sfx.play("ui_click", 0.04)
			_refresh_selection()
		)
		vb.add_child(btn)
		if is_donor:
			_donor_btns[idx] = btn
		else:
			_target_btns[idx] = btn
	return box


func _refresh_selection() -> void:
	for k: Variant in _donor_btns.keys():
		_style_pick_btn(_donor_btns[k] as Button, int(k) == _donor_idx)
	for k: Variant in _target_btns.keys():
		_style_pick_btn(_target_btns[k] as Button, int(k) == _target_idx)
	var res := CardInheritService.preview(_rd, _donor_idx, _target_idx)
	var ok := bool(res.get("ok", false))
	if _ok_btn != null:
		_ok_btn.disabled = not ok
	if _info_lbl != null:
		if ok:
			var next: Dictionary = res["next"]
			_info_lbl.text = "永久移除供体（不返金币），继承 %d EXP；目标变为 %d阶 EXP %d。确认后本幕不可再次使用。" % [int(res["exp"]), int(next["star"]), int(next["exp"])]
		else:
			_info_lbl.text = str(res.get("reason", "不可传承"))


func _style_pick_btn(btn: Button, selected: bool) -> void:
	var n_sb := Pvz1UiStyle.make_paper_card(Color(0.92, 0.72, 0.14) if selected else Pvz1UiStyle.CARD_RIM, 10, 4, Color(1.0, 0.94, 0.72) if selected else Color(0.93, 0.87, 0.74))
	n_sb.set_border_width_all(3 if selected else 2)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", n_sb)
	btn.add_theme_stylebox_override("pressed", n_sb)
	btn.add_theme_stylebox_override("focus", n_sb)
	btn.add_theme_color_override("font_color", Pvz1UiStyle.INK_DARK)
	btn.add_theme_color_override("font_hover_color", Pvz1UiStyle.INK_DARK)
	btn.add_theme_color_override("font_pressed_color", Pvz1UiStyle.INK_DARK)
	btn.add_theme_constant_override("outline_size", 0)
	FontStyles.apply_title(btn)


func _do_confirm() -> void:
	if _done:
		return
	_done = true
	var res := CardInheritService.transfer(_rd, _donor_idx, _target_idx)
	queue_free()
	if bool(res.get("ok", false)):
		if _on_success.is_valid():
			_on_success.call("移栽传功成功：继承 %d EXP" % int(res["exp"]))
	elif _on_cancel.is_valid():
		_on_cancel.call()


func _do_cancel() -> void:
	if _done:
		return
	_done = true
	queue_free()
	if _on_cancel.is_valid():
		_on_cancel.call()
