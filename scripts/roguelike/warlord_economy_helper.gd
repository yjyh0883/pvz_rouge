extends RefCounted
class_name WarlordEconomyHelper

## 战斗狂大脑双轨产阳（攻击汲阳 + 击杀爆球）、三道防膨胀安全阀、999+上限扩容与满槽铸金助手
## 无静态 Autoload 引用，兼容 --script 校验，严守 <=300 行

const NORMAL_MAX_SUN := 9990
const BASE_MAX_SUN := 999
const T1_CAP_BONUS := 301
const T2_CAP_BONUS := 350
const T3_CAP_BONUS := 350

const BASE_HIT_SUN := 2
const T1_HIT_SUN := 3
const ZOMBIE_HIT_ICD_MS := 350
const BASE_RATE_CAP := 14
const T1_RATE_CAP := 18
const T3_RATE_CAP := 22

const OVERFLOW_GOLD_STEP := 25
const OVERFLOW_GOLD_CAP := 25
const EXCLUDED_DMG_TYPES := ["water", "execute", "lava", "weather", "mower"]

static var _sec_bucket_id: int = -1
static var _sec_siphoned: int = 0
static var _wave_siphoned: int = 0
static var _overflow_acc: int = 0
static var _wave_forge_gold: int = 0


static func _tree() -> SceneTree:
	var ml := Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func _gm() -> Node:
	var t := _tree()
	return t.get_first_node_in_group("game_manager") if t else null


static func reset_battle() -> void:
	_sec_bucket_id = -1
	_sec_siphoned = 0
	_wave_siphoned = 0
	_overflow_acc = 0
	_wave_forge_gold = 0


static func get_max_sun_cap(run_data: Node = null) -> int:
	var rd := _rd(run_data)
	if BrainTraitService.get_active_brain_id(rd) != "warlord":
		return NORMAL_MAX_SUN
	var cap := BASE_MAX_SUN
	if BrainLevelTraitService.has_special(rd, "warlord_sun_plus"):
		cap += T1_CAP_BONUS
	if BrainLevelTraitService.has_special(rd, "warlord_elite_bounty"):
		cap += T2_CAP_BONUS
	if BrainLevelTraitService.has_special(rd, "warlord_frenzy"):
		cap += T3_CAP_BONUS
	return cap


static func get_hit_sun_amount(run_data: Node = null) -> int:
	return T1_HIT_SUN if BrainLevelTraitService.has_special(_rd(run_data), "warlord_sun_plus") else BASE_HIT_SUN


static func get_global_rate_cap(run_data: Node = null) -> int:
	var rd := _rd(run_data)
	if BrainLevelTraitService.has_special(rd, "warlord_frenzy"):
		return T3_RATE_CAP
	if BrainLevelTraitService.has_special(rd, "warlord_sun_plus"):
		return T1_RATE_CAP
	return BASE_RATE_CAP


static func get_zombie_siphon_cap(zombie: Node, run_data: Node = null) -> int:
	if zombie == null or zombie.get("zombie_data") == null:
		return 14
	var zd := zombie.get("zombie_data") as ZombieData
	var threat := int(zd.threat_cost) if zd != null else 10
	var cap := clampi(int(round(float(threat) * 1.4)), 12, 120)
	var is_hv := bool(zombie.get("is_boss")) or str(zombie.get("affix_id")) != ""
	if is_hv:
		cap = int(round(float(cap) * 1.5))
		if BrainLevelTraitService.has_special(_rd(run_data), "warlord_elite_bounty"):
			cap *= 2
	return cap


static func calc_kill_drop_sun(zombie: Node, run_data: Node = null) -> int:
	if zombie == null or zombie.get("zombie_data") == null or BossControlService.is_non_farm_summon(zombie):
		return 0
	var rd := _rd(run_data)
	var threat := int((zombie.get("zombie_data") as ZombieData).threat_cost)
	var amt := 10 if threat <= 16 else (20 if threat <= 30 else 35)
	if BrainLevelTraitService.has_special(rd, "warlord_sun_plus"):
		amt = int(round(float(amt) * 1.20))
	var is_hv := bool(zombie.get("is_boss")) or str(zombie.get("affix_id")) != ""
	if is_hv and BrainLevelTraitService.has_special(rd, "warlord_elite_bounty"):
		amt *= 2
	var dtype := str(zombie.get("_last_damage_type"))
	if not bool(zombie.get_meta("_wl_kill_comp_done", false)) and not (dtype in EXCLUDED_DMG_TYPES) and not bool(zombie.get_meta("_skip_warlord_siphon", false)):
		var rem := maxi(0, get_zombie_siphon_cap(zombie, rd) - int(zombie.get_meta("_wl_siphoned", 0)))
		if rem > 0:
			amt += int(round(float(rem) * 0.40))
		zombie.set_meta("_wl_kill_comp_done", true)
	return amt


static func on_zombie_damaged(zombie: Node, dealt_dmg: float, damage_type: String = "normal") -> int:
	if dealt_dmg <= 0.0 or zombie == null or IZombieMode.is_active():
		return 0
	if (damage_type in EXCLUDED_DMG_TYPES) or bool(zombie.get_meta("_skip_warlord_siphon", false)) or bool(zombie.get_meta("boss_summon_no_farm", false)):
		return 0
	var rd := _rd()
	if BrainTraitService.get_active_brain_id(rd) != "warlord":
		return 0
	var gm := _gm()
	if gm == null or int(gm.get("game_state")) != 1:
		return 0
	var now_ms := BattleClock.now_ms()
	var last_ms := int(zombie.get_meta("_wl_hit_ms", -99999))
	if now_ms - last_ms < ZOMBIE_HIT_ICD_MS:
		return 0
	var z_cap := get_zombie_siphon_cap(zombie, rd)
	var z_used := int(zombie.get_meta("_wl_siphoned", 0))
	var z_rem := z_cap - z_used
	if z_rem <= 0:
		return 0
	var sec_id := now_ms / 1000
	if sec_id != _sec_bucket_id:
		_sec_bucket_id = sec_id
		_sec_siphoned = 0
	var sec_rem := get_global_rate_cap(rd) - _sec_siphoned
	if sec_rem <= 0:
		return 0
	var amt := mini(get_hit_sun_amount(rd), mini(z_rem, sec_rem))
	if amt <= 0:
		return 0
	zombie.set_meta("_wl_hit_ms", now_ms)
	zombie.set_meta("_wl_siphoned", z_used + amt)
	_sec_siphoned += amt
	_wave_siphoned += amt
	var gained := BattleSunService.grant_refund(amt)
	var overflow := amt - gained
	if overflow > 0:
		handle_sun_overflow(gm, rd, overflow)
	return gained


static func handle_sun_overflow(_gm_node: Node, run_data: Node, overflow: int) -> int:
	if overflow <= 0:
		return 0
	var rd := _rd(run_data)
	if BrainTraitService.get_active_brain_id(rd) != "warlord":
		return 0
	if not BrainLevelTraitService.has_special(rd, "warlord_frenzy"):
		return 0
	if _wave_forge_gold >= OVERFLOW_GOLD_CAP:
		return 0
	_overflow_acc += overflow
	var gold_gain := mini(OVERFLOW_GOLD_CAP - _wave_forge_gold, _overflow_acc / OVERFLOW_GOLD_STEP)
	if gold_gain > 0:
		_overflow_acc -= gold_gain * OVERFLOW_GOLD_STEP
		_wave_forge_gold += gold_gain
		if rd != null:
			rd.call("add_gold", gold_gain)
	return gold_gain


static func get_wave_forge_gold() -> int:
	return _wave_forge_gold


static func format_hud_capsule(gm: Node, run_data: Node = null) -> Dictionary:
	var rd := _rd(run_data)
	var cap := int(gm.get("max_sun")) if gm != null else get_max_sun_cap(rd)
	var cur := int(gm.get("current_sun")) if gm != null else 0
	var hit_s := get_hit_sun_amount(rd)
	var rate_c := get_global_rate_cap(rd)
	var has_forge := BrainLevelTraitService.has_special(rd, "warlord_frenzy")
	var ratio := float(cur) / maxf(1.0, float(cap))
	var at_cap := cur >= cap
	var txt := "☀ %d/%d · 铸%dG" % [cur, cap, _wave_forge_gold] if (has_forge and (at_cap or _wave_forge_gold > 0)) else ("☀ %d/%d · 已满" % [cur, cap] if at_cap else "☀ %d/%d · 汲+%d" % [cur, cap, hit_s])
	var col := Color(1.0, 0.56, 0.28) if at_cap else (Color(1.0, 0.88, 0.36) if ratio >= 0.80 else Color(0.98, 0.92, 0.62))
	var bcol := Color(0.98, 0.45, 0.22) if at_cap else (Color(0.96, 0.78, 0.24) if ratio >= 0.80 else Color(0.84, 0.66, 0.26))
	var bg := Color(0.24, 0.12, 0.08, 0.94) if at_cap else Color(0.18, 0.14, 0.08, 0.92)
	var forge_line := "\n满槽铸金：%d / %dG（每溢%d☀→1G）" % [_wave_forge_gold, OVERFLOW_GOLD_CAP, OVERFLOW_GOLD_STEP] if has_forge else ""
	var tip := "战斗狂 · 战利阳光上限 %d/%d\n攻击汲阳：+%d☀/次（单僵0.35s冷却 · 全局限%d☀/s）\n本关已汲阳：%d☀ · 击杀额外掉落实体阳光球%s" % [cur, cap, hit_s, rate_c, _wave_siphoned, forge_line]
	var summary := "阳光 %d/%d · 汲+%d☀(%d/s)%s" % [cur, cap, hit_s, rate_c, (" · 铸金%dG" % _wave_forge_gold) if has_forge else ""]
	return {"text": txt, "tooltip": tip, "summary": summary, "color": col, "border": bcol, "bg": bg, "at_cap": at_cap}
