extends RefCounted
class_name CraterService

## 毁灭菇弹坑服务（零 Autoload 静态引用，兼容 tools/validate_data.gd 独立编译边界）
## - 匹配 PvZ1：弹坑持续 180s，后半段切换至 fading 贴图，最后 6s 平滑淡出。
## - 根据地形/昼夜/屋顶坡面自动选择原版贴图：草坪(昼/夜)、泳池(昼/夜)、屋顶(左坡/平顶)。
## - 弹坑格彻底禁种（主植物/载具/护盾壳/紫卡进化/手套移入均拒绝）。

const DEFAULT_DURATION: float = 180.0
const FADE_SWITCH_RATIO: float = 0.5
const FINAL_FADE_SEC: float = 6.0
const META_HAS_CRATER: StringName = &"has_crater"
const OVERLAY_NAME: String = "CraterOverlay"
const CRATER_DIR: String = "res://assets/effects/crater/"

# Vector2i(col, row) -> {cell: Cell, sprite: Sprite2D, remaining: float, duration: float, variant: String, fading: bool}
static var _active: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func has_crater(cell: Node) -> bool:
	return cell != null and is_instance_valid(cell) and bool(cell.get_meta(META_HAS_CRATER, false))


static func get_remaining(gp: Vector2i) -> float:
	if not _active.has(gp):
		return 0.0
	var entry: Dictionary = _active[gp] as Dictionary
	return maxf(0.0, float(entry.get("remaining", 0.0)))


static func get_variant(gp: Vector2i) -> String:
	if not _active.has(gp):
		return ""
	var entry: Dictionary = _active[gp] as Dictionary
	return str(entry.get("variant", ""))


static func count_active() -> int:
	return _active.size()


static func is_fading(gp: Vector2i) -> bool:
	if not _active.has(gp):
		return false
	var entry: Dictionary = _active[gp] as Dictionary
	return bool(entry.get("fading", false))


static func resolve_is_night(env_ctrl: Node = null) -> bool:
	if env_ctrl != null and is_instance_valid(env_ctrl):
		var tod: String = str(env_ctrl.get("time_of_day"))
		if tod == "night":
			return true
		if tod != "":
			return false
	return VisualAssets.active_theme_id == "mist_night"


static func pick_variant(grid: GridManager, cell: Cell, env_ctrl: Node = null) -> String:
	if cell == null:
		return "day"
	var night: bool = resolve_is_night(env_ctrl)
	if cell.terrain_type == TerrainRule.TerrainType.WATER:
		return "water_night" if night else "water_day"
	if RoofLayoutHelper.is_roof_active(grid):
		return "roof_left" if cell.grid_pos.x < 5 else "roof_center"
	return "night" if night else "day"


static func _get_texture(variant: String, fading: bool) -> Texture2D:
	var file_stem: String = ""
	match variant:
		"night":
			file_stem = "crater_fading_night" if fading else "crater_night"
		"water_day":
			file_stem = "crater_water_day_fading" if fading else "crater_water_day"
		"water_night":
			file_stem = "crater_water_night_fading" if fading else "crater_water_night"
		"roof_left":
			file_stem = "crater_roof_left_fading" if fading else "crater_roof_left"
		"roof_center":
			file_stem = "crater_roof_center_fading" if fading else "crater_roof_center"
		_:
			file_stem = "crater_fading_day" if fading else "crater_day"
	var path: String = CRATER_DIR + file_stem + ".png"
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	_tex_cache[path] = tex
	return tex


static func spawn_crater(
	grid: GridManager,
	row: int,
	col: int,
	env_ctrl: Node = null,
	duration: float = DEFAULT_DURATION,
	clear_occupants: bool = true
) -> bool:
	if grid == null or not is_instance_valid(grid):
		return false
	var cell: Cell = grid.get_cell(row, col)
	if cell == null or not is_instance_valid(cell):
		return false
	BossCrackTileService.clear_cell(grid, row, col)
	if clear_occupants:
		_clear_cell_occupants(cell)
	var gp: Vector2i = Vector2i(col, row)
	var dur: float = maxf(1.0, duration)
	var variant: String = pick_variant(grid, cell, env_ctrl)
	var old_ov: Node = cell.get_node_or_null(OVERLAY_NAME)
	if old_ov != null and is_instance_valid(old_ov):
		cell.remove_child(old_ov)
		old_ov.queue_free()
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = OVERLAY_NAME
	sprite.texture = _get_texture(variant, false)
	sprite.z_index = -1
	sprite.position = Vector2(0.0, 8.0 if variant.begins_with("roof_") else 12.0)
	sprite.scale = Vector2(1.04, 1.04) if variant.begins_with("roof_") else Vector2(1.06, 1.06)
	cell.add_child(sprite)
	cell.set_meta(META_HAS_CRATER, true)
	_active[gp] = {
		"cell": cell,
		"sprite": sprite,
		"remaining": dur,
		"duration": dur,
		"variant": variant,
		"fading": false,
	}
	return true


static func _clear_cell_occupants(cell: Cell) -> void:
	var old_main: Node = cell.current_plant if is_instance_valid(cell.current_plant) else null
	if old_main != null:
		cell.remove_plant()
		if old_main.has_method("die"):
			old_main.set("_suppress_combat_death", true)
			old_main.call("die")
		else:
			old_main.queue_free()
	var old_shell: Node = cell.shell_plant if is_instance_valid(cell.shell_plant) else null
	if old_shell != null:
		cell.remove_shell()
		if old_shell.has_method("die"):
			old_shell.set("_suppress_combat_death", true)
			old_shell.call("die")
		else:
			old_shell.queue_free()
	var old_car: Node = cell.carrier_plant if is_instance_valid(cell.carrier_plant) else null
	if old_car != null:
		cell.remove_carrier()
		if old_car.has_method("die"):
			old_car.set("_suppress_combat_death", true)
			old_car.call("die")
		else:
			old_car.queue_free()


static func tick(grid: GridManager, delta: float) -> void:
	BossCrackTileService.tick(grid, delta)
	if _active.is_empty() or delta <= 0.0:
		return
	var expired: Array[Vector2i] = []
	for gp_v: Variant in _active.keys():
		var gp: Vector2i = gp_v as Vector2i
		var entry: Dictionary = _active[gp] as Dictionary
		var cell_raw: Variant = entry.get("cell", null)
		if cell_raw == null or not is_instance_valid(cell_raw) or not (cell_raw is Cell):
			expired.append(gp)
			continue
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		var dur: float = maxf(1.0, float(entry.get("duration", DEFAULT_DURATION)))
		entry["remaining"] = rem
		var spr_raw: Variant = entry.get("sprite", null)
		var sprite: Sprite2D = (spr_raw as Sprite2D) if (spr_raw != null and is_instance_valid(spr_raw) and spr_raw is Sprite2D) else null
		if rem <= 0.0:
			expired.append(gp)
			continue
		if not bool(entry.get("fading", false)) and rem <= dur * FADE_SWITCH_RATIO:
			entry["fading"] = true
			if sprite != null:
				sprite.texture = _get_texture(str(entry.get("variant", "day")), true)
		if sprite != null:
			sprite.modulate.a = clampf(rem / FINAL_FADE_SEC, 0.0, 1.0) if rem <= FINAL_FADE_SEC else 1.0
	for gp: Vector2i in expired:
		clear_crater(grid, gp.y, gp.x)


static func clear_crater(grid: GridManager, row: int, col: int) -> void:
	var gp: Vector2i = Vector2i(col, row)
	var entry: Dictionary = _active.get(gp, {}) as Dictionary
	var cell_raw: Variant = entry.get("cell", null)
	var cell: Cell = (cell_raw as Cell) if (cell_raw != null and is_instance_valid(cell_raw) and cell_raw is Cell) else null
	if cell == null and grid != null and is_instance_valid(grid):
		cell = grid.get_cell(row, col)
	if cell != null and is_instance_valid(cell):
		cell.remove_meta(META_HAS_CRATER)
		var ov: Node = cell.get_node_or_null(OVERLAY_NAME)
		if ov != null and is_instance_valid(ov):
			cell.remove_child(ov)
			ov.queue_free()
	_active.erase(gp)


static func clear_all(grid: GridManager = null) -> void:
	for gp_v: Variant in _active.keys():
		var entry: Dictionary = _active[gp_v] as Dictionary
		var cell_raw: Variant = entry.get("cell", null)
		var cell: Cell = (cell_raw as Cell) if (cell_raw != null and is_instance_valid(cell_raw) and cell_raw is Cell) else null
		if cell != null:
			cell.remove_meta(META_HAS_CRATER)
			var ov: Node = cell.get_node_or_null(OVERLAY_NAME)
			if ov != null and is_instance_valid(ov):
				cell.remove_child(ov)
				ov.queue_free()
	_active.clear()
	if grid != null and is_instance_valid(grid):
		for c_v: Variant in grid.cells:
			if c_v == null or not is_instance_valid(c_v) or not (c_v is Cell):
				continue
			var cell: Cell = c_v as Cell
			if cell.has_meta(META_HAS_CRATER):
				cell.remove_meta(META_HAS_CRATER)
			var ov: Node = cell.get_node_or_null(OVERLAY_NAME)
			if ov != null and is_instance_valid(ov):
				cell.remove_child(ov)
				ov.queue_free()
	BossCrackTileService.clear_all(grid)
