extends RefCounted
class_name RowWarmthHelper

## 火爆辣椒整行暖株驱寒、回血、扩域融冰与余温炙烤效果（零 Autoload 静态引用）

const WARMTH_BASE_DUR := 15.0
const WARMTH_STAR3_DUR := 20.0
const WARMTH_STAR4_DUR := 25.0


static func get_duration(star_level: int) -> float:
	if star_level >= 4: return WARMTH_STAR4_DUR
	if star_level >= 3: return WARMTH_STAR3_DUR
	return WARMTH_BASE_DUR


static func apply_row_flame_effects(soil: SoilEcologyService, row: int, grid: Node, star_level: int = 1, col: int = -1, primary: String = "clear", time_of_day: String = "day") -> Dictionary:
	if soil == null or row < 0 or row >= SoilEcologyService.ROWS:
		return {"warmed_count": 0, "defrosted_count": 0, "duration": 0.0}
	var dur := get_duration(star_level)
	soil.row_warmth_timers[row] = maxf(soil.row_warmth_timers[row], dur)
	soil.row_warmth_stars[row] = maxi(soil.row_warmth_stars[row], star_level)

	for c in range(SoilEcologyService.COLS):
		var st := soil.get_cell_state(row, c)
		var lvl := int(st.get("puddle_level", 0))
		st["wetness"] = 0.85 if lvl >= 2 else 0.0
		st["puddle_level"] = 1 if lvl >= 2 else 0
		st["temp_ice_timer"] = 0.0

	if grid != null:
		if FrozenLakeService.is_active(grid):
			if grid.has_method("melt_ice_in_row"):
				grid.call("melt_ice_in_row", row)
			if col >= 0:
				FrozenLakeService.on_area_flame(grid, row, col, 1, 50.0)
		else:
			if grid.has_method("melt_ice_in_row"):
				grid.call("melt_ice_in_row", row)
			if col >= 0 and grid.has_method("get_cell"):
				for dr: int in [-1, 0, 1]:
					var rr := row + dr
					if rr < 0 or rr >= SoilEcologyService.ROWS:
						continue
					for dc: int in [-1, 0, 1]:
						var cc := col + dc
						if cc < 0 or cc >= SoilEcologyService.COLS:
							continue
						soil.get_cell_state(rr, cc)["temp_ice_timer"] = 0.0
						var nb := grid.call("get_cell", rr, cc) as Node
						if nb != null and int(nb.get("terrain_type")) == TerrainRule.TerrainType.ICE:
							nb.call("set_terrain_type", TerrainRule.TerrainType.GRASS)

	soil.refresh_temperature(grid, primary, time_of_day)

	var warmed_cnt := 0
	var defrosted_cnt := 0
	var base_pct := 0.30 if star_level >= 4 else (0.22 if star_level >= 3 else 0.15)
	var parent_fx: Node = null
	if grid != null and grid.has_method("get_all_plants"):
		for pv in (grid.call("get_all_plants") as Array):
			var p := pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if pd != null and pd.plant_type == "bomber":
				continue
			var gp := p.get("grid_pos") as Vector2i
			if gp.y != row:
				continue
			warmed_cnt += 1
			if parent_fx == null:
				parent_fx = p.get_parent()
			var cold_exp := float(p.get("eco_cold_exposure")) if p.get("eco_cold_exposure") != null else 0.0
			var was_chilled := (str(p.get("eco_status")) == "chilled") or (cold_exp > 0.0)
			if was_chilled:
				defrosted_cnt += 1
			p.set("eco_cold_exposure", 0.0)
			if str(p.get("eco_status")) == "chilled" and p.has_method("set_eco_status"):
				p.call("set_eco_status", "buffed")
			var max_hp := float(p.get("max_effective_health"))
			var heal_pct := base_pct + (0.10 if was_chilled else 0.0)
			if max_hp > 0.0 and p.has_method("heal_eco"):
				p.call("heal_eco", max_hp * heal_pct)
			if p is Node2D and p.get_parent() != null:
				FeedbackFX.spawn_ring_burst(p.get_parent(), (p as Node2D).position, Color(1.0, 0.58, 0.22, 0.72), 42.0, 0.28)

	if warmed_cnt > 0 and parent_fx != null and grid != null and grid.has_method("grid_to_world"):
		var mid := grid.call("grid_to_world", row, 4) as Vector2
		FeedbackFX.spawn_floating_text(parent_fx, mid + Vector2(0, -34), "暖株 %ds" % int(round(soil.row_warmth_timers[row])), Color(1.0, 0.72, 0.28), 16)

	return {"warmed_count": warmed_cnt, "defrosted_count": defrosted_cnt, "duration": soil.row_warmth_timers[row]}


static func get_warmth_stat_mult(plant: Node, stat: String, env: Node, primary: String) -> float:
	if plant == null or env == null:
		return 1.0
	var soil := env.get("soil") as SoilEcologyService
	if soil == null:
		return 1.0
	var gp := plant.get("grid_pos") as Vector2i
	if gp.y < 0 or gp.y >= SoilEcologyService.ROWS or soil.row_warmth_timers[gp.y] <= 0.0:
		return 1.0
	if stat == "attack_cooldown":
		var spd_b := 0.22 if soil.row_warmth_stars[gp.y] >= 4 else 0.15
		return 1.0 / (1.0 + spd_b)
	if stat in ["attack_damage", "explosion_damage"]:
		var tod := str(env.get("time_of_day")) if env.get("time_of_day") != null else "day"
		if primary in ["snow", "blizzard", "hail"] or tod == "night":
			return 1.12
	return 1.0
