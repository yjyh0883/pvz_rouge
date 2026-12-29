extends RefCounted
class_name SettlementLootCardHelper

## 战后结算两段式高可读战利品卡片（320x236 / 486x236）、刷新栏与已领取角标助手


static func clear_plant_reroll_button(row: HBoxContainer) -> void:
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	for n: String in ["PlantLootRerollBtn", "PlantLootGoldBadge", "LootSubHint"]:
		var old := box.get_node_or_null(n) as CanvasItem
		if old != null:
			old.visible = false


static func set_sub_hint(row: HBoxContainer, text: String) -> void:
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	var hint := box.get_node_or_null("LootSubHint") as Label
	if text == "":
		if hint != null:
			hint.visible = false
		return
	if hint == null:
		hint = Pvz1UiStyle.make_wood_label("", 14, 18, Color(0.94, 0.88, 0.74), false, false, HORIZONTAL_ALIGNMENT_RIGHT)
		hint.name = "LootSubHint"
		hint.position = Vector2(564, 9)
		hint.size = Vector2(452, 28)
		box.add_child(hint)
	hint.text = text
	hint.visible = true


static func sync_plant_reroll_button(owner_ov: Control, row: HBoxContainer, is_elite: bool) -> void:
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	set_sub_hint(row, "")
	var btn := box.get_node_or_null("PlantLootRerollBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "PlantLootRerollBtn"
		btn.position = Vector2(776, 6)
		btn.size = Vector2(240, 34)
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: SettlementLootHelper.try_reroll_plant_loot(owner_ov, row, is_elite))
		box.add_child(btn)
	btn.visible = true
	var badge := box.get_node_or_null("PlantLootGoldBadge") as Panel
	if badge == null:
		badge = Panel.new()
		badge.name = "PlantLootGoldBadge"
		badge.position = Vector2(616, 6)
		badge.size = Vector2(152, 34)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.16, 0.06, 0.96), Color(0.95, 0.76, 0.22, 0.95), 6, 0, 0))
		var coin := TextureRect.new()
		coin.position = Vector2(8, 6)
		coin.size = Vector2(22, 22)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
		badge.add_child(coin)
		var gl := Pvz1UiStyle.make_wood_label("", 14, 18, Color(1.0, 0.92, 0.30), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		gl.name = "Val"
		gl.position = Vector2(32, 0)
		gl.size = Vector2(114, 34)
		badge.add_child(gl)
		box.add_child(badge)
	badge.visible = true
	var val_lbl := badge.get_node_or_null("Val") as Label
	if val_lbl != null:
		val_lbl.text = "当前 %dG" % RunData.gold
	var used := int(owner_ov.get_meta("plant_loot_rerolls", 0))
	var rem := maxi(0, SettlementLootHelper.PLANT_REROLL_MAX - used)
	var picked := str(owner_ov.get("_picked_loot_pid")) != ""
	if rem <= 0:
		btn.text = "刷新已用尽 (0/%d)" % SettlementLootHelper.PLANT_REROLL_MAX
		btn.disabled = true
	else:
		var cost := SettlementLootHelper.get_plant_reroll_cost(used)
		btn.text = "刷新植物 (%dG) 剩%d次" % [cost, rem]
		btn.disabled = picked or not RunData.can_afford_gold(cost)


static func mark_card_picked(picked_btn: Button, all_btns: Array) -> void:
	for b_v in all_btns:
		var b := b_v as Button
		if b == null:
			continue
		b.disabled = true
		if b == picked_btn:
			b.modulate = Color.WHITE
			var cur_sb := b.get_theme_stylebox("normal")
			if cur_sb is StyleBoxFlat:
				var gold_sb := (cur_sb as StyleBoxFlat).duplicate() as StyleBoxFlat
				gold_sb.border_color = Color(1.0, 0.84, 0.22)
				gold_sb.set_border_width_all(4)
				b.add_theme_stylebox_override("disabled", gold_sb)
				b.add_theme_stylebox_override("normal", gold_sb)
			if b.get_node_or_null("PickedStampBadge") == null:
				var stamp := Panel.new()
				stamp.name = "PickedStampBadge"
				stamp.size = Vector2(92, 28)
				stamp.position = Vector2(maxf(8.0, b.custom_minimum_size.x - 102.0), 10)
				stamp.z_index = 4
				stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
				stamp.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.18, 0.56, 0.16, 0.98), Color(0.68, 0.98, 0.58, 1.0), 2, 7))
				var sl := Pvz1UiStyle.make_wood_label("✓ 已领取", 14, 18, Color(1.0, 0.99, 0.92), true, false, HORIZONTAL_ALIGNMENT_CENTER)
				sl.set_anchors_preset(Control.PRESET_FULL_RECT)
				stamp.add_child(sl)
				b.add_child(stamp)
		else:
			b.modulate = Color(0.62, 0.60, 0.58, 0.74)


static func _make_card_shell(card_w: float, card_h: float, border_col: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(card_w, card_h)
	btn.size = Vector2(card_w, card_h)
	btn.flat = false
	var card_sb := Pvz1UiStyle.make_paper_card(border_col.darkened(0.08), 0, 0, Color(0.98, 0.95, 0.86, 0.99))
	card_sb.set_border_width_all(3)
	card_sb.border_width_bottom = 5
	btn.add_theme_stylebox_override("normal", card_sb)
	var h_sb := card_sb.duplicate() as StyleBoxFlat
	h_sb.border_color = Color(1.0, 0.84, 0.22)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("disabled", card_sb)
	VisualAssets.add_hover_pop(btn, 1.02)
	return btn


static func _make_rarity_pill(txt: String, bg_col: Color, rim_col: Color, fg_col: Color, pos: Vector2, w: float) -> Panel:
	var pill := Panel.new()
	pill.position = pos
	pill.size = Vector2(w, 26)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(bg_col, rim_col, 1, 6))
	var lbl := Pvz1UiStyle.make_ink_label(txt, 14, 18, fg_col, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pill.add_child(lbl)
	return pill


static func _add_divider(btn: Button, y: float, card_w: float) -> void:
	var div := ColorRect.new()
	div.position = Vector2(14, y)
	div.size = Vector2(card_w - 28.0, 2.0)
	div.color = Color(0.62, 0.48, 0.28, 0.34)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(div)


static func build_plant_loot_card(owner_ov: Control, item: Dictionary) -> Button:
	var pid := str(item["plant_id"])
	var star := int(item.get("star", 1))
	var ac: Color = StarterShopService.get_rarity_meta(str(item.get("rarity", "common")))["color"] as Color
	var card_w := 320.0
	var btn := _make_card_shell(card_w, 236.0, ac)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(12, 10), Vector2(78, 86)))
	var ico := TextureRect.new()
	ico.position = Vector2(17, 12)
	ico.size = Vector2(68, 60)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	btn.add_child(ico)

	var sun_bar := Panel.new()
	sun_bar.position = Vector2(12, 74)
	sun_bar.size = Vector2(78, 22)
	sun_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun_bar.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.98, 0.95, 0.86, 0.98), Color(0.56, 0.45, 0.30, 0.88), 1, 4))
	var sun_l := Pvz1UiStyle.make_ink_label("%d☀" % int(item.get("sun_cost", 100)), 14, 18, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	sun_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	sun_bar.add_child(sun_l)
	btn.add_child(sun_bar)

	var is_owned := bool(item.get("is_owned", false))
	var p_bg := Color(0.96, 0.86, 0.56) if is_owned else Color(0.84, 0.94, 0.78)
	var p_rim := Color(0.76, 0.48, 0.08) if is_owned else Color(0.28, 0.58, 0.22)
	var p_fg := Color(0.38, 0.16, 0.02) if is_owned else Color(0.08, 0.34, 0.08)
	btn.add_child(_make_rarity_pill("★ 升阶预览" if is_owned else "免费领取", p_bg, p_rim, p_fg, Vector2(100, 12), 118.0))

	var name_l := Pvz1UiStyle.make_ink_label("%s (%s)" % [str(item["name"]), StatPipeline.get_star_text(star)], 19, 21, Pvz1UiStyle.INK_DARK, true, true, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(100, 44)
	name_l.size = Vector2(208, 48)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.add_child(name_l)

	_add_divider(btn, 102, card_w)
	var desc_l := Pvz1UiStyle.make_ink_label(str(item.get("desc", "")), 16, 18, Pvz1UiStyle.INK_DARK, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.reading_scroll(btn, desc_l, Vector2(14, 110), Vector2(292, 114))

	btn.pressed.connect(func() -> void: SettlementLootHelper.pick_plant_loot(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn


static func build_elite_item_card(owner_ov: Control, item: Dictionary) -> Button:
	var rar := str(item.get("rarity", "rare"))
	var ac := Color(0.84, 0.56, 0.10) if rar == "epic" else (Color(0.20, 0.52, 0.78) if rar == "rare" else Color(0.24, 0.58, 0.24))
	var p_bg := Color(0.97, 0.86, 0.62) if rar == "epic" else (Color(0.80, 0.90, 0.98) if rar == "rare" else Color(0.84, 0.94, 0.80))
	var water_bonus := str(RunData.last_wave_settlement.get("waterpark_reward_stage", "")) == "item"
	var card_w := 320.0 if water_bonus else 486.0
	var btn := _make_card_shell(card_w, 236.0, ac)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(14, 12), Vector2(76, 76)))
	var ico := TextureRect.new()
	ico.position = Vector2(21, 19)
	ico.size = Vector2(62, 62)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(item.get("icon_path", "")))
	btn.add_child(ico)

	var r_txt := "史诗饰品" if rar == "epic" else ("稀有饰品" if rar == "rare" else "精英饰品")
	btn.add_child(_make_rarity_pill(r_txt, p_bg, ac.darkened(0.08), ac.darkened(0.50), Vector2(102, 14), 106.0))

	var name_l := Pvz1UiStyle.make_ink_label(str(item.get("name", "")), 21, 23, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(102, 46)
	name_l.size = Vector2(card_w - 116.0, 34)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_child(name_l)

	_add_divider(btn, 96, card_w)
	var desc_l := Pvz1UiStyle.make_ink_label(str(item.get("desc", "")), 16, 18, Pvz1UiStyle.INK_DARK, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.reading_scroll(btn, desc_l, Vector2(16, 104), Vector2(card_w - 32.0, 120))

	btn.pressed.connect(func() -> void: SettlementLootHelper.pick_elite_item(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn


static func build_relic_choice_card(relic: Dictionary, on_pick: Callable) -> Button:
	var ac: Color = relic["accent"] as Color
	var card_w := 320.0
	var btn := _make_card_shell(card_w, 236.0, ac)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(12, 12), Vector2(74, 74)))
	var ico := TextureRect.new()
	ico.position = Vector2(19, 19)
	ico.size = Vector2(60, 60)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(relic["icon_path"]))
	btn.add_child(ico)

	btn.add_child(_make_rarity_pill("传奇圣物", ac.lightened(0.68), ac.darkened(0.12), ac.darkened(0.55), Vector2(96, 14), 106.0))
	var name_l := Pvz1UiStyle.make_ink_label(str(relic["name"]), 20, 22, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(96, 46)
	name_l.size = Vector2(card_w - 110.0, 32)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_child(name_l)

	_add_divider(btn, 94, card_w)
	var desc_l := Pvz1UiStyle.make_ink_label(str(relic["desc"]), 16, 18, Pvz1UiStyle.INK_DARK, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.reading_scroll(btn, desc_l, Vector2(14, 102), Vector2(292, 122))
	btn.pressed.connect(on_pick)
	return btn
