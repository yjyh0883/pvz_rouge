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
			btn.custom_minimum_size = Vector2(slot_w, 78);btn.flat = true
			var img: = TextureRect.new();img.set_anchors_preset(Control.PRESET_FULL_RECT)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;img.stretch_mode = TextureRect.STRETCH_SCALE
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.texture = VisualAssets.get_plant_card_texture(pid)
			btn.add_child(img)
			if star >= 2:
				var sl: = make_lbl("%d阶" % star, 11, StatPipeline.get_star_color(star), HORIZONTAL_ALIGNMENT_RIGHT)
				sl.position = Vector2(2, 2);sl.size = Vector2(slot_w - 6, 16)
				sl.add_theme_constant_override("outline_size", 3);btn.add_child(sl)
			if pd:
				var pill: = ColorRect.new()
				pill.name = "CostPill";pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pill.color = Color(0.95, 0.91, 0.78, 1.0)
				pill.position = Vector2(slot_w * 0.11, 56);pill.size = Vector2(slot_w * 0.58, 17)
				btn.add_child(pill)
				var cl: = make_lbl(str(int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star)))), 12, Color(0.12, 0.08, 0.02), HORIZONTAL_ALIGNMENT_CENTER)
				cl.name = "CostLabel";cl.position = Vector2(slot_w * 0.09, 55);cl.size = Vector2(slot_w * 0.62, 19)
				cl.add_theme_font_size_override("font_size", FontStyles.sz(12, 14, 16))
				clean_lbl_style(cl, false, 0);btn.add_child(cl)
			btn.tooltip_text = "点击移出：%s" % (pd.plant_name if pd else pid)
			btn.pressed.connect(on_remove.bind(i))
			box.add_child(btn)
		else:
			var emp: = Panel.new()
			emp.custom_minimum_size = Vector2(slot_w, 78)
			emp.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.16, 0.08, 0.55), Color(0.42, 0.3, 0.16, 0.72)))
			var el: = make_lbl("空", 12, Color(0.75, 0.68, 0.55, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
			el.set_anchors_preset(Control.PRESET_FULL_RECT);el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			emp.add_child(el);box.add_child(emp)


static func render_board_plants(grid: GridContainer, selected: Array[String], by_id: Dictionary, on_toggle: Callable) -> void :
	for c in grid.get_children():
		c.queue_free()
	var owned_list: Array[String] = []
	var locked_list: Array[String] = []
	for pid_v in DataRegistry.get_all_plant_ids():
		var pid: = str(pid_v)
		if by_id.has(pid): owned_list.append(pid)
		else: locked_list.append(pid)
	owned_list.sort();locked_list.sort()

	for pid in owned_list + locked_list:
		var is_owned: = by_id.has(pid)
		var is_picked: = pid in selected
		var pd: = DataRegistry.get_plant(pid)
		var star: = int((by_id.get(pid, {}) as Dictionary).get("star", 1))
		var card: = Button.new()
		card.custom_minimum_size = Vector2(108, 126);card.flat = false;card.disabled = not is_owned
		var bd: = Color(1.0, 0.88, 0.25) if is_picked else (StatPipeline.get_star_color(star) if is_owned else Color(0.35, 0.32, 0.28, 0.6))
		var bg: = Color(0.14, 0.28, 0.14, 0.92) if is_picked else Color(0.18, 0.13, 0.08, 0.92)
		var sb: = VisualAssets.make_wood_panel_style(bg, bd)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			card.add_theme_stylebox_override(st, sb)

		var tex_r: = TextureRect.new();tex_r.position = Vector2(18, 22);tex_r.size = Vector2(72, 74)
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_r.texture = ImitaterVisuals.get_disabled_card_texture() if (pid == "imitater" and not is_owned) else VisualAssets.get_plant_card_texture(pid)
		if not is_owned and pid != "imitater": tex_r.modulate = Color(0.38, 0.38, 0.42, 0.55)
		elif is_picked: tex_r.modulate = Color(0.65, 0.78, 0.65, 0.82)
		card.add_child(tex_r)

		var name_l: = make_lbl(pd.plant_name if pd else pid, 12, Color(0.98, 0.95, 0.86) if is_owned else Color(0.62, 0.6, 0.56), HORIZONTAL_ALIGNMENT_CENTER)
		name_l.position = Vector2(4, 98);name_l.size = Vector2(100, 22);name_l.clip_text = true;name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;card.add_child(name_l)

		if is_owned or is_picked:
			var badge_t: = "✓已选" if is_picked else ("%d阶" % star)
			var badge_c: = Color(0.55, 1.0, 0.55) if is_picked else StatPipeline.get_star_color(star)
			var b_lbl: = make_lbl(badge_t, 11, badge_c, HORIZONTAL_ALIGNMENT_RIGHT)
			b_lbl.position = Vector2(4, 3);b_lbl.size = Vector2(100, 17)
			clean_lbl_style(b_lbl, false, 2);card.add_child(b_lbl)
		else:
			var lock := UiLockIconHelper.set_node_lock_icon(card, true, Vector2.ZERO, 18.0)
			lock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			lock.offset_left = -26.0; lock.offset_right = -8.0
			lock.offset_top = 8.0; lock.offset_bottom = 26.0
			card.clip_contents = true

		if is_owned and pd:
			card.tooltip_text = "%s %d阶 ☀%d\n%s" % [pd.plant_name, star, int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star))), pd.description]
		else:
			card.tooltip_text = "%s · 尚未获得" % (pd.plant_name if pd else pid)
		card.pressed.connect(on_toggle.bind(pid))
		grid.add_child(card)


static func populate_zombie_preview(box: GridContainer, node: MapNode) -> void :
	for c in box.get_children():
		c.queue_free()
	if node == null or not node.is_combat_node():
		return
	for i in range(node.zombie_preview.size()):
		var z: Dictionary = node.zombie_preview[i]
		var chip: = Panel.new();chip.custom_minimum_size = Vector2(186, 48)
		chip.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.14, 0.12, 0.92), Color(0.42, 0.54, 0.4, 0.8)))
		var ico: = TextureRect.new();ico.position = Vector2(4, 4);ico.size = Vector2(40, 40)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var is_b: = bool(z.get("is_boss", false))
		var p_path: = str(z.get("portrait_path", ""))
		ico.texture = VisualAssets.get_texture(p_path) if (is_b and p_path != "") else (VisualAssets.get_boss_portrait(str(z["id"])) if is_b else VisualAssets.get_zombie_portrait(str(z["id"])))
		ico.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(str(z["id"]), false, false)
		chip.add_child(ico)
		var n_l: = make_lbl(str(z["name"]), 12, Color(0.98, 0.95, 0.86))
		n_l.position = Vector2(48, 4);n_l.size = Vector2(134, 18);n_l.clip_text = true;n_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;chip.add_child(n_l)
		var t_l: = make_lbl(str(z.get("trait_tag", "常规")), 11, Color(1.0, 0.76, 0.42))
		t_l.position = Vector2(48, 24);t_l.size = Vector2(134, 18);t_l.clip_text = true;t_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;chip.add_child(t_l)
		box.add_child(chip)


static func make_lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	if use_title: FontStyles.apply_title(l)
	else: FontStyles.apply_body(l)
