extends RefCounted
class_name StackedPlantHpSuite

## A+ v1.0 多植物堆叠血条与格子级统一详情卡专项验收（22 项）


static func run(r: Node) -> void:
	PlatformProfile.reset_override()
	PvzOptionsStyleHelper.set_plant_hp_bar_visible(true, r.get_tree())
	RunData.start_brain_run("ocd", ["sunflower", "flower_pot", "pumpkin", "lily_pad", "winter_melon", "peashooter", "cob_cannon", "giant_wallnut"], "day_frontyard", "normal", 202630)
	var gm: GameManager = await r.call("_spawn_game")
	gm.game_state = GameManager.GameState.PLAYING
	if gm.zombie_spawner != null:
		gm.zombie_spawner.set_process(false)
	if gm.wave_director != null:
		gm.wave_director.set_process(false)
	await r.get_tree().process_frame
	await r.get_tree().process_frame

	await _test_single_and_three_layer_bars(r, gm)
	await _test_critical_regen_and_shields(r, gm)
	await _test_tools_crests_and_edges(r, gm)
	await _test_roof_waterpark_and_boundaries(r, gm)
	await _test_multicell_and_options(r, gm)
	await _test_inspect_interactions_and_churn(r, gm)
	await _test_composite_overhaul_extra(r, gm)

	PvzOptionsStyleHelper.set_plant_hp_bar_visible(true, r.get_tree())
	PlatformProfile.reset_override()
	await r.call("_free_game", gm)
	RunData.reset_run()


static func _place(gm: GameManager, pid: String, row: int, col: int, star: int = 1) -> PlantBase:
	var pd: PlantData = DataRegistry.get_plant(pid)
	var path := "res://scenes/plants/%s.tscn" % pid
	if pd == null or not ResourceLoader.exists(path):
		return null
	var p: PlantBase = (load(path) as PackedScene).instantiate() as PlantBase
	if pid in ["cob_cannon", "giant_wallnut", "winter_melon"]:
		p.set_meta("bypass_upgrade_req", true)
	p.setup(pd, star, gm.grid_manager.get_terrain_at(row, col), 0)
	if gm.grid_manager.place_plant(p, row, col):
		gm.add_child(p)
		p.set_process(false)
		return p
	p.queue_free()
	return null


static func _test_single_and_three_layer_bars(r: Node, gm: GameManager) -> void:
	# 1. 花盆 + 向日葵，仅向日葵受伤 -> 1 条绿条、1 枚主植物盾牌、无 HoverInfoStrip
	var pot1 := _place(gm, "flower_pot", 1, 1, 4)
	var sun1 := _place(gm, "sunflower", 1, 1, 2)
	var c1 := gm.grid_manager.get_cell(1, 1)
	sun1.take_damage(sun1.max_effective_health * 0.20)
	CellStackPlate.sync_cell(c1)
	var plate1 := c1.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	await r.get_tree().process_frame
	var rects1 := plate1.get_rendered_bar_rects() if plate1 != null else []
	var sun1_crest := sun1.get_node_or_null("LevelCrest") as Control
	var pot1_crest := pot1.get_node_or_null("LevelCrest") as Control
	var no_strip := (sun1.get_node_or_null("HoverInfoStrip") == null or not (sun1.get_node_or_null("HoverInfoStrip") as Control).visible)
	var ok1 := rects1.size() == 1 and str(rects1[0]["slot"]) == "main" and (not sun1.health_bar.visible) and (not pot1.health_bar.visible) \
		and (sun1_crest != null and sun1_crest.visible) and (pot1_crest == null or not pot1_crest.visible) and no_strip
	r.call("_ok", ok1, "STACK-01: 花盆+向日葵仅向日葵受伤时1条主条+唯一主盾牌+无旧悬浮条", "rects=%d strip=%s" % [rects1.size(), str(no_strip)])

	# 2. 睡莲 + 冰瓜 + 南瓜头，仅南瓜头受伤 -> 1 条琥珀金条
	var c2 := gm.grid_manager.get_cell(2, 2)
	c2.set_terrain_type(TerrainRule.TerrainType.WATER)
	var lily2 := _place(gm, "lily_pad", 2, 2, 3)
	var melon2 := _place(gm, "winter_melon", 2, 2, 4)
	var pk2 := _place(gm, "pumpkin", 2, 2, 2)
	pk2.take_damage(pk2.max_effective_health * 0.25)
	CellStackPlate.sync_cell(c2)
	var plate2 := c2.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	await r.get_tree().process_frame
	var rects2 := plate2.get_rendered_bar_rects() if plate2 != null else []
	r.call("_ok", rects2.size() == 1 and str(rects2[0]["slot"]) == "shell",
		"STACK-02: 三层仅南瓜头受伤只显示1条护壳血条", "rects=%d slot=%s" % [rects2.size(), str(rects2[0]["slot"]) if rects2.size() > 0 else ""])

	# 3. 三层同时受伤（PC content<=11/visual<=13，Mobile content<=12/visual<=14）且按 shell -> main -> carrier 顺序
	melon2.take_damage(melon2.max_effective_health * 0.30)
	lily2.take_damage(lily2.max_effective_health * 0.30)
	CellStackPlate.sync_cell(c2)
	await r.get_tree().process_frame
	var rects3_pc := plate2.get_rendered_bar_rects()
	var pc_h := plate2.get_total_height()
	var pc_vh := plate2.get_visual_height()
	var order_ok := rects3_pc.size() == 3 and str(rects3_pc[0]["slot"]) == "shell" and str(rects3_pc[1]["slot"]) == "main" and str(rects3_pc[2]["slot"]) == "carrier"
	PlatformProfile.set_mobile_preview(true)
	CellStackPlate.sync_cell(c2)
	await r.get_tree().process_frame
	var mob_h := plate2.get_total_height()
	var mob_vh := plate2.get_visual_height()
	PlatformProfile.reset_override()
	CellStackPlate.sync_cell(c2)
	r.call("_ok", order_ok and pc_h <= 11.0 and pc_vh <= 13.0 and mob_h <= 12.0 and mob_vh <= 14.0,
		"STACK-03: 一体式三层排序准确且内容/含框高PC<=11/13px、移动<=12/14px", "order=%s pc=%.1f/%.1f mob=%.1f/%.1f" % [str(order_ok), pc_h, pc_vh, mob_h, mob_vh])


static func _test_critical_regen_and_shields(r: Node, gm: GameManager) -> void:
	# 4. 花盆剩 10% 生命，主植物与南瓜头满血 -> 仅 1 条花盆条，独立身份色块 + 锁定 100% 不透明度
	var c4 := gm.grid_manager.get_cell(1, 3)
	var pot4 := _place(gm, "flower_pot", 1, 3, 1)
	var sun4 := _place(gm, "sunflower", 1, 3, 1)
	var pk4 := _place(gm, "pumpkin", 1, 3, 4)
	pot4.current_health = pot4.max_effective_health * 0.10
	pot4.set_meta("_hp_bar_idle_t", 5.0)
	CellStackPlate.sync_cell(c4)
	await r.get_tree().process_frame
	var plate4 := c4.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var rects4 := plate4.get_rendered_bar_rects() if plate4 != null else []
	var ok4 := rects4.size() == 1 and str(rects4[0]["slot"]) == "carrier" and str(rects4[0]["tier"]) == "critical" \
		and bool(rects4[0]["has_crit_icon"]) and is_equal_approx(float(rects4[0]["alpha"]), 1.0) \
		and (rects4[0]["color"] as Color).b > (rects4[0]["color"] as Color).r
	r.call("_ok", ok4, "STACK-04: 载体10%濒危时湖天蓝独立色相+内置菱形微标+锁定100%", "rects=%d" % rects4.size())

	# 5. 4★ 南瓜头回满血后血条消失，其余条底边锚点不变
	var base_bottom := plate4.get_anchor_bottom_y()
	pk4.current_health = pk4.max_effective_health * 0.60
	CellStackPlate.sync_cell(c4)
	await r.get_tree().process_frame
	var bottom_with_2 := plate4.get_anchor_bottom_y()
	var n_with_2 := plate4.get_rendered_bar_rects().size()
	pk4.current_health = pk4.max_effective_health
	CellStackPlate.sync_cell(c4)
	await r.get_tree().process_frame
	var bottom_after := plate4.get_anchor_bottom_y()
	var n_after := plate4.get_rendered_bar_rects().size()
	r.call("_ok", n_with_2 == 2 and n_after == 1 and is_equal_approx(base_bottom, bottom_with_2) and is_equal_approx(base_bottom, bottom_after),
		"STACK-05: 护壳回满消失后底边锚点稳定不动", "n=%d->%d y=%.1f/%.1f/%.1f" % [n_with_2, n_after, base_bottom, bottom_with_2, bottom_after])

	# 6. 睡莲水膜盾吸伤不误扣本体、不重置 _hp_bar_idle_t、详情卡仅在睡莲行显示一次
	var c6 := gm.grid_manager.get_cell(2, 4)
	c6.set_terrain_type(TerrainRule.TerrainType.WATER)
	var lily6 := _place(gm, "lily_pad", 2, 4, 4)
	var pea6 := _place(gm, "peashooter", 2, 4, 2)
	pea6.set_meta("_hp_bar_idle_t", 4.0)
	var hp_before := pea6.current_health
	var sh_before := float(lily6.get("carrier_shield_hp"))
	pea6.take_damage(40.0)
	var idle_after := float(pea6.get_meta("_hp_bar_idle_t", 0.0))
	var sh_after := float(lily6.get("carrier_shield_hp"))
	var dc6 := CellPlantDetailCard.get_or_create(gm.hud, gm)
	dc6.show_for_cell(gm, c6, true)
	var full_txt6 := _collect_labels_text(dc6)
	var shield_count := full_txt6.count("水膜盾")
	r.call("_ok", is_equal_approx(pea6.current_health, hp_before) and sh_after < sh_before and idle_after >= 3.9 and shield_count == 1,
		"STACK-06: 睡莲水膜盾吸伤不扣本体/不重置受伤计时/详情卡仅显示一次", "hp=%.1f/%.1f sh=%.1f->%.1f cnt=%d" % [hp_before, pea6.current_health, sh_before, sh_after, shield_count])

	# 7. 催化液自爆倒计时 / 骨胶盾 / 根盾在详情卡实时显示
	pea6.set_meta(LawnPotionPlantFx.META_POISONED, IZombiePotionCatalog.CATALYST)
	pea6.set_meta(LawnPotionPlantFx.META_CATALYST_END_MS, BattleClock.now_ms() + 4200)
	pea6.set_meta("_root_brace_shield", 120.0)
	dc6.show_for_cell(gm, c6, true)
	var txt7 := _collect_labels_text(dc6)
	dc6.hide_immediate()
	r.call("_ok", ("催化" in txt7) and ("自爆" in txt7) and ("根盾 120" in txt7),
		"STACK-07: 详情卡实时展示催化自爆倒计时与根盾", "txt=%s" % txt7.left(80))
	gm.grid_manager.remove_plant(1, 3, sun4)
	sun4.queue_free()


static func _test_tools_crests_and_edges(r: Node, gm: GameManager) -> void:
	# 8 & 9. 铲子与手套悬停高亮实际操作层（主植物优先于南瓜头与载体），铲除主植物后盾牌切给剩余层
	var c8 := gm.grid_manager.get_cell(1, 5)
	var pot8 := _place(gm, "flower_pot", 1, 5, 3)
	var sun8 := _place(gm, "sunflower", 1, 5, 2)
	var pk8 := _place(gm, "pumpkin", 1, 5, 4)
	var ic := gm.placement_preview._inspect_ctrl
	var sh_name := ic.sync_tool_highlight(gm, true, false, false, true, Vector2i(5, 1))
	var hl_ok: bool = sun8.tint_comp.has_factor("tool_target") and (not pk8.tint_comp.has_factor("tool_target")) and sh_name == sun8.plant_data.plant_name
	var mv_name := ic.sync_tool_highlight(gm, false, true, false, true, Vector2i(5, 1))
	ic.clear_tool_highlight()
	r.call("_ok", hl_ok and mv_name == sun8.plant_data.plant_name and (not sun8.tint_comp.has_factor("tool_target")),
		"STACK-08: 铲子与手套仅高亮实际目标层且移开清除", "sh=%s mv=%s" % [sh_name, mv_name])

	gm.grid_manager.remove_plant(1, 5, sun8)
	sun8.queue_free()
	CellStackPlate.sync_cell(c8)
	await r.get_tree().process_frame
	var pk8_crest := pk8.get_node_or_null("LevelCrest") as Control
	var pot8_crest := pot8.get_node_or_null("LevelCrest") as Control
	r.call("_ok", (pk8_crest != null and pk8_crest.visible) and (pot8_crest == null or not pot8_crest.visible),
		"STACK-09: 铲除主植物后唯一等阶盾牌切给南瓜头", "")

	# 12. 极简叠种 + 4★花盆+1★向日葵不误显盾牌4
	var c12 := gm.grid_manager.get_cell(3, 1)
	var pot12 := _place(gm, "flower_pot", 3, 1, 4)
	var sun12 := _place(gm, "sunflower", 3, 1, 1)
	sun12.set_meta("minimalist_stacks", 2)
	sun12.refresh_tier_badges()
	CellStackPlate.sync_cell(c12)
	await r.get_tree().process_frame
	var pot12_c := pot12.get_node_or_null("LevelCrest") as Control
	var sun12_c := sun12.get_node_or_null("LevelCrest") as Control
	var dc12 := CellPlantDetailCard.get_or_create(gm.hud, gm)
	dc12.show_for_cell(gm, c12, true)
	var txt12 := _collect_labels_text(dc12)
	dc12.hide_immediate()
	r.call("_ok", (pot12_c == null or not pot12_c.visible) and (sun12_c == null or not sun12_c.visible) and ("叠种×2" in txt12),
		"STACK-12: 4★载体+1★主植不误显4，详情卡保留极简叠种×2", "txt=%s" % txt12.left(60))

	# 11. 第 1/5 路与左右边缘详情卡不超屏、不压目标格中心
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(80.0, 0.0, 0.0, 0.0)
	var edge_ok := true
	for gp_e: Vector2i in [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 4), Vector2i(8, 4)]:
		var ce := gm.grid_manager.get_cell(gp_e.y, gp_e.x)
		var pe := _place(gm, "peashooter", gp_e.y, gp_e.x, 2)
		var dce := CellPlantDetailCard.get_or_create(gm.hud, gm)
		dce.show_for_cell(gm, ce, true)
		var cr := Rect2(dce.position, dce.size)
		var vsz := gm.get_viewport().get_visible_rect().size
		if cr.position.x < 79.0 or cr.end.x > vsz.x + 1.0 or cr.position.y < 0.0 or cr.end.y > vsz.y + 1.0:
			edge_ok = false
		dce.hide_immediate()
		if pe != null: gm.grid_manager.remove_plant(gp_e.y, gp_e.x, pe); pe.queue_free()
	PlatformProfile.reset_override()
	r.call("_ok", edge_ok, "STACK-11: 四角边缘格详情卡自动避让且不越屏", "")


static func _test_roof_waterpark_and_boundaries(r: Node, gm: GameManager) -> void:
	# 10. 屋顶左坡 + 水上乐园 Row 3->4 (89px 紧凑行距) 三向 min(...) 安全距
	var saved_roof := gm.grid_manager.is_roof_layout
	var saved_wp: bool = gm.grid_manager.has_meta(WaterUnitVisualHelper.WATERPARK_META)
	gm.grid_manager.is_roof_layout = true
	gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var c_r3 := gm.grid_manager.get_cell(3, 0)
	var c_r4 := gm.grid_manager.get_cell(4, 0)
	var m_wp := CellStackLayoutHelper.compute_composite_metrics(["shell", "main", "carrier"], true, true, true)
	var info_wp := CellStackLayoutHelper.compute_safe_bottom_anchor(c_r3, gm.grid_manager, float(m_wp["outer_left"]), float(m_wp["outer_right"]), true)
	var metrics_wp := CellStackLayoutHelper.compute_composite_metrics(["shell", "main", "carrier"], true, bool(info_wp["compact_row"]), true)
	var wp_outer_bottom := c_r3.position.y + float(info_wp["anchor_bottom_y"]) + 1.0
	var r4_plant_top := c_r4.position.y + CellStackLayoutHelper.get_cell_crest_top_offset(true)
	gm.grid_manager.remove_meta(WaterUnitVisualHelper.WATERPARK_META)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var c_roof0 := gm.grid_manager.get_cell(1, 0)
	var info_roof := CellStackLayoutHelper.compute_safe_bottom_anchor(c_roof0, gm.grid_manager, float(m_wp["outer_left"]), float(m_wp["outer_right"]), true)
	gm.grid_manager.is_roof_layout = saved_roof
	if saved_wp: gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var ok10 := bool(info_wp["compact_row"]) and float(metrics_wp["content_h"]) <= 10.0 and wp_outer_bottom <= (r4_plant_top - 1.9) and (float(info_roof["anchor_bottom_y"]) + 1.0) <= 36.5
	r.call("_ok", ok10, "STACK-10: 水上乐园89px紧凑行距含框底边<=下排顶-2px且内容<=10px", "wp_b=%.1f r4_t=%.1f h=%.1f rf=%.1f" % [wp_outer_bottom, r4_plant_top, float(metrics_wp["content_h"]), float(info_roof["anchor_bottom_y"]) + 1.0])

	# 18. 连续区间边界 33.4% / 33.3% / 15.1% / 15% / 1 HP
	var t_334 := CellStackLayoutHelper.compute_hp_tier(33.4, 100.0)
	var t_333 := CellStackLayoutHelper.compute_hp_tier(33.3, 100.0)
	var t_151 := CellStackLayoutHelper.compute_hp_tier(15.1, 100.0)
	var t_150 := CellStackLayoutHelper.compute_hp_tier(15.0, 100.0)
	var t_1hp := CellStackLayoutHelper.compute_hp_tier(1.0, 300.0)
	var a_low_mob := CellStackLayoutHelper.compute_layer_alpha(t_333, 4.0, true, false)
	var a_crit_pc := CellStackLayoutHelper.compute_layer_alpha(t_150, 9.0, false, false)
	r.call("_ok", t_334 == "medium" and t_333 == "low" and t_151 == "low" and t_150 == "critical" and t_1hp == "critical" and is_equal_approx(a_low_mob, 0.90) and is_equal_approx(a_crit_pc, 1.0),
		"STACK-18: 连续生命阈值33.4/33.3/15.1/15/1HP分段与透明度精准", "tiers=%s,%s,%s,%s,%s" % [t_334, t_333, t_151, t_150, t_1hp])


static func _test_multicell_and_options(r: Node, gm: GameManager) -> void:
	# 13 & 21. 玉米加农炮保留宽血条、装填条与自动按钮不撞左右载体血条；巨坚果滚动隐藏 LevelCrest
	var cob_l := gm.grid_manager.get_cell(4, 2)
	var cob_r := gm.grid_manager.get_cell(4, 3)
	var pot_l := _place(gm, "flower_pot", 4, 2, 1)
	var pot_r := _place(gm, "flower_pot", 4, 3, 1)
	var cob := _place(gm, "cob_cannon", 4, 2, 3) as CobCannon
	if cob != null:
		pot_l.current_health = pot_l.max_effective_health * 0.5
		pot_r.current_health = pot_r.max_effective_health * 0.5
		CellStackPlate.sync_cell(cob_l); CellStackPlate.sync_cell(cob_r)
		cob._reload_bar.visible = true
		await r.get_tree().process_frame
		var pl_l := cob_l.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
		var pl_r := cob_r.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
		var rbar := Rect2(cob.position + cob._reload_bar.position, cob._reload_bar.size)
		var abtn := Rect2(cob.position + cob._auto_btn.position, cob._auto_btn.size)
		var no_overlap := true
		var dbg_ov := ""
		for pl: CellStackPlate in [pl_l, pl_r]:
			if pl != null:
				for br: Dictionary in pl.get_rendered_bar_rects():
					var gr: Rect2 = br["global_rect"]
					if gr.intersects(rbar) or gr.intersects(abtn):
						no_overlap = false
						dbg_ov += " gr=%s rb=%s ab=%s" % [str(gr), str(rbar), str(abtn)]
		var dc_mc := CellPlantDetailCard.get_or_create(gm.hud, gm)
		dc_mc.show_for_cell(gm, cob_r, true)
		var mc_txt := _collect_labels_text(dc_mc)
		dc_mc.hide_immediate()
		r.call("_ok", cob.health_bar.size.x > 100.0 and no_overlap and mc_txt.count("加农炮") == 1,
			"STACK-13/21: 玉米加农炮保留宽血条且左右载体不撞装填条/按钮，详情去重", "ov_ok=%s txt_cnt=%d%s" % [str(no_overlap), mc_txt.count("加农炮"), dbg_ov])
		gm.grid_manager.remove_plant(4, 2, cob); cob.queue_free()

	var gn := _place(gm, "giant_wallnut", 0, 5, 3) as GiantWallNut
	if gn != null:
		gn.start_rolling()
		var gn_crest := gn.get_node_or_null("LevelCrest") as Control
		r.call("_ok", gn_crest == null or not gn_crest.visible, "STACK-13b: 巨坚果滚压显式隐藏 LevelCrest", "")
		gn.queue_free()

	# 14. 设置页关闭植物血条时单株与堆叠全部隐藏
	var c14 := gm.grid_manager.get_cell(1, 1)
	PvzOptionsStyleHelper.set_plant_hp_bar_visible(false, gm.get_tree())
	await r.get_tree().process_frame
	var pl14 := c14.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var dc14 := CellPlantDetailCard.get_or_create(gm.hud, gm)
	dc14.show_for_cell(gm, c14, true)
	var card_still_ok := dc14.visible and ("向日葵" in _collect_labels_text(dc14))
	var pl14_hid := (pl14 == null or not pl14.visible)
	dc14.hide_immediate()
	PvzOptionsStyleHelper.set_plant_hp_bar_visible(true, gm.get_tree())
	r.call("_ok", pl14_hid and card_still_ok, "STACK-14: 关闭植物血条开关全隐但详情卡仍可用", "pl_hid=%s card_ok=%s txt=%s" % [str(pl14_hid), str(card_still_ok), _collect_labels_text(dc14).left(40)])


static func _test_inspect_interactions_and_churn(r: Node, gm: GameManager) -> void:
	# 16 & 17. 堆叠->单株->重新堆叠无双血条/计时连续；原生隐藏后 3s 仍继续淡化
	var c16 := gm.grid_manager.get_cell(0, 2)
	var pot16 := _place(gm, "flower_pot", 0, 2, 1)
	var pea16 := _place(gm, "peashooter", 0, 2, 2)
	pea16.take_damage(pea16.max_effective_health * 0.30)
	CellStackPlate.sync_cell(c16)
	var hidden_ok := not pea16.health_bar.visible
	for _i: int in range(16):
		UnitLevelPlate.tick_bar_fade(pea16, 0.2)
	var idle_ok := float(pea16.get_meta("_hp_bar_idle_t", 0.0)) >= 3.1
	gm.grid_manager.remove_plant(0, 2, pot16); pot16.queue_free()
	CellStackPlate.sync_cell(c16)
	await r.get_tree().process_frame
	var pl_c16 := c16.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var solo_ok: bool = pea16.health_bar.visible and (pl_c16 == null or not pl_c16.visible)
	var pot16b := _place(gm, "flower_pot", 0, 2, 1)
	CellStackPlate.sync_cell(c16)
	await r.get_tree().process_frame
	var pl_c16b := c16.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var restack_ok: bool = (not pea16.health_bar.visible) and (pl_c16b != null and pl_c16b.visible) and float(pea16.get_meta("_hp_bar_idle_t", 0.0)) >= 3.1
	r.call("_ok", hidden_ok and idle_ok and solo_ok and restack_ok,
		"STACK-16/17: 原生隐藏仍累计淡化且堆叠<->单株无双血条/计时连续", "hid=%s idl=%s solo=%s re=%s" % [str(hidden_ok), str(idle_ok), str(solo_ok), str(restack_ok)])

	# 15 & 19 & 20. 普通草地长按、真实 PlacementPreview._process() 不提前取消、PC 悬停->长按不闪烁
	var pp := gm.placement_preview
	var ic := pp._inspect_ctrl
	var lp: Dictionary = pp._lp
	var gp_grass := Vector2i(2, 0)
	var wp_grass := gm.grid_manager.grid_to_world(0, 2)
	# (19) 普通草地有植物也启动长按
	ic.begin_empty_press(lp, gm, gp_grass, wp_grass, wp_grass)
	var started_on_grass := bool(lp.get("active", false)) and bool(lp.get("is_plant", false))
	# (15) 调真实 _update_preview_state() 验证空手不会取消 _lp
	pp._update_preview_state()
	var survived_preview := bool(lp.get("active", false))
	ic.tick_empty_hand(lp, gm, 0.36, wp_grass, PlacementPreview.LONG_PRESS_DURATION, 1)
	var card_opened := CellPlantDetailCard.find_in_hud(gm.hud) != null and CellPlantDetailCard.find_in_hud(gm.hud).visible
	# (20) PC 同格已因悬停开卡时按下延长持有，不新建/不闪烁
	var card_ref := CellPlantDetailCard.find_in_hud(gm.hud)
	ic.begin_empty_press(lp, gm, gp_grass, wp_grass, wp_grass)
	var same_card := CellPlantDetailCard.find_in_hud(gm.hud) == card_ref and card_ref.visible
	PlatformProfile.set_mobile_preview(true)
	ic.cancel_press(lp, gm)
	var mob_keep_ok := card_ref.visible and card_ref._release_timer >= 2.4
	card_ref.hide_immediate()
	PlatformProfile.reset_override()
	r.call("_ok", started_on_grass and survived_preview and card_opened and same_card and mob_keep_ok,
		"STACK-15/19/20: 普通草地长按+预览不取消+单卡延长持有+松手保留2.5s", "g=%s s=%s o=%s same=%s mk=%s" % [str(started_on_grass), str(survived_preview), str(card_opened), str(same_card), str(mob_keep_ok)])

	# 20b. PC 空手悬停 0.12s 不弹、0.22s 弹出；移动端忽略模拟悬停 0.30s 不弹
	ic._reset_hover(gm.hud)
	if CellPlantDetailCard.find_in_hud(gm.hud) != null:
		CellPlantDetailCard.find_in_hud(gm.hud).hide_immediate()
	PlatformProfile.reset_override()
	ic.tick_empty_hand(lp, gm, 0.01, wp_grass, PlacementPreview.LONG_PRESS_DURATION, 0)
	ic.tick_empty_hand(lp, gm, 0.12, wp_grass, PlacementPreview.LONG_PRESS_DURATION, 0)
	var pc_no_early := CellPlantDetailCard.find_in_hud(gm.hud) == null or not CellPlantDetailCard.find_in_hud(gm.hud).visible
	ic.tick_empty_hand(lp, gm, 0.10, wp_grass, PlacementPreview.LONG_PRESS_DURATION, 0)
	var pc_dwell_ok := CellPlantDetailCard.find_in_hud(gm.hud) != null and CellPlantDetailCard.find_in_hud(gm.hud).visible
	ic._reset_hover(gm.hud)
	if CellPlantDetailCard.find_in_hud(gm.hud) != null:
		CellPlantDetailCard.find_in_hud(gm.hud).hide_immediate()
	PlatformProfile.set_mobile_preview(true)
	ic.tick_empty_hand(lp, gm, 0.30, wp_grass, PlacementPreview.LONG_PRESS_DURATION, 0)
	var mob_hover_ignored := CellPlantDetailCard.find_in_hud(gm.hud) == null or not CellPlantDetailCard.find_in_hud(gm.hud).visible
	PlatformProfile.reset_override()
	r.call("_ok", pc_no_early and pc_dwell_ok and mob_hover_ignored,
		"STACK-20b: PC悬停0.2s弹卡且移动端忽略模拟鼠标hover", "early=%s open=%s mob_ign=%s" % [str(pc_no_early), str(pc_dwell_ok), str(mob_hover_ignored)])

	# 8b. 真实 move_plant_with_carrier 移走主植物立即刷新原格与新格血条/盾牌
	var dst_c := gm.grid_manager.get_cell(0, 4)
	var dst_pot := _place(gm, "flower_pot", 0, 4, 1)
	var moved_ok := CarrierHelper.move_plant_with_carrier(gm.grid_manager, pea16, Vector2i(2, 0), Vector2i(4, 0))
	await r.get_tree().process_frame
	var src_plate := c16.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var dst_plate := dst_c.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var src_refreshed := (src_plate == null or not src_plate.visible)
	var dst_refreshed := (dst_plate != null and dst_plate.visible) and (not pea16.health_bar.visible)
	r.call("_ok", moved_ok and src_refreshed and dst_refreshed,
		"STACK-08b: 手套实际移走主植物后原格与新格血条组立即刷新", "mv=%s src=%s dst=%s" % [str(moved_ok), str(src_refreshed), str(dst_refreshed)])

	# 22. 多次清理无残留引用
	gm.grid_manager.remove_plant(0, 2, pot16b); pot16b.queue_free()
	gm.grid_manager.remove_plant(0, 4, dst_pot); dst_pot.queue_free()
	gm.grid_manager.remove_plant(0, 4, pea16); pea16.queue_free()
	CellStackPlate.sync_cell(c16)
	CellStackPlate.sync_cell(dst_c)
	await r.get_tree().process_frame
	var card_fin := CellPlantDetailCard.find_in_hud(gm.hud)
	r.call("_ok", card_fin == null or not card_fin.visible, "STACK-22: 植物全清后无残留详情卡或失效引用", "")


static func _collect_labels_text(root: Node) -> String:
	var out: Array[String] = []
	if root is Label:
		out.append((root as Label).text)
	for ch: Node in root.get_children():
		out.append(_collect_labels_text(ch))
	return " ".join(out)


static func _test_composite_overhaul_extra(r: Node, gm: GameManager) -> void:
	# STACK-23: 高阶单株受伤 -> 左下盾牌与血条不重叠（PC & Mobile）
	var s23_ok := true
	var p23 := _place(gm, "peashooter", 4, 6, 4)
	p23.take_damage(p23.max_effective_health * 0.30)
	for mob_flag: bool in [false, true]:
		PlatformProfile.set_mobile_preview(mob_flag)
		UnitLevelPlate.sync_plant_plate(p23, true, true)
		var cr := p23.get_node_or_null("LevelCrest") as Control
		var cr_r := Rect2(cr.position, cr.size)
		var hb_r := Rect2(p23.health_bar.position, p23.health_bar.size)
		if cr_r.intersects(hb_r):
			s23_ok = false
	PlatformProfile.reset_override()
	gm.grid_manager.remove_plant(4, 6, p23); p23.queue_free()
	r.call("_ok", s23_ok, "STACK-23: 高阶单株脚底盾牌与血条PC/移动均不重叠", "")

	# STACK-24: 三层同时10%生命 -> 橙/红/蓝独立色相可辨
	var c24 := gm.grid_manager.get_cell(0, 6)
	var pot24 := _place(gm, "flower_pot", 0, 6, 1)
	var pea24 := _place(gm, "peashooter", 0, 6, 3)
	var pk24 := _place(gm, "pumpkin", 0, 6, 2)
	pot24.current_health = pot24.max_effective_health * 0.10
	pea24.current_health = pea24.max_effective_health * 0.10
	pk24.current_health = pk24.max_effective_health * 0.10
	CellStackPlate.sync_cell(c24)
	await r.get_tree().process_frame
	var pl24 := c24.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var rs24 := pl24.get_rendered_bar_rects() if pl24 != null else []
	var col_s := rs24[0]["color"] as Color if rs24.size() == 3 else Color.BLACK
	var col_m := rs24[1]["color"] as Color if rs24.size() == 3 else Color.BLACK
	var col_c := rs24[2]["color"] as Color if rs24.size() == 3 else Color.BLACK
	var s24_ok := rs24.size() == 3 and (col_s.r > col_s.b and col_s.g > col_s.b) and (col_m.r > col_m.g * 1.8) and (col_c.b > col_c.r)
	r.call("_ok", s24_ok, "STACK-24: 三层同10%血量呈橙/红/蓝独立色相", "s=%s m=%s c=%s" % [col_s.to_html(false), col_m.to_html(false), col_c.to_html(false)])

	# STACK-25: 必要承载底座25%危急（主植物满血）-> 血槽微标与详情卡⚠一致
	var c25 := gm.grid_manager.get_cell(1, 6)
	c25.set_terrain_type(TerrainRule.TerrainType.WATER)
	var lily25 := _place(gm, "lily_pad", 1, 6, 1)
	var pea25 := _place(gm, "peashooter", 1, 6, 2)
	lily25.current_health = lily25.max_effective_health * 0.25
	CellStackPlate.sync_cell(c25)
	await r.get_tree().process_frame
	var pl25 := c25.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var rs25 := pl25.get_rendered_bar_rects() if pl25 != null else []
	var dc25 := CellPlantDetailCard.get_or_create(gm.hud, gm)
	dc25.show_for_cell(gm, c25, true)
	var txt25 := _collect_labels_text(dc25)
	dc25.hide_immediate()
	var s25_ok := rs25.size() == 1 and str(rs25[0]["tier"]) == "critical" and bool(rs25[0]["has_crit_icon"]) and ("⚠" in txt25)
	r.call("_ok", s25_ok, "STACK-25: 必要底座25%判定危急并同步菱形微标与详情⚠", "")

	# STACK-26: 轻伤增益底座停伤2.8s后自动唤醒隐藏
	var c26 := gm.grid_manager.get_cell(2, 6)
	var pot26 := _place(gm, "flower_pot", 2, 6, 1)
	var pea26 := _place(gm, "peashooter", 2, 6, 1)
	pot26.current_health = pot26.max_effective_health * 0.75
	pea26.current_health = pea26.max_effective_health * 0.50
	pot26.set_meta("_hp_bar_idle_t", 0.0)
	pea26.set_meta("_hp_bar_idle_t", 0.0)
	CellStackPlate.sync_cell(c26)
	var pl26 := c26.get_node_or_null(CellStackPlate.NODE_NAME) as CellStackPlate
	var wake_ok := pl26 != null and pl26.is_processing() and pl26._entries.size() == 2
	pot26.set_meta("_hp_bar_idle_t", 3.0)
	pea26.set_meta("_hp_bar_idle_t", 3.0)
	pl26._process(0.05)
	var hid26_ok := pl26._entries.size() == 1 and str(pl26._entries[0]["slot"]) == "main"
	r.call("_ok", wake_ok and hid26_ok, "STACK-26: 增益底座>65%轻伤停伤3s自动唤醒隐藏", "wake=%s cnt_after=%d" % [str(wake_ok), pl26._entries.size()])

	# STACK-27 & 28: 主植物阵亡后仅剩花盆保持蓝色、仅剩南瓜头保持金橙色
	gm.grid_manager.remove_plant(0, 6, pea24); pea24.queue_free()
	gm.grid_manager.remove_plant(0, 6, pk24); pk24.queue_free()
	CellStackPlate.sync_cell(c24)
	var sb27 := pot24.health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var s27_ok := pot24.health_bar.visible and sb27 != null and sb27.bg_color.b > sb27.bg_color.r
	gm.grid_manager.remove_plant(0, 6, pot24); pot24.queue_free()
	var c28 := gm.grid_manager.get_cell(3, 6)
	var pk28 := _place(gm, "pumpkin", 3, 6, 2)
	pk28.take_damage(pk28.max_effective_health * 0.40)
	CellStackPlate.sync_cell(c28)
	var sb28 := pk28.health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var s28_ok := pk28.health_bar.visible and sb28 != null and sb28.bg_color.r > sb28.bg_color.b and sb28.bg_color.g > sb28.bg_color.b
	r.call("_ok", s27_ok and s28_ok, "STACK-27/28: 单独存活花盆保持蓝色、单独南瓜头保持金橙色", "")

	# STACK-29 / 30 / 31: 满编不跨格([-48,+48]) + 水上乐园末排<=704 + 屋顶坡面
	PlatformProfile.set_mobile_preview(true)
	var m_mob := CellStackLayoutHelper.compute_composite_metrics(["shell", "main", "carrier"], true, false, true)
	var s29_ok := float(m_mob["outer_left"]) >= -48.0 and float(m_mob["outer_right"]) <= 48.0
	var saved_r := gm.grid_manager.is_roof_layout
	var saved_w: bool = gm.grid_manager.has_meta(WaterUnitVisualHelper.WATERPARK_META)
	gm.grid_manager.is_roof_layout = true
	gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var c_wp4 := gm.grid_manager.get_cell(4, 0)
	var inf_wp4 := CellStackLayoutHelper.compute_safe_bottom_anchor(c_wp4, gm.grid_manager, float(m_mob["outer_left"]), float(m_mob["outer_right"]), true)
	var s30_ok := (c_wp4.position.y + float(inf_wp4["anchor_bottom_y"]) + 1.0) <= 704.01
	gm.grid_manager.remove_meta(WaterUnitVisualHelper.WATERPARK_META)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	var c_rf := gm.grid_manager.get_cell(2, 0)
	var inf_rf := CellStackLayoutHelper.compute_safe_bottom_anchor(c_rf, gm.grid_manager, float(m_mob["outer_left"]), float(m_mob["outer_right"]), true)
	var s_mid := RoofLayoutHelper.get_slope_y(c_rf.position.x)
	var max_slope_r := RoofLayoutHelper.ROOF_CELL_H * 0.5 + minf(RoofLayoutHelper.get_slope_y(c_rf.position.x + float(m_mob["outer_left"])) - s_mid, RoofLayoutHelper.get_slope_y(c_rf.position.x + float(m_mob["outer_right"])) - s_mid) - 3.0
	var s31_ok := (float(inf_rf["anchor_bottom_y"]) + 1.0) <= (max_slope_r + 0.01)
	gm.grid_manager.is_roof_layout = saved_r
	if saved_w: gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
	RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
	PlatformProfile.reset_override()
	r.call("_ok", s29_ok and s30_ok and s31_ok, "STACK-29/30/31: 移动端组宽在±48内且水乐末排<=704px与屋顶坡面安全", "ol=%.1f or=%.1f wp4=%.1f rf=%.1f" % [float(m_mob["outer_left"]), float(m_mob["outer_right"]), c_wp4.position.y + float(inf_wp4["anchor_bottom_y"]) + 1.0, float(inf_rf["anchor_bottom_y"]) + 1.0])

	# STACK-32 / 33 / 37: 持南瓜头不误导已套壳格、持花盆匹配真实放置规则、45格扫描零增节点且快速
	var c32_s := gm.grid_manager.get_cell(3, 7)
	var p32_s := _place(gm, "peashooter", 3, 7, 1)
	var pk32 := _place(gm, "pumpkin", 3, 7, 1)
	pk32.take_damage(pk32.max_effective_health * 0.5)
	var c32_u := gm.grid_manager.get_cell(4, 7)
	var p32_u := _place(gm, "peashooter", 4, 7, 1)
	p32_u.take_damage(p32_u.max_effective_health * 0.8)
	var pk_pd := DataRegistry.get_plant("pumpkin")
	var pot_pd := DataRegistry.get_plant("flower_pot")
	var pk_hl := CellStackCardHighlightHelper.get_highlighted_cells(gm.grid_manager, pk_pd)
	var has_shelled := false; var has_urgent := false
	for h: Dictionary in pk_hl:
		var gp_h: Vector2i = h["grid_pos"]
		if gp_h == Vector2i(7, 3): has_shelled = true
		if gp_h == Vector2i(7, 4) and bool(h["urgent"]): has_urgent = true
	var t0 := Time.get_ticks_usec()
	var nc0 := gm.grid_manager.get_child_count()
	var pot_hl := CellStackCardHighlightHelper.get_highlighted_cells(gm.grid_manager, pot_pd)
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var pot_has_existing := false; var pot_has_bare := false
	for h: Dictionary in pot_hl:
		var gp_h: Vector2i = h["grid_pos"]
		if gp_h == Vector2i(6, 2): pot_has_existing = true
		if gp_h == Vector2i(7, 4): pot_has_bare = true
	r.call("_ok", (not has_shelled) and has_urgent and (not pot_has_existing) and pot_has_bare and CellStackCardHighlightHelper.is_supported_card(pot_pd) and gm.grid_manager.get_child_count() == nc0 and elapsed_ms < 50.0,
		"STACK-32/33/37: 持卡高亮排除已套壳残血南瓜与已有载体格且45格扫描零增节点", "sh=%s urg=%s pe=%s pb=%s ms=%.2f" % [str(has_shelled), str(has_urgent), str(pot_has_existing), str(pot_has_bare), elapsed_ms])

	# STACK-34/35: 低血植物滚压状态隐藏盾牌与血条
	var wn35 := _place(gm, "wallnut", 4, 8, 3) as WallNut
	var s35_ok := false
	if wn35 != null:
		wn35.take_damage(wn35.max_effective_health * 0.65)
		UnitLevelPlate.sync_plant_plate(wn35, true, true)
		var r35_cr := wn35.get_node_or_null("LevelCrest") as Control
		var pre_vis := wn35.health_bar.visible and (r35_cr != null and r35_cr.visible)
		wn35.start_rolling()
		UnitLevelPlate.sync_plant_plate(wn35, true, true)
		s35_ok = pre_vis and (not wn35.health_bar.visible) and (r35_cr == null or not r35_cr.visible)
		wn35.queue_free()
	r.call("_ok", s35_ok, "STACK-35: 低血植物滚压状态隐藏盾牌与血条", "")

	for pair: Array in [[1, 6, lily25], [1, 6, pea25], [2, 6, pot26], [2, 6, pea26], [3, 6, pk28], [3, 7, p32_s], [3, 7, pk32], [4, 7, p32_u]]:
		var pl_del := pair[2] as Node
		if is_instance_valid(pl_del):
			gm.grid_manager.remove_plant(int(pair[0]), int(pair[1]), pl_del)
			pl_del.queue_free()
	c25.set_terrain_type(TerrainRule.TerrainType.GRASS)
