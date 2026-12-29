extends Node
class_name BossFsmController

## 真·Boss 分层状态机控制器（挂载到 ZombieBase.is_boss 实例下）
## 顶层状态: enter -> advance <-> skill_cast(复合子状态机: prepare -> execute -> recover) -> defeated

var boss: ZombieBase = null
var config: BossSkillConfig = null
var fsm: BossStateMachine = BossStateMachine.new()
var phase: int = 1
var skills_cast_count: int = 0
var _skill_cursor: int = 0
var _forced_skill_id: String = ""
var _last_skill_id: String = ""
var _last_skill_ms: int = -1
var _max_total_hp: float = 100.0
var _hp_locked: bool = false
var _skill_composite: BossCompositeState = null
var _visual_fx: BossVisualFX = null
var _hp_bar: BossHpBar = null


class _EnterState extends BossState:
	var _t: float = 0.0
	func _init() -> void: state_id = "enter"
	func enter(_ctx: Dictionary = {}) -> void:
		_t = 0.55; var zb := boss as ZombieBase
		if zb != null:
			zb.speed_factors.set_factor("boss_enter", 0.35)
			if zb.get_parent() != null:
				BossCinematicDirector.on_boss_enter(zb, null)
	func exit() -> void:
		if boss is ZombieBase: (boss as ZombieBase).speed_factors.clear_factor("boss_enter")
	func update(delta: float) -> void:
		_t -= delta
		if _t <= 0.0: machine.request_state("advance")

class _AdvanceState extends BossState:
	var _ctrl: BossFsmController
	var _cd: float = 4.0
	func _init(p_ctrl: BossFsmController) -> void: state_id = "advance"; _ctrl = p_ctrl
	func enter(ctx: Dictionary = {}) -> void:
		var base_cd := _ctrl.config.skill_cooldown if _ctrl.config != null else 6.5
		_cd = float(ctx.get("cd", base_cd * (0.78 if _ctrl.phase >= 3 else (0.90 if _ctrl.phase == 2 else 1.0)))) * (1.35 if BossPatrolHelper.is_strong_push(boss as ZombieBase) else 1.0)
	func update(delta: float) -> void:
		if BossMowerGuard.is_recovering(boss as ZombieBase) or BossPatrolHelper.is_busy(boss as ZombieBase) or ZombieBoneLord.is_lord(boss as ZombieBase) or ZombieRedEyeTyrant.is_tyrant(boss as ZombieBase) or ZombossBattleController.is_zomboss(boss as ZombieBase) or EarlyBossCombat.is_sample(boss as ZombieBase): return
		_cd -= delta
		if _cd <= 0.0: machine.request_state("skill_cast", {"skill_id": _ctrl._consume_next_skill()})

class _PrepareSubState extends BossState:
	var _ctrl: BossFsmController
	var _t: float = 0.75
	var _skill_id: String = ""
	func _init(p_ctrl: BossFsmController) -> void: state_id = "prepare"; _ctrl = p_ctrl
	func enter(ctx: Dictionary = {}) -> void:
		_skill_id = BoneMarshalBattle.normalize_skill(boss as ZombieBase, str(ctx.get("skill_id", "shockwave_stomp")))
		_t = _ctrl.config.prepare_duration if _ctrl.config != null else 0.75
		if boss is ZombieBase:
			var zb := boss as ZombieBase
			zb.speed_factors.set_factor("boss_cast", 0.0)
			ZombieQueenVisuals.prepare(zb, _skill_id);ZombieMarshalVisuals.prepare(zb, _skill_id)
			var bone := BoneMarshalBattle.get_for(zb)
			if bone != null: bone.prepare(_skill_id)
			zb.tint_comp.set_factor("boss_charge", Color(1.28, 0.92, 0.65, 1.0), zb.anim_sprite);BossCinematicDirector.on_skill_prepare(zb, _skill_id, _ctrl.config, _ctrl.phase)
		if is_instance_valid(_ctrl._visual_fx): _ctrl._visual_fx.set_charging(true)
		Sfx.play("boss_charge", 0.04, -2.0)
	func update(delta: float) -> void:
		_t -= delta
		var progress := 1.0 - _t / maxf(0.01, _ctrl.config.prepare_duration if _ctrl.config != null else 0.75)
		ZombieQueenVisuals.prepare_progress(boss as ZombieBase, progress);ZombieMarshalVisuals.prepare_progress(boss as ZombieBase, progress);BossCinematicDirector.on_skill_prepare_progress(boss as ZombieBase, progress, _ctrl.phase)
		if _t <= 0.0: machine.request_state("execute", {"skill_id": _skill_id})

class _ExecuteSubState extends BossState:
	var _ctrl: BossFsmController
	func _init(p_ctrl: BossFsmController) -> void: state_id = "execute"; _ctrl = p_ctrl
	func enter(ctx: Dictionary = {}) -> void:
		var sid := str(ctx.get("skill_id", "shockwave_stomp"))
		_ctrl.skills_cast_count += 1; _ctrl._last_skill_id = sid; _ctrl._last_skill_ms = BattleClock.now_ms()
		BossSkillExecutor.execute_skill(_ctrl, sid, boss as ZombieBase, _ctrl.config, _ctrl.phase);BossCinematicDirector.on_skill_execute(boss as ZombieBase, sid, _ctrl.config, _ctrl.phase)
		if is_instance_valid(_ctrl._visual_fx): _ctrl._visual_fx.set_charging(false); _ctrl._visual_fx.on_skill_cast(sid)
		machine.request_state("recover")

class _RecoverSubState extends BossState:
	var _ctrl: BossFsmController
	var _t: float = 0.65
	func _init(p_ctrl: BossFsmController) -> void: state_id = "recover"; _ctrl = p_ctrl
	func enter(_ctx: Dictionary = {}) -> void:
		_t = _ctrl.config.recover_duration if _ctrl.config != null else 0.65
		if boss is ZombieBase: (boss as ZombieBase).tint_comp.clear_factor("boss_charge", (boss as ZombieBase).anim_sprite)
	func exit() -> void:
		if boss is ZombieBase:
			var zb := boss as ZombieBase
			zb.speed_factors.clear_factor("boss_cast"); zb.tint_comp.clear_factor("boss_charge", zb.anim_sprite);BossCinematicDirector.on_skill_cancel(zb, false)
			ZombieQueenVisuals.finish(zb);ZombieMarshalVisuals.finish(zb)
			var bone := BoneMarshalBattle.get_for(zb)
			if bone != null: bone.clear_mark()
		if is_instance_valid(_ctrl._visual_fx): _ctrl._visual_fx.set_charging(false)
	func update(delta: float) -> void:
		_t -= delta
		var progress := 1.0 - _t / maxf(0.01, _ctrl.config.recover_duration if _ctrl.config != null else 0.65)
		ZombieQueenVisuals.recover_progress(boss as ZombieBase, progress);ZombieMarshalVisuals.recover_progress(boss as ZombieBase, progress)
		if _t <= 0.0 and _ctrl != null: _ctrl.fsm.request_state("advance")

class _DefeatedState extends BossState:
	func _init() -> void: state_id = "defeated"
	func enter(_ctx: Dictionary = {}) -> void:
		if boss != null and boss.has_meta("_boss_escaping"): return
		if not ZombossBattleController.is_zomboss(boss): Sfx.play("boss_explosion", 0.02, -1.0)
		if boss is ZombieBase:
			var zb := boss as ZombieBase
			zb.speed_factors.clear_factor("boss_cast"); zb.tint_comp.clear_factor("boss_charge", zb.anim_sprite);BossCinematicDirector.on_skill_cancel(zb, false)
			if not ZombossBattleController.is_zomboss(zb): BossCinematicDirector.on_boss_defeat(zb, null)
			ZombieQueenVisuals.finish(zb);ZombieMarshalVisuals.finish(zb)
			var bone := BoneMarshalBattle.get_for(zb)
			if bone != null: bone.clear_all()


func _ready() -> void:
	name = "BossFsmController"
	if config == null:
		config = BossSkillConfig.new()
	if not EventBus.zombie_died.is_connected(_on_zombie_died):
		EventBus.zombie_died.connect(_on_zombie_died)
	if boss != null:
		_initialize_fsm()


func _exit_tree() -> void:
	if EventBus.zombie_died.is_connected(_on_zombie_died):
		EventBus.zombie_died.disconnect(_on_zombie_died)
	fsm.dispose()
	if is_instance_valid(_visual_fx) and _visual_fx.get_parent() == null:
		_visual_fx.free()
	_visual_fx = null; _hp_bar = null; boss = null


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig = null) -> void:
	boss = p_boss
	if p_cfg != null:
		config = p_cfg
	elif config == null:
		config = BossSkillConfig.new()
	if is_inside_tree():
		_initialize_fsm()


func sync_max_total_hp() -> void:
	if boss == null or _hp_locked:
		return
	_max_total_hp = maxf(1.0, maxf(ZombieAffix.get_effective_max_total_hp(boss), boss.current_health + boss.current_armor_health))


func _initialize_fsm() -> void:
	if boss == null or fsm.is_running:
		return
	_hp_locked = false
	_max_total_hp = 1.0
	_last_skill_id = ""
	_last_skill_ms = -1
	sync_max_total_hp()
	BossSignatureSkills.apply_boss_body_upgrade(boss, config);BoneMarshalBattle.ensure(boss)
	_visual_fx = BossVisualFX.attach_to_boss(boss, config, true)
	_hp_bar = BossHpBar.attach_to_boss(self, boss, config)
	if _hp_bar != null:
		_hp_bar.sync_state(phase, _max_total_hp)

	fsm.register_state(_EnterState.new())
	fsm.register_state(_AdvanceState.new(self))
	_skill_composite = BossCompositeState.new()
	_skill_composite.state_id = "skill_cast"
	_skill_composite.initial_sub_id = "prepare"
	_skill_composite.child_machine.register_state(_PrepareSubState.new(self))
	_skill_composite.child_machine.register_state(_ExecuteSubState.new(self))
	_skill_composite.child_machine.register_state(_RecoverSubState.new(self))
	fsm.register_state(_skill_composite)
	fsm.register_state(_DefeatedState.new())
	fsm.initialize(boss)
	fsm.start("enter")


func _process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss):
		fsm.stop()
		set_process(false)
		return
	if not boss.is_active:
		if not boss.has_meta("_boss_escaping") and get_state_id() != "defeated": fsm.request_state("defeated"); fsm.advance(0.0)
		if _hp_bar != null and is_instance_valid(_hp_bar): _hp_bar.begin_exit(boss.has_meta(BossEscapeService.META_ESCAPING))
		set_process(false); return
	if BossEscapeService.tick_boss_timer(boss, delta): return
	BossPhaseShieldHelper.tick(boss, delta); _update_phase(); BossCrackTileService.tick_boss_entry(boss)
	if _hp_bar != null and is_instance_valid(_hp_bar): _hp_bar.sync_state(phase, _max_total_hp)
	fsm.advance(BossControlService.tick_fsm_frame(self, boss, delta))


func _update_phase() -> void:
	if boss == null or config == null:
		return
	var cur_total := boss.current_health + boss.current_armor_health
	if not _hp_locked and cur_total < _max_total_hp - 0.01:
		_hp_locked = true
	elif not _hp_locked and cur_total > _max_total_hp:
		_max_total_hp = cur_total
	var ratio := clampf(cur_total / maxf(1.0, _max_total_hp), 0.0, 1.0)
	var target_phase := 3 if ratio <= config.phase3_hp_ratio else (2 if ratio <= config.phase2_hp_ratio else 1)
	if target_phase <= phase:
		return
	phase = target_phase
	var mult := config.phase3_speed_mult if phase >= 3 else config.phase2_speed_mult
	if phase >= 3 and boss.zombie_data != null and boss.zombie_data.zombie_id == "baiguling_banner" and not BossControlService.is_travel_boss(boss): mult = minf(mult, 1.25)
	boss.speed_factors.set_factor("boss_phase", mult); BossControlService.on_phase_break(boss, "fsm_phase", phase)
	var p_col := config.phase3_color if phase >= 3 else config.phase2_color
	boss.tint_comp.set_factor("boss_phase", p_col, boss.anim_sprite)
	if _visual_fx != null and is_instance_valid(_visual_fx):
		_visual_fx.sync_phase(phase)
	Sfx.play("boss_hydraulic", 0.04, -1.0)
	if boss.get_parent() != null:
		BossCinematicDirector.on_phase_shift(boss, phase, config)
	# 转阶段立刻刷新一次攻击节奏：强制下一技能（F21 末两波错峰护栏防召唤与强位移并发）
	if get_state_id() == "advance" and not ZombieBoneLord.is_lord(boss) and not ZombieRedEyeTyrant.is_tyrant(boss) and not ZombossBattleController.is_zomboss(boss) and not EarlyBossCombat.is_sample(boss):
		var peek_sid := _forced_skill_id if _forced_skill_id != "" else BossSkillExecutor.pick_next_skill(_skill_cursor, config)
		var elapsed := (BattleClock.now_ms() - _last_skill_ms) if _last_skill_ms >= 0 else BossSkillExecutor.FINAL_WAVE_COMBO_LOCK_MS
		if not BossSkillExecutor.is_skill_blocked_by_final_wave_guard(peek_sid, _last_skill_id, elapsed, _is_in_final_two_waves()):
			fsm.request_state("skill_cast", {"skill_id": _consume_next_skill()})


func _is_in_final_two_waves() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	var rd := tree.root.get_node_or_null("RunData")
	var max_f := TowerActConfig.TOTAL_ACTS * TowerActConfig.LAYERS_PER_ACT
	if rd == null or int(rd.get("current_act")) != 3 or int(rd.get("current_wave")) != max_f or (rd.get("current_map") as Dictionary).is_empty():
		return false
	var gm := tree.get_first_node_in_group("game_manager")
	var wd: Node = gm.get("wave_director") as Node if gm != null else null
	if wd == null:
		return false
	var tot := int(wd.get("total_waves"))
	var idx := int(wd.get("sub_index"))
	return tot >= 2 and idx >= tot - 2


func _consume_next_skill() -> String:
	if _forced_skill_id != "":
		var out := _forced_skill_id
		_forced_skill_id = ""
		return out
	var bone := BoneMarshalBattle.get_for(boss)
	if bone != null:
		for i in range(BoneMarshalBattle.SKILLS.size()):
			var candid := str(BoneMarshalBattle.SKILLS[_skill_cursor % BoneMarshalBattle.SKILLS.size()]);_skill_cursor += 1
			if bone.eligible(candid,phase): return candid
		return "bone_barricade"
	var sid := BossSkillExecutor.pick_next_skill(_skill_cursor, config)
	_skill_cursor += 1
	return sid


func force_next_skill(skill_id: String) -> void:
	_forced_skill_id = skill_id


func _on_zombie_died(dead_z: Node) -> void:
	BossPhaseShieldHelper.on_zombie_died(dead_z, boss)
	if dead_z == boss and fsm.is_running:
		fsm.request_state("defeated")
		fsm.advance(0.0)
		if _hp_bar != null and is_instance_valid(_hp_bar): _hp_bar.begin_exit(false)


func get_phase() -> int:
	return phase


func get_state_id() -> String:
	return fsm.get_current_id()


func get_sub_state_id() -> String:
	if _skill_composite != null and get_state_id() == "skill_cast":
		return _skill_composite.child_machine.get_current_id()
	return ""


func get_skills_cast_count() -> int:
	return skills_cast_count


static func attach_to_boss(zb: ZombieBase, theme: ThemeData = null, cfg: BossSkillConfig = null) -> BossFsmController:
	if zb == null or not is_instance_valid(zb):
		return null
	var existing := zb.get_node_or_null("BossFsmController") as BossFsmController
	if existing != null:
		return existing
	var ctrl := BossFsmController.new()
	ctrl.setup(zb, cfg if cfg != null else BossSkillConfig.build_for_theme(theme))
	zb.add_child(ctrl)
	return ctrl
