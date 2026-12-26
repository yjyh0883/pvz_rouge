extends RefCounted
class_name MapEventStyleHelper

## 路线图事件弹窗（如疯狂戴夫的培养舱）的 PvZ1 暖木羊皮纸样式、只读查看卡组与三栏选项卡助手

const DAVE_PORTRAIT_PATH := "res://assets/pvz/ui/dave.png"
const INK_DARK := FontStyles.INK_PARCHMENT_PRIMARY
const INK_MUTED := FontStyles.INK_PARCHMENT_MUTED


static func apply_event_panel_theme(panel: Panel, title_lbl: Label, desc_lbl: Label, gold_lbl: Label, result_lbl: Label, lv_title: Label) -> void:
	var sb := PvzSeedPacketHelper.make_parchment_style()
	sb.border_color = Color(0.46, 0.27, 0.11, 1.0)
	sb.set_border_width_all(5)
	sb.border_width_bottom = 8
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.50)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5)
	panel.add_theme_stylebox_override("panel", sb)

	if title_lbl != null:
		title_lbl.add_theme_color_override("font_color", Color(0.32, 0.16, 0.04))
		title_lbl.add_theme_constant_override("outline_size", 0)
		FontStyles.apply_title(title_lbl)
	if desc_lbl != null:
		desc_lbl.add_theme_color_override("font_color", INK_MUTED)
		desc_lbl.add_theme_constant_override("outline_size", 0)
	if gold_lbl != null:
		var gold_pill := panel.get_node_or_null("GoldBadgePanel") as Panel
		if gold_pill == null:
			gold_pill = Panel.new()
			gold_pill.name = "GoldBadgePanel"
			gold_pill.position = Vector2(546, 18)
			gold_pill.size = Vector2(114, 38)
			gold_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gold_pill.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.24, 0.15, 0.06, 0.96), Color(0.95, 0.76, 0.22), 2, 8))
			var coin := VisualAssets.make_icon("res://assets/ui/coin_gold.png", 22.0)
			coin.position = Vector2(8, 8)
			gold_pill.add_child(coin)
			panel.add_child(gold_pill)
		gold_lbl.position = Vector2(576, 20)
		gold_lbl.size = Vector2(78, 34)
		gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gold_lbl.z_index = 2
	if result_lbl != null:
		result_lbl.add_theme_color_override("font_color", Color(0.12, 0.42, 0.10))
		result_lbl.add_theme_constant_override("outline_size", 0)
	if lv_title != null:
		lv_title.add_theme_color_override("font_color", Color(0.46, 0.24, 0.04))
		lv_title.add_theme_constant_override("outline_size", 0)


static func ensure_dave_and_deck_btn(panel: Panel, overlay: Control) -> void:
	if panel == null or overlay == null:
		return
	var dave := overlay.get_node_or_null("DavePeekPortrait") as TextureRect
	if dave == null:
		dave = TextureRect.new()
		dave.name = "DavePeekPortrait"
		dave.position = Vector2(36, 398)
		dave.size = Vector2(198, 250)
		dave.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dave.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dave.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dave.texture = VisualAssets.get_texture(DAVE_PORTRAIT_PATH)
		overlay.add_child(dave)
	var old_btn := panel.get_node_or_null("ViewDeckButton") as Button
	if old_btn == null:
		var btn := Button.new()
		btn.name = "ViewDeckButton"
		btn.position = Vector2(666, 18)
		btn.size = Vector2(108, 38)
		btn.text = "🎒 卡组"
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: open_readonly_deck_popup(overlay))
		panel.add_child(btn)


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
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 40
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)

	var dim := Button.new()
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

	var close_b := Button.new()
	close_b.position = Vector2(624, 10); close_b.size = Vector2(44, 40)
	close_b.text = "×"; close_b.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(close_b)
	close_b.pressed.connect(func() -> void: root.queue_free())
	box.add_child(close_b)

	var sc := ScrollContainer.new()
	sc.position = Vector2(18, 56); sc.size = Vector2(644, 304)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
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
		card.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(6, 6), Vector2(104, 70)))
		var ico := TextureRect.new()
		ico.position = Vector2(18, 8); ico.size = Vector2(80, 66)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = VisualAssets.get_plant_portrait(pid); card.add_child(ico)
		var nl := PvzSeedPacketHelper.make_ink_lbl(pd.plant_name if pd else pid, FontStyles.sz(13, 14), INK_DARK, HORIZONTAL_ALIGNMENT_CENTER, false, true)
		nl.position = Vector2(4, 78); nl.size = Vector2(108, 22); nl.clip_text = true; card.add_child(nl)
		var tl := PvzSeedPacketHelper.make_ink_lbl("%d阶 · %s" % [tier, PlantGrowthService.format_exp_text(tier, exp, pid).replace("EXP ", "")], FontStyles.sz(12, 13), INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		tl.position = Vector2(4, 100); tl.size = Vector2(108, 22); card.add_child(tl)
		grid.add_child(card)


static func build_choice_card(ch: Dictionary, can_pay: bool, is_dis: bool, compact: bool, on_pick: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(718, 102 if compact else 112)
	btn.flat = false
	btn.disabled = (not can_pay) or is_dis
	btn.focus_mode = Control.FOCUS_NONE
	var n_sb := PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.96, 0.89, 0.99), Color(0.56, 0.36, 0.16, 0.96), 2, 10)
	n_sb.border_width_bottom = 4
	var h_sb := n_sb.duplicate() as StyleBoxFlat; h_sb.border_color = Color(0.94, 0.68, 0.14); h_sb.bg_color = Color(1.0, 0.98, 0.92)
	var d_sb := PvzSeedPacketHelper.make_frame_style(Color(0.84, 0.80, 0.72, 0.92), Color(0.56, 0.50, 0.42, 0.80), 2, 10)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", h_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	VisualAssets.add_hover_pop(btn, 1.02)

	var etype := str(ch.get("effect_type", ""))
	var ico_path := "res://assets/ui/icon_upgrade.png"
	var cta_txt := "执行"
	if etype in ["upgrade_plant_tier_pick", "grant_plant_exp_pick"]:
		ico_path = "res://assets/ui/icon_upgrade.png"; cta_txt = "选择植物"
	elif "gold" in etype or "coin" in etype:
		ico_path = "res://assets/ui/coin_gold.png"; cta_txt = "立即提取"
	elif "sun" in etype:
		ico_path = "res://assets/effects/sun/frame_00.png"; cta_txt = "立即获取"
	elif "item" in etype:
		ico_path = "res://assets/ui/icon_gift.png"; cta_txt = "领取"

	var ico_bg := RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(14, 20), Vector2(64, 64))
	var ico := VisualAssets.make_icon(ico_path, 48.0)
	ico.position = Vector2(8, 8); ico_bg.add_child(ico); btn.add_child(ico_bg)

	var dis_suf := (" (%s)" % str(ch.get("disabled_reason", "不可用"))) if is_dis else ("" if can_pay else " (金币不足)")
	var tag_t := "【%s】%s%s" % [str(ch.get("risk_tag", "选择")), str(ch.get("label", "")), dis_suf] if ch.has("risk_tag") else str(ch.get("label", ""))
	if not ch.has("risk_tag") and is_dis: btn.tooltip_text = str(ch.get("disabled_reason", ""))
	var t_lbl := PvzSeedPacketHelper.make_ink_lbl(tag_t, FontStyles.sz(18, 20), INK_DARK if (can_pay and not is_dis) else Color(0.56, 0.22, 0.18), HORIZONTAL_ALIGNMENT_LEFT, true, true)
	t_lbl.position = Vector2(92, 10); t_lbl.size = Vector2(476, 30); btn.add_child(t_lbl)

	var desc_txt := str(ch.get("effect_desc", ""))
	if bool(ch.get("tiered_cost", false)):
		desc_txt = "分阶费用：[1→2阶 35G] · [2→3阶 60G] · [3→4阶 95G]  指定 1 张未满阶植物 +1 阶"
	var d_lbl := PvzSeedPacketHelper.make_ink_lbl(desc_txt, FontStyles.sz(14, 16), INK_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true, false)
	d_lbl.position = Vector2(92, 44); d_lbl.size = Vector2(476, 48); btn.add_child(d_lbl)
	btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, 58.0 + d_lbl.get_minimum_size().y)

	var cta := Panel.new()
	cta.position = Vector2(582, 30); cta.size = Vector2(118, 42); cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cta_bg := Color(0.24, 0.62, 0.18) if (can_pay and not is_dis) else Color(0.50, 0.48, 0.46)
	cta.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(cta_bg, cta_bg.darkened(0.35), 2, 8))
	var cl := PvzSeedPacketHelper.make_dark_lbl(cta_txt if (can_pay and not is_dis) else "不可选", FontStyles.sz(14, 16), Color(1.0, 0.98, 0.90), HORIZONTAL_ALIGNMENT_CENTER, true)
	cl.set_anchors_preset(Control.PRESET_FULL_RECT); cta.add_child(cl); btn.add_child(cta)

	btn.pressed.connect(on_pick)
	return btn
