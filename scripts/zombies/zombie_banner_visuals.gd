extends RefCounted
class_name ZombieBannerVisuals

## Ordinary flag bearer only. Baked death always starts with a missing left arm.
const ID := "baiguling_banner"

static func ensure_armless_death(zb: ZombieBase) -> void:
	if zb == null or zb.is_boss or zb.zombie_data == null or zb.zombie_data.zombie_id != ID or zb.arm_dropped or zb._last_damage_type == "burn":
		return
	zb.arm_dropped = true
	if not zb.is_hidden_in_fog():
		ZombieDeathFX.spawn_arm_drop(zb.get_parent(), zb.position, zb._get_base_tint(), ID, zb.scale)
