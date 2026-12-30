extends RefCounted
class_name CellStackCardHighlightHelper

## 持卡上下文克制提示（零 Autoload 静态引用）
## - 仅在手持护壳卡（pumpkin 等）或载体卡（flower_pot / lily_pad 等）时激活
## - 严格复用 MultiCellHelper.can_place_footprint() 与 CellSlotHelper.resolve_slot()，杜绝误导性高亮
## - 已有护壳（含残血）绝不高亮；健康目标仅绘静态淡底弧，主植物低血/濒危时轻微呼吸

const COLOR_SHELL_ARC := Color("#F5A623")
const COLOR_CARRIER_ARC := Color("#38A8F2")
const ARC_SEGMENTS := 12


static func is_supported_card(pd: PlantData) -> bool:
	if pd == null:
		return false
	var slot := CellSlotHelper.resolve_slot(pd)
	return slot == CellSlotHelper.Slot.SHELL or slot == CellSlotHelper.Slot.CARRIER


static func get_highlighted_cells(grid: Node, active_plant: PlantData, env_ctrl: Node = null, skip_grid: Vector2i = Vector2i(-1, -1)) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if grid == null or not is_instance_valid(grid) or not is_supported_card(active_plant):
		return out
	var cells_v: Variant = grid.get("cells")
	if not (cells_v is Array):
		return out
	var slot := CellSlotHelper.resolve_slot(active_plant)
	var is_shell := slot == CellSlotHelper.Slot.SHELL
	var is_roof := RoofLayoutHelper.is_roof_active(grid)
	for cv: Variant in (cells_v as Array):
		if not (cv is Node) or not is_instance_valid(cv):
			continue
		var cell := cv as Node
		var gp_v: Variant = cell.get("grid_pos")
		if not (gp_v is Vector2i):
			continue
		var gp := gp_v as Vector2i
		if gp == skip_grid:
			continue
		var main_v: Variant = cell.get("current_plant")
		if not CellStackLayoutHelper.is_active_plant(main_v):
			continue
		var main_p := main_v as Node
		var check := MultiCellHelper.can_place_footprint(grid, gp.y, gp.x, active_plant, env_ctrl)
		if not bool(check.get("ok", false)):
			continue
		var max_hp := maxf(1.0, float(main_p.get("max_effective_health")))
		var cur_hp := clampf(float(main_p.get("current_health")), 0.0, max_hp)
		var tier := CellStackLayoutHelper.compute_hp_tier(cur_hp, max_hp, "main", false)
		var urgent := (tier == "low" or tier == "critical")
		var world_pos := (cell as Node2D).position if cell is Node2D else Vector2.ZERO
		out.append({
			"cell": cell,
			"grid_pos": gp,
			"world_pos": world_pos,
			"slot": "shell" if is_shell else "carrier",
			"urgent": urgent,
			"is_roof": is_roof,
		})
	return out


static func draw_card_context_highlights(canvas: CanvasItem, grid: Node, active_plant: PlantData, pulse_time: float, hover_grid: Vector2i = Vector2i(-1, -1), env_ctrl: Node = null) -> int:
	if canvas == null or grid == null or not is_supported_card(active_plant):
		return 0
	var items := get_highlighted_cells(grid, active_plant, env_ctrl, hover_grid)
	if items.is_empty():
		return 0
	var pulse_v := 0.5 + 0.5 * sin(pulse_time * 4.5)
	var is_mob := PlatformProfile.is_mobile()
	var rx := 34.0 if is_mob else 31.0
	var ry := 9.0
	var y_off := 34.0 if is_mob else 32.0
	for item: Dictionary in items:
		var is_shell := str(item["slot"]) == "shell"
		var urgent := bool(item["urgent"])
		var base_col := COLOR_SHELL_ARC if is_shell else COLOR_CARRIER_ARC
		var alpha := (0.58 + 0.26 * pulse_v) if urgent else (0.34 if is_shell else 0.32)
		var width := (2.6 if urgent else 1.8) if is_mob else (2.2 if urgent else 1.5)
		var center := (item["world_pos"] as Vector2) + Vector2(0.0, y_off)
		if bool(item["is_roof"]):
			center.y -= 4.0
		var pts := PackedVector2Array()
		pts.resize(ARC_SEGMENTS + 1)
		for i: int in range(ARC_SEGMENTS + 1):
			var ang := lerpf(0.18 * PI, 0.82 * PI, float(i) / float(ARC_SEGMENTS))
			pts[i] = Vector2(center.x + cos(ang) * rx, center.y + sin(ang) * ry)
		canvas.draw_polyline(pts, Color(base_col.r, base_col.g, base_col.b, alpha), width, true)
	return items.size()
