extends RefCounted
class_name SeedPlantDetailCard

## 选卡界面按需展开的植物等阶羊皮纸详情卡（桌面悬停 / 手机长按，居中落在草坪留白区）

const CARD_NAME: String = "PlantTierDetailCard"
const CATCHER_NAME: String = "PlantTierDetailCatcher"


static func ensure_card(overlay: CanvasLayer, on_dismiss: Callable) -> Panel:
	var old: Panel = overlay.get_node_or_null(CARD_NAME) as Panel
	if old != null:
		return old
	var catcher := Control.new()
	catcher.name = CATCHER_NAME
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.visible = false
	catcher.z_index = 24
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			if on_dismiss.is_valid(): on_dismiss.call()
	)
	overlay.add_child(catcher)

	var card := Panel.new()
	card.name = CARD_NAME
	card.visible = false
	card.z_index = 25
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel(Color(0.98, 0.95, 0.85, 0.98), Color(0.42, 0.28, 0.14, 0.96)))
	var vb := VBoxContainer.new()
	vb.name = "Body"
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 14.0; vb.offset_right = -14.0
	vb.offset_top = 12.0; vb.offset_bottom = -12.0
	vb.add_theme_constant_override("separation", 6)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	overlay.add_child(card)
	return card


static func hide_card(overlay: CanvasLayer) -> void:
	if overlay == null:
		return
	var card: Panel = overlay.get_node_or_null(CARD_NAME) as Panel
	if card != null: card.visible = false
	var catcher: Control = overlay.get_node_or_null(CATCHER_NAME) as Control
	if catcher != null: catcher.visible = false


static func is_open(overlay: CanvasLayer) -> bool:
	if overlay == null:
		return false
	var card: Panel = overlay.get_node_or_null(CARD_NAME) as Panel
	return card != null and card.visible


static func show_for_plant(overlay: CanvasLayer, pid: String, slot: Dictionary, deck: Array, rd: Node, board_bg: Control, right_panel: Control, touch_modal: bool) -> void:
	if overlay == null or pid == "" or slot.is_empty():
		hide_card(overlay); return
	var card: Panel = ensure_card(overlay, func() -> void: hide_card(overlay))
	var vb: VBoxContainer = card.get_node_or_null("Body") as VBoxContainer
	if vb == null:
		return
	for ch: Node in vb.get_children():
		vb.remove_child(ch); ch.queue_free()

	var info: Dictionary = PlantTierInfoHelper.build_detail_data(slot, deck, rd)
	var is_mob: bool = PlatformProfile.is_mobile()
	var f_title: int = FontStyles.sz(17, 21, 23)
	var f_body: int = FontStyles.sz(13, 18, 19)
	var f_sub: int = FontStyles.sz(12, 18, 18)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_lbl: Label = Pvz1UiStyle.make_ink_label(str(info["title"]), 17, 21, Pvz1UiStyle.INK_DARK, true, true)
	t_lbl.add_theme_font_size_override("font_size", f_title)
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t_lbl)
	var crest_slot := Control.new()
	crest_slot.custom_minimum_size = Vector2(24.0, 25.0)
	crest_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PlantTierInfoHelper.ensure_tier_crest(crest_slot, Vector2.ZERO, Vector2(24.0, 25.0), int(info["tier"]), bool(info["is_imitater"]), int(info["tier"]))
	hdr.add_child(crest_slot)
	vb.add_child(hdr)

	var im_note: String = str(info.get("imitater_note", ""))
	if im_note != "":
		var il: Label = Pvz1UiStyle.make_ink_label(im_note, 13, 18, Color(0.32, 0.22, 0.56), true, false)
		il.add_theme_font_size_override("font_size", f_sub)
		vb.add_child(il)

	var exp_row := HBoxContainer.new()
	exp_row.add_theme_constant_override("separation", 8)
	exp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var el: Label = Pvz1UiStyle.make_ink_label(str(info["exp_text"]), 13, 18, Pvz1UiStyle.INK_MUTED, true, false)
	el.add_theme_font_size_override("font_size", f_sub)
	exp_row.add_child(el)
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(110.0, 8.0)
	bar_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_bg.color = Color(0.24, 0.16, 0.10, 0.28)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	fill.anchor_right = clampf(float(info["exp_ratio"]), 0.0, 1.0)
	fill.color = StatPipeline.get_star_color(int(info["tier"]))
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(fill)
	exp_row.add_child(bar_bg)
	vb.add_child(exp_row)

	var sl: Label = Pvz1UiStyle.make_ink_label(str(info["stats_line"]), 13, 18, Pvz1UiStyle.INK_GREEN, true, true)
	sl.add_theme_font_size_override("font_size", f_body)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sl)

	var sun_line: String = str(info.get("sun_line", ""))
	if sun_line != "":
		var sun_l: Label = Pvz1UiStyle.make_ink_label(sun_line, 13, 18, Color(0.46, 0.26, 0.04), true, false)
		sun_l.add_theme_font_size_override("font_size", f_sub)
		vb.add_child(sun_l)

	var cur_tr: Dictionary = info.get("cur_trait", {}) as Dictionary
	var next_tr: Dictionary = info.get("next_trait", {}) as Dictionary
	if not cur_tr.is_empty():
		var cl: Label = Pvz1UiStyle.make_ink_label("当前 · %s\n%s" % [str(cur_tr.get("title", "")), str(cur_tr.get("desc", ""))], 12, 18, Color(0.18, 0.34, 0.14), true, false)
		cl.add_theme_font_size_override("font_size", f_sub)
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(cl)
	if not next_tr.is_empty() and str(next_tr.get("title", "")) != str(cur_tr.get("title", "")):
		var nl: Label = Pvz1UiStyle.make_ink_label("下一阶 · %s\n%s" % [str(next_tr.get("title", "")), str(next_tr.get("desc", ""))], 12, 18, Color(0.44, 0.22, 0.04), true, false)
		nl.add_theme_font_size_override("font_size", f_sub)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(nl)

	var ul: Label = Pvz1UiStyle.make_ink_label(str(info["upgrade_text"]), 12, 18, Pvz1UiStyle.INK_DARK, true, false)
	ul.add_theme_font_size_override("font_size", f_sub)
	ul.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(ul)

	var rl: Label = Pvz1UiStyle.make_ink_label(str(info["tier_range_line"]), 11, 18, Pvz1UiStyle.INK_MUTED, true, false)
	rl.add_theme_font_size_override("font_size", f_sub)
	vb.add_child(rl)

	var vp: Viewport = overlay.get_viewport()
	var vsz: Vector2 = vp.get_visible_rect().size if (vp != null and vp.get_visible_rect().size.x > 1.0) else Vector2(1280.0, 720.0)
	var cw: float = clampf(328.0 if is_mob else 296.0, 260.0, 356.0)
	card.size = Vector2(cw, 100.0)
	var min_h: float = vb.get_combined_minimum_size().y + 26.0
	var ch: float = clampf(min_h, 190.0, vsz.y - 140.0)
	card.size = Vector2(cw, ch)

	var left_edge: float = (board_bg.position.x + board_bg.size.x + 12.0) if board_bg != null else 682.0
	var right_edge: float = (right_panel.position.x + 80.0) if right_panel != null else (vsz.x - 16.0)
	var cx: float = clampf(left_edge + maxf(0.0, (right_edge - left_edge - cw) * 0.5), 16.0, vsz.x - cw - 16.0)
	var cy: float = clampf((vsz.y - ch) * 0.48, 120.0, vsz.y - ch - 20.0)
	card.position = Vector2(roundf(cx), roundf(cy))
	card.visible = true
	var catcher: Control = overlay.get_node_or_null(CATCHER_NAME) as Control
	if catcher != null:
		catcher.visible = touch_modal
