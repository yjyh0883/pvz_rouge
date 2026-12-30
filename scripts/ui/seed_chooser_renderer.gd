extends RefCounted
class_name SeedChooserRenderer

const BOARD_COLS: int = 7
const BOARD_MIN_SLOTS: int = 28
const BOARD_PACKET_SIZE: Vector2 = Vector2(82.0, 102.0)
const SELECTED_DIM_MODULATE: Color = Color(0.42, 0.39, 0.36, 0.92)


static func get_bank_slot_width(card_slots: int) -> float:
	return 76.0 if card_slots <= 8 else (68.0 if card_slots <= 10 else 58.0)


static func render_bank_slots(box: HBoxContainer, selected: Array[String], card_slots: int, by_id: Dictionary, on_remove: Callable, on_inspect: Callable = Callable()) -> void :
	for c in box.get_children():
		c.queue_free()
	var slot_w: float = get_bank_slot_width(card_slots)
	for i in range(card_slots):
		if i < selected.size():
			var pid: = selected[i]
			var s_info: Dictionary = by_id.get(pid, {"plant_id": pid, "star": 1, "exp": 0})
			var star: = int(s_info.get("star", 1))
			var is_im: bool = (pid == "imitater")
			var pd: = DataRegistry.get_plant(pid)
			var btn: = Button.new()
			btn.custom_minimum_size = Vector2(slot_w, 84); btn.flat = true
			var img: = TextureRect.new(); img.set_anchors_preset(Control.PRESET_FULL_RECT)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; img.stretch_mode = TextureRect.STRETCH_SCALE
			img.mouse_filter = Control.MOUSE_FILTER_IGNORE
			img.texture = VisualAssets.get_plant_card_texture(pid)
			btn.add_child(img)
			var csz: Vector2 = Vector2(20.0, 21.0) if slot_w >= 68.0 else Vector2(17.0, 18.0)
			PlantTierInfoHelper.ensure_tier_crest(btn, Vector2(2.0, 2.0), csz, star, is_im, star)
			if pd:
				var pill: Panel = PvzSeedPacketHelper.attach_card_sun_bar(btn, int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star))), Vector2(2, 56), Vector2(slot_w - 4, 26), 16)
				pill.name = "CostPill"
				var cl: Label = pill.find_child("SunCostLabel", true, false) as Label
				if cl != null:
					cl.name = "CostLabel"
			btn.tooltip_text = ""
			btn.pressed.connect(func() -> void:
				if bool(btn.get_meta("_lp_fired", false)):
					btn.set_meta("_lp_fired", false); return
				on_remove.call(i)
			)
			if on_inspect.is_valid():
				_attach_inspect_triggers(btn, pid, on_inspect)
			box.add_child(btn)
		else:
			var emp: = Panel.new()
			emp.custom_minimum_size = Vector2(slot_w, 84)
			emp.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well(Color(0.24, 0.16, 0.08, 0.65), Color(0.52, 0.36, 0.18, 0.78), 6))
			var el: = make_lbl("空", 14, Color(0.86, 0.78, 0.64, 0.80), HORIZONTAL_ALIGNMENT_CENTER)
			el.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
			el.set_anchors_preset(Control.PRESET_FULL_RECT); el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			emp.add_child(el); box.add_child(emp)


static func render_board_plants(grid: GridContainer, selected: Array[String], by_id: Dictionary, on_toggle: Callable, show_locked: bool = true, on_hover: Callable = Callable(), on_long_press: Callable = Callable()) -> void :
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	var owned_list: Array[String] = []
	var locked_list: Array[String] = []
	for pid_v in DataRegistry.get_all_plant_ids():
		var pid: = str(pid_v)
		if by_id.has(pid):
			owned_list.append(pid)
		elif show_locked:
			locked_list.append(pid)
	owned_list.sort(); locked_list.sort()

	var norm_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0, 0, 0, 0), Color(0.16, 0.08, 0.03, 0.85), 1, 4)
	var hover_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.94, 0.62, 0.10), Color(1.0, 0.90, 0.42, 0.95), 2, 4)
	var press_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.0, 0.0, 0.0, 0.18), Color(1.0, 0.90, 0.42, 0.95), 2, 4)

	for pid in owned_list + locked_list:
		var is_owned: = by_id.has(pid)
		var is_selected: = is_owned and (pid in selected)
		var is_im: bool = (pid == "imitater")
		var pd: = DataRegistry.get_plant(pid)
		var s_dict: Dictionary = by_id.get(pid, {}) as Dictionary
		var star: = int(s_dict.get("star", 1))
		var exp: = int(s_dict.get("exp", 0))
		var card: = Button.new()
		card.custom_minimum_size = BOARD_PACKET_SIZE; card.flat = true; card.disabled = not is_owned
		card.focus_mode = Control.FOCUS_NONE; card.clip_contents = true
		card.add_theme_stylebox_override("normal", norm_sb)
		card.add_theme_stylebox_override("disabled", norm_sb)
		card.add_theme_stylebox_override("hover", hover_sb if is_owned else norm_sb)
		card.add_theme_stylebox_override("pressed", press_sb if is_owned else norm_sb)
		card.add_theme_stylebox_override("focus", norm_sb)

		var tex_r: = TextureRect.new()
		tex_r.name = "CardArt"
		tex_r.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex_r.stretch_mode = TextureRect.STRETCH_SCALE
		tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_r.texture = (ImitaterVisuals.get_disabled_card_texture() if (is_im and not is_owned) else VisualAssets.get_plant_card_texture(pid))
		if not is_owned and not is_im:
			tex_r.modulate = Color(0.45, 0.44, 0.48, 0.65)
		elif is_selected:
			tex_r.modulate = SELECTED_DIM_MODULATE
		card.add_child(tex_r)

		if is_owned and pd != null:
			var sun_bar: Panel = PvzSeedPacketHelper.attach_card_sun_bar(card, int(round(StatPipeline.get_plant_stat(pd, "sun_cost", star, 0, exp))), Vector2(3, 74), Vector2(76, 25), 16)
			if is_selected:
				sun_bar.modulate = SELECTED_DIM_MODULATE
			var crest: Control = PlantTierInfoHelper.ensure_tier_crest(card, Vector2(3.0, 3.0), Vector2(22.0, 23.0), star, is_im, star)
			if crest != null:
				crest.modulate = Color(0.92, 0.92, 0.92, 0.96) if is_selected else Color.WHITE
			PlantTierInfoHelper.ensure_exp_bar(card, Vector2(4.0, 70.0), Vector2(74.0, 3.0), star, exp, pid)
		elif not is_owned:
			var lock := UiLockIconHelper.set_node_lock_icon(card, true, Vector2.ZERO, 18.0)
			lock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			lock.offset_left = -22.0; lock.offset_right = -4.0
			lock.offset_top = 4.0; lock.offset_bottom = 22.0

		card.set_meta("pvz_selected_dim", is_selected)
		card.tooltip_text = ""
		card.pressed.connect(func() -> void:
			if bool(card.get_meta("_lp_fired", false)):
				card.set_meta("_lp_fired", false); return
			on_toggle.call(pid)
		)
		if is_owned:
			var insp_cb: Callable = on_long_press if on_long_press.is_valid() else on_hover
			if insp_cb.is_valid():
				_attach_inspect_triggers(card, pid, insp_cb)
		grid.add_child(card)

	var total_cards: int = owned_list.size() + locked_list.size()
	var target_slots: int = maxi(BOARD_MIN_SLOTS, ceili(float(maxi(1, total_cards)) / float(BOARD_COLS)) * BOARD_COLS)
	var well_sb := StyleBoxFlat.new()
	well_sb.bg_color = Color(0.24, 0.12, 0.05, 0.78)
	well_sb.border_color = Color(0.15, 0.07, 0.02, 0.92)
	well_sb.border_width_top = 3; well_sb.border_width_left = 2
	well_sb.border_width_right = 1; well_sb.border_width_bottom = 1
	well_sb.set_corner_radius_all(4)
	for idx in range(total_cards, target_slots):
		var well := Panel.new()
		well.name = "EmptySlotWell_%d" % idx
		well.custom_minimum_size = BOARD_PACKET_SIZE
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_theme_stylebox_override("panel", well_sb)
		grid.add_child(well)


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


static func _attach_inspect_triggers(btn: Button, pid: String, cb: Callable) -> void:
	if not PlatformProfile.is_touch_ui():
		btn.mouse_entered.connect(cb.bind(pid, btn, false))
		btn.mouse_exited.connect(cb.bind("", null, false))
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.35
	btn.add_child(timer)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(btn):
			btn.set_meta("_lp_fired", true)
			cb.call(pid, btn, true)
	)
	btn.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch:
			var st := ev as InputEventScreenTouch
			if st.pressed:
				btn.set_meta("_lp_fired", false)
				btn.set_meta("_lp_start", st.position)
				timer.start()
			else:
				timer.stop()
		elif ev is InputEventScreenDrag:
			var sd := ev as InputEventScreenDrag
			var start_p: Vector2 = btn.get_meta("_lp_start", sd.position) as Vector2
			if sd.position.distance_to(start_p) > 12.0:
				timer.stop()
		elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if PlatformProfile.is_touch_ui():
				if mb.pressed:
					btn.set_meta("_lp_fired", false)
					btn.set_meta("_lp_start", mb.position)
					timer.start()
				else:
					timer.stop()
	)


static func clean_lbl_style(l: Label, use_title: bool = false, outline_sz: int = 0) -> void :
	l.add_theme_constant_override("outline_size", outline_sz)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if outline_sz == 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if use_title: FontStyles.apply_title(l)
	else: FontStyles.apply_body(l)
