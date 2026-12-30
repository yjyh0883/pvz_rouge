extends Node2D
class_name PlantBase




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
var _eco_badge: Control = null
var tint_comp: TintCompositor = TintCompositor.new()

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label

var shadow_sprite: Sprite2D = null
var anim_sprite: AnimatedSprite2D = null
var star_label: Control = null


func _ready() -> void :
	set_meta("spawn_ms", BattleClock.now_ms())
	if plant_data != null:
		_setup_visuals()


func setup(pp_data: PlantData, star: int = 1, terrain: int = 0, exp: int = 0) -> void :
	plant_data = pp_data
	star_level = clampi(star, 1, PlantGrowthService.MAX_TIER)
	exp_level = maxi(0, exp)
	cell_terrain = terrain
	if is_inside_tree():
		_setup_visuals()


func _setup_visuals() -> void :
	max_effective_health = get_effective_stat("max_health")
	current_health = max_effective_health
	if sprite_rect:
		sprite_rect.visible = false
	if label:
		label.visible = false

	_ensure_sprite_nodes()
	if shadow_sprite:
		var on_special: = cell_terrain != TerrainRule.TerrainType.GRASS
		shadow_sprite.modulate.a = 0.88 if on_special else 0.72
		shadow_sprite.scale = Vector2(0.95, 0.9) if on_special else Vector2(0.88, 0.85)
	if anim_sprite:
		anim_sprite.sprite_frames = VisualAssets.get_plant_frames(plant_data.plant_id)
		if is_imitater_copy:
			BodyShaderHelper.apply_imitater_shader(anim_sprite)
		tint_comp.reset()
		tint_comp.set_base(Color.WHITE, anim_sprite)
		LawnPotionPlantFx.refresh_absorbed_tint(self)
		if anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("idle"):
			anim_sprite.play("idle")
		_play_plant_pop()

	refresh_tier_badges()
	if health_bar:
		var styles: = VisualAssets.make_health_bar_styles(Color(0.28, 0.88, 0.25))
		health_bar.add_theme_stylebox_override("background", styles["background"])
		health_bar.add_theme_stylebox_override("fill", styles["fill"])
	PlantBadgePresenter.trigger_tier_reveal(self)
	_update_health_bar()
	refresh_damage_visuals()


func _ensure_sprite_nodes() -> void :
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
		var s: = 1.06 + float(star_level - 1) * 0.04
		anim_sprite.scale = Vector2(s, s)
		add_child(anim_sprite)
		if health_bar:
			move_child(health_bar, get_child_count() - 1)

	if star_label == null:
		star_label = HBoxContainer.new()
		star_label.position = Vector2(-34, 22)
		star_label.size = Vector2(68, 22)
		star_label.alignment = BoxContainer.ALIGNMENT_CENTER
		star_label.add_theme_constant_override("separation", 2)
		star_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(star_label)
	if _eco_badge == null:
		_eco_badge = UnitBadgeVisuals.make_badge("", 22.0, Color.WHITE)
		_eco_badge.position = Vector2(-26, -34)
		_eco_badge.visible = false
		add_child(_eco_badge)


func refresh_tier_badges() -> void :
	if star_label == null:
		return
	for child in star_label.get_children():
		child.queue_free()
	var badges: Array[Control] = []
	if is_imitater_copy:
		badges.append(UnitBadgeVisuals.make_badge("badge_imitater", 16.0, Color(0.58, 0.42, 0.92), "模仿者：仿 %d 阶" % star_level))
	var ins_def: = CardInscriptionService.get_def(inscription) if inscription != "" else {}
	if not ins_def.is_empty():
		var meta: = UnitBadgeVisuals.INSCRIPTION_META.get(str(ins_def.get("id", inscription)), {}) as Dictionary
		if not meta.is_empty():
			badges.append(UnitBadgeVisuals.make_badge(str(meta["icon"]), 16.0, meta["color"] as Color, str(meta["tip"])))
	var stacks: = PlantStackService.get_stack_level(self)
	if stacks > 0:
		var sb: = UnitBadgeVisuals.make_badge("badge_stack", 18.0, Color(0.86, 0.5, 0.16), "极简叠种 ×%d" % stacks, stacks)
		sb.set_meta("is_stack_badge", true)
		badges.append(sb)
	for badge in badges:
		star_label.add_child(badge)
	PlantBadgePresenter.sync_all(self)


func _play_plant_pop() -> void :
	if anim_sprite == null:
		return
	var target_s: = 1.06 + float(star_level - 1) * 0.04
	anim_sprite.scale = Vector2(0.65, 0.65)
	var tween: = create_tween()
	tween.tween_property(anim_sprite, "scale", Vector2(target_s * 1.1, target_s * 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(anim_sprite, "scale", Vector2(target_s, target_s), 0.1)


func _hit_flash() -> void :
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	if target == null:
		return
	tint_comp.play_hit_flash(self, target, Color(1.8, 1.8, 1.8, 1.0), 0.14)


func set_tint_factor(key: String, col: Color) -> void :
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	tint_comp.set_factor(key, col, target)


func clear_tint_factor(key: String) -> void :
	var target: CanvasItem = anim_sprite if anim_sprite != null else sprite_rect
	tint_comp.clear_factor(key, target)


func refresh_damage_visuals(trigger_pop: bool = false) -> void :
	damage_stage = PlantDamageVisuals.sync_damage_state(self, trigger_pop)


func _update_health_bar() -> void :
	PlantBadgePresenter.sync_all(self)


func take_damage(amount: float, attacker: Node = null) -> void :
	if LawnPotionPlantFx.should_block_ranged_hit(self, attacker): return
	amount *= EcoAuraHelper.get_umbrella_bite_mult(self) * BiomeEnvCombatHooks.get_plant_bite_taken_mult(self) * TriggerItemEffects.get_bite_taken_mult(self)
	var shield_res: = CarrierHelper.absorb_carrier_shield(self, amount)
	var after_car: = float(shield_res.get("remaining", amount)); var abs_car: = float(shield_res.get("absorbed", 0.0))
	amount = LawnPotionPlantFx.absorb_bone_gel_shield(self, EnvAdaptItemEffects.absorb_root_brace_shield(self, after_car))
	if abs_car > 0.0 or after_car > amount: UnitLevelPlate.play_shield_flash(self, abs_car > 0.0)
	current_health -= amount; refresh_damage_visuals(true); PlantDamageVisuals.spawn_bite_debris(self); _hit_flash()
	if amount > 0.0: UnitLevelPlate.mark_damaged(self, amount)
	_update_health_bar(); PlantNeedBubble.sync_bubble(self)
	if current_health <= 0:
		if IZombieMode.is_active(): IZombieCombatHooks.on_lethal_bite(self, attacker)
		die()
	elif is_active:
		if IZombieMode.is_active(): IZombieCombatHooks.on_plant_damaged(self, amount, attacker)
		else:
			BrainTraitService.on_plant_bitten(self, amount, attacker)
			BiomeEnvCombatHooks.on_defender_bitten(self, amount)
			if attacker != null and is_instance_valid(attacker): BuildCombatEngine.on_plant_bitten(self, amount, attacker)


func die() -> void :
	if not is_active: return
	var by_combat: = not _suppress_combat_death;_suppress_combat_death = false
	is_active = false
	if IZombieMode.is_active():
		IZombieCombatHooks.on_plant_died(self)
	else:
		BrainTraitService.on_plant_died(self)
		ExtendedSynergyHelper.on_plant_died(self, by_combat)
		CardInscriptionService.on_plant_died(self, by_combat)
		Tier4BranchService.on_wallnut_died(self, by_combat)
		PowerCurseItemEffects.on_plant_died_shackle(self, by_combat); TriggerItemCombat.on_plant_died(self, by_combat)
	var grid: = _get_grid_manager()
	if grid:
		grid.remove_plant(grid_pos.y, grid_pos.x, self)
	queue_free()


func set_eco_status(status: String) -> void :
	if status in PlantNeedBubble.NEGATIVE_STATUSES and PlantNeedBubble.is_eco_cleansed(self):
		return
	if eco_status == status:
		return
	eco_status = status
	PlantBadgePresenter.apply_eco_tint(self, status)
	if _eco_badge != null:
		var meta: = UnitBadgeVisuals.ECO_META.get(status, {}) as Dictionary
		if not meta.is_empty():
			UnitBadgeVisuals.apply_badge(_eco_badge, str(meta["icon"]), meta["color"] as Color, str(meta["tip"]))
	PlantNeedBubble.sync_bubble(self)
	PlantBadgePresenter.sync_all(self)


func take_eco_damage(amount: float, kind: String) -> void :
	if not is_active or amount <= 0.0:
		return
	var pre_eco: = EnvAdaptItemEffects.resolve_eco_damage(self, amount, kind) * ExtendedSynergyHelper.get_eco_damage_mult()
	var eff_eco: = EnvAdaptItemEffects.absorb_root_brace_shield(self, pre_eco)
	if pre_eco > eff_eco: UnitLevelPlate.play_shield_flash(self, false)
	if eff_eco <= 0.0: return
	current_health -= eff_eco; refresh_damage_visuals(true); UnitLevelPlate.mark_damaged(self, eff_eco); _update_health_bar()
	if current_health <= 0.0:
		_suppress_combat_death = true
		die()
	elif is_active:
		BrainTraitService.on_plant_bitten(self, eff_eco, null)


func take_biome_wind_damage(amount: float) -> void :
	if not is_active or amount <= 0.0 or current_health <= 1.0: return
	var applied: = minf(amount, current_health - 1.0)
	current_health -= applied;refresh_damage_visuals(true);UnitLevelPlate.mark_damaged(self, applied);_update_health_bar()
	var gm_r: = get_tree().get_first_node_in_group("game_manager") if is_inside_tree() else null
	if gm_r != null and gm_r.get("brain_runtime") != null and str((gm_r.get("brain_runtime") as Node).get("brain_id")) == "masochist":
		BrainTraitRuntimeFx.handle_masochist_eco_wind(gm_r.get("brain_runtime") as Node, gm_r, self, applied)


func heal_eco(amount: float) -> void :
	if not is_active or amount <= 0.0 or current_health >= max_effective_health:
		return
	current_health = minf(max_effective_health, current_health + amount)
	refresh_damage_visuals()
	_update_health_bar()
	PlantNeedBubble.sync_bubble(self)


func get_effective_stat(stat: String) -> float:
	if plant_data == null:
		return 0.0
	if IZombieMode.is_active():
		return IZombieCombatHooks.get_plant_stat(self, stat)
	var gm_ref: = _get_grid_manager() if is_inside_tree() else null
	var eff_t: = cell_terrain
	if gm_ref != null and eff_t in [TerrainRule.TerrainType.POWER_TILE, TerrainRule.TerrainType.SUN_TILE] and ZombieMechanicFx.is_cell_painted(gm_ref.get_cell(grid_pos.y, grid_pos.x)):
		eff_t = TerrainRule.TerrainType.GRASS
	var val: = plant_data.get_effective_stat(stat, star_level, eff_t, exp_level)
	if stat == "attack_cooldown" and val > 0.0:
		val = val / ZombieMechanicFx.get_whirlpool_speed_mult(self) / WaterSlideConveyorHelper.get_surf_speed_mult(self) * EndingBattleFX.get_plant_cooldown_mult(self)
	if is_imitater_copy and imitater_bonus_mult > 1.0 and stat in ["attack_damage", "explosion_damage", "max_health", "sun_production"]:
		val *= imitater_bonus_mult
	return val * BrainTraitService.get_plant_local_mult(self, stat) * WeatherAdaptability.get_plant_stat_mult(self, stat) * CarrierHelper.get_carried_stat_mult(self, stat) * CellSlotHelper.get_shell_stat_mult(self, stat) * PlantNeedBubble.get_stat_mult(self, stat) * ExtendedSynergyHelper.get_plant_local_mult(self, stat) * CardInscriptionService.get_plant_local_mult(self, stat) * Tier4BranchService.get_plant_stat_mult(self, stat) * DlcItemEffects.get_lotus_cradle_mult(self, stat) * EndingBiomeRules.get_roof_pot_damage_mult(self, stat) * EnvAdaptItemEffects.get_plant_stat_mult(self, stat) * EcoAuraCombatHelper.get_plant_aura_stat_mult(self, stat) * FloodTerrainService.get_plant_stat_mult(self, stat) * LawnPotionPlantFx.get_plant_stat_mult(self, stat) * TriggerItemEffects.get_plant_stat_mult(self, stat)


func _get_grid_manager() -> GridManager:
	return get_tree().get_first_node_in_group("grid_manager") as GridManager


func _process(delta: float) -> void :
	if not is_active or plant_data == null:
		return
	if _eco_toast_cd > 0.0:
		_eco_toast_cd = maxf(0.0, _eco_toast_cd - delta)
	PlantBadgePresenter.tick(self, delta)
	PlantNeedBubble.tick_plant(self, delta)
	if BiomeEnvCombatHooks.is_plant_startled(self): return
	_attack_process(delta * ZombieCanalNetter.get_plant_tick_mult(self) * ZombieGardenTanghulu.get_plant_tick_mult(self))


func _attack_process(_delta: float) -> void :
	pass
