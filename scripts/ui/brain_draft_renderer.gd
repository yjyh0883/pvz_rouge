extends RefCounted
class_name BrainDraftRenderer

## 大脑倾向（紫色脑花徽章+羊皮纸双栏）与 PvZ1 顶槽/木盘竖卡渲染器（严守 <=300 行）

const GOLD_SEL := Color(1.0, 0.86, 0.28, 1.0)
const SUBTLE_BORDER := Color(0.48, 0.34, 0.18, 0.78)
const INK_DARK := Color(0.23, 0.14, 0.07, 1.0)


static func _dr() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func _short_brain_name(raw_name: String) -> String:
	return raw_name.replace("大脑", "").strip_edges()


static func build_brain_card(trait_d: Dictionary, on_pick: Callable) -> Dictionary:
	var bid := str(trait_d["id"])
	var accent: Color = trait_d["accent"] as Color
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(236, 72); btn.size = Vector2(236, 72); btn.flat = false
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = "%s\n+ %s\n- %s" % [str(trait_d["name"]), str(trait_d["pros"]), str(trait_d["cons"])]
	VisualAssets.add_hover_pop(btn, 1.02)

	# Purple brain petri-dish badge (clearly distinct from green plant cards!)
	var dish := Panel.new()
	dish.position = Vector2(10, 12); dish.size = Vector2(48, 48); dish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dish.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.30, 0.18, 0.40, 0.96), accent.lightened(0.18), 2, 24))
	btn.add_child(dish)

	var brain_ico := TextureRect.new()
	brain_ico.position = Vector2(17, 19); brain_ico.size = Vector2(34, 34)
	brain_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; brain_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brain_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain_ico.texture = VisualAssets.get_texture("res://assets/ui/icon_brain.png")
	btn.add_child(brain_ico)

	# Tiny plant emblem at bottom-right corner of brain dish
	var badge := Panel.new()
	badge.position = Vector2(40, 40); badge.size = Vector2(24, 24); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.18, 0.14, 0.10, 0.96), accent, 1, 12))
	var p_ico := TextureRect.new()
	p_ico.position = Vector2(2, 2); p_ico.size = Vector2(20, 20)
	p_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; p_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_ico.texture = VisualAssets.get_plant_portrait(str(trait_d["icon_plant_id"]))
	badge.add_child(p_ico); btn.add_child(badge)

	var cleared := SaveService.is_hero_cleared(bid)
	var title := Label.new()
	title.text = _short_brain_name(str(trait_d["name"])) + (" ★" if cleared else "")
	title.position = Vector2(70, 12); title.size = Vector2(158, 24)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.44))
	btn.add_child(title)

	var tag_l := PvzSeedPacketHelper.make_ink_lbl(str(trait_d["tag"]), 13, accent.lightened(0.28))
	tag_l.position = Vector2(70, 38); tag_l.size = Vector2(158, 20); btn.add_child(tag_l)

	btn.pressed.connect(on_pick.bind(bid))
	return {"btn": btn, "accent": accent}


static func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c); c.queue_free()


static func render_step1_detail(detail_panel: Panel, brain_id: String, on_rand_brain: Callable) -> void:
	_clear_children(detail_panel)
	detail_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	var t := BrainTraitCatalog.get_trait(brain_id)
	if t.is_empty():
		return
	var accent: Color = t["accent"] as Color

	# Left column: Brain petri dish + clean ink title + structured gain/limit chips
	var dish := Panel.new()
	dish.position = Vector2(24, 18); dish.size = Vector2(58, 58); dish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dish.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.32, 0.18, 0.42, 0.96), accent, 2, 29))
	detail_panel.add_child(dish)

	var ico := TextureRect.new(); ico.position = Vector2(33, 27); ico.size = Vector2(40, 40)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture("res://assets/ui/icon_brain.png"); detail_panel.add_child(ico)

	var title := PvzSeedPacketHelper.make_ink_lbl(_short_brain_name(str(t["name"])), 22, INK_DARK)
	title.position = Vector2(96, 30); title.size = Vector2(670, 34); detail_panel.add_child(title)

	var chips := StarterAlmanacPanel.build_structured_brain_chips(str(t["pros"]), str(t["cons"]))
	chips.position = Vector2(24, 88); chips.size = Vector2(746, 180)
	detail_panel.add_child(chips)

	# Parchment vertical crease divider
	var div := ColorRect.new(); div.position = Vector2(786, 20); div.size = Vector2(2, 246)
	div.color = Color(0.72, 0.62, 0.46, 0.85); div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_panel.add_child(div)

	# Right column: Recommended vertical PvZ1 seed packets (zero overflow!)
	var rec_hdr := PvzSeedPacketHelper.make_ink_lbl("推荐起手种子", 16, INK_DARK)
	rec_hdr.position = Vector2(806, 18); rec_hdr.size = Vector2(220, 28); detail_panel.add_child(rec_hdr)

	var rand_btn := Button.new(); rand_btn.position = Vector2(1078, 14); rand_btn.size = Vector2(122, 34); rand_btn.text = "🎲 随机大脑"
	rand_btn.add_theme_font_size_override("font_size", 13); rand_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(rand_btn)
	rand_btn.pressed.connect(on_rand_brain); detail_panel.add_child(rand_btn)

	var rec_row := HBoxContainer.new(); rec_row.position = Vector2(806, 60); rec_row.size = Vector2(394, 130)
	rec_row.add_theme_constant_override("separation", 12); detail_panel.add_child(rec_row)
	var dr := _dr()
	var recs: Array = t.get("recommended", []) as Array
	for i in range(mini(recs.size(), 4)):
		rec_row.add_child(PvzSeedPacketHelper.build_recommended_vertical_packet(str(recs[i]), dr))

	var hint_l := PvzSeedPacketHelper.make_ink_lbl("悬停种子可查看名称与说明 · 下一步自由增删或直接「快速出战」", 12, Color(0.42, 0.30, 0.18), HORIZONTAL_ALIGNMENT_LEFT, true)
	hint_l.position = Vector2(806, 204); hint_l.size = Vector2(394, 52); detail_panel.add_child(hint_l)


static func render_selected_slots(slots_panel: Panel, _brain_id: String, selected: Array[String], diff_id: String, on_remove: Callable, on_hover: Callable = Callable()) -> void:
	_clear_children(slots_panel)
	var bank_tex := TextureRect.new()
	bank_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bank_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bank_tex.stretch_mode = TextureRect.STRETCH_SCALE
	bank_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank_tex.texture = VisualAssets.get_texture(PvzSeedPacketHelper.SEED_BANK_TEX_PATH)
	slots_panel.add_child(bank_tex)

	var diff_sun := int(DifficultyConfig.get_tier(diff_id).get("sun_bonus", 0))
	var start_sun := 150 + diff_sun
	var sun_lbl := PvzSeedPacketHelper.make_ink_lbl("%d" % start_sun, 18, Color(0.20, 0.12, 0.04), HORIZONTAL_ALIGNMENT_CENTER)
	sun_lbl.position = Vector2(10, 82); sun_lbl.size = Vector2(72, 24); slots_panel.add_child(sun_lbl)

	for i in range(StarterShopService.MAX_STARTER_PICKS):
		var slot_btn := Button.new()
		slot_btn.position = Vector2(93.0 + float(i) * 84.0, 9.0); slot_btn.size = Vector2(84.0, 96.0)
		if i < selected.size():
			var pid := selected[i]
			var pd := DataRegistry.get_plant(pid)
			var price := StarterShopService.get_plant_starter_price(pd)
			PvzSeedPacketHelper.style_top_bank_slot(slot_btn, pd, pid, on_hover)
			slot_btn.tooltip_text = "%s · 点击退回并返还 %dG" % [pd.plant_name if pd else pid, price]
			slot_btn.pressed.connect(on_remove.bind(i))
		else:
			slot_btn.disabled = true
			slot_btn.add_theme_stylebox_override("disabled", PvzSeedPacketHelper.make_frame_style(Color(0.24, 0.13, 0.05, 0.52), Color(0.56, 0.36, 0.18, 0.45), 1, 5))
			var el := PvzSeedPacketHelper.make_ink_lbl("+ 选种", 13, Color(0.86, 0.76, 0.58, 0.76), HORIZONTAL_ALIGNMENT_CENTER)
			el.set_anchors_preset(Control.PRESET_FULL_RECT); slot_btn.add_child(el)
		slots_panel.add_child(slot_btn)


static func render_rarity_filter(bar: HBoxContainer, current_filter: String, on_filter: Callable, draft_mode: bool = false, on_toggle_draft: Callable = Callable(), on_reroll_draft: Callable = Callable()) -> void:
	_clear_children(bar)
	if draft_mode:
		var lbl := PvzSeedPacketHelper.make_ink_lbl("选种木盘（点卡入槽 · 悬停右侧看图鉴）", 14, Color(1.0, 0.94, 0.76))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(lbl)
	else:
		var tabs := [["all", "全部", Color(0.92, 0.86, 0.62)], ["common", "绿卡", Color(0.42, 0.92, 0.45)], ["rare", "蓝卡", Color(0.40, 0.82, 1.0)], ["epic", "紫卡", Color(0.80, 0.48, 1.0)], ["legend", "传奇", Color(1.0, 0.80, 0.24)]]
		for tb in tabs:
			var fid := str(tb[0]); var col: Color = tb[2] as Color; var active := (current_filter == fid)
			var btn := Button.new(); btn.custom_minimum_size = Vector2(68, 28); btn.text = str(tb[1])
			btn.add_theme_font_size_override("font_size", 12); btn.focus_mode = Control.FOCUS_NONE
			var sb := PvzSeedPacketHelper.make_frame_style(col.darkened(0.62) if active else Color(0.22, 0.14, 0.08, 0.92), GOLD_SEL if active else SUBTLE_BORDER, 2 if active else 1, 6)
			for st in ["normal", "hover", "pressed", "focus"]: btn.add_theme_stylebox_override(st, sb)
			btn.add_theme_color_override("font_color", col)
			btn.pressed.connect(on_filter.bind(fid)); bar.add_child(btn)
		var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.add_child(spacer)

	if on_toggle_draft.is_valid():
		if draft_mode and on_reroll_draft.is_valid():
			var rr := Button.new(); rr.custom_minimum_size = Vector2(96, 28); rr.text = "🎲 重抽"
			rr.add_theme_font_size_override("font_size", 12); rr.focus_mode = Control.FOCUS_NONE
			VisualAssets.apply_small_button_style(rr)
			rr.pressed.connect(on_reroll_draft); bar.add_child(rr)
		var md := Button.new(); md.custom_minimum_size = Vector2(92, 28); md.text = "全池" if draft_mode else "草案15"
		md.tooltip_text = "切换 15 张推荐草案 / 全部植物池"
		md.add_theme_font_size_override("font_size", 12); md.focus_mode = Control.FOCUS_NONE
		VisualAssets.apply_stone_button_style(md)
		md.pressed.connect(on_toggle_draft); bar.add_child(md)


static func render_plant_pool(pool_grid: GridContainer, brain_id: String, diff_id: String, selected: Array[String], rarity_filter: String, on_add: Callable, allowed_pool_ids: Array[String] = [], on_hover: Callable = Callable()) -> void:
	_clear_children(pool_grid)
	var dr := _dr()
	for pid in StarterShopService.get_sorted_pool_ids(rarity_filter, dr):
		if not allowed_pool_ids.is_empty() and not (pid in allowed_pool_ids):
			continue
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			continue
		var price := StarterShopService.get_plant_starter_price(pd)
		var r_meta := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
		var r_col: Color = r_meta["color"] as Color
		var check := StarterShopService.can_buy_starter_plant(brain_id, diff_id, selected, pid, pd, dr)
		var banned := not BrainTraitCatalog.is_plant_allowed(brain_id, pd)
		var picked_cnt := selected.count(pid)
		var upg_tip := ("\n↑ 需先购前置底卡：%s" % (DataRegistry.get_plant(pd.upgrade_from).plant_name if DataRegistry.get_plant(pd.upgrade_from) else pd.upgrade_from)) if pd.upgrade_from != "" else ""
		var tip := "%s [%s · %dG · %d☀]%s\n%s%s" % [pd.plant_name, str(r_meta["label"]), price, pd.sun_cost, upg_tip, pd.description, ("\n" + str(check["reason"])) if not bool(check["ok"]) else ""]
		pool_grid.add_child(PvzSeedPacketHelper.build_vertical_pool_packet(pd, price, r_col, bool(check["ok"]), banned, picked_cnt, tip, on_add.bind(pid), on_hover))
