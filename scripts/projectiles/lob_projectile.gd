extends ProjectileBase
class_name LobProjectile

## 抛物线投掷子弹（玉米粒 / 黄油块 / 西瓜 / 冰瓜），支持对已减速目标增伤（冰瓜 3★+）

@export var texture_path: String = ""
@export var base_speed: float = 340.0
@export var base_spin: float = 6.0
var bonus_vs_slowed_mult: float = 1.0


func _setup_visual() -> void:
	speed = base_speed
	spin_speed = base_spin
	var sp := get_node_or_null("Sprite2D") as Sprite2D
	if sp != null and texture_path != "" and ResourceLoader.exists(texture_path):
		sp.texture = VisualAssets.get_texture(texture_path)


func _hit_zombie(zombie: Node) -> void:
	if bonus_vs_slowed_mult > 1.0 and is_instance_valid(zombie) and bool(zombie.get("is_slowed")):
		damage *= bonus_vs_slowed_mult
	if "melon" in texture_path and is_instance_valid(zombie) and bool(zombie.get("is_active")):
		Sfx.play("melon_impact", 0.08, -3.0)
	super._hit_zombie(zombie)
