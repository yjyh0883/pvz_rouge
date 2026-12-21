extends CanvasLayer
class_name IZombieHud



var manager: Node = null
var _sun_label: Label = null
var _coin_label: Label = null
var _stage_label: Label = null
var _brain_label: Label = null
var _speed_btn: Button = null
var _horn_btn: Button = null
var _grave_btn: Button = null
var _harvest_btn: Button = null
var _toast_label: Label = null
var _toast_tween: Tween = null
var _cards_host: Control = null
var _card_buttons: Dictionary = {}
var _card_art_rects: Dictionary = {}
var _card_cost_labels: Dictionary = {}
var _rendered_hand_sig: String = ""
var _modal_root: Control = null


func _ready() -> void :
	layer = 20
	_build_top_bar()
	_build_toast();IZombiePlanningPanel.attach_board_preview(self)


func _make_box_style(bg: Color, border: Color, bw: int = 2, rad: int = 6) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new();sb.bg_color = bg;sb.border_color = border
	sb.set_border_width_all(bw);sb.set_corner_radius_all(rad);return sb


func _build_top_bar() -> void :
	var bar: = Panel.new();bar.name = "TopBar";bar.size = Vector2(1280, 98)
	bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.14, 0.1, 0.17, 0.96), Color(0.56, 0.42, 0.72, 0.96), 2, 0))
	add_child(bar)

	var res_box: = Panel.new();res_box.position = Vector2(6, 6);res_box.size = Vector2(150, 86)
	res_box.add_theme_stylebox_override("panel", _make_box_style(Color(0.09, 0.07, 0.12, 0.96), Color(0.45, 0.36, 0.56), 1, 6))
	bar.add_child(res_box)

	_stage_label = _make_lbl(res_box, Vector2(8, 4), Vector2(134, 19), "僵王攻城 1/5", 13, Color(0.92, 0.8, 1.0))
	_sun_label = _make_lbl(res_box, Vector2(8, 24), Vector2(134, 24), "☀ 250", 18, Color(1.0, 0.92, 0.34))
	_coin_label = _make_lbl(res_box, Vector2(8, 48), Vector2(134, 18), "僵王币: 0", 12, Color(0.76, 0.94, 0.72))
	_brain_label = _make_lbl(res_box, Vector2(8, 65), Vector2(134, 18), "吞脑: 0 / 5", 12, Color(1.0, 0.68, 0.76))

	_cards_host = Control.new();_cards_host.name = "CardRow";_cards_host.position = Vector2(162, 6);_cards_host.size = Vector2(920, 86)
	bar.add_child(_cards_host)
	_rebuild_card_bar(IZombieCatalog.get_default_hand())

	var right_vb: = VBoxContainer.new();right_vb.position = Vector2(1088, 6);right_vb.size = Vector2(186, 86)
	right_vb.add_theme_constant_override("separation", 4);bar.add_child(right_vb)
	var top_ctrl: = HBoxContainer.new();top_ctrl.add_theme_constant_override("separation", 4);right_vb.add_child(top_ctrl)

	_speed_btn = Button.new();_speed_btn.name = "SpeedButton";_speed_btn.custom_minimum_size = Vector2(90, 38)
	_speed_btn.text = "速度 ×1";_speed_btn.tooltip_text = "切换战斗倍速 [Space]：×1 / ×2 / ×3";_speed_btn.focus_mode = Control.FOCUS_NONE
	_speed_btn.add_theme_font_size_override("font_size", 14);VisualAssets.apply_stone_button_style(_speed_btn)
	_speed_btn.pressed.connect( func() -> void :
		if manager != null and manager.has_method("cycle_speed"): manager.call("cycle_speed")
	)
	top_ctrl.add_child(_speed_btn)

	var back_btn: = Button.new();back_btn.name = "BackButton";back_btn.custom_minimum_size = Vector2(92, 38)
	back_btn.text = "返回菜单";back_btn.focus_mode = Control.FOCUS_NONE;back_btn.add_theme_font_size_override("font_size", 13)
	VisualAssets.apply_stone_button_style(back_btn)
	back_btn.pressed.connect( func() -> void :
		if manager != null and manager.has_method("return_to_main_menu"): manager.call("return_to_main_menu")
	)
	top_ctrl.add_child(back_btn)

	var bot_ctrl: = HBoxContainer.new();bot_ctrl.add_theme_constant_override("separation", 4);right_vb.add_child(bot_ctrl)
	_horn_btn = Button.new();_horn_btn.name = "HornButton";_horn_btn.custom_minimum_size = Vector2(58, 42)
	_horn_btn.text = "号角 [Q]";_horn_btn.tooltip_text = "狂暴号角 [Q]：全军移速 +35% 4s";_horn_btn.focus_mode = Control.FOCUS_NONE
	_horn_btn.add_theme_font_size_override("font_size", 13);VisualAssets.apply_cta_button_style(_horn_btn)
	_horn_btn.pressed.connect( func() -> void :
		if manager != null and manager.has_method("activate_horn"): manager.call("activate_horn")
	)
	bot_ctrl.add_child(_horn_btn)
	_grave_btn = Button.new();_grave_btn.name = "GraveDropButton";_grave_btn.custom_minimum_size = Vector2(62, 42)
	_grave_btn.tooltip_text = "空降墓碑 [R]\n%d☀ · 在防线空格召唤诱饵 · 冷却 %.0fs" % [IZombieGraveDrop.SUN_COST, IZombieGraveDrop.COOLDOWN]
	_grave_btn.focus_mode = Control.FOCUS_NONE;_grave_btn.toggle_mode = true;_grave_btn.add_theme_font_size_override("font_size", 12)
	VisualAssets.apply_cta_button_style(_grave_btn)
	_grave_btn.pressed.connect( func() -> void :
		if manager != null: (manager.get("placement_helper") as IZombiePlacementHelper).toggle_grave_drop())
	bot_ctrl.add_child(_grave_btn)

	_harvest_btn = Button.new();_harvest_btn.name = "InstantHarvestButton";_harvest_btn.custom_minimum_size = Vector2(58, 42)
	_harvest_btn.text = "收菜";_harvest_btn.visible = false;_harvest_btn.focus_mode = Control.FOCUS_NONE
	_harvest_btn.add_theme_font_size_override("font_size", 13);VisualAssets.apply_cta_button_style(_harvest_btn)
	_harvest_btn.pressed.connect( func() -> void :
		if manager != null and manager.has_method("instant_harvest_settle"): manager.call("instant_harvest_settle")
	)
	bot_ctrl.add_child(_harvest_btn)


func _rebuild_card_bar(hand_ids: Array[String]) -> void :
	var sig: = ",".join(hand_ids)
	if sig == _rendered_hand_sig:
		return
	_rendered_hand_sig = sig
	for c in _cards_host.get_children():
		c.queue_free()
	_card_buttons.clear();_card_art_rects.clear();_card_cost_labels.clear()
	var compact: = hand_ids.size() > 12
	if compact:
		var cols: = maxi(7, int(ceil(float(hand_ids.size()) / 2.0)))
		var grid: = GridContainer.new();grid.columns = cols;grid.size = _cards_host.size
		grid.add_theme_constant_override("h_separation", 4);grid.add_theme_constant_override("v_separation", 4)
		_cards_host.add_child(grid)
		var cw: = clampf((920.0 - float(cols - 1) * 4.0) / float(cols), 68.0, 110.0)
		for zid in hand_ids:
			var card: = IZombieRogueCatalog.get_any_card(zid)
			if not card.is_empty(): grid.add_child(_create_card_button(card, Vector2(cw, 41.0), true))
	else:
		var row: = HBoxContainer.new();row.size = _cards_host.size
		row.add_theme_constant_override("separation", 4)
		_cards_host.add_child(row)
		for zid in hand_ids:
			var card: = IZombieRogueCatalog.get_any_card(zid)
			if not card.is_empty(): row.add_child(_create_card_button(card, Vector2(73.0, 84.0), false))


func _create_card_button(card: Dictionary, sz: Vector2, compact: bool) -> Button:
	var zid: = str(card.get("zombie_id", ""))
	var cost: = IZombieRogueRuntime.get_effective_cost(zid, true)
	var sname: = str(card.get("short_name", zid))
	var role: = str(card.get("role", ""))
	var key_str: = str(card.get("key", ""))
	var btn: = Button.new();btn.name = "Card_" + zid
	btn.custom_minimum_size = sz;btn.size = sz;btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = "%s %d☀%s\n%s\n%s" % [sname, cost, (" [%s]" % key_str) if key_str != "" else "", role, str(card.get("desc", ""))]
	btn.add_theme_stylebox_override("normal", _make_box_style(Color(0.2, 0.16, 0.24), Color(0.5, 0.42, 0.6), 2, 5))
	btn.pressed.connect( func() -> void :
		if manager != null and manager.has_method("toggle_select_card"): manager.call("toggle_select_card", zid)
	)

	var art: = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: = IZombieCardAssets.get_card_texture(zid, true)
	art.texture = tex if tex != null else ZombieVisualAssets.get_zombie_portrait(zid)
	if compact:
		art.position = Vector2(3, 3);art.size = Vector2(58, 35)
		btn.add_child(art)
		var n_c: = _make_lbl(btn, Vector2(62, 2), Vector2(maxf(28.0, sz.x - 65.0), 17), sname, 10, Color(0.95, 0.94, 0.9))
		n_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;n_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c_c: = _make_lbl(btn, Vector2(62, 19), Vector2(maxf(28.0, sz.x - 65.0), 18), "%d☀" % cost, 11, Color(1.0, 0.92, 0.34))
		c_c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;c_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_cost_labels[zid] = c_c
	else:
		art.position = Vector2(3, 3);art.size = Vector2(sz.x - 6.0, 41.0)
		btn.add_child(art)
		if key_str != "":
			var k_lbl: = _make_lbl(btn, Vector2(4, 2), Vector2(18, 14), key_str, 10, Color(1.0, 0.96, 0.72))
			k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n_lbl: = _make_lbl(btn, Vector2(2, 44), Vector2(sz.x - 4.0, 17), sname, 11, Color(0.96, 0.95, 0.92))
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pill: = Panel.new();pill.position = Vector2(6, 62);pill.size = Vector2(sz.x - 12.0, 18)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", _make_box_style(Color(0.95, 0.91, 0.8, 0.96), Color(0.46, 0.36, 0.22), 1, 3))
		btn.add_child(pill)
		var c_lbl: = Label.new();c_lbl.position = Vector2(6, 62);c_lbl.size = Vector2(sz.x - 12.0, 18)
		c_lbl.text = "%d" % cost;c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c_lbl.add_theme_font_size_override("font_size", 12);c_lbl.add_theme_color_override("font_color", Color(0.18, 0.12, 0.05))
		c_lbl.add_theme_constant_override("outline_size", 0);c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(c_lbl)
		_card_cost_labels[zid] = c_lbl
	_card_buttons[zid] = btn;_card_art_rects[zid] = art
	return btn


func _make_lbl(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, col: Color) -> Label:
	var lbl: = Label.new();lbl.position = pos;lbl.size = sz;lbl.text = txt
	lbl.add_theme_font_size_override("font_size", fsz);lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.08, 0.95))
	lbl.add_theme_constant_override("outline_size", 2);parent.add_child(lbl);return lbl


func _build_toast() -> void :
	_toast_label = _make_lbl(self, Vector2(340, 108), Vector2(600, 34), "", 18, Color(1.0, 0.92, 0.42))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0;_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_toast(msg: String, color: Color = Color(1.0, 0.92, 0.42)) -> void :
	if _toast_label == null: return
	_toast_label.text = msg;_toast_label.add_theme_color_override("font_color", color);_toast_label.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid(): _toast_tween.kill()
	_toast_tween = create_tween();_toast_tween.tween_interval(1.3);_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.45)


func refresh_skill_buttons(horn_cd: float, active_timer: float = 0.0) -> void :
	if _grave_btn != null and manager != null:
		var grave_cd: float = IZombieRogueRuntime.grave_drop_cd_remaining
		_grave_btn.text = "墓碑 %.0fs" % ceilf(grave_cd) if grave_cd > 0.0 else "墓碑 [R]"
		_grave_btn.disabled = grave_cd > 0.0 or int(manager.get("current_sun")) < IZombieGraveDrop.SUN_COST
		_grave_btn.set_pressed_no_signal(manager.get("selected_zombie_id") == IZombieGraveDrop.SELECTION_ID)
	if _horn_btn == null: return
	if active_timer > 0.0:
		_horn_btn.text = "狂暴 %.0fs" % ceilf(active_timer);_horn_btn.disabled = true
	elif horn_cd > 0.0:
		_horn_btn.text = "号角 %.0fs" % ceilf(horn_cd);_horn_btn.disabled = true
	else:
		_horn_btn.text = "号角 [Q]";_horn_btn.disabled = false


func refresh(stage: int, sun: int, coins: int, brains_done: int, selected_id: String, speed_mult: float, safe_harvest: bool, hand_ids: Array[String] = [], horn_cd: float = 0.0) -> void :
	if not hand_ids.is_empty():
		_rebuild_card_bar(hand_ids)
	if _stage_label != null: _stage_label.text = "僵王攻城 %d/%d" % [stage, IZombieMode.MAX_STAGES]
	if _sun_label != null: _sun_label.text = "☀ %d" % sun
	if _coin_label != null: _coin_label.text = "僵王币: %d" % coins
	if _brain_label != null: _brain_label.text = "吞脑: %d / %d" % [brains_done, GridManager.ROWS]
	if _speed_btn != null: _speed_btn.text = "速度 ×%d" % int(round(speed_mult))
	if _harvest_btn != null: _harvest_btn.visible = safe_harvest
	refresh_skill_buttons(horn_cd, IZombieRogueRuntime.horn_active_timer)
	var compact: = _card_buttons.size() > 12
	for zid_v in _card_buttons.keys():
		var zid: = str(zid_v)
		var btn: = _card_buttons[zid] as Button
		var art: = _card_art_rects.get(zid) as TextureRect
		var c_lbl: = _card_cost_labels.get(zid) as Label
		var cost: = IZombieRogueRuntime.get_effective_cost(zid, true)
		var sel: = zid == selected_id
		var afford: = sun >= cost
		if c_lbl != null: c_lbl.text = ("%d☀" % cost) if compact else ("免费!" if cost == 0 else "%d" % cost)
		if art != null:
			var dt: = IZombieCardAssets.get_card_texture(zid, afford)
			if dt != null: art.texture = dt
		var border: = Color(1.0, 0.88, 0.24) if sel else (Color(0.56, 0.48, 0.68) if afford else Color(0.28, 0.24, 0.3))
		var bg: = Color(0.36, 0.28, 0.12) if sel else (Color(0.22, 0.18, 0.28) if afford else Color(0.12, 0.11, 0.14))
		btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 3 if sel else 2, 5))
		btn.modulate = Color.WHITE if afford else Color(0.86, 0.86, 0.88, 0.92)


func spawn_flying_sun_fx(from_world_pos: Vector2, amount: int) -> void :
	var tex: = VisualAssets.get_texture("res://assets/effects/sun.png")
	if tex != null:
		var sp: = Sprite2D.new();sp.texture = tex;sp.position = from_world_pos;sp.scale = Vector2(0.55, 0.55);sp.z_index = 40;add_child(sp)
		var tw: = sp.create_tween().set_parallel(true)
		tw.tween_property(sp, "position", Vector2(72.0, 42.0), 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sp, "scale", Vector2(0.28, 0.28), 0.52);tw.tween_property(sp, "modulate:a", 0.25, 0.52)
		tw.chain().tween_callback(sp.queue_free)
	var pop: = _make_lbl(self, from_world_pos + Vector2(-24, -44), Vector2(70, 24), "+%d☀" % amount, 16, Color(1.0, 0.94, 0.32))
	pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw2: = pop.create_tween().set_parallel(true)
	tw2.tween_property(pop, "position:y", pop.position.y - 34.0, 0.55);tw2.tween_property(pop, "modulate:a", 0.0, 0.55)
	tw2.chain().tween_callback(pop.queue_free)


func clear_modal() -> void :
	if _modal_root != null and is_instance_valid(_modal_root): _modal_root.queue_free()
	_modal_root = null


func show_result_modal(kind: String, info: Dictionary) -> void :
	clear_modal()
	var root: = Control.new();root.set_anchors_preset(Control.PRESET_FULL_RECT);add_child(root);_modal_root = root
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT);dim.color = Color(0.0, 0.0, 0.0, 0.62);root.add_child(dim)
	var panel: = Control.new();panel.position = Vector2(360, 128);panel.size = Vector2(560, 464);root.add_child(panel)
	var rim: = Color(0.96, 0.8, 0.28) if kind != "defeat" else Color(0.94, 0.42, 0.38)
	var frame: = NinePatchRect.new();frame.position = Vector2(0, 44);frame.size = Vector2(560, 420)
	frame.texture = VisualAssets.get_texture("res://assets/ui/dialog_panel.png")
	frame.patch_margin_left = 48;frame.patch_margin_top = 56;frame.patch_margin_right = 56;frame.patch_margin_bottom = 106;panel.add_child(frame)
	var skull: = TextureRect.new();skull.position = Vector2(162, 0);skull.size = Vector2(236, 80)
	skull.texture = VisualAssets.get_texture("res://assets/ui/dialog_header.png")
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE;panel.add_child(skull)

	var title_txt: = "第 %d 关攻破！" % int(info.get("stage", 1))
	if kind == "run_victory": title_txt = "征服成功 %d/%d" % [IZombieMode.MAX_STAGES, IZombieMode.MAX_STAGES]
	elif kind == "defeat": title_txt = "攻城破产败北"
	var t_lbl: = _make_lbl(panel, Vector2(44, 88), Vector2(472, 42), title_txt, 26, rim)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;FontStyles.apply_title(t_lbl)
	var body: = ("剩余阳光不足以投放最低费僵尸，且场上已无存活单位。\n\n本局吞脑：%d 颗\n累计僵王币：%d" % [int(info.get("brains_total", 0)), int(info.get("total_coins", 0))]) if kind == "defeat" else ("本关余阳：%d☀  →  结转下关：%d☀（封顶 150☀）\n溢出折算：%d☀  →  +%d 僵王币\n通关赏金：+%d 僵王币\n累计僵王币：%d" % [int(info.get("remaining_sun", 0)), int(info.get("carry", 0)), int(info.get("overflow", 0)), int(info.get("overflow_coins", 0)), int(info.get("stage_bonus", 0)), int(info.get("total_coins", 0))])
	if kind == "run_victory":
		body = "本局吞脑：%d 颗\n结算僵王币：%d" % [IZombieMode.brains_eaten_total, int(info.get("total_coins", 0))]
	var b_lbl: = _make_lbl(panel, Vector2(56, 146), Vector2(448, 152), body, 16, Color(0.92, 0.92, 0.88))
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var btn_row: = HBoxContainer.new();btn_row.position = Vector2(40, 344);btn_row.size = Vector2(480, 56)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER;btn_row.add_theme_constant_override("separation", 14);panel.add_child(btn_row)
	if kind == "stage_clear":
		_add_modal_btn(btn_row, "僵王补给站", true, func() -> void : manager.call("open_supply_shop"))
		_add_modal_btn(btn_row, "直接下一关", false, func() -> void : manager.call("go_next_stage"))
	else:
		_add_modal_btn(btn_row, "再来一局" if kind == "run_victory" else "重新挑战", true, func() -> void : manager.call("restart_run"))
		_add_modal_btn(btn_row, "返回主菜单", false, func() -> void : manager.call("return_to_main_menu"))


func _add_modal_btn(parent: Node, txt: String, is_primary: bool, cb: Callable) -> void :
	var btn: = Button.new();btn.custom_minimum_size = Vector2(180, 50);btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE;btn.add_theme_font_size_override("font_size", 18)
	if is_primary: VisualAssets.apply_cta_button_style(btn)
	else: VisualAssets.apply_stone_button_style(btn)
	btn.pressed.connect(cb);parent.add_child(btn)
