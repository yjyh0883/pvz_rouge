extends RefCounted
class_name ItemRelicBonusHelper




static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func has_item(item_id: String, rd: Node = null) -> bool:
	if IZombieMode.is_active():
		return false
	var r: = _rd(rd)
	if r == null:
		return false
	var items: Variant = r.get("owned_items")
	return (items is Array) and (item_id in (items as Array))


static func has_relic(relic_id: String, rd: Node = null) -> bool:
	if IZombieMode.is_active():
		return false
	var r: = _rd(rd)
	if r == null:
		return false
	var relics: Variant = r.get("boss_relics")
	return (relics is Array) and (relic_id in (relics as Array))


static func get_armor_damage_mult(rd: Node = null) -> float:
	return 1.12 if has_item("heavy_pea", rd) else 1.0


static func get_crit_damage_bonus(rd: Node = null) -> float:
	return 0.15 if has_item("sharp_thorns", rd) else 0.0


static func get_slow_resist_mult(rd: Node = null) -> float:
	return 0.7 if has_item("frost_core", rd) else 1.0


static func get_night_dew_start_sun(env_ctrl: Node, rd: Node = null) -> int:
	var r: = _rd(rd)
	if not has_item("night_dew", r):
		return 0
	if RunModifierHelper.is_forced_night(r):
		return 35
	var tod: = str(env_ctrl.get("time_of_day")) if env_ctrl != null else ""
	return 35 if (tod in ["night", "dusk"]) else 0


static func try_golden_fertilizer_exp(rd: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var r: = _rd(rd)
	if r == null or not has_item("golden_fertilizer", r):
		return {}
	var deck: Variant = r.get("deck")
	if not (deck is Array):
		return {}
	var cands: Array[String] = []
	for sv in (deck as Array):
		var slot: Dictionary = PlantGrowthService.normalize_slot(sv as Dictionary)
		var pid: = str(slot["plant_id"])
		if pid != "" and int(slot["star"]) < 4:
			cands.append(pid)
	if cands.is_empty():
		return {}
	var use_r: = rng if rng != null else RunRngService.next_for_run(r, "golden_fert", int(r.get("current_wave")))
	if use_r.randf() >= 0.25:
		return {}
	var picked: = cands[use_r.randi() % cands.size()]
	r.call("add_plant_card", picked, 1, true)
	return {"plant_id": picked, "exp": 1}


static func has_free_chip_reroll(rd: Node) -> bool:
	var r: = _rd(rd)
	if not has_item("brain_magnet", r):
		return false
	return int(RunModifierHelper.get_mods(r).get("brain_magnet_reroll_act", -1)) != int(r.get("current_act"))


static func consume_free_chip_reroll(rd: Node) -> void :
	var r: = _rd(rd)
	if r != null:
		RunModifierHelper.set_mod(r, "brain_magnet_reroll_act", int(r.get("current_act")))


static func can_trigger_dave_taco(rd: Node) -> bool:
	var r: = _rd(rd)
	if not has_item("dave_taco", r):
		return false
	return int(RunModifierHelper.get_mods(r).get("taco_heal_act", -1)) != int(r.get("current_act"))


static func mark_dave_taco_used(rd: Node) -> void :
	var r: = _rd(rd)
	if r != null:
		RunModifierHelper.set_mod(r, "taco_heal_act", int(r.get("current_act")))


static func get_free_inscriptions(rd: Node) -> int:
	return maxi(0, int(RunModifierHelper.get_mods(rd).get("free_inscriptions", 0)))


static func consume_free_inscription(rd: Node) -> bool:
	var cur: = get_free_inscriptions(rd)
	if cur <= 0:
		return false
	RunModifierHelper.set_mod(rd, "free_inscriptions", cur - 1)
	return true


static func apply_extra_boss_relic_effects(rd: Node, relic: Dictionary, slot_gained: int) -> void :
	if rd == null or relic.is_empty():
		return
	var max_lb: = int(relic.get("max_lives_bonus", 0))
	if max_lb > 0:
		RunModifierHelper.add_max_lives_bonus(rd, max_lb, false)
	var heal_cap: int = int(relic.get("heal_cap", 0))
	if heal_cap > 0 and rd.has_method("heal_run_lives"):
		rd.call("heal_run_lives", heal_cap)
	elif bool(relic.get("heal_full", false)):
		rd.set("run_lives", RunModifierHelper.get_max_lives(rd))
	if bool(relic.get("repair_all_mowers", false)) and rd.has_method("repair_all_mowers"):
		rd.call("repair_all_mowers")
	var free_ins: = int(relic.get("free_inscriptions", 0))
	if free_ins > 0:
		RunModifierHelper.set_mod(rd, "free_inscriptions", get_free_inscriptions(rd) + free_ins)
	var ov_dmg: = float(relic.get("slot_overflow_dmg", 0.0))
	if ov_dmg > 0.0 and int(relic.get("slot_bonus", 0)) > slot_gained and rd.has_method("apply_stat_deltas"):
		rd.call("apply_stat_deltas", {"damage_pct": ov_dmg})


static func get_carryover_sun_bonus(rd: Node = null) -> int:
	return 50 if has_relic("relic_sun_crown", rd) else 0


static func get_interest_cap(rd: Node = null, difficulty_override: String = "") -> int:
	var r: = _rd(rd)
	var cap: int = ItemPoolPolicy.get_interest_cap_bonus(r)
	if has_relic("relic_greed_chalice", r):
		cap += 10
	return cap


static func get_battle_gold_mult(rd: Node = null, is_elite: bool = false) -> float:
	var m: float = 1.15 if has_relic("relic_greed_chalice", rd) else 1.0
	if is_elite and has_relic("relic_black_market_seal", rd):
		m *= 0.80
	return m


static func get_prep_delay_bonus(rd: Node = null) -> float:
	return 2.5 if has_relic("relic_chrono_petal", rd) else 0.0


static func get_imitater_legend_penalty(target_id: String) -> Dictionary:
	var t: = _tree()
	var dr: = t.root.get_node_or_null("DataRegistry") if t else null
	var is_leg: = target_id in ["gloom_shroom", "winter_melon"]
	if dr != null and dr.has_method("get_plant"):
		var pd: = dr.call("get_plant", target_id) as PlantData
		if pd != null:
			is_leg = pd.rarity == "legend"
	return {"cost_surcharge": 50, "cd_mult": 1.25} if is_leg else {"cost_surcharge": 0, "cd_mult": 1.0}


static func is_sea_shroom_offer_allowed(rd: Node, theme_id: String, upcoming_tags: Array = [], is_pool_scene: bool = false) -> bool:
	if theme_id == "mist_night" or is_pool_scene or ("rain" in upcoming_tags) or ("pool" in upcoming_tags):
		return true
	if rd != null:
		for mname in ["get_pending_map_node", "get_current_map_node"]:
			if rd.has_method(mname):
				var nd: = rd.call(mname) as Object
				if nd != null and str(nd.get("terrain_preset")) in ["pool", "pool_canal"]:
					return true
	return false


static func trigger_mycelium_heart_death(plant: Node, tree: SceneTree, force_roll: float = -1.0) -> bool:
	if plant == null or tree == null or not has_relic("relic_mycelium_heart"):
		return false
	var roll: = force_roll if force_roll >= 0.0 else randf()
	if roll >= 0.35:
		return false
	var p2d: = plant as Node2D
	if p2d == null:
		return false
	for zv in tree.get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 110.0:
			z.call("take_damage", 100.0, "fume")
	var pnode: = plant.get_parent()
	if pnode != null:
		FeedbackFX.spawn_ring_burst(pnode, p2d.position, Color(0.76, 0.44, 1.0, 0.88), 105.0, 0.26)
		FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0, -30), "孢子爆裂 100", Color(0.84, 0.56, 1.0), 14)
	return true
