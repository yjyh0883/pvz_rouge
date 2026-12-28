extends PlantBase
class_name CoffeeBean

## 咖啡豆（覆盖层激发）：不替换宿主植物，赋予攻速 +35% / 伤 +15%（常规 10s，蘑菇 14s）；3阶波及十字邻格 55%

const BASE_DURATION: float = 10.0
const MUSHROOM_DURATION: float = 14.0
const SPEED_BONUS: float = 0.35
const DMG_BONUS: float = 0.15
const NEIGHBOR_RATIO: float = 0.55
const NEIGHBOR_RATIO_T4: float = 0.75
const META_UNTIL_MS: StringName = &"coffee_buff_until_ms"
const META_DMG_BONUS: StringName = &"coffee_dmg_bonus"
const META_SPD_BONUS: StringName = &"coffee_spd_bonus"


func _ready() -> void:
	super._ready()
	z_index = 5
	if shadow_sprite:
		shadow_sprite.visible = false
	_activate_buff()


func _activate_buff() -> void:
	var grid := _get_grid_manager()
	if grid != null:
		var cell: Cell = grid.get_cell(grid_pos.y, grid_pos.x)
		if cell != null:
			for p: Node in [cell.current_plant, cell.shell_plant]:
				if p != null and is_instance_valid(p) and p != self:
					_apply_to_plant(p, 1.0)
			if star_level >= 4:
				for dr: int in [-1, 0, 1]:
					for dc: int in [-1, 0, 1]:
						if dr == 0 and dc == 0:
							continue
						var nc4: Cell = grid.get_cell(grid_pos.y + dr, grid_pos.x + dc)
						if nc4 != null and nc4.is_occupied and is_instance_valid(nc4.current_plant):
							_apply_to_plant(nc4.current_plant, NEIGHBOR_RATIO_T4)
			elif star_level >= 3:
				for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Cell = grid.get_cell(grid_pos.y + off.y, grid_pos.x + off.x)
					if nc != null and nc.is_occupied and is_instance_valid(nc.current_plant):
						_apply_to_plant(nc.current_plant, NEIGHBOR_RATIO)
	Sfx.play("coffee_bean", 0.05, -2.0)
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(0.86, 0.56, 0.24, 0.85), 54.0, 0.32)
	var tw := create_tween()
	tw.tween_interval(0.45)
	tw.tween_callback(queue_free)


static func _apply_to_plant(target: Node, scale_ratio: float) -> void:
	var pd := target.get("plant_data") as PlantData
	var is_shroom: bool = pd != null and ("mushroom" in pd.tags)
	var dur: float = MUSHROOM_DURATION if is_shroom else BASE_DURATION
	target.set_meta(META_UNTIL_MS, maxi(int(target.get_meta(META_UNTIL_MS, 0)), BattleClock.now_ms() + int(dur * 1000.0)))
	target.set_meta(META_DMG_BONUS, maxf(float(target.get_meta(META_DMG_BONUS, 0.0)), DMG_BONUS * scale_ratio))
	target.set_meta(META_SPD_BONUS, maxf(float(target.get_meta(META_SPD_BONUS, 0.0)), SPEED_BONUS * scale_ratio))


static func get_buff(plant: Node) -> Dictionary:
	if plant == null or not is_instance_valid(plant):
		return {"dmg": 0.0, "spd": 0.0}
	if BattleClock.now_ms() >= int(plant.get_meta(META_UNTIL_MS, 0)):
		return {"dmg": 0.0, "spd": 0.0}
	return {
		"dmg": float(plant.get_meta(META_DMG_BONUS, 0.0)),
		"spd": float(plant.get_meta(META_SPD_BONUS, 0.0)),
	}
