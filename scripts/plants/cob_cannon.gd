extends PlantBase
class_name CobCannon

## 双格玉米加农炮：升级自两株相邻玉米投手，点击炮身手动瞄准任意格发射巨型玉米导弹

enum CannonState { READY, AIMING, SHOOTING, RELOADING, CHARGING }

const SHOOT_DURATION := 3.0
const LAUNCH_AT_SEC := 1.45
const CHARGE_DURATION := 1.25
const RELOAD_BY_STAR: Array[float] = [24.0, 20.0, 16.0, 12.0]
const BLAST_RADIUS := 155.0
const CLICK_HALF_SIZE := Vector2(92.0, 52.0)

static var active_aimer: CobCannon = null

var cannon_state: int = CannonState.READY
var auto_aim: bool = false
var _auto_scan_cd: float = 0.0
var _auto_btn: Button = null
var _state_timer: float = 0.0
var _reload_timer: float = 0.0
var _reload_total: float = 24.0
var _launched: bool = false
var _pending_target: Vector2 = Vector2.ZERO
var _aim_layer: CanvasLayer = null
var _aim_shadow: Sprite2D = null
var _aim_reticle: Sprite2D = null
var _reload_bar: ProgressBar = null
var _pulse_t: float = 0.0


func _ready() -> void:
	super._ready()
	_ensure_reload_bar()
	set_process_unhandled_input(true)


func _exit_tree() -> void:
	_clear_aim_ui()
	if active_aimer == self:
		active_aimer = null


func _setup_visuals() -> void:
	super._setup_visuals()
	if shadow_sprite != null:
		shadow_sprite.scale = Vector2(2.38, 1.16)
		shadow_sprite.position = Vector2(0.0, 40.0)
	if anim_sprite != null:
		anim_sprite.position = Vector2(0.0, -52.0)
		var s := 1.06 + float(star_level - 1) * 0.025
		anim_sprite.scale = Vector2(s, s)
	if health_bar != null:
		health_bar.position = Vector2(-56.0, -68.0)
		health_bar.size = Vector2(112.0, 10.0)
	_ensure_reload_bar()


func _ensure_reload_bar() -> void:
	if _reload_bar != null:
		return
	_reload_bar = ProgressBar.new()
	_reload_bar.name = "ReloadBar"
	_reload_bar.show_percentage = false; _reload_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reload_bar.max_value = 100.0; _reload_bar.value = 100.0
	_reload_bar.add_theme_font_size_override("font_size", 1)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.08, 0.08, 0.10, 0.85); bg.set_corner_radius_all(3); bg.set_content_margin_all(0.0)
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.98, 0.80, 0.18, 0.96); fill.set_corner_radius_all(3); fill.set_content_margin_all(0.0)
	_reload_bar.add_theme_stylebox_override("background", bg); _reload_bar.add_theme_stylebox_override("fill", fill)
	_reload_bar.position = Vector2(-58.0, 14.0)
	_reload_bar.custom_minimum_size = Vector2(116.0, 7.0)
	_reload_bar.size = Vector2(116.0, 7.0)
	_reload_bar.visible = false; add_child(_reload_bar)
	_auto_btn = Button.new(); _auto_btn.name = "AutoAimBtn"; _auto_btn.position = Vector2(56.0, -10.0); _auto_btn.size = Vector2(44.0, 18.0)
	_auto_btn.focus_mode = Control.FOCUS_NONE; _auto_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_auto_btn.add_theme_font_size_override("font_size", FontStyles.sz(10, 11))
	_auto_btn.tooltip_text = ""
	_auto_btn.pressed.connect(toggle_auto_aim); add_child(_auto_btn); _sync_auto_btn()

func set_auto_aim(enabled: bool) -> void:
	auto_aim = enabled; _auto_scan_cd = 0.0
	if auto_aim and cannon_state == CannonState.AIMING: cancel_aiming()
	_sync_auto_btn()

func toggle_auto_aim() -> void:
	set_auto_aim(not auto_aim); Sfx.play("ui_click", 0.05, -2.0)
	if get_parent(): FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -48), "自动索敌: 开" if auto_aim else "自动索敌: 关", Color(1.0, 0.9, 0.35) if auto_aim else Color(0.82, 0.80, 0.76), 13)

func _sync_auto_btn() -> void:
	if _auto_btn == null: return
	_auto_btn.text = "自动" if auto_aim else "手动"
	var bg := Color(0.72, 0.52, 0.12, 0.95) if auto_aim else Color(0.24, 0.20, 0.16, 0.90)
	_auto_btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, Color(1.0, 0.88, 0.35) if auto_aim else Color(0.55, 0.48, 0.40)))


func _get_reload_duration() -> float:
	var base := RELOAD_BY_STAR[clampi(star_level - 1, 0, RELOAD_BY_STAR.size() - 1)]
	var spd := maxf(0.25, 1.0 + float(StatPipeline.get_total_stats().get("attack_speed_pct", 0.0)))
	return clampf(base / spd * LawnPotionPlantFx.get_plant_stat_mult(self, "reload_time"), 6.0, 42.0)


func is_ready_to_fire() -> bool:
	return cannon_state == CannonState.READY and is_active


func begin_aiming() -> void:
	if not is_ready_to_fire():
		return
	if active_aimer != null and active_aimer != self and is_instance_valid(active_aimer):
		active_aimer.cancel_aiming()
	active_aimer = self
	cannon_state = CannonState.AIMING
	_ensure_aim_ui()
	_sync_aim_cursor()
	Sfx.play("ui_click", 0.05, -2.0)


func cancel_aiming() -> void:
	if cannon_state == CannonState.AIMING:
		cannon_state = CannonState.READY
	_clear_aim_ui()
	if active_aimer == self:
		active_aimer = null


func fire_at(target_world_pos: Vector2) -> bool:
	if cannon_state != CannonState.READY and cannon_state != CannonState.AIMING:
		return false
	_clear_aim_ui()
	if active_aimer == self:
		active_aimer = null
	cannon_state = CannonState.SHOOTING
	_state_timer = 0.0
	_launched = false
	_pending_target = target_world_pos
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("shoot"):
		anim_sprite.speed_scale = 1.167  # 42f @ 12fps -> ~3.0s
		anim_sprite.play("shoot")
	return true


func _attack_process(delta: float) -> void:
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController; delta *= (tac.get_plant_speed_mult() if tac != null else 1.0)
	_pulse_t += delta
	match cannon_state:
		CannonState.READY:
			if _reload_bar != null: _reload_bar.visible = false
			if anim_sprite != null:
				var glow := 1.0 + 0.08 * (0.5 + 0.5 * sin(_pulse_t * 3.8))
				tint_comp.set_factor("cob_ready", Color(glow, glow, 0.96 + 0.04 * glow), anim_sprite)
			if auto_aim:
				_auto_scan_cd -= delta
				if _auto_scan_cd <= 0.0:
					_auto_scan_cd = 0.45
					var rad := (plant_data.explosion_range if (plant_data != null and plant_data.explosion_range > 0.0) else BLAST_RADIUS) * (1.25 if star_level >= 4 else (1.15 if star_level >= 3 else 1.0))
					var best := CobAutoAimHelper.find_best_target(get_tree(), rad)
					if bool(best.get("found", false)): fire_at(best["pos"] as Vector2)
		CannonState.AIMING:
			_sync_aim_cursor()
			if _aim_reticle != null:
				var sc := 1.05 + sin(_pulse_t * 10.0) * 0.08
				_aim_reticle.scale = Vector2(sc, sc)
		CannonState.SHOOTING:
			tint_comp.clear_factor("cob_ready", anim_sprite)
			_state_timer += delta
			if not _launched and _state_timer >= LAUNCH_AT_SEC:
				_launched = true
				_spawn_missile()
			if _state_timer >= SHOOT_DURATION:
				_enter_reload()
		CannonState.RELOADING:
			_reload_timer = maxf(0.0, _reload_timer - delta)
			if _reload_bar != null:
				_reload_bar.visible = true
				_reload_bar.value = (1.0 - _reload_timer / maxf(0.1, _reload_total)) * 100.0
			if _reload_timer <= 0.0:
				cannon_state = CannonState.CHARGING
				_state_timer = 0.0
				if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("charge"):
					anim_sprite.speed_scale = 1.0
					anim_sprite.play("charge")
		CannonState.CHARGING:
			_state_timer += delta
			if _state_timer >= CHARGE_DURATION:
				cannon_state = CannonState.READY
				if _reload_bar != null:
					_reload_bar.visible = false
				if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("idle"):
					anim_sprite.speed_scale = 1.0
					anim_sprite.play("idle")
				FeedbackFX.spawn_ring_burst(get_parent() if get_parent() else self, position, Color(1.0, 0.88, 0.25, 0.72), 62.0, 0.26)


func _spawn_missile() -> void:
	if get_parent() == null:
		return
	Sfx.play("coblaunch", 0.04, 0.5)
	var dmg := get_effective_stat("explosion_damage")
	if dmg <= 0.0:
		dmg = 1800.0
	var rad := (plant_data.explosion_range if (plant_data != null and plant_data.explosion_range > 0.0) else BLAST_RADIUS) * (1.25 if star_level >= 4 else (1.15 if star_level >= 3 else 1.0))
	var missile := CobMissile.new()
	missile.setup(position + Vector2(-18.0, -76.0), _pending_target, dmg, rad, self)
	get_parent().add_child(missile)
	var gm := get_tree().get_first_node_in_group("game_manager") as Node2D if is_inside_tree() else null
	if gm != null:
		FeedbackFX.shake_node(gm, 4.2, 0.16)


func _enter_reload() -> void:
	cannon_state = CannonState.RELOADING
	_reload_total = _get_reload_duration()
	_reload_timer = _reload_total
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("unarmed"):
		anim_sprite.speed_scale = 1.0
		anim_sprite.play("unarmed")
	if _reload_bar != null:
		_reload_bar.visible = true
		_reload_bar.value = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not is_active or not is_inside_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		if cannon_state == CannonState.AIMING:
			cancel_aiming()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		return
	var mb := event as InputEventMouseButton
	var gm := get_tree().get_first_node_in_group("game_manager") as GameManager
	if gm == null or gm.game_state != GameManager.GameState.PLAYING:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if cannon_state == CannonState.AIMING: cancel_aiming(); get_viewport().set_input_as_handled()
		elif Rect2(global_position - CLICK_HALF_SIZE, CLICK_HALF_SIZE * 2.0).has_point(get_global_mouse_position()):
			toggle_auto_aim(); get_viewport().set_input_as_handled()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var cp := get_node_or_null("/root/CheatPanel")
	if cp != null and str(cp.get("brush_mode")) != "":
		return
	if gm.is_shovel_mode:
		return
	if gm.tactical_controller != null and gm.tactical_controller.glove_mode:
		return
	if gm.hud != null and gm.hud.has_method("get_selected_slot") and int(gm.hud.call("get_selected_slot")) >= 0:
		return
	var mpos := get_global_mouse_position()
	if cannon_state == CannonState.AIMING:
		if mpos.x >= 160.0 and mpos.x <= 1250.0 and mpos.y >= 72.0 and mpos.y <= 690.0:
			fire_at(mpos)
			get_viewport().set_input_as_handled()
		else:
			cancel_aiming()
		return
	if cannon_state == CannonState.READY and active_aimer == null:
		var hit_rect := Rect2(global_position - CLICK_HALF_SIZE, CLICK_HALF_SIZE * 2.0)
		if hit_rect.has_point(mpos):
			begin_aiming()
			get_viewport().set_input_as_handled()


func _ensure_aim_ui() -> void:
	if _aim_layer != null:
		return
	_aim_layer = CanvasLayer.new()
	_aim_layer.name = "CobAimLayer"
	_aim_layer.layer = 60
	_aim_shadow = Sprite2D.new()
	_aim_shadow.texture = VisualAssets.get_texture("res://assets/ui/cob_target_shadow.png")
	_aim_shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_aim_layer.add_child(_aim_shadow)
	_aim_reticle = Sprite2D.new()
	_aim_reticle.texture = VisualAssets.get_texture("res://assets/ui/cob_target.png")
	_aim_reticle.modulate = Color(1.0, 0.96, 0.96, 0.94)
	_aim_layer.add_child(_aim_reticle)
	add_child(_aim_layer)


func _sync_aim_cursor() -> void:
	if _aim_reticle == null or not is_inside_tree():
		return
	var mpos := get_viewport().get_mouse_position()
	_aim_reticle.position = mpos
	if _aim_shadow != null:
		_aim_shadow.position = mpos + Vector2(0.0, 6.0)


func _clear_aim_ui() -> void:
	if _aim_layer != null and is_instance_valid(_aim_layer):
		_aim_layer.queue_free()
	_aim_layer = null
	_aim_reticle = null
	_aim_shadow = null
