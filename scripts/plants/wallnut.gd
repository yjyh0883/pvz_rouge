extends PlantBase
class_name WallNut

## 坚果墙
## 高血量植物，阻挡僵尸前进；3阶解锁荆棘反伤与减速，4阶额外再生回血

var damage_stage_1: bool = false
var damage_stage_2: bool = false
var _regen_timer: float = 4.0


func _ready() -> void:
	super._ready()
	set_process(star_level >= 4)


func _attack_process(delta: float) -> void:
	if star_level < 4 or current_health >= max_effective_health or Tier4BranchService.is_wallnut_burst(self):
		return
	_regen_timer -= delta
	if _regen_timer <= 0.0:
		_regen_timer = 4.0
		current_health = minf(max_effective_health, current_health + max_effective_health * 0.06)
		_update_health_bar()
		_update_damage_appearance()


func take_damage(amount: float, attacker: Node = null) -> void:
	super.take_damage(amount, attacker)
	_update_damage_appearance()
	if star_level >= 3 and is_active and attacker != null and is_instance_valid(attacker) and attacker.is_active:
		var dmg_pct := float(StatPipeline.get_total_stats().get("damage_pct", 0.0))
		var thorn_base := 32.0 if Tier4BranchService.is_wallnut_burst(self) else (48.0 if star_level >= 4 else 28.0)
		var thorn_dmg := thorn_base * (1.0 + dmg_pct) * (imitater_bonus_mult if is_imitater_copy else 1.0)
		attacker.take_damage(thorn_dmg)
		if is_instance_valid(attacker) and attacker.is_active and attacker.has_method("apply_slow"):
			attacker.apply_slow(0.30, 1.2)


func _update_damage_appearance() -> void:
	"""根据血量更新受损外观"""
	if max_effective_health <= 0.0:
		return
	var stage := PlantDamageVisuals.sync_damage_state(self)
	damage_stage = stage
	damage_stage_1 = stage == 1
	damage_stage_2 = stage >= 2
