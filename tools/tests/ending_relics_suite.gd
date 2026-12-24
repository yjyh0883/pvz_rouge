extends RefCounted
class_name EndingRelicsSuite

## 结局饰品框架专项回归测试（资源隔离 / 事件触发 / 换幕 / 第IV幕 / 罗盘抉择 / 结算成就）


static func run(r: Node) -> void:
	print("\n--- [EndingRelics] 结局饰品与异界终局框架 ---")
	var dr := r.get_node("/root/DataRegistry")
	var rd := r.get_node("/root/RunData")
	var ids := ["ending_spider_egg", "ending_bone_banner", "ending_scorch_tile"]

	# 1. 资源与图标有效性 + 字段契约
	var res_ok := true
	for iid in ids:
		var it := dr.call("get_item", iid) as ItemData
		if it == null or it.ending_route_id == "" or it.synergy_tags.is_empty() or not ("ending_event_only" in it.theme_tags) or not ResourceLoader.exists(it.icon_path):
			res_ok = false
	_ok(r, res_ok, "3 枚结局饰品 .tres、ending_route_id、theme_tags 与图标全部有效")

	# 2. 严格池子隔离（商店 / 精英二选一 / 随机饰品事件均不可刷出结局饰品）
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9101)
	rd.set("current_wave", 6)
	var pool_ok := true
	for iid in ids:
		var it := dr.call("get_item", iid) as ItemData
		if PostBattleLootHelper.can_offer_item(it, []):
			pool_ok = false
	for _i in range(10):
		for o in ShopService.roll_shop_offers(10, "day_frontyard", 6, 1.0):
			if str(o.get("kind", "")) == "item" and (str(o.get("item_id", "")) in ids):
				pool_ok = false
		for eo in PostBattleLootHelper.roll_elite_item_rewards(rd, 3, RandomNumberGenerator.new()):
			if str(eo.get("item_id", "")) in ids:
				pool_ok = false
		MapEventRewardHelper.grant_random_item(rd, RandomNumberGenerator.new())
	for iid in ids:
		if iid in (rd.get("owned_items") as Array):
			pool_ok = false
	_ok(r, pool_ok, "结局饰品严格隔离出商店、精英掉落与随机饰品事件池")

	# 3. 奇遇事件配置与分类权重 + 稳妥拒绝分支
	var ev_ids := ["ending_omen_spider", "ending_omen_bone", "ending_omen_roof"]
	var ev_ok := true
	for eid in ev_ids:
		var ev := MapEventChainHelper.get_event(eid)
		var chs: Array = ev.get("choices", [])
		var has_grant := false
		var has_safe := false
		for cv in chs:
			var d := cv as Dictionary
			if str(d.get("effect_type", "")) == "grant_ending_item": has_grant = true
			if str(d.get("effect_type", "")) in ["add_gold", "cells_and_gold"]: has_safe = true
		if not has_grant or not has_safe or MapEventWeightHelper.get_category(eid) != "ending_omen":
			ev_ok = false
	_ok(r, ev_ok, "3 个结局奇遇均具备结局印记选项、稳妥放弃选项与 ending_omen 权重分类")

	# 4. 玄丝蛛卵：扣命上限、禁天阳/经验+35%/菌菇火焰+18%、替换第III幕为盘丝洞
	rd.call("start_brain_run", "ocd", ["puff_shroom", "torchwood", "peashooter"], "day_frontyard", "normal", 9102)
	var hp_cap_before := RunModifierHelper.get_max_lives(rd)
	var sp_ev := MapEventChainHelper.get_event("ending_omen_spider")
	MapEventService.apply_choice(rd, sp_ev, 0)
	var act3_sp := TowerActConfig.get_act(3)
	var sp_map := MapGenerator.generate_run_map("day_frontyard", 9102, "normal", 3, RunMetaHelper.build_map_gen_opts(rd))
	var sp_boss := ((sp_map[sp_map.size() - 1] as Array)[0] as MapNode)
	var sp_boss_id := str(sp_boss.wave_mod.get("boss_id", ""))
	var mush_pd := dr.call("get_plant", "puff_shroom") as PlantData
	var sp_ok := EndingRouteService.has_route("spider_egg", rd) \
		and RunModifierHelper.get_max_lives(rd) == hp_cap_before - 1 \
		and is_equal_approx(EndingRouteService.get_battle_exp_mult(rd), 1.35) \
		and is_equal_approx(EndingRouteService.get_plant_damage_mult(mush_pd, rd), 1.18) \
		and str(act3_sp["name"]) == "第 III 幕 · 盘丝洞幽谷" and sp_boss_id == "pansidong_queen"
	_ok(r, sp_ok, "玄丝蛛卵替换第III幕为盘丝洞幽谷并挂载盘丝蛛母与词条", "boss=%s name=%s" % [sp_boss_id, str(act3_sp["name"])])

	# 5. 同时持有白骨令旗 -> 触发多枚罗盘抉择，切换为白骨岭且词条叠加 + 真结局
	rd.set("run_lives", 4)
	var bn_ev := MapEventChainHelper.get_event("ending_omen_bone")
	MapEventService.apply_choice(rd, bn_ev, 0)
	var need_pick := EndingRouteService.needs_act_choice(2, rd)
	var pending_n := EndingRouteService.get_pending_choices(2, rd).size()
	EndingRouteService.set_chosen_route(rd, "act3_replace", "bone_banner")
	var act3_bn := TowerActConfig.get_act(3)
	var bn_map := MapGenerator.generate_run_map("day_frontyard", 9103, "normal", 3, RunMetaHelper.build_map_gen_opts(rd))
	var bn_boss := ((bn_map[bn_map.size() - 1] as Array)[0] as MapNode)
	var bomb_pd := dr.call("get_plant", "cherry_bomb") as PlantData
	var g_before := int(rd.get("gold"))
	EndingRouteService.apply_battle_start(null, rd)
	var fake_z := Node.new()
	for _k in range(20):
		EndingRouteService.on_zombie_killed(null, fake_z, rd)
	fake_z.free()
	var g_gain := int(rd.get("gold")) - g_before
	var end_true := EndingRouteService.resolve_victory_ending(rd)
	var bn_ok := need_pick and pending_n == 2 and (not EndingRouteService.needs_act_choice(2, rd)) \
		and (4 in RunModifierHelper.get_removed_mower_rows(rd)) \
		and is_equal_approx(EndingRouteService.get_heal_cost_mult(rd), 1.25) \
		and is_equal_approx(EndingRouteService.get_plant_damage_mult(bomb_pd, rd), 1.18 * 1.20) \
		and g_gain == EndingRouteService.BONE_KILL_GOLD_CAP \
		and str(act3_bn["name"]) == "第 III 幕 · 白骨岭荒冢" and str(bn_boss.wave_mod.get("boss_id", "")) == "baiguling_banner" \
		and bn_boss.time_of_day == "night" and bool(end_true["is_true_ending"])
	_ok(r, bn_ok, "双印记触发罗盘抉择切换白骨岭，叠加伤倍率、击杀封顶+24G与真结局标记", "pick=%s/%d gain=%d boss=%s" % [str(need_pick), pending_n, g_gain, str(bn_boss.wave_mod.get("boss_id", ""))])

	# 6. 焦黑瓦片：追加紧凑 5 层第IV幕【月夜终顶】+ 4幕进度条 + 敌血/准备期/投掷加成
	rd.set("gold", 100)
	var rf_ev := MapEventChainHelper.get_event("ending_omen_roof")
	MapEventService.apply_choice(rd, rf_ev, 0)
	rd.call("ensure_map_initialized")
	var act4_cfg := TowerActConfig.get_act(4)
	var a4_map := MapGenerator.generate_run_map("day_frontyard", 9104, "normal", 4, RunMetaHelper.build_map_gen_opts(rd))
	var pult_pd := dr.call("get_plant", "kernel_pult") as PlantData
	var host := Control.new(); r.add_child(host)
	var bar := TowerProgressBar.build_spire_progress(host, {"current_act": 4, "current_layer": 2, "total_floors": int(rd.call("get_total_floors"))})
	var i_ov := ItemAlmanacOverlay.open(r, 60)
	i_ov.set_filter("legend")
	var legend_ids := i_ov.get_filtered_ids()
	var legend_n := legend_ids.size()
	var has_3_omens := ("ending_spider_egg" in legend_ids) and ("ending_bone_banner" in legend_ids) and ("ending_scorch_tile" in legend_ids)
	i_ov.queue_free(); bar.queue_free(); host.queue_free()
	await r.get_tree().process_frame
	var rf_ok := int(rd.get("max_acts")) == 4 and int(rd.call("get_total_floors")) == 41 \
		and is_equal_approx(EndingRouteService.get_enemy_hp_mult(rd), 1.12) \
		and is_equal_approx(EndingRouteService.get_prep_delay_reduction(rd), 1.0) \
		and is_equal_approx(EndingRouteService.get_plant_damage_mult(pult_pd, rd), 1.15) \
		and str(act4_cfg["name"]) == "第 IV 幕 · 月夜终顶" \
		and a4_map.size() == 6 and legend_n >= 3 and has_3_omens \
		and ((a4_map[4] as Array)[0] as MapNode).node_type == MapNode.NodeType.REST \
		and ((a4_map[5] as Array)[0] as MapNode).node_type == MapNode.NodeType.BOSS
	_ok(r, rf_ok, "焦黑瓦片追加 5 层第IV幕【月夜终顶】(总41层)、4段进度条与图鉴印记筛选", "acts=%d floors=%d map_sz=%d legend=%d" % [int(rd.get("max_acts")), int(rd.call("get_total_floors")), a4_map.size(), legend_n])

	# 7. 结局成就配置有效且图标存在
	var ach_ok := true
	for aid in ["ending_spider_egg", "ending_bone_banner", "ending_scorch_tile", "ending_rift_conqueror"]:
		var a := AchievementCatalog.get_by_id(aid)
		if a.is_empty() or not ResourceLoader.exists(str(a.get("icon_path", ""))):
			ach_ok = false
	_ok(r, ach_ok, "4 项结局纯外观成就配置与图标全部有效")

	# 8. 专属 Boss 配置 / BGM 动态叠轨路由 / 台词尾声 / 事件防重复与禁阳提示
	rd.call("start_brain_run", "warlord", ["puff_shroom", "torchwood", "peashooter"], "day_frontyard", "normal", 9105)
	var sp_ev_warn := MapEventService.get_event_for_run("ending_omen_spider", rd)
	var warn_ok := "已禁天阳" in str(sp_ev_warn.get("desc", ""))
	MapEventService.apply_choice(rd, sp_ev_warn, 0)
	var sp_ev_dup := MapEventService.get_event_for_run("ending_omen_spider", rd)
	var dup_dis := bool(((sp_ev_dup.get("choices", []) as Array)[0] as Dictionary).get("disabled", false))
	var sp_bgm := BgmLayerController.resolve_battle_bgm_id(null, null, 3)
	var fake_boss := MapNode.new(); fake_boss.node_type = MapNode.NodeType.BOSS
	var sp_boss_bgm := BgmLayerController.resolve_battle_bgm_id(null, fake_boss, 3)
	rd.set("next_wave_mod", {"boss_skill_config_path": "res://resources/boss/a3_spider_queen_ending.tres"})
	var sp_cfg := BossSkillConfig.resolve_for_spawn(true, 3, "pansidong_queen", null)
	rd.set("next_wave_mod", {"boss_skill_config_path": "res://resources/boss/a4_dr_zomboss.tres"})
	var a4_cfg := BossSkillConfig.resolve_for_spawn(true, 4, "dr_zomboss", null)
	rd.set("next_wave_mod", {"boss_skill_config_path": "res://resources/boss/a3_baiguling_ending.tres"})
	var bn_cfg := BossSkillConfig.resolve_for_spawn(true, 3, "baiguling_banner", null)
	var a4_bgm := BgmLayerController.resolve_battle_bgm_id(null, null, 4)
	var a4_boss_bgm := BgmLayerController.resolve_battle_bgm_id(null, fake_boss, 4)
	var ep_ok := str(EndingRouteService.resolve_victory_ending(rd).get("epilogue", "")) != ""
	var hdr := Panel.new(); hdr.size = Vector2(1280, 56); r.add_child(hdr)
	var mframe := Panel.new(); mframe.size = Vector2(844, 628); r.add_child(mframe)
	var badges := MapChromeHelper.build_header_badges(hdr, {"current_act": 3, "current_layer": 2, "total_floors": 36, "data_registry": dr})
	var seal_ctrl := MapChromeHelper.build_ending_seal_strip(mframe)
	var has_seal := seal_ctrl != null and mframe.get_node_or_null("EndingSealStrip") != null
	hdr.queue_free(); mframe.queue_free()
	await r.get_tree().process_frame
	_ok(r, warn_ok and dup_dis and sp_bgm == "world_pansidong" and sp_boss_bgm == "world_west_boss"
		and a4_bgm == "twilight_terror" and a4_boss_bgm == "boss"
		and sp_cfg.profile_id == "spider_queen_ending" and bn_cfg.profile_id == "baiguling_ending"
		and a4_cfg.profile_id == "dr_zomboss" and a4_cfg.element_mode == "fire"
		and ep_ok and badges.size() >= 2 and has_seal,
		"结局专属 Boss 配置、BGM 路由、禁阳警告/防重与地图印记条全部生效",
		"sp=%s bn=%s a4=%s bgm=%s/%s seal=%s warn=%s dup=%s" % [sp_cfg.profile_id, bn_cfg.profile_id, a4_cfg.profile_id, sp_bgm, a4_boss_bgm, str(has_seal), str(warn_ok), str(dup_dis)])

	# 9. EndingBattleFX 机制（千丝网减速与焚丝 / 墓碑起尸 / 余烬砖与保护伞挡焰）
	var gm_stub := _MockBattleHost.new()
	var grid_fx := GridManager.new(); grid_fx.name = "GridManager"; gm_stub.add_child(grid_fx)
	gm_stub.grid_manager = grid_fx
	var fx := EndingBattleFX.new(); gm_stub.add_child(fx)
	r.add_child(gm_stub)
	fx.game_manager = gm_stub
	fx.active_route_id = "spider_egg"
	var w_added := fx.spawn_silk_webs(3)
	var web_k: Vector2i = fx.webbed_cells.keys()[0] as Vector2i
	var w_burned := fx.burn_webs_near(web_k)
	grid_fx.get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.GRAVE)
	fx.active_route_id = "bone_banner"
	var skull_n := fx.trigger_grave_eruption(1)
	fx.active_route_id = "scorch_tile"
	var em_n := fx.queue_ember_shower(2)
	var umb_pd := dr.call("get_plant", "umbrella_leaf") as PlantData
	var umb_p := Node2D.new(); umb_p.set_script(load("res://scripts/plants/plant_base.gd")); umb_p.set("plant_data", umb_pd)
	grid_fx.get_cell(1, 2).current_plant = umb_p
	var prot_ok := fx.is_protected_by_umbrella(Vector2i(2, 1)) and fx.is_protected_by_umbrella(Vector2i(3, 2))
	umb_p.queue_free()

	# 10. 专属地图预设、背景保留、气候约束、白骨兵种池、路灯花免疫、破冢净化、花盆屋顶增伤与禁矿工
	var bg_sp := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_pansidong.jpg", "night", "pansidong_cavern")
	var bg_bn := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_baiguling.jpg", "night", "baiguling_ridge")
	var bg_rf := SceneBackgroundCatalog.resolve_background("res://assets/backgrounds/lawn_roof_night.jpg", "night", "scorch_roof")
	var wx_sp := WeatherCatalog.build_node_weather_plan(3, 4, 0, "pansidong_cavern", "night", RandomNumberGenerator.new(), "normal")
	var wx_rf := WeatherCatalog.build_node_weather_plan(4, 3, 0, "scorch_roof", "night", RandomNumberGenerator.new(), "normal")
	var tod_pick := TowerActConfig.pick_node_terrain_preset(4, 2, 0, "night", RandomNumberGenerator.new())
	var digger_ban := EndingBiomeRules.is_zombie_banned_on_preset("digger", "scorch_roof") and (not EndingBiomeRules.is_zombie_banned_on_preset("digger", "graves"))
	var bn_tags: Array = EndingRouteCatalog.get_route_def("bone_banner").get("zombie_pool_tags", [])
	var bn_has_tag := "baiguling" in bn_tags
	grid_fx.apply_terrain_preset("baiguling_ridge", {})
	var grave_cnt := 0
	for cv in grid_fx.cells:
		if (cv as Cell).terrain_type == TerrainRule.TerrainType.GRAVE: grave_cnt += 1
	grid_fx.get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.GRAVE)
	fx.active_route_id = "bone_banner"
	# Residual webs in a different lane may not cancel white-bone purification.
	fx.webbed_cells[Vector2i(5,0)] = true
	var fake_bomb := Node2D.new(); fake_bomb.set_script(load("res://scripts/plants/plant_base.gd")); fake_bomb.set("grid_pos", Vector2i(6, 2))
	fake_bomb.position = grid_fx.grid_to_world(2, 6)
	var purified := EndingBiomeFxOps.on_ash_exploded(fx, fake_bomb, "row_flame", 150.0)
	_ok(r, grid_fx.get_cell(2,6).terrain_type == TerrainRule.TerrainType.GRASS and fx.webbed_cells.has(Vector2i(5,0)), "白骨 Ridge：异道残余蛛网不再阻止火爆辣椒净化墓碑")
	fake_bomb.queue_free()
	grid_fx.apply_terrain_preset("scorch_roof", {})
	var lava_cnt := 0
	for cv in grid_fx.cells:
		if (cv as Cell).terrain_type == TerrainRule.TerrainType.LAVA_TILE: lava_cnt += 1
	var pot_pd := dr.call("get_plant", "flower_pot") as PlantData
	var pot_p := Node2D.new(); pot_p.set_script(load("res://scripts/plants/plant_base.gd")); pot_p.set("plant_data", pot_pd)
	var pea_pd := dr.call("get_plant", "peashooter") as PlantData
	var pea_p := Node2D.new(); pea_p.set_script(load("res://scripts/plants/plant_base.gd")); pea_p.set("plant_data", pea_pd); pea_p.set("grid_pos", Vector2i(3, 2))
	grid_fx.get_cell(2, 3).carrier_plant = pot_p
	var pot_ok := EndingBiomeRules.has_flower_pot_under(pea_p, grid_fx)
	var lan_pd := dr.call("get_plant", "plantern") as PlantData
	var lan_p := Node2D.new(); lan_p.set_script(load("res://scripts/plants/plant_base.gd")); lan_p.set("plant_data", lan_pd); lan_p.set("is_active", true)
	grid_fx.get_cell(2, 2).current_plant = lan_p
	var web_imm_ok := EndingBiomeRules.is_web_immune(pea_p, grid_fx)
	pot_p.queue_free(); pea_p.queue_free(); lan_p.queue_free()
	gm_stub.queue_free()
	await r.get_tree().process_frame
	_ok(r, w_added == 3 and w_burned >= 1 and skull_n == 1 and em_n == 2 and prot_ok,
		"EndingBattleFX: 千丝网生成与焚丝、墓冢起尸、余烬雨队列与保护伞挡焰全部生效",
		"w=%d/%d skull=%d em=%d prot=%s" % [w_added, w_burned, skull_n, em_n, str(prot_ok)])
	var bn_spawn_ok := bn_has_tag and grave_cnt >= 6 and purified >= 1
	var bg_ok := "pansidong" in str(bg_sp["path"]) and "baiguling" in str(bg_bn["path"]) and "roof_night" in str(bg_rf["path"])
	var wx_ok := not (str(wx_sp["primary"]) in ["rain", "blizzard", "hail", "heatwave"]) and not (str(wx_rf["primary"]) in ["rain", "blizzard"])
	_ok(r, bg_ok and wx_ok and tod_pick == "scorch_roof" and digger_ban and bn_spawn_ok and lava_cnt == 3 and pot_ok and web_imm_ok,
		"结局地图/植物/僵尸深度协同: 背景保留、气候约束、白骨池标签、禁矿工、破冢/花盆/路灯花均生效",
		"bg=%s wx=%s tod=%s ban=%s bn=%s lava=%d pot=%s lan=%s" % [str(bg_ok), str(wx_ok), tod_pick, str(digger_ban), str(bn_spawn_ok), lava_cnt, str(pot_ok), str(web_imm_ok)])
	rd.call("reset_run")


class _MockBattleHost extends Node2D:
	var grid_manager: GridManager = null
	var zombie_spawner: Node = null
	var hud: Node = null


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
