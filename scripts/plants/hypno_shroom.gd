extends PlantBase
class_name HypnoShroom

## 魅惑菇：被普通僵尸啃食后将其魅惑为友方单位调头作战；首领免疫魅惑不扣血仅眩晕，巨人/载具等免疫魅惑改为重创并眩晕

const BOSS_IDS: Array[String] = [
	"dr_zomboss", "baiguling_lord", "red_eye_tyrant", "pansidong_queen",
]
const BOSS_TRAITS: Array[String] = [
	"dr_zomboss", "bone_lord_blade", "tyrant_dual_mace", "queen_web",
]
const CHARM_IMMUNE_IDS: Array[String] = [
	"dr_zomboss", "baiguling_lord", "red_eye_tyrant", "pansidong_queen", "disco_dancing",
]
const CHARM_IMMUNE_TRAITS: Array[String] = [
	"dr_zomboss", "bone_lord_blade", "tyrant_dual_mace", "queen_web",
	"early_boss_sample", "disco_groove", "ice_crusher", "gargantuar_smash", "catapult_siege",
]

var _triggered: bool = false


static func is_boss_target(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	if bool(zb.get("is_boss")) or zb.get_node_or_null("BossFsmController") != null:
		return true
	if zb.has_meta("boss_level") or zb.has_meta("bone_marshal_boss") or ZombossBattleController.is_zomboss(zb):
		return true
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	return zd != null and (zd.zombie_id in BOSS_IDS or zd.trait_id in BOSS_TRAITS)


static func is_charm_immune(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return true
	if is_boss_target(zb):
		return true
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	if zd != null:
		if zd.zombie_id in CHARM_IMMUNE_IDS or EarlyBossCatalog.is_sample(zd.zombie_id) or zd.trait_id in CHARM_IMMUNE_TRAITS:
			return true
	return false


func take_damage(amount: float, source_zombie: Node = null) -> void:
	if _triggered or not is_active:
		return
	if source_zombie != null and is_instance_valid(source_zombie) and bool(source_zombie.get("is_active")) and bool(source_zombie.get_meta("_is_real_bite", false)):
		_trigger_charm(source_zombie)
		return
	super.take_damage(amount, source_zombie)


static func _read_float(obj: Object, prop: String, fallback: float = 0.0) -> float:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	return float(v) if (v is float or v is int) else fallback


func _trigger_charm(zb: Node) -> void:
	_triggered = true
	Sfx.play("hypno_charm", 0.06, -2.0)
	var parent_node := get_parent()
	if is_charm_immune(zb):
		if not is_boss_target(zb) and zb.has_method("take_damage"):
			EarlyBossCombat.capped_hit(zb, 600.0 * (1.35 if star_level >= 3 else 1.0), "magic", EarlyBossCombat.ASH_CAP)
		if is_instance_valid(zb) and bool(zb.get("is_active")) and zb.has_method("apply_stun"):
			zb.call("apply_stun", 2.8 if star_level >= 3 else 1.8, "hypno")
		if parent_node != null:
			var fx_pos: Vector2 = (zb as Node2D).position if zb is Node2D else position
			FeedbackFX.spawn_ring_burst(parent_node, fx_pos, Color(0.95, 0.45, 0.92, 0.88), 56.0, 0.34)
	else:
		var arm_b: float = maxf(0.0, _read_float(zb, "current_armor_health", 0.0))
		var hp_b: float = maxf(0.0, _read_float(zb, "current_health", 0.0))
		if parent_node != null:
			var hp: float = maxf(240.0, hp_b + arm_b) * (1.4 if star_level >= 3 else 1.0)
			var dmg: float = (55.0 if star_level >= 3 else 40.0)
			var spd: float = clampf(_read_float(zb, "speed", 48.0), 30.0, 80.0)
			var unit := CharmedZombieUnit.new()
			unit.position = (zb as Node2D).position if zb is Node2D else position
			unit.setup_from_zombie(zb, hp, dmg, spd, grid_pos.y)
			parent_node.add_child(unit)
			FeedbackFX.spawn_ring_burst(parent_node, unit.position, Color(0.95, 0.45, 0.92, 0.88), 52.0, 0.34)
		zb.set("current_armor_health", 0.0)
		zb.set("current_health", 0.0)
		zb.set("_last_damage_type", "swallow")
		BattleMetricsService.record_damage(zb, arm_b, hp_b, "swallow", false)
		if zb.has_method("die"):
			zb.call("die")
		else:
			zb.set("is_active", false)
			ZombieSpatialCache.invalidate()
			zb.queue_free()
	var grid := _get_grid_manager()
	if grid != null:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	is_active = false
	queue_free()
