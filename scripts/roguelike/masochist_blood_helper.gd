extends RefCounted
class_name MasochistBloodHelper

## M大脑「扣血战意暴涨 / 血怒过载」联动服务（零 Autoload 静态引用）

const MOD_KEY: String = "maso_blood"
const OVERDRIVE_CAP: int = 4
const PENDING_MAX: int = 6
const PERM_START_CAP: int = 4
const HP_PER_PERM_STACK: int = 6
const OVERDRIVE_DMG_PER_STACK: float = 0.06
const OVERDRIVE_SPD_PER_STACK: float = 0.03


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func _is_maso(rd: Node = null) -> bool:
	return BrainTraitService.get_active_brain_id(_rd(rd)) == "masochist"


static func get_state(rd: Node = null) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null:
		return {"pending_stacks": 0, "total_lost_hp": 0, "perm_start_stacks": 0}
	var raw: Variant = RunModifierHelper.get_mods(r).get(MOD_KEY, {})
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		return {
			"pending_stacks": maxi(0, int(d.get("pending_stacks", 0))),
			"total_lost_hp": maxi(0, int(d.get("total_lost_hp", 0))),
			"perm_start_stacks": clampi(int(d.get("perm_start_stacks", 0)), 0, PERM_START_CAP),
		}
	return {"pending_stacks": 0, "total_lost_hp": 0, "perm_start_stacks": 0}


static func _save_state(rd: Node, st: Dictionary) -> void:
	if rd != null:
		RunModifierHelper.set_mod(rd, MOD_KEY, st)


static func get_normal_cap(rd: Node = null) -> int:
	return 10 if BrainLevelTraitService.has_special(_rd(rd), "maso_stack_cap") else 6


static func _record_lost_hp(rd: Node, lost_hp: int) -> Dictionary:
	var r: Node = _rd(rd)
	var st: Dictionary = get_state(r)
	if r == null or lost_hp <= 0:
		return st
	var total: int = int(st["total_lost_hp"]) + lost_hp
	st["total_lost_hp"] = total
	st["perm_start_stacks"] = mini(PERM_START_CAP, int(total / HP_PER_PERM_STACK))
	_save_state(r, st)
	return st


static func add_battle_stacks(rt: Node, rd: Node, delta: int, allow_overdrive: bool = true) -> Dictionary:
	if rt == null or delta <= 0:
		return {"normal": 0, "overdrive": 0, "od_gained": 0}
	var r: Node = _rd(rd)
	var n_cap: int = get_normal_cap(r)
	var cur_n: int = maxi(0, int(rt.get("maso_stacks")))
	var cur_od: int = maxi(0, int(rt.get("maso_overdrive_stacks")))
	var n_room: int = maxi(0, n_cap - cur_n)
	var add_n: int = mini(delta, n_room)
	cur_n += add_n
	var rem: int = delta - add_n
	var od_gained: int = 0
	if allow_overdrive and rem > 0:
		var od_room: int = maxi(0, OVERDRIVE_CAP - cur_od)
		od_gained = mini(rem, od_room)
		cur_od += od_gained
	rt.set("maso_stacks", cur_n)
	rt.set("maso_overdrive_stacks", cur_od)
	return {"normal": cur_n, "overdrive": cur_od, "od_gained": od_gained}


static func on_battle_start(rt: Node, rd: Node = null) -> Dictionary:
	var r: Node = _rd(rd)
	if rt == null:
		return {}
	rt.set("maso_overdrive_stacks", 0)
	if r == null or not _is_maso(r):
		return {}
	var st: Dictionary = get_state(r)
	var pending: int = int(st["pending_stacks"])
	var perm: int = int(st["perm_start_stacks"])
	if pending > 0:
		st["pending_stacks"] = 0
		_save_state(r, st)
	var total_start: int = pending + perm
	if total_start <= 0:
		return {}
	var res: Dictionary = add_battle_stacks(rt, r, total_start, true)
	res["consumed_pending"] = pending
	res["perm_start"] = perm
	return res


static func on_combat_breach_life_lost(rt: Node, rd: Node, lost_hp: int = 1) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null or not _is_maso(r) or lost_hp <= 0:
		return {}
	_record_lost_hp(r, lost_hp)
	return add_battle_stacks(rt, r, lost_hp * 2, true)


static func on_active_battle_life_cost(gm: Node, rd: Node, paid_hp: int) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null or not _is_maso(r) or paid_hp <= 0:
		return {}
	_record_lost_hp(r, paid_hp)
	var rt: Node = gm.get("brain_runtime") as Node if gm != null else null
	if rt == null:
		rt = BrainTraitService.get_runtime()
	if rt == null:
		return {}
	return add_battle_stacks(rt, r, paid_hp * 2, true)


static func on_non_combat_life_cost(rd: Node, paid_hp: int) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null or not _is_maso(r) or paid_hp <= 0:
		return {}
	var st: Dictionary = _record_lost_hp(r, paid_hp)
	st["pending_stacks"] = mini(PENDING_MAX, int(st["pending_stacks"]) + paid_hp)
	_save_state(r, st)
	return st


static func on_boss_escape(rd: Node, penalty: int) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null or not _is_maso(r) or penalty <= 0:
		return {}
	var st: Dictionary = _record_lost_hp(r, mini(12, penalty))
	st["pending_stacks"] = PENDING_MAX
	_save_state(r, st)
	return st
