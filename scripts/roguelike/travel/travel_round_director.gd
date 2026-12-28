extends RefCounted
class_name TravelRoundDirector




static func build_round_node(rd: Node, dr: Node) -> MapNode:
	var mods: = RunModifierHelper.get_mods(rd)
	var tr: Dictionary = mods.get("travel", {}) as Dictionary if mods.get("travel") is Dictionary else {}
	var r: = maxi(1, int(tr.get("round", 1)))
	var scene_id: = str(tr.get("scene_id", "sun_frontyard"))
	var scene: = TravelSceneCatalog.get_scene(scene_id)
	var contracts: = TravelEnemyContracts.get_active(rd)
	var diff_id: = str(rd.get("difficulty_id")) if rd != null else "normal"
	var prof: = TravelDifficultyService.get_round_profile(r, diff_id, contracts)

	var cycle: = int(prof["cycle"])
	var slot: = int(prof["slot"])
	var act_i: = ((cycle - 1) % TowerActConfig.TOTAL_ACTS) + 1
	var rng: = RunRngService.derive_rng(int(rd.get("run_seed")) if rd != null else 1, "travel_round", r, cycle, slot)

	var node: = MapNode.new()
	node.node_id = "travel_r%d" % r
	node.act_index = act_i
	node.col = slot
	node.row = 0
	node.wave_num = r
	node.sub_waves = int(prof["sub_waves"])
	node.node_type = MapNode.NodeType.BOSS if slot == 6 else (MapNode.NodeType.ELITE if slot in [3, 5] else MapNode.NodeType.BATTLE)
	node.terrain_preset = str(scene.get("terrain_preset", "power_tiles"))

	var tod: = str(scene.get("time_of_day", "day"))
	if tod != "night" and ("night_veil" in contracts) and rng.randf() < 0.45:
		tod = "night"
	node.time_of_day = tod

	var w_primary: = str(scene.get("weather_primary", "clear"))
	var w_overlay: = str(scene.get("weather_overlay", "none"))
	var raw_hz: = {"id": w_primary, "name": str(scene.get("name", "旅行战场")), "timeline": [{"primary": w_primary, "overlay": w_overlay, "duration": 60.0}]}
	@warning_ignore("integer_division")
	var season_idx: = posmod((r - 1) / 6, 4)
	node.set_meta(SeasonMapDirector.META_SEASON_INDEX, season_idx)
	node.env_hazard = WeatherCatalog.normalize_hazard(raw_hz, tod, scene_id == "frost_tundra" or season_idx == SeasonMapDirector.SEASON_WINTER)
	node.env_hazard = WaterWeatherPolicy.sanitize(node.env_hazard, WaterWeatherPolicy.has_liquid_preset(node.terrain_preset), tod)
	node.env_hazard["season_index"] = season_idx
	node.env_hazard["temp_offset"] = SeasonWeatherHelper.get_temp_offset(season_idx)

	node.wave_mod = _build_wave_mod(node.node_type, cycle, act_i, scene, prof, rng)
	node.wave_mod["travel_season_index"] = season_idx
	node.wave_mod["rank_difficulty"] = diff_id
	var act_cfg: = TowerActConfig.get_act(act_i)
	if node.node_type == MapNode.NodeType.BOSS:
		var bv: = BossRosterCatalog.roll_boss_for_act(act_i, rng)
		act_cfg = BossRosterCatalog.merge_into_act_cfg(act_cfg, bv)

	_fill_entries(node, dr, int(prof["budget"]), int(prof["max_total_zombies"]), act_i, act_cfg, contracts, rng)
	BiomeEnvCatalog.roll_node_biome_env(node, rng, season_idx, true, r)
	_build_preview(node, dr, scene, r, cycle, slot, act_cfg)
	return node


static func _build_wave_mod(ntype: int, _cycle: int, _act_i: int, scene: Dictionary, prof: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var wm: Dictionary = {}
	if ntype == MapNode.NodeType.BOSS:
		wm = {"id": "boss", "name": "旅行首领", "desc": "强敌统帅压境", "count_mult": 1.15, "exp_mult": 1.85, "speed_mult": 1.0}
	elif ntype == MapNode.NodeType.ELITE:
		wm = {"id": "elite", "name": "精英围城", "desc": "重甲精英压阵", "count_mult": 1.1, "exp_mult": 1.45, "speed_mult": 1.0}
		BossRosterCatalog.apply_elite_mod_defaults(wm, BossRosterCatalog.roll_elite_variant(rng))
	else:
		var non_conv: Array[Dictionary] = []
		for w_v in ShopCatalog.WAVE_MODS:
			var wd: = w_v as Dictionary
			if str(wd.get("id", "")) != "conveyor":
				non_conv.append(wd)
		wm = non_conv[rng.randi() % non_conv.size()].duplicate(true)
	wm["travel_mode"] = true
	wm["travel_round"] = int(prof["round"])
	wm["travel_scene_id"] = str(scene.get("id", "sun_frontyard"))
	wm["travel_base_hp_mult"] = float(prof["base_hp_mult"])
	wm["travel_budget_comp"] = float(prof["budget_comp"])
	wm["travel_normal_comp"] = float(prof["normal_comp"])
	wm["travel_boss_body_comp"] = float(prof["boss_body_comp"])
	wm["travel_contract_hp_mult"] = float(prof["contract_hp_mult"])
	wm["travel_hp_mult"] = float(prof["hp_mult"])
	wm["travel_boss_base_hp_mult"] = float(prof["boss_base_hp_mult"])
	wm["travel_speed_mult"] = float(prof["speed_mult"])
	wm["travel_dmg_mult"] = float(prof["dmg_mult"])
	wm["travel_boss_hp_mult"] = float(prof["boss_hp_mult"])
	wm["travel_spawn_interval"] = float(prof["spawn_interval"])
	wm["max_alive_zombies"] = int(prof["max_alive_zombies"])
	wm["travel_bg_path"] = str(scene.get("bg_path", "res://assets/backgrounds/lawn_day.jpg"))
	wm["travel_tint"] = scene.get("tint", Color.WHITE)
	return wm


static func _fill_entries(node: MapNode, dr: Node, budget: int, max_total: int, act_i: int, act_cfg: Dictionary, contracts: Array[String], rng: RandomNumberGenerator) -> void :
	var allow_water: = node.terrain_preset in ["pool", "pool_canal"]
	var q_tags: Array[String] = SquadPoolExtended.append_outworld_tags(["common", "mist_night", "frostbite_cave"])
	if allow_water:
		q_tags.append("aquatic")
	var raw_res: Variant = dr.call("query_zombies_by_tags", q_tags, 999) if dr != null else []
	var raw_pool: Array = raw_res as Array if raw_res is Array else []
	if raw_pool.is_empty() and dr != null:
		raw_pool = dr.call("get_all_zombies") as Array
	var pool: = TowerActConfig.filter_act_zombie_pool(raw_pool, act_i, maxi(4, node.col), node.time_of_day, allow_water)
	pool = pool.filter(func(data: ZombieData) -> bool: return not EndingBiomeRules.is_zombie_banned_on_preset(data.zombie_id, node.terrain_preset))
	var r_now: = int(node.wave_mod.get("travel_round", 1))
	var allow_dual: = r_now >= 4
	node.wave_mod["rank_budget"] = budget
	node.spawn_entries.clear()
	if not ZombieNaturalPool.expanded():
		ClassicRosterPlanner.fill_classic_budget(node, pool, budget, rng)
	elif node.node_type == MapNode.NodeType.BOSS or not EncounterSquadCatalog.fill_themed_budget(node, pool, budget, dr, rng, act_i, maxi(4, node.col), allow_water, [], allow_dual, q_tags):
		MapEncounterBuilder._fill_three_pool_budget(node, pool, budget, rng)

	var regs: Array[Dictionary] = []
	for e in node.spawn_entries:
		regs.append((e as Dictionary).duplicate(true))

	if r_now >= 4:
		var seen: Array[String] = []
		for re_d in regs:
			var sid: = str(re_d.get("id", ""))
			if sid != "" and not (sid in seen):
				seen.append(sid)
		var out_cnt: = 3 if r_now >= 13 else 2
		for oid in SquadPoolExtended.pick_outworld_ids(pool, seen, out_cnt, rng):
			regs.append({"id": oid, "golden": false})
	var trim_comp: = 1.0
	if regs.size() > max_total and max_total > 0:
		var raw_cnt: = regs.size()
		regs = SquadPoolExtended.trim_preserving_variety(regs, max_total, rng)
		trim_comp = clampf(float(raw_cnt) / float(max_total), 1.0, TravelDifficultyService.MAX_NORMAL_COMP)
	var base_m: = float(node.wave_mod.get("travel_base_hp_mult", float(node.wave_mod.get("travel_hp_mult", 1.0))))
	var b_comp: = float(node.wave_mod.get("travel_budget_comp", 1.0))
	var c_mult: = float(node.wave_mod.get("travel_contract_hp_mult", 1.0))
	var comps: = TravelDifficultyService.resolve_comp_mults(r_now, b_comp, trim_comp)
	node.wave_mod["travel_trim_comp"] = trim_comp
	node.wave_mod["travel_normal_comp"] = float(comps["normal"])
	node.wave_mod["travel_boss_body_comp"] = float(comps["boss_body"])
	node.wave_mod["travel_hp_mult"] = base_m * float(comps["normal"]) * c_mult
	node.wave_mod["travel_boss_base_hp_mult"] = base_m * float(comps["boss_body"]) * c_mult
	node.spawn_entries.clear()
	for r_e in regs:
		node.spawn_entries.append(r_e)

	if "horde_surge" in contracts:
		var sq_id: = str(node.wave_mod.get("squad_id", ""))
		var extra_ids: Array = ["basic", "cone", "bucket", "cone", "bucket"]
		for sq in SquadPoolExtended.get_all_squads(EncounterSquadCatalog.SQUADS):
			if str(sq.get("id", "")) == sq_id:
				var cores: = (sq.get("core", []) as Array)
				if not cores.is_empty():
					extra_ids = []
					for hi in range(5):
						extra_ids.append(str(cores[hi % cores.size()]))
				break
		for zid in extra_ids:
			node.spawn_entries.append({"id": str(zid), "golden": false})
	if "grave_rise" in contracts:
		for zid in ["baiguling_skull", "night_sprinter"]:
			if dr == null or dr.call("get_zombie", zid) != null:
				node.spawn_entries.append({"id": zid, "golden": false})
	if "night_veil" in contracts and node.time_of_day == "night":
		for zid in ["garden_official", "night_sprinter"]:
			if dr == null or dr.call("get_zombie", zid) != null:
				node.spawn_entries.append({"id": zid, "golden": false})
	if node.node_type == MapNode.NodeType.ELITE:
		BossRosterCatalog.append_elite_entries(node, act_i)
	if node.node_type == MapNode.NodeType.BOSS:
		BossRosterCatalog.populate_boss_entries(node, act_i, act_cfg, 0)
		node.wave_mod["travel_boss_hp_mult"] = maxf(float(node.wave_mod.get("travel_boss_hp_mult", 14.0)), float(act_cfg.get("boss_hp_mult", 14.0)))
	SpawnBudgetGuard.apply(node, dr, budget, rng)
	var flag_n: = WaveBatchSplitter.get_major_wave_indices(node.sub_waves).size()
	for _fi in range(flag_n):
		node.spawn_entries.append({"id": "flag", "golden": false, "wave_lead": true})


static func _build_preview(node: MapNode, dr: Node, scene: Dictionary, r: int, cycle: int, slot: int, act_cfg: Dictionary) -> void :
	var counts: Dictionary = {}; var bosses: Dictionary = {}; var ranks: Dictionary = {}
	for e in node.spawn_entries:
		var zid: = str((e as Dictionary).get("id", "basic"))
		counts[zid] = int(counts.get(zid, 0)) + 1
		ranks[zid] = maxi(int(ranks.get(zid, -1)), int(e.get("spawn_rank", -1)))
		if bool((e as Dictionary).get("boss", false)):
			bosses[zid] = true
	node.zombie_preview.clear()
	for zid in counts:
		var zi: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr else null
		node.zombie_preview.append({"id": zid, "name": zi.zombie_name if zi else zid, "count": int(counts[zid]), "threat": zi.threat_cost if zi else 10, "is_boss": bool(bosses.get(zid, false)), "rank_label": "奖励事件" if zid == "yeti_treasure" else ZombieSpawnRanks.label(maxi(ZombieSpawnRanks.classify(zi, bool(bosses.get(zid, false))), int(ranks[zid]))), "trait_tag": MapEncounterBuilder._get_zombie_trait_label(zid, bool(bosses.get(zid, false)))})
	node.zombie_preview.sort_custom( func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_boss"]) != bool(b["is_boss"]): return bool(a["is_boss"])
		return int(a["threat"]) > int(b["threat"])
	)
	var kind_s: = ("首领战【%s】" % str(act_cfg.get("boss_name", "领袖"))) if node.node_type == MapNode.NodeType.BOSS else ("精英战" if node.node_type == MapNode.NodeType.ELITE else "常规战")
	node.node_name = "第 %d 轮（周期%d · %d/6）· %s · %s" % [r, cycle, slot, str(scene.get("name", "")), kind_s]
	var base_m: = float(node.wave_mod.get("travel_base_hp_mult", 1.0))
	var n_comp: = float(node.wave_mod.get("travel_normal_comp", 1.0))
	var b_comp: = float(node.wave_mod.get("travel_boss_body_comp", 1.0))
	var c_mult: = float(node.wave_mod.get("travel_contract_hp_mult", 1.0))
	var boss_m: = float(node.wave_mod.get("travel_boss_hp_mult", 14.0))
	var cap_s: = "·R18封顶" if r > TravelDifficultyService.CAP_ROUND else ""
	var boss_s: = (" 首领补%.2f× 独立%.1f×" % [b_comp, boss_m]) if node.node_type == MapNode.NodeType.BOSS else ""
	node.wave_summary = "词条【%s】 · 上限 %d · 生命 %.1f×（基础%.1f× 普补%.2f× 契约%.2f×%s%s）" % [
		str(node.wave_mod.get("name", "常规")), int(node.wave_mod.get("max_alive_zombies", 28)), 
		float(node.wave_mod.get("travel_hp_mult", 1.0)), base_m, n_comp, c_mult, boss_s, cap_s, 
	]
	node.tactical_tip = "场景提示：%s" % str(scene.get("desc", "合理布阵并保留关键高阶植物"))
