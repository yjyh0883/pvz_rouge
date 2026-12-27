extends RefCounted
class_name IZombieStageThemeHelper

const WATER_ONLY_IDS: Array[String] = ["duck_tube", "dolphin_rider"]
const AMPHIBIOUS_IDS: Array[String] = ["balloon", "canal_harpooner"]
const AQUATIC_FREE_CARD: Dictionary = {
	"zombie_id": "duck_tube",
	"cost": 50,
	"key": "",
	"short_name": "鸭泳圈",
	"role": "水路基础",
	"preview": "none",
	"desc": "泳道专用基础僵尸，进入运河关卡自动配发。",
}

const ENDLESS_MUTATORS: Array[Dictionary] = [
	{"id": "fortified", "label": "铁壁加压", "desc": "植物生命与伤害额外 +12%"},
	{"id": "rush_coins", "label": "悬赏狂潮", "desc": "每吞脑额外 +10 僵王币"},
	{"id": "high_carry", "label": "高额结转", "desc": "余阳结转上限提升至 250☀"},
]


static func get_water_row(stage: int, endless: bool = false) -> int:
	if endless and stage > IZombieMode.MAX_STAGES:
		return 2 if (stage - IZombieMode.MAX_STAGES) % 3 == 2 else -1
	if stage >= 4 and stage <= 6:
		return 2
	return -1


static func is_boss_stage(stage: int, endless: bool = false) -> bool:
	return stage == IZombieMode.MAX_STAGES and not endless


static func get_endless_mutator(stage: int, endless: bool = false, seed_val: int = 0) -> Dictionary:
	if not endless or stage <= IZombieMode.MAX_STAGES:
		return {}
	var idx: int = absi(seed_val ^ (stage * 31)) % ENDLESS_MUTATORS.size()
	return (ENDLESS_MUTATORS[idx] as Dictionary).duplicate(true)


static func get_stage_theme(stage: int, endless: bool = false, seed_val: int = 0) -> Dictionary:
	var mut: Dictionary = get_endless_mutator(stage, endless, seed_val)
	if is_boss_stage(stage, endless):
		return {
			"act": 4,
			"label": "戴夫终局",
			"bg_path": "res://assets/backgrounds/lawn_night.jpg",
			"tint": Color(0.90, 0.72, 0.88, 1.0),
			"bgm": "boss",
			"water_row": -1,
			"is_boss": true,
			"mutator": {},
		}
	var bucket: int = 1
	if endless and stage > IZombieMode.MAX_STAGES:
		var cyc: int = (stage - IZombieMode.MAX_STAGES) % 3
		bucket = 1 if cyc == 1 else (2 if cyc == 2 else 3)
	elif stage <= 3:
		bucket = 1
	elif stage <= 6:
		bucket = 2
	else:
		bucket = 3
	if bucket == 1:
		return {
			"act": 1,
			"label": "晴朗前院",
			"bg_path": "res://assets/backgrounds/lawn_day.jpg",
			"tint": Color(0.92, 0.88, 0.96, 1.0),
			"bgm": "act_1",
			"water_row": -1,
			"is_boss": false,
			"mutator": mut,
		}
	if bucket == 2:
		var night_pool: bool = (stage == 6) or (endless and stage > IZombieMode.MAX_STAGES)
		return {
			"act": 2,
			"label": "迷雾运河",
			"bg_path": "res://assets/backgrounds/lawn_pool_5row_night.jpg" if night_pool else "res://assets/backgrounds/lawn_pool_5row_day.jpg",
			"tint": Color(0.84, 0.92, 0.96, 1.0),
			"bgm": "act_2",
			"water_row": 2,
			"is_boss": false,
			"mutator": mut,
		}
	return {
		"act": 3,
		"label": "夜幕防线",
		"bg_path": "res://assets/backgrounds/lawn_night.jpg",
		"tint": Color(0.78, 0.82, 0.96, 1.0),
		"bgm": "act_3",
		"water_row": -1,
		"is_boss": false,
		"mutator": mut,
	}


static func apply_stage(mgr: Node, stage: int, custom_board: Dictionary = {}) -> Dictionary:
	var theme: Dictionary = get_stage_theme(stage, IZombieMode.endless_mode, IZombieMode.run_seed)
	var water_row: int = int(theme["water_row"])
	if not custom_board.is_empty() and custom_board.has("water_row"):
		water_row = int(custom_board["water_row"])
	theme["water_row"] = water_row
	var bg: TextureRect = mgr.get("background") as TextureRect if mgr != null else null
	if bg != null:
		bg.texture = VisualAssets.get_texture(str(theme["bg_path"]))
		bg.modulate = theme["tint"] as Color
	var grid: GridManager = mgr.get("grid_manager") as GridManager if mgr != null else null
	if grid != null:
		for r: int in range(GridManager.ROWS):
			var t: int = TerrainRule.TerrainType.WATER if r == water_row else TerrainRule.TerrainType.GRASS
			for c: int in range(GridManager.COLS):
				var cell: Cell = grid.get_cell(r, c)
				if cell != null:
					cell.set_terrain_type(t)
		grid.notify_water_changed()
	Sfx.bgm(str(theme["bgm"]))
	return theme


static func check_lane_deploy(grid: GridManager, row: int, zombie_id: String) -> Dictionary:
	if zombie_id in AMPHIBIOUS_IDS:
		return {"ok": true}
	var is_water_row: bool = grid != null and grid.get_terrain_at(row, 0) == TerrainRule.TerrainType.WATER
	if zombie_id in WATER_ONLY_IDS:
		if not is_water_row:
			return {"ok": false, "reason": "water_only", "msg": "水生僵尸仅限运河泳道！"}
		return {"ok": true}
	if is_water_row:
		return {"ok": false, "reason": "land_only", "msg": "泳道仅限水生/两栖/飞行单位！"}
	return {"ok": true}


static func clamp_spawn_x(grid: GridManager, row: int, zombie_id: String, spawn_x: float) -> float:
	if zombie_id == "duck_tube" and grid != null:
		var span: Vector2 = ZombieDuckTube.pool_span(grid, row)
		if span.y > span.x:
			return clampf(spawn_x, span.x + 1.0, span.y - 30.0)
	return spawn_x


static func sync_stage_hand(hand: Array[String], stage: int, endless: bool = false) -> void:
	var has_water: bool = get_water_row(stage, endless) >= 0
	var idx: int = hand.find("duck_tube")
	if has_water and idx < 0:
		hand.append("duck_tube")
	elif not has_water and idx >= 0:
		hand.remove_at(idx)
