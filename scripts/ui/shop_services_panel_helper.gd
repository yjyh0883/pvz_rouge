extends RefCounted
class_name ShopServicesPanelHelper

## 商店后期金币消费服务按钮组（定向流派刷新 / 饰品置换 / 铭文重铸）


static func sync_targeted_reroll_button(shop_ui: ShopUI, rd: Node) -> void:
	if shop_ui == null or shop_ui.shop_panel == null or rd == null:
		return
	var reroll_ban: bool = bool(RunModifierHelper.get_mods(rd).get("disable_shop_reroll", false))
	var btn: Button = shop_ui.shop_panel.get_node_or_null("TargetedRerollBtn") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "TargetedRerollBtn"
		btn.position = Vector2(574, 8)
		btn.size = Vector2(146, 40)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.tooltip_text = "按当前流派定向刷新，首位必出核心"
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 17))
		VisualAssets.apply_small_button_style(btn)
		btn.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
		btn.add_theme_constant_override("outline_size", 2)
		btn.pressed.connect(func() -> void:
			var offers: Array = shop_ui.current_offers
			var res: Dictionary = ShopSpecialServices.roll_targeted_offers(rd, maxi(4, offers.size()))
			if bool(res.get("ok", false)):
				offers.clear()
				for ov in (res["offers"] as Array):
					offers.append(ov)
				Sfx.play("shop_reroll", 0.04)
				shop_ui._refresh_all()
		)
		shop_ui.shop_panel.add_child(btn)
	btn.visible = not reroll_ban
	var tr_cost: int = ShopSpecialServices.get_targeted_reroll_cost(rd)
	btn.text = "定向刷新 %dG" % tr_cost
	btn.disabled = reroll_ban or not bool(rd.call("can_afford_gold", tr_cost))


static func render_camp_services(shop_ui: ShopUI, box: Container, rd: Node) -> void:
	if shop_ui == null or box == null or rd == null:
		return
	for c in box.get_children():
		box.remove_child(c); c.queue_free()

	var dmg_mowers: int = (rd.get("damaged_mower_rows") as Array).size()
	var max_mowers: int = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(rd).size())
	var m_cost: int = EconomyService.get_mower_repair_cost(rd)
	var m_txt: String = ("修车\n%dG" % m_cost) if dmg_mowers > 0 else ("推车\n%d/%d" % [max_mowers, max_mowers])
	var m_btn: Button = _make_btn("RepairMowerBtn", m_txt, dmg_mowers <= 0 or not bool(rd.call("can_afford_gold", m_cost)), "")
	VisualAssets.apply_stone_button_style(m_btn)
	m_btn.pressed.connect(shop_ui._on_repair_mower_pressed)
	box.add_child(m_btn)

	var max_hp: int = RunModifierHelper.get_max_lives(rd)
	var cur_hp: int = int(rd.get("run_lives"))
	var need_heal: bool = cur_hp < max_hp
	var heal_cost: int = EconomyService.get_heal_life_cost(rd)
	var heal_used: bool = bool(rd.get("shop_heal_used"))
	var h_txt: String = "已回血" if heal_used else (("+1生命\n%dG" % heal_cost) if need_heal else ("满血\n%d/%d" % [cur_hp, max_hp]))
	var h_btn: Button = _make_btn("HealLifeBtn", h_txt, heal_used or (not need_heal) or not bool(rd.call("can_afford_gold", heal_cost)), "")
	VisualAssets.apply_stone_button_style(h_btn)
	h_btn.pressed.connect(shop_ui._on_heal_life_pressed)
	box.add_child(h_btn)
	ShopThemeHelper.decorate_logistics_buttons(m_btn, h_btn)

	_append_inscription_btn(shop_ui, box, rd)
	ShopToolWorkshopHelper.append_tool_button(shop_ui, box, rd)

	var lab_used: bool = bool(shop_ui.get_meta("lab_used", false))
	var lab_btn: Button = _make_btn("ShopLabBtn", "双核实验\n已使用" if lab_used else "双核实验", false, "")
	lab_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); ShopLabModal.open(shop_ui))
	box.add_child(lab_btn)

	var t4_btn: Button = _make_btn("Tier4BranchBtn", "4阶改造", false, "")
	t4_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); Tier4BranchModal.open(shop_ui, rd, func() -> void: shop_ui.call("_refresh_all")))
	box.add_child(t4_btn)

	ShopPromoHelper.append_mystery_box_button(shop_ui, box, rd)
	BossCurseShopPanel.append_purify(shop_ui, box, rd)
	if ShopSpecialServices.can_swap_item(rd):
		var sw_cost: int = ShopSpecialServices.get_swap_cost(rd)
		var sw_btn: Button = _make_btn("ItemSwapBtn", "饰品置换\n%dG" % sw_cost, not bool(rd.call("can_afford_gold", sw_cost)), "")
		sw_btn.pressed.connect(func() -> void: _open_swap_menu(shop_ui, sw_btn, rd))
		box.add_child(sw_btn)

	var n: int = box.get_child_count()
	var btn_h: float = 74.0 if n <= 6 else (60.0 if n <= 8 else 50.0)
	if PlatformProfile.is_mobile():
		btn_h = maxf(btn_h, 52.0)
	var fsz: int = FontStyles.sz(14, 18, 19)
	for child in box.get_children():
		if not (child is Button):
			continue
		var b: Button = child as Button
		b.custom_minimum_size = Vector2(134.0, btn_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", fsz)
		b.add_theme_color_override("font_disabled_color", Color(0.90, 0.88, 0.82, 0.96))
		b.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
		b.add_theme_constant_override("outline_size", 2)
		UiLockIconHelper.tighten_button_margins(b, 6, 4)
		if b.icon != null:
			b.add_theme_constant_override("icon_max_width", 22)


static func append_services(shop: Node, box: Container, rd: Node) -> void:
	if shop is ShopUI:
		render_camp_services(shop as ShopUI, box, rd)


static func _append_inscription_btn(shop_ui: ShopUI, box: Container, rd: Node) -> void:
	var ins_cost: int = CardInscriptionService.get_workshop_cost(rd)
	var inscribed: Array[Dictionary] = ShopSpecialServices.get_inscribed_slots(rd)
	var rf_cost: int = ShopSpecialServices.get_reforge_cost(rd)
	var deck_empty: bool = (rd.get("deck") as Array).is_empty()
	var can_new: bool = (not shop_ui.inscription_used) and (not deck_empty) and (ins_cost == 0 or bool(rd.call("can_afford_gold", ins_cost)))
	var can_rf: bool = (not inscribed.is_empty()) and bool(rd.call("can_afford_gold", rf_cost))
	if not shop_ui.inscription_used:
		var lbl: String = "植物铭文\n免费" if ins_cost == 0 else ("植物铭文\n%dG" % ins_cost)
		var btn: Button = _make_btn("InscriptionBtn", lbl, deck_empty or (not can_new and not can_rf), "")
		btn.pressed.connect(func() -> void:
			if inscribed.is_empty():
				shop_ui._on_inscribe_pressed()
			else:
				var menu: PopupMenu = PopupMenu.new()
				shop_ui.add_child(menu)
				menu.add_item("刻录新铭文 (%s)" % ("免费" if ins_cost == 0 else ("%dG" % ins_cost)), 0)
				menu.set_item_disabled(0, not can_new)
				menu.add_item("重铸已有铭文 (%dG)" % rf_cost, 1)
				menu.set_item_disabled(1, not can_rf)
				menu.popup_hide.connect(menu.queue_free)
				menu.id_pressed.connect(func(id: int) -> void:
					if id == 0:
						shop_ui._on_inscribe_pressed()
					else:
						_open_reforge_menu(shop_ui, btn, rd, inscribed)
				)
				menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(0.0, btn.size.y))
				menu.popup()
		)
		box.add_child(btn)
	elif not inscribed.is_empty():
		var rf_btn: Button = _make_btn("InscriptionReforgeBtn", "铭文重铸\n%dG" % rf_cost, not can_rf, "")
		rf_btn.pressed.connect(func() -> void: _open_reforge_menu(shop_ui, rf_btn, rd, inscribed))
		box.add_child(rf_btn)
	else:
		box.add_child(_make_btn("InscriptionBtn", "植物铭文\n已使用", true, ""))


static func _make_btn(btn_name: String, text_val: String, is_disabled: bool, _tip: String) -> Button:
	var b: Button = Button.new()
	b.name = btn_name
	b.text = text_val
	b.disabled = is_disabled
	b.tooltip_text = ""
	b.custom_minimum_size = Vector2(134.0, 52.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	VisualAssets.apply_small_button_style(b)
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
