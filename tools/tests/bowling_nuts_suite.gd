extends RefCounted
class_name BowlingNutsSuite

## 爆炸坚果与巨大坚果：重构后的资源/素材/卡面/音效、亡语炎爆、双格泰坦堡垒与保龄球滚冲回归测试


static func run(r: Node) -> void:
	print("\n--- [BowlingNuts] 爆炸坚果与巨大坚果 ---")
	var dr := r.get_node("/root/DataRegistry")
	var pd_exp := dr.call("get_plant", "explode_o_nut") as PlantData
	var pd_gnt := dr.call("get_plant", "giant_wallnut") as PlantData

	# 1. 资源、场景、家族、阶数与双格占格
	var meta_ok := (
		pd_exp != null and pd_gnt != null
		and pd_exp.plant_type == "bomber" and pd_exp.sun_cost == 75 and pd_exp.max_health >= 350.0 and pd_exp.explosion_damage >= 800.0
		and pd_gnt.plant_type == "defender" and pd_gnt.sun_cost == 200 and pd_gnt.max_health >= 2800.0
		and pd_gnt.footprint == Vector2i(2, 1)
		and ResourceLoader.exists("res://scenes/plants/explode_o_nut.tscn")
		and ResourceLoader.exists("res://scenes/plants/giant_wallnut.tscn")
		and PlantFamilyService.get_family_id(pd_exp) == "blast"
		and PlantFamilyService.get_family_id(pd_gnt) == "fort"
		and not PlantGrowthService.get_tier_trait("explode_o_nut", 3).is_empty()
		and not PlantGrowthService.get_tier_trait("giant_wallnut", 4).is_empty()
		and ("explode_o_nut" in ConveyorPoolHelper.ASH_IDS)
	)
	_ok(r, meta_ok, "BN-1: explode_o_nut / giant_wallnut 新数值、双格footprint、家族与阶数特性齐全")

	# 2. 电脑版卡面、保龄球横版双态卡面、4 组动画帧与保龄球音效
	var c_exp := VisualAssets.get_texture("res://assets/cards/card_explode_o_nut.png")
	var c_gnt := VisualAssets.get_texture("res://assets/cards/card_giant_wallnut.png")
	var bc_exp := VisualAssets.get_texture("res://assets/cards/bowling/card_explode_o_nut_bowling.png")
	var bc_gnt := VisualAssets.get_texture("res://assets/cards/bowling/card_giant_wallnut_bowling.png")
	var sf_exp := VisualAssets.get_plant_frames("explode_o_nut")
	var sf_gnt := VisualAssets.get_plant_frames("giant_wallnut")
	var anim_ok := (
		sf_exp != null and sf_gnt != null
		and sf_exp.get_frame_count("idle") == 16 and sf_exp.get_frame_count("cracked1") == 11
		and sf_exp.get_frame_count("cracked2") == 15 and sf_exp.get_frame_count("roll") == 8
		and sf_gnt.get_frame_count("idle") == 16 and sf_gnt.get_frame_count("cracked1") == 11
		and sf_gnt.get_frame_count("cracked2") == 15 and sf_gnt.get_frame_count("roll") == 8
	)
	var card_ok := (
		c_exp != null and c_exp.get_size() == Vector2(100, 140)
		and c_gnt != null and c_gnt.get_size() == Vector2(100, 140)
		and bc_exp != null and bc_exp.get_size() == Vector2(100, 120)
		and bc_gnt != null and bc_gnt.get_size() == Vector2(100, 120)
		and VisualAssets.get_plant_portrait("explode_o_nut") != null
		and VisualAssets.get_plant_portrait("giant_wallnut") != null
	)
	var sfx_ok := (
		ResourceLoader.exists("res://assets/audio/sfx/bowling.ogg")
		and ResourceLoader.exists("res://assets/audio/sfx/bowling_impact_1.ogg")
		and ResourceLoader.exists("res://assets/audio/sfx/bowling_impact_2.ogg")
		and ResourceLoader.exists("res://assets/audio/sfx/explosion.ogg")
	)
	_ok(r, card_ok and anim_ok and sfx_ok, "BN-2: 卡面、保龄球双态卡面、4 组序列帧与 4 份音效全部就绪",
		"card=%s anim=%s sfx=%s" % [str(card_ok), str(anim_ok), str(sfx_ok)])

	# 3. 常规战重构行为验证
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	var gm := await r.call("_spawn_game") as GameManager
	if gm != null:
		gm.lives = 99
		var z_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
		var exp_ps := load("res://scenes/plants/explode_o_nut.tscn") as PackedScene
		var gnt_ps := load("res://scenes/plants/giant_wallnut.tscn") as PackedScene
		var grid := gm.grid_manager
		var row_y := GridManager.GRID_START_Y + 2.0 * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
		var col1_x := GridManager.GRID_START_X + 1.0 * GridManager.CELL_SIZE.x + GridManager.CELL_SIZE.x * 0.5

		# 3a. 常规爆炸坚果：前方有敌不自动滚冲，半血不爆，阵亡才触发 3x3 炎爆
		var z1 := z_ps.instantiate() as ZombieBase
		z1.setup(dr.call("get_zombie", "cone"))
		z1.position = Vector2(col1_x + 40.0, row_y)
		z1.row = 2
		gm.add_child(z1)
		var exp_p := exp_ps.instantiate() as ExplodeONut
		exp_p.setup(pd_exp, 1, 0, 0)
		grid.place_plant(exp_p, 2, 1)
		gm.add_child(exp_p)
		for _i in range(20):
			await r.get_tree().process_frame
		var stays_put := is_instance_valid(exp_p) and (not exp_p.is_rolling) and (not exp_p.has_detonated)
		exp_p.take_damage(exp_p.max_effective_health * 0.55)
		var half_hp_alive := is_instance_valid(exp_p) and (not exp_p.has_detonated) and exp_p.is_active
		exp_p.take_damage(exp_p.max_effective_health * 0.90)
		var death_detonated := exp_p.has_detonated
		await r.get_tree().process_frame
		var z1_killed := not is_instance_valid(z1) or not z1.is_active
		var cell_freed := grid.get_cell(2, 1).current_plant == null
		_ok(r, stays_put and half_hp_alive and death_detonated and z1_killed and cell_freed,
			"BN-3: 常规爆炸坚果不自动滚、半血不爆、阵亡触发炎爆并释放格子",
			"stay=%s half=%s det=%s kill=%s free=%s" % [str(stays_put), str(half_hp_alive), str(death_detonated), str(z1_killed), str(cell_freed)])

		# 3b. 保龄球模式爆炸坚果：显式 start_rolling 后首撞炎爆
		var z_b := z_ps.instantiate() as ZombieBase
		z_b.setup(dr.call("get_zombie", "cone"))
		z_b.position = Vector2(col1_x + 120.0, GridManager.GRID_START_Y + 57.0)
		z_b.row = 0
		gm.add_child(z_b)
		var exp_roll := exp_ps.instantiate() as ExplodeONut
		exp_roll.set_meta("bowling_mode", true)
		exp_roll.setup(pd_exp, 1, 0, 0)
		exp_roll.grid_pos = Vector2i(1, 0)
		exp_roll.position = Vector2(col1_x, GridManager.GRID_START_Y + 57.0)
		gm.add_child(exp_roll)
		exp_roll.start_rolling()
		var zb_killed := false
		for _i in range(120):
			await r.get_tree().process_frame
			if not is_instance_valid(z_b) or not z_b.is_active:
				zb_killed = true
				break
		_ok(r, zb_killed, "BN-4: 保龄球模式爆炸坚果显式 start_rolling 后首撞爆破")

		# 4. 巨大坚果：双格占用、拦截撑杆跳、单次限伤、血线触发原地震荡（不滚走）
		var gnt_p := gnt_ps.instantiate() as GiantWallNut
		gnt_p.setup(pd_gnt, 4, 0, 0)
		var placed := grid.place_plant(gnt_p, 3, 1)
		gm.add_child(gnt_p)
		var r3_y := GridManager.GRID_START_Y + 3.0 * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5
		var dual_ok := placed and grid.get_cell(3, 1).current_plant == gnt_p and grid.get_cell(3, 2).current_plant == gnt_p

		var pv := z_ps.instantiate() as ZombieBase
		pv.setup(dr.call("get_zombie", "polevault"))
		pv.position = Vector2(col1_x + 140.0, r3_y)
		pv.row = 3
		gm.add_child(pv)
		pv.set_process(false)
		await r.get_tree().process_frame
		var vault_res: Variant = ZombieSpecialTraits.on_before_bite(pv, gnt_p)
		var vault_blocked := pv.zombie_data != null and (vault_res is bool) and bool(vault_res) and bool(pv.trait_state.get("vaulted", false)) and float(pv.trait_state.get("vault_bonk_t", 0.0)) > 0.0
		pv.queue_free()

		var z_a := z_ps.instantiate() as ZombieBase
		z_a.setup(dr.call("get_zombie", "bucket"))
		z_a.position = Vector2(gnt_p.position.x + 80.0, r3_y)
		z_a.row = 3
		gm.add_child(z_a)
		await r.get_tree().process_frame
		var hp_a0 := z_a.current_health + z_a.current_armor_health
		gnt_p.take_damage(9999.0)
		var not_rolling := not gnt_p.is_rolling
		var capped_alive := gnt_p.is_active and gnt_p.current_health >= gnt_p.max_effective_health * 0.78
		gnt_p.take_damage(9999.0)
		var hp_a1 := (z_a.current_health + z_a.current_armor_health) if is_instance_valid(z_a) else 0.0
		await r.get_tree().process_frame
		_ok(r, dual_ok and vault_blocked and not_rolling and capped_alive and hp_a1 < hp_a0,
			"BN-5: 巨大坚果双格占格、拦截撑杆跳、单次限伤防秒杀且血线触发原地震荡",
			"dual=%s blk=%s stay=%s cap=%s dA=%.0f" % [str(dual_ok), str(vault_blocked), str(not_rolling), str(capped_alive), hp_a0 - hp_a1])
		await r.call("_free_game", gm)

	RunData.reset_run()


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
