extends RefCounted
class_name ZombieControlHelper

## 饰品眩晕 / 真实动作打断 / 安全受控击退统一助手（零 Autoload 静态引用）

const HEAVY_TRAITS: Array[String] = ["gargantuar_smash", "ice_crusher", "catapult_siege"]
const HEAVY_IDS: Array[String] = ["gargantuar", "giga_gargantuar", "zomboni", "catapult"]
const VEHICLE_KB_IMMUNE_TRAITS: Array[String] = ["ice_crusher", "catapult_siege"]
const VEHICLE_KB_IMMUNE_IDS: Array[String] = ["zomboni", "catapult"]
const GLOBAL_STUN_GRACE_SEC := 0.75
const MIN_KNOCKBACK_X := 174.0
const MAX_KNOCKBACK_X := 1180.0


static func _trait_id(zb: Node) -> String:
	if zb == null or not is_instance_valid(zb):
		return ""
	var zd: Resource = zb.get("zombie_data") as Resource
	return str(zd.get("trait_id")) if zd != null else ""


static func _zombie_id(zb: Node) -> String:
	if zb == null or not is_instance_valid(zb):
		return ""
	var zd: Resource = zb.get("zombie_data") as Resource
	return str(zd.get("zombie_id")) if zd != null else ""


static func is_heavy_or_vehicle(zb: Node) -> bool:
	return (_trait_id(zb) in HEAVY_TRAITS) or (_zombie_id(zb) in HEAVY_IDS)


static func is_vehicle_knockback_immune(zb: Node) -> bool:
	return (_trait_id(zb) in VEHICLE_KB_IMMUNE_TRAITS) or (_zombie_id(zb) in VEHICLE_KB_IMMUNE_IDS)


static func stamp_global_stun_lock(zb: Node, eff_dur: float) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var lock_until: int = BattleClock.now_ms() + int(round((maxf(0.0, eff_dur) + GLOBAL_STUN_GRACE_SEC) * 1000.0))
	var prev: int = int(zb.get_meta("global_stun_lock_until_ms", 0))
	zb.set_meta("global_stun_lock_until_ms", maxi(prev, lock_until))


static func try_consume_cc_shield(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	var charges: int = int(zb.get_meta("asc_cc_shield", 0))
	if charges <= 0:
		return false
	zb.set_meta("asc_cc_shield", charges - 1)
	if zb is Node2D and zb.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(zb.get_parent(), (zb as Node2D).position + Vector2(0.0, -56.0), "免控护盾", Color(0.76, 0.88, 1.0), 14)
	return true


static func apply_trinket_stun(zb: Node, base_dur: float, source: String, per_source_icd_sec: float = 5.0, interrupt_action: bool = true) -> bool:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")) or base_dur <= 0.0:
		return false
	if ZombieDiggerTraits.is_underground(zb):
		return false
	if try_consume_cc_shield(zb):
		return false
	var now_ms: int = BattleClock.now_ms()
	if bool(zb.get("is_stunned")):
		return false
	if now_ms < int(zb.get_meta("global_stun_lock_until_ms", 0)):
		return false
	if now_ms < int(zb.get_meta("trinket_stun_immune_until_ms", 0)):
		return false
	var icd_key: String = "trinket_icd_" + source
	if per_source_icd_sec > 0.0 and now_ms < int(zb.get_meta(icd_key, 0)):
		return false

	var is_boss: bool = bool(zb.get("is_boss"))
	var dur_mult: float = 1.0
	var min_dur: float = 0.0
	var imm_sec: float = 4.5
	if is_boss:
		dur_mult = 0.30
		min_dur = 0.30 if interrupt_action else 0.0
		imm_sec = 10.0
	elif is_heavy_or_vehicle(zb):
		dur_mult = 0.50
		min_dur = 0.35
		imm_sec = 5.0

	var st_v: Variant = zb.get("trait_state")
	var cc_mult: float = float((st_v as Dictionary).get("affix_cc_dur_mult", 1.0)) if st_v is Dictionary else 1.0
	var eff_dur: float = minf(base_dur, maxf(min_dur, base_dur * dur_mult * cc_mult))

	zb.set("is_stunned", true)
	zb.set_meta("stun_source", source)
	zb.set("stun_timer", maxf(float(zb.get("stun_timer")), eff_dur))
	zb.set_meta("trinket_stun_immune_until_ms", now_ms + int(round((eff_dur + imm_sec) * 1000.0)))
	if per_source_icd_sec > 0.0:
		zb.set_meta(icd_key, now_ms + int(round(per_source_icd_sec * 1000.0)))
	stamp_global_stun_lock(zb, eff_dur)

	ZombieCCVisuals.sync_stun_visual(zb)
	var acro_s: Script = load("res://scripts/zombies/zombie_acrobat_traits.gd") as Script
	if acro_s != null:
		acro_s.call("on_stun", zb, source)
	if interrupt_action:
		interrupt_zombie_action(zb)
	return true


static func interrupt_zombie_action(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	if bool(zb.get("is_eating")) and zb.has_method("_stop_eating"):
		zb.call("_stop_eating")
	var tr: String = _trait_id(zb)
	var st_v: Variant = zb.get("trait_state")
	if not (st_v is Dictionary):
		return false
	var st: Dictionary = st_v as Dictionary
	var cancelled: bool = false

	if tr == "gargantuar_smash":
		if bool(st.get("smashing", false)) and not bool(st.get("smash_hit", false)):
			st["smashing"] = false
			st["smash_timer"] = 0.0
			cancelled = true
		if bool(st.get("throwing", false)) and not bool(st.get("imp_spawned", false)):
			st["throwing"] = false
			st["throw_timer"] = 0.0
			st["imp_thrown"] = false
			cancelled = true
	elif tr == "catapult_siege":
		if bool(st.get("shooting", false)) and not bool(st.get("shoot_fired", false)):
			st["shooting"] = false
			st["shoot_release_t"] = 0.0
			st["shoot_anim_t"] = 0.0
			st["shoot_cd"] = maxf(float(st.get("shoot_cd", 0.0)), 2.2)
			cancelled = true
	elif tr in ["dance_summon", "disco_groove"]:
		if bool(st.get("summoning", false)):
			st["summoning"] = false
			st["summon_anim_timer"] = 0.0
			st["summon_cd"] = maxf(float(st.get("summon_cd", 0.0)), 5.0)
			cancelled = true
	elif tr == "jack_boom":
		if bool(st.get("opening", false)):
			st["opening"] = false
			st["open_timer"] = 0.0
			st["fuse"] = maxf(float(st.get("fuse", 0.0)), 3.2)
			cancelled = true
	elif tr == "ice_crusher":
		var prev_cd: float = float(st.get("crush_cd", 0.0))
		if prev_cd < 0.85:
			st["crush_cd"] = 0.85
			cancelled = true
	elif tr == "bone_acolyte":
		var was_casting: bool = bool(st.get("casting", false))
		ZombieBoneAcolyte.cancel_cast(zb)
		if was_casting:
			cancelled = true

	if cancelled:
		var sp: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D
		if sp != null and sp.sprite_frames != null and sp.sprite_frames.has_animation("walk"):
			var w_anim: String = ZombieDamageVisuals.get_anim_name(zb, "walk")
			if sp.sprite_frames.has_animation(w_anim):
				sp.play(w_anim)
	return cancelled


static func apply_controlled_knockback(zb: Node, dx_px: float, allow_digger: bool = false) -> float:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")) or dx_px <= 0.0:
		return 0.0
	if not (zb is Node2D) or ZombieDiggerTraits.is_underground(zb):
		return 0.0
	if bool(zb.get("is_boss")) or ZombieAcrobatTraits.is_knockback_immune(zb) or is_vehicle_knockback_immune(zb):
		return 0.0
	var tr: String = _trait_id(zb)
	if tr == "digger_tunnel" and not allow_digger:
		return 0.0
	var mult: float = 0.30 if (tr == "gargantuar_smash" or _zombie_id(zb) in ["gargantuar", "giga_gargantuar"]) else 1.0
	var eff_dx: float = dx_px * mult
	var z2d: Node2D = zb as Node2D
	var old_x: float = z2d.position.x
	var new_x: float = clampf(old_x + eff_dx, MIN_KNOCKBACK_X, MAX_KNOCKBACK_X)
	z2d.position.x = new_x
	if eff_dx >= 8.0 and bool(zb.get("is_eating")) and zb.has_method("_stop_eating"):
		zb.call("_stop_eating")
	return new_x - old_x
