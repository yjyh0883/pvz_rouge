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
	var tr_ok := tr_btn != null and shop.shop_panel.get_global_rect().encloses(tr_btn.get_global_rect())
	r.call("_ok", no_stats and top_save_ok and tr_ok, "SHOP-UI-%s-1: 隐藏属性栏、存档退出置顶、定向刷新归位货架" % tag,
		"no_stats=%s save=%s tr=%s" % [str(no_stats), str(top_save_ok), str(tr_ok)])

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

	# 3. 营地服务双列网格零溢出 + 单一净化诅咒 + 字体门槛
	var box := shop._logistics_box
	var grid_ok := box is GridContainer and (box as GridContainer).columns == 2
	var purify_cnt := 0
	var min_fsz := 999
	var bad_btn := ""
	var sp_rect := shop.stats_panel.get_global_rect()
	for ch in box.get_children():
		if ch is Button:
			var b := ch as Button
			if b.name == "PurifyCurse": purify_cnt += 1
			min_fsz = mini(min_fsz, b.get_theme_font_size("font_size"))
			if not sp_rect.encloses(b.get_global_rect()):
				grid_ok = false
				bad_btn = "%s rect=%s panel=%s" % [b.name, b.get_global_rect(), sp_rect]
	var min_req := 18 if is_mobile else 14
	r.call("_ok", grid_ok and purify_cnt == 1 and min_fsz >= min_req,
		"SHOP-UI-%s-3: 营地服务双列网格零溢出、单一净化按钮且字号达标" % tag,
		"grid=%s purify=%d min_fsz=%d/%d bad=%s" % [str(grid_ok), purify_cnt, min_fsz, min_req, bad_btn])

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
