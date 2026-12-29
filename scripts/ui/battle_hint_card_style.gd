extends RefCounted
class_name BattleHintCardStyle

## Shared dark-oak horizontal card builder for all battle hint lane cards (zero Autoload static refs).

const CARD_BG := Color(0.22, 0.12, 0.06, 0.96)
const WELL_BG := Color(0.14, 0.08, 0.04, 0.94)
const ROW_BG := Color(0.16, 0.09, 0.05, 0.92)
const TITLE_COLOR := Color(1.0, 0.93, 0.48, 1.0)
const BODY_COLOR := Color(0.98, 0.96, 0.90, 1.0)
const MUTED_COLOR := Color(0.86, 0.79, 0.66, 0.94)
const OUTLINE_COLOR := Color(0.05, 0.03, 0.01, 0.95)
const BAR_BG := Color(0.14, 0.07, 0.03, 0.90)


static func make_card_style(accent: Color, bg_col: Color = CARD_BG) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = accent.lightened(0.14)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


static func make_card_shell(accent: Color, pane_w: float, bg_col: Color = CARD_BG) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(pane_w, 0.0)
	card.size_flags_horizontal = Control.SIZE_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", make_card_style(accent, bg_col))
	return card


static func make_header_row(
	title_txt: String,
	title_col: Color,
	show_close: bool,
	on_close: Callable,
	tag_txt: String = "",
	tag_col: Color = MUTED_COLOR
) -> HBoxContainer:
	var mobile: bool = PlatformProfile.is_mobile()
	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 5)

	var title_lbl := Label.new()
	title_lbl.text = title_txt
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(title_lbl)
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 19, 21))
	title_lbl.add_theme_color_override("font_color", title_col)
	title_lbl.add_theme_constant_override("outline_size", 2)
	title_lbl.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	title_lbl.clip_text = true
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr.add_child(title_lbl)

	if tag_txt != "":
		var tag_lbl := Label.new()
		tag_lbl.text = tag_txt
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag_lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 15))
		tag_lbl.add_theme_color_override("font_color", tag_col)
		tag_lbl.add_theme_constant_override("outline_size", 1)
		tag_lbl.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
		hdr.add_child(tag_lbl)

	var badge := make_queue_badge()
	hdr.add_child(badge)

	if show_close:
		var x_btn := Button.new()
		x_btn.name = "CloseBtn"
		x_btn.text = "×"
		var bsz: float = 32.0 if mobile else 22.0
		x_btn.custom_minimum_size = Vector2(bsz, bsz)
		x_btn.focus_mode = Control.FOCUS_NONE
		x_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		x_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		x_btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 17, 19))
		_style_close_button(x_btn, int(bsz * 0.5))
		x_btn.pressed.connect(func() -> void:
			if on_close.is_valid():
				on_close.call()
		)
		hdr.add_child(x_btn)
	return hdr


static func make_queue_badge() -> Label:
	var badge := Label.new()
	badge.name = "QueueBadge"
	badge.visible = false
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 15))
	badge.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42, 1.0))
	badge.add_theme_constant_override("outline_size", 2)
	badge.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.14, 0.08, 0.03, 0.92)
	bsb.border_color = Color(0.95, 0.72, 0.28, 0.85)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(6)
	bsb.content_margin_left = 4.0
	bsb.content_margin_right = 4.0
	bsb.content_margin_top = 1.0
	bsb.content_margin_bottom = 1.0
	badge.add_theme_stylebox_override("normal", bsb)
	return badge


static func make_icon_well(tex: Texture2D, fallback_col: Color, icon_sz: Vector2, accent: Color) -> PanelContainer:
	var well := PanelContainer.new()
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = WELL_BG
	wsb.border_color = accent.darkened(0.15)
	wsb.set_border_width_all(1)
	wsb.set_corner_radius_all(6)
	wsb.set_content_margin_all(3.0)
	well.add_theme_stylebox_override("panel", wsb)
	if tex != null:
		var ico := TextureRect.new()
		ico.custom_minimum_size = icon_sz
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = tex
		well.add_child(ico)
	else:
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(icon_sz.x - 4.0, icon_sz.y - 4.0)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw_sb := StyleBoxFlat.new()
		sw_sb.bg_color = fallback_col
		sw_sb.set_corner_radius_all(3)
		swatch.add_theme_stylebox_override("panel", sw_sb)
		well.add_child(swatch)
	return well


static func make_body_label(text: String, font_col: Color = BODY_COLOR, desktop_sz: int = 13, mobile_sz: int = 17) -> Label:
	var sl := Label.new()
	sl.text = text
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.add_theme_font_size_override("font_size", FontStyles.sz(desktop_sz, mobile_sz, mobile_sz + 2))
	sl.add_theme_color_override("font_color", font_col)
	sl.add_theme_constant_override("outline_size", 1)
	sl.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	return sl


static func make_progress_bar(accent: Color) -> ColorRect:
	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(0.0, 3.0)
	track.color = BAR_BG
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_fill := ColorRect.new()
	bar_fill.name = "AutoDismissBar"
	bar_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar_fill.color = accent.lightened(0.2)
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bar_fill)
	return track


static func build_standard_toast_card(
	title_txt: String,
	desc_txt: String,
	accent: Color,
	icon_tex: Texture2D,
	pane_w: float,
	on_close: Callable
) -> PanelContainer:
	var mobile: bool = PlatformProfile.is_mobile()
	var card := make_card_shell(accent, pane_w)
	var wrap_v := VBoxContainer.new()
	wrap_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap_v.add_theme_constant_override("separation", 5)
	card.add_child(wrap_v)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	wrap_v.add_child(row)

	var ico_sz: Vector2 = Vector2(40.0, 40.0) if mobile else Vector2(36.0, 36.0)
	var eff_tex: Texture2D = icon_tex if icon_tex != null else VisualAssets.get_texture("res://assets/ui/ui_alert.png")
	row.add_child(make_icon_well(eff_tex, accent, ico_sz, accent))

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	col.add_child(make_header_row(title_txt, TITLE_COLOR, true, on_close))
	if desc_txt != "":
		col.add_child(make_body_label(desc_txt))

	wrap_v.add_child(make_progress_bar(accent))
	return card


static func _style_close_button(btn: Button, rad: int) -> void:
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(0.68, 0.16, 0.12, 0.96)
	n_sb.border_color = Color(0.98, 0.84, 0.44, 0.95)
	n_sb.set_border_width_all(2)
	n_sb.set_corner_radius_all(rad)
	var h_sb: StyleBoxFlat = n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = Color(0.84, 0.24, 0.18, 1.0)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", n_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.20, 0.04, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)
