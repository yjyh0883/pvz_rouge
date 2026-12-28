extends RefCounted
class_name BrainTraitService




static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func _gm() -> Node:
	var t: = _tree()
	return t.get_first_node_in_group("game_manager") if t else null


static func get_runtime() -> Node:
	var t: = _tree()
	return t.get_first_node_in_group("brain_trait_runtime") if t else null


static func get_active_brain_id(run_data: Node = null) -> String:
	if IZombieMode.is_active():
		return ""
	var rd: = _rd(run_data)
	return str(rd.get("selected_brain_id")) if rd != null and rd.get("selected_brain_id") != null else ""


static func init_run(rd: Node, brain_id: String, plant_ids: Array, theme_id: String, diff_id: String = "normal", seed_val: int = 0) -> void :
	if rd == null:
		return
	if brain_id == "gambler":
		brain_id = "chaos_seed"
	var t: = BrainTraitCatalog.get_trait(brain_id)
	if t.is_empty():
		t = BrainTraitCatalog.get_trait("ocd")
		brain_id = str(t["id"])
	rd.call("start_brotato_run", "", theme_id, diff_id, seed_val)
	(rd.get("deck") as Array).clear()
	(rd.get("battle_loadout") as Array).clear()
	(rd.get("acquired_buff_log") as Array).clear()
	rd.set("selected_brain_id", brain_id)
	rd.set("selected_hero_id", brain_id)
	if brain_id == "hyperactive": ToolUpgradeService.set_level(rd, "shovel", 2)
	rd.set("brain_state", {"ocd_perm": 0, "maso_life_procs": 0})
	rd.set("xp_mult", float(t.get("xp_mult", 1.0)))
	rd.set("starting_sun_bonus", int(t.get("starting_sun_bonus", 0)))
	var slot_delta: = int(t.get("card_slot_delta", 0))
	rd.set("card_slots", clampi(6 + slot_delta, 4, 12))
	var smods: Dictionary = t.get("stat_mods", {}) as Dictionary
	if not smods.is_empty():
		rd.call("apply_stat_deltas", smods)
	var picks: Array = plant_ids.duplicate()
	if picks.is_empty():
		picks = (t.get("recommended", ["sunflower", "peashooter", "wallnut"]) as Array).duplicate()
	for pid_v in picks:
		rd.call("add_plant_card", str(pid_v), 1, true)
	var tr: = _tree()
	var dr: = tr.root.get_node_or_null("DataRegistry") if tr else null
	var budget: = StarterShopService.get_starter_budget(brain_id, diff_id)
	var spent: = StarterShopService.get_spent_gold(picks, dr)
	var rem_gold: = maxi(0, budget - spent)
	rd.set("gold", rem_gold)
	rd.set("total_gold_earned", budget)
	rd.set("total_gold_spent", spent)
	rd.call("record_buff_acquired", str(t["name"]), str(t["summary"]), "brain")
	rd.call("_sync_unlocked_plants")


static func get_carryover_sun_cap(run_data: Node = null) -> int:
	var rd: = _rd(run_data)
	if get_active_brain_id(rd) == "miser":
		return 125 + ItemRelicBonusHelper.get_carryover_sun_bonus(rd) + (25 if BrainLevelTraitService.has_special(rd, "miser_carry_cap") else 0)
	return BuildArchetypeService.get_carryover_sun_cap(rd)


static func get_sun_gold_params(run_data: Node = null) -> Dictionary:
	if get_active_brain_id(run_data) == "miser":
		var bonus: = 10 if BrainLevelTraitService.has_special(run_data, "miser_carry_cap") else 0
		return {"step": 100.0, "rate": 5, "cap": 25 + bonus}
	return {"step": 100.0, "rate": 3, "cap": 15}


static func get_shop_price_mult(run_data: Node = null) -> float:
	if get_active_brain_id(run_data) == "miser" and not BrainLevelTraitService.has_special(run_data, "miser_interest_plus"):
		return 1.05
	return 1.0


static func get_miser_interest_gold(cur_gold: int, run_data: Node = null) -> int:
	if get_active_brain_id(run_data) != "miser":
		return 0
	var g := maxi(0, cur_gold)
	if BrainLevelTraitService.has_special(run_data, "miser_interest_plus"):
		return mini(18, int(floor(float(g) * 0.05)))
	return mini(8, int(floor(float(g) * 0.03)))


static func get_shop_reroll_mult(_run_data: Node = null) -> float:
	return 1.0


static func is_shop_lock_disabled(run_data: Node = null) -> bool:
	return get_active_brain_id(run_data) == "chaos_seed"


static func is_plant_banned(run_data: Node, pd: PlantData) -> bool:
	if pd == null:
		return false
	if pd.plant_id in RunMetaHelper.get_banned_plants(run_data):
		return true
	return get_active_brain_id(run_data) == "warlord" and ("producer" in pd.tags)


static func is_sky_sun_disabled(run_data: Node = null) -> bool:
	return get_active_brain_id(run_data) == "warlord"


static func get_crit_cap(_run_data: Node = null) -> float:
	return 0.75


static func get_live_crit_bonus(run_data: Node = null) -> float:
	return BrainTraitModifiers.get_live_crit_bonus(_gm(), get_active_brain_id(run_data))


static func get_crit_dmg_mult(is_crit: bool, run_data: Node = null) -> float:
	var bonus: = ItemRelicBonusHelper.get_crit_damage_bonus(run_data) if is_crit else 0.0
	return (2.0 + bonus) if is_crit else 1.0


static func get_shovel_refund_ratio(run_data: Node = null) -> float:
	return ToolUpgradeService.get_shovel_refund_ratio(run_data)


static func get_cooldown_mult(run_data: Node = null) -> float:
	var bid: = get_active_brain_id(run_data)
	if bid == "hyperactive":
		return 0.75
	if bid == "bipolar":
		var rt: = get_runtime()
		if rt != null and str(rt.get("bipolar_stance")) == "blue":
			return 0.8
	return 1.0


static func get_sun_production_mult(run_data: Node = null) -> float:
	if get_active_brain_id(run_data) == "bipolar":
		var rt: = get_runtime()
		if rt != null and str(rt.get("bipolar_stance")) == "red" and not BrainLevelTraitService.has_special(run_data, "bipolar_mastery"):
			return 0.7
	return 1.0


static func is_sun_production_paused(_run_data: Node = null) -> bool:
	return false


static func get_zombie_speed_mult(run_data: Node = null) -> float:
	return PowerCurseItemEffects.get_zombie_speed_mult(run_data)


static func get_zombie_bite_mult(_run_data: Node = null) -> float:
	return 1.0


static func get_zombie_cc_dur_mult(_run_data: Node = null) -> float:
	return 1.0


static func get_glove_cd(run_data: Node = null) -> float:
	var base: = 5.0 if get_active_brain_id(run_data) == "tactician" else 10.0
	if BrainLevelTraitService.has_special(run_data, "tactician_glove_cd"):
		base = 4.0 if get_active_brain_id(run_data) == "tactician" else maxf(4.0, base - 1.5)
	return base * (0.7 if ItemRelicBonusHelper.has_item("zen_wheelbarrow", run_data) else 1.0)


static func get_focus_cd(run_data: Node = null) -> float:
	var base: = 8.0 if get_active_brain_id(run_data) == "tactician" else 12.0
	if get_active_brain_id(run_data) == "tactician" and BrainLevelTraitService.has_special(run_data, "tactician_glove_cd"):
		base = 7.0
	return base * VitalityItemEffects.get_cd_mult(run_data)


static func get_focus_dmg_mult(run_data: Node = null) -> float:
	return 1.3 if get_active_brain_id(run_data) == "tactician" else 1.15


static func get_global_damage_mult(run_data: Node = null) -> float:
	var rd: = _rd(run_data)
	return BrainTraitModifiers.get_global_damage_mult(rd, _gm(), get_runtime(), get_active_brain_id(rd))


static func get_global_speed_mult(run_data: Node = null) -> float:
	var rd: = _rd(run_data)
	return BrainTraitModifiers.get_global_speed_mult(rd, get_runtime(), get_active_brain_id(rd), _gm())


static func get_plant_local_mult(plant: Node, stat: String) -> float:
	return BrainTraitModifiers.get_plant_local_mult(plant, stat, _gm(), get_active_brain_id())


static func can_place_more_plants(gm: Node, pd: PlantData) -> Dictionary:
	if pd != null and CarrierHelper.is_carrier_data(pd):
		return {"ok": true, "reason": ""}
	if get_active_brain_id() == "minimalist" and gm != null and gm.get("grid_manager") != null:
		var plants: Array = (gm.get("grid_manager") as Node).call("get_all_plants")
		var non_carriers: = 0
		for p in plants:
			if not CarrierHelper.is_carrier_plant(p as Node):
				non_carriers += 1
		var cap: = BrainLevelTraitService.get_minimalist_plant_cap(_rd())
		if non_carriers >= cap:
			return {"ok": false, "reason": "极简主义大脑上限 %d 株植物（不含睡莲/花盆，请先铲除旧植物）" % cap}
	return {"ok": true, "reason": ""}


static func get_placement_sun_discount(_gm: Node) -> int:
	return 0


static func resolve_plant_morph(gm: Node, orig_id: String, cell: Node, eff: Dictionary, rng: RandomNumberGenerator = null, force_trigger: bool = false) -> Dictionary:
	return RandomPlantMorphService.resolve_morph(gm, orig_id, cell, eff, rng, force_trigger)


static func on_plant_bitten(plant: Node, amount: float, attacker: Node) -> void :
	var rt: = get_runtime()
	if rt != null:
		rt.call("on_plant_bitten", plant, amount, attacker)


static func on_plant_died(plant: Node) -> void :
	var rt: = get_runtime()
	if rt != null:
		rt.call("on_plant_died", plant)


static func on_ash_detonate(plant: Node) -> void :
	var rt: = get_runtime()
	if rt != null:
		rt.call("on_ash_detonate", plant)


static func on_crit_hit(proj: Node, zombie: Node) -> void :
	var rt: = get_runtime()
	if rt != null:
		rt.call("on_crit_hit", proj, zombie)


static func notify_tactical_action(action: String, plant: Node = null) -> void :
	var rt: = get_runtime()
	if rt != null:
		rt.call("on_tactical_action", action, plant)
