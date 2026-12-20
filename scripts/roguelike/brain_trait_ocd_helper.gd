extends RefCounted
class_name BrainTraitOcdHelper

## 强迫症大脑对称检测、宽限期计时与永久秩序惩罚辅助类
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func tick(rt: BrainTraitRuntime, delta: float) -> void:
	var grid := rt.game_manager.get("grid_manager") as Node
	if rt.ocd_tilt_timer > 0.0:
		rt.ocd_tilt_timer = maxf(0.0, rt.ocd_tilt_timer - delta)
	var expired := false
	for gp_v in rt.ocd_grace.keys():
		var gp: Vector2i = gp_v
		if grid == null or grid.call("get_plant_at", gp.y, gp.x) == null:
			rt.ocd_grace.erase(gp)
			continue
		var t := float(rt.ocd_grace[gp]) - delta
		if t <= 0.0:
			rt.ocd_grace.erase(gp)
			if not is_pair_matched(grid, gp.y, gp.x):
				expired = true
		else:
			rt.ocd_grace[gp] = t
	if expired:
		if BrainLevelTraitService.has_special(null, "ocd_perm_cap") and not bool(rt.get("ocd_shield_used")):
			rt.set("ocd_shield_used", true)
			_toast(rt, "强迫症执念护盾抵消本次对称超时！", Color(0.42, 0.90, 1.0))
		else:
			trigger_break(rt, "对称超时！秩序层数清零，焦躁 3s")
	elif rt.ocd_grace.is_empty() and rt.ocd_tilt_timer <= 0.0 and is_lawn_symmetric(grid):
		rt.ocd_tick_timer -= delta
		if rt.ocd_tick_timer <= 0.0:
			rt.ocd_tick_timer = 6.0
			if rt.ocd_stacks < 8:
				rt.ocd_stacks += 1
				_toast(rt, "强迫症【秩序执念】%d/8 层！" % rt.ocd_stacks, Color(0.42, 0.90, 1.0))
	if not rt.ocd_grace.is_empty():
		rt.queue_redraw()


static func is_pair_matched(grid: Node, row: int, col: int) -> bool:
	if row == 2:
		return true
	var p1 := grid.call("get_plant_at", row, col) as Node
	var p2 := grid.call("get_plant_at", 4 - row, col) as Node
	if p1 == null and p2 == null:
		return true
	if p1 == null or p2 == null or p1.get("plant_data") == null or p2.get("plant_data") == null:
		return false
	return (p1.get("plant_data") as PlantData).plant_id == (p2.get("plant_data") as PlantData).plant_id


static func is_lawn_symmetric(grid: Node) -> bool:
	if grid == null or (grid.call("get_all_plants") as Array).is_empty():
		return false
	for r in [0, 1]:
		for c in range(GridManager.COLS):
			if not is_pair_matched(grid, r, c):
				return false
	return true


static func trigger_break(rt: BrainTraitRuntime, msg: String) -> void:
	rt.ocd_stacks = 0
	rt.ocd_tick_timer = 6.0
	rt.ocd_tilt_timer = 3.0
	_toast(rt, msg, Color(1.0, 0.52, 0.36))


static func on_plant_placed(rt: BrainTraitRuntime, gp: Vector2i) -> void:
	var grid := rt.game_manager.get("grid_manager") as Node if rt.game_manager else null
	if gp.y != 2 and grid != null:
		var mirror := Vector2i(gp.x, 4 - gp.y)
		if is_pair_matched(grid, gp.y, gp.x):
			rt.ocd_grace.erase(gp); rt.ocd_grace.erase(mirror)
		else:
			rt.ocd_grace[gp] = TravelRunService.get_ocd_grace_sec() + (4.0 if BrainLevelTraitService.has_special(null, "ocd_grace_plus") else 0.0)
	rt.queue_redraw()


static func on_plant_shoveled(rt: BrainTraitRuntime, gp: Vector2i) -> void:
	rt.ocd_grace.erase(gp)
	var grid := rt.game_manager.get("grid_manager") as Node if rt.game_manager else null
	if gp.y != 2 and grid != null and grid.call("get_plant_at", 4 - gp.y, gp.x) != null:
		rt.ocd_grace[Vector2i(gp.x, 4 - gp.y)] = TravelRunService.get_ocd_grace_sec() + (4.0 if BrainLevelTraitService.has_special(null, "ocd_grace_plus") else 0.0)
	rt.queue_redraw()


static func get_mirror_bite_mult(plant: Node, grid: Node) -> float:
	return BrainTraitModifiers.get_mirror_bite_mult(plant, grid)


static func apply_perm_penalty(rt: BrainTraitRuntime, rd: Node, msg: String) -> void:
	rt.ocd_wave_broken = true
	var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
	bs["ocd_perm"] = maxi(0, int(bs.get("ocd_perm", 0)) - 2)
	rd.set("brain_state", bs)
	trigger_break(rt, msg)


static func on_wave_finished(rt: BrainTraitRuntime) -> void:
	if rt.ocd_wave_broken:
		return
	var rd := rt.get_tree().root.get_node_or_null("RunData") if rt.get_tree() else null
	if rd != null and int(rt.game_manager.get("lives")) >= int(rd.get("wave_start_lives")) and int(rd.get("wave_mowers_used")) == 0:
		var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
		var perm_cap := 15 if BrainLevelTraitService.has_special(rd, "ocd_perm_cap") else 10
		bs["ocd_perm"] = mini(perm_cap, int(bs.get("ocd_perm", 0)) + 1)
		rd.set("brain_state", bs)


static func _toast(rt: BrainTraitRuntime, msg: String, col: Color) -> void:
	var hud := rt.game_manager.get("hud") as Node if rt.game_manager else null
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)
