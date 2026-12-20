extends CanvasLayer
class_name IZombieHud

## 「我是僵尸」顶部 12 卡栏、双轨资源显示、视觉飞阳、倍速/一键收菜与结算弹窗

var manager: Node = null
var _sun_label: Label = null
var _coin_label: Label = null
var _stage_label: Label = null
var _brain_label: Label = null
var _speed_btn: Button = null
var _harvest_btn: Button = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _card_buttons: Dictionary = {}
var _modal_root: Control = null


func _ready() -> void:
	layer = 20
	_build_top_bar()
	_build_toast()


func _make_box_style(bg: Color, border: Color, bw: int = 2, rad: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(rad); return sb


func _build_top_bar() -> void:
	var bar := Panel.new(); bar.name = "TopBar"; bar.size = Vector2(1280, 98)
	bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.14, 0.11, 0.18, 0.94), Color(0.54, 0.42, 0.68, 0.95), 2, 0))
	add_child(bar)

	var res_box := Panel.new(); res_box.position = Vector2(8, 6); res_box.size = Vector2(156, 86)
	res_box.add_theme_stylebox_override("panel", _make_box_style(Color(0.10, 0.08, 0.13, 0.95), Color(0.45, 0.36, 0.56), 1, 6))
	bar.add_child(res_box)

	_stage_label = _make_lbl(res_box, Vector2(8, 4), Vector2(140, 20), "僵王攻城 1/5", 13, Color(0.92, 0.80, 1.0))
	_sun_label = _make_lbl(res_box, Vector2(8, 25), Vector2(140, 24), "☀ 250", 18, Color(1.0, 0.92, 0.34))
	_coin_label = _make_lbl(res_box, Vector2(8, 49), Vector2(140, 18), "僵王币: 0", 12, Color(0.76, 0.94, 0.72))
	_brain_label = _make_lbl(res_box, Vector2(8, 66), Vector2(140, 18), "吞脑: 0 / 5", 12, Color(1.0, 0.68, 0.76))

	var cards_row := HBoxContainer.new(); cards_row.name = "CardRow"; cards_row.position = Vector2(172, 7); cards_row.size = Vector2(908, 84)
	cards_row.add_theme_constant_override("separation", 4); bar.add_child(cards_row)
	for card in IZombieCatalog.CARDS:
		var btn := _create_card_button(card)
		cards_row.add_child(btn); _card_buttons[str(card.get("zombie_id", ""))] = btn

	var right_vb := VBoxContainer.new(); right_vb.position = Vector2(1088, 6); right_vb.size = Vector2(184, 86)
	right_vb.add_theme_constant_override("separation", 4); bar.add_child(right_vb)
	var top_ctrl := HBoxContainer.new(); top_ctrl.add_theme_constant_override("separation", 4); right_vb.add_child(top_ctrl)

	_speed_btn = Button.new(); _speed_btn.name = "SpeedButton"; _speed_btn.custom_minimum_size = Vector2(88, 38)
	_speed_btn.text = "速度 ×1"; _speed_btn.tooltip_text = "切换战斗倍速 [Space]：×1 / ×2 / ×3"; _speed_btn.focus_mode = Control.FOCUS_NONE
	_speed_btn.add_theme_font_size_override("font_size", 14)
	VisualAssets.apply_stone_button_style(_speed_btn)
	_speed_btn.pressed.connect(func() -> void:
		if manager != null and manager.has_method("cycle_speed"): manager.call("cycle_speed")
	)
	top_ctrl.add_child(_speed_btn)

	var back_btn := Button.new(); back_btn.name = "BackButton"; back_btn.custom_minimum_size = Vector2(92, 38)
	back_btn.text = "返回菜单"; back_btn.focus_mode = Control.FOCUS_NONE; back_btn.add_theme_font_size_override("font_size", 13)
	VisualAssets.apply_stone_button_style(back_btn)
	back_btn.pressed.connect(func() -> void:
		if manager != null and manager.has_method("return_to_main_menu"): manager.call("return_to_main_menu")
	)
	top_ctrl.add_child(back_btn)

	_harvest_btn = Button.new(); _harvest_btn.name = "InstantHarvestButton"; _harvest_btn.custom_minimum_size = Vector2(184, 42)
	_harvest_btn.text = "⚡ 一键收菜结算"; _harvest_btn.visible = false; _harvest_btn.focus_mode = Control.FOCUS_NONE
	_harvest_btn.add_theme_font_size_override("font_size", 15)
	VisualAssets.apply_cta_button_style(_harvest_btn)
	_harvest_btn.pressed.connect(func() -> void:
		if manager != null and manager.has_method("instant_harvest_settle"): manager.call("instant_harvest_settle")
	)
	right_vb.add_child(_harvest_btn)


func _create_card_button(card: Dictionary) -> Button:
	var zid := str(card.get("zombie_id", ""))
	var cost := int(card.get("cost", 50))
	var sname := str(card.get("short_name", zid))
	var role := str(card.get("role", ""))
	var key_str := str(card.get("key", ""))
	var btn := Button.new()
	btn.name = "Card_" + zid
	btn.custom_minimum_size = Vector2(72, 84)
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = "%s (%d☀) [%s]\n%s\n%s" % [sname, cost, key_str, role, str(card.get("desc", ""))]
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.20, 0.17, 0.25), Color(0.46, 0.40, 0.56), 2, 5))
	btn.pressed.connect(func() -> void:
		if manager != null and manager.has_method("toggle_select_card"):
			manager.call("toggle_select_card", zid)
	)

	var portrait := TextureRect.new()
	portrait.position = Vector2(8, 12)
	portrait.size = Vector2(56, 48)
	portrait.texture = ZombieVisualAssets.get_zombie_portrait(zid)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(portrait)

	var k_lbl := _make_lbl(btn, Vector2(3, 1), Vector2(18, 14), key_str, 10, Color(0.84, 0.80, 0.92))
	k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_lbl := _make_lbl(btn, Vector2(20, 1), Vector2(49, 15), "%d" % cost, 12, Color(1.0, 0.92, 0.34))
	c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n_lbl := _make_lbl(btn, Vector2(2, 62), Vector2(68, 18), sname, 12, Color(0.95, 0.95, 0.92))
	n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return btn


func _make_lbl(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	parent.add_child(lbl)
	return lbl


func _build_toast() -> void:
	_toast_label = _make_lbl(self, Vector2(360, 108), Vector2(560, 34), "", 18, Color(1.0, 0.92, 0.42))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_toast(msg: String, color: Color = Color(1.0, 0.92, 0.42)) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.3)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.45)


func refresh(stage: int, sun: int, coins: int, brains_done: int, selected_id: String, speed_mult: float, safe_harvest: bool) -> void:
	if _stage_label != null:
		_stage_label.text = "僵王攻城 %d/%d" % [stage, IZombieMode.MAX_STAGES]
	if _sun_label != null:
		_sun_label.text = "☀ %d" % sun
	if _coin_label != null:
		_coin_label.text = "僵王币: %d" % coins
	if _brain_label != null:
		_brain_label.text = "吞脑: %d / %d" % [brains_done, GridManager.ROWS]
	if _speed_btn != null:
		_speed_btn.text = "速度 ×%d" % int(round(speed_mult))
	if _harvest_btn != null:
		_harvest_btn.visible = safe_harvest
	for zid_v in _card_buttons.keys():
		var zid := str(zid_v)
		var btn := _card_buttons[zid] as Button
		var cost := IZombieCatalog.get_cost(zid)
		var sel := zid == selected_id
		var afford := sun >= cost
		var border := Color(1.0, 0.88, 0.24) if sel else (Color(0.50, 0.44, 0.62) if afford else Color(0.28, 0.22, 0.30))
		var bg := Color(0.32, 0.26, 0.14) if sel else (Color(0.22, 0.19, 0.28) if afford else Color(0.12, 0.10, 0.14))
		btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 3 if sel else 2, 5))
		btn.modulate = Color.WHITE if afford else Color(0.62, 0.62, 0.66, 0.85)


func spawn_flying_sun_fx(from_world_pos: Vector2, amount: int) -> void:
	# Pure visual feedback — sun is already credited synchronously by IZombieGameManager.add_iz_sun()
	var tex := VisualAssets.get_texture("res://assets/effects/sun.png")
	if tex != null:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = from_world_pos
		sp.scale = Vector2(0.55, 0.55)
		sp.z_index = 40
		add_child(sp)
		var tw := sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "position", Vector2(72.0, 42.0), 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sp, "scale", Vector2(0.28, 0.28), 0.52)
		tw.tween_property(sp, "modulate:a", 0.25, 0.52)
		tw.chain().tween_callback(sp.queue_free)
	var pop := _make_lbl(self, from_world_pos + Vector2(-24, -44), Vector2(70, 24), "+%d☀" % amount, 16, Color(1.0, 0.94, 0.32))
	pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw2 := pop.create_tween().set_parallel(true)
	tw2.tween_property(pop, "position:y", pop.position.y - 34.0, 0.55)
	tw2.tween_property(pop, "modulate:a", 0.0, 0.55)
	tw2.chain().tween_callback(pop.queue_free)


func clear_modal() -> void:
	if _modal_root != null and is_instance_valid(_modal_root):
		_modal_root.queue_free()
	_modal_root = null


func show_result_modal(kind: String, info: Dictionary) -> void:
	clear_modal()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_modal_root = root
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	root.add_child(dim)
	var panel := Control.new()
	panel.position = Vector2(360, 128)
	panel.size = Vector2(560, 464)
	root.add_child(panel)
	var rim := Color(0.96, 0.80, 0.28) if kind != "defeat" else Color(0.94, 0.42, 0.38)
	var frame := NinePatchRect.new()
	frame.position = Vector2(0, 44); frame.size = Vector2(560, 420)
	frame.texture = VisualAssets.get_texture("res://assets/ui/dialog_panel.png")
	frame.patch_margin_left = 48; frame.patch_margin_top = 56
	frame.patch_margin_right = 56; frame.patch_margin_bottom = 106
	panel.add_child(frame)
	var skull := TextureRect.new()
	skull.position = Vector2(162, 0); skull.size = Vector2(236, 80)
	skull.texture = VisualAssets.get_texture("res://assets/ui/dialog_header.png")
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(skull)

	var title_txt := "第 %d 关攻破！" % int(info.get("stage", 1))
	if kind == "run_victory":
		title_txt = "僵王征服成功！(5/5)"
	elif kind == "defeat":
		title_txt = "攻城破产败北"
	var t_lbl := _make_lbl(panel, Vector2(44, 88), Vector2(472, 42), title_txt, 26, rim)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontStyles.apply_title(t_lbl)

	var body := ""
	if kind == "defeat":
		body = "剩余阳光不足以投放最低费僵尸，且场上已无存活单位。\n\n本局吞脑：%d 颗\n累计僵王币：%d" % [int(info.get("brains_total", 0)), int(info.get("total_coins", 0))]
	else:
		body = "本关余阳：%d☀  →  结转下关：%d☀（封顶 150☀）\n溢出折算：%d☀  →  +%d 僵王币\n通关赏金：+%d 僵王币\n累计僵王币：%d" % [
			int(info.get("remaining_sun", 0)), int(info.get("carry", 0)),
			int(info.get("overflow", 0)), int(info.get("overflow_coins", 0)),
			int(info.get("stage_bonus", 0)), int(info.get("total_coins", 0))
		]
	var b_lbl := _make_lbl(panel, Vector2(56, 146), Vector2(448, 152), body, 16, Color(0.92, 0.92, 0.88))
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var btn_row := HBoxContainer.new()
	btn_row.position = Vector2(60, 344)
	btn_row.size = Vector2(440, 56)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	panel.add_child(btn_row)

	if kind == "stage_clear":
		_add_modal_btn(btn_row, "下一关", true, func() -> void: manager.call("go_next_stage"))
	else:
		_add_modal_btn(btn_row, "再来一局" if kind == "run_victory" else "重新挑战", true, func() -> void: manager.call("restart_run"))
	_add_modal_btn(btn_row, "返回主菜单", false, func() -> void: manager.call("return_to_main_menu"))


func _add_modal_btn(parent: Node, txt: String, is_primary: bool, cb: Callable) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(180, 50)
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 18)
	if is_primary:
		VisualAssets.apply_cta_button_style(btn)
	else:
		VisualAssets.apply_stone_button_style(btn)
	btn.pressed.connect(cb)
	parent.add_child(btn)
