extends RefCounted
class_name ZombieCCResistanceCatalog

## Boss 与精英控制抗性静态配置表与体型判定（零 Autoload 静态引用）

enum Tier { R0 = 0, R1 = 1, R2 = 2, R3 = 3, R4 = 4 }

const SLOW_AMT_KEEP: Array[float] = [1.00, 0.80, 0.65, 0.40, 0.25]
const SLOW_DUR_KEEP: Array[float] = [1.00, 0.75, 0.55, 0.40, 0.30]
const STUN_DUR_KEEP: Array[float] = [1.00, 0.75, 0.55, 0.40, 0.25]
const DISP_KEEP: Array[float] = [1.00, 0.75, 0.50, 0.25, 0.10]
const BOSS_STUN_MOD: Array[float] = [1.00, 0.95, 0.85, 0.75, 0.65]

const VEHICLE_UNSWALLOWABLE_IDS: Array[String] = ["zomboni", "catapult", "frost_ice_roller"]
const GIANT_UNSWALLOWABLE_IDS: Array[String] = ["gargantuar", "giga_gargantuar", "baiguling_lord", "red_eye_tyrant"]
const GARLIC_CRUSH_ALWAYS_IDS: Array[String] = ["zomboni", "catapult"]
const UNSWALLOWABLE_TRAITS: Array[String] = ["ice_crusher", "catapult_siege", "gargantuar_smash", "dr_zomboss"]


static func is_armored_alive(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	return not bool(zb.get("armor_broken")) and float(zb.get("current_armor_health")) > 0.0


static func is_unswallowable(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return true
	if bool(target.get("is_boss")):
		return true
	var zd: Resource = target.get("zombie_data") as Resource
	if zd == null:
		return false
	var zid: String = str(zd.get("zombie_id"))
	var tr: String = str(zd.get("trait_id"))
	return zid == "dr_zomboss" or (zid in VEHICLE_UNSWALLOWABLE_IDS) or (zid in GIANT_UNSWALLOWABLE_IDS) or (tr in UNSWALLOWABLE_TRAITS)


static func _make_profile(frost: int = 0, stun: int = 0, disp: int = 0, dr: bool = false, legacy_slow_mult: float = -1.0) -> Dictionary:
	return {
		"frost": frost,
		"stun": stun,
		"disp": disp,
		"dr": dr,
		"legacy_slow_mult": legacy_slow_mult,
		"special_mode": "",
		"unswallowable": false,
		"garlic_block": false,
		"garlic_crush": false,
		"break_drop_text": "",
	}


static func get_static_profile(zombie_id: String, is_boss: bool = false, armored: bool = true, enraged: bool = false, trait_id: String = "") -> Dictionary:
	var out: Dictionary = _make_profile()
	if zombie_id == "dr_zomboss" or trait_id == "dr_zomboss":
		out["special_mode"] = "zomboss"
		out["unswallowable"] = true
		out["garlic_block"] = true
		out["disp"] = Tier.R4
		return out

	match zombie_id:
		"pansidong_queen":
			out["frost"] = Tier.R1
			out["stun"] = Tier.R1
			out["disp"] = Tier.R2
			out["garlic_block"] = true
			out["unswallowable"] = is_boss
		"baiguling_banner":
			if is_boss:
				out["frost"] = Tier.R2
				out["stun"] = Tier.R2
				out["disp"] = Tier.R3
				out["garlic_block"] = true
				out["unswallowable"] = true
			else:
				out["legacy_slow_mult"] = 0.50
		"baiguling_lord":
			out["frost"] = Tier.R2
			out["stun"] = Tier.R2 if armored else Tier.R1
			out["disp"] = Tier.R3 if armored else Tier.R2
			out["garlic_block"] = true
			out["unswallowable"] = true
			out["break_drop_text"] = "稳重降低"
		"red_eye_tyrant":
			out["frost"] = Tier.R2
			out["stun"] = Tier.R3
			out["disp"] = Tier.R4
			out["garlic_block"] = true
			out["unswallowable"] = true
		"frost_ice_roller":
			out["frost"] = Tier.R4 if armored else Tier.R2
			out["stun"] = Tier.R2 if armored else Tier.R1
			out["disp"] = Tier.R4 if armored else Tier.R2
			out["dr"] = not is_boss
			out["garlic_crush"] = armored
			out["unswallowable"] = true
			out["break_drop_text"] = "寒抗降低"
		"zomboni":
			out["frost"] = Tier.R3
			out["stun"] = Tier.R1
			out["disp"] = Tier.R4
			out["dr"] = not is_boss
			out["garlic_crush"] = true
			out["garlic_block"] = true
			out["unswallowable"] = true
		"frost_rime_guard":
			out["frost"] = Tier.R3 if armored else Tier.R1
			out["stun"] = Tier.R1
			out["disp"] = Tier.R2 if armored else Tier.R1
			out["dr"] = not is_boss
			out["break_drop_text"] = "寒抗降低"
		"frontyard_bucket_breaker":
			out["frost"] = Tier.R0
			out["stun"] = Tier.R2 if armored else Tier.R1
			out["disp"] = Tier.R2 if armored else Tier.R1
			out["dr"] = not is_boss
			out["break_drop_text"] = "稳重解除"
		"frontyard_tackle_captain":
			out["frost"] = Tier.R1
			out["stun"] = Tier.R1
			out["disp"] = Tier.R3
			out["dr"] = not is_boss
			out["garlic_block"] = true
		"football":
			out["legacy_slow_mult"] = 0.50
			out["stun"] = Tier.R1
			out["disp"] = Tier.R2
		"catapult":
			out["frost"] = Tier.R2
			out["stun"] = Tier.R1
			out["disp"] = Tier.R4
			out["dr"] = not is_boss
			out["garlic_crush"] = true
			out["garlic_block"] = true
			out["unswallowable"] = true
		"gargantuar":
			out["frost"] = Tier.R2
			out["stun"] = Tier.R2
			out["disp"] = Tier.R3
			out["dr"] = not is_boss
			out["garlic_block"] = true
			out["unswallowable"] = true
		"giga_gargantuar":
			out["frost"] = Tier.R2
			out["stun"] = Tier.R3
			out["disp"] = Tier.R4
			out["dr"] = not is_boss
			out["garlic_block"] = true
			out["unswallowable"] = true
		"canal_sailor":
			out["frost"] = Tier.R1
			out["stun"] = Tier.R2 if armored else Tier.R1
			out["disp"] = Tier.R3 if armored else Tier.R1
			out["dr"] = not is_boss
			out["garlic_block"] = armored
			out["break_drop_text"] = "稳重解除"
		"disco_dancing":
			out["frost"] = Tier.R1
			out["stun"] = Tier.R1
			out["disp"] = Tier.R2
		"newspaper":
			if enraged:
				out["frost"] = Tier.R1
				out["stun"] = Tier.R1
				out["disp"] = Tier.R1
		"frost_bucket", "frost_cone":
			out["frost"] = Tier.R1
		"ladder":
			if armored:
				out["frost"] = Tier.R1
				out["disp"] = Tier.R2
				out["break_drop_text"] = "稳重解除"
		"pansidong_guard", "pansidong_cocoon":
			out["frost"] = Tier.R1
			out["disp"] = Tier.R2
		"imp":
			out["legacy_slow_mult"] = 0.70
		"night_sprinter", "canal_diver", "rainforest_scout", "pansidong_scout":
			out["legacy_slow_mult"] = 0.50
		"garden_lantern":
			if armored:
				out["legacy_slow_mult"] = 0.35
		"pansidong_spiderling":
			out["legacy_slow_mult"] = 0.65
		_:
			# Fallback by trait for custom/variant resources
			if trait_id == "ice_crusher":
				out["frost"] = Tier.R3; out["stun"] = Tier.R1; out["disp"] = Tier.R4; out["dr"] = not is_boss; out["garlic_crush"] = true; out["unswallowable"] = true
			elif trait_id == "catapult_siege":
				out["frost"] = Tier.R2; out["stun"] = Tier.R1; out["disp"] = Tier.R4; out["dr"] = not is_boss; out["garlic_crush"] = true; out["unswallowable"] = true
			elif trait_id == "gargantuar_smash":
				out["frost"] = Tier.R2; out["stun"] = Tier.R2; out["disp"] = Tier.R3; out["dr"] = not is_boss; out["unswallowable"] = true
			elif trait_id == "queen_web":
				out["frost"] = Tier.R1; out["stun"] = Tier.R1; out["disp"] = Tier.R2
			elif trait_id == "agile_imp":
				out["legacy_slow_mult"] = 0.70
			elif trait_id in ["night_haste", "heavy_charge", "brass_deep", "jungle_agile", "silk_stride", "soul_haste"]:
				out["legacy_slow_mult"] = 0.50
			elif trait_id == "bronze_guard" and armored:
				out["legacy_slow_mult"] = 0.35
			elif trait_id == "spider_dart":
				out["legacy_slow_mult"] = 0.65

	out["unswallowable"] = bool(out["unswallowable"]) or is_boss
	out["garlic_block"] = bool(out["garlic_block"]) or is_boss or int(out["disp"]) >= Tier.R3
	return out


static func get_profile(zb: Node) -> Dictionary:
	if zb == null or not is_instance_valid(zb):
		return _make_profile()
	var zd: Resource = zb.get("zombie_data") as Resource
	var zid: String = str(zd.get("zombie_id")) if zd != null else ""
	var tr: String = str(zd.get("trait_id")) if zd != null else ""
	var is_b: bool = bool(zb.get("is_boss"))
	var st_v: Variant = zb.get("trait_state")
	var st: Dictionary = st_v as Dictionary if st_v is Dictionary else {}
	var armored: bool = is_armored_alive(zb)
	if zid == "ladder" or tr == "ladder_place":
		armored = armored and not bool(st.get("ladder_placed", false))
	var enraged: bool = bool(zb.get("is_enraged"))
	var prof: Dictionary = get_static_profile(zid, is_b, armored, enraged, tr)
	if tr == "bobsled_slide" and armored and (zb is ZombieBase) and ZombieGadgetHelper.is_on_ice(zb as ZombieBase):
		prof["special_mode"] = "bobsled_ice"
	if float(st.get("cleanse_immune_timer", 0.0)) > 0.0:
		prof["special_mode"] = "cleanser"
	if float(st.get("lantern_buff_t", 0.0)) > 0.0:
		prof["frost"] = maxi(int(prof["frost"]), Tier.R2)
		var lsm: float = float(prof["legacy_slow_mult"])
		if lsm >= 0.0:
			var r2_keep: float = SLOW_AMT_KEEP[Tier.R2]
			if r2_keep < lsm:
				prof["legacy_slow_mult"] = -1.0
	return prof
