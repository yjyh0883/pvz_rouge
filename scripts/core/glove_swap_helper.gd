extends RefCounted
class_name GloveSwapHelper

## 战术大师手套双株互换（仅交换主体层，保留载具/南瓜壳）与十字超频/双向箭头预览（零 Autoload 静态引用）


static func is_swap_enabled() -> bool:
	return ToolUpgradeService.is_swap_unlocked()


static func can_pick_plant(target: PlantBase) -> Dictionary:
	if target == null or not is_instance_valid(target) or target.plant_data == null:
		return {"ok": false, "reason": "该格没有可移动的植物"}
	if LawnPotionService.is_plant_glove_locked(target):
		return {"ok": false, "reason": "被骨胶硬化锁定，无法移动！"}
	var w: int = ToolUpgradeService.get_plant_weight(target.plant_data)
	var mw: int = ToolUpgradeService.get_glove_max_weight()
	if w > mw:
		var need_lv: int = 3 if w >= ToolUpgradeService.WEIGHT_MULTI else 2
		return {"ok": false, "reason": "体格过重（需 Lv.%d 手套）" % need_lv}
	if ZombieCanalNetter.is_plant_net_bound(target):
		return {"ok": false, "reason": "被湿渔网缠住，击杀/打断渔夫可断绳脱困！"}
	if target.plant_data.plant_type == "bomber":
		if target is PotatoMine:
			return {"ok": true, "reason": ""}
		if target is Squash:
			if (target as Squash).is_jumping:
				return {"ok": false, "reason": "窝瓜跃起中，无法移动！"}
			return {"ok": true, "reason": ""}
		if target is ExplodeONut:
			var en := target as ExplodeONut
			if en.is_rolling or en.has_detonated:
				return {"ok": false, "reason": "爆破植物引爆中，无法移动！"}
			return {"ok": true, "reason": ""}
		return {"ok": false, "reason": "爆破植物引爆中，无法移动！"}
	return {"ok": true, "reason": ""}


static func _is_main_layer_plant(cell: Node, p: Node) -> bool:
	if cell == null or p == null or not is_instance_valid(p):
		return false
	return cell.get("current_plant") == p and not CarrierHelper.is_carrier_plant(p) and not CellSlotHelper.is_shell_plant(p)


static func can_host_moved_main_plant(grid: Node, cell: Node, pd: PlantData, env_ctrl: Node) -> Dictionary:
	if grid == null or cell == null or pd == null:
		return {"ok": false, "reason": "目标格不可放置该植物！"}
	if CraterService.has_crater(cell):
		return {"ok": false, "reason": "弹坑尚未恢复！"}
	if BossCrackTileService.blocks_plant(cell, pd):
		return {"ok": false, "reason": "地裂尚未平复！"}
	if EarlyBossCombat.blocks_plant(cell, pd) or LawnPotionService.is_cell_locked(cell):
		return {"ok": false, "reason": "该格暂不可放置"}
	if not bool(cell.get("is_available")):
		return {"ok": false, "reason": "目标格不可放置该植物！"}
	var terrain := int(cell.get("terrain_type"))
	if terrain == TerrainRule.TerrainType.GRAVE:
		return {"ok": false, "reason": "墓碑格无法放置植物！"}
	if ZombiePansidongFx.is_cell_webbed(cell) and not (pd.plant_id in ["cherry_bomb", "jalapeno", "doom_shroom", "blover"]):
		return {"ok": false, "reason": "该格被蛛网封锁！"}
	var has_car := bool(cell.call("has_carrier"))
	var car_id := str(cell.call("get_carrier_id"))
	var on_roof := RoofLayoutHelper.is_roof_active(cell.get_parent())
	var terrain_ok := false
	if pd.terrain_mask != 0:
		var bit := CellSlotHelper.terrain_to_mask_bit(terrain)
		terrain_ok = ((pd.terrain_mask & bit) != 0 or (has_car and (pd.terrain_mask & 128) != 0)) and (not on_roof or car_id == "flower_pot")
	elif on_roof:
		terrain_ok = car_id == "flower_pot"
	elif pd.plant_id in ["cattail", "blover"]:
		terrain_ok = true
	elif pd.plant_id == "sea_shroom":
		terrain_ok = not has_car and not (terrain in [TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.LAVA_TILE])
	elif terrain == TerrainRule.TerrainType.WATER:
		terrain_ok = car_id == "lily_pad" or ("aquatic" in pd.tags)
	else:
		terrain_ok = TerrainRule.can_place_plant(terrain, pd)
	if not terrain_ok:
		return {"ok": false, "reason": "目标格地形不兼容！"}
	if env_ctrl != null and env_ctrl.has_method("can_place_plant_eco"):
		var gp := cell.get("grid_pos") as Vector2i
		var eco: Dictionary = env_ctrl.call("can_place_plant_eco", gp.y, gp.x, pd) as Dictionary
		if not bool(eco.get("ok", true)):
			return {"ok": false, "reason": str(eco.get("reason", "积水过深！"))}
	return {"ok": true, "reason": ""}


static func can_swap_cells(grid: Node, from_gp: Vector2i, to_gp: Vector2i, env_ctrl: Node) -> Dictionary:
	if not is_swap_enabled():
		return {"ok": false, "reason": "仅战术大师可交换"}
	if grid == null or from_gp == to_gp:
		return {"ok": false, "reason": ""}
	var from_c := grid.call("get_cell", from_gp.y, from_gp.x) as Node
	var to_c := grid.call("get_cell", to_gp.y, to_gp.x) as Node
	if from_c == null or to_c == null:
		return {"ok": false, "reason": ""}
	var p_a := from_c.get("current_plant") as PlantBase
	var p_b := to_c.get("current_plant") as PlantBase
	if not _is_main_layer_plant(from_c, p_a) or not _is_main_layer_plant(to_c, p_b):
		return {"ok": false, "reason": "仅可交换主体植物"}
	var chk_a := can_pick_plant(p_a)
	if not bool(chk_a["ok"]):
		return chk_a
	var chk_b := can_pick_plant(p_b)
	if not bool(chk_b["ok"]):
		return chk_b
	var host_a := can_host_moved_main_plant(grid, to_c, p_a.plant_data, env_ctrl)
	if not bool(host_a["ok"]):
		return host_a
	var host_b := can_host_moved_main_plant(grid, from_c, p_b.plant_data, env_ctrl)
	if not bool(host_b["ok"]):
		return host_b
	return {"ok": true, "reason": ""}


static func rescale_hp_after_move(plant: PlantBase, new_terrain: int) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var old_max := maxf(1.0, plant.max_effective_health)
	var ratio := clampf(plant.current_health / old_max, 0.0, 1.0)
	plant.cell_terrain = new_terrain
	var new_max := maxf(1.0, plant.get_effective_stat("max_health"))
	plant.max_effective_health = new_max
	plant.current_health = clampf(new_max * ratio, 1.0, new_max)
	plant.refresh_damage_visuals()
	plant._update_health_bar()


static func _reset_potato_if_unarmed(plant: PlantBase) -> void:
	if plant is PotatoMine:
		var pm := plant as PotatoMine
		if pm.is_armed and pm.anim_sprite != null and pm.anim_sprite.sprite_frames != null and pm.anim_sprite.sprite_frames.has_animation("idle"):
			pm.anim_sprite.play("idle")
		elif not pm.is_armed:
			pm.arm_timer = pm.get_arm_duration()
			if pm.anim_sprite != null and pm.anim_sprite.sprite_frames != null and pm.anim_sprite.sprite_frames.has_animation("init"):
				pm.anim_sprite.play("init")


static func execute_swap(gm: Node, from_gp: Vector2i, to_gp: Vector2i) -> Dictionary:
	var grid := gm.get("grid_manager") as Node if gm != null else null
	var env_ctrl := gm.get("environment_controller") as Node if gm != null else null
	var chk := can_swap_cells(grid, from_gp, to_gp, env_ctrl)
	if not bool(chk["ok"]):
		return chk
	var from_c := grid.call("get_cell", from_gp.y, from_gp.x) as Node
	var to_c := grid.call("get_cell", to_gp.y, to_gp.x) as Node
	var p_a := from_c.get("current_plant") as PlantBase
	var p_b := to_c.get("current_plant") as PlantBase
	from_c.call("remove_plant")
	to_c.call("remove_plant")
	to_c.call("place_plant", p_a)
	from_c.call("place_plant", p_b)
	rescale_hp_after_move(p_a, int(to_c.get("terrain_type")))
	rescale_hp_after_move(p_b, int(from_c.get("terrain_type")))
	_reset_potato_if_unarmed(p_a)
	_reset_potato_if_unarmed(p_b)
	TacticalSkillHelper.play_zen_landing_pop(p_a)
	TacticalSkillHelper.play_zen_landing_pop(p_b)
	var tree: SceneTree = grid.get_tree() if grid.is_inside_tree() else null
	var eb := tree.root.get_node_or_null("EventBus") if tree != null else null
	if eb != null:
		eb.plant_placed.emit(p_a, to_gp)
		eb.plant_placed.emit(p_b, from_gp)
	return {"ok": true, "primary": p_a, "swapped": p_b}


static func draw_tactician_glove_preview(canvas: CanvasItem, gm: Node, hover_grid: Vector2i, hover_world: Vector2, orig_grid: Vector2i, orig_world: Vector2, is_swap: bool, pulse: float) -> void:
	var grid := gm.get("grid_manager") as Node if gm != null else null
	if grid == null:
		return
	var cs := RoofLayoutHelper.get_cell_size(grid)
	var fill := Color(0.22, 0.96, 0.90, 0.14 + 0.05 * sin(pulse))
	var edge := Color(0.32, 1.0, 0.94, 0.62)
	for off: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var rr := hover_grid.y + off.y
		var cc := hover_grid.x + off.x
		if rr >= 0 and rr < GridManager.ROWS and cc >= 0 and cc < GridManager.COLS:
			var wc: Vector2 = grid.call("grid_to_world", rr, cc) as Vector2
			var rect := Rect2(wc - cs * 0.5 + Vector2(6.0, 6.0), cs - Vector2(12.0, 12.0))
			canvas.draw_rect(rect, fill)
			canvas.draw_rect(rect, edge, false, 1.8)
	if not is_swap or orig_grid == hover_grid:
		return
	var dir := (hover_world - orig_world).normalized()
	if dir.length_squared() < 0.01:
		return
	var perp := Vector2(-dir.y, dir.x) * 7.0
	var p1 := orig_world + dir * 24.0 + perp
	var p2 := hover_world - dir * 24.0 + perp
	var q1 := hover_world - dir * 24.0 - perp
	var q2 := orig_world + dir * 24.0 - perp
	var col := Color(1.0, 0.90, 0.28, 0.92)
	canvas.draw_line(p1, p2, col, 3.0)
	canvas.draw_line(p2, p2 - dir * 11.0 + perp * 0.9, col, 3.0)
	canvas.draw_line(p2, p2 - dir * 11.0 - perp * 0.9, col, 3.0)
	canvas.draw_line(q1, q2, Color(0.32, 1.0, 0.94, 0.92), 3.0)
	canvas.draw_line(q2, q2 + dir * 11.0 + perp * 0.9, Color(0.32, 1.0, 0.94, 0.92), 3.0)
	canvas.draw_line(q2, q2 + dir * 11.0 - perp * 0.9, Color(0.32, 1.0, 0.94, 0.92), 3.0)
