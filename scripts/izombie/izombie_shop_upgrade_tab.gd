extends RefCounted
class_name IZombieShopUpgradeTab

## 「我是僵尸」V2-A 补给站「兵营升阶」页签与刷新按钮渲染辅助


static func _make_box(bg: Color, border: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


static func _lbl(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, col: Color, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.position = pos
	l.size = sz
	l.text = txt
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	parent.add_child(l)
	return l


static func build(parent: Panel, manager: Node, refresh: Callable) -> void:
	var hand: Array[String] = []
	if manager != null and manager.get("hand_ids") is Array:
		hand.assign(manager.get("hand_ids"))
	else:
		hand = IZombieCatalog.get_default_hand()
	var offers: Array[Dictionary] = IZombieUpgradeService.roll_upgrade_offers(IZombieMode.stage_index, IZombieMode.run_seed, hand)
	_lbl(parent, Vector2(28, 66), Vector2(680, 28), "僵尸兵营升阶（★1 → ★2 精锐 · 确定性永久质变）", 17, Color(1.0, 0.88, 0.44))
	var rr_btn: Button = Button.new()
	rr_btn.name = "RerollShopBtn"
	rr_btn.position = Vector2(780, 62)
	rr_btn.size = Vector2(190, 34)
	var rr_cost: int = IZombieUpgradeService.get_reroll_cost()
	rr_btn.text = "刷新货架 %d币" % rr_cost
	rr_btn.disabled = IZombieMode.zomboss_coins < rr_cost
	rr_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(rr_btn)
	rr_btn.pressed.connect(func() -> void:
		if IZombieUpgradeService.reroll_shop(IZombieMode.stage_index, IZombieMode.run_seed):
			if manager != null and manager.has_node("SupplyShop"):
				var shop_ov: Node = manager.get_node("SupplyShop")
				shop_ov.set("_offers", IZombieMode.supply_offers.duplicate(true))
			Sfx.play("ui_click", 0.04)
			refresh.call())
	parent.add_child(rr_btn)

	if offers.is_empty():
		_lbl(parent, Vector2(36, 136), Vector2(900, 40), "当前全部出战僵尸已完成 ★2 精锐升阶！", 16, Color(0.76, 0.94, 0.72))
	else:
		var y: float = 108.0
		for entry: Dictionary in offers:
			var zid: String = str(entry["zombie_id"])
			var price: int = int(entry["price"])
			var card: Panel = Panel.new()
			card.position = Vector2(28, y)
			card.size = Vector2(944, 108)
			card.add_theme_stylebox_override("panel", _make_box(Color(0.20, 0.16, 0.25), Color(0.88, 0.72, 0.34), 2, 8))
			parent.add_child(card)
			var art: TextureRect = TextureRect.new()
			art.position = Vector2(14, 16)
			art.size = Vector2(124, 76)
			art.texture = IZombieCardAssets.get_card_texture(zid, true)
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			card.add_child(art)
			_lbl(card, Vector2(154, 14), Vector2(560, 28), "%s  (%d☀)  →  ★2 精锐" % [str(entry["short_name"]), int(entry["cost"])], 18, Color(1.0, 0.90, 0.42))
			_lbl(card, Vector2(154, 48), Vector2(560, 44), str(entry["perk"]), 14, Color(0.92, 0.92, 0.88), true)
			var buy_btn: Button = Button.new()
			buy_btn.name = "UpgradeBtn_" + zid
			buy_btn.position = Vector2(760, 32)
			buy_btn.size = Vector2(160, 44)
			buy_btn.focus_mode = Control.FOCUS_NONE
			buy_btn.text = "升阶 %d币" % price
			buy_btn.disabled = IZombieMode.zomboss_coins < price
			if not buy_btn.disabled:
				VisualAssets.apply_cta_button_style(buy_btn)
			else:
				VisualAssets.apply_stone_button_style(buy_btn)
			buy_btn.pressed.connect(func() -> void:
				if IZombieUpgradeService.buy_upgrade(zid):
					Sfx.play("card_ready", 0.05)
					refresh.call())
			card.add_child(buy_btn)
			y += 122.0

	var owned_names: Array[String] = []
	for uid: String in IZombieUpgradeService.upgraded_cards:
		owned_names.append(str(IZombieRogueCatalog.get_any_card(uid).get("short_name", uid)))
	_lbl(parent, Vector2(28, 486), Vector2(944, 38), "已升阶 ★2：%s" % ("暂无" if owned_names.is_empty() else "、".join(owned_names)), 14, Color(0.96, 0.88, 0.56), true)
