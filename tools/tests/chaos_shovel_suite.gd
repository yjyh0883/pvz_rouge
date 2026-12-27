extends RefCounted
class_name ChaosShovelSuite

## 赌狗大脑（chaos_seed）铲子升级（筹码铲 / 改命金铲）与吐司规则专项回归测试（CHAOS-SHOVEL-1..5）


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


static func _place_chaos_plant(gm: GameManager, pid: String, row: int, col: int, hp_ratio: float = 1.0, orig_cost: int = 100) -> PlantBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = ps.instantiate() as PlantBase
	p.setup(pd, 1, 0, 0)
	p.set_meta("chaos_morphed", true)
	p.set_meta("orig_sun_cost", orig_cost)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	p.current_health = maxf(1.0, p.max_effective_health * hp_ratio)
	return p


static func _spawn_zombie(gm: Node, zid: String, row: int, x: float) -> ZombieBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var ps: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var zb: ZombieBase = ps.instantiate() as ZombieBase
	zb.row = row
	zb.position = Vector2(x, GridManager.GRID_START_Y + float(row) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
	zb.setup(zd)
	gm.add_child(zb)
	return zb


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	ToolUpgradeService.reset_battle_state()
	TacticalItemEffects.reset_wave_counters()
	BuildCombatEngine.reset_wave_counters()
	r.get_node("/root/RunData").call("reset_run")
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n--- [ChaosShovel] 赌狗大脑筹码铲/改命金铲与吐司规则回归 ---")
	await _test_1_workshop_catalog(r)
	await _test_2_toast_rules(r)
	await _test_3_lv2_chip_shovel(r)
	await _test_4_lv3_lucky_golden_shovel(r)
	await _test_5_living_trowel_with_blindbox(r)


static func _test_1_workshop_catalog(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "chaos_seed", ["peashooter", "sunflower"], "day_frontyard", "normal", 9301)
	var c_lv2: Dictionary = ToolUpgradeService.get_next_upgrade("shovel", rd)
	ToolUpgradeService.set_level(rd, "shovel", 2)
	var c_lv3: Dictionary = ToolUpgradeService.get_next_upgrade("shovel", rd)

	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower"], "day_frontyard", "normal", 9301)
	var o_lv2: Dictionary = ToolUpgradeService.get_next_upgrade("shovel", rd)
	ToolUpgradeService.set_level(rd, "shovel", 2)
	var o_lv3: Dictionary = ToolUpgradeService.get_next_upgrade("shovel", rd)

	var ok_all: bool = (
		str(c_lv2.get("name", "")) == "筹码铲" and int(c_lv2.get("cost", 0)) == 55
		and str(c_lv3.get("name", "")) == "改命金铲" and int(c_lv3.get("cost", 0)) == 95
		and str(o_lv2.get("name", "")) == "阳光铲" and str(o_lv3.get("name", "")) == "金阳铲"
	)
	_ok(r, ok_all, "CHAOS-SHOVEL-1: 工坊目录按大脑切换筹码铲/改命金铲 vs 阳光铲/金阳铲",
		"c2=%s(%d) c3=%s(%d) o2=%s o3=%s" % [str(c_lv2.get("name", "")), int(c_lv2.get("cost", 0)), str(c_lv3.get("name", "")), int(c_lv3.get("cost", 0)), str(o_lv2.get("name", "")), str(o_lv3.get("name", ""))])
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _test_2_toast_rules(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "chaos_seed", ["peashooter", "sunflower"], "day_frontyard", "normal", 9302)
	ToolUpgradeService.reset_battle_state()
	TacticalItemEffects.reset_wave_counters()
	BattleClock.reset(1000)
	var gm: GameManager = await _spawn_gm(r)
	var hud: HUD = gm.hud as HUD
	gm.current_sun = 300

	# Lv.1 无活土铲：静默
	_place_chaos_plant(gm, "peashooter", 1, 1, 1.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(1, 1))
	await r.get_tree().process_frame
	var t_lv1_silent: bool = hud._toast_label.text == "" and gm.current_sun == 300 and ChaosShovelHelper.get_chips() == 0

	# Lv.2 受损且存活 <8s：弹「赌定离手」，0 退阳，0 筹码
	ToolUpgradeService.set_level(rd, "shovel", 2)
	_place_chaos_plant(gm, "peashooter", 1, 2, 0.4)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 1))
	await r.get_tree().process_frame
	var t_lv2_locked: bool = hud._toast_label.text == "赌定离手" and gm.current_sun == 300 and ChaosShovelHelper.get_chips() == 0

	# Lv.2 满血：弹「筹码+1 (1/3)」，0 退阳，得 1 筹码
	_place_chaos_plant(gm, "peashooter", 1, 3, 1.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(3, 1))
	await r.get_tree().process_frame
	var t_lv2_chip: bool = hud._toast_label.text == "筹码+1 (1/3)" and gm.current_sun == 300 and ChaosShovelHelper.get_chips() == 1

	# Lv.1 + 活土移栽铲：满血盲盒弹「赌定离手」，0 退阳
	ToolUpgradeService.set_level(rd, "shovel", 1)
	rd.call("add_item", "living_trowel")
	_place_chaos_plant(gm, "peashooter", 1, 4, 1.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(4, 1))
	await r.get_tree().process_frame
	var t_trowel_locked: bool = hud._toast_label.text == "赌定离手" and gm.current_sun == 300

	# relic_no_retreat 生效：静默且不攒筹码
	ToolUpgradeService.set_level(rd, "shovel", 2)
	(rd.get("boss_relics") as Array).append("relic_no_retreat")
	var chips_before_relic: int = ChaosShovelHelper.get_chips()
	_place_chaos_plant(gm, "peashooter", 1, 5, 1.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(5, 1))
	await r.get_tree().process_frame
	var t_relic_silent: bool = hud._toast_label.text == "" and ChaosShovelHelper.get_chips() == chips_before_relic and gm.current_sun == 300

	_ok(r, t_lv1_silent and t_lv2_locked and t_lv2_chip and t_trowel_locked and t_relic_silent,
		"CHAOS-SHOVEL-2: 吐司规则(Lv.1静默/Lv.2不合格赌定离手/合格筹码+1/活土铲赌定离手/禁退圣物静默)",
		"l1=%s l2lock=%s l2chip=%s trow=%s relic=%s" % [str(t_lv1_silent), str(t_lv2_locked), str(t_lv2_chip), str(t_trowel_locked), str(t_relic_silent)])
	await _cleanup_gm(r, gm)


static func _test_3_lv2_chip_shovel(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "chaos_seed", ["peashooter", "sunflower"], "day_frontyard", "normal", 9303)
	ToolUpgradeService.reset_battle_state()
	ToolUpgradeService.set_level(rd, "shovel", 2)
	BattleClock.reset(1000)
	var gm: GameManager = await _spawn_gm(r)
	var hud: HUD = gm.hud as HUD

	# 1) 受损且存活 <8s：0 筹码
	_place_chaos_plant(gm, "peashooter", 2, 1, 0.5)
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(1, 2))
	var c0: int = ChaosShovelHelper.get_chips()

	# 2) 受损但存活 >=8s：+1 筹码并弹「筹码+1」
	_place_chaos_plant(gm, "peashooter", 2, 2, 0.5)
	BattleClock.tick(9.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	var c1: int = ChaosShovelHelper.get_chips()
	var toast_aged: bool = hud._toast_label.text == "筹码+1 (1/3)"

	# 3) 满血再铲 2 株叠满 3 层，第 4 株提示已满
	for col: int in [3, 4]:
		_place_chaos_plant(gm, "peashooter", 2, col, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(col, 2))
	var c3: int = ChaosShovelHelper.get_chips()
	_place_chaos_plant(gm, "peashooter", 2, 5, 1.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(5, 2))
	var toast_cap: bool = hud._toast_label.text == "赌定离手 · 筹码已满(3/3)" and ChaosShovelHelper.get_chips() == 3

	var hud_sum: Dictionary = BrainTraitRuntimeFx.build_hud_summary(gm.brain_runtime)
	var hud_has_chip: bool = str(hud_sum.get("status", "")).contains("筹码 3/3")

	# 4) resolve_morph 消耗筹码，保底原价 (>=100☀)，提升奇迹率 (0.08 + 0.36 = 0.44)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	var cell: Cell = gm.grid_manager.get_cell(2, 2)
	var m_res: Dictionary = RandomPlantMorphService.resolve_morph(gm, "peashooter", cell, {"star": 1}, rng)
	var picked_pd: PlantData = dr.call("get_plant", str(m_res.get("plant_id", ""))) as PlantData
	var picked_cost: int = picked_pd.sun_cost if picked_pd != null else 0
	var consumed_ok: bool = (
		bool(m_res.get("morphed", false))
		and int(m_res.get("chips_used", 0)) == 3
		and ChaosShovelHelper.get_chips() == 0
		and picked_cost >= 100
	)

	# 验证奇迹率确实升高（固定低随机数在 Lv.2 3层 0.44 阈值下触发奇迹）
	for col: int in [1, 2, 3]:
		_place_chaos_plant(gm, "peashooter", 3, col, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(col, 3))
	var miracles: int = 0
	var r_m: RandomNumberGenerator = RandomNumberGenerator.new()
	r_m.seed = 100
	for _i in range(20):
		_place_chaos_plant(gm, "peashooter", 3, 1, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(1, 3))
		_place_chaos_plant(gm, "peashooter", 3, 2, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 3))
		_place_chaos_plant(gm, "peashooter", 3, 3, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(3, 3))
		var mr: Dictionary = RandomPlantMorphService.resolve_morph(gm, "peashooter", cell, {"star": 1}, r_m)
		if bool(mr.get("is_miracle", false)):
			miracles += 1

	_ok(r, c0 == 0 and c1 == 1 and toast_aged and c3 == 3 and toast_cap and hud_has_chip and consumed_ok and miracles >= 4,
		"CHAOS-SHOVEL-3: Lv.2 筹码铲攒层(>=8s或满血)/上限3/保底原价/HUD显示/奇迹率提升",
		"c=%d/%d/%d aged=%s cap=%s hud=%s cons=%s mir=%d/20 cost=%d" % [c0, c1, c3, str(toast_aged), str(toast_cap), str(hud_has_chip), str(consumed_ok), miracles, picked_cost])
	await _cleanup_gm(r, gm)


static func _test_4_lv3_lucky_golden_shovel(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("start_brain_run", "chaos_seed", ["peashooter", "sunflower"], "day_frontyard", "normal", 9304)
	ToolUpgradeService.reset_battle_state()
	ToolUpgradeService.set_level(rd, "shovel", 3)
	BattleClock.reset(1000)
	var gm: GameManager = await _spawn_gm(r)
	var hud: HUD = gm.hud as HUD
	gm.current_sun = 500

	# 1) 3 层筹码在 Lv.3 必 +1 阶
	for col: int in [1, 2, 3]:
		_place_chaos_plant(gm, "peashooter", 1, col, 1.0)
		BattlePlacementHelper.shovel_plant_at(gm, Vector2i(col, 1))
	var cell: Cell = gm.grid_manager.get_cell(1, 1)
	var jump_res: Dictionary = RandomPlantMorphService.resolve_morph(gm, "peashooter", cell, {"star": 1})
	var jump_ok: bool = bool(jump_res.get("morphed", false)) and int(jump_res.get("star", 1)) == 2 and ChaosShovelHelper.get_chips() == 0

	# 2) 满血且存活 >=15s：留 8s 幸运沃土 + 贴图节点 + 联合吐司
	_place_chaos_plant(gm, "peashooter", 2, 2, 1.0)
	BattleClock.tick(16.0)
	hud._toast_label.text = ""
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	await r.get_tree().process_frame
	var lucky_cell: Cell = gm.grid_manager.get_cell(2, 2)
	var has_fx: bool = lucky_cell.get_node_or_null(ChaosShovelHelper.LUCKY_FX_NAME) != null
	var lucky_toast: bool = hud._toast_label.text == "筹码+1 (1/3) · 幸运沃土(8s)"
	var marked_ok: bool = ChaosShovelHelper.has_lucky_cell(Vector2i(2, 2)) and has_fx and lucky_toast

	# 3) 在幸运沃土种植：不打折、消耗沃土、提升费用窗 +25~+75、挂 META_LUCKY_BONUS=+10%
	var sun_before: int = gm.current_sun
	BattlePlacementHelper.try_place_selected_at(gm, Vector2i(2, 2), 0)
	await r.get_tree().process_frame
	var paid: int = sun_before - gm.current_sun
	var placed: PlantBase = gm.grid_manager.get_plant_at(2, 2) as PlantBase
	var tile_consumed: bool = not ChaosShovelHelper.has_lucky_cell(Vector2i(2, 2))
	var bonus_meta: float = float(placed.get_meta(ChaosShovelHelper.META_LUCKY_BONUS, 0.0)) if placed != null else 0.0
	var stat_ok: bool = false
	if placed != null and placed.plant_data != null:
		var ctrl_ps: PackedScene = load("res://scenes/plants/%s.tscn" % placed.plant_data.plant_id) as PackedScene
		var ctrl_p: PlantBase = ctrl_ps.instantiate() as PlantBase
		ctrl_p.setup(dr.call("get_plant", placed.plant_data.plant_id) as PlantData, placed.star_level, placed.cell_terrain, placed.exp_level)
		ctrl_p.set_meta("chaos_morphed", true)
		gm.add_child(ctrl_p)
		var base_atk: float = ctrl_p.get_effective_stat("attack_damage")
		var atk_ok: bool = base_atk <= 0.0 or placed.get_effective_stat("attack_damage") > base_atk * 1.05
		stat_ok = atk_ok and placed.max_effective_health > ctrl_p.max_effective_health * 1.05
		ctrl_p.queue_free()

	# 4) 验证费用窗 +25~+75（先清空筹码避免保底逻辑混扰，仅测试 lucky_tile）
	ChaosShovelHelper.reset_battle_state()
	ChaosShovelHelper.mark_lucky_cell(Vector2i(3, 2), gm.grid_manager)
	var lc3: Cell = gm.grid_manager.get_cell(2, 3)
	var m_lucky: Dictionary = RandomPlantMorphService.resolve_morph(gm, "peashooter", lc3, {"star": 1})
	var ml_pd: PlantData = dr.call("get_plant", str(m_lucky.get("plant_id", ""))) as PlantData
	var eff_ml_cost: int = 0
	if ml_pd != null:
		eff_ml_cost = maxi(25, ml_pd.sun_cost)
		if ml_pd.upgrade_from != "":
			var b_pd: PlantData = dr.call("get_plant", ml_pd.upgrade_from) as PlantData
			if b_pd != null:
				eff_ml_cost += maxi(0, b_pd.sun_cost)
	var cost_win_ok: bool = ml_pd != null and eff_ml_cost >= 125 and bool(m_lucky.get("lucky_tile", false)) and is_equal_approx(float(m_lucky.get("extra_buff_pct", 0.0)), 0.10)

	_ok(r, jump_ok and marked_ok and paid == 100 and tile_consumed and is_equal_approx(bonus_meta, 0.10) and stat_ok and cost_win_ok,
		"CHAOS-SHOVEL-4: Lv.3 改命金铲满3层必+1阶/满血>=15s留8s幸运沃土/不减阳/增伤血+10%/费用窗上移",
		"jump=%s mark=%s(fx=%s) paid=%d cons=%s meta=%.2f stat=%s win=%s" % [str(jump_ok), str(marked_ok), str(has_fx), paid, str(tile_consumed), bonus_meta, str(stat_ok), str(cost_win_ok)])
	await _cleanup_gm(r, gm)


static func _test_5_living_trowel_with_blindbox(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "chaos_seed", ["peashooter", "sunflower"], "day_frontyard", "normal", 9305)
	rd.call("add_item", "living_trowel")
	ToolUpgradeService.reset_battle_state()
	TacticalItemEffects.reset_wave_counters()
	BattleClock.reset(1000)
	var gm: GameManager = await _spawn_gm(r)
	gm.current_sun = 300

	var p_chaos: PlantBase = _place_chaos_plant(gm, "peashooter", 2, 2, 1.0)
	var refund_ratio: float = TacticalItemEffects.get_shovel_refund_ratio(p_chaos, rd)
	var marked_ok: bool = TacticalItemEffects.on_plant_shoveled(gm, p_chaos, Vector2i(2, 2), rd)
	var fertile_ok: bool = TacticalItemEffects.has_fertile_mark(Vector2i(2, 2))
	var z: ZombieBase = _spawn_zombie(gm, "basic", 2, gm.grid_manager.grid_to_world(2, 3).x)
	var hits: int = TacticalItemEffects.on_plant_placed(gm, null, null, Vector2i(2, 2), rd)
	var stunned_ok: bool = hits >= 1 and z.is_stunned

	# 实际走一遍铲除入口确认仍 0 退阳
	var sun0: int = gm.current_sun
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 2))
	var zero_sun_ok: bool = gm.current_sun == sun0

	_ok(r, is_equal_approx(refund_ratio, 0.0) and marked_ok and fertile_ok and stunned_ok and zero_sun_ok,
		"CHAOS-SHOVEL-5: 活土移栽铲对盲盒保持0%退阳，但可留沃土并触发落根震地",
		"rr=%.2f mk=%s ft=%s h=%d st=%s sun=%s" % [refund_ratio, str(marked_ok), str(fertile_ok), hits, str(stunned_ok), str(zero_sun_ok)])
	await _cleanup_gm(r, gm)
