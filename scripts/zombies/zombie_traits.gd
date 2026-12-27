extends RefCounted
class_name ZombieTraits
static func get_base_tint(zombie_id: String, is_golden: bool, is_enraged: bool) -> Color:
	if zombie_id == "yeti_treasure":
		return Color(0.92, 0.98, 1.25, 1.0)
	if zombie_id in ["frost_ice_roller","frontyard_tackle_captain","frontyard_bucket_breaker","frost_rime_guard"]: return Color.WHITE
	if is_golden: return Color(1.25, 1.05, 0.35, 1.0)
	if is_enraged: return Color(1.3, 0.68, 0.68, 1.0)
	return Color.WHITE
static func init_zombie(zb: ZombieBase) -> void :
	if zb == null or zb.zombie_data == null:
		return
	if zb.zombie_data.trait_id == "jack_boom":
		if IZombieMode.is_active(): IZombieCombatHooks.init_iz_jack_boom(zb)
		else: zb.trait_state["fuse"] = randf_range(5.0, 9.5);zb.trait_state["opening"] = false
	elif zb.zombie_data.trait_id == "dance_summon":
		zb.trait_state["summon_cd"] = 2.4
		zb.trait_state["summons_done"] = 0
		zb.trait_state["dancer_refs"] = []
		zb.trait_state["moonwalk_timer"] = 1.8
		zb.speed *= 4.5
	ZombieDiscoTraits.init_zombie(zb);ZombieSpecialTraits.on_zombie_spawned(zb);ZombieExtendedTraits.on_spawn(zb);ZombieMechanicTraits.on_spawn(zb);PowerCurseItemEffects.apply_iron_carapace(zb);TacticalItemCombat.record_initial_armor(zb);SecretSeedPainful.on_zombie_spawned(zb);SecretSeedVampire.on_zombie_spawned(zb);SecretSeedParty.on_zombie_spawned(zb)
static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Dictionary:
	if damage_type == "true":
		return {"armor_dmg": 0.0, "hp_dmg": amount}
	amount = SecretSeedPainful.modify_incoming_damage(zb, amount, damage_type);amount = SecretSeedVampire.modify_incoming_damage(zb, amount, damage_type)
	amount *= TravelEnemyContracts.modify_damage_mult(zb) * ZombiePansidongTraits.get_damage_mult(zb) * ZombieAcrobatTraits.get_damage_mult(zb, damage_type);amount = BoneMarshalBattle.absorb(zb, amount, damage_type);amount = BossPhaseShieldHelper.modify_damage(zb, amount, damage_type);amount = BiomeEnvCombatHooks.modify_zombie_damage(zb, amount, damage_type)
	if zb == null or zb.zombie_data == null or zb.current_armor_health <= 0.0:
		return {"armor_dmg": 0.0, "hp_dmg": ZombieNewspaperTraits.modify_post_break_damage(zb, amount, damage_type)}
	var ext_dmg: Variant = ZombieExtendedTraits.modify_incoming_damage(zb, amount, damage_type)
	if ext_dmg != null: return ext_dmg as Dictionary
	var mech_dmg: Variant = ZombieMechanicTraits.modify_incoming_damage(zb, amount, damage_type)
	if mech_dmg != null: return mech_dmg as Dictionary
	var tr: = zb.zombie_data.trait_id; var armor_m: = PowerCurseItemEffects.get_armor_hit_mult(damage_type)
	if tr == "shield_front": return {"armor_dmg": 0.0, "hp_dmg": amount} if damage_type in ["trap", "burn", "fume", "lob"] else TacticalItemCombat.apply_armor_pierce(zb, {"armor_dmg": amount * armor_m, "hp_dmg": 0.0})
	return TacticalItemCombat.apply_armor_pierce(zb, {"armor_dmg": amount * armor_m, "hp_dmg": 0.0})

static func get_walk_anim(zb: ZombieBase) -> String:
	if ZombieNewMechVisuals.is_new_mech(zb): return ZombieNewMechVisuals.get_walk_anim(zb)
	if ZombieFrostRoller.is_roller(zb): return ZombieFrostRoller.walk(zb)
	if ZombieTackleCaptain.is_captain(zb): return ZombieTackleCaptain.action(zb,"walk")
	if ZombieEarlyBossVisuals.is_early_humanoid(zb): return ZombieEarlyBossVisuals.action(zb,"walk")
	if ZombieDuckTube.is_duck(zb): return ZombieDuckTube.action(zb, false)
	if zb != null and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		if ((bool(zb.trait_state.get("vaulted", false)) and (zb.zombie_data == null or zb.zombie_data.trait_id != "pogo_bounce")) or bool(zb.trait_state.get("helmet_lost", false))) and zb.anim_sprite.sprite_frames.has_animation("walk_alt"):
			return "walk_alt"
	return ZombieExtendedTraits.get_walk_anim(zb)

static func get_eat_anim(zb: ZombieBase) -> String:
	if ZombieNewMechVisuals.is_new_mech(zb): return ZombieNewMechVisuals.get_eat_anim(zb)
	if ZombieFrostRoller.is_roller(zb): return "eat_broken" if zb.current_armor_health<=0.0 else "eat"
	if ZombieTackleCaptain.is_captain(zb): return ZombieTackleCaptain.action(zb,"eat")
	if ZombieEarlyBossVisuals.is_early_humanoid(zb): return ZombieEarlyBossVisuals.action(zb,"eat")
	if ZombieDuckTube.is_duck(zb): return ZombieDuckTube.action(zb, true)
	if zb != null and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		if bool(zb.trait_state.get("helmet_lost", false)) and zb.anim_sprite.sprite_frames.has_animation("eat_alt"):
			return "eat_alt"
	return ZombieExtendedTraits.get_eat_anim(zb)

static func on_armor_broken(zb: ZombieBase) -> void :
	TravelEnemyContracts.on_armor_broken(zb);TacticalItemCombat.on_armor_broken(zb);SecretSeedPainful.on_armor_broken(zb)
	if zb == null or zb.anim_sprite == null:
		return
	var trait_id: = zb.zombie_data.trait_id if zb.zombie_data else ""
	if trait_id == "enrage_on_break":
		ZombieNewspaperTraits.on_paper_broken(zb)
		return
	Sfx.play("armor_break", 0.08)
	if ZombieExtendedTraits.on_armor_broken(zb):
		ZombieDamageVisuals.sync_damage_state(zb)
		return
	ZombieDlcTraits.on_armor_broken(zb)
	if trait_id == "heavy_charge" or (zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("walk_alt")):
		zb.trait_state["helmet_lost"] = true
		var h_anim: = ZombieDamageVisuals.get_anim_name(zb, get_eat_anim(zb) if zb.is_eating else get_walk_anim(zb))
		ZombieDamageVisuals.play_preserve_progress(zb.anim_sprite, h_anim)
		ZombieDamageVisuals.sync_damage_state(zb)
		return
	var zid: = zb.zombie_data.zombie_id if zb.zombie_data != null else ""
	if zb.is_boss or zb.has_meta("bone_armor") or not (zid in ["cone", "bucket", "screendoor"]):
		zb.remove_meta("bone_armor")
		ZombieDamageVisuals.sync_damage_state(zb)
		return
	var prev_f: = zb.anim_sprite.frame; var prev_p: = zb.anim_sprite.frame_progress
	zb.anim_sprite.sprite_frames = VisualAssets.get_zombie_frames("basic")
	var b_anim: = ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk")
	zb.anim_sprite.play(b_anim)
	var b_cnt: = zb.anim_sprite.sprite_frames.get_frame_count(b_anim) if zb.anim_sprite.sprite_frames != null else 0
	if b_cnt > 0: zb.anim_sprite.set_frame_and_progress(prev_f % b_cnt, prev_p)
	ZombieDamageVisuals.sync_damage_state(zb)


static func _apply_newspaper_angry(zb: ZombieBase) -> void :
	ZombieNewspaperTraits.apply_angry(zb)


static func on_before_bite(zb: ZombieBase, plant: Node) -> bool:
	if zb == null or zb.zombie_data == null or plant == null:
		return false
	if HeavyOrdnanceService.is_gravity_suppressed(zb) and zb.zombie_data.trait_id in ["pole_vault", "pogo_bounce", "dolphin_leap"]:
		return false
	var special: Variant = ZombieSpecialTraits.on_before_bite(zb, plant)
	if special != null: return bool(special)
	if BiomeEnvCombatHooks.on_before_bite(zb, plant): return true
	var ext_b: Variant = ZombieExtendedTraits.on_before_bite(zb, plant)
	if ext_b != null: return bool(ext_b)
	var mech_b: Variant = ZombieMechanicTraits.on_before_bite(zb, plant)
	if mech_b != null: return bool(mech_b)
	if zb.zombie_data.trait_id == "pole_vault" and not bool(zb.trait_state.get("vaulted", false)):
		zb.trait_state["vaulted"] = true
		zb.trait_state["vaulting"] = true
		zb.trait_state["vault_timer"] = 0.65
		zb.trait_state["vault_dur"] = 0.65
		zb.trait_state["vault_start_x"] = zb.position.x
		zb.trait_state["vault_end_x"] = maxf(90.0, plant.position.x - 62.0)
		if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("jump"):
			zb.anim_sprite.play("jump")
		Sfx.play("pole_vault", 0.05, -2.0)
		return true
	return false


static func process_special_state(zb: ZombieBase, delta: float) -> bool:
	if EarlyBossCombat.tick(zb,delta): return true
	SecretSeedVampire.tick_zombie_state(zb, delta)
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return false
	if float(zb.trait_state.get("lost_paper_timer", 0.0)) > 0.0:
		var lt: = float(zb.trait_state["lost_paper_timer"]) - delta
		zb.trait_state["lost_paper_timer"] = lt
		if lt <= 0.0:
			_apply_newspaper_angry(zb)
		return true

	if bool(zb.trait_state.get("vaulting", false)):
		var dur: = maxf(0.1, float(zb.trait_state.get("vault_dur", 0.65)))
		var rem: = float(zb.trait_state.get("vault_timer", 0.0)) - delta
		zb.trait_state["vault_timer"] = rem
		var t: = clampf(1.0 - rem / dur, 0.0, 1.0)
		zb.position.x = lerpf(float(zb.trait_state["vault_start_x"]), float(zb.trait_state["vault_end_x"]), t)
		if zb.anim_sprite:
			zb.anim_sprite.position.y = zb._base_sprite_pos.y - sin(t * PI) * float(zb.trait_state.get("vault_arc", 38.0))
		if rem <= 0.0:
			zb.trait_state["vaulting"] = false
			if zb.zombie_data.trait_id == "pole_vault":
				zb.speed = 21.0 * zb.custom_speed_mult
				if zb.has_meta("iz_vault_shield"): zb.current_armor_health += 180.0
				IZombieUpgradeService.on_polevault_landed(zb)
			if zb.anim_sprite:
				zb.anim_sprite.position = zb._base_sprite_pos
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, get_walk_anim(zb)))
		return true

	if float(zb.trait_state.get("vault_bonk_t", 0.0)) > 0.0: return ZombieSpecialTraits._tick_polevault_bonk(zb, delta)
	ZombieMechanicAnimHelper.tick_locomotion(zb, delta)
	if not zb.is_boss and zb.zombie_data.trait_id == "jack_boom" and not bool(zb.trait_state.get("jack_disarmed", false)):
		return _process_jack_boom(zb, delta)
	var ext_p: Variant = ZombieExtendedTraits.process_state(zb, delta)
	if ext_p != null: return bool(ext_p)
	var mech_p: Variant = ZombieMechanicTraits.process_state(zb, delta)
	if mech_p != null: return bool(mech_p)
	var sp_res: Variant = ZombieSpecialTraits.process_special_state(zb, delta)
	if sp_res != null: return bool(sp_res)
	return false


static func _process_jack_boom(zb: ZombieBase, delta: float) -> bool:
	if IZombieMode.is_active(): return IZombieCombatHooks.process_iz_jack_boom(zb, delta)
	if bool(zb.trait_state.get("opening", false)):
		var ot: = float(zb.trait_state.get("open_timer", 0.0)) - delta
		zb.trait_state["open_timer"] = ot
		if ot <= 0.0:
			_detonate_jack_box(zb)
		return true
	if zb.position.x < 1060.0 and zb.position.x > 250.0:
		ZombieSpecialTraits.tick_jack_music(zb, delta)
		var rate: = (1.0 - zb.slow_amount * 0.65) if zb.is_slowed else 1.0
		var fuse: = float(zb.trait_state.get("fuse", 6.0)) - delta * rate
		zb.trait_state["fuse"] = fuse
		var low_hp: = zb.current_health <= zb.zombie_data.max_health * zb.custom_hp_mult * 0.35 and zb.position.x < 960.0
		if fuse <= 0.0 or low_hp:
			zb.trait_state["opening"] = true
			zb.trait_state["open_timer"] = 0.85
			zb.is_eating = false
			if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("open"):
				zb.anim_sprite.play("open")
			Sfx.play("jack_open", 0.05, -2.0)
			return true
	return false


static func _detonate_jack_box(zb: ZombieBase) -> void :
	if not zb.is_active:
		return
	zb.is_active = false
	var dmg: = (IZombieCombatHooks.JACK_DETONATE_DAMAGE if IZombieMode.is_active() else 99999.0) * zb.custom_dmg_mult
	var grid: = zb._get_grid_manager()
	var blast_r: float = IZombieUpgradeService.get_jack_radius(zb)
	if grid != null:
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.is_active and plant.position.distance_to(zb.position) <= blast_r:
				plant.take_damage(dmg, zb)
	IZombieUpgradeService.on_jack_detonated(zb)
	if not zb.is_hidden_in_fog() and zb.get_parent():
		ZombieDeathFX.spawn_jack_explosion(zb.get_parent(), zb.position)
		FeedbackFX.shake_node(zb.get_parent(), 5.5, 0.22)
	EventBus.zombie_died.emit(zb)
	zb.queue_free()


static func adjust_slow_amount(zb: ZombieBase, amount: float) -> float:
	if zb == null or zb.zombie_data == null:
		return amount
	var tr: = zb.zombie_data.trait_id
	var ext_s: Variant = ZombieExtendedTraits.adjust_slow_amount(zb, amount)
	if ext_s != null: return float(ext_s) * TravelEnemyContracts.adjust_slow_mult(zb) * BiomeEnvCombatHooks.get_zombie_slow_mult(zb)
	var mech_s: Variant = ZombieMechanicTraits.adjust_slow_amount(zb, amount)
	if mech_s != null: return float(mech_s) * TravelEnemyContracts.adjust_slow_mult(zb) * BiomeEnvCombatHooks.get_zombie_slow_mult(zb)
	if tr == "ice_crusher" or (ZombieFrostRoller.is_roller(zb) and zb.current_armor_health > 0.0) or (tr == "shield_front" and zb.current_armor_health > 0.0 and not (zb._last_damage_type in ["lob", "fume"])):
		return 0.0
	var out: = amount
	if tr == "agile_imp":
		out *= 0.7
	elif tr in ["night_haste", "heavy_charge"]:
		out *= 0.5
	var resist: = float(zb.trait_state.get("affix_slow_resist", 0.0)) * ItemRelicBonusHelper.get_slow_resist_mult()
	return out * maxf(0.0, 1.0 - resist) * ZombieNewspaperTraits.get_slow_mult(zb) * TravelEnemyContracts.adjust_slow_mult(zb) * BiomeEnvCombatHooks.get_zombie_slow_mult(zb) * IZombieRogueRuntime.get_slow_mult(zb)


static func get_bite_cooldown(zb: ZombieBase) -> float:
	if zb == null or zb.zombie_data == null:
		return 1.0
	var base: = zb.zombie_data.attack_cooldown
	var cd: = base * ZombieNewspaperTraits.get_bite_cd_mult(zb)
	return cd * float(zb.trait_state.get("affix_bite_mult", 1.0)) * TacticalItemEffects.get_bite_cd_mult(zb) * BiomeEnvCombatHooks.get_zombie_bite_cd_mult(zb) * SecretSeedPainful.get_bite_cooldown_mult(zb)


static func on_death(zb: ZombieBase, grid: GridManager) -> void :
	TravelEnemyContracts.on_death(zb, grid)
	if zb == null or zb.zombie_data == null or grid == null:
		return
	if zb.zombie_data.trait_id == "frost_aura":
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.position.distance_to(zb.position) <= 130.0:
				plant.attack_timer += 0.8 * ElementStatusHelper.control_duration_mult(plant)
	ZombieDlcTraits.on_death(zb, grid);ZombieMechanicTraits.on_death(zb, grid);ZombieDiscoTraits.on_death(zb, grid)


static func get_fog_visibility(zb: ZombieBase) -> float:
	if zb == null or zb.get_tree() == null:
		return 1.0
	var env: = zb.get_tree().get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_fog_visibility_at"):
		return float(env.call("get_fog_visibility_at", zb.position))
	return 1.0


static func process_terrain_hazard(zb: ZombieBase, grid: GridManager, delta: float) -> void :
	if zb == null or grid == null or not zb.is_active:
		return
	var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var dps: = TerrainRule.get_zombie_burn_dps(grid.get_terrain_at(zb.row, col))
	if dps <= 0.0:
		zb.lava_burn_timer = 0.0
		return
	zb.lava_burn_timer += delta
	if zb.lava_burn_timer >= 0.5:
		zb.lava_burn_timer -= 0.5
		zb.take_damage(dps * 0.5, "burn")
		if zb.is_active and not zb.is_hidden_in_fog() and zb.get_parent():
			FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(0, 12), Color(1.0, 0.45, 0.12))


static func _spawn_rage_popup(zb: ZombieBase, txt: String = "怒!") -> void :
	if zb.is_hidden_in_fog():
		return
	var p: = zb.get_parent()
	if p == null:
		return
	var lbl: = Label.new()
	lbl.position = zb.position + Vector2(-12, -72)
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.22))
	lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	p.add_child(lbl)
	var tw: = lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)
