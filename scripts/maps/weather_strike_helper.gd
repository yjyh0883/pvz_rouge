extends RefCounted
class_name WeatherStrikeHelper

## 雷暴落雷（优先劈击金属护甲 + 水坑感电溅射）、冰雹砸击与光源采集助手（严守 <=160 行无 Autoload）


static func sample_lights(gm: GameManager, max_lights: int) -> Dictionary:
	var packed: Array[Vector3] = []
	var fog_lights: Array[Vector3] = []
	if gm == null:
		return {"packed": packed, "fog_lights": fog_lights}
	var grid := gm.grid_manager
	var lm := WeatherTrinketHelper.get_light_radius_mult()
	var tier_plantern: Array[Vector3] = []
	var tier_plantern_fog: Array[Vector3] = []
	var tier_torch: Array[Vector3] = []
	var tier_torch_fog: Array[Vector3] = []
	var tier_sun: Array[Vector3] = []
	var tier_sun_fog: Array[Vector3] = []
	var tier_other: Array[Vector3] = []
	if grid:
		for p_v in grid.get_all_plants():
			var plant := p_v as PlantBase
			if plant == null or not is_instance_valid(plant) or not bool(plant.is_active):
				continue
			var pid := plant.plant_data.plant_id if plant.plant_data else ""
			if pid == "plantern":
				tier_plantern.append(Vector3(plant.position.x, plant.position.y, EcoAuraHelper.get_plantern_blackout_radius(plant)))
				tier_plantern_fog.append(Vector3(plant.position.x, plant.position.y, EcoAuraHelper.get_plantern_fog_radius(plant)))
			elif pid == "torchwood":
				tier_torch.append(Vector3(plant.position.x, plant.position.y, 155.0 * lm))
				tier_torch_fog.append(Vector3(plant.position.x, plant.position.y, 220.0 * lm))
			elif pid in ["sunflower", "sun_shroom"]:
				tier_sun.append(Vector3(plant.position.x, plant.position.y, 115.0 * lm))
				tier_sun_fog.append(Vector3(plant.position.x, plant.position.y, 130.0 * lm))
			else:
				tier_other.append(Vector3(plant.position.x, plant.position.y, 82.0))
	for bucket: Array[Vector3] in [tier_plantern, tier_torch, tier_sun, tier_other]:
		for v in bucket:
			if packed.size() >= max_lights:
				break
			packed.append(v)
	for fbucket: Array[Vector3] in [tier_plantern_fog, tier_torch_fog, tier_sun_fog]:
		for fv in fbucket:
			fog_lights.append(fv)
	for child in gm.get_children():
		if packed.size() >= max_lights:
			break
		if child is Sun and is_instance_valid(child):
			packed.append(Vector3(child.position.x, child.position.y, 82.0))
	return {"packed": packed, "fog_lights": fog_lights}


static func select_lightning_target(tree: SceneTree, gm: GameManager) -> Dictionary:
	var metal_z := _find_metal_target(tree)
	if metal_z != null:
		return {"pos": (metal_z as Node2D).position + Vector2(randf_range(-10.0, 10.0), 0.0), "kind": "metal_zombie", "node": metal_z}
	var active_z: Array[Node2D] = []
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.x > 160.0 and z.position.x < 1200.0:
				active_z.append(z)
	var active_p: Array[Node2D] = []
	if gm != null and gm.grid_manager != null:
		for pv in gm.grid_manager.get_all_plants():
			var p := pv as Node2D
			if p != null and is_instance_valid(p) and bool(p.get("is_active")):
				active_p.append(p)
	if not active_z.is_empty() and (active_p.is_empty() or randf() < 0.68):
		var zt := active_z[randi() % active_z.size()]
		return {"pos": zt.position + Vector2(randf_range(-12.0, 12.0), 0.0), "kind": "zombie", "node": zt}
	if not active_p.is_empty():
		var pt := active_p[randi() % active_p.size()]
		return {"pos": pt.position, "kind": "plant", "node": pt}
	return {"pos": Vector2(randf_range(340.0, 1060.0), randf_range(160.0, 580.0)), "kind": "ground", "node": null}


static func build_lightning_strike(tree: SceneTree, gm: GameManager, soil: SoilEcologyService, strike_count: int, forced_pos: Vector2 = Vector2(-1.0, -1.0)) -> Array[Array]:
	var target_info := {"pos": forced_pos, "kind": "ground", "node": null} if forced_pos.x >= 0.0 else select_lightning_target(tree, gm)
	var strike_pos := target_info["pos"] as Vector2
	var x0 := strike_pos.x
	var end_y := strike_pos.y
	var rod := EcoAuraHelper.find_lightning_rod(gm.grid_manager if gm else null, strike_pos) as Node2D
	var z_rod: Node2D = null
	if rod != null:
		x0 = rod.position.x
		end_y = rod.position.y
	else:
		z_rod = ZombieMechanicTraits.intercept_lightning_in_row(tree, strike_pos) as Node2D
		if z_rod != null:
			x0 = z_rod.position.x
			end_y = z_rod.position.y
	var pts: Array = [Vector2(x0, 0.0)]
	var cur := Vector2(x0, 0.0)
	var segs: Array[Array] = []
	for i in range(6):
		var py := lerpf(0.0, end_y, float(i + 1) / 6.0)
		cur = Vector2(lerpf(cur.x, x0, 0.45) + randf_range(-34.0, 34.0), py)
		pts.append(cur)
		if i in [2, 4] and randf() < 0.75:
			var b1 := cur + Vector2(randf_range(-55.0, 55.0), 46.0)
			segs.append([cur, b1, b1 + Vector2(randf_range(-35.0, 35.0), 42.0)])
	segs.insert(0, pts)
	if rod != null and rod.has_method("on_lightning_absorbed"):
		var chain := rod.call("on_lightning_absorbed", tree, gm, soil) as Array
		if chain.size() >= 2:
			segs.append(chain)
	elif z_rod == null:
		_resolve_strike_impact(tree, gm, soil, Vector2(x0, end_y), target_info.get("node", null) as Node2D, str(target_info.get("kind", "ground")), strike_count)
	_trigger_storm_bell_conduction(tree, gm, soil, Vector2(x0, end_y))
	Sfx.play("thunder_strike", 0.06, -3.0)
	return segs


static func _resolve_strike_impact(tree: SceneTree, gm: GameManager, soil: SoilEcologyService, impact_pos: Vector2, hinted_node: Node2D, _kind: String, _strike_count: int) -> void:
	var grid := gm.grid_manager if gm else null
	var hit_z: Array[Node2D] = []
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and (z == hinted_node or z.position.distance_to(impact_pos) <= 64.0):
				hit_z.append(z)
	if not hit_z.is_empty():
		var primary_z := hinted_node if (hinted_node != null and hinted_node in hit_z) else hit_z[0]
		_apply_lightning_damage(tree, gm, soil, primary_z)
		for other in hit_z:
			if other != primary_z and is_instance_valid(other) and bool(other.get("is_active")):
				other.call("take_damage", 48.0, "electric")
	if grid != null:
		var gp := grid.world_to_grid(impact_pos)
		if gp.x >= 0 and gp.x < GridManager.COLS and gp.y >= 0 and gp.y < GridManager.ROWS:
			var plant := grid.get_bite_target_at(gp.y, gp.x)
			if plant != null and is_instance_valid(plant) and bool(plant.get("is_active")):
				_apply_plant_lightning(gm, grid, gp, plant)
	if gm != null:
		FeedbackFX.spawn_ring_burst(gm, impact_pos, Color(0.56, 0.92, 1.0, 0.85), 62.0, 0.28)


static func _apply_plant_lightning(gm: GameManager, grid: GridManager, gp: Vector2i, plant: Node2D) -> void:
	var umb := EcoAuraHelper.find_covering_umbrella(grid, gp.y, gp.x)
	if umb != null:
		if gm != null:
			FeedbackFX.spawn_floating_text(gm, plant.position + Vector2(0, -48), "挡雷", Color(0.55, 0.96, 1.0), 14)
		return
	if grid.get_terrain_at(gp.y, gp.x) == TerrainRule.TerrainType.POWER_TILE:
		if plant.has_method("heal_eco"):
			plant.call("heal_eco", 25.0)
		if gm != null:
			FeedbackFX.spawn_floating_text(gm, plant.position + Vector2(0, -48), "充能", Color(0.45, 1.0, 0.72), 14)
		return
	var pd := plant.get("plant_data") as PlantData
	var dmg := 12.0 if (pd != null and pd.plant_id in ["wallnut", "tall_nut", "pumpkin"]) else 24.0
	if plant.has_method("take_eco_damage"):
		plant.call("take_eco_damage", dmg, "electric")
	elif plant.has_method("take_damage"):
		plant.call("take_damage", dmg)
	if gm != null:
		FeedbackFX.spawn_floating_text(gm, plant.position + Vector2(0, -46), "雷击-%d" % int(dmg), Color(1.0, 0.84, 0.32), 14)


static func _find_metal_target(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var cands: Array[Node] = []
	for z_v in tree.get_nodes_in_group("zombies"):
		var z := z_v as Node
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var zd := z.get("zombie_data") as ZombieData
		if zd != null and zd.zombie_id in ["bucket", "frost_bucket", "screendoor", "football", "zomboni", "ladder", "catapult", "bobsled"] and float(z.get("current_armor_health")) > 0.0:
			cands.append(z)
	return cands[randi() % cands.size()] if not cands.is_empty() else null


static func _apply_lightning_damage(tree: SceneTree, gm: GameManager, soil: SoilEcologyService, target: Node2D) -> void:
	var grid := gm.grid_manager if gm else null
	var wet_mult := 1.0
	if grid != null and soil != null:
		var gp := grid.world_to_grid(target.position)
		if int(soil.get_cell_state(gp.y, gp.x).get("puddle_level", 0)) >= 1 or grid.get_terrain_at(gp.y, gp.x) == TerrainRule.TerrainType.WATER:
			wet_mult = 1.5
	var zd := target.get("zombie_data") as ZombieData
	var is_metal := zd != null and zd.zombie_id in ["bucket", "frost_bucket", "screendoor", "football", "zomboni", "ladder", "catapult", "bobsled"] and float(target.get("current_armor_health")) > 0.0
	var base_dmg := 120.0 if is_metal else 75.0
	target.call("take_damage", base_dmg * wet_mult, "electric")
	if is_instance_valid(target) and bool(target.get("is_active")) and target.has_method("apply_stun"):
		target.call("apply_stun", 0.9 if is_metal else 0.6, "lightning")
	if wet_mult > 1.2 and gm != null:
		FeedbackFX.spawn_floating_text(gm, target.position + Vector2(0, -56), "水坑感电", Color(0.48, 0.92, 1.0), 15)
		if tree == null:
			return
		for z_v in tree.get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and z != target and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(target.position) <= 105.0:
				z.call("take_damage", 55.0, "electric")


static func drop_hail_impact(tree: SceneTree, gm: GameManager, fx: WeatherFxHelper, forced_cell: Vector2i = Vector2i(-1, -1)) -> void:
	if gm == null or gm.grid_manager == null:
		return
	var r := forced_cell.y if forced_cell.y >= 0 else (randi() % GridManager.ROWS)
	var c := forced_cell.x if forced_cell.x >= 0 else randi_range(1, GridManager.COLS - 2)
	var wpos := gm.grid_manager.grid_to_world(r, c)
	if ZombieMechanicTraits.try_block_hail_at(tree, wpos):
		if fx != null: fx.spawn_hail_impact(wpos + Vector2(0.0, -24.0))
		return
	var umb := EcoAuraHelper.find_covering_umbrella(gm.grid_manager, r, c)
	if umb != null:
		if fx != null:
			fx.spawn_hail_impact(wpos + Vector2(0.0, -26.0))
		if umb.has_method("on_hail_intercepted"):
			umb.call("on_hail_intercepted", wpos)
		return
	if fx != null:
		fx.spawn_hail_impact(wpos)
	var plant := gm.grid_manager.get_bite_target_at(r, c)
	if plant != null and is_instance_valid(plant) and bool(plant.get("is_active")):
		var pd := plant.get("plant_data") as PlantData
		if pd != null and not (pd.plant_id in ["potato_mine", "spikeweed"]) and not DlcItemEffects.is_hail_immune():
			var dmg := 10.0 if pd.plant_id in ["wallnut", "tall_nut", "pumpkin"] else 20.0
			if plant.has_method("take_eco_damage"):
				plant.call("take_eco_damage", dmg, "hail")
		return
	if tree == null:
		return
	for z_v in tree.get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(wpos) <= 58.0:
			z.call("take_damage", 35.0, "ice")
			if WeatherTrinketHelper.has_item("frost_thermos"):
				if is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("apply_slow"):
					z.call("apply_slow", 0.45, 2.5)
				for other_v in tree.get_nodes_in_group("zombies"):
					var other := other_v as Node2D
					if other != null and other != z and is_instance_valid(other) and bool(other.get("is_active")) and other.position.distance_to(wpos) <= 90.0:
						other.call("take_damage", 35.0, "ice")
						if is_instance_valid(other) and bool(other.get("is_active")) and other.has_method("apply_slow"):
							other.call("apply_slow", 0.35, 2.5)
				FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.50, 0.92, 1.0, 0.85), 90.0, 0.28)
			break


static func _trigger_storm_bell_conduction(tree: SceneTree, gm: GameManager, soil: SoilEcologyService, origin: Vector2) -> void:
	if not WeatherTrinketHelper.has_item("storm_copper_bell"):
		return
	var sun_gain := WeatherTrinketHelper.consume_storm_bell_sun(15)
	if sun_gain > 0 and tree != null:
		var eb := tree.root.get_node_or_null("EventBus")
		if eb != null: eb.sun_collected.emit(sun_gain)
		if gm != null: FeedbackFX.spawn_floating_text(gm, origin + Vector2(0, -48), "铜铃 +%d阳光" % sun_gain, Color(1.0, 0.92, 0.34), 15)
	if tree == null or gm == null or gm.grid_manager == null:
		return
	var wet_z: Array[Node2D] = []
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")): continue
		var gp := gm.grid_manager.world_to_grid(z.position)
		var plv := int(soil.get_cell_state(gp.y, gp.x).get("puddle_level", 0)) if soil != null else 0
		if gm.grid_manager.get_terrain_at(gp.y, gp.x) == TerrainRule.TerrainType.WATER or plv >= 1:
			wet_z.append(z)
	wet_z.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.distance_squared_to(origin) < b.position.distance_squared_to(origin))
	var env := tree.get_first_node_in_group("environment_controller")
	for i in range(mini(4, wet_z.size())):
		var t := wet_z[i]
		var zpos := t.position
		t.call("take_damage", 40.0, "electric")
		if env != null and env.has_method("add_chain_arc"):
			env.call("add_chain_arc", [origin, zpos])
