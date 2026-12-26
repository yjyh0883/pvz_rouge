extends PlantBase
class_name WallNut



const BOWL_SPEED_X: = 285.0
const BOWL_SPEED_Y: = 230.0
const BOWL_HIT_X: = 44.0
const BOWL_EXIT_X: = 1120.0
const BOWL_DMG: = 500.0
const BASE_THORN_ICD_MS: int = 450

var damage_stage_1: bool = false
var damage_stage_2: bool = false
var is_rolling: bool = false
var _regen_timer: float = 4.0
var _roll_row: int = 0
var _roll_dir_y: int = 0
var _roll_target_y: float = 0.0
var _hit_ids: Dictionary = {}
var _thorn_icd_ms: Dictionary = {}
var _grid_detached: bool = false


func _ready() -> void :
	super._ready()
	_roll_row = grid_pos.y
	set_process(star_level >= 4 or is_rolling)


func _attack_process(delta: float) -> void :
	if is_rolling:
		_tick_rolling(delta)
		return
	if star_level < 4 or current_health >= max_effective_health or Tier4BranchService.is_wallnut_burst(self):
		return
	_regen_timer -= delta
	if _regen_timer <= 0.0:
		_regen_timer = 4.0
		current_health = minf(max_effective_health, current_health + max_effective_health * 0.06)
		_update_health_bar()
		_update_damage_appearance()


func start_rolling() -> void :
	if is_rolling or not is_active:
		return
	is_rolling = true
	_roll_row = clampi(grid_pos.y, 0, GridManager.ROWS - 1)
	_roll_dir_y = 0
	_roll_target_y = position.y
	_hit_ids.clear()
	_detach_from_grid()
	z_index = 6
	if health_bar: health_bar.visible = false
	if star_label: star_label.visible = false
	if _eco_badge: _eco_badge.visible = false
	set_process(true)
	Sfx.play("bowling", 0.06, -2.0)


func _tick_rolling(delta: float) -> void :
	position.x += BOWL_SPEED_X * delta
	if _roll_dir_y != 0:
		position.y = move_toward(position.y, _roll_target_y, BOWL_SPEED_Y * delta)
		if absf(position.y - _roll_target_y) <= 1.0:
			position.y = _roll_target_y
	if anim_sprite != null:
		anim_sprite.rotation += delta * 9.5
	var min_y: = GridManager.GRID_START_Y + GridManager.CELL_SIZE.y * 0.5
	var max_y: = GridManager.GRID_START_Y + float(GridManager.ROWS - 1) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	if position.y <= min_y + 1.0 and _roll_dir_y < 0:
		_roll_dir_y = 1
		_roll_row = mini(GridManager.ROWS - 1, _roll_row + 1)
		_roll_target_y = GridManager.GRID_START_Y + (float(_roll_row) + 0.5) * GridManager.CELL_SIZE.y
	elif position.y >= max_y - 1.0 and _roll_dir_y > 0:
		_roll_dir_y = -1
		_roll_row = maxi(0, _roll_row - 1)
		_roll_target_y = GridManager.GRID_START_Y + (float(_roll_row) + 0.5) * GridManager.CELL_SIZE.y
	for zv in _query_near_zombies():
		var z: = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var st_v: Variant = z.get("trait_state")
		if st_v is Dictionary:
			var st: = st_v as Dictionary
			if str(st.get("digger_phase", "")) == "tunnel" or bool(st.get("flying", false)):
				continue
		var zid: = z.get_instance_id()
		if _hit_ids.has(zid):
			continue
		if absf(z.position.x - position.x) <= BOWL_HIT_X and absf(z.position.y - position.y) <= 52.0:
			_hit_ids[zid] = true
			var b_mult: float = SecretSeedBowling.on_nut_hit(self, z)
			z.call("take_damage", BOWL_DMG * b_mult, "normal")
			if is_instance_valid(z) and bool(z.get("is_active")) and not bool(z.get("is_boss")):
				z.position.x = minf(1220.0, z.position.x + 28.0)
			Sfx.play("bowling_impact", 0.08, -2.0)
			_bounce_lane()
			break
	if position.x >= BOWL_EXIT_X:
		SecretSeedBowling.on_nut_finish(self)
		is_active = false
		queue_free()


func _bounce_lane() -> void :
	if _roll_dir_y == 0:
		_roll_dir_y = 1 if (_roll_row == 0 or (_roll_row < GridManager.ROWS - 1 and randf() < 0.5)) else -1
	else:
		_roll_dir_y = - _roll_dir_y
	_roll_row = clampi(_roll_row + _roll_dir_y, 0, GridManager.ROWS - 1)
	_roll_target_y = GridManager.GRID_START_Y + (float(_roll_row) + 0.5) * GridManager.CELL_SIZE.y


func _detach_from_grid() -> void :
	if _grid_detached:
		return
	_grid_detached = true
	if is_inside_tree():
		var grid: = _get_grid_manager()
		if grid:
			grid.remove_plant(grid_pos.y, grid_pos.x, self)


func _query_near_zombies() -> Array:
	if not is_inside_tree():
		return []
	var row_guess: = clampi(int((position.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)
	return ZombieSpatialCache.get_near_rows(get_tree(), row_guess, 1)


func take_damage(amount: float, attacker: Node = null) -> void :
	if is_rolling:
		return
	super.take_damage(amount, attacker)
	_update_damage_appearance()
	if is_active and attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")) and attacker.has_method("take_damage"):
		var aid: int = attacker.get_instance_id()
		var now_ms: int = BattleClock.now_ms()
		if now_ms - int(_thorn_icd_ms.get(aid, -99999)) >= BASE_THORN_ICD_MS:
			_thorn_icd_ms[aid] = now_ms
			var dmg_pct: = float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
			var thorn_base: float = 10.0 if star_level <= 1 else (14.0 if star_level == 2 else (32.0 if Tier4BranchService.is_wallnut_burst(self) else (48.0 if star_level >= 4 else 28.0)))
			var thorn_dmg: float = clampf(thorn_base * (1.0 + dmg_pct) * (imitater_bonus_mult if is_imitater_copy else 1.0), 0.0, 120.0)
			attacker.take_damage(thorn_dmg, "normal")
			if star_level >= 3 and is_instance_valid(attacker) and bool(attacker.get("is_active")) and attacker.has_method("apply_slow"):
				attacker.apply_slow(0.3, 1.2)


func _update_damage_appearance() -> void :
	"根据血量更新受损外观"
	if max_effective_health <= 0.0:
		return
	var stage: = PlantDamageVisuals.sync_damage_state(self)
	damage_stage = stage
	damage_stage_1 = stage == 1
	damage_stage_2 = stage >= 2
