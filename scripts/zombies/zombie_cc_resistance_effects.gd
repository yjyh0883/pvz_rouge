extends RefCounted
class_name ZombieCCResistanceEffects

## 位移抗性结算、大蒜禁改道、独立易伤槽与破甲降抗通知（零 Autoload 静态引用）

const HEAVY_KB_ICD_MS: int = 600
const MIN_KNOCKBACK_X: float = 174.0


static func apply_knockback(zb: Node, dx_px: float, source_kind: String = "regular", max_x: float = 1180.0, allow_digger: bool = false, stop_eating_thresh: float = 8.0) -> float:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")) or dx_px <= 0.0 or not (zb is Node2D):
		return 0.0
	var z2d: Node2D = zb as Node2D
	var old_x: float = z2d.position.x
	if source_kind == "exempt":
		z2d.position.x = minf(max_x, old_x + dx_px)
		if zb is ZombieBase:
			ZombieDuckTube.clamp_pushback(zb as ZombieBase)
			BossPatrolInterruptHelper.on_pushback(zb as ZombieBase, z2d.position.x - old_x)
		return z2d.position.x - old_x
	if ZombossBattleController.is_zomboss(zb) or ZombieAcrobatTraits.is_knockback_immune(zb):
		return 0.0
	if ZombieDiggerTraits.is_underground(zb) and not allow_digger:
		return 0.0
	var zd: Resource = zb.get("zombie_data") as Resource
	var tr: String = str(zd.get("trait_id")) if zd != null else ""
	if source_kind == "controlled":
		if bool(zb.get("is_boss")) or (tr == "digger_tunnel" and not allow_digger):
			return 0.0
	var prof: Dictionary = ZombieCCResistanceCatalog.get_profile(zb)
	if source_kind == "controlled" and bool(prof["dr"]) and not bool(zb.get("is_boss")):
		var st_kb: Dictionary = zb.get("trait_state") as Dictionary
		var now_ms: int = BattleClock.now_ms()
		if now_ms < int(st_kb.get("_heavy_kb_icd_ms", 0)):
			return 0.0
		st_kb["_heavy_kb_icd_ms"] = now_ms + HEAVY_KB_ICD_MS
	var d_tier: int = int(prof["disp"])
	var scale: float = ZombieCCResistanceService.get_resist_scale(zb)
	var keep: float = 1.0 - (1.0 - ZombieCCResistanceCatalog.DISP_KEEP[d_tier]) * scale
	var eff_dx: float = dx_px * keep
	if eff_dx <= 0.0:
		return 0.0
	if d_tier >= ZombieCCResistanceCatalog.Tier.R3:
		ZombieCCResistanceUi.try_spawn_resist_popup(zb, "disp")
	var target_x: float = minf(max_x, old_x + eff_dx)
	if old_x >= MIN_KNOCKBACK_X:
		target_x = clampf(old_x + eff_dx, MIN_KNOCKBACK_X, max_x)
	z2d.position.x = target_x
	var moved: float = target_x - old_x
	if zb is ZombieBase:
		ZombieDuckTube.clamp_pushback(zb as ZombieBase)
		BossPatrolInterruptHelper.on_pushback(zb as ZombieBase, moved)
	if moved >= stop_eating_thresh and bool(zb.get("is_eating")) and zb.has_method("_stop_eating"):
		zb.call("_stop_eating")
	return moved


static func apply_wind_pushback(zb: ZombieBase, dx: float, stagger_slow: float = 0.0) -> void:
	if zb == null or not zb.is_active:
		return
	apply_knockback(zb, dx, "wind", 1180.0, false, 0.0)
	if zb.is_eating:
		zb._stop_eating()
	if stagger_slow > 0.0:
		zb.apply_slow(stagger_slow, 1.5, "wind")


static func is_garlic_divert_blocked(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return true
	if ZombieAcrobatTraits.is_knockback_immune(zb):
		return true
	return bool(ZombieCCResistanceCatalog.get_profile(zb)["garlic_block"])


static func apply_vuln_slot(zb: Node, slot_key: String, mult: float, dur_ms: int) -> void:
	if zb == null or not is_instance_valid(zb) or dur_ms <= 0:
		return
	var now_ms: int = BattleClock.now_ms()
	var st_v: Variant = zb.get("trait_state")
	if st_v is Dictionary:
		var st: Dictionary = st_v as Dictionary
		if not st.has("_vuln_slots") or not (st["_vuln_slots"] is Dictionary):
			st["_vuln_slots"] = {}
		var slots: Dictionary = st["_vuln_slots"] as Dictionary
		slots[slot_key] = {"mult": mult, "until": now_ms + dur_ms}
		var max_until: int = 0
		var max_mult: float = 1.0
		for k: Variant in slots.keys():
			var e: Dictionary = slots[k] as Dictionary
			var eu: int = int(e.get("until", 0))
			if eu <= now_ms:
				slots.erase(k)
				continue
			max_until = maxi(max_until, eu)
			max_mult = maxf(max_mult, float(e.get("mult", 1.0)))
		zb.set_meta("garlic_vuln_until", max_until)
		zb.set_meta("garlic_vuln_mult", max_mult)
	else:
		zb.set_meta("garlic_vuln_until", maxi(int(zb.get_meta("garlic_vuln_until", 0)), now_ms + dur_ms))
		zb.set_meta("garlic_vuln_mult", maxf(float(zb.get_meta("garlic_vuln_mult", 1.0)), mult))


static func get_vuln_mult(zb: Node) -> float:
	if zb == null or not is_instance_valid(zb):
		return 1.0
	var now_ms: int = BattleClock.now_ms()
	var st_v: Variant = zb.get("trait_state")
	if st_v is Dictionary and (st_v as Dictionary).has("_vuln_slots"):
		var slots: Dictionary = (st_v as Dictionary)["_vuln_slots"] as Dictionary
		var best: float = 1.0
		for k: Variant in slots.keys():
			var e: Dictionary = slots[k] as Dictionary
			if int(e.get("until", 0)) <= now_ms:
				slots.erase(k)
			else:
				best = maxf(best, float(e.get("mult", 1.0)))
		return best
	return float(zb.get_meta("garlic_vuln_mult", 1.18)) if int(zb.get_meta("garlic_vuln_until", 0)) > now_ms else 1.0


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var zid: String = zb.zombie_data.zombie_id
	var tr: String = zb.zombie_data.trait_id
	var before: Dictionary = ZombieCCResistanceCatalog.get_static_profile(zid, zb.is_boss, true, zb.is_enraged, tr)
	var after: Dictionary = ZombieCCResistanceCatalog.get_static_profile(zid, zb.is_boss, false, zb.is_enraged, tr)
	var dropped: bool = int(after["frost"]) < int(before["frost"]) or int(after["stun"]) < int(before["stun"]) or int(after["disp"]) < int(before["disp"])
	var txt: String = str(before.get("break_drop_text", ""))
	if dropped and txt != "":
		ZombieCCResistanceUi.spawn_break_drop_popup(zb, txt)
