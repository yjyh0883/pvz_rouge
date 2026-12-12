extends RefCounted
class_name MapEncounterBuilder

## 分支节点遭遇战、环境修正、僵尸预览与非战斗节点描述生成器
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func populate_node_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String = "normal") -> void:
	if not node.is_combat_node():
		_populate_non_combat(node, rng)
		return
	var lv := node.col
	node.wave_num = lv
	node.risk_level = 4 if node.node_type == MapNode.NodeType.BOSS else (3 if node.node_type == MapNode.NodeType.ELITE else (1 if lv <= 2 else 2))
	var t_roll := rng.randf()
	if node.node_type == MapNode.NodeType.BOSS:
		node.time_of_day = "night" if t_roll < 0.65 else "dusk"
	elif lv <= 1:
		node.time_of_day = "day"
	elif lv == 2:
		node.time_of_day = "day" if t_roll < 0.75 else "dusk"
	elif lv == 3:
		node.time_of_day = "day" if t_roll < 0.45 else ("dusk" if t_roll < 0.75 else "night")
	else:
		node.time_of_day = "day" if t_roll < 0.30 else ("dusk" if t_roll < 0.54 else "night")

	var presets: Array = ["standard", "power_tiles"]
	if node.node_type == MapNode.NodeType.BOSS:
		presets = ["power_tiles", "graves", "ice_lanes"]
	elif lv == 3:
		presets = ["standard", "power_tiles", "graves"] if node.time_of_day == "night" else ["standard", "power_tiles", "graves", "ice_lanes"]
	elif lv >= 4:
		presets = ["standard", "power_tiles", "graves", "ice_lanes"] if node.node_type == MapNode.NodeType.ELITE else (["standard", "power_tiles", "graves"] if node.time_of_day == "night" else ["standard", "power_tiles", "graves", "ice_lanes"])
	node.terrain_preset = str(presets[rng.randi() % presets.size()])
	node.env_hazard = _roll_node_hazard(lv, node.node_type, node.time_of_day, node.terrain_preset, rng)
	node.wave_mod = _roll_node_mod(lv, node.node_type, rng)
	_build_zombie_blueprint(node, theme, rng, difficulty_id)

	var tier_rew := "章节终局决战通关结算" if node.node_type == MapNode.NodeType.BOSS else ("高额脑细胞经验 · 战后 3 次整备" if node.node_type == MapNode.NodeType.ELITE else "标准脑细胞经验 · 战后免费整备（无伤+1次）")
	node.reward_preview = "预期收益：%s" % tier_rew
	node.tactical_tip = _build_tactical_tip(node)
	node.node_name = _build_node_title(node)


static func _roll_node_hazard(lv: int, ntype: int, time_of_day: String, terrain_preset: String, rng: RandomNumberGenerator) -> Dictionary:
	var candidates: Array = ["clear"]
	if ntype == MapNode.NodeType.BOSS:
		candidates = ["lightning_blackout", "fog_lightning"]
	elif lv <= 1:
		candidates = ["clear"]
	elif lv == 2:
		candidates = ["clear", "clear", "clear", "clear", "light_fog"]
	elif ntype == MapNode.NodeType.BATTLE and (terrain_preset in ["ice_lanes", "graves"] or time_of_day == "night"):
		candidates = ["clear", "clear", "light_fog"]
	elif lv == 3:
		candidates = ["clear", "light_fog", "rainstorm"] if ntype == MapNode.NodeType.BATTLE else ["fog", "rainstorm"]
	else:
		candidates = ["fog", "rainstorm", "lightning_blackout", "fog_lightning"] if ntype == MapNode.NodeType.ELITE else ["clear", "fog", "rainstorm", "lightning_blackout"]
	var hid := str(candidates[rng.randi() % candidates.size()])
	var hz := EnvironmentService.get_hazard_template(hid)
	EnvironmentService._apply_wave_scaling(hz, lv + (2 if ntype == MapNode.NodeType.ELITE else 0))
	if time_of_day == "night":
		hz["exp_mult"] = maxf(1.15, float(hz.get("exp_mult", 1.0)) + 0.15)
	return hz


static func _roll_node_mod(lv: int, ntype: int, rng: RandomNumberGenerator) -> Dictionary:
	if ntype == MapNode.NodeType.BOSS:
		return {"id": "boss", "name": "终极尸潮", "desc": "终极 BOSS 领衔多波总攻！守住防线即可通关！", "count_mult": 1.10, "exp_mult": 2.0, "speed_mult": 1.06}
	if ntype == MapNode.NodeType.ELITE:
		return {"id": "elite", "name": "精英围城", "desc": "重甲精英压阵，高额脑细胞回报！", "count_mult": 1.18, "exp_mult": 1.55, "speed_mult": 1.04}
	if lv <= 2:
		var early := [ShopService.WAVE_MODS[0], ShopService.WAVE_MODS[2], ShopService.WAVE_MODS[3]]
		return early[rng.randi() % early.size()].duplicate()
	return ShopService.WAVE_MODS[rng.randi() % ShopService.WAVE_MODS.size()].duplicate()


static func _build_zombie_blueprint(node: MapNode, theme: ThemeData, rng: RandomNumberGenerator, difficulty_id: String = "normal") -> void:
	const LAYER_BUDGETS := [0, 95, 130, 165, 210, 265, 285, 290]
	var dr := _get_data_registry()
	var d_cfg := DifficultyConfig.get_tier(difficulty_id)
	var diff := theme.difficulty_scale if theme else 1.0
	var count_mult := float(node.wave_mod.get("count_mult", 1.0))
	var tier_mult := 1.0 if node.node_type == MapNode.NodeType.BOSS else (1.15 if node.node_type == MapNode.NodeType.ELITE else 1.0)
	var base_b := float(LAYER_BUDGETS[clampi(node.col, 1, LAYER_BUDGETS.size() - 1)])
	var budget := int(round(base_b * diff * count_mult * tier_mult * float(d_cfg["budget_mult"])))
	var max_threat := 22 if node.col <= 1 else (26 if node.col == 2 else (28 if (node.col == 3 and node.node_type == MapNode.NodeType.BATTLE) else 999))
	if node.node_type == MapNode.NodeType.ELITE or difficulty_id == "nightmare":
		max_threat = 34 if node.col == 3 else (999 if node.col >= 4 else 26)

	var fallback_tags: Array[String] = ["common"]
	var pool_tags: Array[String] = theme.zombie_pool_tags if theme else fallback_tags
	var raw_pool: Array = dr.call("query_zombies_by_tags", pool_tags, max_threat) if dr else []
	if raw_pool.is_empty() and dr:
		raw_pool = dr.call("query_zombies_by_tags", fallback_tags, max_threat)
	var pool := _filter_pool_for_layer(raw_pool, node.col, node.time_of_day)

	node.spawn_entries.clear()
	if node.col <= 1:
		var cone_cap := 2 if difficulty_id in ["hard", "nightmare"] else 1
		_fill_early_budget(node, budget, cone_cap, rng)
	elif node.col == 2:
		var cone_cap := 3 if difficulty_id in ["hard", "nightmare"] else 2
		_fill_early_budget(node, budget, cone_cap, rng)
	else:
		_fill_three_pool_budget(node, pool, budget, rng)

	node.spawn_entries.append({"id": "flag", "golden": false, "wave_lead": true})

	if node.time_of_day == "night" and node.col >= 3:
		node.spawn_entries.append({"id": "night_sprinter", "golden": false})
	if node.terrain_preset == "ice_lanes" and node.col >= 3:
		node.spawn_entries.append({"id": "frost_bucket" if node.col >= 4 else "frost_cone", "golden": false})
	if node.node_type == MapNode.NodeType.ELITE:
		var eid := "frost_bucket" if node.terrain_preset == "ice_lanes" else ("newspaper" if node.col <= 3 else "bucket")
		node.spawn_entries.append({"id": eid, "golden": true})
	if str(node.wave_mod.get("id", "")) == "treasure":
		node.spawn_entries.append({"id": "flag", "golden": true})
	if node.node_type == MapNode.NodeType.BOSS:
		var bid := theme.boss_zombie_id if theme and theme.boss_zombie_id != "" else "frost_bucket"
		node.spawn_entries.append({"id": bid, "golden": true, "boss": true})
		node.spawn_entries.append({"id": "bucket", "golden": false})
	if node.spawn_entries.is_empty():
		node.spawn_entries.append({"id": "basic", "golden": false})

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
	node.sub_waves = 4 if node.node_type == MapNode.NodeType.BOSS else (3 if node.col >= 3 else 2)
	var threat_str := "终极决战" if node.node_type == MapNode.NodeType.BOSS else ("极高" if node.node_type == MapNode.NodeType.ELITE else ("较高" if node.col >= 3 else "中等偏高"))
	node.wave_summary = "强度：%s · 词条【%s】" % [threat_str, str(node.wave_mod.get("name", "常规"))]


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
		"flag": return "疾行先锋"
		_: return "常规"


static func _build_tactical_tip(node: MapNode) -> String:
	var hid := str(node.env_hazard.get("id", "clear"))
	if hid in ["fog", "light_fog", "fog_lightning"]:
		return "克制建议：迷雾遮蔽右侧视野，推荐携带樱桃炸弹/火爆辣椒/寒冰菇驱雾！"
	if node.terrain_preset == "ice_lanes":
		return "克制建议：2/4行冰面会大幅加速僵尸，建议火爆辣椒融冰或地刺/寒冰压制。"
	if node.time_of_day == "night":
		return "克制建议：黑夜天降阳光极慢，推荐阳光菇、小喷菇或开局带足产阳植物！"
	if node.terrain_preset == "graves":
		return "克制建议：右侧墓碑占据种植格，前中排布置穿透/集火火力优先压线。"
	if node.node_type == MapNode.NodeType.ELITE or node.node_type == MapNode.NodeType.BOSS:
		return "克制建议：高护甲集群来袭！善用 [Q]子弹时间 与 [F]集火 锁定核心威胁。"
	return "克制建议：利用能量砖增益格安置主力输出，稳健攒阳扩编阵容。"


static func _build_node_title(node: MapNode) -> String:
	if node.node_type == MapNode.NodeType.BOSS:
		return "终极BOSS决战"
	var prefix := "暗夜" if node.time_of_day == "night" else ("黄昏" if node.time_of_day == "dusk" else "白昼")
	var suffix := "精英战" if node.node_type == MapNode.NodeType.ELITE else "遭遇战"
	return "%s%s·%s" % [prefix, node.get_short_env_tag(), suffix]


static func _populate_non_combat(node: MapNode, rng: RandomNumberGenerator) -> void:
	node.time_of_day = "day"
	node.terrain_preset = "standard"
	node.env_hazard = EnvironmentService.get_hazard_template("clear")
	if node.node_type == MapNode.NodeType.EVENT:
		node.event_id = MapEventService.pick_random_event_id(rng)
		node.node_name = "神秘奇遇"
		node.wave_summary = "未知随机事件（零战斗）"
		node.reward_preview = MapEventService.get_event_preview_text(node.event_id)
		node.tactical_tip = "事件路线可快速获取饰品、升星卡或大量脑细胞，注意权衡风险代价。"
		node.risk_level = 1
	elif node.node_type == MapNode.NodeType.SHOP:
		node.node_name = "戴夫补给站"
		node.wave_summary = "零战斗自由整备站"
		node.reward_preview = "免费 3 次植物/饰品选取 + 2 次免费刷新，支持同卡二合一升星与分解卡槽！"
		node.tactical_tip = "全程免费整备！可在卡槽不足或冲刺 3★ 植物前优先走补给线。"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.REST:
		node.node_name = "花园休整营"
		node.wave_summary = "三选一战前休整"
		node.reward_preview = "可选：恢复+2生命并修满小推车 / +140 脑细胞 / 随机植物升 1 星"
		node.tactical_tip = "残血防线急救或核心植物冲刺高星的最佳安全区。"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.TREASURE:
		node.node_name = "秘藏宝箱"
		node.wave_summary = "零战斗免费宝藏节点"
		node.reward_preview = "免费三选一：稀有饰品 / +155 脑细胞结晶 / 永久开局阳光+60 & 效率+10%"
		node.tactical_tip = "零消耗战力跃升锚点，助力中期构筑成型！"
		node.risk_level = 0


static func _filter_pool_for_layer(raw_pool: Array, col: int, time_of_day: String) -> Array:
	var out: Array = []
	for item in raw_pool:
		var zd: ZombieData = item
		if col <= 1 and not (zd.zombie_id in ["basic", "cone"]):
			continue
		if col == 2 and not (zd.zombie_id in ["basic", "cone"]):
			continue
		if col == 3 and zd.zombie_id == "night_sprinter" and time_of_day != "night":
			continue
		out.append(zd)
	return out if not out.is_empty() else raw_pool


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
		if zd.zombie_id in ["basic", "cone", "flag"]:
			fodder.append(zd)
		elif zd.zombie_id in ["bucket", "frost_bucket", "newspaper"]:
			pressure.append(zd)
		else:
			disrupt.append(zd)
	if pressure.is_empty():
		pressure = fodder
	if disrupt.is_empty():
		disrupt = fodder
	for _bi in range(3):
		node.spawn_entries.append({"id": "basic", "golden": false})
	var rem_total := maxi(20, total_budget - 30)
	var p_fod := 0.55 if node.col == 3 else (0.48 if node.col == 4 else 0.42)
	var p_prs := 0.25 if node.col == 3 else (0.32 if node.col == 4 else 0.38)
	var quotas := [
		{"arr": fodder, "b": int(round(float(rem_total) * p_fod))},
		{"arr": pressure, "b": int(round(float(rem_total) * p_prs))},
		{"arr": disrupt, "b": int(round(float(rem_total) * 0.20))},
	]
	for q in quotas:
		var arr: Array = q["arr"]
		var rem: int = int(q["b"])
		while rem >= 10 and arr.size() > 0:
			var picked: ZombieData = arr[rng.randi() % arr.size()]
			var cost := maxi(8, picked.threat_cost)
			if rem >= cost:
				node.spawn_entries.append({"id": picked.zombie_id, "golden": false}); rem -= cost
			else:
				node.spawn_entries.append({"id": "basic", "golden": false}); rem -= 10
