extends RefCounted
class_name SecretSeedPainful

## 彩蛋①：怕痛的僵尸（零 Autoload 静态引用）
## 全员披甲减伤20%（65%金属锅可被磁力菇吸走 / 35%陶瓷锅不可吸），破甲后进入怕痛状态：
## 普怪承伤250% / 首领140%（软封顶防失控）、啃咬-30%、爆废铁+2G（单场封顶25G/强化45G）。

const METAL_POT_RATIO := 0.65
const NO_ARMOR_ADD_RATIO := 0.60
const EXISTING_ARMOR_MULT := 1.30
const ARMORED_DMG_MULT := 0.80
const BROKEN_DMG_MULT_NORMAL := 2.50
const BROKEN_DMG_MULT_BOSS := 1.40
const BROKEN_BITE_SPEED_MULT := 0.70
const SCRAP_CHANCE_BASE := 0.20
const SCRAP_CHANCE_UPG := 0.40
const SCRAP_GOLD_CAP_BASE := 25
const SCRAP_GOLD_CAP_UPG := 45
const SOFT_CAP_NORMAL := 3.60
const SOFT_CAP_BOSS := 1.85

static var _wave_scrap_gold: int = 0


static func reset_wave_counters() -> void:
	_wave_scrap_gold = 0


static func _rd() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml != null else null


static func _emit_sun(amount: int) -> void:
	var ml := Engine.get_main_loop() as SceneTree
	var eb := ml.root.get_node_or_null("EventBus") if ml != null else null
	if eb != null:
		eb.emit_signal("sun_collected", amount)


static func on_zombie_spawned(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null or not SecretSeedService.has_rule("painful"):
		return
	if zb.zombie_data.zombie_id == "yeti_treasure" or bool(zb.get_meta("secret_painful_init", false)):
		return
	zb.set_meta("secret_painful_init", true)
	if zb.current_armor_health <= 0.0:
		var is_metal := randf() < METAL_POT_RATIO
		var base_hp := maxf(60.0, zb.zombie_data.max_health * zb.custom_hp_mult)
		var added := maxf(50.0, base_hp * NO_ARMOR_ADD_RATIO)
		zb.current_armor_health = added
		zb.set_meta("secret_pot_type", "metal" if is_metal else "ceramic")
		zb.set_meta("secret_painful_init_armor", added)
		SecretSeedVisuals.attach_painful_hat(zb, is_metal)
	else:
		zb.current_armor_health *= EXISTING_ARMOR_MULT
		zb.set_meta("secret_painful_init_armor", zb.current_armor_health)
		if zb.zombie_data.zombie_id in ["bucket", "duck_bucket", "frost_bucket", "screendoor", "football", "ladder"]:
			zb.set_meta("secret_pot_type", "metal")
	if zb.has_method("_update_health_bar"):
		zb.call("_update_health_bar")


static func is_magnet_metal_pot(z: Node) -> bool:
	if z == null or not is_instance_valid(z) or not SecretSeedService.has_rule("painful"):
		return false
	return float(z.get("current_armor_health")) > 0.0 and str(z.get_meta("secret_pot_type", "")) == "metal"


static func get_magnet_digest_mult() -> float:
	return 0.65 if (SecretSeedService.has_rule("painful") and SecretSeedService.has_upgrade("painful_magnet")) else 1.0


static func on_magnet_stripped(_plant: Node, target: Node) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not SecretSeedService.has_rule("painful") or not SecretSeedService.has_upgrade("painful_magnet"):
		return
	_emit_sun(15)
	BuildCombatEngine.apply_stun_to_zombie(target, 1.2, "painful_magnet")


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> float:
	if zb == null or not SecretSeedService.has_rule("painful"):
		return amount
	if zb.current_armor_health > 0.0:
		if damage_type in ["true", "fume", "execute"]:
			return amount
		var scaled := amount * ARMORED_DMG_MULT
		SecretSeedVisuals.sync_painful_hat_damage(zb, zb.current_armor_health - scaled)
		return scaled
	if bool(zb.get_meta("secret_painful_broken", false)):
		return amount * (BROKEN_DMG_MULT_BOSS if zb.is_boss else BROKEN_DMG_MULT_NORMAL)
	return amount


static func clamp_total_vuln_mult(zb: Node, raw_mult: float) -> float:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get_meta("secret_painful_broken", false)):
		return raw_mult
	var cap := SOFT_CAP_BOSS if bool(zb.get("is_boss")) else SOFT_CAP_NORMAL
	return minf(raw_mult, cap)


static func get_bite_cooldown_mult(zb: Node) -> float:
	if zb != null and is_instance_valid(zb) and bool(zb.get_meta("secret_painful_broken", false)):
		return 1.0 / BROKEN_BITE_SPEED_MULT
	return 1.0


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or not SecretSeedService.has_rule("painful"):
		return
	if bool(zb.get_meta("secret_painful_broken", false)):
		return
	zb.set_meta("secret_painful_broken", true)
	SecretSeedVisuals.pop_painful_hat(zb)
	var parent_n := zb.get_parent()
	if parent_n != null and DisplayServer.get_name() != "headless":
		var txt := "我的锅！" if randf() < 0.15 else "好痛！"
		FeedbackFX.spawn_floating_text(parent_n, zb.position + Vector2(0.0, -68.0), txt, Color(1.0, 0.45, 0.32), 16)
	BuildCombatEngine.apply_stun_to_zombie(zb, 0.25, "painful_flinch")
	_try_drop_scrap_gold(zb)
	if SecretSeedService.has_upgrade("painful_shockwave"):
		_trigger_shockwave(zb)


static func _try_drop_scrap_gold(zb: ZombieBase) -> void:
	var cap := SCRAP_GOLD_CAP_UPG if SecretSeedService.has_upgrade("painful_scrap") else SCRAP_GOLD_CAP_BASE
	if _wave_scrap_gold >= cap:
		return
	var chance := SCRAP_CHANCE_UPG if SecretSeedService.has_upgrade("painful_scrap") else SCRAP_CHANCE_BASE
	if randf() > chance:
		return
	var gain := mini(2, cap - _wave_scrap_gold)
	_wave_scrap_gold += gain
	var rd := _rd()
	if rd != null and rd.has_method("add_gold"):
		rd.call("add_gold", gain)
	if zb.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(18.0, -48.0), "+%dG" % gain, Color(1.0, 0.88, 0.32), 14)


static func _trigger_shockwave(zb: ZombieBase) -> void:
	var init_armor := float(zb.get_meta("secret_painful_init_armor", 120.0))
	var dmg := maxf(30.0, init_armor * 0.35)
	if not zb.is_inside_tree():
		return
	if zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.88, 0.92, 1.0, 0.85), 110.0, 0.28)
	for zv in ZombieSpatialCache.get_near_rows(zb.get_tree(), zb.row, 1):
		var o := zv as ZombieBase
		if o != null and is_instance_valid(o) and o.is_active and o != zb and o.position.distance_to(zb.position) <= 110.0:
			o.take_damage(dmg, "fume")
