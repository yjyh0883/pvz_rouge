extends RefCounted
class_name TowerProgressBar




static func build_spire_progress(parent: Control, opts: Dictionary) -> Panel:
	var compact: = bool(opts.get("compact", false))
	var pos: Vector2 = opts.get("position", Vector2.ZERO)
	var sz: Vector2 = opts.get("size", Vector2(780.0, 38.0 if compact else 68.0))
	var t_floors: = int(opts.get("total_floors", TowerActConfig.TOTAL_ACTS * TowerActConfig.LAYERS_PER_ACT))
	var act_count: = 4 if (t_floors > 3 * TowerActConfig.LAYERS_PER_ACT or int(opts.get("current_act", 1)) >= 4) else TowerActConfig.TOTAL_ACTS
	var current_act: = clampi(int(opts.get("current_act", 1)), 1, act_count)
	var current_layer: = clampi(int(opts.get("current_layer", 0)), 0, EndingRouteService.get_layers_for_act(current_act))
	var cleared_acts: Array = opts.get("cleared_acts", [])
	var victory: = bool(opts.get("victory", false))
	var failed: = bool(opts.get("failed", false))
	var g_floor: = int(opts.get("global_floor", EndingRouteService.get_global_floor(current_act, current_layer)))

	var box: = Panel.new()
	box.name = "TowerProgressPanel"
	box.position = pos;box.size = sz
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Color(0.24, 0.15, 0.08, 0.96), Pvz1UiStyle.WOOD_RIM, 8))
	parent.add_child(box)

	var hbox: = HBoxContainer.new()
	hbox.position = Vector2(8.0, 4.0);hbox.size = Vector2(sz.x - 16.0, sz.y - 8.0)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	box.add_child(hbox)

	var pill_w: = 116.0 if compact else 148.0
	var arrow_space: = float(act_count - 1) * 24.0 + 10.0
	var seg_w: = maxf(96.0, (hbox.size.x - pill_w - arrow_space) / float(act_count))
	for act_i in range(1, act_count + 1):
		var act_cfg: = TowerActConfig.get_act(act_i)
		var act_layers: = EndingRouteService.get_layers_for_act(act_i)
		var ac: Color = act_cfg["accent_color"] as Color
		var is_done: = (act_i in cleared_acts) or (victory and act_i <= current_act) or (act_i < current_act)
		var is_cur: = (act_i == current_act) and not (victory and act_i == act_count)
		var is_fail_act: = failed and act_i == current_act
		var seg: = Panel.new()
		seg.custom_minimum_size = Vector2(seg_w, hbox.size.y)
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_c: = Color(0.16, 0.28, 0.14, 0.95) if is_done else (Color(0.32, 0.14, 0.11, 0.96) if is_fail_act else (Color(0.30, 0.21, 0.09, 0.96) if is_cur else Color(0.18, 0.13, 0.08, 0.88)))
		var bd_c: = Color(0.48, 0.95, 0.48, 0.95) if is_done else (Color(0.95, 0.36, 0.30, 0.95) if is_fail_act else (ac if is_cur else Color(0.50, 0.38, 0.24, 0.78)))
		var sb: = VisualAssets.make_wood_panel_style(bg_c, bd_c)
		sb.set_border_width_all(2 if (is_cur or is_fail_act) else 1);sb.set_corner_radius_all(6)
		seg.add_theme_stylebox_override("panel", sb)

		var ratio: = 1.0 if is_done else (clampf(float(current_layer) / float(act_layers), 0.0, 1.0) if act_i == current_act else 0.0)
		var bar_h: = 5.0 if compact else 8.0
		var track: = ColorRect.new()
		track.position = Vector2(8.0, seg.custom_minimum_size.y - bar_h - 4.0)
		track.size = Vector2(seg_w - 16.0, bar_h)
		track.color = Color(0.06, 0.05, 0.04, 0.85);track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg.add_child(track)
		if ratio > 0.0:
			var fill: = ColorRect.new()
			fill.position = track.position
			fill.size = Vector2(track.size.x * ratio, bar_h)
			fill.color = Color(0.95, 0.35, 0.3, 0.95) if is_fail_act else (Color(0.42, 0.94, 0.48, 0.95) if is_done else ac)
			fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seg.add_child(fill)

		var is_locked: = ( not is_done) and ( not is_fail_act) and ( not is_cur)
		var status_tag: = "✓ 通关" if is_done else ("✕ 失守" if is_fail_act else ("%d/%d层" % [current_layer, act_layers] if is_cur else ""))
		var title_t: = str(act_cfg["name"]) if not compact else str(act_cfg["name"]).replace("第 ", "").replace(" 幕 · ", "幕·")
		var seg_vb: = VBoxContainer.new()
		seg_vb.position = Vector2(8.0, 1.0)
		seg_vb.size = Vector2(seg_w - (26.0 if is_locked else 16.0), maxf(24.0, seg.custom_minimum_size.y - bar_h - 6.0))
		seg_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		seg_vb.add_theme_constant_override("separation", 0)
		seg_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl: = Label.new()
		lbl.text = ("%s  %s" % [title_t, status_tag]).strip_edges() if compact else title_t
		lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(14 if compact else 16, 16 if compact else 18, 20))
		lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90) if not is_locked else Color(0.88, 0.84, 0.76))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seg_vb.add_child(lbl)
		if not compact:
			var sub: = Label.new()
			var b_disp: = str(opts.get("act_boss_name", "")) if (act_i == current_act and str(opts.get("act_boss_name", "")) != "") else str(act_cfg["boss_name"])
			sub.text = ("%s %s" % [status_tag, b_disp]) if status_tag != "" else b_disp
			sub.clip_text = true;sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sub.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
			sub.add_theme_color_override("font_color", Color(0.76, 1.0, 0.74) if is_done else (Color(1.0, 0.76, 0.70) if is_fail_act else (Color(1.0, 0.94, 0.58) if is_cur else Color(0.90, 0.86, 0.80, 0.98))))
			sub.add_theme_constant_override("outline_size", 1)
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seg_vb.add_child(sub)
		seg.add_child(seg_vb)
		if is_locked:
			UiLockIconHelper.set_node_lock_icon(seg, true, Vector2(seg_w - 20.0, 4.0 if compact else 6.0), 14.0)
		hbox.add_child(seg)

		if act_i < act_count:
			var arrow: = Label.new()
			arrow.custom_minimum_size = Vector2(18.0, hbox.size.y)
			arrow.text = "" if act_i == current_act else "→"
			arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			arrow.add_theme_font_size_override("font_size", FontStyles.sz(14 if compact else 15, 16, 18))
			arrow.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
			hbox.add_child(arrow)

	var pill: = Panel.new()
	pill.custom_minimum_size = Vector2(pill_w, hbox.size.y)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.24, 0.16, 0.06, 0.96), Color(1.0, 0.86, 0.28, 0.95)))
	var pl: = Label.new()
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.text = ("总 %d/%d 层" if compact else "爬塔总进度\n第 %d/%d 层") % [g_floor, t_floors]
	pl.add_theme_font_size_override("font_size", FontStyles.sz(14 if compact else 15, 16 if compact else 18, 19))
	pl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.48))
	pill.add_child(pl);hbox.add_child(pill)
	return box


static func build_relic_and_buff_strip(container: Control, run_data: Node, max_cards: int = 8) -> int:
	if container == null or run_data == null:
		return 0
	for c in container.get_children():
		c.queue_free()
	var loop: = Engine.get_main_loop() as SceneTree
	var dr: = loop.root.get_node_or_null("DataRegistry") if loop else null
	var count: = 0

	var relics: Array = run_data.get("boss_relics") as Array if run_data.get("boss_relics") is Array else []
	for rid_v in relics:
		if count >= max_cards: break
		var r: = TowerActConfig.get_boss_relic(str(rid_v))
		if r.is_empty(): continue
		_add_chip(container, str(r["name"]), "圣物", str(r["icon_path"]), r["accent"] as Color, str(r["desc"]), true)
		count += 1

	var items: Array = run_data.get("owned_items") as Array if run_data.get("owned_items") is Array else []
	var seen_items: Dictionary = {}
	for iid_v in items:
		if count >= max_cards: break
		var iid: = str(iid_v)
		seen_items[iid] = int(seen_items.get(iid, 0)) + 1
	for iid_k in seen_items:
		if count >= max_cards: break
		var it: ItemData = dr.call("get_item", str(iid_k)) as ItemData if dr else null
		if it == null: continue
		var qty: = int(seen_items[iid_k])
		var is_c: = PowerCurseItemEffects.is_curse_item(it)
		var is_e: = EndingRouteService.is_ending_item(it)
		var col: = Color(0.76, 0.28, 0.96) if is_c else (Color(1.0, 0.84, 0.28) if it.rarity == "legend" else (Color(0.95, 0.72, 0.25) if it.rarity == "epic" else (Color(0.45, 0.82, 1.0) if it.rarity == "rare" else Color(0.55, 0.9, 0.55))))
		var title: = it.item_name + ("×%d" % qty if qty > 1 else "")
		var ic_p: = it.icon_path if it.icon_path != "" else "res://assets/ui/icon_gift.png"
		_add_chip(container, title, "诅咒" if is_c else ("印记" if is_e else "饰品"), ic_p, col, it.description, is_e or is_c)
		count += 1

	var syn_deck: Array = run_data.call("get_battle_deck") if run_data.has_method("get_battle_deck") else (run_data.get("deck") as Array)
	var syn: Dictionary = StatPipeline.get_tag_synergy_bonuses(syn_deck, items)
	for lbl_txt in syn.get("labels", []):
		if count >= max_cards: break
		_add_chip(container, str(lbl_txt).split(":")[0], "羁绊", "res://assets/ui/icon_upgrade.png", Color(0.48, 0.96, 0.7), str(lbl_txt), false)
		count += 1
	return count


static func _add_chip(parent: Control, title: String, tag: String, icon_path: String, accent: Color, tip: String, is_relic: bool) -> void :
	var chip: = Panel.new()
	var chip_w: float = 128.0 if is_relic else 120.0
	chip.custom_minimum_size = Vector2(chip_w, 66.0)
	chip.tooltip_text = "%s %s\n%s" % [title, tag, tip]
	var bg: = Color(0.24, 0.16, 0.08, 0.97) if is_relic else Color(0.16, 0.11, 0.06, 0.97)
	var sb: = VisualAssets.make_wood_panel_style(bg, accent)
	sb.set_border_width_all(2 if is_relic else 1);sb.set_corner_radius_all(6)
	chip.add_theme_stylebox_override("panel", sb)

	var ico: = TextureRect.new()
	ico.position = Vector2(6.0, 18.0);ico.size = Vector2(30.0, 30.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(icon_path)
	chip.add_child(ico)

	var vb: = VBoxContainer.new()
	vb.position = Vector2(40.0, 2.0);vb.size = Vector2(chip_w - 44.0, 62.0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var t_lbl: = Label.new()
	t_lbl.text = tag;t_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
	t_lbl.clip_text = true;t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t_lbl.add_theme_color_override("font_color", accent.lightened(0.24))
	t_lbl.add_theme_constant_override("outline_size", 1)
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t_lbl)

	var n_lbl: = Label.new()
	n_lbl.text = title
	n_lbl.clip_text = true;n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	n_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	n_lbl.add_theme_constant_override("outline_size", 1)
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(n_lbl)
	chip.add_child(vb)
	parent.add_child(chip)
