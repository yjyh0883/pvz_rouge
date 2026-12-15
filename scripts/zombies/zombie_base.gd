extends Node2D
class_name ZombieBase

## 僵尸基类 (ZombieBase)
## 支持冰面地形加速、黄金僵尸、BOSS 缩放、寒霜路障变体与双层护甲

var zombie_data: ZombieData
var current_health: float = 100.0
var current_armor_health: float = 0.0
var armor_broken: bool = false
var speed: float = 40.0
var row: int = 0
var is_active: bool = true
var is_eating: bool = false
var attack_timer: float = 0.0
var current_target: Node = null

var is_golden: bool = false
var is_boss: bool = false
var is_enraged: bool = false
var custom_hp_mult: float = 1.0
var custom_speed_mult: float = 1.0
var arm_dropped: bool = false
var armor_damage_stage: int = 0
var _last_damage_type: String = "normal"

var is_slowed: bool = false; var slow_timer: float = 0.0; var slow_amount: float = 0.0; var lava_burn_timer: float = 0.0
var is_stunned: bool = false; var stun_timer: float = 0.0; var stun_immune_timer: float = 0.0

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

var shadow_sprite: Sprite2D = null
var anim_sprite: AnimatedSprite2D = null


func _ready() -> void:
	z_index = 2
	add_to_group("zombies")
	if zombie_data != null:
		_setup_visuals()
	set_fog_visibility(ZombieTraits.get_fog_visibility(self))


func setup(z_data: ZombieData) -> void:
	zombie_data = z_data
	if is_inside_tree():
		_setup_visuals()


func _setup_visuals() -> void:
	if zombie_data == null:
		return
	current_health = zombie_data.max_health * custom_hp_mult
	speed = zombie_data.speed * custom_speed_mult
	armor_broken = false
	is_enraged = false
	if sprite_rect:
		sprite_rect.visible = false
	if label:
		label.visible = false

	_ensure_sprite_nodes()
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_zombie_frames(zombie_data.zombie_id)
		anim_sprite.modulate = _get_base_tint()
		anim_sprite.play("walk")
	if is_boss:
		scale = Vector2(1.28, 1.28)

	if health_bar:
		health_bar.position = Vector2(-24, -68)
		health_bar.size = Vector2(48, 7)
		var styles := VisualAssets.make_health_bar_styles(Color(0.95, 0.72, 0.15) if is_golden else Color(0.92, 0.25, 0.20))
		health_bar.add_theme_stylebox_override("background", styles["background"])
		health_bar.add_theme_stylebox_override("fill", styles["fill"])

	if zombie_data.is_armored:
		current_armor_health = zombie_data.armor_health * custom_hp_mult
	ZombieDamageVisuals.init_zombie_visuals(self)
	_update_health_bar()
	set_fog_visibility(ZombieTraits.get_fog_visibility(self))


func set_fog_visibility(vis: float) -> void:
	var a := clampf(vis, 0.0, 1.0)
	visible = a > 0.02
	modulate.a = a


func is_hidden_in_fog() -> bool:
	return ZombieTraits.get_fog_visibility(self) <= 0.05


func _get_base_tint() -> Color:
	var zid := zombie_data.zombie_id if zombie_data else ""
	return ZombieTraits.get_base_tint(zid, is_golden, is_enraged)


func _ensure_sprite_nodes() -> void:
	if shadow_sprite == null:
		shadow_sprite = Sprite2D.new()
		shadow_sprite.name = "Shadow"
		shadow_sprite.texture = VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
		shadow_sprite.position = Vector2(4, 38)
		shadow_sprite.scale = Vector2(0.95, 0.85)
		add_child(shadow_sprite)
		move_child(shadow_sprite, 0)

	if anim_sprite == null:
		anim_sprite = AnimatedSprite2D.new()
		anim_sprite.name = "AnimSprite"
		anim_sprite.position = Vector2(-12, -16)
		anim_sprite.scale = Vector2(0.78, 0.78)
		add_child(anim_sprite)
		if health_bar:
			move_child(health_bar, get_child_count() - 1)


func _update_health_bar() -> void:
	if health_bar and zombie_data:
		var total_max := (zombie_data.max_health + zombie_data.armor_health) * custom_hp_mult
		var total_current := current_health + current_armor_health
		health_bar.max_value = total_max
		health_bar.value = total_current
		health_bar.visible = total_current < total_max


func take_damage(amount: float, damage_type: String = "normal") -> void:
	if not is_active:
		return
	_last_damage_type = damage_type
	amount *= BuildCombatEngine.get_cc_damage_mult(self, damage_type == "spike")
	Sfx.play(ZombieDamageVisuals.get_hit_sfx_id(self, damage_type), 0.09, -4.0)
	if current_armor_health > 0:
		current_armor_health -= amount
		if current_armor_health <= 0:
			amount = -current_armor_health
			current_armor_health = 0
			armor_broken = true
			_on_armor_broken()
		else:
			amount = 0
	if amount > 0:
		current_health -= amount
		if not arm_dropped and current_health > 0 and zombie_data != null and current_health <= zombie_data.max_health * custom_hp_mult * 0.50:
			arm_dropped = true
			if not is_hidden_in_fog():
				ZombieDeathFX.spawn_arm_drop(get_parent(), position, _get_base_tint())
	ZombieDamageVisuals.sync_damage_state(self)
	if not is_hidden_in_fog():
		_hit_flash()
	_update_health_bar()
	if current_health <= 0:
		die()


func _on_armor_broken() -> void:
	ZombieTraits.on_armor_broken(self)
	if not is_hidden_in_fog():
		ZombieDeathFX.spawn_armor_pop(get_parent(), position, zombie_data.zombie_id if zombie_data else "cone")


func _hit_flash() -> void:
	if anim_sprite == null:
		return
	var base_tint := Color(0.55, 0.82, 1.0) if is_slowed else _get_base_tint()
	var tw := create_tween()
	tw.tween_property(anim_sprite, "modulate", Color(1.7, 1.7, 1.7, 1.0), 0.05)
	tw.tween_property(anim_sprite, "modulate", base_tint, 0.12)


func die() -> void:
	if not is_active:
		return
	is_active = false
	if not is_hidden_in_fog():
		var frame_tex: Texture2D = null
		if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(anim_sprite.animation):
			frame_tex = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
		var z_frames: SpriteFrames = anim_sprite.sprite_frames if anim_sprite != null else null
		if _last_damage_type == "burn":
			ZombieDeathFX.spawn_ash_death(get_parent(), position, frame_tex, scale, z_frames)
		else:
			ZombieDeathFX.spawn_normal_death(get_parent(), position, frame_tex, _get_base_tint(), scale, _last_damage_type == "ice", z_frames)
	ZombieTraits.on_death(self, _get_grid_manager()); BuildCombatEngine.on_zombie_died(self, get_parent())
	EventBus.zombie_died.emit(self)
	queue_free()

func apply_slow(amount: float, duration: float) -> void:
	is_slowed = true; slow_amount = ZombieTraits.adjust_slow_amount(self, amount); slow_timer = duration

func apply_stun(duration: float, source: String = "butter") -> bool:
	return BuildCombatEngine.apply_stun_to_zombie(self, duration, source)

func get_row() -> int: return row

func _process(delta: float) -> void:
	if not is_active: return
	_process_slow(delta)
	var stunned_now := BuildCombatEngine.tick_zombie_stun(self, delta)
	ZombieTraits.process_terrain_hazard(self, _get_grid_manager(), delta)
	if is_active and not stunned_now: _process_movement(delta)


func _process_slow(delta: float) -> void:
	if not is_slowed:
		return
	slow_timer -= delta
	if slow_timer <= 0:
		is_slowed = false
		slow_amount = 0.0
		if anim_sprite:
			anim_sprite.modulate = _get_base_tint()
			anim_sprite.speed_scale = 1.55 if is_enraged else 1.0
	elif anim_sprite:
		anim_sprite.modulate = Color(0.55, 0.82, 1.0)
		anim_sprite.speed_scale = maxf(0.35, (1.55 if is_enraged else 1.0) * (1.0 - slow_amount))


func _process_movement(delta: float) -> void:
	if is_eating:
		_attack_plant(delta)
		return

	var effective_speed := speed
	if is_slowed:
		effective_speed *= (1.0 - slow_amount)
	var grid := _get_grid_manager()
	if grid:
		var col := clampi(int((position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
		effective_speed *= TerrainRule.get_zombie_speed_mult(grid.get_terrain_at(row, col))
	var env_ctrl := get_tree().get_first_node_in_group("environment_controller")
	if env_ctrl and env_ctrl.has_method("get_zombie_speed_mult"):
		effective_speed *= float(env_ctrl.call("get_zombie_speed_mult"))

	position.x -= effective_speed * delta
	if position.x <= 40:
		_reach_house()
		return
	_check_plant_collision()


func _check_plant_collision() -> void:
	var grid := _get_grid_manager()
	if grid == null:
		return
	var col := int((position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x)
	var plant := grid.get_plant_at(row, col)
	if plant != null and is_instance_valid(plant) and plant.is_active:
		if plant.plant_data != null and plant.plant_data.plant_type == "trap":
			return
		if position.distance_to(plant.position) < 50:
			is_eating = true; current_target = plant; attack_timer = ZombieTraits.get_bite_cooldown(self)
			var eat_anim := ZombieDamageVisuals.get_anim_name(self, "eat")
			if anim_sprite and anim_sprite.animation != eat_anim: anim_sprite.play(eat_anim)

func _attack_plant(delta: float) -> void:
	if current_target == null or not is_instance_valid(current_target) or not current_target.is_active or position.distance_to(current_target.position) > 72.0:
		_stop_eating()
		return
	attack_timer -= delta
	if attack_timer <= 0:
		attack_timer = ZombieTraits.get_bite_cooldown(self)
		Sfx.play("zombie_chomp", 0.12, -3.0); current_target.take_damage(zombie_data.attack_damage, self)
		if not is_instance_valid(current_target) or not current_target.is_active:
			_stop_eating()

func _stop_eating() -> void:
	is_eating = false; current_target = null
	var walk_anim := ZombieDamageVisuals.get_anim_name(self, "walk")
	if anim_sprite and anim_sprite.animation != walk_anim: anim_sprite.play(walk_anim)


func _reach_house() -> void:
	is_active = false
	EventBus.zombie_reached_house.emit(self)
	queue_free()


func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager
