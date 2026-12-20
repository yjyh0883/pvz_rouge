extends RefCounted
class_name MobileHudLayoutHelper

## PvZ2 风格移动端战斗 HUD 布局器（左侧安全区竖排大卡槽 + 极简顶栏 + 右下拇指工具区 + 底中波次条）

const CARD_W := 82.0
const CARD_H := 62.0
const DOCK_W := 96.0
const TOOL_SZ := 64.0


static func apply_mobile_layout(hud: HUD) -> void:
	if hud == null:
		return
	var vp := hud.get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw := maxf(1280.0, vsz.x)
	var vh := maxf(720.0, vsz.y)
	var sm := PlatformProfile.get_safe_margins_viewport(vp)
	var sl := float(sm["left"])
	var st := float(sm["top"])
	var sr := float(sm["right"])
	var sb := float(sm["bottom"])

	# 1. 左上紧凑阳光徽章（仅显示 SeedBankPanel 左侧阳光槽）
	if hud.seed_bank_panel:
		hud.seed_bank_panel.offset_left = sl + 8.0
		hud.seed_bank_panel.offset_top = st + 4.0
		hud.seed_bank_panel.offset_right = sl + 96.0
		hud.seed_bank_panel.offset_bottom = st + 92.0
	if hud.plant_cards_container:
		hud.plant_cards_container.visible = false

	# 2. 左侧 PvZ2 竖排可滑大卡槽
	var dock := _ensure_seed_dock(hud)
	var cards_vbox := dock.get_node_or_null("Scroll/CardsVBox") as VBoxContainer
	var is_conv := hud.is_conveyor_active()
	dock.visible = not is_conv
	dock.position = Vector2(sl + 8.0, st + 96.0)
	dock.size = Vector2(DOCK_W, maxf(240.0, vh - st - sb - 106.0))
	var scroll := dock.get_node_or_null("Scroll") as ScrollContainer
	if scroll:
		scroll.size = Vector2(DOCK_W - 6.0, dock.size.y - 8.0)
	if cards_vbox != null:
		for c in hud.plant_cards:
			if c == null or not is_instance_valid(c):
				continue
			if c.get_parent() != cards_vbox:
				c.reparent(cards_vbox, false)
			c.apply_card_width(CARD_W, CARD_H)
			c.refresh_hotkey()

	# 3. 右上极简状态条（安全区内右对齐）
	var rx := vw - sr - 8.0
	if hud.menu_button:
		hud.menu_button.offset_left = rx - 66.0; hud.menu_button.offset_right = rx
		hud.menu_button.offset_top = st + 8.0; hud.menu_button.offset_bottom = st + 64.0
		rx -= 72.0
	if hud.pause_button:
		hud.pause_button.offset_left = rx - 56.0; hud.pause_button.offset_right = rx
		hud.pause_button.offset_top = st + 8.0; hud.pause_button.offset_bottom = st + 64.0
		rx -= 62.0
	if hud.speed_button:
		hud.speed_button.offset_left = rx - 58.0; hud.speed_button.offset_right = rx
		hud.speed_button.offset_top = st + 8.0; hud.speed_button.offset_bottom = st + 64.0
		rx -= 66.0
	if hud.lives_panel:
		hud.lives_panel.offset_left = rx - 92.0; hud.lives_panel.offset_right = rx
		hud.lives_panel.offset_top = st + 6.0; hud.lives_panel.offset_bottom = st + 66.0
		if hud.lives_label:
			hud.lives_label.anchor_left = 0.0; hud.lives_label.anchor_top = 0.0
			hud.lives_label.anchor_right = 0.0; hud.lives_label.anchor_bottom = 0.0
			hud.lives_label.offset_left = 40.0; hud.lives_label.offset_top = 12.0
			hud.lives_label.offset_right = 86.0; hud.lives_label.offset_bottom = 48.0
		rx -= 98.0
	if hud._gold_panel:
		hud._gold_panel.position = Vector2(rx - 96.0, st + 6.0)
		hud._gold_panel.size = Vector2(96.0, 60.0)
		if hud._gold_label:
			hud._gold_label.position = Vector2(36.0, 12.0); hud._gold_label.size = Vector2(54.0, 36.0)
	if hud.brain_hud_panel:
		hud.brain_hud_panel.visible = false
	if hud.weather_pill:
		hud.weather_pill.position = Vector2(vw - sr - hud.weather_pill.size.x - 8.0, st + 76.0)
	if hud._minimalist_pill:
		hud._minimalist_pill.position = Vector2(vw - sr - hud._minimalist_pill.size.x - 8.0, st + 112.0)

	# 4. 右下拇指工具区（手套 / 缓时 / 铲子 + 动态取消浮标）
	var ty := vh - sb - 134.0
	if hud.shovel_button:
		hud.shovel_button.offset_left = vw - sr - TOOL_SZ - 12.0
		hud.shovel_button.offset_right = vw - sr - 12.0
		hud.shovel_button.offset_top = ty
		hud.shovel_button.offset_bottom = ty + TOOL_SZ
	if hud.tactical_bar:
		hud.tactical_bar.set_mobile_thumb_size(TOOL_SZ)
		hud.tactical_bar.position = Vector2(sl + DOCK_W + 14.0, vh - sb - 148.0)
		hud.tactical_bar.refresh_hotkey_labels()
	if hud.top_tools_bar:
		hud.top_tools_bar.add_theme_constant_override("separation", 8)
		var bar_w := TOOL_SZ * 2.0 + 8.0
		hud.top_tools_bar.offset_left = vw - sr - TOOL_SZ - 20.0 - bar_w
		hud.top_tools_bar.offset_right = vw - sr - TOOL_SZ - 20.0
		hud.top_tools_bar.offset_top = ty
		hud.top_tools_bar.offset_bottom = ty + TOOL_SZ
	var cancel_btn := _ensure_cancel_btn(hud)
	cancel_btn.position = Vector2(vw - sr - 108.0, ty - 52.0)
	cancel_btn.size = Vector2(96.0, 44.0)
	MobileTouchHelper.sync_mobile_cancel_btn(hud)

	# 5. 底中波次进度条 & 左侧副工具条避让挖孔和竖卡栏
	if hud.wave_meter:
		hud.wave_meter.position = Vector2((vw - 360.0) * 0.5, vh - sb - 54.0)
	if hud.zen_bar:
		hud.zen_bar.position = Vector2(sl + DOCK_W + 14.0, st + 104.0)
		hud.zen_bar.refresh_hotkey_labels()


static func ensure_desktop_cards_restored(hud: HUD) -> void:
	if hud == null:
		return
	var dock := hud.get_node_or_null("MobileSeedDock") as Control
	if dock != null:
		dock.visible = false
	var cancel_btn := hud.get_node_or_null("MobileCancelBtn") as Control
	if cancel_btn != null:
		cancel_btn.visible = false
	if hud.plant_cards_container:
		hud.plant_cards_container.visible = true
		for c in hud.plant_cards:
			if c != null and is_instance_valid(c) and c.get_parent() != hud.plant_cards_container:
				c.reparent(hud.plant_cards_container, false)
	if hud.seed_bank_panel:
		hud.seed_bank_panel.offset_top = 4.0
		hud.seed_bank_panel.offset_bottom = 94.0
	if hud.zen_bar:
		hud.zen_bar.position = Vector2(8.0, 146.0)
		hud.zen_bar.refresh_hotkey_labels()
	if hud.wave_meter:
		hud.wave_meter.position = Vector2(908.0, 662.0)


static func _ensure_seed_dock(hud: HUD) -> Panel:
	var existing := hud.get_node_or_null("MobileSeedDock") as Panel
	if existing != null:
		return existing
	var panel := Panel.new()
	panel.name = "MobileSeedDock"
	panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.22, 0.14, 0.08, 0.90), Color(0.62, 0.42, 0.22, 0.95)))
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = Vector2(3.0, 4.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	panel.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.name = "CardsVBox"
	vb.add_theme_constant_override("separation", 5)
	scroll.add_child(vb)
	hud.add_child(panel)
	return panel


static func _ensure_cancel_btn(hud: HUD) -> Button:
	var existing := hud.get_node_or_null("MobileCancelBtn") as Button
	if existing != null:
		return existing
	var btn := Button.new()
	btn.name = "MobileCancelBtn"
	btn.text = "✕ 取消"
	btn.visible = false
	btn.add_theme_font_size_override("font_size", 15)
	PauseMenu.apply_pvz_stone_button(btn, Color(1.0, 0.80, 0.62), Color(1.0, 0.92, 0.72), true)
	btn.pressed.connect(func() -> void:
		if hud.game_manager:
			hud.game_manager.cancel_active_tool()
	)
	hud.add_child(btn)
	return btn
