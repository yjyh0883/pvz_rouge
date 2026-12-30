extends RefCounted
class_name StatPipeline



const STAT_KEYS: = [
	"damage_pct", 
	"attack_speed_pct", 
	"crit_chance", 
	"plant_hp_pct", 
	"sun_efficiency", 
	"harvesting", 
]

const STAT_NAMES: = {
	"damage_pct": "伤害加成", 
	"attack_speed_pct": "攻速加成", 
	"crit_chance": "暴击率", 
	"plant_hp_pct": "植物生命", 
	"sun_efficiency": "阳光效率", 
	"harvesting": "脑细胞收益", 
}

const TAG_NAMES: = {
	"shooter": "射手", 
	"producer": "产阳", 
	"defender": "防御", 
	"frost": "寒冰", 
	"bomber": "爆破", 
	"aquatic": "水生", 
	"carrier": "承载", 
	"support": "生态", 
	"homing": "追踪", 
	"mushroom": "菌菇", 
	"hardy": "耐候", 
	"heavy_ordnance": "重装", 
}

const STAR_MULT: = PlantGrowthService.TIER_MULT
const STAR_CD_MULT: = PlantGrowthService.TIER_CD_MULT
const STAR_COLORS: = PlantGrowthService.TIER_COLORS
const MISER_SOLAR_DAMAGE_CAP: = 1.9
const INC_DAMAGE_SOFT_CAP: float = 1.50
const INC_DAMAGE_SOFT_SPAN: float = 1.50


static func apply_damage_soft_cap(raw_inc: float) -> float:
	if raw_inc <= INC_DAMAGE_SOFT_CAP:
		return maxf(-0.5, raw_inc)
	var excess: float = raw_inc - INC_DAMAGE_SOFT_CAP
	return INC_DAMAGE_SOFT_CAP + excess / (1.0 + excess / INC_DAMAGE_SOFT_SPAN)


static func compute_additive_damage_mult(base_inc: float, terrain_mult: float, live_mult: float, brain_mult: float, ending_mult: float, is_miser: bool = false) -> float:
	var live_brain_inc: float = (live_mult - 1.0) + (brain_mult - 1.0)
	if is_miser:
		live_brain_inc = minf(MISER_SOLAR_DAMAGE_CAP - 1.0, live_brain_inc)
	var total_inc: float = base_inc + (terrain_mult - 1.0) + live_brain_inc + (ending_mult - 1.0)
	return maxf(0.25, 1.0 + apply_damage_soft_cap(total_inc))


static func get_star_color(star: int) -> Color:
	return PlantGrowthService.get_tier_color(star)


static func get_star_text(star: int) -> String:
	return PlantGrowthService.format_tier_text(star)


static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func get_tag_counts(deck: Array, owned_items: Array = []) -> Dictionary:
	var counts: Dictionary = {}
	var dr: = _get_data_registry()
	if dr == null:
		return counts
	var seen_plants: Dictionary = {}
	for i in range(deck.size()):
		var slot: Dictionary = deck[i]
		var raw_pid: = str(slot.get("plant_id", ""))
		if raw_pid == "":
			continue
		if raw_pid == "imitater":
			var target_id: = PlantGrowthService.get_imitater_target_id(deck, i)
			var tpd: = dr.call("get_plant", target_id) as PlantData
			if tpd != null:
				for t in tpd.tags:
					counts[t] = int(counts.get(t, 0)) + 1
			continue
		if seen_plants.has(raw_pid):
			continue
		seen_plants[raw_pid] = true
		var pd: = dr.call("get_plant", raw_pid) as PlantData
		if pd == null:
			continue
		for t in pd.tags:
			counts[t] = int(counts.get(t, 0)) + (2 if t in ["carrier", "support"] and UtilityGrowthHelper.is_utility_plant(raw_pid) and int(slot.get("star", 1)) >= 3 else 1)

	var plant_tags: Dictionary = counts.duplicate()
	if BrainTraitService.get_active_brain_id() == "warlord":
		counts.erase("producer")
		plant_tags.erase("producer")
	var seen_items: Dictionary = {}
	for item_v in owned_items:
		var iid: = str(item_v)
		if iid == "" or seen_items.has(iid):
			continue
		seen_items[iid] = true
		var it: = dr.call("get_item", iid) as ItemData
		if it == null:
			continue
		for st in it.synergy_tags:
			if st == "heavy_ordnance" or int(plant_tags.get(st, 0)) >= 1:
				counts[st] = int(counts.get(st, 0)) + 1
	return counts


static func get_tag_synergy_bonuses(deck: Array, owned_items: Array = []) -> Dictionary:
	var counts: = get_tag_counts(deck, owned_items)
	var bonuses: Dictionary = {}
	var active_labels: Array[String] = []

	var shooter_n: = int(counts.get("shooter", 0))
	if shooter_n >= 2:
		var spd: = 0.4 if shooter_n >= 5 else (0.24 if shooter_n >= 3 else 0.12)
		bonuses["attack_speed_pct"] = float(bonuses.get("attack_speed_pct", 0.0)) + spd
		if shooter_n >= 5:
			bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.12
		active_labels.append("射手(%d): 攻速+%d%%%s%s" % [shooter_n, int(round(spd * 100.0)), " 伤+12%" if shooter_n >= 5 else "", " +齐射/弹射" if shooter_n >= 3 else ""])

	var prod_n: = int(counts.get("producer", 0))
	if prod_n >= 2:
		var eff: = 0.35 if prod_n >= 3 else 0.18
		var harv: = 14.0 if prod_n >= 3 else 6.0
		bonuses["sun_efficiency"] = float(bonuses.get("sun_efficiency", 0.0)) + eff
		bonuses["harvesting"] = float(bonuses.get("harvesting", 0.0)) + harv
		active_labels.append("产阳(%d): 阳光+%d%% 脑+%d%s" % [prod_n, int(round(eff * 100.0)), int(harv), " +阳能光束" if prod_n >= 3 else " +存阳增伤"])

	var def_n: = int(counts.get("defender", 0))
	if def_n >= 2:
		var hp: = 0.48 if def_n >= 3 else 0.25
		bonuses["plant_hp_pct"] = float(bonuses.get("plant_hp_pct", 0.0)) + hp
		if def_n >= 3:
			bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.1
		active_labels.append("防御(%d): 生命+%d%%%s +反伤%s" % [def_n, int(round(hp * 100.0)), " 伤+10%" if def_n >= 3 else "", "/震荡" if def_n >= 3 else ""])

	var frost_n: = int(counts.get("frost", 0))
	if frost_n >= 2:
		var fdmg: = 0.38 if frost_n >= 3 else 0.2
		bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + fdmg
		if frost_n >= 3:
			bonuses["attack_speed_pct"] = float(bonuses.get("attack_speed_pct", 0.0)) + 0.12
		active_labels.append("寒冰(%d): 伤+%d%%%s +黄油%s" % [frost_n, int(round(fdmg * 100.0)), " 速+12%" if frost_n >= 3 else "", "/碎冰" if frost_n >= 3 else ""])

	var bomb_n: = int(counts.get("bomber", 0))
	if bomb_n >= 2:
		var crit_b: = 0.28 if bomb_n >= 3 else 0.15
		bonuses["crit_chance"] = float(bonuses.get("crit_chance", 0.0)) + crit_b
		if bomb_n >= 3:
			bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.18
		active_labels.append("爆破(%d): 暴+%d%%%s +灰烬循环" % [bomb_n, int(round(crit_b * 100.0)), " 伤+18%" if bomb_n >= 3 else ""])

	ExtendedSynergyHelper.append_bonuses(counts, bonuses, active_labels)
	return {"bonuses": bonuses, "labels": active_labels}


static func _get_run_data() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("RunData") if loop else null


static func get_total_stats() -> Dictionary:
	if IZombieMode.is_active():
		return {"damage_pct": 0.0, "attack_speed_pct": 0.0, "crit_chance": 0.0, "plant_hp_pct": 0.0, "sun_efficiency": 0.0, "harvesting": 0.0}
	var rd: = _get_run_data()
	var raw: Dictionary = rd.get("stats").duplicate() if rd and rd.get("stats") != null else {}
	var syn_deck: Array = (rd.call("get_battle_deck") if rd and rd.has_method("get_battle_deck") else (rd.get("deck") if rd and rd.get("deck") != null else []))
	var syn_items: Array = rd.get("owned_items") if rd and rd.get("owned_items") != null else []
	var syn: Dictionary = get_tag_synergy_bonuses(syn_deck, syn_items).get("bonuses", {})
	for k in syn:
		raw[k] = float(raw.get(k, 0.0)) + float(syn[k])
	var brain_lv: int = int(rd.get("player_level")) if rd else 1
	var lv_bonuses: Dictionary = BrainExpService.get_level_stat_bonuses(brain_lv)
	for k in lv_bonuses:
		raw[k] = float(raw.get(k, 0.0)) + float(lv_bonuses[k])
	var trait_bonuses: Dictionary = BrainLevelTraitService.get_stat_bonuses(rd)
	for k in trait_bonuses:
		raw[k] = float(raw.get(k, 0.0)) + float(trait_bonuses[k])

	var wt_live: = WeatherTrinketHelper.get_live_stat_bonuses(rd)
	var pc_live: = PowerCurseItemEffects.get_stat_bonuses(rd)
	var tr_live: Dictionary = TriggerItemEffects.get_live_stat_bonuses(rd)
	raw["damage_pct"] = float(raw.get("damage_pct", 0.0)) + float(wt_live["damage_pct"]) + float(pc_live["damage_pct"]) + float(tr_live["damage_pct"]) + VitalityCombatEffects.get_battle_dmg_bonus(rd)
	raw["attack_speed_pct"] = float(raw.get("attack_speed_pct", 0.0)) + float(wt_live["attack_speed_pct"]) + float(pc_live["attack_speed_pct"]) + float(tr_live["attack_speed_pct"]) + DlcItemEffects.get_lucky_dice_speed_bonus(rd) + VitalityCombatEffects.get_battle_speed_bonus(rd)
	raw["plant_hp_pct"] = float(raw.get("plant_hp_pct", 0.0)) + float(pc_live["plant_hp_pct"])

	var crit_raw: = float(raw.get("crit_chance", 0.0)) + float(tr_live["crit_chance"]) + BrainTraitService.get_live_crit_bonus(rd) + DlcItemEffects.get_spore_bell_crit_bonus(rd)
	if LastStandService.is_battle_active(rd):
		raw["damage_pct"] = (1.0 + float(raw.get("damage_pct", 0.0))) * LastStandService.DAMAGE_MULT - 1.0
		crit_raw += LastStandService.CRIT_BONUS
	var loop: = Engine.get_main_loop() as SceneTree
	var env: = loop.get_first_node_in_group("environment_controller") if loop else null
	if env != null and env.has_method("has_tailwind_crit") and bool(env.call("has_tailwind_crit")):
		crit_raw += 0.12
	if env != null and env.has_method("has_tailwind_speed") and bool(env.call("has_tailwind_speed")):
		raw["attack_speed_pct"] = float(raw.get("attack_speed_pct", 0.0)) + 0.12
	var crit_cap: = maxf(BrainTraitService.get_crit_cap(rd), PowerCurseItemEffects.get_crit_cap(rd))
	return {
		"damage_pct": clampf(float(raw.get("damage_pct", 0.0)), -0.5, 5.0), 
		"attack_speed_pct": clampf(float(raw.get("attack_speed_pct", 0.0)), -0.4, 2.0), 
		"crit_chance": clampf(crit_raw, 0.0, crit_cap), 
		"crit_chance_raw": crit_raw, 
		"plant_hp_pct": clampf(float(raw.get("plant_hp_pct", 0.0)), -0.4, 4.0), 
		"sun_efficiency": clampf(float(raw.get("sun_efficiency", 0.0)), -0.5, 2.0), 
		"harvesting": clampf(float(raw.get("harvesting", 0.0)), 0.0, 200.0), 
	}


static func _has_flood_lily_support(rd: Node) -> bool:
	var current: MapNode = rd.call("get_current_map_node") as MapNode if rd != null and rd.has_method("get_current_map_node") else null
	var pending: MapNode = rd.call("get_pending_map_node") as MapNode if rd != null and rd.has_method("get_pending_map_node") else null
	var active: MapNode = pending if pending != null else current
	return active != null and FloodTerrainService.is_flood_preset(active.terrain_preset)


static func get_plant_stat(pd: PlantData, stat: String, star: int = 1, terrain: int = 0, exp: int = 0) -> float:
	if pd == null:
		return 0.0
	if IZombieMode.is_active():
		var raw_v: Variant = pd.get(stat)
		return float(raw_v) if (raw_v is int or raw_v is float) else 0.0
	var s: = clampi(star, 1, PlantGrowthService.MAX_TIER)
	var totals: = get_total_stats()
	var tier_m: float = PlantGrowthService.get_tier_stat_mult(s, exp, pd.plant_id)

	match stat:
		"attack_damage", "explosion_damage":
			var base: = float(pd.get(stat))
			var live_m: = BuildCombatEngine.get_live_damage_mult(null)
			var brain_m: = BrainTraitService.get_global_damage_mult(null)
			var add_m: float = compute_additive_damage_mult(float(totals["damage_pct"]), TerrainRule.get_plant_damage_mult(terrain), live_m, brain_m, EndingRouteCatalog.get_plant_damage_mult(pd, _get_run_data()), BrainTraitService.get_active_brain_id() == "miser")
			return maxf(1.0, base * add_m * tier_m)
		"attack_cooldown":
			var base_cd: = float(pd.attack_cooldown)
			if base_cd <= 0.0:
				return 0.0
			var spd_inc: float = float(totals["attack_speed_pct"]) + (TerrainRule.get_plant_speed_mult(terrain) - 1.0) + (BuildCombatEngine.get_live_attack_speed_mult(null) - 1.0) + (BrainTraitService.get_global_speed_mult(null) - 1.0)
			var spd_factor: float = clampf(1.0 + spd_inc, 0.5, 3.0)
			var cd_m: float = float(PlantGrowthService.TIER_ATK_CD_MULT.get(s, 1.0))
			return clampf(base_cd * cd_m / spd_factor, 0.32, 60.0)
		"max_health":
			var hp_mult: = (1.0 + float(totals["plant_hp_pct"]) + VitalityCombatEffects.get_defender_hp_bonus(pd)) * tier_m * TerrainRule.get_plant_hp_mult(terrain)
			return maxf(20.0, float(pd.max_health) * hp_mult)
		"sun_cost":
			var rd: = _get_run_data()
			var flat_delta: float = float(rd.call("get_flat_plant_bonus", pd.plant_id, "sun_cost")) if rd else 0.0
			var disc: = PlantGrowthService.get_tier_sun_discount(pd.sun_cost, s, pd.plant_id)
			var min_sun: float = 0.0 if pd.sun_cost <= 0 else 25.0
			var flood_lily: bool = pd.plant_id == "lily_pad" and _has_flood_lily_support(rd)
			var base_sc: float = 15.0 if flood_lily else float(pd.sun_cost - disc)
			var eff_min: float = 15.0 if flood_lily else min_sun
			return clampf(base_sc + flat_delta + PowerCurseItemEffects.get_card_sun_cost_delta(rd), eff_min, 999.0)
		"sun_production":
			var eff: = (1.0 + float(totals["sun_efficiency"])) * TerrainRule.get_sun_production_mult(terrain) * BrainTraitService.get_sun_production_mult(null)
			return maxf(10.0, float(pd.sun_production) * eff * tier_m)
		"cooldown_time":
			var rd: = _get_run_data()
			var rd_stats: Variant = rd.get("stats") if rd != null else null
			var cdr_stat: = clampf(float((rd_stats as Dictionary).get("cooldown_reduction", 0.0)), -0.5, 0.5) if rd_stats is Dictionary else 0.0
			var ash_m: = (1.0 - float(BuildArchetypeService.get_active_profile(null).get("ash_cdr_pct", 0.0))) if ("bomber" in pd.tags) else 1.0
			var min_cd: = 4.0 if ("bomber" in pd.tags) else 1.5
			var ext_cd: = ExtendedSynergyHelper.get_card_cooldown_mult(pd) * RunModifierHelper.get_card_cd_mult(rd) * (1.0 - cdr_stat)
			if LastStandService.is_battle_active(rd): ext_cd *= LastStandService.COOLDOWN_MULT
			var flood_cd: float = 0.60 if pd.plant_id == "lily_pad" and _has_flood_lily_support(rd) else 1.0
			return clampf(float(pd.cooldown_time) * float(PlantGrowthService.TIER_CD_MULT.get(s, 1.0)) * ash_m * BrainTraitService.get_cooldown_mult(null) * WeatherAdaptability.get_card_cooldown_mult(pd) * ext_cd * flood_cd, min_cd * minf(1.0, flood_cd), 60.0)
		_:
			return float(pd.get(stat))


static func roll_crit(extra_bonus: float = 0.0) -> bool:
	if IZombieMode.is_active():
		return false
	var totals: = get_total_stats()
	var cap: = maxf(BrainTraitService.get_crit_cap(_get_run_data()), PowerCurseItemEffects.get_crit_cap(_get_run_data()))
	return randf() < clampf(float(totals.get("crit_chance", 0.0)) + extra_bonus, 0.0, cap)

static func get_crit_overflow(extra_bonus: float = 0.0) -> float:
	if IZombieMode.is_active(): return 0.0
	return PowerCurseItemEffects.get_crit_overflow(float(get_total_stats().get("crit_chance_raw", 0.0)) + extra_bonus, _get_run_data())


static func format_stat_value(key: String, value: float) -> String:
	if key == "harvesting":
		return "+%d" % int(round(value)) if value >= 0 else "%d" % int(round(value))
	var pct: = int(round(value * 100.0))
	return "+%d%%" % pct if pct >= 0 else "%d%%" % pct
