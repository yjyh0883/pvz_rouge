extends Node2D
class_name BossCinematicDirector

## Boss 压迫感攻击演出总控导演 (z=39)：严格低于 TacticalController(41)、Sun(45)、飘字(55) 与 HUD/BossHpBar(CanvasLayer 28)

const OVERLAY_SHADER_PATH := "res://assets/shaders/boss_impact_overlay.gdshader"
const IMPACT_CINEMATIC_COOLDOWN_MS := 1800
const MAX_FLASH_ALPHA := 0.42
const HEAVY_SKILLS: Array[String] = ["crimson_double_slam", "shockwave_stomp", "blitz_charge", "music_box_pulse", "glacial_trail", "bone_sweep", "bone_dash_slash", "bone_shatter"]

static var reduced_motion: bool = false

var last_event: Dictionary = {}
var _copy: BackBufferCopy = null
var _overlay: ColorRect = null
var _mat: ShaderMaterial = null
var _t: float = 0.0
var _vig_cur: float = 0.0
var _vig_target: float = 0.0
var _vig_base: float = 0.0
var _vig_col: Color = Color(0.68, 0.06, 0.08, 1.0)
var _flash_cur: float = 0.0
var _flash_col: Color = Color(1.0, 0.96, 0.86, 1.0)
var _aber_cur: float = 0.0
var _line_cur: float = 0.0
var _focus_uv: Vector2 = Vector2(0.5, 0.5)
var _hitstop_rem: float = 0.0
var _slowmo_rem: float = 0.0
var _slowmo_scale: float = 0.55
var _last_cinema_ms: int = -99999


static func ensure(parent: Node) -> BossCinematicDirector:
	if parent == null or not is_instance_valid(parent): return null
	BossGroundFXLayer.ensure(parent); BossTelegraphLayer.ensure(parent); BossAfterimageFX.ensure(parent); BossEnergyArcLayer.ensure(parent); BossDomainOverlay.ensure(parent)
	var existing := parent.get_node_or_null("BossCinematicDirector") as BossCinematicDirector
	if existing != null: return existing
	var dir := BossCinematicDirector.new()
	dir.name = "BossCinematicDirector"; parent.add_child(dir)
	return dir


func _ready() -> void:
	z_index = 39
	var ov: Dictionary = TacticalSkillHelper.build_bt_overlay(self, OVERLAY_SHADER_PATH)
	_copy = ov.get("copy", null) as BackBufferCopy; _overlay = ov.get("overlay", null) as ColorRect; _mat = ov.get("mat", null) as ShaderMaterial
	set_process(false)


func _exit_tree() -> void:
	FactorComposer.clear_time_scale_factor("boss_impact"); FactorComposer.clear_time_scale_factor("boss_defeat")
	_copy = null; _overlay = null; _mat = null


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(0.05, Engine.time_scale)
	_t += real_dt
	if _hitstop_rem > 0.0:
		_hitstop_rem = maxf(0.0, _hitstop_rem - real_dt)
		if _hitstop_rem <= 0.0:
			if _slowmo_rem > 0.0: FactorComposer.set_time_scale_factor("boss_impact", _slowmo_scale)
			else: FactorComposer.clear_time_scale_factor("boss_impact")
	elif _slowmo_rem > 0.0:
		_slowmo_rem = maxf(0.0, _slowmo_rem - real_dt)
		if _slowmo_rem <= 0.0: FactorComposer.clear_time_scale_factor("boss_impact")
	_vig_target = maxf(_vig_base, _vig_target - real_dt * 1.15)
	_vig_cur = move_toward(_vig_cur, _vig_target, real_dt * 2.8)
	_flash_cur = maxf(0.0, _flash_cur - real_dt * 6.8)
	_aber_cur = maxf(0.0, _aber_cur - real_dt * 22.0)
	_line_cur = maxf(0.0, _line_cur - real_dt * 3.4)
	_sync_overlay()
	if _hitstop_rem <= 0.0 and _slowmo_rem <= 0.0 and _flash_cur <= 0.002 and _aber_cur <= 0.01 and _line_cur <= 0.002 and absf(_vig_cur - _vig_base) <= 0.003 and _vig_base <= 0.003:
		if _copy != null: _copy.visible = false
		if _overlay != null: _overlay.visible = false
		set_process(false)


func _sync_overlay() -> void:
	var active: bool = _vig_cur > 0.003 or _flash_cur > 0.003 or _aber_cur > 0.02 or _line_cur > 0.003
	if _copy != null: _copy.visible = active and _mat != null
	if _overlay != null: _overlay.visible = active
	if _mat != null:
		_mat.set_shader_parameter("vignette_strength", _vig_cur); _mat.set_shader_parameter("vignette_color", _vig_col)
		_mat.set_shader_parameter("flash_strength", minf(MAX_FLASH_ALPHA, _flash_cur)); _mat.set_shader_parameter("flash_color", _flash_col)
		_mat.set_shader_parameter("aberration_px", _aber_cur); _mat.set_shader_parameter("focus_uv", _focus_uv)
		_mat.set_shader_parameter("speedline_strength", _line_cur); _mat.set_shader_parameter("time_sec", _t)
	elif _overlay != null:
		var a: float = clampf(maxf(_vig_cur * 0.28, _flash_cur * 0.65), 0.0, 0.35)
		_overlay.color = Color(_flash_col.r, _flash_col.g, _flash_col.b, a) if _flash_cur > _vig_cur * 0.4 else Color(_vig_col.r, _vig_col.g, _vig_col.b, a)


func _trigger_time_fx(hs_ms: int, hs_scale: float, sm_ms: int, sm_scale: float) -> bool:
	if reduced_motion or (hs_ms <= 0 and sm_ms <= 0): return false
	var now_ms: int = BattleClock.now_ms()
	if now_ms - _last_cinema_ms < IMPACT_CINEMATIC_COOLDOWN_MS: return false
	_last_cinema_ms = now_ms; _hitstop_rem = float(hs_ms) / 1000.0; _slowmo_rem = float(sm_ms) / 1000.0; _slowmo_scale = sm_scale
	if _hitstop_rem > 0.0: FactorComposer.set_time_scale_factor("boss_impact", hs_scale)
	elif _slowmo_rem > 0.0: FactorComposer.set_time_scale_factor("boss_impact", sm_scale)
	set_process(true); return true


func _push_screen_fx(pos: Vector2, vig: float, vig_c: Color, flash: float, flash_c: Color, aber: float, lines: float) -> void:
	var scale_m: float = 0.35 if reduced_motion else 1.0
	_focus_uv = Vector2(clampf(pos.x / 1280.0, 0.08, 0.92), clampf(pos.y / 720.0, 0.08, 0.92))
	_vig_col = vig_c; _vig_target = maxf(_vig_target, vig * scale_m)
	_flash_col = flash_c; _flash_cur = maxf(_flash_cur, minf(MAX_FLASH_ALPHA, flash * scale_m))
	_aber_cur = maxf(_aber_cur, aber * scale_m); _line_cur = maxf(_line_cur, lines * scale_m)
	set_process(true)


static func _cam(node: Node) -> BattleCamera:
	return node.get_tree().get_first_node_in_group("battle_camera") as BattleCamera if (node != null and node.get_tree() != null) else null
static func _motion_mult() -> float: return 0.35 if reduced_motion else 1.0


static func _cfg_of(zb: Node2D, cfg: BossSkillConfig) -> BossSkillConfig:
	if cfg != null: return cfg
	var ctrl: Node = zb.get_node_or_null("BossFsmController") if zb != null else null
	return ctrl.get("config") as BossSkillConfig if ctrl != null else null


static func on_boss_enter(zb: Node2D, cfg: BossSkillConfig) -> void:
	if zb == null or zb.get_parent() == null: return
	cfg = _cfg_of(zb, cfg)
	var dir := ensure(zb.get_parent()); var gfx := BossGroundFXLayer.ensure(zb.get_parent())
	var col: Color = cfg.accent_color if cfg != null else Color(1.0, 0.55, 0.20)
	var cam := _cam(zb)
	if cam != null: cam.shake_heavy(10.5 * _motion_mult(), 0.30, Vector2.DOWN)
	if gfx != null:
		gfx.spawn_shockwave(zb.position + Vector2(0.0, 18.0), col, 130.0, 2, false)
		gfx.spawn_debris(zb.position + Vector2(0.0, 18.0), Color(0.46, 0.32, 0.18), 14, 165.0)
	BossCrackTileService.on_boss_enter(zb)
	if dir != null:
		dir._push_screen_fx(zb.position, 0.32, Color(0.45, 0.08, 0.06), 0.14, col, 1.8, 0.35)
		dir.last_event = {"kind": "enter", "shake": 10.5 * _motion_mult()}
	BossFxChoreographer.on_boss_enter(zb, cfg); Sfx.play("boss_impact_heavy", 0.04, -3.0)


static func on_skill_prepare(zb: Node2D, skill_id: String, cfg: BossSkillConfig, phase: int) -> void:
	if zb == null or zb.get_parent() == null: return
	var dir := ensure(zb.get_parent()); var tel := BossTelegraphLayer.ensure(zb.get_parent())
	var col: Color = BossTelegraphBuilder.skill_color(skill_id, cfg)
	if tel != null: tel.begin_telegraph(zb.get_instance_id(), BossTelegraphBuilder.build_spec(zb, skill_id, col, phase))
	var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null and not zb.has_meta("_base_sprite_scale"): zb.set_meta("_base_sprite_scale", sp.scale)
	BossFxChoreographer.on_skill_prepare(zb, skill_id, cfg, phase); Sfx.play("boss_telegraph_rise", 0.04, -3.0 + float(phase - 1) * 1.2)
	if dir != null: dir._push_screen_fx(zb.position, 0.18 if phase <= 1 else (0.30 if phase == 2 else 0.42), col.darkened(0.45), 0.0, col, 0.0, 0.0)


static func on_skill_prepare_progress(zb: Node2D, progress: float, phase: int) -> void:
	if zb == null or zb.get_parent() == null: return
	var tel := zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
	if tel != null: tel.update_progress(zb.get_instance_id(), progress)
	var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null and zb.has_meta("_base_sprite_scale"):
		var bsc: Vector2 = zb.get_meta("_base_sprite_scale") as Vector2
		var sq: float = sin(clampf(progress, 0.0, 1.0) * PI * 0.5) * (0.06 + float(phase - 1) * 0.02)
		sp.scale = Vector2(bsc.x * (1.0 + sq), bsc.y * (1.0 - sq * 0.85))


static func on_skill_execute(zb: Node2D, skill_id: String, cfg: BossSkillConfig, phase: int, impact_pos: Vector2 = Vector2.INF) -> void:
	if zb == null or zb.get_parent() == null: return
	var dir := ensure(zb.get_parent()); var gfx := BossGroundFXLayer.ensure(zb.get_parent()); var tel := BossTelegraphLayer.ensure(zb.get_parent())
	if tel != null: tel.clear_owner(zb.get_instance_id())
	(zb.get("trait_state") as Dictionary).erase("_boss_telegraph_cells")
	var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null and zb.has_meta("_base_sprite_scale"): sp.scale = zb.get_meta("_base_sprite_scale") as Vector2
	var is_heavy: bool = skill_id in HEAVY_SKILLS
	var pos: Vector2 = zb.position if not impact_pos.is_finite() else impact_pos
	var col: Color = BossTelegraphBuilder.skill_color(skill_id, cfg)
	var shake_v: float = (8.0 if is_heavy else 5.5) if phase <= 1 else ((12.5 if is_heavy else 8.5) if phase == 2 else (17.0 if is_heavy else 12.0))
	var zoom_v: float = (1.03 if is_heavy else 1.0) if phase <= 1 else (1.06 if phase == 2 else 1.10)
	var flash_v: float = (0.16 if is_heavy else 0.08) if phase <= 1 else (0.26 if phase == 2 else 0.38)
	var aber_v: float = 0.0 if phase <= 1 else (3.0 if phase == 2 else 5.5)
	var line_v: float = 0.0 if phase <= 1 else (0.45 if phase == 2 else 0.85)
	var rings: int = 1 if phase <= 1 else (2 if phase == 2 else 3)
	var parts: int = (12 if is_heavy else 8) if phase <= 1 else (18 if phase == 2 else 28)
	var cam := _cam(zb); var hs_ms: int = 0; var sm_ms: int = 0; var did_time: bool = false
	if cam != null:
		cam.shake_heavy(shake_v * _motion_mult(), 0.24 + float(phase - 1) * 0.06, Vector2.LEFT if skill_id == "blitz_charge" else Vector2.DOWN)
		if not reduced_motion and zoom_v > 1.001: cam.punch_zoom(pos, zoom_v, 0.08, 0.24)
	if dir != null:
		if phase == 2 and is_heavy: hs_ms = 45; did_time = dir._trigger_time_fx(45, 0.22, 0, 0.55)
		elif phase >= 3: hs_ms = 65; sm_ms = 140; did_time = dir._trigger_time_fx(65, 0.12, 140, 0.55)
		dir._push_screen_fx(pos, 0.20 + float(phase) * 0.10, col.darkened(0.50), flash_v, col.lightened(0.55), aber_v, line_v)
		dir.last_event = {"kind": "execute", "skill_id": skill_id, "phase": phase, "heavy": is_heavy, "shake": shake_v, "zoom": zoom_v, "flash": flash_v, "aberration": aber_v, "rings": rings, "particles": parts, "hitstop_ms": hs_ms if did_time else 0, "slowmo_ms": sm_ms if did_time else 0}
	if gfx != null:
		var c_style: String = "lane_skid" if skill_id == "blitz_charge" else ("slash" if skill_id in ["bone_sweep", "bone_dash_slash"] else "radial")
		var c_tint: Color = Color(0.32, 0.62, 0.82) if skill_id == "glacial_trail" else Color(0.22, 0.13, 0.07)
		var p_shape: String = "shard" if skill_id == "glacial_trail" else ("bone" if skill_id.begins_with("bone_") else "chunk")
		var sealed_tile := false
		if skill_id in ["shockwave_stomp", "crimson_double_slam", "dual_slam", "ground_quake"]:
			var zb_grid := (zb as ZombieBase)._get_grid_manager() if zb is ZombieBase else null
			sealed_tile = BossCrackTileService.spawn_crack_at_world(zb_grid, pos, BossCrackTileService.SKILL_DURATION)
		if (is_heavy or phase >= 2) and not sealed_tile:
			gfx.spawn_crack(pos + Vector2(-10.0, 20.0), 0.85 + float(phase - 1) * 0.25, c_style, c_tint)
		gfx.spawn_shockwave(pos, col, 108.0 + float(phase - 1) * 32.0, rings, is_heavy or phase >= 2)
		gfx.spawn_debris(pos, col if skill_id in ["glacial_trail", "music_box_pulse"] else Color(0.46, 0.30, 0.18), parts, 175.0 + float(phase) * 28.0, p_shape)
		if skill_id in ["bone_sweep", "bone_dash_slash"]: gfx.spawn_slash_arc(pos + Vector2(18.0, -10.0), col, 104.0, 3 if skill_id == "bone_sweep" else 1)
	if is_heavy or phase >= 2:
		Sfx.play("boss_impact_heavy", 0.05, -2.5 + float(phase - 1) * 1.0); Sfx.play("boss_ground_crack", 0.06, -4.0); Sfx.duck_bgm(-4.5, 0.16, 0.35)
	BossFxChoreographer.on_skill_execute(zb, skill_id, cfg, phase, pos)


static func on_skill_cancel(zb: Node2D, is_parry_break: bool = false) -> void:
	if zb == null or zb.get_parent() == null: return
	var tel := zb.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
	if tel != null: tel.clear_owner(zb.get_instance_id())
	(zb.get("trait_state") as Dictionary).erase("_boss_telegraph_cells")
	var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null and zb.has_meta("_base_sprite_scale"): sp.scale = zb.get_meta("_base_sprite_scale") as Vector2
	if is_parry_break:
		if zb is ZombieBase: BossPhaseShieldHelper.on_boss_interrupted(zb as ZombieBase)
		var dir := ensure(zb.get_parent())
		if dir != null: dir._vig_target = dir._vig_base; dir._trigger_time_fx(48, 0.18, 0, 1.0)
		BossFxChoreographer.on_parry_shatter(zb); on_counter_parry(zb.get_parent(), zb.position, Vector2i(-1, -1), "破势反制!")


static func on_phase_shift(zb: Node2D, phase: int, cfg: BossSkillConfig) -> void:
	if zb == null or zb.get_parent() == null: return
	var dir := ensure(zb.get_parent()); var gfx := BossGroundFXLayer.ensure(zb.get_parent())
	var col: Color = Color(1.0, 0.24, 0.18) if phase >= 3 else (cfg.accent_color if cfg != null else Color(1.0, 0.52, 0.20))
	var cam := _cam(zb); var z_peak: float = 1.10 if phase >= 3 else 1.07
	if cam != null:
		cam.shake_heavy((16.0 if phase >= 3 else 12.0) * _motion_mult(), 0.34, Vector2.UP)
		if not reduced_motion: cam.punch_zoom(zb.position, z_peak, 0.12, 0.30)
	var phase_grid := (zb as ZombieBase)._get_grid_manager() if zb is ZombieBase else null
	if not BossCrackTileService.spawn_crack_at_world(phase_grid, zb.position, BossCrackTileService.DEFAULT_DURATION) and gfx != null:
		gfx.spawn_crack(zb.position + Vector2(-8.0, 34.0), 1.35 if phase >= 3 else 1.1, "radial")
	if gfx != null:
		gfx.spawn_shockwave(zb.position, col, 185.0 if phase >= 3 else 148.0, 3, true)
		gfx.spawn_debris(zb.position, col, 24 if phase >= 3 else 16, 220.0)
	if dir != null:
		dir._vig_base = 0.14 if phase >= 3 else 0.0
		dir._push_screen_fx(zb.position, 0.45 if phase >= 3 else 0.34, col.darkened(0.45), 0.32 if phase >= 3 else 0.22, col.lightened(0.55), 4.5 if phase >= 3 else 2.8, 0.85 if phase >= 3 else 0.5)
		dir.last_event = {"kind": "phase", "phase": phase, "zoom": z_peak}
	BossFxChoreographer.on_phase_shift(zb, phase, cfg); Sfx.play("boss_phase_roar", 0.04, -1.0); Sfx.duck_bgm(-5.0, 0.20, 0.40)


static func on_boss_defeat(zb: Node2D, cfg: BossSkillConfig = null) -> Node:
	return BossFxChoreographer.on_boss_defeat(zb, _cfg_of(zb, cfg))


static func on_plant_hit(zb: Node2D, plant: Node2D, killed: bool, accent: Color = Color(1.0, 0.38, 0.24)) -> void:
	if plant == null or not is_instance_valid(plant): return
	var parent: Node = zb.get_parent() if (zb != null and zb.get_parent() != null) else plant.get_parent()
	if parent == null: return
	var gfx := BossGroundFXLayer.ensure(parent); var dir := ensure(parent)
	if gfx != null:
		gfx.spawn_debris(plant.position, accent, 6, 130.0, "star")
		if killed: gfx.spawn_debris(plant.position, Color(0.38, 0.82, 0.28), 12, 195.0, "leaf")
	if killed:
		var cam := _cam(parent)
		if cam != null: cam.shake_heavy(5.5 * _motion_mult(), 0.16)
		if dir != null: dir._push_screen_fx(plant.position, 0.24, Color(0.75, 0.06, 0.06), 0.08, Color(1.0, 0.35, 0.25), 0.0, 0.0)
		Sfx.play("boss_penalty_sting", 0.04, -2.5)


static func on_counter_parry(parent: Node, world_pos: Vector2, cell: Vector2i = Vector2i(-1, -1), label: String = "反制成功!") -> void:
	if parent == null or not is_instance_valid(parent): return
	var dir := ensure(parent); var gfx := BossGroundFXLayer.ensure(parent); var tel := BossTelegraphLayer.ensure(parent)
	if tel != null and cell.x >= 0 and cell.y >= 0: tel.clear_cell(cell)
	if gfx != null:
		gfx.spawn_shockwave(world_pos, Color(0.45, 0.96, 1.0), 86.0, 2, true)
		gfx.spawn_debris(world_pos, Color(1.0, 0.88, 0.34), 12, 200.0, "star")
	var cam := _cam(parent)
	if cam != null: cam.shake_heavy(4.5 * _motion_mult(), 0.14)
	if dir != null:
		dir._push_screen_fx(world_pos, 0.0, Color.WHITE, 0.12, Color(0.78, 0.96, 1.0), 0.0, 0.0)
		dir.last_event = {"kind": "parry", "label": label, "cell": cell}
	Sfx.play("boss_parry_clang", 0.04, -1.0)


static func on_failure_penalty(parent: Node, kind: String, row: int = -1, world_pos: Vector2 = Vector2(640.0, 360.0)) -> void:
	if parent == null or not is_instance_valid(parent): return
	var dir := ensure(parent); var gfx := BossGroundFXLayer.ensure(parent); var cam := _cam(parent)
	if kind == "mower":
		if gfx != null and row >= 0: gfx.spawn_lane_alert(row, Color(1.0, 0.42, 0.14))
		if cam != null: cam.shake_heavy(8.5 * _motion_mult(), 0.24, Vector2.RIGHT)
		if dir != null:
			dir._push_screen_fx(world_pos, 0.26, Color(0.90, 0.24, 0.08), 0.10, Color(1.0, 0.65, 0.24), 0.0, 0.25)
			dir.last_event = {"kind": "penalty", "penalty_kind": "mower", "row": row}
	elif kind == "breach":
		if cam != null: cam.shake_heavy(14.0 * _motion_mult(), 0.34)
		if dir != null:
			dir._push_screen_fx(world_pos, 0.55, Color(0.82, 0.04, 0.06), 0.24, Color(1.0, 0.22, 0.18), 4.5, 0.65)
			dir.last_event = {"kind": "penalty", "penalty_kind": "breach"}
		Sfx.play("boss_penalty_sting", 0.02, 0.0); Sfx.duck_bgm(-5.5, 0.22, 0.40)
