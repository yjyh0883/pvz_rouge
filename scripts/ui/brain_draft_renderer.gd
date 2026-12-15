extends RefCounted
class_name BrainDraftRenderer

## 大脑倾向详情、3 格初始选卡槽与 13 植物预算池渲染器（严守 <=300 行）

const COST_COLORS := {
	1: Color(0.45, 0.92, 0.45, 1.0),
	2: Color(0.42, 0.84, 1.0, 1.0),
	3: Color(1.0, 0.78, 0.24, 1.0),
}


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
	title.position = Vector2(66, 6); title.size = Vector2(174, 24); btn.add_child(title)

	var badge := Panel.new(); badge.position = Vector2(242, 7); badge.size = Vector2(54, 22); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; badge.visible = false
	badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.56, 0.14, 0.98), Color(0.98, 0.88, 0.24, 1.0)))
	var bl := _lbl("✓已选", 11, Color(1.0, 0.96, 0.72), HORIZONTAL_ALIGNMENT_CENTER); bl.set_anchors_preset(Control.PRESET_FULL_RECT); badge.add_child(bl); btn.add_child(badge)

	var sum_l := _lbl(str(trait_d["summary"]), 12, Color(0.84, 0.98, 0.80))
	sum_l.position = Vector2(66, 32); sum_l.size = Vector2(230, 20); btn.add_child(sum_l)
	var hint_l := _lbl("点击查看详细利弊与推荐卡组", 11, Color(0.78, 0.76, 0.68))
	hint_l.position = Vector2(66, 54); hint_l.size = Vector2(230, 24); btn.add_child(hint_l)

	btn.pressed.connect(on_pick.bind(bid))
	return {"btn": btn, "badge": badge, "accent": accent}


static func render_right_detail(detail_panel: Panel, brain_id: String, on_rec: Callable, on_rand: Callable) -> void:
	for c in detail_panel.get_children():
		c.queue_free()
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

	var pros := _lbl("＋ 倾向优势：" + str(t["pros"]), 12, Color(0.62, 0.98, 0.56), HORIZONTAL_ALIGNMENT_LEFT, true)
	pros.position = Vector2(14, 52); pros.size = Vector2(562, 42); detail_panel.add_child(pros)

	var cons := _lbl("－ 规则代价：" + str(t["cons"]), 12, Color(1.0, 0.58, 0.50), HORIZONTAL_ALIGNMENT_LEFT, true)
	cons.position = Vector2(14, 96); cons.size = Vector2(562, 42); detail_panel.add_child(cons)


static func render_selected_slots(slots_panel: Panel, brain_id: String, selected: Array[String], diff_id: String, on_remove: Callable) -> void:
	for c in slots_panel.get_children():
		c.queue_free()
	var rebate := BrainTraitCatalog.calc_draft_rebate(selected)
	var spent := int(rebate["spent"])
	var left := int(rebate["left"])
	var reb_txt := ("省%d点→开局+%d☀ +%dG" % [left, int(rebate["sun_bonus"]), int(rebate["gold_bonus"])]) if left > 0 else "预算已满配"
	var hdr := _lbl("初始卡组 (%d/%d)" % [selected.size(), BrainTraitCatalog.DRAFT_PICK_COUNT], 15, Color(1.0, 0.92, 0.42))
	hdr.position = Vector2(14, 6); hdr.size = Vector2(180, 22); slots_panel.add_child(hdr)

	var bud := _lbl("种子预算: %d/%d 点  (%s)" % [spent, BrainTraitCatalog.DRAFT_BUDGET, reb_txt], 13, Color(0.65, 0.98, 0.72) if left > 0 else Color(0.95, 0.85, 0.45), HORIZONTAL_ALIGNMENT_RIGHT)
	bud.position = Vector2(198, 6); bud.size = Vector2(378, 22); slots_panel.add_child(bud)

	for i in range(BrainTraitCatalog.DRAFT_PICK_COUNT):
		var slot_btn := Button.new()
		slot_btn.position = Vector2(14.0 + float(i) * 190.0, 32.0); slot_btn.size = Vector2(180.0, 52.0)
		if i < selected.size():
			var pid := selected[i]
			var pd := DataRegistry.get_plant(pid)
			var cost := BrainTraitCatalog.get_plant_draft_cost(pid)
			var c_col: Color = COST_COLORS.get(cost, Color.WHITE)
			slot_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.22, 0.16, 0.08, 0.96), c_col))
			slot_btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.34, 0.16, 0.12, 0.98), Color(1.0, 0.45, 0.35)))
			var ico := TextureRect.new(); ico.position = Vector2(8, 7); ico.size = Vector2(38, 38)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid); slot_btn.add_child(ico)
			var nl := _lbl("%s (%d点)" % [pd.plant_name if pd else pid, cost], 13, Color(0.98, 0.96, 0.88))
			nl.position = Vector2(52, 6); nl.size = Vector2(122, 22); slot_btn.add_child(nl)
			var rl := _lbl("点击移除 · %d☀" % (pd.sun_cost if pd else 0), 11, Color(0.86, 0.82, 0.68))
			rl.position = Vector2(52, 28); rl.size = Vector2(122, 18); slot_btn.add_child(rl)
			slot_btn.pressed.connect(on_remove.bind(i))
		else:
			slot_btn.disabled = true
			slot_btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.06, 0.72), Color(0.42, 0.32, 0.18, 0.70)))
			var el := _lbl("空卡槽 (点下方选卡)", 12, Color(0.68, 0.64, 0.56), HORIZONTAL_ALIGNMENT_CENTER)
			el.set_anchors_preset(Control.PRESET_FULL_RECT); slot_btn.add_child(el)
		slots_panel.add_child(slot_btn)

	var ml := Engine.get_main_loop()
	var dr: Node = (ml as SceneTree).root.get_node_or_null("DataRegistry") if ml is SceneTree else null
	var health := BrainTraitCatalog.evaluate_draft_health(brain_id, selected, diff_id, dr)
	var hl := _lbl(str(health["text"]), 12, health["color"] as Color)
	hl.position = Vector2(14, 88); hl.size = Vector2(562, 22); slots_panel.add_child(hl)


static func render_plant_pool(pool_grid: GridContainer, brain_id: String, selected: Array[String], on_add: Callable) -> void:
	for c in pool_grid.get_children():
		c.queue_free()
	for pid in BrainTraitCatalog.PLANT_POOL_ORDER:
		var pd := DataRegistry.get_plant(pid)
		if pd == null:
			continue
		var cost := BrainTraitCatalog.get_plant_draft_cost(pid)
		var c_col: Color = COST_COLORS.get(cost, Color.WHITE)
		var check := BrainTraitCatalog.can_add_draft_plant(brain_id, selected, pid, pd)
		var banned := not BrainTraitCatalog.is_plant_allowed(brain_id, pd)
		var picked_cnt := selected.count(pid)
		var btn := Button.new(); btn.custom_minimum_size = Vector2(108, 56); btn.size = Vector2(108, 56)
		btn.disabled = not bool(check["ok"])
		btn.tooltip_text = "%s (%d点 · %d☀)\n%s%s" % [pd.plant_name, cost, pd.sun_cost, pd.description, ("\n⚠ " + str(check["reason"])) if not bool(check["ok"]) else ""]

		var bg := Color(0.14, 0.10, 0.08, 0.55) if banned else (Color(0.22, 0.28, 0.14, 0.96) if picked_cnt > 0 else Color(0.16, 0.11, 0.07, 0.94))
		var bd := Color(0.55, 0.25, 0.25, 0.65) if banned else (Color(0.55, 0.96, 0.45) if picked_cnt > 0 else c_col * Color(0.85, 0.85, 0.85, 0.95))
		var sb := VisualAssets.make_wood_panel_style(bg, bd)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("disabled", VisualAssets.make_wood_panel_style(Color(0.12, 0.10, 0.08, 0.58), Color(0.35, 0.28, 0.20, 0.55)))
		if bool(check["ok"]):
			btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.26, 0.20, 0.10, 0.98), Color(1.0, 0.90, 0.30)))

		var ico := TextureRect.new(); ico.position = Vector2(6, 10); ico.size = Vector2(34, 34)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
		if banned: ico.modulate = Color(0.4, 0.4, 0.4, 0.6)
		btn.add_child(ico)

		var pl := _lbl("%d点" % cost, 10, c_col, HORIZONTAL_ALIGNMENT_RIGHT)
		pl.position = Vector2(66, 3); pl.size = Vector2(36, 16); btn.add_child(pl)

		var nl := _lbl(pd.plant_name, 11, Color(0.96, 0.94, 0.86) if not banned else Color(0.65, 0.50, 0.50))
		nl.position = Vector2(42, 18); nl.size = Vector2(62, 18); btn.add_child(nl)

		var sub_txt := "禁用" if banned else ("×%d" % picked_cnt if picked_cnt > 0 else "%d☀" % pd.sun_cost)
		var sub_col := Color(1.0, 0.42, 0.36) if banned else (Color(0.55, 0.98, 0.48) if picked_cnt > 0 else Color(1.0, 0.88, 0.42))
		var sl := _lbl(sub_txt, 10, sub_col)
		sl.position = Vector2(42, 36); sl.size = Vector2(62, 16); btn.add_child(sl)

		btn.pressed.connect(on_add.bind(pid))
		pool_grid.add_child(btn)


static func _lbl(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new(); l.text = txt; l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
