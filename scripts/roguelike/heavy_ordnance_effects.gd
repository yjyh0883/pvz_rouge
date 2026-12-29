extends RefCounted
class_name HeavyOrdnanceEffects

## 重装弹道战斗副作用辅助：破片溅射、重炮制退器近距减速击退、投手短眩晕、防御抗碾压与微重力压制（零 Autoload 静态引用）

const KB_ICD_MS: int = 1500
const STUN_ICD_SEC: float = 2.6
const TORCH_SHRAPNEL_DAMP: float = 0.60
const SHRAPNEL_ARMOR_MULT: float = 1.20
const GRAVITY_SLOW_FACTOR: float = 0.80


static func trigger_shrapnel(proj: Node2D, primary_zombie: Node, base_dmg: float, fx: Dictionary) -> void:
	if proj == null or not is_instance_valid(proj) or not proj.is_inside_tree():
		return
	if bool(proj.get_meta("_heavy_shrapnel_done", false)):
		return
	proj.set_meta("_heavy_shrapnel_done", true)
	var rad: float = float(fx.get("shrapnel_r", 0.0))
	var ratio: float = float(fx.get("shrapnel_ratio", 0.0))
	if rad <= 0.0 or ratio <= 0.0:
		return
	var torch_m: float = TORCH_SHRAPNEL_DAMP if bool(proj.get_meta("torch_handled", false)) else 1.0
	var s_dmg: float = base_dmg * ratio * torch_m
	var prow: int = int(proj.get("row"))
	var row_span: int = maxi(1, ceili(rad / GridManager.CELL_SIZE.y))
	for zv in ZombieSpatialCache.get_near_rows(proj.get_tree(), prow, row_span):
		var z: Node2D = zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z != primary_zombie and ZombieExtendedTraits.can_projectile_hit_zombie(proj, z):
			if z.position.distance_to(proj.position) <= rad:
				var eff_d: float = s_dmg * (SHRAPNEL_ARMOR_MULT if float(z.get("current_armor_health")) > 0.0 else 1.0) * ZombieAffix.get_secondary_dmg_mult(z)
				ElementStatusHelper.deal_projectile_hit(proj, z, eff_d, "normal", false)
	if proj.get_parent() != null:
		FeedbackFX.spawn_ring_burst(proj.get_parent(), proj.position, Color(1.0, 0.72, 0.28, 0.82), rad * 0.85, 0.20)


static func apply_hit_controls(proj: Node, zombie: Node, fx: Dictionary) -> void:
	if zombie == null or not is_instance_valid(zombie) or not bool(zombie.get("is_active")):
		return
	var now_ms: int = BattleClock.now_ms()
	var b_max: float = float(fx.get("brake_max_dist", 0.0))
	var in_close: bool = b_max > 0.0 and (zombie is Node2D) and absf((zombie as Node2D).position.x - float(fx.get("source_x", -9999.0))) <= b_max
	if in_close:
		var b_slow: float = float(fx.get("brake_slow", 0.0))
		if b_slow > 0.0 and zombie.has_method("apply_slow"):
			zombie.call("apply_slow", b_slow, float(fx.get("brake_slow_dur", 1.5)), "tactical")
		var kb_px: float = float(fx.get("brake_kb_px", 0.0))
		if kb_px > 0.0 and now_ms >= int(zombie.get_meta("heavy_kb_icd_until_ms", 0)):
			zombie.set_meta("heavy_kb_icd_until_ms", now_ms + KB_ICD_MS)
			ZombieControlHelper.apply_controlled_knockback(zombie, kb_px)
	var stun_d: float = float(fx.get("lob_stun", 0.0))
	if stun_d > 0.0:
		ZombieControlHelper.apply_trinket_stun(zombie, stun_d, "heavy_stun", STUN_ICD_SEC, false)
	if bool(fx.get("gravity_zone", false)) and proj != null and proj.get_parent() != null and (zombie is Node2D):
		HeavyGravityZone.spawn(proj.get_parent(), (zombie as Node2D).position, int(proj.get("row")))


static func cap_defender_crush_damage(plant: Node, raw_dmg: float, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null or not is_instance_valid(plant):
		return raw_dmg
	if not ItemRelicBonusHelper.has_item("frontline_anchor_sandbag", rd):
		return raw_dmg
	var pd: Resource = plant.get("plant_data") as Resource
	var tags_v: Variant = pd.get("tags") if pd != null else null
	if tags_v is Array and ("defender" in (tags_v as Array)):
		var max_hp: float = maxf(100.0, float(plant.get("max_effective_health")))
		return minf(raw_dmg * 0.65, maxf(240.0, max_hp * 0.48))
	return raw_dmg


static func is_gravity_suppressed(zb: Node) -> bool:
	return zb != null and is_instance_valid(zb) and BattleClock.now_ms() < int(zb.get_meta("heavy_grav_until_ms", 0))


static func apply_gravity_mark(zb: Node, duration_ms: int = 450) -> void:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return
	var until_ms: int = BattleClock.now_ms() + duration_ms
	zb.set_meta("heavy_grav_until_ms", maxi(int(zb.get_meta("heavy_grav_until_ms", 0)), until_ms))
	if zb.has_method("set_speed_factor"):
		zb.call("set_speed_factor", "heavy_gravity", GRAVITY_SLOW_FACTOR)
	var tc_v: Variant = zb.get("tint_comp")
	var sp: CanvasItem = zb.get("anim_sprite") as CanvasItem
	if tc_v != null and tc_v is Object and (tc_v as Object).has_method("set_factor") and sp != null:
		(tc_v as Object).call("set_factor", "heavy_gravity", Color(0.80, 0.74, 1.08), sp)
	if ZombieExtendedTraits.is_flying(zb) and zb is ZombieBase:
		ZombieExtendedTraits.pop_balloon(zb as ZombieBase, false)
		var z2d: Node2D = zb as Node2D
		if z2d.get_parent() != null and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
			FeedbackFX.spawn_floating_text(z2d.get_parent(), z2d.position + Vector2(0.0, -56.0), "重力坠落!", Color(0.86, 0.66, 1.0), 14)


static func tick_zombie_gravity(zb: Node, _delta: float) -> void:
	if zb == null or not is_instance_valid(zb) or not zb.has_meta("heavy_grav_until_ms"):
		return
	var until_ms: int = int(zb.get_meta("heavy_grav_until_ms", 0))
	if BattleClock.now_ms() >= until_ms:
		zb.remove_meta("heavy_grav_until_ms")
		var sf_v: Variant = zb.get("speed_factors")
		if sf_v != null and sf_v is Object and (sf_v as Object).has_method("clear_factor"):
			(sf_v as Object).call("clear_factor", "heavy_gravity")
		if zb.has_method("_sync_anim_speed"):
			zb.call("_sync_anim_speed")
		var tc_v: Variant = zb.get("tint_comp")
		var sp: CanvasItem = zb.get("anim_sprite") as CanvasItem
		if tc_v != null and tc_v is Object and (tc_v as Object).has_method("clear_factor") and sp != null:
			(tc_v as Object).call("clear_factor", "heavy_gravity", sp)
		return
	if zb.has_method("set_speed_factor"):
		zb.call("set_speed_factor", "heavy_gravity", GRAVITY_SLOW_FACTOR)
	if ZombieExtendedTraits.is_flying(zb) and zb is ZombieBase:
		ZombieExtendedTraits.pop_balloon(zb as ZombieBase, false)
