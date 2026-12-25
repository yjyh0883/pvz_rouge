extends RefCounted
class_name NewMechanicZombiesSuite

## 9 种新机制僵尸入库、贴图、图鉴、初见提示与核心机制端到端回归测试

const IDS: Array[String] = [
	"sun_thief", "mirror_magician", "leaf_blower", "fog_sprayer",
	"lightning_rod", "paint_vandal", "cleanser_monk", "pot_mover", "whirlpool_diver",
]


static func run(r: Node) -> void:
	print("\n--- [NewMechanicZombies] 9 种新机制僵尸验收 ---")
	var dr := r.get_node("/root/DataRegistry")
	var missing: Array[String] = []
	for zid in IDS:
		var zd := dr.call("get_zombie", zid) as ZombieData
		if zd == null or not ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid):
			missing.append("res:" + zid)
		if not ResourceLoader.exists("res://assets/zombies/%s/walk/frame_00.png" % zid):
			missing.append("walk:" + zid)
		if not ResourceLoader.exists("res://assets/zombies/%s/eat/frame_00.png" % zid):
			missing.append("eat:" + zid)
		if not LeftHintToast.ZOMBIE_TIPS.has(zid):
			missing.append("tip:" + zid)
		if not ZombieAlmanacOverlay.EXTRA_HINTS.has(zid):
			missing.append("alm:" + zid)
	var wd := dr.call("get_zombie", "whirlpool_diver") as ZombieData
	var water_only := wd != null and wd.lane_affinity == "water" and not ("common" in wd.theme_tags)
	_ok(r, missing.is_empty() and water_only, "9 只新僵尸资源/场景/帧图/图鉴/提示齐全且漩涡蛙人仅限水路", ",".join(missing))

	var gm_node: Node = await r.call("_spawn_game")
	var gm := gm_node as GameManager
	if gm == null:
		_ok(r, false, "新机制测试创建战斗场景")
		return
	var grid := gm.grid_manager
	var env := gm.get_tree().get_first_node_in_group("environment_controller")
	for r_i in range(GridManager.ROWS):
		for c_i in range(GridManager.COLS):
			grid.get_cell(r_i, c_i).set_terrain_type(TerrainRule.TerrainType.GRASS)

	# 1. sun_thief: steal 20 -> death grants 40
	gm.current_sun = 100
	var z_sun := _spawn_z(gm, "sun_thief", 0, 700.0)
	z_sun.trait_state["siphon_cd"] = 0.01
	ZombieMechanicTraits.process_state(z_sun, 0.05)
	var sun_after_steal := gm.current_sun
	z_sun.die()
	_ok(r, sun_after_steal == 80 and gm.current_sun == 120, "食阳邮差吸 20☀，击杀双倍返 40☀", "steal=%d end=%d" % [sun_after_steal, gm.current_sun])

	# 2. mirror_magician: non-metal, lob bypasses shield, 4th straight pea reflects to plant
	var z_mir := _spawn_z(gm, "mirror_magician", 1, 700.0)
	var p_mir := _place_p(gm, "peashooter", 1, 2)
	var p_hp0 := p_mir.current_health
	var mir_non_metal := not ZombieMechanicTraits.can_magnet_strip(z_mir)
	var lob_dmg := ZombieMechanicTraits.modify_incoming_damage(z_mir, 50.0, "lob") as Dictionary
	var proj := ProjectileBase.new()
	proj.damage = 25.0; proj.row = 1; proj.position = Vector2(680.0, z_mir.position.y)
	gm.add_child(proj)
	var r1 := ZombieMechanicTraits.on_projectile_hit_check(proj, z_mir)
	var r2 := ZombieMechanicTraits.on_projectile_hit_check(proj, z_mir)
	var r3 := ZombieMechanicTraits.on_projectile_hit_check(proj, z_mir)
	var r4 := ZombieMechanicTraits.on_projectile_hit_check(proj, z_mir)
	_ok(r, mir_non_metal and float(lob_dmg["hp_dmg"]) == 50.0 and not r1 and not r2 and not r3 and r4 and p_mir.current_health < p_hp0,
		"镜盾魔术: 不可磁吸、抛投绕盾、第4发直线弹折射伤植物", "nm=%s lob=%s r=%s,%s,%s,%s hp=%.1f->%.1f" % [mir_non_metal, lob_dmg, r1, r2, r3, r4, p_hp0, p_mir.current_health])
	z_mir.queue_free()

	# 3. leaf_blower: headwind slow + blover detonation pushback & puddle dry
	var z_blw := _spawn_z(gm, "leaf_blower", 2, 700.0)
	var z_mat := _spawn_z(gm, "basic", 2, 650.0)
	var mat_x0 := z_mat.position.x
	if env != null and env.get("soil") != null:
		env.get("soil").call("set_cell_puddle_for_test", 2, 4, 2)
	var p_wind := ProjectileBase.new()
	p_wind.row = 2; p_wind.position = Vector2(560.0, z_blw.position.y)
	gm.add_child(p_wind)
	var wmult := ZombieMechanicTraits.get_projectile_speed_mult(p_wind)
	ZombieMechanicTraits.on_blover_gust(z_blw)
	var plv_after := int(env.get("soil").call("get_cell_state", 2, 4).get("puddle_level", 0)) if (env != null and env.get("soil") != null) else 0
	p_wind.queue_free()
	_ok(r, wmult < 0.75 and z_mat.position.x > mat_x0 + 100.0 and plv_after == 0,
		"鼓风吹叶: 逆风减慢直线弹，三叶草爆裂击退同行并吹干水坑", "w=%.2f dx=%.1f plv=%d" % [wmult, z_mat.position.x - mat_x0, plv_after])
	z_blw.queue_free(); z_mat.queue_free()

	# 4. fog_sprayer: mobile mist cloud + blover dispel + death linger
	var z_fog := _spawn_z(gm, "fog_sprayer", 3, 600.0)
	var cloud := z_fog.get_meta("mist_cloud_ref", null) as Node2D
	var vis_in := ZombieMechanicFx.get_mobile_fog_visibility(z_fog.position + Vector2(105.0, -8.0), gm.get_tree())
	ZombieMechanicTraits.on_blover_gust(z_fog)
	var vis_disp := ZombieMechanicFx.get_mobile_fog_visibility(z_fog.position + Vector2(105.0, -8.0), gm.get_tree())
	ZombieMechanicTraits.on_death(z_fog, grid)
	var lingered := cloud != null and is_instance_valid(cloud) and float(cloud.get("linger_time")) >= 3.5
	_ok(r, vis_in < 0.50 and vis_disp >= 0.99 and lingered,
		"喷雾雾霾: 生成身后移动雾、三叶草吹散8s、死亡残留4s", "in=%.2f out=%.2f lng=%s" % [vis_in, vis_disp, lingered])
	if cloud != null and is_instance_valid(cloud): cloud.queue_free()
	z_fog.queue_free()

	# 5. lightning_rod: intercept row lightning + hail block + magnet strip
	var z_lr := _spawn_z(gm, "lightning_rod", 0, 720.0)
	var got_lr := ZombieMechanicTraits.intercept_lightning_in_row(gm.get_tree(), z_lr.position + Vector2(-200.0, 0.0))
	var hail_1 := ZombieMechanicTraits.try_block_hail_at(gm.get_tree(), z_lr.position + Vector2(30.0, 0.0))
	var hail_2 := ZombieMechanicTraits.try_block_hail_at(gm.get_tree(), z_lr.position + Vector2(30.0, 0.0))
	var can_m_lr := ZombieMechanicTraits.can_magnet_strip(z_lr)
	var stripped_lr := ZombieMechanicTraits.try_magnet_strip(z_lr)
	_ok(r, got_lr == z_lr and float(z_lr.trait_state.get("storm_buff_timer", 0.0)) > 3.0 and hail_1 and not hail_2 and can_m_lr and stripped_lr and z_lr.current_armor_health == 0.0,
		"避雷伞: 整行吸雷化护盾、挡1次冰雹、可被磁力菇夺伞")
	z_lr.queue_free()

	# 6. paint_vandal: disables POWER_TILE bonus
	grid.get_cell(4, 4).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)
	var p_pow := _place_p(gm, "peashooter", 4, 4)
	var dmg_on := p_pow.get_effective_stat("attack_damage")
	var z_pv := _spawn_z(gm, "paint_vandal", 4, grid.grid_to_world(4, 4).x)
	ZombieMechanicTraits.process_state(z_pv, 0.05)
	ZombieMechanicTraits.process_state(z_pv, 2.0)
	var dmg_painted := p_pow.get_effective_stat("attack_damage")
	_ok(r, ZombieMechanicFx.is_cell_painted(grid.get_cell(4, 4)) and dmg_painted < dmg_on * 0.85,
		"涂鸦刷漆: 1.8s刷灰封砖，能量砖失效恢复基础伤害", "on=%.1f paint=%.1f" % [dmg_on, dmg_painted])
	z_pv.queue_free()

	# 7. cleanser_monk: cleanses slow/stun + magnet permanently silences
	var z_cm := _spawn_z(gm, "cleanser_monk", 1, 700.0)
	var z_ally := _spawn_z(gm, "basic", 1, 650.0)
	z_ally.apply_slow(0.5, 5.0)
	z_cm.trait_state["cleanse_cd"] = 0.01
	ZombieMechanicTraits.process_state(z_cm, 0.05)
	var cleansed := not z_ally.is_slowed and float(z_ally.trait_state.get("cleanse_immune_timer", 0.0)) > 1.0
	var sil_ok := ZombieMechanicTraits.try_magnet_strip(z_cm) and bool(z_cm.trait_state.get("censer_stripped", false))
	_ok(r, cleansed and sil_ok, "清音香炉: 驱散同伴减速并免控1.5s，磁力菇吸炉永久沉默")
	z_cm.queue_free(); z_ally.queue_free()

	# 8. pot_mover: skips wallnut, relocates peashooter after 2.0s
	var z_pm := _spawn_z(gm, "pot_mover", 0, 420.0)
	var p_nut := _place_p(gm, "wallnut", 0, 1)
	var skip_nut: Variant = ZombieMechanicTraits.on_before_bite(z_pm, p_nut)
	var p_mv := _place_p(gm, "peashooter", 0, 2)
	var start_mv: Variant = ZombieMechanicTraits.on_before_bite(z_pm, p_mv)
	ZombieMechanicTraits.process_state(z_pm, 2.2)
	_ok(r, skip_nut == null and bool(start_mv) and p_mv.grid_pos.x > 2,
		"搬盆捣蛋: 搬不动坚果，扛起射手2s后右移空位", "new_col=%d" % p_mv.grid_pos.x)
	z_pm.queue_free()

	# 9. whirlpool_diver: aura slows adjacent lane + blover dispels
	grid.get_cell(2, 5).set_terrain_type(TerrainRule.TerrainType.WATER)
	var p_adj := _place_p(gm, "peashooter", 1, 5)
	var cd_norm := p_adj.get_effective_stat("attack_cooldown")
	var z_wd := _spawn_z(gm, "whirlpool_diver", 2, grid.grid_to_world(2, 5).x)
	await r.get_tree().process_frame
	ZombieMechanicTraits.process_state(z_wd, 0.05)
	var cd_slow := p_adj.get_effective_stat("attack_cooldown")
	ZombieMechanicTraits.on_blover_gust(z_wd)
	var cd_disp := p_adj.get_effective_stat("attack_cooldown")
	_ok(r, cd_slow > cd_norm * 1.25 and is_equal_approx(cd_disp, cd_norm),
		"漩涡蛙人: 掀漩涡降邻行25%攻速，三叶草吹散恢复", "norm=%.2f slow=%.2f disp=%.2f" % [cd_norm, cd_slow, cd_disp])
	z_wd.queue_free()

	# 10. 新机制僵尸与 4 帧 DLC：不回退普通僵尸死亡/焦灰动画、步态防平移律动且受击不归零
	var no_basic_die := true
	for zid in IDS:
		var df := ZombieVisualAssets.get_death_frames(zid)
		if df.has_animation("die") or df.has_animation("boom_die"):
			no_basic_die = false
	var basic_df := ZombieVisualAssets.get_death_frames("basic")
	for zid_dlc in ["canal_diver", "pansidong_guard", "pansidong_queen", "garden_lantern", "baiguling_skull", "rainforest_totem"]:
		var df_dlc := ZombieVisualAssets.get_death_frames(zid_dlc)
		if df_dlc.has_animation("boom_die"):
			no_basic_die = false
	var cat_df := ZombieVisualAssets.get_death_frames("catapult")
	if not cat_df.has_animation("die") or not cat_df.has_animation("boom_die") or cat_df.get_frame_texture("die", 0) == basic_df.get_frame_texture("die", 0) or cat_df.get_frame_texture("boom_die", 0) == basic_df.get_frame_texture("boom_die", 0):
		no_basic_die = false
	var z_loc := _spawn_z(gm, "sun_thief", 0, 700.0)
	var z_cd := _spawn_z(gm, "canal_diver", 1, 700.0)
	await r.get_tree().process_frame
	var base_y := z_loc.anim_sprite.position.y if z_loc.anim_sprite != null else 0.0
	var cd_base_y := z_cd.anim_sprite.position.y if z_cd.anim_sprite != null else 0.0
	ZombieMechanicAnimHelper.tick_locomotion(z_loc, 0.14)
	ZombieMechanicAnimHelper.tick_locomotion(z_cd, 0.14)
	var moved_anim := z_loc.anim_sprite != null and z_loc.anim_sprite.sprite_frames.get_frame_count("walk") == 16 and absf(z_loc.anim_sprite.position.y - base_y) < 0.5 and absf(z_loc.anim_sprite.rotation) < 0.01 and absf(z_loc.anim_sprite.skew) < 0.001
	var moved_cd := z_cd.anim_sprite != null and z_cd.anim_sprite.sprite_frames.get_frame_count("walk") == 16 and absf(z_cd.anim_sprite.position.y - cd_base_y) < 0.5 and absf(z_cd.anim_sprite.rotation) < 0.01 and absf(z_cd.anim_sprite.skew) < 0.001
	ZombieMechanicAnimHelper.apply_nudge(z_loc, 4.0, 0.08)
	ZombieMechanicAnimHelper.tick_locomotion(z_loc, 0.01)
	var rot_before_hit := z_loc.anim_sprite.rotation if z_loc.anim_sprite != null else 0.0
	z_loc.take_damage(10.0)
	var kept_rot := z_loc.anim_sprite != null and absf(z_loc.anim_sprite.rotation - rot_before_hit) < 0.001 and absf(z_loc.anim_sprite.rotation) > 0.005
	ZombieMechanicAnimHelper.play_cast_pulse(z_loc, Color(1.0, 0.88, 0.3), 42.0, -6.0)
	var basic_sf := VisualAssets.get_zombie_frames("basic")
	var arm_keep_ok := true
	for azid in ["lightning_rod", "cleanser_monk", "mirror_magician"]:
		var za := _spawn_z(gm, azid, 2, 720.0)
		za.take_damage(999.0, "normal")
		if is_instance_valid(za) and za.anim_sprite != null and za.anim_sprite.sprite_frames == basic_sf:
			arm_keep_ok = false
		if is_instance_valid(za): za.queue_free()
	var z_aff := _spawn_z(gm, "sun_thief", 3, 720.0)
	z_aff.affix_id = "armored_plus"
	ZombieAffix.apply_to_zombie(z_aff)
	if z_aff.current_armor_health > 0.0:
		z_aff.take_damage(z_aff.current_armor_health + 5.0, "normal")
	if is_instance_valid(z_aff) and z_aff.anim_sprite != null and z_aff.anim_sprite.sprite_frames == basic_sf:
		arm_keep_ok = false
	var prev_cc := gm.get_child_count()
	z_loc.die()
	var died_custom := gm.get_child_count() > prev_cc
	var z_burn := _spawn_z(gm, "pansidong_guard", 4, 700.0)
	z_burn._last_damage_type = "burn"
	var prev_bc := gm.get_child_count()
	z_burn.die()
	var burned_custom := gm.get_child_count() > prev_bc
	z_cd.queue_free()
	if is_instance_valid(z_aff): z_aff.queue_free()
	_ok(r, no_basic_die and moved_anim and moved_cd and kept_rot and arm_keep_ok and died_custom and burned_custom,
		"新机制与DLC僵尸: 禁用普通死亡/焦灰/破甲回退，脚锚步态防平移且受击不归零",
		"no_die=%s mv=%s/%s keep_r=%s arm=%s die=%s burn=%s" % [no_basic_die, moved_anim, moved_cd, kept_rot, arm_keep_ok, died_custom, burned_custom])

	# 11. P0 攻击/技能特效与小丑/雪人零普通回退校验
	var z_bite := _spawn_z(gm, "canal_harpooner", 0, 700.0)
	var p_tgt := _place_p(gm, "wallnut", 0, 4)
	var z_net := _spawn_z(gm, "canal_netter", 1, 720.0)
	var z_spin := _spawn_z(gm, "pansidong_spinner", 2, 720.0)
	var z_sha := _spawn_z(gm, "pansidong_shaman", 3, 740.0)
	var z_wh := _spawn_z(gm, "whirlpool_diver", 2, 680.0)
	var z_pm_fx := _spawn_z(gm, "pot_mover", 1, 660.0)
	var z_lr_fx := _spawn_z(gm, "lightning_rod", 4, 700.0)
	var z_mir_fx := _spawn_z(gm, "mirror_magician", 4, 620.0)
	var c_before := gm.get_child_count()
	ZombieAttackFX.on_bite(z_bite, p_tgt)
	var bite_ok := float(z_bite.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_bite.trait_state.get("gait_nudge_x", 0.0)) < 0.0 and gm.get_child_count() > c_before
	ZombieAttackFX.spawn_harpoon_thrust(z_bite, p_tgt)
	ZombieAttackFX.spawn_net_cast(z_net, p_tgt)
	ZombieAttackFX.spawn_silk_shot(z_spin, p_tgt, false)
	ZombieAttackFX.spawn_silk_shot(z_spin, p_tgt, true)
	var allies: Array[Node2D] = [z_net]
	ZombieAttackFX.spawn_shaman_cast(z_sha, allies, z_wh)
	ZombieAttackFX.spawn_whirlpool_nibble(z_wh, p_tgt)
	var from_pm := p_tgt.position
	ZombieAttackFX.animate_pot_move(z_pm_fx, p_tgt, from_pm, from_pm + Vector2(88.0, 0.0))
	var pot_moved := p_tgt.position.distance_to(from_pm + Vector2(88.0, 0.0)) < 1.0
	p_tgt.position = from_pm
	ZombieAttackFX.spawn_umbrella_hail_block(z_lr_fx, z_lr_fx.position)
	ZombieAttackFX.spawn_mirror_glint(z_mir_fx, 1)
	var skill_lunge_ok := float(z_net.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_spin.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_sha.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_wh.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_lr_fx.trait_state.get("cast_pulse_t", 0.0)) > 0.0 and float(z_mir_fx.trait_state.get("cast_pulse_t", 0.0)) > 0.0
	var no_basic_leak := true
	var df_jack := ZombieVisualAssets.get_death_frames("jackinthebox")
	var jack_layout := ZombieVisualAssets.get_sprite_layout("jackinthebox")
	if df_jack.has_animation("head_drop") or str(jack_layout.get("head_part", "")) != "jackbox_head.png":
		no_basic_leak = false
	var df_yeti := ZombieVisualAssets.get_death_frames("yeti_treasure")
	if df_yeti.has_animation("head_drop") or df_yeti.has_animation("lost_head_walk") or df_yeti.has_animation("lost_head_eat"):
		no_basic_leak = false
	for zid_m in IDS:
		var lm := ZombieVisualAssets.get_sprite_layout(zid_m)
		var ap := str(lm.get("arm_part", ""))
		var hp := str(lm.get("head_part", ""))
		if ap != ("%s_arm.png" % zid_m) or hp != ("%s_head.png" % zid_m) or not ResourceLoader.exists("res://assets/zombies/parts/" + ap) or not ResourceLoader.exists("res://assets/zombies/parts/" + hp):
			no_basic_leak = false
	_ok(r, bite_ok and pot_moved and skill_lunge_ok and no_basic_leak,
		"P0 攻击/技能特效全链路与小丑/雪人/新机制零普通回退",
		"bite=%s pot=%s lunge=%s leak_free=%s" % [bite_ok, pot_moved, skill_lunge_ok, no_basic_leak])
	var mech_4c_ok := true
	var bad_4c: Array[String] = []
	var req_skills := {
		"sun_thief": ["siphon"],
		"mirror_magician": ["reflect", "walk_dmg1", "walk_dmg2", "walk_alt", "eat_alt"],
		"leaf_blower": ["detonate", "walk_alt", "eat_alt"],
		"lightning_rod": ["absorb", "walk_dmg1", "walk_dmg2", "walk_alt", "eat_alt"],
		"paint_vandal": ["paint"],
		"cleanser_monk": ["cleanse", "walk_dmg1", "walk_dmg2", "walk_alt", "eat_alt"],
		"pot_mover": ["lift", "toss"],
		"whirlpool_diver": ["dive_enter", "dive_loop", "dive_exit"],
	}
	for zid_4c in IDS:
		var sf4 := ZombieVisualAssets.get_zombie_frames(zid_4c)
		var tex4 := VisualAssets.get_texture("res://assets/zombies/%s/sheet.png" % zid_4c)
		if tex4 == null or tex4.get_width() > 4096 or tex4.get_height() > 4096:
			mech_4c_ok = false; bad_4c.append(zid_4c + ":size")
		if sf4 == null or sf4.get_frame_count("walk") != 16 or sf4.get_frame_count("eat") != 12 or sf4.get_frame_count("walk_armless") != 16 or sf4.get_frame_count("eat_armless") != 12:
			mech_4c_ok = false; bad_4c.append(zid_4c + ":base")
		for req_a: String in (req_skills.get(zid_4c, []) as Array):
			if sf4 == null or not sf4.has_animation(req_a):
				mech_4c_ok = false; bad_4c.append("%s:%s" % [zid_4c, req_a])
	for arm_z in ZombieNewMechVisuals.ARMOR_IDS:
		for sfx in ["dmg1", "dmg2", "broken"]:
			if not ResourceLoader.exists("res://assets/zombies/parts/%s_%s.png" % [arm_z, sfx]):
				mech_4c_ok = false; bad_4c.append("%s:%s" % [arm_z, sfx])
	_ok(r, mech_4c_ok, "9 种新机制僵尸全部完成 Method 4C 重制（16f/12f/断臂/技能/护甲破损/<=4096）", ",".join(bad_4c))
	var all_12f_ok := true
	var bad_12f: Array[String] = []
	for zid12 in IDS + ZombieMechanicAnimHelper.PROCEDURAL_GAIT_DLC_IDS:
		var sf12 := ZombieVisualAssets.get_zombie_frames(zid12)
		if sf12 == null or not sf12.has_animation("walk") or sf12.get_frame_count("walk") < 12:
			all_12f_ok = false; bad_12f.append(zid12 + ":walk")
		if sf12 != null and sf12.has_animation("walk_alt") and sf12.get_frame_count("walk_alt") < 12:
			all_12f_ok = false; bad_12f.append(zid12 + ":walk_alt")
	_ok(r, all_12f_ok, "全部 9 新机制 + 12 DLC 僵尸行走/无甲行走均为 >=12 帧", ",".join(bad_12f))
	for ztmp in [z_bite, z_net, z_spin, z_sha, z_wh, z_pm_fx, z_lr_fx, z_mir_fx]:
		if is_instance_valid(ztmp): ztmp.queue_free()
	await r.call("_free_game", gm)


static func _spawn_z(gm: GameManager, zid: String, row: int, x: float) -> ZombieBase:
	var dr := gm.get_node("/root/DataRegistry")
	var sc := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := sc.instantiate() as ZombieBase
	z.row = row
	z.position = Vector2(x, gm.grid_manager.grid_to_world(row, 4).y)
	z.setup(dr.call("get_zombie", zid) as ZombieData)
	gm.add_child(z)
	ZombieSpatialCache.invalidate()
	return z


static func _place_p(gm: GameManager, pid: String, row: int, col: int) -> PlantBase:
	var dr := gm.get_node("/root/DataRegistry")
	var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := sc.instantiate() as PlantBase
	p.position = gm.grid_manager.grid_to_world(row, col)
	p.grid_pos = Vector2i(col, row)
	p.setup(dr.call("get_plant", pid) as PlantData, 1, gm.grid_manager.get_terrain_at(row, col), 0)
	gm.add_child(p)
	gm.grid_manager.place_plant(p, row, col)
	return p


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
