extends Node2D
class_name CellStackPlate

## 格子级「一体式复合血槽」绘制器（零 Autoload 静态引用）
## - 固定纵序 shell -> main -> carrier，共用单层深色底槽与 1px 外框
## - 三层独立色相（橙/红/蓝），无每层红框、无左端色块
## - 2~4 阶盾牌收拢至左下角并与血槽对齐；无动画/无待静默项时自动 set_process(false)

const NODE_NAME := "CellStackPlate"
const HEAVY_FLASH_DURATION := 0.20

var _cell: Node = null
var _grid: Node = null
var _entries: Array[Dictionary] = []
var _rendered_rects: Array[Dictionary] = []
var _alpha_cache: Dictionary = {}
var _pulse_t: float = 0.0
var _metrics: Dictionary = {}
var _anchor_bottom_y: float = 45.0
var _has_crest: bool = false
var _necessary_carrier: bool = false
var _has_non_carrier_injured: bool = false


static func sync_cell(cell: Node) -> void:
	if cell == null or not is_instance_valid(cell): return
	var grid := cell.get_parent()
	var is_mob := PlatformProfile.is_mobile()
	var use_stack := CellStackLayoutHelper.uses_cell_stack_plate(cell)
	var existing := cell.get_node_or_null(NODE_NAME) as CellStackPlate
	if not use_stack:
		if existing != null:
			existing.visible = false; existing._entries.clear(); existing._rendered_rects.clear()
			existing._alpha_cache.clear(); existing.set_process(false)
		for entry: Dictionary in CellStackLayoutHelper.collect_cell_layers(cell, false):
			var p := entry["plant"] as Node
			if p.has_meta("_cell_stack_managed"): p.remove_meta("_cell_stack_managed")
			if p.has_method("refresh_tier_badges"):
				var full_hp := float(p.get("current_health")) >= float(p.get("max_effective_health")) - 0.1
				UnitLevelPlate.sync_plant_plate(p, not full_hp, int(p.get("star_level")) >= 2)
		return
	for entry: Dictionary in CellStackLayoutHelper.collect_cell_layers(cell, false):
		var p := entry["plant"] as Node
		p.set_meta("_cell_stack_managed", true)
		var hb := p.get("health_bar") as ProgressBar
		if hb != null and is_instance_valid(hb): hb.visible = false
	if existing == null:
		existing = CellStackPlate.new(); existing.name = NODE_NAME
		existing.z_as_relative = false; existing.z_index = 12; cell.add_child(existing)
	existing._cell = cell; existing._grid = grid
	existing._refresh_data(is_mob)


static func sync_cell_for_plant(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree(): return
	var tree := plant.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") if tree != null else null
	if grid == null or not grid.has_method("get_cell"): return
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i): return
	var cell := grid.call("get_cell", (gp_v as Vector2i).y, (gp_v as Vector2i).x) as Node
	if cell != null: sync_cell(cell)


static func refresh_all_cells(grid: Node) -> void:
	if grid == null or not is_instance_valid(grid): return
	var cells_v: Variant = grid.get("cells")
	if not (cells_v is Array): return
	for cv: Variant in (cells_v as Array):
		if cv is Node and is_instance_valid(cv): sync_cell(cv as Node)


func _sync_stacked_crests(is_mob: bool) -> void:
	if _cell == null or not is_instance_valid(_cell): return
	var owner := CellStackLayoutHelper.get_primary_crest_owner(_cell)
	var crest_sz := CellStackLayoutHelper.get_crest_size(is_mob)
	var crest_x := CellStackLayoutHelper.get_crest_x(is_mob)
	var crest_top_y := _anchor_bottom_y + CellStackLayoutHelper.BORDER_PX - crest_sz.y
	var cpos := (_cell as Node2D).position if _cell is Node2D else Vector2.ZERO
	_has_crest = false
	for entry: Dictionary in CellStackLayoutHelper.collect_cell_layers(_cell, false):
		var p := entry["plant"] as Node
		var is_owner := (p == owner)
		var tier := int(p.get("star_level"))
		var crest := p.get_node_or_null("LevelCrest") as Control
		if is_owner and tier >= 2 and p.get("is_rolling") != true:
			if crest == null: crest = UnitLevelPlate.ensure_plant_crest(p as Node2D)
			if crest != null:
				crest.size = crest_sz
				var d := ((p as Node2D).position - cpos) if p is Node2D else Vector2.ZERO
				crest.position = Vector2(crest_x - d.x, crest_top_y - d.y)
				crest.call("setup_level", tier, StatPipeline.get_star_color(tier), tier >= 4, false)
				crest.visible = true; _has_crest = true
		elif crest != null:
			crest.visible = false
		var sl := p.get("star_label") as Control
		if sl != null and str(entry["slot"]) == "main": sl.position = Vector2(12.0, -34.0)


func _refresh_data(is_mob: bool) -> void:
	_entries.clear(); _rendered_rects.clear()
	if _cell == null or not is_instance_valid(_cell):
		visible = false; set_process(false); return
	var owner := CellStackLayoutHelper.get_primary_crest_owner(_cell)
	var owner_has_crest: bool = (owner != null and int(owner.get("star_level")) >= 2 and owner.get("is_rolling") != true)
	var base_m := CellStackLayoutHelper.compute_composite_metrics(["shell", "main", "carrier"], is_mob, false, owner_has_crest)
	var anchor_info := CellStackLayoutHelper.compute_safe_bottom_anchor(_cell, _grid, float(base_m["outer_left"]), float(base_m["outer_right"]), is_mob)
	_anchor_bottom_y = float(anchor_info["anchor_bottom_y"])
	var compact_row := bool(anchor_info["compact_row"])
	_sync_stacked_crests(is_mob)
	if not PvzOptionsStyleHelper.is_plant_hp_bar_visible():
		visible = false; set_process(false); return

	_necessary_carrier = CellStackLayoutHelper.is_necessary_carrier(_cell, _grid)
	var cell_inspected := bool(_cell.get_meta("_cell_inspected", false))
	var tool_target_id := int(_cell.get_meta("_tool_target_plant_id", 0))
	var raw_injured: Array[Dictionary] = []
	_has_non_carrier_injured = false
	for layer: Dictionary in CellStackLayoutHelper.collect_cell_layers(_cell, false):
		var p := layer["plant"] as Node
		var slot := str(layer["slot"])
		var max_hp := maxf(1.0, float(p.get("max_effective_health")))
		var cur_hp := clampf(float(p.get("current_health")), 0.0, max_hp)
		var tier := CellStackLayoutHelper.compute_hp_tier(cur_hp, max_hp, slot, _necessary_carrier)
		if tier == "full":
			_alpha_cache.erase(p.get_instance_id()); continue
		if slot != "carrier": _has_non_carrier_injured = true
		raw_injured.append({
			"slot": slot, "plant": p, "pid": p.get_instance_id(),
			"cur": cur_hp, "max": max_hp, "ratio": clampf(cur_hp / max_hp, 0.0, 1.0), "tier": tier,
		})

	var shown_slots: Array[String] = []
	var needs_tick := false
	for item: Dictionary in raw_injured:
		var p := item["plant"] as Node
		var pid := int(item["pid"])
		var slot := str(item["slot"])
		var tier := str(item["tier"])
		var idle_t := float(p.get_meta("_hp_bar_idle_t", 0.0))
		var force_full := cell_inspected or (tool_target_id != 0 and tool_target_id == pid)
		if CellStackLayoutHelper.should_hide_healthy_idle(float(item["ratio"]), idle_t, force_full):
			_alpha_cache.erase(pid); continue
		if slot == "carrier" and not CellStackLayoutHelper.should_show_carrier_in_stack(float(item["ratio"]), idle_t, _necessary_carrier, _has_non_carrier_injured, force_full):
			_alpha_cache.erase(pid); continue
		var target_a := CellStackLayoutHelper.compute_layer_alpha(tier, idle_t, is_mob, force_full)
		var cur_a := float(_alpha_cache.get(pid, target_a))
		if absf(cur_a - target_a) > 0.01 or tier == "critical" or float(p.get_meta("_hp_heavy_flash_t", 0.0)) > 0.0 or ((not force_full) and idle_t < CellStackLayoutHelper.IDLE_FADE_DELAY):
			needs_tick = true
		item["target_a"] = target_a; item["alpha"] = cur_a
		_alpha_cache[pid] = cur_a
		_entries.append(item); shown_slots.append(slot)

	if _entries.is_empty():
		visible = false; set_process(false); return
	_metrics = CellStackLayoutHelper.compute_composite_metrics(shown_slots, is_mob, compact_row, _has_crest)
	visible = true; set_process(needs_tick); queue_redraw()


func _process(delta: float) -> void:
	if _cell == null or not is_instance_valid(_cell) or _entries.is_empty():
		set_process(false); return
	var is_mob := PlatformProfile.is_mobile()
	var cell_inspected := bool(_cell.get_meta("_cell_inspected", false))
	var tool_target_id := int(_cell.get_meta("_tool_target_plant_id", 0))
	var keep_alive := false
	_pulse_t += delta * 5.0
	for item: Dictionary in _entries:
		var p := item["plant"] as Node
		if not is_instance_valid(p):
			_refresh_data(is_mob); return
		var pid := int(item["pid"])
		var tier := str(item["tier"])
		var idle_t := float(p.get_meta("_hp_bar_idle_t", 0.0))
		var force_full := cell_inspected or (tool_target_id != 0 and tool_target_id == pid)
		if CellStackLayoutHelper.should_hide_healthy_idle(float(item["ratio"]), idle_t, force_full):
			_refresh_data(is_mob); return
		if str(item["slot"]) == "carrier" and not CellStackLayoutHelper.should_show_carrier_in_stack(float(item["ratio"]), idle_t, _necessary_carrier, _has_non_carrier_injured, force_full):
			_refresh_data(is_mob); return
		var target_a := CellStackLayoutHelper.compute_layer_alpha(tier, idle_t, is_mob, force_full)
		var cur_a := float(_alpha_cache.get(pid, target_a))
		if absf(cur_a - target_a) > 0.005:
			cur_a = move_toward(cur_a, target_a, delta * 2.4); keep_alive = true
		else:
			cur_a = target_a
		_alpha_cache[pid] = cur_a; item["alpha"] = cur_a; item["target_a"] = target_a
		if tier == "critical" or float(p.get_meta("_hp_heavy_flash_t", 0.0)) > 0.0 or ((not force_full) and idle_t < CellStackLayoutHelper.IDLE_FADE_DELAY):
			keep_alive = true
	queue_redraw()
	if not keep_alive: set_process(false)


func _draw() -> void:
	_rendered_rects.clear()
	if _entries.is_empty() or not PvzOptionsStyleHelper.is_plant_hp_bar_visible(): return
	var bar_x := float(_metrics.get("bar_x", -27.0))
	var bar_w := float(_metrics.get("bar_w", 54.0))
	var content_h := float(_metrics.get("content_h", 0.0))
	var heights: Array = _metrics.get("heights", [])
	var y_top := _anchor_bottom_y - content_h
	var outer_a := 0.0
	var max_heavy_t := 0.0
	for item: Dictionary in _entries:
		outer_a = maxf(outer_a, float(item.get("alpha", 1.0)))
		var p := item["plant"] as Node
		if is_instance_valid(p): max_heavy_t = maxf(max_heavy_t, float(p.get_meta("_hp_heavy_flash_t", 0.0)))

	var outer_rect := Rect2(bar_x - 1.0, y_top - 1.0, bar_w + 2.0, content_h + 2.0)
	var bg := CellStackLayoutHelper.COLOR_BG
	var bd := CellStackLayoutHelper.COLOR_BORDER
	draw_rect(outer_rect, Color(bg.r, bg.g, bg.b, 0.88 * outer_a))
	draw_rect(outer_rect, Color(bd.r, bd.g, bd.b, 0.96 * outer_a), false, 1.0)

	var pulse_v := 0.5 + 0.5 * sin(_pulse_t)
	var cur_y := y_top
	for i: int in range(_entries.size()):
		var item: Dictionary = _entries[i]
		var slot := str(item["slot"])
		var tier := str(item["tier"])
		var ratio := float(item["ratio"])
		var a := float(item["alpha"])
		var h := float(heights[i]) if i < heights.size() else 4.0
		var bar_rect := Rect2(bar_x, cur_y, bar_w, h)
		var fill_col := CellStackLayoutHelper.get_layer_fill_color(slot, tier, pulse_v)
		if ratio > 0.0:
			draw_rect(Rect2(bar_x, cur_y, maxf(2.0, bar_w * ratio), h), Color(fill_col.r, fill_col.g, fill_col.b, a))
		if i > 0:
			var dv := CellStackLayoutHelper.COLOR_DIVIDER
			draw_line(Vector2(bar_x, cur_y + 0.5), Vector2(bar_x + bar_w, cur_y + 0.5), Color(dv.r, dv.g, dv.b, 0.72 * outer_a), 1.0)
		var has_crit_icon := (slot == "carrier" and tier == "critical")
		if has_crit_icon:
			var r := 2.5 if h >= 3.0 else 2.0
			var c := Vector2(bar_x + bar_w - r - 1.5, cur_y + h * 0.5)
			var hi := CellStackLayoutHelper.COLOR_CARRIER_CRIT_HI
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), Color(hi.r, hi.g, hi.b, 0.75 + 0.25 * pulse_v))
		_rendered_rects.append({
			"slot": slot, "tier": tier, "alpha": a, "ratio": ratio, "color": fill_col,
			"has_crit_icon": has_crit_icon, "local_rect": bar_rect,
			"global_rect": Rect2(global_position + bar_rect.position, bar_rect.size),
		})
		cur_y += h

	if max_heavy_t > 0.0:
		var hf := CellStackLayoutHelper.COLOR_HEAVY_FLASH
		draw_rect(outer_rect, Color(hf.r, hf.g, hf.b, clampf(max_heavy_t / HEAVY_FLASH_DURATION, 0.0, 1.0)), false, 1.2)


func get_rendered_bar_rects() -> Array[Dictionary]:
	return _rendered_rects.duplicate(true)


func get_anchor_bottom_y() -> float:
	return _anchor_bottom_y


func get_total_height() -> float:
	return float(_metrics.get("content_h", 0.0))


func get_visual_height() -> float:
	return float(_metrics.get("visual_h", 0.0))


func get_group_bounds_local() -> Rect2:
	var bar_x := float(_metrics.get("bar_x", -27.0))
	var bar_w := float(_metrics.get("bar_w", 54.0))
	var content_h := float(_metrics.get("content_h", 0.0))
	var rect := Rect2(bar_x - 1.0, _anchor_bottom_y - content_h - 1.0, bar_w + 2.0, content_h + 2.0)
	if _has_crest:
		var cx := float(_metrics.get("crest_x", -36.0))
		var csz := _metrics.get("crest_sz", Vector2(15.0, 16.0)) as Vector2
		rect = rect.merge(Rect2(cx, _anchor_bottom_y + 1.0 - csz.y, csz.x, csz.y))
	return rect
