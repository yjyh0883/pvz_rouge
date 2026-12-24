extends RefCounted

## V2 地形与天气适应饰品专项自动化验收（EA-1..EA-6）

const NEW_IDS: Array[String] = [
	"folding_planter",
	"root_brace_belt",
	"storm_canopy",
	"seasonal_graft_needle",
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


static func _spawn_plant(gm: Node, pid: String, row: int, col: int) -> PlantBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = ps.instantiate() as PlantBase
	var cell: Cell = gm.grid_manager.get_cell(row, col)
	p.setup(pd, 1, cell.terrain_type if cell != null else 0, 0)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	return p


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- EA. V2 地形与天气适应饰品 (4件) ----------")
	await _test_ea1_resources(r)
	await _test_ea2_folding_planter(r)
	await _test_ea3_root_brace_belt(r)
	await _test_ea4_storm_canopy_and_cap(r)
	await _test_ea5_seasonal_graft_needle(r)
	await _test_ea6_ui_smoke(r)


static func _test_ea1_resources(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var ok_all := true
	var detail := ""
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
		if PowerCurseItemEffects.is_pool_excluded(it) or not PostBattleLootHelper.is_unique_item(iid):
			ok_all = false; detail += "pool/uniq:%s " % iid
	var ctr_ok := (
		("folding_planter" in WeatherTrinketHelper.get_counter_item_ids("pool"))
		and ("root_brace_belt" in WeatherTrinketHelper.get_counter_item_ids("roof"))
		and ("storm_canopy" in WeatherTrinketHelper.get_counter_item_ids("rain"))
		and ("storm_canopy" in WeatherTrinketHelper.get_counter_item_ids("heat"))
		and ("seasonal_graft_needle" in WeatherTrinketHelper.get_counter_item_ids("ice"))
	)
	_ok(r, ok_all and ctr_ok, "EA-1: 4件V2饰品资源/2标签/128x128图标/唯一性/路线对策池合法", detail + " ctr=%s" % str(ctr_ok))
	await r.get_tree().process_frame


static func _test_ea2_folding_planter(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "flower_pot"], "day_frontyard", "normal", 9201)
	rd.call("add_item", "folding_planter")
	rd.call("add_item", "lotus_cradle")
	rd.call("add_item", "root_brace_belt")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)
	gm.grid_manager.apply_battle_map(load("res://resources/maps/pool_canal_5row.tres") as BattleMapData, {})
	gm.current_sun = 200
	var std_hp := StatPipeline.get_plant_stat(DataRegistry.get_plant("lily_pad"), "max_health", 1, TerrainRule.TerrainType.WATER, 0)
	var r1 := EnvAdaptItemEffects.try_deploy_temp_carrier(gm, Vector2i(2, 2), rd)
	var r2 := EnvAdaptItemEffects.try_deploy_temp_carrier(gm, Vector2i(2, 0), rd)
	var r3 := EnvAdaptItemEffects.try_deploy_temp_carrier(gm, Vector2i(3, 0), rd)
	var r4 := EnvAdaptItemEffects.try_deploy_temp_carrier(gm, Vector2i(4, 0), rd)
	var temp_lily := r1.get("plant", null) as PlantBase
	var temp_pot := r2.get("plant", null) as PlantBase
	var deploy_ok := (
		bool(r1.get("ok", false)) and str(r1.get("carrier_id", "")) == "lily_pad"
		and bool(r2.get("ok", false)) and str(r2.get("carrier_id", "")) == "flower_pot"
		and bool(r3.get("ok", false)) and (not bool(r4.get("ok", false)))
		and gm.current_sun == 125
		and temp_lily != null and is_equal_approx(temp_lily.max_effective_health, std_hp * 0.75)
		and temp_pot != null and EnvAdaptItemEffects.is_temp_carrier(temp_pot)
	)
	var excl_ok := (
		TravelBoardSnapshot.capture(gm.grid_manager).is_empty()
		and CellSlotHelper.get_upgrade_target(gm.grid_manager.get_cell(2, 2), "lily_pad") == null
	)
	# 临时载体不触发浮翠莲座返阳 / 根系加固带返阳或护盾
	var sun_pre_dlc := gm.current_sun
	DlcItemEffects.on_plant_placed(gm, temp_lily, temp_lily.plant_data, gm.grid_manager.get_cell(2, 2))
	var pea_on_temp := _spawn_plant(gm, "peashooter", 2, 2)
	EnvAdaptItemEffects.on_plant_placed(gm, pea_on_temp, pea_on_temp.plant_data, gm.grid_manager.get_cell(2, 2), rd)
	var no_bonus_ok := (
		gm.current_sun == sun_pre_dlc
		and EnvAdaptItemEffects.wave_brace_refunds == 0
		and not bool(pea_on_temp.get_meta("_root_brace_shield_granted", false))
	)
	# 临时浮筏被毁 -> 上方陆生植物随之死亡
	temp_lily.die()
	var destroy_kills_top := not pea_on_temp.is_active
	# 铲除临时花盆不返阳、不恢复次数
	var sun_pre_sh := gm.current_sun
	BattlePlacementHelper.shovel_plant_at(gm, Vector2i(2, 0))
	var shovel_ok := gm.current_sun == sun_pre_sh and EnvAdaptItemEffects.get_planter_remaining(rd) == 0

	_ok(r, deploy_ok and excl_ok and no_bonus_ok and destroy_kills_top and shovel_ok,
		"EA-2: 折叠栽培篮3次/25☀/75%血/水陆分流/禁快照继承/不触返阳护盾/毁筏连坐/铲除0返",
		"dep=%s ex=%s nb=%s dk=%s sh=%s" % [str(deploy_ok), str(excl_ok), str(no_bonus_ok), str(destroy_kills_top), str(shovel_ok)])
	await _cleanup_gm(r, gm)


static func _test_ea3_root_brace_belt(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "flower_pot"], "day_frontyard", "normal", 9202)
	rd.call("add_item", "root_brace_belt")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)
	gm.current_sun = 100
	var p1 := _spawn_plant(gm, "flower_pot", 1, 1)
	var p2 := _spawn_plant(gm, "flower_pot", 1, 2)
	var p3 := _spawn_plant(gm, "flower_pot", 1, 3)
	EnvAdaptItemEffects.on_plant_placed(gm, p1, p1.plant_data, gm.grid_manager.get_cell(1, 1), rd)
	EnvAdaptItemEffects.on_plant_placed(gm, p2, p2.plant_data, gm.grid_manager.get_cell(1, 2), rd)
	EnvAdaptItemEffects.on_plant_placed(gm, p3, p3.plant_data, gm.grid_manager.get_cell(1, 3), rd)
	var refund_ok := gm.current_sun == 130 and EnvAdaptItemEffects.wave_brace_refunds == 2

	var pea := _spawn_plant(gm, "peashooter", 1, 1)
	EnvAdaptItemEffects.on_plant_placed(gm, pea, pea.plant_data, gm.grid_manager.get_cell(1, 1), rd)
	var hp0 := pea.current_health
	var sh0 := float(pea.get_meta("_root_brace_shield", 0.0))
	pea.take_damage(50.0, null)
	EnvAdaptItemEffects.on_plant_placed(gm, pea, pea.plant_data, gm.grid_manager.get_cell(1, 1), rd)
	var sh_mid := float(pea.get_meta("_root_brace_shield", 0.0))
	pea.take_damage(200.0, null)
	var shield_ok := is_equal_approx(sh0, 180.0) and is_equal_approx(sh_mid, 130.0) and is_equal_approx(hp0 - pea.current_health, 70.0)

	var eco_on := EnvAdaptItemEffects.resolve_eco_damage(pea, 100.0, "heat", rd)
	p1.die()
	pea.set("carrier_id", "")
	var eco_off := EnvAdaptItemEffects.resolve_eco_damage(pea, 100.0, "heat", rd)
	var eco_ok := is_equal_approx(eco_on, 65.0) and is_equal_approx(eco_off, 100.0)

	_ok(r, refund_ok and shield_ok and eco_ok,
		"EA-3: 根系加固带前2次返15☀/180护盾不重复刷/载体存活环境伤-35%",
		"ref=%s(%d) sh=%s(%.0f->%.0f,d=%.0f) eco=%s(%.1f/%.1f)" % [str(refund_ok), gm.current_sun, str(shield_ok), sh0, sh_mid, hp0 - pea.current_health, str(eco_ok), eco_on, eco_off])
	await _cleanup_gm(r, gm)


static func _test_ea4_storm_canopy_and_cap(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "flower_pot"], "day_frontyard", "normal", 9203)
	rd.call("add_item", "storm_canopy")
	rd.call("add_item", "root_brace_belt")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var pot := _spawn_plant(gm, "flower_pot", 0, 1)
	var p1 := _spawn_plant(gm, "peashooter", 0, 1)
	p1.current_health = p1.max_effective_health * 0.5
	var dmg1 := EnvAdaptItemEffects.resolve_eco_damage(p1, 100.0, "electric", rd)
	var healed_ok := p1.current_health > p1.max_effective_health * 0.60
	var p2 := _spawn_plant(gm, "peashooter", 0, 2)
	var dmg2_dot := EnvAdaptItemEffects.resolve_eco_damage(p2, 20.0, "heat", rd)
	var pen_cold := EnvAdaptItemEffects.adjust_penalty_mult(p2, 0.80, "cold")
	var pen_heat := EnvAdaptItemEffects.adjust_penalty_mult(p2, 0.88, "heat")

	var p3 := _spawn_plant(gm, "peashooter", 0, 3)
	var p4 := _spawn_plant(gm, "peashooter", 0, 4)
	var p5 := _spawn_plant(gm, "peashooter", 0, 5)
	EnvAdaptItemEffects.resolve_eco_damage(p3, 10.0, "electric", rd)
	EnvAdaptItemEffects.resolve_eco_damage(p4, 10.0, "electric", rd)
	var dmg5 := EnvAdaptItemEffects.resolve_eco_damage(p5, 100.0, "electric", rd)
	var cap4_ok := EnvAdaptItemEffects.is_canopy_active(p4) and not EnvAdaptItemEffects.is_canopy_active(p5) and is_equal_approx(dmg5, 70.0)

	# 16s 后过期，且 storm_canopy(30%) + root_brace_belt(35%) 乘法叠减封顶 45% (=> 0.55x)
	BattleClock.tick(16.0)
	EnvAdaptItemEffects.tick_plant(p1)
	var expired_ok := not EnvAdaptItemEffects.is_canopy_active(p1) and not p1.has_meta("_storm_canopy_until_ms")
	var capped_dmg := EnvAdaptItemEffects.resolve_eco_damage(p1, 100.0, "electric", rd)
	var cap45_ok := is_equal_approx(capped_dmg, 55.0)

	_ok(r,
		is_equal_approx(dmg1, 55.0) and healed_ok and is_zero_approx(dmg2_dot)
		and is_equal_approx(pen_cold, 0.88) and is_equal_approx(pen_heat, 0.928)
		and cap4_ok and expired_ok and cap45_ok and pot != null,
		"EA-4: 气象护棚30%减伤/4株15s回血免DOT/冷热罚-40%/叠加封顶45%/到期清理",
		"d1=%.1f d2=%.1f pc=%.2f ph=%.3f cap4=%s exp=%s dcap=%.1f" % [dmg1, dmg2_dot, pen_cold, pen_heat, str(cap4_ok), str(expired_ok), capped_dmg])
	await _cleanup_gm(r, gm)


static func _test_ea5_seasonal_graft_needle(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "flower_pot", "cherry_bomb", "imitater", "torchwood"], "day_frontyard", "normal", 9204)
	rd.call("add_item", "seasonal_graft_needle")
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)

	var elig := EnvAdaptItemEffects.get_eligible_graft_ids(rd)
	var elig_ok := ("peashooter" in elig) and ("sunflower" in elig) and not ("flower_pot" in elig) and not ("cherry_bomb" in elig) and not ("imitater" in elig)
	RunModifierHelper.set_mod(rd, EnvAdaptItemEffects.GRAFT_MOD_KEY, "peashooter")
	var cyc := EnvAdaptItemEffects.cycle_graft_target(rd)
	var cycle_ok := cyc == "sunflower" and str(RunModifierHelper.get_mods(rd).get(EnvAdaptItemEffects.GRAFT_MOD_KEY, "")) == "sunflower"
	RunModifierHelper.set_mod(rd, EnvAdaptItemEffects.GRAFT_MOD_KEY, "peashooter")

	gm.environment_controller.force_transition_to("clear", "none", true)
	gm.set_meta("active_terrain_preset", "standard")
	var peas: Array[PlantBase] = []
	for col in [1, 2, 3, 4, 5]:
		var px := _spawn_plant(gm, "peashooter", 0, col)
		EnvAdaptItemEffects.on_plant_placed(gm, px, px.plant_data, gm.grid_manager.get_cell(0, col), rd)
		peas.append(px)
	var tag_ok := EnvAdaptItemEffects.is_grafted_plant(peas[0]) and EnvAdaptItemEffects.is_grafted_plant(peas[3]) and not EnvAdaptItemEffects.is_grafted_plant(peas[4])
	var clear_dmg := EnvAdaptItemEffects.get_plant_stat_mult(peas[0], "attack_damage")

	gm.environment_controller.force_transition_to("snow", "none", true)
	var adv_dmg := EnvAdaptItemEffects.get_plant_stat_mult(peas[0], "attack_damage")
	var adv_cd := EnvAdaptItemEffects.get_plant_stat_mult(peas[0], "attack_cooldown")
	var cold_m := EnvAdaptItemEffects.adjust_cold_speed_mult(peas[0], 0.80)
	var fb_delay := EnvAdaptItemEffects.get_frostbite_delay(peas[0])
	var adv_ok := (
		is_equal_approx(clear_dmg, 1.0)
		and is_equal_approx(adv_dmg, 1.15)
		and is_equal_approx(adv_cd, 1.0 / 1.10)
		and is_equal_approx(cold_m, 0.89)
		and is_equal_approx(fb_delay, 24.0)
	)

	# 验证通过 BattlePlacementHelper 首次在正常载体上种下嫁接主核 -> +50☀ 且卡片冷却减半
	BuildCombatEngine.reset_wave_counters()
	gm.set("current_sun", 200)
	var _pot := _spawn_plant(gm, "flower_pot", 2, 2)
	var pea_slot := -1
	var bdeck := rd.call("get_battle_deck") as Array
	for i in range(bdeck.size()):
		if str((bdeck[i] as Dictionary).get("plant_id", "")) == "peashooter":
			pea_slot = i; break
	var expected_full_cd := StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "cooldown_time", 1, TerrainRule.TerrainType.GRASS, 0)
	BattlePlacementHelper.try_place_selected_at(gm, Vector2i(2, 2), pea_slot)
	var placed_cd: float = float((gm.hud.get("plant_cards") as Array)[pea_slot].get("cooldown_remaining"))
	var anchor_ok: bool = (pea_slot >= 0) and gm.current_sun == 150 and placed_cd <= expected_full_cd * 0.55 and EnvAdaptItemEffects.wave_graft_anchor_used

	_ok(r, elig_ok and cycle_ok and tag_ok and adv_ok and anchor_ok,
		"EA-5: 四季嫁接针过滤/记忆切换/4株限额/逆境+15%伤+10%速+45%减罚+24s延缓/定植+50☀半冷",
		"el=%s cy=%s tg=%s adv=%s(%.2f/%.2f/%.2f/%.0f) anc=%s(sun=%d,cd=%.2f/%.2f)" % [str(elig_ok), str(cycle_ok), str(tag_ok), str(adv_ok), clear_dmg, adv_dmg, cold_m, fb_delay, str(anchor_ok), gm.current_sun, placed_cd, expected_full_cd])
	await _cleanup_gm(r, gm)


static func _test_ea6_ui_smoke(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9205)
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)
	var zb: ZenToolHudBar = gm.hud.get("zen_bar") as ZenToolHudBar
	var hidden_before := zb != null and not bool((zb.get("_slots")["planter"]["btn"] as Button).visible)
	rd.call("add_item", "folding_planter")
	rd.call("add_item", "seasonal_graft_needle")
	zb.call("_sync_visibility")
	var shown_after := zb != null and bool((zb.get("_slots")["planter"]["btn"] as Button).visible) and zb.visible

	var ov := SeedChooserOverlay.open_for_node(r, null, Callable(), true)
	await r.get_tree().process_frame
	var gbtn := ov.find_child("GraftPickBtn", true, false) as Button
	var before_t := EnvAdaptItemEffects.get_graft_target_id(rd)
	var btn_ok := gbtn != null and gbtn.visible
	if gbtn != null:
		gbtn.emit_signal("pressed")
	var after_t := EnvAdaptItemEffects.get_graft_target_id(rd)
	ov.queue_free()
	await r.get_tree().process_frame
	_ok(r, hidden_before and shown_after and btn_ok and before_t != after_t,
		"EA-6: ZenToolHudBar折叠栽培篮显隐切换与SeedChooserOverlay嫁接切换按钮正常",
		"hid=%s sh=%s btn=%s %s->%s" % [str(hidden_before), str(shown_after), str(btn_ok), before_t, after_t])
	await _cleanup_gm(r, gm)
