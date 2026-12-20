extends Node2D
class_name IZombieGameManager

## 「我是僵尸」（僵王攻城）独立主控（零侵入 GameManager，零 EventBus 新信号，零订阅 sun_collected）

enum StageState { PLAYING, STAGE_CLEAR, RUN_VICTORY, DEFEAT }

const SPEED_STEPS: Array[float] = [1.0, 2.0, 3.0]
const BRAIN_EAT_X: float = 115.0
const BRAIN_PROP_X: float = 104.0

var stage_state: StageState = StageState.PLAYING
var current_sun: int = 250
var brains_eaten: Array[bool] = [false, false, false, false, false]
var white_line_col: int = IZombieMode.WHITE_LINE_COL
var speed_index: int = 0
var current_board: Dictionary = {}
var hand_ids: Array[String] = []
var selected_zombie_id: String = ""
var _brain_nodes: Array[Node2D] = []
var _auto_harvest_active: bool = false
var _bankruptcy_grace: float = 0.0
var _plant_scene_cache: Dictionary = {}
var _zombie_scene_cache: Dictionary = {}

@onready var background: TextureRect = $Background
@onready var grid_manager: GridManager = $GridManager
@onready var placement_helper: IZombiePlacementHelper = $PlacementHelper
@onready var hud: IZombieHud = $IZombieHud


func _ready() -> void:
	add_to_group("izombie_manager")
	if not IZombieMode.is_active(): IZombieMode.enter(1, 0)
	IZombieMode.register_manager(self)
	hand_ids = IZombieCatalog.get_default_hand()
	add_child(BattleCamera.new())
	if placement_helper != null:
		placement_helper.manager = self
		placement_helper.white_line_col = white_line_col
	if hud != null: hud.manager = self
	EventBus.zombie_reached_house.connect(_on_zombie_reached_house)
	EventBus.zombie_died.connect(_on_zombie_died)
	if background != null:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_day.jpg")
		background.modulate = Color(0.92, 0.88, 0.96, 1.0)
	Sfx.bgm("day_battle")
	start_stage(IZombieMode.stage_index)


func _exit_tree() -> void:
	FactorComposer.clear_time_scale_factor("iz_speed")
	FactorComposer.clear_time_scale_factor("iz_harvest")
	FactorComposer.set_pause_factor(get_tree(), "iz_modal", false)
	if IZombieMode.get_manager() == self: IZombieMode.exit()


func start_stage(stage: int, custom_board: Dictionary = {}) -> void:
	IZombieMode.stage_index = clampi(stage, 1, IZombieMode.MAX_STAGES)
	IZombieMode.plant_stat_mult = IZombieMode.get_stage_plant_mult(IZombieMode.stage_index)
	IZombieBoardHelper.clear_stage_entities(self, grid_manager, _brain_nodes)
	brains_eaten = [false, false, false, false, false]
	stage_state = StageState.PLAYING; _auto_harvest_active = false; _bankruptcy_grace = 0.0; selected_zombie_id = ""
	FactorComposer.clear_time_scale_factor("iz_harvest")
	if placement_helper != null: placement_helper.set_selected_zombie("")
	if hud != null: hud.clear_modal()
	var carried := IZombieMode.carry_sun
	IZombieMode.carry_sun = 0
	current_sun = IZombieMode.get_stage_base_sun(IZombieMode.stage_index) + carried
	if not custom_board.is_empty():
		current_board = custom_board.duplicate(true)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = IZombieMode.run_seed ^ (IZombieMode.stage_index * 7919)
		current_board = IZombieRowAssembler.assemble_board(IZombieMode.stage_index, hand_ids, rng)
	white_line_col = int(current_board.get("white_line_col", IZombieMode.WHITE_LINE_COL))
	if placement_helper != null: placement_helper.white_line_col = white_line_col; placement_helper.queue_redraw()
	IZombieBoardHelper.populate_board(self, grid_manager, current_board, _plant_scene_cache)
	IZombieBoardHelper.spawn_brains(self, BRAIN_PROP_X, _brain_nodes)
	_refresh_hud()
	if carried > 0 and hud != null: hud.show_toast("第 %d 关 · 结转余阳 +%d☀" % [IZombieMode.stage_index, carried], Color(1.0, 0.92, 0.38))


func select_card(zombie_id: String) -> void:
	selected_zombie_id = zombie_id
	if placement_helper != null: placement_helper.set_selected_zombie(zombie_id)
	_refresh_hud()


func toggle_select_card(zombie_id: String) -> void:
	select_card("" if selected_zombie_id == zombie_id else zombie_id)


func is_row_locked(row: int) -> bool:
	return IZombieBoardHelper.is_row_locked(grid_manager, brains_eaten, row)


func add_iz_sun(amount: int, from_world_pos: Vector2 = Vector2.ZERO) -> void:
	if amount <= 0: return
	current_sun += amount; _bankruptcy_grace = 0.0
	if hud != null and from_world_pos != Vector2.ZERO: hud.spawn_flying_sun_fx(from_world_pos, amount)
	_refresh_hud()


func try_deploy_zombie(zombie_id: String, world_pos: Vector2) -> Dictionary:
	if stage_state != StageState.PLAYING: return {"ok": false, "reason": "not_playing"}
	if world_pos.y < GridManager.GRID_START_Y or world_pos.y >= GridManager.GRID_START_Y + GridManager.ROWS * GridManager.CELL_SIZE.y:
		return {"ok": false, "reason": "out_of_bounds"}
	var col := int((world_pos.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)
	var row := clampi(int((world_pos.y - GridManager.GRID_START_Y) / GridManager.CELL_SIZE.y), 0, GridManager.ROWS - 1)
	if col < white_line_col:
		if hud != null: hud.show_toast("请放在白色投放线右侧！", Color(1.0, 0.45, 0.36))
		return {"ok": false, "reason": "left_of_white_line"}
	if is_row_locked(row):
		if hud != null: hud.show_toast("该行已清空（无脑无葵）", Color(1.0, 0.65, 0.36))
		return {"ok": false, "reason": "row_locked"}
	var cost := IZombieCatalog.get_cost(zombie_id)
	if current_sun < cost:
		if hud != null: hud.show_toast("阳光不足！需要 %d☀" % cost, Color(1.0, 0.45, 0.36))
		return {"ok": false, "reason": "insufficient_sun"}
	var zd := DataRegistry.get_zombie(zombie_id)
	if zd == null: return {"ok": false, "reason": "unknown_zombie"}
	if not _zombie_scene_cache.has(zombie_id):
		var zpath := "res://scenes/zombies/%s.tscn" % zombie_id
		if not ResourceLoader.exists(zpath): return {"ok": false, "reason": "missing_scene"}
		_zombie_scene_cache[zombie_id] = load(zpath)
	var ps := _zombie_scene_cache[zombie_id] as PackedScene
	if ps == null: return {"ok": false, "reason": "bad_scene"}
	current_sun -= cost; IZombieMode.zombies_deployed_total += 1
	var line_x := GridManager.GRID_START_X + float(white_line_col) * GridManager.CELL_SIZE.x
	var spawn_x := clampf(maxf(line_x + 22.0, world_pos.x), line_x + 22.0, GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x + 24.0)
	var spawn_y := GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
	var zb := ps.instantiate() as ZombieBase
	zb.row = row; zb.position = Vector2(spawn_x, spawn_y); zb.setup(zd); add_child(zb)
	EventBus.zombie_spawned.emit(zb); _refresh_hud()
	return {"ok": true, "zombie": zb}


func _process(delta: float) -> void:
	if stage_state != StageState.PLAYING: return
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or ZombieExtendedTraits.is_underground(z): continue
		var r := int(z.call("get_row")) if z.has_method("get_row") else -1
		if r >= 0 and r < GridManager.ROWS and not brains_eaten[r] and z.position.x <= BRAIN_EAT_X:
			_eat_brain(r, z)
			if stage_state != StageState.PLAYING: return
	_sync_auto_harvest()
	_check_bankruptcy(delta)


func _on_zombie_reached_house(zombie: Node) -> void:
	if stage_state != StageState.PLAYING or zombie == null or ZombieExtendedTraits.is_underground(zombie): return
	var r := int(zombie.call("get_row")) if zombie.has_method("get_row") else -1
	if r >= 0 and r < GridManager.ROWS and not brains_eaten[r]: _eat_brain(r, zombie)


func _on_zombie_died(_zombie: Node) -> void:
	if stage_state == StageState.PLAYING: _bankruptcy_grace = 0.05


func _eat_brain(row: int, eater: Node) -> void:
	if row < 0 or row >= GridManager.ROWS or brains_eaten[row]: return
	brains_eaten[row] = true; IZombieMode.brains_eaten_total += 1; IZombieMode.zomboss_coins += IZombieMode.BRAIN_COIN_REWARD
	if row < _brain_nodes.size() and is_instance_valid(_brain_nodes[row]):
		FeedbackFX.spawn_floating_text(self, _brain_nodes[row].position + Vector2(0, -34), "+%d 僵王币!" % IZombieMode.BRAIN_COIN_REWARD, Color(0.95, 0.72, 1.0), 16)
		_brain_nodes[row].queue_free()
	Sfx.play("zombie_chomp", 0.05, 0.0)
	if eater != null and is_instance_valid(eater):
		eater.set("is_active", false); ZombieSpatialCache.invalidate(); eater.queue_free()
	if placement_helper != null: placement_helper.queue_redraw()
	_refresh_hud()
	if _count_brains_eaten() >= GridManager.ROWS: _on_stage_cleared()


func is_global_safe_harvest() -> bool:
	return stage_state == StageState.PLAYING and IZombieBoardHelper.is_global_safe_harvest(self, grid_manager, brains_eaten)


func _sync_auto_harvest() -> void:
	var safe := is_global_safe_harvest()
	if safe != _auto_harvest_active:
		_auto_harvest_active = safe
		if safe:
			FactorComposer.set_time_scale_factor("iz_harvest", 3.0)
			if hud != null: hud.show_toast("全局安全态！已加速 ×3，可一键收菜", Color(1.0, 0.88, 0.32))
		else:
			FactorComposer.clear_time_scale_factor("iz_harvest")
		_refresh_hud()


func instant_harvest_settle() -> void:
	if stage_state != StageState.PLAYING or not is_global_safe_harvest(): return
	for r in range(GridManager.ROWS):
		if brains_eaten[r]: continue
		for p_v in grid_manager.get_plants_in_row(r):
			if is_instance_valid(p_v) and IZombieCombatHooks.is_sun_producer(p_v):
				IZombieCombatHooks.on_plant_died(p_v); p_v.set("is_active", false); p_v.queue_free()
		_eat_brain(r, null)
		if stage_state != StageState.PLAYING: return


func _count_brains_eaten() -> int:
	var n := 0
	for b in brains_eaten:
		if b: n += 1
	return n


func _count_active_zombies() -> int:
	var n := 0
	for zv in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zv) and bool(zv.get("is_active")): n += 1
	return n


func _check_bankruptcy(delta: float) -> void:
	if _count_brains_eaten() >= GridManager.ROWS: return
	if current_sun < IZombieCatalog.get_min_cost(hand_ids) and _count_active_zombies() == 0:
		_bankruptcy_grace += delta
		if _bankruptcy_grace >= 0.08:
			stage_state = StageState.DEFEAT; FactorComposer.clear_time_scale_factor("iz_harvest")
			if hud != null: hud.show_result_modal("defeat", {"brains_total": IZombieMode.brains_eaten_total, "total_coins": IZombieMode.zomboss_coins})
	else: _bankruptcy_grace = 0.0


func _on_stage_cleared() -> void:
	if stage_state != StageState.PLAYING: return
	FactorComposer.clear_time_scale_factor("iz_harvest")
	var eco := IZombieMode.settle_stage_economy(current_sun)
	eco["stage"] = IZombieMode.stage_index; eco["remaining_sun"] = current_sun
	if IZombieMode.stage_index >= IZombieMode.MAX_STAGES:
		stage_state = StageState.RUN_VICTORY; Sfx.jingle("final_victory")
		if hud != null: hud.show_result_modal("run_victory", eco)
	else:
		stage_state = StageState.STAGE_CLEAR; Sfx.jingle("level_victory")
		if hud != null: hud.show_result_modal("stage_clear", eco)


func cycle_speed() -> float:
	speed_index = (speed_index + 1) % SPEED_STEPS.size()
	return set_speed_mult(SPEED_STEPS[speed_index])


func set_speed_mult(mult: float) -> float:
	var eff := FactorComposer.set_time_scale_factor("iz_speed", mult)
	_refresh_hud(); return eff


func _refresh_hud() -> void:
	if hud != null: hud.refresh(IZombieMode.stage_index, current_sun, IZombieMode.zomboss_coins, _count_brains_eaten(), selected_zombie_id, SPEED_STEPS[speed_index], _auto_harvest_active)


func go_next_stage() -> void: IZombieMode.advance_stage(); start_stage(IZombieMode.stage_index)
func restart_run() -> void: IZombieMode.enter(1, 0); IZombieMode.register_manager(self); start_stage(1)
func return_to_main_menu() -> void: IZombieMode.exit(); get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
