extends RefCounted
class_name ZombieSlowSlotsHelper

## 多源减速独立槽位管理（寒冰/非寒冰分离，取最强值，强减速结束自动恢复弱减速）
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立编译边界。

const MAX_SLOTS: int = 8
const SLOW_TINT := Color(0.55, 0.82, 1.0)


static func is_frost_source(source: String) -> bool:
	return source.begins_with("frost") or source == "ice" or source == "ice_shroom"


static func _get_slots(zb: Node) -> Array:
	var st: Dictionary = zb.get("trait_state") as Dictionary
	if not st.has("_slow_slots") or not (st["_slow_slots"] is Array):
		st["_slow_slots"] = []
	return st["_slow_slots"] as Array


static func _sync_from_slots(zb: ZombieBase, slots: Array) -> void:
	var best_amt: float = 0.0
	var best_timer: float = 0.0
	var has_frost: bool = false
	for sv: Variant in slots:
		if not (sv is Dictionary):
			continue
		var s: Dictionary = sv as Dictionary
		var amt: float = float(s.get("amount", 0.0))
		var tm: float = float(s.get("timer", 0.0))
		if tm <= 0.0 or amt <= 0.0:
			continue
		if bool(s.get("is_frost", false)):
			has_frost = true
		if amt > best_amt or (is_equal_approx(amt, best_amt) and tm > best_timer):
			best_amt = amt
			best_timer = tm
	zb.trait_state["_has_frost_slow"] = has_frost
	if best_amt <= 0.0 or best_timer <= 0.0:
		zb.is_slowed = false
		zb.slow_amount = 0.0
		zb.slow_timer = 0.0
		zb.tint_comp.clear_factor("slow", zb.anim_sprite)
		zb.speed_factors.clear_factor("slow")
		zb._sync_anim_speed()
		return
	zb.is_slowed = true
	zb.slow_amount = best_amt
	zb.slow_timer = best_timer
	zb.tint_comp.set_factor("slow", SLOW_TINT, zb.anim_sprite)
	zb.speed_factors.set_factor("slow", maxf(0.15, 1.0 - best_amt))
	zb._sync_anim_speed()


static func apply_slow(zb: ZombieBase, amount: float, duration: float, source: String = "frost_direct") -> bool:
	if zb == null or not is_instance_valid(zb) or amount <= 0.0 or duration <= 0.0:
		return false
	var res: Dictionary = ZombieCCResistanceService.resolve_slow(zb, amount, duration, source, true)
	if not bool(res.get("applied", false)):
		return false
	var eff_amt: float = float(res.get("amount", 0.0))
	var eff_dur: float = float(res.get("duration", 0.0))
	var is_frost: bool = bool(res.get("is_frost", false))
	if eff_amt <= 0.0 or eff_dur <= 0.0:
		return false

	var slots: Array = _get_slots(zb)
	var updated: bool = false
	for i: int in range(slots.size()):
		var s: Dictionary = slots[i] as Dictionary
		if str(s.get("source", "")) == source and absf(float(s.get("amount", 0.0)) - eff_amt) <= 0.005:
			s["timer"] = maxf(float(s.get("timer", 0.0)), eff_dur)
			s["amount"] = maxf(float(s.get("amount", 0.0)), eff_amt)
			s["is_frost"] = is_frost
			updated = true
			break
	if not updated:
		slots.append({"amount": eff_amt, "timer": eff_dur, "is_frost": is_frost, "source": source})
		# Prune strictly dominated slots of the same frost/non-frost kind
		for i: int in range(slots.size() - 1, -1, -1):
			var a: Dictionary = slots[i] as Dictionary
			var dominated: bool = false
			for j: int in range(slots.size()):
				if i == j:
					continue
				var b: Dictionary = slots[j] as Dictionary
				if bool(b.get("is_frost", false)) == bool(a.get("is_frost", false)) \
					and float(b.get("amount", 0.0)) >= float(a.get("amount", 0.0)) \
					and float(b.get("timer", 0.0)) >= float(a.get("timer", 0.0)):
					if float(b.get("amount", 0.0)) > float(a.get("amount", 0.0)) or float(b.get("timer", 0.0)) > float(a.get("timer", 0.0)) or j < i:
						dominated = true
						break
			if dominated:
				slots.remove_at(i)
		while slots.size() > MAX_SLOTS:
			var drop_idx: int = 0
			var drop_amt: float = INF
			for k: int in range(slots.size()):
				var ka: float = float((slots[k] as Dictionary).get("amount", 0.0))
				if ka < drop_amt:
					drop_amt = ka; drop_idx = k
			slots.remove_at(drop_idx)

	_sync_from_slots(zb, slots)
	UnlockService.add_stat("total_cc_hits", 1, false)
	return true


static func tick(zb: ZombieBase, delta: float) -> void:
	if zb == null:
		return
	var has_slots: bool = zb.trait_state.has("_slow_slots") and zb.trait_state["_slow_slots"] is Array and not (zb.trait_state["_slow_slots"] as Array).is_empty()
	if not zb.is_slowed:
		if has_slots:
			(zb.trait_state["_slow_slots"] as Array).clear()
		zb.trait_state["_has_frost_slow"] = false
		return
	if not has_slots:
		# Backward-compatible path for tests setting is_slowed/slow_timer directly
		zb.slow_timer -= delta
		if zb.slow_timer <= 0.0:
			zb.is_slowed = false
			zb.slow_amount = 0.0
			zb.tint_comp.clear_factor("slow", zb.anim_sprite)
			zb.speed_factors.clear_factor("slow")
			zb._sync_anim_speed()
		else:
			zb.tint_comp.set_factor("slow", SLOW_TINT, zb.anim_sprite)
			zb.speed_factors.set_factor("slow", maxf(0.15, 1.0 - zb.slow_amount))
			zb._sync_anim_speed()
		return
	var slots: Array = zb.trait_state["_slow_slots"] as Array
	for i: int in range(slots.size() - 1, -1, -1):
		var s: Dictionary = slots[i] as Dictionary
		var rem: float = float(s.get("timer", 0.0)) - delta
		if rem <= 0.0:
			slots.remove_at(i)
		else:
			s["timer"] = rem
	_sync_from_slots(zb, slots)


static func extend_active_timer(zb: Node, min_timer: float) -> void:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_slowed")):
		return
	var cur_amt: float = float(zb.get("slow_amount"))
	zb.set("slow_timer", maxf(float(zb.get("slow_timer")), min_timer))
	var st_v: Variant = zb.get("trait_state")
	if st_v is Dictionary and (st_v as Dictionary).has("_slow_slots"):
		var slots: Array = (st_v as Dictionary)["_slow_slots"] as Array
		for sv: Variant in slots:
			var s: Dictionary = sv as Dictionary
			if is_equal_approx(float(s.get("amount", 0.0)), cur_amt):
				s["timer"] = maxf(float(s.get("timer", 0.0)), min_timer)


static func clear_frost(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var st_v: Variant = zb.get("trait_state")
	if zb is ZombieBase and st_v is Dictionary and (st_v as Dictionary).has("_slow_slots"):
		var slots: Array = (st_v as Dictionary)["_slow_slots"] as Array
		for i: int in range(slots.size() - 1, -1, -1):
			if bool((slots[i] as Dictionary).get("is_frost", false)):
				slots.remove_at(i)
		_sync_from_slots(zb as ZombieBase, slots)
		return
	zb.set("is_slowed", false)
	zb.set("slow_timer", 0.0)
	zb.set("slow_amount", 0.0)
	var sf: FactorComposer = zb.get("speed_factors") as FactorComposer
	if sf != null:
		sf.clear_factor("slow")
	var tc: TintCompositor = zb.get("tint_comp") as TintCompositor
	if tc != null:
		tc.clear_factor("slow", zb.get("anim_sprite"))
	if zb.has_method("_sync_anim_speed"):
		zb.call("_sync_anim_speed")


static func has_active_frost_slow(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_slowed")):
		return false
	var st_v: Variant = zb.get("trait_state")
	if st_v is Dictionary and (st_v as Dictionary).has("_slow_slots"):
		return bool((st_v as Dictionary).get("_has_frost_slow", false))
	return true
