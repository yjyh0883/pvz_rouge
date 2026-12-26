extends RefCounted
class_name ShopServicesPanelHelper

## 商店后期金币消费服务按钮组（定向流派刷新 / 饰品置换 / 铭文重铸）


static func append_services(shop: Node, box: Container, rd: Node) -> void:
	if shop == null or box == null or rd == null:
		return
	var tr_cost: int = ShopSpecialServices.get_targeted_reroll_cost(rd)
	var tr_btn: Button = _make_btn("TargetedRerollBtn", "定向刷新 %dG" % tr_cost, not bool(rd.call("can_afford_gold", tr_cost)), "按当前流派定向刷新，首位必出核心")
	tr_btn.pressed.connect(func() -> void:
		var res: Dictionary = ShopSpecialServices.roll_targeted_offers(rd, maxi(4, (shop.get("current_offers") as Array).size()))
		if bool(res.get("ok", false)):
			var offers: Array = shop.get("current_offers") as Array
			offers.clear()
			for ov in (res["offers"] as Array):
				offers.append(ov)
			Sfx.play("shop_reroll", 0.04)
			shop.call("_refresh_all")
	)
	box.add_child(tr_btn)

	if ShopSpecialServices.can_swap_item(rd):
		var sw_cost: int = ShopSpecialServices.get_swap_cost(rd)
		var sw_btn: Button = _make_btn("ItemSwapBtn", "饰品置换 %dG" % sw_cost, not bool(rd.call("can_afford_gold", sw_cost)), "每店1次：将已持饰品换为同品质3选1")
		sw_btn.pressed.connect(func() -> void: _open_swap_menu(shop, sw_btn, rd))
		box.add_child(sw_btn)

	var inscribed: Array[Dictionary] = ShopSpecialServices.get_inscribed_slots(rd)
	if not inscribed.is_empty():
		var rf_cost: int = ShopSpecialServices.get_reforge_cost(rd)
		var rf_btn: Button = _make_btn("InscriptionReforgeBtn", "铭文重铸 %dG" % rf_cost, not bool(rd.call("can_afford_gold", rf_cost)), "更换已刻录植物的铭文")
		rf_btn.pressed.connect(func() -> void: _open_reforge_menu(shop, rf_btn, rd, inscribed))
		box.add_child(rf_btn)


static func _make_btn(btn_name: String, text_val: String, is_disabled: bool, tip: String) -> Button:
	var b: Button = Button.new()
	b.name = btn_name
	b.text = text_val
	b.disabled = is_disabled
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(88, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 15))
	VisualAssets.apply_small_button_style(b)
	ShopThemeHelper.apply_mobile_logistics_button(b)
	return b


static func _open_swap_menu(shop: Node, btn: Button, rd: Node) -> void:
	var dr: Node = shop.get_tree().root.get_node_or_null("DataRegistry")
	var swappable: Array[String] = ShopSpecialServices.get_swappable_item_ids(rd)
	var menu: PopupMenu = PopupMenu.new()
	shop.add_child(menu)
	for i: int in range(swappable.size()):
		var it: ItemData = dr.call("get_item", swappable[i]) as ItemData if dr != null else null
		menu.add_item("置换【%s】" % (it.item_name if it != null else swappable[i]), i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect(func(i: int) -> void:
		if i < 0 or i >= swappable.size():
			return
		_open_swap_pick_menu(shop, btn, rd, swappable[i])
	)
	menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(0.0, btn.size.y))
	menu.popup()


static func _open_swap_pick_menu(shop: Node, btn: Button, rd: Node, old_id: String) -> void:
	var cands: Array[ItemData] = ShopSpecialServices.roll_swap_candidates(rd, old_id, 3)
	if cands.is_empty():
		return
	var menu: PopupMenu = PopupMenu.new()
	shop.add_child(menu)
	for i: int in range(cands.size()):
		menu.add_item("→ %s（%s）" % [cands[i].item_name, cands[i].rarity], i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect(func(i: int) -> void:
		if i < 0 or i >= cands.size():
			return
		var res: Dictionary = ShopSpecialServices.execute_item_swap(rd, old_id, cands[i].item_id)
		if bool(res.get("ok", false)):
			FeedbackFX.spawn_buff_banner(shop, "饰品置换", str(res["summary"]), Color(0.45, 0.88, 1.0), VisualAssets.get_texture(cands[i].icon_path))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	)
	menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(0.0, btn.size.y))
	menu.popup()


static func _open_reforge_menu(shop: Node, btn: Button, rd: Node, inscribed: Array[Dictionary]) -> void:
	var dr: Node = shop.get_tree().root.get_node_or_null("DataRegistry")
	var menu: PopupMenu = PopupMenu.new()
	shop.add_child(menu)
	for i: int in range(inscribed.size()):
		var entry: Dictionary = inscribed[i]
		var pid: String = str(entry["plant_id"])
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr != null else null
		var cur_name: String = str(CardInscriptionService.get_def(str(entry["inscription"])).get("name", ""))
		menu.add_item("%s（当前：%s）" % [pd.plant_name if pd != null else pid, cur_name], i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect(func(i: int) -> void:
		if i < 0 or i >= inscribed.size():
			return
		_open_reforge_target_menu(shop, btn, rd, int(inscribed[i]["slot_idx"]), str(inscribed[i]["inscription"]))
	)
	menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(0.0, btn.size.y))
	menu.popup()


static func _open_reforge_target_menu(shop: Node, btn: Button, rd: Node, slot_idx: int, old_ins: String) -> void:
	var options: Array[String] = []
	for ins_id: String in CardInscriptionService.get_all_ids():
		if ins_id != old_ins:
			options.append(ins_id)
	var menu: PopupMenu = PopupMenu.new()
	shop.add_child(menu)
	for i: int in range(options.size()):
		var def: Dictionary = CardInscriptionService.get_def(options[i])
		menu.add_item("重铸为【%s】— %s" % [str(def["name"]), str(def["desc"])], i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect(func(i: int) -> void:
		if i < 0 or i >= options.size():
			return
		var res: Dictionary = ShopSpecialServices.reforge_inscription(rd, slot_idx, options[i])
		if bool(res.get("ok", false)):
			FeedbackFX.spawn_buff_banner(shop, "铭文重铸", str(res["summary"]), Color(1.0, 0.78, 0.32), VisualAssets.get_texture("res://assets/ui/icon_upgrade.png"))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	)
	menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(0.0, btn.size.y))
	menu.popup()
