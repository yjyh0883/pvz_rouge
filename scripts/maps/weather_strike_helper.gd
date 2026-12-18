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
	if grid:
		for p_v in grid.get_all_plants():
			var plant := p_v as PlantBase
			if plant == null or not is_instance_valid(plant) or packed.size() >= max_lights:
				continue
			var pid := plant.plant_data.plant_id if plant.plant_data else ""
			var rad := 155.0 * lm if pid == "torchwood" else (EcoAuraHelper.get_plantern_blackout_radius(plant) if pid == "plantern" else (115.0 * lm if pid in ["sunflower", "sun_shroom"] else 82.0))
			packed.append(Vector3(plant.position.x, plant.position.y, rad))
			if pid == "plantern":
				fog_lights.append(Vector3(plant.position.x, plant.position.y, EcoAuraHelper.get_plantern_fog_radius(plant)))
			elif pid == "torchwood":
				fog_lights.append(Vector3(plant.position.x, plant.position.y, 220.0 * lm))
			elif pid in ["sunflower", "sun_shroom"]:
				fog_lights.append(Vector3(plant.position.x, plant.position.y, 130.0 * lm))
	for child in gm.get_children():
		if packed.size() >= max_lights:
			break
		if child is Sun and is_instance_valid(child):
			packed.append(Vector3(child.position.x, child.position.y, 82.0))
	return {"packed": packed, "fog_lights": fog_lights}


static func build_lightning_strike(tree: SceneTree, gm: GameManager, soil: SoilEcologyService, strike_count: int) -> Array[Array]:
	var target_z := _find_metal_target(tree) if (strike_count % 3 == 0) else null
	var x0 := (target_z as Node2D).position.x + randf_range(-18.0, 18.0) if target_z != null else randf_range(340.0, 1080.0)
	var end_y := (target_z as Node2D).position.y if target_z != null else 560.0
	var rod := EcoAuraHelper.find_lightning_rod(gm.grid_manager if gm else null, Vector2(x0, end_y)) as Node2D
	if rod != null:
		x0 = rod.position.x
		end_y = rod.position.y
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
	elif target_z != null and is_instance_valid(target_z) and bool(target_z.get("is_active")):
		_apply_lightning_damage(tree, gm, soil, target_z as Node2D)
	_trigger_storm_bell_conduction(tree, gm, soil, Vector2(x0, end_y))
	Sfx.play("thunder_strike", 0.06, -3.0)
	return segs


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
	target.call("take_damage", 80.0 * wet_mult, "electric")
	if is_instance_valid(target) and bool(target.get("is_active")) and target.has_method("apply_stun"):
		target.call("apply_stun", 0.6, "lightning")
	if wet_mult > 1.2 and gm != null:
		FeedbackFX.spawn_floating_text(gm, target.position + Vector2(0, -56), "⚡水坑感电!", Color(0.48, 0.92, 1.0), 15)
		if tree == null:
			return
		for z_v in tree.get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and z != target and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(target.position) <= 95.0:
				z.call("take_damage", 45.0, "electric")


static func drop_hail_impact(tree: SceneTree, gm: GameManager, fx: WeatherFxHelper, forced_cell: Vector2i = Vector2i(-1, -1)) -> void:
	if gm == null or gm.grid_manager == null:
		return
	var r := forced_cell.y if forced_cell.y >= 0 else (randi() % GridManager.ROWS)
	var c := forced_cell.x if forced_cell.x >= 0 else randi_range(1, GridManager.COLS - 2)
	var wpos := gm.grid_manager.grid_to_world(r, c)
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
		if gm != null: FeedbackFX.spawn_floating_text(gm, origin + Vector2(0, -48), "⚡铜铃 +%d☀" % sun_gain, Color(1.0, 0.92, 0.34), 15)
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
