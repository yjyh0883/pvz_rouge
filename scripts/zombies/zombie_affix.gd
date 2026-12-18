extends RefCounted
class_name ZombieAffix

## 僵尸精英词缀系统（中后期强化与精英/首领压迫感）
## 词缀：frenzied([狂]) / armored_plus([甲]) / frost_immune([抗]) / giant([巨])

const AFFIX_META := {
	"frenzied": {"tag": "狂", "color": Color(1.0, 0.30, 0.25), "desc": "狂暴疾行：移速+25%，啃食速度+38%"},
	"armored_plus": {"tag": "甲", "color": Color(0.55, 0.80, 1.0), "desc": "重装强化：额外+45%护甲"},
	"frost_immune": {"tag": "抗", "color": Color(0.40, 0.96, 0.90), "desc": "抗寒护体：减速抗性+40%"},
	"giant": {"tag": "巨", "color": Color(1.0, 0.82, 0.22), "desc": "巨化体魄：生命与护甲+35%，体型与啃食伤害+40%"},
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
		chance = (0.45 if is_elite else 0.25) + float(sub_wave_idx) * 0.035
	else:
		chance = (0.65 if is_elite else 0.40) + float(sub_wave_idx) * 0.04
	var r := rng.randf() if rng != null else randf()
	if r >= clampf(chance, 0.0, 0.78):
		return ""
	var pool: Array[String] = ["frenzied", "armored_plus", "frost_immune"]
	if act_index >= 2 or is_elite or sub_wave_idx >= 3:
		pool.append("giant")
	var idx := (rng.randi() % pool.size()) if rng != null else (randi() % pool.size())
	return pool[idx]


static func apply_to_zombie(zb: ZombieBase) -> void:
	if zb == null or zb.affix_id == "" or not AFFIX_META.has(zb.affix_id):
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

	zb.set_meta("affix_max_hp", zb.current_health)
	zb.set_meta("affix_max_armor", zb.current_armor_health)
	zb.call("_update_health_bar")
	_attach_badge(zb, AFFIX_META[zb.affix_id] as Dictionary)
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


static func _attach_badge(zb: ZombieBase, meta: Dictionary) -> void:
	var old := zb.get_node_or_null("AffixBadge")
	if old != null:
		old.queue_free()
	var lbl := Label.new()
	lbl.name = "AffixBadge"
	lbl.position = Vector2(-28, -86)
	lbl.size = Vector2(56, 18)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = "[%s]" % str(meta.get("tag", ""))
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", meta.get("color", Color.WHITE))
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	zb.add_child(lbl)
