extends RefCounted
class_name DuoSynergyEffects

## 新增 4 组双核共振芯片配置与实时战斗联动（与 DuoSynergyService 协同，零 Autoload 静态引用）

const EXTRA_DUOS := [
	{
		"id": "duo_solar_aegis", "title": "光能壁垒", "arch_name": "阳能×堡垒",
		"pair": ["solar", "fortress"], "tag_pair": ["producer", "defender"], "lab_cost": 135,
		"stat_label": "战斗中每收集 100☀，为生命比例最低的防御植物恢复 12% 最大生命（单场上限 25 次）",
	},
	{
		"id": "duo_blazing_spores", "title": "燃烧孢子", "arch_name": "菌潮×灰烬",
		"pair": ["swarm", "ash"], "tag_pair": ["mushroom", "bomber"], "lab_cost": 135,
		"stat_label": "菌菇植物在战斗中阵亡时，爆裂对 115px 敌人造成 140×(1+伤%) 火焰伤",
	},
	{
		"id": "duo_thorn_corridor", "title": "荆棘回廊", "arch_name": "堡垒×菌潮",
		"pair": ["fortress", "swarm"], "tag_pair": ["defender", "mushroom"], "lab_cost": 135,
		"stat_label": "被减速/定身僵尸啃食反伤或大蒜改道时，附加 2s 20% 易伤并造成 45×(1+伤%) 额外伤（2s 冷却）",
	},
	{
		"id": "duo_tempest_arc", "title": "雷磁导电", "arch_name": "寒冰×生态",
		"pair": ["control", "solar"], "tag_pair": ["frost", "support"], "lab_cost": 135,
		"stat_label": "雨雷积水或暴击命中带甲/减速敌时，向 150px 另 1 敌弹弧造成 65×(1+伤%) 电击伤（1.5s 冷却）",
	},
]

static var _solar_sun_acc: int = 0
static var _solar_aegis_procs: int = 0


static func reset_wave_counters() -> void:
	DuoSynergyEffectsExt.reset_wave_counters()
	_solar_sun_acc = 0
	_solar_aegis_procs = 0


static func _tree() -> SceneTree:
	var ml := Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func on_sun_collected(gm: Node, amount: int) -> void:
	DuoSynergyEffectsExt.on_sun_collected(gm, amount)
	if gm == null or amount <= 0 or _solar_aegis_procs >= 25 or not RunModifierHelper.has_duo(_rd(), "duo_solar_aegis"):
		return
	_solar_sun_acc += amount
	if _solar_sun_acc < 100:
		return
	var grid := gm.get("grid_manager") as Node
	if grid == null or not grid.has_method("get_all_plants"):
		return
	while _solar_sun_acc >= 100 and _solar_aegis_procs < 25:
		_solar_sun_acc -= 100
		var lowest: Node = null
		var low_ratio := 1.0
		for pv in (grid.call("get_all_plants") as Array):
			var p := pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if pd == null or not ("defender" in pd.tags):
				continue
			var mhp := maxf(1.0, float(p.get("max_effective_health")))
			var r := float(p.get("current_health")) / mhp
			if r < low_ratio:
				low_ratio = r
				lowest = p
		if lowest == null:
			break
		_solar_aegis_procs += 1
		var heal_amt := maxf(12.0, float(lowest.get("max_effective_health")) * 0.12)
		if lowest.has_method("heal_eco"):
			lowest.call("heal_eco", heal_amt)
		if lowest is Node2D:
			FeedbackFX.spawn_floating_text(gm, (lowest as Node2D).position + Vector2(0, -34), "☀壁垒 +%d" % int(round(heal_amt)), Color(0.55, 0.96, 0.58), 13)


static func on_plant_died(plant: Node, by_combat: bool) -> void:
	DuoSynergyEffectsExt.on_plant_died(plant, by_combat)
	if not by_combat or plant == null or not RunModifierHelper.has_duo(_rd(), "duo_blazing_spores"):
		return
	var pd := plant.get("plant_data") as PlantData
	var t := _tree()
	if pd == null or not ("mushroom" in pd.tags) or t == null:
		return
	var p2d := plant as Node2D
	if p2d == null:
		return
	var gp: Variant = plant.get("grid_pos")
	var row_i := int((gp as Vector2i).y) if gp is Vector2i else 0
	var dmg := 140.0 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
	for zv in ZombieSpatialCache.get_near_rows(t, row_i, 2):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 115.0:
			z.call("take_damage", dmg, "burn")
	if plant.get_parent() != null:
		FeedbackFX.spawn_ring_burst(plant.get_parent(), p2d.position, Color(1.0, 0.45, 0.18, 0.88), 92.0, 0.28)


static func on_thorn_proc(zb: Node, parent: Node) -> void:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return
	if not RunModifierHelper.has_duo(_rd(), "duo_thorn_corridor"):
		return
	if not (bool(zb.get("is_slowed")) or bool(zb.get("is_stunned"))):
		return
	var now_ms := BattleClock.now_ms()
	if now_ms - int(zb.get_meta("thorn_corridor_icd_ms", -99999)) < 2000:
		return
	zb.set_meta("thorn_corridor_icd_ms", now_ms)
	zb.set_meta("garlic_vuln_until", maxi(int(zb.get_meta("garlic_vuln_until", 0)), now_ms + 2000))
	zb.set_meta("garlic_vuln_mult", maxf(float(zb.get_meta("garlic_vuln_mult", 1.0)), 1.20))
	var dmg := 45.0 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
	zb.call("take_damage", dmg, "normal")
	var z2d := zb as Node2D
	if parent != null and z2d != null and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_hit_spark(parent, z2d.position + Vector2(0, -18), Color(0.62, 0.96, 0.44))


static func on_ash_detonate() -> void:
	DuoSynergyEffectsExt.on_ash_detonate()


static func on_projectile_hit(proj: Node, zombie: Node2D, is_crit: bool, final_damage: float = 0.0) -> void:
	DuoSynergyEffectsExt.on_projectile_hit(proj, zombie, final_damage, is_crit)
	if proj == null or zombie == null or not is_instance_valid(zombie) or not RunModifierHelper.has_duo(_rd(), "duo_tempest_arc"):
		return
	var t := _tree()
	if t == null:
		return
	var wet := is_crit
	if not wet:
		var env := t.get_first_node_in_group("environment_controller")
		var pri := str(env.get("current_primary")) if env != null else ""
		wet = pri in ["rain", "thunderstorm"]
		if not wet:
			var grid := t.get_first_node_in_group("grid_manager")
			if grid != null and grid.has_method("world_to_grid") and grid.has_method("get_terrain_at"):
				var gp := grid.call("world_to_grid", zombie.position) as Vector2i
				wet = int(grid.call("get_terrain_at", gp.y, gp.x)) == TerrainRule.TerrainType.WATER
	if not wet:
		return
	if float(zombie.get("current_armor_health")) <= 0.0 and not bool(zombie.get("is_slowed")):
		return
	var now_ms := BattleClock.now_ms()
	if now_ms - int(zombie.get_meta("tempest_icd_ms", -99999)) < 1500:
		return
	zombie.set_meta("tempest_icd_ms", now_ms)
	var row_i := int(zombie.call("get_row")) if zombie.has_method("get_row") else int(zombie.get("row"))
	var target: Node2D = null
	var best_d := 150.0
	for zv in ZombieSpatialCache.get_near_rows(t, row_i, 2):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and z != zombie and bool(z.get("is_active")):
			var d := z.position.distance_to(zombie.position)
			if d <= best_d:
				best_d = d
				target = z
	if target != null:
		var arc_dmg := 65.0 * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
		target.call("take_damage", arc_dmg, "electric")
		if proj.get_parent() != null and not (target.has_method("is_hidden_in_fog") and bool(target.call("is_hidden_in_fog"))):
			FeedbackFX.spawn_hit_spark(proj.get_parent(), target.position + Vector2(0, -18), Color(0.45, 0.94, 1.0))
