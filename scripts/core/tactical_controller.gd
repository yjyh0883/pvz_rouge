extends Node2D
class_name TacticalController

## 战术技能控制器（子弹时间 / 手套移位 / 集火攻击）
## z_index=41 渲染于迷雾/草坪之上、预瞄光标之下；缓时基于真实时间 delta/time_scale

const BT_SCALE := 0.30
const BT_DURATION := 4.0
const BT_COOLDOWN := 16.0
const BT_REFUND_RATIO := 0.55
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
	var ov: Dictionary = TacticalSkillHelper.build_bt_overlay(self, BT_SHADER_PATH)
	_bt_copy = ov.get("copy", null) as BackBufferCopy
	_bt_overlay = ov.get("overlay", null) as ColorRect
	_bt_mat = ov.get("mat", null) as ShaderMaterial


func _exit_tree() -> void: reset_time_scale()
func reset_time_scale() -> void:
	bt_active = false; bt_timer = 0.0; bt_cd = 0.0; focus_mode = false; _bt_blend = 0.0
	if _bt_overlay: _bt_overlay.visible = false
	if _bt_copy: _bt_copy.visible = false
	_sync_time_scale()


func _sync_time_scale() -> void:
	FactorComposer.set_time_scale_factor("bullet_time", BT_SCALE if bt_active else 1.0)
	FactorComposer.set_time_scale_factor("focus_aim", FOCUS_AIM_SCALE if focus_mode else 1.0)
func get_real_delta(delta: float) -> float: return delta / maxf(0.05, Engine.time_scale)
func get_plant_speed_mult() -> float: return TacticianCommandHelper.get_plant_speed_mult(bt_active, BrainTraitService.get_runtime()) * (ToolUpgradeService.get_chrono_plant_speed_bonus() if bt_active else 1.0)


func _process(delta: float) -> void:
	var real_dt := get_real_delta(delta)
	_pulse_phase += real_dt * 4.5
	_bt_elapsed += real_dt
	if bt_active:
		bt_timer -= real_dt
		if bt_timer <= 0.0:
			_end_bullet_time("缓时结束", false)
	elif bt_cd > 0.0:
		bt_cd = maxf(0.0, bt_cd - real_dt)

	var target_blend := 1.0 if bt_active else 0.0
	if not is_equal_approx(_bt_blend, target_blend):
		_bt_blend = move_toward(_bt_blend, target_blend, real_dt / 0.20)
	var show_bt := _bt_blend > 0.005
	if _bt_copy: _bt_copy.visible = show_bt
	if _bt_overlay: _bt_overlay.visible = show_bt
	if show_bt and _bt_mat:
		_bt_mat.set_shader_parameter("intensity", _bt_blend)
		_bt_mat.set_shader_parameter("time_sec", _bt_elapsed)
	elif show_bt and _bt_overlay:
		_bt_overlay.color = Color(0.10, 0.42, 0.74, _bt_blend * 0.24)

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
	if bt_active: _end_bullet_time("已恢复常速", true); return
	if bt_cd > 0.05:
		_toast("缓时冷却中 (%.1fs)" % bt_cd, Color(0.55, 0.85, 1.0)); return
	var bt_dur: float = ToolUpgradeService.get_chrono_duration()
	bt_active = true; bt_timer = bt_dur; _sync_time_scale()
	if ToolUpgradeService.try_consume_chrono_burst() and game_manager != null:
		BrainTraitRuntimeFx.reduce_all_card_cooldowns(game_manager, ToolUpgradeService.get_chrono_burst_cd_reduce())
		for ch: Node in game_manager.get_children():
			if ch is Sun and is_instance_valid(ch): (ch as Sun).collect()
	BrainTraitService.notify_tactical_action("bt_start", null); TriggerItemCombat.on_tactical_action(game_manager, "bt_start")
	TacticalSkillHelper.spawn_bt_ripple(self, _bt_ripple_tex, true)
	Sfx.play("bullet_time_on", 0.03)
	var is_tac := BrainTraitService.get_active_brain_id() == "tactician"
	var bt_msg := ("时域压制 (%.0fs · 90%%速)" % bt_dur) if is_tac else ("缓时开启 (%.0fs)" % bt_dur)
	if not (is_tac and TacticianCommandHelper.is_perfect_bt(BrainTraitService.get_runtime())):
		_toast(bt_msg, Color(0.45, 0.88, 1.0))
	queue_redraw()


func _end_bullet_time(msg: String, early_cancel: bool = false) -> void:
	var bt_dur: float = ToolUpgradeService.get_chrono_duration()
	var rem_ratio := clampf(bt_timer / maxf(0.1, bt_dur), 0.0, 1.0) if (early_cancel and bt_dur > 0.0) else 0.0
	bt_cd = ToolUpgradeService.get_chrono_cooldown() * (1.0 - rem_ratio * BT_REFUND_RATIO)
	bt_active = false; bt_timer = 0.0; _sync_time_scale()
	BrainTraitService.notify_tactical_action("bt_end", null)
	TacticalSkillHelper.spawn_bt_ripple(self, _bt_ripple_tex, false)
	Sfx.play("bullet_time_off", 0.03)
	var tip := ("%s (冷却 %.1fs)" % [msg, bt_cd]) if (early_cancel and rem_ratio > 0.05) else msg
	_toast(tip, Color(0.82, 0.90, 1.0)); queue_redraw()


func toggle_glove_mode() -> void:
	if glove_mode: cancel_modes(); return
	if glove_cd > 0.0: _toast("手套移位冷却中 (%.1fs)" % glove_cd, Color(0.65, 0.92, 1.0)); return
	_clear_other_tools(); glove_mode = true


static func is_focus_unlocked() -> bool:
	return BrainTraitService.get_active_brain_id() == "tactician"


func toggle_focus_mode() -> void:
	if not is_focus_unlocked(): return
	if focus_mode: cancel_modes(); return
	if focus_active: cancel_active_focus(true, "已取消集火"); return
	if focus_cd > 0.0: _toast("集火攻击冷却中 (%.1fs)" % focus_cd, Color(1.0, 0.62, 0.55)); return
	_clear_other_tools(); focus_mode = true; _sync_time_scale()


func cancel_modes() -> void:
	if picked_plant != null and is_instance_valid(picked_plant):
		picked_plant.modulate.a = 1.0
		picked_plant.set_meta("glove_carried", false)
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
	TacticalSkillHelper.handle_glove_click(self, grid_pos)


func cancel_active_focus(refund_cd: bool = true, reason_prefix: String = "已取消集火") -> void:
	if not focus_active: return
	var raw_ref := FocusFireHelper.calc_cd_refund(focus_timer, FOCUS_DURATION, focus_cd, focus_max_cd, FOCUS_REFUND_RATIO) if refund_cd else 0.0
	var refund := TacticianCommandHelper.clamp_focus_refund(BrainTraitService.get_runtime(), self, raw_ref) if BrainTraitService.get_active_brain_id() == "tactician" else raw_ref
	focus_cd = maxf(0.0, focus_cd - refund); var last_pos := focus_pos
	focus_active = false; focus_target_node = null; focus_timer = 0.0
	if refund >= 0.3:
		_toast("%s (冷却-%.1fs)" % [reason_prefix, refund], Color(1.0, 0.84, 0.36))
		if game_manager: FeedbackFX.spawn_floating_text(game_manager, last_pos + Vector2(0, -40), "返还%.1fs冷" % refund, Color(1.0, 0.88, 0.35), 14)
	else:
		_toast(reason_prefix, Color(0.95, 0.82, 0.62))
	queue_redraw()


func place_focus_marker(world_pos: Vector2) -> void:
	var target := FocusFireHelper.find_best_focus_zombie(get_tree(), world_pos, 115.0, false)
	if target == null: target = FocusFireHelper.find_best_focus_zombie(get_tree(), world_pos, 155.0, false)
	if target == null or not is_instance_valid(target):
		_toast("请点击目标僵尸", Color(1.0, 0.72, 0.34)); return
	focus_mode = false; _sync_time_scale()
	focus_active = true; focus_timer = FOCUS_DURATION; _focus_confirm_elapsed = 0.0
	focus_max_cd = BrainTraitService.get_focus_cd(); focus_cd = focus_max_cd
	focus_target_node = target; focus_pos = (target as Node2D).position; focus_row = get_focus_row()
	BrainTraitService.notify_tactical_action("focus", null); Sfx.play("focus_fire", 0.04)
	if game_manager: FeedbackFX.spawn_ring_burst(game_manager, focus_pos, Color(1.0, 0.42, 0.25, 0.95), 64.0, 0.30)
	var sup_cnt := FocusFireHelper.get_supporting_plants(get_tree(), focus_pos, focus_row).size()
	var dmg_pct := int(round((BrainTraitService.get_focus_dmg_mult() - 1.0) * 100.0))
	_toast("锁定集火 (%d株 +%d%%)" % [sup_cnt, dmg_pct], Color(1.0, 0.56, 0.36)); queue_redraw()


func _refresh_focus_target() -> void:
	if focus_target_node != null and is_instance_valid(focus_target_node) and focus_target_node.is_active:
		focus_pos = (focus_target_node as Node2D).position; focus_row = get_focus_row(); return
	var xfer_r := TacticianCommandHelper.FOCUS_TRANSFER_RADIUS if BrainTraitService.get_active_brain_id() == "tactician" else FOCUS_TRANSFER_RADIUS
	var next_t := FocusFireHelper.find_best_focus_zombie(get_tree(), focus_pos, xfer_r, true, focus_target_node)
	if next_t == null and BrainLevelTraitService.has_special(RunData, "tactician_global_focus") and get_tree() != null:
		var best_hp := -1.0
		for zv in get_tree().get_nodes_in_group("zombies"):
			var z := zv as Node
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z != focus_target_node:
				var ehp := float(z.get("current_health")) + float(z.get("current_armor_health"))
				if ehp > best_hp: best_hp = ehp; next_t = z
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
		"bt_active": bt_active, "bt_timer": bt_timer, "bt_duration": ToolUpgradeService.get_chrono_duration(), "bt_cd": bt_cd, "bt_max_cd": ToolUpgradeService.get_chrono_cooldown(),
		"glove_mode": glove_mode, "glove_picked": picked_plant != null, "glove_cd": glove_cd, "glove_max_cd": maxf(glove_cd, ToolUpgradeService.get_glove_cooldown(BrainTraitService.get_glove_cd())),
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
