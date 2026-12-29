extends RefCounted
class_name SeedChooserRenderer


static func render_bank_slots(box: HBoxContainer, selected: Array[String], card_slots: int, by_id: Dictionary, on_remove: Callable) -> void :
	for c in box.get_children():
		c.queue_free()
	var slot_w: = 76.0 if card_slots <= 8 else (68.0 if card_slots <= 10 else 60.0)
	for i in range(card_slots):
		if i < selected.size():
			var pid: = selected[i]
			var s_info: Dictionary = by_id.get(pid, {"plant_id": pid, "star": 1, "exp": 0})
			var star: = int(s_info.get("star", 1))
			var pd: = DataRegistry.get_plant(pid)
			var btn: = Button.new()
			btn.custom_minimum_size = Vector2(slot_w, 78); btn.flat = true
			var img: = TextureRect.new(); img.set_anchors_preset(Control.PRESET_FULL_RECT)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; img.stretch_mode = TextureRect.STRETCH_SCALE
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.texture = VisualAssets.get_plant_card_texture(pid)
			btn.add_child(img)
			if star >= 2:
				var sl: = make_lbl("%d阶" % star, 11, StatPipeline.get_star_color(star), HORIZONTAL_ALIGNMENT_RIGHT)
				sl.position = Vector2(2, 2); sl.size = Vector2(slot_w - 6, 16)
				sl.add_theme_constant_override("outline_size", 3); btn.add_child(sl)
			if pd:
				var pill: = Panel.new()
				pill.name = "CostPill"; pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pill.position = Vector2(3, 53); pill.size = Vector2(slot_w - 6, 21)
				pill.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.SUN_BAR_BG, PvzSeedPacketHelper.SUN_BAR_BORDER, 1, 3))
				btn.add_child(pill)
				var cl: = make_lbl("%d☀" % int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star))), 14, Pvz1UiStyle.INK_DARK, HORIZONTAL_ALIGNMENT_CENTER)
				cl.name = "CostLabel"; cl.position = Vector2(3, 53); cl.size = Vector2(slot_w - 6, 21)
				cl.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 17))
				clean_lbl_style(cl, true, 0); btn.add_child(cl)
			btn.tooltip_text = ""
			btn.pressed.connect(on_remove.bind(i))
			box.add_child(btn)
		else:
			var emp: = Panel.new()
			emp.custom_minimum_size = Vector2(slot_w, 78)
			emp.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Color(0.24, 0.16, 0.08, 0.65), Color(0.52, 0.36, 0.18, 0.78), 6))
			var el: = make_lbl("空", 13, Color(0.86, 0.78, 0.64, 0.80), HORIZONTAL_ALIGNMENT_CENTER)
			el.set_anchors_preset(Control.PRESET_FULL_RECT); el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			emp.add_child(el); box.add_child(emp)


static func render_board_plants(grid: GridContainer, selected: Array[String], by_id: Dictionary, on_toggle: Callable, show_locked: bool = true) -> void :
	for c in grid.get_children():
		c.queue_free()
	var owned_list: Array[String] = []
	var locked_list: Array[String] = []
	for pid_v in DataRegistry.get_all_plant_ids():
		var pid: = str(pid_v)
		if by_id.has(pid): owned_list.append(pid)
		elif show_locked: locked_list.append(pid)
	owned_list.sort(); locked_list.sort()

	for pid in owned_list + locked_list:
		var is_owned: = by_id.has(pid)
		var is_picked: = pid in selected
		var pd: = DataRegistry.get_plant(pid)
		var star: = int((by_id.get(pid, {}) as Dictionary).get("star", 1))
		var card: = Button.new()
		card.custom_minimum_size = Vector2(110, 126); card.flat = false; card.disabled = not is_owned
		card.focus_mode = Control.FOCUS_NONE
		var bd: = Color(1.0, 0.88, 0.24) if is_picked else (StatPipeline.get_star_color(star) if (is_owned and star >= 2) else (Color(0.70, 0.50, 0.24) if is_owned else Color(0.42, 0.36, 0.30, 0.75)))
		var bg: = Color(0.32, 0.22, 0.10, 0.98) if is_picked else (Color(0.28, 0.18, 0.10, 0.96) if is_owned else Color(0.18, 0.14, 0.10, 0.90))
		var sb: = PvzSeedPacketHelper.make_frame_style(bg, bd, 3 if is_picked else 2, 7)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			card.add_theme_stylebox_override(st, sb)

		if is_owned:
			card.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(6, 6), Vector2(98, 70)))
		var tex_r: = TextureRect.new()
		tex_r.position = Vector2(16, 8) if is_owned else Vector2(19, 18)
		tex_r.size = Vector2(78, 66) if is_owned else Vector2(72, 74)
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_r.texture = (ImitaterVisuals.get_disabled_card_texture() if (pid == "imitater" and not is_owned) else (VisualAssets.get_plant_portrait(pid) if is_owned else VisualAssets.get_plant_card_texture(pid)))
		if not is_owned and pid != "imitater":
			tex_r.modulate = Color(0.45, 0.44, 0.48, 0.62)
		card.add_child(tex_r)

		if is_owned and pd != null:
			var sbar: = Panel.new()
			sbar.position = Vector2(6, 75); sbar.size = Vector2(98, 21); sbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sbar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(PvzSeedPacketHelper.SUN_BAR_BG, PvzSeedPacketHelper.SUN_BAR_BORDER, 1, 3))
			var sl_c: = Pvz1UiStyle.make_ink_label("%d☀" % int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star))), 15, 17, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
			sl_c.set_anchors_preset(Control.PRESET_FULL_RECT); sbar.add_child(sl_c); card.add_child(sbar)

		var name_l: = make_lbl(pd.plant_name if pd else pid, 15, Color(1.0, 0.98, 0.90) if is_owned else Color(0.84, 0.80, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
		name_l.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 19))
		name_l.position = Vector2(4, 97); name_l.size = Vector2(102, 25); name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		clean_lbl_style(name_l, is_owned, 2)
		card.add_child(name_l)

		if is_picked:
			var pk := Panel.new()
			pk.position = Vector2(34, 4) if PlatformProfile.is_mobile() else Vector2(52, 4)
			pk.size = Vector2(72, 26) if PlatformProfile.is_mobile() else Vector2(54, 20)
			pk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pk.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.16, 0.58, 0.18, 0.97), Color(0.72, 1.0, 0.60), 5, 0, 0))
			var pl := Pvz1UiStyle.make_wood_label("✓已选", 12, 18, Color.WHITE, true, false, HORIZONTAL_ALIGNMENT_CENTER)
			pl.set_anchors_preset(Control.PRESET_FULL_RECT); pk.add_child(pl); card.add_child(pk)
		elif is_owned and star >= 2:
			var b_lbl: = make_lbl("%d阶" % star, 13, StatPipeline.get_star_color(star), HORIZONTAL_ALIGNMENT_RIGHT)
			b_lbl.position = Vector2(4, 4); b_lbl.size = Vector2(100, 20)
			clean_lbl_style(b_lbl, true, 2); card.add_child(b_lbl)
		elif not is_owned:
			var lock := UiLockIconHelper.set_node_lock_icon(card, true, Vector2.ZERO, 18.0)
			lock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			lock.offset_left = -26.0; lock.offset_right = -8.0
			lock.offset_top = 8.0; lock.offset_bottom = 26.0
			card.clip_contents = true

		card.tooltip_text = ""
		card.pressed.connect(on_toggle.bind(pid))
		grid.add_child(card)


static func populate_zombie_preview(box: GridContainer, node: MapNode, on_select: Callable = Callable()) -> void :
	for c in box.get_children():
		c.queue_free()
	if node == null or not node.is_combat_node():
		return
	for i in range(node.zombie_preview.size()):
		var z: Dictionary = node.zombie_preview[i]
		var zid: = str(z.get("id", "basic"))
		var is_b: = bool(z.get("is_boss", false))
		var chip: = Button.new(); chip.custom_minimum_size = Vector2(190, 66); chip.focus_mode = Control.FOCUS_NONE
		var n_sb: = Pvz1UiStyle.make_paper_card(Color(0.76, 0.22, 0.18) if is_b else Pvz1UiStyle.CARD_RIM, 0, 0, Color(1.0, 0.93, 0.90) if is_b else Color(0.99, 0.95, 0.87))
		var h_sb: = Pvz1UiStyle.make_paper_card(Color(0.94, 0.72, 0.18), 0, 0, Color(1.0, 0.97, 0.88))
		chip.add_theme_stylebox_override("normal", n_sb)
		chip.add_theme_stylebox_override("hover", h_sb)
		chip.add_theme_stylebox_override("pressed", h_sb)
		chip.add_theme_stylebox_override("focus", h_sb)
		VisualAssets.add_hover_pop(chip, 1.03)
		var ico: = TextureRect.new(); ico.position = Vector2(6, 9); ico.size = Vector2(48, 48)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = BattleZombieIntelRenderer.get_card_texture(z, true)
		ico.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(zid, false, false)
		chip.add_child(ico)
		var n_l: = Pvz1UiStyle.make_ink_label(str(z["name"]), 17, 19, Pvz1UiStyle.INK_RED if is_b else Pvz1UiStyle.INK_DARK, true)
		n_l.position = Vector2(58, 7); n_l.size = Vector2(128, 26); n_l.clip_text = true; n_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; chip.add_child(n_l)
		var t_l: = Pvz1UiStyle.make_ink_label(str(z.get("trait_tag", "常规")), 15, 18, Color(0.38, 0.19, 0.02), false)
		t_l.position = Vector2(58, 35); t_l.size = Vector2(128, 24); t_l.clip_text = true; t_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; chip.add_child(t_l)
		if on_select.is_valid():
			chip.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); on_select.call(zid))
		box.add_child(chip)


static func make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: = Label.new(); l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(14, sz + 2), maxi(18, sz + 4)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func clean_lbl_style(l: Label, use_title: bool = false, outline_sz: int = 0) -> void :
	l.add_theme_constant_override("outline_size", outline_sz)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if outline_sz == 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if use_title: FontStyles.apply_title(l)
	else: FontStyles.apply_body(l)
