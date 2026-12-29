extends RefCounted
class_name ShopThemeHelper



const BG_DAY: = "res://assets/ui/store/store_bg_day.jpg"
const BG_NIGHT: = "res://assets/ui/store/store_bg_night.jpg"
const CAR_OPEN: = "res://assets/ui/store/dave_car_open.png"
const CAR_CLOSED: = "res://assets/ui/store/dave_car_closed.png"
const SIGN_TEX: = "res://assets/ui/store/store_sign.png"
const PRICE_TAG_TEX: = "res://assets/ui/store/store_price_tag.png"
const BUBBLE_TEX: = "res://assets/ui/store/store_speech_bubble.png"
const COIN_BANK_TEX: = "res://assets/ui/store/coin_bank.png"
const LOCK_TEX: = "res://assets/ui/store/lock.png"
const LOCK_OPEN_TEX: = "res://assets/ui/store/lock_open.png"
const WALLNUT_AID_TEX: = "res://assets/ui/store/first_aid_wallnut.png"
const MOWER_TEX: = "res://assets/ui/lawn_mower.png"


static func ensure_top_widgets(shop_ui: ShopUI) -> void :
	if shop_ui == null or shop_ui.top_bar == null:
		return
	if shop_ui._exp_bar == null:
		var bar: = ProgressBar.new()
		bar.name = "BrainExpBar"; bar.show_percentage = false; bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(242, 14); bar.position = Vector2(646, 34); bar.size = Vector2(242, 14)
		shop_ui.top_bar.add_child(bar); shop_ui._exp_bar = bar
	if shop_ui._gold_pill_lbl == null:
		var pill: = Panel.new(); pill.name = "GoldPill"
		pill.position = Vector2(422, 9); pill.size = Vector2(168, 40); pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.17, 0.06, 0.96), Color(0.96, 0.78, 0.2, 1.0), 8, 0, 0))
		var lbl: = Label.new(); lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT); lbl.offset_left = 30.0; lbl.offset_right = -6.0; lbl.text = "35 金币"
		_style_dark(lbl, 18, 20, Color(1.0, 0.92, 0.34), true, 3); pill.add_child(lbl)
		var coin_ico: = VisualAssets.make_icon("res://assets/ui/coin_gold.png", 22.0)
		coin_ico.position = Vector2(10, 9); pill.add_child(coin_ico)
		shop_ui.top_bar.add_child(pill); shop_ui._gold_pill_lbl = lbl


static func decorate_shop(shop_ui: ShopUI) -> void :
	if shop_ui == null:
		return
	var bg: = shop_ui.get_node_or_null("Background") as TextureRect
	if bg != null:
		var use_night: = RunData.current_act >= 3 or RunData.selected_theme_id == "mist_night"
		var bg_tex: = VisualAssets.get_texture(BG_NIGHT if use_night else BG_DAY)
		if bg_tex != null:
			bg.texture = bg_tex

	if shop_ui.shop_panel != null:
		var trunk: = shop_ui.shop_panel.get_node_or_null("DaveTrunkBg") as TextureRect
		if trunk == null:
			trunk = TextureRect.new()
			trunk.name = "DaveTrunkBg"
			trunk.position = Vector2(14, 52)
			trunk.size = Vector2(880, 300)
			trunk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			trunk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			trunk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			trunk.modulate = Color(1.0, 1.0, 1.0, 0.28)
			shop_ui.shop_panel.add_child(trunk)
			shop_ui.shop_panel.move_child(trunk, 0)
		trunk.texture = VisualAssets.get_texture(CAR_OPEN)

		var sign_r: = shop_ui.shop_panel.get_node_or_null("DaveSignIcon") as TextureRect
		if sign_r == null:
			sign_r = TextureRect.new()
			sign_r.name = "DaveSignIcon"
			sign_r.position = Vector2(14, 4)
			sign_r.size = Vector2(148, 42)
			sign_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sign_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sign_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shop_ui.shop_panel.add_child(sign_r)
		sign_r.texture = VisualAssets.get_texture(SIGN_TEX)

	if shop_ui.shop_title != null:
		shop_ui.shop_title.offset_left = 168.0
		shop_ui.shop_title.offset_right = 460.0
		shop_ui.shop_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_dark(shop_ui.shop_title, 18, 20, Color(1.0, 0.94, 0.62), true, 3)
	apply_readability(shop_ui)

	if shop_ui._gold_pill_lbl != null:
		_style_dark(shop_ui._gold_pill_lbl, 18, 20, Color(1.0, 0.92, 0.34), true, 3)

	if shop_ui.top_bar != null and shop_ui.next_wave_banner != null:
		var bubble: = shop_ui.top_bar.get_node_or_null("DaveBubbleIcon") as TextureRect
		if bubble == null:
			bubble = TextureRect.new()
			bubble.name = "DaveBubbleIcon"
			bubble.position = Vector2(898, 12)
			bubble.size = Vector2(34, 34)
			bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bubble.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shop_ui.top_bar.add_child(bubble)
		bubble.texture = VisualAssets.get_texture(BUBBLE_TEX)
		bubble.visible = false
		shop_ui.next_wave_banner.offset_left = 900.0


static func update_shop_visuals(shop_ui: ShopUI, offers: Array[Dictionary]) -> void :
	if shop_ui == null:
		return
	ShopPromoHelper.render_promo_banner(shop_ui, RunData)
	var all_sold: = not offers.is_empty()
	for o in offers:
		if not bool(o.get("sold", false)):
			all_sold = false
			break
	if shop_ui.shop_panel != null:
		var trunk: = shop_ui.shop_panel.get_node_or_null("DaveTrunkBg") as TextureRect
		if trunk != null:
			trunk.texture = VisualAssets.get_texture(CAR_CLOSED if all_sold else CAR_OPEN)
	if shop_ui.next_wave_banner != null:
		shop_ui.next_wave_banner.text = "已售罄" if all_sold else ""
		shop_ui.next_wave_banner.offset_left = 900.0
		var bubble: = shop_ui.top_bar.get_node_or_null("DaveBubbleIcon") as TextureRect if shop_ui.top_bar != null else null
		if bubble != null:
			bubble.visible = false


static func apply_enter_shop_relics(shop_ui: ShopUI) -> void :
	if shop_ui == null or not ItemRelicBonusHelper.can_trigger_dave_taco(RunData):
		return
	ItemRelicBonusHelper.mark_dave_taco_used(RunData)
	var healed: = RunData.heal_run_lives(1)
	var msg: = ""
	if healed > 0:
		msg = "首次进店回血 +1（%d/%d）" % [RunData.run_lives, RunModifierHelper.get_max_lives(RunData)]
	else:
		RunData.add_gold(15)
		msg = "生命已满，返还 +15G"
	FeedbackFX.spawn_buff_banner(shop_ui, "戴夫的墨西哥卷饼", msg, Color(1.0, 0.85, 0.35), VisualAssets.get_texture("res://assets/items/pvz/taco.png"))


static func _style_dark(lbl: Label, desk_px: int, mob_px: int, col: Color, is_title: bool, out_sz: int) -> void:
	if is_title:
		FontStyles.apply_title(lbl)
	else:
		FontStyles.apply_body(lbl)
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(desk_px, mob_px))
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	lbl.add_theme_constant_override("outline_size", out_sz)


static func _style_btn(btn: Button, desk_px: int, mob_px: int, out_sz: int) -> void:
	if desk_px >= 18:
		FontStyles.apply_title(btn)
	else:
		FontStyles.apply_body(btn)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(desk_px, mob_px))
	btn.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", out_sz)


static func _style_logistics_btn(btn: Button) -> void:
	if btn == null:
		return
	btn.add_theme_color_override("font_disabled_color", Color(0.90, 0.88, 0.82, 0.96))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)


static func apply_readability(shop_ui: ShopUI) -> void :
	if shop_ui == null:
		return
	if shop_ui.wave_status_label != null:
		_style_dark(shop_ui.wave_status_label, 18, 19, Color(1.0, 0.93, 0.42), true, 2)
	if shop_ui.brain_label != null:
		_style_dark(shop_ui.brain_label, 17, 18, Color(1.0, 0.90, 0.94), true, 2)
	if shop_ui.next_wave_banner != null:
		_style_dark(shop_ui.next_wave_banner, 15, 16, Color(0.80, 0.98, 0.72), false, 2)
	if shop_ui.stats_list_label != null:
		_style_dark(shop_ui.stats_list_label, 17, 18, FontStyles.INK_DARK_PRIMARY, false, 1)
	if shop_ui.items_count_label != null:
		_style_dark(shop_ui.items_count_label, 14, 15, FontStyles.INK_DARK_SECONDARY, false, 1)
	if shop_ui.level_up_title != null:
		_style_dark(shop_ui.level_up_title, 26, 26, Color(1.0, 0.92, 0.36), true, 3)
	if shop_ui.reroll_button != null:
		_style_btn(shop_ui.reroll_button, 15, 17, 2)
	if shop_ui.save_exit_button != null:
		_style_btn(shop_ui.save_exit_button, 15, 17, 2)
	if shop_ui.next_wave_button != null:
		_style_btn(shop_ui.next_wave_button, 24, 24, 3)
	if shop_ui._exp_bar != null:
		var bs: = VisualAssets.make_health_bar_styles(Color(0.44, 0.92, 0.48, 0.96))
		var bg_sb: = bs["background"] as StyleBoxFlat
		if bg_sb != null:
			bg_sb.bg_color = Color(0.18, 0.14, 0.10, 0.96)
			bg_sb.border_color = Color(0.76, 0.56, 0.28, 0.95)
			bg_sb.set_border_width_all(2); bg_sb.set_corner_radius_all(4)
			bg_sb.content_margin_top = 0; bg_sb.content_margin_bottom = 0
		var fl_sb: = bs["fill"] as StyleBoxFlat
		if fl_sb != null:
			fl_sb.set_corner_radius_all(3)
			fl_sb.content_margin_top = 0; fl_sb.content_margin_bottom = 0
		shop_ui._exp_bar.add_theme_stylebox_override("background", bs["background"])
		shop_ui._exp_bar.add_theme_stylebox_override("fill", bs["fill"])


static func decorate_offer_card(card: Panel, lock_btn: Button, offer: Dictionary, price: int, sold: bool, card_w: float) -> void :
	if card != null and not sold:
		var pt := Panel.new()
		pt.name = "PriceTagBg"
		pt.position = Vector2(card_w - 64.0, 14.0)
		pt.size = Vector2(56.0, 24.0)
		pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pt.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.99, 0.89, 0.38, 0.98), Color(0.56, 0.34, 0.08, 1.0), 1, 5))
		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.text = "%dG" % price
		FontStyles.apply_clean_ink(lbl, FontStyles.INK_PARCHMENT_PRIMARY, -1, true)
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
		pt.add_child(lbl)
		card.add_child(pt)
		var orig_price: int = int(offer.get("orig_price", price))
		if orig_price > price:
			var sbg := Panel.new(); sbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sbg.position = Vector2(card_w - 64.0, 40.0); sbg.size = Vector2(56.0, 22.0)
			sbg.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(Color(0.18, 0.10, 0.05, 0.92), Color(0.68, 0.44, 0.18, 0.85), 1, 4))
			card.add_child(sbg)
			var st := RichTextLabel.new(); st.name = "OrigPriceStrike"
			st.bbcode_enabled = true; st.fit_content = false; st.scroll_active = false; st.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st.position = Vector2(card_w - 64.0, 39.0); st.size = Vector2(56.0, 24.0)
			st.add_theme_font_size_override("normal_font_size", FontStyles.sz(13, 18, 18))
			st.text = "[center][color=#f4ead2]%dG[/color][/center]" % orig_price
			var slash := ColorRect.new(); slash.name = "RedStrikeLine"
			slash.position = Vector2(5.0, 12.0); slash.size = Vector2(46.0, 2.5); slash.rotation = -0.14
			slash.color = Color(0.96, 0.24, 0.18, 0.96); slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			st.add_child(slash); card.add_child(st)
		ShopOfferPreviewHelper.attach_card_preview(card, offer, card_w)
		ShopPromoHelper.decorate_promo_badge(card, offer, card_w)
	if lock_btn != null and not BrainTraitService.is_shop_lock_disabled(RunData):
		var is_locked: = bool(offer.get("locked", false))
		var ltex: = VisualAssets.get_texture(LOCK_TEX if is_locked else LOCK_OPEN_TEX)
		if ltex != null:
			lock_btn.icon = ltex
			lock_btn.expand_icon = true
			lock_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock_btn.text = ""
		UiLockIconHelper.tighten_button_margins(lock_btn, 5, 4)
		lock_btn.add_theme_constant_override("icon_max_width", 24)


static func decorate_logistics_buttons(m_btn: Button, h_btn: Button) -> void :
	if m_btn != null:
		m_btn.icon = VisualAssets.get_texture(MOWER_TEX); m_btn.expand_icon = true; _style_logistics_btn(m_btn)
	if h_btn != null:
		h_btn.icon = VisualAssets.get_texture("res://assets/ui/icon_heart.png"); h_btn.expand_icon = true; _style_logistics_btn(h_btn)


static func build_logistics_box(stats_panel: Control) -> Container:
	if stats_panel.get_node_or_null("CampDivider") == null:
		var div: = ColorRect.new(); div.name = "CampDivider"
		div.position = Vector2(16, 52); div.size = Vector2(284, 2)
		div.color = Color(0.64, 0.45, 0.18, 0.55); div.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_panel.add_child(div)
	var grid: = GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 12)
	grid.position = Vector2(16, 64); grid.size = Vector2(284, 444)
	stats_panel.add_child(grid)
	return grid


static func apply_mobile_logistics_button(btn: Button) -> void:
	_style_logistics_btn(btn)
	if not PlatformProfile.is_mobile(): return
	btn.custom_minimum_size = Vector2(134, 52)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	UiLockIconHelper.tighten_button_margins(btn, 6, 4)


static func apply_mobile_logistics_buttons(m_btn: Button, h_btn: Button, _need_heal: bool, _heal_cost: int) -> void:
	if not PlatformProfile.is_mobile(): return
	for btn in [m_btn, h_btn]:
		apply_mobile_logistics_button(btn)
		btn.add_theme_constant_override("icon_max_width", 22)
