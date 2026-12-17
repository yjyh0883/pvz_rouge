extends Node2D
class_name TacticalController

## 战术技能控制器（子弹时间 / 手套移位 / 集火攻击）
## z_index=41 渲染于迷雾/草坪之上、预瞄光标之下；缓时基于真实时间 delta/time_scale

const BT_SCALE := 0.30
const BT_DURATION := 0.0
const BT_COOLDOWN := 0.0
const BT_PLANT_FOCUS_MULT := 1.00
const GLOVE_COOLDOWN := 10.0
const FOCUS_AIM_SCALE := 0.38
const FOCUS_DURATION := 6.0
const FOCUS_COOLDOWN := 12.0
const FOCUS_RADIUS := 150.0
const FOCUS_TRANSFER_RADIUS := 150.0
const FOCUS_REFUND_RATIO := 0.55
const FOCUS_ARC_FADE_DUR := 0.45
const FOCUS_DMG_MULT := 1.15
const BT_SHADER_PATH := "res://assets/shaders/bullet_time_overlay.gdshader"
const BT_RIPPLE_TEX_PATH := "res://assets/effects/bullet_time_ripple.png"

var game_manager: GameManager = null
var _bt_ripple_tex: Texture2D = null
var _bt_copy: BackBufferCopy = null
var _bt_overlay: ColorRect = null
var _bt_mat: ShaderMaterial = null
var _bt_blend: float = 0.0
var _bt_elapsed: float = 0.0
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
var focus_max_cd: float = FOCUS_COOLDOWN
var focus_pos: Vector2 = Vector2.ZERO
var focus_row: int = 2
var focus_target_node: Node = null
var _focus_confirm_elapsed: float = 0.0
var _pulse_phase: float = 0.0


func _ready() -> void:
	z_index = 41
	add_to_group("tactical_controller")
	_bt_ripple_tex = VisualAssets.get_texture(BT_RIPPLE_TEX_PATH)
	_build_bt_overlay()


func _build_bt_overlay() -> void:
	_bt_copy = BackBufferCopy.new()
	_bt_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_bt_copy.rect = Rect2(0.0, 0.0, 1280.0, 720.0)
	_bt_copy.visible = false
	add_child(_bt_copy)
	_bt_overlay = ColorRect.new()
	_bt_overlay.position = Vector2.ZERO; _bt_overlay.size = Vector2(1280.0, 720.0)
	_bt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; _bt_overlay.visible = false
	var sh: Shader = load(BT_SHADER_PATH) as Shader if ResourceLoader.exists(BT_SHADER_PATH) else null
	if sh != null:
		_bt_mat = ShaderMaterial.new(); _bt_mat.shader = sh; _bt_overlay.material = _bt_mat
	add_child(_bt_overlay)


func _exit_tree() -> void: reset_time_scale()
func reset_time_scale() -> void:
	bt_active = false; bt_timer = 0.0; focus_mode = false; _bt_blend = 0.0
	if _bt_overlay: _bt_overlay.visible = false
	if _bt_copy: _bt_copy.visible = false
	_sync_time_scale()


func _sync_time_scale() -> void:
	FactorComposer.set_time_scale_factor("bullet_time", BT_SCALE if bt_active else 1.0)
	FactorComposer.set_time_scale_factor("focus_aim", FOCUS_AIM_SCALE if focus_mode else 1.0)
func get_real_delta(delta: float) -> float: return delta / maxf(0.05, Engine.time_scale)
func get_plant_speed_mult() -> float: return BT_PLANT_FOCUS_MULT if bt_active else 1.0


func _process(delta: float) -> void:
	var real_dt := get_real_delta(delta)
	_pulse_phase += real_dt * 4.5
	_bt_elapsed += real_dt
	bt_cd = 0.0

	var target_blend := 1.0 if bt_active else 0.0
	if not is_equal_approx(_bt_blend, target_blend):
		_bt_blend = move_toward(_bt_blend, target_blend, real_dt / 0.20)
	var show_bt := _bt_blend > 0.005
	if _bt_copy: _bt_copy.visible = show_bt
	if _bt_overlay: _bt_overlay.visible = show_bt
	if show_bt and _bt_mat:
		_bt_mat.set_shader_parameter("intensity", _bt_blend)
		_bt_mat.set_shader_parameter("time_sec", _bt_elapsed)

	if glove_cd > 0.0:
		glove_cd = maxf(0.0, glove_cd - real_dt)
	if focus_cd > 0.0:
		focus_cd = maxf(0.0, focus_cd - real_dt)

	if focus_active:
		focus_timer -= real_dt
		_focus_confirm_elapsed += real_dt
		_refresh_focus_target()
		if focus_timer <= 0.0:
			focus_active = false
			focus_target_node = null

	if bt_active or focus_active or focus_mode or picked_plant != null:
		queue_redraw()


func activate_or_toggle_bullet_time() -> void:
	if game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING: return
	if bt_active: _end_bullet_time("已恢复常速"); return
	bt_active = true; bt_timer = 0.0; bt_cd = 0.0; _sync_time_scale()
	_spawn_bt_ripple(true)
	Sfx.play("bullet_time_on", 0.03)
	_toast("⏱ 子弹时间开启！", Color(0.45, 0.88, 1.0)); queue_redraw()


func _end_bullet_time(msg: String) -> void:
	bt_active = false; bt_timer = 0.0; bt_cd = 0.0; _sync_time_scale()
	_spawn_bt_ripple(false)
	Sfx.play("bullet_time_off", 0.03); _toast(msg, Color(0.82, 0.90, 1.0)); queue_redraw()


func _spawn_bt_ripple(expand_out: bool) -> void:
	if _bt_ripple_tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = _bt_ripple_tex; sp.position = Vector2(640.0, 360.0); sp.z_index = 2
	var mat := CanvasItemMaterial.new(); mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; sp.material = mat
	sp.scale = Vector2(0.35, 0.35) if expand_out else Vector2(2.10, 2.10)
	sp.modulate = Color(0.28, 0.80, 1.0, 0.44 if expand_out else 0.34)
	add_child(sp)
	var tw := sp.create_tween().set_ignore_time_scale(true).set_parallel(true)
	var dur := 0.30 if expand_out else 0.22
	tw.tween_property(sp, "scale", Vector2(2.75, 2.75) if expand_out else Vector2(0.30, 0.30), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "rotation", 0.32 if expand_out else -0.26, dur)
	tw.tween_property(sp, "modulate:a", 0.0, dur)
	tw.chain().tween_callback(sp.queue_free)


func toggle_glove_mode() -> void:
	if glove_mode: cancel_modes(); return
	if glove_cd > 0.0: _toast("手套移位冷却中 (%.1fs)" % glove_cd, Color(0.65, 0.92, 1.0)); return
	_clear_other_tools(); glove_mode = true
	_toast("🧤 手套模式：点击场上植物拾取并拖放到新格子", Color(0.55, 0.96, 0.92))


func toggle_focus_mode() -> void:
	if focus_mode: cancel_modes(); return
	if focus_active: cancel_active_focus(true, "已取消集火"); return
	if focus_cd > 0.0: _toast("集火攻击冷却中 (%.1fs)" % focus_cd, Color(1.0, 0.62, 0.55)); return
	_clear_other_tools(); focus_mode = true; _sync_time_scale()
	_toast("🎯 集火选敌中(缓时)：点击僵尸锁定靶标，右键或再按恢复", Color(1.0, 0.62, 0.34))


func cancel_modes() -> void:
	if picked_plant != null and is_instance_valid(picked_plant): picked_plant.modulate.a = 1.0
	picked_plant = null; picked_origin = Vector2i(-1, -1); glove_mode = false; focus_mode = false
	_sync_time_scale(); queue_redraw()


func _clear_other_tools() -> void:
	cancel_modes()
	if game_manager:
		game_manager.is_shovel_mode = false
		if game_manager.hud:
			game_manager.hud.set_shovel_active(false)
			game_manager.hud.clear_selection()


func handle_glove_click(grid_pos: Vector2i) -> void:
	if game_manager == null or game_manager.grid_manager == null: return
	var grid := game_manager.grid_manager
	var cell := grid.get_cell(grid_pos.y, grid_pos.x)
	if cell == null: return

	if picked_plant == null or not is_instance_valid(picked_plant):
		var target := grid.get_plant_at(grid_pos.y, grid_pos.x) as PlantBase
		if target == null or not is_instance_valid(target): _toast("该格没有可移动的植物", Color(0.95, 0.85, 0.55)); return
		if target.plant_data != null and target.plant_data.plant_type == "bomber": _toast("爆破植物引爆中，无法移动！", Color(1.0, 0.45, 0.35)); return
		picked_plant = target; picked_origin = grid_pos
		picked_plant.modulate.a = 0.24; Sfx.play("glove_pick", 0.05)
		FeedbackFX.spawn_ring_burst(game_manager, grid.grid_to_world(grid_pos.y, grid_pos.x), Color(0.55, 0.96, 0.92, 0.65), 34.0, 0.20)
		_toast("已抓起 %s，拖放或点击目标格落位（点原格取消）" % target.plant_data.plant_name, Color(0.55, 0.96, 0.92))
		queue_redraw(); return

	if grid_pos == picked_origin:
		cancel_modes(); _toast("已放回原位，未消耗冷却", Color(0.85, 0.92, 0.85)); return
	if not cell.can_place_plant(picked_plant.plant_data):
		_toast("目标格不可放置该植物！", Color(1.0, 0.42, 0.36)); return
	if game_manager.environment_controller != null:
		var ech := game_manager.environment_controller.can_place_plant_eco(grid_pos.y, grid_pos.x, picked_plant.plant_data)
		if not bool(ech.get("ok", true)):
			_toast(str(ech.get("reason", "积水过深！")), Color(1.0, 0.42, 0.36)); return

	var moved := picked_plant
	CarrierHelper.move_plant_with_carrier(grid, moved, picked_origin, grid_pos)
	moved.modulate.a = 1.0; Sfx.play("glove_drop", 0.05)
	_play_zen_landing_pop(moved); BrainTraitService.notify_tactical_action("glove_drop", moved)
	var wpos := grid.grid_to_world(grid_pos.y, grid_pos.x)
	FeedbackFX.spawn_ring_burst(game_manager, wpos, Color(0.45, 0.96, 0.92, 0.9), 48.0, 0.28)
	FeedbackFX.spawn_floating_text(game_manager, wpos + Vector2(0, -24), "移位!", Color(0.55, 0.98, 0.95), 16)
	picked_plant = null; picked_origin = Vector2i(-1, -1); glove_mode = false
	glove_cd = BrainTraitService.get_glove_cd(); queue_redraw()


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


func cancel_active_focus(refund_cd: bool = true, reason_prefix: String = "已取消集火") -> void:
	if not focus_active: return
	var refund := FocusFireHelper.calc_cd_refund(focus_timer, FOCUS_DURATION, focus_cd, focus_max_cd, FOCUS_REFUND_RATIO) if refund_cd else 0.0
	focus_cd = maxf(0.0, focus_cd - refund); var last_pos := focus_pos
	focus_active = false; focus_target_node = null; focus_timer = 0.0
	if refund >= 0.3:
		_toast("🎯 %s（返还 %.1fs 冷却）" % [reason_prefix, refund], Color(1.0, 0.84, 0.36))
		if game_manager: FeedbackFX.spawn_floating_text(game_manager, last_pos + Vector2(0, -40), "返还%.1fs冷" % refund, Color(1.0, 0.88, 0.35), 14)
	else:
		_toast("🎯 %s" % reason_prefix, Color(0.95, 0.82, 0.62))
	queue_redraw()


func place_focus_marker(world_pos: Vector2) -> void:
	var target := FocusFireHelper.find_best_focus_zombie(get_tree(), world_pos, 115.0, false)
	if target == null: target = FocusFireHelper.find_best_focus_zombie(get_tree(), world_pos, 155.0, false)
	if target == null or not is_instance_valid(target):
		_toast("附近没有可锁定的僵尸，请点击目标僵尸！", Color(1.0, 0.72, 0.34)); return
	focus_mode = false; _sync_time_scale()
	focus_active = true; focus_timer = FOCUS_DURATION; _focus_confirm_elapsed = 0.0
	focus_max_cd = BrainTraitService.get_focus_cd(); focus_cd = focus_max_cd
	focus_target_node = target; focus_pos = (target as Node2D).position; focus_row = get_focus_row()
	BrainTraitService.notify_tactical_action("focus", null); Sfx.play("focus_fire", 0.04)
	if game_manager: FeedbackFX.spawn_ring_burst(game_manager, focus_pos, Color(1.0, 0.42, 0.25, 0.95), 64.0, 0.30)
	var sup_cnt := FocusFireHelper.get_supporting_plants(get_tree(), focus_pos, focus_row).size()
	var dmg_pct := int(round((BrainTraitService.get_focus_dmg_mult() - 1.0) * 100.0))
	_toast("🎯 锁定集火（%d 株支援 · 伤害 +%d%%）" % [sup_cnt, dmg_pct], Color(1.0, 0.56, 0.36)); queue_redraw()


func _refresh_focus_target() -> void:
	if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active:
		focus_pos = (focus_target_node as Node2D).position; focus_row = get_focus_row(); return
	var next_t := FocusFireHelper.find_best_focus_zombie(get_tree(), focus_pos, FOCUS_TRANSFER_RADIUS, true, focus_target_node)
	if next_t != null and is_instance_valid(next_t):
		focus_target_node = next_t; focus_pos = (next_t as Node2D).position; focus_row = get_focus_row(); _focus_confirm_elapsed = 0.15
		if game_manager:
			FeedbackFX.spawn_ring_burst(game_manager, focus_pos, Color(1.0, 0.78, 0.28, 0.90), 54.0, 0.24)
			FeedbackFX.spawn_floating_text(game_manager, focus_pos + Vector2(0, -48), "连杀转移!", Color(1.0, 0.86, 0.30), 15)
		return
	cancel_active_focus(true, "目标击破")


func is_focus_active() -> bool: return focus_active
func get_focus_position() -> Vector2: return focus_pos
func get_focus_row() -> int: return FocusFireHelper.get_target_row(focus_target_node, focus_pos)
func get_focus_target_node() -> Node: return focus_target_node
func has_focus_enemies() -> bool: return focus_active and focus_target_node != null and is_instance_valid(focus_target_node) and bool(focus_target_node.get("is_active"))


func get_hud_state() -> Dictionary:
	return {
		"bt_active": bt_active, "bt_timer": bt_timer, "bt_duration": BT_DURATION, "bt_cd": bt_cd, "bt_max_cd": BT_COOLDOWN,
		"glove_mode": glove_mode, "glove_picked": picked_plant != null, "glove_cd": glove_cd, "glove_max_cd": BrainTraitService.get_glove_cd(),
		"focus_mode": focus_mode, "focus_active": focus_active, "focus_timer": focus_timer, "focus_cd": focus_cd, "focus_max_cd": BrainTraitService.get_focus_cd(),
	}


func _toast(msg: String, col: Color) -> void:
	if game_manager and game_manager.hud and game_manager.hud.has_method("show_toast"):
		game_manager.hud.show_toast(msg, col)


func _draw() -> void:
	if bt_active and _bt_mat == null:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.14, 0.48, 0.86, 0.16))
	if focus_active:
		FocusFireHelper.draw_active_focus_overlay(self, get_tree(), focus_pos, focus_row, _pulse_phase, focus_timer, FOCUS_DURATION, _focus_confirm_elapsed, FOCUS_ARC_FADE_DUR)
