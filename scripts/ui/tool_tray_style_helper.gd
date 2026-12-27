extends RefCounted
class_name ToolTrayStyleHelper

## 战术工具栏 PvZ 木质泥土单格框样式辅助（桌面端直接复用 shovel_bank.png 一工具一框，移动端保持圆形拇指键）

const SLOT_TEX_PATH: String = "res://assets/ui/shovel_bank.png"


static func _make_empty_sb() -> StyleBoxEmpty:
	return StyleBoxEmpty.new()


static func _make_hover_sb() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.92, 0.65, 0.14)
	sb.border_color = Color(1.0, 0.88, 0.55, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	return sb


static func _make_active_sb() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.72, 0.18, 0.22)
	sb.border_color = Color(1.0, 0.85, 0.28, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	return sb


static func ensure_slot_bg(btn: Button) -> TextureRect:
	var existing := btn.get_node_or_null("SlotBg") as TextureRect
	if existing != null:
		return existing
	var bg := TextureRect.new()
	bg.name = "SlotBg"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = VisualAssets.get_texture(SLOT_TEX_PATH)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	btn.add_child(bg)
	btn.move_child(bg, 0)
	return bg


static func ensure_active_border(btn: Button) -> Panel:
	var existing := btn.get_node_or_null("ActiveBorder") as Panel
	if existing != null:
		return existing
	var border := Panel.new()
	border.name = "ActiveBorder"
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.add_theme_stylebox_override("panel", _make_active_sb())
	border.visible = false
	btn.add_child(border)
	return border


static func apply_slot_style(btn: Button, is_on: bool, is_mob: bool, accent: Color) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var slot_bg := ensure_slot_bg(btn)
	var border := ensure_active_border(btn)
	if is_mob:
		slot_bg.visible = false
		border.visible = false
		var bg_col := Color(0.20, 0.24, 0.34, 0.96) if is_on else Color(0.12, 0.14, 0.12, 0.90)
		var bd_col := Color(1.0, 0.92, 0.32, 1.0) if is_on else (accent * Color(0.85, 0.85, 0.85, 0.95))
		var sb := MobileHudStyleHelper.make_round_tool_style(bg_col, bd_col, int(round(btn.size.x * 0.5)), 3)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", sb)
		return
	slot_bg.visible = true
	border.visible = is_on
	border.offset_left = 0.0
	border.offset_top = 0.0
	border.offset_right = 0.0
	border.offset_bottom = 0.0
	var empty_sb := _make_empty_sb()
	var hover_sb := _make_hover_sb()
	btn.add_theme_stylebox_override("normal", empty_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", empty_sb)
	btn.add_theme_stylebox_override("focus", empty_sb)


static func sync_desktop_dock_bg(hud: HUD, rect: Rect2, show_tray: bool) -> Panel:
	if hud == null or not is_instance_valid(hud):
		return null
	var bg := hud.get_node_or_null("DesktopToolDockBg") as Panel
	if bg == null:
		bg = Panel.new()
		bg.name = "DesktopToolDockBg"
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.24, 0.14, 0.07, 0.90)
		sb.border_color = Color(0.64, 0.44, 0.22, 0.96)
		sb.border_width_left = 2
		sb.border_width_top = 3
		sb.border_width_right = 3
		sb.border_width_bottom = 2
		sb.corner_radius_top_left = 10
		sb.corner_radius_top_right = 14
		sb.corner_radius_bottom_left = 8
		sb.corner_radius_bottom_right = 10
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0.0, 3.0)
		bg.add_theme_stylebox_override("panel", sb)
		var trim := ColorRect.new()
		trim.name = "TopTrim"
		trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trim.color = Color(0.95, 0.78, 0.48, 0.30)
		trim.position = Vector2(8.0, 3.0)
		bg.add_child(trim)
		hud.add_child(bg)
	if hud.shovel_button != null and is_instance_valid(hud.shovel_button) and bg.get_index() > hud.shovel_button.get_index():
		hud.move_child(bg, hud.shovel_button.get_index())
	bg.visible = show_tray
	if show_tray:
		bg.position = rect.position
		bg.size = rect.size
		var trim_n := bg.get_node_or_null("TopTrim") as ColorRect
		if trim_n != null:
			trim_n.size = Vector2(maxf(8.0, rect.size.x - 16.0), 2.0)
	return bg


static func sync_hotkey_chip(btn: Button, key_txt: String, show_chip: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var chip := btn.get_node_or_null("HotkeyChip") as Panel
	if not show_chip or key_txt == "":
		if chip != null:
			chip.visible = false
		return
	if chip == null:
		chip = Panel.new()
		chip.name = "HotkeyChip"
		chip.position = Vector2(3.0, 3.0)
		chip.size = Vector2(16.0, 16.0)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.z_index = 4
		chip.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.16, 0.10, 0.05, 0.94), Color(0.78, 0.60, 0.28, 0.92), 4, 0, 0))
		var kl := Label.new()
		kl.name = "KeyLbl"
		kl.set_anchors_preset(Control.PRESET_FULL_RECT)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.66))
		chip.add_child(kl)
		btn.add_child(chip)
	chip.visible = true
	var lbl := chip.get_node_or_null("KeyLbl") as Label
	if lbl != null:
		lbl.text = key_txt.left(2)


static func sync_shovel_label(hud: HUD, compact: bool, is_mob: bool) -> void:
	if hud == null or hud.shovel_button == null:
		return
	var btn := hud.shovel_button
	var lbl := btn.get_node_or_null("ShovelHotkeyLabel") as Label
	if lbl == null:
		lbl = Label.new()
		lbl.name = "ShovelHotkeyLabel"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85))
		lbl.add_theme_constant_override("outline_size", 2)
		lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
		btn.add_child(lbl)
	if is_mob:
		lbl.visible = false
		sync_hotkey_chip(btn, "", false)
		return
	var show_hk := PlatformProfile.should_show_hotkeys()
	var kl := SaveService.get_key_label(SaveService.get_action_keycode("shovel"))
	sync_hotkey_chip(btn, kl, show_hk)
	var sz_x := maxf(46.0, btn.offset_right - btn.offset_left)
	var sz_y := maxf(56.0, btn.offset_bottom - btn.offset_top)
	var is_tall := sz_y >= 80.0
	var bg := btn.get_node_or_null("ShovelBg") as TextureRect
	if bg != null:
		bg.stretch_mode = TextureRect.STRETCH_SCALE if (is_tall and compact) else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lbl.visible = true
	lbl.text = "铲子"
	lbl.position = Vector2(4.0, sz_y - 34.0) if is_tall else Vector2(2.0, sz_y - 23.0)
	lbl.size = Vector2(sz_x - 8.0, 20.0) if is_tall else Vector2(sz_x - 4.0, 19.0)
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 15))
	FontStyles.apply_title(lbl)
	var ico := btn.get_node_or_null("ShovelIcon") as Control
	if ico != null:
		var ico_d := (34.0 if compact else 42.0) if is_tall else 32.0
		var ix := (sz_x - ico_d) * 0.5
		var iy := (16.0 if compact else 14.0) if is_tall else 5.0
		ico.anchor_left = 0.0; ico.anchor_top = 0.0; ico.anchor_right = 0.0; ico.anchor_bottom = 0.0
		ico.offset_left = ix; ico.offset_top = iy
		ico.offset_right = ix + ico_d; ico.offset_bottom = iy + ico_d


static func apply_tactical_slot_layout(s: Dictionary, sz: Vector2, is_top: bool, compact: bool) -> void:
	var btn: Button = s["btn"]
	var title_l: Label = s["title"]
	var cd_mask: ColorRect = s["cd_mask"]
	var cd_lbl: Label = s["cd_lbl"]
	var active_bar: ColorRect = s["active_bar"]
	var is_tall := is_top and sz.y >= 80.0
	btn.custom_minimum_size = sz
	btn.size = sz
	var slot_bg := btn.get_node_or_null("SlotBg") as TextureRect
	if slot_bg != null:
		slot_bg.stretch_mode = TextureRect.STRETCH_SCALE if (is_tall and compact) else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_l.visible = true
	title_l.position = Vector2(4.0, sz.y - 34.0) if is_tall else Vector2(2.0, sz.y - 23.0)
	title_l.size = Vector2(sz.x - 8.0, 20.0) if is_tall else Vector2(sz.x - 4.0, 19.0)
	title_l.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 15))
	FontStyles.apply_title(title_l)
	cd_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cd_lbl.position = Vector2(10.0, 12.0) if is_tall else Vector2(4.0, 6.0)
	cd_lbl.size = Vector2(sz.x - 20.0, 44.0) if is_tall else Vector2(sz.x - 8.0, sz.y - 22.0)
	cd_lbl.add_theme_font_size_override("font_size", FontStyles.sz(18 if compact else 22, 22, 24) if is_tall else FontStyles.sz(15, 16, 18))
	var pad_x := (10.0 if compact else 12.0) if is_tall else 6.0
	var pad_y := 12.0 if is_tall else 6.0
	cd_mask.position = Vector2(pad_x, pad_y)
	cd_mask.size = Vector2(sz.x - pad_x * 2.0, sz.y - pad_y * 2.0)
	active_bar.position = Vector2(pad_x, sz.y - (16.0 if is_tall else 8.0))
	active_bar.size = Vector2(sz.x - pad_x * 2.0, 4.0 if is_tall else 3.0)
	var icon_r: TextureRect = s.get("icon") as TextureRect
	if icon_r != null:
		var ico_d := (34.0 if compact else 42.0) if is_tall else 32.0
		icon_r.position = Vector2((sz.x - ico_d) * 0.5, (16.0 if compact else 14.0) if is_tall else 5.0)
		icon_r.size = Vector2(ico_d, ico_d)
