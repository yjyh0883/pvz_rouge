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
			iz_btn.modulate = Color(0.76, 0.76, 0.82, 0.76)
			iz_btn.tooltip_text = "移动端暂未开放"
			MainMenuDecorHelper.apply_carved_slab_button(iz_btn, MainMenu.SLAB_BOT, MainMenu.SLAB_BOT_HL, "我是僵尸", 7.9, 36, -2.0)
			MainMenuDecorHelper.attach_lock_icon(iz_btn, true, 28.0)
		else:
			iz_btn.disabled = false
			iz_btn.modulate = Color.WHITE
			iz_btn.tooltip_text = str(GameModeCatalog.get_mode(GameModeCatalog.MODE_I_ZOMBIE).get("tooltip", ""))
			MainMenuDecorHelper.attach_lock_icon(iz_btn, false, 28.0)
	var log_btn: = mm.get_node_or_null("OpenTelemetryButton") as Control
	if log_btn != null:
		log_btn.visible = not mob
	var ver_lbl: = mm.get_node_or_null("VersionLabel") as Label
	if ver_lbl != null:
		ver_lbl.position = Vector2(18.0, 686.0)


static func handle_hero_pool_tap(ui: HeroSelectUI, pid: String) -> bool:
	if not PlatformProfile.is_touch_ui() or ui == null:
		return false
	if ui._preview_plant_id != pid:
		ui._preview_plant_id = pid
		Sfx.play("ui_click", 0.04)
		StarterAlmanacPanel.render_plant_almanac(ui._almanac_panel, pid, ui.selected_brain_id, ui.selected_difficulty_id, ui.selected_plants, DataRegistry)
		attach_hero_confirm_button(ui, pid)
		return true
	return false


static func attach_hero_confirm_button(ui: HeroSelectUI, pid: String) -> void :
	if ui == null or ui._almanac_panel == null or pid == "":
		return
	var old: = ui._almanac_panel.get_node_or_null("MobileAddConfirmBtn")
	if old != null:
		old.queue_free()
	if not PlatformProfile.is_touch_ui():
		return
	var pd: = DataRegistry.get_plant(pid)
	if pd == null:
		return
	var check: = StarterShopService.can_buy_starter_plant(ui.selected_brain_id, ui.selected_difficulty_id, ui.selected_plants, pid, pd, DataRegistry)
	if not bool(check["ok"]):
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
		ui._on_add_plant(pid)
	)
	ui._almanac_panel.add_child(btn)


static func attach_offer_inspect(shop_ui: ShopUI, card: Panel, offer: Dictionary, card_w: float) -> void :
	if not PlatformProfile.is_touch_ui() or shop_ui == null or card == null:
		return
	var spot: = Button.new()
	spot.name = "MobileInspectHotspot"
	spot.position = Vector2(6.0, 18.0)
	spot.size = Vector2(card_w - 12.0, 162.0)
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

	var hint: = Label.new()
	hint.name = "MobileInspectBadge"
	hint.text = "ⓘ 详情"
	hint.position = Vector2(6.0, 158.0)
	hint.size = Vector2(card_w - 12.0, 22.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", FontStyles.sz(13, 14))
	hint.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0, 0.92))
	card.add_child(hint)


static func show_shop_offer_detail(shop_ui: ShopUI, offer: Dictionary) -> Control:
	if shop_ui == null:
		return null
	var old: = shop_ui.get_node_or_null("ShopOfferDetailOverlay")
	if old != null:
		old.queue_free()

	var root: = Control.new()
	root.name = "ShopOfferDetailOverlay"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 90
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	shop_ui.add_child(root)

	var dim: = Button.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.flat = true
	dim.focus_mode = Control.FOCUS_NONE
	var dsb: = StyleBoxFlat.new()
	dsb.bg_color = Color(0.02, 0.03, 0.02, 0.68)
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dsb)
	dim.pressed.connect( func() -> void : root.queue_free())
	root.add_child(dim)

	var vp: = shop_ui.get_viewport()
	var vsz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var card: = Panel.new()
	card.size = Vector2(680.0, 360.0)
	card.position = Vector2(roundf((vsz.x - 680.0) * 0.5), roundf((vsz.y - 360.0) * 0.5))
	card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.92, 0.72, 0.24, 1.0)))
	root.add_child(card)

	var is_plant: = str(offer.get("kind", "")) == "plant"
	var title_txt: = str(offer.get("name", ""))
	var desc_txt: = ""
	var tags_txt: = ""
	var tex: Texture2D = null
	var rar_meta: = StarterShopService.get_rarity_meta(str(offer.get("rarity", "common")))
	if is_plant:
		var pid: = str(offer.get("plant_id", ""))
		var pd: = DataRegistry.get_plant(pid)
		tex = VisualAssets.get_plant_portrait(pid)
		if pd != null:
			title_txt = "%s [%s · %d☀]" % [pd.plant_name, str(rar_meta["label"]), pd.sun_cost]
			desc_txt = pd.description
			tags_txt = "标签：" + " / ".join(pd.tags)
			var slot_idx: = RunData.find_plant_slot(pid)
			if slot_idx >= 0:
				var sl: = PlantGrowthService.normalize_slot(RunData.deck[slot_idx])
				desc_txt += "\n" + PlantGrowthService.format_upgrade_preview(pid, int(sl["star"]), int(sl["exp"]), int(offer.get("exp_gain", 1)))
	else:
		var it: = DataRegistry.get_item(str(offer.get("item_id", "")))
		tex = VisualAssets.get_texture(str(offer.get("icon_path", "res://assets/ui/icon_upgrade.png")))
		if it != null:
			title_txt = "%s [%s]" % [it.item_name, str(rar_meta["label"])]
			desc_txt = it.description
			tags_txt = "协同标签：" + " / ".join(it.synergy_tags)

	var ico: = TextureRect.new()
	ico.position = Vector2(24.0, 22.0);ico.size = Vector2(82.0, 82.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = tex
	card.add_child(ico)

	var t_lbl: = Label.new()
	t_lbl.position = Vector2(120.0, 24.0);t_lbl.size = Vector2(536.0, 60.0); t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.text = title_txt
	t_lbl.add_theme_font_size_override("font_size", FontStyles.sz(22, 24))
	t_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	FontStyles.apply_title(t_lbl)
	card.add_child(t_lbl)

	var tg_lbl: = Label.new()
	tg_lbl.position = Vector2(120.0, 84.0);tg_lbl.size = Vector2(536.0, 40.0);tg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tg_lbl.text = tags_txt
	tg_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 16))
	tg_lbl.add_theme_color_override("font_color", Color(0.68, 0.95, 0.72))
	card.add_child(tg_lbl)

	var d_scroll: = ScrollContainer.new()
	d_scroll.position = Vector2(24.0, 130.0);d_scroll.size = Vector2(632.0, 146.0)
	d_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(d_scroll)
	var d_lbl: = Label.new()
	d_lbl.custom_minimum_size = Vector2.ZERO
	d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_lbl.text = desc_txt
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_lbl.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
	d_lbl.add_theme_color_override("font_color", FontStyles.INK_DARK_PRIMARY)
	d_scroll.add_child(d_lbl)

	var ok_btn: = Button.new()
	ok_btn.position = Vector2(230.0, 294.0);ok_btn.size = Vector2(220.0, 48.0)
	ok_btn.text = "知道了"
	ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 19))
	VisualAssets.apply_stone_button_style(ok_btn)
	ok_btn.pressed.connect( func() -> void : root.queue_free())
	card.add_child(ok_btn)
	return root


static func handle_shop_notification(shop_ui: ShopUI, what: int) -> void :
	if shop_ui == null:
		return
	if what == Node.NOTIFICATION_WM_CLOSE_REQUEST:
		if not RunData.current_map.is_empty():
			RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", shop_ui.current_offers)
		else:
			TravelBattleBridge.handle_shop_autosave(RunData, shop_ui.current_offers)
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
