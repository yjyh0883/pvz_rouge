extends RefCounted
class_name Pvz12PlantsSuite

## 12 株原版 PvZ1 补完植物回归测试（PVZ12-1 ~ PVZ12-8）

const ALL_12: Array[String] = [
	"cabbage_pult", "gatling_pea", "twin_sunflower", "spikerock", "cactus",
	"scaredy_shroom", "split_pea", "tangle_kelp", "hypno_shroom",
	"grave_buster", "gold_magnet", "coffee_bean",
]


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _make_sandbox(r: Node) -> Dictionary:
	var holder := Node2D.new()
	holder.name = "Pvz12Sandbox"
	r.add_child(holder)
	var grid := GridManager.new()
	holder.add_child(grid)
	await r.get_tree().process_frame
	return {"holder": holder, "grid": grid}


static func _cleanup_sandbox(r: Node, sb: Dictionary) -> void:
	GraveBuster.reset_battle_counter()
	var h := sb.get("holder") as Node
	if h != null and is_instance_valid(h):
		h.queue_free()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func _spawn_plant(parent: Node, pid: String, row: int, col: int, grid: GridManager, star: int = 1) -> PlantBase:
	var dr := parent.get_node("/root/DataRegistry")
	var pd := dr.call("get_plant", pid) as PlantData
	var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p := sc.instantiate() as PlantBase
	p.grid_pos = Vector2i(col, row)
	p.position = grid.grid_to_world(row, col)
	p.setup(pd, star, grid.get_terrain_at(row, col), 0)
	parent.add_child(p)
	grid.place_plant(p, row, col)
	return p


static func _spawn_zombie(parent: Node, zid: String, row: int, pos: Vector2) -> ZombieBase:
	var dr := parent.get_node("/root/DataRegistry")
	var zd := dr.call("get_zombie", zid) as ZombieData
	var sc := load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z := sc.instantiate() as ZombieBase
	z.row = row
	z.position = pos
	z.setup(zd)
	parent.add_child(z)
	return z


static func run(r: Node) -> void:
	print("\n---------- 12株原版 PvZ1 补完植物回归 ----------")
	await _test_data_cards_and_tags(r)
	await _test_cactus_and_split_pea(r)
	await _test_spikerock_and_tangle_kelp(r)
	await _test_grave_buster_and_potion_exempt(r)
	await _test_coffee_bean_overlay_and_auras(r)
	await _test_scaredy_shroom_hide(r)
	await _test_hypno_shroom_charm(r)


static func _test_data_cards_and_tags(r: Node) -> void:
	var dr := r.get_node("/root/DataRegistry")
	var rd := r.get_node("/root/RunData")
	var prev_brain := str(rd.get("selected_brain_id"))
	for pid: String in ALL_12:
		var pd := dr.call("get_plant", pid) as PlantData
		_ok(r, pd != null, "PVZ12-1: 注册植物 " + pid)
		_ok(r, ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid), "PVZ12-1: 场景存在 " + pid)
		_ok(r, ResourceLoader.exists("res://assets/cards/card_%s.png" % pid), "PVZ12-1: 卡面存在 " + pid)
		var sf := VisualAssets.get_plant_frames(pid)
		_ok(r, sf != null and sf.has_animation("idle") and sf.get_frame_count("idle") >= 1, "PVZ12-1: 待机帧存在 " + pid)
	var bad_cards: Array[String] = []
	for pid_v in (dr.call("get_all_plant_ids") as Array):
		var cpid := str(pid_v)
		if cpid == "imitater":
			continue
		var ctex := VisualAssets.get_plant_card_texture(cpid)
		var cimg := ctex.get_image() if ctex != null else null
		if cimg == null:
			bad_cards.append(cpid + ":missing")
			continue
		var cw := cimg.get_width()
		var ch := cimg.get_height()
		var yellow_px := 0
		for py in range(int(ch * 0.80), int(ch * 0.93)):
			for px in range(int(cw * 0.72), int(cw * 0.90)):
				var col := cimg.get_pixel(px, py)
				if col.r > 0.70 and col.g > 0.65 and col.b < 0.50:
					yellow_px += 1
		var top_sat := 0.0; var top_n := 0
		var bot_sat := 0.0; var bot_n := 0
		for py in range(int(ch * 0.12), int(ch * 0.42), 2):
			for px in range(int(cw * 0.15), int(cw * 0.85), 2):
				var col := cimg.get_pixel(px, py)
				if col.a > 0.5: top_sat += col.s; top_n += 1
		for py in range(int(ch * 0.58), int(ch * 0.88), 2):
			for px in range(int(cw * 0.15), int(cw * 0.85), 2):
				var col := cimg.get_pixel(px, py)
				if col.a > 0.5: bot_sat += col.s; bot_n += 1
		var ts := top_sat / float(maxi(1, top_n))
		var bs := bot_sat / float(maxi(1, bot_n))
		if yellow_px < 8 or (ts > 0.12 and bs < 0.06):
			bad_cards.append("%s(y=%d,ts=%.2f,bs=%.2f)" % [cpid, yellow_px, ts, bs])
	_ok(r, bad_cards.is_empty(), "PVZ12-1B: 全库植物卡面均为PC单张种子包(含右下阳光图标、无移动端双拼灰底)", ", ".join(bad_cards))
	var cab := dr.call("get_plant", "cabbage_pult") as PlantData
	_ok(r, cab.sun_cost == 100 and is_equal_approx(cab.attack_damage, 44.0) and cab.lobbed_projectile, "PVZ12-2: 卷心菜方案A面板正确")
	var ts := dr.call("get_plant", "twin_sunflower") as PlantData
	_ok(r, ts.sun_cost == 100 and ts.upgrade_from == "sunflower", "PVZ12-2: 双子向日葵100☀紫卡正确")
	var gm := dr.call("get_plant", "gold_magnet") as PlantData
	_ok(r, not ("producer" in gm.tags) and gm.upgrade_from == "magnet_shroom", "PVZ12-2: 吸金磁无 producer 标签")
	rd.set("selected_brain_id", "warlord")
	_ok(r, not BrainTraitService.is_plant_banned(rd, gm), "PVZ12-2: 战斗狂大脑不禁用吸金磁")
	rd.set("selected_brain_id", prev_brain)
	var sr := dr.call("get_plant", "spikerock") as PlantData
	var gp := dr.call("get_plant", "gatling_pea") as PlantData
	_ok(r, not ("heavy_ordnance" in sr.tags) and not ("heavy_ordnance" in gp.tags), "PVZ12-2: 地刺王/机枪无 heavy_ordnance 标签")
	_ok(r, ToolUpgradeService.get_plant_weight(sr) == ToolUpgradeService.WEIGHT_HEAVY and ToolUpgradeService.get_plant_weight(gp) == ToolUpgradeService.WEIGHT_HEAVY, "PVZ12-2: 地刺王/机枪走重型手套承重")
	var tk := dr.call("get_plant", "tangle_kelp") as PlantData
	var cb := dr.call("get_plant", "coffee_bean") as PlantData
	_ok(r, is_equal_approx(tk.cooldown_time, 28.0) and is_equal_approx(cb.cooldown_time, 20.0), "PVZ12-2: 海草28s/咖啡豆20s冷却正确")


static func _test_cactus_and_split_pea(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var cactus := _spawn_plant(holder, "cactus", 2, 2, grid) as Cactus
	cactus._shoot()
	var found_anti_air := false
	for ch in holder.get_children():
		if ch is ProjectileBase and bool(ch.get_meta("anti_air", false)):
			found_anti_air = true
	_ok(r, found_anti_air, "PVZ12-3: 仙人掌发射防空穿透刺")
	var split := _spawn_plant(holder, "split_pea", 1, 5, grid) as SplitPea
	split._fire_back_shot()
	var found_back_no_air := false
	for ch in holder.get_children():
		if ch is ProjectileBase and (ch as ProjectileBase).custom_dir == Vector2.LEFT and bool(ch.get_meta("no_anti_air", false)):
			found_back_no_air = true
	_ok(r, found_back_no_air, "PVZ12-3: 裂荚后射豌豆禁防空")
	await _cleanup_sandbox(r, sb)


static func _test_spikerock_and_tangle_kelp(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var weed := _spawn_plant(holder, "spikeweed", 2, 3, grid)
	var sr := _spawn_plant(holder, "spikerock", 2, 3, grid) as Spikerock
	_ok(r, sr != null and (not is_instance_valid(weed) or weed.is_queued_for_deletion()), "PVZ12-4: 地刺王可从地刺升级")
	sr.consume_heavy_hit(1)
	_ok(r, sr.is_active and sr.charges == Spikerock.MAX_CHARGES - 1, "PVZ12-4: 地刺王重击只扣1层耐久", "charges=%d" % sr.charges)
	var wc := grid.get_cell(1, 4)
	wc.set_terrain_type(TerrainRule.TerrainType.WATER)
	var tk := _spawn_plant(holder, "tangle_kelp", 1, 4, grid) as TangleKelp
	var z := _spawn_zombie(holder, "basic", 1, grid.grid_to_world(1, 4) + Vector2(30.0, 0.0))
	await r.get_tree().process_frame
	tk._grab(z)
	await r.get_tree().process_frame
	_ok(r, not is_instance_valid(z) or not z.is_active, "PVZ12-4: 缠绕海草拖拽击杀水上僵尸")
	await _cleanup_sandbox(r, sb)


static func _test_grave_buster_and_potion_exempt(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var dr := r.get_node("/root/DataRegistry")
	var gc := grid.get_cell(2, 6)
	gc.set_terrain_type(TerrainRule.TerrainType.GRAVE)
	_ok(r, not LawnPotionService._place_entry(grid, Vector2i(6, 2), IZombiePotionCatalog.RAGE, false, 0.0), "PVZ12-5: grave cannot spawn a potion")
	var gb_pd := dr.call("get_plant", "grave_buster") as PlantData
	_ok(r, CellSlotHelper.can_place_in_cell(gc, gb_pd), "PVZ12-5: 吞碑者可种在墓碑格")
	var gb := _spawn_plant(holder, "grave_buster", 2, 6, grid, 3) as GraveBuster
	_ok(r, bool(gc.get_meta(GraveBuster.META_PROTECTED, false)), "PVZ12-5: 吞碑中墓碑受保护防抢杀")
	_ok(r, not GraveCombatHelper.damage_grave(gc, 999.0), "PVZ12-5: 友军子弹伤害被保护跳过")
	gb._finish_eating()
	_ok(r, gc.terrain_type == TerrainRule.TerrainType.POWER_TILE, "PVZ12-5: 3阶吞碑转永久能量砖")
	_ok(r, not gb.has_meta(LawnPotionService.META_POISONED), "PVZ12-5: grave buster remains unaffected on a grave")
	await _cleanup_sandbox(r, sb)


static func _test_coffee_bean_overlay_and_auras(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var dr := r.get_node("/root/DataRegistry")
	var pea := _spawn_plant(holder, "peashooter", 2, 2, grid)
	var cb_pd := dr.call("get_plant", "coffee_bean") as PlantData
	var c := grid.get_cell(2, 2)
	_ok(r, CellSlotHelper.can_place_in_cell(c, cb_pd), "PVZ12-6: 咖啡豆覆盖层可种在已有植物上")
	_ok(r, not RandomPlantMorphService.is_blindbox_eligible("coffee_bean"), "PVZ12-6: 咖啡豆排除盲盒变身")
	_spawn_plant(holder, "coffee_bean", 2, 2, grid)
	var buff := CoffeeBean.get_buff(pea)
	_ok(r, is_equal_approx(float(buff["spd"]), 0.35) and is_equal_approx(float(buff["dmg"]), 0.15), "PVZ12-6: 咖啡豆提供+35%速/+15%伤")
	var sf := _spawn_plant(holder, "sunflower", 2, 3, grid)
	var ts := _spawn_plant(holder, "twin_sunflower", 2, 3, grid)
	_ok(r, ts != null and (not is_instance_valid(sf) or sf.is_queued_for_deletion()), "PVZ12-6: 双子向日葵可从向日葵升级")
	var aura_m := EcoAuraCombatHelper.get_plant_aura_stat_mult(pea, "attack_cooldown")
	_ok(r, aura_m < 0.72, "PVZ12-6: 双子向日葵与咖啡豆攻速光环生效", "cd_mult=%.3f" % aura_m)
	await _cleanup_sandbox(r, sb)


static func _test_scaredy_shroom_hide(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var sc := _spawn_plant(holder, "scaredy_shroom", 2, 4, grid) as ScaredyShroom
	if sc.anim_sprite != null:
		sc.anim_sprite.scale = Vector2(1.06, 1.06)
	var sc_muzzle := sc.get_muzzle_world_pos(0) - sc.position
	_ok(r, sc_muzzle.x >= 20.0 and sc_muzzle.y >= 11.0 and sc_muzzle.y <= 15.0, "PVZ12-7: 胆小菇孢子喷口对齐绿色茎干喷口", "muzzle=%s" % str(sc_muzzle))
	var z := _spawn_zombie(holder, "basic", 1, grid.grid_to_world(1, 4))
	await r.get_tree().process_frame
	sc._attack_process(0.1)
	_ok(r, sc.is_hiding, "PVZ12-7: 胆小菇遇上下邻排僵尸缩头")
	z.position.x = 1100.0
	await r.get_tree().process_frame
	sc._attack_process(0.1)
	_ok(r, not sc.is_hiding, "PVZ12-7: 威胁远离后胆小菇恢复射击")
	await _cleanup_sandbox(r, sb)


static func _test_hypno_shroom_charm(r: Node) -> void:
	var sb := await _make_sandbox(r)
	var holder := sb["holder"] as Node2D
	var grid := sb["grid"] as GridManager
	var hs := _spawn_plant(holder, "hypno_shroom", 2, 4, grid) as HypnoShroom
	var z := _spawn_zombie(holder, "basic", 2, grid.grid_to_world(2, 4) + Vector2(20.0, 0.0))
	var z_b := _spawn_zombie(holder, "cone", 2, grid.grid_to_world(2, 4) + Vector2(48.0, 0.0))
	var b_ehp0: float = z_b.current_health + z_b.current_armor_health
	var died_cnt: Array[int] = [0]
	var on_died := func(dead: Node) -> void:
		if dead == z:
			died_cnt[0] += 1
	EventBus.zombie_died.connect(on_died)
	await r.get_tree().process_frame
	IZombiePotionCombat.bite_plant(z, hs, 20.0)
	await r.get_tree().process_frame
	if EventBus.zombie_died.is_connected(on_died):
		EventBus.zombie_died.disconnect(on_died)
	var charmed := r.get_tree().get_nodes_in_group("charmed_zombies")
	var unit: CharmedZombieUnit = charmed[0] as CharmedZombieUnit if charmed.size() >= 1 else null
	var spawned_ok := unit != null
	var duel_ok := false
	var release_ok := false
	if spawned_ok:
		unit._process(0.1)
		unit._process(0.8)
		var b_ehp1: float = (z_b.current_health + z_b.current_armor_health) if is_instance_valid(z_b) else 0.0
		duel_ok = b_ehp1 < b_ehp0 and unit.current_health < unit.max_health
		unit.take_damage(9999.0)
		await r.get_tree().process_frame
		release_ok = is_instance_valid(z_b) and not z_b.speed_factors.has_factor("charmed_duel")
	_ok(r, spawned_ok and (not is_instance_valid(z) or not z.is_active) and died_cnt[0] == 1 and duel_ok and release_ok,
		"PVZ12-8: 魅惑菇静默击杀原怪并触发zombie_died，魅惑体互啃不崩溃且死亡后释放目标",
		"u=%s died=%d duel=%s rel=%s" % [str(spawned_ok), died_cnt[0], str(duel_ok), str(release_ok)])
	for cu in r.get_tree().get_nodes_in_group("charmed_zombies"):
		if is_instance_valid(cu):
			cu.queue_free()
	await _cleanup_sandbox(r, sb)

	# PVZ12-9: 首领/早期首领/巨人/载具免疫魅惑（即便 is_boss == false），改为重创并眩晕
	var sb2 := await _make_sandbox(r)
	var holder2 := sb2["holder"] as Node2D
	var grid2 := sb2["grid"] as GridManager
	var dr2 := r.get_node("/root/DataRegistry")
	var immune_ids: Array[String] = [
		"baiguling_lord", "red_eye_tyrant", "pansidong_queen",
		"frontyard_tackle_captain", "gargantuar", "zomboni", "catapult", "disco_dancing",
	]
	var imm_flags_ok := true
	var imm_detail := ""
	for iid: String in immune_ids:
		var z_tmp := ZombieBase.new()
		z_tmp.zombie_data = dr2.call("get_zombie", iid) as ZombieData
		z_tmp.is_boss = false
		if not HypnoShroom.is_charm_immune(z_tmp):
			imm_flags_ok = false
			imm_detail += iid + " "
		z_tmp.free()
	var z_basic := ZombieBase.new()
	z_basic.zombie_data = dr2.call("get_zombie", "basic") as ZombieData
	var z_banner_norm := ZombieBase.new()
	z_banner_norm.zombie_data = dr2.call("get_zombie", "baiguling_banner") as ZombieData
	var z_banner_boss := ZombieBase.new()
	z_banner_boss.zombie_data = dr2.call("get_zombie", "baiguling_banner") as ZombieData
	z_banner_boss.is_boss = true
	var non_boss_ok := (not HypnoShroom.is_charm_immune(z_basic)) and (not HypnoShroom.is_charm_immune(z_banner_norm)) and HypnoShroom.is_charm_immune(z_banner_boss)
	z_basic.free(); z_banner_norm.free(); z_banner_boss.free()

	var hs_lord := _spawn_plant(holder2, "hypno_shroom", 2, 4, grid2) as HypnoShroom
	var lord := _spawn_zombie(holder2, "baiguling_lord", 2, grid2.grid_to_world(2, 4) + Vector2(20.0, 0.0))
	var lord_hp0: float = lord.current_health + lord.current_armor_health
	var hs_mar := _spawn_plant(holder2, "hypno_shroom", 3, 4, grid2) as HypnoShroom
	var mar_ps := load("res://scenes/zombies/baiguling_banner.tscn") as PackedScene
	var mar := mar_ps.instantiate() as ZombieBase
	mar.is_boss = true
	mar.custom_hp_mult = 14.0
	mar.row = 3
	mar.position = grid2.grid_to_world(3, 4) + Vector2(20.0, 0.0)
	mar.setup(dr2.call("get_zombie", "baiguling_banner") as ZombieData)
	holder2.add_child(mar)
	var mar_hp0: float = mar.current_health + mar.current_armor_health
	var hs_garg := _spawn_plant(holder2, "hypno_shroom", 0, 4, grid2) as HypnoShroom
	var garg := _spawn_zombie(holder2, "gargantuar", 0, grid2.grid_to_world(0, 4) + Vector2(20.0, 0.0))
	var garg_hp0: float = garg.current_health + garg.current_armor_health
	await r.get_tree().process_frame
	IZombiePotionCombat.bite_plant(lord, hs_lord, 40.0)
	IZombiePotionCombat.bite_plant(mar, hs_mar, 40.0)
	IZombiePotionCombat.bite_plant(garg, hs_garg, 40.0)
	await r.get_tree().process_frame
	var no_charmed := r.get_tree().get_nodes_in_group("charmed_zombies").is_empty()
	var lord_ok := is_instance_valid(lord) and lord.is_active and is_equal_approx(lord.current_health + lord.current_armor_health, lord_hp0) and lord.is_stunned
	var mar_ok := is_instance_valid(mar) and mar.is_active and is_equal_approx(mar.current_health + mar.current_armor_health, mar_hp0) and mar.is_stunned
	var garg_ok := is_instance_valid(garg) and garg.is_active and (garg.current_health + garg.current_armor_health) < garg_hp0 and garg.is_stunned
	_ok(r, imm_flags_ok and non_boss_ok and no_charmed and lord_ok and mar_ok and garg_ok,
		"PVZ12-9: 首领免疫魅惑不扣血仅眩晕，非首领免疫体（巨人）受重创眩晕且不策反",
		"imm=%s(%s) nb=%s nc=%s lord=%s mar=%s garg=%s" % [str(imm_flags_ok), imm_detail, str(non_boss_ok), str(no_charmed), str(lord_ok), str(mar_ok), str(garg_ok)])

	# PVZ12-10: 非啃咬伤害（如鱼叉突刺/抛投/技能）不触发魅惑，仅真实啃咬触发
	var hs_hp := _spawn_plant(holder2, "hypno_shroom", 1, 4, grid2) as HypnoShroom
	var hp_z := _spawn_zombie(holder2, "canal_harpooner", 1, grid2.grid_to_world(1, 4) + Vector2(90.0, 0.0))
	var hs_hp0: float = hs_hp.current_health
	hs_hp.take_damage(30.0, hp_z)
	var non_bite_safe: bool = is_instance_valid(hp_z) and hp_z.is_active and is_instance_valid(hs_hp) and hs_hp.is_active and hs_hp.current_health < hs_hp0 and r.get_tree().get_nodes_in_group("charmed_zombies").is_empty()
	IZombiePotionCombat.bite_plant(hp_z, hs_hp, 20.0)
	await r.get_tree().process_frame
	var real_bite_charms: bool = (not is_instance_valid(hp_z) or not hp_z.is_active) and r.get_tree().get_nodes_in_group("charmed_zombies").size() == 1
	_ok(r, non_bite_safe and real_bite_charms, "PVZ12-10: 非啃咬攻击（鱼叉等）不触发魅惑，真实啃咬正常魅惑",
		"nb=%s rb=%s" % [str(non_bite_safe), str(real_bite_charms)])

	# PVZ12-11: 带盔铜盔深潜与持锚水手破盔前的近战敲击不触发魅惑，破盔后啃咬正常魅惑
	var hs_d := _spawn_plant(holder2, "hypno_shroom", 0, 4, grid2) as HypnoShroom
	var dv := _spawn_zombie(holder2, "canal_diver", 0, grid2.grid_to_world(0, 4) + Vector2(30.0, 0.0))
	var hs_d0: float = hs_d.current_health
	var cu_before_d := r.get_tree().get_nodes_in_group("charmed_zombies").size()
	IZombiePotionCombat.bite_plant(dv, hs_d, 20.0)
	var dv_arm_safe: bool = is_instance_valid(dv) and dv.is_active and is_instance_valid(hs_d) and hs_d.is_active and hs_d.current_health < hs_d0 and r.get_tree().get_nodes_in_group("charmed_zombies").size() == cu_before_d
	dv.take_damage(dv.current_armor_health + 1.0, "normal")
	IZombiePotionCombat.bite_plant(dv, hs_d, 20.0)
	await r.get_tree().process_frame
	var dv_brk_charms: bool = (not is_instance_valid(dv) or not dv.is_active) and r.get_tree().get_nodes_in_group("charmed_zombies").size() == cu_before_d + 1

	var hs_s := _spawn_plant(holder2, "hypno_shroom", 4, 4, grid2) as HypnoShroom
	var sl := _spawn_zombie(holder2, "canal_sailor", 4, grid2.grid_to_world(4, 4) + Vector2(30.0, 0.0))
	var hs_s0: float = hs_s.current_health
	var cu_before_s := r.get_tree().get_nodes_in_group("charmed_zombies").size()
	IZombiePotionCombat.bite_plant(sl, hs_s, 20.0)
	var sl_arm_safe: bool = is_instance_valid(sl) and sl.is_active and is_instance_valid(hs_s) and hs_s.is_active and hs_s.current_health < hs_s0 and r.get_tree().get_nodes_in_group("charmed_zombies").size() == cu_before_s
	sl.take_damage(sl.current_armor_health + 1.0, "normal")
	IZombiePotionCombat.bite_plant(sl, hs_s, 20.0)
	await r.get_tree().process_frame
	var sl_brk_charms: bool = (not is_instance_valid(sl) or not sl.is_active) and r.get_tree().get_nodes_in_group("charmed_zombies").size() == cu_before_s + 1
	_ok(r, dv_arm_safe and dv_brk_charms and sl_arm_safe and sl_brk_charms,
		"PVZ12-11: 铜盔深潜与持锚水手破盔前敲击不触发魅惑，破盔后啃咬正常魅惑",
		"da=%s db=%s sa=%s sb=%s" % [str(dv_arm_safe), str(dv_brk_charms), str(sl_arm_safe), str(sl_brk_charms)])
	for cu2 in r.get_tree().get_nodes_in_group("charmed_zombies"):
		if is_instance_valid(cu2): cu2.queue_free()
	await _cleanup_sandbox(r, sb2)

	# PVZ12-12: 被魅惑的新增僵尸（如拖网渔夫）使用真实动画帧镜像翻转+魅惑染色，行走/互啃自动切换动作
	var sb3 := await _make_sandbox(r)
	var holder3 := sb3["holder"] as Node2D
	var grid3 := sb3["grid"] as GridManager
	var hs_net := _spawn_plant(holder3, "hypno_shroom", 2, 4, grid3) as HypnoShroom
	var net_z := _spawn_zombie(holder3, "canal_netter", 2, grid3.grid_to_world(2, 4) + Vector2(20.0, 0.0))
	await r.get_tree().process_frame
	IZombiePotionCombat.bite_plant(net_z, hs_net, 20.0)
	await r.get_tree().process_frame
	var net_units := r.get_tree().get_nodes_in_group("charmed_zombies")
	var nu: CharmedZombieUnit = net_units[0] as CharmedZombieUnit if net_units.size() == 1 else null
	var anim_ok := false
	var flip_tint_ok := false
	var switch_ok := false
	var detail3 := "count=%d" % net_units.size()
	if nu != null and nu._anim_sprite != null and nu._anim_sprite.sprite_frames != null:
		flip_tint_ok = nu._anim_sprite.flip_h and nu._anim_sprite.modulate.is_equal_approx(CharmedZombieUnit.CHARM_TINT)
		var x0: float = nu.position.x
		nu._process(0.1)
		var walk_playing := str(nu._anim_sprite.animation) == nu._walk_anim and nu.position.x > x0
		var foe := _spawn_zombie(holder3, "basic", 2, nu.position + Vector2(30.0, 0.0))
		await r.get_tree().process_frame
		nu._process(0.05)
		var eat_playing := str(nu._anim_sprite.animation) == nu._eat_anim
		foe.is_active = false
		ZombieSpatialCache.invalidate()
		nu._process(0.05)
		var back_walk := str(nu._anim_sprite.animation) == nu._walk_anim
		anim_ok = walk_playing and nu._anim_sprite.sprite_frames.get_frame_count(nu._walk_anim) > 1
		switch_ok = eat_playing and back_walk
		detail3 = "flip=%s tint=%s walk=%s(%s) eat=%s back=%s" % [str(nu._anim_sprite.flip_h), str(nu._anim_sprite.modulate), str(walk_playing), str(nu._walk_anim), str(eat_playing), str(back_walk)]
	_ok(r, nu != null and flip_tint_ok and anim_ok and switch_ok,
		"PVZ12-12: 被魅惑的拖网渔夫镜像翻转+紫粉染色并播放行走/互啃切换动画", detail3)
	for cu3 in r.get_tree().get_nodes_in_group("charmed_zombies"):
		if is_instance_valid(cu3): cu3.queue_free()
	await _cleanup_sandbox(r, sb3)

	# PVZ12-13: 未魅惑僵尸遇到魅惑僵尸会停步、切啃咬动画并主动攻击，多只同排同时围咬，魅惑体死亡后恢复行走
	var sb4 := await _make_sandbox(r)
	var holder4 := sb4["holder"] as Node2D
	var grid4 := sb4["grid"] as GridManager
	var hs_c := _spawn_plant(holder4, "hypno_shroom", 2, 3, grid4) as HypnoShroom
	var src_c := _spawn_zombie(holder4, "cone", 2, grid4.grid_to_world(2, 3) + Vector2(18.0, 0.0))
	await r.get_tree().process_frame
	IZombiePotionCombat.bite_plant(src_c, hs_c, 20.0)
	await r.get_tree().process_frame
	var cu4_list := r.get_tree().get_nodes_in_group("charmed_zombies")
	var cu4: CharmedZombieUnit = cu4_list[0] as CharmedZombieUnit if cu4_list.size() == 1 else null
	var e1 := _spawn_zombie(holder4, "cone", 2, (cu4.position if cu4 != null else Vector2.ZERO) + Vector2(28.0, 0.0))
	var e2 := _spawn_zombie(holder4, "basic", 2, (cu4.position if cu4 != null else Vector2.ZERO) + Vector2(44.0, 0.0))
	await r.get_tree().process_frame
	var engage_ok := false
	var stay_eat_after_hit := false
	var multi_dmg_ok := false
	var resume_walk_ok := false
	var detail4 := "cu4=%s" % str(cu4 != null)
	var had_cu4: bool = cu4 != null
	if cu4 != null:
		var hp0: float = cu4.current_health
		cu4._process(0.05)
		engage_ok = e1.speed_factors.has_factor("charmed_duel") and e2.speed_factors.has_factor("charmed_duel") \
			and str(e1.anim_sprite.animation).begins_with("eat") and str(e2.anim_sprite.animation).begins_with("eat") \
			and bool(e1.get_meta("charmed_duel_active", false)) and bool(e2.get_meta("charmed_duel_active", false))
		cu4._process(0.45)
		stay_eat_after_hit = is_instance_valid(e1) and str(e1.anim_sprite.animation).begins_with("eat")
		var hp1: float = cu4.current_health
		multi_dmg_ok = hp1 < hp0
		cu4.take_damage(99999.0)
		await r.get_tree().process_frame
		resume_walk_ok = is_instance_valid(e1) and is_instance_valid(e2) \
			and not e1.speed_factors.has_factor("charmed_duel") and not e2.speed_factors.has_factor("charmed_duel") \
			and not bool(e1.get_meta("charmed_duel_active", false)) and not bool(e2.get_meta("charmed_duel_active", false)) \
			and str(e1.anim_sprite.animation).begins_with("walk") and str(e2.anim_sprite.animation).begins_with("walk")
		detail4 = "eng=%s stay=%s dmg=%s(%.0f->%.0f) res=%s e1=%s e2=%s" % [
			str(engage_ok), str(stay_eat_after_hit), str(multi_dmg_ok), hp0, hp1,
			str(resume_walk_ok), str(e1.anim_sprite.animation), str(e2.anim_sprite.animation)]
	_ok(r, had_cu4 and engage_ok and stay_eat_after_hit and multi_dmg_ok and resume_walk_ok,
		"PVZ12-13: 敌方僵尸会围咬魅惑僵尸并保持啃咬动画，魅惑体死亡后恢复行走", detail4)
	await _cleanup_sandbox(r, sb4)

	# PVZ12-14: 矿工僵尸反走(flip_h=true)吃魅惑菇后，魅惑体仍面朝右且向右行进，不倒走
	var sb5 := await _make_sandbox(r)
	var holder5 := sb5["holder"] as Node2D
	var grid5 := sb5["grid"] as GridManager
	var hs_dig := _spawn_plant(holder5, "hypno_shroom", 4, 1, grid5) as HypnoShroom
	var dig_z := _spawn_zombie(holder5, "digger", 4, grid5.grid_to_world(4, 1) - Vector2(20.0, 0.0))
	dig_z.trait_state["digger_phase"] = "reverse_walk"
	dig_z.trait_state["has_pickaxe"] = false
	dig_z.anim_sprite.flip_h = true
	var dig_src_pos_x: float = -dig_z._base_sprite_pos.x
	dig_z.anim_sprite.position.x = dig_src_pos_x
	await r.get_tree().process_frame
	IZombiePotionCombat.bite_plant(dig_z, hs_dig, 20.0)
	await r.get_tree().process_frame
	var dig_units := r.get_tree().get_nodes_in_group("charmed_zombies")
	var du: CharmedZombieUnit = dig_units[0] as CharmedZombieUnit if dig_units.size() == 1 else null
	var dig_ok := false
	var detail5 := "count=%d" % dig_units.size()
	if du != null and du._anim_sprite != null:
		var x0: float = du.position.x
		du._process(0.1)
		var face_r: bool = du._anim_sprite.flip_h
		var moved_r: bool = du.position.x > x0
		var pos_x_ok: bool = is_equal_approx(du._anim_sprite.position.x, dig_src_pos_x * dig_z.scale.x) if is_instance_valid(dig_z) else is_equal_approx(du._anim_sprite.position.x, dig_src_pos_x)
		dig_ok = face_r and moved_r and pos_x_ok
		detail5 = "flip=%s moved_r=%s px=%.1f(exp=%.1f)" % [str(face_r), str(moved_r), du._anim_sprite.position.x, dig_src_pos_x]
	_ok(r, dig_ok, "PVZ12-14: 矿工僵尸反走被魅惑后保持面朝右向右行走不倒走", detail5)
	for cu5 in r.get_tree().get_nodes_in_group("charmed_zombies"):
		if is_instance_valid(cu5): cu5.queue_free()
	await _cleanup_sandbox(r, sb5)

	# PVZ12-15: 魅惑体对撑杆跳/跳跳/高跷：攻击者被释放后不触发 Trying to cast a freed object.，空中/撑杆跃起时跳过锁定
	var sb6 := await _make_sandbox(r)
	var holder6 := sb6["holder"] as Node2D
	var grid6 := sb6["grid"] as GridManager
	var cu6 := CharmedZombieUnit.new()
	cu6.position = grid6.grid_to_world(2, 3)
	cu6.setup(null, 300.0, 40.0, 44.0, 2)
	holder6.add_child(cu6)
	var pv := _spawn_zombie(holder6, "polevault", 2, cu6.position + Vector2(26.0, 0.0))
	var pg := _spawn_zombie(holder6, "pogo", 2, cu6.position + Vector2(34.0, 0.0))
	var st := _spawn_zombie(holder6, "garden_stilt_walker", 2, cu6.position + Vector2(40.0, 0.0))
	await r.get_tree().process_frame
	cu6._process(0.05)
	var engaged_ok := cu6._attackers.has(pv.get_instance_id()) and cu6._attackers.has(pg.get_instance_id()) and cu6._attackers.has(st.get_instance_id())
	# Force-free polevault while still tracked in _attackers (exact freed-object repro).
	var pv_id: int = pv.get_instance_id()
	pv.free()
	ZombieSpatialCache.invalidate()
	cu6._sync_attackers(0.05)
	cu6._process(0.05)
	var freed_cleaned := not cu6._attackers.has(pv_id)
	# Mid-vault pogo should be released and skipped until landing.
	pg.trait_state["vault_start_x"] = pg.position.x
	pg.trait_state["vault_end_x"] = pg.position.x - 54.0
	pg.trait_state["vault_timer"] = 0.5
	pg.trait_state["vault_dur"] = 0.78
	pg.trait_state["vaulting"] = true
	cu6._sync_attackers(0.05)
	var skip_vault_ok := (not cu6._attackers.has(pg.get_instance_id())) and (not pg.speed_factors.has_factor("charmed_duel"))
	cu6._release_all()
	_ok(r, engaged_ok and freed_cleaned and skip_vault_ok and is_instance_valid(st) and not st.speed_factors.has_factor("charmed_duel"),
		"PVZ12-15: 魅惑体与撑杆/跳跳/高跷互啃时释放攻击者无报错且空中跳过锁定",
		"eng=%s free=%s skip=%s" % [str(engaged_ok), str(freed_cleaned), str(skip_vault_ok)])
	cu6.queue_free()
	await _cleanup_sandbox(r, sb6)
