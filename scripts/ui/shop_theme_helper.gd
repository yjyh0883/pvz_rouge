extends RefCounted
class_name ShopThemeHelper

## 戴夫后备箱商店主题美化、招牌/金币框/价格牌/锁图标装饰及入店遗物结算

const BG_DAY := "res://assets/ui/store/store_bg_day.jpg"
const BG_NIGHT := "res://assets/ui/store/store_bg_night.jpg"
const CAR_OPEN := "res://assets/ui/store/dave_car_open.png"
const CAR_CLOSED := "res://assets/ui/store/dave_car_closed.png"
const SIGN_TEX := "res://assets/ui/store/store_sign.png"
const PRICE_TAG_TEX := "res://assets/ui/store/store_price_tag.png"
const BUBBLE_TEX := "res://assets/ui/store/store_speech_bubble.png"
const COIN_BANK_TEX := "res://assets/ui/store/coin_bank.png"
const LOCK_TEX := "res://assets/ui/store/lock.png"
const LOCK_OPEN_TEX := "res://assets/ui/store/lock_open.png"
const WALLNUT_AID_TEX := "res://assets/ui/store/first_aid_wallnut.png"
const MOWER_TEX := "res://assets/ui/lawn_mower.png"


static func decorate_shop(shop_ui: ShopUI) -> void:
	if shop_ui == null:
		return
	var bg := shop_ui.get_node_or_null("Background") as TextureRect
	if bg != null:
		var use_night := RunData.current_act >= 3 or RunData.selected_theme_id == "mist_night"
		var bg_tex := VisualAssets.get_texture(BG_NIGHT if use_night else BG_DAY)
		if bg_tex != null:
			bg.texture = bg_tex

	if shop_ui.shop_panel != null:
		var trunk := shop_ui.shop_panel.get_node_or_null("DaveTrunkBg") as TextureRect
		if trunk == null:
			trunk = TextureRect.new()
			trunk.name = "DaveTrunkBg"
			trunk.position = Vector2(14, 48)
			trunk.size = Vector2(880, 284)
			trunk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			trunk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			trunk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			trunk.modulate = Color(1.0, 1.0, 1.0, 0.30)
			shop_ui.shop_panel.add_child(trunk)
			shop_ui.shop_panel.move_child(trunk, 0)
		trunk.texture = VisualAssets.get_texture(CAR_OPEN)

		var sign_r := shop_ui.shop_panel.get_node_or_null("DaveSignIcon") as TextureRect
		if sign_r == null:
			sign_r = TextureRect.new()
			sign_r.name = "DaveSignIcon"
			sign_r.position = Vector2(14, 4)
			sign_r.size = Vector2(154, 42)
			sign_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sign_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sign_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shop_ui.shop_panel.add_child(sign_r)
		sign_r.texture = VisualAssets.get_texture(SIGN_TEX)

	if shop_ui.shop_title != null:
		shop_ui.shop_title.offset_left = 176.0
		shop_ui.shop_title.offset_right = 496.0
		shop_ui.shop_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		shop_ui.shop_title.add_theme_font_size_override("font_size", 16)

	if shop_ui._gold_pill_lbl != null:
		var pill := shop_ui._gold_pill_lbl.get_parent() as Panel
		if pill != null and ResourceLoader.exists(COIN_BANK_TEX):
			pill.add_theme_stylebox_override("panel", VisualAssets.make_style_texture(COIN_BANK_TEX, 26, 6, 16, 6, 8, 2, 8, 2))
		shop_ui._gold_pill_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02))
		shop_ui._gold_pill_lbl.add_theme_constant_override("outline_size", 4)

	if shop_ui.top_bar != null and shop_ui.next_wave_banner != null:
		var bubble := shop_ui.top_bar.get_node_or_null("DaveBubbleIcon") as TextureRect
		if bubble == null:
			bubble = TextureRect.new()
			bubble.name = "DaveBubbleIcon"
			bubble.position = Vector2(772, 16)
			bubble.size = Vector2(38, 38)
			bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bubble.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bubble.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			shop_ui.top_bar.add_child(bubble)
		bubble.texture = VisualAssets.get_texture(BUBBLE_TEX)
		shop_ui.next_wave_banner.offset_left = 816.0


static func update_shop_visuals(shop_ui: ShopUI, offers: Array[Dictionary]) -> void:
	if shop_ui == null:
		return
	ShopLabModal.ensure_shop_buttons(shop_ui)
	var all_sold := not offers.is_empty()
	for o in offers:
		if not bool(o.get("sold", false)):
			all_sold = false
			break
	if shop_ui.shop_panel != null:
		var trunk := shop_ui.shop_panel.get_node_or_null("DaveTrunkBg") as TextureRect
		if trunk != null:
			trunk.texture = VisualAssets.get_texture(CAR_CLOSED if all_sold else CAR_OPEN)
	if shop_ui.next_wave_banner != null and not RunData.current_map.is_empty():
		if all_sold:
			shop_ui.next_wave_banner.text = "戴夫：这车全卖光啦！点击刷新或返回路线图继续推进！"
		elif "dave_taco" in RunData.owned_items:
			shop_ui.next_wave_banner.text = "戴夫：卷饼88折生效中！点锁头可把心仪货品免费留到下波！"
		elif RunData.run_lives <= 2:
			shop_ui.next_wave_banner.text = "戴夫：大脑生命告急！右下角可以购买坚果急救包回血哦！"
		else:
			shop_ui.next_wave_banner.text = "戴夫：逛逛我的后备箱！心仪商品可免费锁定保留至下波！"


static func apply_enter_shop_relics(shop_ui: ShopUI) -> void:
	if shop_ui == null or not ItemRelicBonusHelper.can_trigger_dave_taco(RunData):
		return
	ItemRelicBonusHelper.mark_dave_taco_used(RunData)
	var healed := RunData.heal_run_lives(1)
	var msg := ""
	if healed > 0:
		msg = "本幕首次进店回血 +1♥（当前 %d/%d）" % [RunData.run_lives, RunModifierHelper.get_max_lives(RunData)]
	else:
		RunData.add_gold(15)
		msg = "本幕首次进店且生命已满，返还 +15 金币！"
	FeedbackFX.spawn_buff_banner(shop_ui, "戴夫的墨西哥卷饼", msg, Color(1.0, 0.85, 0.35), VisualAssets.get_texture("res://assets/items/pvz/taco.png"))


static func decorate_offer_card(card: Panel, lock_btn: Button, offer: Dictionary, price: int, sold: bool, card_w: float) -> void:
	if card != null and not sold:
		var tag_tex := VisualAssets.get_texture(PRICE_TAG_TEX)
		if tag_tex != null:
			var pt := TextureRect.new()
			pt.name = "PriceTagBg"
			pt.position = Vector2(card_w - 54.0, 22.0)
			pt.size = Vector2(48, 18)
			pt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pt.stretch_mode = TextureRect.STRETCH_SCALE
			pt.texture = tag_tex
			var lbl := Label.new()
			lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.text = "%dG" % price
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", Color(0.24, 0.12, 0.02))
			pt.add_child(lbl)
			card.add_child(pt)
	if lock_btn != null and not BrainTraitService.is_shop_lock_disabled(RunData):
		var is_locked := bool(offer.get("locked", false))
		var ltex := VisualAssets.get_texture(LOCK_TEX if is_locked else LOCK_OPEN_TEX)
		if ltex != null:
			lock_btn.icon = ltex
			lock_btn.expand_icon = true
			lock_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock_btn.text = ""


static func decorate_logistics_buttons(m_btn: Button, h_btn: Button) -> void:
	if m_btn != null:
		m_btn.icon = VisualAssets.get_texture(MOWER_TEX)
		m_btn.expand_icon = true
	if h_btn != null:
		h_btn.icon = VisualAssets.get_texture(WALLNUT_AID_TEX)
		h_btn.expand_icon = true
