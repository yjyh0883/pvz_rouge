extends ProjectileBase
class_name FumeWave

## 大喷菇穿透孢子烟雾弹（无视铁栅门并穿透全段射程内的全部僵尸）


func _ready() -> void:
	speed = 460.0
	pierce_remaining = 99
	pierce_damage_mult = 1.0
	damage_type_override = "fume"
	super._ready()


func _setup_visual() -> void:
	var anim := get_node_or_null("AnimSprite") as AnimatedSprite2D
	if anim != null:
		anim.sprite_frames = VisualAssets.get_effect_frames("fume", 18.0, true)
		if anim.sprite_frames != null and anim.sprite_frames.has_animation("play"):
			anim.play("play")
