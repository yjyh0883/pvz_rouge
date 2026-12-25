extends RefCounted
class_name MobileHudLayoutHelper



const CARD_W: = 92.0
const CARD_H: = 56.0
const DOCK_W: = 98.0
const TOOL_SZ: = 58.0
const SUN_H: = 38.0


static func _apply_camera_framing(hud: HUD) -> void :
	var cam: Node = null
	if hud.game_manager != null and hud.game_manager.battle_camera != null:
		cam = hud.game_manager.battle_camera
	elif hud.get_tree() != null:
		cam = hud.get_tree().get_first_node_in_group("battle_camera")
	if cam != null and is_instance_valid(cam) and cam.has_method("apply_mobile_framing"):
		cam.call("apply_mobile_framing", hud.get_viewport())


static func apply_mobile_layout(hud: HUD) -> void :
	if hud == null:
		return
	var vp: = hud.get_viewport()
	var vsz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw: = maxf(1280.0, vsz.x)
	var vh: = maxf(720.0, vsz.y)
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: = float(sm["left"])
	var st: = float(sm["top"])
	var sr: = float(sm["right"])
	var sb: = float(sm["bottom"])
	var sc: = DisplayAdaptService.get_hud_scale()
	var card_w: = roundf(CARD_W * sc)
	var card_h: = roundf(CARD_H * sc)
	var dock_w: = roundf(DOCK_W * sc)
	var tool_sz: = roundf(TOOL_SZ * sc)
	var sun_h: = roundf(SUN_H * sc)

	_apply_camera_framing(hud)


	var is_conv: = hud.is_conveyor_active()
	MobileHudStyleHelper.ensure_sun_pill(hud, Vector2(sl + 8.0, st + 6.0), maxf(102.0, dock_w), sun_h, not is_conv)
	if hud.plant_cards_container:
		hud.plant_cards_container.visible = false
	if hud.conveyor_bar != null:
		hud.conveyor_bar.set_mobile_vertical_mode(true, dock_w, maxf(300.0, vh - st - sb - 16.0), card_w, card_h)
		hud.conveyor_bar.position = Vector2(sl + 8.0, st + 8.0)


	var dock: = _ensure_seed_dock(hud)
	var cards_vbox: = dock.get_node_or_null("Scroll/CardsVBox") as VBoxContainer
	var scroll: = dock.get_node_or_null("Scroll") as ScrollContainer
	var valid_count: = 0
	if cards_vbox != null:
		for c in hud.plant_cards:
			if c == null or not is_instance_valid(c):
				continue
			if c.get_parent() != cards_vbox:
				c.reparent(cards_vbox, false)
			c.apply_card_width(card_w, card_h)
			c.refresh_hotkey()
			valid_count += 1
	var max_dock_h: = maxf(card_h + 10.0, vh - st - sb - sun_h - 16.0)
	var content_h: = float(valid_count) * card_h + float(maxi(0, valid_count - 1)) * 5.0
	dock.visible = ( not is_conv) and valid_count > 0
	dock.position = Vector2(sl + 8.0, st + sun_h + 10.0)
	dock.size = Vector2(dock_w, minf(max_dock_h, content_h + 10.0))
	if scroll != null:
		scroll.position = Vector2(3.0, 4.0)
		scroll.size = Vector2(dock_w - 6.0, maxf(card_h, dock.size.y - 8.0))
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if content_h > scroll.size.y + 2.0 else ScrollContainer.SCROLL_MODE_DISABLED


	var rx: = vw - sr - 8.0
	var bar_top: = st + 6.0
	var bar_bot: = bar_top + 44.0
	if hud.menu_button:
		hud.menu_button.offset_left = rx - 58.0;hud.menu_button.offset_right = rx
		hud.menu_button.offset_top = bar_top;hud.menu_button.offset_bottom = bar_bot
		rx -= 64.0
	if hud.pause_button:
		hud.pause_button.offset_left = rx - 46.0;hud.pause_button.offset_right = rx
		hud.pause_button.offset_top = bar_top;hud.pause_button.offset_bottom = bar_bot
		rx -= 52.0
	if hud.speed_button:
		hud.speed_button.offset_left = rx - 50.0;hud.speed_button.offset_right = rx
		hud.speed_button.offset_top = bar_top;hud.speed_button.offset_bottom = bar_bot
		GameSpeedHelper.refresh_button(hud)
		rx -= 56.0
	if hud.lives_panel:
		hud.lives_panel.offset_left = rx - 76.0;hud.lives_panel.offset_right = rx
		hud.lives_panel.offset_top = bar_top;hud.lives_panel.offset_bottom = bar_bot
		var h_ico: = hud.lives_panel.get_node_or_null("HeartIcon") as Control
		if h_ico != null:
			h_ico.position = Vector2(8.0, 9.0);h_ico.size = Vector2(26.0, 26.0)
		if hud.lives_label:
			hud.lives_label.anchor_left = 0.0;hud.lives_label.anchor_top = 0.0
			hud.lives_label.anchor_right = 0.0;hud.lives_label.anchor_bottom = 0.0
			hud.lives_label.offset_left = 34.0;hud.lives_label.offset_top = 4.0
			hud.lives_label.offset_right = 70.0;hud.lives_label.offset_bottom = 40.0
			hud.lives_label.add_theme_font_size_override("font_size", FontStyles.sz(18, 20))
		rx -= 82.0
	if hud._gold_panel:
		hud._gold_panel.position = Vector2(rx - 86.0, bar_top)
		hud._gold_panel.size = Vector2(86.0, 44.0)
		for ch in hud._gold_panel.get_children():
			if ch is TextureRect:
				(ch as Control).position = Vector2(6.0, 10.0);(ch as Control).size = Vector2(24.0, 24.0)
		if hud._gold_label:
			hud._gold_label.position = Vector2(30.0, 4.0);hud._gold_label.size = Vector2(50.0, 36.0)
			hud._gold_label.add_theme_font_size_override("font_size", FontStyles.sz(18, 20))
		rx -= 92.0
	if hud.brain_hud_panel:
		hud.brain_hud_panel.visible = false
	if hud.wave_meter:
		hud.wave_meter.set_mobile_top_mode(true)
		var min_mx: = sl + maxf(94.0, dock_w) + 12.0
		var max_mx: = maxf(min_mx, rx - 346.0)
		hud.wave_meter.position = Vector2(clampf((vw - 340.0) * 0.5, min_mx, max_mx), st + 8.0)
	if hud.weather_pill:
		hud.weather_pill.position = Vector2(vw - sr - hud.weather_pill.size.x - 8.0, st + 54.0)
	if hud._minimalist_pill:
		hud._minimalist_pill.position = Vector2(vw - sr - hud._minimalist_pill.size.x - 8.0, st + 86.0)


	var ty: = vh - sb - tool_sz - 6.0
	if hud.shovel_button:
		hud.shovel_button.offset_left = vw - sr - tool_sz - 10.0
		hud.shovel_button.offset_right = vw - sr - 10.0
		hud.shovel_button.offset_top = ty
		hud.shovel_button.offset_bottom = ty + tool_sz
		MobileHudStyleHelper.apply_mobile_shovel_style(hud, tool_sz)
	if hud.top_tools_bar:
		hud.top_tools_bar.add_theme_constant_override("separation", 10)
		var bar_w: = tool_sz * 2.0 + 10.0
		hud.top_tools_bar.offset_left = vw - sr - tool_sz - 20.0 - bar_w
		hud.top_tools_bar.offset_right = vw - sr - tool_sz - 20.0
		hud.top_tools_bar.offset_top = ty
		hud.top_tools_bar.offset_bottom = ty + tool_sz
	if hud.zen_bar:
		hud.zen_bar.set_mobile_mode(true, tool_sz)
		hud.zen_bar.position = Vector2(sl + dock_w + 16.0, ty)
		hud.zen_bar.refresh_hotkey_labels()
	if hud.tactical_bar:
		hud.tactical_bar.set_mobile_thumb_size(tool_sz)
		var tac_x: = sl + dock_w + 16.0 + ((hud.zen_bar.size.x + 10.0) if (hud.zen_bar != null and hud.zen_bar.visible) else 0.0)
		hud.tactical_bar.position = Vector2(tac_x, ty)
		hud.tactical_bar.refresh_hotkey_labels()
	var cancel_btn: = _ensure_cancel_btn(hud)
	var cancel_left: = (hud.top_tools_bar.offset_left if hud.top_tools_bar else (vw - sr - tool_sz - 20.0)) - 96.0
	cancel_btn.position = Vector2(cancel_left, ty + (tool_sz - 40.0) * 0.5)
	cancel_btn.size = Vector2(88.0, 40.0)
	MobileTouchHelper.sync_mobile_cancel_btn(hud)


	if hud.terrain_hint_panel:
		var th_y: = st + (120.0 if (hud._minimalist_pill != null and hud._minimalist_pill.visible) else 88.0)
		hud.terrain_hint_panel.position = Vector2(vw - sr - 156.0, th_y)
	if hud.left_hint_toast:
		hud.left_hint_toast.position = Vector2(vw - sr - 196.0, ty - 88.0)


static func ensure_desktop_cards_restored(hud: HUD) -> void :
	if hud == null:
		return
	MobileHudStyleHelper.restore_desktop_sun(hud)
	MobileHudStyleHelper.restore_desktop_shovel_style(hud)
	_apply_camera_framing(hud)
	var dock: = hud.get_node_or_null("MobileSeedDock") as Control
	if dock != null:
		dock.visible = false
	var cancel_btn: = hud.get_node_or_null("MobileCancelBtn") as Control
	if cancel_btn != null:
		cancel_btn.visible = false
	if hud.plant_cards_container:
		hud.plant_cards_container.visible = true
		for c in hud.plant_cards:
			if c != null and is_instance_valid(c) and c.get_parent() != hud.plant_cards_container:
				c.reparent(hud.plant_cards_container, false)
	if hud.lives_panel:
		var h_ico: = hud.lives_panel.get_node_or_null("HeartIcon") as Control
		if h_ico != null:
			h_ico.position = Vector2(10.0, 16.0);h_ico.size = Vector2(30.0, 30.0)
	if hud._gold_panel:
		for ch in hud._gold_panel.get_children():
			if ch is TextureRect:
				(ch as Control).position = Vector2(8.0, 16.0);(ch as Control).size = Vector2(28.0, 28.0)
	if hud.seed_bank_panel:
		hud.seed_bank_panel.offset_top = 4.0
		hud.seed_bank_panel.offset_bottom = 94.0
	if hud.zen_bar:
		hud.zen_bar.set_mobile_mode(false, 56.0)
		hud.zen_bar.position = Vector2(8.0, 146.0)
		hud.zen_bar.refresh_hotkey_labels()
	if hud.speed_button:
		hud.speed_button.offset_top = 14.0;hud.speed_button.offset_bottom = 68.0
		GameSpeedHelper.refresh_button(hud)
	if hud.wave_meter:
		hud.wave_meter.set_mobile_top_mode(false)
		hud.wave_meter.position = Vector2(908.0, 662.0)
	if hud.terrain_hint_panel:
		hud.terrain_hint_panel.position = TerrainHintPanel.PANEL_POS
	if hud.left_hint_toast:
		hud.left_hint_toast.position = Vector2(72.0, 496.0)
	if hud.conveyor_bar != null:
		hud.conveyor_bar.set_mobile_vertical_mode(false)
		hud.conveyor_bar.position = Vector2(10.0, 6.0)


static func _ensure_seed_dock(hud: HUD) -> Panel:
	var existing: = hud.get_node_or_null("MobileSeedDock") as Panel
	if existing != null:
		return existing
	var panel: = Panel.new()
	panel.name = "MobileSeedDock"
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.1, 0.06, 0.72)
	sb.border_color = Color(0.56, 0.42, 0.24, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	var scroll: = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = Vector2(3.0, 4.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = false
	panel.add_child(scroll)
	var vb: = VBoxContainer.new()
	vb.name = "CardsVBox"
	vb.add_theme_constant_override("separation", 5)
	scroll.add_child(vb)
	hud.add_child(panel)
	return panel


static func _ensure_cancel_btn(hud: HUD) -> Button:
	var existing: = hud.get_node_or_null("MobileCancelBtn") as Button
	if existing != null:
		return existing
	var btn: = Button.new()
	btn.name = "MobileCancelBtn"
	btn.text = "✕ 取消"
	btn.visible = false
	btn.add_theme_font_size_override("font_size", 14)
	PauseMenu.apply_pvz_stone_button(btn, Color(1.0, 0.8, 0.62), Color(1.0, 0.92, 0.72), true)
	btn.pressed.connect( func() -> void :
		if hud.game_manager:
			hud.game_manager.cancel_active_tool()
	)
	hud.add_child(btn)
	return btn
