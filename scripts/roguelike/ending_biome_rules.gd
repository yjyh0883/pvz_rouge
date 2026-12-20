extends RefCounted
class_name EndingBiomeRules

## 三大特殊结局地图 / 植物 / 僵尸协同规则（零 Autoload 静态引用）
## 集中管理专属地形预设、气候约束、编队偏好、禁怪规则、对策植物与花盆/路灯花/破冢交互。

const ROUTE_PRESETS := {
	"pansidong_cavern": "spider_egg",
	"baiguling_ridge": "bone_banner",
	"scorch_roof": "scorch_tile",
}

const PREFERRED_SQUADS := {
	"spider_egg": ["silk_ambush", "silk_brood"],
	"bone_banner": ["bone_procession", "midnight_ball", "storm_cult"],
	"scorch_tile": ["siege_battery", "garg_legion", "sky_assault", "carnival_chaos", "trickster_crew"],
}

const COUNTER_PLANTS := {
	"spider_egg": ["torchwood", "jalapeno", "cherry_bomb", "plantern", "sun_shroom", "fume_shroom", "gloom_shroom"],
	"bone_banner": ["cherry_bomb", "jalapeno", "fume_shroom", "gloom_shroom", "sun_shroom", "starfruit", "squash"],
	"scorch_tile": ["umbrella_leaf", "flower_pot", "melon_pult", "winter_melon", "kernel_pult", "squash", "cherry_bomb"],
}

const COUNTER_LABELS := {
	"spider_egg": "★ 焚丝对策",
	"bone_banner": "★ 破冢对策",
	"scorch_tile": "★ 终顶对策",
}


static func get_route_for_preset(preset: String) -> String:
	return str(ROUTE_PRESETS.get(preset, ""))


static func is_ending_preset(preset: String) -> bool:
	return ROUTE_PRESETS.has(preset)


static func apply_terrain_preset(grid: Node, preset: String) -> bool:
	if grid == null or not is_ending_preset(preset):
		return false
	match preset:
		"pansidong_cavern":
			_set_t(grid, 1, 2, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 3, 2, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 2, 1, TerrainRule.TerrainType.SUN_TILE)
			return true
		"baiguling_ridge":
			_set_t(grid, 2, 2, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 0, 3, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 4, 3, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 2, 1, TerrainRule.TerrainType.SUN_TILE)
			if grid.has_method("_scatter_temp_terrain"):
				grid.call("_scatter_temp_terrain", TerrainRule.TerrainType.GRAVE, 6, 5, 8)
			return true
		"scorch_roof":
			_set_t(grid, 1, 2, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 3, 2, TerrainRule.TerrainType.POWER_TILE)
			_set_t(grid, 2, 1, TerrainRule.TerrainType.SUN_TILE)
			_set_t(grid, 1, 5, TerrainRule.TerrainType.LAVA_TILE)
			_set_t(grid, 2, 6, TerrainRule.TerrainType.LAVA_TILE)
			_set_t(grid, 3, 5, TerrainRule.TerrainType.LAVA_TILE)
			return true
	return false


static func _set_t(grid: Node, row: int, col: int, terrain: int) -> void:
	var c := grid.call("get_cell", row, col) as Node
	if c != null:
		c.call("set_terrain_type", terrain)


static func clamp_weather_for_preset(preset: String, primary: String, overlay: String, rng: RandomNumberGenerator = null) -> Dictionary:
	match preset:
		"pansidong_cavern":
			var p := "clear" if (primary in ["clear", "overcast"]) else "overcast"
			var o := overlay if (overlay in ["haze_fog", "dense_fog"]) else ("dense_fog" if (rng != null and rng.randf() < 0.45) else "haze_fog")
			return {"primary": p, "overlay": o}
		"baiguling_ridge":
			var p2 := primary if (primary in ["overcast", "snow"]) else ("snow" if (rng != null and rng.randf() < 0.35) else "overcast")
			var o2 := overlay if (overlay in ["haze_fog", "dense_fog"]) else ("dense_fog" if (rng != null and rng.randf() < 0.50) else "haze_fog")
			return {"primary": p2, "overlay": o2}
		"scorch_roof":
			var p3 := primary if (primary in ["clear", "thunderstorm", "heatwave"]) else ("thunderstorm" if (rng != null and rng.randf() < 0.50) else "clear")
			var o3 := "haze_fog" if (p3 != "heatwave" and overlay in ["haze_fog", "dense_fog"]) else "none"
			return {"primary": p3, "overlay": o3}
	return {"primary": primary, "overlay": overlay}


static func get_preferred_squads_for_route(route_id: String) -> Array:
	return PREFERRED_SQUADS.get(route_id, []) as Array


static func get_preferred_squads_for_act(act_index: int, rd: Node = null) -> Array:
	var ov := EndingRouteCatalog.resolve_act_override(act_index, {}, rd)
	return get_preferred_squads_for_route(str(ov.get("ending_route_id", "")))


static func is_zombie_banned_on_preset(zid: String, preset: String) -> bool:
	if preset in ["roof", "scorch_roof"] and zid == "digger":
		return true
	return false


static func get_counter_plants_for_act(act_index: int, rd: Node = null) -> Dictionary:
	var ov := EndingRouteCatalog.resolve_act_override(act_index, {}, rd)
	var rid := str(ov.get("ending_route_id", ""))
	if rid == "" or not COUNTER_PLANTS.has(rid):
		return {}
	return {
		"route_id": rid,
		"label": str(COUNTER_LABELS.get(rid, "★ 结局对策")),
		"plants": COUNTER_PLANTS[rid] as Array,
	}


static func is_web_immune(plant: Node, grid: Node) -> bool:
	if plant == null or grid == null:
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var gp := gp_v as Vector2i
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := grid.call("get_cell", gp.y + dy, gp.x + dx) as Node
			if c == null:
				continue
			var p := c.get("current_plant") as Node
			if p != null and is_instance_valid(p) and bool(p.get("is_active")):
				var pd := p.get("plant_data") as PlantData
				if pd != null and pd.plant_id == "plantern":
					return true
	return false


static func has_flower_pot_under(plant: Node, grid: Node) -> bool:
	if plant == null or grid == null:
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var c := grid.call("get_cell", (gp_v as Vector2i).y, (gp_v as Vector2i).x) as Node
	if c == null:
		return false
	var carrier := c.get("carrier_plant") as Node
	if carrier == null or not is_instance_valid(carrier):
		return false
	var cpd := carrier.get("plant_data") as PlantData
	return cpd != null and cpd.plant_id == "flower_pot"


static func get_roof_pot_damage_mult(plant: Node, stat: String) -> float:
	if not (stat in ["attack_damage", "explosion_damage"]) or plant == null or not plant.is_inside_tree():
		return 1.0
	var gm := plant.get_tree().get_first_node_in_group("game_manager")
	if gm == null or not (str(gm.get_meta("active_terrain_preset", "")) in ["roof", "scorch_roof"]):
		return 1.0
	var grid := gm.get("grid_manager") as Node
	return 1.15 if has_flower_pot_under(plant, grid) else 1.0


static func get_biome_tactical_tip(preset: String) -> String:
	match preset:
		"pansidong_cavern":
			return "建议：洞窟无天阳且降下千丝网，备火炬/辣椒/樱桃焚丝与路灯花免疫，菌菇与火焰伤+18%"
		"baiguling_ridge":
			return "建议：永夜荒冢墓碑起尸，用樱桃/辣椒/寒冰菇可破冢净化，爆破与穿透伤+20%"
		"scorch_roof":
			return "建议：月夜屋顶禁矿工且降余烬雨，备花盆(+15%伤且防灼伤)与保护伞挡焰，投掷伤+15%"
	return ""
