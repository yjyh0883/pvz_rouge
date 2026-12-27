extends RefCounted
class_name BossCurseShopPanel


static func append_purify(shop: Node, box: Container, rd: Node) -> void :
	var curses: = BossCurseService.get_owned_curses(rd)
	if curses.is_empty() or not BossCurseService.can_shop_purify(rd): return
	var b: = Button.new()
	b.name = "PurifyCurse"
	b.text = "净化诅咒\n%dG" % BossCurseService.SHOP_PURIFY_COST
	b.custom_minimum_size = Vector2(134, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	b.disabled = not bool(rd.call("can_afford_gold", BossCurseService.SHOP_PURIFY_COST))
	VisualAssets.apply_small_button_style(b)
	b.modulate = Color(0.92, 0.72, 1.0)
	b.pressed.connect( func() -> void : _open(shop, b, rd))
	box.add_child(b)


static func _open(shop: Node, button: Button, rd: Node) -> void :
	var curses: = BossCurseService.get_owned_curses(rd)
	var menu: = PopupMenu.new()
	shop.add_child(menu)
	var dr: Node = shop.get_tree().root.get_node_or_null("DataRegistry")
	for i: int in range(curses.size()):
		var it: ItemData = dr.call("get_item", curses[i]) as ItemData if dr else null
		menu.add_item(it.item_name if it != null else curses[i], i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect( func(i: int) -> void : _pay(shop, rd, curses[i]))
	menu.position = Vector2i(button.get_global_transform_with_canvas().origin + Vector2(0.0, button.size.y))
	menu.popup()


static func _pay(shop: Node, rd: Node, id: String) -> void :
	if not BossCurseService.can_shop_purify(rd) or id not in BossCurseService.get_owned_curses(rd): return
	if not bool(rd.call("spend_gold", BossCurseService.SHOP_PURIFY_COST)): return
	if BossCurseService.purify_curse(rd, id).is_empty():
		rd.call("add_gold", BossCurseService.SHOP_PURIFY_COST)
		return
	if id == "curse_tax_collector": _reprice(shop, rd)
	shop.call("_refresh_all")


static func _reprice(shop: Node, rd: Node) -> void :
	var dr: = shop.get_tree().root.get_node_or_null("DataRegistry")
	if dr == null: return
	var offers: Array = shop.get("current_offers")
	for offer: Dictionary in offers:
		if bool(offer.get("sold", false)): continue
		var wave: int = int(rd.get("current_wave"))
		var discount: float = float(rd.get("shop_discount_mult"))
		var price: int = int(offer.get("price", 0))
		if str(offer.get("kind", "")) == "plant":
			var pd: = dr.call("get_plant", str(offer.get("plant_id", ""))) as PlantData
			if pd == null: continue
			price = EconomyService.get_plant_offer_price(pd, int(offer.get("star", 1)), wave, discount)
			offer["orig_price"] = EconomyService.get_plant_offer_price(pd, int(offer.get("star", 1)), wave)
		else:
			var it: = dr.call("get_item", str(offer.get("item_id", ""))) as ItemData
			if it == null: continue
			price = EconomyService.get_item_offer_price(it, wave, discount)
			offer["orig_price"] = EconomyService.get_item_offer_price(it, wave)
		offer["price"] = maxi(10, EconomyService.round_to_5(float(price) * 0.65)) if bool(offer.get("on_sale", false)) else price
