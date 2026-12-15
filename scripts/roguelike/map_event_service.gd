extends RefCounted
class_name MapEventService

## 地图奇遇与花园休整事件服务（具体事件配置在 MapEventCatalog）
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func pick_random_event_id(rng: RandomNumberGenerator) -> String:
	var idx := rng.randi() % MapEventCatalog.EVENTS.size()
	return str(MapEventCatalog.EVENTS[idx]["id"])


static func get_event(event_id: String) -> Dictionary:
	for ev in MapEventCatalog.EVENTS:
		if str(ev["id"]) == event_id:
			return ev.duplicate(true)
	return MapEventCatalog.EVENTS[0].duplicate(true)


static func get_event_preview_text(event_id: String) -> String:
	var ev := get_event(event_id)
	return "%s\n%s" % [str(ev.get("title", "神秘奇遇")), str(ev.get("teaser", "无战斗事件：提供多选一风险或增益抉择。"))]


static func get_rest_event(run_data: Node = null) -> Dictionary:
	return MapEventCatalog.get_rest_event(run_data)


static func get_treasure_event() -> Dictionary:
	return MapEventCatalog.get_treasure_event()


static func apply_choice(run_data: Node, event_data: Dictionary, choice_idx: int) -> Dictionary:
	var choices: Array = event_data.get("choices", [])
	if run_data == null or choice_idx < 0 or choice_idx >= choices.size():
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var ch: Dictionary = choices[choice_idx]
	var g_cost := int(ch.get("gold_cost", 0))
	if g_cost > 0 and not bool(run_data.call("spend_gold", g_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % g_cost, "gained_levels": 0}
	var etype := str(ch.get("effect_type", "add_cells"))
	var summary := ""
	var gained_levels := 0

	match etype:
		"add_gold":
			var ga := int(ch.get("amount", 45)); run_data.call("add_gold", ga)
			summary = "收获闪亮金币 +%dG！" % ga
		"cells_and_gold":
			var cg := int(ch.get("gold", 20)); var cc := int(ch.get("cells", 60))
			run_data.call("add_gold", cg); gained_levels = int(run_data.call("add_brain_cells", cc).get("gained_levels", 0))
			summary = "获得 +%d 金币与 +%d 脑细胞经验！" % [cg, cc]
		"paid_random_item":
			var p_cells := int(ch.get("cells", 30))
			gained_levels = int(run_data.call("add_brain_cells", p_cells).get("gained_levels", 0))
			summary = "花费 %dG：%s（并获得 +%d 脑细胞）" % [g_cost, _grant_random_item(run_data), p_cells]
		"item_plus_gold":
			var ig := int(ch.get("gold", 25)); run_data.call("add_gold", ig)
			summary = "%s 额外附赠 +%dG！" % [_grant_random_item(run_data), ig]
		"add_card_slots":
			var amt := int(ch.get("amount", 1))
			var gained := int(run_data.call("add_card_slots", amt))
			if gained > 0:
				summary = "扩建成功！出战卡槽上限 +%d（当前 %d/%d 格）！" % [gained, int(run_data.get("card_slots")), LoadoutService.MAX_CARD_SLOTS]
			elif g_cost > 0:
				run_data.call("apply_stat_deltas", {"damage_pct": 0.15})
				summary = "卡槽已达 12 格上限！转化为全队植物伤害 +15%！"
			else:
				run_data.call("add_gold", 45)
				summary = "卡槽已达 12 格上限！改为获得 +45G！"
		"add_card_slots_risk":
			var r_amt := int(ch.get("amount", 2))
			var r_gained := int(run_data.call("add_card_slots", r_amt))
			run_data.call("apply_stat_deltas", {"plant_hp_pct": float(ch.get("hp_penalty", -0.10))})
			if r_gained > 0:
				summary = "改装完成！出战卡槽上限 +%d（当前 %d/%d 格，植物生命 -10%%）！" % [r_gained, int(run_data.get("card_slots")), LoadoutService.MAX_CARD_SLOTS]
			else:
				run_data.call("add_gold", 60)
				summary = "卡槽已满 12 格！改为获得 +60G（植物生命 -10%）！"
		"buy_tier2_card":
			var bpool := ["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "spikeweed", "cherry_bomb", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood", "potato_mine"]
			var bpid := str(bpool[randi() % bpool.size()])
			summary = "花费 %dG 购入 2 阶幼苗：%s" % [g_cost, _try_give_card(run_data, bpid, 2)]
		"blood_for_gold":
			run_data.call("apply_stat_deltas", {"plant_hp_pct": -0.10}); run_data.call("add_gold", 80)
			summary = "签下契约：植物生命 -10%，立刻获得 +80G！"
		"add_cells":
			var amt := int(ch.get("amount", 100))
			var res: Dictionary = run_data.call("add_brain_cells", amt)
			gained_levels = int(res.get("gained_levels", 0))
			summary = "成功萃取 +%d 脑细胞经验！" % amt
		"add_sun_bonus":
			var s_amt := int(ch.get("amount", 40))
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + s_amt)
			summary = "整备完成！本局每战开局阳光永久 +%d。" % s_amt
		"upgrade_card_cost_sun":
			var sun_d := int(ch.get("sun_delta", 0))
			if sun_d != 0:
				run_data.set("starting_sun_bonus", maxi(-50, int(run_data.get("starting_sun_bonus")) + sun_d))
			summary = _upgrade_random_deck_card(run_data)
			if sun_d < 0:
				summary += "（开局阳光 %d）" % sun_d
		"random_item":
			summary = _grant_random_item(run_data)
		"sun_economy":
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + int(ch.get("sun", 45)))
			run_data.call("apply_stat_deltas", {"sun_efficiency": float(ch.get("eff", 0.10))})
			summary = "吸收花田星辉！开局阳光 +45，阳光效率 +10%！"
		"stat_bundle":
			var st: Dictionary = ch.get("stats", {})
			run_data.call("apply_stat_deltas", st)
			summary = "属性永久强化已生效：%s" % str(ch.get("effect_desc", ""))
		"grant_cards":
			var ids: Array = ch.get("cards", [])
			var notes: Array[String] = []
			for pid in ids:
				notes.append(_try_give_card(run_data, str(pid)))
			summary = "秘境收获：" + "；".join(notes)
		"grant_cards_and_gold":
			var cg_ids: Array = ch.get("cards", [])
			var cg_notes: Array[String] = []
			for pid in cg_ids:
				cg_notes.append(_try_give_card(run_data, str(pid)))
			var g_ext := int(ch.get("gold", 35))
			run_data.call("add_gold", g_ext)
			summary = "%s；额外获得 +%dG！" % ["；".join(cg_notes), g_ext]
		"grave_gamble":
			var gres: Dictionary = run_data.call("add_brain_cells", 120)
			gained_levels = int(gres.get("gained_levels", 0))
			run_data.call("add_gold", 65)
			run_data.call("apply_stat_deltas", {"plant_hp_pct": -0.10})
			summary = "破译禁术成功！获得 +120 脑细胞与 +65G（植物生命 -10%）。"
		"card_plus_cells":
			var pool := ["repeater", "snow_pea", "threepeater", "spikeweed", "jalapeno", "cherry_bomb", "sun_shroom", "potato_mine", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood"]
			var picked := str(pool[randi() % pool.size()])
			var c_note := _try_give_card(run_data, picked)
			var cres: Dictionary = run_data.call("add_brain_cells", 65)
			gained_levels = int(cres.get("gained_levels", 0))
			summary = "%s；同时研读笔记本获得 +65 脑细胞！" % c_note
		"heal_lives":
			var healed := int(run_data.call("heal_run_lives", int(ch.get("amount", 2))))
			var repaired := int(run_data.call("repair_all_mowers"))
			if healed > 0 or repaired > 0:
				summary = "防线修复完毕！大脑生命 +%d（当前 ♥ %d/5），修复小推车 %d 辆（现 5/5 辆）。" % [healed, int(run_data.get("run_lives")), repaired]
			else:
				run_data.call("add_gold", 45)
				run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + 30)
				summary = "生命与推车均完好！改为获得 +45G 与永久开局阳光 +30。"

	if gained_levels > 0:
		summary += "\n★ 大脑升级 +%d 级！请在下方领取芯片强化！" % gained_levels
	return {"summary": summary, "gained_levels": gained_levels}


static func _upgrade_random_deck_card(run_data: Node) -> String:
	var deck: Array = run_data.get("deck")
	var dr := _get_data_registry()
	var indices: Array[int] = []
	for i in range(deck.size()):
		if int(deck[i].get("star", 1)) < PlantGrowthService.MAX_TIER:
			indices.append(i)
	if indices.is_empty():
		run_data.call("apply_stat_deltas", {"damage_pct": 0.20})
		return "全植物均已满阶！转化为全队植物伤害 +20%！"
	var pick_idx := indices[randi() % indices.size()]
	deck[pick_idx] = PlantGrowthService.upgrade_slot_tier(deck[pick_idx], 1)
	var new_tier := int(deck[pick_idx].get("star", 1))
	var pid := str(deck[pick_idx].get("plant_id", ""))
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname := pd.plant_name if pd else pid
	return "进阶成功！【%s】晋升至 %d阶！" % [pname, new_tier]


static func grant_plant_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	return _try_give_card(run_data, plant_id, tier)


static func grant_random_relic(run_data: Node) -> String:
	return _grant_random_item(run_data)


static func _try_give_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	var dr := _get_data_registry()
	var pd: PlantData = dr.call("get_plant", plant_id) as PlantData if dr else null
	var pname := pd.plant_name if pd else plant_id
	var res := str(run_data.call("add_plant_card", plant_id, tier, true))
	match res:
		"upgraded": return "【%s】吸收经验完成进阶" % pname
		"exp_added": return "【%s】植物经验 +%d" % [pname, PlantGrowthService.get_card_exp_value(tier)]
		"max_overflow": return "【%s】已满阶，溢出转化为 +%d 脑细胞与 +%dG" % [pname, PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS, EconomyService.MAX_OVERFLOW_GOLD]
		"added": return "【%s】加入植物库" % pname
	run_data.call("add_brain_cells", 45)
	return "植物库已满，【%s】分解为 +45 脑细胞" % pname


static func _grant_random_item(run_data: Node) -> String:
	var dr := _get_data_registry()
	if dr == null:
		run_data.call("add_brain_cells", 120)
		return "研究所转化 +120 脑细胞。"
	var items: Array = dr.call("get_all_items")
	var owned: Array = run_data.get("owned_items")
	var cur_slots := int(run_data.get("card_slots"))
	var pool: Array = []
	for it in items:
		if it is ItemData and not (it.item_id in owned):
			if it.slot_bonus > 0 and cur_slots >= LoadoutService.MAX_CARD_SLOTS:
				continue
			pool.append(it)
	if pool.is_empty():
		pool = items
	if pool.is_empty():
		run_data.call("add_brain_cells", 120)
		return "转化 +120 脑细胞。"
	var picked: ItemData = pool[randi() % pool.size()]
	if run_data.has_method("acquire_item"):
		run_data.call("acquire_item", picked)
	else:
		owned.append(picked.item_id)
		run_data.call("apply_stat_deltas", picked.stat_mods)
	return "获得战备饰品【%s】！（%s）" % [picked.item_name, picked.description]
