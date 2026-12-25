extends RefCounted
class_name ZombieMechanicActions



const CLEANSER_CD: = 7.0
const CLEANSER_RADIUS: = 160.0
const PAINT_CAST_SEC: = 1.8
const LIFT_CAST_SEC: = 2.0
const RAIN_SHOCK_DPS: = 18.0
const IMMOVABLE_PLANTS: Array[String] = ["wallnut", "tall_nut", "giant_wallnut", "pumpkin", "lily_pad", "flower_pot", "spikeweed", "potato_mine"]


static func popup(zb: Node, txt: String, col: Color) -> void :
	if zb == null or zb.get_parent() == null:
		return
	if zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog")):
		return
	FeedbackFX.spawn_floating_text(zb.get_parent(), (zb as Node2D).position + Vector2(0, -56), txt, col, 14)


static func tick_lightning_rod(zb: ZombieBase, delta: float) -> void :
	var bt: = float(zb.trait_state.get("storm_buff_timer", 0.0))
	if bt > 0.0:
		bt -= delta
		zb.trait_state["storm_buff_timer"] = maxf(0.0, bt)
		if bt <= 0.0:
			zb.speed_factors.clear_factor("storm_buff")
			zb.tint_comp.clear_factor("storm_buff", zb.anim_sprite)
	if not bool(zb.trait_state.get("umbrella_stripped", false)):
		return
	var env: = zb.get_tree().get_first_node_in_group("environment_controller")
	if env != null and str(env.get("current_primary")) in ["rain", "thunderstorm"]:
		var st: = float(zb.trait_state.get("shock_tick", 1.0)) - delta
		if st <= 0.0:
			st = 1.0
			zb.take_damage(RAIN_SHOCK_DPS, "electric")
		zb.trait_state["shock_tick"] = st


static func intercept_lightning_in_row(tree: SceneTree, strike_pos: Vector2) -> Node:
	if tree == null:
		return null
	var row: = clampi(int((strike_pos.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)
	for zv in ZombieSpatialCache.get_in_row(tree, row):
		if not is_instance_valid(zv) or not bool(zv.get("is_active")):
			continue
		var zd: = zv.get("zombie_data") as ZombieData
		var st: Dictionary = zv.get("trait_state") as Dictionary if zv.get("trait_state") is Dictionary else {}
		if zd != null and zd.trait_id == "lightning_rod" and float(zv.get("current_armor_health")) > 0.0 and not bool(st.get("umbrella_stripped", false)):
			var zb: = zv as ZombieBase
			if zb != null:
				zb.trait_state["storm_buff_timer"] = 4.0
				zb.speed_factors.set_factor("storm_buff", 1.35)
				zb.tint_comp.set_factor("storm_buff", Color(0.65, 1.0, 1.25), zb.anim_sprite)
				ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.52, 0.94, 1.0, 0.92), 68.0, -4.0)
				ZombieNewMechVisuals.play_skill(zb, "absorb", 0.58)
				popup(zb, "避雷护盾!", Color(0.55, 0.95, 1.0))
			return zv
	return null


static func try_block_hail_at(tree: SceneTree, world_pos: Vector2) -> bool:
	if tree == null:
		return false
	for zv in tree.get_nodes_in_group("zombies"):
		if not is_instance_valid(zv) or not bool(zv.get("is_active")):
			continue
		var zd: = zv.get("zombie_data") as ZombieData
		var st: Dictionary = zv.get("trait_state") as Dictionary if zv.get("trait_state") is Dictionary else {}
		if zd != null and zd.trait_id == "lightning_rod" and float(zv.get("current_armor_health")) > 0.0 and not bool(st.get("hail_blocked", false)):
			if (zv as Node2D).position.distance_to(world_pos) <= 130.0:
				st["hail_blocked"] = true
				ZombieAttackFX.spawn_umbrella_hail_block(zv as ZombieBase, world_pos)
				ZombieNewMechVisuals.play_skill(zv as ZombieBase, "absorb", 0.58)
				return true
	return false


static func tick_paint_vandal(zb: ZombieBase, delta: float) -> bool:
	var pcell: = zb.trait_state.get("painting_cell", null) as Cell
	if pcell != null and is_instance_valid(pcell):
		var pt: = float(zb.trait_state.get("paint_timer", 0.0)) - delta
		zb.trait_state["paint_timer"] = pt
		if pt <= 0.0:
			ZombieMechanicFx.apply_paint_coat(pcell)
			zb.trait_state["painting_cell"] = null
			ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.62, 0.64, 0.68, 0.88), 54.0, -6.0)
		return true
	var grid: = zb._get_grid_manager()
	if grid == null:
		return false
	var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var cell: = grid.get_cell(zb.row, col)
	if cell != null and cell.terrain_type in [TerrainRule.TerrainType.POWER_TILE, TerrainRule.TerrainType.SUN_TILE] and not ZombieMechanicFx.is_cell_painted(cell):
		zb.trait_state["painting_cell"] = cell
		zb.trait_state["paint_timer"] = PAINT_CAST_SEC
		return true
	return false


static func tick_cleanser_monk(zb: ZombieBase, delta: float) -> void :
	if bool(zb.trait_state.get("censer_stripped", false)) or zb.current_armor_health <= 0.0:
		return
	var cd: = float(zb.trait_state.get("cleanse_cd", CLEANSER_CD)) - delta
	if cd > 0.0:
		zb.trait_state["cleanse_cd"] = cd
		return
	zb.trait_state["cleanse_cd"] = CLEANSER_CD
	var hit: = 0
	for zv in zb.get_tree().get_nodes_in_group("zombies"):
		var z: = zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active:
			continue
		if z.position.distance_to(zb.position) <= CLEANSER_RADIUS:
			z.is_slowed = false
			z.slow_timer = 0.0
			z.slow_amount = 0.0
			z.tint_comp.clear_factor("slow", z.anim_sprite)
			z.speed_factors.clear_factor("slow")
			z.is_stunned = false
			z.stun_timer = 0.0
			z.stun_immune_timer = maxf(z.stun_immune_timer, 1.5)
			z.trait_state["cleanse_immune_timer"] = 1.5
			z._sync_anim_speed()
			hit += 1
	if zb.get_parent() != null:
		ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(1.0, 0.88, 0.42, 0.85), 118.0 if hit > 0 else 86.0, 0.0)
		ZombieNewMechVisuals.play_skill(zb, "cleanse", 0.84)


static func start_pot_move(zb: ZombieBase, plant: Node) -> Variant:
	var pd: = plant.get("plant_data") as PlantData
	if pd == null or pd.plant_id in IMMOVABLE_PLANTS:
		return null
	var grid: = zb._get_grid_manager()
	if grid == null:
		return null
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var cell: = grid.get_cell(gp.y, gp.x)
	if cell == null:
		return null
	var target: Node = cell.shell_plant if cell.has_shell() else plant
	var tpd: = target.get("plant_data") as PlantData
	if tpd == null or tpd.plant_id in ["wallnut", "tall_nut", "giant_wallnut", "lily_pad", "flower_pot", "spikeweed", "potato_mine"]:
		return null
	if find_move_dest_col(grid, gp.y, gp.x, target) < 0:
		return null
	zb.trait_state["lift_target"] = target
	zb.trait_state["lift_timer"] = LIFT_CAST_SEC
	return true


static func tick_pot_mover(zb: ZombieBase, delta: float) -> bool:
	var lt: = float(zb.trait_state.get("lift_timer", 0.0))
	if lt <= 0.0:
		return false
	var target: = zb.trait_state.get("lift_target", null) as Node2D
	if target == null or not is_instance_valid(target) or not bool(target.get("is_active")):
		zb.trait_state["lift_timer"] = 0.0
		zb.trait_state["lift_target"] = null
		return false
	lt -= delta
	zb.trait_state["lift_timer"] = lt
	if lt > 0.0:
		return true
	zb.trait_state["lift_target"] = null
	var grid: = zb._get_grid_manager()
	if grid != null:
		var gp: Vector2i = target.get("grid_pos") as Vector2i
		var dst_col: = find_move_dest_col(grid, gp.y, gp.x, target)
		if dst_col >= 0:
			var dst_cell: = grid.get_cell(gp.y, dst_col)
			grid.remove_plant(gp.y, gp.x, target)
			if CellSlotHelper.is_shell_plant(target):
				dst_cell.place_shell(target)
			else:
				dst_cell.place_plant(target)
			target.set("grid_pos", Vector2i(dst_col, gp.y))
			var from_pos: Vector2 = target.position
			var to_pos: Vector2 = grid.grid_to_world(gp.y, dst_col)
			ZombieAttackFX.animate_pot_move(zb, target, from_pos, to_pos)
			ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(1.0, 0.72, 0.28, 0.88), 52.0, 8.0)
			ZombieNewMechVisuals.play_skill(zb, "toss", 0.58)
			return true
	return false


static func tick_whirlpool_diver(zb: ZombieBase, delta: float) -> void :
	if zb.position.x <= 760.0 and not bool(zb.trait_state.get("whirlpool_active", false)):
		zb.trait_state["whirlpool_active"] = true
		ZombieMechanicFx.ensure_whirlpool(zb, zb.row)
	var dt: = float(zb.trait_state.get("dive_timer", 3.0)) - delta
	if dt <= 0.0:
		var sub: = not bool(zb.trait_state.get("dive_submerged", false))
		zb.trait_state["dive_submerged"] = sub
		zb.trait_state["dive_timer"] = 2.5 if sub else 3.0
		ZombieNewMechVisuals.on_dive_toggle(zb, sub)
		ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.42, 0.86, 1.0, 0.85), 52.0, 0.0)
	else:
		zb.trait_state["dive_timer"] = dt
	if not bool(zb.trait_state.get("whirlpool_active", false)):
		return
	var nt: = float(zb.trait_state.get("nibble_timer", 2.0)) - delta
	if nt <= 0.0:
		zb.trait_state["nibble_timer"] = 2.0
		var grid: = zb._get_grid_manager()
		if grid != null:
			var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
			var cell: = grid.get_cell(zb.row, col)
			if cell != null and cell.has_carrier() and is_instance_valid(cell.carrier_plant):
				cell.carrier_plant.call("take_damage", 25.0, zb)
				ZombieAttackFX.spawn_whirlpool_nibble(zb, cell.carrier_plant as Node2D)
	else:
		zb.trait_state["nibble_timer"] = nt


static func find_move_dest_col(grid: GridManager, row: int, from_col: int, target: Node) -> int:
	var pd: = target.get("plant_data") as PlantData
	var cands: Array[int] = []
	for c in range(from_col + 1, GridManager.COLS):
		var cell: = grid.get_cell(row, c)
		if cell != null and cell.can_place_plant(pd):
			cands.append(c)
	return cands[randi() % cands.size()] if not cands.is_empty() else -1
