extends RefCounted
class_name BossMowerGuard

## 主线幕底 Boss 独立小推车保护：单车 45% / 累计 65% 上限、输入前限伤、2.0s 专用硬直恢复态
## 严禁静态引用 Autoload 单例，兼容独立 --script 编译边界。

const SINGLE_MOWER_CAP_RATIO: float = 0.45
const CUMULATIVE_MOWER_CAP_RATIO: float = 0.65
const KNOCKBACK_PX: float = 350.0
const RECOVERY_SEC: float = 2.0
const META_DMG_CAP: String = "_boss_mower_dmg_cap"


static func is_mainline_boss(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and not EarlyBossCombat.is_sample(zb) and not ZombossBattleController.is_zomboss(zb)


static func enforce_hard_cap(zb: ZombieBase, dmg_vec: Vector2) -> Vector2:
	if zb == null or not zb.has_meta(META_DMG_CAP):
		return dmg_vec
	var cap: float = float(zb.get_meta(META_DMG_CAP, 0.0))
	if cap <= 0.0:
		return dmg_vec
	var a: float = maxf(0.0, dmg_vec.x)
	var b: float = maxf(0.0, dmg_vec.y)
	var total: float = a + b
	if total <= cap:
		return dmg_vec
	var capped_a: float = minf(a, cap)
	return Vector2(capped_a, maxf(0.0, cap - capped_a))


static func get_cumulative_damage(zb: ZombieBase) -> float:
	return float(zb.trait_state.get("_boss_mower_cum_dmg", 0.0)) if zb != null else 0.0


static func apply_mower_hit(zb: ZombieBase, mower_id: int) -> bool:
	if not is_mainline_boss(zb) or not zb.is_active:
		return false
	var st: Dictionary = zb.trait_state
	var seen: Array = st.get("_boss_mower_ids", []) as Array
	if mower_id in seen:
		return false
	seen.append(mower_id)
	st["_boss_mower_ids"] = seen

	var max_total: float = maxf(1.0, ZombieAffix.get_effective_max_total_hp(zb))
	var cum: float = float(st.get("_boss_mower_cum_dmg", 0.0))
	var rem_budget: float = maxf(0.0, max_total * CUMULATIVE_MOWER_CAP_RATIO - cum)
	var allowed: float = minf(max_total * SINGLE_MOWER_CAP_RATIO, rem_budget)
	if allowed > 0.0:
		var ehp0: float = maxf(0.0, zb.current_health) + maxf(0.0, zb.current_armor_health)
		zb.set_meta(META_DMG_CAP, allowed)
		zb.take_damage(allowed, "normal")
		if is_instance_valid(zb) and zb.has_meta(META_DMG_CAP):
			zb.remove_meta(META_DMG_CAP)
		if is_instance_valid(zb):
			var ehp1: float = maxf(0.0, zb.current_health) + maxf(0.0, zb.current_armor_health)
			st["_boss_mower_cum_dmg"] = cum + maxf(0.0, ehp0 - ehp1)

	if not is_instance_valid(zb) or not zb.is_active:
		return true

	zb.position.x = minf(1180.0, zb.position.x + KNOCKBACK_PX)
	ZombieSpatialCache.invalidate()
	if zb.is_eating:
		zb._stop_eating()
	_cancel_active_cast(zb)
	st["_boss_mower_recover_t"] = RECOVERY_SEC
	zb.speed_factors.set_factor("boss_mower_stun", 0.0)
	if zb.anim_sprite != null:
		zb.anim_sprite.speed_scale = 0.0
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(1.0, 0.78, 0.28, 0.90), 96.0, 0.30)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -84.0), "推车击退!", Color(1.0, 0.88, 0.34), 17)
	return true


static func _cancel_active_cast(zb: ZombieBase) -> void:
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl != null and ctrl.get_state_id() == "skill_cast":
		ctrl.fsm.request_state("advance")
	if ZombieBoneLord.is_lord(zb):
		ZombieBoneLord.cleanup(zb)
		for k: String in ["lord_pose", "lord_frame", "lord_elapsed", "lord_duration", "lord_target", "lord_hit", "lord_interrupt_damage"]:
			zb.trait_state.erase(k)
	elif ZombieRedEyeTyrant.is_tyrant(zb):
		ZombieRedEyeTyrant.cleanup(zb)
		for k: String in ["tyrant_pose", "tyrant_frame", "tyrant_elapsed", "tyrant_duration", "tyrant_target", "tyrant_hit1", "tyrant_hit2", "tyrant_interrupt_damage"]:
			zb.trait_state.erase(k)
	BossPatrolHelper.cancel_maneuver(zb)
	BossCinematicDirector.on_skill_cancel(zb, false)


static func is_recovering(zb: ZombieBase) -> bool:
	return zb != null and float(zb.trait_state.get("_boss_mower_recover_t", 0.0)) > 0.0


static func tick_recovery(zb: ZombieBase, delta: float) -> bool:
	if zb == null:
		return false
	var rem: float = float(zb.trait_state.get("_boss_mower_recover_t", 0.0))
	if rem <= 0.0:
		return false
	rem -= delta
	zb.trait_state["_boss_mower_recover_t"] = rem
	zb.speed_factors.set_factor("boss_mower_stun", 0.0)
	if zb.anim_sprite != null:
		zb.anim_sprite.speed_scale = 0.0
	if rem <= 0.0:
		zb.trait_state.erase("_boss_mower_recover_t")
		zb.speed_factors.clear_factor("boss_mower_stun")
		zb._sync_anim_speed()
	return true
