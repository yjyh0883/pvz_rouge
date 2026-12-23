extends RefCounted
class_name EndingBiomeFxOps

## EndingBattleFX 辅助交互操作（破冢净化 / 烈焰焚丝 / 蛛网主场加速）

const SPIDER_HOME_PREFIX := "pansidong_"


static func on_ash_exploded(fx: Node, bomb: Node2D, mode: String, dmg_range: float) -> int:
	if fx == null or bomb == null:
		return 0
	var grid := fx.call("_grid") as GridManager
	if grid == null:
		return 0
	var route_id := str(fx.get("active_route_id"))
	var gp_v: Variant = bomb.get("grid_pos")
	var gp := gp_v as Vector2i if gp_v is Vector2i else Vector2i(-1, -1)
	var webs_v: Variant = fx.get("webbed_cells")
	var has_webs := (webs_v is Dictionary) and not (webs_v as Dictionary).is_empty()
	var cleared := 0
	if (route_id == "spider_egg" or has_webs) and mode != "global_freeze":
		cleared += _burn_webs_for_ash(fx, grid, bomb.position, gp, mode, dmg_range)
	# Residual webs elsewhere (e.g. after a route change) must not suppress
	# the active white-bone grave cleansing. Mixed hazards can both clear.
	if route_id == "bone_banner":
		cleared += _purify_graves_for_ash(fx, grid, bomb.position, gp, mode, dmg_range)
	return cleared


static func _burn_webs_for_ash(fx: Node, grid: GridManager, pos: Vector2, gp: Vector2i, mode: String, dmg_range: float) -> int:
	var webs: Dictionary = fx.get("webbed_cells") as Dictionary
	var cleared := 0
	var to_erase: Array[Vector2i] = []
	for kv in webs:
		var vk := kv as Vector2i
		var hit := (vk.y == gp.y) if mode == "row_flame" else (grid.grid_to_world(vk.y, vk.x).distance_to(pos) <= dmg_range + 24.0)
		if hit:
			to_erase.append(vk)
	for vk in to_erase:
		webs.erase(vk)
		cleared += 1
		if DisplayServer.get_name() != "headless":
			var wp := grid.grid_to_world(vk.y, vk.x)
			FeedbackFX.spawn_ring_burst(fx, wp, Color(1.0, 0.56, 0.18, 0.9), 52.0, 0.28)
	if cleared > 0:
		fx.call("queue_redraw")
	return cleared


static func _purify_graves_for_ash(fx: Node, grid: GridManager, pos: Vector2, gp: Vector2i, mode: String, dmg_range: float) -> int:
	var purified := 0
	for c_v in grid.cells:
		var c := c_v as Cell
		if c == null or c.terrain_type != TerrainRule.TerrainType.GRAVE:
			continue
		var wp := grid.grid_to_world(c.grid_pos.y, c.grid_pos.x)
		var hit := (c.grid_pos.y == gp.y) if mode == "row_flame" else (mode == "global_freeze" or wp.distance_to(pos) <= dmg_range + 24.0)
		if hit:
			c.set_terrain_type(TerrainRule.TerrainType.GRASS)
			purified += 1
			if DisplayServer.get_name() != "headless":
				FeedbackFX.spawn_ring_burst(fx, wp, Color(0.45, 0.96, 0.98, 0.9), 56.0, 0.34)
				FeedbackFX.spawn_floating_text(fx, wp + Vector2(0, -26), "破冢", Color(0.55, 1.0, 0.98), 15)
	return purified


static func burn_webs_in_row_ahead(fx: Node, grid: GridManager, gp: Vector2i, max_ahead: int = 2) -> int:
	if fx == null or grid == null:
		return 0
	var webs: Dictionary = fx.get("webbed_cells") as Dictionary
	if str(fx.get("active_route_id")) != "spider_egg" and webs.is_empty():
		return 0
	var cleared := 0
	for dx in range(0, max_ahead + 1):
		var k := Vector2i(gp.x + dx, gp.y)
		if webs.erase(k):
			cleared += 1
			if DisplayServer.get_name() != "headless":
				var wp := grid.grid_to_world(k.y, k.x)
				FeedbackFX.spawn_ring_burst(fx, wp, Color(1.0, 0.52, 0.14, 0.85), 44.0, 0.24)
	if cleared > 0:
		fx.call("queue_redraw")
	return cleared


static func refresh_spider_web_haste(fx: Node, grid: GridManager, tree: SceneTree) -> void:
	if fx == null or grid == null or tree == null:
		return
	var webs: Dictionary = fx.get("webbed_cells") as Dictionary
	if str(fx.get("active_route_id")) != "spider_egg" and webs.is_empty():
		return
	for zv in tree.get_nodes_in_group("zombies"):
		var zb := zv as ZombieBase
		if zb == null or not is_instance_valid(zb) or not zb.is_active:
			continue
		var zd := zb.zombie_data
		if zd == null or not zd.zombie_id.begins_with(SPIDER_HOME_PREFIX):
			continue
		var gp := grid.world_to_grid(zb.position)
		if webs.has(gp):
			zb.speed_factors.set_factor("cave_web_home", 1.20)
		else:
			zb.speed_factors.clear_factor("cave_web_home")


static func spawn_silk_webs(fx: Node, grid: GridManager, count: int) -> int:
	if fx == null or grid == null:
		return 0
	var webs: Dictionary = fx.get("webbed_cells") as Dictionary
	var cands: Array[Vector2i] = []
	for c_v in grid.cells:
		var c := c_v as Cell
		if c == null or c.grid_pos.x < 1 or c.grid_pos.x > 6:
			continue
		if c.terrain_type in [TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.WATER]:
			continue
		if not webs.has(c.grid_pos):
			cands.append(c.grid_pos)
	cands.shuffle()
	var added := 0
	for i in range(mini(count, cands.size())):
		webs[cands[i]] = true
		added += 1
	if added > 0:
		fx.call("queue_redraw")
	return added


static func burn_webs_near(fx: Node, grid: GridManager, center: Vector2i) -> int:
	if fx == null:
		return 0
	var webs: Dictionary = fx.get("webbed_cells") as Dictionary
	var cleared := 0
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var k := Vector2i(center.x + dx, center.y + dy)
			if webs.erase(k):
				cleared += 1
				if grid != null and DisplayServer.get_name() != "headless":
					var wp := grid.grid_to_world(k.y, k.x)
					FeedbackFX.spawn_ring_burst(fx, wp, Color(1.0, 0.56, 0.18, 0.9), 52.0, 0.28)
	if cleared > 0:
		fx.call("queue_redraw")
	return cleared
