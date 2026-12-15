extends RefCounted
class_name TowerActConfig

## 三幕 21 层爬塔战役配置、阶段首领圣物与战后评级/复盘服务（无 Autoload 直接引用）

const TOTAL_ACTS := 3
const LAYERS_PER_ACT := 7

const ACTS := {
	1: {
		"act": 1, "id": "act_1_frontyard", "short": "第I幕", "name": "第 I 幕 · 阳光前院",
		"subtitle": "防线初建：平衡阳光与火力，迎战铁桶督军",
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", "ambient_tint": Color(1.0, 1.0, 1.0, 1.0),
		"accent_color": Color(0.42, 0.92, 0.36, 1.0), "hp_mult": 1.00, "speed_mult": 1.00,
		"budget_mult": 1.00, "dmg_mult": 1.00, "boss_hp_mult": 3.4, "gold_mult": 1.00, "exp_mult": 1.00,
		"presets": ["standard", "power_tiles", "sun_ruins", "lava_rift"],
		"boss_id": "bucket", "boss_name": "铁桶督军", "boss_guard": "cone", "boss_escorts": ["polevault"],
	},
	2: {
		"act": 2, "id": "act_2_frost_rift", "short": "第II幕", "name": "第 II 幕 · 霜裂冰原",
		"subtitle": "极寒冰道加速突袭，善用岩浆与减速压制极寒领主",
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", "ambient_tint": Color(0.70, 0.88, 1.18, 1.0),
		"accent_color": Color(0.45, 0.86, 1.0, 1.0), "hp_mult": 1.75, "speed_mult": 1.12,
		"budget_mult": 1.55, "dmg_mult": 1.35, "boss_hp_mult": 4.5, "gold_mult": 1.25, "exp_mult": 1.25,
		"presets": ["ice_lanes", "frost_basin", "lava_rift", "power_tiles"],
		"boss_id": "frost_bucket", "boss_name": "极寒铁桶领主", "boss_guard": "frost_cone", "boss_escorts": ["football", "screendoor"],
	},
	3: {
		"act": 3, "id": "act_3_eternal_night", "short": "第III幕", "name": "第 III 幕 · 永夜荒墓",
		"subtitle": "终焉黑夜与诅咒墓阵交错，直面永夜狂潮统帅",
		"bg_path": "res://assets/backgrounds/lawn_night.jpg", "ambient_tint": Color(0.88, 0.90, 1.04, 1.0),
		"accent_color": Color(0.84, 0.56, 1.0, 1.0), "hp_mult": 2.85, "speed_mult": 1.22,
		"budget_mult": 2.25, "dmg_mult": 1.80, "boss_hp_mult": 5.8, "gold_mult": 1.50, "exp_mult": 1.55,
		"presets": ["graves", "cursed_crypt", "lava_rift", "frost_basin"],
		"boss_id": "newspaper", "boss_name": "永夜狂潮统帅", "boss_guard": "night_sprinter", "boss_escorts": ["football", "jackinthebox", "screendoor"],
	},
}

const BOSS_RELICS := [
	{"id": "relic_sun_crown", "name": "日冕圣冠", "desc": "阳光效率 +28%，开局初始阳光 +40", "rarity": "legend", "accent": Color(1.0, 0.86, 0.24), "icon_path": "res://assets/effects/sun/frame_00.png", "stat_mods": {"sun_efficiency": 0.28}, "sun_bonus": 40},
	{"id": "relic_overclock_core", "name": "超频晶核", "desc": "全队攻速 +22%，植物伤害 +12%", "rarity": "legend", "accent": Color(0.40, 0.92, 1.0), "icon_path": "res://assets/ui/icon_upgrade.png", "stat_mods": {"attack_speed_pct": 0.22, "damage_pct": 0.12}},
	{"id": "relic_aegis_seed", "name": "圣盾古种", "desc": "植物生命 +35%，立刻恢复 +1 大脑生命", "rarity": "legend", "accent": Color(0.45, 0.96, 0.52), "icon_path": "res://assets/ui/icon_brain.png", "stat_mods": {"plant_hp_pct": 0.35}, "heal_lives": 1},
	{"id": "relic_crimson_fuse", "name": "赤焰引信", "desc": "植物伤害 +24%，全队暴击率 +12%", "rarity": "legend", "accent": Color(1.0, 0.44, 0.28), "icon_path": "res://assets/ui/icon_trophy.png", "stat_mods": {"damage_pct": 0.24, "crit_chance": 0.12}},
	{"id": "relic_greed_chalice", "name": "贪婪金杯", "desc": "立刻获得 +80G 金币，脑细胞收益 +25", "rarity": "legend", "accent": Color(1.0, 0.78, 0.18), "icon_path": "res://assets/ui/icon_shop.png", "stat_mods": {"harvesting": 25.0}, "gold_bonus": 80},
	{"id": "relic_chrono_petal", "name": "时序花瓣", "desc": "全维均衡成长：攻速+14% / 伤害+14% / 血+18%", "rarity": "legend", "accent": Color(0.84, 0.58, 1.0), "icon_path": "res://assets/ui/icon_gift.png", "stat_mods": {"attack_speed_pct": 0.14, "damage_pct": 0.14, "plant_hp_pct": 0.18}},
	{"id": "relic_botanical_belt", "name": "百草战术腰带", "desc": "出战卡槽上限 +2（最高 12 格），开局阳光 +30", "rarity": "legend", "accent": Color(0.42, 0.95, 0.62), "icon_path": "res://assets/ui/seed_bank.png", "slot_bonus": 2, "sun_bonus": 30},
	{"id": "relic_butter_crown", "name": "黄油霜冠", "desc": "控制流核：黄油定身+18% / 受控易伤+35% / 死亡碎冰+95伤", "rarity": "legend", "accent": Color(0.42, 0.90, 1.0), "icon_path": "res://assets/plants/snow_pea/frame_00.png", "stat_mods": {"crit_chance": 0.08}},
	{"id": "relic_ash_core", "name": "涅槃灰烬核", "desc": "灰烬流核：灰烬CD-28% / 击杀+16☀ / 50%二次余震", "rarity": "legend", "accent": Color(1.0, 0.45, 0.22), "icon_path": "res://assets/plants/cherry_bomb/frame_00.png", "stat_mods": {"damage_pct": 0.12}},
	{"id": "relic_bastion_heart", "name": "不朽铁壁心", "desc": "堡垒流核：反伤+10%生命 / 承伤160震荡击退并回血10%", "rarity": "legend", "accent": Color(0.95, 0.74, 0.28), "icon_path": "res://assets/plants/wallnut/idle/frame_00.png", "stat_mods": {"plant_hp_pct": 0.25}},
	{"id": "relic_barrage_storm", "name": "狂风弹幕枢", "desc": "弹幕/菌潮核：齐射+25% / 暴击弹射70% / 铺场共鸣+2%/株", "rarity": "legend", "accent": Color(0.50, 0.98, 0.44), "icon_path": "res://assets/effects/pea.png", "stat_mods": {"attack_speed_pct": 0.15}},
]


static func get_act(act_index: int) -> Dictionary:
	var idx := clampi(act_index, 1, TOTAL_ACTS)
	return (ACTS[idx] as Dictionary).duplicate(true)


static func get_boss_relic(relic_id: String) -> Dictionary:
	for r in BOSS_RELICS:
		if str((r as Dictionary).get("id", "")) == relic_id:
			return (r as Dictionary).duplicate(true)
	return {}


static func roll_boss_relic_choices(owned_relics: Array, count: int = 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for r in BOSS_RELICS:
		var rd := r as Dictionary
		if not (str(rd["id"]) in owned_relics):
			pool.append(rd.duplicate(true))
	if pool.size() < count:
		pool.clear()
		for r in BOSS_RELICS:
			pool.append((r as Dictionary).duplicate(true))
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out


static func apply_boss_relic(run_data: Node, relic_id: String) -> Dictionary:
	var relic := get_boss_relic(relic_id)
	if run_data == null or relic.is_empty():
		return {}
	var owned: Array = run_data.get("boss_relics")
	if not (relic_id in owned):
		owned.append(relic_id)
	var mods: Dictionary = relic.get("stat_mods", {})
	if not mods.is_empty() and run_data.has_method("apply_stat_deltas"):
		run_data.call("apply_stat_deltas", mods)
	var g_bonus := int(relic.get("gold_bonus", 0))
	if g_bonus > 0 and run_data.has_method("add_gold"):
		run_data.call("add_gold", g_bonus)
	var sun_b := int(relic.get("sun_bonus", 0))
	if sun_b > 0:
		run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + sun_b)
	var heal_b := int(relic.get("heal_lives", 0))
	if heal_b > 0 and run_data.has_method("heal_run_lives"):
		run_data.call("heal_run_lives", heal_b)
	var slot_b := int(relic.get("slot_bonus", 0))
	if slot_b > 0 and run_data.has_method("add_card_slots"):
		run_data.call("add_card_slots", slot_b)
	if run_data.has_method("record_buff_acquired"):
		run_data.call("record_buff_acquired", str(relic["name"]), str(relic["desc"]), "relic")
	return relic


static func pick_node_time_of_day(act_index: int, lv: int, ntype: int, rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	if act_index >= 3:
		return "night" if (ntype == MapNode.NodeType.BOSS or lv >= 3 or r < 0.72) else "dusk"
	if act_index == 2:
		if ntype == MapNode.NodeType.BOSS: return "dusk" if r < 0.55 else "night"
		return "day" if r < 0.45 else ("dusk" if r < 0.80 else "night")
	if ntype == MapNode.NodeType.BOSS: return "dusk" if r < 0.60 else "night"
	if lv <= 2: return "day" if r < 0.85 else "dusk"
	return "day" if r < 0.55 else ("dusk" if r < 0.82 else "night")


static func pick_node_terrain_preset(act_index: int, _lv: int, ntype: int, time_of_day: String, rng: RandomNumberGenerator) -> String:
	var act := get_act(act_index)
	var pool: Array = (act.get("presets", ["standard", "power_tiles"]) as Array).duplicate()
	if act_index == 1 and ntype == MapNode.NodeType.BOSS:
		pool = ["power_tiles", "sun_ruins", "lava_rift"]
	elif act_index == 2 and ntype == MapNode.NodeType.BOSS:
		pool = ["ice_lanes", "frost_basin", "lava_rift"]
	elif act_index >= 3 and time_of_day == "night":
		pool = ["graves", "cursed_crypt", "lava_rift"]
	return str(pool[rng.randi() % pool.size()])


static func pick_node_hazard(act_index: int, lv: int, ntype: int, terrain_preset: String, time_of_day: String, rng: RandomNumberGenerator) -> Dictionary:
	var candidates: Array = ["clear"]
	if act_index == 1:
		if ntype == MapNode.NodeType.BOSS: candidates = ["light_fog", "rainstorm"]
		elif lv <= 2: candidates = ["clear"]
		elif lv <= 4: candidates = ["clear", "clear", "light_fog", "rainstorm"]
		else: candidates = ["clear", "light_fog", "rainstorm", "fog"] if ntype == MapNode.NodeType.ELITE else ["clear", "clear", "light_fog", "rainstorm"]
	elif act_index == 2:
		if ntype == MapNode.NodeType.BOSS: candidates = ["fog", "rainstorm", "lightning_blackout"]
		elif lv <= 1: candidates = ["clear", "light_fog"]
		elif terrain_preset in ["ice_lanes", "frost_basin"]: candidates = ["clear", "light_fog", "rainstorm"]
		else: candidates = ["fog", "rainstorm", "lightning_blackout"] if ntype == MapNode.NodeType.ELITE else ["clear", "light_fog", "fog", "rainstorm"]
	else:
		if ntype == MapNode.NodeType.BOSS: candidates = ["lightning_blackout", "fog_lightning"]
		elif lv <= 1: candidates = ["clear", "light_fog"]
		elif time_of_day == "night": candidates = ["fog", "lightning_blackout", "fog_lightning"] if ntype == MapNode.NodeType.ELITE else ["clear", "fog", "lightning_blackout"]
		else: candidates = ["fog", "rainstorm", "fog_lightning"]
	var hid := str(candidates[rng.randi() % candidates.size()])
	var hz := EnvironmentService.get_hazard_template(hid)
	var global_w := (act_index - 1) * LAYERS_PER_ACT + lv + (2 if ntype == MapNode.NodeType.ELITE else 0)
	EnvironmentService._apply_wave_scaling(hz, global_w)
	if time_of_day == "night":
		hz["exp_mult"] = maxf(1.15, float(hz.get("exp_mult", 1.0)) + 0.15)
	return hz


static func filter_act_zombie_pool(raw_pool: Array, act_index: int, col: int, time_of_day: String) -> Array:
	var out: Array = []
	for item in raw_pool:
		var zd := item as ZombieData
		if zd == null: continue
		if act_index == 1 and col <= 2 and not (zd.zombie_id in ["basic", "cone"]): continue
		if act_index == 1 and col <= 3 and (zd.zombie_id in ["football", "jackinthebox"]): continue
		if act_index == 1 and zd.zombie_id == "frost_bucket": continue
		if act_index <= 2 and zd.zombie_id == "night_sprinter" and time_of_day != "night": continue
		out.append(zd)
	return out if not out.is_empty() else raw_pool


static func capture_defeat_context(run_data: Node) -> Dictionary:
	if run_data == null:
		return {}
	var act_idx := int(run_data.get("current_act"))
	var act := get_act(act_idx)
	var pending: MapNode = run_data.call("get_pending_map_node") if run_data.has_method("get_pending_map_node") else null
	var cur: MapNode = run_data.call("get_current_map_node") if run_data.has_method("get_current_map_node") else null
	var node := pending if pending != null else cur
	var hz: Dictionary = run_data.get("next_env_hazard") if run_data.get("next_env_hazard") is Dictionary else {}
	var mod: Dictionary = run_data.get("next_wave_mod") if run_data.get("next_wave_mod") is Dictionary else {}
	return {
		"act_index": act_idx, "act_name": str(act["name"]),
		"global_floor": int(run_data.call("get_global_floor")) if run_data.has_method("get_global_floor") else int(run_data.get("current_wave")),
		"total_floors": int(run_data.call("get_total_floors")) if run_data.has_method("get_total_floors") else int(run_data.get("max_waves")),
		"node_name": node.node_name if node != null else ("第 %d 波" % int(run_data.get("current_wave"))),
		"node_type_name": node.get_type_name() if node != null else "常规战",
		"hazard_name": str(hz.get("name", "晴朗草坪")), "mod_name": str(mod.get("name", "常规")),
	}


static func compute_run_rating(run_data: Node, victory: bool) -> Dictionary:
	var floor_now := int(run_data.call("get_global_floor")) if (run_data and run_data.has_method("get_global_floor")) else 1
	var relics_n := (run_data.get("boss_relics") as Array).size() if run_data and run_data.get("boss_relics") is Array else 0
	var score := floor_now * 14 + relics_n * 35 + int(run_data.get("player_level")) * 12 + mini(120, int(run_data.get("total_zombies_killed")) / 2)
	if victory:
		score += 120 + int(run_data.get("run_lives")) * 25
	if score >= 520: return {"grade": "S+", "label": "传奇统帅", "color": Color(1.0, 0.84, 0.22)}
	if score >= 380: return {"grade": "S", "label": "卓越指挥", "color": Color(1.0, 0.90, 0.34)}
	if score >= 250: return {"grade": "A", "label": "稳健防线", "color": Color(0.45, 0.94, 0.68)}
	if score >= 140: return {"grade": "B", "label": "砥砺前行", "color": Color(0.55, 0.82, 1.0)}
	return {"grade": "C", "label": "初探迷雾", "color": Color(0.86, 0.72, 0.56)}


static func build_defeat_tips(run_data: Node) -> Array[String]:
	var tips: Array[String] = []
	if run_data == null: return tips
	var deck: Array = run_data.get("deck") as Array if run_data.get("deck") is Array else []
	var has_ctrl := false; var max_tier := 1
	for s in deck:
		var pid := str((s as Dictionary).get("plant_id", ""))
		max_tier = maxi(max_tier, int((s as Dictionary).get("star", 1)))
		if pid in ["snow_pea", "ice_shroom", "wallnut", "cherry_bomb", "jalapeno"]:
			has_ctrl = true
	if not has_ctrl: tips.append("阵容缺少控场/急救植物，第 II 幕起建议补入寒冰射手、坚果或樱桃炸弹。")
	if max_tier < 2 and deck.size() >= 3: tips.append("主力植物阶数偏低，可在商店集中买入同名卡进阶至 2–3 阶解锁质变。")
	if int(run_data.get("gold")) >= 100: tips.append("战败时结余大量金币未花费，高危精英/首领前请提前转换为战力或修车回血。")
	if tips.is_empty(): tips.append("尝试在路线图中优先串联商店与休整节点，保持血量并针对环境挑选对策卡。")
	return tips


static func finalize_battle_settlement(rd: Node, lives: int, rem_sun: int) -> bool:
	var has_map := not (rd.get("current_map") as Dictionary).is_empty()
	var act_idx := int(rd.get("current_act"))
	var act_cfg := get_act(act_idx)
	var cur_w := int(rd.get("current_wave"))
	var w_mod: Dictionary = rd.get("next_wave_mod")
	var e_haz: Dictionary = rd.get("next_env_hazard")
	var start_l := int(rd.get("wave_start_lives"))
	var mow_u := int(rd.get("wave_mowers_used"))
	var harvest := float(StatPipeline.get_total_stats()["harvesting"])
	var settle := BrainExpService.settle_wave(cur_w, w_mod, e_haz, lives, start_l, harvest, mow_u)
	var exp_m := float(DifficultyConfig.get_tier(str(rd.get("difficulty_id")))["exp_mult"]) * (float(act_cfg["exp_mult"]) if has_map else 1.0)
	if not is_equal_approx(exp_m, 1.0): settle["total_exp"] = int(round(float(settle["total_exp"]) * exp_m))
	settle["exp_result"] = rd.call("add_brain_cells", int(settle["total_exp"]))
	var g_set := EconomyService.settle_wave_gold(cur_w, w_mod, e_haz, lives, start_l, mow_u, rem_sun, int(rd.get("gold")), str(rd.get("difficulty_id")), int(rd.get("wave_yeti_gold")))
	if has_map and float(act_cfg["gold_mult"]) > 1.01:
		g_set["total_gold"] = int(round(float(g_set["total_gold"]) * float(act_cfg["gold_mult"])))
	rd.call("add_gold", int(g_set["total_gold"]))
	settle["gold_settlement"] = g_set
	var pending: MapNode = rd.call("get_pending_map_node")
	settle["act_index"] = act_idx; settle["act_name"] = str(act_cfg["name"])
	settle["node_name"] = pending.node_name if pending != null else ("第 %d 波" % cur_w)
	settle["node_type"] = int(pending.node_type) if pending != null else 0
	settle["overlay_dismissed"] = false; settle["lives_left"] = lives; settle["mowers_used"] = mow_u
	rd.call("complete_pending_node")
	settle["global_floor"] = int(rd.call("get_global_floor"))
	settle["total_floors"] = int(rd.call("get_total_floors"))
	var boss_done := bool(rd.call("is_boss_completed"))
	var is_final_win := (boss_done and act_idx >= int(rd.get("max_acts"))) or ((rd.get("current_map") as Dictionary).is_empty() and cur_w >= int(rd.get("max_waves")))
	if boss_done and not is_final_win:
		rd.set("act_boss_pending_advance", true)
		settle["act_boss_cleared"] = true
		settle["next_act_name"] = str(get_act(act_idx + 1)["name"])
	else:
		rd.set("act_boss_pending_advance", false)
		settle["act_boss_cleared"] = false
	if is_final_win:
		var cleared: Array = rd.get("cleared_acts")
		if not (act_idx in cleared): cleared.append(act_idx)
	rd.set("last_wave_settlement", settle)
	return is_final_win
