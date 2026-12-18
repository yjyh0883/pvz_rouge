extends RefCounted
class_name MapEventService

## 地图奇遇与花园休整事件服务（具体事件配置在 MapEventCatalog）
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func pick_random_event_id(rng: RandomNumberGenerator, act_index: int = 1, seen_ids: Array = [], chains: Dictionary = {}) -> String:
	return MapEventChainHelper.pick_random_event_id(rng, act_index, seen_ids, chains)

static func get_event(event_id: String) -> Dictionary: return MapEventChainHelper.get_event(event_id)
static func get_event_for_run(event_id: String, run_data: Node) -> Dictionary: return MapEventChainHelper.get_event_for_run(event_id, run_data)

static func get_event_preview_text(event_id: String) -> String:
	var ev := get_event(event_id)
	return "%s\n%s" % [str(ev.get("title", "神秘奇遇")), str(ev.get("teaser", "无战斗事件：提供多选一风险或增益抉择。"))]

static func get_rest_event(run_data: Node = null) -> Dictionary: return MapEventCatalog.get_rest_event(run_data)
static func get_treasure_event(run_data: Node = null) -> Dictionary: return MapEventCatalog.get_treasure_event(run_data)


static func apply_choice(run_data: Node, event_data: Dictionary, choice_idx: int) -> Dictionary:
	var choices: Array = event_data.get("choices", [])
	if run_data == null or choice_idx < 0 or choice_idx >= choices.size():
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var ch: Dictionary = choices[choice_idx]
	if bool(ch.get("disabled", false)): return {"summary": str(ch.get("disabled_reason", "条件未满足，无法选择。")), "gained_levels": 0}
	var g_cost := int(ch.get("gold_cost", 0))
	if g_cost > 0 and not bool(run_data.call("spend_gold", g_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % g_cost, "gained_levels": 0}
	var etype := str(ch.get("effect_type", "add_cells"))
	var summary := ""
	var gained_levels := 0
	var lv_before := int(run_data.get("player_level"))

	var ev_rng := RunRngService.next_for_run(run_data, "event_" + str(event_data.get("id", "ev")))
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
			summary = "花费 %dG：%s（并获得 +%d 脑细胞）" % [g_cost, _grant_random_item(run_data, ev_rng), p_cells]
		"item_plus_gold":
			var ig := int(ch.get("gold", 0)); var item_text := _grant_random_item(run_data, ev_rng)
			run_data.call("add_gold", ig); summary = "%s 额外附赠 +%dG！" % [item_text, ig] if ig > 0 else item_text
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
		"buy_tier2_card_pick":
			var picks := MapEventChainHelper.roll_tier2_card_choices(run_data, ev_rng)
			var bpid := picks[0] if not picks.is_empty() else "peashooter"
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
		"grant_plant_exp_pick":
			summary = str(apply_plant_pick(run_data, "grant_plant_exp_pick", -1, int(ch.get("exp_amount", 1)), 0, ev_rng, bool(ch.get("rarity_exp_bonus", false))).get("summary", ""))
		"upgrade_plant_tier_pick":
			summary = str(apply_plant_pick(run_data, "upgrade_plant_tier_pick", -1, 1, -1 if bool(ch.get("tiered_cost", false)) else 0, ev_rng).get("summary", ""))
		"inscribe_plant_pick":
			var ins_ids := CardInscriptionService.get_all_ids()
			summary = str(CardInscriptionService.apply_to_slot(run_data, 0, ins_ids[ev_rng.randi() % ins_ids.size()], 0).get("summary", "完成铭文刻录。"))
		"upgrade_card_cost_sun":
			var sun_d := int(ch.get("sun_delta", 0))
			if sun_d != 0:
				run_data.set("starting_sun_bonus", maxi(-50, int(run_data.get("starting_sun_bonus")) + sun_d))
			summary = _upgrade_random_deck_card(run_data, ev_rng)
			if sun_d < 0:
				summary += "（开局阳光 %d）" % sun_d
		"random_item":
			summary = _grant_random_item(run_data, ev_rng)
		"sun_economy":
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + int(ch.get("sun", 45)))
			run_data.call("apply_stat_deltas", {"sun_efficiency": float(ch.get("eff", 0.10))})
			summary = "吸收花田星辉！开局阳光 +%d，阳光效率 +%d%%！" % [int(ch.get("sun", 35)), int(round(float(ch.get("eff", 0.12)) * 100.0))]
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
		"random_card":
			var dr := _get_data_registry()
			var card_pool: Array = dr.call("get_all_plant_ids") if dr != null else ["peashooter"]
			summary = _try_give_card(run_data, pick_allowed_plant_id(run_data, card_pool, ev_rng))
		"grave_gamble", "life_for_gold":
			var life_cost := maxi(1, int(ch.get("life_cost", 1)))
			var cur_lives := int(run_data.get("run_lives"))
			if cur_lives - life_cost < 1:
				return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
			run_data.set("run_lives", cur_lives - life_cost)
			var gres: Dictionary = run_data.call("add_brain_cells", int(ch.get("cells", 140)))
			gained_levels = int(gres.get("gained_levels", 0))
			run_data.call("add_gold", int(ch.get("gold", 95)))
			summary = ("破译禁术成功！-%d♥，获得 +%d 脑细胞与 +%dG。" % [life_cost, int(ch.get("cells", 140)), int(ch.get("gold", 95))]) if etype == "grave_gamble" else ("赏金契约完成：-%d♥，获得 +%dG。" % [life_cost, int(ch.get("gold", 95))])
		"card_plus_cells":
			var pool := ["repeater", "snow_pea", "threepeater", "spikeweed", "jalapeno", "cherry_bomb", "sun_shroom", "potato_mine", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood"]
			var picked := pick_allowed_plant_id(run_data, pool, ev_rng)
			var c_note := _try_give_card(run_data, picked)
			var cres: Dictionary = run_data.call("add_brain_cells", 65)
			gained_levels = int(cres.get("gained_levels", 0))
			summary = "%s；同时研读笔记本获得 +65 脑细胞！" % c_note
		"heal_lives":
			if RunModifierHelper.is_rest_heal_disabled(run_data):
				summary = "【过度施肥】生效：无法在休整营回血或修车。"
			else:
				var healed := int(run_data.call("heal_run_lives", int(ch.get("amount", 2))))
				var repaired := int(run_data.call("repair_all_mowers"))
				var max_hp := RunModifierHelper.get_max_lives(run_data)
				var max_mowers := maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(run_data).size())
				if healed > 0 or repaired > 0:
					summary = "防线修复完毕！大脑生命 +%d（当前 ♥ %d/%d），修复小推车 %d 辆（现 %d/%d 辆）。" % [healed, int(run_data.get("run_lives")), max_hp, repaired, max_mowers, max_mowers]
				else:
					run_data.call("add_gold", 25)
					summary = "生命与推车均完好！改为获得 +25G。"
		_:
			var ext_res := MapEventChainHelper.apply_ext_choice(run_data, ch, ev_rng)
			summary = str(ext_res.get("summary", "")); gained_levels = int(ext_res.get("gained_levels", 0))
	gained_levels = maxi(gained_levels, int(run_data.get("player_level")) - lv_before)
	if gained_levels > 0:
		summary += "\n★ 大脑升级 +%d 级！请在下方领取芯片强化！" % gained_levels
	return {"summary": summary, "gained_levels": gained_levels}


static func apply_plant_pick(run_data: Node, effect_type: String, slot_idx: int, amount: int = 1, gold_cost: int = 0, rng: RandomNumberGenerator = null, rarity_exp_bonus: bool = false) -> Dictionary:
	if run_data == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0, "ok": false}
	var deck: Array = run_data.get("deck")
	var dr := _get_data_registry()
	var indices: Array[int] = []
	for i in range(deck.size()):
		if int((deck[i] as Dictionary).get("star", 1)) < PlantGrowthService.MAX_TIER:
			indices.append(i)
	var target_idx := -1 if indices.is_empty() else (slot_idx if (slot_idx in indices) else (indices[rng.randi() % indices.size()] if rng != null else indices[0]))
	var eff_cost := (40 if target_idx < 0 else PlantGrowthService.get_pod_upgrade_cost(int((deck[target_idx] as Dictionary).get("star", 1)))) if gold_cost < 0 else gold_cost
	if eff_cost > 0 and not bool(run_data.call("spend_gold", eff_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % eff_cost, "gained_levels": 0, "ok": false}
	if indices.is_empty():
		var pct := 0.18 if effect_type == "upgrade_plant_tier_pick" else 0.12
		run_data.call("apply_stat_deltas", {"damage_pct": pct})
		return {"summary": "全植物均已满阶！转化为全队植物伤害 +%d%%！" % int(round(pct * 100.0)), "gained_levels": 0, "ok": true}
	var slot := PlantGrowthService.normalize_slot(deck[target_idx] as Dictionary)
	var pid := str(slot["plant_id"])
	var old_t := int(slot["star"])
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname := pd.plant_name if pd else pid
	if effect_type == "grant_plant_exp_pick":
		var actual_amount := maxi(1, amount) + (1 if rarity_exp_bonus and pd != null and StarterShopService.get_plant_rarity(pd) in ["common", "rare"] else 0)
		var sim := PlantGrowthService.simulate_exp_gain(old_t, int(slot["exp"]), actual_amount)
		slot["star"] = int(sim["tier"]); slot["exp"] = int(sim["exp"])
		deck[target_idx] = slot
		var up_txt := ("并晋升至 %d阶！" % int(sim["tier"])) if int(sim["tier"]) > old_t else ("（现 %d阶 %s）" % [int(sim["tier"]), PlantGrowthService.format_exp_text(int(sim["tier"]), int(sim["exp"]))])
		return {"summary": "特训完成！【%s】获得 +%d 经验，%s" % [pname, actual_amount, up_txt], "gained_levels": 0, "ok": true}
	deck[target_idx] = PlantGrowthService.upgrade_slot_tier(slot, 1)
	return {"summary": "超频催熟成功！【%s】晋升至 %d阶！" % [pname, int((deck[target_idx] as Dictionary)["star"])], "gained_levels": 0, "ok": true}


static func _upgrade_random_deck_card(run_data: Node, rng: RandomNumberGenerator = null) -> String:
	var deck: Array = run_data.get("deck")
	var dr := _get_data_registry()
	var indices: Array[int] = []
	for i in range(deck.size()):
		if int(deck[i].get("star", 1)) < PlantGrowthService.MAX_TIER:
			indices.append(i)
	if indices.is_empty():
		run_data.call("apply_stat_deltas", {"damage_pct": 0.20})
		return "全植物均已满阶！转化为全队植物伤害 +20%！"
	var r_idx := (rng.randi() % indices.size()) if rng != null else (randi() % indices.size())
	var pick_idx := indices[r_idx]
	deck[pick_idx] = PlantGrowthService.upgrade_slot_tier(deck[pick_idx], 1)
	var new_tier := int(deck[pick_idx].get("star", 1))
	var pid := str(deck[pick_idx].get("plant_id", ""))
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname := pd.plant_name if pd else pid
	return "进阶成功！【%s】晋升至 %d阶！" % [pname, new_tier]


static func pick_allowed_plant_id(run_data: Node, candidates: Array, rng: RandomNumberGenerator = null) -> String:
	var dr := _get_data_registry()
	var allowed: Array[String] = []
	for pid_v in candidates:
		var pid := str(pid_v)
		if pid == "":
			continue
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr != null else null
		if pd != null and (BrainTraitService.is_plant_banned(run_data, pd) or not LootRarityHelper.has_upgrade_base_in_run(run_data, pd)):
			continue
		allowed.append(pid)
	if allowed.is_empty() and dr != null:
		var fallback: Array = dr.call("query_plants_by_tags", ["common"] as Array[String])
		for pv in fallback:
			var fpd := pv as PlantData
			if fpd != null and not BrainTraitService.is_plant_banned(run_data, fpd) and LootRarityHelper.has_upgrade_base_in_run(run_data, fpd):
				allowed.append(fpd.plant_id)
	if allowed.is_empty():
		return "peashooter"
	var r := rng if rng != null else RunRngService.next_for_run(run_data, "event_plant")
	return allowed[r.randi() % allowed.size()]


static func grant_plant_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	return _try_give_card(run_data, plant_id, tier)


static func grant_random_relic(run_data: Node, rng: RandomNumberGenerator = null) -> String:
	return _grant_random_item(run_data, rng)


static func _try_give_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	var dr := _get_data_registry()
	var pd: PlantData = dr.call("get_plant", plant_id) as PlantData if dr else null
	var pname := pd.plant_name if pd else plant_id
	if pd != null and BrainTraitService.is_plant_banned(run_data, pd):
		var comp_g := 25 * maxi(1, tier)
		var comp_c := 40 * maxi(1, tier)
		run_data.call("add_gold", comp_g)
		run_data.call("add_brain_cells", comp_c)
		return "当前大脑禁用【%s】，已折算为 +%dG 与 +%d 脑细胞" % [pname, comp_g, comp_c]
	var res := str(run_data.call("add_plant_card", plant_id, tier, true))
	match res:
		"upgraded": return "【%s】吸收经验完成进阶" % pname
		"exp_added": return "【%s】植物经验 +%d" % [pname, PlantGrowthService.get_card_exp_value(tier)]
		"max_overflow": return "【%s】已满阶，溢出转化为 +%d 脑细胞与 +%dG" % [pname, PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS, EconomyService.MAX_OVERFLOW_GOLD]
		"added": return "【%s】加入植物库" % pname
	run_data.call("add_brain_cells", 45)
	return "植物库已满，【%s】分解为 +45 脑细胞" % pname


static func _grant_random_item(run_data: Node, rng: RandomNumberGenerator = null) -> String:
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
			if it.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(run_data):
				continue
			pool.append(it)
	if pool.is_empty():
		for it_f in items:
			var itd := it_f as ItemData
			if itd != null and not (itd.slot_bonus > 0 and cur_slots >= RunMetaHelper.get_card_slot_cap(run_data)) and PostBattleLootHelper.can_offer_item(itd, owned):
				pool.append(itd)
	if pool.is_empty():
		run_data.call("add_brain_cells", 120)
		return "转化 +120 脑细胞。"
	var p_idx := (rng.randi() % pool.size()) if rng != null else (randi() % pool.size())
	var picked: ItemData = pool[p_idx]
	if run_data.has_method("acquire_item"):
		run_data.call("acquire_item", picked)
	else:
		owned.append(picked.item_id)
		run_data.call("apply_stat_deltas", picked.stat_mods)
	return "获得战备饰品【%s】！（%s）" % [picked.item_name, picked.description]
