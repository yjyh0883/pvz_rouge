extends RefCounted
class_name MapEncounterBuilder





static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func populate_node_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String = "normal", act_index: int = 1, used_squad_ids: Array[String] = [], opts: Dictionary = {}) -> void :
	node.act_index = act_index
	var lv: = node.col
	node.wave_num = EndingRouteService.get_global_floor(act_index, lv)
	if not node.is_combat_node():
		MapEncounterTextHelper.populate_non_combat(node, rng, opts)
		return
	var act_cfg: = BossRosterCatalog.merge_into_act_cfg(TowerActConfig.get_act(act_index), opts.get("boss_variant", {}) as Dictionary)
	var asc: = int(opts.get("ascension", 0))
	if node.is_early_boss(): EarlyBossCatalog.populate(node,rng,difficulty_id,asc); return
	var combat_tier: = CombatPoolHelper.resolve_combat_tier(act_index, lv, node.node_type)
	node.risk_level = 4 if node.node_type == MapNode.NodeType.BOSS else (3 if (node.node_type == MapNode.NodeType.ELITE or combat_tier == "hard") else (1 if (act_index == 1 and lv <= 2) else 2))
	node.time_of_day = "night" if bool(act_cfg.get("forced_night", false)) else AscensionConfig.maybe_darken_tod(TowerActConfig.pick_node_time_of_day(act_index, lv, node.node_type, rng), act_index, lv, node.node_type, asc, rng)
	node.wave_mod = _roll_node_mod(lv, node.node_type, act_cfg, rng, opts)
	node.wave_mod["rank_difficulty"] = difficulty_id
	node.wave_mod["combat_tier"] = combat_tier
	if combat_tier == "hard": node.wave_mod["hard_pool"] = true
	var season_preset: = str(node.get_meta(SeasonMapDirector.META_TERRAIN_PRESET, ""))
	node.terrain_preset = "standard" if (SecretSeedService.has_rule("bowling_nuts") and SecretSeedService.get_id() != "dave_chaos") else (season_preset if season_preset != "" else TowerActConfig.pick_node_terrain_preset(act_index, lv, node.node_type, node.time_of_day, rng))
	node.env_hazard = TowerActConfig.pick_node_hazard(act_index, lv, node.node_type, node.terrain_preset, node.time_of_day, rng, difficulty_id, int(node.get_meta(SeasonMapDirector.META_SEASON_INDEX, -1)))
	if act_index == 2 and node.node_type == MapNode.NodeType.BOSS and node.terrain_preset in ["ice_lanes", "frost_basin"] and str(node.env_hazard.get("primary", "")) == "blizzard":
		node.env_hazard = _downgrade_f14_blizzard(node.env_hazard)
	_build_zombie_blueprint(node, theme, rng, difficulty_id, act_index, act_cfg, used_squad_ids, asc)
	BiomeEnvCatalog.roll_node_biome_env(node, rng, int(node.get_meta(SeasonMapDirector.META_SEASON_INDEX, -1)), false, 0)

	var tier_rew: = ("终极凯旋结算！迎战%s" % str(act_cfg["boss_name"])) if (node.node_type == MapNode.NodeType.BOSS and act_index >= EndingRouteService.compute_effective_max_acts()) else (("击败阶段首领【%s】→ 3选1传奇圣物+晋升下一幕" % str(act_cfg["boss_name"])) if node.node_type == MapNode.NodeType.BOSS else ("高额金币、脑细胞与饰品 2 选 1（可跳过换 35G）" if node.node_type == MapNode.NodeType.ELITE else ("进阶金币与脑细胞(+12%)、免费植物3选1" if combat_tier == "hard" else "战后金币、脑细胞与免费植物3选1")))
	var yeti_tag: = EconomyService.format_yeti_preview_suffix(node.zombie_preview, act_index)
	node.reward_preview = "预期收益：%s%s" % [tier_rew, yeti_tag]
	node.tactical_tip = MapEncounterTextHelper.build_tactical_tip(node)
	node.node_name = MapEncounterTextHelper.build_node_title(node, act_cfg)


static func _roll_node_mod(lv: int, ntype: int, act_cfg: Dictionary, rng: RandomNumberGenerator, opts: Dictionary = {}) -> Dictionary:
	if int(act_cfg.get("act", 1)) == 1 and lv <= 1 and ntype == MapNode.NodeType.BATTLE:
		return ShopService.WAVE_MODS[0].duplicate()
	if ntype == MapNode.NodeType.BOSS:
		var is_final: = int(act_cfg["act"]) >= EndingRouteService.compute_effective_max_acts()
		return {"id": "boss", "name": "终极尸潮" if is_final else "阶段首领", "desc": "%s 压境" % str(act_cfg["boss_name"]), "count_mult": 1.48 if is_final else 1.42, "exp_mult": 1.85, "speed_mult": 1.12 if is_final else 1.09}
	if ntype == MapNode.NodeType.ELITE:
		var wm: = {"id": "elite", "name": "精英围城", "desc": "重甲精英压阵，高额脑细胞回报", "count_mult": 1.34, "exp_mult": 1.45, "speed_mult": 1.08}
		var seen_v: Variant = opts.get("seen_elites", [])
		var ev: Dictionary = BossRosterCatalog.roll_elite_variant(rng, int(act_cfg.get("act", 1)), lv, seen_v as Array if seen_v is Array else [])
		if seen_v is Array and str(ev.get("id", "")) != "": (seen_v as Array).append(str(ev["id"]))
		BossRosterCatalog.apply_elite_mod_defaults(wm, ev)
		return wm
	if int(act_cfg.get("act", 1)) == 1 and ntype == MapNode.NodeType.BATTLE and lv in [2, 3]:
		var allow_m: Array[String] = ["calm", "energy_surge", "treasure"]
		if lv == 3: allow_m.append_array(["grave_ambush", "rush"])
		var m_cands: Array[Dictionary] = []
		for wm_v in ShopService.WAVE_MODS:
			if str((wm_v as Dictionary).get("id", "")) in allow_m: m_cands.append(wm_v as Dictionary)
		return (m_cands[rng.randi() % m_cands.size()] as Dictionary).duplicate() if not m_cands.is_empty() else ShopService.WAVE_MODS[0].duplicate()
	return ShopService.WAVE_MODS[rng.randi() % ShopService.WAVE_MODS.size()].duplicate()


static func _build_zombie_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String, act_index: int, act_cfg: Dictionary, used_squad_ids: Array[String] = [], asc: int = 0) -> void :
	var g: = maxi(1, (act_index - 1) * TowerActConfig.LAYERS_PER_ACT + node.col)
	var gf: = BalanceCurveService.get_progress_floor(g) - 1.0
	var dr: = _get_data_registry()
	var d_cfg: = DifficultyConfig.get_tier(difficulty_id)
	var diff: = float(act_cfg.get("budget_mult", 1.0))
	var count_mult: = float(node.wave_mod.get("count_mult", 1.0)) * SecretSeedService.get_enemy_count_mult(null)
	var base_b: = BalanceCurveService.get_node_base_budget(act_index, node.col, gf)
	var budget: = int(round(base_b * diff * count_mult * float(d_cfg["budget_mult"]) * AscensionConfig.get_budget_mult_for_level(asc, difficulty_id) * CombatPoolHelper.get_hard_pool_budget_mult(act_index, node.col, node.node_type)))
	var max_threat: = 20 if (act_index == 1 and node.col <= 1) else (30 if (act_index == 1 and node.col == 2) else (44 if (act_index == 1 and node.col == 3 and node.node_type == MapNode.NodeType.BATTLE) else 999))
	if node.node_type == MapNode.NodeType.ELITE or difficulty_id == "nightmare":
		max_threat = 46 if (act_index == 1 and node.col == 3) else (999 if (act_index >= 2 or node.col >= 4) else 30)

	var fallback_tags: Array[String] = ["common"]
	var base_tags: Array[String] = []
	if act_cfg.has("zombie_pool_tags") and act_cfg["zombie_pool_tags"] is Array:
		for tv in (act_cfg["zombie_pool_tags"] as Array):
			base_tags.append(str(tv))
	if base_tags.is_empty():
		base_tags = theme.zombie_pool_tags if theme else fallback_tags
	var pool_tags: Array[String] = base_tags.duplicate()
	if not ZombieNaturalPool.expanded():
		for ct in ["common", "mist_night", "frostbite_cave"]:
			if not (ct in pool_tags):
				pool_tags.append(ct)
	var allow_water: = (theme != null and ("aquatic" in theme.zombie_pool_tags)) or (node.terrain_preset in ["pool", "pool_canal"]) or SecretSeedService.has_rule("waterworld")
	if allow_water and not ("aquatic" in pool_tags):
		pool_tags.append("aquatic")
	if node.terrain_preset == "chinese_garden" and not ("chinese_garden" in pool_tags):
		pool_tags.append("chinese_garden")
	pool_tags = SquadPoolExtended.append_act_outworld_tags(pool_tags, act_index, node.col)
	var raw_pool: Array = dr.call("query_zombies_by_tags", pool_tags, max_threat) if dr else []
	if raw_pool.is_empty() and dr:
		raw_pool = dr.call("query_zombies_by_tags", fallback_tags, max_threat)
	var pool: = TowerActConfig.filter_act_zombie_pool(raw_pool, act_index, node.col, node.time_of_day, allow_water)
	pool = pool.filter(func(data: ZombieData) -> bool: return not EndingBiomeRules.is_zombie_banned_on_preset(data.zombie_id, node.terrain_preset))
	# The two ice bosses should have the same fixed sled escort, not a random duplicate.
	var fixed_ice_sled := act_index == 2 and node.node_type == MapNode.NodeType.BOSS and node.terrain_preset in ["ice_lanes", "frost_basin"]
	if fixed_ice_sled:
		pool = pool.filter(func(data: ZombieData) -> bool: return data.zombie_id != "bobsled")
	if ZombieNaturalPool.expanded(): ZombotanyEncounters.append_elite_candidates(pool, node, dr, max_threat)


	var base_sub: = 4 if (act_index == 1 and node.col <= 3) else (5 if (act_index == 1 and node.col <= 6) else (6 if (act_index == 1 or (act_index == 2 and node.col <= 6)) else 7))
	var pacing: = BalanceCurveService.adjust_late_normal_pacing(g, node.node_type == MapNode.NodeType.BATTLE, base_sub, budget)
	budget = int(pacing["budget"])
	node.sub_waves = clampi(int(pacing["sub_waves"]) + (1 if node.node_type == MapNode.NodeType.ELITE else 0), 4, 8)
	if node.node_type == MapNode.NodeType.BOSS:
		node.sub_waves = 3 if (act_index in [1, 2] and node.col == 12) else (7 if act_index == 3 else clampi(7 + act_index, 8, 9))

	node.wave_mod["rank_budget"] = budget
	node.spawn_entries.clear()
	var is_hard_b: = str(node.wave_mod.get("combat_tier", "")) == "hard"
	var allow_dual: = (act_index >= 3 and node.node_type == MapNode.NodeType.BATTLE and is_hard_b) or (act_index == 2 and node.node_type == MapNode.NodeType.BATTLE and is_hard_b and rng.randf() < (0.75 if node.col >= 5 else 0.50)) or (asc >= 5 and act_index >= 2 and node.node_type == MapNode.NodeType.BATTLE and is_hard_b and rng.randf() < 0.45)
	if act_index == 1 and node.col <= 1:
		var cone_cap: = 3 if difficulty_id in ["hard", "nightmare"] else 1
		_fill_early_budget(node, budget, cone_cap, rng, dr)
	elif not ZombieNaturalPool.expanded():
		ClassicRosterPlanner.fill_classic_budget(node, pool, budget, rng)
	elif node.node_type == MapNode.NodeType.BOSS or not EncounterSquadCatalog.fill_themed_budget(node, pool, budget, dr, rng, act_index, node.col, allow_water, used_squad_ids, allow_dual, pool_tags):
		_fill_three_pool_budget(node, pool, budget, rng)
	var reg_cap: = (56 if act_index == 1 else (84 if act_index == 2 else 104)) + (8 if node.node_type == MapNode.NodeType.BOSS else 0)
	if node.spawn_entries.size() > reg_cap:
		node.spawn_entries = SquadPoolExtended.trim_preserving_variety(node.spawn_entries, reg_cap, rng)
	if ZombieNaturalPool.expanded(): ZombotanyEncounters.mix_bucket_slots(node, rng, dr)

	if node.time_of_day == "night" and (act_index >= 2 or node.col >= 3):
		node.spawn_entries.append({"id": "night_sprinter", "golden": false, "clock_night_reinforcement": true})
	if (node.terrain_preset in ["ice_lanes", "frost_basin"]) and (act_index >= 2 or node.col >= 3):
		node.spawn_entries.append({"id": "frost_bucket" if (act_index >= 2 and node.col >= 3) else "frost_cone", "golden": false})
		var skip_extra_bobsled: = node.node_type == MapNode.NodeType.BOSS and act_index == 2 and (str(act_cfg.get("boss_id", "")) == "zomboni" or ("bobsled" in (act_cfg.get("boss_escorts", []) as Array)))
		if act_index >= 2 and not skip_extra_bobsled and (node.node_type == MapNode.NodeType.BOSS or ("ice_vehicle" in (node.wave_mod.get("mechanic_tags", []) as Array))):
			node.spawn_entries.append({"id": "bobsled", "golden": false, "boss_escort": fixed_ice_sled})
	if node.node_type == MapNode.NodeType.ELITE:
		BossRosterCatalog.append_elite_entries(node, act_index)
	SecretSeedMirror.transform_encounter_entries(node, rng, act_index, dr)
	SecretSeedParty.inject_disco_guest(node, rng, act_index)
	if str(node.wave_mod.get("id", "")) == "treasure":
		node.spawn_entries.append({"id": "bucket" if (act_index >= 2 or node.col >= 3) else "cone", "golden": true})
	var yeti_n: = EconomyService.should_inject_yeti(node.col, node.node_type, str(node.wave_mod.get("id", "")), rng)
	for _yi in range(yeti_n):
		node.spawn_entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
	if node.node_type == MapNode.NodeType.BOSS:
		BossRosterCatalog.populate_boss_entries(node, act_index, act_cfg, asc); EarlyBossCatalog.finalize_act_panel(node,dr)
	SpawnBudgetGuard.apply(node, dr, budget, rng, asc)
	if node.spawn_entries.is_empty():
		node.spawn_entries.append({"id": "basic", "golden": false})
	var flag_count: = WaveBatchSplitter.get_major_wave_indices(node.sub_waves).size()
	for _fi in range(flag_count):
		node.spawn_entries.append({"id": "flag", "golden": false, "wave_lead": true})

	var counts: Dictionary = {}
	var boss_flags: Dictionary = {}
	var ranks: Dictionary = {}
	for e in node.spawn_entries:
		var zid: = str(e.get("id", "basic"))
		counts[zid] = int(counts.get(zid, 0)) + 1
		ranks[zid] = maxi(int(ranks.get(zid, -1)), int(e.get("spawn_rank", -1)))
		if bool(e.get("boss", false)):
			boss_flags[zid] = true

	node.zombie_preview.clear()
	for zid in counts:
		var z_info: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr else null
		var is_b: = bool(boss_flags.get(zid, false))
		var b_entry: = BossRosterCatalog.resolve_boss_display(act_index, node.wave_mod) if is_b else {}
		node.zombie_preview.append({
			"id": zid, 
			"name": str(b_entry.get("boss_name", z_info.zombie_name if z_info else zid)) if is_b else (z_info.zombie_name if z_info else zid), 
			"count": int(counts[zid]), 
			"threat": z_info.threat_cost if z_info else 10, 
			"trait_tag": _get_zombie_trait_label(zid, is_b),
			"rank_label": "奖励事件" if zid == "yeti_treasure" else ZombieSpawnRanks.label(maxi(ZombieSpawnRanks.classify(z_info, is_b), int(ranks[zid]))),
			"is_boss": is_b, 
			"portrait_path": str(b_entry.get("portrait_path", "")) if is_b else "", 
		})
	node.zombie_preview.sort_custom( func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_boss"]) != bool(b["is_boss"]):
			return bool(a["is_boss"])
		return int(a["threat"]) > int(b["threat"])
	)
	var sq_name: = str(node.wave_mod.get("squad_name", ""))
	var sq_pfx: = ("编队【%s】· " % sq_name) if sq_name != "" else ""
	var threat_str: = "终极决战" if node.node_type == MapNode.NodeType.BOSS else ("极高" if node.node_type == MapNode.NodeType.ELITE else ("困难" if node.is_hard_battle() else "常规"))
	node.wave_summary = "%s强度：%s · 词条【%s】" % [sq_pfx, threat_str, str(node.wave_mod.get("name", "常规"))]


static func _downgrade_f14_blizzard(hazard: Dictionary) -> Dictionary:
	var out: = hazard.duplicate(true)
	var tod: = str(out.get("time_of_day", "dusk"))
	var clean_tl: Array = []
	for ph_v in (out.get("timeline", []) as Array):
		var ph: = (ph_v as Dictionary).duplicate(true)
		if str(ph.get("primary", "")) == "blizzard":
			ph["primary"] = "snow"
			ph["overlay"] = WeatherCatalog.resolve_overlay_for_primary("snow", str(ph.get("overlay", "none")), tod)
		clean_tl.append(ph)
	var overlay0: = str((clean_tl[0] as Dictionary).get("overlay", "none")) if not clean_tl.is_empty() else "none"
	out["primary"] = "snow"
	out["overlay"] = overlay0
	out["timeline"] = clean_tl
	out["id"] = "fog" if overlay0 == "dense_fog" else ("light_fog" if overlay0 == "haze_fog" else "snow")
	var title: = WeatherCatalog.format_weather_title("snow", overlay0)
	out["name"] = title
	out["forecast_short"] = title
	out["desc"] = str(WeatherCatalog.get_primary_def("snow").get("desc", ""))
	var exp_b: = float(WeatherCatalog.get_primary_def("snow").get("exp_bonus", 0.0)) + float(WeatherCatalog.get_overlay_def(overlay0).get("exp_bonus", 0.0))
	out["exp_mult"] = clampf(1.0 + exp_b + (0.15 if tod == "night" else 0.0), 1.0, 1.45)
	return out


static func _get_zombie_trait_label(zid: String, is_boss: bool) -> String:
	return MapEncounterTextHelper.get_zombie_trait_label(zid, is_boss)


static func _fill_early_budget(node: MapNode, total_budget: int, cone_cap: int, rng: RandomNumberGenerator, dr: Node = null) -> void :
	var budget: = total_budget
	var cones: = 0
	var scouts: Array[String] = []
	var sc_pool: = SquadPoolExtended.EARLY_SCOUT_IDS.duplicate()
	RunRngService.shuffle_array(sc_pool, rng)
	for sid in sc_pool:
		if ZombieNaturalPool.allows(sid) and (dr == null or dr.call("get_zombie", sid) != null):
			scouts.append(sid)
		if scouts.size() >= 2:
			break
	for sid in scouts:
		if budget >= 24:
			node.spawn_entries.append({"id": sid, "golden": false})
			budget -= 20
	while budget > 0:
		var pick_cone: = (cones < cone_cap) and (cones == 0 or rng.randf() < 0.35) and budget >= 20
		var zid: = "cone" if pick_cone else "basic"
		if pick_cone:
			cones += 1
		node.spawn_entries.append({"id": zid, "golden": false})
		budget -= (20 if zid == "cone" else 10)


static func _fill_three_pool_budget(node: MapNode, pool: Array, total_budget: int, rng: RandomNumberGenerator) -> void :
	if node.act_index == 1:
		pool = Act1RosterHelper.cap_pool_for_act1(pool, node.col, node.node_type, node.terrain_preset, rng)
	var fodder: Array = []
	var pressure: Array = []
	var disrupt: Array = []
	var ranked := ZombieSpawnRanks.uses_weighting(node)
	for item in pool:
		var zd: ZombieData = item
		if zd.zombie_id == "flag":
			continue
		if zd.zombie_id in ["basic", "cone"]:
			fodder.append(zd)
		elif (ranked and ZombieSpawnRanks.classify(zd) == ZombieSpawnRanks.Rank.T3) or zd.zombie_id in ["bucket", "frost_bucket", "newspaper", "screendoor", "football", "zomboni", "dancing", "disco_dancing", "gargantuar", "catapult", "ladder"]:
			pressure.append(zd)
		else:
			disrupt.append(zd)
	if pressure.is_empty():
		pressure = fodder
	if disrupt.is_empty():
		disrupt = fodder
	for _bi in range(5):
		node.spawn_entries.append({"id": "basic", "golden": false})
	var rem_total: = maxi(20, total_budget - 50)
	var p_fod: = 0.15 if node.act_index >= 3 else (0.28 if node.act_index == 2 else (0.36 if node.col >= 5 else (0.42 if node.col == 4 else 0.5)))
	var p_prs: = 0.55 if node.act_index >= 3 else (0.44 if node.act_index == 2 else (0.38 if node.col >= 5 else (0.34 if node.col == 4 else 0.25)))
	var p_dis: = 1.0 - p_fod - p_prs
	var quotas: = [
		{"arr": fodder, "b": int(round(float(rem_total) * p_fod))}, 
		{"arr": pressure, "b": int(round(float(rem_total) * p_prs))}, 
		{"arr": disrupt, "b": int(round(float(rem_total) * p_dis))}, 
	]
	var cap_counts: Dictionary = {}
	var cap := func(zid: String) -> int: return EncounterSquadCatalog.get_zombie_level_cap(zid, node.act_index, node.node_type == MapNode.NodeType.ELITE)
	for q in quotas:
		var arr: Array = q["arr"]
		var rem: int = int(q["b"])
		while rem >= 10 and arr.size() > 0:
			var picked := ZombieSpawnRanks.pick(arr, fodder, rem, cap_counts, cap, node, rng) if ranked else EncounterSquadCatalog.enforce_level_cap(arr[rng.randi() % arr.size()] as ZombieData, cap_counts, fodder, node, rng)
			var cost: = maxi(8, picked.threat_cost) if picked != null else rem + 1
			if rem >= cost:
				node.spawn_entries.append({"id": picked.zombie_id, "golden": false});rem -= cost;cap_counts[picked.zombie_id] = int(cap_counts.get(picked.zombie_id, 0)) + 1
			else:
				node.spawn_entries.append({"id": "basic", "golden": false});rem -= 10
