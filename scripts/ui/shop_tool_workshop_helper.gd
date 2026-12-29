extends RefCounted
class_name ShopToolWorkshopHelper

## 戴夫商店「工具工坊」服务按钮（铲子 / 手套 / 缓时怀表 / 推车改装 Lv.1→Lv.2→Lv.3 顺序升级）


static func append_tool_button(shop: Node, box: Container, rd: Node) -> void:
	if shop == null or box == null or rd == null:
		return
	var upgradable: Array[Dictionary] = _collect_next_upgrades(rd)
	if upgradable.is_empty():
		return
	var used: bool = bool(RunModifierHelper.get_mods(rd).get("shop_tool_upgrade_used", false))
	var min_cost: int = 999999
	var can_any: bool = false
	for info: Dictionary in upgradable:
		var c: int = int(info.get("cost", 0))
		min_cost = mini(min_cost, c)
		if not used and bool(rd.call("can_afford_gold", c)):
			can_any = true
	var btn: Button = Button.new()
	btn.name = "ToolWorkshopBtn"
	btn.text = "工具工坊\n(已用)" if used else ("工具工坊\n%dG起" % min_cost)
	btn.disabled = used or not can_any
	btn.tooltip_text = ""
	btn.custom_minimum_size = Vector2(134, 52)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	VisualAssets.apply_small_button_style(btn)
	btn.pressed.connect(func() -> void: _open_menu(shop, btn, rd))
	box.add_child(btn)


static func _collect_next_upgrades(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tid: String in ToolUpgradeService.TOOLS:
		if ToolUpgradeService.can_upgrade(tid, rd):
			var info: Dictionary = ToolUpgradeService.get_next_upgrade(tid, rd)
			if not info.is_empty():
				out.append(info)
	return out


static func _open_menu(shop: Node, _btn: Button, rd: Node) -> void:
	if bool(RunModifierHelper.get_mods(rd).get("shop_tool_upgrade_used", false)):
		return
	var list: Array[Dictionary] = _collect_next_upgrades(rd)
	if list.is_empty():
		return
	var opts: Array[Dictionary] = []
	for i: int in range(list.size()):
		var info: Dictionary = list[i]
		var cost: int = int(info.get("cost", 0))
		opts.append({
			"id": i,
			"label": "Lv.%d %s（%dG）" % [int(info.get("level", 2)), str(info.get("name", "")), cost],
			"sub": str(info.get("desc", "")),
			"disabled": not bool(rd.call("can_afford_gold", cost)),
		})
	Pvz1ChoiceModal.open(shop, "工具工坊升级", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= list.size():
			return
		var pick: Dictionary = list[i]
		var cost: int = int(pick.get("cost", 0))
		if not bool(rd.call("spend_gold", cost)):
			Sfx.play("ui_error", 0.03)
			return
		var tid: String = str(pick.get("tool_id", ""))
		var done: Dictionary = ToolUpgradeService.upgrade_tool(rd, tid)
		if not done.is_empty():
			RunModifierHelper.set_mod(rd, "shop_tool_upgrade_used", true)
			FeedbackFX.spawn_buff_banner(shop, "工具升级：%s Lv.%d" % [str(done["name"]), int(done["level"])], str(done["desc"]), ToolUpgradeService.get_tier_tint(tid, rd), VisualAssets.get_texture("res://assets/ui/icon_upgrade.png"))
			Sfx.play("shop_buy", 0.04)
			shop.call("_refresh_all")
	, "ToolWorkshopModal")


static func open_camp_tool_modal(host: Control, rd: Node, on_done: Callable) -> Control:
	if host == null or rd == null:
		return null
	var list: Array[Dictionary] = _collect_next_upgrades(rd)
	if list.is_empty():
		return null
	var opts: Array[Dictionary] = []
	for i: int in range(list.size()):
		var info: Dictionary = list[i]
		opts.append({
			"id": i,
			"label": "Lv.%d %s（营地免费锻造）" % [int(info.get("level", 2)), str(info.get("name", ""))],
			"sub": str(info.get("desc", "")),
		})
	return Pvz1ChoiceModal.open(host, "营地工具锻造", opts, func(id: Variant) -> void:
		var i: int = int(id)
		if i < 0 or i >= list.size():
			return
		var tid: String = str(list[i].get("tool_id", ""))
		var done: Dictionary = ToolUpgradeService.upgrade_tool(rd, tid)
		if not done.is_empty():
			FeedbackFX.spawn_buff_banner(host, "工具锻造：%s Lv.%d" % [str(done["name"]), int(done["level"])], str(done["desc"]), ToolUpgradeService.get_tier_tint(tid, rd), VisualAssets.get_texture("res://assets/ui/shovel.png"))
			Sfx.play("shop_buy", 0.04)
			if on_done.is_valid():
				on_done.call("工具锻造：【%s Lv.%d】\n%s" % [str(done["name"]), int(done["level"]), str(done["desc"])])
	, "CampToolModal")
