extends PlantBase
class_name Sunflower

## 产阳植物基类（向日葵 / 阳光菇）
## 定期产生受阳光效率与星级加成的阳光掉落物；支持随时间成长为大号形态

var sun_timer: float = 0.0
var grow_timer: float = 0.0
var is_grown: bool = false
var sun_scene: PackedScene


func _ready() -> void:
	super._ready()
	if plant_data != null:
		sun_timer = minf(plant_data.sun_production_interval * 0.32, 7.5)
		if plant_data.grow_time > 0.0:
			var cd_m: float = float(StatPipeline.STAR_CD_MULT.get(clampi(star_level, 1, 4), 1.0))
			grow_timer = plant_data.grow_time * cd_m
			if star_level >= 4:
				grow_timer = minf(grow_timer, 3.0)
			elif star_level >= 3:
				grow_timer *= 0.5


func setup_for_izombie() -> void:
	sun_timer = 999999.0
	if plant_data != null and plant_data.grow_time > 0.0:
		is_grown = false
		grow_timer = 999999.0


func _attack_process(delta: float) -> void:
	if IZombieMode.is_active():
		return
	var tod := str(WeatherAdaptability.get_weather_snapshot(self).get("time_of_day", "day"))
	if plant_data.grow_time > 0.0 and not is_grown:
		var night_exempt := 1.30 if (plant_data.plant_id == "sun_shroom" and tod in ["night", "dusk"]) else 1.0
		grow_timer -= delta * WeatherAdaptability.get_grow_speed_mult(self) * night_exempt
		if grow_timer <= 0.0:
			_grow_up()

	if BrainTraitService.is_sun_production_paused():
		return
	sun_timer -= delta * TacticalItemEffects.get_tempo_speed_mult()
	if sun_timer <= 0.0:
		_produce_sun()
		var day_spd := (1.0 / 1.10) if (plant_data.plant_id == "sunflower" and tod == "day") else 1.0
		sun_timer = plant_data.sun_production_interval * WeatherAdaptability.get_sun_interval_mult(self) * day_spd


func _grow_up() -> void:
	is_grown = true
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("big"):
		anim_sprite.play("big")
		var target_s := anim_sprite.scale
		var tw := create_tween()
		tw.tween_property(anim_sprite, "scale", target_s * 1.25, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(anim_sprite, "scale", target_s, 0.14)


func _produce_sun() -> void:
	var amount := int(round(get_effective_stat("sun_production")))
	if is_grown and plant_data.grown_sun_production > 0:
		var gm_s := _get_grid_manager() if is_inside_tree() else null
		var s_terrain := TerrainRule.TerrainType.GRASS if (gm_s != null and cell_terrain == TerrainRule.TerrainType.SUN_TILE and ZombieMechanicFx.is_cell_painted(gm_s.get_cell(grid_pos.y, grid_pos.x))) else cell_terrain
		var eff: float = (1.0 + float(StatPipeline.get_total_stats().get("sun_efficiency", 0.0))) * TerrainRule.get_sun_production_mult(s_terrain) * BrainTraitService.get_sun_production_mult() * BrainTraitService.get_plant_local_mult(self, "sun_production") * WeatherAdaptability.get_plant_stat_mult(self, "sun_production")
		var tier_m: float = PlantGrowthService.get_tier_stat_mult(star_level, exp_level)
		amount = maxi(10, int(round(float(plant_data.grown_sun_production) * eff * tier_m)))
		if is_imitater_copy and imitater_bonus_mult > 1.0:
			amount = int(round(float(amount) * imitater_bonus_mult))

	if sun_scene == null:
		sun_scene = load("res://scenes/effects/sun.tscn")
	if sun_scene:
		var count := 2 if plant_data.plant_id == "twin_sunflower" else 1
		if star_level >= 3:
			var dbl_chance := 0.80 if (plant_data.plant_id in ["sunflower", "twin_sunflower"] and star_level >= 4) else (0.45 if plant_data.plant_id in ["sunflower", "twin_sunflower"] else (0.65 if (is_grown and star_level >= 4) else (0.35 if is_grown else 0.0)))
			dbl_chance = Tier4BranchService.get_sunflower_double_chance(self, dbl_chance)
			if randf() < dbl_chance:
				count += 1
		for _i in range(count):
			var sun := sun_scene.instantiate() as Sun
			sun.position = position + Vector2(randf_range(-24, 24), randf_range(-36, -16))
			sun.sun_amount = maxi(10, amount)
			get_parent().add_child(sun)
		if plant_data.plant_id == "sunflower" and WeatherTrinketHelper.roll_helios_extra_sun(self):
			var ex_sun := sun_scene.instantiate() as Sun
			ex_sun.position = position + Vector2(randf_range(-26, 26), randf_range(-42, -18))
			ex_sun.sun_amount = 15
			get_parent().add_child(ex_sun)
			FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -36), "+15☀", Color(1.0, 0.90, 0.30), 14)
		Tier4BranchService.on_sunflower_produced(self, maxi(10, amount))
		BiomeEnvCombatHooks.on_plant_sun_produced(self)
