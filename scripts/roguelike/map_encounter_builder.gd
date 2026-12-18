extends RefCounted
class_name MapEncounterBuilder

## 分支节点遭遇战、环境修正、僵尸预览与非战斗节点描述生成器
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func populate_node_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String = "normal", act_index: int = 1, used_squad_ids: Array[String] = [], opts: Dictionary = {}) -> void:
	node.act_index = act_index
	var lv := node.col
	node.wave_num = (act_index - 1) * TowerActConfig.LAYERS_PER_ACT + lv
	if not node.is_combat_node():
		_populate_non_combat(node, rng, opts)
		return
	var act_cfg := BossRosterCatalog.merge_into_act_cfg(TowerActConfig.get_act(act_index), opts.get("boss_variant", {}) as Dictionary)
	var asc := int(opts.get("ascension", 0))
	node.risk_level = 4 if node.node_type == MapNode.NodeType.BOSS else (3 if node.node_type == MapNode.NodeType.ELITE else (1 if (act_index == 1 and lv <= 2) else 2))
	node.time_of_day = AscensionConfig.maybe_darken_tod(TowerActConfig.pick_node_time_of_day(act_index, lv, node.node_type, rng), act_index, lv, node.node_type, asc, rng)
	node.wave_mod = _roll_node_mod(lv, node.node_type, act_cfg, rng)
	node.terrain_preset = TowerActConfig.pick_node_terrain_preset(act_index, lv, node.node_type, node.time_of_day, rng)
	if str(node.wave_mod.get("id", "")) == "conveyor" and node.terrain_preset == "sun_ruins":
		node.terrain_preset = "power_tiles"
	node.env_hazard = TowerActConfig.pick_node_hazard(act_index, lv, node.node_type, node.terrain_preset, node.time_of_day, rng, difficulty_id)
	_build_zombie_blueprint(node, theme, rng, difficulty_id, act_index, act_cfg, used_squad_ids, asc)

	var tier_rew := ("终极凯旋结算！迎战%s" % str(act_cfg["boss_name"])) if (node.node_type == MapNode.NodeType.BOSS and act_index >= TowerActConfig.TOTAL_ACTS) else (("击败阶段首领【%s】→ 3选1传奇圣物+晋升下一幕" % str(act_cfg["boss_name"])) if node.node_type == MapNode.NodeType.BOSS else ("高额金币、脑细胞与饰品 2 选 1（可跳过换 35G）" if node.node_type == MapNode.NodeType.ELITE else "战后金币、脑细胞与免费植物3选1"))
	var yeti_tag := EconomyService.format_yeti_preview_suffix(node.zombie_preview, act_index)
	node.reward_preview = "预期收益：%s%s" % [tier_rew, yeti_tag]
	node.tactical_tip = _build_tactical_tip(node)
	node.node_name = _build_node_title(node, act_cfg)


static func _roll_node_mod(lv: int, ntype: int, act_cfg: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if ntype == MapNode.NodeType.BOSS:
		var is_final := int(act_cfg["act"]) >= TowerActConfig.TOTAL_ACTS
		return {"id": "boss", "name": "终极尸潮" if is_final else "阶段首领", "desc": "%s 压境" % str(act_cfg["boss_name"]), "count_mult": 1.30 if is_final else 1.25, "exp_mult": 1.85, "speed_mult": 1.08 if is_final else 1.06}
	if ntype == MapNode.NodeType.ELITE:
		var wm := {"id": "elite", "name": "精英围城", "desc": "重甲精英压阵，高额脑细胞回报", "count_mult": 1.25, "exp_mult": 1.45, "speed_mult": 1.06}
		BossRosterCatalog.apply_elite_mod_defaults(wm, BossRosterCatalog.roll_elite_variant(rng))
		return wm
	if int(act_cfg["act"]) == 1 and lv <= 2:
		var early := [ShopService.WAVE_MODS[0], ShopService.WAVE_MODS[2], ShopService.WAVE_MODS[3]]
		return early[rng.randi() % early.size()].duplicate()
	return ShopService.WAVE_MODS[rng.randi() % ShopService.WAVE_MODS.size()].duplicate()


static func _build_zombie_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String, act_index: int, act_cfg: Dictionary, used_squad_ids: Array[String] = [], asc: int = 0) -> void:
	var g := maxi(1, (act_index - 1) * TowerActConfig.LAYERS_PER_ACT + node.col)
	var gf := float(g - 1)
	var dr := _get_data_registry()
	var d_cfg := DifficultyConfig.get_tier(difficulty_id)
	var diff := float(act_cfg.get("budget_mult", 1.0))
	var count_mult := float(node.wave_mod.get("count_mult", 1.0))
	var base_b := 200.0 + gf * 52.0 + gf * gf * 3.0
	var budget := int(round(base_b * diff * count_mult * float(d_cfg["budget_mult"])))
	var max_threat := 22 if (act_index == 1 and node.col <= 1) else (30 if (act_index == 1 and node.col == 2) else (44 if (act_index == 1 and node.col == 3 and node.node_type == MapNode.NodeType.BATTLE) else 999))
	if node.node_type == MapNode.NodeType.ELITE or difficulty_id == "nightmare":
		max_threat = 46 if (act_index == 1 and node.col == 3) else (999 if (act_index >= 2 or node.col >= 4) else 30)

	var fallback_tags: Array[String] = ["common"]
	var pool_tags: Array[String] = theme.zombie_pool_tags if theme else fallback_tags
	var raw_pool: Array = dr.call("query_zombies_by_tags", pool_tags, max_threat) if dr else []
	if raw_pool.is_empty() and dr:
		raw_pool = dr.call("query_zombies_by_tags", fallback_tags, max_threat)
	var allow_water := (theme != null and ("aquatic" in theme.zombie_pool_tags)) or node.terrain_preset == "pool"
	var pool := TowerActConfig.filter_act_zombie_pool(raw_pool, act_index, node.col, node.time_of_day, allow_water)

	# 先确定单关小波数，便于预览精确匹配大波次旗帜僵尸数
	var base_sub := clampi(3 + floori(float(g - 1) / 4.0), 3, 7)
	node.sub_waves = clampi(base_sub + (1 if node.node_type == MapNode.NodeType.ELITE else 0), 3, 8)
	if node.node_type == MapNode.NodeType.BOSS:
		node.sub_waves = clampi(5 + act_index, 6, 8)

	node.spawn_entries.clear()
	var allow_dual := asc >= 5 and act_index >= 2 and node.node_type == MapNode.NodeType.BATTLE and rng.randf() < 0.40
	if act_index == 1 and node.col <= 2:
		var cone_cap := (4 if node.col <= 1 else 6) if difficulty_id in ["hard", "nightmare"] else (3 if node.col <= 1 else 5)
		_fill_early_budget(node, budget, cone_cap, rng)
	elif node.node_type == MapNode.NodeType.BOSS or not EncounterSquadCatalog.fill_themed_budget(node, pool, budget, dr, rng, act_index, node.col, allow_water, used_squad_ids, allow_dual):
		_fill_three_pool_budget(node, pool, budget, rng)

	if node.time_of_day == "night" and (act_index >= 2 or node.col >= 3):
		node.spawn_entries.append({"id": "night_sprinter", "golden": false})
	if (node.terrain_preset in ["ice_lanes", "frost_basin"]) and (act_index >= 2 or node.col >= 3):
		node.spawn_entries.append({"id": "frost_bucket" if (act_index >= 2 and node.col >= 3) else "frost_cone", "golden": false})
		if act_index >= 2 and (node.node_type == MapNode.NodeType.BOSS or ("ice_vehicle" in (node.wave_mod.get("mechanic_tags", []) as Array))):
			node.spawn_entries.append({"id": "bobsled", "golden": false})
	if node.node_type == MapNode.NodeType.ELITE:
		BossRosterCatalog.append_elite_entries(node, act_index)
	if str(node.wave_mod.get("id", "")) == "treasure":
		node.spawn_entries.append({"id": "bucket" if (act_index >= 2 or node.col >= 3) else "cone", "golden": true})
	var yeti_n := EconomyService.should_inject_yeti(node.col, node.node_type, str(node.wave_mod.get("id", "")), rng)
	for _yi in range(yeti_n):
		node.spawn_entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
	if node.node_type == MapNode.NodeType.BOSS:
		BossRosterCatalog.populate_boss_entries(node, act_index, act_cfg, asc)
	if node.spawn_entries.is_empty():
		node.spawn_entries.append({"id": "basic", "golden": false})
	var flag_count := 1 if node.sub_waves <= 4 else (2 if node.sub_waves <= 7 else 3)
	for _fi in range(flag_count):
		node.spawn_entries.append({"id": "flag", "golden": false, "wave_lead": true})

	var counts: Dictionary = {}
	var boss_flags: Dictionary = {}
	for e in node.spawn_entries:
		var zid := str(e.get("id", "basic"))
		counts[zid] = int(counts.get(zid, 0)) + 1
		if bool(e.get("boss", false)):
			boss_flags[zid] = true

	node.zombie_preview.clear()
	for zid in counts:
		var z_info: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr else null
		node.zombie_preview.append({
			"id": zid,
			"name": z_info.zombie_name if z_info else zid,
			"count": int(counts[zid]),
			"threat": z_info.threat_cost if z_info else 10,
			"trait_tag": _get_zombie_trait_label(zid, bool(boss_flags.get(zid, false))),
			"is_boss": bool(boss_flags.get(zid, false)),
		})
	node.zombie_preview.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["is_boss"]) != bool(b["is_boss"]):
			return bool(a["is_boss"])
		return int(a["threat"]) > int(b["threat"])
	)
	var sq_name := str(node.wave_mod.get("squad_name", ""))
	var sq_pfx := ("编队【%s】· " % sq_name) if sq_name != "" else ""
	var threat_str := "终极决战" if node.node_type == MapNode.NodeType.BOSS else ("极高" if node.node_type == MapNode.NodeType.ELITE else ("较高" if node.col >= 3 else "中等偏高"))
	node.wave_summary = "%s强度：%s · 词条【%s】" % [sq_pfx, threat_str, str(node.wave_mod.get("name", "常规"))]


static func _get_zombie_trait_label(zid: String, is_boss: bool) -> String:
	if is_boss:
		return "首领"
	match zid:
		"bucket": return "超厚铁桶"
		"cone": return "路障护甲"
		"frost_cone": return "寒霜减攻速"
		"frost_bucket": return "寒霜光环"
		"newspaper": return "破报狂暴"
		"night_sprinter": return "暗夜疾跑"
		"polevault": return "撑杆跃植物"
		"screendoor": return "铁门抗冰"
		"football": return "疾冲重甲"
		"jackinthebox": return "自爆范围"
		"zomboni": return "碾压铺冰"
		"dancing": return "召唤伴舞"
		"backup_dancer": return "伴舞协攻"
		"imp": return "疾速突袭"
		"gargantuar": return "巨力砸扁+抛小鬼"
		"balloon": return "高空飞行"
		"ladder": return "搭梯越障"
		"pogo": return "撑杆连跳"
		"digger": return "掘地偷袭后排"
		"catapult": return "远程抛射篮球"
		"dolphin_rider": return "水路跃袭"
		"bobsled": return "冰道极速雪橇"
		"canal_netter": return "撒网封口"
		"canal_sailor": return "锚甲·碎锚暴走"
		"canal_lifeguard": return "集合哨加速"
		"canal_diver": return "水路·铜盔抗减速"
		"canal_harpooner": return "中距鱼叉突刺"
		"flag": return "疾行先锋"
		"yeti_treasure": return "💰宝箱怪"
		_:
			var dlc_lbl := ZombieDlcCatalog.get_trait_label(zid)
			return dlc_lbl if dlc_lbl != "" else "常规"


static func _build_tactical_tip(node: MapNode) -> String:
	if str(node.wave_mod.get("id", "")) == "conveyor":
		return "建议：传送带免费推送随机高阶植物，无需产阳，及时部署防卡带！"
	var hid := str(node.env_hazard.get("id", "clear"))
	var fc := str(node.env_hazard.get("forecast_short", ""))
	if "暴雪" in fc or "降雪" in fc or hid in ["snow", "blizzard"]:
		return "建议：严寒强化冰系并冻伤无热源植物，优先火炬供暖或寒冰"
	if "冰雹" in fc or hid == "hail":
		return "建议：冰雹砸无防植物，推荐保护伞格挡或坚果/地下植物"
	if "酷暑" in fc or hid == "heatwave":
		return "建议：酷暑加速向日葵并引发烧根，推荐保护伞遮阴或花盆"
	if hid in ["fog", "light_fog", "fog_lightning"] or "雾" in fc:
		return "建议：雾霾削弱视野，推荐路灯花/三叶草/火炬或透视植物"
	if hid == "rainstorm" or "暴雨" in fc:
		return "建议：暴雨生水坑令陆生植物沤根，注意睡莲/保护伞"
	if node.terrain_preset == "ice_lanes":
		return "建议：2/4行冰面加速僵尸，推荐辣椒融冰或地刺/寒冰"
	if node.time_of_day == "night":
		return "建议：黑夜天阳慢且菌菇增强，推荐阳光菇/小喷菇/大喷菇"
	if node.terrain_preset == "graves":
		return "建议：右侧墓碑占格，前中排布置穿透或集火火力"
	var sq_tip := str(node.wave_mod.get("squad_tip", ""))
	if sq_tip != "":
		return sq_tip
	if node.node_type == MapNode.NodeType.ELITE or node.node_type == MapNode.NodeType.BOSS:
		return "建议：高压尸潮来袭，善用 [Q]缓时 与 [F]集火 重点点杀"
	return "建议：善用能量砖增益格布置主力输出"


static func _build_node_title(node: MapNode, act_cfg: Dictionary = {}) -> String:
	if node.node_type == MapNode.NodeType.BOSS:
		var b_name := str(act_cfg.get("boss_name", "终极首领"))
		return ("%s · 终极决战" if int(node.act_index) >= TowerActConfig.TOTAL_ACTS else "%s · 首领战") % b_name
	var prefix := "暗夜" if node.time_of_day == "night" else ("黄昏" if node.time_of_day == "dusk" else "白昼")
	var suffix := "精英战" if node.node_type == MapNode.NodeType.ELITE else "遭遇战"
	return "%s%s·%s" % [prefix, node.get_short_env_tag(), suffix]


static func _populate_non_combat(node: MapNode, rng: RandomNumberGenerator, opts: Dictionary = {}) -> void:
	node.time_of_day = "day"
	node.terrain_preset = "standard"
	node.env_hazard = EnvironmentService.get_hazard_template("clear")
	if node.node_type == MapNode.NodeType.EVENT:
		var erng: RandomNumberGenerator = opts.get("event_rng", rng) as RandomNumberGenerator if opts.get("event_rng", null) is RandomNumberGenerator else rng
		node.event_id = MapEventChainHelper.pick_event_for_map_node(erng, node.act_index, opts)
		node.node_name = "神秘奇遇"
		node.wave_summary = "随机事件（无战斗）"
		node.reward_preview = MapEventService.get_event_preview_text(node.event_id)
		node.tactical_tip = "奇遇可获取饰品、升星卡或脑细胞，注意权衡代价"
		node.risk_level = 1
	elif node.node_type == MapNode.NodeType.SHOP:
		node.node_name = "戴夫后备箱商店"
		node.wave_summary = "戴夫移动商店（5格货架 · 含特价签）"
		node.reward_preview = "5格货架 + 1件65折特价 + 1次免费刷新，支持购卡升阶、饰品、锁卡与修车回血"
		node.tactical_tip = "每幕中后段固定刷新2座商店，攒足金币后集中补强或修车"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.REST:
		var rest_hp := 1 if int(opts.get("ascension", 0)) >= 5 else 2
		node.node_name = "花园休整营"
		node.wave_summary = "三选一休整节点"
		node.reward_preview = "可选：回血+%d修满车 / +%d脑细胞 / 指定绿蓝+2(紫传+1)经验" % [rest_hp, BalanceCurveService.get_rest_cells(node.act_index)]
		node.tactical_tip = "恢复防线或推进高阶植物的安全区"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.TREASURE:
		node.node_name = "秘藏宝箱"
		node.wave_summary = "免费宝藏节点"
		var tr := BalanceCurveService.get_treasure_rewards(node.act_index); node.reward_preview = "免费三选一：+%dG / 未拥有饰品 / +%d脑细胞" % [int(tr["gold"]), int(tr["cells"])]
		node.tactical_tip = "免费领取金币、饰品或脑细胞"
		node.risk_level = 0


static func _fill_early_budget(node: MapNode, total_budget: int, cone_cap: int, rng: RandomNumberGenerator) -> void:
	var budget := total_budget
	var cones := 0
	while budget > 0:
		var pick_cone := (cones < cone_cap) and (cones == 0 or rng.randf() < 0.35) and budget >= 22
		var zid := "cone" if pick_cone else "basic"
		if pick_cone:
			cones += 1
		node.spawn_entries.append({"id": zid, "golden": false})
		budget -= (22 if zid == "cone" else 10)


static func _fill_three_pool_budget(node: MapNode, pool: Array, total_budget: int, rng: RandomNumberGenerator) -> void:
	var fodder: Array = []
	var pressure: Array = []
	var disrupt: Array = []
	for item in pool:
		var zd: ZombieData = item
		if zd.zombie_id == "flag":
			continue
		if zd.zombie_id in ["basic", "cone"]:
			fodder.append(zd)
		elif zd.zombie_id in ["bucket", "frost_bucket", "newspaper", "screendoor", "football", "zomboni", "dancing", "gargantuar", "catapult", "ladder"]:
			pressure.append(zd)
		else:
			disrupt.append(zd)
	if pressure.is_empty():
		pressure = fodder
	if disrupt.is_empty():
		disrupt = fodder
	for _bi in range(5):
		node.spawn_entries.append({"id": "basic", "golden": false})
	var rem_total := maxi(20, total_budget - 50)
	var p_fod := 0.15 if node.act_index >= 3 else (0.28 if node.act_index == 2 else (0.36 if node.col >= 5 else (0.42 if node.col == 4 else 0.50)))
	var p_prs := 0.55 if node.act_index >= 3 else (0.44 if node.act_index == 2 else (0.38 if node.col >= 5 else (0.34 if node.col == 4 else 0.25)))
	var p_dis := 1.0 - p_fod - p_prs
	var quotas := [
		{"arr": fodder, "b": int(round(float(rem_total) * p_fod))},
		{"arr": pressure, "b": int(round(float(rem_total) * p_prs))},
		{"arr": disrupt, "b": int(round(float(rem_total) * p_dis))},
	]
	var cap_counts: Dictionary = {}
	for q in quotas:
		var arr: Array = q["arr"]
		var rem: int = int(q["b"])
		while rem >= 10 and arr.size() > 0:
			var picked: ZombieData = EncounterSquadCatalog.enforce_level_cap(arr[rng.randi() % arr.size()] as ZombieData, cap_counts, fodder, node, rng)
			var cost := maxi(8, picked.threat_cost)
			if rem >= cost:
				node.spawn_entries.append({"id": picked.zombie_id, "golden": false}); rem -= cost; cap_counts[picked.zombie_id] = int(cap_counts.get(picked.zombie_id, 0)) + 1
			else:
				node.spawn_entries.append({"id": "basic", "golden": false}); rem -= 10
