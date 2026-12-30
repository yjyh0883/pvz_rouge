extends RefCounted
class_name MapEventStyleHelper

## 路线图事件弹窗（如疯狂戴夫的培养舱）的 PvZ1 暖木羊皮纸样式、只读查看卡组与三栏选项卡助手

const DAVE_PORTRAIT_PATH := "res://assets/pvz/ui/dave.png"
const INK_DARK := FontStyles.INK_PARCHMENT_PRIMARY
const INK_MUTED := FontStyles.INK_PARCHMENT_MUTED


static func apply_event_panel_theme(panel: Panel, title_lbl: Label, desc_lbl: Label, gold_lbl: Label, result_lbl: Label, lv_title: Label) -> void:
	var sb := Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, Pvz1UiStyle.WOOD_RIM, 14)
	sb.set_border_width_all(4)
	sb.border_width_bottom = 7
	sb.shadow_color = Color(0, 0, 0, 0.62)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", sb)

	var well := panel.get_node_or_null("EventParchmentWell") as Panel
	if well == null:
		well = Panel.new()
		well.name = "EventParchmentWell"
		well.position = Vector2(16, 108)
		well.size = Vector2(768, 428)
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel(Pvz1UiStyle.PAPER_BG, Pvz1UiStyle.PAPER_RIM, 10))
		panel.add_child(well)
		panel.move_child(well, 0)

	if title_lbl != null:
		title_lbl.add_theme_color_override("font_color", Pvz1UiStyle.GOLD_TEXT)
		title_lbl.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)
		title_lbl.add_theme_constant_override("outline_size", 3)
		FontStyles.apply_title(title_lbl)
	if desc_lbl != null:
		desc_lbl.visible = false
		FontStyles.apply_clean_ink(desc_lbl, INK_DARK, -1, false)
	if gold_lbl != null:
		var old_pill := panel.get_node_or_null("GoldBadgePanel") as CanvasItem
		if old_pill != null:
			old_pill.visible = false
		gold_lbl.visible = false
	if result_lbl != null:
		FontStyles.apply_clean_ink(result_lbl, Pvz1UiStyle.INK_DARK, -1, false)
		result_lbl.add_theme_constant_override("line_spacing", 8)
	if lv_title != null:
		FontStyles.apply_clean_ink(lv_title, Color(0.30, 0.12, 0.02), -1, true)


static func hide_outcome_card(panel: Panel) -> void:
	if panel == null:
		return
	var card := panel.get_node_or_null("OutcomeCardPanel") as CanvasItem
	if card != null:
		card.visible = false


static func sync_outcome_card(panel: Panel, result_scroll: ScrollContainer, result_lbl: Label, has_up: bool, _event_title: String = "") -> void:
	if panel == null or result_scroll == null or result_lbl == null:
		return
	var card := panel.get_node_or_null("OutcomeCardPanel") as Panel
	if card == null:
		card = Panel.new()
		card.name = "OutcomeCardPanel"
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c_sb := Pvz1UiStyle.make_paper_card(Color(0.28, 0.54, 0.20, 1.0), 0, 0, Pvz1UiStyle.CARD_BG)
		c_sb.set_border_width_all(3)
		c_sb.border_width_bottom = 5
		c_sb.set_corner_radius_all(12)
		card.add_theme_stylebox_override("panel", c_sb)
		var pill := Panel.new()
		pill.name = "OutcomeBadgePill"
		pill.position = Vector2(251, 18)
		pill.size = Vector2(210, 36)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.14, 0.44, 0.14, 0.98), Color(0.64, 0.94, 0.52, 1.0), 10, 0, 0))
		var pl := Pvz1UiStyle.make_wood_label("✓ 探索收获", 16, 18, Color(1.0, 0.99, 0.92), true, false, HORIZONTAL_ALIGNMENT_CENTER)
		pl.name = "BadgeLbl"
		pl.set_anchors_preset(Control.PRESET_FULL_RECT)
		pill.add_child(pl)
		card.add_child(pill)
		panel.add_child(card)
		var idx := result_scroll.get_index()
		if idx >= 0:
			panel.move_child(card, idx)
	card.visible = result_lbl.visible
	var badge := card.get_node_or_null("OutcomeBadgePill") as Panel
	if badge != null:
		badge.visible = not has_up
		var bl := badge.get_node_or_null("BadgeLbl") as Label
		if bl != null:
			bl.text = "✓ 刻录完成" if ("刻录" in result_lbl.text) else "✓ 探索收获"
	if has_up:
		card.position = Vector2(34, 120)
		card.size = Vector2(732, 108)
		result_scroll.position = Vector2(50, 128)
		result_scroll.size = Vector2(700, 92)
		result_lbl.custom_minimum_size = Vector2.ZERO
		result_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		result_lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 19, 21))
		result_lbl.add_theme_constant_override("line_spacing", 4)
	else:
		card.position = Vector2(44, 162)
		card.size = Vector2(712, 246)
		result_scroll.position = Vector2(68, 224)
		result_scroll.size = Vector2(664, 166)
		result_lbl.custom_minimum_size = Vector2(0, 152)
		result_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		result_lbl.add_theme_font_size_override("font_size", FontStyles.sz(21, 22, 25))
		result_lbl.add_theme_constant_override("line_spacing", 8)
	FontStyles.apply_clean_ink(result_lbl, Pvz1UiStyle.INK_DARK, -1, false)


static func get_choice_desc(ch: Dictionary) -> String:
	if bool(ch.get("tiered_cost", false)):
		return "分阶费用：[1→2阶 35G] · [2→3阶 60G] · [3→4阶 95G]  指定 1 张未满阶植物 +1 阶"
	return str(ch.get("effect_desc", ""))


static func set_header_title(title_lbl: Label, txt: String, is_desc: bool) -> void:
	if title_lbl == null:
		return
	title_lbl.text = txt
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.position = Vector2(108, 14 if is_desc else 18)
	title_lbl.size = Vector2(668, 82 if is_desc else 72)
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(17 if is_desc else 26, 19 if is_desc else 28, 21 if is_desc else 30))
	if is_desc:
		FontStyles.apply_body(title_lbl)
		title_lbl.add_theme_color_override("font_color", Pvz1UiStyle.WOOD_LIGHT_TEXT)
		title_lbl.add_theme_constant_override("outline_size", 2)
	else:
		FontStyles.apply_title(title_lbl)
		title_lbl.add_theme_color_override("font_color", Pvz1UiStyle.GOLD_TEXT)
		title_lbl.add_theme_constant_override("outline_size", 3)
	title_lbl.add_theme_color_override("font_outline_color", Pvz1UiStyle.WOOD_OUTLINE)


static func ensure_dave_and_deck_btn(panel: Panel, overlay: Control) -> void:
	if panel == null or overlay == null:
		return
	var dave := overlay.get_node_or_null("DavePeekPortrait") as TextureRect
	if dave == null:
		dave = TextureRect.new()
		dave.name = "DavePeekPortrait"
		dave.position = Vector2(56, 372)
		dave.size = Vector2(176, 224)
		dave.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dave.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dave.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dave.texture = VisualAssets.get_texture(DAVE_PORTRAIT_PATH)
		overlay.add_child(dave)
	else:
		dave.position = Vector2(56, 372)
		dave.size = Vector2(176, 224)
	var old_btn := panel.get_node_or_null("ViewDeckButton") as CanvasItem
	if old_btn != null:
		old_btn.visible = false


static func open_readonly_deck_popup(host: Control) -> void:
	if host == null:
		return
	var old := host.get_node_or_null("EventDeckPreview")
	if old != null:
		old.queue_free()
		return
	Sfx.play("ui_click", 0.04)
	var root := Control.new()
	root.name = "EventDeckPreview"
	root.z_index = 40
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)
	var use_fixed_sz: bool = root.size.x < 10.0 or root.size.y < 10.0
	if use_fixed_sz and host.size.x < 10.0:
		root.size = host.get_viewport_rect().size if host.get_viewport() != null else Vector2(1280.0, 720.0)
	else:
		root.set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := Button.new()
	if use_fixed_sz and host.size.x < 10.0:
		dim.size = root.size
	else:
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.flat = true
	var dsb := StyleBoxFlat.new(); dsb.bg_color = Color(0, 0, 0, 0.58)
	for st: String in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dsb)
	dim.pressed.connect(func() -> void: root.queue_free())
	root.add_child(dim)

	var box := Panel.new()
	box.position = Vector2(300, 170)
	box.size = Vector2(680, 380)
	box.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	root.add_child(box)

	var hdr := PvzSeedPacketHelper.make_ink_lbl("当前植物库（只读）· 共 %d 张" % RunData.deck.size(), FontStyles.sz(20, 22), INK_DARK, HORIZONTAL_ALIGNMENT_LEFT, false, true)
	hdr.position = Vector2(20, 14); hdr.size = Vector2(560, 32); box.add_child(hdr)

	Pvz1UiStyle.make_close_button(box, Vector2(624, 10), func() -> void: root.queue_free(), 44.0)
	Pvz1UiStyle.mark_dismissible_modal(root)

	var sc := ScrollContainer.new()
	sc.position = Vector2(18, 56); sc.size = Vector2(644, 304)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	TouchScrollGestureController.attach(sc)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	for i in range(RunData.deck.size()):
		var sl := PlantGrowthService.normalize_slot(RunData.deck[i])
		var pid := str(sl["plant_id"])
		var tier := int(sl["star"])
		var exp := int(sl["exp"])
		var pd := DataRegistry.get_plant(pid)
		var tc := StatPipeline.get_star_color(tier)
		var card := Panel.new()
		card.custom_minimum_size = Vector2(116, 128)
		card.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.98, 0.95, 0.86), tc, 2, 8))
		card.add_child(Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(6, 6), Vector2(104, 70)))
		var ico := TextureRect.new()
		ico.position = Vector2(18, 8); ico.size = Vector2(80, 66)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_plant_portrait(pid); card.add_child(ico)
		var nl := PvzSeedPacketHelper.make_ink_lbl(pd.plant_name if pd else pid, FontStyles.sz(13, 15, 16), INK_DARK, HORIZONTAL_ALIGNMENT_CENTER, false, true)
		nl.position = Vector2(4, 78); nl.size = Vector2(108, 22); nl.clip_text = true; card.add_child(nl)
		var tl := PvzSeedPacketHelper.make_ink_lbl("%d阶 · %s" % [tier, PlantGrowthService.format_exp_text(tier, exp, pid).replace("EXP ", "")], FontStyles.sz(13, 15, 16), INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tl.position = Vector2(4, 100); tl.size = Vector2(108, 22); card.add_child(tl)
		grid.add_child(card)


static func build_choice_card(ch: Dictionary, can_pay: bool, is_dis: bool, compact: bool, on_pick: Callable) -> Button:
	var btn := Button.new()
	var card_h: float = 90.0 if compact else 98.0
	btn.custom_minimum_size = Vector2(718, card_h)
	btn.flat = false
	btn.disabled = (not can_pay) or is_dis
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (can_pay and not is_dis) else Control.CURSOR_ARROW
	var n_sb := PvzSeedPacketHelper.make_frame_style(Pvz1UiStyle.CARD_BG, Color(0.46, 0.28, 0.12, 0.98), 3, 10)
	n_sb.border_width_bottom = 5
	var h_sb := n_sb.duplicate() as StyleBoxFlat; h_sb.border_color = Color(0.95, 0.72, 0.16); h_sb.bg_color = Color(1.0, 0.98, 0.92)
	var d_sb := PvzSeedPacketHelper.make_frame_style(Color(0.80, 0.75, 0.67, 0.94), Color(0.50, 0.44, 0.36, 0.88), 2, 10)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	VisualAssets.add_hover_pop(btn, 1.02)

	var etype := str(ch.get("effect_type", ""))
	var ico_path := "res://assets/ui/icon_upgrade.png"
	if etype in ["upgrade_plant_tier_pick", "grant_plant_exp_pick"]:
		ico_path = "res://assets/ui/icon_upgrade.png"
	elif "gold" in etype or "coin" in etype:
		ico_path = "res://assets/ui/coin_gold.png"
	elif "sun" in etype:
		ico_path = "res://assets/effects/sun/frame_00.png"
	elif "item" in etype:
		ico_path = "res://assets/ui/icon_gift.png"

	var ico_bg := Pvz1UiStyle.make_sky_lawn_backdrop(Vector2(14, roundf((card_h - 64.0) * 0.5)), Vector2(64, 64))
	var ico := VisualAssets.make_icon(ico_path, 48.0)
	ico.position = Vector2(8, 8); ico_bg.add_child(ico); btn.add_child(ico_bg)

	var tag_t := "【%s】%s" % [str(ch.get("risk_tag", "选择")), str(ch.get("label", ""))] if ch.has("risk_tag") else str(ch.get("label", ""))
	var t_lbl := PvzSeedPacketHelper.make_ink_lbl(tag_t, FontStyles.sz(19, 21), INK_DARK if (can_pay and not is_dis) else Color(0.44, 0.09, 0.07), HORIZONTAL_ALIGNMENT_LEFT, true, true)
	t_lbl.position = Vector2(92, 10); t_lbl.size = Vector2(604, card_h - 20.0)
	t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.add_child(t_lbl)

	btn.pressed.connect(on_pick)
	return btn
