extends RefCounted
class_name IZombiePotionCombat

const SPEED_CAP: float = 2.2
const SHIELD: StringName = &"iz_potion_shield"
const RAGE: StringName = &"iz_potion_rage"
const FATIGUE: StringName = &"iz_potion_fatigue"
const CLOAK: StringName = &"iz_potion_cloak"
const CATALYST: StringName = &"iz_potion_catalyst"
const SUN_MARK: StringName = &"iz_potion_sun_mark"
const BITING: StringName = &"iz_potion_biting"
const RAGE_TIME: float = 5.0
const FATIGUE_TIME: float = 2.0
const CLOAK_TIME: float = 3.5
const CATALYST_TIME: float = 6.0


static func apply_to_zombie(zombie: Node, id: String) -> void :
	var speed: FactorComposer = zombie.get("speed_factors") as FactorComposer
	match id:
		IZombiePotionCatalog.RAGE:
			zombie.remove_meta(FATIGUE)
			speed.clear_factor(FATIGUE)
			zombie.set_meta(RAGE, RAGE_TIME)
			speed.set_factor(RAGE, 1.4)
			_tint(zombie, RAGE, Color(1.2, 0.78, 0.62))
		IZombiePotionCatalog.GEL:
			zombie.set_meta(SHIELD, maxf(220.0, float(zombie.get_meta(SHIELD, 0.0))))
			_tint(zombie, SHIELD, Color(0.77, 1.15, 1.18))
			_clear_ice(zombie, speed)
		IZombiePotionCatalog.CLOAK:
			zombie.set_meta(CLOAK, CLOAK_TIME * (0.5 if _zombie_id(zombie) == "balloon" else 1.0))
			_tint(zombie, CLOAK, Color(0.83, 0.8, 1.15, 0.37))
		IZombiePotionCatalog.ELIXIR:
			var maximum: float = _max_hp(zombie)
			zombie.set("current_health", minf(maximum, float(zombie.get("current_health")) + maximum * 0.45))
			zombie.set_meta(SUN_MARK, true)
			zombie.call("_update_health_bar")
		IZombiePotionCatalog.CATALYST:
			zombie.set_meta(CATALYST, CATALYST_TIME)
			speed.set_factor(CATALYST, 1.3)
			_tint(zombie, CATALYST, Color(1.14, 0.99, 0.62))


static func tick(zombie: Node, delta: float) -> void :
	for mk: StringName in [&"iz_star2_dr_t", &"iz_para_immune_t"]:
		if zombie.has_meta(mk):
			var rem_m: float = float(zombie.get_meta(mk, 0.0)) - delta
			if rem_m <= 0.0: zombie.remove_meta(mk)
			else: zombie.set_meta(mk, rem_m)
	var fatigue_delta: float = delta
	if zombie.has_meta(RAGE):
		var remaining: float = _remaining(zombie, RAGE) - delta
		if remaining <= 0.0:
			_clear_effect(zombie, RAGE)
			zombie.set_meta(FATIGUE, FATIGUE_TIME)
			(zombie.get("speed_factors") as FactorComposer).set_factor(FATIGUE, 0.8)
			fatigue_delta = - remaining
		else:
			zombie.set_meta(RAGE, remaining)
	if zombie.has_meta(FATIGUE):
		_tick_effect(zombie, FATIGUE, fatigue_delta)
	if zombie.has_meta(CLOAK):
		if bool(zombie.get("is_eating")):
			reveal(zombie)
		else:
			_tick_effect(zombie, CLOAK, delta)
	if zombie.has_meta(CATALYST):
		var remaining: float = _remaining(zombie, CATALYST)
		var updated: float = maxf(0.0, remaining - delta)
		var elapsed_seconds: int = ceili(remaining) - ceili(updated)
		if elapsed_seconds > 0:
			var hp: float = float(zombie.get("current_health"))
			zombie.set("current_health", maxf(minf(hp, 1.0), hp - _max_hp(zombie) * 0.06 * elapsed_seconds))
			zombie.call("_update_health_bar")
		_tick_effect(zombie, CATALYST, delta)


static func bite_speed(zombie: Node) -> float:
	return 1.5 if zombie.has_meta(RAGE) else 1.0


static func bite_plant(zombie: Node, plant: Node, damage: float) -> void :
	if zombie == null or not is_instance_valid(zombie) or plant == null or not is_instance_valid(plant):
		return
	if zombie.has_meta(SUN_MARK) or IZombieMode.is_active():
		zombie.set_meta(BITING, true)
	if ZombieCanalCombatVisuals.is_armored_melee_strike(zombie):
		zombie.remove_meta("_is_real_bite")
	else:
		zombie.set_meta("_is_real_bite", true)
	var hp_before: float = float(plant.get("current_health"))
	plant.call("take_damage", damage, zombie)
	var actual_loss: float = maxf(0.0, hp_before - (maxf(0.0, float(plant.get("current_health"))) if is_instance_valid(plant) else 0.0))
	SecretSeedVampire.on_bite_dealt(zombie, plant, actual_loss)
	if is_instance_valid(zombie):
		zombie.remove_meta("_is_real_bite")
		if zombie.has_meta(BITING):
			zombie.remove_meta(BITING)


static func reveal(zombie: Node) -> void :
	if zombie.has_meta(CLOAK):
		_clear_effect(zombie, CLOAK)


static func is_cloaked(zombie: Node) -> bool:
	return is_instance_valid(zombie) and zombie.has_meta(CLOAK) and not bool(zombie.get("is_eating"))


static func absorb(zombie: Node, amount: float) -> float:
	if amount <= 0.0:
		return amount
	if zombie.has_meta("iz_balloon_wind_shield"):
		zombie.remove_meta("iz_balloon_wind_shield")
		if zombie.get_parent() != null and zombie is Node2D:
			FeedbackFX.spawn_hit_spark(zombie.get_parent(), (zombie as Node2D).position + Vector2(0.0, -24.0), Color(0.68, 0.94, 1.0))
		return 0.0
	if float(zombie.get_meta("iz_star2_dr_t", 0.0)) > 0.0:
		amount *= 0.10
	if not zombie.has_meta(SHIELD):
		return amount
	var shield: float = _remaining(zombie, SHIELD)
	if amount < shield:
		zombie.set_meta(SHIELD, shield - amount)
		return 0.0
	_clear_effect(zombie, SHIELD)
	return amount - shield


static func consume_mark(zombie: Node, key: StringName) -> bool:
	if not is_instance_valid(zombie) or not zombie.has_meta(key):
		return false
	_clear_effect(zombie, key)
	return true


static func _tick_effect(zombie: Node, key: StringName, delta: float) -> void :
	var remaining: float = _remaining(zombie, key) - delta
	if remaining <= 0.0:
		_clear_effect(zombie, key)
	else:
		zombie.set_meta(key, remaining)


static func _remaining(zombie: Node, key: StringName) -> float:
	return float(zombie.get_meta(key, 0.0))


static func _clear_ice(zombie: Node, speed: FactorComposer) -> void :
	zombie.set("is_slowed", false)
	zombie.set("slow_timer", 0.0)
	zombie.set("slow_amount", 0.0)
	speed.clear_factor("slow")
	(zombie.get("tint_comp") as TintCompositor).clear_factor("slow", zombie.get("anim_sprite"))
	if str(zombie.get_meta("stun_source", "")).begins_with("ice"):
		zombie.set("is_stunned", false)
		zombie.set("stun_timer", 0.0)
		zombie.remove_meta("stun_source")
		ZombieCCVisuals.sync_stun_visual(zombie)
	zombie.call("_sync_anim_speed")


static func _zombie_id(zombie: Node) -> String:
	var data: Resource = zombie.get("zombie_data") as Resource
	return str(data.get("zombie_id"))


static func _max_hp(zombie: Node) -> float:
	var data: Resource = zombie.get("zombie_data") as Resource
	return float(zombie.get_meta("affix_max_hp", float(data.get("max_health")) * float(zombie.get("custom_hp_mult"))))


static func _tint(zombie: Node, key: StringName, color: Color) -> void :
	(zombie.get("tint_comp") as TintCompositor).set_factor(key, color, zombie.get("anim_sprite"))


static func _clear_effect(zombie: Node, key: StringName) -> void :
	zombie.remove_meta(key)
	(zombie.get("speed_factors") as FactorComposer).clear_factor(key)
	(zombie.get("tint_comp") as TintCompositor).clear_factor(key, zombie.get("anim_sprite"))
