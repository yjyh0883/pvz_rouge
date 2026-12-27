extends RefCounted
class_name BuildCombatOffense



const SOLAR_BOLT_ICD_MS: = 2500

static var wave_sun_pickups: int = 0
static var wave_sun_acc: int = 0
static var last_solar_bolt_ms: int = -99999


static func reset_wave_state() -> void :
	wave_sun_pickups = 0
	wave_sun_acc = 0
	last_solar_bolt_ms = -99999


static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd() -> Node:
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func _gm() -> Node:
	var t: = _tree()
	return t.get_first_node_in_group("game_manager") if t else null


static func roll_extra_shots(run_data: Node = null) -> int:
	var prof: = BuildArchetypeService.get_active_profile(run_data if run_data != null else _rd())
	var ch: = minf(0.65, float(prof["extra_shot_chance"]) + WeatherTrinketHelper.get_tailwind_extra_shot_chance(run_data))
	if ch <= 0.0:
		return 0
	var extra: = 1 if randf() < ch else 0
	if ch > 0.5 and randf() < (ch - 0.5) * 0.6:
		extra += 1
	return extra


static func on_projectile_hit(proj: Node, zombie: Node, final_dmg: float, is_crit: bool) -> void :
	if proj == null or zombie == null or not is_instance_valid(zombie):
		return
	BuildCombatEngine.try_proc_butter(zombie, float(proj.get("slow_effect")) > 0.0, proj.get_parent())
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var ric: = float(prof["crit_ricochet"])
	var z2d: = zombie as Node2D
	if is_crit and ric > 0.0 and z2d != null and _tree() != null:
		var nearest: Node2D = null
		var best_d: = 185.0
		for z_v in _tree().get_nodes_in_group("zombies"):
			var z: = z_v as Node2D
			if z != null and is_instance_valid(z) and z != zombie and bool(z.get("is_active")):
				var d: float = z.position.distance_to(z2d.position)
				if d <= best_d:
					best_d = d
					nearest = z
		if nearest != null:
			nearest.call("take_damage", final_dmg * ric, "normal")
			if proj.get_parent() and not (nearest.has_method("is_hidden_in_fog") and bool(nearest.call("is_hidden_in_fog"))):
				FeedbackFX.spawn_hit_spark(proj.get_parent(), nearest.position + Vector2(0, -14), Color(1.0, 0.9, 0.25))
			Sfx.play("focus_fire", 0.14, -7.0)
	DuoSynergyService.on_projectile_hit(proj, z2d, final_dmg, is_crit)
	DlcItemEffects.on_projectile_hit(proj, z2d, is_crit)
	HeavyOrdnanceService.on_projectile_hit(proj, z2d, final_dmg, is_crit)
	TriggerItemEffects.on_projectile_hit(proj, zombie)
	if BrainTraitService.get_active_brain_id() == "bipolar" and zombie.has_method("apply_slow"):
		var brt: = BrainTraitService.get_runtime()
		if brt != null and str(brt.get("bipolar_stance")) == "blue":
			zombie.call("apply_slow", 0.25, 2.0)
	try_spore_execute(zombie, proj.get_parent())


static func try_spore_execute(zb: Node, parent: Node) -> void :
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return
	if float(zb.get("current_armor_health")) > 0.0 or zb.get("zombie_data") == null:
		return
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var thr: = float(prof["swarm_exec_pct"])
	if thr <= 0.0:
		return
	var zd: Resource = zb.get("zombie_data") as Resource
	var max_hp: = maxf(1.0, float(zb.get_meta("affix_max_hp", 0.0)) if zb.has_meta("affix_max_hp") else (float(zd.get("max_health")) * float(zb.get("custom_hp_mult"))))
	if float(zb.get("current_health")) / max_hp > thr:
		return
	if bool(zb.get("is_boss")):
		var now_ms: = BattleClock.now_ms()
		if now_ms - int(zb.get_meta("exec_icd_ms", -9999)) < 1500:
			return
		zb.set_meta("exec_icd_ms", now_ms)
		zb.call("take_damage", clampf(max_hp * 0.009, 65.0, 360.0), "normal")
		return
	zb.call("take_damage", float(zb.get("current_health")) + 999.0, "normal")


static func get_live_damage_mult(run_data: Node = null) -> float:
	var prof: = BuildArchetypeService.get_active_profile(run_data if run_data != null else _rd())
	var per_100: = float(prof["sun_to_dmg_per_100"])
	if per_100 <= 0.0:
		return 1.0
	var gm: = _gm()
	if gm == null:
		return 1.0
	return 1.0 + minf(0.6, floor(float(int(gm.get("current_sun"))) / 100.0) * per_100)


static func get_live_attack_speed_mult(run_data: Node = null) -> float:
	var prof: = BuildArchetypeService.get_active_profile(run_data if run_data != null else _rd())
	var per_p: = float(prof["swarm_spd_per_plant"])
	if per_p <= 0.0:
		return 1.0
	var gm: = _gm()
	if gm == null or gm.get("grid_manager") == null:
		return 1.0
	var plants: Array = (gm.get("grid_manager") as Node).call("get_all_plants")
	return 1.0 + minf(0.55, get_swarm_count(plants) * per_p)


static func get_swarm_count(plants: Array) -> float:
	# get_all_plants 已按实例去重，多格植物只计一次。
	var count: float = 0.0
	for plant: Node in plants:
		if not is_instance_valid(plant):
			continue
		var slot: int = CellSlotHelper.resolve_slot(plant.get("plant_data") as PlantData)
		count += 0.5 if slot == CellSlotHelper.Slot.CARRIER or slot == CellSlotHelper.Slot.SHELL else 1.0
		if count >= 18.0:
			return 18.0
	return count


static func on_sun_collected(gm: Node, amount: int) -> void :
	DuoSynergyEffects.on_sun_collected(gm, amount)
	var prof: = BuildArchetypeService.get_active_profile(_rd())
	var thresh: = float(prof["sun_beam_every"])
	if thresh <= 0.0 or amount <= 0 or _tree() == null:
		return
	wave_sun_pickups += 1
	wave_sun_acc += amount
	var need: = maxi(25, int(round(thresh)))
	var now_ms: = BattleClock.now_ms()
	var icd_ok: = (last_solar_bolt_ms < 0) or (now_ms - last_solar_bolt_ms >= SOLAR_BOLT_ICD_MS)
	if wave_sun_acc < need or not icd_ok:
		return
	var target: Node2D = null
	var min_x: = 99999.0
	for z_v in _tree().get_nodes_in_group("zombies"):
		var z: = z_v as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not (z.has_method("is_hidden_in_fog") and bool(z.call("is_hidden_in_fog"))):
			if z.position.x < min_x:
				min_x = z.position.x
				target = z
	if target != null and gm != null:
		wave_sun_acc = maxi(0, wave_sun_acc - need)
		last_solar_bolt_ms = now_ms
		var sun_eff: = float(StatPipeline.get_total_stats().get("sun_efficiency", 0.0))
		target.call("take_damage", float(prof["sun_beam_dmg"]) * (1.0 + sun_eff), "normal")
		FeedbackFX.spawn_solar_bolt(gm, target.position)
		FeedbackFX.spawn_ring_burst(gm, target.position, Color(1.0, 0.9, 0.28, 0.95), 76.0, 0.3)
		if gm is Node2D: FeedbackFX.shake_node(gm as Node2D, 3.2, 0.16)
		Sfx.play("thunder_strike", 0.08, -2.0)
		BattleEventRing.push("solar_bolt", {"target": str(target.name), "dmg": roundf(float(prof["sun_beam_dmg"]) * (1.0 + sun_eff))})
