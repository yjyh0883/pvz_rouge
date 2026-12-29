extends RefCounted
class_name MapEventChainHelper



const RARITY_ORDER: = {"common": 1, "rare": 2, "epic": 3, "legend": 4}


static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func get_all_events() -> Array:
	var out: Array = []
	for ev in MapEventCatalog.EVENTS: out.append(ev)
	for ev in MapEventCatalogExt.EVENTS: out.append(ev)
	for ev in BloodEventHelper.EVENTS: out.append(ev)
	return out


static func get_event(event_id: String) -> Dictionary:
	if event_id in [WaterEventService.DRIFT_EVENT_ID, "waterworld_drift_merchant"]:
		return WaterEventService.get_drift_merchant_event(event_id)
	for ev_v in get_all_events():
		var ev: = ev_v as Dictionary
		if str(ev.get("id", "")) == event_id:
			return ev.duplicate(true)
	return (MapEventCatalog.EVENTS[0] as Dictionary).duplicate(true)


static func _matches_act(ev: Dictionary, act_index: int) -> bool:
	var min_a: = int(ev.get("min_act", 1))
	var max_a: = int(ev.get("max_act", 99))
	return act_index >= min_a and act_index <= max_a


static func pick_random_event_id(rng: RandomNumberGenerator, act_index: int = 1, seen_ids: Array = [], chains: Dictionary = {}, water_event_eligible: bool = false) -> String:
	var all_evs: = get_all_events()
	var chain_pool: Array[String] = []
	var fresh_pool: Array[String] = []
	var fallback_pool: Array[String] = []
	for ev_v in all_evs:
		var ev: = ev_v as Dictionary
		var eid: = str(ev.get("id", ""))
		if eid == "" or not _matches_act(ev, act_index) or eid in ["dave_slot_machine", "vase_breaker"] or eid in MapEventWeightHelper.DISABLED_NATURAL_EVENT_IDS:
			continue
		if ev.has("chain_req"):
			var req: = ev["chain_req"] as Dictionary
			var cid: = str(req.get("id", ""))
			var st: = int(req.get("stage", 0))
			if cid != "" and int(chains.get(cid, 0)) == st and not (eid in seen_ids):
				chain_pool.append(eid)
			continue
		fallback_pool.append(eid)
		if not (eid in seen_ids):
			fresh_pool.append(eid)

	if not chain_pool.is_empty():
		return chain_pool[(rng.randi() % chain_pool.size()) if rng != null else 0]
	if water_event_eligible and rng != null and rng.randf() < 0.28 and not (WaterEventService.DRIFT_EVENT_ID in seen_ids):
		return WaterEventService.DRIFT_EVENT_ID
	var pool: Array[String] = fresh_pool if not fresh_pool.is_empty() else fallback_pool
	if pool.is_empty():
		return str((MapEventCatalog.EVENTS[0] as Dictionary).get("id", "dave_pod"))
	return MapEventWeightHelper.pick_weighted_from_pool(pool, act_index, rng)


static func pick_event_for_map_node(rng: RandomNumberGenerator, act_index: int, opts: Dictionary) -> String:
	var used_v: Variant = opts.get("used_events", [])
	var used: Array = used_v if used_v is Array else []
	if not (used_v is Array):
		opts["used_events"] = used
	var chains_v: Variant = opts.get("event_chains", {})
	var chains: Dictionary = chains_v as Dictionary if chains_v is Dictionary else {}
	var eid: = pick_random_event_id(rng, act_index, used, chains, bool(opts.get("water_event_eligible", false)))
	if eid != "" and not (eid in used):
		used.append(eid)
	return eid


static func check_requirement(run_data: Node, req: Dictionary) -> Dictionary:
	if req.is_empty():
		return {"ok": true, "reason": ""}
	if run_data == null:
		return {"ok": false, "reason": str(req.get("hint", "条件未满足"))}
	var hint: = str(req.get("hint", "条件未满足"))

	if req.has("min_lives"):
		var min_hp: = int(req["min_lives"])
		if int(run_data.get("run_lives")) < min_hp:
			return {"ok": false, "reason": hint}

	if req.has("plant") or req.has("any_plant"):
		var targets: Array[String] = []
		if req.has("plant"):
			targets.append(str(req["plant"]))
		for pv in (req.get("any_plant", []) as Array):
			targets.append(str(pv))
		var found: = false
		for sv in (run_data.get("deck") as Array):
			var sd: = sv as Dictionary
			var pid: = str(sd.get("plant_id", ""))
			var mid: = str(sd.get("mimic_id", ""))
			if (pid in targets) or (mid != "" and (mid in targets)):
				found = true
				break
		if not found:
			return {"ok": false, "reason": hint}

	if req.has("tag"):
		var tag: = str(req["tag"])
		var need: = maxi(1, int(req.get("min", 1)))
		var dr: = _dr()
		var matched: Dictionary = {}
		if dr != null:
			for sv in (run_data.get("deck") as Array):
				var pid: = str((sv as Dictionary).get("plant_id", ""))
				if pid == "" or matched.has(pid):
					continue
				var pd: = dr.call("get_plant", pid) as PlantData
				if pd != null and (tag in pd.tags):
					matched[pid] = true
		if matched.size() < need:
			return {"ok": false, "reason": hint}

	if req.has("item"):
		var owned: Array = run_data.get("owned_items") if run_data.get("owned_items") is Array else []
		if not (str(req["item"]) in owned):
			return {"ok": false, "reason": hint}

	return {"ok": true, "reason": ""}


static func get_event_for_run(event_id: String, run_data: Node) -> Dictionary:
	if event_id == "dave_minigame":
		return MinigameCatalog.build_event_payload(run_data, RunRngService.next_for_run(run_data, "minigame_roll"))
	var ev: = get_event(event_id)
	var choices: Array = ev.get("choices", [])
	for i in range(choices.size()):
		var ch: = (choices[i] as Dictionary).duplicate(true)
		if ch.has("requires"):
			var chk: = check_requirement(run_data, ch["requires"] as Dictionary)
			if not bool(chk["ok"]):
				ch["disabled"] = true
				ch["disabled_reason"] = str(chk["reason"])
		choices[i] = ch
	if event_id == "lost_cart" and run_data != null and int(run_data.get("card_slots")) >= LoadoutService.MAX_CARD_SLOTS:
		choices = choices.filter( func(ch: Dictionary) -> bool: return str(ch.get("effect_type", "")) != "add_card_slots")
	ev["choices"] = choices
	EndingRouteService.decorate_event_for_run(ev, run_data); BloodEventHelper.decorate_event_for_run(ev, run_data)
	return ev


static func roll_tier2_card_choices(run_data: Node, rng: RandomNumberGenerator) -> Array[String]:
	var dr: = _dr()
	var pool: Array[String] = []
	var candidates: = ["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "spikeweed", "cherry_bomb", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood", "potato_mine"]
	for pid in candidates:
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
		if pd != null and not BrainTraitService.is_plant_banned(run_data, pd) and ProgressionGateService.is_plant_rarity_allowed(run_data, StarterShopService.get_plant_rarity(pd)) and LootRarityHelper.has_upgrade_base_in_run(run_data, pd):
			pool.append(pid)
	for i in range(pool.size() - 1, 0, -1):
		var j: = rng.randi_range(0, i)
		var tmp: = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var out: Array[String] = []
	for i in range(mini(3, pool.size())):
		out.append(pool[i])
	return out


static func grant_item_prefer_rarity(run_data: Node, min_rarity: String, rng: RandomNumberGenerator) -> String:
	var dr: = _dr()
	if dr == null or run_data == null:
		return MapEventService.grant_random_relic(run_data, rng)
	var items: Array = dr.call("get_all_items")
	var owned: Array = run_data.get("owned_items")
	var cur_slots: = int(run_data.get("card_slots"))
	var cap: = RunMetaHelper.get_card_slot_cap(run_data)
	var min_rank: = int(RARITY_ORDER.get(min_rarity, 2))
	var pool: Array = []
	for it_v in items:
		var it: = it_v as ItemData
		if it != null and not PowerCurseItemEffects.is_pool_excluded(it) and not (it.item_id in owned) and UnlockService.is_item_unlocked(it.item_id):
			if it.slot_bonus > 0 and cur_slots >= cap:
				continue
			if int(RARITY_ORDER.get(it.rarity, 1)) >= min_rank:
				pool.append(it)
	if pool.is_empty():
		return MapEventService.grant_random_relic(run_data, rng)
	var picked: ItemData = pool[rng.randi() % pool.size()] if rng != null else pool[0]
	if run_data.has_method("acquire_item"):
		run_data.call("acquire_item", picked)
	else:
		owned.append(picked.item_id)
		run_data.call("apply_stat_deltas", picked.stat_mods)
	return "获得稀世饰品【%s】！（%s）" % [picked.item_name, picked.description]


static func apply_seed_bloom(run_data: Node, slot_idx: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if run_data == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var r: = rng if rng != null else RunRngService.next_for_run(run_data, "event_mystery_seed_3")
	var it_txt: = grant_item_prefer_rarity(run_data, "epic", r)
	run_data.call("add_gold", 50)
	var up_res: = MapEventService.apply_plant_pick(run_data, "grant_plant_exp_pick", slot_idx, 2, 0, r)
	RunMetaHelper.set_event_chain(run_data, "mystery_seed", 3)
	RunMetaHelper.mark_chain_completed(run_data, "mystery_seed")
	var sum: = "传奇古种彻底盛放！%s；+50G；%s" % [it_txt, str(up_res.get("summary", ""))]
	return {"summary": sum, "gained_levels": 0}
static func apply_ext_choice(run_data: Node, ch: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var etype: = str(ch.get("effect_type", ""))
	var gained: = 0
	var summary: = ""
	match etype:
		"item_plus_gold_rarity":
			var ig: = int(ch.get("gold", 40))
			run_data.call("add_gold", ig)
			summary = "%s 额外附赠 +%dG！" % [grant_item_prefer_rarity(run_data, str(ch.get("min_rarity", "rare")), rng), ig]
		"tier2_plus_gold":
			var tg: = int(ch.get("gold", 55))
			run_data.call("add_gold", tg)
			var pool: = ["repeater", "snow_pea", "fume_shroom", "spikeweed", "starfruit", "tall_nut", "torchwood"]
			var pid: = MapEventService.pick_allowed_plant_id(run_data, pool, rng)
			var c_msg: = MapEventService.grant_plant_card(run_data, pid, 2)
			summary = "无损拆解成功！%s；额外获得 +%dG！" % [c_msg, tg]
		"life_for_item":
			var lc: = maxi(1, int(ch.get("life_cost", 1)))
			var cur_hp: = int(run_data.get("run_lives"))
			if cur_hp - lc < 1:
				return {"summary": "生命不足，无法承受拆解反伤。", "gained_levels": 0}
			run_data.set("run_lives", cur_hp - lc); MasochistBloodHelper.on_non_combat_life_cost(run_data, lc)
			summary = "大脑承受 -%d♥ 震荡伤！%s" % [lc, MapEventService.grant_random_relic(run_data, rng)]
		"cells_and_stat":
			var cc: = int(ch.get("cells", 150))
			gained = int((run_data.call("add_brain_cells", cc) as Dictionary).get("gained_levels", 0))
			var st: Dictionary = ch.get("stats", {}) as Dictionary
			if not st.is_empty():
				run_data.call("apply_stat_deltas", st)
			summary = "菌丝共鸣生效！+%d 脑细胞，全队攻速 +12%%！" % cc
		"advance_chain":
			var lc2: = int(ch.get("life_cost", 0))
			if lc2 > 0:
				var cur_hp2: = int(run_data.get("run_lives"))
				if cur_hp2 - lc2 < 1:
					return {"summary": "生命不足，无法灌注精华。", "gained_levels": 0}
				run_data.set("run_lives", cur_hp2 - lc2); MasochistBloodHelper.on_non_combat_life_cost(run_data, lc2)
			var cid: = str(ch.get("chain_id", "mystery_seed"))
			var nxt: = int(ch.get("next_stage", 1))
			var heal: = int(ch.get("heal_lives", 0))
			if heal > 0:
				run_data.call("heal_run_lives", heal)
			RunMetaHelper.set_event_chain(run_data, cid, nxt)
			if bool(ch.get("complete", false)):
				RunMetaHelper.mark_chain_completed(run_data, cid)
			var ag: = int(ch.get("gold", 0))
			if ag > 0:
				run_data.call("add_gold", ag)
			var ac: = int(ch.get("cells", 0))
			if ac > 0:
				gained = int((run_data.call("add_brain_cells", ac) as Dictionary).get("gained_levels", 0))
			var ast: Dictionary = ch.get("stats", {}) as Dictionary
			if not ast.is_empty():
				run_data.call("apply_stat_deltas", ast)
			summary = str(ch.get("summary", "事件链已推进！"))
		"add_card_slots_risk":
			var r_amt: = int(ch.get("amount", 1))
			var lc_r: = int(ch.get("life_cost", 1))
			var cur_lr: = int(run_data.get("run_lives"))
			if lc_r > 0 and cur_lr - lc_r < 1:
				return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
			var r_gained: = int(run_data.call("add_card_slots", r_amt))
			if lc_r > 0:
				run_data.set("run_lives", cur_lr - lc_r); MasochistBloodHelper.on_non_combat_life_cost(run_data, lc_r)
			var gb: = int(ch.get("gold_bonus", 0))
			if r_gained > 0:
				if gb > 0: run_data.call("add_gold", gb)
				summary = "血契改装完成！-%d♥，卡槽 +%d（当前 %d/%d 格）并获 +%dG！" % [lc_r, r_gained, int(run_data.get("card_slots")), LoadoutService.MAX_CARD_SLOTS, gb]
			else:
				run_data.call("add_gold", 60)
				summary = "卡槽已满 12 格！-%d♥，改为获得 +60G！" % lc_r
		"chain_seed_bloom":
			return apply_seed_bloom(run_data, -1, rng)
		"crit_or_gold":
			if rng.randf() < float(ch.get("chance", 0.12)):
				run_data.call("apply_stat_deltas", {"crit_chance": float(ch.get("crit", 0.12))})
				var bonus: int = int(ch.get("success_gold", 0))
				run_data.call("add_gold", bonus)
				summary = "五星连线成功！全队永久暴击 +12%%，获得 +%dG。" % bonus
			else:
				var amount: = int(ch.get("amount", 35))
				run_data.call("add_gold", amount)
				summary = "星辉未完全共鸣，转化为 +%dG。" % amount
		_:
			summary = "探索未发现额外变化。"
	return {"summary": summary, "gained_levels": gained}
