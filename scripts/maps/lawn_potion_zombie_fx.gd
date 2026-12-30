extends RefCounted
class_name LawnPotionZombieFx

## 主线草坪魔药对僵尸的应用、药水移速钳制与催化液真实死亡引爆（与我是僵尸固定数值完全解耦，零 Autoload 静态引用）

const META_CATALYST_PUDDLE: StringName = &"lawn_potion_cat_puddle"
const META_SILENT_DESPAWN: StringName = &"_silent_despawn"
const META_BOSS_ESCAPED: StringName = &"_boss_escaped"


static func apply_to_zombie(zb: Node2D, pid: String, is_puddle: bool = false, rd: Node = null) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var params: Dictionary = LawnPotionScalingHelper.get_battle_params(rd)
	var prev_shield: float = float(zb.get_meta(IZombiePotionCombat.SHIELD, 0.0))
	var prev_cloak: float = float(zb.get_meta(IZombiePotionCombat.CLOAK, 0.0))
	var prev_cat: float = float(zb.get_meta(IZombiePotionCombat.CATALYST, 0.0))

	IZombiePotionCombat.apply_to_zombie(zb, pid)
	var sf: FactorComposer = zb.get("speed_factors") as FactorComposer

	match pid:
		IZombiePotionCatalog.RAGE:
			var wm: float = LawnPotionScalingHelper.PUDDLE_WEAKEN_MULT if is_puddle else 1.0
			var spd_mult: float = 1.0 + (float(params["rage_spd"]) - 1.0) * wm
			var bite_mult: float = 1.0 + (float(params["rage_bite"]) - 1.0) * wm
			zb.set_meta(IZombiePotionCombat.RAGE_BITE_MULT, bite_mult)
			if is_puddle:
				zb.set_meta(IZombiePotionCombat.RAGE, IZombiePotionCombat.RAGE_TIME * 0.70)
			if sf != null:
				sf.set_factor(IZombiePotionCombat.RAGE, compute_capped_speed_factor(zb, IZombiePotionCombat.RAGE, spd_mult))
		IZombiePotionCatalog.GEL:
			var new_shield: float = LawnPotionScalingHelper.compute_zombie_gel_shield(zb, params, is_puddle)
			zb.set_meta(IZombiePotionCombat.SHIELD, maxf(prev_shield, new_shield))
		IZombiePotionCatalog.CLOAK:
			var new_dur: float = LawnPotionScalingHelper.compute_cloak_duration(zb, params, is_puddle)
			zb.set_meta(IZombiePotionCombat.CLOAK, maxf(prev_cloak, new_dur))
		IZombiePotionCatalog.CATALYST:
			var wm_c: float = LawnPotionScalingHelper.PUDDLE_WEAKEN_MULT if is_puddle else 1.0
			var cat_spd: float = 1.0 + (float(params["catalyst_spd"]) - 1.0) * wm_c
			var new_cat: float = IZombiePotionCombat.CATALYST_TIME * (0.70 if is_puddle else 1.0)
			zb.set_meta(IZombiePotionCombat.CATALYST, maxf(prev_cat, new_cat))
			if is_puddle and prev_cat <= 0.0:
				zb.set_meta(META_CATALYST_PUDDLE, true)
			elif not is_puddle and zb.has_meta(META_CATALYST_PUDDLE):
				zb.remove_meta(META_CATALYST_PUDDLE)
			if sf != null:
				sf.set_factor(IZombiePotionCombat.CATALYST, compute_capped_speed_factor(zb, IZombiePotionCombat.CATALYST, cat_spd))


## 仅钳制魔药自身提供的正向加速，使常规行走相对资源基础速度不超过 2.2x；
## 若其它技能/冲锋/狂暴本身已超 2.2x，则药水返回 1.0，绝不压低原有技能速度。
static func compute_capped_speed_factor(zb: Node, factor_key: StringName, desired_mult: float) -> float:
	if desired_mult <= 1.0 or zb == null or not is_instance_valid(zb):
		return desired_mult
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	var sf: FactorComposer = zb.get("speed_factors") as FactorComposer
	if zd == null or sf == null or zd.speed <= 0.0:
		return desired_mult
	var cur_base_spd: float = float(zb.get("speed"))
	var other_prod: float = 1.0
	for k: Variant in sf._factors.keys():
		if str(k) == str(factor_key) or str(k) == "offscreen":
			continue
		other_prod *= float(sf._factors[k])
	var non_potion_ratio: float = (cur_base_spd * other_prod) / zd.speed
	if non_potion_ratio >= LawnPotionScalingHelper.POTION_SPEED_CAP_RATIO:
		return 1.0
	var max_factor: float = LawnPotionScalingHelper.POTION_SPEED_CAP_RATIO / maxf(0.05, non_potion_ratio)
	return clampf(desired_mult, 1.0, max_factor)


static func on_zombie_died(grid: GridManager, zb: Node, rd: Node = null) -> int:
	if IZombieMode.is_active() or grid == null or zb == null or not is_instance_valid(zb):
		return 0
	if bool(zb.get_meta(META_BOSS_ESCAPED, false)) or bool(zb.get_meta(META_SILENT_DESPAWN, false)):
		return 0
	if not IZombiePotionCombat.consume_mark(zb, IZombiePotionCombat.CATALYST):
		return 0
	var is_puddle: bool = bool(zb.get_meta(META_CATALYST_PUDDLE, false))
	if zb.has_meta(META_CATALYST_PUDDLE):
		zb.remove_meta(META_CATALYST_PUDDLE)
	if not (zb is Node2D):
		return 0
	var center: Vector2 = (zb as Node2D).position
	var gp: Vector2i = grid.world_to_grid(center)
	var params: Dictionary = LawnPotionScalingHelper.get_battle_params(rd)
	var targets: Array[Node] = []
	for dy: int in [-1, 0, 1]:
		var cell: Cell = grid.get_cell(gp.y + dy, gp.x)
		if cell == null:
			continue
		for ent: Node in [cell.current_plant, cell.shell_plant, cell.carrier_plant]:
			if ent != null and is_instance_valid(ent) and bool(ent.get("is_active")) and not (ent in targets):
				targets.append(ent)
	var hit_cnt: int = 0
	for plant: Node in targets:
		if not is_instance_valid(plant) or not bool(plant.get("is_active")):
			continue
		var dmg: float = LawnPotionScalingHelper.compute_catalyst_zombie_blast_damage(plant, params, is_puddle)
		plant.call("take_damage", dmg, null)
		hit_cnt += 1
	if grid.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(grid.get_parent(), center, Color("ffd773"), 115.0, 0.38)
		Sfx.play("cherry_bomb", 0.14, -7.0)
	return hit_cnt
