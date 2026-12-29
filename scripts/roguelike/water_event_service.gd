extends RefCounted
class_name WaterEventService

## Shared water-terrain rewards. Callers own the decision to enable drift drops.
const BOTTLE_CAP: int = 6
const BOTTLE_CHANCE: float = 0.12
const DRIFT_EVENT_ID: String = "water_drift_merchant"
const REPAIR_EFFECT: String = "water_repair_all"
const TEX_DRIFT_BOTTLE: String = "res://assets/tiles/drift_bottle.png"
const RNG_DOMAIN: String = "water_drift_bottle"

static var _wave_bottles: int = 0
static var _wave_attempts: int = 0


static func reset_wave_counters() -> void:
	_wave_bottles = 0
	_wave_attempts = 0


static func _root_node(node_name: String) -> Node:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null(node_name) if ml != null else null


static func _next_rng() -> RandomNumberGenerator:
	var rd: Node = _root_node("RunData")
	if rd != null and int(rd.get("run_seed")) > 0:
		return RunRngService.next_for_run(rd, RNG_DOMAIN)
	return RunRngService.derive_rng(1, RNG_DOMAIN, 1, 1, _wave_attempts)


static func _deliver_free_lily(gm: Node, preferred_row: int = -1) -> bool:
	var grid: GridManager = gm.get("grid_manager") as GridManager
	if grid == null:
		return false
	var rows: Array[int] = []
	if preferred_row >= 0 and preferred_row < GridManager.ROWS:
		rows.append(preferred_row)
	for r: int in [1, 2, 3, 0, 4]:
		if not (r in rows):
			rows.append(r)
	for r: int in rows:
		for c: int in range(GridManager.COLS):
			var cell: Cell = grid.get_cell(r, c)
			if cell != null and cell.is_available and cell.terrain_type == TerrainRule.TerrainType.WATER and not cell.has_carrier() and not cell.is_occupied and not cell.has_shell():
				if FloodTerrainService.place_free_lily(gm, r, c) != null:
					return true
	return false


static func on_zombie_died(
		gm: Node, zb: Node, cap: int = BOTTLE_CAP, chance: float = BOTTLE_CHANCE,
		sun_probability: float = 0.50, gold_probability: float = 0.30,
		gold_amount: int = 5, deliver_lily: Callable = Callable(),
		rng: RandomNumberGenerator = null) -> Dictionary:
	if not is_instance_valid(gm) or not is_instance_valid(zb) or BossControlService.is_non_farm_summon(zb) or _wave_bottles >= cap:
		return {}
	var grid: GridManager = gm.get("grid_manager") as GridManager
	var zombie: Node2D = zb as Node2D
	if grid == null or zombie == null:
		return {}
	var col: int = RoofLayoutHelper.world_col(grid, zombie.position.x)
	var row: int = int(zb.get("row"))
	if grid.get_terrain_at(row, clampi(col, 0, GridManager.COLS - 1)) != TerrainRule.TerrainType.WATER:
		return {}
	var roll_rng: RandomNumberGenerator = rng if rng != null else _next_rng()
	_wave_attempts += 1
	if chance <= 0.0 or roll_rng.randf() > clampf(chance, 0.0, 1.0):
		return {}
	_wave_bottles += 1
	var roll: float = roll_rng.randf()
	var zpos: Vector2 = zombie.position
	var sun_limit: float = clampf(sun_probability, 0.0, 1.0)
	var gold_limit: float = clampf(sun_limit + maxf(0.0, gold_probability), sun_limit, 1.0)
	if roll < sun_limit:
		var eb: Node = _root_node("EventBus")
		if eb != null:
			eb.emit_signal("sun_collected", 25)
		spawn_drift_bottle(gm, zpos, "+25☀")
		return {"reward": "sun", "amount": 25}
	if roll < gold_limit:
		var rd: Node = _root_node("RunData")
		if rd != null and rd.has_method("add_gold"):
			rd.call("add_gold", gold_amount)
		spawn_drift_bottle(gm, zpos, "+%dG" % gold_amount)
		return {"reward": "gold", "amount": gold_amount}
	if deliver_lily.is_valid():
		deliver_lily.call()
		spawn_drift_bottle(gm, zpos, "+1 睡莲")
		return {"reward": "lily", "amount": 1}
	if _deliver_free_lily(gm, row):
		spawn_drift_bottle(gm, zpos, "+1 睡莲")
		return {"reward": "lily", "amount": 1}
	var eb_fallback: Node = _root_node("EventBus")
	if eb_fallback != null:
		eb_fallback.emit_signal("sun_collected", 25)
	spawn_drift_bottle(gm, zpos, "+25☀")
	return {"reward": "sun", "amount": 25}


static func spawn_drift_bottle(gm: Node, world_pos: Vector2, reward_text: String) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(gm) or not gm.is_inside_tree():
		return
	if not ResourceLoader.exists(TEX_DRIFT_BOTTLE):
		return
	var bottle: Sprite2D = Sprite2D.new()
	bottle.name = "DriftBottleFx"
	bottle.texture = load(TEX_DRIFT_BOTTLE) as Texture2D
	if bottle.texture == null:
		bottle.free()
		return
	bottle.position = world_pos + Vector2(0.0, -8.0)
	bottle.scale = Vector2(0.72, 0.72)
	bottle.rotation = -0.12
	bottle.z_index = 12
	gm.add_child(bottle)
	FeedbackFX.spawn_ring_burst(gm, world_pos, Color(0.75, 0.95, 1.0, 0.80), 28.0, 0.45)
	var tw: Tween = bottle.create_tween()
	tw.tween_property(bottle, "position:y", bottle.position.y - 14.0, 0.28).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bottle, "position:y", bottle.position.y - 4.0, 0.26).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(bottle, "modulate:a", 0.0, 0.26)
	tw.tween_callback(func() -> void:
		if is_instance_valid(gm) and not reward_text.is_empty():
			FeedbackFX.spawn_floating_text(gm, world_pos + Vector2(0.0, -34.0), reward_text, Color(0.55, 0.98, 0.88), 15)
		if is_instance_valid(bottle):
			bottle.queue_free()
	)

static func get_drift_merchant_event(event_id: String = DRIFT_EVENT_ID, repair_effect: String = REPAIR_EFFECT) -> Dictionary:
	return {
		"id": event_id,
		"title": "漂流商船",
		"icon": "res://assets/plants/lily_pad/icon.png",
		"teaser": "一艘挂满泳圈与睡莲叶的小船漂进后院运河！",
		"desc": "商船掌柜拍着鸭子救生圈喊道：“水世界特供，上船挑一样！”",
		"choices": [
			{"label": "免费扩建睡莲苗床", "effect_desc": "获得 1 张睡莲并令睡莲 +1 阶", "effect_type": "grant_cards", "cards": [{"plant_id": "lily_pad", "star": 2}]},
			{"label": "打捞漂流财宝箱", "effect_desc": "立即获得 +50 金币", "effect_type": "add_gold", "amount": 50},
			{"label": "水上水兵补给", "effect_desc": "免费获得 1 张 2 阶水兵菇", "effect_type": "grant_cards", "cards": [{"plant_id": "sea_shroom", "star": 2}]},
			{"label": "修满全部泳池清洁船", "effect_desc": "修复所有受损清洁船并恢复 1 点生命", "effect_type": repair_effect},
		],
	}
