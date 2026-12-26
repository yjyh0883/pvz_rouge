extends RefCounted
class_name BrainMedalHelper


const DIFF_ORDER: Array[String] = ["casual", "normal", "hard", "nightmare"]


static func get_diff_rank(diff_id: String) -> int:
	return DIFF_ORDER.find(diff_id)


static func get_medal_path(diff_id: String) -> String:
	if get_diff_rank(diff_id) < 0:
		return ""
	return "res://assets/ui/medals/medal_%s.png" % diff_id


static func get_medal_meta(diff_id: String) -> Dictionary:
	match diff_id:
		"casual":
			return {
				"title": "双叶嫩芽木章", "seal": "休闲通关",
				"color": Color(0.32, 0.77, 0.41, 1.0),
				"seal_ink": Color(0.18, 0.46, 0.22, 0.92),
				"seal_bg": Color(0.86, 0.95, 0.84, 0.84),
			}
		"normal":
			return {
				"title": "白银向日葵章", "seal": "标准通关",
				"color": Color(0.50, 0.70, 0.84, 1.0),
				"seal_ink": Color(0.20, 0.36, 0.52, 0.92),
				"seal_bg": Color(0.86, 0.91, 0.96, 0.86),
			}
		"hard":
			return {
				"title": "璀璨金葵花章", "seal": "困难制霸",
				"color": Color(1.0, 0.72, 0.20, 1.0),
				"seal_ink": Color(0.68, 0.35, 0.04, 0.95),
				"seal_bg": Color(0.99, 0.92, 0.72, 0.88),
			}
		"nightmare":
			return {
				"title": "紫金红眼冠章", "seal": "噩梦征服",
				"color": Color(0.85, 0.26, 0.26, 1.0),
				"seal_ink": Color(0.64, 0.11, 0.16, 0.96),
				"seal_bg": Color(0.96, 0.84, 0.86, 0.88),
			}
	return {}


static func get_effective_diff_medal(brain_id: String, diff_id: String) -> String:
	var highest: = BrainTraitUiCatalog.get_highest_cleared_diff(brain_id)
	var h_rank: = get_diff_rank(highest)
	var d_rank: = get_diff_rank(diff_id)
	if h_rank >= 0 and d_rank >= 0 and d_rank <= h_rank:
		return highest
	return ""


static func get_progress_summary() -> Dictionary:
	var traits: = BrainTraitCatalog.get_all_traits()
	var total: = traits.size()
	var cleared: = 0
	var gold_plus: = 0
	for trait_d in traits:
		var bid: = str((trait_d as Dictionary).get("id", ""))
		var highest: = BrainTraitUiCatalog.get_highest_cleared_diff(bid)
		var rank: = get_diff_rank(highest)
		if rank >= 0:
			cleared += 1
		if rank >= 2:
			gold_plus += 1
	return {"total": total, "cleared": cleared, "gold_plus": gold_plus}


static func _make_progress_label(lbl_name: String, col: Color) -> Label:
	var lbl: = Label.new()
	lbl.name = lbl_name
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 17))
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02))
	lbl.add_theme_constant_override("outline_size", 2)
	return lbl


static func build_progress_bar(parent: Control) -> PanelContainer:
	var wrap: PanelContainer = PanelContainer.new()
	wrap.name = "BrainProgressBar"
	wrap.position = Vector2(0.0, 2.0)
	wrap.size = Vector2(316.0, 36.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.29, 0.17, 0.07, 0.96), Color(0.60, 0.39, 0.19, 1.0), 2, 8)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 4; sb.content_margin_bottom = 4
	wrap.add_theme_stylebox_override("panel", sb)

	var bar: = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(bar)

	var g1: = HBoxContainer.new(); g1.add_theme_constant_override("separation", 6)
	g1.alignment = BoxContainer.ALIGNMENT_CENTER; g1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g1.add_child(VisualAssets.make_icon("res://assets/ui/icon_trophy.png", 20.0))
	g1.add_child(_make_progress_label("ClearedLabel", Color(1.0, 0.96, 0.80)))
	bar.add_child(g1)

	var g2: = HBoxContainer.new(); g2.add_theme_constant_override("separation", 6)
	g2.alignment = BoxContainer.ALIGNMENT_CENTER; g2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g2.add_child(VisualAssets.make_icon(get_medal_path("hard"), 22.0))
	g2.add_child(_make_progress_label("GoldLabel", Color(1.0, 0.86, 0.34)))
	bar.add_child(g2)

	refresh_progress_bar(wrap)
	parent.add_child(wrap)
	return wrap


static func refresh_progress_bar(bar: Control) -> void:
	if bar == null:
		return
	var summary: = get_progress_summary()
	var c_lbl: = bar.find_child("ClearedLabel", true, false) as Label
	if c_lbl != null:
		c_lbl.text = "已通 %d/%d" % [int(summary["cleared"]), int(summary["total"])]
		c_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 17))
	var g_lbl: = bar.find_child("GoldLabel", true, false) as Label
	if g_lbl != null:
		g_lbl.text = "金葵花+ %d/%d" % [int(summary["gold_plus"]), int(summary["total"])]
		g_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 17))


static func build_card_medal_slot(clear_diff: String) -> Control:
	var slot: = Control.new()
	slot.name = "StampSlot"
	slot.position = Vector2(208.0, 21.0)
	slot.size = Vector2(48.0, 46.0)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if clear_diff != "":
		var ico: = TextureRect.new()
		ico.name = "MedalIcon"
		ico.set_anchors_preset(Control.PRESET_FULL_RECT)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex: = VisualAssets.get_texture(get_medal_path(clear_diff))
		if tex == null:
			tex = VisualAssets.get_texture("res://assets/ui/icon_trophy.png")
		ico.texture = tex
		slot.add_child(ico)
	else:
		var groove: = Panel.new()
		groove.name = "EmptyGroove"
		groove.position = Vector2(3.0, 2.0)
		groove.size = Vector2(42.0, 42.0)
		groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
		groove.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.20, 0.12, 0.06, 0.78), Color(0.84, 0.74, 0.56, 0.62), 2, 21))
		var wm: = TextureRect.new()
		wm.name = "GrooveWatermark"
		wm.position = Vector2(5.0, 5.0); wm.size = Vector2(32.0, 32.0)
		wm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; wm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wm.texture = VisualAssets.get_texture(get_medal_path("normal"))
		wm.modulate = Color(0.86, 0.80, 0.70, 0.30)
		groove.add_child(wm)
		slot.add_child(groove)
	return slot


static func update_card_empty_groove(btn: Button, is_sel: bool) -> void:
	var groove: = btn.get_node_or_null("StampSlot/EmptyGroove") as Panel
	if groove == null:
		return
	var bg: = Color(0.88, 0.80, 0.64, 0.92) if is_sel else Color(0.20, 0.12, 0.06, 0.78)
	var bd: = Color(0.56, 0.42, 0.22, 0.78) if is_sel else Color(0.84, 0.74, 0.56, 0.62)
	groove.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(bg, bd, 2, 21))
	var wm: = groove.get_node_or_null("GrooveWatermark") as TextureRect
	if wm != null:
		wm.modulate = Color(0.52, 0.40, 0.26, 0.36) if is_sel else Color(0.86, 0.80, 0.70, 0.30)


static func _ensure_corner_strip(btn: Button) -> Panel:
	var corner: = btn.get_node_or_null("ClearedCorner") as Panel
	if corner != null:
		return corner
	corner = Panel.new()
	corner.name = "ClearedCorner"
	corner.anchor_left = 1.0
	corner.anchor_right = 1.0
	corner.offset_left = -16.0
	corner.offset_right = -3.0
	corner.offset_top = 3.0
	corner.offset_bottom = 6.0
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.visible = false
	btn.add_child(corner)
	return corner


static func apply_diff_buttons_state(diff_buttons: Dictionary, selected_diff_id: String, brain_id: String, gold_sel: Color, subtle_border: Color) -> void:
	for tier in DifficultyConfig.get_all_tiers():
		var did: = str(tier["id"])
		var b: Button = diff_buttons.get(did, null)
		if b == null:
			continue
		var sel: = (did == selected_diff_id)
		var col: Color = tier["color"]
		var d_sb: = VisualAssets.make_wood_panel_style(col.darkened(0.55) if sel else Color(0.14, 0.11, 0.07, 0.92), gold_sel if sel else subtle_border)
		d_sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, d_sb)
		b.add_theme_color_override("font_color", gold_sel if sel else col)

		var eff_diff: = get_effective_diff_medal(brain_id, did)
		var corner: = _ensure_corner_strip(b)
		if eff_diff != "":
			var meta: = get_medal_meta(eff_diff)
			VisualAssets.apply_button_icon(b, get_medal_path(eff_diff), 20)
			b.add_theme_constant_override("h_separation", 4)
			var c_col: Color = meta.get("color", gold_sel) as Color
			corner.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(c_col, c_col, 0, 2))
			corner.visible = true
			b.tooltip_text = "%s · %s" % [str(tier["name"]), str(meta.get("seal", ""))]
		else:
			b.icon = null
			corner.visible = false
			b.tooltip_text = str(tier["desc"])


static func attach_parchment_seal(detail_panel: Panel, brain_id: String) -> void:
	var clear_diff: = BrainTraitUiCatalog.get_highest_cleared_diff(brain_id)
	if clear_diff == "":
		return
	var meta: = get_medal_meta(clear_diff)
	if meta.is_empty():
		return
	var seal_ink: Color = meta["seal_ink"] as Color
	var seal_bg: Color = meta["seal_bg"] as Color

	var seal: = PanelContainer.new()
	seal.name = "HonorSeal"
	seal.position = Vector2(maxf(20.0, detail_panel.size.x - 172.0), 14.0)
	seal.custom_minimum_size = Vector2(154.0, 38.0)
	seal.pivot_offset = Vector2(77.0, 19.0)
	seal.rotation = deg_to_rad(-6.5)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.z_index = 4
	var sb: = PvzSeedPacketHelper.make_frame_style(seal_bg, seal_ink, 2, 6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	seal.add_theme_stylebox_override("panel", sb)

	var row: = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(VisualAssets.make_icon(get_medal_path(clear_diff), 24.0))
	row.add_child(PvzSeedPacketHelper.make_ink_lbl(str(meta["seal"]), FontStyles.sz(15, 16), seal_ink))
	seal.add_child(row)
	detail_panel.add_child(seal)
