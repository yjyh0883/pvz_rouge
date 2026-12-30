extends Node2D
class_name ZombieBasketball

## 投石车僵尸抛出的旋转篮球：弧线瞄准最左侧植物，进入落地窗口时受 3×3/3×5 叶子保护伞 100% 弹飞

var damage: float = 75.0
var target_grid_pos: Vector2i = Vector2i.ZERO
var _lob: LobbedTrajectoryHelper = LobbedTrajectoryHelper.new()
var _sprite: Sprite2D = null
var _bounced_checked: bool = false
var _spin: float = 9.5


func setup(from_pos: Vector2, to_pos: Vector2, gp: Vector2i, dmg: float = 75.0) -> void:
	position = from_pos
	damage = dmg
	target_grid_pos = gp
	z_index = 6
	_lob.setup(from_pos, null, to_pos, 290.0, 195.0, 0.0)


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.name = "BallSprite"
	var p := "res://assets/effects/basketball.png"
	if ResourceLoader.exists(p):
		_sprite.texture = VisualAssets.get_texture(p)
	_sprite.scale = Vector2(0.88, 0.88)
	add_child(_sprite)
	Sfx.play("basketball", 0.08, -3.0)


func _process(delta: float) -> void:
	var res := _lob.step(delta)
	position = res["pos"] as Vector2
	if _sprite != null:
		_sprite.rotation += _spin * delta
	queue_redraw()
	if not _bounced_checked and not _lob.bounced and float(res.get("t", 0.0)) >= 0.72:
		_bounced_checked = true
		var umb := UmbrellaLeaf.find_protector_for_cell(get_tree(), target_grid_pos)
		if umb != null:
			umb.on_projectile_deflected(position)
			_lob.bounce_off_umbrella(position)
			return
	if not bool(res.get("landed", false)):
		return
	if _lob.bounced:
		queue_free()
		return
	_impact_cell()
	queue_free()


func _impact_cell() -> void:
	var grid := get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return
	var target := grid.get_bite_target_at(target_grid_pos.y, target_grid_pos.x)
	Sfx.play("bonk", 0.10, -3.0)
	if get_parent() != null:
		FeedbackFX.spawn_hit_spark(get_parent(), position, Color(1.0, 0.58, 0.22))
	if target != null and is_instance_valid(target) and bool(target.get("is_active")) and not LawnPotionPlantFx.is_ranged_immune(target):
		target.call("take_damage", damage, null)


func _draw() -> void:
	_lob.draw_shadow(self, position, 0.0)
