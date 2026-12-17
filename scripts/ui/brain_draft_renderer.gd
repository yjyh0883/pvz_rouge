extends RefCounted
class_name BrainDraftRenderer

## 大脑倾向详情、5 格金币开局卡槽与稀有度分层植物补给台渲染器（严守 <=300 行）

static func _dr() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func build_brain_card(trait_d: Dictionary, on_pick: Callable) -> Dictionary:
	var bid := str(trait_d["id"])
	var accent: Color = trait_d["accent"] as Color
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(304, 88); btn.size = Vector2(304, 88); btn.flat = false
	btn.tooltip_text = "%s\n+ %s\n- %s" % [str(trait_d["name"]), str(trait_d["pros"]), str(trait_d["cons"])]
	VisualAssets.add_hover_pop(btn, 1.02)

	var win := Panel.new(); win.position = Vector2(10, 10); win.size = Vector2(48, 48); win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.20, 0.36, 0.16, 0.95), accent))
	btn.add_child(win)
	var ico := TextureRect.new(); ico.position = Vector2(13, 13); ico.size = Vector2(42, 42)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(str(trait_d["icon_plant_id"]))
	btn.add_child(ico)

	var tag_l := _lbl(str(trait_d["tag"]), 10, accent, HORIZONTAL_ALIGNMENT_CENTER)
	tag_l.position = Vector2(6, 62); tag_l.size = Vector2(56, 18); btn.add_child(tag_l)

	var cleared := SaveService.is_hero_cleared(bid)
	var title := _lbl(str(trait_d["name"]) + (" ★" if cleared else ""), 16, Color(1.0, 0.92, 0.36))
	title.position = Vector2(66, 16); title.size = Vector2(174, 24); btn.add_child(title)

	var badge := Panel.new(); badge.position = Vector2(242, 7); badge.size = Vector2(54, 22); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; badge.visible = false
	badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.56, 0.14, 0.98), Color(0.98, 0.88, 0.24, 1.0)))
	var bl := _lbl("✓已选", 11, Color(1.0, 0.96, 0.72), HORIZONTAL_ALIGNMENT_CENTER); bl.set_anchors_preset(Control.PRESET_FULL_RECT); badge.add_child(bl); btn.add_child(badge)

	var sum_l := _lbl(str(trait_d["summary"]), 13, Color(0.84, 0.98, 0.80))
	sum_l.position = Vector2(66, 46); sum_l.size = Vector2(168, 24); btn.add_child(sum_l)
	StampNoteRenderer.add_mini_dots(btn, bid, Vector2(236, 62))

	btn.pressed.connect(on_pick.bind(bid))
	return {"btn": btn, "badge": badge, "accent": accent}


static func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c); c.queue_free()


static func render_right_detail(detail_panel: Panel, brain_id: String, on_rec: Callable, on_rand: Callable) -> void:
	_clear_children(detail_panel)
	var t := BrainTraitCatalog.get_trait(brain_id)
	if t.is_empty():
		return
	var accent: Color = t["accent"] as Color
	var ico := TextureRect.new(); ico.position = Vector2(14, 10); ico.size = Vector2(36, 36)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = VisualAssets.get_plant_portrait(str(t["icon_plant_id"])); detail_panel.add_child(ico)

	var title := _lbl("%s · [%s]" % [str(t["name"]), str(t["tag"])], 18, accent)
	title.position = Vector2(58, 12); title.size = Vector2(280, 32); detail_panel.add_child(title)

	var rec_btn := Button.new(); rec_btn.position = Vector2(348, 12); rec_btn.size = Vector2(110, 30); rec_btn.text = "一键推荐卡"
	rec_btn.add_theme_font_size_override("font_size", 13); VisualAssets.apply_small_button_style(rec_btn)
	rec_btn.pressed.connect(on_rec); detail_panel.add_child(rec_btn)

	var rand_btn := Button.new(); rand_btn.position = Vector2(464, 12); rand_btn.size = Vector2(112, 30); rand_btn.text = "🎲 随机开局"
	rand_btn.add_theme_font_size_override("font_size", 13); VisualAssets.apply_stone_button_style(rand_btn)
	rand_btn.pressed.connect(on_rand); detail_panel.add_child(rand_btn)

	var pros := _lbl("＋ 优势：" + str(t["pros"]), 13, Color(0.62, 0.98, 0.56), HORIZONTAL_ALIGNMENT_LEFT, true)
	pros.position = Vector2(14, 52); pros.size = Vector2(450, 40); detail_panel.add_child(pros)

	var cons := _lbl("－ 代价：" + str(t["cons"]), 13, Color(1.0, 0.58, 0.50), HORIZONTAL_ALIGNMENT_LEFT, true)
	cons.position = Vector2(14, 96); cons.size = Vector2(450, 40); detail_panel.add_child(cons)
	StampNoteRenderer.build_note(detail_panel, brain_id, Vector2(474, 48), Vector2(104, 88))


static func render_selected_slots(slots_panel: Panel, brain_id: String, selected: Array[String], diff_id: String, on_remove: Callable) -> void:
	_clear_children(slots_panel)
	var dr := _dr()
	var budget := StarterShopService.get_starter_budget(brain_id, diff_id)
	var spent := StarterShopService.get_spent_gold(selected, dr)
	var rem := maxi(0, budget - spent)
	var hdr := _lbl("开局已购 (%d/%d · 至少%d株)" % [selected.size(), StarterShopService.MAX_STARTER_PICKS, StarterShopService.MIN_STARTER_PICKS], 14, Color(1.0, 0.92, 0.42))
	hdr.position = Vector2(12, 6); hdr.size = Vector2(246, 22); slots_panel.add_child(hdr)

	var bud := _lbl("军费 💰%d/%dG（余额带入局内）" % [rem, budget], 13, Color(1.0, 0.88, 0.32) if rem > 0 else Color(0.75, 0.96, 0.62), HORIZONTAL_ALIGNMENT_RIGHT)
	bud.position = Vector2(254, 6); bud.size = Vector2(322, 22); slots_panel.add_child(bud)

	for i in range(StarterShopService.MAX_STARTER_PICKS):
		var slot_btn := Button.new()
		slot_btn.position = Vector2(12.0 + float(i) * 114.0, 32.0); slot_btn.size = Vector2(108.0, 52.0)
		if i < selected.size():
			var pid := selected[i]
			var pd := DataRegistry.get_plant(pid)
			var price := StarterShopService.get_plant_starter_price(pd)
			var r_col := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))["color"] as Color
			slot_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.22, 0.16, 0.08, 0.96), r_col))
			slot_btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.34, 0.16, 0.12, 0.98), Color(1.0, 0.45, 0.35)))
			var ico := TextureRect.new(); ico.position = Vector2(5, 9); ico.size = Vector2(32, 32)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid); slot_btn.add_child(ico)
			var nl := _lbl(pd.plant_name if pd else pid, 12, Color(0.98, 0.96, 0.88))
			nl.position = Vector2(40, 6); nl.size = Vector2(64, 20); slot_btn.add_child(nl)
			var rl := _lbl("💰%d · 退" % price, 10, Color(1.0, 0.86, 0.42))
			rl.position = Vector2(40, 28); rl.size = Vector2(64, 18); slot_btn.add_child(rl)
			slot_btn.tooltip_text = "%s · 💰%dG（点击退款，紫卡将连带退回）" % [pd.plant_name if pd else pid, price]
			slot_btn.pressed.connect(on_remove.bind(i))
		else:
			slot_btn.disabled = true
			slot_btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.06, 0.72), Color(0.42, 0.32, 0.18, 0.70)))
			var el := _lbl("可购槽位", 11, Color(0.66, 0.62, 0.54), HORIZONTAL_ALIGNMENT_CENTER)
			el.set_anchors_preset(Control.PRESET_FULL_RECT); slot_btn.add_child(el)
		slots_panel.add_child(slot_btn)

	var readiness := StarterShopService.evaluate_starter_readiness(brain_id, selected, diff_id, dr)
	var hl := _lbl(str(readiness["text"]), 12, readiness["color"] as Color)
	hl.position = Vector2(12, 88); hl.size = Vector2(566, 22); slots_panel.add_child(hl)


static func render_rarity_filter(bar: HBoxContainer, current_filter: String, on_filter: Callable, draft_mode: bool = false, on_toggle_draft: Callable = Callable(), on_reroll_draft: Callable = Callable()) -> void:
	_clear_children(bar)
	var tabs := [["all", "全部", Color(0.92, 0.86, 0.62)], ["common", "绿卡", Color(0.42, 0.92, 0.45)], ["rare", "蓝卡", Color(0.40, 0.82, 1.0)], ["epic", "紫卡", Color(0.80, 0.48, 1.0)], ["legend", "传奇", Color(1.0, 0.80, 0.24)]]
	for tb in tabs:
		var fid := str(tb[0]); var col: Color = tb[2] as Color; var active := (current_filter == fid)
		var btn := Button.new(); btn.custom_minimum_size = Vector2(60, 24); btn.text = str(tb[1])
		btn.add_theme_font_size_override("font_size", 12); btn.flat = false
		var sb := VisualAssets.make_wood_panel_style(col.darkened(0.55) if active else Color(0.14, 0.11, 0.07, 0.90), Color(1.0, 0.92, 0.30) if active else col)
		sb.set_border_width_all(2 if active else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, sb)
		btn.pressed.connect(on_filter.bind(fid))
		bar.add_child(btn)
	if on_toggle_draft.is_valid():
		var spacer := Control.new(); spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.add_child(spacer)
		if draft_mode and on_reroll_draft.is_valid():
			var rr := Button.new(); rr.custom_minimum_size = Vector2(74, 24); rr.text = "🎲 重抽"
			rr.add_theme_font_size_override("font_size", 11); VisualAssets.apply_small_button_style(rr)
			rr.pressed.connect(on_reroll_draft); bar.add_child(rr)
		var md := Button.new(); md.custom_minimum_size = Vector2(86, 24); md.text = "模式:草案" if draft_mode else "模式:全池"
		md.add_theme_font_size_override("font_size", 11); VisualAssets.apply_stone_button_style(md)
		md.pressed.connect(on_toggle_draft); bar.add_child(md)
	else:
		var tip := _lbl("戴夫开局补给台（与局内商店同价）", 11, Color(0.86, 0.84, 0.72), HORIZONTAL_ALIGNMENT_RIGHT)
		tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(tip)


static func render_plant_pool(pool_grid: GridContainer, brain_id: String, diff_id: String, selected: Array[String], rarity_filter: String, on_add: Callable, allowed_pool_ids: Array[String] = []) -> void:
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
		var btn := Button.new(); btn.custom_minimum_size = Vector2(108, 56); btn.size = Vector2(108, 56)
		btn.disabled = not bool(check["ok"])
		var upg_tip := ("\n↑ 需先购前置底卡：%s" % (DataRegistry.get_plant(pd.upgrade_from).plant_name if DataRegistry.get_plant(pd.upgrade_from) else pd.upgrade_from)) if pd.upgrade_from != "" else ""
		btn.tooltip_text = "%s [%s · 💰%dG · %d☀]%s\n%s%s" % [pd.plant_name, str(r_meta["label"]), price, pd.sun_cost, upg_tip, pd.description, ("\n⚠ " + str(check["reason"])) if not bool(check["ok"]) else ""]

		var bg := Color(0.14, 0.10, 0.08, 0.55) if banned else (Color(0.22, 0.28, 0.14, 0.96) if picked_cnt > 0 else Color(0.16, 0.11, 0.07, 0.94))
		var bd := Color(0.55, 0.25, 0.25, 0.65) if banned else (Color(0.55, 0.96, 0.45) if picked_cnt > 0 else r_col * Color(0.90, 0.90, 0.90, 0.95))
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, bd))
		btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.12, 0.10, 0.08, 0.62), r_col * Color(0.45, 0.45, 0.45, 0.65)))
		if bool(check["ok"]):
			btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.20, 0.10, 0.98), Color(1.0, 0.90, 0.30)))

		var ico := TextureRect.new(); ico.position = Vector2(5, 11); ico.size = Vector2(34, 34)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
		if banned: ico.modulate = Color(0.4, 0.4, 0.4, 0.6)
		btn.add_child(ico)

		var pl := _lbl("%dG" % price, 10, r_col, HORIZONTAL_ALIGNMENT_RIGHT)
		pl.position = Vector2(62, 2); pl.size = Vector2(40, 15); btn.add_child(pl)

		var nl := _lbl(pd.plant_name, 11, Color(0.96, 0.94, 0.86) if not banned else Color(0.65, 0.50, 0.50))
		nl.position = Vector2(41, 18); nl.size = Vector2(63, 18); btn.add_child(nl)

		var sub_txt := "禁用" if banned else ("✓×%d" % picked_cnt if picked_cnt > 0 else ("%d☀·升级" % pd.sun_cost if pd.upgrade_from != "" else "%d☀" % pd.sun_cost))
		var sub_col := Color(1.0, 0.42, 0.36) if banned else (Color(0.55, 0.98, 0.48) if picked_cnt > 0 else Color(1.0, 0.88, 0.42))
		var sl := _lbl(sub_txt, 10, sub_col)
		sl.position = Vector2(41, 36); sl.size = Vector2(63, 16); btn.add_child(sl)

		btn.pressed.connect(on_add.bind(pid))
		pool_grid.add_child(btn)


static func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
