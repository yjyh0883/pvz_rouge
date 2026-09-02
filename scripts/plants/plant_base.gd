extends Node2D
class_name PlantBase

## =============================================================================
## 植物基类 (PlantBase)
## 所有植物的父类，定义通用属性和行为。子类重写 _attack_process()。
## 打击感：呼吸缩放（Tween）、受击闪白（modulate）
## =============================================================================

var plant_data: PlantData
var grid_pos: Vector2i = Vector2i.ZERO
var current_health: float = 100.0
var attack_timer: float = 0.0
var is_active: bool = true

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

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
		sprite_rect.position = Vector2(-30, -70)
		sprite_rect.color = plant_data.color
		_start_breathing()
	if label:
		label.position = Vector2(-30, -70)
		label.text = plant_data.plant_name
	if health_bar:
		health_bar.position = Vector2(-30, -80)
	_update_health_bar()

# =============================================================================
# 打击感：呼吸动画 + 受击闪白
# =============================================================================

## 呼吸缩放动画（Tween 伪动画，无限循环）
func _start_breathing() -> void:
	if sprite_rect == null:
		return
	var tween := create_tween().set_loops()
	tween.tween_property(sprite_rect, "scale", Vector2(1.08, 1.08), 1.2)
	tween.tween_property(sprite_rect, "scale", Vector2(1.0, 1.0), 1.2)


## 受击闪白：modulate → 白 → 恢复原色
func _hit_flash() -> void:
	if sprite_rect == null or plant_data == null:
		return
	var tween := create_tween()
	tween.tween_property(sprite_rect, "modulate", Color(1, 1, 1, 1), 0.05)
	tween.tween_property(sprite_rect, "modulate", Color(1, 1, 1, 1), 0.05)
	tween.tween_property(sprite_rect, "modulate", plant_data.color, 0.15)

# =============================================================================
# 生命值系统
# =============================================================================

func _update_health_bar() -> void:
	if health_bar:
		health_bar.max_value = plant_data.max_health
		health_bar.value = current_health
		health_bar.visible = current_health < plant_data.max_health


func take_damage(amount: float) -> void:
	current_health -= amount
	_hit_flash()
	if health_bar:
		health_bar.position = Vector2(-30, -80)
	_update_health_bar()
	if current_health <= 0:
		die()


func die() -> void:
	is_active = false
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()

# =============================================================================
# 强化系统
# =============================================================================

func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	return plant_data.get_effective_stat(stat)

# =============================================================================
# 工具方法
# =============================================================================

func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager

# =============================================================================
# 每帧更新
# =============================================================================

func _process(delta: float) -> void:
	if not is_active or plant_data == null:
		return
	_attack_process(delta)


func _attack_process(_delta: float) -> void:
	pass
