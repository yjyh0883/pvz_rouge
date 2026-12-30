extends RefCounted
class_name MainMenuDecorHelper



const WELCOME_SIGN_PATH: = "res://assets/ui/selector_welcome_sign.png"
const WOODSIGN2_BLANK_PATH: = "res://assets/ui/selector_woodsign2_blank.png"
const WOODSIGN3_CHIP_PATH: = "res://assets/ui/selector_woodsign3_chip.png"
const WOOD_PLANK_PATH: = "res://assets/ui/selector_wood_plank.png"
const ALMANAC_CN_PATH: = "res://assets/ui/selector_almanac_cn.png"
const ALMANAC_CN_HL_PATH: = "res://assets/ui/selector_almanac_cn_hl.png"
const GUIDE_BOOK_PATH: = "res://assets/ui/selector_guide_book.png"
const GUIDE_BOOK_HL_PATH: = "res://assets/ui/selector_guide_book_hl.png"
const MINI_STONE_PATH: = "res://assets/ui/selector_mini_stone.png"
const TROPHY_GOLD_PATH: = "res://assets/ui/selector_trophy_pedestal.png"
const TROPHY_SILVER_PATH: = "res://assets/ui/selector_trophy_silver.png"
const PVZ_FONT_PATH: = "res://assets/fonts/pvz_zh.ttf"


static func _pvz_font() -> Font:
	return load(PVZ_FONT_PATH) as Font


static func add_sway_tween(node: Control, base_deg: float, amp_deg: float = 0.5, period: float = 3.8) -> void :
	if node == null or not is_instance_valid(node):
		return
	node.pivot_offset = Vector2(node.size.x * 0.5, 4.0)
	node.rotation_degrees = base_deg
	var tw: = node.create_tween().set_loops()
	tw.tween_property(node, "rotation_degrees", base_deg + amp_deg, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "rotation_degrees", base_deg - amp_deg, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


static func build_welcome_sign(parent: Control, pos: Vector2, sz: Vector2, clear_count: int) -> Control:
	var sign_root: = TextureRect.new()
	sign_root.name = "WelcomeSign"
	sign_root.position = pos;sign_root.size = sz
	sign_root.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;sign_root.stretch_mode = TextureRect.STRETCH_SCALE
	sign_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_root.texture = VisualAssets.get_texture(WELCOME_SIGN_PATH)
	var sub_txt: = ("已通关 %d 次" % clear_count) if clear_count > 0 else "爬塔冒险"
	var sub_lbl: = _make_label(sub_txt, Vector2(sz.x * 0.14, sz.y * 0.56), Vector2(sz.x * 0.72, sz.y * 0.25), 24, Color(1.0, 0.96, 0.84), Color(0.12, 0.07, 0.02), 4)
	sub_lbl.add_theme_font_override("font", _pvz_font())
	sign_root.add_child(sub_lbl);parent.add_child(sign_root)
	add_sway_tween(sign_root, -0.5, 0.45, 4.2)
	return sign_root


static func apply_hanging_wood_button(btn: Button, tex_path: String, text_y_frac: float, font_sz: int, tilt_deg: float, sway_period: float) -> void :
	if btn == null:
		return
	var orig_txt: = btn.text
	_prepare_image_button(btn, tilt_deg)
	var tr: = _add_full_tex(btn, tex_path, TextureRect.STRETCH_SCALE)
	var lbl: = _make_label(orig_txt, Vector2(btn.size.x * 0.08, btn.size.y * text_y_frac), Vector2(btn.size.x * 0.84, btn.size.y * 0.48), font_sz, Color(0.96, 0.96, 0.9), Color(0.14, 0.08, 0.02), 4)
	lbl.name = "WoodLabel";lbl.add_theme_font_override("font", _pvz_font())
	btn.add_child(lbl)
	btn.mouse_entered.connect( func() -> void :
		tr.modulate = Color(1.12, 1.1, 1.02)
		lbl.add_theme_color_override("font_color", Color(0.46, 1.0, 0.28))
	)
	btn.mouse_exited.connect( func() -> void :
		tr.modulate = Color.WHITE
		lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.9))
	)
	btn.button_down.connect( func() -> void : tr.modulate = Color(0.88, 0.86, 0.82))
	btn.button_up.connect( func() -> void : tr.modulate = Color.WHITE)
	add_sway_tween(btn, tilt_deg, 0.55, sway_period)


static func add_wood_chip_decor(parent: Control, pos: Vector2, sz: Vector2) -> void :
	var chip: = TextureRect.new()
	chip.name = "WoodSignChip";chip.position = pos;chip.size = sz
	chip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;chip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.texture = VisualAssets.get_texture(WOODSIGN3_CHIP_PATH)
	parent.add_child(chip)
	add_sway_tween(chip, -2.0, 0.9, 3.3)


static func apply_carved_slab_button(
	btn: Button, 
	normal_path: String, 
	hl_path: String, 
	label_text: String, 
	tilt_deg: float, 
	font_sz: int, 
	text_offset_y: float = 0.0, 
	sub_badge_text: String = "", 
	sub_badge_pos: Vector2 = Vector2.ZERO
) -> void :
	if btn == null:
		return
	for ch in btn.get_children():
		btn.remove_child(ch)
		ch.queue_free()
	_prepare_image_button(btn, 0.0)

	var tex_n: = VisualAssets.get_texture(normal_path)
	var tex_hl: = VisualAssets.get_texture(hl_path)

	var sh: = TextureRect.new()
	sh.name = "PlaqueShadow";sh.position = Vector2(2, 7);sh.size = btn.size
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;sh.stretch_mode = TextureRect.STRETCH_SCALE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE;sh.texture = tex_n
	sh.modulate = Color(0.03, 0.04, 0.07, 0.54)
	btn.add_child(sh)

	var tr: = _add_full_tex(btn, normal_path, TextureRect.STRETCH_SCALE)
	tr.name = "PlaqueTexture"

	var lbl_w: = btn.size.x * 0.88
	var lbl: = Label.new()
	lbl.name = "CarvedLabel";lbl.text = label_text
	lbl.position = Vector2((btn.size.x - lbl_w) * 0.5, btn.size.y * 0.5 - float(font_sz) * 0.65 + text_offset_y)
	lbl.size = Vector2(lbl_w, float(font_sz) * 1.38);lbl.pivot_offset = lbl.size * 0.5
	lbl.rotation_degrees = tilt_deg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_override("font", _pvz_font());lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", Color(0.06, 0.06, 0.09))
	lbl.add_theme_color_override("font_shadow_color", Color(0.56, 0.58, 0.72, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 2);lbl.add_theme_constant_override("shadow_offset_y", 2)
	btn.add_child(lbl)

	if sub_badge_pos != Vector2.ZERO:
		var badge: = Label.new()
		badge.name = "RibbonLabel";badge.text = sub_badge_text;badge.visible = sub_badge_text != ""
		badge.size = Vector2(142, 26);badge.position = sub_badge_pos;badge.pivot_offset = badge.size * 0.5
		badge.rotation_degrees = tilt_deg
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_font_override("font", _pvz_font());badge.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
		badge.add_theme_color_override("font_color", Color(0.95, 0.96, 0.92))
		var sb: = StyleBoxFlat.new()
		sb.bg_color = Color(0.18, 0.2, 0.26, 0.78);sb.border_color = Color(0.46, 0.49, 0.58, 0.68)
		sb.set_border_width_all(1);sb.set_corner_radius_all(6)
		badge.add_theme_stylebox_override("normal", sb)
		btn.add_child(badge)

	btn.mouse_entered.connect( func() -> void :
		if not is_instance_valid(btn) or not is_instance_valid(tr) or not is_instance_valid(lbl):
			return
		if not btn.disabled:
			tr.texture = tex_hl
			lbl.add_theme_color_override("font_color", Color(0.2, 0.78, 0.14))
			lbl.add_theme_color_override("font_shadow_color", Color(0.04, 0.08, 0.04, 0.85))
	)
	btn.mouse_exited.connect( func() -> void :
		if not is_instance_valid(tr) or not is_instance_valid(lbl):
			return
		tr.texture = tex_n;tr.modulate = Color.WHITE
		lbl.add_theme_color_override("font_color", Color(0.06, 0.06, 0.09))
		lbl.add_theme_color_override("font_shadow_color", Color(0.56, 0.58, 0.72, 0.45))
	)
	btn.button_down.connect( func() -> void :
		if is_instance_valid(tr): tr.modulate = Color(0.86, 0.88, 0.92)
	)
	btn.button_up.connect( func() -> void :
		if is_instance_valid(tr): tr.modulate = Color.WHITE
	)
	btn.pivot_offset = btn.size * 0.5


static func apply_almanac_book_button(btn: Button) -> void :
	apply_book_prop_button(btn, ALMANAC_CN_PATH, ALMANAC_CN_HL_PATH, -2.0)


static func apply_book_prop_button(btn: Button, norm_path: String, hl_path: String, tilt_deg: float = -2.0) -> void :
	if btn == null:
		return
	_prepare_image_button(btn, tilt_deg)
	var tr: = _add_full_tex(btn, norm_path)
	var tex_norm: = VisualAssets.get_texture(norm_path)
	var tex_hl: = VisualAssets.get_texture(hl_path)
	btn.mouse_entered.connect( func() -> void :
		if not is_instance_valid(tr): return
		if tex_hl != null: tr.texture = tex_hl
		tr.modulate = Color(1.12, 1.12, 1.04)
	)
	btn.mouse_exited.connect( func() -> void :
		if is_instance_valid(tr): tr.texture = tex_norm;tr.modulate = Color.WHITE
	)
	VisualAssets.add_hover_pop(btn, 1.08)


static func apply_mini_stone_button(btn: Button, label_text: String = "僵尸\n图鉴") -> void :
	if btn == null:
		return
	_prepare_image_button(btn, 1.5)
	var tr: = _add_full_tex(btn, MINI_STONE_PATH)
	var lbl: = _make_label(label_text, Vector2(20, 56), Vector2(btn.size.x - 40, 56), 20, Color(0.92, 0.96, 0.9), Color(0.08, 0.11, 0.08), 5)
	lbl.add_theme_font_override("font", _pvz_font());btn.add_child(lbl)
	btn.mouse_entered.connect( func() -> void :
		tr.modulate = Color(1.14, 1.18, 1.12);lbl.add_theme_color_override("font_color", Color(0.56, 1.0, 0.36))
	)
	btn.mouse_exited.connect( func() -> void :
		tr.modulate = Color.WHITE;lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.9))
	)
	VisualAssets.add_hover_pop(btn, 1.07)


static func apply_vase_hotspot_button(btn: Button, _tip_text: String, hl_tex_path: String = "") -> void :
	if btn == null: return
	_prepare_image_button(btn, 0.0); btn.tooltip_text = ""
	var old_hl := btn.get_node_or_null("VaseHoverOverlay")
	if old_hl != null: old_hl.queue_free()
	var ov := TextureRect.new(); ov.name = "VaseHoverOverlay"
	ov.set_anchors_preset(Control.PRESET_FULL_RECT); ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ov.stretch_mode = TextureRect.STRETCH_SCALE
	ov.texture = VisualAssets.get_texture(hl_tex_path) if hl_tex_path != "" else null
	ov.visible = false; btn.add_child(ov)
	btn.mouse_entered.connect( func() -> void : if is_instance_valid(ov): ov.visible = true; ov.modulate = Color.WHITE)
	btn.mouse_exited.connect( func() -> void : if is_instance_valid(ov): ov.visible = false; ov.position = Vector2.ZERO; ov.modulate = Color.WHITE)
	btn.button_down.connect( func() -> void : if is_instance_valid(ov): ov.visible = true; ov.position = Vector2(0.0, 2.0); ov.modulate = Color(0.88, 0.92, 0.88))
	btn.button_up.connect( func() -> void :
		if not is_instance_valid(ov): return
		ov.position = Vector2.ZERO; ov.modulate = Color.WHITE
		ov.visible = not PlatformProfile.is_touch_ui() and btn.is_hovered()
	)


static func build_trophy_pedestal_button(parent: Control, pos: Vector2, sz: Vector2, on_pressed: Callable) -> Button:
	var btn: = Button.new()
	btn.name = "AchievementsButton";btn.position = pos;btn.size = sz
	var clears: = SaveService.get_total_clears()
	btn.tooltip_text = ""
	_prepare_image_button(btn, 0.0)
	var tr: = _add_full_tex(btn, TROPHY_GOLD_PATH if clears > 0 else TROPHY_SILVER_PATH)
	tr.offset_bottom = -16.0
	var base_col: = Color(1.0, 0.94, 0.52) if clears > 0 else Color(0.92, 0.96, 1.0)
	var lbl: = _make_label("成就", Vector2(18, sz.y - 20), Vector2(sz.x - 36, 26), 20, base_col, Color(0.08, 0.06, 0.02), 6)
	lbl.add_theme_font_override("font", _pvz_font());btn.add_child(lbl)
	btn.mouse_entered.connect( func() -> void :
		tr.modulate = Color(1.14, 1.12, 1.02);lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 0.84))
	)
	btn.mouse_exited.connect( func() -> void :
		tr.modulate = Color.WHITE;lbl.add_theme_color_override("font_color", base_col)
	)
	VisualAssets.add_hover_pop(btn, 1.06);btn.pressed.connect(on_pressed)
	parent.add_child(btn)
	return btn


static func _prepare_image_button(btn: Button, tilt_deg: float) -> void :
	btn.text = "";btn.flat = true
	var empty: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, empty)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pivot_offset = btn.size * 0.5;btn.rotation_degrees = tilt_deg


static func attach_lock_icon(btn: Button, locked: bool, icon_sz: float = 28.0) -> void :
	if btn == null:
		return
	var size_px := maxf(icon_sz, 48.0) if PlatformProfile.is_mobile() else icon_sz
	var center := Vector2(btn.size.x - size_px * 0.5 - 34.0, btn.size.y * 0.5)
	var label := btn.get_node_or_null("CarvedLabel") as Label
	if label != null:
		var font := label.get_theme_font("font")
		var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		var along := Vector2(text_width * 0.5 + size_px * 0.5 + 12.0, 0.0).rotated(label.rotation)
		center = label.position + label.size * 0.5 + along
		center.x = minf(center.x, btn.size.x - size_px * 0.5 - 18.0)
	UiLockIconHelper.set_node_lock_icon(btn, locked, center - Vector2.ONE * size_px * 0.5, size_px)


static func _add_full_tex(btn: Button, tex_path: String, stretch: int = TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var tr: = TextureRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tr.stretch_mode = stretch
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = VisualAssets.get_texture(tex_path)
	btn.add_child(tr)
	return tr


static func _make_label(txt: String, pos: Vector2, sz: Vector2, font_sz: int, fc: Color, oc: Color, osz: int) -> Label:
	var lbl: = Label.new()
	lbl.position = pos;lbl.size = sz;lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", fc);lbl.add_theme_color_override("font_outline_color", oc)
	lbl.add_theme_constant_override("outline_size", osz)
	FontStyles.apply_title(lbl)
	return lbl
