extends RefCounted
class_name SecretSeedsSuite

## 6+1 彩蛋种子系统自动化回归套件（SS-1 ~ SS-12）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _make_sb(r: Node) -> Dictionary:
	var h := Node2D.new()
	h.name = "SecretSeedSandbox"
	r.add_child(h)
	var g := GridManager.new()
	h.add_child(g)
	await r.get_tree().process_frame
	return {"holder": h, "grid": g}


static func _clean_sb(r: Node, sb: Dictionary) -> void:
	var h := sb.get("holder") as Node
	if h != null and is_instance_valid(h):
		h.queue_free()
	var rd := r.get_node("/root/RunData")
	rd.call("reset_run")
	SecretSeedMetaService.test_unlock_all = false
	SecretSeedPainful.reset_wave_counters()
	SecretSeedWaterworld.reset_wave_counters()
	SecretSeedBowling.reset_wave_counters()
	await r.get_tree().process_frame


static func _spawn_p(h: Node, pid: String, row: int, col: int, g: GridManager) -> PlantBase:
	var dr := h.get_node("/root/DataRegistry")
	var pd := dr.call("get_plant", pid) as PlantData
	var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := sc.instantiate() as PlantBase
	p.grid_pos = Vector2i(col, row)
	p.position = g.grid_to_world(row, col)
	p.setup(pd, 1, g.get_terrain_at(row, col), 0)
	h.add_child(p)
	g.place_plant(p, row, col)
	return p


static func _spawn_z(h: Node, zid: String, row: int, pos_x: float) -> ZombieBase:
	var dr := h.get_node("/root/DataRegistry")
	var zd := dr.call("get_zombie", zid) as ZombieData
	var sc := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := sc.instantiate() as ZombieBase
	z.row = row
	z.position = Vector2(pos_x, GridManager.GRID_START_Y + (row + 0.5) * GridManager.CELL_SIZE.y)
	z.setup(zd)
	h.add_child(z)
	return z


static func _start_secret(rd: Node, sid: String, fixed_seed: int = 709) -> Dictionary:
	var parsed := SecretSeedCatalog.parse_input("%s:%d" % [str(SecretSeedCatalog.get_def(sid)["canon"]), fixed_seed], 0, true)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", int(parsed["map_seed"]))
	SecretSeedService.apply_run_start(rd, parsed)
	return parsed


static func run(r: Node) -> void:
	print("\n---------- 6+1 彩蛋种子系统回归 (SS-1 ~ SS-12) ----------")
	await _ss1_catalog_and_parse(r)
	await _ss2_isolation(r)
	await _ss3_painful(r)
	await _ss4_party(r)
	await _ss5_blood_moon(r)
	await _ss6_mirror(r)
	await _ss7_waterworld(r)
	await _ss8_bowling(r)
	await _ss9_upgrades(r)
	await _ss10_dave_chaos(r)
	await _ss11_ui_smoke(r)
	await _ss12_save_roundtrip(r)
	await _ss13_p0_visuals(r)


static func _ss1_catalog_and_parse(r: Node) -> void:
	var p1 := SecretSeedCatalog.parse_input("paInFuL")
	var p2 := SecretSeedCatalog.parse_input("吸血鬼")
	var p3 := SecretSeedCatalog.parse_input("DRACULA:709")
	var p4 := SecretSeedCatalog.parse_input("WATERWORLD：123")
	var p5 := SecretSeedCatalog.parse_input("05052009")
	var p6 := SecretSeedCatalog.parse_input("SEED:05052009")
	var p7 := SecretSeedCatalog.parse_input("DAVECHAOS", 0, false)
	var pairs := SecretSeedCatalog.get_chaos_compat_pairs()
	var no_conflict := true
	for pv in pairs:
		var a := str((pv as Array)[0]); var b := str((pv as Array)[1])
		if (a == "waterworld" and b == "bowling_nuts") or (a == "bowling_nuts" and b == "waterworld"):
			no_conflict = false
	var no_ext := true
	for sid: String in SecretSeedCatalog.ALL_IDS:
		var blob := str(SecretSeedCatalog.get_def(sid))
		if ("泰拉瑞亚" in blob) or ("饥荒" in blob) or ("getfixedboi" in blob.to_lower()):
			no_ext = false
	var ok := bool(p1["is_secret"]) and str(p1["secret_id"]) == "painful" and not bool(p1["fixed_map"]) \
		and bool(p2["is_secret"]) and str(p2["secret_id"]) == "blood_moon" \
		and bool(p3["is_secret"]) and bool(p3["fixed_map"]) and int(p3["map_seed"]) == 709 \
		and bool(p4["is_secret"]) and str(p4["secret_id"]) == "waterworld" and int(p4["map_seed"]) == 123 \
		and bool(p5["is_secret"]) and str(p5["secret_id"]) == "party_time" \
		and not bool(p6["is_secret"]) and int(p6["map_seed"]) == 5052009 \
		and bool(p7["locked"]) and pairs.size() == 14 and no_conflict and no_ext
	_ok(r, ok, "SS-1: 复合种子解析/别名/全角冒号/SEED强转/互斥表/零外部名称", "pairs=%d no_conflict=%s no_ext=%s" % [pairs.size(), str(no_conflict), str(no_ext)])
	await r.get_tree().process_frame


static func _ss2_isolation(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	var clears0 := SaveService.get_total_clears()
	var stamps0 := MetaProgressionService.get_total_stamp_count()
	var asc0 := MetaProgressionService.get_unlocked_ascension()
	var ach0 := MetaProgressionService.get_unlocked_achievements().size()
	_start_secret(rd, "party_time", 888)
	rd.set("difficulty_id", "nightmare")
	SaveService.record_run(true)
	var ach_new := MetaProgressionService.record_run_end(true, rd)
	var prev_hist_en := RunHistoryService.enabled
	RunHistoryService.enabled = true
	var rec := RunHistoryService.record_from_run_data(rd, true)
	RunHistoryService.enabled = prev_hist_en
	var ok := SaveService.get_total_clears() == clears0 \
		and MetaProgressionService.get_total_stamp_count() == stamps0 \
		and MetaProgressionService.get_unlocked_ascension() == asc0 \
		and MetaProgressionService.get_unlocked_achievements().size() == ach0 \
		and ach_new.is_empty() \
		and SecretSeedMetaService.is_cleared("party_time") \
		and str(rec.get("mode", "")) == "secret_seed" \
		and str(rec.get("secret_seed_id", "")) == "party_time"
	_ok(r, ok, "SS-2: 彩蛋局完全隔离主线勋章/成就/进阶/战绩，仅写入彩蛋贴纸与彩蛋历史", "rec_mode=%s" % str(rec.get("mode", "")))
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _ss3_painful(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "painful", 301)
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D
	var z_b := _spawn_z(h, "basic", 1, 600.0)
	var z_bk := _spawn_z(h, "bucket", 2, 600.0)
	var armor_ok := z_b.current_armor_health > 0.0 and z_bk.current_armor_health > z_bk.zombie_data.armor_health * 1.2
	z_b.set_meta("secret_pot_type", "metal")
	var pot_mag_ok := SecretSeedPainful.is_magnet_metal_pot(z_b)
	z_b.set_meta("secret_pot_type", "ceramic")
	var pot_cer_ok := not SecretSeedPainful.is_magnet_metal_pot(z_b)
	var arm_red_ok := is_equal_approx(SecretSeedPainful.modify_incoming_damage(z_b, 100.0, "normal"), 80.0)
	var cd0 := ZombieTraits.get_bite_cooldown(z_b)
	z_b.strip_metal_armor(9999.0, true)
	var brk_ok := bool(z_b.get_meta("secret_painful_broken", false)) \
		and is_equal_approx(SecretSeedPainful.modify_incoming_damage(z_b, 100.0, "normal"), 250.0) \
		and ZombieTraits.get_bite_cooldown(z_b) > cd0 * 1.35 \
		and SecretSeedPainful.clamp_total_vuln_mult(z_b, 9.0) <= 3.601
	z_b.is_boss = true
	var boss_ok := is_equal_approx(SecretSeedPainful.modify_incoming_damage(z_b, 100.0, "normal"), 140.0) \
		and SecretSeedPainful.clamp_total_vuln_mult(z_b, 9.0) <= 1.851
	_ok(r, armor_ok and pot_mag_ok and pot_cer_ok and arm_red_ok and brk_ok and boss_ok,
		"SS-3: 怕痛僵尸(披甲60%/原甲+30%/金属陶锅磁力区分/减伤20%/破甲250%&Boss140%/软上限)",
		"arm=%s mag=%s cer=%s red=%s brk=%s boss=%s" % [str(armor_ok), str(pot_mag_ok), str(pot_cer_ok), str(arm_red_ok), str(brk_ok), str(boss_ok)])
	await _clean_sb(r, sb)


static func _ss4_party(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "party_time", 401)
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D
	var shop_ok := SecretSeedService.get_shop_offer_count(rd, 4) == 6 and SecretSeedService.get_shop_free_reroll_bonus(rd) >= 1 and SecretSeedService.get_yeti_chance_mult(rd) >= 2.0
	rd.set("current_act", 1); var hp1 := is_equal_approx(SecretSeedService.get_enemy_hp_mult(rd), 1.0)
	rd.set("current_act", 2); var hp2 := is_equal_approx(SecretSeedService.get_enemy_hp_mult(rd), 1.10)
	rd.set("current_act", 3); var hp3 := is_equal_approx(SecretSeedService.get_enemy_hp_mult(rd), 1.25)
	var disco_ok := ZombieNaturalPool.allows("disco_dancing")
	var g := sb["grid"] as GridManager
	var m_ok := SecretSeedParty.is_party_marigold(null) == false
	var sc := load("res://scenes/plants/marigold.tscn") as PackedScene
	var mp := sc.instantiate() as PlantBase
	mp.set_meta("party_marigold", true); mp.grid_pos = Vector2i(0, 2); mp.setup(r.get_node("/root/DataRegistry").call("get_plant", "marigold") as PlantData, 1, 0, 0)
	h.add_child(mp); g.place_plant(mp, 2, 0)
	m_ok = SecretSeedParty.is_party_marigold(mp)
	_ok(r, shop_ok and hp1 and hp2 and hp3 and disco_ok and m_ok,
		"SS-4: 周年派对(6格商店/免刷/雪人倍率/分幕怪血1.0-1.1-1.25/迪斯科/礼仪金盏花)",
		"sh=%s hp=%s/%s/%s disco=%s m=%s" % [str(shop_ok), str(hp1), str(hp2), str(hp3), str(disco_ok), str(m_ok)])
	await _clean_sb(r, sb)


static func _ss5_blood_moon(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "blood_moon", 501)
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D; var g := sb["grid"] as GridManager
	var night_ok := bool(RunModifierHelper.get_mods(rd).get("forced_night", false)) and SecretSeedVampire.get_opening_sun_bonus(rd) == 100
	var need_pick := SecretSeedVampire.needs_opening_tool_pick(rd)
	SecretSeedVampire.apply_tool_choice(rd, "garlic")
	rd.set("current_act", 2); SecretSeedVampire.on_act_enter(rd, 2)
	var tool_ok := need_pick and int(rd.call("find_plant_slot", "garlic")) >= 0 and int(rd.call("find_plant_slot", "plantern")) >= 0
	var z := _spawn_z(h, "bucket", 2, 500.0)
	z.set_meta("is_vampire", true); z.current_health = 100.0
	var p := _spawn_p(h, "wallnut", 2, 4, g)
	SecretSeedVampire.on_bite_dealt(z, p, 50.0)
	var leech_ok := z.current_health > 100.0
	var burn_ok := is_equal_approx(SecretSeedVampire.modify_incoming_damage(z, 100.0, "burn"), 135.0)
	var hp_pre := z.current_health
	var gar := _spawn_p(h, "garlic", 2, 3, g)
	SecretSeedVampire.on_garlic_bitten(gar, z)
	var gar_ok := z.current_health < hp_pre and int(z.get_meta("vampire_garlic_until_ms", 0)) > BattleClock.now_ms()
	var pln := _spawn_p(h, "plantern", 2, 5, g)
	z.position = pln.position + Vector2(60.0, 0.0)
	var hp_pre_l := z.current_health
	SecretSeedVampire.tick_plantern_holy_light(pln, 0.5)
	var lit_ok := z.current_health < hp_pre_l and int(z.get_meta("vampire_lit_until_ms", 0)) > BattleClock.now_ms()
	_ok(r, night_ok and tool_ok and leech_ok and burn_ok and gar_ok and lit_ok,
		"SS-5: 永夜血月(强制夜+100☀/驱魔自选&Act2补送/吸血/火焰+35%/大蒜真伤禁疗/圣光灼烧)",
		"n=%s t=%s l=%s b=%s g=%s lit=%s" % [str(night_ok), str(tool_ok), str(leech_ok), str(burn_ok), str(gar_ok), str(lit_ok)])
	await _clean_sb(r, sb)


static func _ss6_mirror(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "mirror_lawn", 601)
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D; var g := sb["grid"] as GridManager
	var pool_ok := ZombieNaturalPool.allows("peashooter_zombie") and ZombieNaturalPool.allows("jalapeno_zombie")
	var mn := MapNode.new(); mn.col = 9; mn.node_type = MapNode.NodeType.BATTLE
	for _i in range(12): mn.spawn_entries.append({"id": "basic"})
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	SecretSeedMirror.transform_encounter_entries(mn, rng, 2, h.get_node("/root/DataRegistry"))
	var replaced := 0
	for e in mn.spawn_entries:
		if str((e as Dictionary).get("id", "")) in SecretSeedMirror.ZBOT_IDS: replaced += 1
	var _umb := _spawn_p(h, "umbrella_leaf", 2, 2, g)
	var zp := ZombieZombotany._EnemyPeaNode.new()
	zp.row = 2; zp.damage = 20.0; zp.position = g.grid_to_world(2, 2); h.add_child(zp)
	var refl_ok := SecretSeedMirror.try_umbrella_reflect(zp, g, 2, 2) and bool(zp.get_meta("secret_reflected", false)) and is_equal_approx(zp.damage, 30.0)
	var no_double := not SecretSeedMirror.try_umbrella_reflect(zp, g, 2, 2)
	var tall := _spawn_p(h, "tall_nut", 0, 2, g)
	var tall_ok := is_equal_approx(SecretSeedMirror.adjust_enemy_pea_damage(tall, 100.0, null), 55.0)
	var deck_sz0 := (rd.get("deck") as Array).size()
	var tray := SecretSeedBattleTray.new(); h.add_child(tray)
	tray.push_temp_card({"plant_id": "peashooter", "star": 1})
	tray.push_temp_card({"plant_id": "wallnut", "star": 1})
	tray.push_temp_card({"plant_id": "jalapeno", "star": 1})
	var over_cap := not tray.push_temp_card({"plant_id": "repeater", "star": 2})
	var tray_ok := tray.temp_cards.size() == 3 and over_cap and (rd.get("deck") as Array).size() == deck_sz0
	_ok(r, pool_ok and replaced > 0 and refl_ok and no_double and tall_ok and tray_ok,
		"SS-6: 镜像草坪(自然池/预算置换/保护伞弹反150%无二反/高坚果-45%/临时包限3张不污染卡组)",
		"pool=%s rep=%d refl=%s nd=%s tall=%s tray=%s" % [str(pool_ok), replaced, str(refl_ok), str(no_double), str(tall_ok), str(tray_ok)])
	await _clean_sb(r, sb)


static func _ss7_waterworld(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "waterworld", 701)
	var sb := await _make_sb(r)
	var g := sb["grid"] as GridManager
	SecretSeedWaterworld.apply_water_terrain(g, "standard", {})
	var lanes2_ok := g.get_terrain_at(1, 4) == TerrainRule.TerrainType.WATER and g.get_terrain_at(3, 4) == TerrainRule.TerrainType.WATER and g.get_terrain_at(0, 4) != TerrainRule.TerrainType.WATER
	var b2 := g.water_lane_layer.get_water_blocks() if g.water_lane_layer != null else []
	SecretSeedWaterworld.apply_water_terrain(g, "pool_canal", {})
	var full5_ok := true
	for r_i in range(5):
		if g.get_terrain_at(r_i, 4) != TerrainRule.TerrainType.WATER: full5_ok = false
	var b5 := g.water_lane_layer.get_water_blocks() if g.water_lane_layer != null else []
	var san_e := SecretSeedWaterworld.sanitize_spawn_entry(g, {"id": "basic"})
	var san_ok := str(san_e["id"]) in SecretSeedWaterworld.AQUATIC_ZOMBIES_LIGHT
	var boss_e := SecretSeedWaterworld.sanitize_spawn_entry(g, {"id": "dr_zomboss", "boss": true})
	var boss_ok := bool(boss_e.get("waterworld_boss_float", false))
	var lily_pd := r.get_node("/root/DataRegistry").call("get_plant", "lily_pad") as PlantData
	var lily_cost_ok := is_equal_approx(StatPipeline.get_plant_stat(lily_pd, "sun_cost", 1, 0, 0), 15.0)
	var card_sc := load("res://scenes/ui/plant_card.tscn") as PackedScene
	var card_ww := card_sc.instantiate() as PlantCard
	(sb["holder"] as Node).add_child(card_ww)
	card_ww.set_plant_data(lily_pd, 1, 0, 0)
	var card_cost_ok := card_ww.get_effective_sun_cost() == 15 and card_ww.cost_label.text == "15"
	var wcell := g.get_cell(1, 3)
	var ws_sp := wcell.get_node_or_null("TileBrickSprite") as CanvasItem if wcell != null else null
	var ctx_full := WaterLaneStyleHelper.resolve_render_context(g.water_lane_layer, g, b5)
	var style_full_ok := int(ctx_full["style"]) == WaterLaneStyleHelper.RenderStyle.FLOODED_YARD
	SecretSeedWaterworld.apply_water_terrain(g, "standard", {})
	var ctx_canal := WaterLaneStyleHelper.resolve_render_context(g.water_lane_layer, g, b2)
	var style_canal_ok := int(ctx_canal["style"]) == WaterLaneStyleHelper.RenderStyle.GRASS_CANAL
	var layer_ok := g.water_lane_layer != null and b2.size() == 2 and b5.size() == 1 and int(b5[0]["r0"]) == 0 and int(b5[0]["r1"]) == 4 and (ws_sp == null or not ws_sp.visible) and style_full_ok and style_canal_ok
	g.is_roof_layout = true
	g.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	var wp_ok := WaterUnitVisualHelper.is_waterpark_roof(g) and is_equal_approx(WaterUnitVisualHelper.get_cell_y(1, 0), 334.0)
	var no_raft_ok := bool(MapFallbackHelper._has_counter(sb["holder"] as Node, "water"))
	var ctx_roof := WaterLaneStyleHelper.resolve_render_context(g.water_lane_layer, g, b2)
	var roof_water_ok := CellSlotHelper.can_place_in_cell(g.get_cell(1, 0), lily_pd) and int(ctx_roof["style"]) == WaterLaneStyleHelper.RenderStyle.ROOF_CASCADE and wp_ok and no_raft_ok
	g.set_meta(WaterUnitVisualHelper.WATERPARK_META, false)
	g.is_roof_layout = false
	var ev := SecretSeedWaterworld.get_drift_merchant_event()
	var ev_ok := str(ev["id"]) == "waterworld_drift_merchant" and (ev["choices"] as Array).size() == 4
	_ok(r, lanes2_ok and full5_ok and san_ok and boss_ok and lily_cost_ok and card_cost_ok and layer_ok and roof_water_ok and ev_ok,
		"SS-7: 疯狂水世界(非泳池2泳道/泳池5全水/WaterLaneLayer合并/隐藏旧方格/睡莲卡15☀/屋顶睡莲/漂流商船)",
		"l2=%s f5=%s ly=%s cc=%s rw=%s san=%s b=%s lc=%s ev=%s" % [str(lanes2_ok), str(full5_ok), str(layer_ok), str(card_cost_ok), str(roof_water_ok), str(san_ok), str(boss_ok), str(lily_cost_ok), str(ev_ok)])
	await _clean_sb(r, sb)
	var card_n := card_sc.instantiate() as PlantCard
	r.add_child(card_n)
	card_n.set_plant_data(lily_pd, 1, 0, 0)
	var reset_cost_ok := card_n.get_effective_sun_cost() == 25
	card_n.queue_free()
	await r.get_tree().process_frame
	_ok(r, reset_cost_ok, "SS-7b: 退出水世界后睡莲卡费率恢复 25☀", "cost_reset=%s" % str(reset_cost_ok))


static func _ss8_bowling(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "bowling_nuts", 801)
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D; var g := sb["grid"] as GridManager
	var rate_ok := is_equal_approx(SecretSeedService.get_enemy_count_mult(rd), 1.40) and is_equal_approx(SecretSeedService.get_enemy_hp_mult(rd), 0.80)
	var nut_pd := r.get_node("/root/DataRegistry").call("get_plant", "wallnut") as PlantData
	var disc_ok := StatPipeline.get_plant_stat(nut_pd, "sun_cost", 1, 0, 0) < float(nut_pd.sun_cost) * 0.70 and StatPipeline.get_plant_stat(nut_pd, "cooldown_time", 1, 0, 0) < float(nut_pd.cooldown_time) * 0.65
	var w := _spawn_p(h, "wallnut", 2, 1, g)
	var m1 := SecretSeedBowling.on_nut_hit(w, null)
	var m2 := SecretSeedBowling.on_nut_hit(w, null)
	var m3 := SecretSeedBowling.on_nut_hit(w, null)
	var esc_ok := is_equal_approx(m1, 1.0) and is_equal_approx(m2, 1.15) and is_equal_approx(m3, 1.30)
	var g0 := int(rd.get("gold"))
	var rw := SecretSeedBowling.on_nut_finish(w)
	var rw2 := SecretSeedBowling.on_nut_finish(w)
	var combo_ok := str(rw.get("label", "")) == "STRIKE!" and int(rd.get("gold")) == g0 + 5 and rw2.is_empty()
	var hi_ok := str(SecretSeedBowling.compute_combo_reward(12).get("label", "")) == "LEGENDARY!"
	_ok(r, rate_ok and disc_ok and esc_ok and combo_ok and hi_ok,
		"SS-8: 坚果保龄球(怪1.4x血0.8x/坚果降费缩冷/连撞+15%/STRIKE单次结算/LEGENDARY档)",
		"rt=%s dc=%s esc=%s cb=%s hi=%s" % [str(rate_ok), str(disc_ok), str(esc_ok), str(combo_ok), str(hi_ok)])
	await _clean_sb(r, sb)


static func _ss9_upgrades(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	var all_ok := true
	for sid: String in SecretSeedCatalog.ALL_IDS:
		_start_secret(rd, sid, 901)
		var ch := SecretSeedService.get_act_upgrade_choices(rd)
		if ch.size() != 3:
			all_ok = false
		else:
			SecretSeedService.grant_upgrade(rd, str(ch[0]["id"]))
			if not SecretSeedService.has_upgrade(str(ch[0]["id"]), rd):
				all_ok = false
	_ok(r, all_ok, "SS-9: 全部 6+1 彩蛋幕末三选一专属强化均可读取并生效")
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _ss10_dave_chaos(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	SecretSeedMetaService.test_unlock_all = true
	var p := SecretSeedCatalog.parse_input("DAVECHAOS:555")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", int(p["map_seed"]))
	SecretSeedService.apply_run_start(rd, p)
	var ok := bool(p["is_secret"]) and str(p["secret_id"]) == "dave_chaos"
	for fl in range(1, 20):
		var mn := MapNode.new(); mn.wave_num = fl
		var pair := SecretSeedService.roll_chaos_pair_for_node(rd, mn)
		if pair.size() != 2 or ("waterworld" in pair and "bowling_nuts" in pair):
			ok = false
	_ok(r, ok, "SS-10: 集齐6贴纸解锁 DAVECHAOS 且双规则永不出现水世界+保龄球冲突")
	SecretSeedMetaService.test_unlock_all = false
	rd.call("reset_run")
	await r.get_tree().process_frame


static func _ss11_ui_smoke(r: Node) -> void:
	var hs := (load("res://scenes/hero_select.tscn") as PackedScene).instantiate()
	r.add_child(hs)
	await r.get_tree().process_frame
	var si := hs.find_child("SeedInput", true, false) as LineEdit
	var drw := hs.find_child("SecretSeedDrawer", true, false) as Control
	var hs_ok := si != null and si.max_length == 32 and drw != null
	hs.queue_free()
	var ao := AchievementsOverlay.open(r)
	await r.get_tree().process_frame
	var st_ok := ao.get("_tab_btns") is Dictionary and (ao.get("_tab_btns") as Dictionary).has("stickers")
	ao.queue_free()
	await r.get_tree().process_frame
	_ok(r, hs_ok and st_ok, "SS-11: HeroSelectUI 32位种子框+收藏夹 & AchievementsOverlay 彩蛋贴纸页签冒烟正常")


static func _ss12_save_roundtrip(r: Node) -> void:
	var rd := r.get_node("/root/RunData")
	_start_secret(rd, "waterworld", 1234)
	rd.call("ensure_map_initialized")
	SecretSeedService.grant_upgrade(rd, "water_aquatic_surge")
	RunSaveService.save_run(rd, "res://scenes/level_select.tscn")
	rd.call("reset_run")
	var resumed := RunSaveService.load_into_run_data(rd)
	var ok := resumed != "" and SecretSeedService.get_id(rd) == "waterworld" and SecretSeedService.has_upgrade("water_aquatic_surge", rd) and RunMetaHelper.get_mode_id(rd) == "secret_seed"
	RunSaveService.clear_save()
	rd.call("reset_run")
	_ok(r, ok, "SS-12: RunSaveService 彩蛋种子存档与读档往返保真")
	await r.get_tree().process_frame


static func _ss13_p0_visuals(r: Node) -> void:
	var paths: Array[String] = [
		SecretSeedVisuals.TEX_VAMPIRE_CLOAK, SecretSeedVisuals.TEX_VAMPIRE_FACE,
		SecretSeedVisuals.TEX_VAMPIRE_CROWN, SecretSeedVisuals.TEX_CERAMIC_POT,
		SecretSeedVisuals.TEX_CERAMIC_POT_CRK, SecretSeedVisuals.TEX_PAINFUL_SWEAT,
		SecretSeedVisuals.TEX_POOL_CLEANER, SecretSeedVisuals.TEX_DRIFT_BOTTLE,
		SecretSeedVisuals.TEX_PARTY_HAT, SecretSeedVisuals.TEX_PARTY_BOW,
		WaterLaneLayer.TEX_SINGLE, WaterLaneLayer.TEX_SURFACE,
		WaterLaneLayer.TEX_RIM_TOP, WaterLaneLayer.TEX_RIM_BOT,
		WaterLaneLayer.TEX_CAP_LEFT, WaterLaneLayer.TEX_CAP_RIGHT,
		WaterLaneLayer.SHADER_PATH,
		SecretSeedWaterworld.BG_FLOODED_DAY, SecretSeedWaterworld.BG_FLOODED_NIGHT,
		SecretSeedWaterworld.BG_ROOF_WATERPARK_DAY, SecretSeedWaterworld.BG_ROOF_WATERPARK_NIGHT,
	]
	var tex_ok := true
	for p: String in paths:
		if not FileAccess.file_exists(p):
			tex_ok = false
	var rd := r.get_node("/root/RunData")
	var sb := await _make_sb(r)
	var h := sb["holder"] as Node2D
	var g := sb["grid"] as GridManager
	_start_secret(rd, "blood_moon", 1301)
	var zv := _spawn_z(h, "basic", 1, 560.0)
	zv.is_boss = true
	SecretSeedVisuals.attach_vampire(zv, true)
	var vamp_ok := zv.get_node_or_null("VampireCloak") != null and zv.get_node_or_null("VampireFace") != null and zv.get_node_or_null("VampireCrown") != null and zv.get_node_or_null("VampireBadge") == null
	_start_secret(rd, "painful", 1302)
	var zp := _spawn_z(h, "basic", 2, 560.0)
	var sp := zp.get_node_or_null("SecretPotSprite") as Sprite2D
	var pot_ok := sp != null and sp.texture != null
	if pot_ok:
		SecretSeedVisuals.sync_painful_hat_damage(zp, 1.0)
		pot_ok = bool(sp.get_meta("cracked_shown", false))
	_start_secret(rd, "party_time", 1303)
	var zpt := _spawn_z(h, "basic", 3, 560.0)
	var hat_ok := zpt.get_node_or_null("PartyHatSprite") != null
	var mp := _spawn_p(h, "marigold", 0, 1, g)
	SecretSeedVisuals.attach_party_marigold_bow(mp)
	var bow_ok := mp.get_node_or_null("PartyMarigoldBow") != null
	var mw := LawnMower.new()
	mw.row = 1
	h.add_child(mw)
	SecretSeedVisuals.apply_pool_cleaner(mw)
	var anim := mw.get_node_or_null("AnimSprite") as AnimatedSprite2D
	var pc_ok := bool(mw.get_meta("pool_cleaner_visual", false)) and anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation("run") and anim.sprite_frames.get_frame_texture("idle", 0) != null and anim.sprite_frames.get_frame_texture("idle", 0).resource_path == SecretSeedVisuals.TEX_POOL_CLEANER
	_ok(r, tex_ok and vamp_ok and pot_ok and hat_ok and bow_ok and pc_ok,
		"SS-13: 彩蛋 P0 贴图资源/吸血鬼斗篷面具王冠/铁桶陶锅裂纹/派对帽与蝴蝶结/清洁船替换",
		"tex=%s v=%s pot=%s hat=%s bow=%s pc=%s" % [str(tex_ok), str(vamp_ok), str(pot_ok), str(hat_ok), str(bow_ok), str(pc_ok)])
	await _clean_sb(r, sb)
