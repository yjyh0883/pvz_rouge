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
var eco_status: String = ""
var eco_cold_exposure: float = 0.0
var carrier_id: String = ""; var inscription: String = ""; var _suppress_combat_death: bool = false
var _eco_toast_cd: float = 0.0
var _eco_badge: Label = null
var tint_comp: TintCompositor = TintCompositor.new()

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
	if shadow_sprite:
		var on_special := cell_terrain != TerrainRule.TerrainType.GRASS
		shadow_sprite.modulate.a = 0.88 if on_special else 0.72
		shadow_sprite.scale = Vector2(0.95, 0.90) if on_special else Vector2(0.88, 0.85)
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_plant_frames(plant_data.plant_id)
		if is_imitater_copy:
			BodyShaderHelper.apply_imitater_shader(anim_sprite)
		tint_comp.reset()
		tint_comp.set_base(Color.WHITE, anim_sprite)
		if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
		_play_plant_pop()

	if star_label:
		var ins_def := CardInscriptionService.get_def(inscription) if inscription != "" else {}
		var ins_s := ("[%s]" % str(ins_def["short"])) if not ins_def.is_empty() else ""
		star_label.visible = star_level >= 2 or is_imitater_copy or ins_s != ""
		if star_label.visible:
			var base_st := ("仿%d阶" % star_level) if is_imitater_copy else (StatPipeline.get_star_text(star_level) if star_level >= 2 else "")
			star_label.text = "%s%s" % [base_st, ins_s]
			star_label.add_theme_color_override("font_color", ins_def["color"] as Color if (not ins_def.is_empty() and star_level < 2 and not is_imitater_copy) else (Color(0.82, 0.78, 1.0) if is_imitater_copy else StatPipeline.get_star_color(star_level)))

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
	if _eco_badge == null:
		_eco_badge = Label.new()
		_eco_badge.position = Vector2(12, -40)
		_eco_badge.size = Vector2(24, 18)
		_eco_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_eco_badge.add_theme_font_size_override("font_size", 12)
		_eco_badge.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05, 0.95))
		_eco_badge.add_theme_constant_override("outline_size", 3)
		_eco_badge.visible = false
		add_child(_eco_badge)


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
	tint_comp.play_hit_flash(self, target, Color(1.8, 1.8, 1.8, 1.0), 0.14)


func set_tint_factor(key: String, col: Color) -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	tint_comp.set_factor(key, col, target)


func clear_tint_factor(key: String) -> void:
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	tint_comp.clear_factor(key, target)


func refresh_damage_visuals() -> void:
	damage_stage = PlantDamageVisuals.sync_damage_state(self)


func _update_health_bar() -> void:
	if health_bar and plant_data:
		health_bar.max_value = max_effective_health
		health_bar.value = current_health
		health_bar.visible = current_health < max_effective_health


func take_damage(amount: float, attacker: Node = null) -> void:
	amount *= EcoAuraHelper.get_umbrella_bite_mult(self)
	var shield_res := CarrierHelper.absorb_carrier_shield(self, amount)
	var absorbed := float(shield_res.get("absorbed", 0.0))
	if absorbed > 0.0 and get_parent() != null and _eco_toast_cd <= 0.0:
		_eco_toast_cd = 1.6
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -32), "🪷 护盾-%d" % int(round(absorbed)), Color(0.50, 0.94, 1.0), 12)
	amount = float(shield_res.get("remaining", amount))
	current_health -= amount
	refresh_damage_visuals()
	PlantDamageVisuals.spawn_bite_debris(self)
	_hit_flash()
	if health_bar:
		health_bar.position = Vector2(-28, -50)
	_update_health_bar()
	PlantNeedBubble.sync_bubble(self)
	if current_health <= 0:
		die()
	elif is_active:
		BrainTraitService.on_plant_bitten(self, amount, attacker)
		if attacker != null and is_instance_valid(attacker):
			BuildCombatEngine.on_plant_bitten(self, amount, attacker)


func die() -> void:
	if not is_active: return
	var by_combat := not _suppress_combat_death; _suppress_combat_death = false
	is_active = false
	BrainTraitService.on_plant_died(self)
	ExtendedSynergyHelper.on_plant_died(self, by_combat)
	CardInscriptionService.on_plant_died(self, by_combat)
	Tier4BranchService.on_wallnut_died(self, by_combat)
	var grid := _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	queue_free()


func set_eco_status(status: String) -> void:
	if status in PlantNeedBubble.NEGATIVE_STATUSES and PlantNeedBubble.is_eco_cleansed(self):
		return
	if eco_status == status:
		return
	eco_status = status
	if _eco_badge == null:
		return
	match status:
		"waterlogged", "submerged":
			_eco_badge.text = "💧"
			_eco_badge.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
			_eco_badge.visible = true
		"scorched":
			_eco_badge.text = "🔥"
			_eco_badge.add_theme_color_override("font_color", Color(1.0, 0.45, 0.20))
			_eco_badge.visible = true
		"chilled":
			_eco_badge.text = "❄"
			_eco_badge.add_theme_color_override("font_color", Color(0.58, 0.92, 1.0))
			_eco_badge.visible = true
		"buffed":
			_eco_badge.text = "✦"
			_eco_badge.add_theme_color_override("font_color", Color(0.55, 1.0, 0.58))
			_eco_badge.visible = true
		"dehydrated":
			_eco_badge.text = "☀"
			_eco_badge.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
			_eco_badge.visible = true
		_:
			_eco_badge.visible = false
	PlantNeedBubble.sync_bubble(self)


func take_eco_damage(amount: float, kind: String) -> void:
	if not is_active or amount <= 0.0:
		return
	var eff_eco := amount * ExtendedSynergyHelper.get_eco_damage_mult()
	current_health -= eff_eco
	refresh_damage_visuals()
	_update_health_bar()
	if _eco_toast_cd <= 0.0 and get_parent() != null:
		_eco_toast_cd = 3.5
		var msg := "沤根!" if kind == "water" else ("烧根!" if kind == "heat" else ("冻伤!" if kind == "cold" else "冰雹!"))
		var col := Color(0.48, 0.86, 1.0) if kind in ["water", "cold", "hail"] else Color(1.0, 0.48, 0.22)
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -34), msg, col, 13)
	if current_health <= 0.0:
		_suppress_combat_death = true
		die()
	elif is_active:
		BrainTraitService.on_plant_bitten(self, eff_eco, null)


func heal_eco(amount: float) -> void:
	if not is_active or amount <= 0.0 or current_health >= max_effective_health:
		return
	current_health = minf(max_effective_health, current_health + amount)
	refresh_damage_visuals()
	_update_health_bar()
	PlantNeedBubble.sync_bubble(self)


func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	var val := plant_data.get_effective_stat(stat, star_level, cell_terrain, exp_level)
	if is_imitater_copy and imitater_bonus_mult > 1.0 and stat in ["attack_damage", "explosion_damage", "max_health", "sun_production"]:
		val *= imitater_bonus_mult
	return val * BrainTraitService.get_plant_local_mult(self, stat) * WeatherAdaptability.get_plant_stat_mult(self, stat) * CarrierHelper.get_carried_stat_mult(self, stat) * CellSlotHelper.get_shell_stat_mult(self, stat) * PlantNeedBubble.get_stat_mult(self, stat) * ExtendedSynergyHelper.get_plant_local_mult(self, stat) * CardInscriptionService.get_plant_local_mult(self, stat) * Tier4BranchService.get_plant_stat_mult(self, stat) * DlcItemEffects.get_lotus_cradle_mult(self, stat)


func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager


func _process(delta: float) -> void:
	if not is_active or plant_data == null:
		return
	if _eco_toast_cd > 0.0:
		_eco_toast_cd = maxf(0.0, _eco_toast_cd - delta)
	PlantNeedBubble.tick_plant(self, delta)
	_attack_process(delta)


func _attack_process(_delta: float) -> void:
	pass
