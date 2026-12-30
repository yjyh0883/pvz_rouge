extends RefCounted
class_name AlmanacBookHelper

## 图鉴与系统弹窗共享 PvZ1 双页木框/羊皮纸母版、按钮高对比度样式与 2×2 指标卡（零 Autoload 静态引用）

const INK_PAPER := Color(0.09, 0.05, 0.02, 1.0)
const INK_PAPER_MUTED := Color(0.24, 0.14, 0.055, 1.0)
const PAPER_CARD_BG := Color(0.97, 0.94, 0.86, 0.99)
const PAPER_CARD_BD := Color(0.54, 0.36, 0.18, 0.98)
const WOOD_OUTER_BG := Color(0.36, 0.22, 0.10, 0.99)
const WOOD_OUTER_BD := Color(0.78, 0.56, 0.22, 1.0)
const SHELF_BG := Color(0.20, 0.13, 0.07, 0.96)
const SHELF_BD := Color(0.56, 0.40, 0.20, 0.92)
const DISABLED_BG := Color(0.40, 0.42, 0.48, 0.96)
const DISABLED_BD := Color(0.58, 0.61, 0.68, 0.95)
const DISABLED_INK := Color(0.88, 0.90, 0.95, 1.0)


static func compute_book_rect(owner: Node = null) -> Rect2:
	return AlmanacLayoutHelper.compute_book_rect(owner)


static func build_book_shell(owner: CanvasLayer, right_ratio: float = 0.42, right_name: String = "ParchmentPage") -> Dictionary:
	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	owner.add_child(dim)

	var rect := AlmanacLayoutHelper.compute_book_rect(owner)
	var win := Panel.new()
	win.name = "AlmanacBook"
	win.position = rect.position
	win.size = rect.size
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(WOOD_OUTER_BG, WOOD_OUTER_BD))
	owner.add_child(win)

	var layout := AlmanacLayoutHelper.compute_shell_rects(rect.size, right_ratio, PlatformProfile.is_mobile())
	var left_r := layout["left_bg_rect"] as Rect2
	var scroll_r := layout["scroll_rect"] as Rect2
	var right_r := layout["right_bg_rect"] as Rect2

	var left_bg := Panel.new()
	left_bg.name = "ShelfPanel"
	left_bg.position = left_r.position
	left_bg.size = left_r.size
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(SHELF_BG, SHELF_BD))
	win.add_child(left_bg)

	var scroll := ScrollContainer.new()
	scroll.position = scroll_r.position
	scroll.size = scroll_r.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_bg.add_child(scroll)
	AlmanacStyleHelper.style_wood_scrollbar(scroll)
	TouchScrollGestureController.attach(scroll)

	var right_bg := Panel.new()
	right_bg.name = right_name
	right_bg.position = right_r.position
	right_bg.size = right_r.size
	right_bg.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_parchment_style())
	win.add_child(right_bg)

	return {
		"dim": dim,
		"win": win,
		"left_bg": left_bg,
		"scroll": scroll,
		"right_bg": right_bg,
		"fbar_rect": layout["fbar_rect"] as Rect2,
	}


static func make_close_button(parent: Control, pos: Vector2, on_close: Callable, sz: float = 44.0) -> Button:
	var btn := Button.new()
	btn.name = "CloseBtn"
	btn.position = pos
	btn.size = Vector2(sz, sz)
	btn.text = "×"
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = ""
	btn.add_theme_font_size_override("font_size", 28 if sz >= 42.0 else 24)
	apply_danger_button_style(btn)
	btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	btn.add_theme_color_override("font_outline_color", Color(0.28, 0.06, 0.04))
	btn.add_theme_constant_override("outline_size", 3)
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		if btn.has_theme_stylebox_override(st):
			var sb := btn.get_theme_stylebox(st).duplicate() as StyleBox
			sb.content_margin_left = 0; sb.content_margin_right = 0
			sb.content_margin_top = 0; sb.content_margin_bottom = 2
			btn.add_theme_stylebox_override(st, sb)
	btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); on_close.call())
	parent.add_child(btn)
	return btn


static func make_disabled_stone_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = DISABLED_BG
	sb.border_color = DISABLED_BD
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 6; sb.content_margin_bottom = 8
	return sb


static func apply_disabled_stone_contrast(btn: Button) -> void:
	if btn == null:
		return
	VisualAssets.apply_stone_button_style(btn)
	btn.add_theme_stylebox_override("disabled", make_disabled_stone_style())
	btn.add_theme_color_override("font_disabled_color", DISABLED_INK)
	btn.add_theme_color_override("font_outline_color", Color(0.10, 0.12, 0.16, 0.92))
	btn.add_theme_constant_override("outline_size", 2)


static func apply_danger_button_style(btn: Button) -> void:
	if btn == null:
		return
	var n := make_tile_style(Color(0.68, 0.18, 0.15, 0.98), Color(0.92, 0.48, 0.40, 1.0), 2, 8)
	var h := make_tile_style(Color(0.79, 0.24, 0.20, 0.99), Color(1.0, 0.66, 0.56, 1.0), 2, 8)
	var p := make_tile_style(Color(0.52, 0.13, 0.11, 0.99), Color(0.84, 0.42, 0.34, 1.0), 2, 8)
	for sb: StyleBoxFlat in [n, h, p]:
		sb.border_width_bottom = 4
		sb.content_margin_left = 10; sb.content_margin_right = 10
		sb.content_margin_top = 6; sb.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("disabled", make_disabled_stone_style())
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.94, 0.88, 0.82))
	btn.add_theme_color_override("font_disabled_color", DISABLED_INK)
	btn.add_theme_color_override("font_outline_color", Color(0.22, 0.05, 0.04, 0.92))
	btn.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_title(btn)


static func make_tile_style(bg: Color, border: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


static func make_parchment_card_style(bg: Color = PAPER_CARD_BG, border: Color = PAPER_CARD_BD, bw: int = 2) -> StyleBoxFlat:
	var sb := make_tile_style(bg, border, bw, 8)
	sb.border_width_bottom = bw + 1
	return sb


static func make_backdrop_panel(parent: Control, pos: Vector2, sz: Vector2, bg: Color, border: Color, rad: int = 8) -> Panel:
	var p := Panel.new()
	p.position = pos; p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", make_tile_style(bg, border, 1, rad))
	parent.add_child(p)
	return p


static func make_paper_lbl(parent: Control, pos: Vector2, sz: Vector2, text: String, fsz: int, col: Color = INK_PAPER, is_title: bool = false, wrap: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := PvzSeedPacketHelper.make_ink_lbl(text, FontStyles.sz(fsz, 18, 30), col, align, wrap, is_title)
	lbl.position = pos; lbl.size = sz
	lbl.clip_text = not wrap
	if not wrap:
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(lbl)
	return lbl


static func make_paper_richtext(parent: Control, pos: Vector2, sz: Vector2, body_px: int = 16, bold_px: int = 17) -> RichTextLabel:
	var rtl := RichTextLabel.new()
	rtl.position = pos; rtl.size = sz
	rtl.bbcode_enabled = true
	FontStyles.apply_richtext(rtl, body_px, bold_px)
	var eff_body := maxi(19 if PlatformProfile.is_mobile() else 18, rtl.get_theme_font_size("normal_font_size") + (1 if PlatformProfile.is_mobile() else 0))
	rtl.add_theme_font_size_override("normal_font_size", eff_body)
	rtl.add_theme_font_size_override("bold_font_size", eff_body + 1)
	rtl.add_theme_constant_override("line_separation", 2)
	rtl.add_theme_color_override("default_color", INK_PAPER)
	rtl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	rtl.add_theme_constant_override("shadow_offset_x", 0)
	rtl.add_theme_constant_override("shadow_offset_y", 0)
	AlmanacStyleHelper.style_wood_scrollbar(rtl)
	parent.add_child(rtl)
	return rtl


static func make_metric_grid(parent: Control, pos: Vector2, sz: Vector2, entries: Array) -> GridContainer:
	var old := parent.get_node_or_null("MetricGrid")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var g := GridContainer.new()
	g.name = "MetricGrid"; g.columns = 2
	g.position = pos; g.size = sz
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 6)
	var cell_w := floorf((sz.x - 8.0) * 0.5)
	var cell_h := floorf((sz.y - 6.0) * 0.5)
	for entry_v: Variant in entries:
		var e := entry_v as Dictionary
		var card := Panel.new()
		card.custom_minimum_size = Vector2(cell_w, cell_h)
		card.clip_contents = true
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", make_parchment_card_style(PAPER_CARD_BG, PAPER_CARD_BD, 1))
		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 9); m.add_theme_constant_override("margin_right", 7)
		m.add_theme_constant_override("margin_top", 2); m.add_theme_constant_override("margin_bottom", 5)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 1)
		var t_lbl := PvzSeedPacketHelper.make_ink_lbl(str(e.get("label", "")), FontStyles.sz(13, 14, 15), INK_PAPER_MUTED, HORIZONTAL_ALIGNMENT_LEFT, false, false)
		t_lbl.clip_text = true; t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		vb.add_child(t_lbl)
		var val_row := HBoxContainer.new()
		val_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		val_row.add_theme_constant_override("separation", 5)
		var icon_p := str(e.get("icon", ""))
		if icon_p != "":
			var ic := VisualAssets.make_icon(icon_p, 17.0)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			val_row.add_child(ic)
		var v_lbl := PvzSeedPacketHelper.make_ink_lbl(str(e.get("value", "")), FontStyles.sz(15, 17, 19), e.get("color", INK_PAPER) as Color, HORIZONTAL_ALIGNMENT_LEFT, false, true)
		v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_lbl.clip_text = true; v_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		val_row.add_child(v_lbl)
		vb.add_child(val_row)
		m.add_child(vb); card.add_child(m); g.add_child(card)
	parent.add_child(g)
	return g


static func make_card_box_style(selected: bool, bg: Color, border: Color) -> StyleBoxFlat:
	var sb := make_tile_style(bg, Color("#FFDB3D") if selected else border, 3 if selected else 2, 8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 3 if selected else 1
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_price_pill(parent: Control, pos: Vector2, text: String, bg: Color = Color(0.99, 0.88, 0.34, 0.99), fg: Color = Color(0.28, 0.14, 0.02)) -> Panel:
	var p := Panel.new()
	p.position = pos; p.size = Vector2(96.0, 28.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", make_tile_style(bg, Color(0.56, 0.34, 0.08, 1.0), 2, 6))
	var l := PvzSeedPacketHelper.make_ink_lbl(text, FontStyles.sz(14, 16, 18), fg, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_child(l); parent.add_child(p)
	return p
