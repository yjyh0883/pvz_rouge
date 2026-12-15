extends PlantBase
class_name FlowerPot

## 花盆（耐候承载植物）：支持“套底托举”，隔绝酷暑烧根/岩浆减血/冰面减速/浅水坑罚值，4阶首放返+15☀


func on_carrier_placed(gm: Node, was_under_lift: bool) -> void:
	if gm == null:
		return
	if was_under_lift:
		FeedbackFX.spawn_ring_burst(gm, position, Color(1.0, 0.72, 0.34, 0.85), 46.0, 0.26)
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -34), "🪴 花盆套底隔热!", Color(1.0, 0.84, 0.38), 15)
		var grid := _get_grid_manager()
		var cell := grid.get_cell(grid_pos.y, grid_pos.x) if grid else null
		if cell != null and cell.is_occupied and is_instance_valid(cell.current_plant) and cell.current_plant is PlantBase:
			var top := cell.current_plant as PlantBase
			var ratio := clampf(top.current_health / maxf(1.0, top.max_effective_health), 0.1, 1.0)
			top.max_effective_health = top.get_effective_stat("max_health")
			top.current_health = top.max_effective_health * ratio
	if star_level >= 4 and gm.has_method("_on_sun_collected"):
		gm.call("_on_sun_collected", 15)
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -52), "+15☀ 4阶返阳", Color(1.0, 0.92, 0.35), 14)
