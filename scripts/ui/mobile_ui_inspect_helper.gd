extends RefCounted
class_name MobileUiInspectHelper




static func apply_main_menu_mobile(mm: MainMenu) -> void :
	if mm == null or not is_instance_valid(mm):
		return
	var mob: = PlatformProfile.is_mobile()
	var iz_btn: = mm._izombie_slab_btn
	if iz_btn != null:
		if mob:
			iz_btn.disabled = true
			iz_btn.modulate = Color(0.88, 0.88, 0.94, 0.90)
			iz_btn.tooltip_text = ""
			MainMenuDecorHelper.attach_lock_icon(iz_btn, true, 28.0)
		else:
			iz_btn.disabled = false
			iz_btn.modulate = Color.WHITE
			iz_btn.tooltip_text = ""
			MainMenuDecorHelper.attach_lock_icon(iz_btn, false, 28.0)
	var save_btn: = mm.get_node_or_null("SaveManagerButton") as Button
	if save_btn == null:
		save_btn = Button.new(); save_btn.name = "SaveManagerButton"
		save_btn.position = Vector2(86.0, 352.0); save_btn.size = Vector2(236.0, 54.0); save_btn.text = "存档管理"
		mm.add_child(save_btn)
		MainMenuDecorHelper.apply_hanging_wood_button(save_btn, MainMenuDecorHelper.WOOD_PLANK_PATH, 0.24, 20, -1.0, 4.0)
		save_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); SaveManagerOverlay.open(mm, mm._refresh_save_state, false))
	save_btn.visible = mob
	var ver_lbl: = mm.get_node_or_null("VersionLabel") as Label
	if ver_lbl != null:
		ver_lbl.position = Vector2(18.0, 686.0)


static func handle_hero_pool_tap(ui: HeroSelectUI, pid: String) -> bool:
	if not PlatformProfile.is_touch_ui() or ui == null:
		return false
	ui._preview_plant_id = pid
	Sfx.play("ui_click", 0.04)
	StarterAlmanacPanel.render_plant_almanac(ui._almanac_panel, pid, ui.selected_brain_id, ui.selected_difficulty_id, ui.selected_plants, DataRegistry)
	attach_hero_confirm_button(ui, pid)
	StarterPoolGestureController.set_selection(ui._pool_grid, pid)
	return true


static func attach_hero_confirm_button(ui: HeroSelectUI, pid: String) -> void :
	if ui == null or ui._almanac_panel == null or pid == "":
		return
	var old: = ui._almanac_panel.get_node_or_null("MobileAddConfirmBtn")
	if old != null:
		ui._almanac_panel.remove_child(old); old.queue_free()
	if not PlatformProfile.is_touch_ui():
		return
	var pd: = DataRegistry.get_plant(pid)
	if pd == null:
		return
	var check: = StarterShopService.can_buy_starter_plant(ui.selected_brain_id, ui.selected_difficulty_id, ui.selected_plants, pid, pd, DataRegistry)
	if not bool(check["ok"]) or (ui.draft_mode and not ui._draft_pool.is_empty() and not (pid in ui._draft_pool)):
		return
	for ch in ui._almanac_panel.get_children():
		if ch is Label and (ch as Control).position.y >= 355.0:
			(ch as Control).visible = false
	var price: = StarterShopService.get_plant_starter_price(pd)
	var btn: = Button.new()
	btn.name = "MobileAddConfirmBtn"
	btn.position = Vector2(36.0, 354.0)
	btn.size = Vector2(322.0, 48.0)
	btn.text = "+ 加入 %dG" % price
	btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
	btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_cta_button_style(btn)
	btn.pressed.connect( func() -> void :
		ui._preview_plant_id = pid
		ui._confirm_add_plant(pid)
	)
	ui._almanac_panel.add_child(btn)


static func attach_offer_inspect(shop_ui: ShopUI, card: Panel, offer: Dictionary, card_w: float) -> void :
	if shop_ui == null or card == null:
		return
	var touch: bool = PlatformProfile.is_touch_ui()
	var spot: = Button.new()
	spot.name = "MobileInspectHotspot" if touch else "OfferInspectHotspot"
	spot.position = Vector2(6.0, 18.0)
	spot.size = Vector2(card_w - 12.0, 210.0)
	spot.flat = true
	spot.focus_mode = Control.FOCUS_NONE
	var esb: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		spot.add_theme_stylebox_override(st, esb)
	spot.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.04)
		show_shop_offer_detail(shop_ui, offer)
	)
	card.add_child(spot)
	if not touch:
		return

	var hint: = Label.new()
	hint.name = "MobileInspectBadge"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.clip_text = true
	hint.custom_minimum_size = Vector2.ZERO
	var hsb: = StyleBoxFlat.new()
	hsb.bg_color = Color(0.14, 0.10, 0.05, 0.88)
	hsb.border_color = Color(0.92, 0.78, 0.36, 0.86)
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(8)
	hint.add_theme_stylebox_override("normal", hsb)
	hint.add_theme_font_size_override("font_size", FontStyles.sz(13, 15, 16))
	hint.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80, 1.0))
	hint.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	hint.add_theme_constant_override("outline_size", 2)
	hint.position = Vector2(card_w * 0.5 - 38.0, 204.0)
	hint.size = Vector2(76.0, 24.0)
	hint.text = "ⓘ 详情"
	card.add_child(hint)


static func show_shop_offer_detail(shop_ui: ShopUI, offer: Dictionary) -> Control:
	if shop_ui == null:
		return null
	var old: = shop_ui.get_node_or_null("ShopOfferDetailOverlay")
	if old != null:
		old.queue_free()
	return ShopDetailAlmanacHelper.build_offer_detail_overlay(shop_ui, offer)


static func handle_shop_notification(shop_ui: ShopUI, what: int) -> void :
	if shop_ui == null:
		return
	if what == Node.NOTIFICATION_WM_CLOSE_REQUEST or what == Node.NOTIFICATION_APPLICATION_PAUSED:
		SaveLifecycleHelper.on_app_background(shop_ui.get_tree(), "shop", shop_ui.current_offers)
	elif what == Node.NOTIFICATION_WM_GO_BACK_REQUEST:
		var det: = shop_ui.get_node_or_null("ShopOfferDetailOverlay")
		if det != null:
			det.queue_free()
			return
		if MobileViewportHelper.close_top_overlay_in(shop_ui):
			return
		if shop_ui.level_up_overlay != null and shop_ui.level_up_overlay.visible:
			return
		shop_ui._on_save_exit_pressed()


static func open_map_settings(ui: Control) -> void :
	if ui == null:
		return
	Sfx.play("ui_click", 0.04)
	var sm: = ui.get_node_or_null("MapSettingsMenu") as SettingsMenu
	if sm == null or not is_instance_valid(sm):
		var scene: = load("res://scenes/ui/settings_menu.tscn") as PackedScene
		if scene == null:
			return
		sm = scene.instantiate() as SettingsMenu
		sm.name = "MapSettingsMenu"
		ui.add_child(sm)
	sm.show_menu(false)
