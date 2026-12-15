extends Node2D
class_name PlantBase

## 植物基类 (PlantBase)
## 支持星级倍率（1★~4★）、地形增益、帧动画与受击闪白

var plant_data: PlantData
var grid_pos: Vector2i = Vector2i.ZERO
var star_level: int = 1
var exp_level: int = 0
var cell_terrain: int = 0
var current_health: float = 100.0
var max_effective_health: float = 100.0
var attack_timer: float = 0.0
var is_active: bool = true
var is_imitater_copy: bool = false
var imitater_bonus_mult: float = 1.0
var damage_stage: int = 0

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

var shadow_sprite: Sprite2D = null
var anim_sprite: AnimatedSprite2D = null
var star_label: Label = null


func _ready() -> void:
	if plant_data != null:
		_setup_visuals()


func setup(pp_data: PlantData, star: int = 1, terrain: int = 0, exp: int = 0) -> void:
	plant_data = pp_data
	star_level = clampi(star, 1, PlantGrowthService.MAX_TIER)
	exp_level = maxi(0, exp)
	cell_terrain = terrain
	if is_inside_tree():
		_setup_visuals()


func _setup_visuals() -> void:
	max_effective_health = get_effective_stat("max_health")
	current_health = max_effective_health
	if sprite_rect:
		sprite_rect.visible = false
	if label:
		label.visible = false

	_ensure_sprite_nodes()
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_plant_frames(plant_data.plant_id)
		anim_sprite.modulate = Color(0.84, 0.86, 0.95, 1.0) if is_imitater_copy else Color.WHITE
		if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
		_play_plant_pop()

	if star_label:
		star_label.visible = star_level >= 2 or is_imitater_copy
		if star_level >= 2 or is_imitater_copy:
			star_label.text = ("仿%d阶" % star_level) if is_imitater_copy else StatPipeline.get_star_text(star_level)
			star_label.add_theme_color_override("font_color", Color(0.82, 0.78, 1.0) if is_imitater_copy else StatPipeline.get_star_color(star_level))

	if health_bar:
		health_bar.position = Vector2(-28, -50)
		health_bar.size = Vector2(56, 7)
		var styles := VisualAssets.make_health_bar_styles(Color(0.28, 0.88, 0.25))
		health_bar.add_theme_stylebox_override("background", styles["background"])
		health_bar.add_theme_stylebox_override("fill", styles["fill"])
	_update_health_bar()
	refresh_damage_visuals()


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
		var s := 1.06 + float(star_level - 1) * 0.04
		anim_sprite.scale = Vector2(s, s)
		add_child(anim_sprite)
		if health_bar:
			move_child(health_bar, get_child_count() - 1)

	if star_label == null:
		star_label = Label.new()
		star_label.position = Vector2(-34, 22)
		star_label.size = Vector2(68, 18)
		star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star_label.add_theme_font_size_override("font_size", 11)
		add_child(star_label)


func _play_plant_pop() -> void:
	if anim_sprite == null:
		return
	var target_s := 1.06 + float(star_level - 1) * 0.04
	anim_sprite.scale = Vector2(0.65, 0.65)
	var tween := create_tween()
	tween.tween_property(anim_sprite, "scale", Vector2(target_s * 1.1, target_s * 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(anim_sprite, "scale", Vector2(target_s, target_s), 0.10)


func _hit_flash() -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	var base_col := PlantDamageVisuals.get_rest_tint(self)
	var tween := create_tween()
	tween.tween_property(target, "modulate", Color(1.8, 1.8, 1.8, 1.0), 0.05)
	tween.tween_property(target, "modulate", base_col, 0.14)


func refresh_damage_visuals() -> void:
	damage_stage = PlantDamageVisuals.sync_damage_state(self)


func _update_health_bar() -> void:
	if health_bar and plant_data:
		health_bar.max_value = max_effective_health
		health_bar.value = current_health
		health_bar.visible = current_health < max_effective_health


func take_damage(amount: float, attacker: Node = null) -> void:
	current_health -= amount
	refresh_damage_visuals()
	PlantDamageVisuals.spawn_bite_debris(self)
	_hit_flash()
	if health_bar:
		health_bar.position = Vector2(-28, -50)
	_update_health_bar()
	if current_health <= 0:
		die()
	elif attacker != null and is_instance_valid(attacker) and is_active:
		BuildCombatEngine.on_plant_bitten(self, amount, attacker)


func die() -> void:
	is_active = false
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x)
	queue_free()


func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	var val := plant_data.get_effective_stat(stat, star_level, cell_terrain, exp_level)
	if is_imitater_copy and imitater_bonus_mult > 1.0 and stat in ["attack_damage", "explosion_damage", "max_health", "sun_production"]:
		val *= imitater_bonus_mult
	return val


func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager


func _process(delta: float) -> void:
	if not is_active or plant_data == null:
		return
	_attack_process(delta)


func _attack_process(_delta: float) -> void:
	pass
