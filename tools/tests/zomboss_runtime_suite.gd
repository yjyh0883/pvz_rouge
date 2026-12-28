extends RefCounted
class_name ZombossRuntimeSuite

const ID := "dr_zomboss"


static func _place(gm: GameManager, pid: String, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/%s.tscn" % pid) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(pid), 1, 0, 0)
	if gm.grid_manager.place_plant(p, row, col):
		gm.add_child(p)
		p.set_process(false)
		return p
	p.free()
	return null


static func run(r: Node) -> void:
	print("\n--- [ZombossRuntime] 原版僵王博士机甲回归测试 ---")
	var data := DataRegistry.get_zombie(ID)
	var cfg := load("res://resources/boss/a4_dr_zomboss.tres") as BossSkillConfig
	var all_json_ok := true
	for jname: String in ["reanim_boss.json", "reanim_driver.json", "reanim_fireball.json", "reanim_iceball.json"]:
		var d := ZombossReanimPlayer.load_json_data("res://assets/zombies/dr_zomboss/" + jname)
		if d.is_empty() or (d.get("animations", {}) as Dictionary).is_empty():
			all_json_ok = false
	var a4_def := EndingRouteCatalog.get_route_def("scorch_tile")
	r.call("_ok", data != null and ZombieSpawnRanks.classify(data) == ZombieSpawnRanks.Rank.T4
		and ID in SquadPoolExtended.BOSS_ONLY_IDS and ID in ZombieNaturalPool.AUTHORED_BOSS_IDS
		and cfg != null and cfg.profile_id == ID and ResourceLoader.exists(cfg.boss_portrait_path)
		and str(a4_def.get("boss_id", "")) == ID and str(a4_def.get("boss_bgm_id", "")) == "boss"
		and all_json_ok,
		"ZOMBOSS-A: 资源/T4/BOSS_ONLY/AUTHORED/第IV幕路由/立绘/4份Reanim JSON 全部有效")

	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd", ["peashooter", "wallnut", "jalapeno", "ice_shroom", "umbrella_leaf"], "day_frontyard", "normal", 9911)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "ZOMBOSS-B: 战斗场景创建")
		ZombieNaturalPool.set_test_override(1)
		return
	gm.zombie_spawner.set_process(false)
	CheatPanel.execute_command("boss dr_zomboss 3")
	var z: ZombieBase = null
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		if n is ZombieBase and ZombossBattleController.is_zomboss(n):
			z = n
			break
	var ctrl := z.get_node_or_null("BossFsmController") as BossFsmController if z != null else null
	var zbc := ZombossBattleController.get_for(z) if z != null else null
	r.call("_ok", z != null and z.is_boss and ctrl != null and zbc != null
		and ctrl.config.profile_id == ID and ctrl.get_node_or_null("BossHpBar") != null
		and not ZombieNaturalPool.allows(ID),
		"ZOMBOSS-B: 经典池下 F8 召唤僵王挂载 BossFSM/ZombossController/BossHpBar")
	if z == null or zbc == null or ctrl == null:
		await r.call("_free_game", gm)
		RunData.reset_run()
		ZombieNaturalPool.set_test_override(1)
		return

	z.set_process(false)
	ctrl.set_process(false)
	ctrl._process(0.6)
	ctrl._process(20.0)
	var pea := _place(gm, "peashooter", 2, 2) as Peashooter
	var alive_elev := ZombieSpatialCache.count_alive(gm.get_tree())
	var can_target_elev := ZombieExtendedTraits.can_plant_target_zombie(pea, z)
	var pea_sees_elev: bool = pea._has_zombies_in_row(null)
	var hp_elev := z.current_health
	var jala_elev := _place(gm, "jalapeno", 2, 3) as CherryBomb
	if jala_elev != null:
		jala_elev.set_process(false)
		jala_elev._explode()
	r.call("_ok", not zbc.head_exposed and not can_target_elev and not pea_sees_elev
		and alive_elev >= 1 and is_equal_approx(z.current_health, hp_elev)
		and ctrl.get_skills_cast_count() == 0,
		"ZOMBOSS-C: 直立未低头免疫植物/射手/灰烬伤害且维持 alive>=1，通用定时技能不触发")

	# D: Lower head onto row 2 -> exposes rows [2, 1], straight shooter hits & damage stages swap
	zbc.force_next_action("head_attack", 2, "")
	zbc._enter_state("head_attack")
	ZombieSpatialCache.invalidate()
	var cov := ZombossBattleController.get_covered_rows(z)
	var pea_proj := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	pea_proj.damage = 100.0
	pea_proj.row = 2
	pea_proj.position = Vector2(z.position.x - 10.0, z.position.y)
	gm.add_child(pea_proj)
	pea_proj.set_process(false)
	var hp_before_proj := z.current_health
	pea_proj._process(0.016)
	var hit_ok := z.current_health < hp_before_proj
	var max_hp := ZombieAffix.get_effective_max_total_hp(z)
	z.current_health = max_hp * 0.60
	zbc.on_damaged(10.0)
	var stg1 := zbc.rig.damage_stage
	z.current_health = max_hp * 0.25
	zbc.on_damaged(10.0)
	var stg2 := zbc.rig.damage_stage
	z.current_health = max_hp
	zbc.on_damaged(1.0)
	r.call("_ok", zbc.head_exposed and (2 in cov) and (1 in cov) and hit_ok and stg1 == 1 and stg2 == 2,
		"ZOMBOSS-D: 低头暴露相邻双路，直线弹道命中并按 66%/33% 切换战损贴图",
		"cov=%s hit=%s stg=%d/%d" % [str(cov), str(hit_ok), stg1, stg2])

	# E: Ice ball rolls/crushes -> Jalapeno melts it & burns/staggers Zomboss; fallback fire proj 2.5x
	var nut_ice := _place(gm, "wallnut", 2, 5)
	var ice_orb := ZombossElementOrb.spawn_orb(gm, z, "ice", 2, gm.grid_manager.grid_to_world(2, 5), 1.0)
	ice_orb.set_process(false)
	ice_orb._forming = false
	ice_orb._check_crush_plants()
	var crushed_by_ice := (nut_ice == null or not is_instance_valid(nut_ice) or not nut_ice.is_active)
	var fb := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	fb.damage = 40.0
	fb.damage_type_override = "burn"
	fb.position = ice_orb.position
	gm.add_child(fb)
	fb.set_process(false)
	var ice_hp0 := ice_orb.current_hp
	ice_orb._check_projectile_hits()
	var fire_mult_ok := is_equal_approx(ice_hp0 - ice_orb.current_hp, 100.0)
	var hp_before_melt := z.current_health
	var jala := _place(gm, "jalapeno", 2, 1) as CherryBomb
	jala.set_process(false)
	jala._explode()
	r.call("_ok", crushed_by_ice and fire_mult_ok and (not ice_orb.is_active)
		and z.current_health < hp_before_melt and zbc.state == "head_stunned",
		"ZOMBOSS-E: 冰球压毁植物、火焰弹 2.5x 兜底、火爆辣椒秒化冰球并灼伤硬直僵王",
		"crush=%s x25=%s orb_act=%s state=%s" % [str(crushed_by_ice), str(fire_mult_ok), str(ice_orb.is_active), zbc.state])

	# F: Fire ball -> frost proj 2.5x; Ice-shroom extinguishes Fire ball & freezes head 6.5s
	zbc._enter_state("head_attack")
	var fire_orb := ZombossElementOrb.spawn_orb(gm, z, "fire", 2, gm.grid_manager.grid_to_world(2, 6), 1.0)
	fire_orb.set_process(false)
	var sp := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	sp.damage = 40.0
	sp.slow_effect = 0.5
	sp.position = fire_orb.position
	gm.add_child(sp)
	sp.set_process(false)
	var fire_hp0 := fire_orb.current_hp
	fire_orb._check_projectile_hits()
	var ice_mult_ok := is_equal_approx(fire_hp0 - fire_orb.current_hp, 100.0)
	var shroom := _place(gm, "ice_shroom", 0, 0) as CherryBomb
	shroom.set_process(false)
	shroom._explode()
	r.call("_ok", ice_mult_ok and (not fire_orb.is_active) and zbc.state == "head_stunned" and zbc.stun_rem >= 6.4,
		"ZOMBOSS-F: 寒冰弹 2.5x 兜底破火球，寒冰菇秒灭火球并冻结低头僵王 6.5s",
		"x25=%s orb_act=%s stun=%.2f" % [str(ice_mult_ok), str(fire_orb.is_active), zbc.stun_rem])

	# G: RV toss crushes unprotected cells while Umbrella Leaf protects covered cells
	var prot_nut := _place(gm, "wallnut", 3, 2)
	var umb := _place(gm, "umbrella_leaf", 3, 3)
	var exp_nut := _place(gm, "wallnut", 4, 5)
	var rv_cells: Array[Vector2i] = [Vector2i(2, 3), Vector2i(3, 3), Vector2i(5, 4)]
	var rv := ZombossHazards.spawn_rv_drop(gm, gm.grid_manager, rv_cells, z)
	rv.set_process(false)
	rv.call("resolve_impact")
	var rv_ok := is_instance_valid(prot_nut) and prot_nut.is_active \
		and is_instance_valid(umb) and umb.is_active \
		and (exp_nut == null or not is_instance_valid(exp_nut) or not exp_nut.is_active)
	rv.free()
	r.call("_ok", rv_ok, "ZOMBOSS-G: 房车砸击压毁无保护格，保护伞成功挡车")

	# H: Foot stomp crushes right-edge plants; Bungee raid + Umbrella bounce; Zombie drop
	var right_nut := _place(gm, "wallnut", 1, 7)
	var crushed_stomp := ZombossHazards.execute_stomp_impact(z, 2)
	var drop_cnt := ZombossHazards.spawn_dropped_zombies(z, 4, 1, 1)
	var b_nodes := ZombossHazards.launch_bungee_raid(z, 1)
	for bn in b_nodes:
		if is_instance_valid(bn): bn.free()
	r.call("_ok", crushed_stomp >= 1 and (right_nut == null or not is_instance_valid(right_nut) or not right_nut.is_active)
		and drop_cnt == 1 and b_nodes.size() == 2,
		"ZOMBOSS-H: 巨足踩踏压毁右缘植物，投放僵尸与蹦极空降正常触发",
		"stomp=%d drop=%d bungee=%d" % [crushed_stomp, drop_cnt, b_nodes.size()])

	# I: Dedicated defeat owns the live rig, cancels hazards, gates settlement.
	zbc._enter_state("head_idle")
	zbc.tick(0.1)
	r.call("_ok", not zbc.rig.is_processing() and is_equal_approx(zbc.rig.frame_f, 1.2), "ZOMBOSS-DEATH-1: 单一动画时钟，0.1s 推进 1.2 帧")
	var live_rig := zbc.rig
	var pending_orb := ZombossElementOrb.spawn_orb(gm, z, "ice", 2, gm.grid_manager.grid_to_world(2, 4), 1.0)
	var pending_rv := ZombossHazards.spawn_rv_drop(gm, gm.grid_manager, rv_cells, z)
	var pending_bungees := ZombossHazards.launch_bungee_raid(z, 1)
	z.current_health = 1.0
	z.take_damage(999999.0, "burn")
	var defeat_fx := gm.get_node_or_null("ZombossDefeatFX") as ZombossDefeatFX
	var bungee_cancelled := true
	for bn: Node in pending_bungees:
		bungee_cancelled = bungee_cancelled and bn.is_queued_for_deletion() and not bn.is_processing()
	r.call("_ok", not z.is_active and defeat_fx != null and defeat_fx._rig == live_rig and live_rig.get_parent() == defeat_fx and not live_rig.is_processing(), "ZOMBOSS-DEATH-2: 致命火焰伤害交接活机甲，无通用尸体替换")
	r.call("_ok", not pending_orb.is_active and pending_orb.is_queued_for_deletion() and pending_rv.is_queued_for_deletion() and not pending_rv.is_processing() and bungee_cancelled, "ZOMBOSS-DEATH-3: 死亡即取消所属冰球、房车、蹦极攻击")
	if defeat_fx != null:
		r.call("_ok", ZombossDefeatFX.is_playing(gm.get_tree()) and defeat_fx._rig.damage_stage == 2 and defeat_fx._phase == "hit", "ZOMBOSS-DEATH-4: 最终战损继承，死亡受击停顿")
		# Remove other zombies so the wave can only be gated by the death presentation.
		gm.zombie_spawner.debug_pause_progress = true
		for n: Node in gm.get_tree().get_nodes_in_group("zombies"):
			if n is ZombieBase and n.is_active: n.die()
		gm.zombie_spawner.debug_pause_progress = false
		gm.zombie_spawner.wave_active = true; gm.zombie_spawner.clear_emitted = false
		gm.zombie_spawner.is_spawning = false; gm.zombie_spawner.is_waiting_for_wave = false; gm.zombie_spawner.spawn_queue.clear()
		gm.zombie_spawner._check_wave_cleared()
		r.call("_ok", not gm.zombie_spawner.clear_emitted and ZombieSpatialCache.count_alive(gm.get_tree()) == 0, "ZOMBOSS-DEATH-5: 最后一个敌人死亡后仍等待演出")
		gm.zombie_spawner.debug_pause_progress = true
		var saw_withdraw := false
		var saw_collapse := false
		var saw_flag := false
		var saw_fade := false
		var frame_delta_ok := false
		for i in range(900):
			var previous := defeat_fx._rig.frame_f
			var phase_before := defeat_fx._phase
			defeat_fx._process(1.0/60.0)
			saw_withdraw = saw_withdraw or defeat_fx._phase == "withdraw"
			saw_collapse = saw_collapse or defeat_fx._phase == "collapse"
			saw_flag = saw_flag or defeat_fx._driver.current_anim == "anim_flag_loop"
			saw_fade = saw_fade or defeat_fx._fading
			if phase_before == "collapse" and defeat_fx._phase == "collapse" and defeat_fx._rig.playing and not frame_delta_ok:
				frame_delta_ok = is_equal_approx(defeat_fx._rig.frame_f-previous, 0.3)
			if defeat_fx.is_queued_for_deletion(): break
		r.call("_ok", saw_withdraw and saw_collapse and saw_flag and saw_fade and frame_delta_ok and defeat_fx._burst_index == ZombossDefeatFX.BURSTS.size(), "ZOMBOSS-DEATH-6: 完整收头/机甲崩塌/挥旗/淡出与18fps逐帧推进")
		r.call("_ok", defeat_fx.is_queued_for_deletion() and not ZombossDefeatFX.is_playing(gm.get_tree()), "ZOMBOSS-DEATH-7: 演出结束释放波次门禁")
		defeat_fx.free()

	await r.call("_free_game", gm)

	# J: 16 original PvZ1 FX textures + Reanim manual_tick / ADD layer / glow & rv_damaged mapping
	var fx_stems := [
		"fireball_particles", "fireball_ground", "fireball_ember",
		"iceball_particles", "iceball_ground", "snowflakes", "snow_splats", "snow_particles",
		"zomboss_debris", "boss_explosion_1", "boss_explosion_2", "boss_explosion_3",
		"blast_mark", "dust_puffs", "explosion_cloud", "zamboni_smoke",
	]
	var fx_all_ok := true
	for stem: String in fx_stems:
		var tx := ZombossAttackFX.load_fx_tex(stem)
		if tx == null or tx.get_width() <= 0 or tx.get_height() <= 0:
			fx_all_ok = false
	var rp := ZombossReanimPlayer.new()
	rp.manual_tick = true
	rp.load_reanim("res://assets/zombies/dr_zomboss/reanim_boss.json")
	rp.play_anim("anim_RV_1", false, 1.0)
	r.add_child(rp)
	var f0 := rp.frame_f
	rp._process(0.5)
	var manual_ok := is_equal_approx(rp.frame_f, f0)
	var add_node := rp.get_node_or_null("AdditiveGlowLayer") as Node2D
	var add_mat := add_node.material as CanvasItemMaterial if add_node != null else null
	var add_ok := add_mat != null and add_mat.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
	rp.set_glow_mode("ice")
	var ice_eye_ok := rp._resolve_img_stem("Boss_eyeglow_red", "zombie_boss_eyeglow_red") == "zombie_boss_eyeglow_blue" \
		and rp._resolve_img_stem("Boss_mouthglow_red", "zombie_boss_mouthglow_red") == "zombie_boss_mouthglow_blue" \
		and rp._resolve_img_stem("Boss_eyeglow", "zombie_boss_eyeglow") == ""
	rp.set_glow_mode("fire")
	var fire_eye_ok := rp._resolve_img_stem("Boss_eyeglow_red", "zombie_boss_eyeglow_red") == "zombie_boss_eyeglow_red" \
		and rp._resolve_img_stem("Boss_mouthglow_red", "zombie_boss_mouthglow_red") == "zombie_boss_mouthglow_red"
	rp.rv_damaged = true
	var rv_swap_ok := rp._resolve_img_stem("Boss_RV", "zombie_boss_rv") == "zombie_boss_rv2"
	rp.dispose()
	rp.free()
	r.call("_ok", fx_all_ok and manual_ok and add_ok and ice_eye_ok and fire_eye_ok and rv_swap_ok,
		"ZOMBOSS-J: 16张原版粒子贴图/manual_tick/ADD发光层/冰火平滑映射/碎车贴图切换全部有效",
		"fx=%s man=%s add=%s ice=%s fire=%s rv=%s" % [str(fx_all_ok), str(manual_ok), str(add_ok), str(ice_eye_ok), str(fire_eye_ok), str(rv_swap_ok)])

	# K: Full attack VFX triggers aligned with animation progress (RV toss, fire orb, ice orb)
	var gm_k := await r.call("_spawn_game") as GameManager
	if gm_k != null:
		gm_k.zombie_spawner.set_process(false)
		CheatPanel.execute_command("boss dr_zomboss 3")
		var zk: ZombieBase = null
		for n in gm_k.get_tree().get_nodes_in_group("zombies"):
			if n is ZombieBase and ZombossBattleController.is_zomboss(n):
				zk = n; break
		var zbck := ZombossBattleController.get_for(zk) if zk != null else null
		if zk != null and zbck != null:
			zk.set_process(false)
			var fck := zk.get_node_or_null("BossFsmController") as BossFsmController
			if fck != null: fck.set_process(false)
			var fx_layer := ZombossAttackFX.ensure(gm_k)
			var tel_layer := BossTelegraphLayer.ensure(gm_k)
			# K1: RV toss timing + telegraph + shadow + impact particles
			zbck._enter_state("rv_toss")
			zbck.tick(0.5)
			var rv_pre_ok := (not zbck.action_done) and tel_layer.has_owner(zk.get_instance_id()) and bool(fx_layer.get_fx_stats()["has_rv_shadow"])
			for _i: int in range(30):
				if zbck.action_done: break
				zbck.tick(0.08)
			var rv_st := fx_layer.get_fx_stats()
			var rv_post_ok := zbck.action_done and zbck.rig.rv_damaged and (not tel_layer.has_owner(zk.get_instance_id())) \
				and (not bool(rv_st["has_rv_shadow"])) and ("rv_impact" in (rv_st["recent_events"] as Array)) \
				and int(rv_st["decals"]) >= 1 and int(rv_st["particles"]) >= 20
			# K2: Fire orb breath, spawn, roll trail, crush, Ice-shroom counter
			var nut_f := _place(gm_k, "wallnut", 2, 7)
			zbck.head_row = 2; zbck.orb_type = "fire"; zbck._enter_state("head_attack")
			var f_lane_ok := tel_layer.has_owner(zk.get_instance_id())
			for _i: int in range(35):
				if zbck.orb_spawned: break
				zbck.tick(0.05)
			var fire_o: ZombossElementOrb = null
			for ov: Variant in gm_k.get_tree().get_nodes_in_group(ZombossElementOrb.GROUP_NAME):
				if (ov as ZombossElementOrb).orb_type == "fire": fire_o = ov as ZombossElementOrb; break
			var f_orb_ok := fire_o != null and is_instance_valid(fire_o) and ("fire_breath" in fx_layer.recent_events)
			if fire_o != null:
				fire_o.set_process(false)
				for _i: int in range(18): fire_o._process(0.08)
				if nut_f != null and is_instance_valid(nut_f):
					fire_o.position = gm_k.grid_manager.grid_to_world(2, 7)
					fire_o._check_crush_plants()
				fire_o.neutralize_by_counter("freeze")
			var f_ev := fx_layer.recent_events.duplicate()
			var f_all_ok := f_lane_ok and f_orb_ok and ("fire_trail" in f_ev) and fx_layer.has_decal_key("fireball_ground") \
				and ("fire_crush" in f_ev) and ("fire_counter" in f_ev)
			# K3: Ice orb breath, spawn, roll trail, crush, Jalapeno counter
			var nut_i := _place(gm_k, "wallnut", 3, 7)
			zbck.head_row = 3; zbck.orb_type = "ice"; zbck._enter_state("head_attack")
			for _i: int in range(35):
				if zbck.orb_spawned: break
				zbck.tick(0.05)
			var ice_o: ZombossElementOrb = null
			for ov: Variant in gm_k.get_tree().get_nodes_in_group(ZombossElementOrb.GROUP_NAME):
				if (ov as ZombossElementOrb).orb_type == "ice": ice_o = ov as ZombossElementOrb; break
			var i_orb_ok := ice_o != null and is_instance_valid(ice_o) and ("ice_breath" in fx_layer.recent_events)
			if ice_o != null:
				ice_o.set_process(false)
				for _i: int in range(18): ice_o._process(0.08)
				if nut_i != null and is_instance_valid(nut_i):
					ice_o.position = gm_k.grid_manager.grid_to_world(3, 7)
					ice_o._check_crush_plants()
				ice_o.neutralize_by_counter("flame")
			var i_ev := fx_layer.recent_events.duplicate()
			var i_all_ok := i_orb_ok and ("ice_trail" in i_ev) and fx_layer.has_decal_key("iceball_ground") \
				and ("ice_crush" in i_ev) and ("ice_counter" in i_ev)
			# K4: Expiration turns off _process cleanly
			zbck._enter_state("idle")
			for _i: int in range(40): fx_layer._process(0.2)
			var idle_ok := not fx_layer.is_processing()
			r.call("_ok", rv_pre_ok and rv_post_ok and f_all_ok and i_all_ok and idle_ok,
				"ZOMBOSS-K: 砸车/火球/冰球全链路时机与贴花/粒子事件精准对齐且过期后自动休眠",
				"rv=%s/%s fire=%s ice=%s idle=%s ev=%s" % [str(rv_pre_ok), str(rv_post_ok), str(f_all_ok), str(i_all_ok), str(idle_ok), str(i_ev)])
		else:
			r.call("_ok", false, "ZOMBOSS-K: 无法获取僵王实例")
		await r.call("_free_game", gm_k)
	else:
		r.call("_ok", false, "ZOMBOSS-K: 战斗场景创建失败")

	# L: Roof layout geometry adaptation (cells, slope, mowers, hit-test, zombie/orb/proj tracking, Zomboss origin)
	var gm_r := await r.call("_spawn_game") as GameManager
	if gm_r != null:
		gm_r.zombie_spawner.set_process(false)
		gm_r.grid_manager.apply_terrain_preset("roof", {})
		var all_roundtrip := true
		for rr in range(GridManager.ROWS):
			for cc in range(GridManager.COLS):
				var cp := gm_r.grid_manager.grid_to_world(rr, cc)
				if gm_r.grid_manager.world_to_grid(cp) != Vector2i(cc, rr) or not RoofLayoutHelper.is_in_lawn(cp):
					all_roundtrip = false
		var sky_rejected := not RoofLayoutHelper.is_in_lawn(Vector2(190.0, 110.0))
		var slope_ok := gm_r.grid_manager.grid_to_world(0, 0).y > gm_r.grid_manager.grid_to_world(0, 5).y + 100.0 \
			and is_equal_approx(gm_r.grid_manager.grid_to_world(0, 5).y, gm_r.grid_manager.grid_to_world(0, 8).y)
		var m_r0 := RoofLayoutHelper.get_mower_rest_pos(gm_r.grid_manager, 0)
		var m_r4 := RoofLayoutHelper.get_mower_rest_pos(gm_r.grid_manager, 4)
		var mower_ok := m_r0.y > gm_r.grid_manager.grid_to_world(0, 5).y + 120.0 and m_r4.y <= RoofLayoutHelper.MOWER_MAX_Y
		var zb_fit := ZombossBattleController.MECH_ORIGIN.x >= 350.0 and ZombossBattleController.ELEVATED_X >= 1120.0
		var orb_r := ZombossElementOrb.spawn_orb(gm_r, null, "ice", 2, Vector2(800.0, gm_r.grid_manager.grid_to_world(2, 6).y), 1.0)
		orb_r.set_process(false); orb_r._forming = false
		var orb_y0 := orb_r.position.y
		for _k in range(150): orb_r._process(0.02)
		var orb_slope_ok := orb_r.position.y > orb_y0 + 30.0
		orb_r.queue_free()
		r.call("_ok", gm_r.grid_manager.is_roof_layout and all_roundtrip and sky_rejected and slope_ok and mower_ok and zb_fit and orb_slope_ok,
			"ROOF-LAYOUT: 屋顶5x9斜坡格子/点击反解/天空剔除/推车跟随/元素球贴坡/僵王锚点全部对齐",
			"rt=%s sky=%s slope=%s mow=%s zb=%s orb=%s" % [str(all_roundtrip), str(sky_rejected), str(slope_ok), str(mower_ok), str(zb_fit), str(orb_slope_ok)])
		# ROOF-POT: bare roof tiles require flower_pot (including shells/instants/lily_pad blocked)
		var bare_cell := gm_r.grid_manager.get_cell(2, 3)
		var pd_pea := DataRegistry.get_plant("peashooter")
		var pd_pot := DataRegistry.get_plant("flower_pot")
		var pd_pump := DataRegistry.get_plant("pumpkin")
		var pd_lily := DataRegistry.get_plant("lily_pad")
		var pd_blover := DataRegistry.get_plant("blover")
		var pd_cherry := DataRegistry.get_plant("cherry_bomb")
		var bare_blocked := (not gm_r.grid_manager.can_place_at(2, 3, pd_pea)) \
			and (not gm_r.grid_manager.can_place_at(2, 3, pd_pump)) \
			and (not gm_r.grid_manager.can_place_at(2, 3, pd_lily)) \
			and (not gm_r.grid_manager.can_place_at(2, 3, pd_blover)) \
			and (not gm_r.grid_manager.can_place_at(2, 3, pd_cherry)) \
			and gm_r.grid_manager.can_place_at(2, 3, pd_pot)
		var reject_msg := CellSlotHelper.get_placement_reject_reason(bare_cell, pd_pea)
		var pot_node := _place(gm_r, "flower_pot", 2, 3)
		var pot_allows := pot_node != null \
			and gm_r.grid_manager.can_place_at(2, 3, pd_pea) \
			and gm_r.grid_manager.can_place_at(2, 3, pd_pump) \
			and gm_r.grid_manager.can_place_at(2, 3, pd_cherry) \
			and gm_r.grid_manager.can_place_at(2, 3, pd_blover)
		r.call("_ok", bare_blocked and ("花盆" in reject_msg) and pot_allows,
			"ROOF-POT: 屋顶裸瓦禁种常规/瞬发/南瓜壳/睡莲，放置花盆后全部可种且提示正确",
			"blk=%s msg=%s allow=%s" % [str(bare_blocked), reject_msg, str(pot_allows)])
		await _run_roof_slope_tests(r, gm_r)
		await r.call("_free_game", gm_r)
	else:
		r.call("_ok", false, "ROOF-LAYOUT: 战斗场景创建失败")

	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)


static func _tick_proj_until_done(p: ProjectileBase, max_steps: int = 240) -> float:
	var last_x := p.position.x
	for _i in range(max_steps):
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			break
		last_x = p.position.x
		p._process(1.0 / 60.0)
	return last_x


static func _spawn_test_zombie(gm: GameManager, row: int, x: float) -> ZombieBase:
	var zd := DataRegistry.get_zombie("basic")
	var sc := gm.zombie_spawner.zombie_scenes.get("basic") as PackedScene
	var z := sc.instantiate() as ZombieBase
	z.setup(zd)
	z.row = row
	z.position = Vector2(x, RoofLayoutHelper.get_entity_ground_y(gm.grid_manager, row, x))
	z.set_process(false)
	gm.add_child(z)
	ZombieSpatialCache.invalidate()
	return z


static func _clear_test_row_entities(gm: GameManager, row: int, col: int) -> void:
	var cell := gm.grid_manager.get_cell(row, col)
	if cell == null:
		return
	for prop in ["current_plant", "shell_plant", "carrier_plant"]:
		var n := cell.get(prop) as Node
		if n != null and is_instance_valid(n):
			n.queue_free()
	cell.current_plant = null
	cell.shell_plant = null
	cell.carrier_plant = null
	cell.is_occupied = false


static func _place_potted(gm: GameManager, pid: String, row: int, col: int) -> PlantBase:
	var cell := gm.grid_manager.get_cell(row, col)
	if cell != null and not cell.has_carrier():
		_place(gm, "flower_pot", row, col)
	return _place(gm, pid, row, col)


static func _run_roof_slope_tests(r: Node, gm: GameManager) -> void:
	# Regular roof: low shooter (col 2) blocked before flat top (col 7), close slope zombie hit,
	# crest (col 4) & flat (col 5) shooters hit flat top, lobbed pult on slope hits flat top,
	# FocusFire respects slope, and flat-top PuffShroom does not self-collide.
	_clear_test_row_entities(gm, 2, 3)
	var low_pea := _place_potted(gm, "peashooter", 2, 2) as Peashooter
	low_pea.set_process(false)
	var high_z := _spawn_test_zombie(gm, 2, 890.0)
	var hp0 := high_z.current_health
	var low_pea_focus_ok := not FocusFireHelper.can_plant_support_focus(low_pea, high_z.position, 2)
	low_pea._shoot()
	var low_proj: ProjectileBase = null
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		low_proj = p as ProjectileBase
	var low_end_x := _tick_proj_until_done(low_proj) if low_proj != null else -1.0
	var low_blocked := (low_proj != null) and high_z.current_health == hp0 and low_end_x < 640.0

	var close_z := _spawn_test_zombie(gm, 2, 460.0)
	var close_hp0 := close_z.current_health
	low_pea._shoot()
	var close_proj: ProjectileBase = null
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			close_proj = p as ProjectileBase
	if close_proj != null:
		_tick_proj_until_done(close_proj, 120)
	var close_hit := close_z.current_health < close_hp0
	close_z.is_active = false
	close_z.free()
	ZombieSpatialCache.invalidate()

	var crest_pea := _place_potted(gm, "peashooter", 2, 4) as Peashooter
	crest_pea.set_process(false)
	var flat_pea := _place_potted(gm, "peashooter", 2, 5) as Peashooter
	flat_pea.set_process(false)
	var flat_focus_ok := FocusFireHelper.can_plant_support_focus(flat_pea, high_z.position, 2)
	var hp_before_crest := high_z.current_health
	crest_pea._shoot()
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_tick_proj_until_done(p as ProjectileBase, 240)
	var crest_hit := high_z.current_health < hp_before_crest

	var hp_before_flat := high_z.current_health
	flat_pea._shoot()
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_tick_proj_until_done(p as ProjectileBase, 240)
	var flat_hit := high_z.current_health < hp_before_flat

	var low_pult := _place_potted(gm, "kernel_pult", 2, 1) as LobPult
	low_pult.set_process(false)
	var pult_focus_ok := FocusFireHelper.can_plant_support_focus(low_pult, high_z.position, 2)
	var hp_before_pult := high_z.current_health
	low_pult._spawn_single_lob(true)
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_tick_proj_until_done(p as ProjectileBase, 300)
	var pult_hit := high_z.current_health < hp_before_pult

	_clear_test_row_entities(gm, 2, 5)
	var puff_flat := _place_potted(gm, "puff_shroom", 2, 5) as Peashooter
	puff_flat.set_process(false)
	var puff_z := _spawn_test_zombie(gm, 2, 790.0)
	var puff_hp0 := puff_z.current_health
	puff_flat._shoot()
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_tick_proj_until_done(p as ProjectileBase, 120)
	var puff_hit := puff_z.current_health < puff_hp0
	puff_z.is_active = false
	puff_z.free()
	high_z.is_active = false
	high_z.free()
	ZombieSpatialCache.invalidate()

	r.call("_ok", low_blocked and low_pea_focus_ok and close_hit and crest_hit and flat_hit and flat_focus_ok and pult_focus_ok and pult_hit and puff_hit,
		"ROOF-SLOPE: 低处射手撞坡无法打高处僵尸/近坡可打/顶台与投手可打/集火同步校验/平顶小喷菇不自撞",
		"blk=%s(x=%.1f) foc=%s close=%s crest=%s flat=%s ffoc=%s pfoc=%s pult=%s puff=%s" % [
			str(low_blocked), low_end_x, str(low_pea_focus_ok), str(close_hit), str(crest_hit),
			str(flat_hit), str(flat_focus_ok), str(pult_focus_ok), str(pult_hit), str(puff_hit)])

	# Waterpark roof: exact cells from screenshot (row 2 col 2 & row 4 col 1)
	gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var wp_high2 := _spawn_test_zombie(gm, 2, 890.0)
	var wp_hp2 := wp_high2.current_health
	low_pea.position = RoofLayoutHelper.cell_center_for(gm.grid_manager, 2, 2)
	low_pea._shoot()
	var wp_p2: ProjectileBase = null
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			wp_p2 = p as ProjectileBase
	var wp_end2 := _tick_proj_until_done(wp_p2) if wp_p2 != null else -1.0
	var wp_blk2 := (wp_p2 != null) and wp_high2.current_health == wp_hp2 and wp_end2 < 640.0
	var wp_foc2 := not FocusFireHelper.can_plant_support_focus(low_pea, wp_high2.position, 2)
	var wp_pult_hp := wp_high2.current_health
	low_pult.position = RoofLayoutHelper.cell_center_for(gm.grid_manager, 2, 1)
	low_pult._spawn_single_lob(true)
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			_tick_proj_until_done(p as ProjectileBase, 300)
	var wp_pult_ok := wp_high2.current_health < wp_pult_hp

	var wp_pea4 := _place_potted(gm, "peashooter", 4, 1) as Peashooter
	wp_pea4.set_process(false)
	var wp_high4 := _spawn_test_zombie(gm, 4, 890.0)
	var wp_hp4 := wp_high4.current_health
	wp_pea4._shoot()
	var wp_p4: ProjectileBase = null
	for p in gm.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			wp_p4 = p as ProjectileBase
	var wp_end4 := _tick_proj_until_done(wp_p4) if wp_p4 != null else -1.0
	var wp_blk4 := (wp_p4 != null) and wp_high4.current_health == wp_hp4 and wp_end4 < 640.0
	wp_high2.queue_free()
	wp_high4.queue_free()
	r.call("_ok", wp_blk2 and wp_foc2 and wp_pult_ok and wp_blk4,
		"ROOF-WATERPARK-SLOPE: 水上乐园屋顶低处(r2c2/r4c1)射手撞坡/投手可打/集火禁穿坡",
		"blk2=%s(x=%.1f) foc2=%s pult=%s blk4=%s(x=%.1f)" % [str(wp_blk2), wp_end2, str(wp_foc2), str(wp_pult_ok), str(wp_blk4), wp_end4])
	gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, false)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
