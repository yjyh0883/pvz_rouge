extends RefCounted
class_name PvzSeedPacketHelper



const CLEAN_FONT_PATH: = "res://assets/fonts/noto_sans_cjk_sc.otf"
const SEED_BANK_TEX_PATH: = "res://assets/ui/seed_bank.png"
const SUN_ICON_PATH: = "res://assets/ui/icon_sun_mini.png"
const OAK_BG: = Color(0.43, 0.25, 0.1, 0.96)
const OAK_BORDER: = Color(0.59, 0.35, 0.16, 1.0)
const PARCHMENT_BG: = Color(0.92, 0.86, 0.75, 0.99)
const PARCHMENT_BORDER: = Color(0.58, 0.42, 0.22, 1.0)
const INK_DARK: = Color(0.09, 0.05, 0.02, 1.0)
const SUN_BAR_BG: = Color(0.97, 0.94, 0.86, 0.99)
const SUN_BAR_BORDER: = Color(0.56, 0.45, 0.3, 0.85)
const PRICE_TAG_BG: = Color(0.99, 0.88, 0.36, 0.98)
const PRICE_TAG_BORDER: = Color(0.56, 0.34, 0.08, 1.0)
const GOLD_RIM: = Color(1.0, 0.86, 0.28, 1.0)

static var _clean_font: Font = null


static func get_clean_font() -> Font:
	var bf := FontStyles.get_body_font()
	if bf != null:
		return bf
	if _clean_font == null and ResourceLoader.exists(CLEAN_FONT_PATH):
		_clean_font = load(CLEAN_FONT_PATH) as Font
	return _clean_font


static func make_ink_lbl(txt: String, sz: int, col: Color = INK_DARK, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false, use_title: bool = false) -> Label:
	var l: = Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Font = FontStyles.get_title_font() if use_title else FontStyles.get_body_font()
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l


static func make_dark_lbl(txt: String, sz: int, col: Color = FontStyles.INK_DARK_PRIMARY, align: int = HORIZONTAL_ALIGNMENT_LEFT, use_title: bool = false, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_title: FontStyles.apply_title(l)
	else: FontStyles.apply_body(l)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	return l


static func make_oak_panel_style() -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = OAK_BG
	sb.border_color = OAK_BORDER
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_parchment_style() -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = PARCHMENT_BG
	sb.border_color = PARCHMENT_BORDER
	sb.set_border_width_all(3)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func make_frame_style(bg: Color, border: Color, bw: int = 2, rad: int = 6) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


static func attach_card_sun_bar(host: Control, sun_cost: int, bar_pos: Vector2, bar_sz: Vector2, fsz: int = 14) -> Panel:
	var strip: = Panel.new()
	strip.name = "SunCostBar"
	strip.position = bar_pos
	strip.size = bar_sz
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", make_frame_style(SUN_BAR_BG, SUN_BAR_BORDER, 1, 3))
	var hb: = HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 2)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_fsz: int = FontStyles.sz(maxi(16, fsz), 19, 20) if bar_sz.y >= 24.0 else FontStyles.sz(fsz, 15 if bar_sz.y <= 21.0 else 18, 17 if bar_sz.y <= 21.0 else 18)
	var sl: = make_ink_lbl(str(sun_cost), bar_fsz, INK_DARK, HORIZONTAL_ALIGNMENT_CENTER, false, true)
	sl.name = "SunCostLabel"
	var ico_sz: float = clampf(bar_sz.y - 4.0, 18.0, 22.0) if bar_sz.y >= 24.0 else clampf(bar_sz.y - 2.0, 16.0, 21.0)
	var ico: = TextureRect.new()
	ico.name = "SunCostIcon"
	ico.custom_minimum_size = Vector2(ico_sz, ico_sz)
	ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_texture(SUN_ICON_PATH)
	hb.add_child(sl)
	hb.add_child(ico)
	strip.add_child(hb)
	host.add_child(strip)
	return strip


static func _attach_price_tag(host: Control, price: int, pos: Vector2, sz: Vector2, fsz: int = 12, unaffordable: bool = false) -> void :
	var tag: = Panel.new()
	tag.position = pos
	tag.size = sz
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: = Color(0.76, 0.16, 0.14, 0.98) if unaffordable else PRICE_TAG_BG
	var bd: = Color(1.0, 0.62, 0.52, 0.98) if unaffordable else PRICE_TAG_BORDER
	var fg: = Color(1.0, 0.98, 0.94) if unaffordable else Color(0.28, 0.14, 0.02)
	tag.add_theme_stylebox_override("panel", make_frame_style(bg, bd, 1, 4))
	var pl: = make_ink_lbl("%dG" % price, FontStyles.sz(fsz, 18, 18), fg, HORIZONTAL_ALIGNMENT_CENTER, false, unaffordable)
	pl.set_anchors_preset(Control.PRESET_FULL_RECT)
	tag.add_child(pl)
	host.add_child(tag)


static func build_vertical_pool_packet(
	pd: PlantData, 
	price: int, 
	r_col: Color, 
	can_buy: bool, 
	banned: bool, 
	picked_cnt: int, 
	tip: String, 
	on_click: Callable, 
	on_hover: Callable = Callable()
) -> Button:
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(128, 114)
	btn.size = Vector2(128, 114)
	btn.disabled = not can_buy
	btn.tooltip_text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.pivot_offset = Vector2(64, 57)

	var empty_sb: = make_frame_style(Color(0, 0, 0, 0), Color(0.26, 0.16, 0.06, 0.78), 2, 7)
	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("disabled", empty_sb)
	btn.add_theme_stylebox_override("hover", make_frame_style(Color(1.0, 0.94, 0.62, 0.14), GOLD_RIM, 3, 7))
	btn.add_theme_stylebox_override("pressed", make_frame_style(Color(0.0, 0.0, 0.0, 0.16), GOLD_RIM, 2, 7))
	if can_buy and not PlatformProfile.is_touch_ui():
		VisualAssets.add_hover_pop(btn, 1.05)
	if PlatformProfile.is_touch_ui():
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.set_meta("starter_pid", pd.plant_id)

	btn.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(4, 4), Vector2(120, 82)))

	var card_tex: = TextureRect.new()
	card_tex.position = Vector2(16, 8);card_tex.size = Vector2(96, 74)
	card_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_tex.texture = VisualAssets.get_plant_portrait(pd.plant_id)
	var cant_afford: = (not can_buy) and (not banned) and (picked_cnt <= 0)
	if banned: card_tex.modulate = Color(0.42, 0.36, 0.34, 0.62)
	elif picked_cnt > 0: card_tex.modulate = Color(0.32, 0.28, 0.22, 0.50)
	elif cant_afford: card_tex.modulate = Color(0.84, 0.80, 0.76, 0.90)
	btn.add_child(card_tex)

	var r_bar: = ColorRect.new()
	r_bar.position = Vector2(4, 2);r_bar.size = Vector2(120, 4)
	r_bar.color = r_col;r_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(r_bar)

	attach_card_sun_bar(btn, pd.sun_cost, Vector2(5, 88), Vector2(118, 22), 14)
	_attach_price_tag(btn, price, Vector2(68, 6), Vector2(56, 25), 13, cant_afford)

	if banned or picked_cnt > 0:
		var veil: = ColorRect.new()
		veil.position = Vector2(3, 3);veil.size = Vector2(122, 108)
		veil.color = Color(0.20, 0.06, 0.06, 0.44) if banned else Color(0.14, 0.09, 0.04, 0.56)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(veil)

		var mark: = Panel.new()
		mark.position = Vector2(20, 38);mark.size = Vector2(88, 30)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m_bg: = Color(0.66, 0.16, 0.14, 0.96) if banned else Color(0.16, 0.58, 0.18, 0.96)
		var m_bd: = Color(1.0, 0.54, 0.46) if banned else Color(0.68, 1.0, 0.58)
		mark.add_theme_stylebox_override("panel", make_frame_style(m_bg, m_bd, 2, 7))
		var m_txt: = "禁用" if banned else ("✓ 已选" if picked_cnt == 1 else "✓ ×%d" % picked_cnt)
		var ml: = make_ink_lbl(m_txt, FontStyles.sz(14, 18, 18), Color(1.0, 0.99, 0.92), HORIZONTAL_ALIGNMENT_CENTER, false, true)
		mark.add_child(ml)
		ml.set_anchors_preset(Control.PRESET_FULL_RECT)
		btn.add_child(mark)

	if on_hover.is_valid() and not PlatformProfile.is_touch_ui():
		btn.mouse_entered.connect(on_hover.bind(pd.plant_id))
	btn.pressed.connect(on_click)
	return btn


static func style_top_bank_slot(slot_btn: Button, pd: PlantData, pid: String, on_hover: Callable = Callable()) -> void :
	slot_btn.focus_mode = Control.FOCUS_NONE
	slot_btn.pivot_offset = slot_btn.size * 0.5
	var empty_sb: = make_frame_style(Color(0, 0, 0, 0), Color(0.28, 0.16, 0.06, 0.72), 2, 5)
	slot_btn.add_theme_stylebox_override("normal", empty_sb)
	slot_btn.add_theme_stylebox_override("hover", make_frame_style(Color(1.0, 0.42, 0.34, 0.18), Color(1.0, 0.48, 0.36), 3, 5))
	VisualAssets.add_hover_pop(slot_btn, 1.05)

	var tr: = TextureRect.new()
	tr.position = Vector2(2, 2);tr.size = Vector2(slot_btn.size.x - 4.0, slot_btn.size.y - 4.0)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = VisualAssets.get_plant_card_texture(pid)
	slot_btn.add_child(tr)

	attach_card_sun_bar(slot_btn, pd.sun_cost if pd else 0, Vector2(4, slot_btn.size.y - 24.0), Vector2(slot_btn.size.x - 8.0, 22), 12)
	if on_hover.is_valid():
		slot_btn.mouse_entered.connect(on_hover.bind(pid))


static func build_recommended_vertical_packet(pid: String, dr: Node, on_tap: Callable = Callable(), show_price_tag: bool = true) -> Panel:
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	var card: = Panel.new()
	card.custom_minimum_size = Vector2(90, 126)
	card.size = Vector2(90, 126)
	card.clip_contents = false
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", make_frame_style(Color(0, 0, 0, 0), Color(0.46, 0.32, 0.16, 0.85), 2, 6))
	var price: = StarterShopService.get_plant_starter_price(pd) if pd != null else 0
	var p_name: = pd.plant_name if pd != null else pid
	card.tooltip_text = ""

	card.add_child(RewardCardStyleHelper.build_sky_lawn_backdrop(Vector2(4, 4), Vector2(82, 92)))

	var tr: = TextureRect.new()
	tr.position = Vector2(8, 10);tr.size = Vector2(74, 80)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = VisualAssets.get_plant_portrait(pid)
	card.add_child(tr)

	attach_card_sun_bar(card, pd.sun_cost if pd else 0, Vector2(5, 99), Vector2(80, 22), 14)
	if show_price_tag:
		var tag: = Panel.new()
		tag.position = Vector2(45, -4);tag.size = Vector2(48, 22)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE;tag.z_index = 4
		var t_sb: = make_frame_style(PRICE_TAG_BG, Color(0.32, 0.16, 0.04, 1.0), 1, 4)
		t_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35);t_sb.shadow_size = 2;t_sb.shadow_offset = Vector2(0, 1)
		tag.add_theme_stylebox_override("panel", t_sb)
		var pl: = make_ink_lbl("%dG" % price, FontStyles.sz(12, 14, 15), Color(0.26, 0.12, 0.02), HORIZONTAL_ALIGNMENT_CENTER, false)
		pl.set_anchors_preset(Control.PRESET_FULL_RECT)
		tag.add_child(pl);card.add_child(tag)

	if on_tap.is_valid():
		var hit: = Button.new()
		hit.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit.flat = true;hit.focus_mode = Control.FOCUS_NONE
		var esb: = StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			hit.add_theme_stylebox_override(st, esb)
		hit.pressed.connect(on_tap)
		card.add_child(hit)
	return card
