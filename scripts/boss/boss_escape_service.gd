extends RefCounted
class_name BossEscapeService

## Boss 战斗计时、进屋拦截、原子扣命、多 Boss 同帧合并与逃生清理（无 Autoload 静态引用）

const META_QUEUE: String = "_boss_escape_queue"
const META_OUTCOME: String = "_boss_battle_outcome"
const META_RECORD: String = "_boss_escape_record"
const META_ESCAPING: String = "_boss_escaping"
const META_KILLED_NORMALLY: String = "_boss_killed_normally"
const WARN_WINDOW_SEC: float = 15.0
const STRONG_PUSH_SEC: float = 90.0
const MARSHAL_STRONG_PUSH_SEC: float = 100.0
const DEFAULT_TIMEOUT_SEC: float = 150.0
const ZOMBOSS_TIMEOUT_SEC: float = 180.0
const WALK_TIMER_START_X: float = 1180.0


static func is_timed_boss(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and (BossMowerGuard.is_mainline_boss(zb) or ZombossBattleController.is_zomboss(zb))
static func has_breach_penalty(zb: ZombieBase) -> bool: return is_timed_boss(zb)
static func has_hard_timeout(zb: ZombieBase) -> bool: return is_timed_boss(zb) and not BossControlService.is_mainline_control_boss(zb)


static func get_penalty_for_boss(zb: ZombieBase, act_index: int, rd: Node = null) -> int:
	var r: Node = rd
	if r == null:
		var tree: SceneTree = (zb.get_tree() if (zb != null and zb.is_inside_tree()) else (Engine.get_main_loop() as SceneTree))
		r = tree.root.get_node_or_null("RunData") if (tree != null and tree.root != null) else null
	if r != null and TravelRunService.is_active(r):
		return VitalityEconomyService.get_next_boss_penalty(r)
	if ZombossBattleController.is_zomboss(zb) or act_index >= 4:
		return 40
	if act_index == 3:
		return 30
	if act_index == 2:
		return 20
	return 10


static func get_strong_push_sec(boss_id: String) -> float:
	return STRONG_PUSH_SEC if boss_id == "pansidong_queen" else (MARSHAL_STRONG_PUSH_SEC if boss_id == "baiguling_banner" else -1.0)


static func get_hard_timeout_sec(boss_id: String) -> float:
	return ZOMBOSS_TIMEOUT_SEC if boss_id == ZombossBattleController.ID else DEFAULT_TIMEOUT_SEC


static func _get_gm(node: Node) -> Node:
	if node == null:
		return null
	var tree: SceneTree = node.get_tree() if node.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	return tree.get_first_node_in_group("game_manager") if tree != null else null


static func _get_act_index(zb: Node) -> int:
	var tree: SceneTree = zb.get_tree() if (zb != null and zb.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	var rd: Node = tree.root.get_node_or_null("RunData") if (tree != null and tree.root != null) else null
	if rd != null:
		return maxi(1, int(rd.get("current_act")))
	return maxi(1, int(zb.get_meta("boss_level", 1))) if zb != null else 1


static func reset_battle(gm: Node) -> void:
	if gm == null:
		return
	gm.set_meta(META_QUEUE, [])
	gm.set_meta(META_OUTCOME, "")
	gm.set_meta(META_RECORD, {})


static func get_battle_outcome(gm: Node) -> String:
	return str(gm.get_meta(META_OUTCOME, "")) if gm != null else ""


static func tick_boss_timer(zb: ZombieBase, _delta: float) -> bool:
	if not is_timed_boss(zb) or not zb.is_active or zb.has_meta(META_ESCAPING) or zb.has_meta(META_KILLED_NORMALLY):
		return false
	var st: Dictionary = zb.trait_state
	if not st.has("_boss_timer_start_sec"):
		var ready: bool = false
		if ZombossBattleController.is_zomboss(zb):
			var zbc: ZombossBattleController = ZombossBattleController.get_for(zb)
			ready = zbc != null and zbc.state != "enter"
		else:
			ready = zb.position.x <= WALK_TIMER_START_X
		if not ready:
			return false
		st["_boss_timer_start_sec"] = BattleClock.now_sec()
	if not has_hard_timeout(zb):
		return false
	var elapsed: float = get_elapsed_sec(zb)
	var limit: float = get_hard_timeout_sec(zb.zombie_data.zombie_id)
	if elapsed >= limit:
		trigger_boss_escape(zb, "timeout")
		return true
	return false


static func get_elapsed_sec(zb: ZombieBase) -> float:
	if zb == null or not zb.trait_state.has("_boss_timer_start_sec"):
		return 0.0
	return maxf(0.0, BattleClock.now_sec() - float(zb.trait_state.get("_boss_timer_start_sec", 0.0)))


static func get_remaining_timeout_sec(zb: ZombieBase) -> float:
	if not has_hard_timeout(zb):
		return -1.0
	var limit: float = get_hard_timeout_sec(zb.zombie_data.zombie_id)
	return maxf(0.0, limit - get_elapsed_sec(zb))


static func get_remaining_push_sec(zb: ZombieBase) -> float:
	if not is_timed_boss(zb):
		return -1.0
	var push_t: float = get_strong_push_sec(zb.zombie_data.zombie_id)
	if push_t <= 0.0:
		return -1.0
	return maxf(0.0, push_t - get_elapsed_sec(zb))


static func format_timer_badge(zb: ZombieBase) -> Dictionary:
	if not is_timed_boss(zb) or not zb.trait_state.has("_boss_timer_start_sec"):
		return {"text": "", "warn": false}
	var push_rem: float = get_remaining_push_sec(zb)
	if not has_hard_timeout(zb):
		if push_rem > 0.0 and not bool(zb.trait_state.get("_boss_strong_push", false)):
			return {"text": "强攻 %ds" % int(ceil(push_rem)), "warn": false}
		return {"text": "", "warn": false}
	var rem: float = get_remaining_timeout_sec(zb)
	var warn: bool = rem <= WARN_WINDOW_SEC
	var pen: int = get_penalty_for_boss(zb, _get_act_index(zb))
	var sec_i: int = maxi(0, int(ceil(rem)))
	if warn:
		var gm: Node = _get_gm(zb)
		var cur_l: int = int(gm.get("lives")) if gm != null else 0
		var surv: String = "可存活" if cur_l > pen else "将战败!"
		return {"text": "%ds · -%d♥ %s" % [sec_i, pen, surv], "warn": true}
	if push_rem > 0.0 and not bool(zb.trait_state.get("_boss_strong_push", false)):
		return {"text": "强攻 %ds | 限 %ds" % [int(ceil(push_rem)), sec_i], "warn": false}
	return {"text": "限 %ds (-%d♥)" % [sec_i, pen], "warn": false}


static func on_boss_killed(gm: Node, zombie: Node) -> void:
	if zombie == null:
		return
	zombie.set_meta(META_KILLED_NORMALLY, true)
	if gm == null:
		return
	var q: Array = gm.get_meta(META_QUEUE, []) as Array
	if q.is_empty():
		return
	var zid: int = zombie.get_instance_id()
	for i: int in range(q.size() - 1, -1, -1):
		var item: Dictionary = q[i] as Dictionary
		if int(item.get("inst_id", 0)) == zid:
			q.remove_at(i)
	gm.set_meta(META_QUEUE, q)


static func handle_boss_house_breach(zb: ZombieBase) -> bool:
	if not has_breach_penalty(zb):
		return false
	var gm: Node = _get_gm(zb)
	if gm != null and bool(gm.get_meta("debug_god_mode", false)):
		zb.set_meta(META_ESCAPING, true)
		zb.is_active = false
		ZombieSpatialCache.invalidate()
		zb.queue_free()
		return true
	trigger_boss_escape(zb, "house_breach")
	if gm != null:
		flush_pending_escapes(gm)
	return true


static func trigger_boss_escape(zb: ZombieBase, reason: String) -> void:
	if zb == null or not is_instance_valid(zb) or not is_timed_boss(zb):
		return
	if zb.has_meta(META_ESCAPING) or zb.has_meta(META_KILLED_NORMALLY) or not zb.is_active:
		return
	zb.set_meta(META_ESCAPING, true)
	zb.is_active = false
	ZombieSpatialCache.invalidate()
	var gm: Node = _get_gm(zb)
	if gm == null:
		return
	var q: Array = gm.get_meta(META_QUEUE, []) as Array
	var iid: int = zb.get_instance_id()
	for existing: Variant in q:
		if int((existing as Dictionary).get("inst_id", 0)) == iid:
			return
	var act_i: int = _get_act_index(zb)
	q.append({
		"inst_id": iid,
		"boss": zb,
		"zombie_id": zb.zombie_data.zombie_id,
		"boss_name": zb.zombie_data.zombie_name,
		"reason": reason,
		"penalty": get_penalty_for_boss(zb, act_i),
	})
	gm.set_meta(META_QUEUE, q)


static func flush_pending_escapes(gm: Node) -> bool:
	if gm == null or not is_instance_valid(gm):
		return false
	var raw_q: Array = gm.get_meta(META_QUEUE, []) as Array
	if raw_q.is_empty():
		return false
	gm.set_meta(META_QUEUE, [])

	var valid: Array[Dictionary] = []
	var seen: Dictionary = {}
	var total_penalty: int = 0
	var primary_reason: String = "timeout"
	var primary_name: String = "首领"
	for entry_v: Variant in raw_q:
		var entry: Dictionary = entry_v as Dictionary
		var iid: int = int(entry.get("inst_id", 0))
		if seen.has(iid):
			continue
		var zb: ZombieBase = entry.get("boss", null) as ZombieBase
		if zb != null and is_instance_valid(zb) and zb.has_meta(META_KILLED_NORMALLY):
			continue
		seen[iid] = true
		valid.append(entry)
		total_penalty += maxi(0, int(entry.get("penalty", 10)))
		primary_reason = str(entry.get("reason", primary_reason))
		primary_name = str(entry.get("boss_name", primary_name))
	if valid.is_empty():
		return false

	var tree: SceneTree = gm.get_tree() if gm.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var rd: Node = tree.root.get_node_or_null("RunData") if (tree != null and tree.root != null) else null
	var hud: Node = gm.get("hud") as Node
	var spawner: Node = gm.get("zombie_spawner") as Node
	var cur_lives: int = int(gm.get("lives"))

	BattleMetricsService.record_life_lost(total_penalty)
	BattleEventRing.push("boss_escaped", {"penalty": total_penalty, "reason": primary_reason})
	if cur_lives <= total_penalty:
		gm.set("lives", 0)
		if rd != null:
			rd.set("run_lives", 0)
		if hud != null and hud.has_method("update_lives"):
			hud.call("update_lives", 0)
		gm.set_meta(META_OUTCOME, "defeat")
		if gm.has_method("_game_over"):
			gm.call("_game_over", false)
		for entry: Dictionary in valid:
			var zb_d: ZombieBase = entry.get("boss", null) as ZombieBase
			BossHpBar.notify_boss_exit(zb_d, true, true)
			cleanup_escaped_boss(gm, zb_d, int(entry.get("inst_id", 0)))
		return true

	var new_lives: int = cur_lives - total_penalty
	gm.set("lives", new_lives)
	if rd != null:
		rd.set("run_lives", new_lives)
		MasochistBloodHelper.on_boss_escape(rd, total_penalty)
	if hud != null:
		if hud.has_method("update_lives"):
			hud.call("update_lives", new_lives)
		if hud.has_method("show_toast"):
			hud.call("show_toast", "%s撤退！扣除 %d♥（剩余 %d♥，本场无奖励）" % [primary_name, total_penalty, new_lives], Color(1.0, 0.30, 0.28))
	var prev_rec: Dictionary = gm.get_meta(META_RECORD, {}) as Dictionary
	gm.set_meta(META_OUTCOME, "escaped")
	gm.set_meta(META_RECORD, {
		"penalty": int(prev_rec.get("penalty", 0)) + total_penalty,
		"reason": primary_reason,
		"boss_name": primary_name,
	})
	for entry: Dictionary in valid:
		var zb: ZombieBase = entry.get("boss", null) as ZombieBase
		BossHpBar.notify_boss_exit(zb, true, false)
		cleanup_escaped_boss(gm, zb, int(entry.get("inst_id", 0)))
		if spawner != null and spawner.has_method("_on_zombie_removed"):
			spawner.call("_on_zombie_removed", zb)
	if spawner != null and spawner.has_method("_check_wave_cleared"):
		spawner.call("_check_wave_cleared")
	return true


static func cleanup_escaped_boss(gm: Node, zb: ZombieBase, inst_id: int) -> void:
	BossEscapeSettlementHelper.cleanup_escaped_boss(gm, zb, inst_id)


static func try_handle_escape_transition(gm: Node) -> bool:
	if gm == null or get_battle_outcome(gm) != "escaped":
		return false
	return BossEscapeSettlementHelper.handle_escape_transition(gm, gm.get_meta(META_RECORD, {}) as Dictionary)
