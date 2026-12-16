extends PlantBase
class_name Marigold

## 金盏花：战斗内周期产出银币/金币，全波设硬上限防止拖尾无限刷钱；3/4阶高概率出金币并附带阳光

var coin_timer: float = 9.0
var _coin_scene: PackedScene = null
var _sun_scene: PackedScene = null


static func reset_wave_gold() -> void:
	BuildCombatEngine.marigold_wave_gold = 0


func _ready() -> void:
	super._ready()
	if plant_data != null:
		coin_timer = plant_data.sun_production_interval * 0.65


func _get_wave_gold_cap() -> int:
	var best_star := star_level
	var grid := _get_grid_manager()
	if grid != null:
		for pv in grid.get_all_plants():
			var p := pv as Node
			if p != null and is_instance_valid(p) and bool(p.get("is_active")):
				var pd := p.get("plant_data") as PlantData
				if pd != null and pd.plant_id == "marigold":
					best_star = maxi(best_star, int(p.get("star_level")))
	return 55 if best_star >= 4 else (45 if best_star >= 3 else 35)


func _attack_process(delta: float) -> void:
	if BrainTraitService.is_sun_production_paused():
		return
	coin_timer -= delta
	if coin_timer <= 0.0:
		_spawn_coin()
		coin_timer = plant_data.sun_production_interval * WeatherAdaptability.get_sun_interval_mult(self)


func _spawn_coin() -> void:
	var cap := _get_wave_gold_cap()
	if BuildCombatEngine.marigold_wave_gold >= cap:
		if get_parent() != null and _eco_toast_cd <= 0.0:
			_eco_toast_cd = 6.0
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -34), "🪙 本波产金已满(%dG)" % cap, Color(0.86, 0.84, 0.72), 12)
		return
	var gold_chance := 0.80 if star_level >= 4 else (0.55 if star_level >= 3 else (0.35 if star_level >= 2 else 0.20))
	var is_gold := randf() < gold_chance
	var raw_val := (15 if star_level >= 4 else (12 if star_level >= 2 else 10)) if is_gold else (8 if star_level >= 4 else (6 if star_level >= 2 else 5))
	var gain := mini(raw_val, cap - BuildCombatEngine.marigold_wave_gold)
	if gain <= 0:
		return
	BuildCombatEngine.marigold_wave_gold += gain
	if _coin_scene == null:
		_coin_scene = load("res://scenes/effects/gold_coin.tscn")
	if _coin_scene != null and get_parent() != null:
		var coin := _coin_scene.instantiate() as GoldCoin
		coin.is_from_yeti = false
		coin.is_silver = not is_gold
		coin.gold_amount = gain
		coin.position = position + Vector2(randf_range(-18, 18), -20)
		get_parent().add_child(coin)
	if star_level >= 3:
		if _sun_scene == null:
			_sun_scene = load("res://scenes/effects/sun.tscn")
		if _sun_scene != null and get_parent() != null:
			var sun := _sun_scene.instantiate() as Sun
			sun.position = position + Vector2(randf_range(-20, 20), -30)
			sun.sun_amount = 25 if star_level >= 4 else 15
			get_parent().add_child(sun)
