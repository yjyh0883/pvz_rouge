extends RefCounted
class_name ZombieEarlyBossVisuals

## 第一/二幕 T1 首领（铁桶破阵手 / 冰甲守卫）独立 Method 4C 精灵图与状态机视觉（零 Autoload 静态引用）

const IDS: Array[String] = ["frontyard_bucket_breaker", "frost_rime_guard"]

const ARMOR_PARTS := {
	"frontyard_bucket_breaker_dmg1": "frontyard_bucket_breaker_dmg1.png",
	"frontyard_bucket_breaker_dmg2": "frontyard_bucket_breaker_dmg2.png",
	"frontyard_bucket_breaker_broken": "frontyard_bucket_breaker_broken.png",
	"frost_rime_guard_dmg1": "frost_rime_guard_dmg1.png",
	"frost_rime_guard_dmg2": "frost_rime_guard_dmg2.png",
	"frost_rime_guard_broken": "frost_rime_guard_broken.png",
}


static func is_early_humanoid(z: ZombieBase) -> bool:
	return z != null and z.zombie_data != null and (z.zombie_data.zombie_id in IDS)


static func get_layout(base_id: String) -> Dictionary:
	return {
		"pos": Vector2(-4.0, -34.0),
		"scale": Vector2(0.76, 0.76),
		"head_offset": Vector2.ZERO,
		"die_offset": Vector2.ZERO,
		"arm_offset": Vector2(8.0, -24.0),
		"armor_offset": Vector2(-6.0, -70.0),
		"arm_part": "%s_arm.png" % base_id,
		"head_part": "%s_head.png" % base_id,
	}


static func get_armor_part_file(armor_id: String, suffix: String) -> String:
	if not (armor_id in IDS):
		return ""
	var key := "%s_%s" % [armor_id, suffix]
	return str(ARMOR_PARTS.get(key, ""))


static func suffix(z: ZombieBase) -> String:
	var arm := "_armless" if z.arm_dropped else ""
	if z.current_armor_health <= 0.0 or bool(z.trait_state.get("helmet_lost", false)):
		return "_alt" + arm
	var ratio := z.current_armor_health / maxf(1.0, z.zombie_data.armor_health * z.custom_hp_mult)
	var stage := "_dmg2" if ratio < 0.33 else ("_dmg1" if ratio < 0.66 else "")
	return stage + arm


static func action(z: ZombieBase, base: String) -> String:
	return base + suffix(z)


static func sync_damage(z: ZombieBase) -> void:
	if not is_early_humanoid(z) or z.anim_sprite == null or z.anim_sprite.sprite_frames == null:
		return
	var pose := str(z.trait_state.get("early_pose", ""))
	var base := pose if pose in ["slam", "frost", "recover"] else ("eat" if z.is_eating else "walk")
	var name_str := action(z, base)
	var a := z.anim_sprite
	if a.sprite_frames.has_animation(name_str) and str(a.animation) != name_str:
		ZombieDamageVisuals.play_preserve_progress(a, name_str)


static func begin_pose(z: ZombieBase, duration: float) -> void:
	if not is_early_humanoid(z):
		return
	z.trait_state["early_visual_duration"] = duration
	sync_damage(z)
	if z.anim_sprite != null:
		z.anim_sprite.set_frame_and_progress(0, 0.0)


static func tick_pose(z: ZombieBase, remaining: float) -> void:
	if not is_early_humanoid(z) or z.anim_sprite == null or z.anim_sprite.sprite_frames == null:
		return
	sync_damage(z)
	var a := z.anim_sprite
	var count := a.sprite_frames.get_frame_count(a.animation)
	if count <= 0:
		return
	var duration := maxf(0.01, float(z.trait_state.get("early_visual_duration", 1.0)))
	var idx := clampi(floori((1.0 - clampf(remaining / duration, 0.0, 1.0)) * float(count)), 0, count - 1)
	a.set_frame_and_progress(idx, 0.0)


static func spawn_death(z: ZombieBase) -> bool:
	if not is_early_humanoid(z) or z.get_parent() == null or z.anim_sprite == null:
		return false
	var sf := z.anim_sprite.sprite_frames
	if sf == null or not sf.has_animation("die"):
		return false
	var zid := z.zombie_data.zombie_id
	if not z.arm_dropped:
		z.arm_dropped = true
		ZombieDeathFX.spawn_arm_drop(z.get_parent(), z.position, z._get_base_tint(), zid, z.scale)
	if z.current_armor_health > 0.0:
		ZombieDeathFX.spawn_armor_pop(z.get_parent(), z.position, zid, z._get_base_tint(), z.scale)
	var sp := AnimatedSprite2D.new()
	sp.name = "BucketBreakerDeath" if zid == "frontyard_bucket_breaker" else "RimeGuardDeath"
	sp.sprite_frames = sf
	sp.z_index = 4
	sp.position = z.position + z.anim_sprite.position * z.scale
	sp.scale = z.anim_sprite.scale * z.scale
	sp.flip_h = z.anim_sprite.flip_h
	sp.modulate = z._get_base_tint()
	z.get_parent().add_child(sp)
	sp.play("die")
	sp.animation_finished.connect(func() -> void:
		if not is_instance_valid(sp):
			return
		var tw := sp.create_tween()
		tw.tween_interval(0.25)
		tw.tween_property(sp, "modulate:a", 0.0, 0.4)
		tw.tween_callback(sp.queue_free)
	)
	return true
