extends RefCounted
class_name CobAutoAimHelper

## 玉米加农炮自动索敌助手（零 Autoload 静态引用）
## 依据僵尸威胁权重与前进提前量，挑选 3x3 爆破价值最高的落点。

const MIN_FIRE_SCORE: float = 36.0
const DANGER_X: float = 460.0
const LEAD_SEC: float = 2.4
const HIGH_THREAT_TRAITS: Array[String] = ["gargantuar_smash", "ice_crusher", "catapult_siege", "disco_summon"]


static func find_best_target(tree: SceneTree, blast_radius: float) -> Dictionary:
	if tree == null:
		return {"found": false, "pos": Vector2.ZERO, "score": 0.0}
	var cands: Array[Dictionary] = []
	for zv in ZombieSpatialCache.get_all(tree):
		var z := zv as Node2D
		if not _is_valid_target(z):
			continue
		cands.append({
			"pos": _predict_pos(z),
			"raw_x": z.position.x,
			"w": _zombie_weight(z),
		})
	if cands.is_empty():
		return {"found": false, "pos": Vector2.ZERO, "score": 0.0}

	var eff_r: float = maxf(60.0, blast_radius * 0.85)
	var eff_r2: float = eff_r * eff_r
	var best_score: float = -1.0
	var best_pos: Vector2 = Vector2.ZERO
	var best_danger: bool = false
	for center in cands:
		var cp: Vector2 = center["pos"] as Vector2
		var score: float = 0.0
		var has_danger: bool = false
		for other in cands:
			var op: Vector2 = other["pos"] as Vector2
			if cp.distance_squared_to(op) <= eff_r2:
				score += float(other["w"])
				if float(other["raw_x"]) <= DANGER_X:
					has_danger = true
		if score > best_score:
			best_score = score
			best_pos = cp
			best_danger = has_danger

	if best_score >= MIN_FIRE_SCORE or best_danger:
		return {"found": true, "pos": best_pos, "score": best_score}
	return {"found": false, "pos": Vector2.ZERO, "score": best_score}


static func _is_valid_target(z: Node2D) -> bool:
	if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
		return false
	if z.position.x < 180.0 or z.position.x > 1220.0:
		return false
	if ZombieExtendedTraits.is_underground(z) or IZombiePotionCombat.is_cloaked(z):
		return false
	if ZombossBattleController.is_zomboss(z) and not ZombossBattleController.is_head_exposed(z):
		return false
	return true


static func _zombie_weight(z: Node2D) -> float:
	var zd: ZombieData = z.get("zombie_data") as ZombieData
	var w: float = 12.0
	if bool(z.get("is_boss")):
		w = 100.0
	elif zd != null and zd.trait_id in HIGH_THREAT_TRAITS:
		w = 50.0
	elif float(z.get("current_armor_health")) > 0.0 or (zd != null and zd.threat_cost >= 40):
		w = 25.0
	if z.position.x < 600.0:
		w += (600.0 - z.position.x) * 0.08
	return w


static func _predict_pos(z: Node2D) -> Vector2:
	if bool(z.get("is_eating")) or bool(z.get("is_stunned")):
		return z.position
	var spd: float = float(z.get("speed"))
	var sf: Variant = z.get("speed_factors")
	if sf != null and sf.has_method("get_product"):
		spd *= float(sf.call("get_product"))
	var px: float = clampf(z.position.x - maxf(0.0, spd) * LEAD_SEC, 220.0, 1200.0)
	return Vector2(px, z.position.y)
