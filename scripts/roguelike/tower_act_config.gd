extends RefCounted
class_name TowerActConfig


const TOTAL_ACTS: = 3
const LAYERS_PER_ACT: = BalanceCurveService.LAYERS_PER_ACT

const ACTS: = {
	1: {
		"act": 1, "id": "act_1_frontyard", "short": "第I幕", "name": "第 I 幕 · 阳光前院", 
		"subtitle": "平衡阳光与火力，迎战前院首领", 
		"bg_path": "res://assets/backgrounds/lawn_day.jpg", "ambient_tint": Color(1.0, 1.0, 1.0, 1.0), 
		"accent_color": Color(0.42, 0.92, 0.36, 1.0), "hp_mult": 1.0, "speed_mult": 1.0, 
		"budget_mult": 1.0, "dmg_mult": 1.0, "boss_hp_mult": 2.0, "gold_mult": 1.0, "exp_mult": 1.0, 
		"presets": ["standard", "power_tiles", "sun_ruins", "lava_rift", "chinese_garden"], 
		"boss_id": "pansidong_queen", "boss_name": "盘丝蛛母", "boss_guard": "cone", "boss_escorts": ["pansidong_spiderling", "cone"], 
	}, 
	2: {
		"act": 2, "id": "act_2_frost_rift", "short": "第II幕", "name": "第 II 幕 · 泳池前院", 
		"subtitle": "水陆交锋来袭，善用睡莲与火力压制", 
		"bg_path": "res://assets/backgrounds/lawn_night.jpg", "ambient_tint": Color(0.95, 0.98, 1.0, 1.0), 
		"accent_color": Color(0.45, 0.86, 1.0, 1.0), "hp_mult": 1.32, "speed_mult": 1.08, 
		"budget_mult": 1.32, "dmg_mult": 1.65, "boss_hp_mult": 14.0, "gold_mult": 1.25, "exp_mult": 1.25, 
		"presets": ["standard", "lava_rift", "power_tiles", "pool_canal", "chinese_garden"], 
		"boss_id": "baiguling_banner", "boss_name": "白骨元帅", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "cone", "screendoor"], 
	}, 
	3: {
		"act": 3, "id": "act_3_eternal_night", "short": "第III幕", "name": "第 III 幕 · 永夜荒墓", 
		"subtitle": "永夜与墓阵交错，迎战终幕霸主", 
		"bg_path": "res://assets/backgrounds/lawn_night.jpg", "ambient_tint": Color(0.88, 0.9, 1.04, 1.0), 
		"accent_color": Color(0.84, 0.56, 1.0, 1.0), "hp_mult": 1.62, "speed_mult": 1.15, 
		"budget_mult": 1.55, "dmg_mult": 2.5, "boss_hp_mult": 3.0, "gold_mult": 1.5, "exp_mult": 1.55, 
		"presets": ["graves", "cursed_crypt", "lava_rift", "roof", "baiguling_ridge", "chinese_garden"], 
		"boss_id": "baiguling_lord", "boss_name": "白骨大将", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "baiguling_acolyte", "bucket"], 
	}, 
}

const BOSS_RELICS: = [
	{"id": "relic_sun_crown", "name": "日冕圣冠", "desc": "产阳+30%，初阳+60，余阳结转上限+50☀", "rarity": "legend", "accent": Color(1.0, 0.86, 0.24), "icon_path": "res://assets/items/relics/relic_sun_crown.png", "stat_mods": {"sun_efficiency": 0.3}, "sun_bonus": 60}, 
	{"id": "relic_overclock_core", "name": "超频晶核", "desc": "攻速+22%，伤害+12%", "rarity": "legend", "accent": Color(0.4, 0.92, 1.0), "icon_path": "res://assets/items/relics/relic_overclock_core.png", "stat_mods": {"attack_speed_pct": 0.22, "damage_pct": 0.12}}, 
	{"id": "relic_aegis_seed", "name": "圣盾古种", "desc": "生命+45%，生命上限+2并回复最多15♥，修复全部推车", "rarity": "legend", "accent": Color(0.45, 0.96, 0.52), "icon_path": "res://assets/items/relics/relic_aegis_seed.png", "stat_mods": {"plant_hp_pct": 0.45}, "max_lives_bonus": 2, "heal_cap": 15, "repair_all_mowers": true}, 
	{"id": "relic_crimson_fuse", "name": "赤焰引信", "desc": "伤害+24%，暴击+12%", "rarity": "legend", "accent": Color(1.0, 0.44, 0.28), "icon_path": "res://assets/items/relics/relic_crimson_fuse.png", "stat_mods": {"damage_pct": 0.24, "crit_chance": 0.12}}, 
	{"id": "relic_greed_chalice", "name": "贪婪金杯", "desc": "金币+80G，利息上限30G，每战金币+15%，脑收益+25", "rarity": "legend", "accent": Color(1.0, 0.78, 0.18), "icon_path": "res://assets/items/relics/relic_greed_chalice.png", "stat_mods": {"harvesting": 25.0}, "gold_bonus": 80}, 
	{"id": "relic_chrono_petal", "name": "时序花瓣", "desc": "攻速+12% / 伤害+12% / 生命+20%，首波准备时间+2.5s", "rarity": "legend", "accent": Color(0.84, 0.58, 1.0), "icon_path": "res://assets/items/relics/relic_chrono_petal.png", "stat_mods": {"attack_speed_pct": 0.12, "damage_pct": 0.12, "plant_hp_pct": 0.2}}, 
	{"id": "relic_botanical_belt", "name": "百草战术腰带", "desc": "卡槽上限+1(满槽转伤+15%)，初阳+50，赠1次免费基因铭文", "rarity": "legend", "accent": Color(0.42, 0.95, 0.62), "icon_path": "res://assets/items/relics/relic_botanical_belt.png", "slot_bonus": 1, "sun_bonus": 50, "free_inscriptions": 1, "slot_overflow_dmg": 0.15}, 
	{"id": "relic_butter_crown", "name": "黄油霜冠", "desc": "控制流：定身+18% / 受控易伤+35% / 碎冰+95", "rarity": "legend", "accent": Color(0.42, 0.9, 1.0), "icon_path": "res://assets/items/relics/relic_butter_crown.png", "stat_mods": {"crit_chance": 0.08}}, 
	{"id": "relic_ash_core", "name": "涅槃灰烬核", "desc": "灰烬流：CD-28% / 击杀+16☀ / 50%余震", "rarity": "legend", "accent": Color(1.0, 0.45, 0.22), "icon_path": "res://assets/items/relics/relic_ash_core.png", "stat_mods": {"damage_pct": 0.12}}, 
	{"id": "relic_bastion_heart", "name": "不朽铁壁心", "desc": "堡垒流：防御株反伤+1.20%最大生命 / 承伤18%最大生命（至少220）震退回血10%", "rarity": "legend", "accent": Color(0.95, 0.74, 0.28), "icon_path": "res://assets/items/relics/relic_bastion_heart.png", "stat_mods": {"plant_hp_pct": 0.25}},
	{"id": "relic_barrage_storm", "name": "狂风弹幕枢", "desc": "弹幕流：攻速+15% / 齐射+25% / 暴击弹射50%", "rarity": "legend", "accent": Color(0.5, 0.98, 0.44), "icon_path": "res://assets/items/relics/relic_barrage_storm.png", "stat_mods": {"attack_speed_pct": 0.15}}, 
	{"id": "relic_mycelium_heart", "name": "菌脉之心", "desc": "菌潮流：铺场+1.8%/株速（壳与载体各半株） / 斩杀+8% / 菌菇阵亡35%孢子炸100伤", "rarity": "legend", "accent": Color(0.76, 0.5, 1.0), "icon_path": "res://assets/items/generated/mycelium_network.png", "stat_mods": {}},
	{"id": "relic_star_emblem", "name": "星轨圣徽", "desc": "暴击+12% / 攻速+16% / 齐射+16% / 暴击弹射45%", "rarity": "legend", "accent": Color(1.0, 0.88, 0.3), "icon_path": "res://assets/items/relics/relic_star_emblem.png", "stat_mods": {"crit_chance": 0.12, "attack_speed_pct": 0.16}}, 
	{"id": "relic_sun_vault", "name": "曜阳圣库", "desc": "阳能核心：产阳+24% / 每100☀伤+8% / 每累100阳天罚95", "rarity": "legend", "accent": Color(1.0, 0.76, 0.18), "icon_path": "res://assets/items/relics/relic_sun_vault.png", "stat_mods": {"sun_efficiency": 0.24}, "sun_bonus": 50}, 
	{"id": "relic_burn_bridges", "name": "破釜沉舟", "category": "drawback", "desc": "伤害+34% / 攻速+15% ｜ 代价：永久拆2/4行推车（跨幕不修）", "rarity": "legend", "accent": Color(1.0, 0.36, 0.24), "icon_path": "res://assets/items/relics/relic_burn_bridges.png", "stat_mods": {"damage_pct": 0.34, "attack_speed_pct": 0.15}, "remove_mower_rows": [1, 3]}, 
	{"id": "relic_overfertilize", "name": "过度施肥", "category": "drawback", "desc": "伤害+32% / 产阳+30% ｜ 代价：休整营禁回血与修车", "rarity": "legend", "accent": Color(0.68, 0.96, 0.28), "icon_path": "res://assets/items/relics/relic_overfertilize.png", "stat_mods": {"damage_pct": 0.32, "sun_efficiency": 0.3}, "rest_heal_disabled": true}, 
	{"id": "relic_eternal_night", "name": "永夜怀表", "category": "drawback", "desc": "全卡CD-25% / 初阳+100 ｜ 代价：永久黑夜无天阳且生命-15%(禁天阳大脑改涨价25%且命上限-1)", "rarity": "legend", "accent": Color(0.64, 0.5, 1.0), "icon_path": "res://assets/items/relics/relic_eternal_night.png", "stat_mods": {"plant_hp_pct": -0.15}, "sun_bonus": 100, "forced_night": true}, 
]


static func get_act(act_index: int) -> Dictionary:
	var base_idx: = clampi(act_index, 1, TOTAL_ACTS)
	var out: = (ACTS[base_idx] as Dictionary).duplicate(true)
	out["gold_mult"] = BalanceCurveService.get_act_gold_mult(base_idx)
	out["exp_mult"] = BalanceCurveService.get_act_exp_mult(base_idx)
	return EndingRouteService.resolve_act_override(act_index, out)


static func get_boss_relic(relic_id: String) -> Dictionary:
	for r in BOSS_RELICS:
		if str((r as Dictionary).get("id", "")) == relic_id:
			return (r as Dictionary).duplicate(true)
	return BossRelicChoiceService.find_extra(relic_id)


static func roll_boss_relic_choices(owned_relics: Array, count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	var rd: Node = loop.root.get_node_or_null("RunData") if loop != null else null
	var relic_rng: RandomNumberGenerator = rng if rng != null else RunRngService.next_for_run(rd, "boss_relic")
	return BossRelicChoiceService.roll(BossRelicChoiceService.all_relics(BOSS_RELICS), owned_relics, count, relic_rng, rd)


static func apply_boss_relic(run_data: Node, relic_id: String) -> Dictionary:
	var relic: = get_boss_relic(relic_id)
	if run_data == null or relic.is_empty():
		return {}
	var owned: Array = run_data.get("boss_relics")
	if not (relic_id in owned):
		owned.append(relic_id)
	var mods: Dictionary = relic.get("stat_mods", {})
	if not mods.is_empty() and run_data.has_method("apply_stat_deltas"):
		run_data.call("apply_stat_deltas", mods)
	var g_bonus: = int(relic.get("gold_bonus", 0))
	if g_bonus > 0 and run_data.has_method("add_gold"):
		run_data.call("add_gold", g_bonus)
	var sun_b: = int(relic.get("sun_bonus", 0))
	if sun_b > 0:
		run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + sun_b)
	var heal_b: = int(relic.get("heal_lives", 0))
	if heal_b > 0 and run_data.has_method("heal_run_lives"):
		run_data.call("heal_run_lives", heal_b)
	var slot_b: = int(relic.get("slot_bonus", 0))
	var slot_gained: = 0
	if slot_b > 0 and run_data.has_method("add_card_slots"):
		slot_gained = int(run_data.call("add_card_slots", slot_b))
	ItemRelicBonusHelper.apply_extra_boss_relic_effects(run_data, relic, slot_gained)
	BossRelicChoiceService.apply_extra_flags(run_data, relic)
	if relic.has("remove_mower_rows"):
		RunModifierHelper.add_removed_mower_rows(run_data, relic["remove_mower_rows"] as Array)
	if bool(relic.get("rest_heal_disabled", false)):
		RunModifierHelper.set_mod(run_data, "rest_heal_disabled", true)
	if bool(relic.get("forced_night", false)):
		if BrainTraitService.is_sky_sun_disabled(run_data):
			RunModifierHelper.set_mod(run_data, "shop_price_mult", RunModifierHelper.get_shop_price_mult(run_data) * 1.25)
			RunModifierHelper.add_max_lives_penalty(run_data, 1)
		else:
			RunModifierHelper.set_mod(run_data, "forced_night", true)
	if run_data.has_method("record_buff_acquired"):
		run_data.call("record_buff_acquired", str(relic["name"]), str(relic["desc"]), "relic")
	return relic


static func pick_node_time_of_day(act_index: int, lv: int, ntype: int, rng: RandomNumberGenerator) -> String:
	if bool(get_act(act_index).get("forced_night", false)):
		return "night"
	var r: = rng.randf()
	if act_index >= 3:
		return "night" if (ntype == MapNode.NodeType.BOSS or lv >= 3 or r < 0.72) else "dusk"
	if act_index == 2:
		if ntype == MapNode.NodeType.BOSS: return "dusk" if r < 0.55 else "night"
		return "day" if r < 0.45 else ("dusk" if r < 0.8 else "night")
	if ntype == MapNode.NodeType.BOSS: return "dusk" if r < 0.6 else "night"
	if lv <= 3: return "day" if r < 0.85 else "dusk"
	return "day" if r < 0.55 else ("dusk" if r < 0.82 else "night")


static func pick_node_terrain_preset(act_index: int, _lv: int, ntype: int, time_of_day: String, rng: RandomNumberGenerator) -> String:
	var act: = get_act(act_index)
	var pool: Array = (act.get("presets", ["standard", "power_tiles"]) as Array).duplicate()
	if act.has("ending_route_id"):
		return str(pool[rng.randi() % pool.size()])
	if act_index == 1 and ntype != MapNode.NodeType.BOSS and _lv < 7:
		pool = ["standard", "power_tiles", "sun_ruins"] if _lv <= 3 else ["standard", "power_tiles", "sun_ruins", "lava_rift"]
	elif act_index == 1 and ntype == MapNode.NodeType.BOSS:
		pool = ["power_tiles", "sun_ruins", "lava_rift"]
	elif act_index == 2 and ntype == MapNode.NodeType.BOSS:
		pool = ["power_tiles", "lava_rift", "pool_canal"]
	elif act_index >= 3 and time_of_day == "night":
		pool = ["graves", "cursed_crypt", "lava_rift", "roof", "baiguling_ridge", "chinese_garden"]
	return str(pool[rng.randi() % pool.size()])


static func pick_node_hazard(act_index: int, lv: int, ntype: int, terrain_preset: String, time_of_day: String, rng: RandomNumberGenerator, difficulty_id: String = "normal", season_index: int = -1) -> Dictionary:
	return WeatherCatalog.build_node_weather_plan(act_index, lv, ntype, terrain_preset, time_of_day, rng, difficulty_id, season_index)


static func filter_act_zombie_pool(raw_pool: Array, act_index: int, col: int, time_of_day: String, allow_water: bool = false) -> Array:
	var out: Array = []
	for item in raw_pool:
		var zd: = item as ZombieData
		if zd == null or not ZombieNaturalPool.allows(zd.zombie_id) or zd.zombie_id in SquadPoolExtended.BOSS_ONLY_IDS: continue
		if CombatPoolHelper.is_demoted_elite(zd.zombie_id) and not CombatPoolHelper.is_demoted_elite_legal(zd.zombie_id, act_index, col): continue
		if not allow_water and RowSpawnSelector.resolve_zombie_affinity(zd) == "water": continue
		if act_index == 1 and col <= 1 and not (zd.zombie_id in ["basic", "cone", "bucket"] or zd.zombie_id in SquadPoolExtended.EARLY_SCOUT_IDS): continue
		if act_index == 1 and col == 2 and not (zd.zombie_id in SquadPoolExtended.ACT1_COL2_ALLOW_IDS): continue
		if act_index == 1 and col <= 3 and (zd.zombie_id in ["football", "jackinthebox", "zomboni", "dancing", "disco_dancing", "gargantuar", "baiguling_lord", "catapult", "balloon", "digger", "ladder", "pogo", "garden_lantern", "garden_face_changer", "garden_taiji", "mirror_magician", "fog_sprayer", "lightning_rod", "cleanser_monk", "pot_mover"]): continue
		if act_index == 1 and col <= 6 and (zd.zombie_id in ["newspaper", "football", "jackinthebox", "fog_sprayer", "lightning_rod", "cleanser_monk", "pot_mover"]): continue
		if act_index == 1 and zd.zombie_id in ["frost_bucket", "zomboni", "backup_dancer", "disco_backup_dancer", "disco_dancing", "gargantuar", "baiguling_lord", "catapult", "bobsled", "pansidong_cocoon", "pansidong_guard", "pansidong_shaman", "baiguling_banner"]: continue
		if act_index == 1 and col <= 2 and zd.zombie_id in ["dolphin_rider"]: continue
		if act_index == 2 and col <= 3 and zd.zombie_id in ["gargantuar", "disco_dancing", "baiguling_lord"]: continue
		if act_index <= 2 and zd.zombie_id == "giga_gargantuar": continue
		if act_index == 2 and col <= 2 and zd.zombie_id == "catapult": continue
		if act_index <= 2 and zd.zombie_id == "night_sprinter" and time_of_day != "night": continue
		out.append(zd)
	return out if not out.is_empty() else raw_pool


static func capture_defeat_context(run_data: Node) -> Dictionary:
	if run_data == null:
		return {}
	var act_idx: = int(run_data.get("current_act"))
	var act: = get_act(act_idx)
	var pending: MapNode = run_data.call("get_pending_map_node") if run_data.has_method("get_pending_map_node") else null
	var cur: MapNode = run_data.call("get_current_map_node") if run_data.has_method("get_current_map_node") else null
	var node: = pending if pending != null else cur
	var hz: Dictionary = run_data.get("next_env_hazard") if run_data.get("next_env_hazard") is Dictionary else {}
	var mod: Dictionary = run_data.get("next_wave_mod") if run_data.get("next_wave_mod") is Dictionary else {}
	return {
		"act_index": act_idx, "act_name": str(act["name"]), 
		"global_floor": EndingRouteService.get_global_floor(act_idx, pending.col) if (pending != null and pending.col > 0) else (int(run_data.call("get_global_floor")) if run_data.has_method("get_global_floor") else int(run_data.get("current_wave"))), 
		"total_floors": int(run_data.call("get_total_floors")) if run_data.has_method("get_total_floors") else int(run_data.get("max_waves")), 
		"node_name": node.node_name if node != null else ("第 %d 波" % int(run_data.get("current_wave"))), 
		"node_type_name": node.get_type_name() if node != null else "常规战", 
		"hazard_name": str(hz.get("name", "晴朗草坪")), "mod_name": str(mod.get("name", "常规")), 
	}


static func compute_run_rating(run_data: Node, victory: bool) -> Dictionary:
	var floor_now: = int(run_data.call("get_global_floor")) if (run_data and run_data.has_method("get_global_floor")) else 1
	var relics_n: = (run_data.get("boss_relics") as Array).size() if run_data and run_data.get("boss_relics") is Array else 0
	var score: = floor_now * 14 + relics_n * 35 + int(run_data.get("player_level")) * 12 + mini(120, int(run_data.get("total_zombies_killed")) / 2)
	if victory:
		score += 120 + int(run_data.get("run_lives")) * 25 + int(EndingRouteService.resolve_victory_ending(run_data).get("score_bonus", 0))
	if score >= 520: return {"grade": "S+", "label": "传奇统帅", "color": Color(1.0, 0.84, 0.22)}
	if score >= 380: return {"grade": "S", "label": "卓越指挥", "color": Color(1.0, 0.9, 0.34)}
	if score >= 250: return {"grade": "A", "label": "稳健防线", "color": Color(0.45, 0.94, 0.68)}
	if score >= 140: return {"grade": "B", "label": "砥砺前行", "color": Color(0.55, 0.82, 1.0)}
	return {"grade": "C", "label": "初探迷雾", "color": Color(0.86, 0.72, 0.56)}


static func build_defeat_tips(run_data: Node) -> Array[String]:
	var tips: Array[String] = []
	if run_data == null: return tips
	var deck: Array = run_data.get("deck") as Array if run_data.get("deck") is Array else []
	var has_ctrl: = false; var max_tier: = 1
	for s in deck:
		var pid: = str((s as Dictionary).get("plant_id", ""))
		max_tier = maxi(max_tier, int((s as Dictionary).get("star", 1)))
		if pid in ["snow_pea", "ice_shroom", "wallnut", "cherry_bomb", "jalapeno"]:
			has_ctrl = true
	if not has_ctrl: tips.append("建议补入寒冰、坚果或樱桃炸弹等控场/急救卡")
	if max_tier < 2 and deck.size() >= 3: tips.append("主力植物阶数偏低，可集中购同名卡升至 2–3 阶")
	if int(run_data.get("gold")) >= 100: tips.append("余金较多，高危节点前及时转换为战力或修车")
	if tips.is_empty(): tips.append("路线优先串联商店与休整节点，针对环境选对策卡")
	return tips


static func finalize_battle_settlement(rd: Node, lives: int, rem_sun: int, last_stand: bool = false) -> bool:
	var has_map: = not (rd.get("current_map") as Dictionary).is_empty()
	var act_idx: = int(rd.get("current_act"))
	var act_cfg: = get_act(act_idx)
	var cur_w: = int(rd.get("current_wave"))
	var w_mod: Dictionary = rd.get("next_wave_mod")
	var e_haz: Dictionary = rd.get("next_env_hazard")
	var start_l: = int(rd.get("wave_start_lives"))
	var mow_u: = int(rd.get("wave_mowers_used"))
	var harvest: = float(StatPipeline.get_total_stats()["harvesting"])
	var pending: MapNode = rd.call("get_pending_map_node")
	var pending_col: = pending.col if pending != null else 0
	var is_boss_n: = pending != null and pending.is_act_boss();var early: = pending != null and pending.is_early_boss()
	var is_elite_n: = pending != null and (pending.node_type == MapNode.NodeType.ELITE or early)
	var settle: = BrainExpService.settle_wave(cur_w, w_mod, e_haz, lives, start_l, harvest, mow_u, is_boss_n, is_elite_n)
	var hp_rew: = CombatPoolHelper.get_hard_pool_reward_mult(w_mod)
	var exp_m: = float(DifficultyConfig.get_tier(str(rd.get("difficulty_id")))["exp_mult"]) * (float(act_cfg["exp_mult"]) if has_map else 1.0) * EndingRouteService.get_battle_exp_mult(rd) * hp_rew
	var stand_mult: float = LastStandService.REWARD_MULT if last_stand else 1.0
	var coronation: = BossCurseService.settle_coronation_on_boss_win(rd) if is_boss_n else {}
	var night_mult: float = 1.15 if pending != null and pending.is_combat_node() and RunTimeService.uses_mainline_clock(rd) and RunTimeEncounter.time_of_arrival(rd) == "night" else 1.0
	exp_m *= stand_mult * night_mult * (1.0 + float(coronation.get("exp_mult_bonus", 0.0)))
	if not is_equal_approx(exp_m, 1.0): settle["total_exp"] = int(round(float(settle["total_exp"]) * exp_m))
	if bool(coronation.get("active", false)): settle["coronation"] = coronation
	ChallengePactService.on_battle_won(rd, pending, settle)
	var f12_cores: Array = BuildArchetypeService.detect_archetype(rd).get("core_items", [])
	if is_boss_n and act_idx == 1 and not f12_cores.is_empty() and f12_cores.all(func(cid: Variant) -> bool: return not (str(cid) in (rd.get("owned_items") as Array))):
		RunModifierHelper.set_mod(rd, "f12_core_item_guaranteed", true); settle["f12_core_guaranteed"] = true
	settle["exp_result"] = rd.call("add_brain_cells", int(settle["total_exp"]))
	var gold_pw: = pending_col if (has_map and pending_col > 0) else cur_w
	var gold_mod:=w_mod.duplicate(true)
	if early: gold_mod["id"]="elite"
	var g_set: = EconomyService.settle_wave_gold(cur_w, gold_mod, e_haz, lives, start_l, mow_u, rem_sun, int(rd.get("gold")), str(rd.get("difficulty_id")), int(rd.get("wave_yeti_gold")), gold_pw)
	EconomyService.apply_battle_grade_side_effects(rd, str(g_set.get("grade", "B")))
	VitalityItemEffects.on_battle_victory(rd, str(g_set.get("grade", "B")))
	lives = int(rd.get("run_lives"))
	var g_mult: = (float(act_cfg["gold_mult"]) if has_map else 1.0) * ItemRelicBonusHelper.get_battle_gold_mult(rd, is_elite_n) * BiomeEnvCatalog.get_battle_gold_mult(w_mod) * hp_rew
	EconomyService.apply_settlement_gold_mult(g_set, g_mult * stand_mult * (1.5 if early and (pending.col == EarlyBossCatalog.MID_COL or pending.col == 8) else 1.0))
	rd.call("add_gold", int(g_set["total_gold"]))
	var tax_g: = PowerCurseItemEffects.apply_tax_after_wave(rd)
	if tax_g > 0: settle["curse_tax_gold"] = tax_g
	var fert_res: = ItemRelicBonusHelper.try_golden_fertilizer_exp(rd)
	if not fert_res.is_empty(): settle["golden_fertilizer"] = fert_res
	settle["gold_settlement"] = g_set
	var last_bm: = BattleMetricsService.get_last_metrics()
	if not last_bm.is_empty(): settle["battle_metrics"] = last_bm
	settle["act_index"] = act_idx;settle["act_name"] = str(act_cfg["name"])
	settle["node_name"] = pending.node_name if pending != null else ("第 %d 波" % cur_w)
	settle["node_type"] = int(pending.node_type) if pending != null else 0
	settle["overlay_dismissed"] = false;settle["lives_left"] = lives;settle["mowers_used"] = mow_u
	if early: EarlyBossRewards.grant(rd,pending,settle,lives,start_l,mow_u)
	WaterparkRewardService.grant(rd,pending,settle)
	rd.call("complete_pending_node")
	settle["global_floor"] = int(rd.call("get_global_floor"))
	settle["total_floors"] = int(rd.call("get_total_floors"))
	var end_note: = EndingRouteService.on_battle_settled(rd, is_elite_n)
	if end_note != "": settle["ending_bonus_note"] = end_note
	EndingRouteService.sync_max_acts(rd)
	var boss_done: = bool(rd.call("is_boss_completed")); if boss_done: RunMetaHelper.record_act_boss_outcome(rd, act_idx, "killed", str(act_cfg.get("boss_name", "")), RunMetaHelper.get_act_boss_id(rd))
	var is_final_win: = (boss_done and act_idx >= int(rd.get("max_acts"))) or ((rd.get("current_map") as Dictionary).is_empty() and cur_w >= int(rd.get("max_waves")))
	if boss_done and not is_final_win:
		rd.set("act_boss_pending_advance", true)
		settle["act_boss_cleared"] = true
		settle["next_act_name"] = "异界罗盘抉择" if EndingRouteService.needs_act_choice(act_idx, rd) else str(get_act(act_idx + 1)["name"])
	else:
		rd.set("act_boss_pending_advance", false)
		settle["act_boss_cleared"] = false
		if not is_final_win and act_idx == 1 and pending_col >= 2 and str(rd.get("selected_brain_id")) != "" and RunModifierHelper.get_specialty_id(rd) == "":
			RunModifierHelper.set_specialty_pending(rd, true)
	if is_final_win:
		var cleared: Array = rd.get("cleared_acts")
		if not (act_idx in cleared): cleared.append(act_idx)
	RunTelemetryService.record(rd, "settlement", settle)
	rd.set("last_wave_settlement", settle)
	return is_final_win
