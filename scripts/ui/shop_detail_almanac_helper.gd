extends RefCounted
class_name ShopDetailAlmanacHelper

## 整备商店·植物/饰品图鉴详情弹窗（1280x720 基准，暖木框 + 羊皮纸双栏 + 中文标签 + 进阶经验槽）

const INK_DARK := FontStyles.INK_PARCHMENT_PRIMARY
const INK_MUTED := FontStyles.INK_PARCHMENT_MUTED


static func build_offer_detail_overlay(shop_ui: ShopUI, offer: Dictionary) -> Control:
	var root := Control.new()
	root.name = "ShopOfferDetailOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 90; root.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_ui.add_child(root)

	var dim := ColorRect.new()
	dim.name = "DimOverlay"; dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.04, 0.72); dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			root.queue_free()
	)
	root.add_child(dim)

	var cw := 760.0; var ch := 508.0
	var card := Panel.new(); card.name = "DetailCard"; card.size = Vector2(cw, ch)
	card.position = Vector2(roundf((1280.0 - cw) * 0.5), roundf((720.0 - ch) * 0.5))
	var outer_sb := PvzSeedPacketHelper.make_parchment_style()
	outer_sb.border_color = Color(0.46, 0.27, 0.11, 1.0)
	outer_sb.set_border_width_all(5); outer_sb.border_width_bottom = 8; outer_sb.set_corner_radius_all(14)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55); outer_sb.shadow_size = 14; outer_sb.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", outer_sb)
	root.add_child(card)
	card.add_child(_make_close_x_button(Vector2(cw - 56.0, 10.0), root))

	var is_plant := str(offer.get("kind", "")) == "plant"
	var rar_meta := StarterShopService.get_rarity_meta(str(offer.get("rarity", "common")))
	var rar_col: Color = rar_meta["color"] as Color
	var pid := str(offer.get("plant_id", ""))
	var pd: PlantData = DataRegistry.get_plant(pid) if is_plant else null
	var it: ItemData = DataRegistry.get_item(str(offer.get("item_id", ""))) if not is_plant else null
	var tex := VisualAssets.get_plant_portrait(pid) if is_plant else VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
	var title_txt := pd.plant_name if pd != null else (it.item_name if it != null else str(offer.get("name", "")))
	var desc_txt := pd.description if pd != null else (it.description if it != null else "")
	var raw_tags: Array = pd.tags if pd != null else (it.synergy_tags if it != null else [])

	var portrait_box: Control = RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(22.0, 18.0), Vector2(176.0, 176.0)) if is_plant else ShopCardStyleHelper.make_item_trunk_backdrop(Vector2(22.0, 18.0), Vector2(176.0, 176.0))
	var ico := TextureRect.new()
	ico.position = Vector2(14.0, 14.0); ico.size = Vector2(148.0, 148.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = tex
	portrait_box.add_child(ico); card.add_child(portrait_box)

	var t_lbl := PvzSeedPacketHelper.make_ink_lbl(title_txt, FontStyles.sz(26, 28, 30), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	t_lbl.position = Vector2(214.0, 14.0); t_lbl.size = Vector2(476.0, 38.0)
	t_lbl.clip_text = true; t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(t_lbl)

	var chips := HFlowContainer.new()
	chips.position = Vector2(214.0, 54.0); chips.size = Vector2(524.0, 38.0)
	chips.add_theme_constant_override("h_separation", 6); chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(_make_chip(str(rar_meta["label"]), rar_col.lightened(0.55), rar_col.darkened(0.45)))
	if pd != null:
		var spc := PanelContainer.new(); spc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ssb := PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.90, 0.62), Color(0.32, 0.18, 0.02).lerp(Color.BLACK, 0.2), 1, 7)
		ssb.content_margin_left = 8; ssb.content_margin_right = 8; ssb.content_margin_top = 2; ssb.content_margin_bottom = 2
		spc.add_theme_stylebox_override("panel", ssb)
		var shb := HBoxContainer.new(); shb.alignment = BoxContainer.ALIGNMENT_CENTER; shb.add_theme_constant_override("separation", 4); shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sico := TextureRect.new(); sico.custom_minimum_size = Vector2(18, 18); sico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sico.mouse_filter = Control.MOUSE_FILTER_IGNORE; sico.texture = VisualAssets.get_texture(PvzSeedPacketHelper.SUN_ICON_PATH)
		shb.add_child(sico); shb.add_child(PvzSeedPacketHelper.make_ink_lbl("%d" % pd.sun_cost, FontStyles.sz(13, 18, 18), Color(0.32, 0.18, 0.02), HORIZONTAL_ALIGNMENT_CENTER, false, true))
		spc.add_child(shb); chips.add_child(spc)
	elif it != null:
		var u_tag: String = str(ShopOfferPreviewHelper.format_layered_item_desc(it)["unique_tag"])
		if u_tag != "": chips.add_child(_make_chip(u_tag, Color(0.98, 0.89, 0.64), Color(0.36, 0.18, 0.02)))
	for t_v in raw_tags:
		var t_key := str(t_v)
		chips.add_child(_make_chip(str(StatPipeline.TAG_NAMES.get(t_key, t_key)), Color(0.84, 0.92, 0.78), Color(0.14, 0.34, 0.10)))
	card.add_child(chips)

	if is_plant and pd != null:
		var upg_box := _build_upgrade_box(pid, int(offer.get("exp_gain", 1)))
		upg_box.position = Vector2(214.0, 92.0); upg_box.size = Vector2(524.0, 122.0)
		card.add_child(upg_box)
		var p_prev := ShopOfferPreviewHelper.compute_offer_synergy_preview(offer, RunData)
		if str(p_prev["preview_text"]) != "": desc_txt += "\n" + str(p_prev["preview_text"])
	elif not is_plant and it != null:
		var it_box := ShopOfferPreviewHelper.build_item_preview_box(it, offer)
		it_box.position = Vector2(214.0, 92.0); it_box.size = Vector2(524.0, 122.0)
		card.add_child(it_box)
		desc_txt = _clean_item_mechanic_text(it)

	var desc_panel := Panel.new()
	desc_panel.position = Vector2(22.0, 222.0); desc_panel.size = Vector2(716.0, 212.0)
	desc_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.89, 0.98), Color(0.70, 0.58, 0.40, 0.90), 2, 8))
	card.add_child(desc_panel)
	var has_stat_row := (not is_plant and it != null and not it.stat_mods.is_empty())
	if has_stat_row:
		var srow := HFlowContainer.new(); srow.name = "ItemBaseStatsRow"
		srow.position = Vector2(12.0, 8.0); srow.size = Vector2(692.0, 28.0)
		srow.add_theme_constant_override("h_separation", 8); srow.add_theme_constant_override("v_separation", 4)
		for k_v in it.stat_mods:
			var k := str(k_v); var v := float(it.stat_mods[k])
			if absf(v) <= 0.0001: continue
			var nm := str(StatPipeline.STAT_NAMES.get(k, k))
			var fmt := StatPipeline.format_stat_value(k, v)
			srow.add_child(_make_chip(("▲ %s %s" if v > 0.0 else "▼ %s %s") % [nm, fmt], Color(0.84, 0.94, 0.80) if v > 0.0 else Color(0.98, 0.84, 0.82), Pvz1UiStyle.INK_GREEN if v > 0.0 else Pvz1UiStyle.INK_RED))
		desc_panel.add_child(srow)
	var d_lbl := PvzSeedPacketHelper.make_ink_lbl(desc_txt, FontStyles.sz(19, 20, 22), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true, false)
	FontStyles.reading_scroll(desc_panel, d_lbl, Vector2(12.0, 42.0 if has_stat_row else 10.0), Vector2(692.0, 170.0 if has_stat_row else 192.0))

	var offer_idx := shop_ui.current_offers.find(offer)
	var sold := bool(offer.get("sold", false))
	var price := int(offer.get("price", 0))
	var can_buy := offer_idx >= 0 and not sold and RunData.can_afford_gold(price)
	if offer_idx >= 0 and not sold:
		var show_lock: bool = not BrainTraitService.is_shop_lock_disabled(RunData)
		if show_lock:
			var lock_btn := _make_footer_btn("DetailLockButton", "已锁定" if bool(offer.get("locked", false)) else "锁定", Vector2(22.0, 444.0), Vector2(220.0, 52.0), false)
			lock_btn.pressed.connect(func() -> void:
				Sfx.play("ui_click", 0.04); shop_ui._on_toggle_lock_offer(offer_idx)
				lock_btn.text = "已锁定" if bool(offer.get("locked", false)) else "锁定"
			)
			card.add_child(lock_btn)

		var owned_slot: int = RunData.find_plant_slot(pid) if is_plant else -1
		var is_max_owned: bool = owned_slot >= 0 and int(RunData.deck[owned_slot].get("star", 1)) >= PlantGrowthService.MAX_TIER
		var buy_txt: String = ("购买 · %dG" % price) if (not is_plant or owned_slot < 0) else (("萃取 · %dG" % price) if is_max_owned else ("进阶 · %dG" % price))
		if not can_buy: buy_txt = "金币不足 · %dG" % price
		var buy_btn := _make_footer_btn("DetailBuyButton", buy_txt, Vector2(256.0 if show_lock else 110.0, 444.0), Vector2(482.0 if show_lock else 540.0, 52.0), true)
		buy_btn.disabled = not can_buy
		VisualAssets.apply_button_icon(buy_btn, "res://assets/ui/coin_gold.png", 20)
		buy_btn.pressed.connect(func() -> void: root.queue_free(); shop_ui._on_pick_offer(offer_idx))
		card.add_child(buy_btn)
	else:
		var ok_btn := _make_footer_btn("DetailDismissButton", "知道了", Vector2(270.0, 444.0), Vector2(220.0, 52.0), false)
		ok_btn.pressed.connect(func() -> void: root.queue_free())
		card.add_child(ok_btn)

	Pvz1UiStyle.mark_dismissible_modal(root)
	MobileViewportHelper.attach_centered_layout(root)
	return root


static func _clean_item_mechanic_text(it: ItemData) -> String:
	var txt: String = it.description.strip_edges()
	if not it.stat_mods.is_empty():
		var idx: int = txt.find(" · ")
		if idx >= 0: txt = txt.substr(idx + 3).strip_edges()
	while "  " in txt: txt = txt.replace("  ", " ")
	return txt


static func _make_footer_btn(b_name: String, txt: String, pos: Vector2, sz: Vector2, is_cta: bool) -> Button:
	var btn := Button.new()
	btn.name = b_name; btn.position = pos; btn.size = sz
	btn.text = txt; btn.focus_mode = Control.FOCUS_NONE
	if is_cta: VisualAssets.apply_cta_button_style(btn)
	else: VisualAssets.apply_stone_button_style(btn)
	UiLockIconHelper.tighten_button_margins(btn, 12 if is_cta else 10, 4)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 20))
	return btn


static func _make_flow_lbl(txt: String, fsz: int, col: Color, wrap: bool, bold: bool, max_lines: int = 1) -> Label:
	var lbl := PvzSeedPacketHelper.make_ink_lbl(txt, fsz, col, HORIZONTAL_ALIGNMENT_LEFT, wrap, bold)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP if wrap else VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = not wrap
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if wrap:
		lbl.max_lines_visible = max_lines
	return lbl


static func _build_upgrade_box(pid: String, add_exp: int) -> Panel:
	var box := Panel.new()
	box.name = "PlantUpgradeBox"; box.clip_contents = true
	box.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.95, 0.92, 0.80, 0.98), Color(0.56, 0.68, 0.34, 0.92), 2, 8))

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT); margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12); margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8); margin.add_theme_constant_override("margin_bottom", 8)
	box.add_child(margin)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE; vb.add_theme_constant_override("separation", 4)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER; margin.add_child(vb)

	var slot_idx := RunData.find_plant_slot(pid)
	if slot_idx < 0:
		vb.add_child(_make_flow_lbl("未拥有：购买后加入植物库（1阶）", FontStyles.sz(14, 18, 18), Color(0.28, 0.20, 0.10), false, true))
		var next_tr := PlantGrowthService.get_tier_trait(pid, 2)
		var hint := ("★ 2阶特性：【%s】%s" % [str(next_tr.get("title", "")), str(next_tr.get("desc", ""))]) if not next_tr.is_empty() else "收集同名卡可进阶至 4 阶并解锁强化特性"
		vb.add_child(_make_flow_lbl(hint, FontStyles.sz(14, 18, 18), Color(0.14, 0.42, 0.12), true, false, 2))
		return box

	var sl := PlantGrowthService.normalize_slot(RunData.deck[slot_idx])
	var cur_t := int(sl["star"]); var cur_e := int(sl["exp"])
	if cur_t >= PlantGrowthService.MAX_TIER:
		vb.add_child(_make_flow_lbl("★ 已满阶（4阶）· 重复购买转为脑细胞", FontStyles.sz(14, 18, 18), Color(0.56, 0.26, 0.04), true, true, 2))
		return box

	var need := maxi(1, PlantGrowthService.get_exp_to_next(cur_t, pid))
	var sim := PlantGrowthService.simulate_exp_gain(cur_t, cur_e, add_exp, pid)
	var new_t := int(sim["tier"])
	var header_txt := ("当前 %d阶 (%d/%d)  →  买后升至 %d阶！" % [cur_t, cur_e, need, new_t]) if new_t > cur_t else ("当前 %d阶 (%d/%d)  →  买后 +%d EXP (%d/%d)" % [cur_t, cur_e, need, add_exp, int(sim["exp"]), need])
	vb.add_child(_make_flow_lbl(header_txt, FontStyles.sz(14, 18, 18), Color(0.12, 0.42, 0.10) if new_t > cur_t else INK_DARK, false, true))

	var cells := HBoxContainer.new()
	cells.custom_minimum_size = Vector2(0.0, 14.0); cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cells.add_theme_constant_override("separation", 6)
	for ci in range(mini(need, 6)):
		var c := Panel.new(); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill_col := Color(0.28, 0.68, 0.20) if ci < cur_e else (Color(0.96, 0.78, 0.20) if ci < cur_e + add_exp else Color(0.80, 0.74, 0.62))
		c.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(fill_col, Color(0.36, 0.24, 0.12, 0.85), 1, 4))
		cells.add_child(c)
	vb.add_child(cells)

	var target_t := new_t if new_t > cur_t else (cur_t + 1)
	var tr := PlantGrowthService.get_tier_trait(pid, target_t)
	var tr_txt := ("★ %d阶解锁【%s】：%s" % [target_t, str(tr.get("title", "")), str(tr.get("desc", ""))]) if not tr.is_empty() else ("★ %d阶：基础属性提升" % target_t)
	vb.add_child(_make_flow_lbl(tr_txt, FontStyles.sz(14, 18, 18), Color(0.14, 0.36, 0.08), true, false, 2))
	return box


static func _make_chip(txt: String, bg: Color, fg: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := PvzSeedPacketHelper.make_frame_style(bg, fg.lerp(Color.BLACK, 0.2), 1, 7)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(PvzSeedPacketHelper.make_ink_lbl(txt, FontStyles.sz(13, 18, 18), fg, HORIZONTAL_ALIGNMENT_CENTER, false, true))
	return pc


static func _make_close_x_button(pos: Vector2, root: Control) -> Button:
	var btn := Button.new()
	btn.name = "DetailCloseButton"
	btn.position = pos
	btn.size = Vector2(44.0, 44.0)
	btn.text = "×"
	btn.focus_mode = Control.FOCUS_NONE
	var nsb := PvzSeedPacketHelper.make_frame_style(Color(0.76, 0.20, 0.16), Color(0.38, 0.08, 0.06), 2, 10)
	nsb.border_width_bottom = 4
	var hsb := nsb.duplicate() as StyleBoxFlat
	hsb.bg_color = Color(0.88, 0.26, 0.20)
	btn.add_theme_stylebox_override("normal", nsb)
	btn.add_theme_stylebox_override("hover", hsb)
	btn.add_theme_stylebox_override("pressed", nsb)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(24, 26))
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	btn.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.02))
	btn.add_theme_constant_override("outline_size", 3)
	btn.pressed.connect(func() -> void: root.queue_free())
	return btn
