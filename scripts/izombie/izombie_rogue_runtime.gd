extends RefCounted
class_name IZombieRogueRuntime



static var doctrine_id: String = ""
static var relics: Array[String] = []
static var unlocked_extra_cards: Array[String] = []
static var swarm_deploy_count: int = 0
static var jack_deploy_count: int = 0
static var stage_first_free_used: bool = false
static var stage_row_shield_used: Dictionary = {}
static var horn_cd_remaining: float = 0.0
static var horn_active_timer: float = 0.0
static var grave_drop_cd_remaining: float = 0.0
static var stage_paid_deaths: int = 0
static var stage_alchemy_deaths: int = 0


static func reset_run() -> void :
	IZombiePotionRuntime.reset_run()
	doctrine_id = ""
	relics.clear()
	unlocked_extra_cards.clear()
	swarm_deploy_count = 0
	jack_deploy_count = 0
	reset_stage()


static func reset_stage() -> void :
	IZombiePotionRuntime.reset_stage()
	stage_first_free_used = false
	stage_row_shield_used.clear()
	horn_cd_remaining = 0.0
	horn_active_timer = 0.0
	grave_drop_cd_remaining = 0.0
	stage_paid_deaths = 0
	stage_alchemy_deaths = 0


static func _effective_doctrine() -> String:
	return "" if IZombieLabRuntime.is_doctrine_suppressed() else doctrine_id


static func has_relic(relic_id: String) -> bool:
	return relic_id in relics


static func add_relic(relic_id: String) -> bool:
	if relic_id == "" or (relic_id in relics) or IZombieRogueCatalog.get_relic(relic_id).is_empty():
		return false
	relics.append(relic_id)
	return true


static func set_doctrine(doc_id: String) -> bool:
	if IZombieRogueCatalog.get_doctrine(doc_id).is_empty():
		return false
	doctrine_id = doc_id
	return true


static func unlock_extra_card(zombie_id: String) -> bool:
	if zombie_id in unlocked_extra_cards or IZombieRogueCatalog.get_extra_card(zombie_id).is_empty():
		return false
	unlocked_extra_cards.append(zombie_id)
	return true


static func get_effective_cost(zombie_id: String, preview_only: bool = true) -> int:
	var base: = IZombieRogueCatalog.get_base_cost(zombie_id)
	if has_relic("first_free") and not stage_first_free_used and base <= 75:
		return 0
	var cost: = base
	var eff_doc: String = _effective_doctrine()
	if eff_doc == "swarm" and (zombie_id in IZombieRogueCatalog.SWARM_DISCOUNT_IDS):
		cost -= 10
	if has_relic("discount_horn"):
		cost -= 10
	if has_relic("disco_spotlight") and zombie_id == "dancing":
		cost -= 35
	if has_relic("blast_powder") and zombie_id == "jackinthebox":
		var next_idx: = jack_deploy_count + (1 if preview_only else 0)
		if next_idx > 0 and next_idx % 2 == 0:
			cost -= 40
	return maxi(15, cost)


static func get_min_cost(hand_ids: Array[String]) -> int:
	if hand_ids.is_empty():
		return 25
	var best: = 999999
	for zid in hand_ids:
		best = mini(best, get_effective_cost(zid, true))
	return 25 if best == 999999 else best


static func get_brain_coin_reward() -> int:
	return IZombieMode.BRAIN_COIN_REWARD + (10 if has_relic("brain_greed") else 0)


static func get_sun_kill_bonus() -> int:
	return 25 if has_relic("sun_glutton") else 0


static func get_horn_max_cd() -> float:
	return IZombieRogueCatalog.HORN_BASE_CD * (0.7 if has_relic("iron_horn") else 1.0)


static func get_potion_limit_bonus() -> int: return 1 if _effective_doctrine() == "alchemy" else 0
static func get_potion_cd_mult() -> float: return 0.65 if _effective_doctrine() == "alchemy" else 1.0
static func get_belt_capacity() -> int: return 4 if has_relic("alchemy_buckle") else 3
static func get_brain_milestone() -> int: return 6 if has_relic("alchemy_buckle") else 8
static func get_grave_cooldown() -> float: return 15.0 if has_relic("grave_amp") else IZombieGraveDrop.COOLDOWN
static func get_grave_lifetime() -> float: return 9.0 if has_relic("grave_amp") else IZombieGraveDrop.LIFETIME
static func get_acid_bonus_share() -> float: return 0.10 if has_relic("acid_catalyst") else 0.0
static func get_catalyst_damage() -> float: return 220.0 if has_relic("acid_catalyst") else 150.0


static func get_slow_mult(zb: Node) -> float:
	if not IZombieMode.is_active(): return 1.0
	if zb != null and float(zb.get_meta("iz_para_immune_t", 0.0)) > 0.0: return 0.0
	return 0.5 if has_relic("frost_cleats") else 1.0


static func on_paid_zombie_died(mgr: Node, zb: Node) -> void:
	if mgr == null or zb == null or not is_instance_valid(zb): return
	var paid: int = int(zb.get_meta("iz_paid_cost", 0))
	if paid <= 0: return
	stage_paid_deaths += 1
	var pos: Vector2 = (zb as Node2D).position if zb is Node2D else Vector2.ZERO
	if has_relic("shroud_recycle") and stage_paid_deaths % 5 == 0 and mgr.has_method("add_iz_sun"):
		mgr.call("add_iz_sun", 45, pos)
	if _effective_doctrine() == "alchemy" and paid >= 75:
		stage_alchemy_deaths += 1
		if stage_alchemy_deaths % 2 == 0: _trigger_alchemy_splash(mgr, pos, zb)


static func _trigger_alchemy_splash(mgr: Node, pos: Vector2, source: Node) -> void:
	var grid: GridManager = mgr.get("grid_manager") as GridManager
	if grid == null: return
	var best: PlantBase = null; var best_d: float = 115.0
	for pv: Variant in grid.get_all_plants():
		var p: PlantBase = pv as PlantBase
		if p != null and is_instance_valid(p) and p.is_active and p.position.distance_to(pos) <= best_d:
			best_d = p.position.distance_to(pos); best = p
	if best == null: return
	var old_hp: float = best.current_health
	best.current_health = maxf(minf(old_hp, 1.0), old_hp - best.max_effective_health * 0.18)
	best.refresh_damage_visuals(true); best._hit_flash(); best._update_health_bar()
	IZombieCombatHooks.on_plant_damaged(best, old_hp - best.current_health, source)
	FeedbackFX.spawn_ring_burst(mgr, best.position, Color("b6e77e"), 52.0, 0.28)


static func apply_deploy_buffs(zb: Node, zombie_id: String, row: int, is_clone: bool = false) -> void :
	if zb == null:
		return
	var spd_mult: = 1.0
	var eff_doc: String = _effective_doctrine()
	if has_relic("bone_rage"):
		spd_mult *= 1.15
	if eff_doc == "infiltrate" and (zombie_id in IZombieRogueCatalog.INFILTRATE_IDS):
		spd_mult *= 1.25
		zb.set("current_armor_health", float(zb.get("current_armor_health")) + 80.0)
	if has_relic("para_chute") and zombie_id in ["polevault", "pogo", "balloon", IZombieLabCatalog.FUSE_VAULT_SHIELD]:
		zb.set_meta("iz_para_immune_t", 2.5)
	if zombie_id in IZombieRogueCatalog.ARMORED_IDS or zombie_id == IZombieLabCatalog.FUSE_BUCKET_CATAPULT:
		if eff_doc == "armor":
			var cur_a: = float(zb.get("current_armor_health"))
			zb.set("current_armor_health", cur_a + maxf(40.0, cur_a * 0.25))
		if has_relic("thick_skull"):
			zb.set("current_armor_health", float(zb.get("current_armor_health")) + 120.0)
	if eff_doc == "armor" and not is_clone and not bool(stage_row_shield_used.get(row, false)):
		stage_row_shield_used[row] = true
		zb.set("current_armor_health", float(zb.get("current_armor_health")) + 150.0)
	var sf: Variant = zb.get("speed_factors")
	if spd_mult > 1.0 and sf != null:
		sf.call("set_factor", "iz_rogue", spd_mult)
	if horn_active_timer > 0.0 and sf != null:
		sf.call("set_factor", "iz_horn", IZombieRogueCatalog.HORN_SPEED_MULT)
		var tc: Variant = zb.get("tint_comp")
		if tc != null:
			tc.call("set_factor", "iz_horn", Color(1.22, 0.9, 0.78, 1.0), zb.get("anim_sprite"))


static func consume_deploy_counters(zombie_id: String, paid_cost: int) -> bool:

	if has_relic("first_free") and not stage_first_free_used and IZombieRogueCatalog.get_base_cost(zombie_id) <= 75 and paid_cost == 0:
		stage_first_free_used = true
	if zombie_id == "jackinthebox":
		jack_deploy_count += 1
	if _effective_doctrine() == "swarm" and zombie_id in ["imp", "basic"]:
		swarm_deploy_count += 1
		return swarm_deploy_count % 3 == 0
	return false


static func trigger_horn(tree: SceneTree) -> bool:
	if horn_cd_remaining > 0.0 or tree == null:
		return false
	horn_cd_remaining = get_horn_max_cd()
	horn_active_timer = IZombieRogueCatalog.HORN_DURATION
	for zv in tree.get_nodes_in_group("zombies"):
		var zb: = zv as Node
		if zb != null and is_instance_valid(zb) and bool(zb.get("is_active")):
			var sf: Variant = zb.get("speed_factors")
			if sf != null: sf.call("set_factor", "iz_horn", IZombieRogueCatalog.HORN_SPEED_MULT)
			var tc: Variant = zb.get("tint_comp")
			if tc != null: tc.call("set_factor", "iz_horn", Color(1.22, 0.9, 0.78, 1.0), zb.get("anim_sprite"))
	Sfx.play("wave_horn", 0.05, -2.0)
	return true


static func tick_active_skills(tree: SceneTree, delta: float) -> void :
	IZombiePotionRuntime.tick(delta)
	grave_drop_cd_remaining = maxf(0.0, grave_drop_cd_remaining - delta)
	if horn_cd_remaining > 0.0:
		horn_cd_remaining = maxf(0.0, horn_cd_remaining - delta)
	if horn_active_timer > 0.0:
		horn_active_timer = maxf(0.0, horn_active_timer - delta)
		if horn_active_timer <= 0.0 and tree != null:
			for zv in tree.get_nodes_in_group("zombies"):
				var zb: = zv as Node
				if zb != null and is_instance_valid(zb):
					var sf: Variant = zb.get("speed_factors")
					if sf != null: sf.call("clear_factor", "iz_horn")
					var tc: Variant = zb.get("tint_comp")
					if tc != null: tc.call("clear_factor", "iz_horn", zb.get("anim_sprite"))


static func roll_shop_offers(stage: int, seed_val: int, reroll_idx: int = 0) -> Dictionary:
	var rng: = RandomNumberGenerator.new()
	rng.seed = (seed_val ^ (stage * 4099) ^ 23063) if reroll_idx <= 0 else (seed_val ^ (stage * 4099) ^ 23063 ^ (reroll_idx * 104729))
	var card_pool: Array[Dictionary] = []
	for c in IZombieRogueCatalog.get_all_extra_cards():
		var zid: = str(c["zombie_id"])
		if not (zid in unlocked_extra_cards):
			card_pool.append(c.duplicate(true))
	var cards_out: Array[Dictionary] = []
	if stage >= 3 and not ("dolphin_rider" in unlocked_extra_cards) and not ("canal_harpooner" in unlocked_extra_cards):
		var aq_idx: int = -1
		for i in range(card_pool.size()):
			var az: String = str(card_pool[i]["zombie_id"])
			if az == "dolphin_rider" or az == "canal_harpooner":
				aq_idx = i
				break
		if aq_idx >= 0:
			cards_out.append(card_pool[aq_idx])
			card_pool.remove_at(aq_idx)
	var need: int = mini(2 - cards_out.size(), card_pool.size())
	for _i in range(maxi(0, need)):
		var idx: = rng.randi_range(0, card_pool.size() - 1)
		cards_out.append(card_pool[idx])
		card_pool.remove_at(idx)

	var rel_pool: Array[Dictionary] = []
	for rel in IZombieRogueCatalog.RELICS:
		if not (str(rel["id"]) in relics):
			rel_pool.append(rel.duplicate(true))
	var relics_out: Array[Dictionary] = []
	for _i in range(mini(2, rel_pool.size())):
		var idx2: = rng.randi_range(0, rel_pool.size() - 1)
		relics_out.append(rel_pool[idx2])
		rel_pool.remove_at(idx2)

	return {"cards": cards_out, "relics": relics_out, "potions": IZombiePotionCatalog.roll_offers(stage, seed_val)}
