extends Peashooter
class_name ScaredyShroom

## 胆小菇：25☀ 远距离射手；周围 3×3（含上下邻排 160px，3阶缩至 110px）有敌靠近则缩头停射

const HIDE_RADIUS_BASE: float = 160.0
const HIDE_RADIUS_T3: float = 110.0

var is_hiding: bool = false


func _get_hide_radius() -> float:
	return HIDE_RADIUS_T3 if star_level >= 3 else HIDE_RADIUS_BASE


func _has_nearby_threat() -> bool:
	var r: float = _get_hide_radius()
	var rows: Array[int] = []
	for dr: int in [-1, 0, 1]:
		var rr: int = grid_pos.y + dr
		if rr >= 0 and rr < GridManager.ROWS:
			rows.append(rr)
	for zv in ZombieSpatialCache.get_in_rows(get_tree(), rows):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if IZombiePotionCombat.is_cloaked(z) or ZombieExtendedTraits.is_underground(z):
			continue
		if absf(z.position.x - position.x) <= r and absf(z.position.y - position.y) <= r * 1.15:
			return true
	return false


func _attack_process(delta: float) -> void:
	var scared: bool = _has_nearby_threat()
	if scared != is_hiding:
		is_hiding = scared
		if anim_sprite != null and anim_sprite.sprite_frames != null:
			var want: String = "init" if is_hiding else "idle"
			if anim_sprite.sprite_frames.has_animation(want):
				anim_sprite.play(want)
	if is_hiding:
		attack_timer = minf(attack_timer, 0.25)
		return
	super._attack_process(delta)
