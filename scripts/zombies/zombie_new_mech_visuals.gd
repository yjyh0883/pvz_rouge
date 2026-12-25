extends RefCounted
class_name ZombieNewMechVisuals

## 9 种新机制僵尸 Method 4C 烘焙动画、专属掉落件、护甲分级破损与瞬态技能调度（零 Autoload 静态引用）

const IDS: Array[String] = [
	"sun_thief", "mirror_magician", "leaf_blower", "fog_sprayer",
	"lightning_rod", "paint_vandal", "cleanser_monk", "pot_mover", "whirlpool_diver",
]

const TRANSIENT_ANIMS: Array[String] = [
	"siphon", "siphon_armless",
	"reflect", "reflect_armless",
	"detonate", "detonate_armless",
	"absorb", "absorb_armless",
	"cleanse", "cleanse_armless",
	"toss", "toss_armless",
	"dive_enter", "dive_enter_armless",
	"dive_exit", "dive_exit_armless",
]

const ARMOR_IDS: Array[String] = ["mirror_magician", "lightning_rod", "cleanser_monk"]

const ARMOR_PARTS := {
	"mirror_magician_dmg1": "mirror_magician_dmg1.png",
	"mirror_magician_dmg2": "mirror_magician_dmg2.png",
	"mirror_magician_broken": "mirror_magician_broken.png",
	"lightning_rod_dmg1": "lightning_rod_dmg1.png",
	"lightning_rod_dmg2": "lightning_rod_dmg2.png",
	"lightning_rod_broken": "lightning_rod_broken.png",
	"cleanser_monk_dmg1": "cleanser_monk_dmg1.png",
	"cleanser_monk_dmg2": "cleanser_monk_dmg2.png",
	"cleanser_monk_broken": "cleanser_monk_broken.png",
}


static func is_new_mech(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and (zb.zombie_data.zombie_id in IDS)


static func is_transient(anim_name: String) -> bool:
	return anim_name in TRANSIENT_ANIMS


static func get_layout(base_id: String) -> Dictionary:
	var pos := Vector2(-8.0, -29.6) if base_id == "fog_sprayer" else Vector2(0.0, -29.6)
	var arm_off := Vector2(-6.0, -14.0)
	var armor_off := Vector2(-12.0, -34.0) if base_id == "mirror_magician" else (Vector2(0.0, -48.0) if base_id in ARMOR_IDS else Vector2.ZERO)
	return {
		"pos": pos,
		"scale": Vector2(0.78, 0.78),
		"head_offset": Vector2(44.0, 14.0),
		"die_offset": Vector2.ZERO,
		"arm_offset": arm_off,
		"armor_offset": armor_off,
		"arm_part": "%s_arm.png" % base_id,
		"head_part": "%s_head.png" % base_id,
	}


static func get_armor_part_file(armor_id: String, suffix: String) -> String:
	if not (armor_id in ARMOR_IDS):
		return ""
	var key := "%s_%s" % [armor_id, suffix]
	return str(ARMOR_PARTS.get(key, ""))


static func get_walk_anim(zb: ZombieBase) -> String:
	if zb == null or zb.zombie_data == null:
		return "walk"
	var zid := zb.zombie_data.zombie_id
	var st := zb.trait_state
	if zid == "paint_vandal" and st.get("painting_cell", null) != null:
		return "paint"
	if zid == "pot_mover" and float(st.get("lift_timer", 0.0)) > 0.0:
		return "lift"
	if zid == "whirlpool_diver" and bool(st.get("dive_submerged", false)):
		return "dive_loop"
	if zid == "leaf_blower" and bool(st.get("blower_detonated", false)):
		return "walk_alt"
	if (zid in ARMOR_IDS) and (zb.armor_broken or zb.current_armor_health <= 0.0):
		return "walk_alt"
	return "walk"


static func get_eat_anim(zb: ZombieBase) -> String:
	if zb == null or zb.zombie_data == null:
		return "eat"
	var zid := zb.zombie_data.zombie_id
	if zid == "leaf_blower" and bool(zb.trait_state.get("blower_detonated", false)):
		return "eat_alt"
	if (zid in ARMOR_IDS) and (zb.armor_broken or zb.current_armor_health <= 0.0):
		return "eat_alt"
	return "eat"


static func play_skill(zb: ZombieBase, base_anim: String, dur: float) -> void:
	if zb == null or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return
	var sf := zb.anim_sprite.sprite_frames
	var target := base_anim
	if zb.arm_dropped and sf.has_animation(base_anim + "_armless"):
		target = base_anim + "_armless"
	if not sf.has_animation(target):
		return
	ZombieMechanicAnimHelper.play_transient_anim(zb, target, dur)


static func on_dive_toggle(zb: ZombieBase, submerged: bool) -> void:
	if zb == null:
		return
	if submerged:
		zb.tint_comp.set_factor("dive", Color(0.78, 0.94, 1.0, 0.94), zb.anim_sprite)
		play_skill(zb, "dive_enter", 0.65)
	else:
		zb.tint_comp.clear_factor("dive", zb.anim_sprite)
		play_skill(zb, "dive_exit", 0.65)


static func resolve_anim(zb: ZombieBase, base_action: String) -> String:
	if zb == null or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return base_action
	var sf := zb.anim_sprite.sprite_frames
	var zid := zb.zombie_data.zombie_id if zb.zombie_data != null else ""
	var arm := "_armless" if zb.arm_dropped else ""
	if zid in ARMOR_IDS:
		var act := "eat" if base_action.begins_with("eat") else "walk"
		if zb.armor_broken or zb.current_armor_health <= 0.0:
			var alt := act + "_alt" + arm
			if sf.has_animation(alt):
				return alt
		var stage := int(zb.armor_damage_stage)
		if stage in [1, 2]:
			var da := "%s_dmg%d%s" % [act, stage, arm]
			if sf.has_animation(da):
				return da
		var plain := act + arm
		return plain if sf.has_animation(plain) else base_action
	var cand := base_action + arm
	return cand if sf.has_animation(cand) else base_action


static func tick(zb: ZombieBase, delta: float) -> void:
	if not is_new_mech(zb) or zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return
	ZombieMechanicAnimHelper.tick_transient_anim(zb, delta, TRANSIENT_ANIMS)
	var rem := float(zb.trait_state.get("trans_anim_t", 0.0))
	if rem > 0.0 or is_transient(str(zb.anim_sprite.animation)):
		return
	var base := get_eat_anim(zb) if zb.is_eating else get_walk_anim(zb)
	var target := ZombieDamageVisuals.get_anim_name(zb, base)
	if zb.anim_sprite.sprite_frames.has_animation(target) and str(zb.anim_sprite.animation) != target:
		ZombieDamageVisuals.play_preserve_progress(zb.anim_sprite, target)
