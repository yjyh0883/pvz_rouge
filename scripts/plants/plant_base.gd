extends Node2D
class_name PlantBase

## =============================================================================
## 植物基类 (PlantBase)
## 所有植物的父类，定义通用属性、帧动画表现和生命值系统
## =============================================================================

var plant_data: PlantData
var grid_pos: Vector2i = Vector2i.ZERO
var current_health: float = 100.0
var attack_timer: float = 0.0
var is_active: bool = true

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

var shadow_sprite: Sprite2D = null
var anim_sprite: AnimatedSprite2D = null


func _ready() -> void:
	if plant_data != null:
		_setup_visuals()


func setup(pp_data: PlantData) -> void:
	plant_data = pp_data
	if is_inside_tree():
		_setup_visuals()


func _setup_visuals() -> void:
	current_health = plant_data.max_health
	if sprite_rect:
		sprite_rect.visible = false
	if label:
		label.visible = false

	_ensure_sprite_nodes()
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_plant_frames(plant_data.plant_id)
		if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
		_play_plant_pop()

	if health_bar:
		health_bar.position = Vector2(-28, -50)
		health_bar.size = Vector2(56, 7)
		var styles := VisualAssets.make_health_bar_styles(Color(0.28, 0.88, 0.25))
		health_bar.add_theme_stylebox_override("background", styles["background"])
		health_bar.add_theme_stylebox_override("fill", styles["fill"])
	_update_health_bar()


func _ensure_sprite_nodes() -> void:
	if shadow_sprite == null:
		shadow_sprite = Sprite2D.new()
		shadow_sprite.name = "Shadow"
		shadow_sprite.texture = VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
		shadow_sprite.position = Vector2(0, 32)
		shadow_sprite.scale = Vector2(0.88, 0.85)
		add_child(shadow_sprite)
		move_child(shadow_sprite, 0)

	if anim_sprite == null:
		anim_sprite = AnimatedSprite2D.new()
		anim_sprite.name = "AnimSprite"
		anim_sprite.position = Vector2(0, 2)
		anim_sprite.scale = Vector2(1.06, 1.06)
		add_child(anim_sprite)
		if health_bar:
			move_child(health_bar, get_child_count() - 1)


func _play_plant_pop() -> void:
	if anim_sprite == null:
		return
	var target_scale := Vector2(1.06, 1.06)
	anim_sprite.scale = Vector2(0.65, 0.65)
	var tween := create_tween()
	tween.tween_property(anim_sprite, "scale", Vector2(1.16, 1.16), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(anim_sprite, "scale", target_scale, 0.10)


## 受击闪白：高亮白 → 恢复纯白
func _hit_flash() -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	var tween := create_tween()
	tween.tween_property(target, "modulate", Color(1.8, 1.8, 1.8, 1.0), 0.05)
	tween.tween_property(target, "modulate", Color.WHITE, 0.14)


func _update_health_bar() -> void:
	if health_bar and plant_data:
		health_bar.max_value = plant_data.max_health
		health_bar.value = current_health
		health_bar.visible = current_health < plant_data.max_health


func take_damage(amount: float) -> void:
	current_health -= amount
	_hit_flash()
	if health_bar:
		health_bar.position = Vector2(-28, -50)
	_update_health_bar()
	if current_health <= 0:
		die()


func die() -> void:
	is_active = false
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	return plant_data.get_effective_stat(stat)


func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager


func _process(delta: float) -> void:
	if not is_active or plant_data == null:
		return
	_attack_process(delta)


func _attack_process(_delta: float) -> void:
	pass
