extends RefCounted
class_name ZombieCCResistanceService

## 统一控制抗性结算服务：寒抗/晕抗/位移三轨、穿透、重型精英DR、保底、独立易伤槽与破甲降抗
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立编译边界。

const COMBINED_REDUCE_CAP: float = 0.80
const MAX_PENETRATION: float = 0.50
const ELITE_DR_WINDOW_MS: int = 10000
const ELITE_DR_RESET_SEC: float = 6.0
const HEAVY_KB_ICD_MS: int = 600
const MIN_KNOCKBACK_X: float = 174.0


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func get_resist_scale(zb: Node, rd: Node = null) -> float:
	if IZombieMode.is_active():
		return 0.0
	var r: Node = _rd(rd)
	if r != null and DifficultyConfig.is_casual(str(r.get("difficulty_id"))):
		return 0.60
	if zb != null and BossControlService.is_travel_boss(zb):
		return 1.00
	return 1.00


static func is_elite_dr_enabled(zb: Node, rd: Node = null) -> bool:
	if IZombieMode.is_active():
		return false
	if zb != null and BossControlService.is_travel_boss(zb):
		return false
	var r: Node = _rd(rd)
	if r != null and (TravelRunService.is_active(r) or DifficultyConfig.is_casual(str(r.get("difficulty_id")))):
		return false
	return true


static func get_penetration(track: String, rd: Node = null) -> float:
	if track != "frost" and track != "stun":
		return 0.0
	var r: Node = _rd(rd)
	var remain: float = 1.0
	if track == "frost" and ItemRelicBonusHelper.has_item("frost_core", r):
		remain *= 0.70
	var m_tier: int = int(BossControlService.get_control_mastery(r).get("tier", 0))
	if m_tier >= 4:
		remain *= 0.75
	elif m_tier >= 3:
		remain *= 0.85
	return minf(MAX_PENETRATION, 1.0 - remain)


static func is_frost_stun(source: String) -> bool:
	return ZombieCCVisuals.is_ice_source(source)


static func is_mechanic_stun(source: String) -> bool:
	return source in ["phase_break", "mower", "door_latch", "immortal_revive"]


static func is_blocked_by_front_shield(zb: ZombieBase, source: String) -> bool:
	if zb == null or zb.zombie_data == null or zb.current_armor_health <= 0.0:
		return false
	if not (zb.zombie_data.trait_id in ["shield_front", "ladder_place"]):
		return false
	if not (source in ["frost_direct", "frost_splash"]):
		return false
	return not (zb._last_damage_type in ["lob", "fume"])


static func _legacy_iz_slow_mult(zb: ZombieBase, prof: Dictionary) -> float:
	var lsm: float = float(prof["legacy_slow_mult"])
	if lsm >= 0.0:
		return lsm
	var tr: String = zb.zombie_data.trait_id if zb.zombie_data != null else ""
	if tr in ["gargantuar_smash", "queen_web", "silk_stride"]:
		return 0.50
	if zb.is_enraged and tr == "enrage_on_break":
		return 0.80
	return 1.0


static func resolve_slow(zb: ZombieBase, amount: float, duration: float, source: String = "frost_direct", emit_popup: bool = true) -> Dictionary:
	if zb == null or zb.zombie_data == null or amount <= 0.0:
		return {"applied": false, "amount": 0.0, "duration": 0.0, "is_frost": ZombieSlowSlotsHelper.is_frost_source(source)}
	var prof: Dictionary = ZombieCCResistanceCatalog.get_profile(zb)
	var sp_mode: String = str(prof["special_mode"])
	var is_frost: bool = ZombieSlowSlotsHelper.is_frost_source(source)
	if sp_mode in ["zomboss", "bobsled_ice", "cleanser"]:
		return {"applied": false, "amount": 0.0, "duration": 0.0, "is_frost": is_frost}
	if not is_frost:
		var nf_dur: float = duration * BrainTraitService.get_zombie_cc_dur_mult() * ZombieAffix.get_cc_dur_mult(zb)
		return {"applied": true, "amount": amount, "duration": nf_dur, "is_frost": false}
	if is_blocked_by_front_shield(zb, source):
		return {"applied": false, "amount": 0.0, "duration": 0.0, "is_frost": true}

	if IZombieMode.is_active():
		var iz_m: float = _legacy_iz_slow_mult(zb, prof) * IZombieRogueRuntime.get_slow_mult(zb)
		var iz_amt: float = amount * iz_m
		var iz_dur: float = duration * BrainTraitService.get_zombie_cc_dur_mult() * ZombieAffix.get_cc_dur_mult(zb)
		return {"applied": iz_amt > 0.0, "amount": iz_amt, "duration": iz_dur, "is_frost": true}

	var scale: float = get_resist_scale(zb)
	var pen: float = get_penetration("frost")
	var f_tier: int = int(prof["frost"])
	var lsm: float = float(prof["legacy_slow_mult"])
	var base_amt_res: float = (1.0 - lsm) if lsm >= 0.0 else (1.0 - ZombieCCResistanceCatalog.SLOW_AMT_KEEP[f_tier])
	var base_dur_res: float = 0.0 if lsm >= 0.0 else (1.0 - ZombieCCResistanceCatalog.SLOW_DUR_KEEP[f_tier])
	if lsm >= 0.0 and float(zb.trait_state.get("lantern_buff_t", 0.0)) > 0.0:
		base_amt_res = maxf(base_amt_res, 1.0 - ZombieCCResistanceCatalog.SLOW_AMT_KEEP[f_tier])
		base_dur_res = 1.0 - ZombieCCResistanceCatalog.SLOW_DUR_KEEP[f_tier]

	var affix_res: float = float(zb.trait_state.get("affix_slow_resist", 0.0))
	var eff_in_amt: float = base_amt_res * scale * (1.0 - pen)
	var eff_af_amt: float = affix_res * scale * (1.0 - pen)
	var comb_amt_res: float = minf(COMBINED_REDUCE_CAP, 1.0 - (1.0 - eff_in_amt) * (1.0 - eff_af_amt))
	var eff_amt: float = amount * (1.0 - comb_amt_res)
	var min_amt: float = amount * 0.20
	if amount >= 0.20:
		min_amt = maxf(min_amt, 0.10)
	eff_amt = minf(amount, maxf(min_amt, eff_amt))
	eff_amt *= TravelEnemyContracts.adjust_slow_mult(zb) * BiomeEnvCombatHooks.get_zombie_slow_mult(zb)

	var eff_in_dur: float = base_dur_res * scale * (1.0 - pen)
	var eff_af_dur: float = (1.0 - ZombieAffix.get_cc_dur_mult(zb)) * scale * (1.0 - pen)
	var comb_dur_res: float = minf(COMBINED_REDUCE_CAP, 1.0 - (1.0 - eff_in_dur) * (1.0 - eff_af_dur))
	var eff_dur: float = duration * (1.0 - comb_dur_res) * BrainTraitService.get_zombie_cc_dur_mult()
	if duration > 0.0:
		eff_dur = minf(duration, maxf(1.0, eff_dur))

	if emit_popup and f_tier >= ZombieCCResistanceCatalog.Tier.R3:
		ZombieCCResistanceUi.try_spawn_resist_popup(zb, "frost")
	return {"applied": eff_amt > 0.0, "amount": eff_amt, "duration": eff_dur, "is_frost": true}


static func adjust_slow_amount(zb: ZombieBase, amount: float, source: String = "frost_direct") -> float:
	return float(resolve_slow(zb, amount, 15.0, source, false).get("amount", 0.0))


static func tick_elite_dr(zb: ZombieBase, delta: float) -> void:
	if zb == null:
		return
	var st: Dictionary = zb.trait_state
	if not st.has("_elite_dr_times") or not (st["_elite_dr_times"] is Array):
		return
	var times: Array = st["_elite_dr_times"] as Array
	if times.is_empty():
		return
	if zb.is_stunned:
		st["_elite_dr_free_t"] = 0.0
		return
	var free_t: float = float(st.get("_elite_dr_free_t", 0.0)) + delta
	if free_t >= ELITE_DR_RESET_SEC:
		times.clear()
		st["_elite_dr_free_t"] = 0.0
	else:
		st["_elite_dr_free_t"] = free_t


static func get_elite_dr_mult(zb: Node) -> float:
	if zb == null or not is_instance_valid(zb) or bool(zb.get("is_boss")) or not is_elite_dr_enabled(zb):
		return 1.0
	if not bool(ZombieCCResistanceCatalog.get_profile(zb)["dr"]):
		return 1.0
	var st: Dictionary = zb.get("trait_state") as Dictionary if zb.get("trait_state") is Dictionary else {}
	var raw_times: Variant = st.get("_elite_dr_times", null)
	if not (raw_times is Array) or (raw_times as Array).is_empty():
		return 1.0
	var times: Array = raw_times as Array
	var cutoff: int = BattleClock.now_ms() - ELITE_DR_WINDOW_MS
	for i: int in range(times.size() - 1, -1, -1):
		if int(times[i]) < cutoff:
			times.remove_at(i)
	if times.is_empty():
		return 1.0
	return 0.80 if times.size() == 1 else 0.55


static func record_elite_dr_hit(zb: Node, source: String) -> void:
	if zb == null or not is_instance_valid(zb) or bool(zb.get("is_boss")) or is_mechanic_stun(source) or not is_elite_dr_enabled(zb):
		return
	if not bool(ZombieCCResistanceCatalog.get_profile(zb)["dr"]):
		return
	var st_v: Variant = zb.get("trait_state")
	if not (st_v is Dictionary):
		return
	var st: Dictionary = st_v as Dictionary
	if not st.has("_elite_dr_times") or not (st["_elite_dr_times"] is Array):
		st["_elite_dr_times"] = []
	(st["_elite_dr_times"] as Array).append(BattleClock.now_ms())
	st["_elite_dr_free_t"] = 0.0


static func resolve_boss_stun_duration(zb: ZombieBase, base_dur: float, source: String, mastery_dur_mult: float) -> float:
	if zb == null or base_dur <= 0.0:
		return 0.0
	var track: String = "frost" if is_frost_stun(source) else "stun"
	var prof: Dictionary = ZombieCCResistanceCatalog.get_profile(zb)
	var tier: int = int(prof[track])
	var boss_mod: float = ZombieCCResistanceCatalog.BOSS_STUN_MOD[tier]
	var scale: float = get_resist_scale(zb)
	var pen: float = get_penetration(track)
	var res_factor: float = 1.0 - (1.0 - boss_mod) * scale * (1.0 - pen)
	var eff: float = base_dur * mastery_dur_mult * res_factor * BrainTraitService.get_zombie_cc_dur_mult() * ZombieAffix.get_cc_dur_mult(zb)
	var floor_s: float = 1.0 if source == "ice_shroom" else 0.6
	eff = minf(base_dur, maxf(floor_s, eff))
	if tier >= ZombieCCResistanceCatalog.Tier.R3:
		ZombieCCResistanceUi.try_spawn_resist_popup(zb, track)
	return eff


static func resolve_non_boss_stun_duration(zb: Node, base_dur: float, source: String, apply_dr: bool = true) -> float:
	if zb == null or base_dur <= 0.0:
		return 0.0
	if is_mechanic_stun(source):
		return base_dur
	var track: String = "frost" if is_frost_stun(source) else "stun"
	var prof: Dictionary = ZombieCCResistanceCatalog.get_profile(zb)
	var tier: int = int(prof[track])
	var scale: float = get_resist_scale(zb)
	var pen: float = get_penetration(track)
	var in_res: float = (1.0 - ZombieCCResistanceCatalog.STUN_DUR_KEEP[tier]) * scale * (1.0 - pen)
	var af_res: float = (1.0 - ZombieAffix.get_cc_dur_mult(zb)) * scale * (1.0 - pen)
	var dr_mult: float = get_elite_dr_mult(zb) if apply_dr else 1.0
	var keep: float = maxf(1.0 - COMBINED_REDUCE_CAP, (1.0 - in_res) * (1.0 - af_res) * dr_mult)
	var eff: float = base_dur * keep * BrainTraitService.get_zombie_cc_dur_mult()
	var floor_s: float = 1.0 if source == "ice_shroom" else 0.6
	eff = minf(base_dur, maxf(floor_s, eff))
	if tier >= ZombieCCResistanceCatalog.Tier.R3 or dr_mult < 0.99:
		ZombieCCResistanceUi.try_spawn_resist_popup(zb, "frost" if (track == "frost" and tier >= ZombieCCResistanceCatalog.Tier.R3) else "stun")
	return eff


static func apply_knockback(zb: Node, dx_px: float, source_kind: String = "regular", max_x: float = 1180.0, allow_digger: bool = false, stop_eating_thresh: float = 8.0) -> float:
	return ZombieCCResistanceEffects.apply_knockback(zb, dx_px, source_kind, max_x, allow_digger, stop_eating_thresh)


static func apply_wind_pushback(zb: ZombieBase, dx: float, stagger_slow: float = 0.0) -> void:
	ZombieCCResistanceEffects.apply_wind_pushback(zb, dx, stagger_slow)


static func is_garlic_divert_blocked(zb: Node) -> bool:
	return ZombieCCResistanceEffects.is_garlic_divert_blocked(zb)


static func apply_vuln_slot(zb: Node, slot_key: String, mult: float, dur_ms: int) -> void:
	ZombieCCResistanceEffects.apply_vuln_slot(zb, slot_key, mult, dur_ms)


static func get_vuln_mult(zb: Node) -> float:
	return ZombieCCResistanceEffects.get_vuln_mult(zb)


static func on_armor_broken(zb: ZombieBase) -> void:
	ZombieCCResistanceEffects.on_armor_broken(zb)
