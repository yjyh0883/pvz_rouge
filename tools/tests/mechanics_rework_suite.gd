extends RefCounted
class_name MechanicsReworkSuite

## 本轮三大重构 + 精简 UI 专项回归套件（RW-1 ~ RW-6）


static func run(r: Node) -> void:
	print("\n--- [MechanicsRework] 坚果重构 / 混沌盲盒 / 事件小游戏 / 精简 UI ---")
	await _test_rw1_explode_nut(r)
	await _test_rw2_giant_nut_multicell(r)
	await _test_rw3_bowling_mode(r)
	await _test_rw4_chaos_seed_brain(r)
	await _test_rw5_event_minigames(r)
	await _test_rw6_minimal_ui_locks(r)
	RunData.reset_run()


static func _test_rw1_explode_nut(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	RunData.start_brain_run("ocd", ["explode_o_nut", "sunflower"], "day_frontyard", "normal", 4101)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return
	gm.lives = 99
	var pd_exp := dr.call("get_plant", "explode_o_nut") as PlantData
	var exp_ps := load("res://scenes/plants/explode_o_nut.tscn") as PackedScene
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene

	# 铲除不爆 & 被啃存活期间无反伤
	var p_shv := exp_ps.instantiate() as ExplodeONut
	p_shv.setup(pd_exp, 1, 0, 0)
	gm.grid_manager.place_plant(p_shv, 0, 1)
	gm.add_child(p_shv)
	var z_near := z_ps.instantiate() as ZombieBase
	z_near.setup(dr.call("get_zombie", "cone")); z_near.row = 0; z_near.position = p_shv.position + Vector2(20, 0)
	gm.add_child(z_near)
	var hp_z0 := z_near.current_health + z_near.current_armor_health
	p_shv.take_damage(50.0, z_near)
	var no_reflect_ok := is_instance_valid(z_near) and is_equal_approx(z_near.current_health + z_near.current_armor_health, hp_z0) and not p_shv.has_detonated
	gm.shovel_plant_at(Vector2i(1, 0))
	await r.get_tree().process_frame
	var shovel_safe := no_reflect_ok and is_instance_valid(z_near) and (z_near.current_health + z_near.current_armor_health) >= hp_z0

	# 生态扣血致死不爆
	var p_eco := exp_ps.instantiate() as ExplodeONut
	p_eco.setup(pd_exp, 1, 0, 0)
	gm.grid_manager.place_plant(p_eco, 1, 1)
	gm.add_child(p_eco)
	p_eco.take_eco_damage(9999.0, "cold")
	var eco_safe := not p_eco.has_detonated

	# 水面载具（睡莲）移除导致满血落水不爆
	var w_cell: Cell = gm.grid_manager.get_cell(4, 1)
	var old_t: int = w_cell.terrain_type
	w_cell.set_terrain_type(TerrainRule.TerrainType.WATER)
	var lp_ps := load("res://scenes/plants/lily_pad.tscn") as PackedScene
	var lp := lp_ps.instantiate() as PlantBase
	lp.setup(dr.call("get_plant", "lily_pad"), 1, TerrainRule.TerrainType.WATER, 0)
	gm.grid_manager.place_plant(lp, 4, 1); gm.add_child(lp)
	var p_drop := exp_ps.instantiate() as ExplodeONut
	p_drop.setup(pd_exp, 1, TerrainRule.TerrainType.WATER, 0)
	gm.grid_manager.place_plant(p_drop, 4, 1); gm.add_child(p_drop)
	w_cell.remove_carrier()
	var drop_safe := not p_drop.has_detonated and not p_drop.is_active
	if is_instance_valid(lp): lp.queue_free()
	w_cell.set_terrain_type(old_t)

	# 焚梯不触发亡语或返还
	var p_lad := exp_ps.instantiate() as ExplodeONut
	p_lad.setup(pd_exp, 3, 0, 0)
	gm.grid_manager.place_plant(p_lad, 2, 2)
	gm.add_child(p_lad)
	var lad_z := z_ps.instantiate() as ZombieBase
	lad_z.setup(dr.call("get_zombie", "ladder")); lad_z.row = 2; lad_z.position = p_lad.position + Vector2(20, 0)
	gm.add_child(lad_z)
	gm.current_sun = 50
	ZombieGadgetHelper.place_ladder_on_cell(lad_z, p_lad)
	var ladder_safe: bool = p_lad.is_active and not p_lad.has_detonated and lad_z.current_armor_health <= 0.0 and lad_z.armor_broken and gm.current_sun == 50

	# 手套可抓起静止爆炸坚果
	var p_glv := exp_ps.instantiate() as ExplodeONut
	p_glv.setup(pd_exp, 1, 0, 0)
	gm.grid_manager.place_plant(p_glv, 3, 1)
	gm.add_child(p_glv)
	gm.tactical_controller.glove_mode = true
	gm.tactical_controller.handle_glove_click(Vector2i(1, 3))
	var glove_ok := gm.tactical_controller.picked_plant == p_glv
	gm.tactical_controller.cancel_modes()

	var skull: ZombieData = dr.call("get_zombie", "baiguling_skull") as ZombieData
	_ok(r, skull.threat_cost == 24 and SquadPoolExtended.classify_tier(skull.zombie_id, skull.threat_cost) == "light",
		"RW-1a: 白骨颅盔预算24，保留轻型编队")
	for tier: int in [2, 3, 4]:
		var nut: ExplodeONut = exp_ps.instantiate() as ExplodeONut
		nut.setup(pd_exp, tier, 0, 0)
		gm.grid_manager.place_plant(nut, 0, 4)
		gm.add_child(nut)
		gm.current_sun = 50
		nut.die()
		var expected: int = 25 if tier >= 3 else 0
		_ok(r, gm.current_sun == 50 + expected and StatPipeline.get_plant_stat(pd_exp, "sun_cost", tier) == 50.0,
			"RW-1b: %d阶爆炸坚果费用50，战斗死亡返还%d" % [tier, expected], "阳光=%d" % gm.current_sun)

	RunData.add_item("spiky_bark")
	var header: String = BuildArchetypeService.format_shop_build_header(RunData)
	_ok(r, header.contains("防御株反伤1.20%"), "RW-1c: 荆棘树皮与双防御羁绊显示实际反伤比例", header)
	var env := r.get_tree().get_first_node_in_group("environment_controller") as EnvironmentController
	var fog_ok := false
	var fog_detail := "env=null"
	if env != null:
		env.force_transition_to("overcast", "dense_fog", true)
		var pm := (load("res://scenes/plants/potato_mine.tscn") as PackedScene).instantiate() as PotatoMine
		pm.setup(dr.call("get_plant", "potato_mine") as PlantData, 1, 0, 0)
		gm.grid_manager.place_plant(pm, 2, 3); gm.add_child(pm)
		pm._detonate()
		var after_pm: float = env._fog_dispel_timer
		var en := exp_ps.instantiate() as ExplodeONut
		en.setup(pd_exp, 1, 0, 0)
		gm.grid_manager.place_plant(en, 3, 3); gm.add_child(en)
		en.die()
		var after_en: float = env._fog_dispel_timer
		var cb := (load("res://scenes/plants/cherry_bomb.tscn") as PackedScene).instantiate() as CherryBomb
		cb.setup(dr.call("get_plant", "cherry_bomb") as PlantData, 1, 0, 0)
		gm.grid_manager.place_plant(cb, 1, 3); gm.add_child(cb)
		cb._explode()
		var after_cb: float = env._fog_dispel_timer
		var bv := (load("res://scenes/plants/blover.tscn") as PackedScene).instantiate() as Blover
		bv.setup(dr.call("get_plant", "blover") as PlantData, 1, 0, 0)
		gm.grid_manager.place_plant(bv, 4, 3); gm.add_child(bv)
		bv._trigger_wind_gust()
		var after_bv: float = env._fog_dispel_timer
		fog_ok = env.has_active_fog() and after_pm == 0.0 and after_en == 0.0 and after_cb == 0.0 and after_bv > 0.0
		fog_detail = "has=%s pm=%.1f en=%.1f cb=%.1f bv=%.1f" % [str(env.has_active_fog()), after_pm, after_en, after_cb, after_bv]
	_ok(r, fog_ok, "RW-1d: 土豆地雷/爆炸坚果/樱桃炸弹爆炸不驱散迷雾，仅三叶草等专属植物驱雾", fog_detail)
	await r.call("_free_game", gm)
	_ok(r, shovel_safe and eco_safe and drop_safe and ladder_safe and glove_ok,
		"RW-1: 爆炸坚果铲除/生态/载具落水不爆、焚梯破甲不返阳且手套可移位",
		"shv=%s eco=%s drop=%s lad=%s glv=%s" % [str(shovel_safe), str(eco_safe), str(drop_safe), str(ladder_safe), str(glove_ok)])


static func _test_rw2_giant_nut_multicell(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	RunData.start_brain_run("ocd", ["giant_wallnut", "pumpkin"], "day_frontyard", "normal", 4102)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return
	var pd_gnt := dr.call("get_plant", "giant_wallnut") as PlantData
	var pd_pmp := dr.call("get_plant", "pumpkin") as PlantData
	var gnt_ps := load("res://scenes/plants/giant_wallnut.tscn") as PackedScene
	var grid := gm.grid_manager

	# 最右列吸附至 col=7
	var norm_gp := MultiCellHelper.normalize_anchor(Vector2i(8, 2), pd_gnt)
	var snap_ok := norm_gp == Vector2i(7, 2)

	var gnt := gnt_ps.instantiate() as GiantWallNut
	gnt.setup(pd_gnt, 1, 0, 0)
	var ok_place := grid.place_plant(gnt, 2, 8)
	gm.add_child(gnt)
	var both_occ := ok_place and grid.get_cell(2, 7).current_plant == gnt and grid.get_cell(2, 8).current_plant == gnt
	var dedup_ok := grid.get_all_plants().size() == 1 and grid.get_plants_in_row(2).size() == 1

	# 禁南瓜壳 / 禁手套 / 禁搭梯
	var no_shell := not grid.get_cell(2, 7).can_place_plant(pd_pmp)
	var no_ladder := not ZombieGadgetHelper.is_defensive_ladder_target(pd_gnt)
	gm.tactical_controller.glove_mode = true
	gm.tactical_controller.handle_glove_click(Vector2i(7, 2))
	var no_glove := gm.tactical_controller.picked_plant == null
	gm.tactical_controller.cancel_modes()

	# 咬击范围覆盖右格
	var right_world := grid.grid_to_world(2, 8) + Vector2(36.0, 0.0)
	var bite_ok := MultiCellHelper.is_in_bite_range(right_world, gnt, 50.0)

	# 铲副格同步释放主副两格
	gm.shovel_plant_at(Vector2i(8, 2))
	var both_freed := grid.get_cell(2, 7).current_plant == null and grid.get_cell(2, 8).current_plant == null and (not grid.get_cell(2, 7).is_occupied)

	await r.call("_free_game", gm)
	_ok(r, snap_ok and both_occ and dedup_ok and no_shell and no_ladder and no_glove and bite_ok and both_freed,
		"RW-2: 巨大坚果双格吸附/去重/右格咬击/禁壳禁梯禁手套/铲任一格释放两格",
		"snap=%s occ=%s dedup=%s sh=%s lad=%s glv=%s bite=%s free=%s" % [str(snap_ok), str(both_occ), str(dedup_ok), str(no_shell), str(no_ladder), str(no_glove), str(bite_ok), str(both_freed)])


static func _test_rw3_bowling_mode(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	RunData.start_brain_run("ocd", ["wallnut", "giant_wallnut"], "day_frontyard", "normal", 4103)
	MinigameCatalog.set_active_minigame(RunData, "wallnut_bowling", 1)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return
	gm.lives = 99
	var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
	var z := z_ps.instantiate() as ZombieBase
	z.setup(dr.call("get_zombie", "cone")); z.row = 2; z.position = gm.grid_manager.grid_to_world(2, 3)
	gm.add_child(z)
	var launched := BowlingMinigameHelper.try_launch_bowling_nut(gm, "wallnut", Vector2i(1, 2))
	var blocked_right := not BowlingMinigameHelper.try_launch_bowling_nut(gm, "wallnut", Vector2i(6, 2))
	var hit := false
	var hp0 := z.current_health + z.current_armor_health
	for _i in range(120):
		await r.get_tree().process_frame
		if not is_instance_valid(z) or (z.current_health + z.current_armor_health) < hp0:
			hit = true; break
	var gnt_bowl := BowlingMinigameHelper.try_launch_bowling_nut(gm, "giant_wallnut", Vector2i(1, 0))
	MinigameCatalog.clear_active_minigame(RunData)
	await r.call("_free_game", gm)
	_ok(r, launched and blocked_right and hit and gnt_bowl,
		"RW-3: 保龄球小游戏红线限制、普通坚果滚撞反弹与巨大坚果单格滚动正常",
		"l=%s blk=%s hit=%s gnt=%s" % [str(launched), str(blocked_right), str(hit), str(gnt_bowl)])


static func _test_rw4_chaos_seed_brain(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	RunData.start_brain_run("chaos_seed", ["sunflower", "peashooter", "puff_shroom", "wallnut"], "day_frontyard", "normal", 4104)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null: return
	var rng := RandomNumberGenerator.new(); rng.seed = 4104
	var cell_land := gm.grid_manager.get_cell(2, 1)
	var always_morph := true
	var cross_bucket := false
	var no_high_cost_cheat := true
	var no_refund_or_bonus := true
	var no_force_grown := true
	var bad_terrain := false
	for _i in range(40):
		var ms := RandomPlantMorphService.resolve_morph(gm, "sunflower", cell_land, {"star": 2}, rng, false)
		if not bool(ms["morphed"]): always_morph = false
		else:
			var spid := str(ms["plant_id"])
			if spid != "sun_shroom": cross_bucket = true
			if int(ms["sun_refund"]) != 0 or int(ms["bonus_sun"]) != 0: no_refund_or_bonus = false
			if bool(ms.get("force_grown", false)): no_force_grown = false
			if spid in ["sea_shroom", "cattail", "lily_pad", "flower_pot", "pumpkin", "imitater", "giant_wallnut", "blover"]: bad_terrain = true
			var spd := dr.call("get_plant", spid) as PlantData
			if spd != null and spd.sun_cost > 150: no_high_cost_cheat = false

	# 开启 chaos_t2 后验证低费小喷菇依然无法白嫖高费大核（<= 25+150=175）
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t2"))
	var puff_no_legend := true
	for _i in range(60):
		var mp := RandomPlantMorphService.resolve_morph(gm, "puff_shroom", cell_land, {"star": 1}, rng, false)
		if bool(mp["morphed"]):
			var ppd := dr.call("get_plant", str(mp["plant_id"])) as PlantData
			if str(mp["plant_id"]) in ["winter_melon", "gloom_shroom", "threepeater"] or (ppd != null and ppd.sun_cost > 175):
				puff_no_legend = false

	# 开启 chaos_t1 + chaos_t3 后验证费用下限不低于原卡、强化 +25%、奇迹 16% 且不白送阳光
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t1"))
	BrainLevelTraitService.apply_trait(RunData, BrainLevelTraitService.get_trait("chaos_seed", "chaos_t3"))
	var floor_ok := true
	var t3_no_bonus := true
	for _i in range(30):
		var mt := RandomPlantMorphService.resolve_morph(gm, "peashooter", cell_land, {"star": 1}, rng, false)
		if bool(mt["morphed"]):
			var tpd := dr.call("get_plant", str(mt["plant_id"])) as PlantData
			if tpd != null and maxi(25, tpd.sun_cost) < 100: floor_ok = false
			if int(mt["bonus_sun"]) != 0 or int(mt["sun_refund"]) != 0: t3_no_bonus = false

	# 验证盲盒强化 +25% 生效且未突变株无 -10% 惩罚
	var p_m := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p_m.setup(dr.call("get_plant", "peashooter"), 1, 0, 0); p_m.set_meta("chaos_morphed", true)
	var p_n := (load("res://scenes/plants/peashooter.tscn") as PackedScene).instantiate() as PlantBase
	p_n.setup(dr.call("get_plant", "peashooter"), 1, 0, 0)
	gm.add_child(p_m); gm.add_child(p_n)
	var mult_ok := p_m.get_effective_stat("attack_damage") > p_n.get_effective_stat("attack_damage") * 1.20
	# 验证盲盒植物铲除返还 0☀
	gm.current_sun = 100
	gm.grid_manager.place_plant(p_m, 1, 1)
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(1, 1))
	var shovel_zero_ok := gm.current_sun == 100
	# 验证 0☀ 小喷菇非盲盒态铲除不倒赚 +10☀
	var p_puff := (load("res://scenes/plants/puff_shroom.tscn") as PackedScene).instantiate() as PlantBase
	p_puff.setup(dr.call("get_plant", "puff_shroom"), 1, 0, 0); p_puff.set_meta("orig_sun_cost", 0.0)
	gm.add_child(p_puff)
	gm.grid_manager.place_plant(p_puff, 1, 2)
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 1))
	var puff_zero_refund_ok := gm.current_sun == 100
	p_n.queue_free()

	# 验证高费三线射手（325☀）在 chaos_t1+t2+t3 下仍 100% 变身且不局限于单一候选（可开出西瓜/忧郁菇/冰瓜）
	var tp_seen: Dictionary = {}
	var tp_all_morphed := true
	for _i in range(80):
		var m3 := RandomPlantMorphService.resolve_morph(gm, "threepeater", cell_land, {"star": 1}, rng, false)
		if not bool(m3["morphed"]):
			tp_all_morphed = false
		else:
			tp_seen[str(m3["plant_id"])] = true
	var tp_ok := tp_all_morphed and tp_seen.size() >= 2 and not tp_seen.has("threepeater")

	# 验证盲盒分队下 0☀ 卡最低开盒费为 25☀
	var min_cost_ok := RandomPlantMorphService.get_min_blindbox_cost(RunData) == 25
	# 验证旧 gambler ID 自动迁移
	RunData.start_brain_run("gambler", ["peashooter"], "day_frontyard", "normal", 4105)
	var mig_ok := BrainTraitService.get_active_brain_id(RunData) == "chaos_seed"
	await r.call("_free_game", gm)
	_ok(r, always_morph and cross_bucket and no_high_cost_cheat and puff_no_legend and no_refund_or_bonus and t3_no_bonus and no_force_grown and (not bad_terrain) and floor_ok and tp_ok and mult_ok and shovel_zero_ok and puff_zero_refund_ok and min_cost_ok and mig_ok,
		"RW-4: 盲盒分队2.0 100%全池/费用锚定防白嫖/阳光菇不强制成熟/三线高费兜底/拆封0退阳/最低25☀与旧ID迁移",
		"am=%s cb=%s nh=%s pnl=%s nr=%s nfg=%s fl=%s tp=%s(%s) sz=%s pz=%s mc=%s mig=%s" % [str(always_morph), str(cross_bucket), str(no_high_cost_cheat), str(puff_no_legend), str(no_refund_or_bonus and t3_no_bonus), str(no_force_grown), str(floor_ok), str(tp_ok), str(tp_seen.keys()), str(shovel_zero_ok), str(puff_zero_refund_ok), str(min_cost_ok), str(mig_ok)])


static func _test_rw5_event_minigames(r: Node) -> void:
	# 普通战 0% conveyor
	var no_conv := true
	for w in range(1, 10):
		var rm := RandomNumberGenerator.new(); rm.seed = 5000 + w
		for _t in range(10):
			if str(ShopService.roll_wave_mod(w, "day_frontyard", rm).get("id", "")) == "conveyor":
				no_conv = false
	# 抽袋 4 个不重复
	RunData.start_brain_run("ocd", ["peashooter", "wallnut"], "day_frontyard", "normal", 4106)
	var rng := RandomNumberGenerator.new(); rng.seed = 4106
	var seen_4: Array[String] = []
	for _i in range(4):
		var mg := MinigameCatalog.pick_random_minigame(RunData, rng)
		seen_4.append(str(mg["id"]))
	var unique_4 := seen_4.size() == 4
	for id_req in ["wallnut_bowling", "conveyor", "dave_slot_machine", "vase_breaker"]:
		if not (id_req in seen_4):
			unique_4 = false
	# 战斗型小游戏沙盒：破线不扣主线命、推车不记主线损毁
	RunData.run_lives = 4
	MinigameCatalog.set_active_minigame(RunData, "conveyor", 1)
	var gm := await r.call("_spawn_game") as GameManager
	var sandbox_ok := false
	if gm != null:
		gm.call("_on_mower_triggered", 1)
		gm.call("_on_zombie_reached_house", null)
		sandbox_ok = (RunData.run_lives == 4) and RunData.damaged_mower_rows.is_empty() and gm.lives == 1
		MinigameCatalog.clear_active_minigame(RunData)
		await r.call("_free_game", gm)
	_ok(r, no_conv and unique_4 and sandbox_ok,
		"RW-5: 普通战无传送带、事件小游戏 4 款不放回抽袋与无损生命推车沙盒",
		"nc=%s u4=%s(%s) sb=%s" % [str(no_conv), str(unique_4), str(seen_4), str(sandbox_ok)])


static func _test_rw6_minimal_ui_locks(r: Node) -> void:
	# 主菜单无尽旅行按钮不含“未解锁”，使用 LockIcon
	var mm_ps := load("res://scenes/main_menu.tscn") as PackedScene
	var mm := mm_ps.instantiate() as MainMenu
	r.get_tree().root.add_child(mm)
	await r.get_tree().process_frame
	var t_btn := mm.travel_button
	var c_lbl := t_btn.get_node_or_null("CarvedLabel") as Label if t_btn != null else null
	var lock_ic := t_btn.get_node_or_null("LockIcon") as TextureRect if t_btn != null else null
	var has_no_unlocked_txt := c_lbl != null and (not ("未解锁" in c_lbl.text))
	var has_lock_ic := (t_btn != null and t_btn.disabled and lock_ic != null and lock_ic.visible) or (t_btn != null and not t_btn.disabled)
	mm.queue_free()
	await r.get_tree().process_frame

	# 事件小游戏按钮不含多余括号说明
	RunData.start_brain_run("ocd", ["peashooter"], "day_frontyard", "normal", 4107)
	MinigameCatalog.mark_minigame_seen(RunData, "dave_slot_machine")
	MinigameCatalog.mark_minigame_seen(RunData, "vase_breaker")
	var ev := MinigameCatalog.build_event_payload(RunData, RandomNumberGenerator.new())
	var clean_btn := true
	for ch in (ev.get("choices", []) as Array):
		var lbl := str((ch as Dictionary).get("label", ""))
		if "（" in lbl or "(" in lbl or "赢取" in lbl:
			clean_btn = false
	_ok(r, has_no_unlocked_txt and has_lock_ic and clean_btn,
		"RW-6: 主菜单未解锁用上锁图标、事件按钮无多余解释括注",
		"noTxt=%s ic=%s clean=%s" % [str(has_no_unlocked_txt), str(has_lock_ic), str(clean_btn)])


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
