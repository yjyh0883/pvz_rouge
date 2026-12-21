extends RefCounted
class_name LastStandPlacementFeedback

const AIM_KEY: StringName = &"last_stand_aim"
const SHAKY: Color = Color(1.0, 0.68, 0.35, 0.88)
const STEADY: Color = Color(0.55, 1.0, 0.58, 0.94)


static func update_aim(preview: Node2D, real_delta: float, rd: Node) -> void :
	var gm: Node = preview.get("game_manager") as Node
	var data: PlantData = preview.get("_active_plant") as PlantData
	if not LastStandService.is_latched(gm) or data == null or not bool(preview.get("_hover_valid")) or not bool(preview.get("_hover_in_grid")):
		preview.remove_meta(AIM_KEY)
		return
	var hud: Node = gm.get("hud") as Node
	var grid: GridManager = gm.get("grid_manager") as GridManager
	var slot: int = int(hud.call("get_selected_slot")) if hud != null else -1
	if slot < 0 or grid == null:
		preview.remove_meta(AIM_KEY)
		return
	var raw_cell: Vector2i = grid.world_to_grid(preview.get("_mouse_pos"))
	var anchor: Vector2i = preview.get("_hover_grid")
	var stacked: bool = PlantStackService.can_stack_on_cell(grid.get_cell(anchor.y, anchor.x), data, rd)
	if LastStandService.is_jitter_exempt(data, stacked):
		preview.remove_meta(AIM_KEY)
		return
	var old: Dictionary = preview.get_meta(AIM_KEY, {}) as Dictionary
	var same_target: bool = old.get("cell") == raw_cell and old.get("slot") == slot and old.get("plant_id") == data.plant_id
	var elapsed: float = minf(LastStandService.STEADY_SECONDS, float(old["elapsed"]) + real_delta) if same_target else 0.0
	var candidates: Array[Vector2i] = []
	if elapsed < LastStandService.STEADY_SECONDS:
		candidates = LastStandService.get_neighbor_candidates(grid, gm.get("environment_controller") as Node, anchor, data)
	preview.set_meta(AIM_KEY, {"cell": raw_cell, "slot": slot, "plant_id": data.plant_id, "elapsed": elapsed, "candidates": candidates})
	var ghost: Sprite2D = preview.get("_ghost_sprite") as Sprite2D
	if ghost != null and not candidates.is_empty():
		var phase: float = float(preview.get("_pulse_time")) * 47.0
		ghost.position += Vector2(sin(phase) * 3.5, cos(phase * 1.21) * 1.6) * (1.0 - LastStandService.get_steady_progress(elapsed))


static func resolve_anchor(gm: Node, rd: Node, data: PlantData, raw_cell: Vector2i, anchor: Vector2i, slot: int) -> Vector2i:
	if not LastStandService.is_latched(gm) or LastStandService.is_jitter_exempt(data, false):
		return anchor
	var preview: Node = gm.get("placement_preview") as Node
	var aim: Dictionary = preview.get_meta(AIM_KEY, {}) as Dictionary if is_instance_valid(preview) else {}
	var elapsed: float = float(aim["elapsed"]) if aim.get("cell") == raw_cell and aim.get("slot") == slot and aim.get("plant_id") == data.plant_id else 0.0
	if elapsed >= LastStandService.STEADY_SECONDS:
		return anchor
	var rng: RandomNumberGenerator = RunRngService.next_for_run(rd, "last_stand_placement")
	return LastStandService.resolve_jitter_target(gm.get("grid_manager") as Node, gm.get("environment_controller") as Node, anchor, data, elapsed, rng)


static func draw_aim(canvas: CanvasItem, grid: GridManager, rect: Rect2, data: PlantData) -> void :
	var aim: Dictionary = canvas.get_meta(AIM_KEY, {}) as Dictionary
	if aim.is_empty() or grid == null:
		return
	var progress: float = LastStandService.get_steady_progress(float(aim["elapsed"]))
	var color: Color = STEADY if progress >= 1.0 else SHAKY
	var radius: float = 14.0
	var center: Vector2 = Vector2(rect.get_center().x, rect.end.y - 21.0)
	canvas.draw_rect(rect, color, false, 2.5)
	canvas.draw_arc(center, radius, 0.0, TAU, 28, Color(color, 0.36), 3.0, true)
	canvas.draw_arc(center, radius, - PI * 0.5, - PI * 0.5 + progress * TAU, 28, color, 3.0, true)
	for cell: Vector2i in aim.get("candidates", []):
		var point: Vector2 = MultiCellHelper.compute_world_center(grid, cell, data)
		var ghost_rect: = Rect2(point - rect.size * 0.5, rect.size).grow(-5.0)
		var edge: Color = Color(SHAKY, 0.45)
		canvas.draw_dashed_line(ghost_rect.position, Vector2(ghost_rect.end.x, ghost_rect.position.y), edge, 1.5, 7.0)
		canvas.draw_dashed_line(Vector2(ghost_rect.end.x, ghost_rect.position.y), ghost_rect.end, edge, 1.5, 7.0)
		canvas.draw_dashed_line(ghost_rect.end, Vector2(ghost_rect.position.x, ghost_rect.end.y), edge, 1.5, 7.0)
		canvas.draw_dashed_line(Vector2(ghost_rect.position.x, ghost_rect.end.y), ghost_rect.position, edge, 1.5, 7.0)


static func on_placed(gm: Node, from_anchor: Vector2i, to_anchor: Vector2i, data: PlantData) -> void :
	var preview: Node = gm.get("placement_preview") as Node
	if is_instance_valid(preview):
		preview.remove_meta(AIM_KEY)
	if from_anchor == to_anchor:
		return
	var grid: Node = gm.get("grid_manager") as Node
	var start: Vector2 = MultiCellHelper.compute_world_center(grid, from_anchor, data)
	var finish: Vector2 = MultiCellHelper.compute_world_center(grid, to_anchor, data)
	var trace: = Sprite2D.new()
	trace.texture = VisualAssets.get_plant_portrait(data.plant_id)
	trace.position = start
	trace.scale = Vector2(0.58, 0.58)
	trace.z_index = 10
	trace.self_modulate = Color(1.0, 0.78, 0.42, 0.8)
	gm.add_child(trace)
	var tween: Tween = trace.create_tween()
	tween.tween_method( func(t: float) -> void :
		trace.position = start.lerp(finish, t) - Vector2(0.0, sin(PI * t) * 35.0)
		trace.self_modulate.a = 0.8 * (1.0 - t), 0.0, 1.0, 0.22)
	tween.tween_callback(trace.queue_free)
	FeedbackFX.spawn_floating_text(gm, finish + Vector2(0.0, -45.0), "手抖", SHAKY, 14)
