extends Node2D
class_name ZombieBase
const OFF_BATTLEFIELD_X: = 1190.0
const OFF_BATTLEFIELD_SPEED_MULT: = 2.4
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
var custom_dmg_mult: float = 1.0
var affix_id: String = ""
var trait_state: Dictionary = {}
var arm_dropped: bool = false
var armor_damage_stage: int = 0
var _armor_dmg_stage: int = 0
var _base_sprite_pos: Vector2 = Vector2(-12, -16)
var _last_damage_type: String = "normal"
var is_slowed: bool = false; var slow_timer: float = 0.0; var slow_amount: float = 0.0; var lava_burn_timer: float = 0.0
var is_stunned: bool = false; var stun_timer: float = 0.0; var stun_immune_timer: float = 0.0
var _fog_hide_hp_bar: bool = false
var tint_comp: TintCompositor = TintCompositor.new()
var speed_factors: FactorComposer = FactorComposer.new()

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite_rect: ColorRect = $SpriteRect
@onready var label: Label = $Label
var shadow_sprite: Sprite2D = null
var anim_sprite: AnimatedSprite2D = null
func _ready() -> void :
	z_index = 2
	if IZombieMode.is_active(): speed_factors.product_cap = IZombiePotionCombat.SPEED_CAP
	add_to_group("zombies");ZombieSpatialCache.invalidate()
	if zombie_data != null: _setup_visuals()
	set_fog_visibility(ZombieTraits.get_fog_visibility(self))
func setup(z_data: ZombieData) -> void :
	zombie_data = z_data
	if is_inside_tree(): _setup_visuals()
func _setup_visuals() -> void :
	if zombie_data == null: return
	current_health = zombie_data.max_health * custom_hp_mult
	speed = zombie_data.speed * custom_speed_mult
	armor_broken = false;is_enraged = false;arm_dropped = false;_armor_dmg_stage = 0
	trait_state.clear();remove_meta("affix_max_hp");remove_meta("affix_max_armor")
	if sprite_rect: sprite_rect.visible = false
	if label: label.visible = false
	_ensure_sprite_nodes()
	var visual_id: = ZombieMarshalVisuals.asset_id(self); var layout: = ZombieVisualAssets.get_sprite_layout(visual_id)
	_base_sprite_pos = layout.get("pos", Vector2(-12, -16))
	if anim_sprite:
		anim_sprite.position = _base_sprite_pos
		anim_sprite.scale = layout.get("scale", Vector2(0.78, 0.78))
		anim_sprite.sprite_frames = VisualAssets.get_zombie_frames(visual_id)
		tint_comp.reset();speed_factors.reset()
		tint_comp.set_base(_get_base_tint(), anim_sprite)
		anim_sprite.play("walk")
	if is_boss:
		var rd: = get_tree().root.get_node_or_null("RunData") if get_tree() != null else null
		scale = Vector2(1.28, 1.28);set_meta("boss_level", maxi(1, int(rd.get("current_act")) if rd != null else 1))
	if health_bar:
		if is_boss: UnitLevelPlate.style_boss_health_bar(health_bar)
		else:
			var styles: = VisualAssets.make_health_bar_styles(Color(0.95, 0.72, 0.15) if is_golden else Color(0.92, 0.25, 0.2))
			health_bar.add_theme_stylebox_override("background", styles["background"]);health_bar.add_theme_stylebox_override("fill", styles["fill"])
	if zombie_data.is_armored: current_armor_health = zombie_data.armor_health * custom_hp_mult
	ZombieTraits.init_zombie(self)
	ZombieDamageVisuals.init_zombie_visuals(self)
	if ZombieDuckTube.is_duck(self): ZombieDuckTube.sync_water(self, ZombieDuckTube.in_pool(self))
	if affix_id != "": ZombieAffix.apply_to_zombie(self)
	_update_health_bar();set_fog_visibility(ZombieTraits.get_fog_visibility(self))
	var gm: = get_tree().get_first_node_in_group("game_manager")
	if gm != null and gm.get("hud") != null and gm.get("hud").get("left_hint_toast") != null: gm.get("hud").get("left_hint_toast").notify_zombie_seen(zombie_data.zombie_id)

func set_fog_visibility(vis: float) -> void :
	var a: = clampf(vis, 0.0, 1.0)
	if a < 0.45: set_meta("was_in_fog", true)
	visible = a > 0.05
	modulate.a = a
	var hide_bar: = a < 0.65
	if _fog_hide_hp_bar != hide_bar:
		_fog_hide_hp_bar = hide_bar
		_update_health_bar()

func is_hidden_in_fog() -> bool: return ZombieTraits.get_fog_visibility(self) <= 0.05
func _get_base_tint() -> Color: return ZombieTraits.get_base_tint(zombie_data.zombie_id if zombie_data else "", is_golden, is_enraged)
func get_row() -> int: return row
func _get_grid_manager() -> GridManager: return get_tree().get_first_node_in_group("grid_manager") as GridManager

func _ensure_sprite_nodes() -> void :
	if shadow_sprite == null:
		shadow_sprite = Sprite2D.new();shadow_sprite.name = "Shadow"
		shadow_sprite.texture = VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
		shadow_sprite.position = Vector2(4, 38);shadow_sprite.scale = Vector2(0.95, 0.85)
		add_child(shadow_sprite);move_child(shadow_sprite, 0)
	if anim_sprite == null:
		anim_sprite = AnimatedSprite2D.new();anim_sprite.name = "AnimSprite"
		anim_sprite.position = Vector2(-12, -16);anim_sprite.scale = Vector2(0.78, 0.78)
		add_child(anim_sprite)
		if health_bar: move_child(health_bar, get_child_count() - 1)
func _update_health_bar() -> void :
	if health_bar and zombie_data:
		var total_max: = ZombieAffix.get_effective_max_total_hp(self)
		var total_current: = current_health + current_armor_health
		UnitLevelPlate.sync_zombie_plate(self, ( not _fog_hide_hp_bar) and (total_current < total_max), total_current, total_max)

func take_damage(amount: float, damage_type: String = "normal", direct_hit: bool = false) -> void :
	if not is_active: return
	var boss_cap:=float(get_meta("early_boss_damage_cap",0.0));set_meta("early_boss_damage_cap",null)
	_last_damage_type = damage_type; amount = EarlyBossCombat.adjust_incoming(self,amount)
	amount *= SecretSeedPainful.clamp_total_vuln_mult(self, ElementStatusHelper.vulnerability_mult(self) * BuildCombatEngine.get_cc_damage_mult(self, damage_type in ["trap", "spike"]) * EcoAuraHelper.get_illuminated_zombie_dmg_mult(self, get_tree()) * WeatherTrinketHelper.get_zombie_vuln_mult(self) * (float(get_meta("garlic_vuln_mult", 1.18)) if int(get_meta("garlic_vuln_until", 0)) > BattleClock.now_ms() else 1.0) * (ItemRelicBonusHelper.get_armor_damage_mult() if (current_armor_health > 0.0 and damage_type != "execute") else 1.0) * TacticalItemCombat.get_emp_vuln_mult(self))
	Sfx.play(ZombieDamageVisuals.get_hit_sfx_id(self, damage_type), 0.09, -4.0)
	var dmg_res: = ZombieTraits.modify_incoming_damage(self, IZombiePotionCombat.absorb(self, amount), damage_type)
	var armor_dmg: = float(dmg_res.get("armor_dmg", 0.0)) * ElementStatusHelper.armor_mult(self, damage_type) * TacticianCommandHelper.get_focus_armor_mult(self, damage_type)
	var hp_dmg: = float(dmg_res.get("hp_dmg", 0.0));var limited := EarlyBossCombat.limit_damage(self,armor_dmg,hp_dmg,boss_cap);armor_dmg=limited.x;hp_dmg=limited.y
	var _ab: = current_armor_health; var _hb: = current_health; var _abrk: = armor_broken
	if current_armor_health > 0.0 and armor_dmg > 0.0:
		current_armor_health -= armor_dmg
		if current_armor_health <= 0.0:
			hp_dmg += - current_armor_health / ElementStatusHelper.armor_mult(self, damage_type);current_armor_health = 0.0;armor_broken = true;hp_dmg = 0.0 if ZombieNewspaperTraits.blocks_overkill(self, damage_type) else hp_dmg;_on_armor_broken()
		elif zombie_data != null and zombie_data.armor_health > 0.0:
			var ratio: = current_armor_health / (zombie_data.armor_health * custom_hp_mult)
			var next_stage: = 2 if ratio <= 0.33 else (1 if ratio <= 0.66 else 0)
			if next_stage > _armor_dmg_stage:
				_armor_dmg_stage = next_stage;_play_sprite_nudge(0.0, 0.09)
	if direct_hit and hp_dmg > 0.0 and zombie_data != null and zombie_data.trait_id == ZombieGardenTaiji.TRAIT: hp_dmg -= ZombieGardenTaiji.share_damage(self, hp_dmg, damage_type)
	if hp_dmg > 0.0:
		current_health -= hp_dmg
		var is_machine: = zombie_data != null and zombie_data.trait_id in ["ice_crusher", "catapult_siege", "gargantuar_smash", "dr_zomboss"] or EarlyBossCombat.id(self)=="frost_ice_roller"
		if not arm_dropped and not is_machine and current_health > 0.0 and zombie_data != null and current_health <= ZombieMarshalVisuals.damage_max_hp(self) * 0.5:
			arm_dropped = true
			Sfx.play("limbs_pop", 0.06, -3.0)
			if _last_damage_type != "swallow" and not is_hidden_in_fog():
				ZombieDeathFX.spawn_arm_drop(get_parent(), position, _get_base_tint(), ZombieMarshalVisuals.asset_id(self), scale)
				_play_sprite_nudge(5.0, 0.0)
		ZombieExtendedTraits.on_damaged(self, hp_dmg, damage_type)
	ZombieDamageVisuals.sync_damage_state(self);ZombieQueenVisuals.on_damage(self)
	if _last_damage_type != "swallow" and not is_hidden_in_fog(): _hit_flash()
	_update_health_bar()
	var _da: = maxf(0.0, _ab - current_armor_health); var _dh: = maxf(0.0, _hb - maxf(0.0, current_health))
	ZombieBoneLord.on_damage(self, _da + _dh);ZombieRedEyeTyrant.on_damage(self, _da + _dh);BattleMetricsService.record_damage(self, _da, _dh, damage_type, armor_broken and not _abrk);WarlordEconomyHelper.on_zombie_damaged(self, _da + _dh, damage_type)
	TacticianCommandHelper.try_focus_execute(self, damage_type);if current_health <= 0.0: die()

func _on_armor_broken(suppress_pop: bool = false) -> void :
	ZombieTraits.on_armor_broken(self);EarlyBossCombat.break_armor(self)
	if not ZombieBoneLord.begin_armor_break(self, suppress_pop) and not ZombieRedEyeTyrant.begin_armor_break(self, suppress_pop) and not ZombieLongneck.begin_helmet_break(self, suppress_pop) and not ZombieCanalCombatVisuals.begin_armor_break(self, suppress_pop) and not ZombieDuckTube.armor_break(self, suppress_pop) and not ZombieFrostRoller.is_roller(self) and not suppress_pop and not is_hidden_in_fog():
		ZombieDeathFX.spawn_armor_pop(get_parent(), position, zombie_data.zombie_id if zombie_data else "cone", _get_base_tint(), scale)

func _play_sprite_nudge(dx: float, rot: float) -> void :
	if anim_sprite == null or ZombieMechanicAnimHelper.apply_nudge(self, dx, rot): return
	var tw: = create_tween()
	if dx != 0.0:
		tw.tween_property(anim_sprite, "position:x", _base_sprite_pos.x + dx, 0.05)
		tw.tween_property(anim_sprite, "position:x", _base_sprite_pos.x, 0.09)
	if rot != 0.0:
		tw.tween_property(anim_sprite, "rotation", rot, 0.04)
		tw.tween_property(anim_sprite, "rotation", 0.0, 0.08)

func _hit_flash() -> void :
	if anim_sprite == null: return
	tint_comp.play_hit_flash(self, anim_sprite, Color(1.7, 1.7, 1.7, 1.0), 0.12)

func die() -> void :
	if not is_active: return
	ZombieGadgetHelper.remove_sled_sprite(self);ZombieQueenVisuals.ensure_armless_death(self);ZombieMarshalVisuals.ensure_armless_death(self);ZombieBannerVisuals.ensure_armless_death(self);ZombieBoneLord.cleanup(self);ZombieRedEyeTyrant.cleanup(self);is_active = false;ZombieSpatialCache.invalidate();ZombieGardenTaiji.on_departure(self)
	if not ZombossBattleController.is_zomboss(self) and _last_damage_type != "swallow" and not is_hidden_in_fog():
		var frame_tex: Texture2D = null
		if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(anim_sprite.animation):
			frame_tex = anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
		var zid: = "newspaper_angry" if (zombie_data != null and zombie_data.zombie_id == "newspaper" and (armor_broken or is_enraged or current_armor_health <= 0.0)) else ZombieMarshalVisuals.asset_id(self)
		var sp_scale: = anim_sprite.scale if anim_sprite else Vector2(0.78, 0.78)
		var sp_flip: = anim_sprite.flip_h if anim_sprite != null else false
		if ZombieFrostRoller.spawn_death(self) or (_last_damage_type != "burn" and (ZombieTackleCaptain.spawn_death(self) or ZombieEarlyBossVisuals.spawn_death(self))): pass
		elif _last_damage_type == "burn":
			ZombieDeathFX.spawn_ash_death(get_parent(), position, frame_tex, scale, zid, _base_sprite_pos, sp_scale, sp_flip)
		elif not ZombieDuckTube.spawn_death(self) and not ZombieCanalDeathFX.spawn_death(self) and not ZombieLongneck.spawn_death(self) and not ZombieBoneAcolyte.spawn_death(self) and not ZombieBoneLord.spawn_death(self) and not ZombieRedEyeTyrant.spawn_death(self):
			ZombieDeathFX.spawn_normal_death(get_parent(), position, frame_tex, _get_base_tint(), scale, _last_damage_type == "ice", zid, is_eating, _base_sprite_pos, sp_scale, sp_flip)
			if current_armor_health > 0 and zombie_data != null and zombie_data.is_armored and zombie_data.trait_id != "ice_crusher": ZombieDeathFX.spawn_armor_pop(get_parent(), position, zid, _get_base_tint(), scale)
	ZombieTraits.on_death(self, _get_grid_manager());BuildCombatEngine.on_zombie_died(self, get_parent())
	EventBus.zombie_died.emit(self)
	queue_free()

func apply_slow(amount: float, duration: float) -> void :
	var eff: = ZombieTraits.adjust_slow_amount(self, amount)
	if eff <= 0.0: return
	is_slowed = true;slow_amount = eff;slow_timer = duration * BrainTraitService.get_zombie_cc_dur_mult() * ZombieAffix.get_cc_dur_mult(self);UnlockService.add_stat("total_cc_hits", 1, false)
	tint_comp.set_factor("slow", Color(0.55, 0.82, 1.0), anim_sprite)
	speed_factors.set_factor("slow", maxf(0.15, 1.0 - slow_amount))
	_sync_anim_speed()

func apply_stun(duration: float, source: String = "butter") -> bool:
	if not BuildCombatEngine.apply_stun_to_zombie(self, duration, source): return false
	UnlockService.add_stat("total_cc_hits", 1, false);return true

func strip_metal_armor(max_strip: float, suppress_pop: bool = false) -> float:
	if not is_active or current_armor_health <= 0.0: return 0.0
	var taken: = minf(current_armor_health, max_strip)
	current_armor_health -= taken
	if current_armor_health <= 0.0:
		current_armor_health = 0.0;armor_broken = true;_on_armor_broken(suppress_pop)
	ZombieDamageVisuals.sync_damage_state(self);_update_health_bar()
	return taken

func apply_wind_pushback(dx: float, stagger_slow: float = 0.0) -> void :
	if not is_active: return
	var eff_dx: = dx * (0.0 if ZombieAcrobatTraits.is_knockback_immune(self) else (0.35 if is_boss else (0.5 if (zombie_data != null and zombie_data.trait_id == "ice_crusher") else 1.0)))
	position.x = minf(1180.0, position.x + eff_dx);ZombieDuckTube.clamp_pushback(self)
	if is_eating: _stop_eating()
	if stagger_slow > 0.0: apply_slow(stagger_slow, 1.5)

func _process(delta: float) -> void :
	if not is_active: return
	IZombiePotionCombat.tick(self, delta);_process_slow(delta);ElementStatusHelper.tick(self, delta)
	if not is_active: return
	var stunned_now: = BuildCombatEngine.tick_zombie_stun(self, delta)
	ZombieTraits.process_terrain_hazard(self, _get_grid_manager(), delta)
	if stunned_now and zombie_data != null and zombie_data.trait_id == ZombieGardenTaiji.TRAIT: ZombieGardenTaiji.tick_cooldown(self, delta)
	if stunned_now: ZombieBoneAcolyte.cancel_cast(self);EarlyBossCombat.on_stun(self)
	if not is_active or stunned_now or ZombieTraits.process_special_state(self, delta): return
	_process_movement(delta)

func set_speed_factor(key: String, mult: float) -> void :
	speed_factors.set_factor(key, mult);_sync_anim_speed()

func _sync_anim_speed() -> void :
	if anim_sprite == null: return
	if is_stunned: anim_sprite.speed_scale = 0.0;return
	var sp: = ZombieNewspaperTraits.get_anim_speed_mult(self) * (1.0 - slow_amount if is_slowed else 1.0)
	anim_sprite.speed_scale = maxf(0.35, sp) if is_slowed else sp

func _process_slow(delta: float) -> void :
	if not is_slowed: return
	slow_timer -= delta
	if slow_timer <= 0:
		is_slowed = false;slow_amount = 0.0
		tint_comp.clear_factor("slow", anim_sprite);speed_factors.clear_factor("slow")
		_sync_anim_speed()
	else:
		tint_comp.set_factor("slow", Color(0.55, 0.82, 1.0), anim_sprite)
		speed_factors.set_factor("slow", maxf(0.15, 1.0 - slow_amount))
		_sync_anim_speed()

func _process_movement(delta: float) -> void :
	if ZombieDuckTube.guard_water(self): return
	var grid: = _get_grid_manager(); var cur_terrain: = TerrainRule.TerrainType.GRASS
	if grid:
		var raw_col: int = RoofLayoutHelper.world_col(grid, position.x)
		if raw_col >= 0 and raw_col < GridManager.COLS: cur_terrain = grid.get_terrain_at(row, raw_col)
	if not ZombieDuckTube.sync_water(self, cur_terrain == TerrainRule.TerrainType.WATER): BodyShaderHelper.sync_zombie_water(self, cur_terrain == TerrainRule.TerrainType.WATER, delta)
	if is_eating: _attack_plant(delta);return
	speed_factors.set_factor("offscreen", OFF_BATTLEFIELD_SPEED_MULT if position.x > OFF_BATTLEFIELD_X else 1.0)
	if grid: speed_factors.set_factor("terrain", TerrainRule.get_zombie_speed_mult(cur_terrain))
	var env_ctrl: = get_tree().get_first_node_in_group("environment_controller")
	speed_factors.set_factor("env", float(env_ctrl.call("get_zombie_speed_mult")) if (env_ctrl and env_ctrl.has_method("get_zombie_speed_mult")) else 1.0)
	speed_factors.set_factor("brain", BrainTraitService.get_zombie_speed_mult())
	position.x -= speed * speed_factors.get_product() * delta; RoofLayoutHelper.sync_entity_y(self, grid, row)
	if ZombieDuckTube.guard_water(self): return
	if position.x <= 40:
		_reach_house();return
	_check_plant_collision()

func _check_plant_collision() -> void :
	var grid: = _get_grid_manager()
	if grid == null: return
	var col: = RoofLayoutHelper.world_col(grid, position.x)
	var plant: = grid.get_bite_target_at(row, col) if grid.has_method("get_bite_target_at") else grid.get_plant_at(row, col)
	if plant != null and is_instance_valid(plant) and plant.is_active:
		if plant.plant_data != null and plant.plant_data.plant_type == "trap": return
		if MultiCellHelper.is_in_bite_range(position, plant, 50.0):
			if ZombieTraits.on_before_bite(self, plant): return
			is_eating = true;current_target = plant;attack_timer = ZombieTraits.get_bite_cooldown(self);IZombiePotionCombat.reveal(self);ZombieCanalCombatVisuals.begin_contact(self)
			var eat_anim: = ZombieDamageVisuals.get_anim_name(self, ZombieTraits.get_eat_anim(self))
			if anim_sprite and anim_sprite.animation != eat_anim and not ZombieQueenVisuals.has_pose(self) and not ZombieMarshalVisuals.has_pose(self): anim_sprite.play(eat_anim)

func _attack_plant(delta: float) -> void :
	if current_target == null or not is_instance_valid(current_target) or not current_target.is_active or not MultiCellHelper.is_in_bite_range(position, current_target, 72.0):
		_stop_eating();return
	attack_timer -= delta * IZombiePotionCombat.bite_speed(self);ZombieCanalCombatVisuals.sync_contact_pose(self);ZombieQueenVisuals.sync_melee(self)
	if attack_timer <= 0:
		attack_timer = ZombieTraits.get_bite_cooldown(self)
		Sfx.play(ZombieCanalCombatVisuals.melee_sfx(self), 0.12, -3.0);IZombiePotionCombat.bite_plant(self, current_target, zombie_data.attack_damage * custom_dmg_mult * BrainTraitService.get_zombie_bite_mult() * ZombieNewspaperTraits.get_bite_damage_mult(self));ZombieAttackFX.on_bite(self, current_target)
		if not is_instance_valid(current_target) or not current_target.is_active:
			_stop_eating()

func _stop_eating() -> void :
	is_eating = false;current_target = null;trait_state.erase("queen_melee_hit")
	var walk_anim: = ZombieDamageVisuals.get_anim_name(self, ZombieTraits.get_walk_anim(self))
	if anim_sprite and anim_sprite.animation != walk_anim and not ZombieQueenVisuals.has_pose(self) and not ZombieMarshalVisuals.has_pose(self): anim_sprite.play(walk_anim)

func _reach_house() -> void :
	is_active = false;ZombieSpatialCache.invalidate();ZombieGardenTaiji.on_departure(self);EventBus.zombie_reached_house.emit(self);queue_free()
