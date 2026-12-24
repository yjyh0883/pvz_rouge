extends PlantBase
class_name LilyPad

## 睡莲（水陆两栖承载植物）：水路免沤根+8%速，陆地提供水膜护盾防烧根；支持套底托举

const SHIELD_BY_STAR: Dictionary = {1: 60.0, 2: 80.0, 3: 100.0, 4: 150.0}
const SHIELD_REGEN_DELAY_MS: int = 8000
const SHIELD_REGEN_PER_SEC: float = 15.0

var carrier_shield_hp: float = 0.0
var max_carrier_shield_hp: float = 0.0
var _regen_timer: float = 2.0


func _ready() -> void:
	super._ready()
	if EnvAdaptItemEffects.is_temp_carrier(self):
		max_carrier_shield_hp = 0.0
		carrier_shield_hp = 0.0
	else:
		max_carrier_shield_hp = float(SHIELD_BY_STAR.get(clampi(star_level, 1, 4), 60.0))
		carrier_shield_hp = max_carrier_shield_hp
	_regen_timer = 2.0


func on_carrier_placed(gm: Node, was_under_lift: bool) -> void:
	if gm == null or EnvAdaptItemEffects.is_temp_carrier(self):
		return
	if was_under_lift:
		FeedbackFX.spawn_ring_burst(gm, position, Color(0.36, 0.92, 1.0, 0.85), 48.0, 0.28)
	if star_level >= 4:
		BattleSunService.grant_refund(10)
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -68), "+10☀", Color(1.0, 0.92, 0.35), 14)
	if carrier_shield_hp > 0.0:
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -52), "+%d护盾" % int(round(carrier_shield_hp)), Color(0.55, 0.95, 1.0), 14)


func _attack_process(delta: float) -> void:
	if EnvAdaptItemEffects.is_temp_carrier(self):
		return
	if star_level >= 4 and max_carrier_shield_hp > 0.0 and carrier_shield_hp < max_carrier_shield_hp:
		if BattleClock.now_ms() - int(get_meta("_shield_hit_ms", -99999)) >= SHIELD_REGEN_DELAY_MS:
			carrier_shield_hp = minf(max_carrier_shield_hp, carrier_shield_hp + SHIELD_REGEN_PER_SEC * delta)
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
