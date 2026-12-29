extends RefCounted
class_name ShopServicesPanelHelper

## 商店后期金币消费服务按钮组（饰品置换 / 铭文重铸）


static func render_camp_services(shop_ui: ShopUI, box: Container, rd: Node) -> void:
	if shop_ui == null or box == null or rd == null:
		return
	for c in box.get_children():
		box.remove_child(c); c.queue_free()
	var old_sw: Node = shop_ui.stats_panel.get_node_or_null("ItemSwapFullBtn") if shop_ui.stats_panel != null else null
	if old_sw != null:
		shop_ui.stats_panel.remove_child(old_sw); old_sw.queue_free()

	var dmg_mowers: int = (rd.get("damaged_mower_rows") as Array).size()
	var max_mowers: int = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(rd).size())
	var m_cost: int = EconomyService.get_mower_repair_cost(rd)
	var m_txt: String = ("修车\n%dG" % m_cost) if dmg_mowers > 0 else ("推车 ✓\n%d/%d" % [max_mowers, max_mowers])
	var m_btn: Button = _make_btn("RepairMowerBtn", m_txt, dmg_mowers <= 0 or not bool(rd.call("can_afford_gold", m_cost)), "")
	VisualAssets.apply_stone_button_style(m_btn)
	m_btn.pressed.connect(shop_ui._on_repair_mower_pressed)
	box.add_child(m_btn)

	var max_hp: int = RunModifierHelper.get_max_lives(rd)
	var cur_hp: int = int(rd.get("run_lives"))
	var need_heal: bool = cur_hp < max_hp
	var heal_cost: int = EconomyService.get_heal_life_cost(rd)
	var heal_used: bool = bool(rd.get("shop_heal_used"))
	var h_txt: String = "已回血" if heal_used else (("+1生命\n%dG" % heal_cost) if need_heal else ("满血 ✓\n%d/%d" % [cur_hp, max_hp]))
	var h_btn: Button = _make_btn("HealLifeBtn", h_txt, heal_used or (not need_heal) or not bool(rd.call("can_afford_gold", heal_cost)), "")
	VisualAssets.apply_stone_button_style(h_btn)
	h_btn.pressed.connect(shop_ui._on_heal_life_pressed)
	box.add_child(h_btn)
	ShopThemeHelper.decorate_logistics_buttons(m_btn, h_btn)
	ShopPromoHelper.append_mystery_box_button(shop_ui, box, rd)
	BossCurseShopPanel.append_purify(shop_ui, box, rd)
	var fsz: int = FontStyles.sz(14, 18, 19)
	var has_full_swap: bool = false
	if ShopSpecialServices.can_swap_item(rd):
		var sw_cost: int = ShopSpecialServices.get_swap_cost(rd)
		if box.get_child_count() == 2 and shop_ui.stats_panel != null:
			var sw_full: Button = _make_btn("ItemSwapFullBtn", "饰品置换 · %dG" % sw_cost, not bool(rd.call("can_afford_gold", sw_cost)), "")
			sw_full.position = Vector2(16.0, 162.0); sw_full.size = Vector2(284.0, 52.0)
			VisualAssets.apply_button_icon(sw_full, "res://assets/ui/icon_upgrade.png", 24)
			sw_full.pressed.connect(func() -> void: _open_swap_menu(shop_ui, sw_full, rd))
			ShopMobileLayoutHelper.style_camp_service_button(sw_full, 52.0, fsz)
			shop_ui.stats_panel.add_child(sw_full); has_full_swap = true
		else:
			var sw_btn: Button = _make_btn("ItemSwapBtn", "饰品置换\n%dG" % sw_cost, not bool(rd.call("can_afford_gold", sw_cost)), "")
			VisualAssets.apply_button_icon(sw_btn, "res://assets/ui/icon_upgrade.png", 22)
			sw_btn.pressed.connect(func() -> void: _open_swap_menu(shop_ui, sw_btn, rd))
			box.add_child(sw_btn)

	var n: int = box.get_child_count()
	var btn_h: float = 90.0 if n <= 4 else (80.0 if n <= 6 else 68.0)
	for child in box.get_children():
		if not (child is Button):
			continue
		ShopMobileLayoutHelper.style_camp_service_button(child as Button, btn_h, fsz)
	var tray_y: float = 224.0 if has_full_swap else (164.0 if n <= 2 else 264.0)
	_sync_owned_items_preview(shop_ui, rd, n <= 4, tray_y)


static func _sync_owned_items_preview(shop_ui: ShopUI, rd: Node, show_box: bool, top_y: float = 264.0) -> void:
	if shop_ui == null or shop_ui.stats_panel == null:
		return
	var old: Node = shop_ui.stats_panel.get_node_or_null("OwnedItemsPreview")
	if old != null:
		shop_ui.stats_panel.remove_child(old); old.queue_free()
	if not show_box:
		return
	var tray_h: float = maxf(150.0, 450.0 - top_y)
	var tray := Panel.new(); tray.name = "OwnedItemsPreview"
	tray.position = Vector2(16.0, top_y); tray.size = Vector2(284.0, tray_h)
	tray.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_well())
	shop_ui.stats_panel.add_child(tray)
	var hdr := Pvz1UiStyle.make_wood_label("已持饰品与圣物", 14, 18, Color(0.96, 0.90, 0.72), true, false, HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(8.0, 8.0); hdr.size = Vector2(268.0, 26.0); tray.add_child(hdr)
	var hit := Button.new(); hit.name = "OwnedItemsHit"; hit.flat = true; hit.focus_mode = Control.FOCUS_NONE
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	var esb := StyleBoxEmpty.new()
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]: hit.add_theme_stylebox_override(st, esb)
	hit.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); MapRunInspectorOverlay.open(shop_ui, "items"))
	tray.add_child(hit)

	var items: Array[ItemData] = []
	var dr: Node = shop_ui.get_tree().root.get_node_or_null("DataRegistry")
	if rd != null and dr != null:
		for ov: Variant in (rd.get("owned_items") as Array):
			var it: ItemData = dr.call("get_item", str(ov)) as ItemData
			if it != null and it.icon_path != "": items.append(it)
			if items.size() >= 8: break
	if items.is_empty():
		var empty_l := Pvz1UiStyle.make_wood_label("暂无饰品\n可在左侧选购", 14, 18, Color(0.84, 0.80, 0.72), false, true, HORIZONTAL_ALIGNMENT_CENTER)
		empty_l.position = Vector2(16.0, 48.0); empty_l.size = Vector2(252.0, tray_h - 60.0); tray.add_child(empty_l)
		return
	var use_big: bool = items.size() <= 6
	var cols: int = 3 if use_big else 4
	var sw: float = 78.0 if use_big else 56.0; var sh: float = 64.0 if use_big else 54.0
	var isz: float = 48.0 if use_big else 42.0
	var grid := GridContainer.new(); grid.columns = cols
	grid.position = Vector2(16.0 if use_big else 16.0, 42.0); grid.size = Vector2(252.0, tray_h - 50.0)
	grid.add_theme_constant_override("h_separation", 9 if use_big else 8)
	grid.add_theme_constant_override("v_separation", 10 if use_big else 8)
	tray.add_child(grid)
	for it: ItemData in items:
		var slot := Button.new(); slot.custom_minimum_size = Vector2(sw, sh); slot.focus_mode = Control.FOCUS_NONE
		var ssb := PvzSeedPacketHelper.make_frame_style(Color(0.95, 0.90, 0.78, 0.96), Color(0.68, 0.50, 0.24, 0.90), 2, 7)
		for st: String in ["normal", "hover", "pressed", "focus"]: slot.add_theme_stylebox_override(st, ssb)
		var ico := TextureRect.new()
		ico.position = Vector2(roundf((sw - isz) * 0.5), roundf((sh - isz) * 0.5)); ico.size = Vector2(isz, isz)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_texture(it.icon_path)
		slot.add_child(ico)
		var det_offer: Dictionary = {"kind": "item", "item_id": it.item_id, "name": it.item_name, "rarity": it.rarity, "price": 0, "icon_path": it.icon_path, "sold": true}
		slot.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); MobileUiInspectHelper.show_shop_offer_detail(shop_ui, det_offer))
		grid.add_child(slot)


static func append_services(shop: Node, box: Container, rd: Node) -> void:
	if shop is ShopUI:
		render_camp_services(shop as ShopUI, box, rd)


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
	var opts: Array[Dictionary] = []
	for i: int in range(swappable.size()):
		var it: ItemData = dr.call("get_item", swappable[i]) as ItemData if dr != null else null
		opts.append({"id": i, "label": "置换【%s】" % (it.item_name if it != null else swappable[i])})
	Pvz1ChoiceModal.open(shop, "选择要置换的饰品", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= swappable.size():
			return
		_open_swap_pick_menu(shop, btn, rd, swappable[i])
	, "SwapSelectModal")


static func _open_swap_pick_menu(shop: Node, _btn: Button, rd: Node, old_id: String) -> void:
	var cands: Array[ItemData] = ShopSpecialServices.roll_swap_candidates(rd, old_id, 3)
	if cands.is_empty():
		return
	var opts: Array[Dictionary] = []
	for i: int in range(cands.size()):
		opts.append({"id": i, "label": "→ %s（%s）" % [cands[i].item_name, cands[i].rarity]})
	Pvz1ChoiceModal.open(shop, "选择替换饰品", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= cands.size():
			return
		var res: Dictionary = ShopSpecialServices.execute_item_swap(rd, old_id, cands[i].item_id)
		if bool(res.get("ok", false)):
			FeedbackFX.spawn_buff_banner(shop, "饰品置换", str(res["summary"]), Color(0.45, 0.88, 1.0), VisualAssets.get_texture(cands[i].icon_path))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	, "SwapPickModal")


static func _open_reforge_menu(shop: Node, btn: Button, rd: Node, inscribed: Array[Dictionary]) -> void:
	var dr: Node = shop.get_tree().root.get_node_or_null("DataRegistry")
	var opts: Array[Dictionary] = []
	for i: int in range(inscribed.size()):
		var entry: Dictionary = inscribed[i]
		var pid: String = str(entry["plant_id"])
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr != null else null
		var cur_name: String = str(CardInscriptionService.get_def(str(entry["inscription"])).get("name", ""))
		opts.append({"id": i, "label": "%s（当前：%s）" % [pd.plant_name if pd != null else pid, cur_name]})
	Pvz1ChoiceModal.open(shop, "选择重铸铭文的植物", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= inscribed.size():
			return
		_open_reforge_target_menu(shop, btn, rd, int(inscribed[i]["slot_idx"]), str(inscribed[i]["inscription"]))
	, "ReforgePlantModal")


static func _open_reforge_target_menu(shop: Node, _btn: Button, rd: Node, slot_idx: int, old_ins: String) -> void:
	var options: Array[String] = []
	for ins_id: String in CardInscriptionService.get_all_ids():
		if ins_id != old_ins:
			options.append(ins_id)
	var opts: Array[Dictionary] = []
	for i: int in range(options.size()):
		var def: Dictionary = CardInscriptionService.get_def(options[i])
		opts.append({"id": i, "label": "重铸为【%s】" % str(def["name"]), "sub": str(def["desc"])})
	Pvz1ChoiceModal.open(shop, "选择新铭文", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= options.size():
			return
		var res: Dictionary = ShopSpecialServices.reforge_inscription(rd, slot_idx, options[i])
		if bool(res.get("ok", false)):
			FeedbackFX.spawn_buff_banner(shop, "铭文重铸", str(res["summary"]), Color(1.0, 0.78, 0.32), VisualAssets.get_texture("res://assets/ui/icon_upgrade.png"))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	, "ReforgeTargetModal")
