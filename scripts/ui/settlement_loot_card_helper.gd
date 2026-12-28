extends RefCounted
class_name SettlementLootCardHelper

## 战后结算战利品卡片与刷新控件样式助手（暖羊皮纸 / 蓝天草坪 / 高对比深墨字）


static func clear_plant_reroll_button(row: HBoxContainer) -> void:
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	for n: String in ["PlantLootRerollBtn", "PlantLootGoldBadge"]:
		var old := box.get_node_or_null(n) as CanvasItem
		if old != null:
			old.visible = false


static func sync_plant_reroll_button(owner_ov: Control, row: HBoxContainer, is_elite: bool) -> void:
	var box := row.get_parent() as Control if row != null else null
	if box == null:
		return
	var btn := box.get_node_or_null("PlantLootRerollBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "PlantLootRerollBtn"
		btn.position = Vector2(736, 0)
		btn.size = Vector2(236, 36 if PlatformProfile.is_mobile() else 32)
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: SettlementLootHelper.try_reroll_plant_loot(owner_ov, row, is_elite))
		box.add_child(btn)
	btn.visible = true
	var badge := box.get_node_or_null("PlantLootGoldBadge") as Panel
	if badge == null:
		badge = Panel.new()
		badge.name = "PlantLootGoldBadge"
		badge.position = Vector2(578, 0)
		badge.size = Vector2(148, 36 if PlatformProfile.is_mobile() else 32)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.16, 0.06, 0.96), Color(0.95, 0.76, 0.22, 0.95), 6, 0, 0))
		var coin := TextureRect.new()
		coin.position = Vector2(8, 5 if PlatformProfile.is_mobile() else 6)
		coin.size = Vector2(26, 26) if PlatformProfile.is_mobile() else Vector2(20, 20)
		coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.texture = VisualAssets.get_texture("res://assets/ui/coin_gold.png")
		badge.add_child(coin)
		var gl := Pvz1UiStyle.make_wood_label("", 14, 18, Color(1.0, 0.92, 0.30), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		gl.name = "Val"
		gl.position = Vector2(36 if PlatformProfile.is_mobile() else 30, 0)
		gl.size = Vector2(106, 36) if PlatformProfile.is_mobile() else Vector2(112, 32)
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


static func build_plant_loot_card(owner_ov: Control, item: Dictionary) -> Button:
	var pid := str(item["plant_id"])
	var star := int(item.get("star", 1))
	var ac: Color = StarterShopService.get_rarity_meta(str(item.get("rarity", "common")))["color"] as Color
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(304, 148)
	btn.flat = false
	var card_sb := Pvz1UiStyle.make_paper_card(ac.darkened(0.08), 0, 0, Color(0.96, 0.91, 0.79, 0.99))
	card_sb.set_border_width_all(3); card_sb.border_width_bottom = 5
	btn.add_theme_stylebox_override("normal", card_sb)
	var h_sb := card_sb.duplicate() as StyleBoxFlat
	h_sb.border_color = Color(1.0, 0.84, 0.22)
	btn.add_theme_stylebox_override("hover", h_sb)
	VisualAssets.add_hover_pop(btn, 1.03)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(10, 12), Vector2(82, 102)))
	var ico := TextureRect.new()
	ico.position = Vector2(14, 16); ico.size = Vector2(74, 94)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	btn.add_child(ico)

	var sun_bar := Panel.new()
	sun_bar.position = Vector2(10, 114); sun_bar.size = Vector2(82, 22)
	sun_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun_bar.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Color(0.56, 0.45, 0.30, 0.90), 0, 0, Color(0.98, 0.95, 0.86, 0.99)))
	var sun_l := Pvz1UiStyle.make_ink_label("%d☀" % int(item.get("sun_cost", 100)), 13, 14, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	sun_l.set_anchors_preset(Control.PRESET_FULL_RECT)
	sun_bar.add_child(sun_l); btn.add_child(sun_bar)

	var is_owned := bool(item.get("is_owned", false))
	var tag := Pvz1UiStyle.make_ink_label("★ 升阶预览" if is_owned else "免费领取", 13, 18, Color(0.52, 0.26, 0.02) if is_owned else Pvz1UiStyle.INK_GREEN, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	tag.position = Vector2(98, 8); tag.size = Vector2(196, 22); tag.clip_text = true
	btn.add_child(tag)

	var name_l := Pvz1UiStyle.make_ink_label("%s (%s)" % [str(item["name"]), StatPipeline.get_star_text(star)], 18, 20, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(98, 29); name_l.size = Vector2(196, 26)
	name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_child(name_l)

	var desc_l := Pvz1UiStyle.make_ink_label(str(item.get("desc", "")), 14, 18, Pvz1UiStyle.INK_MUTED, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.reading_scroll(btn, desc_l, Vector2(98, 57), Vector2(196, 81))
	btn.pressed.connect(func() -> void: SettlementLootHelper.pick_plant_loot(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn


static func build_elite_item_card(owner_ov: Control, item: Dictionary) -> Button:
	var rar := str(item.get("rarity", "rare"))
	var ac := Color(0.84, 0.56, 0.10) if rar == "epic" else (Color(0.20, 0.52, 0.78) if rar == "rare" else Color(0.24, 0.58, 0.24))
	var btn := Button.new()
	var water_bonus := str(RunData.last_wave_settlement.get("waterpark_reward_stage", "")) == "item"
	var card_w := 304.0 if water_bonus else 440.0
	btn.custom_minimum_size = Vector2(card_w, 148)
	btn.flat = false
	var card_sb := Pvz1UiStyle.make_paper_card(ac.darkened(0.08), 0, 0, Color(0.96, 0.91, 0.79, 0.99))
	card_sb.set_border_width_all(3); card_sb.border_width_bottom = 5
	btn.add_theme_stylebox_override("normal", card_sb)
	var h_sb := card_sb.duplicate() as StyleBoxFlat
	h_sb.border_color = Color(1.0, 0.84, 0.22)
	btn.add_theme_stylebox_override("hover", h_sb)
	VisualAssets.add_hover_pop(btn, 1.03)

	btn.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(14, 34), Vector2(68, 72)))
	var ico := TextureRect.new()
	ico.position = Vector2(18, 40); ico.size = Vector2(60, 60)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(item.get("icon_path", "")))
	btn.add_child(ico)

	var r_txt := "史诗饰品" if rar == "epic" else ("稀有饰品" if rar == "rare" else "精英饰品")
	var tag := Pvz1UiStyle.make_ink_label("【%s】" % r_txt, 13, 18, ac.darkened(0.24), true, false, HORIZONTAL_ALIGNMENT_LEFT)
	tag.position = Vector2(92, 10); tag.size = Vector2(card_w - 106.0, 22)
	btn.add_child(tag)

	var name_l := Pvz1UiStyle.make_ink_label(str(item.get("name", "")), 19, 20, Pvz1UiStyle.INK_DARK, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.position = Vector2(92, 33); name_l.size = Vector2(card_w - 106.0, 28)
	name_l.clip_text = true; name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_child(name_l)

	var desc_l := Pvz1UiStyle.make_ink_label(str(item.get("desc", "")), 14, 18, Pvz1UiStyle.INK_MUTED, false, true, HORIZONTAL_ALIGNMENT_LEFT)
	FontStyles.reading_scroll(btn, desc_l, Vector2(92, 65), Vector2(card_w - 106.0, 73))

	btn.pressed.connect(func() -> void: SettlementLootHelper.pick_elite_item(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn
