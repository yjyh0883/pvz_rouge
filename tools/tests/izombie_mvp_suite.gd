extends RefCounted
class_name IZombieMvpSuite

## 「我是僵尸」（僵王攻城）Phase 1 MVP 无头回归测试套件


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite IZombieMVP] 我是僵尸 Phase 1 回归验收 ---")

	# 1. Catalog & read-only ZombieData checks
	var cards := IZombieCatalog.get_all_cards()
	_ok(r, cards.size() == 12, "IZ#1: IZombieCatalog 包含 12 张核心僵尸卡", "got=%d" % cards.size())
	_ok(r, IZombieCatalog.get_cost("balloon") == 175, "IZ#1: 气球僵尸定价已上调至 175☀")
	var all_cards_exist := true
	var missing_cards: Array[String] = []
	for c in cards:
		var zid := str(c.get("zombie_id", ""))
		if DataRegistry.get_zombie(zid) == null or not ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid):
			all_cards_exist = false
			missing_cards.append(zid)
	_ok(r, all_cards_exist, "IZ#1: 全部 12 张卡在 DataRegistry 与 scenes/zombies/ 齐备", str(missing_cards))
	_ok(r, str(GameModeCatalog.get_mode(GameModeCatalog.MODE_I_ZOMBIE).get("status", "")) == "ready", "IZ#1: GameModeCatalog 标记我是僵尸为 ready")

	# 2. Row modules JSON & assembler 4 invariants
	IZombieRowAssembler.clear_cache()
	var mods := IZombieRowAssembler.get_all_modules()
	_ok(r, mods.size() >= 25, "IZ#2: data/izombie_row_modules.json 包含 >= 25 个单行模块", "got=%d" % mods.size())
	var bad_mods: Array[String] = []
	for m in mods:
		var mid := str(m.get("id", ""))
		if int(m.get("clear_cost", 0)) >= 175 and not bool(m.get("has_anti_air", false)):
			bad_mods.append("%s(no_aa)" % mid)
		var plants: Array = m.get("plants", []) as Array
		for pv in plants:
			var pid := str((pv as Dictionary).get("id", ""))
			if DataRegistry.get_plant(pid) == null or not ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid):
				bad_mods.append("%s:%s" % [mid, pid])
	_ok(r, bad_mods.is_empty(), "IZ#2: 全部模块植物合法且高费模块具备防空", str(bad_mods))

	var full_hand := IZombieCatalog.get_default_hand()
	var early_hand: Array[String] = ["imp", "basic", "cone", "polevault", "screendoor", "bucket"]
	var asm_fails: Array[String] = []
	for idx in range(30):
		var st := (idx % 5) + 1
		var hand := full_hand if idx < 20 else early_hand
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261220 + idx * 97
		var board := IZombieRowAssembler.assemble_board(st, hand, rng)
		var vres := IZombieRowAssembler.validate_board(board, hand)
		if not bool(vres.get("ok", false)):
			asm_fails.append("s%d#%d:%s" % [st, idx, str(vres.get("reasons", []))])
	_ok(r, asm_fails.is_empty(), "IZ#2: 30 组生成棋盘（全卡/早期手牌）全部通过 4 条硬校验", str(asm_fails))

	# 3. Dual-track economy settlement
	IZombieMode.enter(1, 12345)
	var eco1 := IZombieMode.settle_stage_economy(220)
	_ok(r, int(eco1["carry"]) == 150 and int(eco1["overflow"]) == 70 and int(eco1["overflow_coins"]) == 14 and int(eco1["coins_gained"]) == 44, "IZ#3: 余阳 220☀ 封顶结转 150☀ 并折算 70☀ 溢出币", str(eco1))
	var eco2 := IZombieMode.settle_stage_economy(80)
	_ok(r, int(eco2["carry"]) == 80 and int(eco2["overflow"]) == 0 and int(eco2["overflow_coins"]) == 0, "IZ#3: 余阳 80☀ 全额结转且零溢出", str(eco2))
	IZombieMode.exit()

	# 4. Live scene isolation & combat mechanics
	RunData.start_brain_run("gambler", ["sunflower", "peashooter", "wallnut"], "day_frontyard", "normal", 999)
	var iz_scene := load("res://scenes/izombie_game.tscn") as PackedScene
	_ok(r, iz_scene != null, "IZ#4: scenes/izombie_game.tscn 可加载")
	if iz_scene == null:
		return
	IZombieMode.enter(1, 77777)
	var mgr := iz_scene.instantiate() as IZombieGameManager
	r.get_tree().root.add_child(mgr)
	await r.get_tree().process_frame
	await r.get_tree().process_frame

	# 4a. Buff/crit isolation even with dirty RunData
	_ok(r, IZombieMode.is_active() and BrainTraitService.get_active_brain_id() == "" and not StatPipeline.roll_crit(0.99), "IZ#4a: 我是僵尸下屏蔽 RunData 大脑词条与暴击")
	_ok(r, not ItemRelicBonusHelper.has_item("heavy_pea") and TravelEnemyContracts.get_active().is_empty(), "IZ#4a: 屏蔽饰品与旅行危险契约")

	# 4b. Controlled custom board for deterministic mechanic checks
	var custom_board := {
		"stage": 1,
		"white_line_col": 5,
		"rows": [
			{"id": "t0", "plants": [{"col": 0, "id": "sunflower"}, {"col": 3, "id": "potato_mine"}]},
			{"id": "t1", "plants": [{"col": 0, "id": "sunflower"}, {"col": 2, "id": "magnet_shroom"}]},
			{"id": "t2", "plants": [{"col": 0, "id": "sunflower"}, {"col": 3, "id": "wallnut"}, {"col": 4, "id": "tall_nut"}]},
			{"id": "t3", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "t4", "plants": [{"col": 0, "id": "sunflower"}]},
		],
	}
	mgr.start_stage(1, custom_board)
	mgr.current_sun = 1000
	await r.get_tree().process_frame

	# Potato mine starts armed & ignores flying balloon
	var mine := mgr.grid_manager.get_cell(0, 3).current_plant as PotatoMine
	_ok(r, mine != null and mine.is_armed, "IZ#4b: 土豆雷开局即处于已出土武装态 (is_armed=true)")
	var bal_res := mgr.try_deploy_zombie("balloon", mgr.grid_manager.grid_to_world(0, 5))
	var bal := bal_res.get("zombie") as ZombieBase
	if bal != null and mine != null:
		bal.position = mine.position
		mine._attack_process(0.1)
		_ok(r, mine.is_active and bal.is_active, "IZ#4b: 空中气球不会触发地面土豆雷")
		bal.is_active = false
		bal.queue_free()

	# Sunflower pauses periodic sun & credits 150 synchronously on damage+death
	var sf := mgr.grid_manager.get_cell(3, 0).current_plant as Sunflower
	var sun_before := mgr.current_sun
	sf._attack_process(25.0)
	_ok(r, mgr.current_sun == sun_before, "IZ#4c: 向日葵定时产阳已暂停")
	sf.take_damage(sf.max_effective_health * 0.6, null)
	var mid_sun := mgr.current_sun
	sf.die()
	_ok(r, mid_sun > sun_before and mgr.current_sun == sun_before + 150, "IZ#4c: 向日葵受击与死亡帧即时入账共 +150☀", "mid=%d end=%d start=%d" % [mid_sun, mgr.current_sun, sun_before])

	# Magnet shroom strips 100% of bucket armor without granting sun
	var mag := mgr.grid_manager.get_cell(1, 2).current_plant as MagnetShroom
	var bkt_res := mgr.try_deploy_zombie("bucket", mgr.grid_manager.grid_to_world(1, 5))
	var bkt := bkt_res.get("zombie") as ZombieBase
	if bkt != null and mag != null:
		bkt.position = mag.position + Vector2(80.0, 0.0)
		var ar0 := bkt.current_armor_health
		var sun_mag0 := mgr.current_sun
		mag._strip_target(bkt, 1)
		_ok(r, ar0 > 0.0 and bkt.current_armor_health <= 0.0 and mgr.current_sun == sun_mag0, "IZ#4d: 磁力菇一次全额吸除铁桶护甲且不给玩家加阳")
		bkt.is_active = false
		bkt.queue_free()

	# Digger underground does NOT trigger brain eat
	var dig_res := mgr.try_deploy_zombie("digger", mgr.grid_manager.grid_to_world(4, 5))
	var dig := dig_res.get("zombie") as ZombieBase
	if dig != null:
		dig.position = Vector2(90.0, mgr.grid_manager.grid_to_world(4, 0).y)
		mgr._process(0.016)
		_ok(r, not mgr.brains_eaten[4] and ZombieExtendedTraits.is_underground(dig), "IZ#4e: 地下潜行矿工不会误触吞脑判定")
		dig.is_active = false
		dig.queue_free()

	# Jackinthebox deterministic manual detonation kills full-HP Wall-nut & Tall-nut
	var j_res := mgr.try_deploy_zombie("jackinthebox", mgr.grid_manager.grid_to_world(2, 5))
	var jack := j_res.get("zombie") as ZombieBase
	var wnut := mgr.grid_manager.get_cell(2, 3).current_plant as PlantBase
	var tnut := mgr.grid_manager.get_cell(2, 4).current_plant as PlantBase
	if jack != null and wnut != null and tnut != null:
		jack.position = tnut.position
		jack.trait_state["iz_manual_detonate"] = true
		ZombieTraits.process_special_state(jack, 0.05)
		var opened := bool(jack.trait_state.get("opening", false))
		ZombieTraits.process_special_state(jack, 0.70)
		_ok(r, opened and not wnut.is_active and not tnut.is_active, "IZ#4f: 玩偶匣确定性手爆秒杀满血坚果与高坚果")

	# Placement boundaries & cleared-lane lock
	mgr.start_stage(1, custom_board)
	mgr.current_sun = 500
	await r.get_tree().process_frame
	var left_res := mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(3, 2))
	_ok(r, not bool(left_res.get("ok", false)), "IZ#4g: 禁止在白线左侧投放僵尸")
	mgr._eat_brain(3, null)
	_ok(r, not mgr.is_row_locked(3), "IZ#4g: 已吞脑但仍留有向日葵的行允许继续放怪榨阳")
	var sf3 := mgr.grid_manager.get_cell(3, 0).current_plant as PlantBase
	if sf3 != null:
		sf3.die()
	_ok(r, mgr.is_row_locked(3) and not bool(mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(3, 6)).get("ok", false)), "IZ#4g: 已吞脑且无向日葵的行立即锁死禁放")

	# Speed 1x/2x/3x via FactorComposer
	_ok(r, is_equal_approx(mgr.cycle_speed(), 2.0) and is_equal_approx(mgr.cycle_speed(), 3.0) and is_equal_approx(mgr.cycle_speed(), 1.0), "IZ#4h: 倍速经由 FactorComposer 在 1×/2×/3× 间循环")

	# Global safe harvest detection & instant harvest settlement
	var safe_board := {
		"stage": 1,
		"white_line_col": 5,
		"rows": [
			{"id": "s0", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "s1", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "s2", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "s3", "plants": [{"col": 0, "id": "sunflower"}]},
			{"id": "s4", "plants": [{"col": 0, "id": "sunflower"}]},
		],
	}
	mgr.start_stage(1, safe_board)
	mgr.current_sun = 500
	await r.get_tree().process_frame
	_ok(r, not mgr.is_global_safe_harvest(), "IZ#4i: 未每行都有推进僵尸时不触发安全收菜")
	for row_i in range(5):
		mgr.try_deploy_zombie("imp", mgr.grid_manager.grid_to_world(row_i, 5))
	await r.get_tree().process_frame
	_ok(r, mgr.is_global_safe_harvest(), "IZ#4i: 全行无威胁且均有推进僵尸时激活全局安全收菜")
	mgr.instant_harvest_settle()
	_ok(r, mgr.stage_state == IZombieGameManager.StageState.STAGE_CLEAR and IZombieMode.carry_sun == 150, "IZ#4i: 一键收菜结算通关并正确封顶结转 150☀")

	# Bankruptcy defeat check
	mgr.start_stage(1, safe_board)
	mgr.current_sun = 0
	await r.get_tree().process_frame
	mgr._check_bankruptcy(0.20)
	_ok(r, mgr.stage_state == IZombieGameManager.StageState.DEFEAT, "IZ#4j: 0☀ 且无存活僵尸触发破产败北")

	# Clean exit restores global state
	mgr.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	_ok(r, not IZombieMode.is_active() and is_equal_approx(Engine.time_scale, 1.0), "IZ#4k: 退出场景后 IZombieMode 归位且 time_scale=1.0")
