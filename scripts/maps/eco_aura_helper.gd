extends RefCounted
class_name EcoAuraHelper



const PLANTERN_SUN_MULT: = 1.25
const PLANTERN_INTERVAL_MULT: = 0.85
const UMBRELLA_SHADE_DROP_C: = 8.0
const UMBRELLA_BITE_MULT: = 0.9
const MAGNET_ROD_RANGE: = 300.0


static func _get_grid(node: Node) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_tree().get_first_node_in_group("grid_manager")
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.get_first_node_in_group("grid_manager") if loop else null


static func get_plantern_fog_radius(plant: Node) -> float:
	var base: = 320.0 if (plant != null and int(plant.get("star_level")) >= 3) else 250.0
	return base * WeatherTrinketHelper.get_light_radius_mult()


static func get_plantern_blackout_radius(plant: Node) -> float:
	var base: = 260.0 if (plant != null and int(plant.get("star_level")) >= 3) else 210.0
	return base * WeatherTrinketHelper.get_light_radius_mult()


static func _has_plantern_near_cell(plant: Node) -> bool:
	var grid: = _get_grid(plant)
	if grid == null or not grid.has_method("get_all_plants"):
		return false
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	for pv in (grid.call("get_all_plants") as Array):
		var p: = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: = p.get("plant_data") as PlantData
		if pd != null and pd.plant_id == "plantern":
			var op: Vector2i = p.get("grid_pos") as Vector2i
			if absi(op.x - gp.x) <= 1 and absi(op.y - gp.y) <= 1:
				return true
	return false


static func get_plantern_sun_mult(plant: Node) -> float:
	if plant == null: return 1.0
	var pd: = plant.get("plant_data") as PlantData
	if pd == null or not ("producer" in pd.tags):
		return 1.0
	return PLANTERN_SUN_MULT if _has_plantern_near_cell(plant) else 1.0


static func get_plantern_sun_interval_mult(plant: Node) -> float:
	if plant == null: return 1.0
	var pd: = plant.get("plant_data") as PlantData
	if pd == null or not ("producer" in pd.tags):
		return 1.0
	return PLANTERN_INTERVAL_MULT if _has_plantern_near_cell(plant) else 1.0


static func get_illuminated_zombie_dmg_mult(zombie: Node2D, tree: SceneTree) -> float:
	if zombie == null or tree == null:
		return 1.0
	var grid: = tree.get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_all_plants"):
		return 1.0
	for pv in (grid.call("get_all_plants") as Array):
		var p: = pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: = p.get("plant_data") as PlantData
		if pd != null and pd.plant_id == "plantern" and int(p.get("star_level")) >= 3:
			if p.position.distance_to(zombie.position) <= get_plantern_fog_radius(p):
				return 1.12
	return 1.0


static func find_covering_umbrella(grid: Node, row: int, col: int) -> Node:
	if grid == null or not grid.has_method("get_all_plants"):
		return null
	for pv in (grid.call("get_all_plants") as Array):
		var p: = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: = p.get("plant_data") as PlantData
		if pd != null and pd.plant_id == "umbrella_leaf":
			var gp: Vector2i = p.get("grid_pos") as Vector2i
			var half_w: = 2 if int(p.get("star_level")) >= 4 else 1
			if absi(gp.y - row) <= 1 and absi(gp.x - col) <= half_w:
				return p
	return null


static func get_umbrella_bite_mult(plant: Node) -> float:
	if plant == null or not plant.is_inside_tree():
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var grid: = _get_grid(plant)
	var m: = UMBRELLA_BITE_MULT if find_covering_umbrella(grid, gp.y, gp.x) != null else 1.0
	return m * BrainTraitModifiers.get_mirror_bite_mult(plant, grid)


static func find_lightning_rod(grid: Node, strike_pos: Vector2) -> Node:
	if grid == null or not grid.has_method("get_all_plants"):
		return null
	var best: Node = null
	var best_d: = 1000000000.0
	for pv in (grid.call("get_all_plants") as Array):
		var p: = pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: = p.get("plant_data") as PlantData
		if pd != null and pd.plant_id == "magnet_shroom":
			var d: = p.position.distance_to(strike_pos) if strike_pos.y < 520.0 else absf(p.position.x - strike_pos.x)
			var rod_range: = MAGNET_ROD_RANGE + WeatherTrinketHelper.get_magnet_rod_extra_range()
			if d <= rod_range and d < best_d:
				best_d = d
				best = p
	return best


static func apply_plant_thermal_auras(cells: Array[Dictionary], grid: Node, base_t: float) -> void :
	if grid == null or not grid.has_method("get_all_plants"):
		return
	var rows: = 5; var cols: = 9
	var plants: Array = grid.call("get_all_plants") as Array
	for p_v in plants:
		var p: = p_v as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: = p.get("plant_data") as PlantData
		if pd == null:
			continue
		var gp: Vector2i = p.get("grid_pos") as Vector2i
		if pd.plant_id == "torchwood":
			var own_idx: = clampi(gp.y, 0, rows - 1) * cols + clampi(gp.x, 0, cols - 1)
			var soaked: = int(cells[own_idx].get("puddle_level", 0)) >= 2 and not WeatherTrinketHelper.is_torch_waterproof()
			var boost: = 10.0 if soaked else 24.0
			for dr: int in [-1, 0, 1]:
				for dc: int in [-1, 0, 1]:
					if gp.y + dr >= 0 and gp.y + dr < rows and gp.x + dc >= 0 and gp.x + dc < cols:
						var nst: = cells[(gp.y + dr) * cols + (gp.x + dc)]
						var raw_t: = float(nst["temp_c"]) + boost
						if not soaked:
							raw_t = maxf(raw_t, 8.0)
						nst["temp_c"] = minf(raw_t, 31.0) if base_t < 30.0 else raw_t
						nst["warmed"] = true
		elif pd.plant_id in ["snow_pea", "winter_melon"]:
			var cool_amt: = 4.0 if pd.plant_id == "winter_melon" else 3.0
			for dr: int in [-1, 0, 1]:
				for dc: int in [-1, 0, 1]:
					if absi(dr) + absi(dc) <= 1 and gp.y + dr >= 0 and gp.y + dr < rows and gp.x + dc >= 0 and gp.x + dc < cols:
						var nst: = cells[(gp.y + dr) * cols + (gp.x + dc)]
						nst["temp_c"] = float(nst["temp_c"]) - cool_amt
		elif pd.plant_id == "umbrella_leaf" and base_t >= 26.0:
			var half_w: = 2 if int(p.get("star_level")) >= 4 else 1
			var cool_drop: = UMBRELLA_SHADE_DROP_C + WeatherTrinketHelper.get_umbrella_extra_cooling()
			for dr: int in [-1, 0, 1]:
				for dc: int in range( - half_w, half_w + 1):
					if gp.y + dr >= 0 and gp.y + dr < rows and gp.x + dc >= 0 and gp.x + dc < cols:
						var nst: = cells[(gp.y + dr) * cols + (gp.x + dc)]
						nst["temp_c"] = float(nst["temp_c"]) - cool_drop
						nst["cooled"] = true


static func draw_eco_fx(canvas: CanvasItem, grid: Node, tailwind_timer: float, chain_arcs: Array) -> void :
	if tailwind_timer > 0.0:
		var t: = float(Time.get_ticks_msec()) * 0.001
		var alpha: = clampf(tailwind_timer * 0.35, 0.0, 0.32)
		for i in range(9):
			var base_x: = fmod(160.0 + float(i) * 120.0 + t * 520.0, 960.0) + 140.0
			var y: = 135.0 + float((i * 53) % 480)
			canvas.draw_line(Vector2(base_x, y), Vector2(base_x + 76.0, y), Color(0.58, 1.0, 0.84, alpha), 2.2)
	if grid != null and grid.has_method("get_all_plants"):
		for pv in (grid.call("get_all_plants") as Array):
			var p: = pv as Node2D
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
			var pd: = p.get("plant_data") as PlantData
			if pd == null: continue
			if pd.plant_id == "plantern":
				var r: = get_plantern_fog_radius(p)
				canvas.draw_arc(p.position, r, 0.0, TAU, 36, Color(1.0, 0.88, 0.38, 0.14), 1.5)
	for arc_v in chain_arcs:
		var arc: = arc_v as Dictionary
		var pts: Array = arc.get("pts", []) as Array
		var a: = clampf(float(arc.get("timer", 0.0)) / 0.38, 0.0, 1.0)
		for i in range(pts.size() - 1):
			canvas.draw_line(pts[i], pts[i + 1], Color(0.32, 0.88, 1.0, a * 0.65), 6.0)
			canvas.draw_line(pts[i], pts[i + 1], Color(0.9, 0.98, 1.0, a), 2.2)


static func get_almanac_eco_summary(plant_id: String) -> String:
	match plant_id:
		"lily_pad": return "水生承载：种于水面/水坑，支持套底托举，彻底免沤根"
		"flower_pot": return "耐候承载：可种草地/冰/岩浆/浅水，支持套底隔绝烧根与冰减速，略增雾视"
		"cattail": return "全图追踪：可直接入水并享加速；陆地略降攻速；无视逆风可半雾索敌"
		"sea_shroom": return "水生菌菇：仅可入水，享黑夜/积水双加成；水坑干涸15s枯萎(4阶30s)"
		"plantern": return "核心照明：2.5格破雾并驱散雷暴黑屏；3×3内产阳+25%且提速"
		"umbrella_leaf": return "三防保护伞：3×3挡冰雹、积水-80%、遮阴-8°C防烧根，友方被啃减伤10%"
		"magnet_shroom": return "破甲避雷针：吸金属甲(黑夜更快)；雷暴吸收3格落雷重置冷并放感电链"
		"blover": return "顺风清场：吹雾8s、击退僵尸并开启6s顺风(弹速+25%/蒸发×3)"
		"torchwood": return "火系热源：3×3供暖驱寒、局部破雾并蒸发积水；深水坑中增益降40%"
		"snow_pea": return "寒冰适应：降雪/暴雪/寒区伤+15%~25%、攻速提升、减速延长"
		"ice_shroom": return "寒冰菌菇：黑夜与暴雪延长冻结，大雾不损失控制收益"
		"jalapeno": return "烈焰清行：融化整行冰面，留下10s温暖与蒸发效果"
		"sunflower": return "喜阳植物：晴天/酷暑提速；阴雨/黑夜/极寒/深水降产，可用路灯花弥补"
		"sun_shroom", "puff_shroom", "fume_shroom": return "菌菇家族：黑夜/阴雨浓雾增强且免疫雾遮挡；酷暑降速并易烧根"
		"potato_mine", "spikeweed": return "地下耐候：免疫冰雹与部分寒风减益，被深水淹没时失效"
		"wallnut", "tall_nut", "giant_wallnut": return "重装坚果：耐寒抗冷，高温烧根，深水沤根扣血"
		"explode_o_nut": return "烈焰滚雷：耐候爆破，免疫常规微生态减益，驱散迷雾"
		"pumpkin": return "外壳护盾：不占主格优先承咬与挡冰雹，耐候抗冷"
		"squash": return "近距压杀：无视护甲与迷雾，耐候免冷降速"
		"kernel_pult", "melon_pult": return "抛物线重炮：绕过铁门，酷暑无盆易烧根、深水易沤根"
		"winter_melon": return "冰霜重炮：自带4°C邻格制冷，暴雪与极寒下伤害提升"
		"gloom_shroom": return "夜战毒菌：黑夜/阴雨浓雾全向增强，炎热易烧根"
		"garlic": return "耐候改道：强制啃食僵尸换路，耐寒抗冻"
		"marigold": return "喜阳金花：晴天/酷暑加快产币节奏，阴雨与极寒变慢"
		_: return "常规陆生：深水沤根、极寒减速、酷暑烧根，可用睡莲/花盆/保护伞应对"
