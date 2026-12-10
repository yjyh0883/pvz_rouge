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
		sun_timer = plant_data.sun_production_interval * 0.65
		if plant_data.grow_time > 0.0:
			var cd_m: float = float(StatPipeline.STAR_CD_MULT.get(clampi(star_level, 1, 4), 1.0))
			grow_timer = plant_data.grow_time * cd_m


func _attack_process(delta: float) -> void:
	if plant_data.grow_time > 0.0 and not is_grown:
		grow_timer -= delta
		if grow_timer <= 0.0:
			_grow_up()

	sun_timer -= delta
	if sun_timer <= 0.0:
		_produce_sun()
		sun_timer = plant_data.sun_production_interval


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
		var eff: float = 1.0 + float(StatPipeline.get_total_stats().get("sun_efficiency", 0.0))
		var star_m: float = float(StatPipeline.STAR_MULT.get(clampi(star_level, 1, 4), 1.0))
		amount = maxi(10, int(round(float(plant_data.grown_sun_production) * eff * star_m)))

	if sun_scene == null:
		sun_scene = load("res://scenes/effects/sun.tscn")
	if sun_scene:
		var sun := sun_scene.instantiate() as Sun
		sun.position = position + Vector2(randf_range(-24, 24), randf_range(-36, -16))
		sun.sun_amount = maxi(10, amount)
		get_parent().add_child(sun)
