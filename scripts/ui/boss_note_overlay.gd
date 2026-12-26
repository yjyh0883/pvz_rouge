extends CanvasLayer
class_name BossNoteOverlay



signal acknowledged()
signal cancelled()

const NOTE_BG: = "res://assets/ui/boss_note/zombie_note_bg.png"
const NOTE_INK: = "res://assets/ui/boss_note/zombie_final_ink.png"

var _node: MapNode = null


static func open_for_boss(parent: Node, node: MapNode, on_ack: Callable, on_cancel: Callable = Callable()) -> BossNoteOverlay:
	var ov: = BossNoteOverlay.new()
	ov._node = node
	if on_ack.is_valid(): ov.acknowledged.connect(on_ack)
	if on_cancel.is_valid(): ov.cancelled.connect(on_cancel)
	parent.add_child(ov)
	return ov


func _ready() -> void :
	layer = 96
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: dismiss_note()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		dismiss_note()


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.86);add_child(dim)

	var act_idx: = _node.act_index if _node != null else RunData.current_act
	var act_cfg: = TowerActConfig.get_act(act_idx)
	var b_info: = BossRosterCatalog.resolve_boss_display(act_idx, _node.wave_mod if _node != null else {}, RunMetaHelper.get_act_boss_id(RunData))
	var boss_id: = str(b_info.get("boss_id", act_cfg.get("boss_id", "pansidong_queen")))
	var boss_vid: = str(b_info.get("variant_id", act_cfg.get("boss_variant_id", boss_id)))
	var boss_name: = str(b_info.get("boss_name", act_cfg.get("boss_name", "阶段首领")))
	var boss_taunt: = str(b_info.get("boss_taunt", ""))
	var is_final: = act_idx >= TowerActConfig.TOTAL_ACTS

	var note: = TextureRect.new()
	note.name = "NoteCard"
	note.position = Vector2(280, 74);note.size = Vector2(720, 480)
	note.texture = VisualAssets.get_texture(NOTE_BG)
	note.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;note.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(note)

	if is_final:
		var wm: = TextureRect.new()
		wm.position = Vector2(74, 152);wm.size = Vector2(570, 260)
		wm.texture = VisualAssets.get_texture(NOTE_INK)
		wm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;wm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wm.modulate = Color(1.0, 1.0, 1.0, 0.16);wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.add_child(wm)

	var header: = _make_lbl("致草坪的守护者：", 24, FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false, true, true)
	header.position = Vector2(62, 46);header.size = Vector2(430, 34)
	note.add_child(header)

	var act_tag: = _make_lbl("%s · %s" % [str(act_cfg.get("short", "第I幕")), "终极决战战书" if is_final else "首领战书"], 15, Color(0.64, 0.16, 0.1), HORIZONTAL_ALIGNMENT_LEFT, false, true, false)
	act_tag.position = Vector2(62, 82);act_tag.size = Vector2(390, 24)
	note.add_child(act_tag)

	var boss_box: = _build_polaroid_boss_card(_resolve_boss_portrait(boss_vid, boss_id), boss_name)
	note.add_child(boss_box)

	var raw_taunt: = boss_taunt if boss_taunt != "" else _build_taunt_text(act_idx, boss_name)
	var letter_scroll: = ScrollContainer.new()
	letter_scroll.name = "LetterScroll"
	letter_scroll.position = Vector2(62, 114); letter_scroll.size = Vector2(422, 174)
	letter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	note.add_child(letter_scroll)
	var letter_rtl: = RichTextLabel.new()
	letter_rtl.bbcode_enabled = true; letter_rtl.fit_content = true; letter_rtl.scroll_active = false
	letter_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	letter_rtl.custom_minimum_size = Vector2(408, 0)
	letter_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flavor_f: Font = FontStyles.get_flavor_font()
	if flavor_f != null:
		letter_rtl.add_theme_font_override("normal_font", flavor_f)
		letter_rtl.add_theme_font_override("bold_font", flavor_f)
	var l_fsz: int = FontStyles.sz(20, 21, 23)
	letter_rtl.add_theme_font_size_override("normal_font_size", l_fsz)
	letter_rtl.add_theme_font_size_override("bold_font_size", l_fsz)
	letter_rtl.add_theme_constant_override("line_separation", 8)
	letter_rtl.add_theme_color_override("default_color", Color(0.16, 0.09, 0.05))
	letter_rtl.add_theme_constant_override("outline_size", 0)
	letter_rtl.text = _highlight_taunt_bbcode(raw_taunt, boss_name)
	letter_scroll.add_child(letter_rtl)

	var env_txt: = ""
	if _node != null:
		env_txt = "战场情报：%s · %s · %s · 共 %d 波" % [_node.get_time_label(), _node.get_terrain_label(), str(_node.env_hazard.get("name", "晴朗")), _node.sub_waves]
	var env_lbl: = _make_lbl(env_txt, 14, Color(0.28, 0.14, 0.05), HORIZONTAL_ALIGNMENT_LEFT, true, true, false)
	env_lbl.position = Vector2(64, 294);env_lbl.size = Vector2(592, 28)
	FontStyles.reading_scroll(note, env_lbl, Vector2(64, 294), Vector2(592, 34))

	var escorts: = HBoxContainer.new()
	escorts.position = Vector2(64, 330);escorts.size = Vector2(592, 64)
	escorts.add_theme_constant_override("separation", 10)
	note.add_child(escorts)
	_fill_escorts(escorts)

	var sig: = _make_lbl("—— %s 亲笔" % boss_name, 16, Color(0.28, 0.14, 0.05), HORIZONTAL_ALIGNMENT_RIGHT, false, true, true)
	sig.position = Vector2(400, 404);sig.size = Vector2(256, 28)
	note.add_child(sig)

	var btn_row: = HBoxContainer.new()
	btn_row.position = Vector2(360, 574);btn_row.size = Vector2(560, 56)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER;btn_row.add_theme_constant_override("separation", 24)
	add_child(btn_row)

	var cancel_btn: = Button.new()
	cancel_btn.custom_minimum_size = Vector2(180, 52);cancel_btn.text = "返回"
	cancel_btn.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 24));cancel_btn.add_theme_constant_override("outline_size", 2)
	VisualAssets.apply_stone_button_style(cancel_btn);cancel_btn.pressed.connect(dismiss_note);btn_row.add_child(cancel_btn)

	var ack_btn: = Button.new()
	ack_btn.custom_minimum_size = Vector2(320, 56);ack_btn.text = "⚔ 迎战！"
	ack_btn.add_theme_font_size_override("font_size", FontStyles.sz(21, 23, 26));ack_btn.add_theme_constant_override("outline_size", 2)
	VisualAssets.apply_cta_button_style(ack_btn);ack_btn.pressed.connect(accept_note);btn_row.add_child(ack_btn)

	note.scale = Vector2(0.86, 0.86);note.modulate.a = 0.0;note.pivot_offset = note.size * 0.5
	var tw: = create_tween().set_parallel(true)
	tw.tween_property(note, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(note, "modulate:a", 1.0, 0.18)


func _resolve_boss_portrait(boss_vid: String, boss_id: String) -> Texture2D:
	var stem: String = str(VisualAssets.BOSS_PORTRAIT_BY_ID.get(boss_id, boss_vid))
	for cand: String in [stem, boss_vid, boss_id]:
		if cand == "": continue
		var p := "res://assets/ui/bosses/%s.png" % cand
		if ResourceLoader.exists(p):
			var tex := VisualAssets.get_texture(p)
			if tex != null: return tex
	var z_tex := VisualAssets.get_zombie_portrait(boss_id)
	return z_tex if z_tex != null else VisualAssets.get_boss_portrait(boss_vid if boss_vid != "" else boss_id)


func _build_polaroid_boss_card(tex: Texture2D, boss_name: String) -> Panel:
	var card := Panel.new()
	card.name = "BossPolaroidCard"
	card.position = Vector2(494, 34); card.size = Vector2(168, 178)
	card.pivot_offset = card.size * 0.5; card.rotation = 0.05
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.98, 0.96, 0.90, 1.0)
	sb.border_color = Color(0.56, 0.44, 0.30, 0.92)
	sb.set_border_width_all(2); sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.38); sb.shadow_size = 7; sb.shadow_offset = Vector2(2, 4)
	card.add_theme_stylebox_override("panel", sb)

	var bg := RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(10, 10), Vector2(148, 126))
	card.add_child(bg)
	var b_img := TextureRect.new()
	b_img.position = Vector2(16, 12); b_img.size = Vector2(136, 122)
	b_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; b_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b_img.texture = tex; b_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(b_img)

	var tape := ColorRect.new()
	tape.position = Vector2(56, -8); tape.size = Vector2(56, 18); tape.rotation = -0.08
	tape.color = Color(0.95, 0.88, 0.62, 0.78); tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(tape)

	var b_lbl := _make_lbl(boss_name, 15, Color(0.24, 0.12, 0.04), HORIZONTAL_ALIGNMENT_CENTER, false, true, true)
	b_lbl.position = Vector2(6, 140); b_lbl.size = Vector2(156, 30)
	b_lbl.clip_text = true; b_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(b_lbl)
	return card


func _highlight_taunt_bbcode(raw: String, boss_name: String) -> String:
	var out := raw
	for kw: String in [boss_name, "撑杆先锋", "路障军团", "冰霜铁桶", "橄榄重装", "永夜狂潮", "小丑爆破手", "交出脑子", "脑子"]:
		if kw != "" and kw in out:
			out = out.replace(kw, "[color=#9B1B14][b]%s[/b][/color]" % kw)
	return out


func _fill_escorts(box: HBoxContainer) -> void :
	if _node == null or _node.zombie_preview.is_empty():
		return
	var cnt := mini(4, _node.zombie_preview.size())
	var pill_w := 184.0 if cnt <= 3 else 142.0
	for i in range(cnt):
		var zp: Dictionary = _node.zombie_preview[i]
		var pill: = Panel.new(); pill.custom_minimum_size = Vector2(pill_w, 58)
		var psb := VisualAssets.make_wood_panel_style(Color(0.95, 0.91, 0.80, 0.98), Color(0.54, 0.36, 0.18, 0.96))
		psb.set_border_width_all(2); psb.border_width_bottom = 3; psb.set_corner_radius_all(8)
		pill.add_theme_stylebox_override("panel", psb)
		var frame := RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(6, 6), Vector2(46, 46))
		pill.add_child(frame)
		var ico: = TextureRect.new(); ico.position = Vector2(8, 8); ico.size = Vector2(42, 42)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = _resolve_boss_portrait(str(zp.get("id", "")), str(zp.get("id", ""))) if bool(zp.get("is_boss", false)) else VisualAssets.get_zombie_portrait(str(zp.get("id", "basic")))
		pill.add_child(ico)
		var n_l: = _make_lbl(str(zp.get("name", "")), 14 if cnt <= 3 else 12, FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, false, true, false)
		n_l.position = Vector2(58, 12); n_l.size = Vector2(pill_w - 64.0, 34)
		n_l.clip_text = true; n_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pill.add_child(n_l)
		box.add_child(pill)


func _build_taunt_text(act_idx: int, boss_name: String) -> String:
	match act_idx:
		1:
			return "别再躲在那些豌豆后面了！\n我是 %s，撑杆先锋与路障军团已经在前院外集结完毕——准备好交出脑子了吗？" % boss_name
		2:
			return "寒风正在冻结你的阳光防线。\n%s 将率领冰霜铁桶、冰车与橄榄重装踏平冻土，你的火炬能撑几轮？" % boss_name
		_:
			return "房子里的守护者：\n你拒绝了我们的全部条件。%s 与永夜狂潮、小丑爆破手已兵临城下——把脑子与家园拱手献上吧！" % boss_name


func accept_note() -> void :
	Sfx.play("ui_click", 0.04)
	acknowledged.emit()
	queue_free()


func dismiss_note() -> void :
	Sfx.play("ui_click", 0.04)
	cancelled.emit()
	queue_free()


func _make_lbl(txt: String, sz: int, col: Color, align: int, wrap: bool = false, on_paper: bool = true, use_flavor: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE;l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 0 if on_paper else 2)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if on_paper: l.add_theme_constant_override("line_spacing", 6)
	if use_flavor: FontStyles.apply_flavor(l, sz)
	else: FontStyles.apply_body(l, sz)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
