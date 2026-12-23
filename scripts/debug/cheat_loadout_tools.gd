extends RefCounted
class_name CheatLoadoutTools

## Debug-only virtual chooser catalog. Actual selected cards are injected when confirmed.
static var free_cards := false
const SLOT_LEDGER := "debug_item_slot_ledger"


static func can_use_free_cards() -> bool:
	return OS.is_debug_build() and free_cards


static func selection_deck(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var known := {}
	for slot in rd.get("deck"):
		var s := PlantGrowthService.normalize_slot(slot)
		out.append(s); known[str(s["plant_id"])] = true
	if can_use_free_cards():
		for id in DataRegistry.get_all_plant_ids():
			if not known.has(id):
				out.append(PlantGrowthService.normalize_slot({"plant_id": id, "star": 1}))
	return out


static func _plant_id(name: String) -> String:
	if DataRegistry.get_plant(name) != null:
		return name
	for id in DataRegistry.get_all_plant_ids():
		if DataRegistry.get_plant(id).plant_name == name:
			return id
	return ""


static func _item_id(name: String) -> String:
	if DataRegistry.get_item(name) != null:
		return name
	for it in DataRegistry.get_all_items():
		if it.item_name == name:
			return it.item_id
	return ""


static func commit_selected(rd: Node, ids: Array, tiers: Dictionary = {}) -> void:
	if not OS.is_debug_build() or rd == null:
		return
	var deck: Array = rd.get("deck")
	for id in ids:
		if DataRegistry.get_plant(str(id)) == null:
			continue
		var i := PlantGrowthService.find_plant_slot(deck, str(id))
		if i < 0:
			deck.append(PlantGrowthService.normalize_slot({"plant_id": id, "star": int(tiers.get(id, 1))}))
		elif tiers.has(id):
			var slot := PlantGrowthService.normalize_slot(deck[i])
			slot["star"] = clampi(int(tiers[id]), 1, PlantGrowthService.MAX_TIER)
			slot["exp"] = 0
			deck[i] = slot
	rd.set("card_slots", clampi(maxi(int(rd.get("card_slots")), ids.size()), 1, LoadoutService.MAX_CARD_SLOTS))
	rd.call("set_battle_loadout", ids)
	rd.call("_sync_unlocked_plants")


static func _parse_cards(args: PackedStringArray, offset: int) -> Dictionary:
	var ids: Array[String] = []
	var tiers: Dictionary = {}
	for i in range(offset, args.size()):
		var part := args[i].split(":")
		var id := _plant_id(part[0])
		if id == "" or part.size() > 2:
			return {"error": "未知植物：" + args[i]}
		if part.size() == 2:
			if not part[1].is_valid_int() or int(part[1]) < 1 or int(part[1]) > PlantGrowthService.MAX_TIER:
				return {"error": "星级必须为1–4：" + args[i]}
			tiers[id] = int(part[1])
		if not ids.has(id): ids.append(id)
	return {"ids": ids, "tiers": tiers}


static func execute(args: PackedStringArray, gm: GameManager) -> String:
	if not OS.is_debug_build():
		return "仅开发版本"
	match args[0].to_lower():
		"unlock_all":
			UnlockService.debug_unlock_plants = true
			free_cards = true
			_refresh_choosers()
			return "全部植物临时解锁并允许自由选卡；不会写入永久解锁记录"
		"unlock_normal":
			UnlockService.debug_unlock_plants = false
			free_cards = false
			_refresh_choosers()
			return "已恢复正常解锁规则，已加入当前对局的卡牌保留"
		"cards":
			return _cards(args, gm)
		"item", "items":
			return _items(args, gm)
	return ""


static func _cards(args: PackedStringArray, gm: GameManager) -> String:
	var sub := args[1].to_lower() if args.size() > 1 else "status"
	match sub:
		"free":
			free_cards = true
			UnlockService.debug_unlock_plants = true
			_refresh_choosers()
			return "自由选卡已开启，选卡界面可选全部植物；cards set 可直接修改当前战斗卡槽"
		"normal":
			free_cards = false; UnlockService.debug_unlock_plants = false
			_refresh_choosers()
			return "已关闭自由选卡，已添加卡牌保留在当前对局"
		"list":
			var all: Array[String] = []
			for id in DataRegistry.get_all_plant_ids():
				all.append(id + " · " + DataRegistry.get_plant(id).plant_name)
			all.sort()
			return "\n".join(all)
		"status":
			return "当前卡槽：%s（%d/%d）" % [" ".join(RunData.battle_loadout), RunData.battle_loadout.size(), RunData.card_slots]
		"set", "add", "remove":
			var parsed := _parse_cards(args, 2)
			if parsed.has("error"): return str(parsed["error"])
			var ids: Array[String] = []
			var requests: Array[String] = parsed["ids"]
			if requests.is_empty(): return "请指定植物ID，支持 peashooter:4"
			if sub == "set":
				ids = requests
			else:
				ids.assign(RunData.battle_loadout)
				for id in requests:
					if sub == "add" and not ids.has(id): ids.append(id)
					elif sub == "remove": ids.erase(id)
			if ids.is_empty() or ids.size() > LoadoutService.MAX_CARD_SLOTS:
				return "出战卡槽需为 1–12 张不同植物"
			commit_selected(RunData, ids, parsed["tiers"] if sub != "remove" else {})
			_refresh_battle(gm)
			return "出战卡已更新： " + " ".join(ids)
	return "cards list / free / normal / set <植物ID:星级...> / add <ID> / remove <ID> / status"


static func _items(args: PackedStringArray, gm: GameManager) -> String:
	var sub := args[1].to_lower() if args.size() > 1 else "status"
	if sub == "list":
		var all: Array[String] = []
		for it in DataRegistry.get_all_items(): all.append(it.item_id + " · " + it.item_name)
		all.sort()
		return "\n".join(all)
	if sub == "status":
		var counts := {}
		for id in RunData.owned_items: counts[id] = int(counts.get(id, 0)) + 1
		var out: Array[String] = []
		for id in counts: out.append("%s ×%d" % [id, counts[id]])
		return "无饰品" if out.is_empty() else "\n".join(out)
	if args.size() < 3 or not sub in ["add", "remove"]:
		return "item list / status / add <饰品ID> [数量] / remove <饰品ID> [数量]"
	var id := _item_id(args[2])
	if id == "": return "未知饰品：" + args[2]
	var item := DataRegistry.get_item(id)
	var count := clampi(int(args[3]), 1, 20) if args.size() > 3 and args[3].is_valid_int() else 1
	var ledger: Array = RunData.run_modifiers.get(SLOT_LEDGER, [])
	var changed := 0
	for i in range(count):
		if sub == "add":
			var before := RunData.card_slots
			RunData.owned_items.append(id)
			RunData.apply_stat_deltas(item.stat_mods)
			RunData.card_slots = before + maxi(0, mini(item.slot_bonus, RunMetaHelper.get_card_slot_cap(RunData) - before))
			ledger.append({"id": id, "slots": maxi(0, RunData.card_slots - before)})
			changed += 1
		else:
			var pos := RunData.owned_items.rfind(id)
			if pos < 0: break
			var reverse := {}
			for k in item.stat_mods: reverse[k] = -float(item.stat_mods[k])
			RunData.apply_stat_deltas(reverse)
			RunData.owned_items.remove_at(pos)
			# Debug additions remember actual granted slots (including overflow at cap).
			var lost := maxi(0, item.slot_bonus)
			for j in range(ledger.size() - 1, -1, -1):
				if str(ledger[j].get("id")) == id:
					lost = int(ledger[j].get("slots", 0)); ledger.remove_at(j); break
			RunData.card_slots = maxi(mini(RunData.card_slots, LoadoutService.BASE_CARD_SLOTS), RunData.card_slots - lost)
			changed += 1
	RunData.run_modifiers[SLOT_LEDGER] = ledger
	RunData.set_battle_loadout(RunData.battle_loadout)
	_refresh_battle(gm, true)
	return "%s %s ×%d；当前持有 %d 个" % ["增加" if sub == "add" else "移除", item.item_name, changed, RunData.owned_items.count(id)]


static func _refresh_choosers() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	for n in tree.get_nodes_in_group("debug_seed_chooser"):
		if n.has_method("_refresh_all"): n.call("_refresh_all")


static func _refresh_battle(gm: GameManager, stats_changed: bool = false) -> void:
	_refresh_choosers()
	if gm == null or not is_instance_valid(gm):
		return
	if stats_changed and gm.grid_manager != null:
		for v in gm.grid_manager.get_all_plants():
			var p := v as PlantBase
			if p == null or not is_instance_valid(p) or not p.is_active: continue
			var ratio := p.current_health / maxf(1.0, p.max_effective_health)
			p.max_effective_health = p.get_effective_stat("max_health")
			p.current_health = maxf(1.0, p.max_effective_health * clampf(ratio, 0.0, 1.0))
			p._update_health_bar()
			p.refresh_damage_visuals()
	if gm.hud != null and not gm.hud.is_conveyor_active():
		gm.hud.clear_selection()
		gm.hud._create_plant_cards()
		gm.hud._on_sun_changed(gm.current_sun, 0)
