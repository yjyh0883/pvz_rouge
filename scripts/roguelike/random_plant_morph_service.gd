extends RefCounted
class_name RandomPlantMorphService



const POOL_PRODUCER: Array[String] = ["sunflower", "sun_shroom", "twin_sunflower"]
const POOL_WALL: Array[String] = ["wallnut", "tall_nut", "explode_o_nut"]
const POOL_UTILITY: Array[String] = ["garlic", "torchwood", "magnet_shroom", "umbrella_leaf", "plantern", "marigold", "chomper", "spikeweed", "gold_magnet", "hypno_shroom", "tangle_kelp"]
const POOL_RANGED_ATK: Array[String] = ["peashooter", "kernel_pult", "starfruit", "snow_pea", "repeater", "threepeater", "melon_pult", "cabbage_pult", "cactus", "gatling_pea", "split_pea", "scaredy_shroom"]
const POOL_MELEE_ATK: Array[String] = ["puff_shroom", "fume_shroom", "chomper", "spikeweed", "spikerock"]
const POOL_WATER_ATK: Array[String] = ["cattail", "sea_shroom"]
const POOL_LEGEND_ATK: Array[String] = ["gloom_shroom", "winter_melon"]
const POOL_BLAST: Array[String] = ["cherry_bomb", "jalapeno", "squash", "ice_shroom", "potato_mine", "doom_shroom"]
const INSTANT_BLAST_IDS: Array[String] = ["cherry_bomb", "jalapeno", "ice_shroom", "doom_shroom"]
const EXCLUDED_IDS: Array[String] = ["lily_pad", "flower_pot", "pumpkin", "imitater", "giant_wallnut", "cob_cannon", "blover", "coffee_bean", "grave_buster"]
const PRODUCER_GUARANTEE_CHANCE: = 0.45

const RARITY_WEIGHTS: = {"common": 55.0, "rare": 30.0, "epic": 12.0, "legend": 4.0}
const BASE_MORPH_CHANCE: = 1.0
const BASE_BUFF_PCT: = 0.15
const BLOOM_BUFF_PCT: = 0.25
const BASE_MIRACLE_CHANCE: = 0.08
const BLOOM_MIRACLE_CHANCE: = 0.16
const MIN_BLINDBOX_COST: = 25
const MAX_UPGRADE_MORPH_COST: = 425
const MIN_MORPH_POOL_SIZE: = 2
const TIER_JUMP_CHANCE: = 0.25


static func _dr() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func _rd() -> Node:
	var ml: = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func is_blindbox_eligible(pid: String) -> bool:
	return pid != "" and not (pid in EXCLUDED_IDS)


static func get_min_blindbox_cost(rd: Node = null) -> int:
	var r: = rd if rd != null else _rd()
	return MIN_BLINDBOX_COST if BrainTraitService.get_active_brain_id(r) == "chaos_seed" else 0


static func get_base_morph_chance(_rd: Node = null) -> float:
	return BASE_MORPH_CHANCE


static func get_miracle_chance(rd: Node = null) -> float:
	var r: = rd if rd != null else _rd()
	return BLOOM_MIRACLE_CHANCE if BrainLevelTraitService.has_special(r, "chaos_bloom") else BASE_MIRACLE_CHANCE


static func get_morph_buff_pct(rd: Node = null) -> float:
	var r: = rd if rd != null else _rd()
	return BLOOM_BUFF_PCT if BrainLevelTraitService.has_special(r, "chaos_bloom") else BASE_BUFF_PCT


static func classify_bucket(pid: String) -> String:
	if not is_blindbox_eligible(pid):
		return ""
	if pid in POOL_PRODUCER:
		return "producer"
	if pid in POOL_WALL:
		return "wall"
	if pid in POOL_BLAST:
		return "blast"
	if pid in POOL_UTILITY:
		return "utility"
	if pid in POOL_RANGED_ATK or pid in POOL_MELEE_ATK or pid in POOL_WATER_ATK or pid in POOL_LEGEND_ATK:
		return "attacker"
	return ""


static func _collect_all_candidate_ids(dr: Node) -> Array[String]:
	var out: Array[String] = []
	if dr != null and dr.has_method("get_all_plant_ids"):
		var raw_ids: Array = dr.call("get_all_plant_ids") as Array
		for id_v in raw_ids:
			var sid: = str(id_v)
			if is_blindbox_eligible(sid) and not (sid in out):
				out.append(sid)
		return out
	for pool: Array[String] in [POOL_PRODUCER, POOL_WALL, POOL_UTILITY, POOL_RANGED_ATK, POOL_MELEE_ATK, POOL_WATER_ATK, POOL_LEGEND_ATK, POOL_BLAST]:
		for sid: String in pool:
			if is_blindbox_eligible(sid) and not (sid in out):
				out.append(sid)
	return out


static func _get_effective_morph_cost(pd: PlantData, dr: Node) -> int:
	var cost: = maxi(MIN_BLINDBOX_COST, pd.sun_cost)
	if pd.upgrade_from != "" and dr != null and dr.has_method("get_plant"):
		var base_pd: = dr.call("get_plant", pd.upgrade_from) as PlantData
		if base_pd != null:
			cost = mini(MAX_UPGRADE_MORPH_COST, cost + maxi(0, base_pd.sun_cost))
	return cost


static func _collect_weighted_candidates(
	raw_cands: Array[String],
	orig_id: String,
	orig_bucket: String,
	min_cost: int,
	max_cost: int,
	is_water: bool,
	has_lily: bool,
	targeted: bool,
	cell: Node,
	gp: Vector2i,
	env_ctrl: Node,
	dr: Node
) -> Array[Dictionary]:
	var weighted: Array[Dictionary] = []
	var valid_cands: Array[String] = BlindboxMorphFX.get_valid_scene_ids(raw_cands)
	for cid: String in valid_cands:
		if cid == orig_id:
			continue
		var cpd: = dr.call("get_plant", cid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
		if cpd == null or cpd.occupies_multiple_cells() or CarrierHelper.is_carrier_data(cpd):
			continue
		var is_water_only: = (cid in POOL_WATER_ATK) or (cid == "tangle_kelp")
		if not is_water and is_water_only:
			continue
		if is_water and not has_lily and not is_water_only:
			continue
		if orig_bucket != "blast" and (cid in INSTANT_BLAST_IDS):
			continue
		var eff_cand_cost: = _get_effective_morph_cost(cpd, dr)
		if eff_cand_cost < min_cost or eff_cand_cost > max_cost:
			continue
		var is_legend_bypass: = cid in POOL_LEGEND_ATK
		if cell != null and not is_legend_bypass:
			if not bool(cell.call("can_place_plant", cpd)):
				continue
			if env_ctrl != null and env_ctrl.has_method("can_place_plant_eco"):
				if not bool((env_ctrl.call("can_place_plant_eco", gp.y, gp.x, cpd) as Dictionary).get("ok", true)):
					continue
		var rar: = StarterShopService.get_plant_rarity(cpd)
		var w: = float(RARITY_WEIGHTS.get(rar, 30.0))
		if orig_bucket != "" and classify_bucket(cid) == orig_bucket:
			w *= (3.5 if targeted else 2.5)
		weighted.append({"id": cid, "w": w, "cost": eff_cand_cost, "bypass": is_legend_bypass})
	return weighted


static func resolve_morph(gm: Node, orig_id: String, cell: Node, eff: Dictionary, rng: RandomNumberGenerator = null, _force_trigger: bool = false) -> Dictionary:
	var orig_star: = int(eff.get("star", 1))
	var noop: = {"morphed": false, "plant_id": orig_id, "star": orig_star, "sun_refund": 0, "force_grown": false, "bonus_sun": 0, "bypass_upgrade": false, "is_miracle": false}
	var rd: = _rd()
	if BrainTraitService.get_active_brain_id(rd) != "chaos_seed":
		return noop
	if not is_blindbox_eligible(orig_id):
		return noop
	var dr: = _dr()
	var orig_pd: = dr.call("get_plant", orig_id) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	if orig_pd == null or orig_pd.occupies_multiple_cells():
		return noop
	var rt: = BrainTraitService.get_runtime()
	if rt != null:
		rt.set("chaos_total_placed", int(rt.get("chaos_total_placed")) + 1)

	var terrain: = int(cell.get("terrain_type")) if cell != null else TerrainRule.TerrainType.GRASS
	var gp: Vector2i = cell.get("grid_pos") as Vector2i if (cell != null and cell.get("grid_pos") is Vector2i) else Vector2i(0, 0)
	var is_water: = (terrain == TerrainRule.TerrainType.WATER)
	var has_lily: = cell != null and str(cell.call("get_carrier_id")) == "lily_pad"
	var targeted: = BrainLevelTraitService.has_special(rd, "chaos_targeted")
	var has_jump: = BrainLevelTraitService.has_special(rd, "chaos_tier_jump")

	var grid_n: Node = gm.get("grid_manager") as Node if gm != null else null
	var has_lucky_pre: bool = ChaosShovelHelper.has_lucky_cell(gp)
	var orig_bucket: = classify_bucket(orig_id)
	var anchor_cost: = _get_effective_morph_cost(orig_pd, dr)
	var prod_roll: = (rng.randf() if rng != null else randf()) if orig_bucket == "producer" else 1.0
	var miracle_roll: = rng.randf() if rng != null else randf()
	var eff_miracle_chance: float = minf(0.95, get_miracle_chance(rd) + (float(ChaosShovelHelper.get_chips()) * (ChaosShovelHelper.CHIP_MIRACLE_LV3 if ToolUpgradeService.get_level("shovel", rd) >= 3 else ChaosShovelHelper.CHIP_MIRACLE_LV2)))
	var is_miracle_roll: = miracle_roll < eff_miracle_chance
	var miracle_up: = 150 if has_jump else 100
	var min_cost: = anchor_cost if targeted else maxi(MIN_BLINDBOX_COST, anchor_cost - 25)
	if ChaosShovelHelper.get_chips() > 0:
		min_cost = maxi(min_cost, anchor_cost)
	var max_cost: = anchor_cost + (miracle_up if is_miracle_roll else 50)
	if has_lucky_pre:
		min_cost = maxi(min_cost, mini(MAX_UPGRADE_MORPH_COST, anchor_cost + ChaosShovelHelper.LUCKY_MIN_UP))
		max_cost = maxi(max_cost, anchor_cost + (miracle_up if is_miracle_roll else ChaosShovelHelper.LUCKY_MAX_UP))
	var env_ctrl: = gm.get("environment_controller") as Node if gm != null else null
	var raw_cands: = _collect_all_candidate_ids(dr)
	var weighted: Array[Dictionary] = []
	var keep_orig: = false
	if orig_bucket == "producer" and prod_roll < PRODUCER_GUARANTEE_CHANCE:
		var prod_cands: Array[Dictionary] = _collect_weighted_candidates(POOL_PRODUCER, orig_id, orig_bucket, min_cost, max_cost, is_water, has_lily, targeted, cell, gp, env_ctrl, dr)
		if not prod_cands.is_empty():
			weighted = prod_cands
		elif not has_lucky_pre:
			keep_orig = true
	var cs: Dictionary = ChaosShovelHelper.consume_for_morph(gp, grid_n, rd)
	var lucky_tile: bool = bool(cs.get("lucky_tile", false))
	var chosen: Dictionary = {"id": orig_id, "bypass": false}
	if not keep_orig:
		if weighted.is_empty():
			weighted = _collect_weighted_candidates(raw_cands, orig_id, orig_bucket, min_cost, max_cost, is_water, has_lily, targeted, cell, gp, env_ctrl, dr)
			while weighted.size() < MIN_MORPH_POOL_SIZE and min_cost > MIN_BLINDBOX_COST:
				min_cost = maxi(MIN_BLINDBOX_COST, min_cost - 25)
				weighted = _collect_weighted_candidates(raw_cands, orig_id, orig_bucket, min_cost, max_cost, is_water, has_lily, targeted, cell, gp, env_ctrl, dr)
		if weighted.is_empty():
			return noop
		var total_w: = 0.0
		for e in weighted:
			total_w += float(e["w"])
		var pick_r: = (rng.randf() if rng != null else randf()) * total_w
		chosen = weighted[weighted.size() - 1]
		var acc: = 0.0
		for e in weighted:
			acc += float(e["w"])
			if pick_r <= acc:
				chosen = e
				break

	var picked_id: = str(chosen["id"])
	var new_star: = orig_star
	if bool(cs.get("guaranteed_tier_jump", false)) and new_star < PlantGrowthService.MAX_TIER:
		new_star += 1
	elif has_jump and new_star < PlantGrowthService.MAX_TIER:
		var jr: = rng.randf() if rng != null else randf()
		if jr < TIER_JUMP_CHANCE:
			new_star += 1
	if rt != null:
		rt.set("chaos_morph_count", int(rt.get("chaos_morph_count")) + 1)
	return {
		"morphed": true, 
		"plant_id": picked_id, 
		"star": new_star, 
		"sun_refund": 0, 
		"force_grown": false, 
		"bonus_sun": 0, 
		"bypass_upgrade": bool(chosen["bypass"]), 
		"is_miracle": is_miracle_roll or (new_star > orig_star) or lucky_tile,
		"extra_buff_pct": float(cs.get("extra_buff_pct", 0.0)),
		"chips_used": int(cs.get("chips_used", 0)),
		"lucky_tile": lucky_tile,
	}
