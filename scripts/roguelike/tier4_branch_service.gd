extends RefCounted
class_name Tier4BranchService

## 核心 4 株植物 4 阶二选一机制分支配置与战斗运行时改写（复用 TIER_TRAITS，零 Autoload 静态引用）

const BRANCHES := {
	"peashooter": {
		"a": {"title": "重型穿透", "desc": "4阶A：穿透 2 敌，阳光-50"},
		"b": {"title": "重炮破甲", "desc": "4阶B：攻速×0.78，伤害×1.55，对甲×1.35并附带80px溅射"},
	},
	"sunflower": {
		"a": {"title": "烈阳丰收", "desc": "4阶A：80%双产阳光，消耗降至25☀"},
		"b": {"title": "战斗向阳", "desc": "4阶B：45%双产阳光，每次产阳射出一发高伤光弹攻击同行首敌"},
	},
	"wallnut": {
		"a": {"title": "再生铁壁", "desc": "4阶A：反伤48，每4s回血6%，消耗25☀"},
		"b": {"title": "爆裂坚果", "desc": "4阶B：反伤32；被啃死时135px炎爆(至少240伤)并定身1.0s"},
	},
	"snow_pea": {
		"a": {"title": "极寒暴雪", "desc": "4阶A：105px大溅射55%伤且减速更久"},
		"b": {"title": "碎冰穿刺", "desc": "4阶B：穿透1敌，对已减速/定身目标伤害×1.45（60px小溅射）"},
	},
}


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func get_supported_ids() -> Array[String]:
	return ["peashooter", "sunflower", "wallnut", "snow_pea"]


static func has_branches(plant_id: String) -> bool:
	return BRANCHES.has(plant_id)


static func get_branch(rd: Node, plant_id: String) -> String:
	var raw: Variant = RunModifierHelper.get_mods(_rd(rd)).get("tier4_branches", {})
	if raw is Dictionary:
		var b := str((raw as Dictionary).get(plant_id, "a"))
		return "b" if b == "b" else "a"
	return "a"


static func set_branch(rd: Node, plant_id: String, branch: String) -> void:
	var target_rd := _rd(rd)
	if target_rd == null or not BRANCHES.has(plant_id):
		return
	var map: Dictionary = (RunModifierHelper.get_mods(target_rd).get("tier4_branches", {}) as Dictionary).duplicate(true)
	map[plant_id] = "b" if branch == "b" else "a"
	RunModifierHelper.set_mod(target_rd, "tier4_branches", map)


static func get_branch_info(plant_id: String, branch: String) -> Dictionary:
	var entry := BRANCHES.get(plant_id, {}) as Dictionary
	return (entry.get("b" if branch == "b" else "a", {}) as Dictionary).duplicate(true)


static func get_effective_trait(rd: Node, plant_id: String, tier: int) -> Dictionary:
	if tier >= 4 and has_branches(plant_id) and get_branch(rd, plant_id) == "b":
		return get_branch_info(plant_id, "b")
	return PlantGrowthService.get_tier_trait(plant_id, tier)


static func get_plant_stat_mult(plant: Node, stat: String, rd: Node = null) -> float:
	if plant == null or int(plant.get("star_level")) < 4:
		return 1.0
	var pd := plant.get("plant_data") as PlantData
	if pd == null or pd.plant_id != "peashooter" or get_branch(rd, "peashooter") != "b":
		return 1.0
	if stat == "attack_cooldown":
		return 1.28
	if stat == "attack_damage":
		return 1.55
	return 1.0


static func apply_projectile_traits(plant: Node, pea: ProjectileBase, rd: Node = null) -> bool:
	if plant == null or pea == null or int(plant.get("star_level")) < 4:
		return false
	var pd := plant.get("plant_data") as PlantData
	if pd == null:
		return false
	if pd.plant_id == "peashooter" and get_branch(rd, "peashooter") == "b":
		pea.pierce_remaining = 0
		pea.armor_damage_mult = 1.35
		pea.splash_radius = 80.0
		pea.splash_damage_ratio = 0.40
		return true
	if pd.plant_id == "snow_pea" and get_branch(rd, "snow_pea") == "b":
		pea.pierce_remaining = 1
		pea.splash_radius = 60.0
		pea.splash_damage_ratio = 0.30
		pea.splash_slow = pd.slow_effect
		pea.slow_duration = 3.0 * WeatherAdaptability.get_slow_dur_mult(plant)
		pea.set_meta("slowed_bonus_mult", 1.45)
		return true
	return false


static func get_sunflower_double_chance(plant: Node, default_chance: float, rd: Node = null) -> float:
	if plant == null or int(plant.get("star_level")) < 4:
		return default_chance
	var pd := plant.get("plant_data") as PlantData
	if pd != null and pd.plant_id == "sunflower" and get_branch(rd, "sunflower") == "b":
		return 0.45
	return default_chance


static func on_sunflower_produced(plant: Node, sun_amount: int, rd: Node = null) -> void:
	if plant == null or int(plant.get("star_level")) < 4 or not plant.is_inside_tree():
		return
	var pd := plant.get("plant_data") as PlantData
	if pd == null or pd.plant_id != "sunflower" or get_branch(rd, "sunflower") != "b":
		return
	var t := plant.get_tree()
	var p2d := plant as Node2D
	if t == null or p2d == null:
		return
	var gp: Variant = plant.get("grid_pos")
	var row_i := int((gp as Vector2i).y) if gp is Vector2i else 0
	var best: Node2D = null
	var best_x := 99999.0
	for zv in ZombieSpatialCache.get_in_row(t, row_i):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.x > p2d.position.x and z.position.x < best_x:
			best_x = z.position.x
			best = z
	if best != null:
		var dmg := float(sun_amount) * 1.6 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
		best.call("take_damage", dmg, "normal")
		if plant.get_parent() != null:
			FeedbackFX.spawn_hit_spark(plant.get_parent(), best.position + Vector2(0, -18), Color(1.0, 0.90, 0.25))


static func is_wallnut_burst(plant: Node, rd: Node = null) -> bool:
	if plant == null or int(plant.get("star_level")) < 4:
		return false
	var pd := plant.get("plant_data") as PlantData
	return pd != null and pd.plant_id == "wallnut" and get_branch(rd, "wallnut") == "b"


static func on_wallnut_died(plant: Node, by_combat: bool, rd: Node = null) -> void:
	if not by_combat or not is_wallnut_burst(plant, rd) or not plant.is_inside_tree():
		return
	var t := plant.get_tree()
	var p2d := plant as Node2D
	if t == null or p2d == null:
		return
	var gp: Variant = plant.get("grid_pos")
	var row_i := int((gp as Vector2i).y) if gp is Vector2i else 0
	var dmg := maxf(240.0, float(plant.get("max_effective_health")) * 0.45)
	for zv in ZombieSpatialCache.get_near_rows(t, row_i, 2):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 135.0:
			z.call("take_damage", dmg, "burn")
			if is_instance_valid(z) and bool(z.get("is_active")):
				BuildCombatEngine.apply_stun_to_zombie(z, 1.0, "wallnut_burst")
	if plant.get_parent() != null:
		FeedbackFX.spawn_ring_burst(plant.get_parent(), p2d.position, Color(1.0, 0.56, 0.18, 0.92), 120.0, 0.30)
