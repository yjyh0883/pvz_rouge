extends RefCounted
class_name BossPatrolInterruptHelper

## Boss 徘徊蓄力打断、动作优先级、破甲/35%锁路、2x反应补偿与地裂上限（零 Autoload 静态引用）

const STAGGER_DEFAULT_SEC: float = 1.0
const MIN_REAL_PREP_SEC: float = 0.90
const MIN_PUSHBACK_PX: float = 25.0
const CRACK_DEDUP_MS: int = 2500
const TYRANT_STOMP_CRACK_SEC: float = 9.0


static func get_effective_prep_sec(base_sec: float) -> float:
	if Engine.time_scale > 1.25:
		return maxf(base_sec, MIN_REAL_PREP_SEC * minf(2.5, Engine.time_scale))
	return base_sec


static func is_in_prep(zb: ZombieBase) -> bool:
	if zb == null: return false
	return str(zb.trait_state.get("_boss_swap_phase", "")) == "prep" or str(zb.trait_state.get("_boss_retreat_phase", "")) == "prep"


static func is_airborne(zb: ZombieBase) -> bool:
	if zb == null: return false
	return str(zb.trait_state.get("_boss_swap_phase", "")) == "transit" or str(zb.trait_state.get("_boss_retreat_phase", "")) == "air"


static func is_lord_locked(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == "baiguling_lord" and zb.armor_broken


static func is_tyrant_locked(zb: ZombieBase) -> bool:
	if zb == null or zb.zombie_data == null or zb.zombie_data.zombie_id != "red_eye_tyrant": return false
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	var max_ehp: float = maxf(ZombieAffix.get_effective_max_total_hp(zb), ctrl._max_total_hp if ctrl != null else 0.0)
	if max_ehp <= 1.0: return false
	var cur_ehp: float = maxf(0.0, zb.current_health) + maxf(0.0, zb.current_armor_health)
	return (cur_ehp / max_ehp) <= 0.35


static func can_start_maneuver(zb: ZombieBase) -> bool:
	if zb == null or not is_instance_valid(zb) or not zb.is_active: return false
	if zb.has_meta("_boss_escaping") or BossMowerGuard.is_recovering(zb): return false
	if zb.is_stunned or BossPatrolHelper.is_busy(zb): return false
	if float(zb.trait_state.get("_patrol_stagger_t", 0.0)) > 0.0: return false
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl != null and ctrl.get_state_id() == "skill_cast": return false
	if str(zb.trait_state.get("lord_pose", "")) != "" or str(zb.trait_state.get("tyrant_pose", "")) != "": return false
	return true


static func interrupt_prep(zb: ZombieBase, stagger_sec: float = STAGGER_DEFAULT_SEC, consume_charge: bool = true) -> bool:
	if zb == null or not is_in_prep(zb): return false
	var st: Dictionary = zb.trait_state
	var kind: String = str(st.get("_patrol_move_kind", "swap"))
	var was_retreat: bool = str(st.get("_boss_retreat_phase", "")) == "prep" and kind == "retreat"
	BossPatrolHelper.cancel_maneuver(zb)
	st.erase("_retreat_queued"); st.erase("_patrol_int_dmg")
	if stagger_sec > 0.0:
		st["_patrol_stagger_t"] = maxf(float(st.get("_patrol_stagger_t", 0.0)), stagger_sec)
	if BossPatrolHelper.is_patrol_boss(zb):
		st["_boss_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb)
	else:
		st["_boss_melee_swap_cd"] = BossPatrolPlanner.get_swap_cooldown(zb)
	if consume_charge and not was_retreat:
		if kind == "flank": st["_flanks_done"] = int(st.get("_flanks_done", 0)) + 1
		elif kind == "stomp": st["_stomps_done"] = int(st.get("_stomps_done", 0)) + 1
		elif BossPatrolHelper.is_patrol_boss(zb): st["_active_swaps_done"] = int(st.get("_active_swaps_done", 0)) + 1
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.48, 0.96, 1.0, 0.90), 82.0, 0.26)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -82.0), "打断位移!", Color(0.76, 0.98, 1.0), 17)
	return true


static func on_stunned(zb: ZombieBase) -> void:
	if is_in_prep(zb): interrupt_prep(zb, 1.0, true)


static func on_pushback(zb: ZombieBase, eff_dx: float) -> void:
	if eff_dx >= MIN_PUSHBACK_PX and is_in_prep(zb): interrupt_prep(zb, 0.8, true)


static func on_damage_taken(zb: ZombieBase, amount: float) -> void:
	if zb == null or not is_in_prep(zb) or amount <= 0.0: return
	if BossPhaseShieldHelper.is_shield_active(zb): return
	var thr: float = clampf(ZombieAffix.get_effective_max_total_hp(zb) * 0.07, 120.0, 550.0)
	var acc: float = float(zb.trait_state.get("_patrol_int_dmg", 0.0)) + amount
	zb.trait_state["_patrol_int_dmg"] = acc
	if acc >= thr: interrupt_prep(zb, 1.0, true)


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null or zb.zombie_data.zombie_id != "baiguling_lord": return
	zb.trait_state.erase("_retreat_queued")
	if is_in_prep(zb): interrupt_prep(zb, 0.0, false)


static func on_marshal_barricade_destroyed(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or not zb.is_active: return
	var st: Dictionary = zb.trait_state
	st["_marshal_retreat_step_x"] = minf(BossPatrolPlanner.COL8_CENTER_X, zb.position.x + 115.0)
	if st.has("_boss_swap_cd"):
		st["_boss_swap_cd"] = maxf(12.0, float(st["_boss_swap_cd"]) - 3.0)


static func try_spawn_tyrant_stomp_crack(zb: ZombieBase) -> bool:
	if zb == null or not is_instance_valid(zb): return false
	if BossCrackTileService.count_active() >= BossCrackTileService.MAX_ACTIVE_CRACKS: return false
	var now_ms: int = BattleClock.now_ms()
	var last_ms: int = int(zb.trait_state.get("_last_boss_crack_ms", -99999))
	if now_ms - last_ms < CRACK_DEDUP_MS: return false
	var grid: GridManager = zb._get_grid_manager()
	var ok: bool = BossCrackTileService.spawn_crack_at_world(grid, zb.position, TYRANT_STOMP_CRACK_SEC)
	if ok: zb.trait_state["_last_boss_crack_ms"] = now_ms
	return ok
