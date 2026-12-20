extends RefCounted
class_name ProgressionGateService

## 跨模式统一的幕次/层数星阶与稀有度门禁服务（单一真相源，零 Autoload 静态引用）
## 方案 A：第 I 幕前段锁 1 阶 / 后段 ≤2 阶 / 第 II 幕 ≤3 阶 / 第 III 幕 ≤4 阶

const EARLY_ACT1_MAX_LAYER := 5
const CONVEYOR_UNLOCK_LAYER := 4


static func resolve_progress(rd: Node) -> Dictionary:
	if rd == null:
		return {"act": 1, "local_layer": 1, "global_wave": 1, "is_travel": false}
	if TravelRunService.is_active(rd):
		return {"act": 3, "local_layer": BalanceCurveService.LAYERS_PER_ACT, "global_wave": 36, "is_travel": true}
	var per_act := maxi(1, BalanceCurveService.LAYERS_PER_ACT)
	var cur_act := clampi(int(rd.get("current_act")), 1, 3)
	var cur_wave := maxi(1, int(rd.get("current_wave")))
	var act := maxi(cur_act, clampi(int((cur_wave - 1) / per_act) + 1, 1, 3))
	var local_layer := ((cur_wave - 1) % per_act) + 1
	var cmap_v: Variant = rd.get("current_map")
	if cmap_v is Dictionary:
		var cmap := cmap_v as Dictionary
		var pending_nd: Variant = cmap.get("pending_node", null)
		if pending_nd is MapNode:
			var mn := pending_nd as MapNode
			if mn.col > 0:
				act = clampi(maxi(cur_act, mn.act_index), 1, 3)
				local_layer = mn.col
				cur_wave = (act - 1) * per_act + local_layer
	if act > int((cur_wave - 1) / per_act) + 1:
		local_layer = 1
		cur_wave = (act - 1) * per_act + 1
	return {"act": act, "local_layer": local_layer, "global_wave": cur_wave, "is_travel": false}


static func get_tier_cap_for(act: int, local_layer: int, is_travel: bool = false) -> int:
	if is_travel or act >= 3:
		return PlantGrowthService.MAX_TIER
	if act == 2:
		return mini(3, PlantGrowthService.MAX_TIER)
	if local_layer > EARLY_ACT1_MAX_LAYER:
		return 2
	return 1


static func get_tier_cap(rd: Node = null) -> int:
	var p := resolve_progress(rd)
	return get_tier_cap_for(int(p["act"]), int(p["local_layer"]), bool(p["is_travel"]))


static func get_pod_tier_cap(rd: Node = null) -> int:
	## 付费培养舱保留 1→2 进阶入口（兼容早期构筑投资），阻断第 I 幕跨阶直冲 3/4 阶
	return maxi(2, get_tier_cap(rd))


static func get_conveyor_bonus_chance(act: int, local_layer: int, is_travel: bool = false) -> float:
	if is_travel or act >= 3:
		return 0.35
	if act == 2:
		return 0.25
	if local_layer > EARLY_ACT1_MAX_LAYER:
		return 0.10
	return 0.0


static func get_conveyor_max_sun_cost(act: int, local_layer: int, is_travel: bool = false) -> int:
	if is_travel or act >= 2:
		return 9999
	if local_layer > EARLY_ACT1_MAX_LAYER:
		return 225
	return 175


static func get_conveyor_unlock_layer() -> int:
	return CONVEYOR_UNLOCK_LAYER


static func is_plant_rarity_allowed(rd: Node, rarity: String) -> bool:
	var p := resolve_progress(rd)
	return is_plant_rarity_allowed_for(int(p["act"]), int(p["local_layer"]), rarity, bool(p["is_travel"]))


static func is_plant_rarity_allowed_for(act: int, local_layer: int, rarity: String, is_travel: bool = false) -> bool:
	if is_travel or act >= 2:
		return true
	match rarity:
		"common", "rare":
			return true
		"epic":
			return local_layer > EARLY_ACT1_MAX_LAYER
		"legend":
			return false
		_:
			return true


static func is_item_rarity_allowed(rd: Node, rarity: String) -> bool:
	var p := resolve_progress(rd)
	if bool(p["is_travel"]) or int(p["act"]) >= 2:
		return true
	if rarity == "epic":
		return int(p["local_layer"]) > EARLY_ACT1_MAX_LAYER
	return true


static func get_slot_plant_tier(rd: Node, match_count: int) -> int:
	if match_count >= 3 and get_tier_cap(rd) >= 2:
		return 2
	return 1
