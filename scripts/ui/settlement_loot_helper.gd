extends RefCounted
class_name SettlementLootHelper

## 精英战饰品 2 选 1 渲染与跳过折现辅助


static func populate_plant_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button, is_elite: bool = false) -> void:
	title_lbl.text = "🎁 战利品植物卡：免费任选 1 张加入卡组 / 同名升阶（也可跳过）"
	cont_btn.disabled = false; cont_btn.text = owner_ov.call("_get_map_continue_text", false)
	var picks: Array[Dictionary] = PostBattleLootHelper.roll_battle_plant_rewards(RunData, is_elite, 3)
	RunTelemetryService.present(RunData, "plant_loot", picks)
	for item in picks:
		row.add_child(build_plant_loot_card(owner_ov, item))


static func build_plant_loot_card(owner_ov: Control, item: Dictionary) -> Button:
	var pid := str(item["plant_id"]); var star := int(item.get("star", 1))
	var ac: Color = StarterShopService.get_rarity_meta(str(item.get("rarity", "common")))["color"] as Color
	var btn := Button.new(); btn.custom_minimum_size = Vector2(304, 148); btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.20, 0.10, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.28, 0.14, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)
	var ico := TextureRect.new(); ico.position = Vector2(14, 40); ico.size = Vector2(58, 58)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid); btn.add_child(ico)
	var is_owned := bool(item.get("is_owned", false))
	var top_txt := ("★ %s" % PlantGrowthService.format_upgrade_preview(pid, int(item.get("owned_tier", 1)), int(item.get("owned_exp", 0)), int(item.get("exp_gain", 1)))) if is_owned else ("【免费植物 · ☀%d】" % int(item.get("sun_cost", 100)))
	var tag := _lbl(top_txt, 12, Color(1.0, 0.90, 0.28) if is_owned else ac); tag.position = Vector2(82, 12); tag.size = Vector2(210, 20); btn.add_child(tag)
	var name_l := _lbl("%s (%s)" % [str(item["name"]), StatPipeline.get_star_text(star)], 19, StatPipeline.get_star_color(star) if star >= 2 else Color(0.98, 0.96, 0.86))
	name_l.position = Vector2(82, 34); name_l.size = Vector2(210, 26); btn.add_child(name_l)
	var desc_l := _lbl(str(item.get("desc", "")), 12, Color(0.92, 0.94, 0.86), true); desc_l.position = Vector2(82, 64); desc_l.size = Vector2(210, 74); btn.add_child(desc_l)
	btn.pressed.connect(func() -> void: pick_plant_loot(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null: loot_btns.append(btn)
	return btn


static func pick_plant_loot(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void:
	if str(owner_ov.get("_picked_loot_pid")) != "": return
	var pid := str(item["plant_id"])
	owner_ov.set("_picked_loot_pid", pid)
	RunData.add_plant_card(pid, int(item.get("star", 1)), true)
	RunTelemetryService.choose(RunData, "plant_loot", "pick", item)
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		for b_v in loot_btns:
			var b := b_v as Button
			if b != null:
				b.disabled = true
				b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(owner_ov, "收获战利品：%s" % str(item["name"]), "已加入植物库 / 同名升阶", Color(0.55, 1.0, 0.45), VisualAssets.get_plant_card_texture(pid))
	Sfx.play("shop_buy", 0.04)
	var cont_btn := owner_ov.get("_continue_btn") as Button
	if cont_btn != null: cont_btn.text = owner_ov.call("_get_map_continue_text", true)


static func populate_elite_loot(owner_ov: Control, row: HBoxContainer, title_lbl: Label, cont_btn: Button) -> void:
	title_lbl.text = "💎 精英战利品：任选 1 件饰品（可跳过折现 +%dG）" % PostBattleLootHelper.ELITE_SKIP_GOLD
	cont_btn.disabled = false
	cont_btn.text = owner_ov.call("_get_map_continue_text", false)
	var picks: Array[Dictionary] = PostBattleLootHelper.roll_elite_item_rewards(RunData, 2)
	RunTelemetryService.present(RunData, "elite_loot", picks)
	if picks.is_empty():
		var empty_l := Label.new()
		empty_l.text = "暂无可选饰品，继续前进将折现 +%dG" % PostBattleLootHelper.ELITE_SKIP_GOLD
		row.add_child(empty_l)
		return
	for item in picks:
		row.add_child(build_elite_item_card(owner_ov, item))


static func build_elite_item_card(owner_ov: Control, item: Dictionary) -> Button:
	var rar := str(item.get("rarity", "rare"))
	var ac := Color(1.0, 0.78, 0.20) if rar == "epic" else (Color(0.38, 0.80, 1.0) if rar == "rare" else Color(0.55, 0.92, 0.50))
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(440, 148)
	btn.flat = false
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.14, 0.17, 0.24, 0.98), ac))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.22, 0.25, 0.34, 0.99), Color(1.0, 0.92, 0.34, 1.0)))
	VisualAssets.add_hover_pop(btn, 1.03)

	var ico := TextureRect.new()
	ico.position = Vector2(18, 42); ico.size = Vector2(60, 60)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(str(item.get("icon_path", "")))
	btn.add_child(ico)

	var r_txt := "史诗饰品" if rar == "epic" else ("稀有饰品" if rar == "rare" else "精英饰品")
	var tag := _lbl("【%s】" % r_txt, 12, ac)
	tag.position = Vector2(92, 12); tag.size = Vector2(334, 20); btn.add_child(tag)

	var name_l := _lbl(str(item.get("name", "")), 20, Color(1.0, 0.95, 0.52))
	name_l.position = Vector2(92, 34); name_l.size = Vector2(334, 28); btn.add_child(name_l)

	var desc_l := _lbl(str(item.get("desc", "")), 13, Color(0.92, 0.94, 0.88), true)
	desc_l.position = Vector2(92, 66); desc_l.size = Vector2(334, 72); btn.add_child(desc_l)

	btn.pressed.connect(func() -> void: pick_elite_item(owner_ov, item, btn))
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		loot_btns.append(btn)
	return btn


static func pick_elite_item(owner_ov: Control, item: Dictionary, picked_btn: Button) -> void:
	if str(owner_ov.get("_picked_loot_pid")) != "":
		return
	var iid := str(item.get("item_id", ""))
	owner_ov.set("_picked_loot_pid", iid)
	var it := DataRegistry.get_item(iid)
	if it != null:
		RunData.acquire_item(it)
	RunTelemetryService.choose(RunData, "elite_loot", "pick", item)
	var loot_btns := owner_ov.get("_loot_buttons") as Array
	if loot_btns != null:
		for b_v in loot_btns:
			var b := b_v as Button
			if b != null:
				b.disabled = true
				b.modulate = Color.WHITE if b == picked_btn else Color(0.55, 0.55, 0.58, 0.72)
	FeedbackFX.spawn_buff_banner(owner_ov, "精英饰品：%s" % str(item.get("name", iid)), str(item.get("desc", "")), Color(0.42, 0.88, 1.0), VisualAssets.get_texture(str(item.get("icon_path", ""))))
	Sfx.play("relic_gain", 0.04)
	var cont_btn := owner_ov.get("_continue_btn") as Button
	if cont_btn != null:
		cont_btn.text = owner_ov.call("_get_map_continue_text", true)


static func _lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = txt; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
