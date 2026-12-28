extends RefCounted
class_name StarterDraftService

## 适配大脑规则的开局随机草案池生成器（禁用过滤、紫卡前置补全、保底可通关起手；零 Autoload 静态引用）


static func build_draft_pool(trait_id: String, diff_id: String, dr: Node, rng: RandomNumberGenerator = null, target_size: int = 15) -> Array[String]:
	if dr == null:
		return []
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new(); r.randomize()
	var all_sorted: Array[String] = StarterShopService.get_sorted_pool_ids("all", dr)
	var allowed: Dictionary = {}
	var producers: Array[String] = []
	var openers: Array[String] = []
	var defenders: Array[String] = []
	var others: Array[String] = []

	var tr := BrainTraitCatalog.get_trait(trait_id)
	var rec: Array = tr.get("recommended", []) as Array
	for pid in all_sorted:
		var pd := dr.call("get_plant", pid) as PlantData
		if pd == null or not BrainTraitCatalog.is_plant_allowed(trait_id, pd):
			continue
		if StarterShopService.get_plant_rarity(pd) == "legend" or pid == "marigold" or (pid == "imitater" and not (pid in rec)):
			continue
		allowed[pid] = pd
		var price := StarterShopService.get_plant_starter_price(pd)
		if ("producer" in pd.tags) and pd.upgrade_from == "":
			producers.append(pid)
		elif pd.upgrade_from == "" and price <= 42 and (pd.attack_damage > 0.0 or pd.explosion_damage > 0.0 or pd.plant_type == "attacker"):
			openers.append(pid)
		elif pd.upgrade_from == "" and (("defender" in pd.tags) or ("frost" in pd.tags) or ("support" in pd.tags)):
			defenders.append(pid)
		else:
			others.append(pid)

	RunRngService.shuffle_array(producers, r)
	RunRngService.shuffle_array(openers, r)
	RunRngService.shuffle_array(defenders, r)
	RunRngService.shuffle_array(others, r)

	var drafted: Array[String] = []
	var epic_n := 0
	for rpid_v in rec:
		var rpid := str(rpid_v)
		if drafted.size() < target_size and allowed.has(rpid) and not (rpid in drafted):
			var r_pd := allowed[rpid] as PlantData
			if StarterShopService.get_plant_rarity(r_pd) == "epic":
				if epic_n >= 1: continue
				epic_n += 1
			drafted.append(rpid)

	if trait_id != "warlord":
		var p_cnt := 0
		for pid in producers:
			if p_cnt >= 2: break
			var p_pd := allowed[pid] as PlantData
			if StarterShopService.get_plant_rarity(p_pd) == "epic" and epic_n >= 1: continue
			if not (pid in drafted):
				drafted.append(pid); p_cnt += 1
				if StarterShopService.get_plant_rarity(p_pd) == "epic": epic_n += 1
	var o_cnt := 0
	for pid in openers:
		if o_cnt >= 4: break
		var o_pd := allowed[pid] as PlantData
		if StarterShopService.get_plant_rarity(o_pd) == "epic" and epic_n >= 1: continue
		if not (pid in drafted):
			drafted.append(pid); o_cnt += 1
			if StarterShopService.get_plant_rarity(o_pd) == "epic": epic_n += 1
	var d_cnt := 0
	for pid in defenders:
		if d_cnt >= 3: break
		var d_pd := allowed[pid] as PlantData
		if StarterShopService.get_plant_rarity(d_pd) == "epic" and epic_n >= 1: continue
		if not (pid in drafted):
			drafted.append(pid); d_cnt += 1
			if StarterShopService.get_plant_rarity(d_pd) == "epic": epic_n += 1

	var rest: Array[String] = []
	for pid in all_sorted:
		if allowed.has(pid) and not (pid in drafted):
			rest.append(pid)
	RunRngService.shuffle_array(rest, r)
	for pid in rest:
		if drafted.size() >= target_size:
			break
		var rp_pd := allowed[pid] as PlantData
		if StarterShopService.get_plant_rarity(rp_pd) == "epic" and epic_n >= 1:
			continue
		if StarterShopService.get_plant_rarity(rp_pd) == "epic":
			epic_n += 1
		drafted.append(pid)

	# 若选中紫卡升级株，保证前置底卡也在草案中（且遵循大脑禁区）
	var extra_bases: Array[String] = []
	for pid in drafted:
		var pd := allowed.get(pid, null) as PlantData
		if pd != null and pd.upgrade_from != "" and allowed.has(pd.upgrade_from) and not (pd.upgrade_from in drafted) and not (pd.upgrade_from in extra_bases):
			extra_bases.append(pd.upgrade_from)
	drafted.append_array(extra_bases)

	var out: Array[String] = []
	for pid in all_sorted:
		if pid in drafted:
			out.append(pid)
	return out


static func pick_valid_from_pool(trait_id: String, diff_id: String, pool_ids: Array[String], dr: Node, rng: RandomNumberGenerator = null) -> Array[String]:
	if dr == null or pool_ids.is_empty():
		return []
	var tr := BrainTraitCatalog.get_trait(trait_id)
	var rec: Array = tr.get("recommended", []) as Array
	var picks: Array[String] = []
	for rpid_v in rec:
		var rpid := str(rpid_v)
		if not (rpid in pool_ids):
			continue
		var pd := dr.call("get_plant", rpid) as PlantData
		if bool(StarterShopService.can_buy_starter_plant(trait_id, diff_id, picks, rpid, pd, dr)["ok"]):
			picks.append(rpid)
	var cands := pool_ids.duplicate()
	if rng != null:
		RunRngService.shuffle_array(cands, rng)
	var need_pass := not bool(StarterShopService.evaluate_starter_readiness(trait_id, picks, diff_id, dr)["can_start"])
	if need_pass:
		for pid in cands:
			var pd := dr.call("get_plant", pid) as PlantData
			if pd != null and pd.upgrade_from == "" and bool(StarterShopService.can_buy_starter_plant(trait_id, diff_id, picks, pid, pd, dr)["ok"]):
				picks.append(pid)
				if bool(StarterShopService.evaluate_starter_readiness(trait_id, picks, diff_id, dr)["can_start"]):
					break
	return picks


static func sanitize_against_pool(picks: Array[String], pool_ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for pid in picks:
		if pid in pool_ids:
			out.append(pid)
	return out


static func sync_hero_select_draft(ui: Control, dr: Node, reset_picks: bool) -> void:
	if ui == null: return
	var bid := str(ui.get("selected_brain_id")); var did := str(ui.get("selected_difficulty_id"))
	var picks: Array[String] = ui.get("selected_plants") as Array[String]
	if not bool(ui.get("draft_mode")):
		ui.set("_draft_pool", [] as Array[String])
		ui.set("selected_plants", StarterShopService.sanitize_picks(bid, did, picks, dr)); return
	var seed_input: LineEdit = ui.get("_seed_input") as LineEdit
	var sv: int = RunRngService.parse_seed(seed_input.text if seed_input != null else "")
	var rr_n := int(ui.get("_draft_reroll_n"))
	var rng: RandomNumberGenerator = RunRngService.derive_rng(sv, "starter_draft_" + bid, rr_n) if sv != 0 else null
	var pool := build_draft_pool(bid, did, dr, rng)
	ui.set("_draft_pool", pool)
	if reset_picks:
		ui.set("selected_plants", pick_valid_from_pool(bid, did, pool, dr, rng))
	else:
		ui.set("selected_plants", StarterShopService.sanitize_picks(bid, did, sanitize_against_pool(picks, pool), dr))
