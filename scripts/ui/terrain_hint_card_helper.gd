extends RefCounted
class_name TerrainHintCardHelper

## 特殊地形提示卡片羊皮纸构建器（零 Autoload 静态引用）


static func build_card(terrain_type: int, meta: Dictionary, is_inspect: bool, pane_w: float, on_dismiss: Callable) -> PanelContainer:
	var mobile: bool = PlatformProfile.is_mobile()
	var accent: Color = meta.get("accent", Color(0.85, 0.72, 0.36)) as Color
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(pane_w, 0.0)
	card.size_flags_horizontal = Control.SIZE_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_inspect else Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(accent.darkened(0.22), 9, 8, Pvz1UiStyle.PAPER_BG))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var top_tag: Label = Pvz1UiStyle.make_ink_label(
		"地形速览" if is_inspect else "首次发现地形",
		13, 18,
		Pvz1UiStyle.INK_BLUE if is_inspect else Color(0.58, 0.34, 0.04)
	)
	vbox.add_child(top_tag)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var brick_tex: Texture2D = TerrainTileVisuals.get_tile_texture(terrain_type)
	if brick_tex != null:
		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(38.0, 40.0) if mobile else Vector2(28.0, 30.0)
		icon.texture = brick_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		header.add_child(icon)
	else:
		var swatch: Panel = Panel.new()
		swatch.custom_minimum_size = Vector2(28.0, 28.0) if mobile else Vector2(20.0, 20.0)
		var sw_sb: StyleBoxFlat = StyleBoxFlat.new()
		sw_sb.bg_color = meta.get("swatch", accent) as Color
		sw_sb.border_color = accent.darkened(0.25)
		sw_sb.set_border_width_all(1)
		sw_sb.set_corner_radius_all(3)
		swatch.add_theme_stylebox_override("panel", sw_sb)
		header.add_child(swatch)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)

	var title_lbl: Label = Pvz1UiStyle.make_ink_label(str(meta.get("name", "")), 15, 20, Pvz1UiStyle.INK_DARK, true)
	title_box.add_child(title_lbl)

	var sub_lbl: Label = Pvz1UiStyle.make_ink_label(str(meta.get("tag", "")), 13, 18, Pvz1UiStyle.INK_MUTED)
	title_box.add_child(sub_lbl)

	var desc_lbl: Label = Pvz1UiStyle.make_ink_label(str(meta.get("brief", meta.get("desc", ""))), 13, 19, Pvz1UiStyle.INK_DARK, false, true)
	desc_lbl.custom_minimum_size = Vector2(186.0 if mobile else 126.0, 0.0)
	vbox.add_child(desc_lbl)

	if not is_inspect:
		var ok_btn: Button = Button.new()
		ok_btn.text = "×"
		ok_btn.custom_minimum_size = Vector2(186.0, 38.0) if mobile else Vector2(126.0, 26.0)
		ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 19, 22))
		_style_dismiss_button(ok_btn)
		ok_btn.pressed.connect(func() -> void:
			if on_dismiss.is_valid():
				on_dismiss.call(card)
		)
		vbox.add_child(ok_btn)
	return card


static func _style_dismiss_button(btn: Button) -> void:
	var n_sb: StyleBoxFlat = StyleBoxFlat.new()
	n_sb.bg_color = Color(0.76, 0.16, 0.13, 0.96)
	n_sb.border_color = Color(1.0, 0.88, 0.42, 0.92)
	n_sb.set_border_width_all(1)
	n_sb.set_corner_radius_all(5)
	var h_sb: StyleBoxFlat = n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = Color(0.88, 0.24, 0.18, 1.0)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", n_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)
