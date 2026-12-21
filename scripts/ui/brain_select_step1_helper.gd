extends RefCounted
class_name BrainSelectStep1Helper



const INK_DARK: = Color(0.23, 0.14, 0.07, 1.0)
const INK_MUTED: = Color(0.42, 0.3, 0.18, 1.0)
const CARD_SZ: = Vector2(236.0, 74.0)
const SEL_BG: = Color(0.95, 0.89, 0.75, 0.99)
const SEL_BORDER: = Color(0.96, 0.72, 0.14, 1.0)
const UNSEL_BG: = Color(0.15, 0.11, 0.06, 0.94)
const UNSEL_BORDER: = Color(0.48, 0.34, 0.18, 0.78)

static var _italic_font: Font = null


static func _get_italic_font() -> Font:
	if _italic_font == null:
		var base: = PvzSeedPacketHelper.get_clean_font()
		if base != null:
			var fv: = FontVariation.new()
			fv.base_font = base
			fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(-0.16, 1.0), Vector2.ZERO)
			_italic_font = fv
	return _italic_font


static func _short_name(raw_name: String) -> String:
	return raw_name.replace("大脑", "").strip_edges()


static func build_emblem(bid: String, plant_id: String, box_sz: float) -> Control:
	var holder: = Control.new()
	holder.size = Vector2(box_sz, box_sz)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if BrainTraitUiCatalog.has_custom_icon(bid):
		var em: = TextureRect.new()
		em.set_anchors_preset(Control.PRESET_FULL_RECT)
		em.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		em.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		em.mouse_filter = Control.MOUSE_FILTER_IGNORE
		em.texture = VisualAssets.get_texture(BrainTraitUiCatalog.get_icon_path(bid))
		holder.add_child(em)
		return holder


	var meta: = BrainTraitUiCatalog.get_ui_meta(bid)
	var bg_col: Color = meta.get("badge_bg", Color(0.28, 0.18, 0.34, 0.96)) as Color
	var rim_col: Color = meta.get("badge_rim", Color(0.86, 0.78, 0.56, 1.0)) as Color
	var dish: = Panel.new()
	dish.set_anchors_preset(Control.PRESET_FULL_RECT)
	dish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dish.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(bg_col, rim_col, 2, int(box_sz * 0.5)))
	holder.add_child(dish)

	var brain_bg: = TextureRect.new()
	var b_sz: = box_sz * 0.54
	brain_bg.position = Vector2(box_sz * 0.12, box_sz * 0.08)
	brain_bg.size = Vector2(b_sz, b_sz)
	brain_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brain_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brain_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain_bg.modulate = Color(1.0, 0.92, 0.96, 0.32)
	brain_bg.texture = VisualAssets.get_texture("res://assets/ui/icon_brain.png")
	holder.add_child(brain_bg)

	var p_wrap: = Panel.new()
	var w_sz: = roundf(box_sz * 0.62)
	p_wrap.position = Vector2(box_sz - w_sz - 2.0, box_sz - w_sz - 2.0)
	p_wrap.size = Vector2(w_sz, w_sz)
	p_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_wrap.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.96, 0.92, 0.8, 0.94), rim_col, 1, int(w_sz * 0.5)))
	var p_ico: = TextureRect.new()
	var pad: = 3.0
	p_ico.position = Vector2(pad, pad);p_ico.size = Vector2(w_sz - pad * 2.0, w_sz - pad * 2.0)
	p_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_ico.texture = VisualAssets.get_plant_portrait(plant_id)
	p_wrap.add_child(p_ico)
	holder.add_child(p_wrap)
	return holder


static func build_brain_card(trait_d: Dictionary, on_pick: Callable) -> Dictionary:
	var bid: = str(trait_d["id"])
	var meta: = BrainTraitUiCatalog.get_ui_meta(bid)
	var btn: = Button.new()
	btn.custom_minimum_size = CARD_SZ;btn.size = CARD_SZ;btn.flat = false
	btn.focus_mode = Control.FOCUS_NONE;btn.clip_contents = false
	btn.pivot_offset = CARD_SZ * 0.5
	btn.tooltip_text = "%s\n%s" % [str(trait_d["name"]), str(meta.get("flavor", trait_d.get("summary", "")))]

	var emb: = build_emblem(bid, str(trait_d["icon_plant_id"]), 54.0)
	emb.position = Vector2(10, 10)
	btn.add_child(emb)

	var title: = PvzSeedPacketHelper.make_ink_lbl(_short_name(str(trait_d["name"])), 17, Color(1.0, 0.93, 0.52))
	title.name = "BrainTitle"
	title.position = Vector2(72, 13);title.size = Vector2(114, 24)
	btn.add_child(title)

	var tag_l: = PvzSeedPacketHelper.make_ink_lbl(str(trait_d["tag"]), 13, BrainTraitUiCatalog.SUB_COLOR)
	tag_l.name = "BrainTag"
	tag_l.position = Vector2(72, 39);tag_l.size = Vector2(114, 20)
	btn.add_child(tag_l)


	var clear_diff: = BrainTraitUiCatalog.get_highest_cleared_diff(bid)
	var slot: = Panel.new()
	slot.name = "StampSlot"
	slot.position = Vector2(188, 17);slot.size = Vector2(40, 40)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if clear_diff != "":
		var m_col: = BrainTraitUiCatalog.get_diff_medal_color(clear_diff)
		slot.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(m_col.darkened(0.55), m_col, 2, 20))
		var sunf: = TextureRect.new()
		sunf.position = Vector2(4, 4);sunf.size = Vector2(32, 32)
		sunf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sunf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sunf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sunf.texture = VisualAssets.get_plant_portrait("sunflower")
		slot.add_child(sunf)
	else:
		slot.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.92, 0.84, 0.64, 0.1), Color(0.92, 0.84, 0.64, 0.24), 1, 20))
		var wm: = PvzSeedPacketHelper.make_ink_lbl(str(meta.get("role", "")), 12, Color(0.92, 0.84, 0.64, 0.42), HORIZONTAL_ALIGNMENT_CENTER)
		wm.name = "RoleWatermark"
		wm.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot.add_child(wm)
	btn.add_child(slot)

	var chk: = Panel.new()
	chk.name = "SelectedCheck"
	chk.position = Vector2(CARD_SZ.x - 16.0, -6.0);chk.size = Vector2(22, 22)
	chk.mouse_filter = Control.MOUSE_FILTER_IGNORE;chk.visible = false;chk.z_index = 6
	chk.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.18, 0.64, 0.2, 0.98), Color(0.98, 0.92, 0.56, 1.0), 2, 11))
	var ck_l: = PvzSeedPacketHelper.make_ink_lbl("✓", 13, Color(1.0, 0.99, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	ck_l.set_anchors_preset(Control.PRESET_FULL_RECT);chk.add_child(ck_l)
	btn.add_child(chk)

	btn.pressed.connect(on_pick.bind(bid))
	return {"btn": btn, "accent": trait_d["accent"] as Color, "cleared": clear_diff != ""}


static func apply_card_state(entry: Dictionary, is_sel: bool) -> void :
	var btn: = entry.get("btn") as Button
	if btn == null:
		return
	var n_sb: = VisualAssets.make_wood_panel_style(SEL_BG if is_sel else UNSEL_BG, SEL_BORDER if is_sel else UNSEL_BORDER)
	n_sb.set_border_width_all(3 if is_sel else 1)
	var h_sb: = VisualAssets.make_wood_panel_style(Color(0.96, 0.91, 0.78, 0.99) if is_sel else Color(0.24, 0.17, 0.09, 0.98), SEL_BORDER)
	h_sb.set_border_width_all(3 if is_sel else 2)
	btn.add_theme_stylebox_override("normal", n_sb)
	for st in ["hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, h_sb)
	btn.scale = Vector2(1.04, 1.04) if is_sel else Vector2.ONE
	btn.z_index = 5 if is_sel else 0
	var title: = btn.get_node_or_null("BrainTitle") as Label
	if title != null:
		title.add_theme_color_override("font_color", INK_DARK if is_sel else Color(1.0, 0.93, 0.52))
	var tag_l: = btn.get_node_or_null("BrainTag") as Label
	if tag_l != null:
		tag_l.add_theme_color_override("font_color", Color(0.45, 0.31, 0.16) if is_sel else BrainTraitUiCatalog.SUB_COLOR)
	var wm: = btn.get_node_or_null("StampSlot/RoleWatermark") as Label
	if wm != null:
		wm.add_theme_color_override("font_color", Color(0.38, 0.26, 0.14, 0.45) if is_sel else Color(0.92, 0.84, 0.64, 0.42))
	var chk: = btn.get_node_or_null("SelectedCheck") as Control
	if chk != null:
		chk.visible = is_sel


static func render_detail(detail_panel: Panel, brain_id: String, diff_id: String, dr: Node) -> void :
	for c in detail_panel.get_children():
		detail_panel.remove_child(c);c.queue_free()
	detail_panel.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	var t: = BrainTraitCatalog.get_trait(brain_id)
	if t.is_empty():
		return
	var meta: = BrainTraitUiCatalog.get_ui_meta(brain_id)

	var emb: = build_emblem(brain_id, str(t["icon_plant_id"]), 62.0)
	emb.position = Vector2(22, 16)
	detail_panel.add_child(emb)

	var hdr_row: = HBoxContainer.new()
	hdr_row.position = Vector2(98, 16);hdr_row.size = Vector2(674, 30)
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_row.add_child(PvzSeedPacketHelper.make_ink_lbl(_short_name(str(t["name"])), 24, INK_DARK))
	var tag_pill: = PanelContainer.new();tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_sb: = PvzSeedPacketHelper.make_frame_style(Color(0.9, 0.82, 0.64, 0.96), Color(0.62, 0.48, 0.28, 0.9), 1, 7)
	t_sb.content_margin_left = 8;t_sb.content_margin_right = 8;t_sb.content_margin_top = 2;t_sb.content_margin_bottom = 2
	tag_pill.add_theme_stylebox_override("panel", t_sb)
	tag_pill.add_child(PvzSeedPacketHelper.make_ink_lbl(str(t["tag"]), 13, Color(0.36, 0.22, 0.08)))
	hdr_row.add_child(tag_pill)
	detail_panel.add_child(hdr_row)

	var fl: = PvzSeedPacketHelper.make_ink_lbl("“%s”" % str(meta.get("flavor", t.get("summary", ""))), 13, INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, false)
	var it_f: = _get_italic_font()
	if it_f != null:
		fl.add_theme_font_override("font", it_f)
	fl.position = Vector2(98, 49);fl.size = Vector2(674, 24)
	detail_panel.add_child(fl)

	var hline: = ColorRect.new();hline.position = Vector2(24, 84);hline.size = Vector2(748, 1)
	hline.color = Color(0.76, 0.66, 0.5, 0.75);hline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_panel.add_child(hline)


	var flow: = HFlowContainer.new()
	flow.position = Vector2(24, 94);flow.size = Vector2(748, 36)
	flow.add_theme_constant_override("h_separation", 8);flow.add_theme_constant_override("v_separation", 6)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pill_v in (meta.get("pills", []) as Array):
		var p_d: = pill_v as Dictionary
		var pos: = bool(p_d.get("pos", true))
		var chip: = PanelContainer.new();chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c_bg: = Color(0.84, 0.92, 0.77, 0.98) if pos else Color(0.96, 0.84, 0.79, 0.98)
		var c_bd: = Color(0.4, 0.62, 0.28, 0.9) if pos else Color(0.76, 0.36, 0.28, 0.9)
		var c_tx: = Color(0.12, 0.31, 0.08) if pos else Color(0.46, 0.12, 0.08)
		var sb: = PvzSeedPacketHelper.make_frame_style(c_bg, c_bd, 1, 8)
		sb.content_margin_left = 9;sb.content_margin_right = 9;sb.content_margin_top = 3;sb.content_margin_bottom = 3
		chip.add_theme_stylebox_override("panel", sb)
		chip.add_child(PvzSeedPacketHelper.make_ink_lbl(("● " if pos else "▼ ") + str(p_d.get("t", "")), 12, c_tx))
		flow.add_child(chip)
	detail_panel.add_child(flow)


	var mech_vb: = VBoxContainer.new()
	mech_vb.position = Vector2(24, 134);mech_vb.size = Vector2(748, 108)
	mech_vb.add_theme_constant_override("separation", 6)
	mech_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clean_f: = PvzSeedPacketHelper.get_clean_font()
	for mv in (meta.get("mechanics", []) as Array):
		var md: = mv as Dictionary
		var rtl: = RichTextLabel.new()
		rtl.bbcode_enabled = true;rtl.fit_content = true;rtl.scroll_active = false
		rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if clean_f != null:
			rtl.add_theme_font_override("normal_font", clean_f)
			rtl.add_theme_font_override("bold_font", clean_f)
		rtl.add_theme_font_size_override("normal_font_size", 13)
		rtl.add_theme_font_size_override("bold_font_size", 13)
		rtl.add_theme_color_override("default_color", INK_DARK)
		rtl.add_theme_constant_override("outline_size", 0)
		var body_hl: = str(md.get("body", "")).replace("[b]", "[color=#8B3A0A][b]").replace("[/b]", "[/b][/color]")
		rtl.text = "[color=#215C18][b]● %s：[/b][/color]%s" % [str(md.get("lead", "")), body_hl]
		mech_vb.add_child(rtl)
	detail_panel.add_child(mech_vb)


	var div: = ColorRect.new();div.position = Vector2(790, 20);div.size = Vector2(2, 214)
	div.color = Color(0.72, 0.62, 0.46, 0.85);div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_panel.add_child(div)


	var rec_hdr: = PvzSeedPacketHelper.make_ink_lbl("推荐起手种子", 16, INK_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	rec_hdr.position = Vector2(812, 16);rec_hdr.size = Vector2(388, 26)
	detail_panel.add_child(rec_hdr)

	var recs: Array = t.get("recommended", []) as Array
	var show_n: = mini(recs.size(), 4)
	var gap: = 22.0 if show_n <= 3 else 10.0
	var row_w: = float(show_n) * 90.0 + float(maxi(0, show_n - 1)) * gap
	var rec_row: = HBoxContainer.new()
	rec_row.position = Vector2(812.0 + (388.0 - row_w) * 0.5, 54.0)
	rec_row.size = Vector2(row_w, 128.0)
	rec_row.add_theme_constant_override("separation", int(gap))
	detail_panel.add_child(rec_row)

	var total_cost: = 0
	for i in range(show_n):
		var rpid: = str(recs[i])
		var pd: PlantData = dr.call("get_plant", rpid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
		if pd != null:
			total_cost += StarterShopService.get_plant_starter_price(pd)
		rec_row.add_child(PvzSeedPacketHelper.build_recommended_vertical_packet(rpid, dr, BrainDraftRenderer.show_packet_popup.bind(detail_panel, rpid, dr)))

	var budget: = StarterShopService.get_starter_budget(brain_id, diff_id)
	var note: = PvzSeedPacketHelper.make_ink_lbl(
		"合计 %d/%dG · 点「快速出战」直接携此卡组开局，或点「下一步」自由换卡" % [total_cost, budget], 
		12, INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true
	)
	note.position = Vector2(810, 194);note.size = Vector2(392, 46)
	detail_panel.add_child(note)
