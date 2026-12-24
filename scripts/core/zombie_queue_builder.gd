extends RefCounted
class_name ZombieQueueBuilder




static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func build_brotato_entries(gm_node: Node, row_selector: RowSpawnSelector, wave: int, theme: ThemeData, wave_mod: Dictionary, diff_id: String, max_waves: int) -> Array[Dictionary]:
	var dr: = _dr()
	var d_cfg: = DifficultyConfig.get_tier(diff_id)
	var budget: = int(round((105.0 + float(wave - 1) * 75.0) * (theme.difficulty_scale if theme else 1.0) * float(wave_mod.get("count_mult", 1.0)) * float(d_cfg["budget_mult"])))
	var max_threat: = 22 if wave <= 1 else (26 if wave == 2 else 999)
	var fallback_tags: Array[String] = ["common"]
	var query_tags: Array[String] = theme.zombie_pool_tags if theme else fallback_tags
	var pool: Array = dr.call("query_zombies_by_tags", query_tags, max_threat) as Array if dr else []
	if pool.is_empty() and dr != null:
		pool = dr.call("query_zombies_by_tags", fallback_tags, max_threat) as Array
	row_selector.configure_from_grid(gm_node.get("grid_manager") as GridManager if gm_node != null else null, GridManager.ROWS)
	var allow_water: = row_selector.has_water_rows()
	var filtered: Array = []
	for item in pool:
		var zd_chk: = item as ZombieData
		if zd_chk != null and (allow_water or RowSpawnSelector.resolve_zombie_affinity(zd_chk) != "water"):
			filtered.append(zd_chk)
	if not filtered.is_empty():
		pool = filtered
	var entries: Array[Dictionary] = []
	if str(wave_mod.get("id", "")) == "elite":
		var elite_id: = "frost_bucket" if (theme != null and theme.theme_id == "frostbite_cave") else ("newspaper" if (theme != null and theme.theme_id == "mist_night") else "bucket")
		entries.append({"id": elite_id, "golden": false})
		budget -= 35
	while budget > 0 and pool.size() > 0:
		var zd: ZombieData = pool[randi() % pool.size()] as ZombieData
		if wave == 1 and not (zd.zombie_id in ["basic", "cone"]):
			entries.append({"id": "basic", "golden": false})
			budget -= 10
		else:
			entries.append({"id": zd.zombie_id, "golden": false})
			budget -= maxi(8, zd.threat_cost)
	entries.append({"id": "flag", "golden": false, "wave_lead": true})
	var yeti_rng: = RandomNumberGenerator.new()
	yeti_rng.randomize()
	var yeti_n: = EconomyService.should_inject_yeti(wave, MapNode.NodeType.BATTLE, str(wave_mod.get("id", "")), yeti_rng)
	for _yi in range(yeti_n):
		entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
	if wave >= max_waves and theme:
		entries.append({"id": theme.boss_zombie_id, "golden": true, "boss": true})
	return entries


static func build_spawn_queue(preset_entries: Array, wave: int, sub_wave_idx: int, wave_mod: Dictionary, d_cfg: Dictionary, act_idx: int, spawn_interval: float, prepare_delay: float, rd: Node) -> Dictionary:
	if EarlyBossCatalog.is_early_phase(str(wave_mod.get("boss_tier",""))): return EarlyBossCatalog.queue(preset_entries,d_cfg,sub_wave_idx,prepare_delay,rd)
	var light: Array[Dictionary] = []
	var heavy: Array[Dictionary] = []
	var yeti_list: Array[Dictionary] = []
	var boss_list: Array[Dictionary] = []
	var flag_lead: Dictionary = {}
	var has_surge_event: = false
	var dr: = _dr()
	for item in ZombieNaturalPool.sanitize_entries(preset_entries):
		var d: Dictionary = (item as Dictionary).duplicate()
		var zid: = str(d.get("id", "basic"))
		if str(d.get("wave_event", "")) == "surge":
			has_surge_event = true
		if bool(d.get("boss", false)):
			boss_list.append(d)
		elif zid == "yeti_treasure" or bool(d.get("yeti", false)):
			yeti_list.append(d)
		elif bool(d.get("wave_lead", false)) or zid == "flag":
			if flag_lead.is_empty():
				flag_lead = d
		else:
			var zd_q: = dr.call("get_zombie", zid) as ZombieData if dr != null else null
			var t_cost: = float(maxi(8, zd_q.threat_cost)) if zd_q != null else 10.0
			var rank := int(d.get("spawn_rank", -1))
			if rank >= 2 or (rank < 0 and SquadPoolExtended.classify_tier(zid, t_cost) == "heavy"):
				heavy.append(d)
			else:
				light.append(d)
	light.shuffle()
	heavy.shuffle()
	var is_boss_wave: = str(wave_mod.get("id", "")) == "boss" or not boss_list.is_empty()
	var diff_id: = str(rd.get("difficulty_id")) if rd != null and rd.get("difficulty_id") != null else "normal"
	var duration_mult: = BalanceCurveService.get_battle_duration_mult(diff_id, maxi(1, wave))
	var spawn_pace: = BalanceCurveService.get_battle_spawn_pace_mult(diff_id, maxi(1, wave))
	var eff_interval: = spawn_interval * spawn_pace
	if has_surge_event:
		eff_interval = maxf(0.34, eff_interval * 0.72)
	if is_boss_wave:
		eff_interval = maxf(eff_interval, (1.85 - float(maxi(0, act_idx - 1)) * 0.25) * float(d_cfg["interval_mult"]) * spawn_pace)

	var gf: = float(maxi(1, wave) - 1)
	var queue: Array[Dictionary] = []
	var main_pool: Array[Dictionary] = []
	var surge_m: = 0.78 if has_surge_event else 1.0
	var burst_delay: = clampf(eff_interval * 0.42, 0.35, 0.75) * surge_m
	var flag_burst_delay: = clampf(eff_interval * 0.28, 0.20, 0.45) * surge_m
	if sub_wave_idx == 0:
		var opener_target: = 4 if (wave <= 3 or is_boss_wave) else 3
		var openers: Array[Dictionary] = []
		for idx in range(light.size() - 1, -1, -1):
			if openers.size() >= opener_target:
				break
			if str(light[idx].get("id", "")) == "basic":
				openers.append(light[idx])
				light.remove_at(idx)
		while openers.size() < opener_target and light.size() > 0:
			openers.append(light.pop_back())
		var opener_delay: = clampf(1.2 * float(d_cfg["interval_mult"]), 0.8, 1.8) * spawn_pace
		for op in openers:
			op["delay"] = opener_delay
		main_pool.append_array(light)
		main_pool.append_array(heavy)
		main_pool.shuffle()
		for mi in range(main_pool.size()):
			main_pool[mi]["delay"] = 0.1 if (wave >= 8 and not is_boss_wave and main_pool.size() >= 12 and mi % 4 == 3) else burst_delay
		var y_idx: = mini(main_pool.size(), maxi(1, main_pool.size() / 2))
		for yt in yeti_list:
			yt["delay"] = burst_delay
			main_pool.insert(y_idx, yt)
		for i in range(boss_list.size() - 1, -1, -1):
			boss_list[i]["delay"] = 1.6
			queue.append(boss_list[i])
		if not flag_lead.is_empty():
			flag_lead["delay"] = 0.8
			if not flag_lead.has("banner"):
				flag_lead["banner"] = "final"
			if not is_boss_wave and not wave_mod.has("spawn_rank_rules") and PowerCurseItemEffects.should_spawn_horn_elite(RunRngService.next_for_run(rd, "horn_elite", wave), rd):
				queue.append({"id": "frost_bucket" if act_idx == 2 else ("newspaper" if act_idx >= 3 else "bucket"), "golden": true, "affix": "armored_plus", "delay": burst_delay})
			queue.append(flag_lead)
		for i in range(main_pool.size() - 1, -1, -1):
			queue.append(main_pool[i])
		for i in range(openers.size() - 1, -1, -1):
			queue.append(openers[i])
	else:
		main_pool.append_array(light)
		main_pool.append_array(heavy)
		main_pool.shuffle()
		var item_delay: = flag_burst_delay if not flag_lead.is_empty() else burst_delay
		for mi in range(main_pool.size()):
			main_pool[mi]["delay"] = 0.1 if (wave >= 8 and not is_boss_wave and main_pool.size() >= 12 and mi % 4 == 3) else item_delay
		var y_idx: = mini(main_pool.size(), maxi(1, main_pool.size() / 2))
		for yt in yeti_list:
			yt["delay"] = item_delay
			main_pool.insert(y_idx, yt)
		for i in range(boss_list.size() - 1, -1, -1):
			boss_list[i]["delay"] = 1.6
			queue.append(boss_list[i])
		for i in range(main_pool.size() - 1, -1, -1):
			queue.append(main_pool[i])
		if not flag_lead.is_empty():
			flag_lead["delay"] = 0.8
			if str(flag_lead.get("banner", "")) != "final":
				flag_lead.erase("banner")
			queue.append(flag_lead)

	if queue.is_empty():
		queue.append({"id": "basic", "golden": false, "delay": 1.2})
	var total_spawn: = maxi(1, queue.size())
	var flag_ratios: Array[float] = []
	for idx in range(queue.size() - 1, -1, -1):
		var q_entry: Dictionary = queue[idx]
		if q_entry.has("banner"):
			flag_ratios.append(clampf(float(queue.size() - 1 - idx) / float(total_spawn), 0.14, 0.96) * 0.94)
	if flag_ratios.is_empty() and not flag_lead.is_empty():
		flag_ratios.append(0.94)
	var delay_t: = PvzWavePacingHelper.OPENING_PREP_SEC * float(d_cfg["interval_mult"])
	if prepare_delay >= 0.0:
		delay_t = AscensionConfig.adjust_prep_delay(prepare_delay, sub_wave_idx, rd)
	else:
		delay_t = AscensionConfig.adjust_prep_delay(delay_t, sub_wave_idx, rd)
	if sub_wave_idx == 0:
		delay_t = maxf(8.0 if prepare_delay < 0.0 else 1.5, delay_t - PowerCurseItemEffects.get_prep_delay_penalty(rd))
	return {
		"queue": queue, 
		"flag_ratios": flag_ratios, 
		"wave_delay_timer": delay_t, 
		"spawn_interval": eff_interval, 
		"is_boss_wave": is_boss_wave, 
	}
