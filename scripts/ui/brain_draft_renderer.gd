extends RefCounted
class_name BrainDraftRenderer



const GOLD_SEL: = Color(1.0, 0.86, 0.28, 1.0)
const SUBTLE_BORDER: = Color(0.48, 0.34, 0.18, 0.78)
const INK_DARK: = FontStyles.INK_PARCHMENT_PRIMARY


static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func _short_brain_name(raw_name: String) -> String:
	return raw_name.replace("大脑", "").strip_edges()


static func build_brain_card(trait_d: Dictionary, on_pick: Callable) -> Dictionary:
	return BrainSelectStep1Helper.build_brain_card(trait_d, on_pick)


static func _clear_children(node: Node) -> void :
	for c in node.get_children():
		node.remove_child(c);c.queue_free()


static func render_step1_detail(detail_panel: Panel, brain_id: String, diff_id: String = "normal") -> void :
	BrainSelectStep1Helper.render_detail(detail_panel, brain_id, diff_id, _dr())


static func show_packet_popup(host: Control, pid: String, dr: Node) -> void :
	if host == null:
		return
	var old: = host.get_node_or_null("StarterPacketPopover")
	if old != null:
		var same: = str(old.get_meta("pid", "")) == pid
		old.queue_free()
		if same:
			return
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	if pd == null:
		return
	Sfx.play("ui_click", 0.04)
	var pop: = Panel.new()
	pop.name = "StarterPacketPopover";pop.set_meta("pid", pid)
	var px: = clampf(host.size.x - 436.0, 16.0, maxf(16.0, host.size.x - 436.0))
	pop.position = Vector2(px, 134.0);pop.size = Vector2(420, 206);pop.z_index = 50
	pop.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())

	var close_b: = Button.new()
	close_b.position = Vector2(376, 4);close_b.size = Vector2(38, 38);close_b.text = "×"
	close_b.add_theme_font_size_override("font_size", FontStyles.sz(18, 20))
	close_b.flat = true;close_b.focus_mode = Control.FOCUS_NONE
	close_b.add_theme_color_override("font_color", INK_DARK)
	close_b.pressed.connect( func() -> void : pop.queue_free())
	pop.add_child(close_b)

	var ico: = TextureRect.new()
	ico.position = Vector2(14, 28);ico.size = Vector2(78, 78)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE;ico.texture = VisualAssets.get_plant_portrait(pid)
	pop.add_child(ico)

	var r_meta: = StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
	var price: = StarterShopService.get_plant_starter_price(pd)
	var t_lbl: = PvzSeedPacketHelper.make_ink_lbl("%s  [%s]" % [pd.plant_name, str(r_meta["label"])], FontStyles.sz(17, 19), INK_DARK)
	t_lbl.position = Vector2(102, 10);t_lbl.size = Vector2(268, 30);t_lbl.clip_text = true; t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;pop.add_child(t_lbl)
	var s_lbl: = PvzSeedPacketHelper.make_ink_lbl("阳光 %d☀  ·  军费 %dG  ·  冷 %.1fs" % [pd.sun_cost, price, pd.cooldown_time], FontStyles.sz(13, 15), FontStyles.INK_PARCHMENT_MUTED)
	s_lbl.position = Vector2(102, 44);s_lbl.size = Vector2(304, 44);s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART;pop.add_child(s_lbl)
	var d_lbl: = PvzSeedPacketHelper.make_ink_lbl(pd.description, FontStyles.sz(14, 16), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	FontStyles.reading_scroll(pop, d_lbl, Vector2(16, 114), Vector2(388, 80))
	host.add_child(pop)


static func render_selected_slots(slots_panel: Panel, _brain_id: String, selected: Array[String], diff_id: String, on_remove: Callable, on_hover: Callable = Callable()) -> void :
	_clear_children(slots_panel)
	var bank_tex: = TextureRect.new()
	bank_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bank_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;bank_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bank_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank_tex.texture = VisualAssets.get_texture(PvzSeedPacketHelper.SEED_BANK_TEX_PATH)
	slots_panel.add_child(bank_tex)

	var diff_sun: = int(DifficultyConfig.get_tier(diff_id).get("sun_bonus", 0))
	var start_sun: = 150 + diff_sun
	var sun_lbl: = PvzSeedPacketHelper.make_ink_lbl("%d" % start_sun, FontStyles.sz(18, 20, 22), Color(0.2, 0.12, 0.04), HORIZONTAL_ALIGNMENT_CENTER)
	sun_lbl.position = Vector2(10, 82);sun_lbl.size = Vector2(72, 24);slots_panel.add_child(sun_lbl)

	for i in range(StarterShopService.MAX_STARTER_PICKS):
		var slot_btn: = Button.new()
		slot_btn.position = Vector2(93.0 + float(i) * 84.0, 9.0);slot_btn.size = Vector2(84.0, 96.0)
		if i < selected.size():
			var pid: = selected[i]
			var pd: = DataRegistry.get_plant(pid)
			var price: = StarterShopService.get_plant_starter_price(pd)
			PvzSeedPacketHelper.style_top_bank_slot(slot_btn, pd, pid, on_hover)
			slot_btn.tooltip_text = ""
			slot_btn.pressed.connect(on_remove.bind(i))
		else:
			slot_btn.disabled = true
			slot_btn.add_theme_stylebox_override("disabled", PvzSeedPacketHelper.make_frame_style(Color(0.32, 0.19, 0.08, 0.72), Color(0.72, 0.52, 0.28, 0.65), 2, 6))
			var el: = PvzSeedPacketHelper.make_ink_lbl("+\n选种", FontStyles.sz(16, 17), Color(0.98, 0.90, 0.68, 0.95), HORIZONTAL_ALIGNMENT_CENTER, false, true)
			el.set_anchors_preset(Control.PRESET_FULL_RECT);slot_btn.add_child(el)
		slots_panel.add_child(slot_btn)


static func render_rarity_filter(bar: HBoxContainer, current_filter: String, on_filter: Callable, draft_mode: bool = false, on_toggle_draft: Callable = Callable(), on_reroll_draft: Callable = Callable()) -> void :
	_clear_children(bar)
	if draft_mode:
		var lbl: = PvzSeedPacketHelper.make_ink_lbl("选种木盘", FontStyles.sz(14, 16), Color(1.0, 0.94, 0.76))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(lbl)
	else:
		var tabs: = [["all", "全部", Color(0.92, 0.86, 0.62)], ["common", "绿卡", Color(0.42, 0.92, 0.45)], ["rare", "蓝卡", Color(0.4, 0.82, 1.0)], ["epic", "紫卡", Color(0.8, 0.48, 1.0)], ["legend", "传奇", Color(1.0, 0.8, 0.24)]]
		for tb in tabs:
			var fid: = str(tb[0]); var col: Color = tb[2] as Color; var active: = (current_filter == fid)
			var btn: = Button.new();btn.custom_minimum_size = Vector2(78 if PlatformProfile.is_touch_ui() else 72, 38 if PlatformProfile.is_touch_ui() else 32);btn.text = str(tb[1])
			if PlatformProfile.is_touch_ui(): btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 15));btn.focus_mode = Control.FOCUS_NONE
			var sb: = PvzSeedPacketHelper.make_frame_style(col.darkened(0.62) if active else Color(0.22, 0.14, 0.08, 0.92), GOLD_SEL if active else SUBTLE_BORDER, 2 if active else 1, 6)
			for st in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st, sb)
			btn.add_theme_color_override("font_color", col)
			btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.92))
			btn.add_theme_constant_override("outline_size", 2)
			btn.pressed.connect(on_filter.bind(fid));bar.add_child(btn)
		if not PlatformProfile.is_touch_ui():
			var spacer: = Control.new();spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL;bar.add_child(spacer)

	if not PlatformProfile.is_touch_ui() and on_toggle_draft.is_valid():
		if draft_mode and on_reroll_draft.is_valid():
			var rr: = Button.new();rr.custom_minimum_size = Vector2(100 if PlatformProfile.is_mobile() else 96, 38 if PlatformProfile.is_mobile() else 32);rr.text = "🎲 重抽"
			rr.add_theme_font_size_override("font_size", FontStyles.sz(13, 15));rr.focus_mode = Control.FOCUS_NONE
			rr.add_theme_constant_override("outline_size", 2)
			VisualAssets.apply_small_button_style(rr)
			rr.add_theme_color_override("font_color", Color(0.24, 0.13, 0.04))
			rr.add_theme_constant_override("outline_size", 0)
			rr.pressed.connect(on_reroll_draft);bar.add_child(rr)
		var md: = Button.new();md.custom_minimum_size = Vector2(100 if PlatformProfile.is_mobile() else 92, 38 if PlatformProfile.is_mobile() else 32);md.text = "全池" if draft_mode else "草案15"
		md.tooltip_text = ""
		md.add_theme_font_size_override("font_size", FontStyles.sz(13, 15));md.focus_mode = Control.FOCUS_NONE
		md.add_theme_constant_override("outline_size", 2)
		VisualAssets.apply_stone_button_style(md)
		md.pressed.connect(on_toggle_draft);bar.add_child(md)


static func render_plant_pool(pool_grid: GridContainer, brain_id: String, diff_id: String, selected: Array[String], rarity_filter: String, on_add: Callable, allowed_pool_ids: Array[String] = [], on_hover: Callable = Callable()) -> void :
	var scroll := pool_grid.get_parent() as ScrollContainer
	var previous_scroll := scroll.scroll_vertical
	var existing := {}
	for child in pool_grid.get_children():
		existing[str(child.get_meta("starter_pid", ""))] = child
	var pos := 0
	var dr: = _dr()
	for pid in StarterShopService.get_sorted_pool_ids(rarity_filter, dr):
		if not allowed_pool_ids.is_empty() and not (pid in allowed_pool_ids):
			continue
		var pd: = DataRegistry.get_plant(pid)
		if pd == null:
			continue
		var price: = StarterShopService.get_plant_starter_price(pd)
		var r_meta: = StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
		var r_col: Color = r_meta["color"] as Color
		var check: = StarterShopService.can_buy_starter_plant(brain_id, diff_id, selected, pid, pd, dr)
		var banned: = not BrainTraitCatalog.is_plant_allowed(brain_id, pd)
		var picked_cnt: = selected.count(pid)
		var upg_tip: = ("\n↑ 需先购前置底卡：%s" % (DataRegistry.get_plant(pd.upgrade_from).plant_name if DataRegistry.get_plant(pd.upgrade_from) else pd.upgrade_from)) if pd.upgrade_from != "" else ""
		var tip: = "%s [%s · %dG · %d☀]%s\n%s%s" % [pd.plant_name, str(r_meta["label"]), price, pd.sun_cost, upg_tip, pd.description, ("\n" + str(check["reason"])) if not bool(check["ok"]) else ""]
		var signature := [price, r_col, bool(check["ok"]), banned, picked_cnt, PlatformProfile.is_touch_ui()]
		var card: Button = existing.get(pid) as Button
		existing.erase(pid)
		if card == null or card.get_meta("starter_signature", []) != signature:
			if card != null:
				pool_grid.remove_child(card); card.queue_free()
			card = PvzSeedPacketHelper.build_vertical_pool_packet(pd, price, r_col, bool(check["ok"]), banned, picked_cnt, tip, on_add.bind(pid), on_hover)
			card.set_meta("starter_signature", signature)
			pool_grid.add_child(card)
		pool_grid.move_child(card, pos)
		pos += 1
	for old in existing.values():
		pool_grid.remove_child(old); old.queue_free()
	if PlatformProfile.is_touch_ui():
		scroll.set_deferred("scroll_vertical", previous_scroll)
