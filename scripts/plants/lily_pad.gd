extends PlantBase
class_name LilyPad

## 睡莲（水生承载植物）：可种于水面与水坑，支持“套底托举”救活积水植物并免疫沤根

var carrier_shield_hp: float = 0.0
var _regen_timer: float = 2.0


func _ready() -> void:
	super._ready()
	carrier_shield_hp = 120.0 if star_level >= 4 else 0.0
	_regen_timer = 2.0


func on_carrier_placed(gm: Node, was_under_lift: bool) -> void:
	if gm == null:
		return
	if was_under_lift:
		FeedbackFX.spawn_ring_burst(gm, position, Color(0.36, 0.92, 1.0, 0.85), 48.0, 0.28)
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -34), "🪷 睡莲套底托举!", Color(0.45, 0.96, 0.88), 15)
	if carrier_shield_hp > 0.0:
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -52), "🛡 +120睡莲护盾", Color(0.55, 0.95, 1.0), 13)


func _attack_process(delta: float) -> void:
	if star_level < 3:
		return
	_regen_timer -= delta
	if _regen_timer > 0.0:
		return
	_regen_timer = 2.0
	var grid := _get_grid_manager()
	if grid == null:
		return
	var cell := grid.get_cell(grid_pos.y, grid_pos.x)
	if cell != null and cell.is_occupied and is_instance_valid(cell.current_plant) and cell.current_plant != self:
		if cell.current_plant.has_method("heal_eco"):
			var mhp := float(cell.current_plant.get("max_effective_health"))
			cell.current_plant.call("heal_eco", maxf(4.0, mhp * 0.04))
