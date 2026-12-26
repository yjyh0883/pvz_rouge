extends RefCounted
class_name ShopDetailAlmanacHelper

## 整备商店·植物/饰品图鉴详情弹窗（1280x720 基准，暖木框 + 羊皮纸双栏 + 中文标签 + 进阶经验槽）

const INK_DARK := FontStyles.INK_PARCHMENT_PRIMARY
const INK_MUTED := FontStyles.INK_PARCHMENT_MUTED


static func build_offer_detail_overlay(shop_ui: ShopUI, offer: Dictionary) -> Control:
	var root := Control.new()
	root.name = "ShopOfferDetailOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 90
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_ui.add_child(root)

	var dim := Button.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.flat = true
	dim.focus_mode = Control.FOCUS_NONE
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.0, 0.0, 0.0, 0.70)
	for st: String in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dsb)
	dim.pressed.connect(func() -> void: root.queue_free())
	root.add_child(dim)

	var vp := shop_ui.get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var cw := 700.0
	var ch := 396.0
	var card := Panel.new()
	card.size = Vector2(cw, ch)
	card.position = Vector2(roundf((vsz.x - cw) * 0.5), roundf((vsz.y - ch) * 0.5))
	var outer_sb := PvzSeedPacketHelper.make_parchment_style()
	outer_sb.border_color = Color(0.46, 0.27, 0.11, 1.0)
	outer_sb.set_border_width_all(5)
	outer_sb.border_width_bottom = 8
	outer_sb.set_corner_radius_all(14)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	outer_sb.shadow_size = 14
	outer_sb.shadow_offset = Vector2(0, 6)
	card.add_theme_stylebox_override("panel", outer_sb)
	root.add_child(card)

	var close_x := _make_close_x_button(Vector2(cw - 52.0, 8.0), root)
	card.add_child(close_x)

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

	# 上栏双栏：左浅天蓝草地大立绘框 + 右标题/标签徽章/可视化进阶经验槽
	var portrait_box := RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(22.0, 18.0), Vector2(168.0, 168.0))
	var ico := TextureRect.new()
	ico.position = Vector2(14.0, 12.0)
	ico.size = Vector2(140.0, 144.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = tex
	portrait_box.add_child(ico)
	card.add_child(portrait_box)

	var t_lbl := PvzSeedPacketHelper.make_ink_lbl(title_txt, FontStyles.sz(26, 28, 30), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	t_lbl.position = Vector2(208.0, 14.0)
	t_lbl.size = Vector2(432.0, 36.0)
	t_lbl.clip_text = true
	card.add_child(t_lbl)

	var chips := HFlowContainer.new()
	chips.position = Vector2(208.0, 52.0)
	chips.size = Vector2(468.0, 32.0)
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(_make_chip(str(rar_meta["label"]), rar_col.lightened(0.55), rar_col.darkened(0.45)))
	if pd != null:
		chips.add_child(_make_chip("☀ %d" % pd.sun_cost, Color(0.99, 0.90, 0.62), Color(0.32, 0.18, 0.02)))
	for t_v in raw_tags:
		var t_key := str(t_v)
		var t_cn := str(StatPipeline.TAG_NAMES.get(t_key, t_key))
		chips.add_child(_make_chip(t_cn, Color(0.84, 0.92, 0.78), Color(0.14, 0.34, 0.10)))
	card.add_child(chips)

	if is_plant and pd != null:
		var upg_box := _build_upgrade_box(pid, int(offer.get("exp_gain", 1)))
		upg_box.position = Vector2(208.0, 90.0)
		upg_box.size = Vector2(468.0, 96.0)
		card.add_child(upg_box)
		var p_prev := ShopOfferPreviewHelper.compute_offer_synergy_preview(offer, RunData)
		if str(p_prev["preview_text"]) != "":
			desc_txt += "\n" + str(p_prev["preview_text"])
	elif not is_plant and it != null:
		var it_box := ShopOfferPreviewHelper.build_item_preview_box(it, offer)
		it_box.position = Vector2(208.0, 90.0)
		it_box.size = Vector2(468.0, 96.0)
		card.add_child(it_box)
		desc_txt = str(ShopOfferPreviewHelper.format_layered_item_desc(it)["detail"])

	# 下栏整宽羊皮纸描述滚动框（宽 632px >= 600px，兼容移动阅读验收 AM-23B）
	var desc_panel := Panel.new()
	desc_panel.position = Vector2(22.0, 198.0)
	desc_panel.size = Vector2(656.0, 122.0)
	desc_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.89, 0.98), Color(0.70, 0.58, 0.40, 0.90), 2, 8))
	card.add_child(desc_panel)

	var d_lbl := PvzSeedPacketHelper.make_ink_lbl(desc_txt, FontStyles.sz(19, 19, 21), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true, false)
	FontStyles.reading_scroll(desc_panel, d_lbl, Vector2(12.0, 8.0), Vector2(632.0, 106.0))

	# 底部按钮栏：若能在商店商品列表中找到且未售出，提供「购买/进阶」直达按钮 + 「关闭」
	var offer_idx := shop_ui.current_offers.find(offer)
	var sold := bool(offer.get("sold", false))
	var price := int(offer.get("price", 0))
	var can_buy := offer_idx >= 0 and not sold and RunData.can_afford_gold(price)
	if offer_idx >= 0 and not sold:
		var buy_btn := Button.new()
		buy_btn.position = Vector2(228.0, 330.0)
		buy_btn.size = Vector2(252.0, 50.0)
		buy_btn.text = "购买 · %dG" % price if RunData.find_plant_slot(pid) < 0 else "进阶 · %dG" % price
		buy_btn.disabled = not can_buy
		buy_btn.focus_mode = Control.FOCUS_NONE
		VisualAssets.apply_cta_button_style(buy_btn)
		VisualAssets.apply_button_icon(buy_btn, "res://assets/ui/coin_gold.png", 20)
		buy_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
		buy_btn.pressed.connect(func() -> void:
			root.queue_free()
			shop_ui._on_pick_offer(offer_idx)
		)
		card.add_child(buy_btn)

		var ok_btn := Button.new()
		ok_btn.position = Vector2(496.0, 330.0)
		ok_btn.size = Vector2(180.0, 50.0)
		ok_btn.text = "关闭"
		ok_btn.focus_mode = Control.FOCUS_NONE
		ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
		VisualAssets.apply_stone_button_style(ok_btn)
		ok_btn.pressed.connect(func() -> void: root.queue_free())
		card.add_child(ok_btn)
	else:
		var ok_btn := Button.new()
		ok_btn.position = Vector2(240.0, 330.0)
		ok_btn.size = Vector2(220.0, 50.0)
		ok_btn.text = "知道了"
		ok_btn.focus_mode = Control.FOCUS_NONE
		ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
		VisualAssets.apply_stone_button_style(ok_btn)
		ok_btn.pressed.connect(func() -> void: root.queue_free())
		card.add_child(ok_btn)
	return root


static func _build_upgrade_box(pid: String, add_exp: int) -> Panel:
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.95, 0.92, 0.80, 0.98), Color(0.56, 0.68, 0.34, 0.92), 2, 8))
	var slot_idx := RunData.find_plant_slot(pid)
	if slot_idx < 0:
		var nl := PvzSeedPacketHelper.make_ink_lbl("未拥有：购买后加入植物库（1阶）", FontStyles.sz(15, 17), Color(0.28, 0.20, 0.10), HORIZONTAL_ALIGNMENT_LEFT, true, true)
		nl.position = Vector2(14.0, 10.0)
		nl.size = Vector2(440.0, 26.0)
		box.add_child(nl)
		var next_tr := PlantGrowthService.get_tier_trait(pid, 2)
		var hint := ("★ 2阶特性：【%s】%s" % [str(next_tr.get("title", "")), str(next_tr.get("desc", ""))]) if not next_tr.is_empty() else "收集同名卡可进阶至 4 阶并解锁强化特性"
		var hl := PvzSeedPacketHelper.make_ink_lbl(hint, FontStyles.sz(13, 15), Color(0.14, 0.42, 0.12), HORIZONTAL_ALIGNMENT_LEFT, true, false)
		hl.position = Vector2(14.0, 40.0)
		hl.size = Vector2(440.0, 50.0)
		box.add_child(hl)
		return box

	var sl := PlantGrowthService.normalize_slot(RunData.deck[slot_idx])
	var cur_t := int(sl["star"])
	var cur_e := int(sl["exp"])
	if cur_t >= PlantGrowthService.MAX_TIER:
		var ml := PvzSeedPacketHelper.make_ink_lbl("★ 已满阶（4阶）· 重复购买转为脑细胞", FontStyles.sz(16, 17), Color(0.56, 0.26, 0.04), HORIZONTAL_ALIGNMENT_LEFT, true, true)
		ml.position = Vector2(14.0, 28.0)
		ml.size = Vector2(440.0, 40.0)
		box.add_child(ml)
		return box

	var need := maxi(1, PlantGrowthService.get_exp_to_next(cur_t, pid))
	var sim := PlantGrowthService.simulate_exp_gain(cur_t, cur_e, add_exp, pid)
	var new_t := int(sim["tier"])
	var header_txt := ("当前 %d阶 (%d/%d)  →  买后升至 %d阶！" % [cur_t, cur_e, need, new_t]) if new_t > cur_t else ("当前 %d阶 (%d/%d)  →  买后 +%d EXP (%d/%d)" % [cur_t, cur_e, need, add_exp, int(sim["exp"]), need])
	var hdr := PvzSeedPacketHelper.make_ink_lbl(header_txt, FontStyles.sz(15, 16), Color(0.12, 0.42, 0.10) if new_t > cur_t else INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	hdr.position = Vector2(14.0, 10.0)
	hdr.size = Vector2(440.0, 24.0)
	box.add_child(hdr)

	# 可视化经验格（当前已有绿格，本次新增金格，空灰格）
	var cells := HBoxContainer.new()
	cells.position = Vector2(14.0, 38.0)
	cells.size = Vector2(440.0, 16.0)
	cells.add_theme_constant_override("separation", 6)
	var cell_count := mini(need, 6)
	for ci in range(cell_count):
		var c := Panel.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fill_col := Color(0.28, 0.68, 0.20) if ci < cur_e else (Color(0.96, 0.78, 0.20) if ci < cur_e + add_exp else Color(0.80, 0.74, 0.62))
		c.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(fill_col, Color(0.36, 0.24, 0.12, 0.85), 1, 4))
		cells.add_child(c)
	box.add_child(cells)

	var target_t := new_t if new_t > cur_t else (cur_t + 1)
	var tr := PlantGrowthService.get_tier_trait(pid, target_t)
	var tr_txt := ("★ %d阶解锁【%s】：%s" % [target_t, str(tr.get("title", "")), str(tr.get("desc", ""))]) if not tr.is_empty() else ("★ %d阶：基础属性提升" % target_t)
	var tr_lbl := PvzSeedPacketHelper.make_ink_lbl(tr_txt, FontStyles.sz(13, 15), Color(0.14, 0.36, 0.08), HORIZONTAL_ALIGNMENT_LEFT, true, false)
	tr_lbl.position = Vector2(14.0, 60.0)
	tr_lbl.size = Vector2(440.0, 34.0)
	box.add_child(tr_lbl)
	return box


static func _make_chip(txt: String, bg: Color, fg: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := PvzSeedPacketHelper.make_frame_style(bg, fg.lerp(Color.BLACK, 0.2), 1, 7)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.add_child(PvzSeedPacketHelper.make_ink_lbl(txt, FontStyles.sz(14, 16), fg, HORIZONTAL_ALIGNMENT_CENTER, false, true))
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
