extends CanvasLayer
class_name IZombieShopOverlay



signal closed(proceed_next: bool)

var manager: Node = null
var _offers: Dictionary = {}
var _root: Control = null
var _show_potions: bool = false
var _show_planning: bool = false
var _show_upgrades: bool = false


static func open(host: Node, mgr: Node, offers: Dictionary) -> IZombieShopOverlay:
	var ov: = IZombieShopOverlay.new()
	ov.name = "SupplyShop"
	ov.layer = 35
	ov.manager = mgr
	ov._offers = offers.duplicate(true)
	host.add_child(ov)
	return ov


func _ready() -> void :
	_rebuild()


func _make_box(bg: Color, border: Color, bw: int = 2, rad: int = 8) -> StyleBoxFlat:
	var sb: = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


func _lbl(parent: Node, pos: Vector2, sz: Vector2, txt: String, fsz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l: = Label.new()
	l.position = pos;l.size = sz;l.text = txt
	l.horizontal_alignment = align;l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 0.92))
	l.add_theme_constant_override("outline_size", 2)
	parent.add_child(l)
	return l


func _rebuild() -> void :
	if _root != null and is_instance_valid(_root):
		_root.hide()
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim: = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.04, 0.72)
	_root.add_child(dim)

	var win: = Panel.new()
	win.position = Vector2(140, 56);win.size = Vector2(1000, 608)
	win.add_theme_stylebox_override("panel", _make_box(Color(0.14, 0.11, 0.19, 0.97), Color(0.72, 0.56, 0.9, 1.0), 3, 12))
	_root.add_child(win)

	_lbl(win, Vector2(28, 16), Vector2(246, 38), "僵王补给站 · 第 %d 关战后" % IZombieMode.stage_index, 20, Color(0.96, 0.84, 0.42))
	_lbl(win, Vector2(548, 18), Vector2(268, 34), "僵王币：%d  |  结转：%d☀" % [IZombieMode.zomboss_coins, IZombieMode.carry_sun], 15, Color(0.78, 0.96, 0.74), HORIZONTAL_ALIGNMENT_RIGHT)
	var doc_txt: = str(IZombieRogueCatalog.get_doctrine(IZombieRogueRuntime.doctrine_id).get("name", ""))
	_lbl(win, Vector2(822, 18), Vector2(150, 34), doc_txt, 14, Color(0.84, 0.74, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
	var tab: = Button.new(); tab.name = "PotionShelfTab"; tab.position = Vector2(284, 18); tab.size = Vector2(118, 34)
	tab.text = "招募与遗物" if _show_potions else "药剂"; tab.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(tab)
	tab.pressed.connect(func() -> void: _show_potions = not _show_potions; _show_upgrades = false; _show_planning = false; _rebuild())
	win.add_child(tab)
	var utab: = Button.new(); utab.name = "UpgradeTab"; utab.position = Vector2(410, 18); utab.size = Vector2(124, 34)
	utab.text = "招募与遗物" if _show_upgrades else "兵营升阶"; utab.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(utab)
	utab.pressed.connect(func() -> void: _show_upgrades = not _show_upgrades; _show_potions = false; _show_planning = false; _rebuild())
	win.add_child(utab)
	if _show_planning: IZombiePlanningPanel.build(win, manager, _rebuild)
	elif _show_upgrades: IZombieShopUpgradeTab.build(win, manager, _rebuild)
	elif _show_potions: IZombiePotionShelf.build(win, _offers.get("potions", []), _rebuild)
	else: _build_inventory(win)
	_build_footer(win)


func _build_inventory(win: Panel) -> void :
	var y: = 66.0
	if IZombieRogueRuntime.doctrine_id == "":
		_lbl(win, Vector2(28, y), Vector2(944, 24), "僵王流派", 16, Color(0.96, 0.88, 0.56))
		y += 30.0
		var doc_x: = 28.0
		for d in IZombieRogueCatalog.DOCTRINES:
			var did: = str(d["id"])
			var col: = d["accent"] as Color
			var card: = Panel.new()
			card.position = Vector2(doc_x, y);card.size = Vector2(228, 122)
			card.add_theme_stylebox_override("panel", _make_box(Color(0.2, 0.16, 0.26), col, 2, 8))
			win.add_child(card)
			_lbl(card, Vector2(10, 6), Vector2(208, 24), str(d["name"]), 16, col)
			_lbl(card, Vector2(10, 30), Vector2(208, 52), str(d["desc"]), 11, Color(0.92, 0.92, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)
			var pick: = Button.new()
			pick.position = Vector2(108, 86);pick.size = Vector2(110, 28);pick.text = "确立流派"
			pick.focus_mode = Control.FOCUS_NONE;VisualAssets.apply_cta_button_style(pick)
			pick.pressed.connect( func() -> void :
				if IZombieRogueRuntime.doctrine_id != "" or not IZombieRogueRuntime.set_doctrine(did):
					return
				IZombieSaveService.save_checkpoint()
				Sfx.play("card_ready", 0.05)
				_rebuild()
			)
			card.add_child(pick)
			doc_x += 238.0
		y += 134.0


	_lbl(win, Vector2(28, y), Vector2(944, 24), "招募精锐卡", 16, Color(0.88, 0.96, 0.72))
	y += 30.0
	var cx: = 28.0
	var cards_arr: Array = _offers.get("cards", []) as Array
	for cv in cards_arr:
		var c: = cv as Dictionary
		var zid: = str(c["zombie_id"])
		var price: = int(c.get("shop_price", 50))
		var owned: = zid in IZombieRogueRuntime.unlocked_extra_cards
		var afford: = IZombieMode.zomboss_coins >= price
		var slot: = Panel.new()
		slot.position = Vector2(cx, y);slot.size = Vector2(462, 118)
		slot.add_theme_stylebox_override("panel", _make_box(Color(0.2, 0.16, 0.25), Color(0.58, 0.48, 0.72), 2, 8))
		win.add_child(slot)
		var art: = TextureRect.new()
		art.position = Vector2(12, 18);art.size = Vector2(130, 78)
		art.texture = IZombieCardAssets.get_card_texture(zid, not owned)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(art)
		_lbl(slot, Vector2(154, 10), Vector2(294, 26), "%s · %d☀ · %s" % [str(c["short_name"]), int(c["cost"]), str(c["role"])], 16, Color(1.0, 0.92, 0.44))
		_lbl(slot, Vector2(154, 38), Vector2(294, 42), str(c["desc"]), 12, Color(0.9, 0.9, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)
		var buy: = Button.new()
		buy.position = Vector2(318, 82);buy.size = Vector2(130, 28)
		buy.focus_mode = Control.FOCUS_NONE
		buy.text = "已招募" if owned else ("招募 %d币" % price)
		buy.disabled = owned or not afford
		if not buy.disabled: VisualAssets.apply_cta_button_style(buy)
		else: VisualAssets.apply_stone_button_style(buy)
		buy.pressed.connect( func() -> void :
			if IZombieMode.zomboss_coins >= price and IZombieRogueRuntime.unlock_extra_card(zid):
				IZombieMode.zomboss_coins -= price
				IZombieSaveService.save_checkpoint()
				if manager != null and manager.has_method("sync_hand_from_runtime"):
					manager.call("sync_hand_from_runtime")
				Sfx.play("ui_click", 0.04)
				_rebuild()
		)
		slot.add_child(buy)
		cx += 482.0
	if cards_arr.is_empty():
		_lbl(win, Vector2(36, y + 32), Vector2(900, 32), "全部精锐扩展僵尸卡已招募完毕！", 15, Color(0.76, 0.86, 0.72))
	y += 132.0


	_lbl(win, Vector2(28, y), Vector2(944, 24), "僵王遗物", 16, Color(0.68, 0.88, 1.0))
	y += 30.0
	var rx: = 28.0
	for rv in (_offers.get("relics", []) as Array):
		var rel: = rv as Dictionary
		var rid: = str(rel["id"])
		var rprice: = int(rel.get("price", 50))
		var owned_r: = IZombieRogueRuntime.has_relic(rid)
		var afford_r: = IZombieMode.zomboss_coins >= rprice
		var rslot: = Panel.new()
		rslot.position = Vector2(rx, y);rslot.size = Vector2(462, 92)
		rslot.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.2, 0.28), Color(0.46, 0.72, 0.94), 2, 8))
		win.add_child(rslot)
		_lbl(rslot, Vector2(16, 10), Vector2(300, 24), str(rel["name"]), 16, Color(0.74, 0.92, 1.0))
		_lbl(rslot, Vector2(16, 36), Vector2(296, 46), str(rel["desc"]), 12, Color(0.92, 0.92, 0.9), HORIZONTAL_ALIGNMENT_LEFT, true)
		var rbuy: = Button.new()
		rbuy.position = Vector2(322, 32);rbuy.size = Vector2(126, 32);rbuy.focus_mode = Control.FOCUS_NONE
		rbuy.text = "已持有" if owned_r else ("购买 %d币" % rprice)
		rbuy.disabled = owned_r or not afford_r
		if not rbuy.disabled: VisualAssets.apply_cta_button_style(rbuy)
		else: VisualAssets.apply_stone_button_style(rbuy)
		rbuy.pressed.connect( func() -> void :
			if IZombieMode.zomboss_coins >= rprice and IZombieRogueRuntime.add_relic(rid):
				IZombieMode.zomboss_coins -= rprice
				IZombieSaveService.save_checkpoint()
				Sfx.play("ui_click", 0.04)
				_rebuild()
		)
		rslot.add_child(rbuy)
		rx += 482.0

	var owned_names: Array[String] = []
	for rid in IZombieRogueRuntime.relics:
		owned_names.append(str(IZombieRogueCatalog.get_relic(rid).get("name", rid)))
	_lbl(win, Vector2(28, 542), Vector2(390, 42), "已购遗物：%s" % ("暂无" if owned_names.is_empty() else "、".join(owned_names)), 13, Color(0.84, 0.84, 0.88), HORIZONTAL_ALIGNMENT_LEFT, true)


func _build_footer(win: Panel) -> void :
	var plan: = Button.new()
	plan.name = "IZPlanningTab";plan.position = Vector2(424, 536);plan.size = Vector2(122, 48)
	plan.text = "返回货架" if _show_planning else ("选路与实验" if IZombieRoutePlanner.is_fork(IZombieMode.stage_index + 1) else "下关侦察")
	VisualAssets.apply_stone_button_style(plan)
	plan.pressed.connect( func() -> void :
		_show_planning = not _show_planning;_rebuild())
	win.add_child(plan)
	var menu_btn: = Button.new()
	menu_btn.position = Vector2(560, 536)
	menu_btn.size = Vector2(176, 48)
	menu_btn.text = "返回主菜单"
	VisualAssets.apply_stone_button_style(menu_btn)
	menu_btn.pressed.connect( func() -> void : manager.call("return_to_main_menu"))
	win.add_child(menu_btn)

	var next_btn: = Button.new()
	next_btn.position = Vector2(752, 536);next_btn.size = Vector2(220, 48)
	next_btn.text = "出发第 %d 关 ▶" % ((IZombieMode.stage_index + 1) if IZombieMode.endless_mode else mini(IZombieMode.MAX_STAGES, IZombieMode.stage_index + 1))
	next_btn.focus_mode = Control.FOCUS_NONE;next_btn.add_theme_font_size_override("font_size", 18)
	VisualAssets.apply_cta_button_style(next_btn)
	next_btn.pressed.connect( func() -> void :
		var stage: int = IZombieMode.stage_index + 1
		if IZombieRoutePlanner.is_fork(stage) and IZombieRoutePlanner.target_stage != stage and not _show_planning:
			_show_planning = true;_rebuild();return
		if IZombieRoutePlanner.is_fork(stage) and IZombieRoutePlanner.target_stage != stage:
			var hand: Array[String] = manager.get("hand_ids")
			if not IZombieRoutePlanner.fork_boards(stage, hand).is_empty() and not IZombieRoutePlanner.choose(stage, 0, hand):
				next_btn.text = "路线保存失败，重试";return
		next_btn.disabled = true
		Sfx.play("ui_click", 0.04)
		closed.emit(true)
		queue_free()
	)
	win.add_child(next_btn)
