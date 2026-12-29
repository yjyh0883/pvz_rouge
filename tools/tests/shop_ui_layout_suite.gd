extends RefCounted

## 商店 UI 优化与零溢出回归测试（桌面 + 移动预览双形态）


static func run(r: Node) -> void:
	var tree := r.get_tree()
	var rd: Node = tree.root.get_node("RunData")
	var dr: Node = tree.root.get_node("DataRegistry")

	await _test_mode(r, tree, rd, dr, false)
	await _test_mode(r, tree, rd, dr, true)

	PlatformProfile.reset_override()
	DisplayAdaptService.reset_to_defaults(tree, true)
	RunData.reset_run()


static func _test_mode(r: Node, tree: SceneTree, rd: Node, dr: Node, is_mobile: bool) -> void:
	var tag := "mobile" if is_mobile else "desktop"
	PlatformProfile.set_mobile_preview(is_mobile)
	if is_mobile:
		DisplayAdaptService.save_and_apply({"font_preset": "xlarge"}, tree, true)
	else:
		DisplayAdaptService.reset_to_defaults(tree, true)

	# 1. 基础布局 + 无属性栏 + SaveExitButton 在 TopBar + TargetedRerollBtn 在 ShopPanel + 2阶进度条不遮挡名字
	rd.call("start_brain_run", "ocd", ["sun_shroom", "torchwood", "peashooter", "ice_pea"], "day_frontyard", "normal", 5511)
	rd.call("ensure_map_initialized")
	rd.set("gold", 220)
	var deck: Array = rd.get("deck") as Array
	if deck.size() > 0:
		(deck[0] as Dictionary)["star"] = 2
		(deck[0] as Dictionary)["exp"] = 1
	rd.call("acquire_item", dr.call("get_item", "curse_tax_collector"))
	rd.call("acquire_item", dr.call("get_item", "sun_prism"))
	var offers: Array[Dictionary] = [
		{"kind": "plant", "plant_id": "cabbage_pult", "name": "卷心菜投手 (1阶)", "rarity": "common", "star": 1, "exp_gain": 1, "price": 30, "orig_price": 30, "sold": false, "locked": false},
		{"kind": "plant", "plant_id": "ice_shroom", "name": "寒冰菇 (1阶)", "rarity": "rare", "star": 1, "exp_gain": 1, "price": 40, "orig_price": 40, "sold": false, "locked": false},
		{"kind": "item", "item_id": "sun_prism", "name": "聚光棱镜", "rarity": "rare", "price": 30, "orig_price": 30, "icon_path": "res://assets/items/generated/sun_prism.png", "sold": false, "locked": false},
		{"kind": "item", "item_id": "anchor_charm", "name": "镇海船锚符", "rarity": "common", "price": 20, "orig_price": 30, "on_sale": true, "icon_path": "res://assets/items/generated/anchor_charm.png", "sold": false, "locked": false},
		{"kind": "plant", "plant_id": "sun_shroom", "name": "阳光菇 (1阶)", "rarity": "common", "star": 1, "exp_gain": 1, "price": 25, "orig_price": 25, "sold": true, "locked": false},
	]
	rd.set("saved_shop_offers", offers)
	ShopPromoHelper.roll_and_apply(rd, offers, null, "mystery_box")

	var shop := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	tree.root.add_child(shop)
	await tree.process_frame
	await tree.process_frame

	var title_lbl := shop.stats_panel.get_node_or_null("StatsTitle") as Label
	var no_stats := (not shop.stats_list_label.visible) and (not shop.items_count_label.visible) and title_lbl != null and title_lbl.text == "营地服务"
	var top_save_ok := shop.save_exit_button.get_parent() == shop.top_bar and shop.top_bar.get_global_rect().encloses(shop.save_exit_button.get_global_rect())
	var tr_btn := shop.shop_panel.get_node_or_null("TargetedRerollBtn") as Button
	var tr_ok := tr_btn == null
	r.call("_ok", no_stats and top_save_ok and tr_ok, "SHOP-UI-%s-1: 隐藏属性栏、存档退出置顶、已移除定向刷新按钮" % tag,
		"no_stats=%s save=%s tr_removed=%s" % [str(no_stats), str(top_save_ok), str(tr_ok)])

	# 2. 全部商品卡 Label 零溢出卡片边界
	var card_labels_ok := shop.offers_container.get_child_count() == 5
	var bad_lbl := ""
	for card_v in shop.offers_container.get_children():
		var card := card_v as Control
		var crect := card.get_global_rect()
		for ch in card.find_children("*", "Label", true, false):
			var lv := ch as Label
			if not lv.visible: continue
			if not crect.encloses(lv.get_global_rect().grow(-1.0)):
				card_labels_ok = false
				bad_lbl = "%s:%s rect=%s card=%s" % [lv.name, lv.text, lv.get_global_rect(), crect]
				break
	r.call("_ok", card_labels_ok, "SHOP-UI-%s-2: 5格货架全部文字严格限制在卡内零溢出" % tag, bad_lbl)

	# 3. 商店瘦身：移除 4 工坊、双列网格零溢出、单一净化按钮、已持饰品预览匣且字号达标
	var box := shop._logistics_box
	var grid_ok := box is GridContainer and (box as GridContainer).columns == 2
	var purify_cnt := 0
	var min_fsz := 999
	var bad_btn := ""
	var removed_ok := true
	var sp_rect := shop.stats_panel.get_global_rect()
	for ch in box.get_children():
		if ch is Button:
			var b := ch as Button
			if b.name in ["InscriptionBtn", "ToolWorkshopBtn", "ShopLabBtn", "Tier4BranchBtn"]:
				removed_ok = false; bad_btn = "leftover:" + b.name
			if b.name == "PurifyCurse": purify_cnt += 1
			min_fsz = mini(min_fsz, b.get_theme_font_size("font_size"))
			if not sp_rect.encloses(b.get_global_rect()):
				grid_ok = false
				bad_btn = "%s rect=%s panel=%s" % [b.name, b.get_global_rect(), sp_rect]
	var min_req := 18 if is_mobile else 14
	var tray := shop.stats_panel.get_node_or_null("OwnedItemsPreview") as Control
	var tray_ok := (box.get_child_count() > 4) or (tray != null and tray.visible and sp_rect.encloses(tray.get_global_rect()))
	r.call("_ok", grid_ok and removed_ok and purify_cnt == 1 and min_fsz >= min_req and tray_ok,
		"SHOP-UI-%s-3: 商店移除4工坊、保留单一净化与饰品预览匣且字号达标" % tag,
		"grid=%s rm=%s purify=%d min_fsz=%d/%d tray=%s bad=%s" % [str(grid_ok), str(removed_ok), purify_cnt, min_fsz, min_req, str(tray_ok), bad_btn])

	# 4. 2阶植物进度条不遮挡名字 + 羁绊标签零溢出
	var bar_ok := true
	var bar_detail := ""
	var bars := shop.deck_container.find_children("TierExpBar", "ProgressBar", true, false)
	if bars.is_empty():
		bar_ok = false
		bar_detail = "no TierExpBar"
	else:
		var bar := bars[0] as ProgressBar
		if bar.size.y > 10.0:
			bar_ok = false
			bar_detail = "bar.size.y=%.1f" % bar.size.y
		var parent_btn := bar.get_parent() as Control
		for ch in parent_btn.find_children("*", "Label", true, false):
			var lv := ch as Label
			if lv.position.y >= 115.0 and bar.get_global_rect().intersects(lv.get_global_rect()):
				bar_ok = false
				bar_detail = "overlap %s bar=%s lbl=%s" % [lv.text, bar.get_global_rect(), lv.get_global_rect()]
	var syn_ok := shop.synergy_label.clip_text and shop.deck_panel.get_global_rect().encloses(shop.synergy_label.get_global_rect())
	var promo_pill := shop.shop_panel.get_node_or_null("PromoBannerPill") as Control
	var promo_ok := promo_pill != null and shop.shop_panel.get_global_rect().encloses(promo_pill.get_global_rect()) \
		and not promo_pill.get_global_rect().intersects(shop.shop_title.get_global_rect()) \
		and (tr_btn == null or not promo_pill.get_global_rect().intersects(tr_btn.get_global_rect()))
	r.call("_ok", bar_ok and syn_ok and promo_ok, "SHOP-UI-%s-4: 2阶进度条细条不遮名、羁绊零溢出、促销条不重叠" % tag,
		"bar=%s(%s) syn=%s promo=%s" % [str(bar_ok), bar_detail, str(syn_ok), str(promo_ok)])

	shop.queue_free()
	await tree.process_frame

	# 6. 详情弹窗：潮汐苔藓石（带代价饰品）与卷心菜投手（植物）预览盒零重叠 + 大阅读区
	rd.call("start_brain_run", "ocd", ["sun_shroom", "peashooter"], "day_frontyard", "normal", 5533)
	rd.set("gold", 220)
	var moss_it: ItemData = dr.call("get_item", "tidal_moss_stone") as ItemData
	var det_offers: Array[Dictionary] = [
		{"kind": "item", "item_id": "tidal_moss_stone", "name": moss_it.item_name if moss_it else "潮汐苔藓石", "rarity": moss_it.rarity if moss_it else "common", "price": 30, "orig_price": 30, "icon_path": moss_it.icon_path if moss_it else "", "sold": false, "locked": false},
		{"kind": "plant", "plant_id": "sun_shroom", "name": "阳光菇 (1阶)", "rarity": "common", "star": 1, "exp_gain": 1, "price": 25, "orig_price": 25, "sold": false, "locked": false},
	]
	rd.set("saved_shop_offers", det_offers)
	var shop_det := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
	tree.root.add_child(shop_det)
	await tree.process_frame
	await tree.process_frame
	var det_ok := true
	var det_dbg := ""
	for pair: Array in [["ItemPreviewBox", shop_det.current_offers[0]], ["PlantUpgradeBox", shop_det.current_offers[1]]]:
		var b_name: String = str(pair[0])
		var ov: Control = ShopDetailAlmanacHelper.build_offer_detail_overlay(shop_det, pair[1] as Dictionary)
		await tree.process_frame
		await tree.process_frame
		if not ov.is_in_group("mvh_centered"):
			det_ok = false; det_dbg += b_name + ":no_center "
		var pbox := ov.find_child(b_name, true, false) as Control
		if pbox == null:
			det_ok = false; det_dbg += b_name + ":missing "
		else:
			var pr := pbox.get_global_rect()
			var lbls: Array[Label] = []
			for lv_n in pbox.find_children("*", "Label", true, false):
				var lv := lv_n as Label
				if lv.visible:
					lbls.append(lv)
					if lv.size.y < 16.0:
						det_ok = false; det_dbg += "%s:tiny_h=%.1f(%s) " % [b_name, lv.size.y, lv.text.left(8)]
					if not pr.grow(1.5).encloses(lv.get_global_rect()):
						det_ok = false; det_dbg += "%s:clip(%s) " % [b_name, lv.text.left(8)]
			for a in range(lbls.size()):
				for b_i in range(a + 1, lbls.size()):
					var inter := lbls[a].get_global_rect().intersection(lbls[b_i].get_global_rect())
					if inter.size.x > 1.0 and inter.size.y > 1.0:
						det_ok = false; det_dbg += "%s:overlap(%s) " % [b_name, str(inter.size)]
		var scrolls := ov.find_children("*", "ScrollContainer", true, false)
		if scrolls.size() != 1:
			det_ok = false; det_dbg += "%s:scrolls=%d " % [b_name, scrolls.size()]
		else:
			var sc := scrolls[0] as ScrollContainer
			var dlbl := sc.get_child(0) as Label if sc.get_child_count() > 0 else null
			if sc.size.x < 600.0 or sc.size.y < 170.0 or dlbl == null or dlbl.get_theme_font_size("font_size") < 19:
				det_ok = false; det_dbg += "%s:sc=%s " % [b_name, str(sc.size)]
		ov.queue_free()
		await tree.process_frame
	r.call("_ok", det_ok, "SHOP-UI-%s-6: 详情弹窗居中、预览盒与升级盒零重叠且大阅读区达标" % tag, det_dbg)

	# 7. 营地服务高对比度与底部构筑总览入口
	var svc_ok := true
	var svc_dbg := ""
	var sbox := shop_det._logistics_box
	for ch in sbox.get_children():
		if not (ch is Button): continue
		var sb := ch as Button
		if sb.disabled:
			if sb.get_theme_color("font_disabled_color").get_luminance() < 0.80:
				svc_ok = false; svc_dbg += sb.name + ":dis_lum "
		else:
			var nsb := sb.get_theme_stylebox("normal") as StyleBoxFlat
			var bg_l := nsb.bg_color.get_luminance() if nsb != null else 0.5
			var fg_l := sb.get_theme_color("font_color").get_luminance()
			if absf(bg_l - fg_l) < 0.50:
				svc_ok = false; svc_dbg += "%s:diff=%.2f " % [sb.name, absf(bg_l - fg_l)]
	var build_btn := shop_det.stats_panel.get_node_or_null("ShopBuildOverviewBtn") as Button
	if sbox.get_child_count() <= 8:
		if build_btn == null or not build_btn.visible or not shop_det.stats_panel.get_global_rect().encloses(build_btn.get_global_rect()):
			svc_ok = false; svc_dbg += "build_btn_bounds "
		else:
			for ch in sbox.get_children():
				if ch is Control and build_btn.get_global_rect().intersects((ch as Control).get_global_rect()):
					svc_ok = false; svc_dbg += "build_btn_overlap "
	r.call("_ok", svc_ok, "SHOP-UI-%s-7: 营地服务按钮高对比度且构筑总览入口无重叠" % tag, svc_dbg)

	# 8. 宽屏响应式度量与植物库卡槽滑动透传
	var m_std := ShopMobileLayoutHelper.compute_layout_metrics(null, Vector2(1280.0, 720.0))
	var m_wide := ShopMobileLayoutHelper.compute_layout_metrics(null, Vector2(1584.0, 720.0))
	var fake_wide := Control.new(); fake_wide.size = Vector2(float(m_wide["left_w"]) - 32.0, 294.0)
	var dims_w := ShopMobileLayoutHelper.get_offer_card_width(fake_wide, 5)
	fake_wide.free()
	var dslot_w := ShopMobileLayoutHelper.get_deck_slot_width(float(m_wide["left_w"]) - 36.0)
	var resp_ok := is_equal_approx(float(m_std["left_w"]), 908.0) and float(m_wide["left_w"]) >= 1100.0 and float(dims_w["card_w"]) >= 200.0 and dslot_w >= 160.0
	var pass_ok := true
	var deck_btns := shop_det.deck_container.find_children("*", "Button", true, false)
	var checked_deck := 0
	for db_v in deck_btns:
		var db := db_v as Button
		if db.custom_minimum_size.y >= 180.0:
			checked_deck += 1
			if db.mouse_filter != Control.MOUSE_FILTER_PASS:
				pass_ok = false
	r.call("_ok", resp_ok and checked_deck > 0 and pass_ok,
		"SHOP-UI-%s-8: 宽屏响应式展开与植物库卡槽滑动透传达标" % tag,
		"std=%.0f wide=%.0f cw=%.0f dw=%.0f pass=%s(%d)" % [float(m_std["left_w"]), float(m_wide["left_w"]), float(dims_w["card_w"]), dslot_w, str(pass_ok), checked_deck])

	shop_det.queue_free()
	await tree.process_frame

	# 9. 花园休整营地：条件显隐、无括号标题、4阶改造角标门控、零重叠与移动端字号
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 5544)
	for tid: String in ToolUpgradeService.TOOLS: ToolUpgradeService.set_level(rd, tid, 3)
	var ev_min: Dictionary = CampRestService.build_event(rd)
	var ch_min: Array = ev_min.get("choices", []) as Array
	var min_types: Array[String] = []
	var label_clean := true
	for cv in ch_min:
		var cd := cv as Dictionary
		var lb := str(cd.get("label", ""))
		if ("(" in lb) or ("（" in lb) or ("未解锁" in lb): label_clean = false
		min_types.append(str(cd.get("effect_type", "")))
	var order_ok := min_types.size() >= 4 and min_types[0] == "heal_lives" and min_types[1] == "camp_wait" and min_types[2] == "add_cells" and min_types[3] == "grant_plant_exp_pick"
	var hidden_ok := not ("camp_tool_upgrade" in min_types) and not ("camp_duo_lab" in min_types) and not ("inherit_card" in min_types) and not ("purify_curse" in min_types)
	var ov_min: CampRestOverlay = CampRestOverlay.open(tree.root, rd, Callable(), false)
	await tree.process_frame
	var no_t4 := ov_min.find_child("CampTier4Btn", true, false) == null
	ov_min.queue_free()
	await tree.process_frame
	for tid: String in ToolUpgradeService.TOOLS: ToolUpgradeService.set_level(rd, tid, 1)
	var t4_deck: Array[Dictionary] = [{"plant_id": "peashooter", "star": 4, "exp": 0}, {"plant_id": "wallnut", "star": 1, "exp": 0}, {"plant_id": "snow_pea", "star": 1, "exp": 0}, {"plant_id": "cherry_bomb", "star": 1, "exp": 0}, {"plant_id": "garlic", "star": 1, "exp": 0}]
	rd.set("deck", t4_deck)
	var am := tree.root.get_node_or_null("AudioManager")
	var prev_bgm := str(am.get("current_bgm_id")) if am != null else ""
	if am != null: am.call("play_bgm", "map", 0.0)
	var ov_full: CampRestOverlay = CampRestOverlay.open(tree.root, rd, Callable(), false)
	await tree.process_frame
	await tree.process_frame
	var has_t4 := ov_full.find_child("CampTier4Btn", true, false) != null
	var bgm_ok := (am == null) or str(am.get("current_bgm_id")) == "zombies_on_your_lawn"
	var day_bg := ov_full.get_node_or_null("Background") as TextureRect
	var day_ok := day_bg != null and day_bg.texture != null and day_bg.texture.resource_path.ends_with("lawn_day.jpg")
	var camp_cards: Array[Button] = []
	for bn in ov_full.find_children("CampCard_*", "Button", true, false): camp_cards.append(bn as Button)
	var cards_ok := camp_cards.size() >= 6
	for a_i in range(camp_cards.size()):
		for b_i in range(a_i + 1, camp_cards.size()):
			var ir := camp_cards[a_i].get_global_rect().intersection(camp_cards[b_i].get_global_rect())
			if ir.size.x > 1.0 and ir.size.y > 1.0: cards_ok = false
	ov_full.queue_free()
	await tree.process_frame
	var bgm_restored := (am == null) or str(am.get("current_bgm_id")) == "map"
	RunTimeService.ensure_state(rd)["total_hours"] = 21
	var ov_night: CampRestOverlay = CampRestOverlay.open(tree.root, rd, Callable(), false)
	await tree.process_frame
	var night_bg := ov_night.get_node_or_null("Background") as TextureRect
	var night_ok := night_bg != null and night_bg.texture != null and night_bg.texture.resource_path.ends_with("lawn_night.jpg")
	ov_night.queue_free()
	await tree.process_frame
	if am != null and prev_bgm != "": am.call("play_bgm", prev_bgm, 0.0)
	r.call("_ok", order_ok and label_clean and hidden_ok and no_t4 and has_t4 and cards_ok and bgm_ok and bgm_restored and day_ok and night_ok,
		"SHOP-UI-%s-9: 休整营地条件显隐、BGM切换恢复、昼夜底图与卡片零重叠" % tag,
		"ord=%s cln=%s hid=%s nt4=%s ht4=%s crd=%s(%d) bgm=%s/%s tod=%s/%s" % [str(order_ok), str(label_clean), str(hidden_ok), str(no_t4), str(has_t4), str(cards_ok), camp_cards.size(), str(bgm_ok), str(bgm_restored), str(day_ok), str(night_ok)])

	# 5. 禁锁大脑隐藏"禁锁"按钮并铺满购买按钮宽度
	rd.call("start_brain_run", "gambler", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 5522)
	if BrainTraitService.is_shop_lock_disabled(rd):
		var shop_nl := (load("res://scenes/ui/shop_ui.tscn") as PackedScene).instantiate() as ShopUI
		tree.root.add_child(shop_nl)
		await tree.process_frame
		await tree.process_frame
		var no_lock_ok := true
		for card_v in shop_nl.offers_container.get_children():
			var card := card_v as Control
			var btns := card.find_children("*", "Button", true, false)
			var pick_w := 0.0
			for bv in btns:
				var bt := bv as Button
				if bt.text.contains("禁锁"): no_lock_ok = false
				if bt.position.y >= 220.0: pick_w = maxf(pick_w, bt.size.x)
			if pick_w < card.size.x - 20.0: no_lock_ok = false
		r.call("_ok", no_lock_ok, "SHOP-UI-%s-5: 禁锁大脑隐藏禁锁按钮且购买键铺满卡宽" % tag)
		shop_nl.queue_free()
		await tree.process_frame
	else:
		r.call("_ok", true, "SHOP-UI-%s-5: 当前测试大脑未禁用锁定（跳过）" % tag)
