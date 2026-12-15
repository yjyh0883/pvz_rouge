extends Node2D
class_name TacticalController

## 战术技能控制器（子弹时间 / 手套移位 / 集火攻击）
## z_index=41 渲染于迷雾/草坪之上、预瞄光标之下；缓时基于真实时间 delta/time_scale

const BT_SCALE := 0.30
const BT_DURATION := 0.0
const BT_COOLDOWN := 0.0
const BT_PLANT_FOCUS_MULT := 1.50
const GLOVE_COOLDOWN := 10.0
const FOCUS_DURATION := 6.0
const FOCUS_COOLDOWN := 12.0
const FOCUS_RADIUS := 125.0
const FOCUS_DMG_MULT := 1.15

var game_manager: GameManager = null
var bt_active: bool = false
var bt_timer: float = 0.0
var bt_cd: float = 0.0

var glove_mode: bool = false
var glove_cd: float = 0.0
var picked_plant: PlantBase = null
var picked_origin: Vector2i = Vector2i(-1, -1)

var focus_mode: bool = false
var focus_active: bool = false
var focus_timer: float = 0.0
var focus_cd: float = 0.0
var focus_pos: Vector2 = Vector2.ZERO
var focus_target_node: Node = null
var _pulse_phase: float = 0.0


func _ready() -> void:
	z_index = 41
	add_to_group("tactical_controller")


func _exit_tree() -> void:
	reset_time_scale()


func reset_time_scale() -> void:
	bt_active = false
	bt_timer = 0.0
	Engine.time_scale = 1.0


func get_real_delta(delta: float) -> float:
	return delta / maxf(0.05, Engine.time_scale)


func get_plant_speed_mult() -> float:
	return BT_PLANT_FOCUS_MULT if bt_active else 1.0


func _process(delta: float) -> void:
	var real_dt := get_real_delta(delta)
	_pulse_phase += real_dt * 4.5
	bt_cd = 0.0

	if glove_cd > 0.0:
		glove_cd = maxf(0.0, glove_cd - real_dt)
	if focus_cd > 0.0:
		focus_cd = maxf(0.0, focus_cd - real_dt)

	if focus_active:
		focus_timer -= real_dt
		_refresh_focus_target()
		if focus_timer <= 0.0:
			focus_active = false
			focus_target_node = null

	if bt_active or focus_active or picked_plant != null:
		queue_redraw()


func activate_or_toggle_bullet_time() -> void:
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING:
		return
	if bt_active:
		_end_bullet_time("已恢复常速")
		return
	bt_active = true
	bt_timer = 0.0
	bt_cd = 0.0
	Engine.time_scale = BT_SCALE
	Sfx.play("bullet_time_on", 0.03)
	_toast("⏱ 子弹时间开启！（无冷却 · 再按切换恢复）", Color(0.45, 0.88, 1.0))
	queue_redraw()


func _end_bullet_time(msg: String) -> void:
	bt_active = false
	bt_timer = 0.0
	bt_cd = 0.0
	Engine.time_scale = 1.0
	Sfx.play("bullet_time_off", 0.03)
	_toast(msg, Color(0.82, 0.90, 1.0))
	queue_redraw()


func toggle_glove_mode() -> void:
	if glove_mode:
		cancel_modes()
		return
	if glove_cd > 0.0:
		_toast("手套移位冷却中 (%.1fs)" % glove_cd, Color(0.65, 0.92, 1.0))
		return
	_clear_other_tools()
	glove_mode = true
	_toast("🧤 手套模式：点击场上植物拾取并拖放到新格子", Color(0.55, 0.96, 0.92))


func toggle_focus_mode() -> void:
	if focus_mode:
		cancel_modes()
		return
	if focus_cd > 0.0:
		_toast("集火攻击冷却中 (%.1fs)" % focus_cd, Color(1.0, 0.62, 0.55))
		return
	_clear_other_tools()
	focus_mode = true
	_toast("🎯 集火瞄准：点击草坪任意位置集中全队火力！", Color(1.0, 0.52, 0.42))


func cancel_modes() -> void:
	if picked_plant != null and is_instance_valid(picked_plant):
		picked_plant.modulate.a = 1.0
	picked_plant = null
	picked_origin = Vector2i(-1, -1)
	glove_mode = false
	focus_mode = false
	queue_redraw()


func _clear_other_tools() -> void:
	cancel_modes()
	if game_manager:
		game_manager.is_shovel_mode = false
		if game_manager.hud:
			game_manager.hud.set_shovel_active(false)
			game_manager.hud.clear_selection()


func handle_glove_click(grid_pos: Vector2i) -> void:
	if game_manager == null or game_manager.grid_manager == null:
		return
	var grid := game_manager.grid_manager
	var cell := grid.get_cell(grid_pos.y, grid_pos.x)
	if cell == null:
		return

	if picked_plant == null or not is_instance_valid(picked_plant):
		var target := grid.get_plant_at(grid_pos.y, grid_pos.x) as PlantBase
		if target == null or not is_instance_valid(target):
			_toast("该格没有可移动的植物", Color(0.95, 0.85, 0.55))
			return
		if target.plant_data != null and target.plant_data.plant_type == "bomber":
			_toast("爆破植物引爆中，无法移动！", Color(1.0, 0.45, 0.35))
			return
		picked_plant = target
		picked_origin = grid_pos
		picked_plant.modulate.a = 0.24; Sfx.play("glove_pick", 0.05)
		FeedbackFX.spawn_ring_burst(game_manager, grid.grid_to_world(grid_pos.y, grid_pos.x), Color(0.55, 0.96, 0.92, 0.65), 34.0, 0.20)
		_toast("已抓起 %s，拖放或点击目标格落位（点原格取消）" % target.plant_data.plant_name, Color(0.55, 0.96, 0.92))
		queue_redraw()
		return

	if grid_pos == picked_origin:
		cancel_modes()
		_toast("已放回原位，未消耗冷却", Color(0.85, 0.92, 0.85))
		return

	if not cell.can_place_plant(picked_plant.plant_data):
		_toast("目标格不可放置该植物！", Color(1.0, 0.42, 0.36))
		return

	var moved := picked_plant
	grid.remove_plant(picked_origin.y, picked_origin.x)
	moved.cell_terrain = cell.terrain_type
	cell.place_plant(moved)
	moved.modulate.a = 1.0; Sfx.play("glove_drop", 0.05)
	_play_zen_landing_pop(moved)
	var wpos := grid.grid_to_world(grid_pos.y, grid_pos.x)
	FeedbackFX.spawn_ring_burst(game_manager, wpos, Color(0.45, 0.96, 0.92, 0.9), 48.0, 0.28)
	FeedbackFX.spawn_floating_text(game_manager, wpos + Vector2(0, -24), "移位!", Color(0.55, 0.98, 0.95), 16)
	picked_plant = null
	picked_origin = Vector2i(-1, -1)
	glove_mode = false
	glove_cd = GLOVE_COOLDOWN
	queue_redraw()


func _play_zen_landing_pop(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant) or plant.anim_sprite == null:
		return
	var base_s := 1.06 + float(plant.star_level - 1) * 0.04
	var sp := plant.anim_sprite
	sp.scale = Vector2(base_s * 1.22, base_s * 0.78)
	var tw := plant.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(sp, "scale", Vector2(base_s * 0.92, base_s * 1.12), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "scale", Vector2(base_s, base_s), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func place_focus_marker(world_pos: Vector2) -> void:
	focus_mode = false
	focus_active = true
	focus_timer = FOCUS_DURATION
	focus_cd = FOCUS_COOLDOWN
	focus_pos = world_pos
	focus_target_node = _find_nearest_zombie(world_pos, 110.0)
	if focus_target_node != null and is_instance_valid(focus_target_node):
		focus_pos = focus_target_node.position
	if game_manager:
		FeedbackFX.spawn_ring_burst(game_manager, focus_pos, Color(1.0, 0.32, 0.25, 0.95), 68.0, 0.32)
	Sfx.play("focus_fire", 0.04)
	_toast("🎯 全员集火！(持续 %.0fs · 集火伤害 +15%%)" % FOCUS_DURATION, Color(1.0, 0.48, 0.38))
	queue_redraw()


func _refresh_focus_target() -> void:
	if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active:
		focus_pos = focus_target_node.position
		return
	focus_target_node = _find_nearest_zombie(focus_pos, FOCUS_RADIUS)
	if focus_target_node != null and is_instance_valid(focus_target_node):
		focus_pos = focus_target_node.position


func _find_nearest_zombie(center: Vector2, radius: float) -> Node:
	var best: Node = null
	var best_d := radius
	var env := get_tree().get_first_node_in_group("environment_controller")
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.is_active:
			if env != null and env.has_method("is_pos_hidden_in_fog") and bool(env.call("is_pos_hidden_in_fog", z.position)):
				continue
			var d := center.distance_to(z.position)
			if d <= best_d:
				best_d = d
				best = z
	return best


func is_focus_active() -> bool:
	return focus_active


func get_focus_position() -> Vector2:
	return focus_pos


func get_focus_target_node() -> Node:
	return focus_target_node


func has_focus_enemies() -> bool:
	if not focus_active:
		return false
	if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active:
		return true
	return _find_nearest_zombie(focus_pos, FOCUS_RADIUS) != null


func get_hud_state() -> Dictionary:
	return {
		"bt_active": bt_active, "bt_timer": bt_timer, "bt_duration": BT_DURATION, "bt_cd": bt_cd, "bt_max_cd": BT_COOLDOWN,
		"glove_mode": glove_mode, "glove_picked": picked_plant != null, "glove_cd": glove_cd, "glove_max_cd": GLOVE_COOLDOWN,
		"focus_mode": focus_mode, "focus_active": focus_active, "focus_timer": focus_timer, "focus_cd": focus_cd, "focus_max_cd": FOCUS_COOLDOWN,
	}


func _toast(msg: String, col: Color) -> void:
	if game_manager and game_manager.hud and game_manager.hud.has_method("show_toast"):
		game_manager.hud.show_toast(msg, col)


func _draw() -> void:
	if bt_active:
		var a: float = 0.24 + 0.06 * sin(_pulse_phase * 2.0)
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.18, 0.56, 0.96, a * 0.55))
		draw_rect(Rect2(6, 6, 1268, 708), Color(0.38, 0.84, 1.0, 0.85), false, 6.0)

	if focus_active:
		var r: float = 34.0 + 4.0 * sin(_pulse_phase)
		draw_circle(focus_pos, FOCUS_RADIUS, Color(1.0, 0.22, 0.18, 0.08))
		draw_arc(focus_pos, r, 0.0, TAU, 32, Color(1.0, 0.26, 0.20, 0.92), 2.8)
		var pct := clampf(focus_timer / FOCUS_DURATION, 0.0, 1.0)
		draw_arc(focus_pos, r + 8.0, -PI * 0.5, -PI * 0.5 + TAU * pct, 32, Color(1.0, 0.84, 0.22, 0.92), 3.0)
		draw_line(focus_pos + Vector2(-r - 10, 0), focus_pos + Vector2(r + 10, 0), Color(1.0, 0.30, 0.22, 0.85), 2.0)
		draw_line(focus_pos + Vector2(0, -r - 10), focus_pos + Vector2(0, r + 10), Color(1.0, 0.30, 0.22, 0.85), 2.0)
