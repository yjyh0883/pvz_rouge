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
