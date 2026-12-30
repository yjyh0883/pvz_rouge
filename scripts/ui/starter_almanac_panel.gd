extends RefCounted
class_name StarterAlmanacPanel



const INK_DARK: = FontStyles.INK_PARCHMENT_PRIMARY
const INK_MUTED: = FontStyles.INK_PARCHMENT_MUTED


static func _clear(node: Node) -> void :
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func build_structured_brain_chips(pros_txt: String, cons_txt: String) -> VBoxContainer:
	var vb: = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)

	var pro_hdr: = PvzSeedPacketHelper.make_ink_lbl("● 核心增益", FontStyles.sz(14, 18, 20), Color(0.16, 0.44, 0.12))
	vb.add_child(pro_hdr)

	var flow: = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	var parts: = _split_phrases(pros_txt)
	for p in parts:
		var chip: = PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: = PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.92, 0.78, 0.96), Color(0.42, 0.64, 0.3, 0.88), 1, 8)
		sb.content_margin_left = 10;sb.content_margin_right = 10
		sb.content_margin_top = 4;sb.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", sb)
		chip.add_child(PvzSeedPacketHelper.make_ink_lbl(p, FontStyles.sz(13, 18, 20), Color(0.12, 0.3, 0.08), HORIZONTAL_ALIGNMENT_LEFT, false))
		flow.add_child(chip)
	vb.add_child(flow)

	var con_hdr: = PvzSeedPacketHelper.make_ink_lbl("● 核心限制", FontStyles.sz(14, 18, 20), Color(0.56, 0.18, 0.12))
	vb.add_child(con_hdr)

	var con_box: = PanelContainer.new()
	con_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_sb: = PvzSeedPacketHelper.make_frame_style(Color(0.96, 0.85, 0.8, 0.96), Color(0.76, 0.36, 0.28, 0.85), 1, 8)
	c_sb.content_margin_left = 12;c_sb.content_margin_right = 12
	c_sb.content_margin_top = 6;c_sb.content_margin_bottom = 6
	con_box.add_theme_stylebox_override("panel", c_sb)
	con_box.add_child(PvzSeedPacketHelper.make_ink_lbl(cons_txt, FontStyles.sz(14, 18, 20), Color(0.43, 0.12, 0.08), HORIZONTAL_ALIGNMENT_LEFT, true))
	vb.add_child(con_box)
	return vb


static func _split_phrases(raw: String) -> Array[String]:
	var norm: = raw.replace("；", "|").replace(";", "|").replace("、", "|").replace(" / ", "|").replace("/", "|").replace("，", "|")
	var out: Array[String] = []
	for seg in norm.split("|", false):
		var s: = seg.strip_edges()
		if s != "":
			out.append(s)
	if out.is_empty() and raw.strip_edges() != "":
		out.append(raw.strip_edges())
	return out


static func render_plant_almanac(panel: Panel, pid: String, brain_id: String, diff_id: String, selected: Array[String], dr: Node) -> void :
	if panel == null:
		return
	_clear(panel)
	panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())

	var pd: PlantData = dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant") and pid != "") else null
	if pd == null:
		var empty_l: = PvzSeedPacketHelper.make_ink_lbl("选择植物查看详情", FontStyles.sz(15, 19, 22), INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
		empty_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.add_child(empty_l)
		return

	var r_meta: = StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
	var r_col: Color = r_meta["color"] as Color
	var price: = StarterShopService.get_plant_starter_price(pd)
	var check: = StarterShopService.can_buy_starter_plant(brain_id, diff_id, selected, pid, pd, dr)
	var picked_cnt: = selected.count(pid)


	var pw: = panel.size.x if panel.size.x > 100.0 else 394.0
	var p_frame: = RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(roundf((pw - 142.0) * 0.5), 12.0), Vector2(142.0, 90.0))
	panel.add_child(p_frame)

	var ico: = TextureRect.new()
	ico.position = Vector2(21, 3);ico.size = Vector2(100, 84)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	p_frame.add_child(ico)


	var name_l: = PvzSeedPacketHelper.make_ink_lbl(pd.plant_name, FontStyles.sz(22, 24), INK_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.position = Vector2(16, 106);name_l.size = Vector2(pw - 32.0, 32)
	panel.add_child(name_l)

	var tag_row: = HBoxContainer.new()
	tag_row.position = Vector2(16, 140);tag_row.size = Vector2(pw - 32.0, 28)
	tag_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_row.add_theme_constant_override("separation", 6)
	panel.add_child(tag_row)

	var r_pill: = PanelContainer.new();r_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_sb: = PvzSeedPacketHelper.make_frame_style(r_col.lightened(0.58), r_col.darkened(0.18), 1, 7)
	r_sb.content_margin_left = 10;r_sb.content_margin_right = 10;r_sb.content_margin_top = 2;r_sb.content_margin_bottom = 2
	r_pill.add_theme_stylebox_override("panel", r_sb)
	r_pill.add_child(PvzSeedPacketHelper.make_ink_lbl(str(r_meta["label"]), FontStyles.sz(13, 16, 18), r_col.darkened(0.48), HORIZONTAL_ALIGNMENT_CENTER))
	tag_row.add_child(r_pill)
	for t_i in range(mini(2, pd.tags.size())):
		var t_cn: = str(StatPipeline.TAG_NAMES.get(str(pd.tags[t_i]), str(pd.tags[t_i])))
		var tp: = PanelContainer.new();tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t_sb: = PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.92, 0.78), Color(0.42, 0.62, 0.30), 1, 7)
		t_sb.content_margin_left = 8;t_sb.content_margin_right = 8;t_sb.content_margin_top = 2;t_sb.content_margin_bottom = 2
		tp.add_theme_stylebox_override("panel", t_sb)
		tp.add_child(PvzSeedPacketHelper.make_ink_lbl(t_cn, FontStyles.sz(13, 16, 18), Color(0.14, 0.34, 0.10), HORIZONTAL_ALIGNMENT_CENTER))
		tag_row.add_child(tp)


	var stats_row: = HBoxContainer.new()
	stats_row.position = Vector2(16, 174);stats_row.size = Vector2(pw - 32.0, 36)
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 6)
	panel.add_child(stats_row)
	for entry in [["阳光 %d" % pd.sun_cost, Color(0.98, 0.91, 0.72), true], ["军费 %dG" % price, Color(0.99, 0.88, 0.56), false], ["冷却 %.1fs" % pd.cooldown_time, Color(0.84, 0.9, 0.94), false]]:
		var sp: = PanelContainer.new();sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: = PvzSeedPacketHelper.make_frame_style(entry[1] as Color, Color(0.56, 0.46, 0.30, 0.85), 1, 7)
		sb.content_margin_left = 8;sb.content_margin_right = 8
		sb.content_margin_top = 3;sb.content_margin_bottom = 3
		sp.add_theme_stylebox_override("panel", sb)
		if bool(entry[2]):
			var hb: = HBoxContainer.new(); hb.alignment = BoxContainer.ALIGNMENT_CENTER; hb.add_theme_constant_override("separation", 3); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(PvzSeedPacketHelper.make_ink_lbl(str(entry[0]), FontStyles.sz(15, 17, 18), INK_DARK, HORIZONTAL_ALIGNMENT_CENTER))
			var sico: = TextureRect.new(); sico.custom_minimum_size = Vector2(20, 20); sico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; sico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sico.mouse_filter = Control.MOUSE_FILTER_IGNORE; sico.texture = VisualAssets.get_texture(PvzSeedPacketHelper.SUN_ICON_PATH)
			hb.add_child(sico); sp.add_child(hb)
		else:
			sp.add_child(PvzSeedPacketHelper.make_ink_lbl(str(entry[0]), FontStyles.sz(15, 17, 18), INK_DARK, HORIZONTAL_ALIGNMENT_CENTER))
		stats_row.add_child(sp)

	var combat_parts: Array[String] = []
	if pd.attack_damage > 0.0: combat_parts.append("伤害 %d" % int(round(pd.attack_damage)))
	elif pd.explosion_damage > 0.0: combat_parts.append("爆伤 %d" % int(round(pd.explosion_damage)))
	if pd.attack_cooldown > 0.0: combat_parts.append("间隔 %.1fs" % pd.attack_cooldown)
	if pd.sun_production > 0.0: combat_parts.append("产阳 %d" % int(round(pd.sun_production)))
	combat_parts.append("生命 %d" % int(round(pd.max_health)))
	var combat_l: = PvzSeedPacketHelper.make_ink_lbl(" · ".join(combat_parts), FontStyles.sz(14, 17, 18), Color(0.28, 0.18, 0.08), HORIZONTAL_ALIGNMENT_CENTER, true)
	combat_l.position = Vector2(18, 214); combat_l.size = Vector2(pw - 36.0, 28)
	panel.add_child(combat_l)


	var desc_bg: = Panel.new()
	desc_bg.position = Vector2(18, 246); desc_bg.size = Vector2(pw - 36.0, 124)
	desc_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_bg.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.89, 0.95), Color(0.70, 0.60, 0.42, 0.88), 1, 8))
	panel.add_child(desc_bg)

	var desc_txt: = pd.description
	if pd.upgrade_from != "":
		var base_pd: PlantData = dr.call("get_plant", pd.upgrade_from) as PlantData if (dr != null and dr.has_method("get_plant")) else null
		desc_txt += "\n↑ 升级前置：需先购 %s" % (base_pd.plant_name if base_pd != null else pd.upgrade_from)
	var desc_scroll: = ScrollContainer.new()
	desc_scroll.position = Vector2(10, 8);desc_scroll.size = Vector2(pw - 56.0, 108)
	desc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desc_bg.add_child(desc_scroll)
	TouchScrollGestureController.attach(desc_scroll)
	var dl: = PvzSeedPacketHelper.make_ink_lbl(desc_txt, FontStyles.sz(17, 19), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	dl.custom_minimum_size = Vector2.ZERO
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_scroll.add_child(dl)


	var status_txt: = ""
	var st_col: = Color(0.14, 0.42, 0.10)
	if picked_cnt > 0:
		status_txt = "✓ 已加入卡槽" if picked_cnt == 1 else "✓ 已选 ×%d" % picked_cnt
		st_col = Pvz1UiStyle.INK_GREEN
	elif not bool(check["ok"]):
		status_txt = str(check["reason"])
		st_col = Color(0.58, 0.14, 0.10)
	var status_l: = PvzSeedPacketHelper.make_ink_lbl(status_txt, FontStyles.sz(15, 17, 19), st_col, HORIZONTAL_ALIGNMENT_CENTER, true, true)
	status_l.position = Vector2(16, 378); status_l.size = Vector2(pw - 32.0, 48)
	panel.add_child(status_l)
