extends RefCounted
class_name MapInspectorChipsHelper




static func populate_env_chips(flow: HFlowContainer, node: MapNode) -> void :
	_clear(flow)
	if node == null:
		return
	if not node.is_combat_node():
		_add_chip(flow, "安全区", Color(0.32, 0.62, 0.42), "无僵尸进攻波次")
		_add_chip(flow, node.get_type_name(), node.get_type_color(), node.reward_preview)
		return

	var time_col: = Color(0.45, 0.58, 0.88) if node.time_of_day == "night" else (Color(0.86, 0.58, 0.34) if node.time_of_day == "dusk" else Color(0.86, 0.72, 0.28))
	_add_chip(flow, node.get_time_label(), time_col, node.get_brief_env_key())

	if node.terrain_preset != "" and node.terrain_preset != "standard":
		_add_chip(flow, node.get_terrain_label(), Color(0.42, 0.76, 0.54), node.get_brief_env_key())

	var hid: = str(node.env_hazard.get("id", "clear"))
	if hid != "" and hid != "clear":
		_add_chip(flow, str(node.env_hazard.get("name", "特殊气候")), Color(0.4, 0.74, 0.92), str(node.env_hazard.get("forecast_short", "")))

	var mod_title: = str(node.wave_mod.get("title", ""))
	if mod_title != "":
		_add_chip(flow, mod_title, Color(0.92, 0.66, 0.26), str(node.wave_mod.get("desc", mod_title)))
	var fid: = str(node.wave_mod.get("festival_id", ""))
	if fid != "":
		var fdef: = BiomeEnvCatalog.get_festival_def(fid)
		_add_chip(flow, "%s %s" % [str(fdef.get("icon", "")), str(fdef.get("name", fid))], fdef.get("accent", Color(1.0, 0.72, 0.34)) as Color, "第%d旗帜波必定开启 · %s" % [int(node.wave_mod.get("festival_flag_idx", 0)) + 1, str(fdef.get("desc", ""))])


static func update_threat_bar(fill: ColorRect, lbl: Label, node: MapNode, masked: bool) -> void :
	if fill == null or lbl == null:
		return
	if node == null or masked:
		fill.size.x = 24.0;fill.color = Color(0.5, 0.56, 0.62)
		lbl.text = "强度：待侦察" if masked else ""
		lbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
		return
	if not node.is_combat_node():
		fill.size.x = 18.0;fill.color = Color(0.36, 0.78, 0.48)
		lbl.text = "安全整备"
		lbl.add_theme_color_override("font_color", Color(0.62, 0.92, 0.68))
		return
	var ratio: = 0.42
	var col: = Color(0.48, 0.88, 0.44)
	var txt: = "常规"
	if node.node_type == MapNode.NodeType.BOSS:
		ratio = 1.0;col = Color(0.96, 0.28, 0.26);txt = "首领级"
	elif node.node_type == MapNode.NodeType.ELITE:
		ratio = 0.82;col = Color(0.96, 0.56, 0.2);txt = "高危精英"
	elif node.risk_level >= 3 or str(node.wave_mod.get("id", "")) != "":
		ratio = 0.66;col = Color(0.96, 0.78, 0.28);txt = "中等偏高"
	fill.size.x = 94.0 * ratio
	fill.color = col
	lbl.text = "威胁：%s" % txt
	lbl.add_theme_color_override("font_color", col)


static func populate_reward_chips(flow: HFlowContainer, node: MapNode, masked: bool, is_reachable: bool) -> void :
	_clear(flow)
	if node == null:
		return
	if masked:
		if is_reachable:
			var pc: = PanelContainer.new()
			pc.tooltip_text = "前置节点通过后揭晓"
			var sb: = _chip_style(Color(0.16, 0.14, 0.12, 0.78), Color(0.48, 0.44, 0.4, 0.55), 10)
			sb.content_margin_left = 8.0;sb.content_margin_right = 8.0
			sb.content_margin_top = 4.0;sb.content_margin_bottom = 4.0
			pc.add_theme_stylebox_override("panel", sb)
			pc.add_child(UiLockIconHelper.make_lock_icon(16.0))
			flow.add_child(pc)
		else:
			_add_chip(flow, "分支已偏离", Color(0.48, 0.44, 0.4), "")
		return
	match node.node_type:
		MapNode.NodeType.BOSS:
			_add_chip(flow, "传奇圣物", Color(0.95, 0.34, 0.3), node.reward_preview)
			_add_chip(flow, "解锁下一幕", Color(0.94, 0.76, 0.26), "")
		MapNode.NodeType.ELITE:
			_add_chip(flow, "稀有饰品", Color(0.94, 0.56, 0.22), node.reward_preview)
			_add_chip(flow, "丰厚金币", Color(0.92, 0.78, 0.28), "")
			_add_chip(flow, "植物3选1", Color(0.36, 0.78, 0.42), "")
		MapNode.NodeType.BATTLE:
			_add_chip(flow, "战后金币", Color(0.92, 0.78, 0.28), node.reward_preview)
			_add_chip(flow, "脑细胞", Color(0.76, 0.48, 0.92), "")
			_add_chip(flow, "植物3选1", Color(0.36, 0.78, 0.42), "")
		MapNode.NodeType.SHOP:
			_add_chip(flow, "购买植物与饰品", Color(0.9, 0.74, 0.16), node.reward_preview)
			_add_chip(flow, "修补小推车", Color(0.46, 0.76, 0.88), "")
		MapNode.NodeType.REST:
			_add_chip(flow, "回血 / 修车", Color(0.32, 0.78, 0.52), node.reward_preview)
			_add_chip(flow, "升阶植物 / 脑细胞", Color(0.42, 0.72, 0.94), "")
		MapNode.NodeType.TREASURE:
			_add_chip(flow, "免费战利品3选1", Color(0.62, 0.82, 0.96), node.reward_preview)
		MapNode.NodeType.EVENT:
			_add_chip(flow, "随机奇遇收益", Color(0.68, 0.42, 0.9), node.reward_preview)
		_:
			_add_chip(flow, "起点整备完成", Color(0.48, 0.76, 0.46), node.reward_preview)


static func populate_zombie_grid(grid: GridContainer, roster: Array) -> void :
	_clear(grid)
	var compact: = roster.size() > 6
	grid.columns = 4 if compact else 3
	grid.add_theme_constant_override("h_separation", 6 if compact else 8)
	grid.add_theme_constant_override("v_separation", 6 if compact else 8)
	var cell_sz: = Vector2(81, 56) if compact else Vector2(108, 62)
	var disc_sz: = Vector2(32, 30) if compact else Vector2(42, 40)
	var disc_pos: = Vector2(24, 3) if compact else Vector2(33, 3)
	var ico_sz: = Vector2(30, 28) if compact else Vector2(40, 38)
	var ico_pos: = Vector2(25, 4) if compact else Vector2(34, 4)
	var lbl_pos: = Vector2(2, 35) if compact else Vector2(4, 42)
	var lbl_sz: = Vector2(77, 18) if compact else Vector2(100, 18)
	var font_sz: = 10 if compact else 11
	for i in range(roster.size()):
		var z: Dictionary = roster[i] as Dictionary
		var is_b: = bool(z.get("is_boss", false))
		var cell: = Panel.new()
		cell.custom_minimum_size = cell_sz
		var info: Array[String] = [str(z.get("name", ""))]
		for key in ["rank_label", "trait_tag"]:
			var detail := str(z.get(key, ""))
			if detail != "" and detail not in info:
				info.append(detail)
		cell.tooltip_text = " · ".join(info)
		cell.add_theme_stylebox_override("panel", _chip_style(
			Color(0.24, 0.1, 0.1, 0.72) if is_b else Color(0.13, 0.14, 0.11, 0.68), 
			Color(0.92, 0.36, 0.32, 0.72) if is_b else Color(0.38, 0.34, 0.24, 0.45), 6
		))
		var disc: = Panel.new()
		disc.position = disc_pos;disc.size = disc_sz;disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_theme_stylebox_override("panel", _chip_style(Color(0.88, 0.84, 0.72, 0.18), Color(0.88, 0.84, 0.72, 0.25), 16 if compact else 20))
		cell.add_child(disc)
		var icon: = TextureRect.new()
		icon.position = ico_pos;icon.size = ico_sz;icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var p_path: = str(z.get("portrait_path", ""))
		icon.texture = VisualAssets.get_texture(p_path) if (is_b and p_path != "") else (VisualAssets.get_boss_portrait(str(z["id"])) if is_b else VisualAssets.get_zombie_portrait(str(z["id"])))
		icon.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(str(z["id"]), false, false)
		cell.add_child(icon)

		var lbl: = Label.new()
		lbl.text = str(z["name"]);lbl.position = lbl_pos;lbl.size = lbl_sz
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", font_sz)
		lbl.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
		cell.add_child(lbl)
		grid.add_child(cell)


static func _add_chip(parent: Control, txt: String, col: Color, tip: String) -> void :
	var pc: = PanelContainer.new()
	pc.tooltip_text = tip
	var sb: = _chip_style(Color(col.r * 0.28, col.g * 0.26, col.b * 0.24, 0.78), Color(col.r, col.g, col.b, 0.55), 10)
	sb.content_margin_left = 8.0;sb.content_margin_right = 8.0
	sb.content_margin_top = 3.0;sb.content_margin_bottom = 3.0
	pc.add_theme_stylebox_override("panel", sb)
	var l: = Label.new()
	l.text = txt;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(12, 14, 16))
	l.add_theme_color_override("font_color", col.lightened(0.55))
	pc.add_child(l)
	parent.add_child(pc)


static func _chip_style(bg: Color, border: Color, rad: int) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new();sb.bg_color = bg;sb.border_color = border
	sb.set_border_width_all(1);sb.set_corner_radius_all(rad)
	return sb


static func _clear(node: Node) -> void :
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
