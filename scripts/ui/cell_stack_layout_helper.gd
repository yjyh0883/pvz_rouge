extends RefCounted
class_name CellStackLayoutHelper

## 堆叠格「一体式复合血槽」纯几何与状态计算器（零 Autoload 静态引用）
## - 固定纵序 shell -> main -> carrier，三层独立色相（禁止统一转红、禁止每层红框）
## - 区分有效轨道总高 content_h 与含上下 1px 外框包围高 visual_h = content_h + 2
## - 统一四向 min(...) 底边安全约束（地形首选值 / 坡面左右外沿 / 下一行植物顶沿 / 屏幕安全底线）

const COLOR_SHELL := Color("#F5A623")
const COLOR_SHELL_LOW := Color("#FF7A1A")
const COLOR_SHELL_CRIT_HI := Color("#FFF0B8")
const COLOR_MAIN := Color("#52C43F")
const COLOR_MAIN_LOW := Color("#EE3322")
const COLOR_MAIN_CRIT_HI := Color("#FF6B5A")
const COLOR_CARRIER := Color("#38A8F2")
const COLOR_CARRIER_CRIT_HI := Color("#9CF6FF")
const COLOR_DANGER := COLOR_MAIN_LOW
const COLOR_BG := Color(0.10, 0.10, 0.08, 0.88)
const COLOR_BORDER := Color("#12100C")
const COLOR_DIVIDER := Color(0.06, 0.05, 0.04, 0.72)
const COLOR_HEAVY_FLASH := Color(1.0, 0.95, 0.72, 1.0)

const IDLE_FADE_DELAY := 2.8
const LOW_RATIO := 1.0 / 3.0
const CRIT_RATIO := 0.15
const CARRIER_CRIT_NECESSARY := 0.30
const CARRIER_CRIT_OPTIONAL := 0.25
const HEALTHY_SILENT_RATIO := 0.80
const CARRIER_SILENT_NECESSARY := 0.60
const CARRIER_SILENT_OPTIONAL := 0.50
const BOTTOM_SAFE_Y := 704.0
const BORDER_PX := 1.0


static func is_active_plant(node: Variant) -> bool:
	if node == null or not is_instance_valid(node) or not (node is Node):
		return false
	var p := node as Node
	return not p.is_queued_for_deletion() and bool(p.get("is_active"))


static func collect_cell_layers(cell: Node, include_multicell_main: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cell == null or not is_instance_valid(cell):
		return out
	var sh: Variant = cell.get("shell_plant")
	if is_active_plant(sh):
		out.append({"slot": "shell", "plant": sh as Node})
	var main: Variant = cell.get("current_plant")
	if is_active_plant(main):
		var main_n := main as Node
		if include_multicell_main or not MultiCellHelper.is_multi_cell_plant(main_n):
			out.append({"slot": "main", "plant": main_n})
	var car: Variant = cell.get("carrier_plant")
	if is_active_plant(car):
		out.append({"slot": "carrier", "plant": car as Node})
	return out


static func has_any_active_plant(cell: Node) -> bool:
	return not collect_cell_layers(cell, true).is_empty()


static func uses_cell_stack_plate(cell: Node) -> bool:
	if cell == null or not is_instance_valid(cell):
		return false
	if collect_cell_layers(cell, false).size() >= 2:
		return true
	var main: Variant = cell.get("current_plant")
	if is_active_plant(main) and MultiCellHelper.is_multi_cell_plant(main as Node):
		if is_active_plant(cell.get("carrier_plant")):
			return true
	return false


static func is_necessary_carrier(cell: Node, grid: Node = null) -> bool:
	if cell == null or not is_instance_valid(cell):
		return false
	var g := grid if grid != null else cell.get_parent()
	if RoofLayoutHelper.is_roof_active(g) or WaterUnitVisualHelper.is_waterpark_roof(g):
		return true
	if int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER:
		return true
	var main: Variant = cell.get("current_plant")
	if is_active_plant(main) and MultiCellHelper.is_multi_cell_plant(main as Node):
		return true
	return false


static func get_primary_crest_owner(cell: Node) -> Node:
	if cell == null or not is_instance_valid(cell):
		return null
	var main: Variant = cell.get("current_plant")
	if is_active_plant(main) and not MultiCellHelper.is_multi_cell_plant(main as Node):
		return main as Node
	var sh: Variant = cell.get("shell_plant")
	if is_active_plant(sh):
		return sh as Node
	var car: Variant = cell.get("carrier_plant")
	if is_active_plant(car):
		if is_active_plant(main) and MultiCellHelper.is_multi_cell_plant(main as Node):
			return null
		return car as Node
	return null


static func get_layer_color(slot: String) -> Color:
	match slot:
		"shell":
			return COLOR_SHELL
		"carrier":
			return COLOR_CARRIER
		_:
			return COLOR_MAIN


static func get_layer_fill_color(slot: String, tier: String, pulse_v: float = 0.0) -> Color:
	var t := clampf(pulse_v, 0.0, 1.0)
	match slot:
		"shell":
			if tier == "critical":
				return COLOR_SHELL_LOW.lerp(COLOR_SHELL_CRIT_HI, t)
			return COLOR_SHELL_LOW if tier == "low" else COLOR_SHELL
		"carrier":
			if tier == "critical":
				return COLOR_CARRIER.lerp(COLOR_CARRIER_CRIT_HI, t)
			return COLOR_CARRIER
		_:
			if tier == "critical":
				return COLOR_MAIN_LOW.lerp(COLOR_MAIN_CRIT_HI, t)
			return COLOR_MAIN_LOW if tier == "low" else COLOR_MAIN


static func compute_hp_tier(cur: float, max_hp: float, slot: String = "main", necessary_carrier: bool = false) -> String:
	var eff_max := maxf(1.0, max_hp)
	if cur >= eff_max - 0.1:
		return "full"
	var ratio := clampf(cur / eff_max, 0.0, 1.0)
	var crit_line := (CARRIER_CRIT_NECESSARY if necessary_carrier else CARRIER_CRIT_OPTIONAL) if slot == "carrier" else CRIT_RATIO
	if ratio <= crit_line:
		return "critical"
	if ratio > 0.50:
		return "normal"
	if ratio > LOW_RATIO:
		return "medium"
	return "low"


static func should_hide_healthy_idle(ratio: float, idle_t: float, force_full: bool) -> bool:
	return (not force_full) and idle_t >= IDLE_FADE_DELAY and ratio > HEALTHY_SILENT_RATIO

static func should_show_carrier_in_stack(ratio: float, idle_t: float, necessary: bool, has_other_layer: bool, force_full: bool) -> bool:
	if (not has_other_layer) or force_full or idle_t < IDLE_FADE_DELAY: return true
	return ratio <= (CARRIER_SILENT_NECESSARY if necessary else CARRIER_SILENT_OPTIONAL)

static func compute_layer_alpha(tier: String, idle_t: float, is_mobile: bool, force_full: bool) -> float:
	if tier == "full": return 0.0
	if force_full or idle_t < IDLE_FADE_DELAY or tier == "critical": return 1.0
	if tier == "low": return 0.90 if is_mobile else 0.85
	if tier == "medium": return 0.65 if is_mobile else 0.50
	return 0.34 if is_mobile else 0.24


static func get_crest_size(is_mobile: bool) -> Vector2:
	return Vector2(20.0, 21.0) if is_mobile else Vector2(15.0, 16.0)


static func get_crest_x(is_mobile: bool) -> float:
	return -41.0 if is_mobile else -36.0


static func compute_composite_metrics(slots: Array, is_mobile: bool, compact_row: bool, has_crest: bool) -> Dictionary:
	var bar_w := 60.0 if is_mobile else 54.0
	var crest_sz := get_crest_size(is_mobile)
	var crest_x := get_crest_x(is_mobile)
	var bar_x := -19.0 if has_crest else (-bar_w * 0.5)
	var heights: Array[float] = []
	var content_h := 0.0
	var count := slots.size()
	for s_v: Variant in slots:
		var slot := str(s_v)
		var h := 4.0
		if count == 1:
			h = (6.0 if is_mobile else 5.0) if slot == "main" else 4.0
		else:
			if slot == "shell":
				h = 3.0
			elif slot == "carrier":
				h = 2.0 if compact_row else 3.0
			else:
				h = (5.0 if compact_row else 6.0) if is_mobile else 5.0
		heights.append(h)
		content_h += h
	var outer_left := minf(bar_x - BORDER_PX, crest_x) if has_crest else (bar_x - BORDER_PX)
	var outer_right := bar_x + bar_w + BORDER_PX
	return {
		"bar_x": bar_x,
		"bar_w": bar_w,
		"crest_x": crest_x,
		"crest_sz": crest_sz,
		"heights": heights,
		"content_h": content_h,
		"visual_h": (content_h + BORDER_PX * 2.0) if content_h > 0.0 else 0.0,
		"total_h": content_h,
		"outer_left": outer_left,
		"outer_right": outer_right,
	}


static func compute_bar_metrics(count: int, is_mobile: bool, compact_row: bool) -> Dictionary:
	var demo_slots: Array[String] = []
	if count >= 1:
		demo_slots.append("main")
	if count >= 2:
		demo_slots.insert(0, "shell")
	if count >= 3:
		demo_slots.append("carrier")
	return compute_composite_metrics(demo_slots, is_mobile, compact_row, false)


static func get_cell_crest_top_offset(is_mobile: bool) -> float:
	return -44.0 if is_mobile else -42.0


static func _is_pool_layout(grid: Node, cell: Node) -> bool:
	if int(cell.get("terrain_type")) == TerrainRule.TerrainType.WATER:
		return true
	if grid != null and grid.has_method("get_cell"):
		var mid := grid.call("get_cell", 2, 0) as Node
		if mid != null and int(mid.get("terrain_type")) == TerrainRule.TerrainType.WATER:
			return true
	return false


static func compute_safe_bottom_anchor(cell: Node, grid: Node, outer_left: float, outer_right: float, is_mobile: bool) -> Dictionary:
	if cell == null or not (cell is Node2D):
		return {"anchor_bottom_y": 48.0 if is_mobile else 45.0, "compact_row": false, "dy_next": 114.0}
	var cpos := (cell as Node2D).position
	var gp: Vector2i = cell.get("grid_pos") as Vector2i
	var is_roof := RoofLayoutHelper.is_roof_active(grid)
	var is_wp := WaterUnitVisualHelper.is_waterpark_roof(grid)
	var pref_y := 48.0 if is_mobile else 45.0
	if is_wp:
		pref_y = 36.0
	elif is_roof:
		pref_y = 36.0 if gp.x < 5 else 39.0
	elif _is_pool_layout(grid, cell):
		pref_y = 46.0 if is_mobile else 43.0

	var slope_y_max := INF
	if is_roof and not is_wp:
		var half_h := RoofLayoutHelper.ROOF_CELL_H * 0.5
		var s_mid := RoofLayoutHelper.get_slope_y(cpos.x)
		var dy_l := RoofLayoutHelper.get_slope_y(cpos.x + outer_left) - s_mid
		var dy_r := RoofLayoutHelper.get_slope_y(cpos.x + outer_right) - s_mid
		slope_y_max = half_h + minf(dy_l, dy_r) - 3.0 - BORDER_PX

	var dy_next := 114.0
	var next_bound := BOTTOM_SAFE_Y - cpos.y - BORDER_PX
	if grid != null and grid.has_method("get_cell") and gp.y < GridManager.ROWS - 1:
		var next_cell := grid.call("get_cell", gp.y + 1, gp.x) as Node2D
		if next_cell != null:
			dy_next = next_cell.position.y - cpos.y
			next_bound = dy_next + get_cell_crest_top_offset(is_mobile) - 2.0 - BORDER_PX

	var anchor_bottom_y := minf(pref_y, minf(slope_y_max, next_bound))
	anchor_bottom_y = _avoid_multicell_controls(cell, cpos, outer_left, outer_right, anchor_bottom_y)
	return {
		"anchor_bottom_y": anchor_bottom_y,
		"compact_row": dy_next < 98.0,
		"dy_next": dy_next,
	}


static func _avoid_multicell_controls(cell: Node, cpos: Vector2, outer_left: float, outer_right: float, anchor_bottom_y: float) -> float:
	var main: Variant = cell.get("current_plant")
	if not is_active_plant(main) or not MultiCellHelper.is_multi_cell_plant(main as Node):
		return anchor_bottom_y
	var mp := main as Node2D
	var w := maxf(20.0, outer_right - outer_left)
	var bar_h := 14.0
	var bar_rect := Rect2(cpos.x + outer_left, cpos.y + anchor_bottom_y - bar_h + BORDER_PX, w, bar_h)
	for prop: String in ["_auto_btn", "_reload_bar"]:
		var ctrl_v: Variant = mp.get(prop)
		if not (ctrl_v is Control):
			continue
		var ctrl := ctrl_v as Control
		if not is_instance_valid(ctrl) or not ctrl.visible:
			continue
		var crect := Rect2(mp.position + ctrl.position, ctrl.size)
		if bar_rect.intersects(crect):
			anchor_bottom_y = minf(anchor_bottom_y, (crect.position.y - 3.0 - BORDER_PX) - cpos.y)
			bar_rect.position.y = cpos.y + anchor_bottom_y - bar_h + BORDER_PX
	return anchor_bottom_y
