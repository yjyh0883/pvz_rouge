extends RefCounted
class_name BossCrackTileService

## Boss 登场/转阶段/重锤「短时震裂封格」服务（零 Autoload 静态引用，兼容 tools/validate_data.gd）。
## - 持续 12s（重锤技能 10s），自动愈合淡出；仅封锁空格常规植物，不毁坏已有植物。
## - 允许一次性救急植物（樱桃炸弹/火爆辣椒/窝瓜/土豆雷/毁灭菇/三叶草/寒冰菇）。
## - 正式关卡 Boss 出生在场外（x=1320），延迟到真正踏入草坪最右列（x<=1080）时震裂落地。

const DEFAULT_DURATION: float = 12.0
const SKILL_DURATION: float = 10.0
const MAX_ACTIVE_CRACKS: int = 3
const FADE_START_SEC: float = 4.0
const META_HAS_CRACK: StringName = &"has_boss_crack"
const OVERLAY_NAME: String = "BossCrackTileOverlay"
const CRACK_A_PATH: String = "res://assets/effects/boss_cracks/boss_crack_radial_a.png"
const CRACK_B_PATH: String = "res://assets/effects/boss_cracks/boss_crack_radial_b.png"
const INSTANT_ALLOW_IDS: Array[String] = ["cherry_bomb", "jalapeno", "squash", "potato_mine", "doom_shroom", "blover", "ice_shroom"]
const LAWN_ENTRY_X: float = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x + 20.0

# Vector2i(col, row) -> {cell: Cell, sprite: Sprite2D, remaining: float, duration: float}
static var _active: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _seq: int = 0


static func is_cracked(cell: Node) -> bool:
	return cell != null and is_instance_valid(cell) and bool(cell.get_meta(META_HAS_CRACK, false))


static func blocks_plant(cell: Node, pd: PlantData = null) -> bool:
	if not is_cracked(cell):
		return false
	if bool(cell.get("is_occupied")):
		return false
	if pd == null:
		return true
	if pd.plant_id in INSTANT_ALLOW_IDS:
		return false
	return true


static func get_remaining(gp: Vector2i) -> float:
	if not _active.has(gp):
		return 0.0
	var entry: Dictionary = _active[gp] as Dictionary
	return maxf(0.0, float(entry.get("remaining", 0.0)))


static func count_active() -> int:
	return _active.size()


static func get_hover_text(cell: Node, pd: PlantData) -> String:
	if not blocks_plant(cell, pd):
		return ""
	var gp: Vector2i = cell.get("grid_pos") as Vector2i
	return "地裂(%ds)" % maxi(1, int(ceilf(get_remaining(gp))))


static func _get_tex(variant: int) -> Texture2D:
	var path: String = CRACK_A_PATH if (absi(variant) % 2 == 0) else CRACK_B_PATH
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func spawn_crack_tile(
	grid: GridManager,
	row: int,
	col: int,
	duration: float = DEFAULT_DURATION,
	tint: Color = Color.WHITE
) -> bool:
	if grid == null or not is_instance_valid(grid):
		return false
	var cell: Cell = grid.get_cell(row, col)
	if cell == null or not is_instance_valid(cell):
		return false
	if cell.terrain_type == TerrainRule.TerrainType.WATER or cell.terrain_type == TerrainRule.TerrainType.GRAVE:
		return false
	if CraterService.has_crater(cell):
		return false
	var old_ov: Node = cell.get_node_or_null(OVERLAY_NAME)
	if old_ov != null and is_instance_valid(old_ov):
		cell.remove_child(old_ov)
		old_ov.queue_free()
	_seq += 1
	var dur: float = maxf(1.0, duration)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = OVERLAY_NAME
	sprite.texture = _get_tex(_seq % 2)
	sprite.z_index = -1
	sprite.position = Vector2(0.0, 10.0)
	sprite.flip_h = (_seq % 4) >= 2
	sprite.modulate = Color(tint.r, tint.g, tint.b, 0.96)
	sprite.scale = Vector2(0.56, 0.56)
	cell.add_child(sprite)
	if DisplayServer.get_name() != "headless" and cell.is_inside_tree():
		sprite.scale = Vector2(0.40, 0.40)
		var tw: Tween = sprite.create_tween()
		tw.tween_property(sprite, "scale", Vector2(0.56, 0.56), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cell.set_meta(META_HAS_CRACK, true)
	_active[Vector2i(col, row)] = {
		"cell": cell,
		"sprite": sprite,
		"remaining": dur,
		"duration": dur,
	}
	return true


static func spawn_crack_at_world(
	grid: GridManager,
	world_pos: Vector2,
	duration: float = SKILL_DURATION,
	tint: Color = Color.WHITE
) -> bool:
	if grid == null or not is_instance_valid(grid):
		return false
	if world_pos.x < GridManager.GRID_START_X - 20.0 or world_pos.x > LAWN_ENTRY_X:
		return false
	var col: int = clampi(RoofLayoutHelper.world_col(grid, world_pos.x), 0, GridManager.COLS - 1)
	var row: int = clampi(int((world_pos.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)
	return spawn_crack_tile(grid, row, col, duration, tint)


static func on_boss_enter(zb: Node2D) -> bool:
	return tick_boss_entry(zb, false)


static func tick_boss_entry(zb: Node2D, emit_deferred_fx: bool = true) -> bool:
	if zb == null or not is_instance_valid(zb) or not (zb is ZombieBase):
		return false
	var z: ZombieBase = zb as ZombieBase
	if not z.is_boss or not z.is_active:
		return false
	if z.zombie_data != null and z.zombie_data.zombie_id == "dr_zomboss":
		return false
	if bool(z.trait_state.get("_boss_entry_cracked", false)):
		return false
	if z.position.x > LAWN_ENTRY_X:
		return false
	z.trait_state["_boss_entry_cracked"] = true
	var grid: GridManager = z._get_grid_manager()
	if grid == null:
		return false
	var col: int = clampi(RoofLayoutHelper.world_col(grid, z.position.x), 0, GridManager.COLS - 1)
	var ok: bool = spawn_crack_tile(grid, z.row, col, DEFAULT_DURATION)
	if ok and emit_deferred_fx and z.get_parent() != null and not z.is_hidden_in_fog():
		var cpos: Vector2 = grid.grid_to_world(z.row, col) + Vector2(0.0, 12.0)
		var tree: SceneTree = z.get_tree()
		var cam: BattleCamera = tree.get_first_node_in_group("battle_camera") as BattleCamera if tree != null else null
		if cam != null:
			cam.shake_heavy(7.5 * (0.35 if BossCinematicDirector.reduced_motion else 1.0), 0.24, Vector2.DOWN)
		var gfx: BossGroundFXLayer = BossGroundFXLayer.ensure(z.get_parent())
		if gfx != null:
			gfx.spawn_shockwave(cpos, Color(1.0, 0.52, 0.22), 115.0, 2, false)
			gfx.spawn_debris(cpos, Color(0.46, 0.32, 0.18), 12, 160.0)
		var sfx: Node = tree.root.get_node_or_null("Sfx") if tree != null else null
		if sfx != null and sfx.has_method("play"):
			sfx.call("play", "boss_ground_crack", 0.06, -3.0)
	return ok


static func tick(grid: GridManager, delta: float) -> void:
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
		if rem <= 0.0:
			expired.append(gp)
			continue
		var spr_raw: Variant = entry.get("sprite", null)
		if spr_raw != null and is_instance_valid(spr_raw) and spr_raw is Sprite2D:
			var sprite: Sprite2D = spr_raw as Sprite2D
			if rem > dur * 0.5:
				sprite.modulate.a = 0.96
			elif rem > FADE_START_SEC:
				sprite.modulate.a = lerpf(0.70, 0.96, (rem - FADE_START_SEC) / maxf(0.1, dur * 0.5 - FADE_START_SEC))
			else:
				sprite.modulate.a = clampf(rem / FADE_START_SEC, 0.0, 1.0) * 0.70
	for gp: Vector2i in expired:
		clear_cell(grid, gp.y, gp.x)


static func clear_cell(grid: GridManager, row: int, col: int) -> void:
	var gp: Vector2i = Vector2i(col, row)
	var entry: Dictionary = _active.get(gp, {}) as Dictionary
	var cell_raw: Variant = entry.get("cell", null)
	var cell: Cell = (cell_raw as Cell) if (cell_raw != null and is_instance_valid(cell_raw) and cell_raw is Cell) else null
	if cell == null and grid != null and is_instance_valid(grid):
		cell = grid.get_cell(row, col)
	if cell != null and is_instance_valid(cell):
		cell.remove_meta(META_HAS_CRACK)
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
			cell.remove_meta(META_HAS_CRACK)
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
			if cell.has_meta(META_HAS_CRACK):
				cell.remove_meta(META_HAS_CRACK)
			var ov: Node = cell.get_node_or_null(OVERLAY_NAME)
			if ov != null and is_instance_valid(ov):
				cell.remove_child(ov)
				ov.queue_free()
