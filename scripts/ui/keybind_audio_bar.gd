extends RefCounted
class_name KeybindAudioBar

## 按键与音频弹窗置顶凹槽音频条构建器（音乐/音效滑条 + 矢量图标 + 高对比静音胶囊）


static func build(owner: Node) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "AudioPanel"
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(0, 52)
	panel.add_theme_stylebox_override("panel", KeybindStyleHelper.make_audio_strip_box())

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	panel.add_child(hb)

	var bgm_v := SaveService.get_audio_bgm_volume()
	var sfx_v := SaveService.get_audio_sfx_volume()
	var muted := SaveService.is_audio_muted()

	var bgm_ico := KeybindStyleHelper.make_glyph_icon("music", Color(0.95, 0.84, 0.48), 18.0)
	var bgm_name := _lbl("音乐", 14, Color(0.94, 0.88, 0.72))
	var bgm_sl := _slider(bgm_v)
	var bgm_pct := _lbl("%d%%" % int(round(bgm_v * 100.0)), 14, Color(0.98, 0.90, 0.62), HORIZONTAL_ALIGNMENT_RIGHT)
	bgm_pct.custom_minimum_size = Vector2(44, 0)
	hb.add_child(bgm_ico)
	hb.add_child(bgm_name)
	hb.add_child(bgm_sl)
	hb.add_child(bgm_pct)

	hb.add_child(KeybindStyleHelper.make_separator(true, 0.28))

	var sfx_ico := KeybindStyleHelper.make_glyph_icon("sfx", Color(0.76, 0.92, 0.66), 18.0)
	var sfx_name := _lbl("音效", 14, Color(0.84, 0.92, 0.78))
	var sfx_sl := _slider(sfx_v)
	var sfx_pct := _lbl("%d%%" % int(round(sfx_v * 100.0)), 14, Color(0.84, 0.96, 0.74), HORIZONTAL_ALIGNMENT_RIGHT)
	sfx_pct.custom_minimum_size = Vector2(44, 0)
	hb.add_child(sfx_ico)
	hb.add_child(sfx_name)
	hb.add_child(sfx_sl)
	hb.add_child(sfx_pct)

	var mute_btn := Button.new()
	mute_btn.name = "MuteToggleBtn"
	mute_btn.toggle_mode = true
	mute_btn.button_pressed = muted
	mute_btn.custom_minimum_size = Vector2(92, 32)
	mute_btn.add_theme_font_size_override("font_size", 13)
	hb.add_child(mute_btn)

	var sync_audio := func() -> void:
		if not is_instance_valid(owner):
			return
		var is_m: bool = mute_btn.button_pressed
		bgm_pct.text = "%d%%" % int(round(bgm_sl.value * 100.0))
		sfx_pct.text = "%d%%" % int(round(sfx_sl.value * 100.0))
		mute_btn.text = "已静音" if is_m else "静音"
		bgm_pct.modulate.a = 0.52 if is_m else 1.0
		sfx_pct.modulate.a = 0.52 if is_m else 1.0
		bgm_ico.modulate.a = 0.52 if is_m else 1.0
		KeybindStyleHelper.style_audio_slider(bgm_sl, is_m)
		KeybindStyleHelper.style_audio_slider(sfx_sl, is_m)
		KeybindStyleHelper.style_mute_capsule(mute_btn, is_m)
		sfx_ico.set("kind", "muted" if is_m else "sfx")
		sfx_ico.set("color", Color(0.96, 0.54, 0.42) if is_m else Color(0.76, 0.92, 0.66))
		sfx_ico.queue_redraw()
		Sfx.set_volumes(bgm_sl.value, sfx_sl.value, is_m)

	sync_audio.call()
	bgm_sl.value_changed.connect(func(_v: float) -> void: sync_audio.call())
	sfx_sl.value_changed.connect(func(_v: float) -> void: sync_audio.call())
	sfx_sl.drag_ended.connect(func(_c: bool) -> void: Sfx.play("ui_click", 0.03, -2.0))
	mute_btn.toggled.connect(func(_on: bool) -> void:
		sync_audio.call()
		Sfx.play("ui_click", 0.03, -2.0)
	)
	return panel


static func build_keybind_area(on_pick: Callable, out_buttons: Dictionary, out_labels: Dictionary) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "KeybindScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.clip_contents = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScrollGestureController.attach(scroll)

	var cols := HBoxContainer.new()
	cols.name = "ColumnsBox"
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 22)
	scroll.add_child(cols)

	var by_id: Dictionary = {}
	for entry in SaveService.KEYBIND_ACTIONS:
		var aid := str(entry["id"])
		by_id[aid] = str(entry["label"])
		out_labels[aid] = str(entry["label"])

	var combat_ids: Array[String] = ["pause", "speed_toggle"]
	var tactical_ids: Array[String] = ["bullet_time", "glove", "focus_fire", "shovel", "zen_water", "zen_fertilizer", "zen_spray"]

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.02
	left_col.add_theme_constant_override("separation", 2)
	left_col.add_child(_section_hdr("战斗控制", Color(0.56, 0.88, 1.0)))
	for i in range(combat_ids.size()):
		if by_id.has(combat_ids[i]):
			left_col.add_child(_bind_row(combat_ids[i], str(by_id[combat_ids[i]]), (i % 2) == 1, on_pick, out_buttons, false))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	left_col.add_child(gap)
	left_col.add_child(_section_hdr("战术与园艺", Color(0.95, 0.82, 0.44)))
	for i in range(tactical_ids.size()):
		if by_id.has(tactical_ids[i]):
			left_col.add_child(_bind_row(tactical_ids[i], str(by_id[tactical_ids[i]]), (i % 2) == 1, on_pick, out_buttons, false))
	cols.add_child(left_col)

	cols.add_child(KeybindStyleHelper.make_separator(true, 0.24))

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 6)
	right_col.add_child(_section_hdr("植物卡槽 1–12", Color(0.68, 0.94, 0.56)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	for i in range(1, 13):
		var cid := "card_%d" % i
		if by_id.has(cid):
			grid.add_child(_bind_row(cid, "卡槽 %d" % i, (((i - 1) / 2) % 2) == 1, on_pick, out_buttons, true))
	right_col.add_child(grid)
	cols.add_child(right_col)
	return scroll


static func _bind_row(aid: String, label_txt: String, is_odd: bool, on_pick: Callable, out_buttons: Dictionary, compact_cap: bool) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, 31)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", KeybindStyleHelper.make_row_box(is_odd))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	row.add_child(hb)

	var lbl := _lbl(label_txt, 14, Color(0.94, 0.90, 0.80))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(56 if compact_cap else 64, 26)
	btn.add_theme_font_size_override("font_size", 13)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void: on_pick.call(aid, label_txt))
	hb.add_child(btn)
	out_buttons[aid] = btn
	return row


static func _section_hdr(txt: String, col: Color) -> Label:
	var l := _lbl(txt, 14, col)
	l.custom_minimum_size = Vector2(0, 20)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func _slider(val: float) -> HSlider:
	var sl := HSlider.new()
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(110, 20)
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = val
	return sl


static func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l
