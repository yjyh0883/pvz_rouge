extends RefCounted
class_name EncounterSquadCatalog

## 8 套主题敌人编队与机制对策目录（60% 主题核心 / 25% 基础杂兵 / 15% 随机扰动；普通战限 1 类主机制）
## 注意：零 Autoload 静态引用，兼容 --script 数据校验

const HARD_MECHANIC_OF := {
	"balloon": "flying",
	"digger": "digger",
	"zomboni": "ice_vehicle",
	"bobsled": "ice_vehicle",
	"catapult": "siege",
	"dancing": "summon",
	"disco_dancing": "summon",
	"gargantuar": "giant_siege",
	"giga_gargantuar": "giant_siege",
	"screendoor": "metal",
	"ladder": "metal",
	"polevault": "rush",
	"pogo": "rush",
	"football": "rush",
}

const MECHANIC_COUNTERS := {
	"flying": ["blover", "cattail", "starfruit"],
	"digger": ["fume_shroom", "gloom_shroom", "starfruit", "magnet_shroom"],
	"metal": ["magnet_shroom", "fume_shroom", "spikeweed", "gloom_shroom"],
	"ice_vehicle": ["spikeweed", "jalapeno", "squash", "cherry_bomb"],
	"siege": ["umbrella_leaf", "squash", "cherry_bomb", "jalapeno"],
	"rush": ["tall_nut", "snow_pea", "potato_mine", "squash"],
	"summon": ["fume_shroom", "gloom_shroom", "cherry_bomb", "ice_shroom"],
	"giant_siege": ["cherry_bomb", "jalapeno", "squash", "snow_pea", "winter_melon"],
	"aquatic": ["cattail", "lily_pad", "threepeater", "tall_nut"],
	"web_control": ["tall_nut", "fume_shroom", "cherry_bomb", "jalapeno"],
	"chaos": ["ice_shroom", "snow_pea", "cherry_bomb", "squash"],
}

const MECHANIC_LABELS := {
	"flying": "防空",
	"digger": "反矿工",
	"metal": "破甲",
	"ice_vehicle": "反冰车",
	"siege": "防投篮",
	"rush": "拦突进",
	"summon": "群伤",
	"giant_siege": "斩巨人",
	"aquatic": "制水",
	"web_control": "解缠",
	"chaos": "控场",
}

const SQUADS := [
	{"id": "iron_tide", "name": "钢铁洪流", "mechanic": "metal", "min_act": 1, "min_col": 3, "core": ["bucket", "screendoor", "ladder"], "fodder": ["basic", "cone"], "tip": "建议：钢铁重甲压阵，优先磁力菇、大喷菇穿透或地刺持续消耗"},
	{"id": "blitz_rush", "name": "闪电突袭", "mechanic": "rush", "min_act": 1, "min_col": 3, "core": ["polevault", "football", "pogo"], "fodder": ["basic", "cone", "imp"], "tip": "建议：高速突进编队，优先高坚果挡跃、寒冰减速或土豆雷/窝瓜拦截"},
	{"id": "sky_assault", "name": "空中袭击", "mechanic": "flying", "min_act": 1, "min_col": 4, "core": ["balloon", "bucket", "cone"], "fodder": ["basic", "cone"], "tip": "建议：气球高空突袭，务必准备三叶草、香蒲或杨桃对空"},
	{"id": "tunnel_raid", "name": "地下渗透", "mechanic": "digger", "min_act": 1, "min_col": 4, "core": ["digger", "newspaper", "cone"], "fodder": ["basic", "cone"], "tip": "建议：矿工掘地偷袭后排，后排部署大喷菇、忧郁菇或杨桃护菊"},
	{"id": "midnight_ball", "name": "午夜舞会", "mechanic": "summon", "min_act": 1, "min_col": 4, "core": ["dancing", "imp", "night_sprinter"], "fodder": ["basic", "cone"], "tip": "建议：舞王召唤伴舞群攻，优先大喷菇/忧郁菇/灰烬清场"},
	{"id": "frost_convoy", "name": "极寒车队", "mechanic": "ice_vehicle", "min_act": 2, "min_col": 1, "core": ["zomboni", "bobsled", "frost_bucket"], "fodder": ["basic", "frost_cone", "cone"], "tip": "建议：冰车铺冰碾压，优先地刺爆胎、火爆辣椒融冰或窝瓜瞬杀"},
	{"id": "siege_battery", "name": "攻城部队", "mechanic": "siege", "min_act": 2, "min_col": 3, "core": ["catapult", "bucket", "cone"], "fodder": ["basic", "cone"], "tip": "建议：投篮车远程轰炸后排，优先保护伞护盾与灰烬/窝瓜点杀"},
	{"id": "garg_legion", "name": "巨人军团", "mechanic": "giant_siege", "min_act": 2, "min_col": 3, "core": ["gargantuar", "bucket", "imp"], "fodder": ["basic", "cone", "imp"], "tip": "建议：巨人砸扁前排，备齐灰烬爆发、寒冰持续控场与地刺拖延"},
]


static func get_mechanic_tags_for_entries(entries: Array) -> Array[String]:
	var out: Array[String] = []
	for e in entries:
		var zid := str((e as Dictionary).get("id", "")) if e is Dictionary else str(e)
		var tag := SquadPoolExtended.get_hard_mechanic(zid, HARD_MECHANIC_OF)
		if tag != "" and not (tag in out):
			out.append(tag)
	return out


static func _is_zombie_legal(zd: ZombieData, act: int, col: int, tod: String, allow_water: bool) -> bool:
	if zd == null or not ZombieNaturalPool.allows(zd.zombie_id) or zd.zombie_id == "flag" or zd.zombie_id in SquadPoolExtended.BOSS_ONLY_IDS:
		return false
	if CombatPoolHelper.is_demoted_elite(zd.zombie_id) and not CombatPoolHelper.is_demoted_elite_legal(zd.zombie_id, act, col):
		return false
	if not allow_water and RowSpawnSelector.resolve_zombie_affinity(zd) == "water":
		return false
	if act == 1 and col <= 1 and not (zd.zombie_id in ["basic", "cone", "bucket"] or zd.zombie_id in SquadPoolExtended.EARLY_SCOUT_IDS):
		return false
	if act == 1 and col == 2 and not (zd.zombie_id in SquadPoolExtended.ACT1_COL2_ALLOW_IDS):
		return false
	if act == 1 and col <= 3 and (zd.zombie_id in ["football", "jackinthebox", "zomboni", "dancing", "disco_dancing", "gargantuar", "baiguling_lord", "catapult", "balloon", "digger", "ladder", "pogo", "garden_lantern", "garden_face_changer", "garden_taiji", "mirror_magician", "fog_sprayer", "lightning_rod", "cleanser_monk", "pot_mover"]):
		return false
	if act == 1 and col <= 6 and (zd.zombie_id in ["football", "jackinthebox", "fog_sprayer", "lightning_rod", "cleanser_monk", "pot_mover"]):
		return false
	if act == 1 and zd.zombie_id in ["frost_bucket", "zomboni", "backup_dancer", "disco_backup_dancer", "disco_dancing", "gargantuar", "baiguling_lord", "catapult", "bobsled", "pansidong_cocoon", "pansidong_guard", "pansidong_shaman", "baiguling_banner"]:
		return false
	if act == 1 and col <= 2 and zd.zombie_id in ["dolphin_rider"]:
		return false
	if act <= 2 and zd.zombie_id == "giga_gargantuar":
		return false
	if act == 2 and col <= 3 and zd.zombie_id in ["gargantuar", "disco_dancing", "baiguling_lord"]:
		return false
	if act == 2 and col <= 2 and zd.zombie_id == "catapult":
		return false
	if act <= 2 and zd.zombie_id == "night_sprinter" and tod != "night":
		return false
	return true


static func _resolve_ids(ids: Array, dr: Node, act: int, col: int, tod: String, allow_water: bool) -> Array[ZombieData]:
	var out: Array[ZombieData] = []
	if dr == null:
		return out
	for id_v in ids:
		var zd := dr.call("get_zombie", str(id_v)) as ZombieData
		if _is_zombie_legal(zd, act, col, tod, allow_water):
			out.append(zd)
	return out


static func get_zombie_level_cap(zid: String, act: int, is_elite: bool, is_boss: bool = false) -> int:
	if CombatPoolHelper.is_demoted_elite(zid):
		return CombatPoolHelper.get_demoted_elite_cap(zid, act, 6, is_elite, is_boss)
	match zid:
		"giga_gargantuar": return 0 if act <= 2 else (2 if (is_elite or is_boss) else 1)
		"gargantuar", "disco_dancing", "baiguling_lord": return 0 if act <= 1 else ((2 if (is_elite or is_boss) else 1) if act == 2 else (4 if (is_elite or is_boss) else 3))
		"zomboni", "catapult": return 4 if (is_elite or is_boss) else 3
		"jackinthebox": return 999 if is_boss else (4 if is_elite else 3)
		_: return SquadPoolExtended.get_extended_level_cap(zid, act, is_elite, is_boss)


static func enforce_level_cap(picked: ZombieData, counts: Dictionary, fallback_arr: Array, node: MapNode, rng: RandomNumberGenerator) -> ZombieData:
	if picked == null or fallback_arr.is_empty():
		return picked
	var is_travel := node != null and bool(node.wave_mod.get("travel_mode", false))
	var eff_act := 3 if is_travel else (node.act_index if node != null else 1)
	var is_el := node != null and node.node_type == MapNode.NodeType.ELITE
	var is_bs := node != null and node.node_type == MapNode.NodeType.BOSS
	var cap := get_zombie_level_cap(picked.zombie_id, eff_act, is_el, is_bs)
	if int(counts.get(picked.zombie_id, 0)) >= cap:
		return fallback_arr[rng.randi() % fallback_arr.size()] as ZombieData
	return picked


static func _pick_eligible_squad(act: int, col: int, used_ids: Array[String], exclude_mech: String, rng: RandomNumberGenerator, is_elite: bool = false, allow_water: bool = false, prefer_water: bool = false, allowed_tags: Array[String] = [], preset: String = "") -> Dictionary:
	var fresh: Array[Dictionary] = []; var all_ok: Array[Dictionary] = []
	var water_ok: Array[Dictionary] = []; var ending_ok: Array[Dictionary] = []
	var pref_end := EndingBiomeRules.get_preferred_squads_for_route(EndingBiomeRules.get_route_for_preset(preset))
	if preset == "chinese_garden" and pref_end.is_empty():
		pref_end = ["jade_dynasty"]
	for sq in SquadPoolExtended.get_all_squads(SQUADS):
		if bool(sq.get("requires_water", false)) and not allow_water:
			continue
		if preset in ["roof", "scorch_roof"] and str(sq["id"]) == "tunnel_raid":
			continue
		var req_tag := str(sq.get("required_tag", ""))
		if req_tag != "" and not allowed_tags.is_empty() and not (req_tag in allowed_tags):
			continue
		if exclude_mech != "" and str(sq["mechanic"]) == exclude_mech:
			continue
		if act < int(sq["min_act"]) or (act == int(sq["min_act"]) and col < int(sq["min_col"])):
			continue
		if str(sq["id"]) in ["garg_legion", "carnival_chaos"] and act == 2 and col < 4 and not is_elite:
			continue
		all_ok.append(sq)
		if bool(sq.get("requires_water", false)):
			water_ok.append(sq)
		if str(sq["id"]) in pref_end:
			ending_ok.append(sq)
		if not (str(sq["id"]) in used_ids):
			fresh.append(sq)
	if not ending_ok.is_empty() and rng.randf() < 0.75:
		return ending_ok[rng.randi() % ending_ok.size()]
	if prefer_water and not water_ok.is_empty() and rng.randf() < 0.70:
		return water_ok[rng.randi() % water_ok.size()]
	var pick_from := fresh if not fresh.is_empty() else all_ok
	return {} if pick_from.is_empty() else pick_from[rng.randi() % pick_from.size()]


static func fill_themed_budget(node: MapNode, pool: Array, total_budget: int, dr: Node, rng: RandomNumberGenerator, act: int, col: int, allow_water: bool, used_ids: Array[String] = [], allow_dual_override: bool = false, allowed_tags: Array[String] = []) -> bool:
	var is_elite := node.node_type == MapNode.NodeType.ELITE
	var is_boss := node.node_type == MapNode.NodeType.BOSS
	var is_travel := bool(node.wave_mod.get("travel_mode", false))
	var eff_act := 3 if is_travel else act
	var is_disco_troupe := is_elite and str(node.wave_mod.get("elite_extra", "")) == "disco_troupe" and (act >= 3 or (act == 2 and col >= 4))
	var primary := _pick_eligible_squad(act, col, used_ids, "", rng, is_elite, allow_water, allow_water, allowed_tags, node.terrain_preset)
	if primary.is_empty():
		return false
	var pri_id := str(primary["id"])
	if not (pri_id in used_ids):
		used_ids.append(pri_id)
	var secondary: Dictionary = _pick_eligible_squad(act, col, used_ids, str(primary["mechanic"]), rng, is_elite, allow_water, false, allowed_tags, node.terrain_preset) if ((is_elite and not is_disco_troupe) or allow_dual_override) else {}
	if not secondary.is_empty() and not (str(secondary["id"]) in used_ids):
		used_ids.append(str(secondary["id"]))

	var mechs: Array[String] = [str(primary["mechanic"])]
	if not secondary.is_empty():
		mechs.append(str(secondary["mechanic"]))
	elif is_disco_troupe and not ("summon" in mechs):
		mechs.append("summon")
	node.wave_mod["squad_id"] = pri_id
	node.wave_mod["squad_name"] = ("%s×%s" % [str(primary["name"]), str(secondary["name"])]) if not secondary.is_empty() else str(primary["name"])
	node.wave_mod["mechanic_tags"] = mechs
	node.wave_mod["squad_tip"] = str(primary["tip"])

	var fodder_arr := _resolve_ids(primary["fodder"] as Array, dr, act, col, node.time_of_day, allow_water)
	if fodder_arr.is_empty():
		fodder_arr = _resolve_ids(["basic", "cone"], dr, act, col, node.time_of_day, allow_water)
	var pri_core := _resolve_ids(primary["core"] as Array, dr, act, col, node.time_of_day, allow_water)
	if pri_core.is_empty():
		pri_core = fodder_arr
	if act == 1 and pri_core.size() > (2 if col <= 4 else 3):
		RunRngService.shuffle_array(pri_core, rng)
		pri_core.resize(2 if col <= 4 else 3)
	var sec_core := _resolve_ids(secondary["core"] as Array, dr, act, col, node.time_of_day, allow_water) if not secondary.is_empty() else ([] as Array[ZombieData])
	var ranked := ZombieSpawnRanks.uses_weighting(node)
	if ranked and is_elite:
		for item in pool:
			var zd := item as ZombieData
			if zd != null and zd.zombie_id in ZombotanyEncounters.ELITE_IDS:
				pri_core.append(zd)
	var core_ids: Array[String] = []
	for cz in pri_core:
		core_ids.append(cz.zombie_id)
	for cz in sec_core:
		core_ids.append(cz.zombie_id)
	var disrupt_all: Array[ZombieData] = []
	var guest_cands: Array[ZombieData] = []
	for item in pool:
		var zd := item as ZombieData
		if not _is_zombie_legal(zd, act, col, node.time_of_day, allow_water) or EndingBiomeRules.is_zombie_banned_on_preset(zd.zombie_id, node.terrain_preset):
			continue
		var hm := SquadPoolExtended.get_hard_mechanic(zd.zombie_id, HARD_MECHANIC_OF)
		if hm == "" or (hm in mechs):
			disrupt_all.append(zd)
			if not (zd.zombie_id in ["basic", "cone"]) and not (zd.zombie_id in core_ids):
				guest_cands.append(zd)
	var disrupt_pool: Array[ZombieData] = []
	if not guest_cands.is_empty():
		RunRngService.shuffle_array(guest_cands, rng)
		var g_cap := (0 if col <= 3 else (1 if col <= 5 else 2)) if act == 1 else 3
		for gi in range(mini(g_cap, guest_cands.size())):
			disrupt_pool.append(guest_cands[gi])
	else:
		disrupt_pool = disrupt_all
	if disrupt_pool.is_empty():
		disrupt_pool = fodder_arr

	var init_basics := 3 if act == 1 else 2
	for _bi in range(init_basics):
		node.spawn_entries.append({"id": "basic", "golden": false})
	var rem_total := maxi(20, total_budget - init_basics * 10)
	var cap_counts: Dictionary = {}
	var cap_fn := func(zid: String) -> int: return get_zombie_level_cap(zid, eff_act, is_elite, is_boss)
	var sig := _resolve_ids([(primary["core"] as Array)[0]], dr, act, col, node.time_of_day, allow_water)
	var quotas: Array = []
	if not sec_core.is_empty():
		quotas = [
			{"arr": pri_core, "b": int(round(float(rem_total) * (0.42 if act >= 2 else 0.40))), "sig": sig},
			{"arr": sec_core, "b": int(round(float(rem_total) * (0.28 if act >= 2 else 0.25))), "sig": _resolve_ids([(secondary["core"] as Array)[0]], dr, act, col, node.time_of_day, allow_water)},
			{"arr": fodder_arr, "b": int(round(float(rem_total) * (0.12 if act >= 2 else 0.20))), "sig": []},
			{"arr": disrupt_pool, "b": int(round(float(rem_total) * (0.18 if act >= 2 else 0.15))), "sig": []},
		]
	else:
		quotas = [
			{"arr": pri_core, "b": int(round(float(rem_total) * (0.65 if act >= 2 else 0.60))), "sig": sig},
			{"arr": fodder_arr, "b": int(round(float(rem_total) * (0.15 if act >= 2 else 0.25))), "sig": []},
			{"arr": disrupt_pool, "b": int(round(float(rem_total) * (0.20 if act >= 2 else 0.15))), "sig": []},
		]
	for q_v in quotas:
		var q := q_v as Dictionary
		var arr: Array = q["arr"]
		var rem := int(q["b"])
		for s_v in (q["sig"] as Array):
			var szd := s_v as ZombieData
			var scost := maxi(8, szd.threat_cost)
			if int(cap_counts.get(szd.zombie_id, 0)) < get_zombie_level_cap(szd.zombie_id, eff_act, is_elite, is_boss) and rem >= scost:
				node.spawn_entries.append({"id": szd.zombie_id, "golden": false})
				rem -= scost
				cap_counts[szd.zombie_id] = int(cap_counts.get(szd.zombie_id, 0)) + 1
		while rem >= 10 and not arr.is_empty():
			var picked := ZombieSpawnRanks.pick(arr, fodder_arr, rem, cap_counts, cap_fn, node, rng) if ranked else SquadPoolExtended.pick_affordable_under_cap(arr, rem, cap_counts, cap_fn, rng)
			if picked == null and not ranked:
				picked = SquadPoolExtended.pick_affordable_under_cap(fodder_arr, rem, cap_counts, cap_fn, rng)
			if picked != null:
				node.spawn_entries.append({"id": picked.zombie_id, "golden": false}); rem -= maxi(8, picked.threat_cost)
				cap_counts[picked.zombie_id] = int(cap_counts.get(picked.zombie_id, 0)) + 1
			elif rem >= 20:
				node.spawn_entries.append({"id": "cone", "golden": false}); rem -= 20
			else:
				node.spawn_entries.append({"id": "basic", "golden": false}); rem -= 10
	return true
