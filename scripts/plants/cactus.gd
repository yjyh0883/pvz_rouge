extends Peashooter
class_name Cactus

## 仙人掌：穿透尖刺（1阶穿1敌50%衰减，3阶穿2敌65%衰减）、破甲+25%、防空命中气球、被啃反伤18

const THORN_REFLECT_DMG: float = 18.0
const BASE_THORN_ICD_MS: int = 450

var _thorn_icd_ms: Dictionary = {}


func take_damage(amount: float, source_zombie: Node = null) -> void:
	super.take_damage(amount, source_zombie)
	if source_zombie != null and is_instance_valid(source_zombie) and bool(source_zombie.get("is_active")) and source_zombie.has_method("take_damage"):
		var aid: int = source_zombie.get_instance_id()
		var now_ms: int = BattleClock.now_ms()
		if now_ms - int(_thorn_icd_ms.get(aid, -99999)) >= BASE_THORN_ICD_MS:
			_thorn_icd_ms[aid] = now_ms
			var refl: float = THORN_REFLECT_DMG * (1.45 if star_level >= 3 else 1.0)
			source_zombie.call("take_damage", refl, "trap")


func _shoot() -> void:
	if not is_active or projectile_scene == null or not is_inside_tree():
		return
	var parent_node := get_parent()
	if parent_node == null:
		return
	var dmg: float = get_effective_stat("attack_damage")
	var muzzle: Vector2 = get_muzzle_world_pos(0)
	var thorn := projectile_scene.instantiate() as ProjectileBase
	thorn.position = muzzle
	thorn.damage = dmg
	thorn.row = grid_pos.y
	thorn.armor_damage_mult = 1.40 if star_level >= 4 else 1.25
	thorn.pierce_remaining = 2 if star_level >= 3 else 1
	thorn.pierce_damage_mult = 0.65 if star_level >= 3 else 0.50
	thorn.set_meta("anti_air", true)
	thorn.set_meta("source_plant_id", get_instance_id())
	thorn.set_meta("bonus_crit", float(thorn.get_meta("bonus_crit", 0.0)) + BiomeEnvCombatHooks.get_plant_crit_bonus(self))
	var tac := _get_tactical()
	if tac != null and tac.has_focus_enemies() and _is_focus_in_range(tac):
		thorn.damage = dmg * BrainTraitService.get_focus_dmg_mult()
		thorn.set_focus_curve(tac.get_focus_target_node(), tac.get_focus_position(), tac.get_focus_row() - grid_pos.y, Vector2.RIGHT)
	CardInscriptionService.apply_to_projectile(self, thorn)
	parent_node.add_child(thorn)
	thorn.play_muzzle_pop(Vector2.RIGHT)
	Sfx.play("shoot_pea", 0.12, -5.0)
	_play_shoot_mouth_fx(muzzle, Vector2.RIGHT, true, false)
