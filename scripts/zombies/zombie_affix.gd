extends RefCounted
class_name ZombieAffix

## 僵尸精英词缀系统（中后期强化与精英/首领压迫感）
## 视觉配色、图标与提示文案统一由 UnitBadgeVisuals.AFFIX_META 提供单源定义

const AFFIX_Y_OFFSET := {
	"gargantuar": -136.0,
	"giga_gargantuar": -136.0,
	"pansidong_queen": -116.0,
	"balloon": -112.0,
	"night_sprinter": -110.0,
	"catapult": -106.0,
	"football": -104.0,
	"imp": -62.0,
	"pansidong_spiderling": -66.0,
}


static func roll_affix(act_index: int, local_layer: int, is_elite: bool, is_boss: bool, sub_wave_idx: int, rng: RandomNumberGenerator = null) -> String:
	if is_boss:
		return "giant" if act_index >= 2 else "armored_plus"
	if act_index == 1 and local_layer <= 3 and not is_elite:
		return ""

	var chance := 0.0
	if act_index == 1:
		chance = 0.28 if is_elite else (0.14 + float(sub_wave_idx) * 0.03)
	elif act_index == 2:
		chance = (0.58 if is_elite else 0.38) + float(sub_wave_idx) * 0.04
	else:
		chance = (0.76 if is_elite else 0.55) + float(sub_wave_idx) * 0.04
	var r := rng.randf() if rng != null else randf()
	if r >= clampf(chance, 0.0, 0.85):
		return ""
	var pool: Array[String] = ["frenzied", "armored_plus", "frost_immune"]
	if act_index >= 2 or is_elite or sub_wave_idx >= 3:
		pool.append("giant")
	if act_index >= 2:
		pool.append("tenacious")
		pool.append("vanguard")
	var idx := (rng.randi() % pool.size()) if rng != null else (randi() % pool.size())
	return pool[idx]


static func apply_to_zombie(zb: ZombieBase) -> void:
	if zb == null or zb.affix_id == "" or not UnitBadgeVisuals.AFFIX_META.has(zb.affix_id):
		return
	match zb.affix_id:
		"frenzied":
			zb.speed *= 1.25
			zb.trait_state["affix_bite_mult"] = 0.72
		"armored_plus":
			var bonus := zb.current_armor_health * 0.45 if zb.current_armor_health > 0.0 else (zb.current_health * 0.45)
			zb.current_armor_health += bonus
		"frost_immune":
			zb.trait_state["affix_slow_resist"] = 0.40
		"giant":
			zb.current_health *= 1.35
			if zb.current_armor_health > 0.0:
				zb.current_armor_health *= 1.35
			zb.custom_dmg_mult *= 1.40
			zb.scale *= 1.16
		"tenacious":
			zb.trait_state["affix_cc_dur_mult"] = 0.55
		"vanguard":
			zb.trait_state["affix_secondary_dmg_mult"] = 0.65
			var v_bonus := zb.current_armor_health * 0.25 if zb.current_armor_health > 0.0 else (zb.current_health * 0.25)
			zb.current_armor_health += v_bonus

	zb.set_meta("affix_max_hp", zb.current_health)
	zb.set_meta("affix_max_armor", zb.current_armor_health)
	zb.call("_update_health_bar")
	_attach_badge(zb)
	var bctrl := zb.get_node_or_null("BossFsmController")
	if bctrl != null and bctrl.has_method("sync_max_total_hp"):
		bctrl.call("sync_max_total_hp")


static func get_effective_max_hp(zb: ZombieBase) -> float:
	if zb == null:
		return 1.0
	if zb.has_meta("affix_max_hp"):
		return maxf(1.0, float(zb.get_meta("affix_max_hp", 1.0)))
	var base_hp := zb.zombie_data.max_health * zb.custom_hp_mult if zb.zombie_data else zb.current_health
	return maxf(1.0, base_hp)


static func get_effective_max_total_hp(zb: ZombieBase) -> float:
	if zb == null:
		return 1.0
	var hp := get_effective_max_hp(zb)
	var armor := float(zb.get_meta("affix_max_armor", 0.0)) if zb.has_meta("affix_max_armor") else (zb.zombie_data.armor_health * zb.custom_hp_mult if (zb.zombie_data and zb.zombie_data.is_armored) else 0.0)
	return maxf(1.0, hp + maxf(0.0, armor))


static func get_cc_dur_mult(zb: Node) -> float:
	if zb == null or not is_instance_valid(zb):
		return 1.0
	var st_v: Variant = zb.get("trait_state")
	return float((st_v as Dictionary).get("affix_cc_dur_mult", 1.0)) if st_v is Dictionary else 1.0


static func get_secondary_dmg_mult(zb: Node) -> float:
	if zb == null or not is_instance_valid(zb):
		return 1.0
	var st_v: Variant = zb.get("trait_state")
	return float((st_v as Dictionary).get("affix_secondary_dmg_mult", 1.0)) if st_v is Dictionary else 1.0


const AFFIX_TINTS := {
	"frenzied": Color(1.30, 0.66, 0.62),
	"armored_plus": Color(0.76, 0.90, 1.20),
	"frost_immune": Color(0.68, 1.12, 1.16),
	"giant": Color(1.18, 1.02, 0.68),
	"tenacious": Color(0.96, 0.78, 1.26),
	"vanguard": Color(0.72, 0.86, 1.14),
}
const AFFIX_BAR_COLORS := {
	"frenzied": Color(0.96, 0.22, 0.20),
	"armored_plus": Color(0.36, 0.66, 0.96),
	"frost_immune": Color(0.24, 0.86, 0.88),
	"giant": Color(0.96, 0.72, 0.18),
	"tenacious": Color(0.66, 0.40, 0.92),
	"vanguard": Color(0.32, 0.52, 0.76),
}


static func _attach_badge(zb: ZombieBase) -> void:
	var old := zb.get_node_or_null("AffixBadge")
	if old != null:
		old.queue_free()
	# 融合版风格：词缀不再挂头顶圆章，改用本体语义染色（TintCompositor）+ 血条语义色
	var tint_v: Variant = AFFIX_TINTS.get(zb.affix_id, null)
	if tint_v is Color and zb.anim_sprite != null:
		zb.tint_comp.set_factor("affix", tint_v as Color, zb.anim_sprite)
	if zb.is_boss:
		return
	var bar_col_v: Variant = AFFIX_BAR_COLORS.get(zb.affix_id, null)
	if bar_col_v is Color and zb.health_bar != null:
		var styles := VisualAssets.make_health_bar_styles(bar_col_v as Color)
		zb.health_bar.add_theme_stylebox_override("background", styles["background"])
		zb.health_bar.add_theme_stylebox_override("fill", styles["fill"])
	var total_max := get_effective_max_total_hp(zb)
	var total_cur := zb.current_health + zb.current_armor_health
	UnitLevelPlate.sync_zombie_plate(zb, (not zb._fog_hide_hp_bar) and (total_cur < total_max), total_cur, total_max)
