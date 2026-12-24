extends RefCounted

static func run(r: Node) -> void:
	var torch := Torchwood.new()
	var pea := IcePea.new()
	pea.damage = 100.0; pea.slow_effect = 0.5
	torch.star_level = 1; torch._handle_ice_pea(pea)
	r.call("_ok", is_equal_approx(pea.damage, 125.0) and pea.slow_effect == 0.0 and pea.splash_radius == 45.0 and bool(pea.get_meta("element_steam", false)), "P2 steam")
	var frost := IcePea.new()
	frost.damage = 100.0; frost.slow_effect = 0.5
	torch.star_level = 4; torch._handle_ice_pea(frost)
	r.call("_ok", is_equal_approx(frost.damage, 135.0) and frost.slow_effect == 0.5, "P2 tier4 unchanged")
	var lob := LobProjectile.new()
	lob.damage = 100; lob.damage_type_override = "lob"
	ElementStatusHelper.ignite_other(lob); ElementStatusHelper.ignite_other(lob)
	r.call("_ok", is_equal_approx(lob.damage, 115.0) and lob.damage_type_override == "lob", "P2 scorch one application and trajectory preserved")
	var z := ZombieBase.new()
	BattleClock.reset()
	r.call("_ok", ElementStatusHelper.armor_mult(z, "burn") == 1.15 and ElementStatusHelper.armor_mult(z, "normal") == 1.0, "P2 armor-only fire multiplier")
	z.is_slowed = true
	ElementStatusHelper.mark_cold(z); ElementStatusHelper.mark_cold(z)
	r.call("_ok", ElementStatusHelper.vulnerability_mult(z) == 1.0, "P2 no brittle before third cold hit")
	ElementStatusHelper.mark_cold(z)
	r.call("_ok", ElementStatusHelper.vulnerability_mult(z) == 1.10, "P2 three hits brittle")
	z.set_meta("element_steam_until", BattleClock.now_ms() + 2000)
	r.call("_ok", ElementStatusHelper.vulnerability_mult(z) == 1.10, "P2 steam and brittle nonstacking")
	z.is_slowed = false
	BattleClock.advance_ms(2001); ElementStatusHelper.tick(z, 0)
	r.call("_ok", ElementStatusHelper.vulnerability_mult(z) == 1.0, "P2 expire")
	z.is_slowed = true
	ElementStatusHelper.mark_cold(z); BattleClock.advance_ms(2000); ElementStatusHelper.tick(z, 0)
	r.call("_ok", ElementStatusHelper.vulnerability_mult(z) == 1.10, "P2 sustained frost")
	z.free(); lob.free(); pea.free(); frost.free(); torch.free()
	BattleClock.reset()
	await run_live(r)


static func run_live(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["torchwood", "snow_pea", "peashooter", "kernel_pult"], "day_frontyard", "normal", 10226)
	var node := DebugLevelActions.build_custom_battle_node(r.get_tree(), {"act":1,"terrain_preset":"standard","time_of_day":"day","weather":"clear"})
	rd.call("select_pending_node", node)
	var gm := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	r.add_child(gm)
	gm.zombie_spawner.debug_pause_spawning = true
	gm.wave_director.debug_pause_spawning = true
	await r.get_tree().process_frame
	var torch := DebugActions.place_plant_at(gm, Vector2i(2,1), "torchwood", 1, false) as Torchwood
	var p := DebugActions.place_plant_at(gm, Vector2i(3,1), "peashooter", 1, false)
	var ice := DebugActions.place_plant_at(gm, Vector2i(4,1), "snow_pea", 1, false)
	r.call("_ok", torch != null and p != null and ice != null and ElementStatusHelper.control_duration_mult(p) == 0.7 and ElementStatusHelper.has_cool_aura(p), "P2 clear adjacent torches and ice aura")
	var actual_ice := (load("res://scenes/projectile/ice_pea.tscn") as PackedScene).instantiate() as ProjectileBase
	actual_ice.position = Vector2(150,100); actual_ice.slow_effect = 0.5; gm.add_child(actual_ice)
	r.call("_ok", ElementStatusHelper.is_frost_projectile(actual_ice), "P2 actual ice sprite carries explicit frost tag")
	actual_ice.position = torch.position; actual_ice.row = 1; actual_ice.damage = 100.0
	torch._attack_process(0.0); torch._attack_process(0.0)
	var ice_sp := actual_ice.get_node_or_null("Sprite2D") as Sprite2D
	var pea_tex := VisualAssets.get_texture("res://assets/effects/pea.png")
	r.call("_ok", bool(actual_ice.get_meta("element_steam", false)) and is_equal_approx(actual_ice.damage, 125.0) and actual_ice.slow_effect == 0.0 and ice_sp != null and ice_sp.texture == pea_tex and actual_ice.get_node_or_null("SteamTrail") != null, "P2 ice pea melts to normal pea with steam trail")
	actual_ice.queue_free()
	var nut := DebugActions.place_plant_at(gm, Vector2i(1, 2), "wallnut", 1, false)
	var pk := DebugActions.place_plant_at(gm, Vector2i(1, 2), "pumpkin", 1, false) as Pumpkin
	var pk_frames := VisualAssets.get_plant_frames("pumpkin")
	var pk_has_back := false
	for fi: int in range(pk_frames.get_frame_count("idle")):
		if pk_frames.get_frame_texture("idle", fi).resource_path.ends_with("back.png"): pk_has_back = true
	var nut_shd := nut.get("shadow_sprite") as CanvasItem if nut != null else null
	r.call("_ok", pk != null and not pk_has_back and pk._back_shell != null and pk._back_shell.z_index < nut.z_index and nut.z_index < pk.z_index and nut_shd != null and not nut_shd.visible, "Pumpkin+WallNut excludes back.png from idle and hides inner shadow")
	ZombieNaturalPool.set_test_override(0)
	var qz_arr := DebugActions.spawn_zombie_at(gm, Vector2(960, 275), 1, "pansidong_queen")
	if not qz_arr.is_empty():
		var qz := qz_arr[0] as ZombieBase
		var qcfg := load("res://resources/boss/a2_spider_queen.tres") as BossSkillConfig
		var before_cnt := gm.get_tree().get_nodes_in_group("zombies").size()
		BossSkillExecutor._skill_summon_squad(qz, qcfg, 1)
		var spawned_ids: Array[String] = []
		for zv in gm.get_tree().get_nodes_in_group("zombies"):
			var zz := zv as ZombieBase
			if zz != null and zz != qz and zz.zombie_data != null and zz.zombie_data.zombie_id.begins_with("pansidong_"):
				spawned_ids.append(zz.zombie_data.zombie_id)
		r.call("_ok", gm.get_tree().get_nodes_in_group("zombies").size() > before_cnt and spawned_ids.size() >= 2, "Spider queen summons spider minions even when expanded pool is off")
	ZombieNaturalPool.set_test_override(1)
	var proj := (load("res://scenes/projectile/cattail_spike.tscn") as PackedScene).instantiate() as ProjectileBase
	proj.position = torch.position; proj.row = 1; proj.damage = 100.0; gm.add_child(proj)
	torch._attack_process(0.0); torch._attack_process(0.0)
	r.call("_ok", is_equal_approx(proj.damage,115.0) and bool(proj.get_meta("element_scorched", false)), "P2 real projectile traverses torch exactly once")
	var zombies := DebugActions.spawn_zombie_at(gm, Vector2(1050,275),1,"bucket")
	if not zombies.is_empty():
		var z := zombies[0] as ZombieBase
		var armor := z.current_armor_health
		z.take_damage(10.0, "normal")
		var normal := armor - z.current_armor_health; armor = z.current_armor_health
		z.take_damage(10.0, "burn")
		var fire := armor - z.current_armor_health
		r.call("_ok", normal > 0.0 and is_equal_approx(fire, normal * 1.15), "P2 real armored damage ratio")
		ElementStatusHelper.deal_projectile_hit(proj, z, 10.0, "normal", true)
		armor = z.current_armor_health
		BattleClock.advance_ms(1001); ElementStatusHelper.tick(z, 0)
		r.call("_ok", z.current_armor_health < armor and int(z.get_meta("element_scorch_ticks")) == 1, "P2 real burn tick")
	gm.environment_controller.force_transition_to("blizzard", "none", true)
	r.call("_ok", ElementStatusHelper.control_duration_mult(p) == 1.0, "P2 no bonus control resistance in blizzard")
	gm.environment_controller.force_transition_to("heatwave", "none", true)
	r.call("_ok", not ElementStatusHelper.has_cool_aura(p), "P2 no extra cooling speed in heatwave")
	gm.queue_free(); await r.get_tree().process_frame; await r.get_tree().process_frame
	rd.call("reset_run")
