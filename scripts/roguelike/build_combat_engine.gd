extends RefCounted
class_name BuildCombatEngine



static var wave_cc_procs: int = 0
static var wave_ash_kills: int = 0
static var marigold_wave_gold: int = 0


static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd() -> Node:
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func reset_wave_counters() -> void :
	BattleClock.reset()
	AshBossRefundService.reset()
	wave_cc_procs = 0
	wave_ash_kills = 0
	BuildCombatOffense.reset_wave_state()
	marigold_wave_gold = 0
	WeatherTrinketHelper.reset_wave_state()
	EnvAdaptItemEffects.reset_wave_counters()
	DuoSynergyEffects.reset_wave_counters()
	DlcItemEffects.reset_wave_counters()
	PowerCurseItemEffects.reset_wave_counters(_rd())
	TacticalItemEffects.reset_wave_counters()
	TacticalItemCombat.reset_wave_counters()
	HeavyOrdnanceService.reset_wave_counters()
	TriggerItemEffects.reset_wave_counters()
	VitalityCombatEffects.reset_wave_counters()


static func apply_stun_to_zombie(zb: Node, duration: float, source: String = "butter") -> bool:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return false
	if BossControlService.is_mainline_control_boss(zb):
		return BossControlService.apply_boss_stun(zb as ZombieBase, duration, source)
	var is_mech: bool = ZombieCCResistanceService.is_mechanic_stun(source)
	if not is_mech and float(zb.get("stun_immune_timer")) > 0.0:
		return false
	if not is_mech and ZombieControlHelper.try_consume_cc_shield(zb):
		return false
	var boss: = bool(zb.get("is_boss"))
	var was_stunned: bool = bool(zb.get("is_stunned"))
	var st_v: Variant = zb.get("trait_state")
	var cc_mult: float = float((st_v as Dictionary).get("affix_cc_dur_mult", 1.0)) if st_v is Dictionary else 1.0
	var eff_dur: float = duration if is_mech else (duration * 0.45 * BrainTraitService.get_zombie_cc_dur_mult() * cc_mult if boss else ZombieCCResistanceService.resolve_non_boss_stun_duration(zb, duration, source, not was_stunned))
	zb.set("is_stunned", true)
	zb.set_meta("stun_source", source)
	zb.set("stun_timer", maxf(float(zb.get("stun_timer")), eff_dur))
	if not is_mech:
		zb.set("stun_immune_timer", eff_dur + (3.2 if boss else 0.85))
		var zch: Script = load("res://scripts/zombies/zombie_control_helper.gd") as Script
		if zch != null: zch.call("stamp_global_stun_lock", zb, eff_dur)
		if not was_stunned and not boss:
			ZombieCCResistanceService.record_elite_dr_hit(zb, source)
	ZombieCCVisuals.sync_stun_visual(zb)
	(load("res://scripts/zombies/zombie_acrobat_traits.gd") as Script).call("on_stun", zb, source)
	if not is_mech:
		wave_cc_procs += 1
	var is_ice_cc: = ZombieCCVisuals.is_ice_source(source)
	if zb is ZombieBase: BossPatrolInterruptHelper.on_stunned(zb as ZombieBase)
	if not is_ice_cc:
		Sfx.play("butter_stun", 0.08, -3.0)
	elif source != "ice_shroom":
		Sfx.play("ice_freeze", 0.08, -6.0)
	return true


static func tick_zombie_stun(zb: Node, delta: float) -> bool:
	if zb == null:
		return false
	var imm: = float(zb.get("stun_immune_timer"))
	if imm > 0.0:
		zb.set("stun_immune_timer", maxf(0.0, imm - delta))
	if not bool(zb.get("is_stunned")):
		return false
	var st: = float(zb.get("stun_timer")) - delta
	zb.set("stun_timer", st)
	if st <= 0.0:
		zb.set("is_stunned", false);zb.set("stun_timer", 0.0)
		zb.remove_meta("stun_source")
		ZombieCCVisuals.sync_stun_visual(zb)
		return false
	return true


static func get_cc_damage_mult(zb: Node, is_spike: bool = false) -> float:
	if IZombieMode.is_active() or zb == null or not (bool(zb.get("is_slowed")) or bool(zb.get("is_stunned"))):
		return 1.0
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var bonus: = minf(1.15, float(prof["cc_vuln_pct"]) + minf(0.4, float(wave_cc_procs / 5) * 0.04))
	if is_spike:
		bonus += float(prof["spike_cc_mult"])
	return 1.0 + bonus


static func try_proc_butter(zb: Node, boost_if_slowed: bool, _parent: Node) -> bool:
	if IZombieMode.is_active() or zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return false
	var chance: = float(BuildArchetypeService.get_active_profile(_rd())["butter_chance"])
	if chance <= 0.0:
		return false
	if boost_if_slowed or bool(zb.get("is_slowed")):
		chance = minf(0.75, chance * 1.35)
	return apply_stun_to_zombie(zb, 1.75, "butter_passive") if randf() < chance else false


static func on_zombie_died(zb: Node, parent: Node) -> void :
	if IZombieMode.is_active(): return
	var z2d: = zb as Node2D
	if z2d == null or parent == null:
		return
	var fog_g: = WeatherTrinketHelper.claim_fog_kill_gold(zb)
	if fog_g > 0 and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_floating_text(parent, z2d.position + Vector2(0, -60), "+%dG" % fog_g, Color(1.0, 0.88, 0.28), 14)
	var shatter: = float(BuildArchetypeService.get_active_profile(_rd())["shatter_dmg"])
	if shatter <= 0.0 or not (bool(zb.get("is_slowed")) or bool(zb.get("is_stunned"))) or _tree() == null:
		return
	var final_s: = shatter * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
	var now_ms: = BattleClock.now_ms()
	for other_v in _tree().get_nodes_in_group("zombies"):
		var other: = other_v as Node2D
		if other != null and is_instance_valid(other) and other != zb and bool(other.get("is_active")) and other.position.distance_to(z2d.position) <= 115.0:
			if now_ms - int(other.get_meta("shatter_icd_ms", -99999)) < 1500:
				continue
			other.set_meta("shatter_icd_ms", now_ms)
			other.call("take_damage", final_s, "ice")
			if is_instance_valid(other) and bool(other.get("is_active")) and other.has_method("apply_slow"):
				if bool(other.call("apply_slow", 0.45, 2.5, "frost_shatter")):
					ElementStatusHelper.mark_cold(other)
	if not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(parent, z2d.position, Color(0.45, 0.9, 1.0, 0.88), 96.0, 0.28)
		Sfx.play("ice_freeze", 0.12, -5.0)


static func on_ash_detonate(plant: Node, gm: Node, killed_count: int, mode: String, base_dmg: float, base_range: float, hit_boss: bool = false, rewardable_killed_count: int = -1) -> void :
	if IZombieMode.is_active(): return
	DuoSynergyService.on_ash_detonate(plant, gm, mode, base_range)
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var eff_reward_kills: int = killed_count if rewardable_killed_count < 0 else rewardable_killed_count
	wave_ash_kills += eff_reward_kills
	var sun_per: = float(prof["ash_kill_sun"])
	AshBossRefundService.try_refund(gm, _rd(), eff_reward_kills, hit_boss, sun_per > 0.0)
	var p2d: = plant as Node2D
	var pnode: = plant.get_parent() if plant != null else gm
	if sun_per > 0.0 and eff_reward_kills > 0:
		var refund: = mini(200, int(round(float(eff_reward_kills) * sun_per)))
		var eb: = _tree().root.get_node_or_null("EventBus") if _tree() else null
		if eb != null:
			eb.sun_collected.emit(refund)
		if pnode != null and p2d != null:
			FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0, -44), "+%d☀" % refund, Color(1.0, 0.9, 0.3), 15)

	var cd_per: = float(prof["ash_kill_cd"])
	if cd_per > 0.0 and eff_reward_kills > 0 and gm != null and gm.get("hud") != null:
		reduce_bomber_cooldowns(gm.get("hud") as Node, minf(6.0, float(eff_reward_kills) * cd_per))

	var aftershock: = float(prof["ash_aftershock"])
	if aftershock > 0.0 and gm != null and is_instance_valid(gm) and p2d != null:
		var wpos: = p2d.position
		var row_i: = int((plant.get("grid_pos") as Vector2i).y) if plant.get("grid_pos") is Vector2i else 0
		var tw: = gm.create_tween()
		tw.tween_interval(0.52)
		tw.tween_callback( func() -> void :
			if is_instance_valid(gm):
				_trigger_aftershock(gm, wpos, row_i, mode, base_dmg * aftershock, base_range)
		)


static func reduce_bomber_cooldowns(hud: Node, sec: float) -> void :
	var dr: = _tree().root.get_node_or_null("DataRegistry") if _tree() else null
	var cards: Variant = hud.get("plant_cards") if hud else null
	if dr == null or not (cards is Array):
		return
	for c_v in (cards as Array):
		var c: = c_v as Node
		if c == null or not is_instance_valid(c) or not bool(c.get("is_on_cooldown")):
			continue
		var pd: = dr.call("get_plant", str(c.get("plant_id"))) as PlantData
		if pd != null and ("bomber" in pd.tags or str(c.get("plant_id")) == "imitater"):
			c.set("cooldown_remaining", maxf(0.05, float(c.get("cooldown_remaining")) - sec))


static func _trigger_aftershock(gm: Node, wpos: Vector2, row_i: int, mode: String, dmg: float, rng_px: float) -> void :
	if _tree() == null:
		return
	for z_v in _tree().get_nodes_in_group("zombies"):
		var z: = z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if mode == "row_flame" and z.has_method("get_row") and int(z.call("get_row")) == row_i:
			z.call("take_damage", dmg, "burn")
		elif mode == "global_freeze":
			z.call("take_damage", dmg, "ice")
			if is_instance_valid(z) and bool(z.get("is_active")):
				apply_stun_to_zombie(z, 1.4, "ice_aftershock")
		elif z.position.distance_to(wpos) <= rng_px:
			z.call("take_damage", dmg, "burn")
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(1.0, 0.56, 0.2, 0.9), 105.0, 0.3)
	Sfx.play("cherry_boom", 0.1, -4.0)


static func on_plant_bitten(plant: Node, amount: float, attacker: Node) -> void :
	if IZombieMode.is_active() or plant == null or not is_instance_valid(plant):
		return
	DlcItemEffects.on_plant_damaged(plant, amount)
	DuoSynergyEffects.on_thorn_proc(attacker, plant.get_parent())
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var pd: Resource = plant.get("plant_data") as Resource
	var is_def: = pd != null and ("defender" in (pd.get("tags") as Array))
	var max_hp: = float(plant.get("max_effective_health"))
	var thorns_pct: = float(prof["thorns_hp_pct"])
	if thorns_pct <= 0.0: thorns_pct = VitalityCombatEffects.get_vine_base_thorns_pct(is_def)
	if thorns_pct > 0.0 and attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")):
		var icd_map: Dictionary = plant.get_meta("def_thorn_icd", {}) as Dictionary
		var aid: int = attacker.get_instance_id()
		var now_t: int = BattleClock.now_ms()
		if now_t - int(icd_map.get(aid, -99999)) >= 350:
			icd_map[aid] = now_t
			plant.set_meta("def_thorn_icd", icd_map)
			var min_t: float = 12.0 if is_def else 6.0
			var t_dmg: = clampf(max_hp * thorns_pct * BuildArchetypeService.THORNS_SCALE * VitalityCombatEffects.get_thorns_damage_mult() * (1.0 if is_def else 0.45), min_t, 180.0)
			attacker.call("take_damage", t_dmg, "normal")

	var thresh: = float(prof["fortress_wave_thresh"])
	if is_def and thresh > 0.0 and bool(plant.get("is_active")):
		var eff_thresh: = maxf(maxf(220.0, thresh), max_hp * 0.18)
		var acc: = float(plant.get_meta("absorbed_dmg", 0.0)) + amount
		var now_ms: = BattleClock.now_ms()
		if acc >= eff_thresh and now_ms - int(plant.get_meta("bastion_wave_icd_ms", -99999)) >= 1500:
			plant.set_meta("absorbed_dmg", minf(acc - eff_thresh, eff_thresh))
			plant.set_meta("bastion_wave_icd_ms", now_ms)
			_trigger_bastion_shockwave(plant as Node2D, max_hp, float(prof["fortress_heal_pct"]))
		else:
			plant.set_meta("absorbed_dmg", minf(acc, eff_thresh))


static func _trigger_bastion_shockwave(plant: Node2D, max_hp: float, heal_pct: float) -> void :
	if plant == null or _tree() == null:
		return
	plant.set("current_health", minf(max_hp, float(plant.get("current_health")) + max_hp * maxf(0.05, heal_pct)))
	if plant.has_method("refresh_damage_visuals"): plant.call("refresh_damage_visuals")
	if plant.has_method("_update_health_bar"): plant.call("_update_health_bar")
	for z_v in _tree().get_nodes_in_group("zombies"):
		var z: = z_v as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(plant.position) <= 140.0:
			ZombieCCResistanceService.apply_knockback(z, 28.0, "regular", 1220.0)
			z.call("take_damage", clampf(max_hp * 0.03, 45.0, 320.0), "normal")
	if plant.get_parent():
		FeedbackFX.spawn_ring_burst(plant.get_parent(), plant.position, Color(1.0, 0.8, 0.25, 0.92), 125.0, 0.3)
		FeedbackFX.spawn_floating_text(plant.get_parent(), plant.position + Vector2(0, -40), "铁壁反震!", Color(1.0, 0.88, 0.32), 15)
	Sfx.play("stamp_hit", 0.08, -2.0)


static func get_bastion_back_speed_mult(plant: Node, grid: Node) -> float:
	if IZombieMode.is_active() or plant == null or grid == null or not (plant.get("grid_pos") is Vector2i):
		return 1.0
	var bonus: = float(BuildArchetypeService.get_active_profile(_rd())["bastion_back_spd"])
	if bonus <= 0.0:
		return 1.0
	var gp: Vector2i = plant.get("grid_pos")
	var front: = grid.call("get_plant_at", gp.y, gp.x + 1) as Node
	if front != null and is_instance_valid(front) and front.get("plant_data") != null:
		if "defender" in ((front.get("plant_data") as Resource).get("tags") as Array):
			return 1.0 + bonus
	return 1.0


static func roll_extra_shots(run_data: Node = null) -> int: return 0 if IZombieMode.is_active() else BuildCombatOffense.roll_extra_shots(run_data)
static func on_projectile_hit(proj: Node, zombie: Node, final_dmg: float, is_crit: bool) -> void :
	if not IZombieMode.is_active(): BuildCombatOffense.on_projectile_hit(proj, zombie, final_dmg, is_crit)
static func try_spore_execute(zb: Node, parent: Node) -> void :
	if not IZombieMode.is_active(): BuildCombatOffense.try_spore_execute(zb, parent)
static func get_live_damage_mult(run_data: Node = null) -> float: return BuildCombatOffense.get_live_damage_mult(run_data)
static func get_live_attack_speed_mult(run_data: Node = null) -> float: return BuildCombatOffense.get_live_attack_speed_mult(run_data)
static func on_sun_collected(gm: Node, amount: int) -> void : BuildCombatOffense.on_sun_collected(gm, amount)
