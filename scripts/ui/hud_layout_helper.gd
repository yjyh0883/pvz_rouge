extends RefCounted
class_name HudLayoutHelper




static func apply_top_bar_layout(hud: HUD) -> void :
	if hud == null:
		return
	if PlatformProfile.is_mobile():
		MobileHudLayoutHelper.apply_mobile_layout(hud)
		return
	MobileHudLayoutHelper.ensure_desktop_cards_restored(hud)
	var count: = maxi(1, hud.plant_cards.size())
	var card_w: = 58.0 if count <= 8 else (52.0 if count == 9 else 47.0)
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

	var sh_w: = 46.0 if compact else 52.0
	var gap: = 3.0 if compact else 4.0
	var is_conv: = hud.is_conveyor_active()
	if is_conv and hud.conveyor_bar != null:
		hud.conveyor_bar.position = Vector2(sl + 10.0, st + 6.0)
	var left_right: = (hud.conveyor_bar.position.x + hud.conveyor_bar.size.x) if is_conv else (hud.seed_bank_panel.offset_right if hud.seed_bank_panel else (sl + 520.0))
	if is_conv:
		sh_w = 52.0;gap = 6.0;compact = false
	var tool_gap: = 3.0 if compact else 4.0
	if hud.shovel_button:
		hud.shovel_button.offset_left = left_right + gap
		hud.shovel_button.offset_right = hud.shovel_button.offset_left + sh_w
		hud.shovel_button.offset_top = 14.0 + st
		hud.shovel_button.offset_bottom = 70.0 + st

	if hud.tactical_bar:
		hud.tactical_bar.set_compact(compact)
		hud.tactical_bar.position = TacticalHudBar.DOCK_POS + Vector2(sl, st)
	if hud.top_tools_bar:
		var tb_left: = (hud.shovel_button.offset_right if hud.shovel_button else (left_right + sh_w)) + tool_gap
		hud.top_tools_bar.add_theme_constant_override("separation", int(tool_gap))
		hud.top_tools_bar.offset_left = tb_left
		hud.top_tools_bar.offset_right = tb_left + sh_w * 2.0 + tool_gap
		hud.top_tools_bar.offset_top = 14.0 + st
		hud.top_tools_bar.offset_bottom = 70.0 + st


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
		hud.speed_button.offset_left = rx - 58.0;hud.speed_button.offset_right = rx
		hud.speed_button.offset_top = 14.0 + st;hud.speed_button.offset_bottom = 68.0 + st
	rx -= 66.0
	if hud.lives_panel:
		hud.lives_panel.offset_left = rx - 94.0;hud.lives_panel.offset_right = rx
		hud.lives_panel.offset_top = 10.0 + st;hud.lives_panel.offset_bottom = 72.0 + st
		if hud.lives_label:
			hud.lives_label.anchor_left = 0.0;hud.lives_label.anchor_top = 0.0
			hud.lives_label.anchor_right = 0.0;hud.lives_label.anchor_bottom = 0.0
			hud.lives_label.offset_left = 40.0;hud.lives_label.offset_top = 12.0
			hud.lives_label.offset_right = 88.0;hud.lives_label.offset_bottom = 50.0
	rx -= 102.0
	if hud.brain_hud_panel:
		hud.brain_hud_panel.visible = false
	if hud._gold_panel:
		hud._gold_panel.position = Vector2(rx - 98.0, 10.0 + st);hud._gold_panel.size = Vector2(98, 62)
		if hud._gold_label:
			hud._gold_label.position = Vector2(36, 12);hud._gold_label.size = Vector2(56, 38)
	if hud.wave_meter:
		hud.wave_meter.position = Vector2(vw - sr - 372.0, vh - sb - 58.0)
