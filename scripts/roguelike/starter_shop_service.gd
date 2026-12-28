extends RefCounted
class_name StarterShopService

## 统一金币 + 稀有度分层开局补给台规则服务（无 Autoload 静态引用，严守 <=240 行）

const BASE_STARTER_GOLD := 125
const MIN_STARTER_PICKS := 2
const MAX_STARTER_PICKS := 5
const DIFF_STARTER_GOLD_BONUS := {"casual": 20, "normal": 0, "hard": -10, "nightmare": -15}
const RARITY_ORDER := ["common", "rare", "epic", "legend"]
const RARITY_META := {
	"common": {"label": "绿卡", "short": "绿", "rank": 0, "color": Color(0.42, 0.92, 0.45)},
	"rare": {"label": "蓝卡", "short": "蓝", "rank": 1, "color": Color(0.40, 0.82, 1.00)},
	"epic": {"label": "紫卡", "short": "紫", "rank": 2, "color": Color(0.80, 0.48, 1.00)},
	"legend": {"label": "传奇", "short": "传", "rank": 3, "color": Color(1.00, 0.80, 0.24)},
}


static func _dr(dr: Node = null) -> Node:
	if dr != null:
		return dr
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if ml else null


static func _get_plant(plant_id: String, dr: Node = null) -> PlantData:
	var reg := _dr(dr)
	return reg.call("get_plant", plant_id) as PlantData if (reg != null and reg.has_method("get_plant")) else null


static func get_rarity_meta(rarity: String) -> Dictionary:
	return (RARITY_META.get(rarity, RARITY_META["common"]) as Dictionary).duplicate()


static func get_plant_rarity(pd: PlantData) -> String:
	if pd == null:
		return "common"
	var r: String = pd.rarity
	return r if RARITY_META.has(r) else "common"


static func get_starter_budget(trait_id: String, diff_id: String = "normal") -> int:
	var t := BrainTraitCatalog.get_trait(trait_id)
	return maxi(80, BASE_STARTER_GOLD + int(DIFF_STARTER_GOLD_BONUS.get(diff_id, 0)) + int(t.get("starting_gold_bonus", 0)))


static func get_plant_starter_price(pd: PlantData) -> int:
	return maxi(15, pd.shop_price) if pd != null else 25


static func get_spent_gold(selected_plants: Array, dr: Node = null) -> int:
	var spent := 0
	for pid_v in selected_plants:
		var pd := _get_plant(str(pid_v), dr)
		if pd != null:
			spent += get_plant_starter_price(pd)
	return spent


static func get_remaining_gold(trait_id: String, diff_id: String, selected_plants: Array, dr: Node = null) -> int:
	return get_starter_budget(trait_id, diff_id) - get_spent_gold(selected_plants, dr)


static func can_buy_starter_plant(trait_id: String, diff_id: String, current_picks: Array, plant_id: String, pd: PlantData, dr: Node = null) -> Dictionary:
	if pd == null:
		return {"ok": false, "reason": "无效植物"}
	if current_picks.size() >= MAX_STARTER_PICKS:
		return {"ok": false, "reason": "开局最多选 %d 株" % MAX_STARTER_PICKS}
	if not BrainTraitCatalog.is_plant_allowed(trait_id, pd):
		return {"ok": false, "reason": "当前大脑禁用产阳"}

	var counts: Dictionary = {}
	var dup_kinds := 0
	for p_v in current_picks:
		var sp := str(p_v)
		counts[sp] = int(counts.get(sp, 0)) + 1
	for k in counts:
		if int(counts[k]) >= 2:
			dup_kinds += 1
	var same_cnt := int(counts.get(plant_id, 0))
	if same_cnt >= 1:
		if not BrainTraitCatalog.allows_duplicate_pick(trait_id):
			return {"ok": false, "reason": "开局每种植物限购 1 份"}
		if same_cnt >= 2:
			return {"ok": false, "reason": "同名卡最多 2 张"}
		if dup_kinds >= 1:
			return {"ok": false, "reason": "仅允许 1 种植物重选"}

	if pd.upgrade_from != "" and not (pd.upgrade_from in current_picks):
		var base_pd := _get_plant(pd.upgrade_from, dr)
		var b_name := base_pd.plant_name if base_pd != null else pd.upgrade_from
		return {"ok": false, "reason": "需先购入前置底卡【%s】" % b_name}

	var price := get_plant_starter_price(pd)
	var rem := get_remaining_gold(trait_id, diff_id, current_picks, dr)
	if price > rem:
		return {"ok": false, "reason": "金币不足（需 %dG / 剩 %dG）" % [price, rem]}
	return {"ok": true, "reason": ""}


static func remove_starter_plant(current_picks: Array, remove_idx: int, dr: Node = null) -> Dictionary:
	var cleaned: Array[String] = []
	for i in range(current_picks.size()):
		if i != remove_idx:
			cleaned.append(str(current_picks[i]))
	var cascade_names: Array[String] = []
	var changed := true
	while changed:
		changed = false
		var next_picks: Array[String] = []
		for pid in cleaned:
			var pd := _get_plant(pid, dr)
			if pd != null and pd.upgrade_from != "" and not (pd.upgrade_from in cleaned):
				cascade_names.append(pd.plant_name)
				changed = true
			else:
				next_picks.append(pid)
		cleaned = next_picks
	return {"picks": cleaned, "cascade_removed": cascade_names}


static func sanitize_picks(trait_id: String, diff_id: String, picks: Array, dr: Node = null) -> Array[String]:
	var cleaned: Array[String] = []
	for pid_v in picks:
		var pid := str(pid_v)
		var pd := _get_plant(pid, dr)
		if pd == null:
			continue
		if bool(can_buy_starter_plant(trait_id, diff_id, cleaned, pid, pd, dr)["ok"]):
			cleaned.append(pid)
	return cleaned


static func _is_combat_opener(pd: PlantData) -> bool:
	return pd != null and (pd.plant_type in ["attacker", "trap"] or pd.plant_id in ["squash", "chomper"])


static func calc_base_opening_sun(sun_eff: float, start_sun_bonus: int, diff_sun: int, extra_delta: int = 0) -> int:
	return maxi(50, int(round(50.0 * (1.0 + sun_eff))) + start_sun_bonus + diff_sun + extra_delta)


static func evaluate_starter_readiness(trait_id: String, selected_plants: Array, diff_id: String, dr: Node = null) -> Dictionary:
	var budget := get_starter_budget(trait_id, diff_id)
	var spent := get_spent_gold(selected_plants, dr)
	var rem := budget - spent
	var t := BrainTraitCatalog.get_trait(trait_id)
	var diff_sun := int(DifficultyConfig.get_tier(diff_id).get("sun_bonus", 0))
	var sun_eff := float((t.get("stat_mods", {}) as Dictionary).get("sun_efficiency", 0.0))
	if trait_id != "warlord" and not selected_plants.is_empty():
		var syn_deck: Array = []
		for pid_v in selected_plants:
			syn_deck.append({"plant_id": str(pid_v), "star": 1})
		var syn_b: Dictionary = StatPipeline.get_tag_synergy_bonuses(syn_deck, []).get("bonuses", {}) as Dictionary
		sun_eff += float(syn_b.get("sun_efficiency", 0.0))
	var start_sun := calc_base_opening_sun(sun_eff, int(t.get("starting_sun_bonus", 0)), diff_sun)

	if selected_plants.size() < MIN_STARTER_PICKS:
		return {
			"can_start": false, "level": "pending", "color": Color(0.95, 0.85, 0.45),
			"text": "还需选购 %d 株（结余 %dG）" % [MIN_STARTER_PICKS - selected_plants.size(), rem],
			"remaining_gold": rem, "start_sun": start_sun,
		}
	var has_prod := false
	var has_atk := false
	var min_base_cost := 999
	for pid_v in selected_plants:
		var pd := _get_plant(str(pid_v), dr)
		if pd == null:
			continue
		if "producer" in pd.tags:
			has_prod = true
		if _is_combat_opener(pd):
			has_atk = true
		if pd.upgrade_from == "":
			min_base_cost = mini(min_base_cost, pd.sun_cost)
	if not has_atk:
		return {
			"can_start": false, "level": "danger", "color": Color(1.0, 0.48, 0.36),
			"text": "缺少攻击/陷阱植物",
			"remaining_gold": rem, "start_sun": start_sun,
		}
	if min_base_cost < 999 and min_base_cost > start_sun:
		return {
			"can_start": false, "level": "danger", "color": Color(1.0, 0.42, 0.36),
			"text": "费用过高：最低 %d > 开局 %d 阳光" % [min_base_cost, start_sun],
			"remaining_gold": rem, "start_sun": start_sun,
		}
	if not has_prod and trait_id != "warlord":
		return {
			"can_start": true, "level": "warn", "color": Color(1.0, 0.84, 0.32),
			"text": "缺产阳（可出发）· 开局 %d · 结转 %dG" % [start_sun, rem],
			"remaining_gold": rem, "start_sun": start_sun,
		}
	return {
		"can_start": true, "level": "good", "color": Color(0.55, 0.96, 0.48),
		"text": "可出战 · 开局 %d · 结转 %dG" % [start_sun, rem],
		"remaining_gold": rem, "start_sun": start_sun,
	}


static func get_sorted_pool_ids(rarity_filter: String = "all", dr: Node = null) -> Array[String]:
	var all_ids := BrainTraitCatalog.PLANT_POOL_ORDER.duplicate()
	var reg := _dr(dr)
	if reg != null and reg.has_method("get_all_plant_ids"):
		for pid_v in (reg.call("get_all_plant_ids") as Array):
			var sp := str(pid_v)
			if not (sp in all_ids):
				all_ids.append(sp)
	var entries: Array[Dictionary] = []
	for pid_v in all_ids:
		var pid := str(pid_v)
		var pd := _get_plant(pid, reg)
		if pd == null or not UnlockService.is_plant_unlocked(pid):
			continue
		var r := get_plant_rarity(pd)
		if rarity_filter != "all" and r != rarity_filter:
			continue
		var rank := int((RARITY_META.get(r, RARITY_META["common"]) as Dictionary).get("rank", 0))
		entries.append({"id": pid, "rank": rank, "price": get_plant_starter_price(pd)})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["rank"]) != int(b["rank"]):
			return int(a["rank"]) < int(b["rank"])
		return int(a["price"]) < int(b["price"])
	)
	var out: Array[String] = []
	for e in entries:
		out.append(str(e["id"]))
	return out


static func pick_random_starter(trait_id: String, diff_id: String, dr: Node = null) -> Array[String]:
	var reg := _dr(dr)
	var pool := get_sorted_pool_ids("all", reg)
	var picks: Array[String] = []
	var atk_pool: Array[String] = []
	for pid in pool:
		var pd := _get_plant(pid, reg)
		if pd != null and _is_combat_opener(pd) and pd.upgrade_from == "" and BrainTraitCatalog.is_plant_allowed(trait_id, pd):
			atk_pool.append(pid)
	if not atk_pool.is_empty():
		var first := atk_pool[randi() % atk_pool.size()]
		if bool(can_buy_starter_plant(trait_id, diff_id, picks, first, _get_plant(first, reg), reg)["ok"]):
			picks.append(first)
	var target_n := randi_range(2, 4)
	var attempts := 0
	while picks.size() < target_n and attempts < 80 and not pool.is_empty():
		attempts += 1
		var pid := pool[randi() % pool.size()]
		var pd := _get_plant(pid, reg)
		if bool(can_buy_starter_plant(trait_id, diff_id, picks, pid, pd, reg)["ok"]):
			picks.append(pid)
	return picks
