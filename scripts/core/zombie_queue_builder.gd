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
	var surge_m: = 0.78 if has_surge_event else 1.0
	var chrono: Array[Dictionary] = []
	if sub_wave_idx == 0:
		var opener_target: = 2 if wave == 1 else (4 if (wave <= 3 or is_boss_wave) else 3)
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
		if wave == 1: opener_delay = maxf(opener_delay, 3.2 * float(d_cfg["interval_mult"]))
		for op in openers:
			op["delay"] = opener_delay
			chrono.append(op)
		if flag_lead.is_empty():
			chrono.append_array(FlagWaveStaggerHelper.build_normal_wave_chronological(light, heavy, yeti_list, boss_list, eff_interval, surge_m))
		else:
			if not flag_lead.has("banner"):
				flag_lead["banner"] = "final"
			var horn_elite: Dictionary = {}
			if not is_boss_wave and not wave_mod.has("spawn_rank_rules") and PowerCurseItemEffects.should_spawn_horn_elite(RunRngService.next_for_run(rd, "horn_elite", wave), rd):
				horn_elite = {"id": "frost_bucket" if act_idx == 2 else ("newspaper" if act_idx >= 3 else "bucket"), "golden": true, "affix": "armored_plus"}
			var pre_count: = light.size() / 2
			var pre_light: Array[Dictionary] = []
			for _pi in range(pre_count):
				pre_light.append(light.pop_front())
			if not pre_light.is_empty():
				var empty_h: Array[Dictionary] = []
				var empty_y: Array[Dictionary] = []
				var empty_b: Array[Dictionary] = []
				chrono.append_array(FlagWaveStaggerHelper.build_normal_wave_chronological(pre_light, empty_h, empty_y, empty_b, eff_interval, surge_m))
			chrono.append_array(FlagWaveStaggerHelper.build_flag_wave_chronological(flag_lead, light, heavy, yeti_list, boss_list, eff_interval, surge_m, horn_elite))
	elif not flag_lead.is_empty():
		if str(flag_lead.get("banner", "")) != "final":
			flag_lead.erase("banner")
		chrono = FlagWaveStaggerHelper.build_flag_wave_chronological(flag_lead, light, heavy, yeti_list, boss_list, eff_interval, surge_m)
	else:
		chrono = FlagWaveStaggerHelper.build_normal_wave_chronological(light, heavy, yeti_list, boss_list, eff_interval, surge_m)
	for i in range(chrono.size() - 1, -1, -1):
		queue.append(chrono[i])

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
