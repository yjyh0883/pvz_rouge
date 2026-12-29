extends RefCounted
class_name HudLayoutHelper




const DESKTOP_TOOL_SZ: = 60.0
const DESKTOP_TOOL_GAP: = 5.0


static func _count_visible_buttons(box: Container) -> int:
	if box == null or not is_instance_valid(box):
		return 0
	var cnt: = 0
	for ch in box.get_children():
		if ch is Button and (ch as Button).visible:
			cnt += 1
	return cnt


static func sync_desktop_tool_dock(hud: HUD) -> void :
	if hud == null or PlatformProfile.is_mobile():
		return
	var vp: = hud.get_viewport()
	var vp_sz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vh: = maxf(720.0, vp_sz.y)
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: = float(sm["left"])
	var st: = float(sm["top"])
	var sb: = float(sm["bottom"])
	var gap: = DESKTOP_TOOL_GAP
	var start_x: = sl + 8.0
	var start_y: = st + 104.0
	var top_cnt: = maxi(2, _count_visible_buttons(hud.top_tools_bar)) if hud.top_tools_bar else 0
	var tac_cnt: = _count_visible_buttons(hud.tactical_bar) if (hud.tactical_bar and hud.tactical_bar.visible) else 0
	var zen_cnt: = _count_visible_buttons(hud.zen_bar) if (hud.zen_bar and hud.zen_bar.visible) else 0
	var total_cnt: = (1 if hud.shovel_button else 0) + top_cnt + tac_cnt + zen_cnt
	var avail_h: = maxf(300.0, (vh - sb - 8.0) - start_y)
	var need_h: = float(total_cnt) * DESKTOP_TOOL_SZ + float(maxi(0, total_cnt - 1)) * gap
	var sz: = DESKTOP_TOOL_SZ if need_h <= avail_h else maxf(46.0, floorf((avail_h - float(maxi(0, total_cnt - 1)) * gap) / float(maxi(1, total_cnt))))
	var cursor_y: = start_y
	if hud.shovel_button:
		hud.shovel_button.offset_left = start_x
		hud.shovel_button.offset_right = start_x + sz
		hud.shovel_button.offset_top = cursor_y
		hud.shovel_button.offset_bottom = cursor_y + sz
		ToolTrayStyleHelper.sync_shovel_label(hud, false, false)
		cursor_y += sz + gap
	if hud.top_tools_bar:
		hud.top_tools_bar.vertical = true
		hud.top_tools_bar.add_theme_constant_override("separation", int(gap))
		var top_h: = float(top_cnt) * sz + float(maxi(0, top_cnt - 1)) * gap
		hud.top_tools_bar.offset_left = start_x
		hud.top_tools_bar.offset_right = start_x + sz
		hud.top_tools_bar.offset_top = cursor_y
		hud.top_tools_bar.offset_bottom = cursor_y + top_h
		cursor_y += top_h + gap
	if hud.tactical_bar:
		hud.tactical_bar.vertical = true
		hud.tactical_bar.add_theme_constant_override("separation", int(gap))
		hud.tactical_bar.position = Vector2(start_x, cursor_y)
		if tac_cnt > 0:
			var tac_h: = float(tac_cnt) * sz + float(tac_cnt - 1) * gap
			hud.tactical_bar.custom_minimum_size = Vector2(sz, 0.0)
			hud.tactical_bar.size = Vector2(sz, tac_h)
			cursor_y += tac_h + gap
	if hud.zen_bar:
		hud.zen_bar.vertical = true
		hud.zen_bar.add_theme_constant_override("separation", int(gap))
		hud.zen_bar.position = Vector2(start_x, cursor_y)
		if zen_cnt > 0:
			var zen_h: = float(zen_cnt) * sz + float(zen_cnt - 1) * gap
			hud.zen_bar.custom_minimum_size = Vector2(sz, 0.0)
			hud.zen_bar.size = Vector2(sz, zen_h)
			cursor_y += zen_h + gap
	var last_b: = maxf(start_y + sz, cursor_y - gap)
	var tray_rect: = Rect2(start_x - 5.0, start_y - 5.0, sz + 10.0, (last_b - start_y) + 10.0)
	ToolTrayStyleHelper.sync_desktop_dock_bg(hud, tray_rect, true)
	BossHpBarStyle.refresh_all_bars(hud.get_tree())


static func apply_top_bar_layout(hud: HUD) -> void :
	if hud == null:
		return
	if PlatformProfile.is_mobile():
		MobileHudLayoutHelper.apply_mobile_layout(hud)
		return
	MobileHudLayoutHelper.ensure_desktop_cards_restored(hud)
	var count: = maxi(1, hud.plant_cards.size())
	var card_w: = 62.0 if count <= 7 else (58.0 if count == 8 else (52.0 if count == 9 else 47.0))
	var sep: = 3 if count <= 8 else 2
	var compact: = count >= 10

	if hud.plant_cards_container:
		hud.plant_cards_container.add_theme_constant_override("separation", sep)
	for c in hud.plant_cards:
		if c != null and c.has_method("apply_card_width"):
			c.apply_card_width(card_w)

	var vp: = hud.get_viewport()
	var vp_sz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw: = maxf(1280.0, vp_sz.x)
	var vh: = maxf(720.0, vp_sz.y)
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: = float(sm["left"])
	var st: = float(sm["top"])
	var sr: = float(sm["right"])
	var sb: = float(sm["bottom"])

	var bank_left: = sl + (6.0 if count >= 10 else 12.0)
	var cards_w: = float(count) * card_w + float(maxi(0, count - 1)) * float(sep)
	var right_pad: = 6.0 if count >= 10 else 10.0

	if hud.plant_cards_container:
		hud.plant_cards_container.offset_left = 80.0 if count >= 10 else 82.0
		hud.plant_cards_container.offset_right = hud.plant_cards_container.offset_left + cards_w
	if hud.seed_bank_panel:
		hud.seed_bank_panel.offset_left = bank_left
		hud.seed_bank_panel.offset_top = 4.0 + st
		hud.seed_bank_panel.offset_bottom = 94.0 + st
		hud.seed_bank_panel.offset_right = bank_left + (80.0 if count >= 10 else 82.0) + cards_w + right_pad

	var is_conv: = hud.is_conveyor_active()
	if is_conv and hud.conveyor_bar != null:
		hud.conveyor_bar.position = Vector2(sl + 10.0, st + 6.0)
	if hud.tactical_bar:
		hud.tactical_bar.set_compact(false)


	var rx: = vw - sr - 8.0
	if hud.menu_button:
		hud.menu_button.offset_left = rx - 66.0;hud.menu_button.offset_right = rx
		hud.menu_button.offset_top = 14.0 + st;hud.menu_button.offset_bottom = 68.0 + st
	rx -= 72.0
	if hud.pause_button:
		hud.pause_button.offset_left = rx - 54.0;hud.pause_button.offset_right = rx
		hud.pause_button.offset_top = 14.0 + st;hud.pause_button.offset_bottom = 68.0 + st
	rx -= 60.0
	if hud.speed_button:
		hud.speed_button.offset_left = rx - 68.0; hud.speed_button.offset_right = rx
		hud.speed_button.offset_top = 14.0 + st; hud.speed_button.offset_bottom = 68.0 + st
	rx -= 76.0
	if hud.lives_panel:
		hud.lives_panel.offset_left = rx - 122.0;hud.lives_panel.offset_right = rx
		hud.lives_panel.offset_top = 10.0 + st;hud.lives_panel.offset_bottom = 72.0 + st
		var heart_d := hud.lives_panel.get_node_or_null("HeartIcon") as Control
		if heart_d != null: heart_d.position = Vector2(14.0, 17.0);heart_d.size = Vector2(28.0, 28.0)
		if hud.lives_label:
			hud.lives_label.anchor_left = 0.0;hud.lives_label.anchor_top = 0.0
			hud.lives_label.anchor_right = 0.0;hud.lives_label.anchor_bottom = 0.0
			hud.lives_label.offset_left = 36.0;hud.lives_label.offset_top = 8.0
			hud.lives_label.offset_right = 118.0;hud.lives_label.offset_bottom = 39.0
		var bt_d: Label = hud.lives_panel.get_node_or_null("BossThresholdLabel") as Label
		if bt_d != null:
			bt_d.position = Vector2(36.0, 38.0);bt_d.size = Vector2(82.0, 18.0)
			bt_d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bt_d.add_theme_font_size_override("font_size", FontStyles.sz(10, 11, 12))
	rx -= 130.0
	if hud.weather_pill:
		hud.weather_pill.apply_mobile_layout(false)
		var lh: float = (hud.lives_panel.offset_bottom - hud.lives_panel.offset_top) if hud.lives_panel != null else 62.0
		var wp_x: float = (hud.lives_panel.offset_left - hud.weather_pill.size.x - 8.0) if hud.lives_panel != null else (vw - sr - 400.0)
		var wp_y: float = (hud.lives_panel.offset_top + (lh - hud.weather_pill.size.y) * 0.5) if hud.lives_panel != null else (15.0 + st)
		hud.weather_pill.position = Vector2(wp_x, wp_y)
	HudWidgetHelper.place_minimalist_pill(hud)
	if hud.brain_hud_panel:
		hud.brain_hud_panel.visible = false
	if hud._gold_panel:
		hud._gold_panel.visible = false
		hud._gold_panel.position = Vector2(rx - 98.0, 10.0 + st);hud._gold_panel.size = Vector2(98, 62)
		if hud._gold_label:
			hud._gold_label.position = Vector2(36, 12);hud._gold_label.size = Vector2(56, 38)
	if hud.wave_meter:
		hud.wave_meter.position = Vector2(vw - sr - 372.0, vh - sb - 58.0)
	sync_desktop_tool_dock(hud)
	BattleHintLaneHelper.layout(hud)
	BattleHintLaneHelper.sync(hud)
