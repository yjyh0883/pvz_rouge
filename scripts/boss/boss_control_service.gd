extends RefCounted
class_name BossControlService

## 主线 4 位移动 Boss 控制专精、强控升级、统一霸体、12s 韧性挣脱、阶段解控、6s 冻裂与僵持提示
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立编译边界。

const MAINLINE_MOVING_IDS: Array[String] = ["pansidong_queen", "baiguling_banner", "baiguling_lord", "red_eye_tyrant"]
const RESILIENCE_THRESHOLD_SEC: float = 12.0
const RESILIENCE_WARN_SEC: float = 9.6
const RESILIENCE_UNSTOPPABLE_SEC: float = 1.5
const PHASE_UNSTOPPABLE_SEC: float = 2.0
const RESILIENCE_DECAY_DELAY_SEC: float = 3.0
const RESILIENCE_DECAY_RATE: float = 2.0
const FRACTURE_ACC_SEC: float = 6.0
const FRACTURE_ICD_SEC: float = 5.0
const STALEMATE_SEC: float = 90.0
const FROST_FRACTURE_DMG_TYPE: String = "frost_fracture"


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func is_travel_boss(zb: Node) -> bool:
	if zb != null and is_instance_valid(zb) and bool(zb.get_meta("_travel_boss", false)):
		return true
	var rd: Node = _rd()
	if rd == null:
		return false
	if TravelRunService.is_active(rd):
		return true
	var wm_v: Variant = rd.get("next_wave_mod")
	return (wm_v is Dictionary) and bool((wm_v as Dictionary).get("travel_mode", false))


static func is_mainline_control_boss(zb: Node) -> bool:
	if not (zb is ZombieBase) or not is_instance_valid(zb):
		return false
	var z: ZombieBase = zb as ZombieBase
	return z.is_boss and z.zombie_data != null and (z.zombie_data.zombie_id in MAINLINE_MOVING_IDS) and not is_travel_boss(z)


static func is_non_farm_summon(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	return bool(zb.get_meta("boss_summon_no_farm", false)) or zb.has_meta("boss_summon_owner") or zb.has_meta("phase_escort_owner")


static func get_control_mastery(run_data: Node = null) -> Dictionary:
	return BossControlFx.compute_control_mastery(_rd(run_data))


static func get_stun_tier(source: String) -> int:
	if source in ["ice_shroom", "boss_heavy_freeze"]:
		return 3
	if source == "kernel_butter":
		return 2
	return 1


static func is_unstoppable(zb: ZombieBase) -> bool:
	return zb != null and float(zb.trait_state.get("_boss_unstoppable_t", 0.0)) > 0.0


static func is_excluded_mechanic_state(zb: ZombieBase) -> bool:
	if zb == null:
		return false
	if BossMowerGuard.is_recovering(zb) or float(zb.trait_state.get("_patrol_stagger_t", 0.0)) > 0.0:
		return true
	if str(zb.trait_state.get("lord_pose", "")) in ["stance_break", "armor_break"]:
		return true
	if str(zb.trait_state.get("tyrant_pose", "")) in ["stance_break", "armor_break"]:
		return true
	return false


static func apply_boss_stun(zb: ZombieBase, duration: float, source: String) -> bool:
	if zb == null or not is_instance_valid(zb) or not zb.is_active or duration <= 0.0:
		return false
	var st: Dictionary = zb.trait_state
	if source in ["phase_break", "mower"]:
		if source == "phase_break":
			clear_phase_unstoppable(zb)
		st["_boss_stun_is_player"] = false; st["_boss_stun_tier"] = 0
		zb.is_stunned = true; zb.set_meta("stun_source", source)
		zb.stun_timer = maxf(zb.stun_timer, duration)
		ZombieCCVisuals.sync_stun_visual(zb)
		return true
	if is_unstoppable(zb):
		return false
	var tier: int = get_stun_tier(source)
	var m: Dictionary = get_control_mastery()
	var eff_dur: float = ZombieCCResistanceService.resolve_boss_stun_duration(zb, duration, source, float(m["dur_mult"]))
	var imm_sec: float = float(m["imm_sec"])

	if zb.is_stunned:
		if not bool(st.get("_boss_stun_is_player", false)):
			return false
		var cur_tier: int = int(st.get("_boss_stun_tier", 1))
		if tier <= cur_tier:
			return false
		var new_rem: float = maxf(zb.stun_timer, eff_dur)
		zb.stun_timer = new_rem; zb.stun_immune_timer = new_rem + imm_sec
		zb.set_meta("stun_source", source); st["_boss_stun_tier"] = tier
		ZombieControlHelper.stamp_global_stun_lock(zb, new_rem)
		ZombieCCVisuals.sync_stun_visual(zb)
		if tier >= 3:
			interrupt_remote_cast(zb)
		return true

	if zb.stun_immune_timer > 0.0 and not (tier >= 3 and bool(m["ice_pierce"])):
		return false
	if ZombieControlHelper.try_consume_cc_shield(zb):
		return false
	zb.is_stunned = true; zb.set_meta("stun_source", source)
	zb.stun_timer = eff_dur; zb.stun_immune_timer = eff_dur + imm_sec
	st["_boss_stun_tier"] = tier; st["_boss_stun_is_player"] = true; st["_boss_free_t"] = 0.0
	ZombieControlHelper.stamp_global_stun_lock(zb, eff_dur)
	ZombieCCVisuals.sync_stun_visual(zb)
	(load("res://scripts/zombies/zombie_acrobat_traits.gd") as Script).call("on_stun", zb, source)
	BuildCombatEngine.wave_cc_procs += 1
	BossPatrolInterruptHelper.on_stunned(zb)
	if tier >= 3:
		interrupt_remote_cast(zb)
	if not ZombieCCVisuals.is_ice_source(source):
		Sfx.play("butter_stun", 0.08, -3.0)
	elif source != "ice_shroom":
		Sfx.play("ice_freeze", 0.08, -6.0)
	return true


static func on_phase_break(zb: ZombieBase, src: String, stage: int) -> void:
	if not is_mainline_control_boss(zb):
		return
	var zid: String = zb.zombie_data.zombie_id
	if zid == "pansidong_queen":
		if src != "fsm_phase": return
	elif src != "phase_shield":
		return
	var st: Dictionary = zb.trait_state
	var done: Array = st.get("_phase_breaks_done", []) as Array
	if stage in done:
		return
	done.append(stage); st["_phase_breaks_done"] = done
	_clear_player_stun(zb)
	st["_boss_resilience_acc"] = 0.0; st.erase("_boss_resilience_warned"); st["_boss_free_t"] = 0.0
	_grant_unstoppable(zb, PHASE_UNSTOPPABLE_SEC, "phase")


static func _clear_cc_immune_windows(zb: ZombieBase) -> void:
	if zb == null:
		return
	zb.stun_immune_timer = 0.0
	zb.remove_meta("global_stun_lock_until_ms")


static func _sync_unstoppable_state(zb: ZombieBase) -> void:
	var st: Dictionary = zb.trait_state
	var res_t: float = maxf(0.0, float(st.get("_boss_unstop_resilience_t", 0.0)))
	var ph_t: float = maxf(0.0, float(st.get("_boss_unstop_phase_t", 0.0)))
	var eff_t: float = maxf(res_t, ph_t)
	st["_boss_unstoppable_t"] = eff_t
	if eff_t <= 0.0:
		st.erase("_boss_unstoppable_kind")
	elif res_t >= ph_t:
		st["_boss_unstoppable_kind"] = "resilience"
	else:
		st["_boss_unstoppable_kind"] = "phase"


static func clear_phase_unstoppable(zb: ZombieBase) -> void:
	if zb == null:
		return
	var st: Dictionary = zb.trait_state
	var had_phase: bool = float(st.get("_boss_unstop_phase_t", 0.0)) > 0.0 or str(st.get("_boss_unstoppable_kind", "")) == "phase"
	if not had_phase:
		return
	st["_boss_unstop_phase_t"] = 0.0
	_sync_unstoppable_state(zb)
	var rem_t: float = float(st.get("_boss_unstoppable_t", 0.0))
	if rem_t > 0.0:
		zb.stun_immune_timer = rem_t
	else:
		_clear_cc_immune_windows(zb)
	BossControlFx.sync_unstoppable_visual(zb)


static func _clear_player_stun(zb: ZombieBase) -> void:
	zb.is_stunned = false; zb.stun_timer = 0.0; zb.remove_meta("stun_source")
	zb.trait_state["_boss_stun_is_player"] = false; zb.trait_state["_boss_stun_tier"] = 0
	_clear_cc_immune_windows(zb)
	ZombieCCVisuals.sync_stun_visual(zb)


static func _grant_unstoppable(zb: ZombieBase, dur: float, kind: String) -> void:
	var st: Dictionary = zb.trait_state
	_clear_cc_immune_windows(zb)
	if kind == "resilience":
		st["_boss_unstop_resilience_t"] = maxf(float(st.get("_boss_unstop_resilience_t", 0.0)), dur)
	else:
		st["_boss_unstop_phase_t"] = maxf(float(st.get("_boss_unstop_phase_t", 0.0)), dur)
	_sync_unstoppable_state(zb)
	zb.stun_immune_timer = float(st.get("_boss_unstoppable_t", 0.0))
	BossControlFx.sync_unstoppable_visual(zb)
	BossControlFx.on_break_flourish(zb, kind)


static func interrupt_remote_cast(zb: ZombieBase) -> bool:
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController if zb != null else null
	if ctrl == null or ctrl.get_state_id() != "skill_cast" or ctrl.get_sub_state_id() != "prepare":
		return false
	zb.speed_factors.clear_factor("boss_cast")
	zb.tint_comp.clear_factor("boss_charge", zb.anim_sprite)
	BossCinematicDirector.on_skill_cancel(zb, false)
	ZombieQueenVisuals.finish(zb); ZombieMarshalVisuals.finish(zb)
	var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(zb)
	if bone != null: bone.clear_mark()
	if is_instance_valid(ctrl._visual_fx): ctrl._visual_fx.set_charging(false)
	var base_cd: float = ctrl.config.skill_cooldown if ctrl.config != null else 6.5
	ctrl.fsm.request_state("advance", {"cd": base_cd * 0.45})
	ctrl.fsm.advance(0.0)
	BossControlFx.spawn_cast_interrupt_fx(zb)
	return true


static func tick_boss_control(zb: ZombieBase, delta: float) -> void:
	if not is_mainline_control_boss(zb) or not zb.is_active:
		return
	var st: Dictionary = zb.trait_state
	var was_unstop: bool = is_unstoppable(zb)
	var res_t: float = maxf(0.0, float(st.get("_boss_unstop_resilience_t", 0.0)) - delta)
	var ph_t: float = maxf(0.0, float(st.get("_boss_unstop_phase_t", 0.0)) - delta)
	st["_boss_unstop_resilience_t"] = res_t
	st["_boss_unstop_phase_t"] = ph_t
	if res_t <= 0.0 and ph_t <= 0.0 and float(st.get("_boss_unstoppable_t", 0.0)) > 0.0:
		st["_boss_unstoppable_t"] = maxf(0.0, float(st.get("_boss_unstoppable_t", 0.0)) - delta)
		if float(st["_boss_unstoppable_t"]) <= 0.0: st.erase("_boss_unstoppable_kind")
	else:
		_sync_unstoppable_state(zb)
	if was_unstop and not is_unstoppable(zb):
		BossControlFx.sync_unstoppable_visual(zb)
	var f_cd: float = float(st.get("_boss_fracture_cd", 0.0))
	if f_cd > 0.0:
		st["_boss_fracture_cd"] = maxf(0.0, f_cd - delta)
	var excluded: bool = is_excluded_mechanic_state(zb)
	var player_cc: bool = zb.is_stunned and bool(st.get("_boss_stun_is_player", false)) and not excluded
	if player_cc:
		st["_boss_free_t"] = 0.0
		var m: Dictionary = get_control_mastery()
		var f_pct: float = float(m["fracture_pct"])
		st["_boss_resilience_acc"] = float(st.get("_boss_resilience_acc", 0.0)) + delta
		if f_pct > 0.0:
			st["_boss_fracture_acc"] = float(st.get("_boss_fracture_acc", 0.0)) + delta
			if float(st["_boss_fracture_acc"]) >= FRACTURE_ACC_SEC and float(st.get("_boss_fracture_cd", 0.0)) <= 0.0:
				st["_boss_fracture_acc"] = float(st["_boss_fracture_acc"]) - FRACTURE_ACC_SEC
				st["_boss_fracture_cd"] = FRACTURE_ICD_SEC
				var dmg: float = ZombieAffix.get_effective_max_total_hp(zb) * f_pct
				zb.take_damage(dmg, FROST_FRACTURE_DMG_TYPE, false)
				if is_instance_valid(zb) and zb.is_active: BossControlFx.spawn_fracture_fx(zb, dmg)
		if not is_instance_valid(zb) or not zb.is_active:
			return
		var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
		if ctrl != null: ctrl._update_phase()
		if float(st.get("_boss_resilience_acc", 0.0)) >= RESILIENCE_THRESHOLD_SEC and not is_unstoppable(zb):
			st["_boss_resilience_acc"] = 0.0; st.erase("_boss_resilience_warned")
			_clear_player_stun(zb); _grant_unstoppable(zb, RESILIENCE_UNSTOPPABLE_SEC, "resilience")
		elif float(st.get("_boss_resilience_acc", 0.0)) >= RESILIENCE_WARN_SEC and not bool(st.get("_boss_resilience_warned", false)):
			st["_boss_resilience_warned"] = true; BossControlFx.spawn_resilience_warn_fx(zb)
	elif not is_unstoppable(zb) and not excluded:
		var free_t: float = float(st.get("_boss_free_t", 0.0)) + delta
		st["_boss_free_t"] = free_t
		if free_t >= RESILIENCE_DECAY_DELAY_SEC and float(st.get("_boss_resilience_acc", 0.0)) > 0.0:
			var next_r: float = maxf(0.0, float(st["_boss_resilience_acc"]) - RESILIENCE_DECAY_RATE * delta)
			st["_boss_resilience_acc"] = next_r
			if next_r < RESILIENCE_WARN_SEC: st.erase("_boss_resilience_warned")


static func tick_stalemate(zb: ZombieBase, delta: float) -> void:
	if is_mainline_control_boss(zb): BossControlFx.tick_stalemate(zb, delta)


static func tick_fsm_frame(ctrl: BossFsmController, zb: ZombieBase, delta: float) -> float:
	if not is_mainline_control_boss(zb):
		return delta
	tick_boss_control(zb, delta)
	tick_stalemate(zb, delta)
	if not is_instance_valid(zb) or not zb.is_active or not zb.is_stunned:
		return delta
	var sid: String = ctrl.get_state_id()
	if sid == "skill_cast" and ctrl.get_sub_state_id() == "prepare":
		return 0.0
	if sid == "advance":
		return 0.0 if int(zb.trait_state.get("_boss_stun_tier", 1)) >= 3 else (delta * 0.20)
	return delta
