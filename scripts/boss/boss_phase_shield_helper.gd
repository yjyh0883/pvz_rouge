extends RefCounted
class_name BossPhaseShieldHelper

## F24/F36 首领两段机制转变（70%/35% 触发 1.8s 70% 减伤护盾 + 护卫破盾/打断破盾 + <15% 斩杀窗）
## 零 Autoload 静态引用，兼容独立 --script 编译边界。

const ELIGIBLE_IDS: Array[String] = ["baiguling_banner", "baiguling_lord", "red_eye_tyrant"]
const PHASE2_RATIO: float = 0.70
const PHASE3_RATIO: float = 0.35
const EXECUTE_RATIO: float = 0.15
const SHIELD_DR: float = 0.70
const SHIELD_DURATION: float = 1.8
const SHIELD_HP_RATIO: float = 0.08
const F36_SHIELD_DR: float = 0.78
const F36_SHIELD_DURATION: float = 3.0
const F36_SHIELD_HP_RATIO: float = 0.16
const TINT_KEY: String = "phase_shield"


static func _is_f36(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id != "baiguling_banner"


static func _shield_dr(zb: ZombieBase) -> float:
	return F36_SHIELD_DR if _is_f36(zb) else SHIELD_DR


static func _shield_duration(zb: ZombieBase) -> float:
	return F36_SHIELD_DURATION if _is_f36(zb) else SHIELD_DURATION


static func _shield_hp_ratio(zb: ZombieBase) -> float:
	return F36_SHIELD_HP_RATIO if _is_f36(zb) else SHIELD_HP_RATIO


static func is_eligible(zb: ZombieBase) -> bool:
	if zb == null or not zb.is_boss or zb.zombie_data == null:
		return false
	if not (zb.zombie_data.zombie_id in ELIGIBLE_IDS):
		return false
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl == null:
		return false
	return ctrl.is_processing() or zb.has_meta("force_phase_shield")


static func _get_state(zb: ZombieBase) -> Dictionary:
	var st_v: Variant = zb.trait_state.get("phase_shield", null)
	if st_v is Dictionary:
		return st_v as Dictionary
	var d: Dictionary = {
		"timer": 0.0,
		"hp": 0.0,
		"max_hp": 0.0,
		"triggered": [],
		"escort_ids": [],
		"stage": 0,
	}
	zb.trait_state["phase_shield"] = d
	return d


static func is_shield_active(zb: ZombieBase) -> bool:
	if zb == null or not zb.trait_state.has("phase_shield"):
		return false
	var ps: Dictionary = zb.trait_state["phase_shield"] as Dictionary
	return float(ps.get("timer", 0.0)) > 0.0 and float(ps.get("hp", 0.0)) > 0.0


static func modify_damage(zb: ZombieBase, amount: float, damage_type: String) -> float:
	if amount <= 0.0 or damage_type == "execute" or not is_eligible(zb):
		return amount
	var ctrl: BossFsmController = zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl == null:
		return amount
	var cur_ehp: float = maxf(0.0, zb.current_health) + maxf(0.0, zb.current_armor_health)
	var max_ehp: float = maxf(ctrl._max_total_hp, cur_ehp)
	if max_ehp <= 1.0:
		return amount
	if cur_ehp / max_ehp <= EXECUTE_RATIO:
		if is_shield_active(zb):
			_clear_shield(zb, false)
		return amount

	var ps: Dictionary = _get_state(zb)
	var dr: float = _shield_dr(zb)
	if float(ps["timer"]) > 0.0 and float(ps["hp"]) > 0.0:
		var absorbed: float = minf(amount * dr, float(ps["hp"]))
		ps["hp"] = float(ps["hp"]) - absorbed
		var passthrough: float = amount - absorbed
		if float(ps["hp"]) <= 0.0:
			_break_shield(zb, "护盾击碎!", false)
		return passthrough

	var triggered: Array = ps["triggered"] as Array
	var hit_stage: int = 0
	var hit_ratio: float = 0.0
	for pair: Array in [[2, PHASE2_RATIO], [3, PHASE3_RATIO]]:
		var stg: int = int(pair[0])
		var rat: float = float(pair[1])
		if not (stg in triggered) and cur_ehp > max_ehp * rat and (cur_ehp - amount) <= max_ehp * rat:
			if hit_stage == 0:
				hit_stage = stg
				hit_ratio = rat
			else:
				triggered.append(stg)
	if hit_stage == 0:
		return amount

	var to_gate: float = maxf(0.0, cur_ehp - max_ehp * hit_ratio)
	var overflow: float = maxf(0.0, amount - to_gate)
	_activate_shield(zb, ctrl, ps, hit_stage, max_ehp)
	var ov_abs: float = minf(overflow * dr, float(ps["hp"]))
	ps["hp"] = float(ps["hp"]) - ov_abs
	if float(ps["hp"]) <= 0.0:
		_break_shield(zb, "蓄力破盾!", false)
	return to_gate + (overflow - ov_abs)


static func _activate_shield(zb: ZombieBase, ctrl: BossFsmController, ps: Dictionary, stage: int, max_ehp: float) -> void:
	ps["timer"] = _shield_duration(zb)
	var shp: float = maxf(200.0, max_ehp * _shield_hp_ratio(zb))
	ps["hp"] = shp
	ps["max_hp"] = shp
	ps["stage"] = stage
	var triggered: Array = ps["triggered"] as Array
	if not (stage in triggered):
		triggered.append(stage)
	zb.tint_comp.set_factor(TINT_KEY, Color(0.72, 0.92, 1.35, 1.0), zb.anim_sprite)
	_spawn_escorts(zb, ps, stage)
	_guarantee_core_skill(zb, ctrl)
	BossPatrolHelper.queue_phase_retreat(zb, stage); BossControlService.on_phase_break(zb, "phase_shield", stage)
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.55, 0.88, 1.0, 0.90), 120.0, 0.35)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -86), "转阶段护盾!", Color(0.68, 0.94, 1.0), 17)


static func _spawn_escorts(zb: ZombieBase, ps: Dictionary, stage: int) -> void:
	var parent: Node = zb.get_parent()
	var tree: SceneTree = zb.get_tree()
	if parent == null or tree == null:
		return
	var dr: Node = tree.root.get_node_or_null("DataRegistry")
	if dr == null:
		return
	var spawner: Node = tree.get_first_node_in_group("zombie_spawner")
	var base_hp_m: float = maxf(0.45, float(spawner.get("hp_mult")) * 0.55) if (spawner != null and spawner.get("hp_mult") != null) else 1.0
	var zid_list: Array[String] = ["baiguling_skull", "baiguling_skull"]
	if zb.zombie_data.zombie_id != "baiguling_banner":
		zid_list = ["baiguling_skull", "bucket"]
	var r_offsets: Array[int] = [-1, 1]
	var escort_ids: Array = []
	for i: int in range(zid_list.size()):
		var eid: String = zid_list[i]
		var z_data: ZombieData = dr.call("get_zombie", eid) as ZombieData
		var path: String = "res://scenes/zombies/%s.tscn" % eid
		if z_data == null or not ResourceLoader.exists(path):
			continue
		var esc_ps: PackedScene = load(path) as PackedScene
		if esc_ps == null:
			continue
		var esc: ZombieBase = esc_ps.instantiate() as ZombieBase
		var row_i: int = clampi(zb.row + r_offsets[i], 0, GridManager.ROWS - 1)
		esc.row = row_i
		esc.custom_hp_mult = base_hp_m
		esc.custom_speed_mult = zb.custom_speed_mult
		esc.custom_dmg_mult = zb.custom_dmg_mult
		esc.setup(z_data)
		esc.position = Vector2(clampf(zb.position.x - 40.0 + float(i * 36), 420.0, 1180.0), GridManager.GRID_START_Y + (float(row_i) + 0.5) * GridManager.CELL_SIZE.y)
		esc.set_meta("phase_escort_owner", zb.get_instance_id())
		esc.set_meta("phase_escort_stage", stage)
		esc.set_meta("boss_summon_no_farm", true)
		parent.add_child(esc)
		escort_ids.append(esc.get_instance_id())
		if spawner != null and spawner.get("total_spawn_count") != null:
			spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
			spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
	ps["escort_ids"] = escort_ids


static func _guarantee_core_skill(zb: ZombieBase, ctrl: BossFsmController) -> void:
	var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(zb)
	if bone != null:
		bone.stock = mini(BoneMarshalBattle.STOCK_CAP, bone.stock + 2)
		if ctrl.get_state_id() == "advance":
			var sid: String = "bone_barricade" if bone.walls.is_empty() else "bone_shatter"
			ctrl.fsm.request_state("skill_cast", {"skill_id": sid})
	elif ZombieBoneLord.is_lord(zb):
		zb.trait_state["lord_stance"] = ZombieBoneLord.STANCE_CAP
	elif ZombieRedEyeTyrant.is_tyrant(zb):
		zb.trait_state["tyrant_rage"] = ZombieRedEyeTyrant.RAGE_CAP


static func tick(zb: ZombieBase, delta: float) -> void:
	if zb == null or not zb.trait_state.has("phase_shield"):
		return
	var ps: Dictionary = zb.trait_state["phase_shield"] as Dictionary
	var t: float = float(ps.get("timer", 0.0))
	if t <= 0.0:
		return
	t = maxf(0.0, t - delta)
	ps["timer"] = t
	if t <= 0.0:
		_clear_shield(zb, false)


static func on_zombie_died(dead_z: Node, boss: ZombieBase) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.trait_state.has("phase_shield"):
		return
	if dead_z == boss:
		_clear_shield(boss, false)
		return
	if dead_z == null or not is_instance_valid(dead_z) or not dead_z.has_meta("phase_escort_owner"):
		return
	if int(dead_z.get_meta("phase_escort_owner", 0)) != boss.get_instance_id():
		return
	var ps: Dictionary = boss.trait_state["phase_shield"] as Dictionary
	var esc_ids: Array = ps.get("escort_ids", []) as Array
	esc_ids.erase(dead_z.get_instance_id())
	if esc_ids.is_empty() and float(ps.get("timer", 0.0)) > 0.0:
		_break_shield(boss, "破卫碎盾!", true)


static func on_boss_interrupted(boss: ZombieBase) -> void:
	if is_shield_active(boss):
		_break_shield(boss, "打断破盾!", true)


static func _break_shield(zb: ZombieBase, label: String, apply_stun_fx: bool) -> void:
	BossControlService.clear_phase_unstoppable(zb)
	_clear_shield(zb, apply_stun_fx)
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(1.0, 0.88, 0.32, 0.92), 140.0, 0.30)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -86), label, Color(1.0, 0.90, 0.36), 18)


static func _clear_shield(zb: ZombieBase, stun_boss: bool) -> void:
	var ps: Dictionary = _get_state(zb)
	ps["timer"] = 0.0
	ps["hp"] = 0.0
	(ps["escort_ids"] as Array).clear()
	zb.tint_comp.clear_factor(TINT_KEY, zb.anim_sprite)
	if stun_boss and zb.is_active:
		zb.apply_stun(0.8, "phase_break")
