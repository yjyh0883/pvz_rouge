extends RefCounted
class_name StarterAlmanacPanel

## 原版 PvZ1 图鉴羊皮纸详情渲染器（Step 1 大脑结构化胶囊词条 + Step 2 常驻植物图鉴）

const INK_DARK := Color(0.23, 0.14, 0.07, 1.0)
const INK_MUTED := Color(0.42, 0.30, 0.18, 1.0)


static func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func build_structured_brain_chips(pros_txt: String, cons_txt: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)

	var pro_hdr := PvzSeedPacketHelper.make_ink_lbl("● 核心增益", 14, Color(0.16, 0.44, 0.12))
	vb.add_child(pro_hdr)

	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	var parts := _split_phrases(pros_txt)
	for p in parts:
		var chip := PanelContainer.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.92, 0.78, 0.96), Color(0.42, 0.64, 0.30, 0.88), 1, 8)
		sb.content_margin_left = 10; sb.content_margin_right = 10
		sb.content_margin_top = 4; sb.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", sb)
		chip.add_child(PvzSeedPacketHelper.make_ink_lbl(p, 13, Color(0.12, 0.30, 0.08), HORIZONTAL_ALIGNMENT_LEFT, false))
		flow.add_child(chip)
	vb.add_child(flow)

	var con_hdr := PvzSeedPacketHelper.make_ink_lbl("● 核心限制", 14, Color(0.56, 0.18, 0.12))
	vb.add_child(con_hdr)

	var con_box := PanelContainer.new()
	con_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_sb := PvzSeedPacketHelper.make_frame_style(Color(0.96, 0.85, 0.80, 0.96), Color(0.76, 0.36, 0.28, 0.85), 1, 8)
	c_sb.content_margin_left = 12; c_sb.content_margin_right = 12
	c_sb.content_margin_top = 6; c_sb.content_margin_bottom = 6
	con_box.add_theme_stylebox_override("panel", c_sb)
	con_box.add_child(PvzSeedPacketHelper.make_ink_lbl(cons_txt, 14, Color(0.43, 0.12, 0.08), HORIZONTAL_ALIGNMENT_LEFT, true))
	vb.add_child(con_box)
	return vb


static func _split_phrases(raw: String) -> Array[String]:
	var norm := raw.replace("；", "|").replace(";", "|").replace("、", "|").replace(" / ", "|").replace("/", "|").replace("，", "|")
	var out: Array[String] = []
	for seg in norm.split("|", false):
		var s := seg.strip_edges()
		if s != "":
			out.append(s)
	if out.is_empty() and raw.strip_edges() != "":
		out.append(raw.strip_edges())
	return out


static func render_plant_almanac(panel: Panel, pid: String, brain_id: String, diff_id: String, selected: Array[String], dr: Node) -> void:
	if panel == null:
		return
	_clear(panel)
	panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())

	var pd: PlantData = dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant") and pid != "") else null
	if pd == null:
		var empty_l := PvzSeedPacketHelper.make_ink_lbl("悬停或点击左侧种子包\n查看植物图鉴详情", 15, INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true)
		empty_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.add_child(empty_l)
		return

	var r_meta := StarterShopService.get_rarity_meta(StarterShopService.get_plant_rarity(pd))
	var r_col: Color = r_meta["color"] as Color
	var price := StarterShopService.get_plant_starter_price(pd)
	var check := StarterShopService.can_buy_starter_plant(brain_id, diff_id, selected, pid, pd, dr)
	var picked_cnt := selected.count(pid)

	# Portrait frame
	var p_frame := Panel.new()
	p_frame.position = Vector2(138, 16); p_frame.size = Vector2(118, 104)
	p_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_frame.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.68, 0.86, 0.52, 0.96), Color(0.42, 0.56, 0.24), 2, 10))
	panel.add_child(p_frame)

	var ico := TextureRect.new()
	ico.position = Vector2(13, 6); ico.size = Vector2(92, 92)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	p_frame.add_child(ico)

	# Title + Rarity pill
	var name_l := PvzSeedPacketHelper.make_ink_lbl(pd.plant_name, 22, INK_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	name_l.position = Vector2(16, 126); name_l.size = Vector2(362, 30)
	panel.add_child(name_l)

	var r_pill := Panel.new()
	r_pill.position = Vector2(159, 158); r_pill.size = Vector2(76, 22)
	r_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_pill.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(r_col.lightened(0.58), r_col.darkened(0.18), 1, 9))
	var r_lbl := PvzSeedPacketHelper.make_ink_lbl(str(r_meta["label"]), 12, r_col.darkened(0.45), HORIZONTAL_ALIGNMENT_CENTER)
	r_lbl.set_anchors_preset(Control.PRESET_FULL_RECT); r_pill.add_child(r_lbl)
	panel.add_child(r_pill)

	# 3 structured stat pills
	var stats_row := HBoxContainer.new()
	stats_row.position = Vector2(20, 190); stats_row.size = Vector2(354, 34)
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 8)
	panel.add_child(stats_row)
	for entry in [["阳光 %d☀" % pd.sun_cost, Color(0.98, 0.91, 0.72)], ["军费 %dG" % price, Color(0.99, 0.88, 0.56)], ["冷却 %.1fs" % pd.cooldown_time, Color(0.84, 0.90, 0.94)]]:
		var sp := PanelContainer.new(); sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := PvzSeedPacketHelper.make_frame_style(entry[1] as Color, Color(0.62, 0.52, 0.36, 0.80), 1, 7)
		sb.content_margin_left = 10; sb.content_margin_right = 10
		sb.content_margin_top = 4; sb.content_margin_bottom = 4
		sp.add_theme_stylebox_override("panel", sb)
		sp.add_child(PvzSeedPacketHelper.make_ink_lbl(str(entry[0]), 13, INK_DARK, HORIZONTAL_ALIGNMENT_CENTER))
		stats_row.add_child(sp)

	# Description box
	var desc_bg := Panel.new()
	desc_bg.position = Vector2(20, 236); desc_bg.size = Vector2(354, 114)
	desc_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_bg.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.89, 0.95), Color(0.76, 0.66, 0.48, 0.85), 1, 8))
	panel.add_child(desc_bg)

	var desc_txt := pd.description
	if pd.upgrade_from != "":
		var base_pd: PlantData = dr.call("get_plant", pd.upgrade_from) as PlantData if (dr != null and dr.has_method("get_plant")) else null
		desc_txt += "\n↑ 升级前置：需先购 %s" % (base_pd.plant_name if base_pd != null else pd.upgrade_from)
	var dl := PvzSeedPacketHelper.make_ink_lbl(desc_txt, 14, INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, true)
	dl.position = Vector2(12, 8); dl.size = Vector2(330, 98)
	dl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc_bg.add_child(dl)

	# Bottom status strip
	var status_txt := "点击木盘选种 · 点击顶槽退回"
	var st_col := Color(0.18, 0.44, 0.14)
	if not bool(check["ok"]):
		status_txt = str(check["reason"])
		st_col = Color(0.62, 0.18, 0.14)
	elif picked_cnt > 0:
		status_txt = "已放入出战槽 ×%d（点顶槽可退 %dG）" % [picked_cnt, price]
	var status_l := PvzSeedPacketHelper.make_ink_lbl(status_txt, 13, st_col, HORIZONTAL_ALIGNMENT_CENTER, true)
	status_l.position = Vector2(16, 360); status_l.size = Vector2(362, 42)
	panel.add_child(status_l)
