extends ProjectileBase
class_name FumeWave

## 大喷菇穿透孢子烟雾弹（无视铁栅门并穿透全段射程内的全部僵尸，烟柱左端锚定喷口）

var _origin_x: float = 0.0
var _anim: AnimatedSprite2D = null


func _ready() -> void:
	speed = 460.0
	pierce_remaining = 99
	pierce_damage_mult = 1.0
	damage_type_override = "fume"
	_origin_x = position.x
	super._ready()
	_anim = get_node_or_null("AnimSprite") as AnimatedSprite2D
	if _anim != null and max_travel > 0.0:
		_anim.scale.x = maxf(0.85, (max_travel - 35.0) / 343.0)


func _setup_visual() -> void:
	var anim := get_node_or_null("AnimSprite") as AnimatedSprite2D
	if anim != null:
		anim.sprite_frames = VisualAssets.get_effect_frames("fume", 16.0, false)
		if anim.sprite_frames != null and anim.sprite_frames.has_animation("play"):
			anim.play("play")


func _process(delta: float) -> void:
	super._process(delta)
	if _anim != null and not is_focused:
		_anim.position.x = (_origin_x - position.x) / maxf(0.2, scale.x)
	if max_travel > 0.0 and _anim != null:
		var remain_ratio := clampf((max_travel - _traveled) / maxf(1.0, max_travel * 0.35), 0.0, 1.0)
		_anim.modulate.a = remain_ratio
