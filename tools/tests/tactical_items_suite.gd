extends RefCounted

## 5 件新战术饰品与全局控场/打断护栏专项自动化验收（TI-1..TI-7）

const NEW_IDS: Array[String] = [
	"living_trowel",
	"bugle_pocketwatch",
	"parabolic_rangefinder",
	"lawn_engine_badge",
	"emp_armor_core",
]


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var gm: GameManager = ps.instantiate() as GameManager
	r.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	if gm.zombie_spawner != null:
		gm.zombie_spawner.wave_active = false
		gm.zombie_spawner.is_spawning = false
	return gm


static func _spawn_zombie(gm: Node, zid: String, row: int, x: float, is_boss: bool = false) -> ZombieBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.is_boss = is_boss
	zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	zb.setup(zd)
	gm.add_child(zb)
	return zb


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- TI. 5 件新战术饰品与全局控场/打断护栏 ----------")
	await _test_ti1_resources(r)
	await _test_ti2_living_trowel(r)
	await _test_ti3_bugle_pocketwatch(r)
	await _test_ti4_parabolic_rangefinder(r)
	await _test_ti5_lawn_engine_badge(r)
	await _test_ti6_emp_armor_core(r)
	await _test_ti7_global_stun_laws(r)


static func _test_ti1_resources(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var ok_all: bool = true
	var detail: String = ""
	for iid in NEW_IDS:
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null or it.price <= 0 or it.stat_mods.is_empty() or it.synergy_tags.size() != 2:
			ok_all = false; detail += "bad:%s " % iid; continue
		for st in it.synergy_tags:
			if not StatPipeline.TAG_NAMES.has(st):
				ok_all = false; detail += "tag:%s/%s " % [iid, st]
		var tex: Texture2D = VisualAssets.get_texture(it.icon_path)
		if not ResourceLoader.exists(it.icon_path) or tex == null or tex.get_size() != Vector2(128, 128):
			ok_all = false; detail += "icon:%s " % iid
		if PowerCurseItemEffects.is_pool_excluded(it):
			ok_all = false; detail += "excl:%s " % iid
	for fx_emp in [false, true]:
		var fx_path: String = ZombieCCVisuals.STUN_EMP_PATH if fx_emp else ZombieCCVisuals.STUN_STARS_PATH
		if not ResourceLoader.exists(fx_path) or ZombieCCVisuals.get_trinket_stun_texture(fx_emp) == null:
			ok_all = false; detail += "fx:%s " % fx_path
	_ok(r, ok_all, "TI-1: 5 件新饰品资源/标签/128x128手绘图标/眩晕贴图/奖池准入合法", detail)
	await r.get_tree().process_frame


static func _test_ti2_living_trowel(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 9101)
	rd.call("add_item", "living_trowel")
	ToolUpgradeService.set_level(rd, "shovel", 2)
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var p_ps: PackedScene = load("res://scenes/plants/peashooter.tscn") as PackedScene
	var p_full: PlantBase = p_ps.instantiate() as PlantBase
	p_full.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(p_full, 2, 2)
	gm.add_child(p_full)
	var ratio_full: float = TacticalItemEffects.get_shovel_refund_ratio(p_full, rd)
	var marked: bool = TacticalItemEffects.on_plant_shoveled(gm, p_full, Vector2i(2, 2), rd)
	p_full.queue_free()

	var p_dmg: PlantBase = p_ps.instantiate() as PlantBase
	p_dmg.setup(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	gm.add_child(p_dmg)
	p_dmg.current_health = p_dmg.max_effective_health * 0.5
	var ratio_dmg: float = TacticalItemEffects.get_shovel_refund_ratio(p_dmg, rd)
	p_dmg.queue_free()

	var garg: ZombieBase = _spawn_zombie(gm, "gargantuar", 2, gm.grid_manager.grid_to_world(2, 3).x)
	garg.trait_state["smashing"] = true
	garg.trait_state["smash_hit"] = false
	garg.trait_state["smash_timer"] = 0.45
	var g_x0: float = garg.position.x
	var hits1: int = TacticalItemEffects.on_plant_placed(gm, null, null, Vector2i(2, 2), rd)
	var stunned1: bool = garg.is_stunned
	var smashed_cancelled: bool = not bool(garg.trait_state.get("smashing", false))
	var kb1: float = garg.position.x - g_x0
	# 全局 4s CD 拦截第二次触发
	var hits_icd: int = TacticalItemEffects.on_glove_drop(gm, null, Vector2i(2, 2), rd)

	# 战术大师大脑下手套落地不叠加击退
	BattleClock.tick(5.0)
	rd.set("selected_brain_id", "tactician")
	var z_tac: ZombieBase = _spawn_zombie(gm, "basic", 1, gm.grid_manager.grid_to_world(1, 3).x)
	var tx0: float = z_tac.position.x
	var hits_tac: int = TacticalItemEffects.on_glove_drop(gm, null, Vector2i(2, 1), rd)
	var tac_no_kb: bool = absf(z_tac.position.x - tx0) < 0.01 and z_tac.is_stunned

	_ok(r,
		absf(ratio_full - 0.50) < 0.01 and marked and absf(ratio_dmg - 0.35) < 0.01
		and hits1 >= 1 and stunned1 and smashed_cancelled and absf(kb1 - 7.5) < 0.5
		and hits_icd == 0 and hits_tac >= 1 and tac_no_kb,
		"TI-2: 活土移栽铲返阳/沃土/落根打断巨人/4s全局CD/战术大师不叠击退",
		"rf=%.2f rd=%.2f h=%d st=%s cancel=%s kb=%.1f icd=%d tac=%s" % [ratio_full, ratio_dmg, hits1, str(stunned1), str(smashed_cancelled), kb1, hits_icd, str(tac_no_kb)])
	await _cleanup_gm(r, gm)


static func _test_ti3_bugle_pocketwatch(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9102)
	rd.call("add_item", "bugle_pocketwatch")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var tempo_on: bool = TacticalItemEffects.on_major_wave_banner(gm, false, rd)
	var mult_on: float = TacticalItemEffects.get_tempo_speed_mult(rd)
	var card_short: PlantCard = gm.hud.plant_cards[0]
	var card_long: PlantCard = gm.hud.plant_cards[1]
	card_short.set_cooldown(1.2)
	card_long.set_cooldown(10.0)
	var sf_ps: PackedScene = load("res://scenes/plants/sunflower.tscn") as PackedScene
	var sf: Sunflower = sf_ps.instantiate() as Sunflower
	sf.setup(dr.call("get_plant", "sunflower") as PlantData, 1, 0, 0)
	gm.add_child(sf)
	sf.sun_timer = 5.0
	sf._attack_process(1.0)
	var sf_fast: bool = absf(sf.sun_timer - (5.0 - 1.35)) < 0.05

	var z: ZombieBase = _spawn_zombie(gm, "basic", 2, 700.0)
	var sun_before: int = gm.current_sun
	var cc_before: int = BuildCombatEngine.wave_cc_procs
	var res: Dictionary = TacticalItemEffects.on_early_call(gm, gm.zombie_spawner, rd)
	var slow_ok: bool = z.is_slowed and absf(z.slow_amount - 0.55) < 0.01 and not z.is_stunned and BuildCombatEngine.wave_cc_procs == cc_before
	var bite_cd_m: float = TacticalItemEffects.get_bite_cd_mult(z)
	var cd_ok: bool = absf(card_long.cooldown_remaining - 4.0) < 0.25 and card_short.cooldown_remaining > 0.5
	var sun_ok: bool = gm.current_sun == sun_before + 15

	BattleClock.tick(5.5)
	var mult_off: float = TacticalItemEffects.get_tempo_speed_mult(rd)

	_ok(r,
		tempo_on and absf(mult_on - 1.35) < 0.01 and sf_fast and slow_ok and bite_cd_m > 1.5 and cd_ok and sun_ok and absf(mult_off - 1.0) < 0.01 and int(res.get("slowed", 0)) >= 1,
		"TI-3: 号角节拍怀表旗波1.35×冷却产阳、提前呼波纯迟缓+最长≥4s卡-6s+15☀",
		"sf=%.2f slow=%s cdL=%.2f cdS=%.2f sun=%d off=%.2f" % [sf.sun_timer, str(slow_ok), card_long.cooldown_remaining, card_short.cooldown_remaining, gm.current_sun - sun_before, mult_off])
	await _cleanup_gm(r, gm)


static func _test_ti4_parabolic_rangefinder(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["melon_pult"], "day_frontyard", "normal", 9103)
	rd.call("add_item", "parabolic_rangefinder")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var proj_ps: PackedScene = load("res://scenes/projectile/melon.tscn") as PackedScene
	var proj: ProjectileBase = proj_ps.instantiate() as ProjectileBase
	proj.is_lobbed = true
	proj.damage_type_override = "lob"
	proj.splash_radius = 100.0
	proj.splash_damage_ratio = 0.35
	proj.set("_traveled", 450.0)
	gm.add_child(proj)
	var dmg_m: float = TacticalItemCombat.get_rangefinder_dmg_mult(proj, rd)

	var bucket: ZombieBase = _spawn_zombie(gm, "bucket", 1, 700.0)
	var hp_before: float = bucket.current_health
	var armor_before: float = bucket.current_armor_health
	var hit_ok: bool = TacticalItemCombat.prepare_rangefinder_hit(proj, bucket, rd)
	var split: Dictionary = ZombieTraits.modify_incoming_damage(bucket, 100.0, "lob")
	TacticalItemCombat.prepare_rangefinder_hit(proj, bucket, rd)
	bucket.take_damage(100.0, "lob", true)
	var pierced_ok: bool = absf(float(split.get("hp_dmg", 0.0)) - 35.0) < 0.5 and absf(float(split.get("armor_dmg", 0.0)) - 65.0) < 0.5
	var splash_ok: bool = absf(proj.splash_radius - 125.0) < 0.1

	var cat: ZombieBase = _spawn_zombie(gm, "catapult", 2, 780.0)
	cat.trait_state["shooting"] = true
	cat.trait_state["shoot_fired"] = false
	cat.trait_state["shoot_release_t"] = 0.5
	TacticalItemCombat.prepare_rangefinder_hit(proj, cat, rd)
	var cat_cancelled: bool = cat.is_stunned and not bool(cat.trait_state.get("shooting", false)) and cat.stun_timer <= 0.36
	BattleClock.tick(1.5)
	cat.is_stunned = false
	var cat_icd_block: bool = not ZombieControlHelper.apply_trinket_stun(cat, 0.35, "rangefinder_slam", 4.5, true)

	proj.queue_free()
	_ok(r,
		absf(dmg_m - 1.14) < 0.01 and hit_ok and pierced_ok and splash_ok and cat_cancelled and cat_icd_block and bucket.current_health < hp_before and bucket.current_armor_health < armor_before,
		"TI-4: 抛物测距仪远距+14%、右半场+25%溅射+35%穿甲+打断投石车(4.5s ICD)",
		"dm=%.2f hp=%.1f ar=%.1f sp=%.1f cat=%s icd=%s" % [dmg_m, float(split.get("hp_dmg", 0.0)), float(split.get("armor_dmg", 0.0)), proj.splash_radius, str(cat_cancelled), str(cat_icd_block)])
	await _cleanup_gm(r, gm)


static func _test_ti5_lawn_engine_badge(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["wallnut"], "day_frontyard", "normal", 9104)
	rd.call("add_item", "lawn_engine_badge")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var ice_cell: Cell = gm.grid_manager.get_cell(1, 1)
	ice_cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	var target_mower: LawnMower = null
	for ch in gm.get_children():
		if ch is LawnMower and int(ch.get("row")) == 1:
			target_mower = ch as LawnMower
			break

	var basic: ZombieBase = _spawn_zombie(gm, "basic", 1, 300.0)
	var b_hp0: float = basic.current_health
	var digger: ZombieBase = _spawn_zombie(gm, "digger", 1, 260.0)
	digger.trait_state["digger_phase"] = "reverse_walk"
	var d_x0: float = digger.position.x
	var fired: bool = TacticalItemCombat.tick_mower_backfire(target_mower, rd)
	var backfire_ok: bool = fired and basic.is_stunned and absf(basic.position.x - 380.0) < 1.0 and basic.current_health < b_hp0
	var digger_ok: bool = digger.is_stunned and absf(digger.position.x - d_x0) < 0.01
	var ice_melted: bool = ice_cell.terrain_type == TerrainRule.TerrainType.GRASS
	var cd_blocked: bool = not TacticalItemCombat.tick_mower_backfire(target_mower, rd)

	var wn_ps: PackedScene = load("res://scenes/plants/wallnut.tscn") as PackedScene
	var wn: PlantBase = wn_ps.instantiate() as PlantBase
	wn.setup(dr.call("get_plant", "wallnut") as PlantData, 1, 0, 0)
	gm.grid_manager.place_plant(wn, 3, 2)
	gm.add_child(wn)
	wn.current_health = wn.max_effective_health * 0.5
	var z_other: ZombieBase = _spawn_zombie(gm, "basic", 3, 420.0)
	var c1: int = TacticalItemCombat.on_mower_launched(gm, 1, rd)
	var heal_ok: bool = wn.current_health > wn.max_effective_health * 0.60
	var c2: int = TacticalItemCombat.on_mower_launched(gm, 2, rd)
	var c3: int = TacticalItemCombat.on_mower_launched(gm, 4, rd)

	_ok(r,
		backfire_ok and digger_ok and ice_melted and cd_blocked and c1 > 0 and heal_ok and z_other.is_stunned and c2 > 0 and c3 == 0,
		"TI-5: 草坪引擎徽章回火眩晕/击退/融冰/矿工不位移/24s CD/前2次连锁回血",
		"bf=%s dg=%s ice=%s cd=%s heal=%s c=%d/%d/%d" % [str(backfire_ok), str(digger_ok), str(ice_melted), str(cd_blocked), str(heal_ok), c1, c2, c3])
	await _cleanup_gm(r, gm)


static func _test_ti6_emp_armor_core(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "ocd", ["magnet_shroom"], "day_frontyard", "normal", 9105)
	rd.call("add_item", "emp_armor_core")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var bucket: ZombieBase = _spawn_zombie(gm, "bucket", 1, 600.0)
	var jib: ZombieBase = _spawn_zombie(gm, "jackinthebox", 1, 650.0)
	jib.trait_state["opening"] = true
	jib.trait_state["open_timer"] = 0.6
	bucket.current_armor_health = 10.0
	bucket.take_damage(20.0, "normal", true)
	var emp_break_ok: bool = jib.is_stunned and jib.stun_timer > 1.0 and not bool(jib.trait_state.get("opening", false)) and TacticalItemCombat.get_emp_vuln_mult(jib) > 1.14

	# 磁力菇缴械无甲小丑盒 -> 仍触发 EMP 并缩冷 25%
	BattleClock.tick(8.0)
	var mag_ps: PackedScene = load("res://scenes/plants/magnet_shroom.tscn") as PackedScene
	var mag: MagnetShroom = mag_ps.instantiate() as MagnetShroom
	mag.setup(dr.call("get_plant", "magnet_shroom") as PlantData, 1, 0, 0)
	gm.add_child(mag)
	mag.digest_timer = 10.0
	var jib2: ZombieBase = _spawn_zombie(gm, "jackinthebox", 2, 720.0)
	var near2: ZombieBase = _spawn_zombie(gm, "basic", 2, 760.0)
	var mag_ok: bool = TacticalItemCombat.on_magnet_strip(mag, jib2, true, rd) and absf(mag.digest_timer - 7.5) < 0.05 and near2.is_stunned

	# 低甲 (<200 骨甲) 仅 0.35s 微打断
	BattleClock.tick(8.0)
	var low_z: ZombieBase = _spawn_zombie(gm, "basic", 3, 620.0)
	low_z.set_meta("_emp_orig_armor", 120.0)
	low_z.current_armor_health = 0.0
	var low_ok: bool = TacticalItemCombat.on_armor_broken(low_z, rd) and low_z.is_stunned and absf(low_z.stun_timer - 0.35) < 0.05

	# 无甲高威胁 (>=600 HP) 首次跌破 60% 血兜底
	BattleClock.tick(8.0)
	var garg: ZombieBase = _spawn_zombie(gm, "gargantuar", 4, 700.0)
	garg.current_health = garg.zombie_data.max_health * 0.50
	var fb1: bool = TacticalItemCombat.on_zombie_hp_damaged(garg, rd)
	var fb2: bool = TacticalItemCombat.on_zombie_hp_damaged(garg, rd)

	_ok(r,
		emp_break_ok and mag_ok and low_ok and fb1 and not fb2,
		"TI-6: 磁暴裂甲芯破甲EMP打断小丑/磁力菇缩冷25%/低甲微打断/无甲60%血兜底",
		"brk=%s mag=%s low=%s fb=%s/%s" % [str(emp_break_ok), str(mag_ok), str(low_ok), str(fb1), str(fb2)])
	await _cleanup_gm(r, gm)


static func _test_ti7_global_stun_laws(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 9106)
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var b: ZombieBase = _spawn_zombie(gm, "basic", 1, 600.0)
	var cc0: int = BuildCombatEngine.wave_cc_procs
	var imm0: float = b.stun_immune_timer
	var ok_t: bool = ZombieControlHelper.apply_trinket_stun(b, 1.0, "trowel_quake", 6.0, true)
	var isolated_ok: bool = ok_t and BuildCombatEngine.wave_cc_procs == cc0 and absf(b.stun_immune_timer - imm0) < 0.001
	BattleClock.tick(1.5)
	b.is_stunned = false
	var chain_blocked: bool = not ZombieControlHelper.apply_trinket_stun(b, 1.0, "emp_shock", 6.0, true)

	# 植物黄油后 0.75s 保护期内拒绝饰品连控
	var b2: ZombieBase = _spawn_zombie(gm, "basic", 2, 600.0)
	BuildCombatEngine.apply_stun_to_zombie(b2, 1.0, "butter")
	BattleClock.tick(1.1)
	b2.is_stunned = false
	var grace_blocked: bool = not ZombieControlHelper.apply_trinket_stun(b2, 1.0, "emp_shock", 6.0, true)

	# Boss 免疫击退 + 0.30× 眩晕 + 10s 免疫
	var boss: ZombieBase = _spawn_zombie(gm, "gargantuar", 3, 650.0, true)
	var boss_x0: float = boss.position.x
	var boss_kb: float = ZombieControlHelper.apply_controlled_knockback(boss, 80.0)
	ZombieControlHelper.apply_trinket_stun(boss, 1.2, "emp_shock", 6.0, true)
	var boss_dur_ok: bool = boss.is_stunned and absf(boss.stun_timer - 0.36) < 0.05 and boss_kb == 0.0 and boss.position.x == boss_x0
	BattleClock.tick(5.0)
	boss.is_stunned = false
	var boss_imm_ok: bool = not ZombieControlHelper.apply_trinket_stun(boss, 1.2, "mower_backfire", 5.0, true)

	# 巨人 R3 位移(0.25×) + R2 晕抗(0.55×)
	var garg: ZombieBase = _spawn_zombie(gm, "gargantuar", 4, 650.0, false)
	var garg_kb: float = ZombieControlHelper.apply_controlled_knockback(garg, 100.0)
	ZombieControlHelper.apply_trinket_stun(garg, 1.2, "emp_shock", 6.0, true)
	var garg_ok: bool = absf(garg_kb - 25.0) < 0.5 and absf(garg.stun_timer - 0.66) < 0.05

	_ok(r,
		isolated_ok and chain_blocked and grace_blocked and boss_dur_ok and boss_imm_ok and garg_ok,
		"TI-7: 全局眩晕铁律(不涨wave_cc_procs/不抢植物免疫/0.75s防连控/Boss与巨人分级韧性)",
		"iso=%s ch=%s gr=%s bd=%s bi=%s g=%s" % [str(isolated_ok), str(chain_blocked), str(grace_blocked), str(boss_dur_ok), str(boss_imm_ok), str(garg_ok)])
	await _cleanup_gm(r, gm)
